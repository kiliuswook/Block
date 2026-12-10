extends Control
## 모바일 무기 화면 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/weapons.md 7절
##
## 플레이 탭 왼쪽 위 `무기` 알약으로 들어온다(업적 알약 옆). 한 장에 다 있다:
##   - 무기 카드 3장: 그림 · 이름 · 종류 · Lv · 다음 단계까지 모은 수 · 지금 단계 효과 · [장착]/장착 중
##   - 아래 뽑기 판: 확률 안내 한 줄 + [1회][10회] (골드)
##   - 뽑은 결과는 판 위에 그림 칸으로 잠깐 뜬다(누르면 닫힌다).
## 판정·지급은 GameState(draw_weapons·equip_weapon)가 하고 여기는 그리고 부를 뿐이다.
##
## 로비 `아이템` 탭 (2026-12-09, docs/systems/lobby.md 11절): `content_top` 을 주고 짓으면 제목·뒤로가기 없이
## 탭 페이지가 된다. 갈래 줄(`아이템 | 아이템 뽑기`, title_mobile 이 위에 얹는다)이 `set_sub()` 로
## 무기 카드 셋(0)과 큰 뽑기 판(1)을 갈아 보인다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

const HEAD_DROP := 118.0  # 좌상단 유저 HUD 아래에서 헤더 시작 (업적 화면과 같다)
const MARGIN := 40.0
const CARD_H := 242.0  # 카드 크림 면 높이 — 블록 테·귀는 이 바깥 (UiKit.card_rim)
const CARD_GAP := 26.0  # 테 바깥끼리 틈
const CARD_MIN_W := 760.0  # 여러 열로 놓을 때 카드 한 장의 최소 폭
const ICON := 168.0
const GACHA_H := 300.0
const RESULT_CELL := 150.0

signal closed

## 로비 탭으로 지을 때 — 내용이 시작하는 y · 끝나는 y (화면 좌표). 음수면 예전 전체 화면 페이지.
var content_top := -1.0
var content_bottom := 0.0
var sub := 0  # 로비 탭: 0 무기 · 1 무기 뽑기
const GACHA_H_TAB := 760.0  # 로비 `아이템 뽑기` 판 높이 (화면이 낮으면 줄인다)

