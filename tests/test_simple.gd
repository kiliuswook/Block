extends Node
## 간편 규칙(모바일) 회귀 테스트 — docs/systems/simple_rules.md.
## 머리 위 1초 뒤 낙하 · 움직이면 다시 세기 · 추적 상한 · 머리 받기 한 번에 깨기 · 대시 꺼짐 ·
## 낙하 키 무시 · 누르고 있으면 풍선 · 조작 방식별 덱(낙하 버튼 없음, 회전 버튼 늘 있음) ·
## 규칙을 끄면(=PC) 예전 그대로.
## 실행: godot --headless --path . res://tests/test_simple.tscn → ALL TESTS PASSED

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	# 이 파일은 회전·내리기가 있던 예전 조작(덱의 회전·낙하 버튼)을 본다 — 지금 휴대폰 조작은 test_no_spin
	GameState.no_spin_rules = false
	await _test_hover()
	await _test_move_resets()
	await _test_head_break()
	await _test_no_dash_no_drop()
	await _test_hold_float()
	await _test_old_rules()
	await _test_decks()
	await _test_no_float()
	await _test_spawn_top()
	await _test_one_at_a_time()
	await _test_pace_curve()
	await _test_warn_phase()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _board(simple := true) -> Node2D:
	GameState.mode = GameState.MODE_CLASSIC
	var board: Node2D = load("res://core/scripts/escape_board.gd").new()
	var player: Node2D = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.simple = simple
	board.start_game()
	await _frames(2)
	return board


func _drop(board: Node2D) -> void:
	board.queue_free()
	await _frames(2)


## 냥이가 가만히 있으면: 놓기 잠금(1초)과 따라잡기를 지나 1초 머문 뒤 스스로 떨어진다.
func _test_hover() -> void:
	var board := await _board()
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	var peak := 0.0
	var held := 0.0  # 놓이기 직전 블록이 나와 있던 시간 (첫 프레임의 큰 델타와 상관없이)
	while board.loose.is_empty() and t < 6.0:
		peak = maxf(peak, board.hover_k())
		held = board.track_timer
		await get_tree().process_frame
		t = (Time.get_ticks_msec() - t0) / 1000.0
	_check("hover: piece drops on its own (%.2fs out)" % held, held >= 1.95 and held <= 3.4 and t < 6.0)
	_check("hover: well before the old 5s timer", t < board._track_time() - 1.0)
	_check("hover: warning effect ran up to full (%.2f)" % peak, peak > 0.9)
	_check("hover: the dropped piece falls alone (next waits)", board.loose.size() == 1
			and (board.piece_type == "" or board.loose[0].s != board.PieceState.FALLING))
	await _drop(board)


## 냥이가 계속 움직여 블록이 따라가는 동안은 세지 않는다 — 대신 예전 추적 시간이 상한.
func _test_move_resets() -> void:
	var board := await _board()
	var p: Node2D = board.player
	var t0 := Time.get_ticks_msec()
	var t := 0.0
	var dir := 1
	var flip := 0.0
	var max_k := 0.0
	while board.loose.is_empty() and t < 8.0:
		flip += 1.0 / Engine.physics_ticks_per_second
		if flip > 0.45:
			flip = 0.0
			Input.action_release("move_right" if dir == 1 else "move_left")
			dir = -dir
		Input.action_press("move_right" if dir == 1 else "move_left")
		if not board.drop_pending():
			max_k = maxf(max_k, board.hover_k())
		await get_tree().physics_frame
		t = (Time.get_ticks_msec() - t0) / 1000.0
	Input.action_release("move_right")
	Input.action_release("move_left")
	_check("move: keeps tracking while the cat runs (%.2fs)" % t, t > 2.5)
	_check("move: old timer (+ warn time) is still the cap", t <= board._track_time() + board.DROP_DELAY + 0.3)
	_check("move: warning never filled (%.2f)" % max_k, max_k < 0.5)
	_check("move: cat actually ran", absf(p.position.x - board._spawn_point().x) > 1.0 or t > 2.5)
	await _drop(board)


