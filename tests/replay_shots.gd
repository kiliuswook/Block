extends Node
## 인게임 리플레이 점검 — 두 모드(스테이지·무한)를 봇 입력으로 한 판 하고 기록을 base64 로
## 굴린 뒤(랭킹에 올라가는 모양 그대로), 같은 씬(main_mobile)에서 다시 틀어 캡처한다.
## 같은 시각의 실제 플레이 화면과 리플레이 화면을 나란히 놓고, 크기·되감기·끝 화면도 본다.
## 실행: godot --path . res://tests/replay_shots.tscn  → .tmp_shots/replay/*.png, 끝에 ALL TESTS PASSED
## (`-- --secs=40` 판 길이, `-- --aim` 냥이 조준 규칙 — 벽에 막혀 조준만 나간 화살표가 리플레이에도 보이는지)

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/replay"
const SHOT_AT := 9.0  # 실제 판·리플레이를 같은 시각에 찍는다

var _fail := 0
var _rng := RandomNumberGenerator.new()
var _aim := false
var _aim_live := 0  # 실제 판에서 조준이 냥이보다 앞선 프레임 수


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_rng.seed = 7
	var secs := 22.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.substr(7))
	await _fit(Vector2i(1080, 1920))
	_aim = "--aim" in OS.get_cmdline_user_args()
	GameState.rules = GameState.RULES_AIM if _aim else GameState.RULES_TURN
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	for m: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		await _one(m, secs)
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _one(m: int, secs: float) -> void:
	var tag := ("aim_" if _aim else "") + ("classic" if m == GameState.MODE_CLASSIC else "endless")
	GameState.mode = m
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	var board: EscapeBoard = inst.get_node("Board")
	var live := Image.new()
	var t := 0.0
	var next_act := 0.4
	var t0 := Time.get_ticks_msec()
	while t < secs and board.playing:
		await get_tree().process_frame
		t = (Time.get_ticks_msec() - t0) / 1000.0
		# 기록 줄 수로 잰다 (봇이 기다리는 프레임도 판 시간이다)
		if live.is_empty() and board.rec_frames.size() / EscapeBoard.REC_STRIDE * EscapeBoard.REC_STEP >= SHOT_AT:
			live = _shot("%s_live" % tag)
		if t < next_act:
			continue
		next_act = t + 0.35
		await _bot(board)
	var rep: Dictionary = board.rec_export()
	var b64 := Replays.encode(rep, 10000000)
	print("[%s] frames=%d fx=%d events=%d b64=%d (cap %d)" % [tag,
			(rep.frames as PackedInt32Array).size() / EscapeBoard.REC_STRIDE,
			(rep.fx as Array).size(), (rep.events as Array).size(), b64.length(), Cloud.REPLAY_MAX])
	var sizes: Array[int] = []
	for lvl in range(1, Replays.SLIM_LEVELS + 1):
		var sd := Replays.slim(rep, lvl)
		sizes.append(Marshalls.raw_to_base64(var_to_bytes(sd).compress(FileAccess.COMPRESSION_GZIP)).length())
	print("   slim 1..%d: %s" % [Replays.SLIM_LEVELS, sizes])
	# 짧은 판은 머리(규칙·메타) 몫이 커서 덜 준다 — 30초 넘는 판만 절반 아래를 본다.
	var n_rows := (rep.frames as PackedInt32Array).size() / EscapeBoard.REC_STRIDE
	_check(sizes[-1] < b64.length() / (2.0 if n_rows >= 300 else 1.25),
			"%s: slimmest is much smaller" % tag)
	if "--slim" in OS.get_cmdline_user_args():
		b64 = Replays.encode(rep, sizes[-1])  # 가장 작은 단계로 담겨 재생되는지
	_check(b64 != "", "%s: encodes" % tag)
	var dec := Replays.decode(b64)
	_check(not dec.is_empty(), "%s: decodes" % tag)
	inst.queue_free()
	await _frames(4)
	if "--live-only" in OS.get_cmdline_user_args():
		return
	# 랭킹에서 연 것과 같은 길: 보류 기록 → main_mobile
	Replays._pending = Replays.normalize(dec)
	Replays._pending_head = "테스트냥  ·  %s" % ("LV 3" if m == GameState.MODE_CLASSIC else "12층")
	var view: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(view)
	await _frames(2)
	var drv: Node = view.replay_driver
	_check(view.replaying and drv != null, "%s: replay mode on" % tag)
	_check(not (view.get_node("TouchControls/JumpButton") as Control).visible, "%s: touch hidden" % tag)
	drv.speed = 2.0
	var aim_rep := 0
	var aim_shot := false
	while drv.t < SHOT_AT and not drv.done:
		await get_tree().process_frame
		var vb: EscapeBoard = view.board
		if vb.aim and vb.block_turn() and vb.aim_off != 0:
			aim_rep += 1
			if not aim_shot:
				aim_shot = true
				_shot("%s_aim_arrow" % tag)
	if _aim:
		print("   aim frames live=%d replay=%d" % [_aim_live, aim_rep])
		_check(view.board.aim, "%s: replay keeps aim rule" % tag)
		_check(_aim_live == 0 or aim_rep > 0, "%s: aim arrows replay" % tag)
	_aim_live = 0
	drv.running = false
	view.replay_bar._sync()
	await _frames(3)
	var rp := _shot("%s_replay" % tag)
	if not live.is_empty():
		_pair(live, rp, "%s_pair" % tag)
	drv.seek_ratio(0.3)
	await _frames(3)
	_check(absf(drv.progress() - 0.3) < 0.05, "%s: seek" % tag)
	_shot("%s_seek" % tag)
	drv.running = true
	drv.speed = 4.0
	view.replay_bar._sync()
	var guard := 0.0
	while not drv.done and guard < 60.0:
		guard += get_process_delta_time()
		await get_tree().process_frame
	_check(drv.done, "%s: plays to the end" % tag)
	await _frames(3)
	_shot("%s_end" % tag)
	view.queue_free()
	await _frames(4)
	Sfx.live_mute = false


