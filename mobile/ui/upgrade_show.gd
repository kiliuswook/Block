extends Control
const StagePulse := preload("res://mobile/ui/meadow_stage_pulse.gd")
const Collection := preload("res://mobile/ui/meadow_cats.gd")
const Marks := preload("res://mobile/ui/growth_marks.gd")
## 업그레이드 연출 — 냥이·장비 정보 팝업의 [업그레이드]를 누르면 화면 전체에 뜬다
## (2026-12-12 원더 "아이템, 장비 업그레이드 연출 적용"). 세부 docs/systems/upgrade_show.md.
## 화면 아래에서 카드 6장을 모은 뒤 새 단계 파츠만 탄성 있게 등장한다.
const Sprite := preload("res://core/scripts/cat_sprite.gd")
const Motion := preload("res://core/scripts/ui_motion.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const GachaShow := preload("res://core/scripts/gacha_show.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

signal finished

const T_CHARGE := 0.86
const CARDS := 6
const CARD_FLY := 0.64 * T_CHARGE / 1.15
const JELLY := [
	Vector4(0, 0, 0, 0), Vector4(0.075, 1.06, 0.46, -0.05),
	Vector4(0.205, 0.91, 1.235, 0.084), Vector4(0.33, 1.105, 0.862, -0.055),
	Vector4(0.445, 0.973, 1.065, 0.027), Vector4(0.56, 1.014, 0.978, -0.013),
	Vector4(0.69, 1, 1, 0)]
const T_STAR := 0.42  # 번쩍 뒤 새 별이 찍히기 시작
const STAR_IN := 0.2
const T_INFO := 0.66  # 바뀐 점 카드
const SHOW_LOCK := 0.7  # 번쩍 뒤 이만큼은 닫히지 않는다 (연타로 새 모습을 못 보는 일 방지)
const PAD := 24.0  # 바뀐 점 카드 안 여백 (docs/art/ui_spacing.md)
const ROW_H := 64.0

var _growth: Collection.PreviewMotion
var _growth_bounds := Rect2()
var _before_skin := {}
var _after_skin := {}

var kind := "gear"  # "gear" | "cat"
var id := ""
var lv := 2  # 오른 뒤 단계
var t := 0.0
var _clock := 0.0
var _boomed := false
var _starred := false
var _landed := 0
var _cards: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _quiet := false
var _hero: Control
var _tiles: Array[Control] = []
var _front: Control  # 반짝임 · 글자


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_hero = _layer(_draw_hero)
	for i in CARDS:
		var tile := _layer(_draw_tile)
		tile.hide()
		_tiles.append(tile)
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
	_clock = 0.0
	_quiet = Motion._skip()
	_prepare_growth()
	_shuffle_cards()
	if _quiet:
		t = T_CHARGE
		_landed = CARDS
	for tile in _tiles:
		tile.queue_redraw()
	visible = true
	if _quiet:
		_process(0.0)
		return
	Sfx.play("crank", 0.9)
	_redraw()


## 화면 누르기 — 모으는 중이면 번쩍으로, 다 보였으면 닫는다.
func tap() -> void:
	if not _boomed:
		_landed = CARDS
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
	if not _boomed:
		var previous := _landed
		while _landed < CARDS and t >= _cards[_landed].start + CARD_FLY:
			_landed += 1
		if previous != _landed and t < T_CHARGE:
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
	queue_redraw()
	_update_cards()
	_hero.queue_redraw()
	_front.queue_redraw()


## 주인공 크기 · 자리 (위 절반 가운데).
func _d() -> float:
	return minf(size.x * 0.46, size.y * 0.27)


func _c() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.36)


func _draw() -> void:
	var c := _c()
	var d := _d()
	var u := t - T_CHARGE
	var a := smoothstep(0.0, 0.14, t)
	var gold := 1.0 if _quiet else smoothstep(-0.12, 0.12, u)
	var bg := Color("248fe6").lerp(Color("ffb323"), gold)
	var ray := Color("66cffa").lerp(Color("ffdf80"), gold)
	draw_rect(Rect2(Vector2.ZERO, size), Color(bg, a))
	GachaShow.rays(self, c, size.length(), 0.0 if _quiet else t * 0.21, 14, Color(ray, 0.78 * a))
	for j in 5:
		draw_circle(c, d * (0.89 - 0.105 * j + 0.06 * gold), Color(1, 1, 1, 0.095 * a), true, -1, true)
	if u >= 0 and not _quiet:
		GachaShow.burst(self, c, u / 1.22, 12, d * 1.32, 17)


