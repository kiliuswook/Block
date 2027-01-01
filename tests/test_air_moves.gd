extends Node
## 냥이 공중 동작(벽 붙기 · 반대편 벽 점프 · 이단 점프, board.air_moves) 회귀 테스트 — docs/systems/air_moves.md
## 실행: godot --headless --path . res://tests/test_air_moves.tscn → ALL TESTS PASSED

var failures := 0
var board: Node2D
var player: Node2D
const DT := 1.0 / 60.0


func _ready() -> void:
	GameState.mode = GameState.MODE_CLASSIC
	board = load("res://core/scripts/escape_board.gd").new()
	player = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.no_float = true
	board.air_moves = true
	board.start_game()
	board.grid.clear()
	board.piece_type = ""
	board.loose.clear()
	var h: float = Player.SIZE / 2.0
	var right_x: float = EscapeBoard.COLS * EscapeBoard.CELL - h

	# 1) 벽 붙기: 왼쪽 벽에 붙어 왼쪽을 누르고 있으면 멈췄다가 천천히 미끄러진다.
	_air_at(Vector2(h, 500.0), 200.0)
	Input.action_press("move_left")
	var y0: float = player.position.y
	_steps(3)
	_check(player.cling_side == -1, "cling: holding toward the wall sticks")
	var y1: float = player.position.y
	_steps(int(Player.CLING_HOLD * 60.0) - 6)
	_check(absf(player.position.y - y1) < 0.5 and player.velocity.y == 0.0, "cling: holds still for CLING_HOLD")
	_steps(20)
	_check(is_equal_approx(player.velocity.y, Player.CLING_SLIDE) and player.position.y > y1,
			"cling: then slides slowly (%.1f)" % player.velocity.y)
	_check(player.facing == 1, "cling: faces away from the wall")
	Input.action_release("move_left")
	_check(y0 >= 0.0, "cling: setup ok")

	# 2) 벽 점프: 반대편 위로, 이단 점프를 다시 채운다.
	player.air_jumps_left = 0
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.knockback_vx > 0.0 and player.last_wall_side == -1
			and is_equal_approx(player.velocity.y, Player.JUMP_VEL * player.stat_jump),
			"wall jump: leaps away from the left wall")
	_check(player.air_jumps_left == Player.AIR_JUMPS, "wall jump: refills the double jump")

	# 3) 같은 벽은 착지 전 한 번: 다시 붙지도, 차지도 못한다 (이단 점프가 대신 나간다).
	_air_at(Vector2(h, 500.0), 200.0, false)
	Input.action_press("move_left")
	_steps(3)
	_check(player.cling_side == 0, "same wall: no cling on the wall just jumped off")
	Input.action_release("move_left")
	player.velocity.y = 200.0
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.last_wall_side == -1 and player.air_jumps_left == Player.AIR_JUMPS - 1
			and is_equal_approx(player.velocity.y, Player.JUMP_VEL * player.stat_jump * Player.DOUBLE_JUMP_FACTOR),
			"same wall: jump becomes the double jump")

	# 4) 반대편 벽은 된다.
	_air_at(Vector2(right_x, 500.0), 200.0, false)
	Input.action_press("move_right")
	_steps(2)
	_check(player.cling_side == 1, "other wall: cling works")
	Input.action_release("move_right")
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.knockback_vx < 0.0 and player.last_wall_side == 1
			and player.air_jumps_left == Player.AIR_JUMPS, "other wall: wall jump to the left")

	# 5) 벽에서 막 떨어졌어도(WALL_GRACE) 벽 점프로 받아 준다.
	_air_at(Vector2(h, 500.0), 200.0)
	player.wall_dir = player._wall_contact()
	player.wall_grace = Player.WALL_GRACE
	player.wall_grace_side = -1
	player.position.x = h + 20.0
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.last_wall_side == -1 and player.knockback_vx > 0.0, "grace: late press still wall-jumps")

	# 6) 이단 점프: 허공에서 한 번, 두 번째는 아무 일도 없다. 벽 점프 밀림을 끊는다.
	_air_at(Vector2(320.0, 500.0), 300.0)
	player.knockback_timer = 0.1
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.air_jumps_left == 0 and player.velocity.y < 0.0 and player.knockback_timer == 0.0
			and player.dj_ring > 0.0, "double jump: fires once in open air")
	player.velocity.y = 300.0
	player._air_jump()
	_check(player.velocity.y == 300.0, "double jump: only once per airtime")

	# 7) 땅 바로 위에서 누른 점프는 아껴 둔다 (착지 점프로 나간다).
	var floor_y: float = board.rows * EscapeBoard.CELL
	_air_at(Vector2(320.0, floor_y - h - 8.0), 400.0)
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.air_jumps_left == Player.AIR_JUMPS and player.velocity.y == 400.0,
			"near ground: double jump is not spent")

	# 8) 착지하면 다 돌아온다.
	player.air_jumps_left = 0
	player.last_wall_side = 1
	for i in range(20):
		player._apply_motion(DT)
		if player.on_floor:
			break
	_check(player.on_floor and player.air_jumps_left == Player.AIR_JUMPS and player.last_wall_side == 0,
			"landing: resets air moves")

	# 8-2) 붙기는 블록 옆면에만 (2026-12-13 원더): 모서리만 걸치거나 머리가 아랫면에 닿으면 붙지 않는다.
	var cell: float = EscapeBoard.CELL
	board.grid[Vector2i(4, 6)] = "G"
	var side_x: float = 4.0 * cell - h
	Input.action_press("move_right")
	_air_at(Vector2(side_x, 6.5 * cell), 10.0)
	_steps(2)
	_check(player.cling_side == 1, "side: clings to a block's side")
	_air_at(Vector2(side_x, 7.0 * cell + 12.0), 10.0)
	_steps(2)
	_check(player.cling_side == 0, "side: no cling on the bottom corner")
	board.grid[Vector2i(3, 5)] = "G"
	_air_at(Vector2(side_x, 6.0 * cell + h + 1.0), 0.0)
	_steps(1)
	_check(player.cling_side == 0, "side: no cling while touching an underside")
	Input.action_release("move_right")
	board.grid.clear()

	# 9) PC(air_moves 꺼짐)는 예전 그대로: 붙지 않고, 벽 점프는 체공 중 1회.
	board.air_moves = false
	_air_at(Vector2(h, 500.0), 200.0)
	Input.action_press("move_left")
	_steps(3)
	_check(player.cling_side == 0 and is_equal_approx(player.velocity.y, Player.WALL_SLIDE_SPEED),
			"pc: no cling, old wall slide")
	Input.action_release("move_left")
	player.wall_jumps_left = 1
	player.wall_dir = player._wall_contact()
	player._air_jump()
	_check(player.wall_jumps_left == 0 and player.knockback_vx > 0.0, "pc: old wall jump")
	var vy: float = player.velocity.y
	player._air_jump()  # no_float → 풍선도 없다
	_check(player.velocity.y == vy and player.air_jumps_left == Player.AIR_JUMPS, "pc: no double jump")

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	board.queue_free()
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), failures)


## 허공(벽 옆)에 냥이를 세운다. keep_wall_side 가 거짓이면 마지막 벽 기록을 남긴다.
func _air_at(pos: Vector2, vy: float, reset := true) -> void:
	player.position = pos
	player.velocity = Vector2(0.0, vy)
	player.on_floor = false
	player.knockback_timer = 0.0
	player.dash_timer = 0.0
	player.floating = false
	player.coyote_timer = 0.0
	player.jump_buffer = 0.0
	# 한 프레임 안에서 _handle_input 을 여러 번 부르면 just_pressed 가 계속 참이라 두 번 누르기(대시)로 읽힌다.
	player.dash_cooldown = 99.0
	if reset:
		player._reset_air_moves()
	else:
		player.cling_side = 0
		player.cling_t = 0.0


func _steps(n: int) -> void:
	for i in range(maxi(n, 0)):
		player._handle_input(DT)
		player._apply_motion(DT)


func _check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