## 머리로 받으면 쌓인 칸이 한 번에 깨진다(금 간 단계 없음), 쿨다운 동안은 그냥 막힌다.
func _test_head_break() -> void:
	var board := await _board()
	var p: Node2D = board.player
	board.piece_type = ""  # 떨어지는 블록은 치운다
	var col := int(p.position.x / board.CELL)
	var row := int((p.position.y - p.SIZE / 2.0) / board.CELL) - 2
	board.grid[Vector2i(col, row)] = "T"
	board.grid[Vector2i(col, row - 1)] = "T"
	var broke := false
	Input.action_press("jump")
	for i in 40:
		await get_tree().physics_frame
		if not board.grid.has(Vector2i(col, row)):
			broke = true
			break
	Input.action_release("jump")
	_check("head: one bump breaks the block", broke)
	_check("head: no crack stage left behind", not board.cracked.has(Vector2i(col, row)))
	_check("head: cooldown started", p.head_cd > 0.0)
	var before: bool = board.grid.has(Vector2i(col, row - 1))
	board.break_cell_in_rect(Rect2(), false)  # 아무 일 없음 (빈 자리)
	_check("head: block above survives during cooldown", before)
	await _drop(board)


func _test_no_dash_no_drop() -> void:
	var board := await _board()
	var p: Node2D = board.player
	for i in 2:
		Input.action_press("move_right")
		await _phys(3)
		Input.action_release("move_right")
		await _phys(3)
	_check("dash: double tap dashes (12-06 reopened)", p.dash_timer > 0.0 or p.dash_cooldown > 0.0)
	await _phys(30)
	Input.action_press("dash")
	await _phys(2)
	Input.action_release("dash")
	_check("dash: dash key dashes", p.dash_timer > 0.0 or p.dash_cooldown > 0.0)
	board.track_timer = 1.5
	board.hover_t = 0.0
	Input.action_press("soft_drop")
	await _phys(2)
	Input.action_release("soft_drop")
	_check("drop: drop key does not release the piece",
			board.piece_state == board.PieceState.TRACKING and board.loose.is_empty())
	await _drop(board)


## 공중에서 점프를 누르고 있으면(연타 없이) 부풀어 뜬다.
func _test_hold_float() -> void:
	var board := await _board()
	var p: Node2D = board.player
	board.piece_type = ""
	Input.action_press("jump")
	var floated := false
	for i in 90:
		await get_tree().physics_frame
		floated = floated or p.floating
	Input.action_release("jump")
	_check("float: holding jump floats", floated)
	await _drop(board)


## 규칙을 끄면(PC 가로가 늘 이렇다) 낙하 키·대시·두 번 쳐 깨기가 예전 그대로다.
func _test_old_rules() -> void:
	var board := await _board(false)
	var p: Node2D = board.player
	Input.action_press("dash")
	await _phys(2)
	Input.action_release("dash")
	_check("old: dash works", p.dash_timer > 0.0 or p.dash_cooldown > 0.0)
	await _phys(30)
	board.track_timer = 1.5
	Input.action_press("soft_drop")
	await _phys(2)
	Input.action_release("soft_drop")
	await _phys(2)
	_check("old: drop key releases the piece", not board.loose.is_empty())
	_check("old: no hover countdown", board.hover_k() == 0.0)
	var c := Vector2i(2, 5)
	board.grid[c] = "T"
	board.break_cell_in_rect(Rect2(Vector2(c) * board.CELL + Vector2(10, 10), Vector2(20, 20)))
	_check("old: first hit only cracks", board.grid.has(c) and board.cracked.has(c))
	await _drop(board)


