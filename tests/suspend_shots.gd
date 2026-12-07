extends Node
## 일시정지 설정 카드 · 타이틀로 나가기(판 저장) · 이어하기 · 포기하기 점검 (docs/systems/run_suspend.md).
## 두 모드(스테이지·무한)를 봇 입력으로 잠깐 하고 → 일시정지 카드를 찍고 → 판을 저장한 뒤 씬을 닫고 →
## 같은 씬을 이어하기로 다시 열어 보드·블록·점수·냥이 자리가 같은지 본다. 포기하기는 결과창까지.
## 실행: godot --path . res://tests/suspend_shots.tscn -- --bm-test [--size=1080x2400]
##   → .tmp_shots/suspend/*.png, 끝에 ALL TESTS PASSED (`--bm-test` = 세이브·저장 파일을 따로 쓴다)

const RunSuspend := preload("res://core/scripts/run_suspend.gd")
const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/suspend"

var _fail := 0
var _rng := RandomNumberGenerator.new()
var _tag := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_rng.seed = 11
	var sz := Vector2i(1080, 1920)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var p := a.substr(7).split("x")
			sz = Vector2i(int(p[0]), int(p[1]))
	_tag = "%dx%d" % [sz.x, sz.y]
	_check("--bm-test" in OS.get_cmdline_user_args(), "run with -- --bm-test (sandboxed save)")
	await _fit(sz)
	GameState.rules = GameState.RULES_TURN
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	Sfx.live_mute = true
	for m: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		await _one(m)
	await _title_pop()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _one(m: int) -> void:
	var nm := ("classic" if m == GameState.MODE_CLASSIC else "endless") + "_" + _tag
	GameState.mode = m
	RunSuspend.discard(m)
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	var board: EscapeBoard = inst.get_node("Board")
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) < 12000 and board.playing:
		await _bot(board)
	_check(board.playing, "%s: still playing after bot" % nm)
	if not board.playing:
		inst.queue_free()
		await _frames(4)
		return
	# 일시정지 카드
	inst._open_pause()
	await _frames(4)
	var sp: Control = inst.settings_panel
	_check(sp.visible and board.is_paused, "%s: pause open" % nm)
	_check(sp._pause_card.visible and sp._p_exit.visible and sp._p_give_up.visible,
			"%s: card with exit + give up" % nm)
	_shot("pause_" + nm)
	# 규칙은 다음 판부터
	var old_rules := GameState.rules
	GameState.rules = GameState.RULES_CLASSIC
	_check(inst._rules_changed() and board.turn, "%s: rule change waits for next run" % nm)
	GameState.rules = old_rules
	# 포기 확인 창
	sp._ask_give_up()
	await _frames(3)
	_shot("giveup_ask_" + nm)
	if sp._ask_layer != null:
		sp._ask_layer.queue_free()
		sp._ask_layer = null
	# 저장해 두고 나가기
	var want := {
		"grid": board.grid.duplicate(), "piece": board.piece_type, "next": board.next_type,
		"pos": board.piece_pos, "rot": board.piece_rot, "score": board.run_score,
		"lines": board.total_lines, "level": board.level, "lava": board.lava_y,
		"best": board.best_height, "run": board.run_time, "rec": board.rec_frames.size(),
		"cat": board.player.position, "state": board.piece_state, "bag": board.bag.duplicate(),
		"height": inst.height,
	}
	_check(inst._suspend_save(), "%s: suspend saved" % nm)
	_check(RunSuspend.has(m), "%s: file exists" % nm)
	inst.queue_free()
	await _frames(4)
	# 타이틀이 하는 대로: 읽으면 곧바로 지운다
	var data := RunSuspend.take(m)
	_check(not data.is_empty(), "%s: take returns data" % nm)
	_check(not RunSuspend.has(m), "%s: take consumes the save" % nm)
	Engine.set_meta("resume_run", data)
	var again: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(again)
	await _frames(4)
	var b2: EscapeBoard = again.get_node("Board")
	_check(b2.grid == want.grid, "%s: grid restored (%d cells)" % [nm, want.grid.size()])
	_check(b2.piece_type == want.piece and b2.next_type == want.next and b2.piece_pos == want.pos \
			and b2.piece_rot == want.rot and b2.piece_state == want.state, "%s: piece/next restored" % nm)
	_check(b2.bag == want.bag, "%s: bag restored" % nm)
	_check(b2.run_score == want.score and GameState.score == want.score, "%s: score restored" % nm)
	_check(b2.total_lines == want.lines and b2.level == want.level, "%s: lines/level restored" % nm)
	_check(is_equal_approx(b2.lava_y, want.lava) and b2.best_height == want.best,
			"%s: lava/height restored" % nm)
	_check(b2.player.position.distance_to(want.cat) < 0.5, "%s: cat position restored" % nm)
	_check(b2.rec_frames.size() >= want.rec, "%s: replay recording carried over" % nm)
	_check(again.height == want.height, "%s: HUD height restored" % nm)
	_check(b2.is_paused and again.settings_panel.visible, "%s: resumes into pause menu" % nm)
	_shot("resume_" + nm)
	# 계속하기 → 판이 다시 흐른다
	again.settings_panel.close()
	var rt: float = b2.run_time
	await _frames(30)
	_check(not b2.is_paused and b2.run_time > rt, "%s: continues after resume" % nm)
	_shot("resumed_play_" + nm)
	# 포기하기 → 결과창, 저장 없음
	again._open_pause()
	await _frames(2)
	again._give_up()
	await get_tree().create_timer(1.2).timeout
	_check(not b2.playing, "%s: give up ends the run" % nm)
	_check(again.death_popup.visible, "%s: result popup after give up" % nm)
	_check(not RunSuspend.has(m), "%s: no save after give up" % nm)
	_shot("giveup_result_" + nm)
	again.queue_free()
	await _frames(4)


## 타이틀: 저장이 있으면 모드 카드에 `이어하기` 알약 + 누르면 묻는 창.
func _title_pop() -> void:
	var m := GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	GameState.mode = m
	add_child(inst)
	await _frames(20)
	inst._suspend_save()
	inst.queue_free()
	await _frames(4)
	var title: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	add_child(title)
	await _frames(10)
	if title.get("_splash"):
		title._set_splash(false)
	await _frames(10)
	_shot("title_tag_" + _tag)
	title._start(m)
	await _frames(6)
	_check(title._resume_pop != null and title._resume_pop.visible, "title: resume popup opens")
	_check(RunSuspend.has(m), "title: popup does not consume the save")
	_shot("title_resume_pop_" + _tag)
	RunSuspend.discard(m)
	title.queue_free()
	await _frames(4)


## 차례에 맞게 한 손 (replay_shots.gd 와 같은 봇).
func _bot(board: EscapeBoard) -> void:
	if board.block_turn():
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
	await _frames(6)


func _tap(a: String) -> void:
	Input.action_press(a)
	await _frames(2)
	Input.action_release(a)
	await _frames(2)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/m_%s.png" % [OUT, name])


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
