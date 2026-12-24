extends Node
## Sky Race 타이틀·로딩 확인 캡처 (docs/systems/sky_race_title.md 6절).
##   창 모드로 띄워야 PNG 가 나온다: --path . res://tests/sky_check.tscn -- [--mobile] [--out=<폴더>]
##   1. 타이틀 29.9 / 30.4 / 30.5 / 30.85 초 + 다음 바퀴 시작(31 → 0) — 덮기(cover) 켬·끔 둘 다
##   2. 시작 터치 → 메뉴 (전환 0.25 / 0.5 / 0.75 / 메뉴)
##   3. 판 불러오기: 꾹꾹이 로딩 두 바퀴(바퀴마다 발 찍힘·다 찍힘·사라짐) → 새 판 위로 걷힘 → 판
##   --win=<가로>x<세로> 로 창 크기를 바꾼다(예: PC 1280x720, 휴대폰 390x844). 파일 이름 앞에 크기가 붙는다.
##   PC 가로 화면은 비교 확인용일 뿐이다(PC 세로 정책 PLAY_PC_LANDSCAPE 는 그대로).
var mobile := false
var tag := "PC"
var out := "user://sky_check/"
var win_size := Vector2i.ZERO
const DT := 1.0 / 60.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--win="):
			var wh := arg.trim_prefix("--win=").split("x")
			win_size = Vector2i(int(wh[0]),int(wh[1]))
	DirAccess.make_dir_recursive_absolute(out)
	mobile = "--mobile" in OS.get_cmdline_user_args()
	var win := get_window()
	if mobile:
		tag = "Mobile"
		win.content_scale_size = Vector2i(1080,1920)
		win.size = Vector2i(405,720)  # 9:16 — 화면 높이가 작은 모니터에서 창이 잘려 3:4 가 되지 않게
	else:
		win.content_scale_size = Vector2i(1920,1080)
		win.size = Vector2i(960,540)
	if win_size != Vector2i.ZERO:
		win.size = win_size
		tag += "_%dx%d" % [win_size.x,win_size.y]
	TranslationServer.set_locale("ko")
	# 판 씬으로 넘어갈 때 이 확인 노드가 지워지지 않게, 바꿔치기될 current_scene 을 따로 둔다.
	var stand_in := Node.new()
	stand_in.name = "SkyCheckStandIn"
	get_tree().root.add_child.call_deferred(stand_in)
	await get_tree().process_frame
	get_tree().current_scene = stand_in
	var path := "res://mobile/ui/title_mobile.tscn" if mobile else "res://core/scenes/title.tscn"
	var title = load(path).instantiate()
	stand_in.add_child(title)
	await get_tree().process_frame
	var race = title._sky_race
	race.paused = true
	var rows := FileAccess.open(out.path_join(tag + "_course.csv"),FileAccess.WRITE)
	for frame in 1860:
		race.set_time(float(frame)/60)
		var row := PackedStringArray([str(frame),str(race.origin)])
		for sprite in race._sprites:
			var at: Vector2 = race.base.affine_inverse()*sprite.position
			row.append(str(at.x))
			row.append(str(at.y+1.7))
		rows.store_csv_line(row)
	rows.close()
	# 1. 타이틀 루프 끝 — 덮기 켬(ON) / 끔(OFF)
	for on in [1, 0]:
		race.cover = on
		var name := "_ON_" if on else "_OFF_"
		for sec: float in [29.9,30.4,30.5,30.85]:
			race.phase = 1.4*sec
			race.set_time(sec)
			await snap("title" + name + str(sec))
		# 다음 바퀴: 30.99 에서 한 프레임 넘겨 0 으로 감기는 것까지 실제 _process 로
		race.phase = 1.4*30.99
		race.set_time(30.99)
		_step(race)
		print(tag, " LOOP t=%.3f" % race.t)
		await snap("title" + name + "loop0")
	race.cover = -1
	# 0.25 / 0.29 = 첫 블록 착지 직전(그림자), 0.33 / 0.4 = 착지 직후(눌림·반동·파편·반짝임)
	for sec: float in [0.0,0.2,0.25,0.29,0.33,0.4,0.5,1.0,5.0,10.0,15.0,20.0,25.0,28.0,29.5]:
		race.phase = 1.4*sec
		race.set_time(sec)
		await snap("title_t" + str(sec))
	# 2. 시작 터치 → 메뉴
	var press: InputEvent
	if mobile:
		press = InputEventScreenTouch.new()
		press.position = Vector2(540,960)
	else:
		press = InputEventKey.new()
		press.keycode = KEY_SPACE
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	await get_tree().process_frame
	print(tag, " DISMISS transition ", race.transition)
	for stop: float in [0.25,0.5,0.75]:
		while is_instance_valid(race) and race.transition < stop - 0.0001:
			_step(race)
		await snap("menu_wipe_" + str(stop))
	while is_instance_valid(race):
		_step(race)
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	print(tag, " MENU ", not title._splash)
	await snap("menu")
	assert(not title._splash)
	# 3. 판 불러오기 (진짜 _load_game 경로) — 꾹꾹이 두 바퀴(바퀴 = 1.08/pawIn + 0.78/pawOut + pawGap = 2.0초)
	if mobile:
		Engine.set_meta("coop_setup", (load("res://mobile/coop/solo_rules.gd") as GDScript).call("setup"))
		title.set_return_kind("coop")
		title._load_game(title.COOP_SCENE)
	else:
		GameState.mode = GameState.MODE_ENDLESS
		title._load_game()
	var loader = title.get_node("GameLoading")
	loader.paused = true
	loader.min_hold = 4.0
	await get_tree().process_frame
	while loader.transition < 0.25:
		_step(loader)
	await snap("load_cover_0.25")
	for lap in 2:
		for at: float in [0.3,0.9,1.5]:
			while loader.hold_time < lap*2.0 + at:
				_step(loader)
			await snap("load_lap%d_%.1f" % [lap + 1, at])
	var guard := 0
	while not loader._leaving and guard < 2000:
		_step(loader)
		await get_tree().process_frame  # 스레드 불러오기가 끝나도록 실제 프레임도 흘린다
		guard += 1
	print(tag, " LOADED hold %.2f s, leaving %s" % [loader.hold_time, loader._leaving])
	await get_tree().process_frame
	while is_instance_valid(loader) and loader.transition < 0.75:
		_step(loader)
	await snap("load_lift_0.75")
	while is_instance_valid(loader):
		_step(loader)
		await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	var scene := get_tree().current_scene
	print(tag, " GAME scene ", scene.scene_file_path if scene else "none")
	await snap("game")
	if scene:
		scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print(tag, " DONE")
	get_tree().quit()

## 멈춰 둔 노드의 _process 를 한 프레임만 돌린다 — 두 플랫폼 캡처가 같은 프레임에서 찍히게.
func _step(node: Node) -> void:
	if not is_instance_valid(node):
		return
	node.paused = false
	node._process(DT)
	if is_instance_valid(node):
		node.paused = true

func snap(label: String) -> void:
	var want := win_size if win_size != Vector2i.ZERO else (Vector2i(405,720) if mobile else Vector2i(960,540))
	if get_window().size != want:
		get_window().size = want
	for i in 3:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(tag+"_"+label+".png"))
	print(tag, " SHOT ",label)
