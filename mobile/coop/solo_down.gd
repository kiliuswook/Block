extends Control
## 싱글 무한모드 쓰러짐 창 — 쓰러졌다는 것과 까닭을 보여 주고, [부활하기](광고, VIP 는 무료)로 이어 한다.
## 한 판에 한 번 (2026-12-20 원더 "사망후 한번 부활을 할수있어 · 광고를 보고 부활. VIP는 무료", docs/systems/solo_endless.md 1.2절).
## 광고·부활은 coop_main 과 Bm 이 맡고 여기는 화면만 그린다. (class_name 없음 — preload)

signal revive_pressed
signal quit_pressed

const UiKit := preload("res://core/scripts/ui_kit.gd")
const BmUi := preload("res://core/scripts/bm_ui.gd")

## 쓰러진 까닭(coop_board.down_why) → 글. 모르는 까닭은 깔림.
const WHY := {"crush": "SOLO_DOWN_CRUSH", "lava": "SOLO_DOWN_LAVA", "wipe": "SOLO_DOWN_TOP",
		"jam": "SOLO_DOWN_JAM", "bomb": "SOLO_DOWN_BOMB", "spike": "SOLO_DOWN_SPIKE",
		"bolt": "SOLO_DOWN_BOLT", "fire": "SOLO_DOWN_FIRE"}
const GHOST := 220.0  # 유령 냥이 그림 크기
const BTN_AIR := 26.0  # 글 ↔ 버튼 (docs/art/ui_spacing.md 2절)

var revive_btn: Button
var quit_btn: Button
var _panel: PanelContainer
var _why: Label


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
	_panel.custom_minimum_size = Vector2(minf(900.0, get_viewport_rect().size.x - 140.0), 0.0)
	var box := UiKit.card_box(UiKit.WHITE, 28)
	box.content_margin_left = 40.0
	box.content_margin_right = 40.0
	box.content_margin_top = 44.0
	box.content_margin_bottom = 44.0
	_panel.add_theme_stylebox_override("panel", box)
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	_panel.add_child(v)
	var title := Label.new()
	title.text = tr("POP_DEAD_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	UiKit.label(title, 50, UiKit.BROWN, true)
	v.add_child(title)
	var ghost := Control.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.custom_minimum_size = Vector2(0.0, GHOST)
	ghost.draw.connect(func() -> void:
		UiKit.draw_tex(ghost, "ghost_cat.png", Rect2((ghost.size.x - GHOST) / 2.0, 0.0, GHOST, GHOST)))
	v.add_child(ghost)
	_why = Label.new()
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.label(_why, 34, UiKit.TEXT, true)
	v.add_child(_why)
	var once := Label.new()
	once.text = tr("REVIVE_DESC")
	once.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	once.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.label(once, 28, UiKit.MUTED, true)
	v.add_child(once)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size = Vector2(0.0, BTN_AIR - 18.0)
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	quit_btn = _button("REVIVE_NO", 1.0)
	UiKit.btn_card(quit_btn, UiKit.GRAY_DEEP, 32)
	quit_btn.pressed.connect(func() -> void: _pick(quit_pressed))
	row.add_child(quit_btn)
	revive_btn = BmUi.ad_button(36)
	revive_btn.custom_minimum_size = Vector2(0.0, 104.0)
	revive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	revive_btn.size_flags_stretch_ratio = 1.7
	revive_btn.pressed.connect(func() -> void:
		if not visible or Bm.busy:
			return
		Sfx.play("click")
		revive_pressed.emit())  # 광고를 보는 동안 창은 그대로 — 끝나면 coop_main 이 close()
	row.add_child(revive_btn)
	Bm.changed.connect(_refresh)


func _button(key: String, ratio: float) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, 104.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = ratio
	return b


func _pick(sig: Signal) -> void:
	if not visible or Bm.busy:
		return
	Sfx.play("click")
	visible = false
	sig.emit()


func _refresh() -> void:
	if not is_instance_valid(revive_btn):
		return
	var vip := Bm.vip_on()
	BmUi.set_ad_button(revive_btn, tr("REVIVE_VIP" if vip else "REVIVE_YES"), "", "",
			BmUi.READY if Bm.ad_ready(Bm.REVIVE) else BmUi.WAIT, not vip)
	quit_btn.disabled = Bm.busy


func close() -> void:
	visible = false


func open(why: String) -> void:
	_why.text = tr(str(WHY.get(why, WHY.crush)))
	_refresh()
	visible = true
	_panel.modulate.a = 0.0
	await get_tree().process_frame
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)