func _spring(u: float) -> Vector3:
	for i in range(1, JELLY.size()):
		var a: Vector4 = JELLY[i - 1]
		var b: Vector4 = JELLY[i]
		if u <= b.x:
			var pose := a.lerp(b, smoothstep(a.x, b.x, u))
			return Vector3(maxf(pose.y, 0.001), maxf(pose.z, 0.001), pose.w)
	return Vector3(1, 1, 0)


# 성장 모습과 동일한 리그를 사용한다. 연타로 카드 모으기를 넘겨도 이전 단계가 있어야 한다.
func _prepare_growth() -> void:
	_growth = null
	_before_skin = {}
	_after_skin = {}
	_growth_bounds = Rect2()
	if kind != "cat" or _quiet or lv < 2:
		return
	var before := GameState.cat_skin(id, lv - 2)
	var after := GameState.cat_skin(id, lv - 1)
	var rig := Collection.PreviewMotion.new()
	if not rig.reviewed_skin(before) or not rig.reviewed_skin(after):
		return  # 염색과 커스텀 조합은 기존 렌더러가 처리한다.
	var sprite := str(after.sprite)
	if before.sprite != sprite:
		return
	_growth_bounds = StagePulse.changed_bounds(sprite, lv)
	if not _growth_bounds.has_area():
		return
	_before_skin = before
	_after_skin = after
	_growth = rig
	_growth._select_parts(sprite, lv - 2)


func _draw_growth(ci: Control, u: float) -> void:
	_growth.reveal = smoothstep(0.0, 0.18, u)
	var width := _d() * 0.85 * (0.95 + 0.05 * smoothstep(-0.35, 0.12, u))
	var foot := _c() + Vector2(0, width * 0.5)
	_growth.paint(ci, _after_skin if _boomed else _before_skin, width, foot, Transform2D.IDENTITY, 0)
	var q := clampf(u / 0.44, 0.0, 1.0)
	if q <= 0.0 or q >= 1.0:
		return
	var k := width / 194.0
	var point := foot + (_growth_bounds.get_center() - _growth.FOOT) * k
	var radius := clampf(_growth_bounds.size.length() * 0.44, 34, 65) * k * (0.72 + 0.55 * q)
	var star := PackedVector2Array()
	for i in 8:
		star.append(Vector2.RIGHT.rotated(i * PI / 4) * k * 10 * sin(q * PI) * (0.32 if i % 2 else 1.0))
	var line := star.duplicate()
	line.append(star[0])
	for j in 6:
		var pos := point + Vector2.RIGHT.rotated(j * PI / 3 + q * 0.32) * radius
		ci.draw_set_transform(pos)
		ci.draw_colored_polygon(star, Color("ffe436"))
		ci.draw_polyline(line, Color("66381e"), 1.8 * k, true)
	ci.draw_set_transform(Vector2.ZERO)


func _draw_hero(ci: Control) -> void:
	if _growth != null:
		_draw_growth(ci, t - T_CHARGE)
		return
	var u := t - T_CHARGE
	var s := 0.8 + 0.14 * smoothstep(0, T_CHARGE, t) + 0.06 * smoothstep(0, 0.2, u)
	var d := _d() * s
	var c := _c()
	if _quiet or u >= 0.69 or not _boomed:
		_paint(ci, c, _d() if _quiet else d, lv if _boomed else lv - 1)
		return
	var pose := _spring(u)
	if kind == "cat":
		var skin := GameState.cat_skin(id, lv - 1)
		var sprite := str(skin.get("sprite", ""))
		if Sprite.StageLayouts.STAGES.has(sprite) and skin.get("tints", {}).is_empty() and not skin.has("mix"):
			_stage(ci, sprite, c, d * 0.86, pose, u)
		else:
			_paint(ci, c, d, lv)
			_shine(ci, c, d, u)
	else:
		_gear(ci, c, d, pose, u)