## 조작 방식 다섯 가지 모두: 낙하 버튼은 숨고 입력도 꺼지며, 회전 버튼은 늘 있다.
func _test_decks() -> void:
	for k: int in range(GameState.TOUCH_MAX + 1):
		GameState.simple_rules = true
		GameState.touch_scheme = k
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(inst)
		await _frames(3)
		var tc := inst.get_node("TouchControls")
		_check("deck %d: board uses simple rules" % k, inst.get_node("Board").simple)
		var drop := tc.get_node("DropButton") as Control
		var rot := tc.get_node("RotateButton") as Control
		_check("deck %d: drop button hidden and deaf" % k,
				not drop.visible and not drop.is_processing_input())
		_check("deck %d: rotate button shown" % k, rot.visible and rot.is_processing_input())
		var g := tc.get_node_or_null("GesturePad")
		if g != null and g.visible:
			_check("deck %d: gesture knows the rule" % k, g.simple)
		inst.queue_free()
		await _frames(2)
	GameState.simple_rules = false
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var inst2: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst2)
	await _frames(3)
	_check("old rules: drop button back", (inst2.get_node("TouchControls/DropButton") as Control).visible)
	_check("old rules: board not simple", not inst2.get_node("Board").simple)
	inst2.queue_free()
	await _frames(2)
	GameState.simple_rules = true


## 모바일은 풍선 점프가 없다 — 공중에서 눌러도, 누르고 있어도 뜨지 않는다. 벽 점프는 그대로.
func _test_no_float() -> void:
	var board := await _board()
	board.no_float = true
	var p: Node2D = board.player
	board.piece_type = ""
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	var floated := false
	for i in 50:
		if i % 6 == 0:
			Input.action_press("jump")
		elif i % 6 == 2:
			Input.action_release("jump")
		await get_tree().physics_frame
		floated = floated or p.floating
	Input.action_press("jump")
	for i in 60:
		await get_tree().physics_frame
		floated = floated or p.floating
	Input.action_release("jump")
	_check("no float: mashing or holding jump never floats", not floated)
	# 벽 점프: 왼쪽 벽에 붙어 공중에서 점프
	await _phys(40)
	p.position = Vector2(p.SIZE / 2.0, p.position.y - board.CELL * 3)
	p.velocity = Vector2(0, 200)
	p.on_floor = false
	await _phys(1)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	_check("no float: wall jump still works", p.velocity.y < -300.0 or p.knockback_timer > 0.0)
	await _drop(board)
	var b2 := await _board()
	_check("no float: off by default (PC)", not b2.no_float)
	await _drop(b2)


## 세로 무한: 새 블록은 계기판 카드 바로 아래(보이는 우물 맨 위)에서 기다린다. 두 화면비.
func _test_spawn_top() -> void:
	for sz: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2400)]:
		get_tree().root.content_scale_size = sz
		await _frames(2)
		GameState.mode = GameState.MODE_ENDLESS
		GameState.touch_scheme = GameState.TOUCH_BUTTONS
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(inst)
		await _frames(30)
		var board: Node2D = inst.get_node("Board")
		# 4×4 상자의 윗변이 기준이다 — 도형 맨 윗칸을 다시 맞추지 않는다(표준 회전, 2026-12-04).
		var xf: Transform2D = board.get_global_transform_with_canvas()
		var top_y: float = (xf * (Vector2(board.piece_pos) * board.CELL)).y
		var want: float = board.portrait_top
		var cell: float = board.CELL * board.view_zoom
		_check("spawn %s: piece waits just under the HUD (top %.0f, line %.0f, cell %.0f)" % [sz, top_y, want, cell],
				top_y >= want - 2.0 and top_y <= want + cell * 1.2)
		_check("spawn %s: no float on mobile" % sz, board.no_float)
		inst.queue_free()
		await _frames(2)
	get_tree().root.content_scale_size = Vector2i(1080, 1920)
	GameState.mode = GameState.MODE_CLASSIC
	# 가로(PC)는 예전 규칙: 카메라 가운데에서 9칸 위
	var b := await _board()
	b.mode = b.Mode.ENDLESS
	_check("spawn: landscape rule unchanged when no portrait line",
			b.portrait_top == 0.0)
	await _drop(b)


