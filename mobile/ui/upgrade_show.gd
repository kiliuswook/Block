extends Control
## 업그레이드 연출 — 냥이·장비 정보 팝업의 [업그레이드]를 누르면 화면 전체에 뜬다
## (2026-12-12 원더 "아이템, 장비 업그레이드 연출 적용"). 세부 docs/systems/upgrade_show.md.
##   ① 모으기(T_CHARGE): 파란 무대에 지금 단계 모습 — 카드가 날아와 박힐 때마다 커지고 떨린다
##   ② 번쩍: 흰 섬광 · 금빛 무대 · 새 단계 모습이 튀어나오며 빛살 · 별 · 종이 조각
##   ③ 이름 · 별 4개(새 별이 쾅 찍힌다) · `{이름} {n}단계 달성!` · 바뀐 점 카드 · 화면을 누르면 계속
## 누르기: ① 중이면 ②로 건너뛰고, ③에서는 SHOW_LOCK 뒤에 닫힌다.
## 그림은 뽑기 연출과 같은 공용 이펙트(GachaShow.rays/ring/burst)와 UiKit 그림을 쓴다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const GachaShow := preload("res://core/scripts/gacha_show.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

signal finished

const T_IN := 0.18
const T_CHARGE := 1.15  # 이때 번쩍 (카드가 다 박힌 뒤)
const CARDS := 6
const CARD_AT := 0.16  # 첫 카드 출발
const CARD_STEP := 0.10
const CARD_FLY := 0.34
const T_STAR := 0.42  # 번쩍 뒤 새 별이 찍히기 시작
const STAR_IN := 0.2
const T_INFO := 0.66  # 바뀐 점 카드
const SHOW_LOCK := 0.7  # 번쩍 뒤 이만큼은 닫히지 않는다 (연타로 새 모습을 못 보는 일 방지)
const BG := [Color("3fa9ea"), Color("8bdcff")]  # 모으는 동안 [바탕, 빛살]
const BG_GOLD := [Color("ffb31f"), Color("ffdf7a")]
const PAD := 24.0  # 바뀐 점 카드 안 여백 (docs/art/ui_spacing.md)
const ROW_H := 64.0

var kind := "gear"  # "gear" | "cat"
var id := ""
var lv := 2  # 오른 뒤 단계
var t := 0.0
var _clock := 0.0
var _boomed := false
var _starred := false
var _landed := 0
var _bump := 0.0  # 카드가 박힌 순간 1 → 0
var _hero: Control  # 주인공만 따로 (modulate 로 하얗게)
var _front: Control  # 섬광 · 글자


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_hero = _layer(_draw_hero)
	_front = _layer(_draw_front)


func _layer(painter: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: painter.call(c))
	add_child(c)
	return c


func play(k: String, item: String, level: int) -> void:
	kind = k
	id = item
	lv = level
	t = 0.0
	_boomed = false
	_starred = false
	_landed = 0
	_bump = 0.0
	visible = true
	Sfx.play("crank", 0.9)
	_redraw()


## 화면 누르기 — 모으는 중이면 번쩍으로, 다 보였으면 닫는다.
func tap() -> void:
	if not _boomed:
		t = T_CHARGE
	elif t - T_CHARGE >= SHOW_LOCK:
		close()


func close() -> void:
	if not visible:
		return
	visible = false
	Sfx.play("click")
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tap()


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	t += delta
	_bump = maxf(0.0, _bump - delta * 7.0)
	if not _boomed:
		while _landed < CARDS and t >= CARD_AT + _landed * CARD_STEP + CARD_FLY:
			_landed += 1
			_bump = 1.0
			Sfx.play("lock", 0.9 + _landed * 0.09)
			GameState.haptic(0.2 + _landed * 0.05, 0.03)
		if t >= T_CHARGE:
			_boomed = true
			_landed = CARDS
			Sfx.play("impact", 1.1)
			Sfx.play("record")
			GameState.haptic(0.8, 0.18)
	elif not _starred and t - T_CHARGE >= T_STAR + STAR_IN:
		_starred = true
		Sfx.play("milestone", 1.1)
		GameState.haptic(0.5, 0.06)
		if kind == "cat":
			Voice.say(id, "up")  # 새 별이 박히는 순간 (voice.md 3절)
	_redraw()


func _redraw() -> void:
	# 모을수록 하얗게 달아오르고, 번쩍인 뒤 제 색으로 돌아온다
	var lum := 1.0
	if _boomed:
		lum = lerpf(6.0, 1.0, clampf((t - T_CHARGE) / 0.35, 0.0, 1.0))
	else:
		lum = 1.0 + 1.6 * pow(clampf((t - 0.5) / (T_CHARGE - 0.5), 0.0, 1.0), 2.0) + 0.35 * _bump
	_hero.modulate = Color(lum, lum, lum)
	queue_redraw()
	_hero.queue_redraw()
	_front.queue_redraw()


