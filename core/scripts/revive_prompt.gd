extends Control
## 부활 창 — 스테이지·무한의 계단에서 쓰러지면 결과창보다 먼저 한 번 뜬다 (docs/systems/bm.md 2.1절).
## [부활하기](광고 보고, VIP는 광고 없이) · [그만하기]. 남은 시간이 다 되면 그만하기로 넘어간다.
## 판정·광고는 main.gd 와 Bm 이 맡고, 여기는 화면만 그린다.
## (class_name 없음 — preload)

signal accepted
signal declined

const UiKit := preload("res://core/scripts/ui_kit.gd")
const BmUi := preload("res://core/scripts/bm_ui.gd")

const WAIT := 6.0  # 고를 시간(초) — 다 되면 그만하기

var _panel: PanelContainer
var _btn: Button
var _no: Button
var _bar: Control
var _left := 0.0
var _done := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = UiKit.DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760.0, 0.0)
	var box := UiKit.card_box(UiKit.WHITE, 28)
	box.content_margin_left = 40.0
	box.content_margin_right = 40.0
	box.content_margin_top = 40.0
	box.content_margin_bottom = 34.0
	_panel.add_theme_stylebox_override("panel", box)
	center.add_child(_panel)
	var vp := get_viewport_rect().size
	if vp.y > vp.x:  # 세로 화면은 결과창처럼 카드를 통째로 키운다
		var k := minf((vp.x - 64.0) / 760.0, 1.3)
		center.scale = Vector2(k, k)
		center.resized.connect(func() -> void: center.pivot_offset = center.size / 2.0)
		center.pivot_offset = center.size / 2.0
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 16)
	_panel.add_child(v)
	var title := Label.new()
	title.text = tr("REVIVE_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	UiKit.label(title, 44, UiKit.BROWN, true)
	v.add_child(title)
	var face := Control.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.custom_minimum_size = Vector2(200.0, 200.0)
	face.draw.connect(func() -> void:
		if UiKit.tex("ghost_cat.png") != null:  # 결과창과 같은 유령 냥이
			UiKit.draw_tex(face, "ghost_cat.png",
					Rect2((face.size.x - 200.0) / 2.0, 0.0, 200.0, 200.0)))
	v.add_child(face)
	var sub := Label.new()
	sub.text = tr("REVIVE_DESC")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.label(sub, 26, UiKit.MUTED, true)
	v.add_child(sub)
	# 남은 시간 막대
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(0.0, 18.0)
	_bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, _bar.size)
		UiKit.round_rect(_bar, r, UiKit.PANEL_LINE, 9)
		var k := clampf(_left / WAIT, 0.0, 1.0)
		if k > 0.02:
			UiKit.round_rect(_bar, Rect2(0.0, 0.0, r.size.x * k, r.size.y), UiKit.YELLOW_DEEP, 9))
	v.add_child(_bar)
	_stud_gap(v)
	_btn = BmUi.ad_button(34)
	_btn.custom_minimum_size = Vector2(0.0, 96.0)
	_btn.pressed.connect(func() -> void:
		if _done:
			return
		Sfx.play("click")
		accepted.emit())
	v.add_child(_btn)
	_stud_gap(v)
	_no = Button.new()
	_no.text = tr("REVIVE_NO")
	_no.clip_text = true
	_no.focus_mode = Control.FOCUS_NONE
	_no.custom_minimum_size = Vector2(0.0, 110.0)  # 2026-12-25 70 → 110 (화면 91 → 120 px, UI/UX 점검)
	UiKit.btn_card(_no, UiKit.GRAY_DEEP, 28)
	_no.pressed.connect(func() -> void:
		Sfx.play("click")
		_decline())
	v.add_child(_no)
	Bm.changed.connect(_refresh)
	set_process(false)


## 블록 스킨: 버튼 윗변 돌기가 위 줄(시간 막대·앞 버튼)에 박히지 않게 틈을 더 둔다 (2026-12-04).
func _stud_gap(v: VBoxContainer) -> void:
	if not (UiKit.jelly_on() and UiKit.skin_opt("studs")):
		return
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(0.0, 14.0)
	v.add_child(gap)


func open() -> void:
	_left = WAIT
	_done = false
	_refresh()
	visible = true
	set_process(true)
	_panel.modulate.a = 0.0
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


func close() -> void:
	_done = true
	visible = false
	set_process(false)


func is_open() -> bool:
	return visible and not _done


func _process(delta: float) -> void:
	if _done or Bm.busy:
		return  # 광고를 보는 동안에는 시간이 가지 않는다
	_left -= delta
	_bar.queue_redraw()
	if _left <= 0.0:
		_decline()


func _decline() -> void:
	if _done or Bm.busy:
		return
	_done = true
	declined.emit()


func _refresh() -> void:
	if not is_instance_valid(_btn):
		return
	var vip := Bm.vip_on()
	BmUi.set_ad_button(_btn, tr("REVIVE_VIP" if vip else "REVIVE_YES"), "", "",
			BmUi.READY if Bm.ad_ready(Bm.REVIVE) else BmUi.WAIT, not vip)
	_no.disabled = Bm.busy
