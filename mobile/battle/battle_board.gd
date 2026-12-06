extends EscapeBoard
## 대전 판 — 스테이지 모드 우물(10×20 닫힌 우물, 턴 규칙)에서 LEVEL·목표 줄·셔터·골드 블록·부활을 끄고,
## 4명이 같은 시드의 7-bag 블록 순서를 받으며, 줄을 지우면 상대에게 방해 줄을 보내고
## 받은 방해 줄은 다음 블록 차례가 시작될 때 우물 바닥에서 올라와 쌓인 블록을 통째로 밀어 올린다
## (2026-12-06 원더 결정: 무한의 계단 → 스테이지 기준). docs/systems/battle.md.
## 내 판의 진행을 상대 판 스트림(board_feed.gd 모양)으로도 내보낸다 — 네트워크가 붙으면 그대로 보낸다.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

## 내 판의 스트림 메시지 (board_feed.gd 머리 주석의 모양)
signal stream(e: Dictionary)

var seed_value := 1
## 카메라 가운데 x (월드) — 세로 화면에서 우물을 왼쪽에 두려고 battle_main 이 정한다. 음수 = 가운데
var cam_x := -1.0
## 블록 차례가 시작될 때 받을 방해 줄을 꺼낸다: func(max_rows) -> [[줄 수, 구멍 열], ...]
var take_garbage: Callable
## 줄을 지웠다: func(지운 줄 수)
var on_clear: Callable
var garbage_got := 0
var _cleared_now := 0  # 이번 블록이 지운 줄 — "place" 를 보낸 뒤에 공격으로 넘긴다
var placed := 0
var piece_no := 0  # 지금 블록이 판 블록 순서의 몇 번째인가 (1부터) — 상대가 순서를 맞춰 본다
var _bag_rng := RandomNumberGenerator.new()
var _shadow := {}
var _stream_t := 0.0


func start_game() -> void:
	_bag_rng.seed = seed_value
	garbage_got = 0
	placed = 0
	piece_no = 0
	_shadow = {}
	_stream_t = 0.0
	clear_floors = false
	fever_gauge = 0.0
	fever_time = 0.0
	super()  # GameState.mode = 스테이지 (battle_main) — 고정 우물, 줄은 통째로 내린다
	lava_y = 1e12
	piece_ore = -1
	# 대전에서는 냥이 능력치가 모두 같다 (모양·꾸미기만 다름).
	player.stat_speed = 1.0
	player.stat_jump = 1.0
	player.stat_dash = 1.0
	player.stat_weight = 1.0
	player.stat_push = 2
	_send_state()


func can_revive() -> bool:
	return false


func _draw_from_bag() -> String:
	if bag.is_empty():
		bag = range(Board.PIECES.size())
		for i in range(bag.size() - 1, 0, -1):
			var j := _bag_rng.randi_range(0, i)
			var tmp: int = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
	return Board.PIECES[int(bag.pop_back())]


func _spawn_piece() -> void:
	if playing:  # 판을 여는 첫 블록(start_game 안)은 아직 playing 이 아니다
		_rise_garbage()
		if not playing:
			return
	super()
	piece_no += 1  # 블록을 낼 때마다 다음 블록을 하나 뽑는다 — k 번째로 나온 블록 = 순서의 k 번째
	piece_ore = -1


func _merge_piece(t: String, r: int, pos: Vector2i, ore_idx := -1) -> bool:
	var before := total_lines
	_cleared_now = 0
	var ok := super(t, r, pos, -1)
	placed += 1
	stream.emit({"k": "place", "n": placed, "i": piece_no, "t": Feed.type_index(t), "r": r, "x": pos.x, "y": pos.y,
			"c": total_lines - before})
	_send_grid()
	# 공격(atk)은 블록 놓음(place) 뒤에 — 받는 쪽 검사기는 맞은 놓음이 쌓은 줄 안에서만 공격을 받는다.
	if _cleared_now > 0 and on_clear.is_valid():
		on_clear.call(_cleared_now)
	_cleared_now = 0
	return ok


## 줄을 지웠다 — LEVEL 목표 줄·셔터 대신 상대에게 방해 줄.
func _classic_line_progress(cleared: int) -> void:
	_cleared_now += cleared


## 대전은 LEVEL 판이 하나뿐이다 — 깔린 방해 블록 없이 빈 우물에서 시작한다.
func _classic_setup_level(_n: int) -> void:
	level = 1
	level_lines = 0
	level_garbage = 0
	grid.clear()
	cracked.clear()
	ore.clear()
	loose.clear()
	piece_type = ""


