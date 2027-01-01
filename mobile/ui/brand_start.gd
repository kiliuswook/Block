extends CanvasLayer
## Root overlay survives both the boot router and the first title frame.
const Boot := preload("res://core/scripts/boot.gd")
const VIDEO := "res://shared/assets/video/wonderwheel_portrait.ogv"
const LOGO := preload("res://shared/assets/video/wonderwheel_logo.png")
const ISLAND := preload("res://mobile/ui/meadow_island.svg")
const CREAM := preload("res://shared/sky_race/cream_b1.png")
const FONT := preload("res://shared/assets/fonts/meadow_font.tres")
var movie := VideoStreamPlayer.new()
var skip := Button.new()
var progress := ProgressBar.new()
var message := Label.new()
var waiting := TextureRect.new()
var mascot := Control.new()
var ready_for_input := false
var finished := false
var closing := false
var title: PackedScene
var path := ""
var retry := false
var age := 0.0
var ready_at := 0

func _ready() -> void:
	layer = 120
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bg.add_child(logo)
	logo.anchor_left = 0.15
	logo.anchor_right = 0.85
	logo.anchor_top = 0.3
	logo.anchor_bottom = 0.7
	var box := AspectRatioContainer.new()
	bg.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.ratio = 9.0 / 16.0
	movie.expand = true
	movie.volume = 0
	box.add_child(movie)
	movie.finished.connect(_end_movie)
	bg.add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	waiting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	waiting.texture = preload("res://shared/sky_race/cloud_b1.svg")
	waiting.hide()
	waiting.add_child(mascot)
	mascot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mascot.draw.connect(func():
		var width := minf(mascot.size.x * 0.56, mascot.size.y * 0.30)
		var island := Rect2(mascot.size * 0.5 - Vector2(width * 0.5, 0), Vector2(width,width * 0.5))
		mascot.draw_texture_rect(ISLAND,island,false)
		mascot.draw_texture_rect(CREAM,Rect2(island.position + Vector2(0.08,-0.645)*width,Vector2.ONE*width*0.84),false)
	)
	waiting.resized.connect(_fit_loading)
	waiting.add_child(message)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.anchor_right = 1.0
	message.add_theme_font_override("font",FONT)
	message.add_theme_color_override("font_color",Color.WHITE)
	message.add_theme_color_override("font_shadow_color",Color("091445"))
	message.add_theme_constant_override("shadow_offset_y",4)
	message.anchor_top = 0.77
	message.anchor_bottom = 0.77
	message.text = "게임을 준비하고 있어요" if TranslationServer.get_locale().begins_with("ko") else tr("RANK_LOADING")
	waiting.add_child(progress)
	for part in ["background","fill"]:
		var bar := StyleBoxFlat.new()
		bar.set_corner_radius_all(20)
		bar.bg_color = Color("e0f2ff") if part=="background" else Color("25dfc4")
		bar.border_color = Color("091445")
		bar.set_border_width_all(4)
		progress.add_theme_stylebox_override(part,bar)
	progress.show_percentage = false
	progress.anchor_left = 0.188
	progress.anchor_right = 0.812
	progress.anchor_top = 0.824
	progress.anchor_bottom = 0.824
	_fit_loading()
	bg.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skip.offset_left = -370
	skip.offset_right = -52
	skip.offset_top = 120
	skip.offset_bottom = 240
	skip.add_theme_font_override("font",FONT)
	skip.add_theme_font_size_override("font_size", 42)
	skip.add_theme_color_override("font_color",Color("091445"))
	skip.add_theme_color_override("font_hover_color",Color("091445"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = Color("091445")
	style.set_border_width_all(6)
	style.set_corner_radius_all(60)
	style.content_margin_left = 22
	style.content_margin_right = 22
	for state in ["normal","hover","pressed","focus"]:
		skip.add_theme_stylebox_override(state,style)
	skip.hide()
	skip.pressed.connect(_press)
	if ResourceLoader.exists(VIDEO):
		movie.stream = load(VIDEO)
	if movie.stream:
		movie.play()
	if not movie.is_playing():
		_end_movie()
	_request()

func _request() -> void:
	skip.hide()
	retry = false
	progress.value = 0.0
	progress.indeterminate = true
	_show_loading()
	path = Boot.title_path()
	if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
		_failed()

func _fit_loading() -> void:
	message.add_theme_font_size_override("font_size",maxi(1,roundi(minf(waiting.size.x * 0.058, waiting.size.y * 0.03))))
	progress.offset_bottom = minf(waiting.size.x * 0.04,waiting.size.y * 0.022)
	mascot.queue_redraw()

func _show_loading() -> void:
	waiting.visible = finished
	message.visible = finished
	progress.visible = finished

func _process(delta: float) -> void:
	age += delta
	if waiting.visible:
		mascot.position.y = minf(waiting.size.x * 0.56,waiting.size.y * 0.30) * 0.0125 * (cos(TAU * age / 3.0) - 1.0)
	if not finished and age > 8.0:
		_end_movie()
	if path.is_empty():
		return
	var amount := []
	match ResourceLoader.load_threaded_get_status(path,amount):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not amount.is_empty():
				progress.indeterminate = float(amount[0]) <= 0.0
				progress.value = 95.0 * float(amount[0])
		ResourceLoader.THREAD_LOAD_LOADED:
			progress.indeterminate = true
			title = ResourceLoader.load_threaded_get(path) as PackedScene
			path = ""
			if not title:
				_failed()
				return
			# Keep the packed scene cached while the normal boot router runs.
			get_tree().scene_changed.connect(_scene_changed)
			if get_tree().change_scene_to_file("res://core/scenes/boot.tscn") != OK:
				get_tree().scene_changed.disconnect(_scene_changed)
				_failed()
		_:
			_failed()

func _scene_changed() -> void:
	if get_tree().current_scene.scene_file_path != Boot.title_path():
		return
	get_tree().scene_changed.disconnect(_scene_changed)
	await RenderingServer.frame_post_draw
	ready_at = Time.get_ticks_msec()
	ready_for_input = true
	message.hide()
	progress.hide()
	skip.text = tr("SHOP_GACHA_SKIP") + "  〉"
	skip.show()
	if finished:
		get_tree().create_timer(1.2).timeout.connect(_close)

func _end_movie() -> void:
	if finished:
		return
	finished = true
	movie.hide()
	movie.stop()
	if ready_for_input:
		var left := 1200 - (Time.get_ticks_msec() - ready_at)
		if left > 0:
			get_tree().create_timer(left / 1000.0).timeout.connect(_close)
		else:
			_close()
	else:
		_show_loading()

func _failed() -> void:
	path = ""
	_end_movie()
	message.hide()
	progress.hide()
	retry = true
	skip.text = tr("MAIL_RETRY")
	skip.show()

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			if retry:
				if (event is InputEventScreenTouch or event is InputEventMouseButton) and skip.get_global_rect().has_point(event.position):
					_request()
			elif ready_for_input:
				_close()

func _press() -> void:
	if retry:
		_request()
	elif ready_for_input:
		_close()

func _close() -> void:
	if closing:
		return
	closing = true
	movie.paused = true
	var tween := create_tween()
	tween.tween_property(get_child(0),"modulate:a",0.0,0.18)
	tween.tween_callback(queue_free)

func _exit_tree() -> void:
	if not path.is_empty() and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(path)