## 한 번에 한 블록: 놓인 블록이 닿기 전에는 다음 블록이 없고, 닿으면 그 자리에서 나온다.
func _test_one_at_a_time() -> void:
	for mode: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		var board := await _board()
		if mode == GameState.MODE_ENDLESS:
			board.queue_free()
			await _frames(2)
			GameState.mode = GameState.MODE_ENDLESS
			board = load("res://core/scripts/escape_board.gd").new()
			var pl: Node2D = load("res://core/scripts/player.gd").new()
			pl.name = "Player"
			board.add_child(pl)
			var cam := Camera2D.new()
			cam.name = "Cam"
			board.add_child(cam)
			add_child(board)
			board.simple = true
			board.start_game()
			await _frames(2)
		var tag := "classic" if mode == GameState.MODE_CLASSIC else "endless"
		board.player.position.x = board.CELL * 0.5  # 블록이 냥이에게 떨어지지 않게 비켜 선다
		board.piece_pos.x = 5
		board.track_timer = 2.0
		board.hover_t = 2.0
		var gap_seen := false
		var spawned_at_landing := false
		var t := 0.0
		while t < 8.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			var falling := false
			for e: Dictionary in board.loose:
				falling = falling or e.s == board.PieceState.FALLING
			if falling:
				gap_seen = true
				if board.piece_type != "":
					break
			elif gap_seen:
				spawned_at_landing = board.piece_type != ""
				break
		_check("%s: no next piece while one is falling" % tag, gap_seen and board.piece_type == "" or spawned_at_landing)
		_check("%s: next piece right when it lands" % tag, spawned_at_landing)
		await _drop(board)
	# 기존 규칙(PC)은 놓는 즉시 다음 블록
	var old := await _board(false)
	old.track_timer = 2.0
	old._release_piece()
	_check("old rules: next piece at once", old.piece_type != "" and old.loose.size() == 1)
	await _drop(old)


## 박자는 낙하 시간 — 시간·높이·LEVEL로 빨라지고 하한에서 멈춘다.
func _test_pace_curve() -> void:
	var board := await _board()
	board.mode = board.Mode.ENDLESS
	board.run_time = 0.0
	var start: float = board._fall_interval()
	board.run_time = 600.0
	var later: float = board._fall_interval()
	_check("pace: endless starts at the base speed (%.2f)" % start,
			is_equal_approx(start, board.FALL_INTERVAL_BASE))
	_check("pace: endless gets faster with time (%.2f -> %.2f)" % [start, later], later < start)
	board.best_height = 100000
	board.run_time = 100000.0
	_check("pace: endless floor holds (%.2f)" % board._fall_interval(),
			board._fall_interval() >= board.FALL_INTERVAL_MIN - 0.001)
	board.mode = board.Mode.CLASSIC
	board.run_time = 0.0
	board.level = 1
	var l1: float = board._fall_interval()
	board.level = 9
	var l9: float = board._fall_interval()
	board.run_time = 300.0
	var l9t: float = board._fall_interval()
	_check("pace: stage gets faster by level (%.2f -> %.2f)" % [l1, l9], l9 < l1)
	_check("pace: and by time in the level (%.2f -> %.2f)" % [l9, l9t], l9t <= l9)
	await _drop(board)


## 떨어지기로 정해지면 1초 동안 그 자리·회전이 고정되고, 냥이가 움직여도 취소되지 않는다.
func _test_warn_phase() -> void:
	var board := await _board()
	var p: Node2D = board.player
	board.track_timer = 1.5
	board.hover_t = board.HOVER_DROP_TIME
	board.piece_type = "T"
	board.piece_rot = 0
	await _phys(2)
	_check("warn: decided", board.drop_pending())
	var x0: int = board.piece_pos.x
	var r0: int = board.piece_rot
	Input.action_press("move_right")
	board._try_rotate(1)
	var t := 0.0
	var still := true
	while board.drop_pending() and t < 2.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if board.drop_pending():
			still = still and board.piece_pos.x == x0 and board.piece_rot == r0 and board.loose.is_empty()
	Input.action_release("move_right")
	_check("warn: position and rotation frozen, cat running does not cancel", still)
	_check("warn: lasts about one second (%.2f)" % t, t >= 0.8 and t <= 1.3)
	_check("warn: then it falls", board.loose.size() == 1)
	_check("warn: cat moved away meanwhile", absf(p.position.x - board._spawn_point().x) > 100.0)
	await _drop(board)
	var old := await _board(false)
	old.track_timer = 1.5
	old.hover_t = 9.0
	await _phys(2)
	_check("warn: old rules have no warn phase", not old.drop_pending())
	await _drop(old)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(name: String, ok: bool) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + name)
	if not ok:
		_fails += 1
