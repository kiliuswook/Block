extends Control
## 모바일 무기 화면 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/weapons.md 7절
##
## 플레이 탭 왼쪽 위 `무기` 알약으로 들어온다(업적 알약 옆). 한 장에 다 있다:
##   - 무기 카드 3장: 그림 · 이름 · 종류 · Lv · 다음 단계까지 모은 수 · 지금 단계 효과 · [장착]/장착 중
##   - 아래 뽑기 판: 확률 안내 한 줄 + [1회][10회] (골드)
##   - 뽑은 결과는 판 위에 그림 칸으로 잠깐 뜬다(누르면 닫힌다).
## 판정·지급은 GameState(draw_weapons·equip_weapon)가 하고 여기는 그리고 부를 뿐이다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

const HEAD_DROP := 118.0  # 좌상단 유저 HUD 아래에서 헤더 시작 (업적 화면과 같다)
const MARGIN := 40.0
const CARD_H := 250.0
const CARD_GAP := 26.0
const ICON := 168.0
const GACHA_H := 300.0
const RESULT_CELL := 150.0

signal closed

var _vw := 0.0
var _vh := 0.0
var _safe := Vector2.ZERO
var _cards: Array[Control] = []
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
	var head := Label.new()
	head.text = tr("WPN_TITLE")
	head.position = Vector2(303.0, 48.0 + drop)
	head.size = Vector2(_vw - 606.0, 62.0)
	head.clip_text = true
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 46)
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(_vw - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(back)
	var y := 176.0 + drop
	var w := _vw - MARGIN * 2.0
	for i in Weapons.IDS.size():
		var id: String = Weapons.IDS[i]
		var card := Control.new()
		card.position = Vector2(MARGIN, y)
		card.size = Vector2(w, CARD_H)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.draw.connect(func() -> void: _draw_card(card, id))
		add_child(card)
		_cards.append(card)
		var eb := Button.new()
		eb.focus_mode = Control.FOCUS_NONE
		eb.size = Vector2(210.0, 76.0)
		eb.position = Vector2(w - 210.0 - 26.0, CARD_H - 76.0 - 30.0)
		eb.text = tr("WPN_EQUIP")
		UiKit.btn_primary(eb, 30)
		eb.pressed.connect(func() -> void:
			Sfx.play("click")
			GameState.equip_weapon(id)
			refresh())
		card.add_child(eb)
		_equip_btns.append(eb)
		y += CARD_H + CARD_GAP
	# 뽑기 판
	_gacha = Control.new()
	_gacha.position = Vector2(MARGIN, y + 10.0)
	_gacha.size = Vector2(w, GACHA_H)
	_gacha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha.draw.connect(_draw_gacha)
	add_child(_gacha)
	_b1 = _pull_btn(1, Vector2(40.0, GACHA_H - 120.0), Vector2(w / 2.0 - 60.0, 96.0))
	_b10 = _pull_btn(Weapons.GACHA_BULK, Vector2(w / 2.0 + 20.0, GACHA_H - 120.0), Vector2(w / 2.0 - 60.0, 96.0))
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
	visible = false
	_result.visible = false
	closed.emit()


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
	if not visible:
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


func _card_box(ci: Control, r: Rect2, deep: Color, face: Color) -> void:
	UiKit.round_rect(ci, Rect2(r.position + Vector2(0.0, 8.0), r.size), deep, 28)
	UiKit.round_rect(ci, r, UiKit.INK, 28)
	UiKit.round_rect(ci, r.grow(-5.0), face, 24)


func _draw_card(ci: Control, id: String) -> void:
	var lv := GameState.weapon_level(id)
	var equipped := GameState.equipped_weapon() == id
	var w := ci.size.x
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, CARD_H - 8.0)),
			UiKit.GOLD_DEEP if equipped else UiKit.BLUE_DEEP,
			Color("fff3bf") if equipped else UiKit.WHITE)
	# 그림 칸
	var ir := Rect2(26.0, (CARD_H - 8.0 - ICON) / 2.0, ICON, ICON)
	UiKit.round_rect(ci, ir, UiKit.CARD_SKY, 22)
	var t := UiKit.tex(str(Weapons.ICON[id]))
	if t != null:
		ci.draw_texture_rect(t, ir.grow(-10.0), false, Color.WHITE if lv > 0 else Color(0.2, 0.2, 0.28, 0.55))
	var x := ir.end.x + 26.0
	var tw := w - x - 26.0
	var nw := UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(x, 62.0), 38, UiKit.TEXT, true, 0, tw - 300.0)
	var kx := x + nw + 14.0
	kx += UiKit.pill(ci, tr(str(Weapons.KIND_KEY[id])), Vector2(kx, 28.0), 42.0, 24, UiKit.WHITE, UiKit.CYAN_DEEP) + 10.0
	if lv > 0:
		UiKit.pill(ci, "Lv %d" % lv, Vector2(kx, 28.0), 42.0, 26, UiKit.WHITE,
				UiKit.GOLD_DEEP if lv >= Weapons.LV_MAX else UiKit.PURPLE_DEEP)
	# 효과 — 가진 무기는 지금 단계, 없는 무기는 1단계
	UiKit.text(ci, Weapons.effect_text(id, maxi(lv, 1)), Vector2(x, 110.0), 27, UiKit.MUTED, false, 0, tw)
	# 진행 — 다음 단계까지
	var bar_w := tw - 250.0
	var by := CARD_H - 8.0 - 62.0
	if lv <= 0:
		UiKit.text(ci, tr("WPN_LOCKED"), Vector2(x, by + 22.0), 28, UiKit.MUTED, true, 0, bar_w)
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
		UiKit.pill(ci, tr("WPN_EQUIPPED"), Vector2(w - 236.0, CARD_H - 8.0 - 96.0), 66.0, 30, UiKit.WHITE, UiKit.GREEN_DEEP)


func _draw_gacha() -> void:
	var ci := _gacha
	var w := ci.size.x
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, GACHA_H - 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GACHA"), Vector2(w / 2.0, 64.0), 40, UiKit.BROWN, true, 1, w - 80.0)
	var line := _msg if _msg != "" else (tr("WPN_ALL_MAX") if GameState.weapon_capacity() <= 0
			else tr("WPN_RATE").format({"n": GameState.weapon_pool().size()}))
	UiKit.text(ci, line, Vector2(w / 2.0, 118.0), 26, UiKit.RED if _msg != "" else UiKit.MUTED, false, 1, w - 80.0)
	# 무기 그림 셋 — 뽑기에 들어 있는 것만 진하게
	var pool := GameState.weapon_pool()
	for i in Weapons.IDS.size():
		var id: String = Weapons.IDS[i]
		var t := UiKit.tex(str(Weapons.ICON[id]))
		if t == null:
			continue
		var c := Vector2(w / 2.0 + (i - 1) * 74.0, 152.0)
		ci.draw_texture_rect(t, Rect2(c - Vector2(30.0, 30.0), Vector2(60.0, 60.0)), false,
				Color.WHITE if id in pool else Color(1, 1, 1, 0.3))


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
