extends Node
## 턴 규칙(모바일 기본) 회귀 테스트 — docs/systems/turn_rules.md.
## 블록 차례에 냥이 입력 무시·블록만 이동 · 점프는 블록 차례에 아무 일도 안 함 · 낙하 키 = 바로 놓기 ·
## 놓은 뒤 블록 조작 불가·냥이 조작 가능 · 닿으면 냥이 정지와 새 블록 · 무입력 0.5초 낙하(첫 입력 전 여유,
## 이동·회전하면 다시 세기, 벽에 막힌 입력은 안 침) · 상한 곡선 · 표준(SRS) 회전·벽 차기 · 블록 차례에 용암·
## 난이도 시계 정지 · 다섯 조작 방식의 차례별 버튼 · 간편·기존·PC(가로) 그대로 · 예전 저장 옮기기.
## 실행: godot --headless --path . res://tests/test_turn.tscn → ALL TESTS PASSED

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	# 이 파일은 회전·내리기가 있던 예전 조작(덱의 회전·낙하 버튼)을 본다 — 지금 휴대폰 조작은 test_no_spin
	GameState.no_spin_rules = false
	await _test_block_turn()
	await _test_place()
	await _test_land_next()
	await _test_land_grace()
	await _test_idle_drop()
	await _test_srs()
	await _test_old_rotation()
	await _test_turn_time_curve()
	await _test_lava_waits()
	await _test_decks()
	await _test_other_rules()
	_test_save_migration()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _board() -> Node2D:
	GameState.mode = GameState.MODE_CLASSIC
	var board: Node2D = load("res://core/scripts/escape_board.gd").new()
	var player: Node2D = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.simple = true
	board.turn = true
	board.start_game()
	await _phys(20)  # 냥이가 바닥에 내려앉게
	return board


func _drop(board: Node2D) -> void:
	_release_all()
	board.queue_free()
	await _frames(2)


func _release_all() -> void:
	for a: String in ["move_left", "move_right", "jump", "rotate_cw"]:
		Input.action_release(a)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


## 블록 차례: 좌우는 블록을 한 칸씩, 냥이는 그대로. 누르고 있으면 반복해서 간다.
func _test_block_turn() -> void:
	var board := await _board()
	var p: Node2D = board.player
	_check("block: starts on the block's turn", board.block_turn() and not board.cat_turn())
	var x0: float = p.position.x
	var c0: int = board.piece_pos.x
	await _tap("move_left")
	_check("block: one tap = one cell (%d -> %d)" % [c0, board.piece_pos.x], board.piece_pos.x == c0 - 1)
	_check("block: cat did not move", is_equal_approx(p.position.x, x0))
	Input.action_press("move_right")
	await _secs(0.6)
	Input.action_release("move_right")
	await _frames(2)
	_check("block: holding repeats (%d -> %d)" % [c0 - 1, board.piece_pos.x], board.piece_pos.x >= c0 + 1)
	_check("block: cat still did not move", is_equal_approx(p.position.x, x0))
	_check("block: cat dimmed", p.modulate.r < 0.95)
	_check("block: piece does not track the cat", board.piece_state == board.PieceState.TRACKING)
	await _drop(board)


## 점프 = 놓기. 놓은 블록은 떨어지고(좌우가 더 안 먹는다), 냥이는 움직인다.
## 놓는 데 쓴 점프로 냥이가 뛰지는 않는다.
func _test_place() -> void:
	var board := await _board()
	var p: Node2D = board.player
	var y0: float = p.position.y
	Input.action_press("jump")
	var min_y := y0
	for i in 12:
		await get_tree().physics_frame
		min_y = minf(min_y, p.position.y)
	Input.action_release("jump")
	_check("place: jump does nothing on the block's turn", board.block_turn() and board.loose.is_empty())
	_check("place: and the cat did not jump (%.1f)" % (y0 - min_y), y0 - min_y < 2.0)
	await _tap("soft_drop")
	_check("place: drop key places at once", board.loose.size() == 1 and board.piece_type == "")
	_check("place: now the cat's turn", board.cat_turn() and not board.block_turn())
	var lx: int = (board.loose[0].p as Vector2i).x if not board.loose.is_empty() else -99
	var x0: float = p.position.x
	Input.action_press("move_left")
	await _phys(12)
	Input.action_release("move_left")
	_check("place: cat moves on its turn", p.position.x < x0 - 5.0)
	if not board.loose.is_empty():
		_check("place: falling piece ignores the moves", (board.loose[0].p as Vector2i).x == lx)
	await _frames(2)
	if board.cat_turn():
		var py: float = p.position.y
		Input.action_press("jump")
		var rose := false
		for i in 15:
			await get_tree().physics_frame
			rose = rose or p.position.y < py - 10.0
		Input.action_release("jump")
		_check("place: a fresh jump works on the cat's turn", rose or not board.cat_turn())
	await _drop(board)


