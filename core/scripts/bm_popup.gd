extends Control
## 모바일 BM 팝업의 껍데기 — 딤 + 흰 카드 + 갈색 제목 + ✕. 충전 팝업·확률 팝업이 이어받는다.
## PC 크기로 짓고 세로 화면에서는 통째로 키운다. (class_name 없이 경로로 extends)

const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const UiMotion := preload("res://core/scripts/ui_motion.gd")

const SCALE_MAX := 1.45

var _card: Panel
var _head: Label
var _body: Control  # 카드 안쪽 (좌우 40, 위 110 여백) — 내용은 자식이 짓는다
var _up := false  # 세로 화면
var _dim: Button
var _closing := false  # 닫힘 연출 중 (두 번 닫지 않게)
var _close_btn: Button  # 위 오른쪽 ✕ (닫을 수 없는 창은 숨긴다 — 업데이트 강제 창)


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := ScreenFit.ui_size(self)
	_up = vp.y > vp.x
	var sz := _card_size()
	var dim := Button.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.DIM
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, sb)
	dim.pressed.connect(close)
	add_child(dim)
	_dim = dim
	_card = Panel.new()
	_card.size = sz
	_card.pivot_offset = sz / 2.0
	_card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 20))
	var sa := ScreenFit.safe(self)
	_card.position = Vector2((vp.x - sz.x) / 2.0,
			sa.x + (vp.y - sa.x - sa.y - sz.y) / 2.0).floor()
	var k := minf((vp.x - 40.0) / sz.x, (vp.y - sa.x - sa.y - 40.0) / sz.y)
	_card.scale = Vector2.ONE * minf(k, SCALE_MAX if _up else 1.0)
	add_child(_card)
	_head = Label.new()
	# 제목 줄은 ✕(오른쪽 위 64 + 여백 30) 와 겹치지 않는 가운데 폭 — 2026-12-25 0.36 → 0.62 (긴 제목이 줄었다)
	_head.position = Vector2(sz.x * 0.19, 28.0)
	_head.size = Vector2(sz.x * 0.62, 64.0)
	_head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.clip_text = true
	UiKit.label(_head, 46, UiKit.BROWN, true)
	_card.add_child(_head)
	var x := Button.new()
	# ✕ 는 모든 팝업이 같은 자리·크기: 그림 CLOSE_PX, 카드 오른쪽 30 · 위 18 (2026-12-25 UI/UX — 64 는 화면 69 px 로 작았다)
	x.size = Vector2(UiKit.CLOSE_PX, UiKit.CLOSE_PX)
	x.position = Vector2(sz.x - UiKit.CLOSE_PX - 30.0, UiKit.CLOSE_TOP)
	UiKit.btn_card(x, UiKit.GRAY_DEEP, 28)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var c := Vector2(UiKit.CLOSE_PX, UiKit.CLOSE_PX) / 2.0
		for d: Vector2 in [Vector2(16.0, 16.0), Vector2(16.0, -16.0)]:
			face.draw_line(c - d, c + d, UiKit.INK, 7.0, true))
	x.add_child(face)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 누르는 칸은 그림보다 사방 CLOSE_PAD 넓은 투명 버튼이 맡는다 (2026-12-25 UI/UX)
	var pad := UiKit.CLOSE_PAD
	var hit := Button.new()
	hit.focus_mode = Control.FOCUS_NONE
	hit.size = x.size + Vector2(pad, pad) * 2.0
	hit.position = x.position - Vector2(pad, pad)
	for st in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	x.position = Vector2(pad, pad)
	hit.add_child(x)
	hit.button_down.connect(func() -> void: x.position.y = pad + 4.0)
	hit.button_up.connect(func() -> void: x.position.y = pad)
	hit.pressed.connect(close)
	_card.add_child(hit)
	_close_btn = hit
	_body = Control.new()
	_body.position = Vector2(40.0, 110.0)
	_body.size = sz - Vector2(80.0, 140.0)
	_card.add_child(_body)


## 카드 크기 (PC 기준 px) — 자식이 정한다.
func _card_size() -> Vector2:
	return Vector2(900.0, 800.0)