var _vw := 0.0
var _vh := 0.0
var _safe := Vector2.ZERO
var _cards: Array[Control] = []
var _list: ScrollContainer  # 로비 탭: 무기 카드 목록 (넘치면 끌어 넘긴다)
var _equip_btns: Array[Button] = []
var _gacha: Control
var _b1: Button
var _b10: Button
var _msg := ""
var _msg_t := 0.0
var _result: Control
var _got: Array = []
var _got_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := ScreenFit.ui_size(self)
	_safe = ScreenFit.safe(self)
	var drop := HEAD_DROP + _safe.x
	_vw = vp.x
	_vh = vp.y
	size = vp
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var lobby := content_top >= 0.0
	var head := Label.new()
	head.text = tr("WPN_TITLE")
	head.position = Vector2(303.0, 48.0 + drop)
	head.size = Vector2(_vw - 606.0, 62.0)
	head.clip_text = true
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 46)
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	head.visible = not lobby
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(_vw - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(back)
	back.visible = not lobby
	var y := 176.0 + drop
	if lobby:
		y = content_top
	var w := _vw - MARGIN * 2.0
	# 로비 탭이 낮으면(PC 가로 화면) 카드를 여러 열로 — 한 장 폭은 CARD_MIN_W 아래로 줄이지 않는다.
	var cols := 1
	if lobby:
		var n := Weapons.IDS.size()
		var rows_fit := maxi(1, int((content_bottom - content_top + CARD_GAP) / _pitch()))
		cols = clampi(ceili(float(n) / rows_fit), 1, maxi(1, int((w + CARD_GAP) / (CARD_MIN_W + CARD_GAP))))
	var cw := (w - CARD_GAP * (cols - 1)) / cols
	var y0 := y
	# 무기 6종(2026-12-09)이 탭 높이에 다 안 들어가면 카드 목록을 위아래로 끌어 넘긴다 (drag_scroll 이 맡는다).
	var holder: Control = self
	if lobby:
		var rows := ceili(float(Weapons.IDS.size()) / cols)
		var total := rows * _pitch() - CARD_GAP
		_list = ScrollContainer.new()
		_list.name = "WeaponList"
		_list.position = Vector2(0.0, content_top)
		_list.size = Vector2(_vw, content_bottom - content_top)
		_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if total <= _list.size.y 				else ScrollContainer.SCROLL_MODE_AUTO
		add_child(_list)
		holder = Control.new()
		holder.custom_minimum_size = Vector2(_vw, total)
		holder.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.add_child(holder)
		y0 = 0.0
	for i in Weapons.IDS.size():
		var id: String = Weapons.IDS[i]
		var card := Control.new()
		# 칸(slot) = 테까지 포함한 자리, 카드 Control = 그 안의 크림 면 — 테가 이웃·목록 끝에 걸리지 않는다
		var rim := UiKit.card_rim()
		y = y0 + floori(float(i) / cols) * _pitch()
		card.position = Vector2(MARGIN + (i % cols) * (cw + CARD_GAP) + rim[0], y + rim[1])
		card.size = Vector2(cw - rim[0] - rim[2], CARD_H)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.draw.connect(func() -> void: _draw_card(card, id))
		holder.add_child(card)
		_cards.append(card)
		var eb := Button.new()
		eb.focus_mode = Control.FOCUS_NONE
		eb.size = Vector2(210.0, 76.0)
		eb.position = Vector2(card.size.x - 210.0 - 24.0, CARD_H - 76.0 - 24.0)
		eb.text = tr("WPN_EQUIP")
		UiKit.btn_primary(eb, 30)
		eb.pressed.connect(func() -> void:
			Sfx.play("click")
			GameState.equip_weapon(id)
			refresh())
		card.add_child(eb)
		_equip_btns.append(eb)
	y += _pitch()
	# 뽑기 판
	_gacha = Control.new()
	_gacha.position = Vector2(MARGIN, y + 10.0)
	_gacha.size = Vector2(w, GACHA_H)
	if lobby:  # 갈래 1 — 카드 자리에 크게
		_gacha.position = Vector2(MARGIN, content_top)
		_gacha.size = Vector2(w, minf(GACHA_H_TAB, content_bottom - content_top - 20.0))
	_gacha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha.draw.connect(_draw_gacha)
	add_child(_gacha)
	var gh := _gacha.size.y
	var bh := 110.0 if lobby else 96.0
	_b1 = _pull_btn(1, Vector2(40.0, gh - bh - 24.0 - (12.0 if lobby else 0.0)), Vector2(w / 2.0 - 60.0, bh))
	_b10 = _pull_btn(Weapons.GACHA_BULK, Vector2(w / 2.0 + 20.0, gh - bh - 24.0 - (12.0 if lobby else 0.0)),
			Vector2(w / 2.0 - 60.0, bh))
	# 결과 층 (누르면 닫힌다)
	_result = Control.new()
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.size = vp
	_result.visible = false
	_result.mouse_filter = Control.MOUSE_FILTER_STOP
	_result.draw.connect(_draw_result)
	_result.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			if _got_t > 0.35:
				_result.visible = false
				refresh())
	add_child(_result)
	if lobby:
		visible = true
		set_sub(sub)


## 로비 탭 갈래 — 0 무기 카드 · 1 무기 뽑기.
func set_sub(i: int) -> void:
	sub = i
	if content_top < 0.0:
		return
	for c in _cards:
		c.visible = i == 0
	if _list != null:
		_list.visible = i == 0
	_gacha.visible = i == 1
	refresh()