## 놓은 블록이 닿으면 냥이 조작이 끊기고 새 블록이 나와 다시 블록 차례.
func _test_land_next() -> void:
	var board := await _board()
	var p: Node2D = board.player
	# 냥이에게서 먼 쪽으로 옮겨 놓는다 (깔리지 않게)
	var away := -1 if p.position.x > board.COLS * board.CELL / 2.0 else 1
	for i in 6:
		await _tap("move_left" if away == -1 else "move_right")
	var n0: int = board.turn_count
	await _tap("soft_drop")
	var t := 0.0
	while not board.block_turn() and t < 8.0 and board.playing:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_check("land: back to the block's turn after the drop (%.1fs)" % t, board.block_turn())
	_check("land: a new piece came out", board.turn_count == n0 + 1)
	_check("land: the placed piece is locked in (no loose left)", board.loose.is_empty())
	var x0: float = p.position.x
	Input.action_press("move_right")
	await _phys(10)
	Input.action_release("move_right")
	_check("land: cat stopped again", is_equal_approx(p.position.x, x0) and is_zero_approx(p.velocity.x))
	await _drop(board)


## 착지 뒤 냥이 여유 (2026-12-04 원더 A안): 블록이 박혀도 TURN_LAND_GRACE초 동안은 냥이 차례가
## 이어지고 냥이가 움직인다. 그 뒤에 새 블록이 나온다.
func _test_land_grace() -> void:
	var board := await _board()
	var p: Node2D = board.player
	board.player.position.x = 0.5 * board.CELL  # 블록 아래에서 비킨다
	board.piece_pos.x = board.COLS - 4
	await _tap("soft_drop")
	var t := 0.0
	while not board.loose.is_empty() and t < 8.0 and board.playing:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	_check("grace: the piece locked in", board.loose.is_empty() and board.playing)
	_check("grace: still the cat's turn right after locking", board.cat_turn() and not board.block_turn())
	var x0: float = p.position.x
	Input.action_press("move_right")
	await _phys(12)
	Input.action_release("move_right")
	_check("grace: the cat moves during the grace", p.position.x > x0 + 10.0)
	var w := 12.0 / Engine.physics_ticks_per_second
	while not board.block_turn() and w < 3.0 and board.playing:
		await get_tree().physics_frame
		w += 1.0 / Engine.physics_ticks_per_second
	_check("grace: next piece after about %.1fs (%.2fs)" % [board.TURN_LAND_GRACE, w],
			board.block_turn() and absf(w - board.TURN_LAND_GRACE) < 0.25)
	await _drop(board)


## 무입력 자동 낙하는 없다 (2026-12-03 원더 2차): 가만히 있어도 블록은 제한 시간(turn_time)까지
## 떠 있다가 그때 놓인다. 냥이 차례에 낙하 키(화면 "빨리 내리기")를 누르고 있으면 블록이 빨리 떨어진다.
func _test_idle_drop() -> void:
	var board := await _board()
	await _secs(2.0)
	_check("no idle drop: untouched piece still up after 2s", board.block_turn())
	var lim: float = board.turn_time()
	var t := 2.0 + await _until_placed(board, lim + 1.0)
	_check("no idle drop: placed by the time cap (%.2fs / %.1fs)" % [t, lim],
			board.cat_turn() and t >= lim - 0.8 and t <= lim + 0.5)  # _board()가 20프레임 먼저 돈다
	await _drop(board)
	# 빨리 내리기: 같은 높이에서 놓은 블록이 누르고 있을 때 더 빨리 닿는다.
	var slow := await _fall_time(false)
	var fast := await _fall_time(true)
	_check("fast drop: holding soft_drop in the cat turn speeds the fall (%.2fs → %.2fs)" % [slow, fast],
			fast < slow * 0.6)


## 블록을 놓고 닿을 때까지(다음 블록 차례) 걸린 시간. hold = 냥이 차례 내내 낙하 키를 누른다.
func _fall_time(hold: bool) -> float:
	var board := await _board()
	board.player.position.x = 0.5 * board.CELL  # 블록 아래에서 비킨다
	board.piece_pos.x = board.COLS - 4
	await _tap("soft_drop")
	if hold:
		Input.action_press("soft_drop")
	var t0 := Time.get_ticks_msec()
	while board.cat_turn() and board.playing and (Time.get_ticks_msec() - t0) < 15000:
		await get_tree().process_frame
	Input.action_release("soft_drop")
	var t := (Time.get_ticks_msec() - t0) / 1000.0
	await _drop(board)
	return t


