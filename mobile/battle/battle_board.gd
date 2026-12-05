extends EscapeBoard
## 대전 판 — 무한의 계단 우물(턴 규칙)에서 용암·피버타임·골드 블록·부활을 끄고,
## 4명이 같은 시드의 7-bag 블록 순서를 받으며, 줄을 지우면 상대에게 방해 줄을 보내고
## 받은 방해 줄은 다음 블록 차례가 시작될 때 바닥 쪽에서 올라온다. docs/systems/battle.md.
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
var lift_px := 0.0  # 방해 줄에 밀려 올라간 거리 — 층수에서 뺀다
var garb_top := PIT_ROWS  # 방해 줄 맨 윗줄
var garbage_got := 0
var placed := 0
var piece_no := 0  # 지금 블록이 판 블록 순서의 몇 번째인가 (1부터) — 상대가 순서를 맞춰 본다
var _bag_rng := RandomNumberGenerator.new()
var _shadow := {}
var _stream_t := 0.0


func start_game() -> void:
	_bag_rng.seed = seed_value
	lift_px = 0.0
	garb_top = PIT_ROWS
	garbage_got = 0
	placed = 0
	piece_no = 0
	_shadow = {}
	_stream_t = 0.0
	clear_floors = true  # 줄을 지우면 지운 만큼 층이 오른다 (battle.md 1절)
	fever_gauge = 0.0
	fever_time = 0.0
	super()
	lava_y = 1e12  # 용암 없음 — 방해 줄이 그 자리를 맡는다
	piece_ore = -1
	# 대전에서는 냥이 능력치가 모두 같다 (모양·꾸미기만 다름).
	player.stat_speed = 1.0
	player.stat_jump = 1.0
	player.stat_dash = 1.0
	player.stat_weight = 1.0
	player.stat_push = 2
	if cam and cam_x >= 0.0:
		cam.position.x = cam_x
		cam.reset_smoothing()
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
	var ok := super(t, r, pos, -1)
	placed += 1
	stream.emit({"k": "place", "n": placed, "i": piece_no, "t": Feed.type_index(t), "r": r, "x": pos.x, "y": pos.y,
			"c": total_lines - before})
	_send_grid()
	return ok


## 줄을 지웠다 — 용암 밀기·피버 대신 상대에게 방해 줄.
func _endless_line_reward(cleared: int) -> void:
	if on_clear.is_valid():
		on_clear.call(cleared)


func _fever_gain(_amount: float) -> void:
	pass


func _kill_player() -> void:
	var was := playing
	super()
	if was:
		_send_state()
		stream.emit({"k": "die", "f": best_height, "why": "crush"})


## 무한 카메라만 남긴다 (용암·피버 없음).
func _update_endless(_delta: float) -> void:
	if not playing or cam == null:
		return
	var vp := get_viewport_rect().size
	var usable := vp.y - portrait_deck + 30.0 if vp.y > vp.x else vp.y
	var cam_offset := (usable / 1.5 - vp.y / 2.0) / view_zoom
	var cam_floor := rows * CELL + CELL * 1.6 - (_view_bottom_sy() - vp.y / 2.0) / view_zoom
	cam.position.y = minf(player.position.y - cam_offset, cam_floor)
	if cam_x >= 0.0:
		cam.position.x = cam_x
	_track_height(player.position.y + Player.SIZE / 2.0)


## 층수 = 바닥에서 발까지 − 방해 줄에 밀려 올라간 만큼 (받은 줄이 층수를 주지 않게)
## + 지운 줄 수 (floor_bonus, escape_board._clear_floor_gain).
func _track_height(feet: float) -> void:
	var h := int(round((rows * CELL - feet - lift_px) / CELL))
	if h <= climb_height:
		return
	_add_score((h - climb_height) * HEIGHT_SCORE)
	climb_height = h
	best_height = climb_height + floor_bonus
	EventBus.height_changed.emit(best_height)


## 방해 줄 올리기 — 블록 차례가 시작될 때 한꺼번에(최대 RISE_MAX 줄). 냥이 발밑에서
## RISE_GAP 줄보다 먼 아래에는 올라오지 않는다. 냥이가 그 줄 안이면 같이 밀려 올라가고,
## 머리 위가 막혀 밀 곳이 없을 때만 깔린다.
func _rise_garbage() -> void:
	if not take_garbage.is_valid():
		return
	var batches: Array = take_garbage.call(Rules.RISE_MAX)
	var total := 0
	for b: Array in batches:
		var n := int(b[0])
		var hole := clampi(int(b[1]), 0, COLS - 1)
		var feet := player.position.y + Player.SIZE / 2.0
		var feet_row := int(floor(feet / CELL + 0.01))
		var base := mini(garb_top, feet_row + Rules.RISE_GAP)
		for i in n:
			var y := base - 1 - i
			for x in COLS:
				var c := Vector2i(x, y)
				cracked.erase(c)
				ore.erase(c)
				anchor.erase(c)
				if x == hole:
					grid.erase(c)
				else:
					grid[c] = GARBAGE
		garb_top = base - n
		total += n
		var top := float(garb_top) * CELL
		if feet > top + 0.5:
			var push := feet - top
			player.position.y -= push
			lift_px += push
			player.velocity.y = 0.0
			if rect_hits_solid(player.rect()):
				_send_grid()
				_kill_player()
				return
	if total <= 0:
		return
	garbage_got += total
	row_flash.append([garb_top, 0.0])
	shake(6.0 + total * 1.5)
	GameState.haptic(0.5, 0.15)
	Sfx.play("impact", 0.8)
	stream.emit({"k": "gin", "n": total})
	_send_grid()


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
	stream.emit({"k": "s", "x": player.position.x / CELL, "y": feet / CELL, "f": best_height,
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


# 용암·기록선은 그리지 않는다.
func _draw_lava(_w: float) -> void:
	pass


func _draw_near_heat(_w: float) -> void:
	pass


func _draw_lava_gauge(_w: float) -> void:
	pass


func _draw_record_line(_w: float) -> void:
	pass
