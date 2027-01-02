extends CanvasLayer
## Root overlay survives both the boot router and the first title frame.
const Boot := preload("res://core/scripts/boot.gd")
const VIDEO := "res://shared/assets/video/wonderwheel_portrait.ogv"
const LOGO := preload("res://shared/assets/video/wonderwheel_logo.png")
const ISLAND := preload("res://mobile/ui/meadow_island.svg")
const CREAM := preload("res://shared/sky_race/cream_b1.png")
const FONT := preload("res://shared/assets/fonts/meadow_font.tres")
var movie := VideoStreamPlayer.new()
# First frame with lettering in wonderwheel_portrait.ogv (30 fps).
const WORDMARK_AT := 52.0 / 30.0
var retry_button := Button.new()
const PAW := preload("res://shared/sky_race/knead_pad.svg")
# Midpoint of the two paws, accounting for transparent margins in cream_b1.png.
const CAT_LEFT := 0.5 - 0.84 * 185.0 / 398.0
var progress := Control.new()
var percent := -1
var preparing := ""
var message := Label.new()
var waiting := TextureRect.new()
var mascot := Control.new()
const ISLAND_DELAY_MS := 200
const ISLAND_MIN_MS := 500
var island_due := 0
var island_since := -1
var title_ready := false
var finished := false
var closing := false
var title: PackedScene
var path := ""
var retry := false
var age := 0.0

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
		mascot.draw_texture_rect(CREAM,Rect2(island.position + Vector2(CAT_LEFT,-0.645)*width,Vector2.ONE*width*0.84),false)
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
	preparing = "게임을 준비하고 있어요" if TranslationServer.get_locale().begins_with("ko") else tr("RANK_LOADING")
	waiting.add_child(progress)
	progress.anchor_right = 1.0
	progress.anchor_top = 0.77
	progress.anchor_bottom = 1.0
	progress.draw.connect(_draw_progress)
	_fit_loading()
	bg.add_child(retry_button)
	retry_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	retry_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	retry_button.offset_left = -370
	retry_button.offset_right = -52
	retry_button.offset_top = 120
	retry_button.offset_bottom = 240
	retry_button.add_theme_font_override("font",FONT)
	retry_button.add_theme_font_size_override("font_size", 42)
	retry_button.add_theme_color_override("font_color",Color("091445"))
	retry_button.add_theme_color_override("font_hover_color",Color("091445"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = Color("091445")
	style.set_border_width_all(6)
	style.set_corner_radius_all(60)
	style.content_margin_left = 22
	style.content_margin_right = 22
	for state in ["normal","hover","pressed","focus"]:
		retry_button.add_theme_stylebox_override(state,style)
	retry_button.hide()
	retry_button.pressed.connect(_press)
	if ResourceLoader.exists(VIDEO):
		movie.stream = load(VIDEO)
	if movie.stream:
		movie.play()
	if not movie.is_playing():
		_end_movie()
	_request()

func _request() -> void:
	retry_button.hide()
	retry = false
	_set_progress(0.0)
	if finished and waiting.visible:
		_show_loading()
	path = Boot.title_path()
	if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
		_failed()

func _fit_loading() -> void:
	message.add_theme_font_size_override("font_size",maxi(1,roundi(minf(waiting.size.x * 0.058, waiting.size.y * 0.03))))
	progress.queue_redraw()
	mascot.queue_redraw()

func _set_progress(fraction: float) -> void:
	var next := floori(100.0 * fraction) if fraction > 0.0 and fraction < 1.0 else -1
	if next == percent and not message.text.is_empty():
		return
	percent = next
	message.text = preparing if percent < 0 else preparing + "　%d%%" % percent
	progress.queue_redraw()

func _draw_progress() -> void:
	var unit := minf(waiting.size.x / 360.0, waiting.size.y / 640.0)
	var center := Vector2(progress.size.x * 0.5, 52.0 * unit)
	if percent < 0:
		for i in 3:
			var phase := fposmod(age - i * 0.21, 1.65) / 1.65
			var pulse := smoothstep(0.0, 0.26, phase) - smoothstep(0.26, 0.54, phase)
			var pos := center + Vector2((i - 1) * 36, -3 * pulse) * unit
			var tint := Color.WHITE.lerp(Color("ffe22b"),pulse)
			tint.a = 0.46 + 0.54 * pulse
			# Use the coral pad as a mask for the white and yellow beats.
			progress.draw_texture_rect(PAW,Rect2(pos - Vector2.ONE * 11 * unit,Vector2.ONE * 22 * unit),false,tint / Color("fe856d"))
		return
	var radius := waiting.size.x * 0.39 - 13.5 * unit
	var left := center - Vector2.RIGHT * radius
	var right := center + Vector2.RIGHT * radius
	var tip := left.lerp(right,percent / 100.0)
	var shadow := Vector2.DOWN * 3 * unit
	_pill(left + shadow,right + shadow,27 * unit,Color("021035"))
	_pill(left,right,27 * unit,Color("061342"))
	_pill(left,right,21 * unit,Color.WHITE)
	_pill(left,right,15 * unit,Color("e3efff"))
	_pill(left,tip,15 * unit,Color("ffad15"))
	_pill(left - shadow * 0.5,tip,12 * unit,Color("ffe228"))
	_pill(left - shadow,tip - shadow,4 * unit,Color("fff590"))
	progress.draw_circle(tip,16 * unit,Color("081440"),true,-1,true)
	progress.draw_circle(tip,14 * unit,Color.WHITE,true,-1,true)
	progress.draw_texture_rect(PAW,Rect2(tip - Vector2.ONE * 10 * unit,Vector2.ONE * 20 * unit),false)

func _pill(a: Vector2,b: Vector2,width: float,color: Color) -> void:
	progress.draw_line(a,b,color,width,true)
	for point in [a,b]:
		progress.draw_circle(point,width * 0.5,color,true,-1,true)

func _show_loading() -> void:
	island_since = Time.get_ticks_msec()
	waiting.visible = finished
	message.visible = finished
	progress.visible = finished

func _process(delta: float) -> void:
	age += delta
	if finished and not title_ready and not waiting.visible and Time.get_ticks_msec() >= island_due:
		_show_loading()
	if waiting.visible:
		if percent < 0:
			progress.queue_redraw()
		mascot.position.y = minf(waiting.size.x * 0.56,waiting.size.y * 0.30) * 0.0125 * (cos(TAU * age / 3.0) - 1.0)
	if not finished and age > 8.0:
		_end_movie()
	if path.is_empty():
		return
	var amount := []
	match ResourceLoader.load_threaded_get_status(path,amount):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var value := float(amount[0]) if not amount.is_empty() else 0.0
			_set_progress(value)
		ResourceLoader.THREAD_LOAD_LOADED:
			_set_progress(0.0)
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
	title_ready = true
	if finished:
		_close()

func _end_movie() -> void:
	if finished:
		return
	finished = true
	if title_ready:
		_close()
		return
	movie.paused = true
	island_due = Time.get_ticks_msec() + ISLAND_DELAY_MS

func _failed() -> void:
	path = ""
	_end_movie()
	_show_loading()
	message.hide()
	progress.hide()
	retry = true
	retry_button.text = tr("MAIL_RETRY")
	retry_button.show()

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if event.is_pressed() and not event.is_echo():
			if retry:
				if (event is InputEventScreenTouch or event is InputEventMouseButton) and retry_button.get_global_rect().has_point(event.position):
					_request()
			elif not finished and movie.stream_position >= WORDMARK_AT:
				_end_movie()

func _press() -> void:
	if retry:
		_request()

func _close() -> void:
	if closing:
		return
	closing = true
	movie.paused = true
	var tween := create_tween()
	if waiting.visible:
		var remaining := island_since + ISLAND_MIN_MS - Time.get_ticks_msec()
		if remaining > 0:
			tween.tween_interval(remaining / 1000.0)
		tween.tween_property(mascot,"modulate:a",0.0,0.1)
		tween.parallel().tween_property(message,"modulate:a",0.0,0.1)
		tween.parallel().tween_property(progress,"modulate:a",0.0,0.1)
	tween.tween_property(get_child(0),"modulate:a",0.0,0.18)
	tween.tween_callback(queue_free)

func _exit_tree() -> void:
	if not path.is_empty() and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(path)
