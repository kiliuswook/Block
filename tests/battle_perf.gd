extends Node
## 차례 전환 끊김 재기 — 대전 판(또는 솔로 턴 규칙 판)을 창으로 띄워 매 프레임 시간을 적고,
## 블록↔냥이 차례가 바뀐 프레임 둘레(앞 1 · 뒤 5 프레임)와 나머지의 최대 프레임 시간을 비교한다.
## 실행: godot --path . --rendering-driver opengl3 res://tests/battle_perf.tscn -- [--solo] [--sec=40] [--out=<파일>]
## vsync 를 끄고 잰다 (그려야 할 일이 그대로 드러나게).

const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")

var _solo := false
var _sec := 40.0
var _out := ""
var _inst: Node
var _frames: Array = []  # [ms, phase]
var _last := 0
var _t := 0.0
var _phase := -1
var _stop := 0.0  # 판이 멎어 있던(hitstop) 시간 합
var _stop_max := 0.0
var _stop_run := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--solo":
			_solo = true
		elif a.begins_with("--sec="):
			_sec = float(a.substr(6))
		elif a.begins_with("--out="):
			_out = a.substr(6)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().size = Vector2i(540, 1200)
	await get_tree().process_frame
	if _solo:
		GameState.rules = GameState.RULES_TURN
		GameState.mode = GameState.MODE_ENDLESS
		_inst = load("res://core/scenes/main.tscn").instantiate()
	else:
		Engine.set_meta("battle_setup", MATCHMAKER.offline_setup(1180, 20261205))
		_inst = load("res://mobile/battle/battle_main.tscn").instantiate()
	get_tree().root.add_child(_inst)
	get_tree().current_scene = _inst
	await get_tree().process_frame
	if not _solo:
		_inst._count = 0.0
		_inst.bhud.countdown = 0.0
		_inst.board.is_paused = false
		_inst.battle.start()
	_last = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if _inst == null or _last == 0:
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	var b: Node = _inst.board
	var ph := (1 if b.block_turn() else 0) if b.playing else -1
	_frames.append([ms, ph])
	if b.hitstop > 0.0:
		_stop += delta
		_stop_run += delta
		_stop_max = maxf(_stop_max, _stop_run)
	else:
		_stop_run = 0.0
	_t += delta
	_bot(b)
	if _t >= _sec:
		_report()
		set_process(false)
		get_tree().quit()


## 아주 단순한 손: 블록 차례에는 블록을 냥이 반대쪽 벽으로 밀고, 냥이 차례에는 가끔 뛴다.
var _held := ""
var _tap := 0.0
func _bot(b: Node) -> void:
	if _held != "":
		Input.action_release(_held)
		_held = ""
		return
	_tap -= get_process_delta_time()
	if _tap > 0.0 or not b.playing or b.player == null:
		return
	_tap = 0.12
	var cat_col := int(b.player.position.x / b.CELL)
	if b.block_turn():
		_held = "move_right" if cat_col < b.COLS / 2 else "move_left"
	elif randf() < 0.3:
		_held = "jump"
	if _held != "":
		Input.action_press(_held)


func _report() -> void:
	var near := {}
	var switches := 0
	for i in range(1, _frames.size()):
		var a: int = _frames[i - 1][1]
		var c: int = _frames[i][1]
		if a >= 0 and c >= 0 and a != c:
			switches += 1
			for k in range(i - 1, mini(i + 6, _frames.size())):
				near[k] = c
	var mx_near := 0.0
	var mx_far := 0.0
	var sum_far := 0.0
	var n_far := 0
	var spikes := []
	for i in range(10, _frames.size()):  # 첫 프레임들은 로딩
		var ms: float = _frames[i][0]
		if near.has(i):
			mx_near = maxf(mx_near, ms)
			if ms > 25.0:
				spikes.append("%d:%.1f(%s)" % [i, ms, "blk" if near[i] == 1 else "cat"])
		else:
			mx_far = maxf(mx_far, ms)
			sum_far += ms
			n_far += 1
	var s := "PERF stops=%.2fs longest_stop=%.0fms " % [_stop, _stop_max * 1000.0]
	s += "PERF %s frames=%d switches=%d avg_other=%.2fms max_other=%.1fms max_switch=%.1fms spikes=%s" % [
			"solo" if _solo else "battle", _frames.size(), switches, sum_far / maxf(n_far, 1),
			mx_far, mx_near, " ".join(spikes.slice(0, 30))]
	print(s)
	if _out != "":
		var f := FileAccess.open(_out, FileAccess.WRITE)
		f.store_string(s + "\n" + JSON.stringify(_frames))