func _until_placed(board: Node2D, cap: float) -> float:
	var t0 := Time.get_ticks_msec()
	while board.block_turn() and (Time.get_ticks_msec() - t0) / 1000.0 < cap:
		await get_tree().process_frame
	return (Time.get_ticks_msec() - t0) / 1000.0


## 턴 규칙의 회전은 표준(SRS): 상자 자리 그대로 돌고, 쌓인 블록·벽에 막히면 벽 차기 표로 자리를 찾는다.
func _test_srs() -> void:
	var board := await _board()
	var y0: int = board.piece_pos.y
	board.piece_type = "T"
	board.piece_rot = 0
	board.piece_pos = Vector2i(3, y0)
	Input.action_press("rotate_cw")
	await _frames(2)
	Input.action_release("rotate_cw")
	await _frames(2)
	_check("srs: T 0->R turns in place", board.piece_rot == 1 and board.piece_pos == Vector2i(3, y0))
	_check("srs: cells are the SRS R state", board._cells("T", 1, board.piece_pos)
			== [Vector2i(4, y0), Vector2i(4, y0 + 1), Vector2i(5, y0 + 1), Vector2i(4, y0 + 2)])
	# I 세로(R)를 왼쪽 벽에 붙여 두고 돌리면 SRS 표대로 (+2, 0)으로 차 낸다.
	board.piece_type = "I"
	board.piece_rot = 1
	board.piece_pos = Vector2i(-2, y0)
	board._try_rotate(1)
	_check("srs: I R->2 kicks off the left wall (%s)" % str(board.piece_pos),
			board.piece_rot == 2 and board.piece_pos == Vector2i(0, y0))
	# 쌓인 블록에 막히면 그것도 벽 차기로 피한다 (예전 추적은 쌓인 블록을 무시했다).
	board.piece_type = "T"
	board.piece_rot = 0
	board.piece_pos = Vector2i(3, y0)
	board.grid[Vector2i(4, y0 + 2)] = "Z"
	board.grid[Vector2i(3, y0 + 2)] = "Z"
	board._try_rotate(1)
	_check("srs: T 0->R kicks up around stacked blocks (%s)" % str(board.piece_pos),
			board.piece_rot == 1 and board.piece_pos == Vector2i(2, y0 - 1))
	board.grid.erase(Vector2i(4, y0 + 2))
	board.grid.erase(Vector2i(3, y0 + 2))
	await _frames(3)
	_check("srs: the kick's height stays (no re-anchoring)", board.piece_pos.y == y0 - 1)
	# 세로(모바일)는 회전 버튼·톡이 반시계, 가로(PC)는 시계 그대로.
	board.piece_type = "T"
	board.piece_rot = 0
	board.piece_pos = Vector2i(3, y0)
	var scale0 := get_tree().root.content_scale_size
	get_tree().root.content_scale_size = Vector2i(1080, 1920)
	await _frames(2)
	_check("srs: test window is portrait", board._portrait())
	Input.action_press("rotate_cw")
	await _frames(2)
	Input.action_release("rotate_cw")
	await _frames(2)
	_check("srs: rotate button turns counter-clockwise on portrait (rot %d)" % board.piece_rot,
			board.piece_rot == 3)
	get_tree().root.content_scale_size = scale0
	await _frames(2)
	await _drop(board)


## 턴이 아닌 규칙(간편·기존·PC)의 회전은 예전 그대로: 쌓인 블록을 무시하고 줄은 대기 줄로 다시 맞춘다.
func _test_old_rotation() -> void:
	var board := await _board()
	board.turn = false
	board.piece_type = "T"
	board.piece_rot = 0
	var y0: int = board._spawn_row()
	board.piece_pos = Vector2i(3, y0)
	board.grid[Vector2i(4, y0 + 2)] = "Z"
	board._try_rotate(1)
	_check("old: rotation ignores the stack while tracking", board.piece_rot == 1
			and board.piece_pos == Vector2i(3, y0))
	board.grid.erase(Vector2i(4, y0 + 2))
	await _drop(board)