# Match CatSprite._stage_image's back / base / middle / paws / front order.
func _stage(ci: Control, sprite: String, c: Vector2, width: float, pose: Vector3, u: float) -> void:
	var st: Dictionary = Sprite.StageLayouts.STAGES[sprite]
	var base := Sprite.tier_texture(sprite, 0)
	var tf := Sprite._place(c, width)
	var k := tf.get_scale()
	var origin := tf.origin - Sprite._pad(base) * k
	var dir := Sprite.DIR + "stage/%s/" % sprite
	var mid := false
	var focus: Array[Vector2] = []
	for z in [-1, 0, 1]:
		if z == 0:
			ci.draw_texture_rect(base, Rect2(origin, base.get_size() * k), false)
		for part: Dictionary in st.parts:
			if part.z != z or not (lv - 1 in part.tiers):
				continue
			var tex := Sprite._load(dir + str(part.n) + ".png")
			if tex == null:
				continue
			var rect := Rect2(origin + part.at * k, tex.get_size() * k)
			if not (lv - 2 in part.tiers):
				var pivot := rect.get_center()
				if pivot.y < c.y - width * 0.32:
					pivot.y = rect.end.y
				focus.append(rect.get_center())
				ci.draw_set_transform(pivot, pose.z, Vector2(pose.x, pose.y))
				rect.position -= pivot
			ci.draw_texture_rect(tex, rect, false)
			ci.draw_set_transform(Vector2.ZERO)
			mid = mid or z == 0
		if z == 0 and mid and st.paws != null:
			var paws := Sprite._load(dir + "paws.png")
			if paws:
				ci.draw_texture_rect(paws, Rect2(origin + st.paws * k, paws.get_size() * k), false)
	for point in focus:
		_shine(ci, point, width / 0.86, u)


func _gear(ci: Control, c: Vector2, d: float, pose: Vector3, u: float) -> void:
	var tex := Weapons.icon_tex(id, lv)
	if tex == null:
		return
	var extra := Vector2(maxf(0, pose.x - 1), maxf(0, pose.y - 1))
	if id == "claw" and lv == 3:
		_paint(ci, c, d, lv)
		# The purple gem is baked into the 192 px icon.
		var gem := PackedVector2Array([Vector2(28,72), Vector2(60,47), Vector2(95,72), Vector2(81,115), Vector2(41,115)])
		var pivot := Vector2(61, 84)
		var at := c + (pivot - Vector2(96,96)) * d / 192
		var uv := PackedVector2Array()
		for i in gem.size():
			uv.append(gem[i] / 192)
			gem[i] = (gem[i] - pivot) * d / 192
		ci.draw_set_transform(at, pose.z, Vector2.ONE + Vector2(extra.dot(Vector2(0.58,0.44)), extra.dot(Vector2(0.55,0.87))))
		ci.draw_colored_polygon(gem, Color.WHITE, uv, tex)
		ci.draw_set_transform(Vector2.ZERO)
		_shine(ci, at, d, u)
	else:
		_paint(ci, c, d * (1 + extra.y * 0.32 - extra.x * 0.23), lv)
		_shine(ci, c, d, u)


func _shine(ci: Control, at: Vector2, d: float, u: float) -> void:
	var k := d / 179.4
	_glint(ci, at + Vector2(-40,-12) * k, 25 * k, (u - 0.085) / 0.32)
	_glint(ci, at + Vector2(42,-31) * k, 34 * k, (u - 0.165) / 0.37)
	_glint(ci, at + Vector2(55,-5) * k, 15 * k, (u - 0.275) / 0.27)
	_glint(ci, at + Vector2(-14,9) * k, 15 * k, (u - 0.37) / 0.27)


func _glint(ci: Control, at: Vector2, w: float, q: float) -> void:
	if q <= 0 or q >= 1:
		return
	var a := sin(PI * q)
	ci.draw_set_transform(at - Vector2(0, _d() * 0.061 * q), q * 0.51 - 0.22)
	UiKit.art_icon(ci, "art_sparkle.png", Vector2.ZERO, w * a, Color(1,1,1,a))
	ci.draw_set_transform(Vector2.ZERO)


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
		_arrival(ci)
		return
	var u := t - T_CHARGE
	_draw_words(ci, maxf(1.4, u) if _quiet else u)
	if not _quiet:
		_arrival(ci)


