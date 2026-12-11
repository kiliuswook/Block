extends CanvasLayer
## 앱을 켤 때 한 번 트는 인트로 영상 (모바일 세로). 타이틀 위에 덮여 있다가 끝나면
## 마지막 그림에서 타이틀 스플래시로 교차 페이드한다. 화면 터치·클릭·키 = 건너뛰기(짧은 페이드).
## 영상이 없거나 못 열면 start() 가 false — 타이틀이 그대로 보인다.
## docs/systems/intro.md · class_name 없음 (mobile/ 규칙)

signal done

const VideoCover := preload("res://core/scripts/video_cover.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const PATH := "res://mobile/assets/video/intro_v.ogv"
const FADE_END := 0.5  # 끝에서 타이틀로 넘어가는 교차 페이드 (영상 마지막 0.5초와 겹친다)
const FADE_SKIP := 0.25  # 건너뛸 때
const MAX_TIME := 40.0  # 30초 영상이 어떤 이유로든 안 끝나면 이때 끝낸다
const HINT_AT := 0.8  # 안내 글이 떠오르기 시작하는 시각
const HINT_IN := 0.4

var _root: Control
var _cover: Control
var _hint: Label
var _t := 0.0
var _fading := false


func start() -> bool:
	layer = 60  # 유저 HUD(5)·팝업보다 위
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color("4f9fe0")  # 영상이 첫 그림을 내기 전 한두 프레임 — 하늘색 (부트 배경과 같은 계열)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_cover = VideoCover.new()
	_root.add_child(_cover)
	if not _cover.open(PATH):
		queue_free()
		return false
	_cover.max_time = MAX_TIME
	_cover.ended.connect(func() -> void: _fade(FADE_END))
	_hint = Label.new()
	_hint.text = tr("MENU_INTRO_SKIP")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override("font", UiKit.font_bold())
	_hint.add_theme_font_size_override("font_size", UiKit.fs(30))
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_hint.add_theme_color_override("font_outline_color", Color(UiKit.INK, 0.55))
	_hint.add_theme_constant_override("outline_size", 10)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -(96.0 + ScreenFit.safe(_root).y)
	_hint.offset_bottom = _hint.offset_top + 48.0
	_hint.modulate.a = 0.0
	_root.add_child(_hint)
	return true


func _process(delta: float) -> void:
	if _cover == null:
		return
	_t += delta
	if not _fading:
		_hint.modulate.a = clampf((_t - HINT_AT) / HINT_IN, 0.0, 1.0) \
				* (0.75 + 0.25 * sin(_t * 3.0))
		# 마지막 FADE_END 초는 영상이 흐르는 채로 타이틀과 겹친다.
		var n: float = _cover.length()
		if n > 1.0 and _cover.pos() >= n - FADE_END:
			_fade(FADE_END)


## 화면 아무 데나 누르거나 키를 누르면 건너뛴다. 사라지는 동안의 입력도 아래 타이틀에 흘리지 않는다.
func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag \
			or event is InputEventMouseButton or event is InputEventKey \
			or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		_fade(FADE_SKIP)


func _fade(dur: float) -> void:
	if _fading:
		return
	_fading = true
	_hint.visible = false
	if dur <= FADE_SKIP:
		_cover.hold()  # 건너뛰기 — 지금 그림에서 멈추고 빠르게 걷힌다
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, dur)
	tw.tween_callback(func() -> void:
		done.emit()
		queue_free())