## 주인공 크기 · 자리 (위 절반 가운데).
func _d() -> float:
	return minf(size.x * 0.46, size.y * 0.27)


func _c() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.36)


func _shake() -> Vector2:
	var amp := 0.0
	if not _boomed:
		amp = 9.0 * pow(clampf(t / T_CHARGE, 0.0, 1.0), 2.0) + 5.0 * _bump
	else:
		amp = 16.0 * maxf(0.0, 1.0 - (t - T_CHARGE) / 0.3)
	return Vector2(sin(_clock * 71.0), cos(_clock * 59.0)) * amp


func _draw() -> void:
	var a := clampf(t / T_IN, 0.0, 1.0)
	var u := t - T_CHARGE
	var g := 1.0 if _boomed else 0.0  # 섬광이 덮는 순간 바로 금빛 (섞으면 탁한 색이 낀다)
	draw_rect(Rect2(Vector2.ZERO, size), Color((BG[0] as Color).lerp(BG_GOLD[0], g), a))
	var c := _c()
	var d := _d()
	GachaShow.rays(self, c, size.length(), _clock * (0.5 if _boomed else 0.9), 14,
			Color((BG[1] as Color).lerp(BG_GOLD[1], g), 0.85 * a))
	var heat := 1.0 if _boomed else clampf(t / T_CHARGE, 0.0, 1.0)
	for k in 4:
		draw_circle(c, d * (1.05 - 0.18 * k) * (0.7 + 0.3 * heat), Color(1, 1, 1, 0.12 * a * (0.4 + heat)))
	if _boomed:  # 종이 조각·별은 주인공 뒤에서 터진다
		GachaShow.ring(self, c, u / 0.55, d * 1.25)
		GachaShow.ring(self, c, (u - 0.12) / 0.6, d * 1.6)
		GachaShow.burst(self, c, u / 1.5, 34, d * 1.5, 17)
		GachaShow.burst(self, c, (u - 0.1) / 1.1, 14, d * 1.2, 31, true)


func _draw_hero(ci: Control) -> void:
	var c := _c() + _shake()
	var d := _d()
	var s := 1.0
	if _boomed:
		var u := t - T_CHARGE
		s = GachaShow._back(clampf(u / 0.32, 0.0, 1.0), 2.6) * 0.5 + 0.5
		c.y += sin(_clock * 2.6) * 8.0 * clampf((u - 0.5) / 0.4, 0.0, 1.0)
	else:
		s = (0.72 + 0.025 * _landed + 0.07 * _bump) * clampf(0.6 + t / T_IN * 0.4, 0.0, 1.0)
	_paint(ci, c, d * s, lv if _boomed else lv - 1)


## 냥이 또는 장비 그림 한 장 (단계 모습).
func _paint(ci: CanvasItem, c: Vector2, d: float, level: int) -> void:
	if kind == "cat":
		Player.paint_cat(ci, c, d * 0.86, 0.0, true, _boomed and t - T_CHARGE < 0.8,
				GameState.cat_skin(id, clampi(level - 1, 0, GameState.CustomCat.TIER_MAX)))
		return
	var tex := Weapons.icon_tex(id, level)
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)


func _draw_front(ci: Control) -> void:
	if not _boomed:
		_draw_cards(ci)
		return
	var u := t - T_CHARGE
	_draw_words(ci, u)
	var f := clampf(1.0 - u / 0.28, 0.0, 1.0)
	if f > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.95 * f * f))


## 모은 카드가 아래에서 부채꼴로 날아와 주인공에 박힌다.
func _draw_cards(ci: Control) -> void:
	var c := _c()
	var d := _d()
	for i in CARDS:
		var u := (t - CARD_AT - i * CARD_STEP) / CARD_FLY
		if u <= 0.0 or u >= 1.0:
			continue
		var side := (i - (CARDS - 1) / 2.0) / ((CARDS - 1) / 2.0)  # -1 ~ 1
		side = side if i % 2 == 0 else -side
		var from := Vector2(size.x * (0.5 + 0.5 * side), size.y * 1.02)
		var mid := Vector2(size.x * (0.5 + 0.55 * side), size.y * 0.55)
		var e := u * u
		var p := from.lerp(mid, e).lerp(mid.lerp(c, e), e)
		var cw := d * 0.42 * lerpf(1.0, 0.45, e)
		ci.draw_set_transform(p, side * 0.5 * (1.0 - e) + e * 2.0 * side, Vector2.ONE)
		var r := Rect2(-cw / 2.0, -cw * 0.62, cw, cw * 1.24)
		UiKit.draw_jelly(ci, "tile_yellow", r, false, 24.0)
		_paint(ci, Vector2(0.0, -cw * 0.04), cw * 0.66, lv - 1)
		ci.draw_set_transform(Vector2.ZERO)
	# 박힌 자리의 반짝임
	if _bump > 0.0:
		UiKit.art_icon(ci, "art_sparkle.png", c + Vector2.from_angle(_landed * 2.4) * d * 0.42, d * 0.3 * _bump)


