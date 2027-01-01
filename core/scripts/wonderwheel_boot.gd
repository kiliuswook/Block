extends Control
## 앱을 켤 때 원더휠 스플래시 — '내 아이의 MBTI' 앱(Apps/MyChildTemperament, lib/ui/intro.dart)과 같은 모습.
## 흰 바탕에 원더휠 CI 영상(WONDERWHEEL_CI_FINAL_V33 밝은 판, 5초, 소리 없음)을 화면에 맞춰 재생한다.
## 영상은 휴대폰 세로(9:16) 하나만 쓴다. 태블릿처럼 넓은 화면에서는 좌우가 흰 바탕으로 남는다(영상 바탕도 흰색).
## 영상을 못 열거나 3초 안에 시작하지 못하면 로고 그림을 1.8초 보여 준다.
## 모바일 앱은 타이틀 첫 프레임을 준비한 뒤에만 건너뛰기를 허용한다.

const NEXT_SCENE := "res://core/scenes/boot.tscn"
const VIDEO := "res://shared/assets/video/wonderwheel_portrait.ogv"
const LOGO := "res://shared/assets/video/wonderwheel_logo.png"

var _player: VideoStreamPlayer
var _box: AspectRatioContainer
var _video_on := false
var _fallback := false
var _armed := false
var _done := false


func _ready() -> void:
	if preload("res://platform/crazy_games.gd").on():  # CrazyGames: 원더휠 스플래시 없이 바로 (docs/systems/crazygames.md)
		_done = true
		get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)
		return
	# The web shell can play the same ident concurrently with engine initialization.
	if OS.has_feature("web") and JavaScriptBridge.eval("window.catBoot?.browserIntro?.() === true",true):
		_done = true
		# Yield to the browser between mounting the pack and building the title.
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree():
			return
		get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)
		return
	var boot := preload("res://core/scripts/boot.gd")
	if not OS.has_feature("web") and boot.title_path().begins_with("res://mobile/"):
		if not OS.has_feature("mobile"):
			boot.apply_mobile_dev_window(get_window())
		var overlay: CanvasLayer = load("res://mobile/ui/brand_start.gd").new()
		get_tree().root.add_child.call_deferred(overlay)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	get_tree().create_timer(0.2).timeout.connect(_arm_skip)
	get_tree().create_timer(3.0).timeout.connect(_to_logo)
	_open.call_deferred()


func _arm_skip() -> void:
	if _done:
		return
	_armed = true
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.catBoot?.arm()",true)


func _open() -> void:
	var stream := load(VIDEO) as VideoStream
	if stream == null:
		_to_logo()
		return
	_box = AspectRatioContainer.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.ratio = 720.0 / 1280.0
	_box.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_player = VideoStreamPlayer.new()
	_player.expand = true
	_player.volume = 0.0
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.stream = stream
	_player.finished.connect(_finish)
	_box.add_child(_player)
	_player.play()
	if not _player.is_playing():
		_box.queue_free()
		_to_logo()
		return
	_video_on = true


## 영상 대신 로고 그림을 잠깐 보여 주고 넘어간다
func _to_logo() -> void:
	if _done or _video_on or _fallback:
		return
	_fallback = true
	var logo := TextureRect.new()
	logo.texture = load(LOGO) as Texture2D
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.anchor_left = 0.22
	logo.anchor_right = 0.78
	logo.anchor_top = 0.3
	logo.anchor_bottom = 0.7
	logo.modulate.a = 0.0
	add_child(logo)
	create_tween().tween_property(logo, "modulate:a", 1.0, 0.6)
	get_tree().create_timer(1.8).timeout.connect(_finish)


## 화면에 손가락이 닿은 그 순간 건너뛴다(앱을 켜던 손가락이 잘못 닿는 것만 막으려고 처음 0.2초는 무시)
func _input(event: InputEvent) -> void:
	if not _armed or _done:
		return
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventKey and event.pressed and not event.echo)
	if pressed:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.catBoot?.prepare()",true)
	if _player:
		_player.stop()
	if OS.has_feature("web"):
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)