func _pull_btn(n: int, at: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = at
	b.size = sz
	b.text = tr("WPN_PULL_N").format({"n": n, "g": UiKit.commas(Weapons.price(n))})
	b.clip_text = true
	UiKit.btn_yellow(b, 32)
	b.pressed.connect(func() -> void: _pull(n))
	_gacha.add_child(b)
	return b


func _pull(n: int) -> void:
	if GameState.weapon_capacity() <= 0:
		_say(tr("WPN_ALL_MAX"))
		return
	var got := GameState.draw_weapons(n)
	if got.is_empty():
		Sfx.play("error")
		_say(tr("WPN_NO_GOLD"))
		return
	Sfx.play("record")
	_got = got
	_got_t = 0.0
	_result.visible = true
	move_child(_result, -1)
	refresh()


func _say(s: String) -> void:
	_msg = s
	_msg_t = 2.2
	_gacha.queue_redraw()


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	if content_top >= 0.0:  # 로비 탭은 닫히지 않는다 — 결과 층만
		_result.visible = false
		return
	visible = false
	_result.visible = false
	closed.emit()


## 뽑기 결과 층이 떠 있나 (로비 탭에서 Esc·뒤로가 먼저 닫는다).
func result_open() -> bool:
	return _result != null and _result.visible


func refresh() -> void:
	var on := GameState.equipped_weapon()
	for i in Weapons.IDS.size():
		var id: String = Weapons.IDS[i]
		_equip_btns[i].visible = GameState.weapon_level(id) > 0 and on != id
		_cards[i].queue_redraw()
	var cap := GameState.weapon_capacity()
	_b1.disabled = cap <= 0
	_b10.disabled = cap <= 0
	_gacha.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_gacha.queue_redraw()
	if _result.visible:
		_got_t += delta
		_result.queue_redraw()


func _draw() -> void:
	UiKit.paint_backdrop(self, size, 0, true)


# --- 그리기 -------------------------------------------------------------------------


## 카드 한 줄이 차지하는 세로 간격 — 테 위 · 면 · 테 아래 · 틈.
func _pitch() -> float:
	return UiKit.card_row_h(CARD_H) + CARD_GAP


func _card_box(ci: Control, r: Rect2, deep: Color, face: Color) -> void:
	UiKit.round_rect(ci, Rect2(r.position + Vector2(0.0, 8.0), r.size), deep, 28)
	UiKit.round_rect(ci, r, UiKit.INK, 28)
	UiKit.round_rect(ci, r.grow(-5.0), face, 24)


func _draw_card(ci: Control, id: String) -> void:
	var lv := GameState.weapon_level(id)
	var equipped := GameState.equipped_weapon() == id
	var w := ci.size.x
	var h := CARD_H
	if UiKit.card_rim()[1] > 0.0:
		# 블록 스킨 — 흰 카드(테는 면 바깥)를 모두 같게 깔고, 장착한 카드만 면 안을 연한 금빛으로
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.WHITE, 28)
		if equipped:
			UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), Color("fff3bf"), 22)
	else:
		h = CARD_H - 8.0
		_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, h)),
				UiKit.GOLD_DEEP if equipped else UiKit.BLUE_DEEP,
				Color("fff3bf") if equipped else UiKit.WHITE)
	# 그림 칸
	var ir := Rect2(20.0, (h - ICON) / 2.0, ICON, ICON)
	UiKit.round_rect(ci, ir, UiKit.CARD_SKY, 22)
	var t := UiKit.tex(str(Weapons.ICON[id]))
	if t != null:
		ci.draw_texture_rect(t, ir.grow(-10.0), false, Color.WHITE if lv > 0 else Color(0.2, 0.2, 0.28, 0.55))
	var x := ir.end.x + 24.0
	var tw := w - x - 24.0
	var nw := UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(x, 62.0), 38, UiKit.TEXT, true, 0, tw - 300.0)
	var kx := x + nw + 14.0
	kx += UiKit.pill(ci, tr(str(Weapons.KIND_KEY[id])), Vector2(kx, 28.0), 42.0, 24, UiKit.WHITE, UiKit.CYAN_DEEP) + 10.0
	if GameState.is_package_gear(id):  # 상점 주간 패키지로만 얻는 장비 (docs/systems/package.md)
		kx += UiKit.pill(ci, tr("WPN_PKG_PILL"), Vector2(kx, 28.0), 42.0, 24, UiKit.WHITE, UiKit.ORANGE_DEEP) + 10.0
	if lv > 0:
		UiKit.pill(ci, "Lv %d" % lv, Vector2(kx, 28.0), 42.0, 26, UiKit.WHITE,
				UiKit.GOLD_DEEP if lv >= Weapons.LV_MAX else UiKit.PURPLE_DEEP)
	# 효과 — 가진 무기는 지금 단계, 없는 무기는 1단계
	UiKit.text(ci, Weapons.effect_text(id, maxi(lv, 1)), Vector2(x, 110.0), 27, UiKit.MUTED, false, 0, tw)
	# 진행 — 다음 단계까지
	var bar_w := tw - 250.0
	var by := h - 56.0
	if lv <= 0:
		UiKit.text(ci, tr("WPN_PKG_LOCKED" if GameState.is_package_gear(id) else "WPN_LOCKED"),
				Vector2(x, by + 22.0), 28, UiKit.MUTED, true, 0, bar_w)
	elif lv >= Weapons.LV_MAX:
		UiKit.text(ci, tr("WPN_MAX"), Vector2(x, by + 22.0), 30, UiKit.GOLD_DEEP, true, 0, bar_w)
	else:
		var p := Weapons.progress(int(GameState.weapon_copies.get(id, 0)))
		var num := "%d / %d" % [int(p[0]), int(p[1])]
		var numw := UiKit.text_width(num, 26, true)
		var bar := Rect2(x, by, maxf(60.0, bar_w - numw - 14.0), 24.0)
		UiKit.progress_bar(ci, bar, clampf(float(p[0]) / float(maxi(int(p[1]), 1)), 0.0, 1.0), UiKit.PURPLE)
		UiKit.text(ci, num, Vector2(bar.end.x + 12.0, by + 22.0), 26, UiKit.TEXT, true)
	if equipped:
		UiKit.pill(ci, tr("WPN_EQUIPPED"), Vector2(w - 234.0, h - 90.0), 66.0, 30, UiKit.WHITE, UiKit.GREEN_DEEP)