## 별 → 이름·단계 → 바뀐 점 카드 → 안내. 위에서 아래로 쌓는다.
func _draw_words(ci: Control, u: float) -> void:
	var c := _c()
	var y := c.y + _d() * 0.5 + 84.0
	# 별 4개 — 새 별은 크게 떨어져 찍힌다
	var r := 36.0
	var step := r * 2.0 + 16.0
	var x0 := c.x - step * (Weapons.LV_MAX - 1) / 2.0
	var sa := clampf((u - 0.15) / 0.2, 0.0, 1.0)
	for i in Weapons.LV_MAX:
		var p := Vector2(x0 + i * step, y)
		UiKit.art_icon(ci, "star_big.png", p, r * 2.0, Color(0.25, 0.16, 0.05, 0.35 * sa))
		if i < lv - 1:
			UiKit.art_icon(ci, "star_big.png", p, r * 2.2 * sa)
		elif i == lv - 1:
			var k := clampf((u - T_STAR) / STAR_IN, 0.0, 1.0)
			if k > 0.0:
				UiKit.art_icon(ci, "star_big.png", p, r * lerpf(6.5, 2.2, k * k), Color(1, 1, 1, k))
			GachaShow.ring(ci, p, (u - T_STAR - STAR_IN) / 0.4, r * 2.4)
			GachaShow.burst(ci, p, (u - T_STAR - STAR_IN) / 0.7, 8, r * 2.8, 7, true)
	# 이름 + n단계 달성!
	y += r + 92.0
	var nm := tr(str(Weapons.NAME_KEY[id])) if kind == "gear" else tr(str(GameState.get_cat(id).name))
	var ta := clampf((u - 0.28) / 0.22, 0.0, 1.0)
	if ta > 0.0:
		_title(ci, tr("CHAR_UPGRADE_DONE").format({"name": nm, "n": lv}), y - (1.0 - GachaShow._back(ta)) * 30.0, 50,
				Color(1, 1, 1, ta))
	y += 44.0
	# 바뀐 점
	var rows := _gain_rows()
	var ia := clampf((u - T_INFO) / 0.2, 0.0, 1.0)
	if not rows.is_empty():
		var rw := minf(size.x - 80.0, 820.0)
		var rim := 8.0
		var box := Rect2(c.x - rw / 2.0, y + (1.0 - ia) * 24.0, rw, PAD * 2.0 + ROW_H * rows.size() + rim)
		if ia > 0.0:
			UiKit.draw_jelly(ci, "btn_white", box, false, 30.0, 0.0, Color(1, 1, 1, ia))
			for i in rows.size():
				var row: Array = rows[i]
				var now: bool = row[2]
				var ry := box.position.y + PAD + i * ROW_H
				var pw := UiKit.pill(ci, str(row[0]), Vector2(box.position.x + PAD + 6.0, ry + 9.0), 46.0, 22,
						Color(1, 1, 1, ia), Color(UiKit.GREEN_DEEP if now else Color("9aa3ad"), ia))
				var tx := box.position.x + PAD + 6.0 + pw + 16.0
				UiKit.text(ci, str(row[1]), Vector2(tx, ry + 42.0), 26 if now else 23,
						Color(UiKit.INK if now else UiKit.MUTED, ia), now, 0, box.end.x - PAD - 6.0 - tx)
		y = box.end.y - (1.0 - ia) * 24.0
	if u > SHOW_LOCK:
		UiKit.text(ci, tr("SHOP_GACHA_CONTINUE"), Vector2(c.x, minf(y + 76.0, size.y - 40.0)), 26,
				Color(UiKit.INK, 0.6 + 0.35 * sin(_clock * 5.0)), true, 1, size.x - 80.0)


## [[알약, 글, 새 단계인가]] — 장비는 예전 효과 → 새 효과, 냥이는 새로 붙은 파츠(있을 때만).
func _gain_rows() -> Array:
	if kind == "gear":
		return [[tr("CHAR_REWARD_STEP").format({"n": lv - 1}), Weapons.effect_text(id, lv - 1), false],
				[tr("CHAR_REWARD_STEP").format({"n": lv}), Weapons.effect_text(id, lv), true]]
	var names: Array[String] = []
	for k in GameState.CustomCat.tier_gain_names(str(GameState.get_cat(id).get("char", "")), lv - 2):
		names.append(tr(k))
	if names.is_empty():
		return []
	return [[tr("CHAR_REWARD_STEP").format({"n": lv}), tr("CHAR_UNLOCK_PARTS_GAIN").format(
			{"parts": " · ".join(names)}), true]]


func _title(ci: CanvasItem, s: String, y: float, fs: int, col: Color) -> void:
	var f := UiKit.font_extra()
	fs = UiKit.fs(UiKit.fit_size(f, s, size.x - 80.0, fs))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2((size.x - w) / 2.0, y)
	ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.28), Color(UiKit.INK, col.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
