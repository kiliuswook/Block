extends Control
## 설정 > 조작 버튼 배치 (세로 화면, 2026-12-08 원더) — 기본 버튼 4개(이동 패드·회전·낙하·점프)를
## 끌어 옮기고, 눌러 고른 버튼의 크기를 바꾼다. 실제 인게임 덱과 같은 자리·같은 그림으로 보여 준다.
## 저장하면 `GameState.touch_layout`에 들어가고 `done(true)`. 규칙: docs/systems/touch_layout.md
##
## 버튼은 덱(안전 여백 위 520px) 밖으로 나갈 수 없고(우물을 가리지 않게), 서로 겹칠 수 없다
## (겹치면 한 손가락에 두 버튼이 같이 눌린다).

signal done(changed: bool)

const UiKit := preload("res://core/scripts/ui_kit.gd")
const TouchLayout := preload("res://core/scripts/touch_layout.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const PAD := preload("res://core/scripts/touch_pad.gd")
const BTN := preload("res://core/scripts/touch_button.gd")
const DECK := preload("res://core/scripts/touch_deck.gd")

## 인게임 버튼과 같은 얼굴 (core/scenes/main.tscn 의 TouchControls 값)
const LOOK := {
	"RotateButton": ["rotate", Color(0.361, 0.769, 0.918), Color(0.184, 0.612, 0.769)],
	"DropButton": ["drop", Color(0.949, 0.706, 0.118), Color(0.788, 0.549, 0.047)],
	"JumpButton": ["jump", Color(0.969, 0.525, 0.114), Color(0.82, 0.4, 0.039)],
	"SkillButton": ["skill", Color("b98cf0"), Color("8a5cc8")],  # main.gd _layout_skill() 과 같은 색
}
const NAMES := {"MovePad": "TL_MOVE", "RotateButton": "TOUCH_ROTATE", "DropButton": "TOUCH_DROP",
		"JumpButton": "TOUCH_JUMP", "SkillButton": "TOUCH_SKILL"}
const SCALE_STEP := 0.1
const CARD_TOP := 140.0  # 안전 여백 아래 — 인게임 ⏸ 자리(왼쪽 위)를 덮지 않는다

var _vp := Vector2(1080.0, 1920.0)
var _safe := Vector2.ZERO
var _k := 1.0  # 그리는 배율 (로비에서 열면 1/UI_ZOOM)
var _rects := {}  # 노드 이름 -> Rect2 (화면 좌표)
var _nodes := {}  # 노드 이름 -> Control (그림만, 입력 끔)
var _sel := "JumpButton"
var _drag := ""
var _grab := Vector2.ZERO
var _moved := false
var _card: Panel
var _well := Rect2()
var _marks: Control
var _sel_lbl: Label
var _size_lbl: Label
var _warn: Label
var _warn_t := 0.0
var _buttons: Array[Button] = []


func _ready() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 로비(타이틀)는 UI 를 ScreenFit.UI_ZOOM 배로 키운 판이다 — 편집 화면은 인게임과 똑같은 크기로 보여야
	# 하므로 인게임 뷰포트(GAME_ZOOM) 크기로 짓고 통째로 줄인다 (2026-12-09).
	var z := ScreenFit.zoom / ScreenFit.GAME_ZOOM
	_k = 1.0 / z
	_vp = get_viewport_rect().size * z
	_safe = ScreenFit.safe(self) * z
	position = Vector2.ZERO
	size = _vp
	scale = Vector2(_k, _k)
	for n: String in TouchLayout.nodes():
		_rects[n] = TouchLayout.rect_of(n, _vp, _safe, GameState.touch_layout)
	_build()
	_sync()


func _build() -> void:
	var deck := DECK.new() as Control
	add_child(deck)
	deck.position = Vector2(0.0, _vp.y - TouchLayout.deck_h() - _safe.y)
	deck.size = Vector2(_vp.x, TouchLayout.deck_h() + _safe.y)
	for n: String in TouchLayout.nodes():
		var c: Control
		if n == "MovePad":
			c = PAD.new()
		else:
			c = BTN.new()
			var lk: Array = LOOK[n]
			c.set("icon", lk[0])
			c.set("accent", lk[1])
			c.set("deep", lk[2])
			if n == "SkillButton":  # 장착한 무기 그림 — 없으면 발톱 빔 그림으로 자리만 보인다
				var wid := GameState.equipped_weapon()
				c.set("art", "wpn_%s.png" % (wid if wid != "" else "claw"))
		c.name = n
		add_child(c)
		c.set_process_input(false)  # 그림만 — 눌러도 게임 입력이 나가지 않는다
		_nodes[n] = c
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	_build_card()


func _build_card() -> void:
	var cw := minf(900.0, _vp.x - 60.0)
	var inner := cw - 80.0
	_card = Panel.new()
	_card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 24))
	add_child(_card)
	var y := 36.0
	var t := Label.new()
	t.text = tr("TL_TITLE")
	t.position = Vector2(0.0, y)
	t.size = Vector2(cw, 64.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(t, 48, UiKit.BROWN, true)
	_card.add_child(t)
	y += 72.0
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 크기보다 먼저 — 나중에 켜면 글자 한 줄 폭으로 커진 채 남는다 (2026-12-17)
	hint.text = tr("TL_HINT")
	hint.position = Vector2(40.0, y)
	hint.size = Vector2(inner, 72.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(hint, 28, Color(UiKit.TEXT, 0.75))
	_card.add_child(hint)
	y += 88.0
	# 고른 버튼 이름 + 크기 [−] 100% [+]
	_sel_lbl = Label.new()
	_sel_lbl.position = Vector2(40.0, y)
	_sel_lbl.size = Vector2(inner * 0.34, 84.0)
	_sel_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sel_lbl.clip_text = true
	UiKit.label(_sel_lbl, 36, UiKit.TEXT, true)
	_card.add_child(_sel_lbl)
	var sx := 40.0 + inner * 0.36
	var sw := inner - inner * 0.36
	var minus := _btn("-", Vector2(sx, y), Vector2(110.0, 84.0), 44)
	minus.pressed.connect(func() -> void: _rescale(-SCALE_STEP))
	_size_lbl = Label.new()
	_size_lbl.position = Vector2(sx + 120.0, y)
	_size_lbl.size = Vector2(sw - 240.0, 84.0)
	_size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_size_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.label(_size_lbl, 34, UiKit.TEXT, true)
	_card.add_child(_size_lbl)
	var plus := _btn("+", Vector2(sx + sw - 110.0, y), Vector2(110.0, 84.0), 44)
	plus.pressed.connect(func() -> void: _rescale(SCALE_STEP))
	y += 96.0
	_warn = Label.new()
	_warn.position = Vector2(40.0, y)
	_warn.size = Vector2(inner, 36.0)
	_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_warn, 26, UiKit.RED)
	_card.add_child(_warn)
	y += 46.0
	var bw := (inner - 40.0) / 3.0
	var reset := _btn(tr("TL_RESET"), Vector2(40.0, y), Vector2(bw, 96.0), 32)
	reset.pressed.connect(_reset)
	var cancel := _btn(tr("TL_CANCEL"), Vector2(40.0 + bw + 20.0, y), Vector2(bw, 96.0), 32)
	cancel.pressed.connect(func() -> void: _finish(false))
	var save := Button.new()
	save.text = tr("TL_SAVE")
	save.position = Vector2(40.0 + (bw + 20.0) * 2.0, y)
	save.size = Vector2(bw, 96.0)
	save.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(save, 34)
	save.pressed.connect(func() -> void: _finish(true))
	_card.add_child(save)
	_buttons.append(save)
	y += 96.0 + 36.0
	_card.size = Vector2(cw, y)
	_card.position = Vector2((_vp.x - cw) / 2.0, _safe.x + CARD_TOP)
	# 카드와 덱 사이 = 게임 우물 자리 (버튼이 넘어갈 수 없는 곳)
	var deck_top := _vp.y - TouchLayout.deck_h() - _safe.y
	_well = Rect2(60.0, _card.position.y + y + 30.0, _vp.x - 120.0,
			maxf(0.0, deck_top - 30.0 - (_card.position.y + y + 30.0)))


func _btn(text: String, at: Vector2, sz: Vector2, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = at
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(b, fs)
	_card.add_child(b)
	_buttons.append(b)
	return b


# --- 그리기 --------------------------------------------------------------------


func _draw() -> void:
	UiKit.paint_backdrop(self, _vp)
	if _well.size.y > 40.0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiKit.NAVY, 0.55)
		sb.set_corner_radius_all(28)
		draw_style_box(sb, _well)


func _draw_marks() -> void:
	for n: String in TouchLayout.nodes():
		var r: Rect2 = _rects[n]
		var on := n == _sel
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_corner_radius_all(int(minf(r.size.x, r.size.y) / 2.0) + 10)
		sb.set_border_width_all(6 if on else 3)
		sb.border_color = UiKit.GOLD if on else Color(1.0, 1.0, 1.0, 0.7)
		_marks.draw_style_box(sb, r.grow(10.0))
		if on:
			UiKit.text(_marks, "%d%%" % roundi(_scale_of(n) * 100.0),
					Vector2(r.get_center().x, r.position.y - 18.0), 26, UiKit.WHITE, true, 1)


# --- 입력 ----------------------------------------------------------------------
# 덱의 실제 버튼·⏸은 _input()으로 터치를 받으므로, 카드 밖 입력은 여기서 먼저 다 먹는다.


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_finish(false)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()  # 실제 버튼(TouchButton) 이 받지 않게
		return
	if not event is InputEventMouse:
		return
	var p := (event as InputEventMouse).position / _k
	if _drag == "" and Rect2(_card.position, _card.size).has_point(p):
		return  # 카드 안 버튼(Button)은 GUI 가 받는다
	get_viewport().set_input_as_handled()
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_press(p)
		else:
			_drag = ""
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _drag != "":
		_move(p)


func _press(p: Vector2) -> void:
	_drag = ""
	for n: String in TouchLayout.nodes():
		if (_rects[n] as Rect2).grow(16.0).has_point(p):
			_drag = n
			break
	if _drag == "":
		return
	if _sel != _drag:
		Sfx.play("click")
	_sel = _drag
	_grab = p - (_rects[_drag] as Rect2).position
	_sync()


func _move(p: Vector2) -> void:
	var cur: Rect2 = _rects[_drag]
	var want := _area_fit(Rect2(p - _grab, cur.size))
	# 겹치면 한 축씩 따로 시도해 벽을 따라 미끄러지게 한다.
	for cand: Rect2 in [want, Rect2(Vector2(want.position.x, cur.position.y), cur.size),
			Rect2(Vector2(cur.position.x, want.position.y), cur.size)]:
		if not _hits_other(_drag, cand):
			_rects[_drag] = cand
			_moved = true
			_sync()
			return
	_say_overlap()


func _rescale(d: float) -> void:
	Sfx.play("click")
	var s := clampf(snappedf(_scale_of(_sel) + d, 0.01), TouchLayout.SCALE_MIN, TouchLayout.SCALE_MAX)
	var r: Rect2 = _rects[_sel]
	var sz := TouchLayout.base_size(_sel) * s
	var cand := _area_fit(Rect2(r.get_center() - sz / 2.0, sz))
	if _hits_other(_sel, cand):
		_say_overlap()
		return
	_rects[_sel] = cand
	_moved = true
	_sync()


func _reset() -> void:
	Sfx.play("click")
	for n: String in TouchLayout.nodes():
		_rects[n] = TouchLayout.default_rect(n, _vp, _safe)
	_moved = true
	_sync()


func _finish(save: bool) -> void:
	Sfx.play("click")
	var changed := false
	if save:
		var lay := {}
		var same := true
		for n: String in TouchLayout.nodes():
			var r: Rect2 = _rects[n]
			var d := TouchLayout.default_rect(n, _vp, _safe)
			if r.position.distance_to(d.position) > 1.0 or absf(r.size.x - d.size.x) > 1.0:
				same = false
			lay[n] = TouchLayout.encode(n, r, _vp, _safe)
		if same:
			lay = {}  # 기본 자리면 비워 둔다 — 화면 비율이 바뀌어도 기본 배치 규칙을 그대로 탄다
		changed = lay != GameState.touch_layout
		GameState.touch_layout = lay
		GameState.save_game()
	done.emit(changed)
	queue_free()


func _process(delta: float) -> void:
	if _warn_t > 0.0:
		_warn_t -= delta
		if _warn_t <= 0.0:
			_warn.text = ""


# --- 도우미 --------------------------------------------------------------------


func _scale_of(n: String) -> float:
	return (_rects[n] as Rect2).size.x / TouchLayout.base_size(n).x


func _area_fit(r: Rect2) -> Rect2:
	return TouchLayout.fit(r, TouchLayout.deck_rect(_vp, _safe))


## 다른 버튼과 겹치는가 — 원형 버튼은 원, 이동 패드는 둥근 알약(사각으로 본다).
func _hits_other(n: String, r: Rect2) -> bool:
	for o: String in TouchLayout.nodes():
		if o != n and _shapes_hit(n, r, o, _rects[o]):
			return true
	return false


func _shapes_hit(a: String, ra: Rect2, b: String, rb: Rect2) -> bool:
	const GAP := 6.0
	var a_round := a != "MovePad"
	var b_round := b != "MovePad"
	if a_round and b_round:
		return ra.get_center().distance_to(rb.get_center()) < (ra.size.x + rb.size.x) / 2.0 + GAP
	if not a_round and not b_round:
		return ra.grow(GAP).intersects(rb)
	var circ := ra if a_round else rb
	var box := rb if a_round else ra
	var c := circ.get_center()
	var q := Vector2(clampf(c.x, box.position.x, box.end.x), clampf(c.y, box.position.y, box.end.y))
	return q.distance_to(c) < circ.size.x / 2.0 + GAP


func _say_overlap() -> void:
	_warn.text = tr("TL_OVERLAP")
	_warn_t = 1.6


func _sync() -> void:
	for n: String in TouchLayout.nodes():
		var c: Control = _nodes[n]
		var r: Rect2 = _rects[n]
		c.position = r.position
		c.size = r.size
		c.queue_redraw()
	_sel_lbl.text = tr(NAMES[_sel])
	_size_lbl.text = "%s %d%%" % [tr("TL_SIZE"), roundi(_scale_of(_sel) * 100.0)]
	_marks.queue_redraw()
	queue_redraw()