func _classic_announce_level() -> void:
	EventBus.level_changed.emit(level)


func classic_skip_level() -> bool:
	return false


func _fever_gain(_amount: float) -> void:
	pass


func _kill_player() -> void:
	var was := playing
	super()
	if was:
		_send_state()
		stream.emit({"k": "die", "f": total_lines, "why": "crush"})


## 방해 줄 올리기 — 블록 차례가 시작될 때 한꺼번에(최대 RISE_MAX 줄). 우물 바닥에 회색 줄이
## 끼어들고 쌓인 블록(떨어지는 중인 블록 포함)이 그만큼 통째로 밀려 올라간다. 냥이가 블록에
## 걸리면 한 칸씩 같이 밀려 올라가고, 천장·블록에 막혀 밀 곳이 없으면 깔린다. 쌓인 블록이
## 우물 위로 넘치면 진다 (스테이지 모드의 패배와 같다).
func _rise_garbage() -> void:
	if not take_garbage.is_valid():
		return
	var batches: Array = take_garbage.call(Rules.RISE_MAX)
	var total := 0
	for b: Array in batches:
		var n := int(b[0])
		var hole := clampi(int(b[1]), 0, COLS - 1)
		_shift_up(n)
		for i in n:
			var y := rows - 1 - i
			for x in COLS:
				if x != hole:
					grid[Vector2i(x, y)] = GARBAGE
		total += n
	if total <= 0:
		return
	garbage_got += total
	var spill := false
	for c: Vector2i in grid:
		if c.y < 0:
			spill = true
			break
	# 냥이: 블록에 걸리면 한 칸씩 밀어 올린다 (올라온 줄 수까지).
	var pushed := 0
	while rect_hits_solid(player.rect()) and pushed < total and player.rect().position.y >= CELL:
		player.position.y -= CELL
		pushed += 1
	if pushed > 0:
		player.velocity.y = minf(player.velocity.y, 0.0)
	if spill or rect_hits_solid(player.rect()):
		row_flash.append([rows - total, 0.0])
		stream.emit({"k": "gin", "n": total})
		_send_grid()
		_kill_player()
		return
	row_flash.append([rows - total, 0.0])
	shake(6.0 + total * 1.5)
	GameState.haptic(0.5, 0.15)
	Sfx.play("impact", 0.8)
	stream.emit({"k": "gin", "n": total})
	_send_grid()


## 우물 안의 모든 것을 n 줄 위로 (격자 · 금 간 칸 · 떨어지는 중인 블록).
func _shift_up(n: int) -> void:
	var up := Vector2i(0, -n)
	var ng := {}
	var nc := {}
	for c: Vector2i in grid:
		ng[c + up] = grid[c]
		if cracked.has(c):
			nc[c + up] = cracked[c]
	grid = ng
	cracked = nc
	ore.clear()
	anchor.clear()
	for e: Dictionary in loose:
		e.p = Vector2i(e.p) + up
		e.f0 = int(e.f0) - n


func _process(delta: float) -> void:
	super(delta)
	if not playing or is_paused:
		return
	_stream_t += delta
	if _stream_t >= REC_STEP:
		_stream_t = 0.0
		_send_state()
		_send_grid()


func _send_state() -> void:
	if player == null:
		return
	var feet := player.position.y + Player.SIZE / 2.0
	stream.emit({"k": "s", "x": player.position.x / CELL, "y": feet / CELL, "f": total_lines,
			"ph": 1 if block_turn() else 0,
			"pt": Board.PIECES.find(piece_type) if piece_type != "" else -1,
			"pr": piece_rot, "px": piece_pos.x, "py": piece_pos.y})


func _send_grid() -> void:
	var now := {}
	for c: Vector2i in grid:
		now[c] = Feed.type_index(str(grid[c]))
	var e := Feed.diff(_shadow, now)
	if not e.is_empty():
		_shadow = now
		stream.emit(e)


# 용암·기록선은 그리지 않는다 (스테이지 우물이라 원래 안 그리지만 혹시 몰라 막아 둔다).
func _draw_lava(_w: float) -> void:
	pass


func _draw_near_heat(_w: float) -> void:
	pass


func _draw_lava_gauge(_w: float) -> void:
	pass


func _draw_record_line(_w: float) -> void:
	pass