func _test_turn_time_curve() -> void:
	var board := await _board()
	# 난이도는 플레이 시간 하나 (2026-12-04): 20초마다 제한 시간·낙하 간격이 함께 줄고,
	# 스테이지와 무한이 같은 값을 쓴다. LEVEL·높이는 끼지 않는다.
	board.run_time = 0.0
	var a: float = board.turn_time()
	var fa: float = board._fall_interval()
	_check("curve: starts at the base (%.1f)" % a, is_equal_approx(a, board.TURN_TIME_BASE))
	board.run_time = board.PACE_STEP_TIME * 3.0
	var b: float = board.turn_time()
	var fb: float = board._fall_interval()
	_check("curve: limit shrinks with time (%.1f -> %.1f)" % [a, b], b < a * 0.75)
	_check("curve: fall speeds up with time (%.3f -> %.3f)" % [fa, fb], fb < fa * 0.7)
	board.level = 9
	_check("curve: level does not change it", is_equal_approx(board.turn_time(), b)
			and is_equal_approx(board._fall_interval(), fb))
	board.mode = board.Mode.ENDLESS
	board.best_height = 80
	_check("curve: endless uses the same numbers", is_equal_approx(board.turn_time(), b)
			and is_equal_approx(board._fall_interval(), fb))
	board.run_time = 9999.0
	_check("curve: floors hold (%.1f, %.2f)" % [board.turn_time(), board._fall_interval()],
			is_equal_approx(board.turn_time(), board.TURN_TIME_MIN)
			and is_equal_approx(board._fall_interval(), board.TURN_FALL_MIN))
	board.run_time = 0.0
	await _drop(board)


## 무한: 블록 차례에는 용암이 LAVA_BLOCK_RATE(0.6)배로 오르고 난이도 시계는 멈춘다, 냥이 차례에는
## 제 속도로 흐른다. 용암 속도는 화면 층수(줄로 얻은 층 포함)로 오른다 (2026-12-07 무한 난이도 재설계).
func _test_lava_waits() -> void:
	GameState.rules = GameState.RULES_TURN
	GameState.mode = GameState.MODE_ENDLESS
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(10)
	var board: Node2D = inst.get_node("Board")
	_check("lava: endless board runs turns", board.turn)
	_check("lava: mobile endless counts cleared lines as floors", board.clear_floors)
	var ls0: float = board._lava_speed()
	board.floor_bonus = 40
	board.best_height = board.climb_height + 40
	_check("lava: floors from lines speed up the lava too", board._lava_speed() > ls0 + 10.0)
	var curve := [[0, 12.0], [50, 38.0], [100, 48.0], [200, 80.0]]
	_check("lava: curve points", is_equal_approx(EscapeBoard.lava_curve_speed(curve, 0), 12.0)
			and is_equal_approx(EscapeBoard.lava_curve_speed(curve, 25), 25.0)
			and is_equal_approx(EscapeBoard.lava_curve_speed(curve, 100), 48.0))
	_check("lava: curve keeps rising past the last point",
			is_equal_approx(EscapeBoard.lava_curve_speed(curve, 300), 112.0))
	board.floor_bonus = 0
	board.best_height = board.climb_height
	if board.block_turn():
		var lava0: float = board.lava_y
		var creep0: float = board.creep_time
		var v: float = board._lava_speed()
		await _secs(1.0)
		var rise_b: float = lava0 - board.lava_y
		_check("lava: rises slower on the block's turn (%.1f px, full %.1f)" % [rise_b, v],
				rise_b > v * board.LAVA_BLOCK_RATE * 0.7 and rise_b < v * 0.9)
		_check("lava: difficulty clock holds", is_equal_approx(creep0, board.creep_time))
		await _tap("soft_drop")
		var lava1: float = board.lava_y
		await _secs(0.5)
		if board.cat_turn():
			_check("lava: rises on the cat's turn", board.lava_y < lava1)
			_check("lava: clock runs on the cat's turn", board.creep_time > creep0)
	else:
		_check("lava: board opened on the block's turn", false)
	inst.queue_free()
	await _frames(3)
	GameState.mode = GameState.MODE_CLASSIC