## 차례에 맞게 한 손: 블록 차례 = 옮기고 가끔 돌린 뒤 놓기, 냥이 차례 = 걷다가 점프.
func _bot(board: EscapeBoard) -> void:
	if board.aim and board.block_turn():
		# 조준 차례: 한쪽으로 오래 눌러 벽에 막힌 뒤 조준만 더 나가게 한다
		var d := "move_left" if _rng.randf() < 0.5 else "move_right"
		Input.action_press(d)
		for i in _rng.randi_range(40, 90):
			await get_tree().process_frame
			if board.block_turn() and board.aim_off != 0 					and board.rec_frames.size() / EscapeBoard.REC_STRIDE * EscapeBoard.REC_STEP < SHOT_AT - 0.5:
				_aim_live += 1
		Input.action_release(d)
		await _tap("soft_drop")
	elif board.block_turn():
		var dir := "move_left" if _rng.randf() < 0.5 else "move_right"
		for i in _rng.randi_range(0, 3):
			await _tap(dir)
		if _rng.randf() < 0.4:
			await _tap("rotate_cw")
		await _tap("soft_drop")
	else:
		var dir := "move_left" if _rng.randf() < 0.5 else "move_right"
		Input.action_press(dir)
		if _rng.randf() < 0.7:
			await _tap("jump")
		await _frames(8)
		Input.action_release(dir)


func _tap(a: String) -> void:
	Input.action_press(a)
	await _frames(2)
	Input.action_release(a)
	await _frames(2)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fail += 1


func _pair(a: Image, b: Image, name: String) -> void:
	var s := a.get_size()
	var img := Image.create(s.x * 2 + 20, s.y, false, a.get_format())
	img.fill(Color.BLACK)
	img.blit_rect(a, Rect2i(Vector2i.ZERO, s), Vector2i.ZERO)
	img.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(s.x + 20, 0))
	img.save_png("%s/%s.png" % [OUT, name])


func _shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])
	return img


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
