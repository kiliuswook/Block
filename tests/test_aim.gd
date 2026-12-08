extends Node
## 냥이 조준 규칙(GameState.RULES_AIM) 회귀 테스트 — docs/systems/aim_rules.md.
## 블록 차례에도 냥이가 움직이고 블록이 따라옴 · 막히면 조준만 더 나아감 · 손 떼면 돌아옴 ·
## 무한의 용암 턱에서 멈추고 조준이 용암 위로 · 덱(점프·회전·바로 내리기) · 저장.
## 실행: godot --headless --path . res://tests/test_aim.tscn → ALL TESTS PASSED

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	# 이 파일은 회전·내리기가 있던 예전 조작(덱의 회전·낙하 버튼)을 본다 — 지금 휴대폰 조작은 test_no_spin
	GameState.no_spin_rules = false
	await _test_follow()
	await _test_push_past_wall()
	await _test_lava_edge()
	await _test_deck()
	_test_save()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _board(endless := false) -> Node2D:
	GameState.mode = GameState.MODE_ENDLESS if endless else GameState.MODE_CLASSIC
	var board: Node2D = load("res://core/scripts/escape_board.gd").new()
	var player: Node2D = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.simple = true
	board.turn = true
	board.aim = true
	board.start_game()
	await _phys(20)
	return board


func _cat_col(board: Node2D) -> int:
	return int(board.player.position.x / board.CELL)


## 블록 차례에도 냥이가 걷고, 블록(착지 자리)이 냥이 칸 위를 따라온다.
func _test_follow() -> void:
	var board := await _board()
	var p: Node2D = board.player
	_check("follow: block turn", board.block_turn())
	var x0: float = p.position.x
	Input.action_press("move_right")
	await _secs(0.5)
	Input.action_release("move_right")
	await _secs(0.3)
	_check("follow: cat walks on the block turn (%.0f -> %.0f)" % [x0, p.position.x], p.position.x > x0 + 60.0)
	_check("follow: cat not dimmed", p.modulate.r > 0.95)
	_check("follow: piece over the cat (target %d, piece %d)" % [board._track_target(), board.piece_pos.x],
			board.piece_pos.x == clampi(board._track_target(), board._aim_range().x, board._aim_range().y))
	_check("follow: no aim offset", board.aim_off == 0)
	_check("follow: still the block turn", board.block_turn())
	await _tap("soft_drop")
	_check("follow: drop -> cat turn", board.cat_turn())
	await _drop(board)


## 쌓인 블록 벽에 막혀 못 가면 같은 방향을 누르는 동안 조준만 더 간다. 떼면 돌아온다.
func _test_push_past_wall() -> void:
	var board := await _board()
	var p: Node2D = board.player
	var bottom: int = board.rows - 1
	for y in range(bottom - 4, bottom + 1):  # 5칸 높이 벽 — 점프로 못 넘는다
		board.grid[Vector2i(5, y)] = "I"
	p.position.x = 8.5 * board.CELL
	await _phys(10)
	Input.action_press("move_left")
	await _secs(1.4)
	_check("wall: cat stopped at the wall (col %d)" % _cat_col(board), _cat_col(board) == 6)
	_check("wall: aim went past the cat, at most AIM_MAX (off %d)" % board.aim_off,
			board.aim_off == -EscapeBoard.AIM_MAX)
	_check("wall: piece 3 cols past the cat, not the edge (x %d, base %d, range %d)" % [board.piece_pos.x,
			board._track_target(), board._aim_range().x],
			board.piece_pos.x == board._track_target() - EscapeBoard.AIM_MAX
			and board.piece_pos.x > board._aim_range().x)
	_check("wall: ghost left of the wall", board.piece_center_col() < 5.0)
	Input.action_release("move_left")
	await _secs(0.2)
	_check("wall: aim holds right after release (off %d)" % board.aim_off, board.aim_off < 0)
	await _secs(1.0)
	_check("wall: aim came back to the cat (off %d)" % board.aim_off, board.aim_off == 0)
	# 반대로 누르면 바로 돌아온다
	Input.action_press("move_left")
	await _secs(1.2)
	Input.action_release("move_left")
	var off0: int = board.aim_off
	Input.action_press("move_right")
	await _secs(0.25)
	Input.action_release("move_right")
	_check("wall: opposite pulls the aim back at once (%d -> %d)" % [off0, board.aim_off],
			off0 < 0 and board.aim_off > off0)
	await _drop(board)