## 다섯 조작 방식 모두: 낙하 버튼 없음 · 회전 버튼 · 점프 버튼은 블록 차례에 "놓기" ·
## 제스처 판이 턴 규칙을 안다 · 3안은 블록 차례에 블록 칸을 본다.
func _test_decks() -> void:
	GameState.rules = GameState.RULES_TURN
	for k: int in range(GameState.TOUCH_MAX + 1):
		GameState.touch_scheme = k
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(inst)
		await _frames(4)
		var board: Node2D = inst.get_node("Board")
		var tc := inst.get_node("TouchControls")
		_check("deck %d: board runs turns" % k, board.turn and board.simple)
		var drop := tc.get_node("DropButton") as Control
		var jb := tc.get_node("JumpButton") as Control
		var rot := tc.get_node("RotateButton") as Control
		var pad := tc.get_node("MovePad")
		_check("deck %d: block turn first" % k, board.block_turn())
		_check("deck %d: block turn = no jump button (hidden, deaf)" % k,
				not jb.visible and not jb.is_processing_input())
		_check("deck %d: block turn = rotate button" % k, rot.visible and rot.is_processing_input())
		_check("deck %d: pad shows the block" % k, pad.look == "block")
		_check("deck %d: block turn = drop-now button" % k,
				drop.visible and drop.is_processing_input() and drop.label == "TOUCH_PLACE")
		var slot := (drop as Control).get_global_rect()
		for other: Control in [rot, pad as Control]:
			if other.visible:
				_check("deck %d: drop button clear of %s" % [k, other.name],
						not slot.grow(-2.0).intersects(other.get_global_rect().grow(-2.0)))
		var g := tc.get_node_or_null("GesturePad")
		if g != null and g.visible:
			_check("deck %d: gesture knows the turn rule" % k, g.turn and g.block_phase)
			_check("deck %d: column steering looks at the piece" % k,
					is_equal_approx(float(g.cat_x.call()), board.piece_center_col()))
		await _tap("soft_drop")
		await _frames(2)
		_check("deck %d: now the cat's turn" % k, board.cat_turn())
		_check("deck %d: cat turn = no rotate button (hidden, deaf)" % k,
				not rot.visible and not rot.is_processing_input())
		_check("deck %d: cat turn = jump button where the scheme has one" % k,
				jb.visible == (k == GameState.TOUCH_BUTTONS))
		_check("deck %d: pad shows the cat" % k, pad.look == "cat")
		_check("deck %d: cat turn = fast-drop button in the same place" % k,
				drop.visible and drop.is_processing_input() and drop.label == "TOUCH_FAST_DROP"
				and drop.get_global_rect() == slot)
		if jb.visible:
			_check("deck %d: fast-drop clear of jump" % k,
					not slot.grow(-2.0).intersects(jb.get_global_rect().grow(-2.0)))
		if g != null and g.visible:
			_check("deck %d: gesture on the cat's turn" % k, not g.block_phase)
		inst.queue_free()
		await _frames(3)
	GameState.touch_scheme = GameState.TOUCH_BUTTONS


## 간편·기존 규칙과 PC 가로 화면은 턴이 없다.
func _test_other_rules() -> void:
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	for r: int in [GameState.RULES_SIMPLE, GameState.RULES_CLASSIC]:
		GameState.rules = r
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(inst)
		await _frames(4)
		var board: Node2D = inst.get_node("Board")
		_check("rules %d: no turns" % r, not board.turn and not board.block_turn())
		_check("rules %d: simple flag as before" % r, board.simple == (r == GameState.RULES_SIMPLE))
		inst.queue_free()
		await _frames(3)
	GameState.rules = GameState.RULES_TURN
	var pc: Node = (load("res://core/scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(pc)
	await _frames(4)
	var vp := get_viewport().get_visible_rect().size
	if vp.x > vp.y:
		_check("pc: landscape never runs turns", not pc.get_node("Board").turn)
	pc.queue_free()
	await _frames(3)


## 예전 저장: 간편(기본값)이었으면 냥이 조준, 기존을 골랐으면 기존. 냥이 조준이 기본이 되기 전
## 저장의 턴(예전 기본값)은 냥이 조준으로 (2026-12-07). 그 뒤 저장(rules_aim_default)은 rules 그대로.
func _test_save_migration() -> void:
	var path := "user://turn_migrate_test.json"
	for case: Array in [[{"simple_rules": true}, GameState.RULES_AIM],
			[{"simple_rules": false}, GameState.RULES_CLASSIC],
			[{"rules": GameState.RULES_SIMPLE}, GameState.RULES_SIMPLE], [{}, GameState.RULES_AIM],
			[{"rules": GameState.RULES_TURN}, GameState.RULES_AIM],
			[{"rules": GameState.RULES_TURN, "rules_aim_default": true}, GameState.RULES_TURN]]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(case[0]))
		f.close()
		GameState.rules = -1
		GameState.load_game(path)
		_check("save: %s -> %d (got %d)" % [JSON.stringify(case[0]), case[1], GameState.rules],
				GameState.rules == int(case[1]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameState.rules = GameState.RULES_TURN


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(name: String, ok: bool) -> void:
	if ok:
		print("PASS: ", name)
	else:
		_fails += 1
		print("FAIL: ", name)