func _shuffle_cards() -> void:
	_cards.clear()
	var xs: Array[float] = []
	var gaps: Array[float] = []
	var total := 0.0
	for i in CARDS:
		xs.append(_rng.randf_range(0, 101))
		if i > 0:
			var gap := pow(_rng.randf_range(0.1, 1.0), 2)
			gaps.append(gap)
			total += gap
	xs.sort()
	for i in CARDS:
		xs[i] = (42 + 41 * i + xs[i]) / 390.0
	var start := _rng.randf_range(0.013, 0.038)
	var slack := _rng.randf_range(0.342, 0.37) - start - (CARDS - 1) * 0.038
	for i in CARDS:
		if i > 0:
			start += 0.038 + slack * gaps[i - 1] / total
		_cards.append({"start": start, "x": xs.pop_at(_rng.randi_range(0, xs.size() - 1)),
			"bend": _rng.randf_range(-24,24), "rot": _rng.randf_range(-0.45,0.45),
			"width": _rng.randf_range(55,64)})


func _arrival(ci: Control) -> void:
	var k := _d() / 179.4
	_glint(ci, _c() + Vector2(0,48) * k, 22 * k, (t - _cards.back().start - CARD_FLY) / 0.17)


func _draw_tile(ci: Control) -> void:
	UiKit.draw_jelly(ci, "tile_yellow", Rect2(-72, -88, 144, 176), false, 24)
	_paint(ci, Vector2(0, -6), 94, lv - 1)


func _update_cards() -> void:
	var k := _d() / 179.4
	var target := _c() + Vector2(0,48) * k
	for i in _cards.size():
		var card := _cards[i]
		var tile := _tiles[i]
		var q: float = (t - card.start) / CARD_FLY
		tile.visible = not _boomed and q > 0 and q < 1
		if not tile.visible:
			continue
		var f := smoothstep(0, 1, q)
		var g := 1 - f
		var x: float = size.x * card.x * g + target.x * f + card.bend * k * sin(q * PI)
		var y := target.y + (size.y + 55 * k - target.y) * g * g
		var w: float = card.width * k * (1 - 0.87 * f)
		tile.position = Vector2(x, y)
		tile.rotation = card.rot * g
		tile.scale = Vector2.ONE * w / 144
		tile.modulate.a = 1.0 - smoothstep(0.86, 1.0, q)


## 별 → 이름·단계 → 바뀐 점 카드 → 안내. 위에서 아래로 쌓는다.
func _draw_words(ci: Control, u: float) -> void:
	var c := _c()
	var y := c.y + _d() * 0.5 + 84.0
	# 별 4개 — 새 별은 크게 떨어져 찍힌다
	var r := 36.0
	var step := r * 2.0 + 16.0
	var x0 := c.x - step * (Weapons.LV_MAX - 1) / 2.0
	var sa := clampf((u - 0.15) / 0.2, 0.0, 1.0)
	if sa>0:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(Color("fff7d5"),sa)
		plate.border_color = Color(Color("101e49"),sa)
		plate.set_corner_radius_all(55)
		plate.set_border_width_all(5)
		ci.draw_style_box(plate,Rect2(c.x-212,y-54,424,108))
	for i in Weapons.LV_MAX:
		var p := Vector2(x0 + i * step, y)
		var shine := 0.0
		if lv==Weapons.LV_MAX and not _quiet:
			shine = sin(PI*clampf((u-T_STAR-STAR_IN-0.12*i)/0.3,0,1))
		Marks.one(ci,p,r*(1.0+shine*0.12),i<lv-1,shine,sa)
		if i == lv - 1:
			var k := clampf((u - T_STAR) / STAR_IN, 0.0, 1.0)
			Marks.one(ci,p,r*lerpf(3.0,1.0,k*k)*(1.0+shine*0.12),true,shine,k)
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
				var pw := 0.0 if kind!="gear" else UiKit.pill(ci, str(row[0]), Vector2(box.position.x + PAD + 6.0, ry + 9.0), 46.0, 22,
						Color(1, 1, 1, ia), Color(UiKit.GREEN_DEEP if now else Color("9aa3ad"), ia))
				var tx := box.position.x + PAD + 6.0 + pw + 16.0 if kind=="gear" else box.get_center().x
				UiKit.text(ci, str(row[1]), Vector2(tx, ry + 42.0), 26 if now else 23,
						Color(UiKit.INK if now else UiKit.MUTED, ia), now, 0 if kind=="gear" else 1, box.end.x - PAD - 6.0 - tx if kind=="gear" else box.size.x-2*PAD)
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