## 무한: 발판 왼쪽이 용암이면 냥이는 턱에서 멈추고(죽지 않고), 조준이 용암 위로 나아간다.
func _test_lava_edge() -> void:
	var board := await _board(true)
	var p: Node2D = board.player
	var bottom: int = board.rows - 1
	for x in range(5, 10):
		for y in range(bottom - 2, bottom + 1):
			board.grid[Vector2i(x, y)] = "O"
	p.position = Vector2(7.5 * board.CELL, (bottom - 3) * board.CELL)
	board.lava_y = (bottom - 1) * board.CELL  # 왼쪽 빈칸 아래는 용암
	await _phys(20)
	_check("lava: cat on the ledge", p.on_floor and p.alive)
	Input.action_press("move_left")
	await _secs(1.5)
	board.lava_y = (bottom - 1) * board.CELL
	_check("lava: cat alive", p.alive)
	_check("lava: cat stopped at the edge (col %d)" % _cat_col(board), _cat_col(board) == 5)
	_check("lava: aim went over the lava (off %d)" % board.aim_off, board.aim_off < 0)
	_check("lava: ghost over the lava", board.piece_center_col() < 5.0)
	Input.action_release("move_left")
	await _tap("soft_drop")
	_check("lava: cat turn walks off freely", board.cat_turn())
	await _drop(board)


## 덱: 조준 차례 = 냥이 패드 + 점프 + 회전 + 바로 내리기, 냥이 차례 = 턴 규칙과 같다.
func _test_deck() -> void:
	GameState.rules = GameState.RULES_AIM
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(6)
	var board: Node2D = inst.get_node("Board")
	var t := inst.get_node("TouchControls")
	_check("deck: aim on", board.aim and board.turn and board.block_turn())
	var jb: Control = t.get_node("JumpButton")
	var rot: Control = t.get_node("RotateButton")
	var drop: Control = t.get_node("DropButton")
	var pad: Control = t.get_node("MovePad")
	_check("deck: jump on the aim turn", jb.visible and jb.is_processing_input())
	_check("deck: rotate on the aim turn", rot.visible and rot.is_processing_input())
	_check("deck: drop = place", drop.visible and drop.label == "TOUCH_PLACE")
	_check("deck: pad shows the cat", pad.look == "cat")
	# 원형 버튼끼리는 원으로 잰다 (판정도 원이다 — 버튼 방식 회전·점프는 네모 모서리만 스친다).
	for pair: Array in [[jb, rot], [jb, drop], [rot, drop]]:
		var a: Rect2 = (pair[0] as Control).get_global_rect()
		var b: Rect2 = (pair[1] as Control).get_global_rect()
		_check("deck: %s clear of %s" % [(pair[0] as Control).name, (pair[1] as Control).name],
				a.get_center().distance_to(b.get_center()) > (a.size.x + b.size.x) / 2.0)
	for c: Control in [jb, rot, drop]:
		_check("deck: %s clear of the pad" % c.name,
				not c.get_global_rect().grow(-2.0).intersects(pad.get_global_rect().grow(-2.0)))
	await _tap("soft_drop")
	await _frames(2)
	_check("deck: cat turn", board.cat_turn())
	_check("deck: cat turn = no rotate", not rot.visible)
	_check("deck: cat turn = fast drop", drop.label == "TOUCH_FAST_DROP")
	inst.queue_free()
	await _frames(3)
	GameState.rules = GameState.RULES_TURN


func _test_save() -> void:
	var path := "user://aim_rules_test.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rules": GameState.RULES_AIM}))
	f.close()
	GameState.rules = -1
	GameState.load_game(path)
	_check("save: aim rule kept (%d)" % GameState.rules, GameState.rules == GameState.RULES_AIM)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameState.rules = GameState.RULES_TURN


func _drop(board: Node2D) -> void:
	for a: String in ["move_left", "move_right", "jump", "rotate_cw", "soft_drop"]:
		Input.action_release(a)
	board.queue_free()
	await _frames(2)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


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
