extends Node
var mobile := false
var tag := "PC"
var out := "user://sky_check/"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	mobile = "--mobile" in OS.get_cmdline_user_args()
	var win := get_window()
	if mobile:
		tag = "Mobile"
		win.content_scale_size = Vector2i(1080,1920)
		win.size = Vector2i(540,960)
	else:
		win.content_scale_size = Vector2i(1920,1080)
		win.size = Vector2i(960,540)
	TranslationServer.set_locale("ko")
	await get_tree().process_frame
	var path := "res://mobile/ui/title_mobile.tscn" if mobile else "res://core/scenes/title.tscn"
	var title = load(path).instantiate()
	add_child(title)
	await get_tree().process_frame
	var race = title._sky_race
	race.paused = true
	var rows := FileAccess.open(out.path_join(tag + "_course.csv"),FileAccess.WRITE)
	for frame in 1860:
		var sec := float(frame)/60
		race.set_time(sec)
		var row := PackedStringArray([str(frame),str(race.origin)])
		for sprite in race._sprites:
			var at: Vector2 = race.base.affine_inverse()*sprite.position
			row.append(str(at.x))
			row.append(str(at.y+1.7))
		rows.store_csv_line(row)
	rows.close()
	for t: float in [0.0,3.44,15.0,30.4]:
		race.phase = 1.4*t
		race.set_time(t)
		await snap(str(t))
	race.paused = false
	var press: InputEvent
	if mobile:
		press = InputEventScreenTouch.new()
		press.position = Vector2(540,960)
	else:
		press = InputEventKey.new()
		press.keycode = KEY_SPACE
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(1.2).timeout
	print(tag, " MENU ",not title._splash)
	await snap("menu")
	assert(not title._splash)
	var loader := preload("res://core/scripts/sky_race.gd").new()
	loader.loading_path = title.main_scene
	loader.paused = true
	title.add_child(loader)
	loader.paused = false
	loader._process(0.3)
	loader.paused = true
	loader.transition = 0.5
	loader.load_time = 1.9
	loader._wipe.queue_redraw()
	await snap("loading")
	loader.queue_free()
	title.queue_free()
	await get_tree().process_frame
	var state := preload("res://core/scripts/sky_cat.gd").new()
	for i in 6:
		for n in [63.0,115.0,116.0,191.0,192.0,220.0]:
			state.reset(0)
			state.sample(1.0/60,0,64,false,false,-5,0,0,1,false)
			state.sample(1.0/60,n,64,false,true,900,0,0,1,false)
			assert((state.face.eye_scale>1)==(n>=115.2))
			state.sample(1.0/60,n,64,true,false,900,0,0,1,false)
			assert((state.face.closed_y>0)==(n>=192))
	print(tag," EYES PASS")
	GameState.mode = GameState.MODE_ENDLESS
	var main = load("res://mobile/ui/main_mobile.tscn" if mobile else "res://core/scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	var board = main.get_node("Board")
	var player = board.player
	print(tag," GAME ",player.position," ",player.alive)
	await snap("game")
	Input.action_press("jump")
	await get_tree().create_timer(0.08).timeout
	Input.action_release("jump")
	Input.action_press("soft_drop")
	await get_tree().create_timer(0.4).timeout
	await snap("jump")
	Input.action_release("soft_drop")
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit()

func snap(label: String) -> void:
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(tag+label+".png"))
	print(tag, " SHOT ",label)