func _draw_gacha() -> void:
	var ci := _gacha
	var w := ci.size.x
	if ci.size.y > GACHA_H + 50.0:
		_draw_gacha_big(ci)
		return
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, GACHA_H - 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GACHA"), Vector2(w / 2.0, 64.0), 40, UiKit.BROWN, true, 1, w - 80.0)
	var line := _msg if _msg != "" else (tr("WPN_ALL_MAX") if GameState.weapon_capacity() <= 0
			else tr("WPN_RATE").format({"n": GameState.weapon_pool().size()}))
	UiKit.text(ci, line, Vector2(w / 2.0, 118.0), 26, UiKit.RED if _msg != "" else UiKit.MUTED, false, 1, w - 80.0)
	# 무기 그림 셋 — 뽑기에 들어 있는 것만 진하게
	var pool := GameState.weapon_pool()
	var gears := GameState.gacha_gears()  # 패키지 전용 장비는 뽑기에 없다 (package.md)
	for i in gears.size():
		var id: String = gears[i]
		var t := UiKit.tex(str(Weapons.ICON[id]))
		if t == null:
			continue
		var c := Vector2(w / 2.0 + (i - (gears.size() - 1) / 2.0) * 74.0, 152.0)
		ci.draw_texture_rect(t, Rect2(c - Vector2(30.0, 30.0), Vector2(60.0, 60.0)), false,
				Color.WHITE if id in pool else Color(1, 1, 1, 0.3))