func _set_title(s: String) -> void:
	_head.text = s
	var prev_k := UiKit.parent_k
	if _up and _card != null:
		UiKit.parent_k = prev_k * _card.scale.x
	var fs := UiKit.fs(UiKit.fit_size(UiKit.font_bold(), s, _head.size.x, 46))
	if _up and _card != null:
		fs = UiKit.popup_title_size(46, _card.scale.y * prev_k)  # 팝업 제목 한 크기 (TextFit 이 긴 번역을 줄인다)
	_head.add_theme_font_size_override("font_size", fs)
	UiKit.parent_k = prev_k


## 카드 키를 바꾸고 화면 가운데에 다시 앉힌다 (내용 따라 키가 다른 팝업 — 2026-12-25 UI/UX 2차).
func _resize_h(h: float) -> void:
	var vp := ScreenFit.ui_size(self)
	var sa := ScreenFit.safe(self)
	_card.size.y = h
	_card.pivot_offset = _card.size / 2.0
	_card.position.y = floorf(sa.x + (vp.y - sa.x - sa.y - h) / 2.0)


func _show() -> void:
	if get_parent() != null:
		get_parent().move_child(self, -1)
	var was := visible and not _closing
	_closing = false
	visible = true
	UiKit.lift_small(_card)  # 카드 배율로 깎인 작은 글자를 36 px 로
	if not was:
		UiMotion.pop_in(self, _card, _dim)  # 열림 연출 (docs/art/ui_motion.md)


func close() -> void:
	if not visible or _closing:
		return
	Sfx.play("click")
	_closing = true
	UiMotion.pop_out(self, _card, func() -> void:  # 닫힘 연출 0.12초 (docs/art/ui_motion.md)
		_closing = false
		visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed \
			and event.physical_keycode == KEY_ESCAPE:
		close()
	get_viewport().set_input_as_handled()  # 뒤의 타이틀 단축키로 새지 않게


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


## 본문에 그림 판 하나 (클릭은 통과).
func _plate(r: Rect2, on_draw: Callable) -> Control:
	var c := Control.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(on_draw.bind(c))
	_body.add_child(c)
	return c


func _text_label(r: Rect2, s: String, size_px: int, col: Color, bold := false,
		center := false) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = r.position
	l.size = r.size
	l.clip_text = true
	l.set_meta("tf_min", 0.6)  # 여러 줄 안내는 칸 높이에 맞춰 줄인다 (_fit_lines 와 같은 뜻)
	l.text = s
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 카드는 통째로 줄거나 커진다 — 그 배율을 알려 화면에서 5단계(36 px~)에 서게 (2026-12-25 UI/UX)
	var prev_k := UiKit.parent_k  # 상점처럼 본문을 줄여 짓는 쪽이 넣어 둔 배율에 곱한다
	if _up and _card != null:
		UiKit.parent_k = prev_k * _card.scale.x
	UiKit.label(l, _fit_lines(s, r.size, size_px, bold), col, bold)
	UiKit.parent_k = prev_k
	_body.add_child(l)
	l.size = r.size
	return l


## 여러 줄 문구가 칸에 들어가는 글자 크기 (긴 번역).
func _fit_lines(s: String, box: Vector2, size_px: int, bold: bool) -> int:
	var f := UiKit.font_bold() if bold else UiKit.font()
	while size_px > 12 and _label_h(f, s, box.x, UiKit.fs(size_px)) > box.y:  # 그릴 크기(모바일 ×1.2)로 잰다
		size_px -= 1
	return size_px


## Label 이 실제로 쓰는 높이 — 줄 수 × 폰트 높이(폴백 글꼴 포함) + 줄 사이 3.
## get_multiline_string_size 의 높이는 이보다 작아, 칸에 맞춘 줄이 clip_text 로 통째로 사라졌다 (2026-12-11).
func _label_h(f: Font, s: String, w: float, fs: int) -> float:
	var one := f.get_multiline_string_size("가", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).y
	var lines := maxi(1, roundi(f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y / maxf(1.0, one)))
	return lines * f.get_height(fs) + (lines - 1) * 3.0