## 로비 `아이템 뽑기` 판 — 제목 · 확률 한 줄 · 무기 셋을 크게(이름 · Lv, 뽑기에 든 것만 진하게) · [1회][10회].
func _draw_gacha_big(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, h - 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GACHA"), Vector2(w / 2.0, 78.0), 48, UiKit.BROWN, true, 1, w - 80.0)
	var line := _msg if _msg != "" else (tr("WPN_ALL_MAX") if GameState.weapon_capacity() <= 0
			else tr("WPN_RATE").format({"n": GameState.weapon_pool().size()}))
	UiKit.text(ci, line, Vector2(w / 2.0, 136.0), 28, UiKit.RED if _msg != "" else UiKit.MUTED, false, 1, w - 80.0)
	var pool := GameState.weapon_pool()
	var btn_top := _b1.position.y if _b1 != null else h - 150.0
	var room := btn_top - 170.0
	# 한 줄 3칸 — 무기 6종이면 두 줄 (2026-12-09)
	var per := 3
	var gears := GameState.gacha_gears()  # 패키지 전용 장비는 뽑기에 없다 (package.md)
	var lines := ceili(float(gears.size()) / per)
	var row_h := room / lines
	var cell := minf(minf(230.0, (w - 100.0) / 3.0 - 20.0), row_h - 100.0)
	var step := (w - 80.0) / 3.0
	for i in gears.size():
		var id: String = gears[i]
		var cx := 40.0 + step * (i % per + 0.5)
		var cy := 170.0 + row_h * floori(float(i) / per) + (row_h - cell - 90.0) / 2.0
		var r := Rect2(cx - cell / 2.0, cy, cell, cell)
		var on := id in pool
		UiKit.round_rect(ci, r, UiKit.CARD_SKY if on else Color("eceff3"), 28)
		var t := UiKit.tex(str(Weapons.ICON[id]))
		if t != null:
			ci.draw_texture_rect(t, r.grow(-cell * 0.1), false, Color.WHITE if on else Color(1, 1, 1, 0.35))
		UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(cx, r.end.y + 42.0), 28, UiKit.TEXT, true, 1, step - 12.0)
		var lv := GameState.weapon_level(id)
		var sub_line := tr("WPN_MAX") if lv >= Weapons.LV_MAX else ("Lv %d" % lv if lv > 0 else tr("WPN_LOCKED"))
		UiKit.text(ci, sub_line, Vector2(cx, r.end.y + 78.0), 24,
				UiKit.GOLD_DEEP if lv >= Weapons.LV_MAX else UiKit.MUTED, true, 1, step - 12.0)


func _draw_result() -> void:
	var ci := _result
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.16, 0.16, 0.72))
	var n := _got.size()
	var cols := mini(n, 5)
	var rows := ceili(float(n) / 5.0)
	var cw := RESULT_CELL + 18.0
	var ch := RESULT_CELL + 70.0
	var box := Rect2(0.0, 0.0, cols * cw + 80.0, rows * ch + 200.0)
	box.size.x = maxf(box.size.x, 640.0)
	box.position = (size - box.size) / 2.0
	_card_box(ci, box, UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GOT"), Vector2(box.get_center().x, box.position.y + 72.0), 42, UiKit.BROWN, true, 1)
	var x0 := box.get_center().x - cols * cw / 2.0
	for i in n:
		var g: Dictionary = _got[i]
		var k := clampf((_got_t - i * 0.08) / 0.25, 0.0, 1.0)
		if k <= 0.0:
			continue
		var cx := x0 + (i % 5) * cw + cw / 2.0
		var cy := box.position.y + 110.0 + (i / 5) * ch + RESULT_CELL / 2.0
		var s := RESULT_CELL * (0.6 + 0.4 * (1.0 - pow(1.0 - k, 3.0)))
		var r := Rect2(Vector2(cx, cy) - Vector2(s, s) / 2.0, Vector2(s, s))
		UiKit.round_rect(ci, r, UiKit.INK, 22)
		UiKit.round_rect(ci, r.grow(-4.0), Color("fff3bf") if g.fresh else UiKit.CARD_SKY, 19)
		var t := UiKit.tex(str(Weapons.ICON[str(g.id)]))
		if t != null:
			ci.draw_texture_rect(t, r.grow(-12.0), false)
		var tag := ""
		var tc := UiKit.GREEN_DEEP
		if g.fresh:
			tag = tr("WPN_NEW")
			tc = UiKit.RED
		elif g.lv_up:
			tag = "Lv %d" % int(g.lv)
			tc = UiKit.PURPLE_DEEP
		if tag != "":
			var pw := UiKit.text_width(tag, 22, true) + 24.0
			UiKit.pill(ci, tag, Vector2(cx - pw / 2.0, r.end.y + 8.0), 36.0, 22, UiKit.WHITE, tc, true, 12.0)
	UiKit.text(ci, tr("WPN_TAP_CLOSE"), Vector2(box.get_center().x, box.end.y - 30.0), 24, UiKit.MUTED, false, 1)
