extends EscapeBoard
## 대전 판 — 무한의 계단 우물(위로 열린 10칸 폭, 아래에서 용암)에서 피버·폭탄·골드 블록·부활을 끄고,
## 4명이 같은 시드의 7-bag 블록 순서를 받는다. 용암은 혼자 하는 무한의 계단 곡선을 따르되 판 시간으로도
## 빨라진다(Rules.lava_speed). **방해 = 뿌요뿌요식 방해 막대**(2026-12-09 원더): 층을 ATK_FLOORS 층 오를
## 때마다 다른 모든 사람에게 막대를 보내고, 받은 막대는 경고 뒤 하늘에서 떨어져 가장 높은 블록에 걸린다.
## 막대에 깔리면 탈락 — 숨거나(나보다 높은 블록이 있으면 거기 걸린다) 무기 스킬로 쳐서 뚫는다.
## 줄 지우기는 방해가 아니다. (2026-12-09 원더 "대전 모드의 베이스는 무한계단" — 2026-12-06 의 스테이지 우물에서 되돌림.)
## docs/systems/battle.md. 내 판의 진행을 상대 판 스트림(board_feed.gd 모양)으로도 내보낸다.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

## 내 판의 스트림 메시지 (board_feed.gd 머리 주석의 모양)
signal stream(e: Dictionary)

var seed_value := 1
## 카메라 가운데 x (월드) — 세로 화면에서 우물을 왼쪽에 두려고 battle_main 이 정한다. 음수 = 가운데
var cam_x := -1.0
## 받을 방해 막대를 꺼낸다: func(max) -> [[개수, 안 씀], ...]
var take_garbage: Callable
## 받을 방해 막대가 몇 개 쌓였나: func() -> int
var pending_rows: Callable
## 줄을 지웠다: func(지운 줄 수) — 방해 이벤트는 아니다 (경기 쪽 report_clear 는 아무것도 안 한다)
var on_clear: Callable
## 층을 올라 방해 이벤트가 생겼다: func(보낼 막대 수)
var on_climb: Callable
var garbage_got := 0  # 받은 방해 막대 수
## 지금 받은 방해 막대 — {} = 없음. {"y": 윗줄(칸, 실수), "s": BAR_WARN_S/FALL_S/LAND_S, "t": 그 상태로 흐른 초,
## "holes": {열: true} 무기로 뚫린 칸}. 한 번에 하나, 다음 것은 BAR_GAP 뒤.
var bar := {}
var bar_wait := 0.0
var _die_why := ""
var placed := 0
var piece_no := 0  # 지금 블록이 판 블록 순서의 몇 번째인가 (1부터) — 상대가 순서를 맞춰 본다
var match_t := 0.0  # 판 시간 (용암 속도의 바닥, Rules.TIME_FLOORS)
var _paid_floors := 0  # 층 오르기 공격을 낸 층수
var _cleared_now := 0  # 이번 블록이 지운 줄 — "place" 를 보낸 뒤에 공격으로 넘긴다
var _bag_rng := RandomNumberGenerator.new()
var _shadow := {}
var _stream_t := 0.0


func start_game() -> void:
	_bag_rng.seed = seed_value
	garbage_got = 0
	placed = 0
	piece_no = 0
	match_t = 0.0
	_paid_floors = 0
	_cleared_now = 0
	_shadow = {}
	_stream_t = 0.0
	bar = {}
	bar_wait = 0.0
	_die_why = ""
	clear_floors = true  # 줄을 지우면 지운 만큼 층이 오른다 — 혼자 하는 무한(모바일)과 같다
	no_fever = true
	bombs = false  # 폭탄은 혼자 하는 무한 고유 — 대전은 상대의 공격이 그 몫이다
	fever_gauge = 0.0
	fever_time = 0.0
	super()  # GameState.mode = 무한의 계단 (battle_main)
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
	_pay_climb()
	return ok


## 줄을 지웠다 — 혼자 하는 무한처럼 용암을 밀어내고(LAVA_PUSH), 지운 만큼 상대에게 공격.
func _endless_line_reward(cleared: int) -> void:
	super(cleared)
	_cleared_now += cleared


func _fever_gain(_amount: float) -> void:
	pass


## 층을 오른 만큼 공격을 낸다 (ATK_FLOORS 층마다 CLIMB_SEND 줄). 받는 쪽 검사기가 층수를 먼저 알도록
## 상태(s)를 먼저 보내고 공격을 낸다.
func _pay_climb() -> void:
	if best_height <= _paid_floors:
		return
	var send := Rules.climb_send(_paid_floors, best_height)
	_paid_floors = best_height
	if send > 0 and on_climb.is_valid() and playing:
		_send_state()
		on_climb.call(send)


## 용암 속도 — 혼자 하는 무한의 계단 곡선을 max(층수, 판 시간 × TIME_FLOORS) 로 (battle.md 1절).
func _lava_speed() -> float:
	return Rules.lava_speed(best_height, match_t)


## 무한 카메라는 그대로, 가로 자리만 대전 배치(cam_x)로.
func _follow_cam(delta: float) -> void:
	super(delta)
	if cam and cam_x >= 0.0:
		cam.position.x = cam_x


func _kill_player() -> void:
	var was := playing
	var feet := player.position.y + Player.SIZE / 2.0 if player != null else 0.0
	var why := _die_why if _die_why != "" else ("lava" if feet > lava_y - 0.5 else "crush")
	super()
	if was:
		_send_state()
		stream.emit({"k": "die", "f": best_height, "why": why})


# --- 방해 막대 (뿌요뿌요식, 2026-12-09 원더 — battle.md 2절) ----------------------------

const BAR_WARN_S := 0
const BAR_FALL_S := 1
const BAR_LAND_S := 2
const BAR_COLOR := Color("8a8f9c")  # 회색 (예전 방해 줄과 같은 색)


func _bar_step(delta: float) -> void:
	if bar.is_empty():
		bar_wait = maxf(bar_wait - delta, 0.0)
		if bar_wait <= 0.0 and pending_rows.is_valid() and int(pending_rows.call()) > 0:
			_bar_begin()
		return
	bar.t = float(bar.t) + delta
	match int(bar.s):
		BAR_WARN_S:
			bar.y = _bar_top_row()  # 경고 동안은 화면 맨 위(또는 가장 높은 블록 위)에 붙어 있다
			if float(bar.t) >= Rules.BAR_WARN:
				bar.s = BAR_FALL_S
				bar.t = 0.0
				Sfx.play("harddrop", 0.8)
		BAR_FALL_S:
			# 걸릴 줄 L = 막대가 내려갈 수 있는 가장 낮은 윗줄 (L+1 줄이 막힌다)
			var y0 := float(bar.y)
			var land := int(floor(y0))
			while land < rows and not _bar_blocked(land + 1):
				land += 1
			var ny := minf(y0 + Rules.BAR_SPEED * delta, float(land))
			bar.y = ny
			if _bar_hits_cat():
				_bar_crush()
				return
			if ny >= float(land) - 0.001:
				bar.y = float(land)
				_bar_land()
		BAR_LAND_S:
			if float(bar.t) >= Rules.BAR_HOLD:
				_bar_shatter()


## 받을 막대 하나를 꺼내 경고를 시작한다.
func _bar_begin() -> void:
	var got: Array = take_garbage.call(1) if take_garbage.is_valid() else []
	if got.is_empty():
		return
	bar = {"y": _bar_top_row(), "s": BAR_WARN_S, "t": 0.0, "holes": {}}
	garbage_got += 1
	Sfx.play("error", 0.7)
	GameState.haptic(0.35, 0.12)
	stream.emit({"k": "gin", "n": 1})
	_send_state()


## 막대가 나오는 줄 — 화면 맨 위 한 칸 위, 그보다 높이 솟은 블록이 있으면 그 위.
func _bar_top_row() -> float:
	var top := int(floor(_view_top_y() / CELL)) - 1
	for c: Vector2i in grid:
		top = mini(top, c.y - 1)
	return float(top)


## 막대가 row 줄로 내려가면 막히는가 — 뚫리지 않은 열 중 하나라도 블록(·떨어지는 블록)·바닥에 닿으면.
func _bar_blocked(row: int) -> bool:
	if row >= rows:
		return true
	var holes: Dictionary = bar.holes
	var cells: Array = []
	for x in COLS:
		if holes.has(x):
			continue
		var c := Vector2i(x, row)
		if grid.has(c):
			return true
		cells.append(c)
	return _cells_hit_loose(cells, -1)


## 떨어지는 막대가 냥이에 닿았나 — 냥이 몸 가운데 열이 뚫려 있으면 그 구멍으로 빠진다.
func _bar_hits_cat() -> bool:
	if player == null or not player.alive:
		return false
	var r := player.rect().grow(-CRUSH_MARGIN)
	var top := float(bar.y) * CELL
	if r.position.y >= top + CELL or r.end.y <= top:
		return false
	var col := int(floor(player.position.x / CELL))
	return not (bar.holes as Dictionary).has(col)


func _bar_crush() -> void:
	_bar_burst(1.0)
	bar = {}
	_die_why = "bar"
	_kill_player()


func _bar_land() -> void:
	bar.s = BAR_LAND_S
	bar.t = 0.0
	var cells: Array = []
	for x in COLS:
		if not (bar.holes as Dictionary).has(x):
			cells.append(Vector2i(x, int(round(float(bar.y)))))
	_impact(cells, BAR_COLOR, 1.0)
	_send_state()


## 걸린 막대가 부서져 사라진다 (격자에는 남지 않는다).
func _bar_shatter() -> void:
	_bar_burst(0.8)
	Sfx.play("break", 0.8)
	bar = {}
	bar_wait = Rules.BAR_GAP
	_send_state()


func _bar_burst(power: float) -> void:
	for x in COLS:
		if (bar.holes as Dictionary).has(x):
			continue
		var c := Vector2i(x, int(round(float(bar.y))))
		_spawn_shards(_cell_rect(c).get_center(), BAR_COLOR, 3, power)
		break_fx.append([c, 0.0])
	shake(6.0 * power)


## 지금 막대의 칸 (뚫린 칸 빼고, 그리는 줄은 실수 y).
func bar_cells() -> Array:
	var out: Array = []
	if bar.is_empty():
		return out
	for x in COLS:
		if not (bar.holes as Dictionary).has(x):
			out.append(x)
	return out


# 무기 — 날아가는 막대(경고·떨어짐)도 맞는다. 맞은 칸은 뚫리고, 그 아래 냥이는 안전하다.
func _weapon_trace(o: Vector2, dir: Vector2, reach: float, want: int) -> Array:
	var tr: Array = super(o, dir, reach, want)
	if bar.is_empty() or int(bar.s) == BAR_LAND_S:
		return tr
	dir = dir.normalized()
	var top := float(bar.y) * CELL
	var d := Player.SIZE * 0.45
	var stop := float(tr[1])
	while d <= stop:
		var p := o + dir * d
		if p.y >= top and p.y < top + CELL and p.x >= 0.0 and p.x < COLS * CELL:
			var col := int(floor(p.x / CELL))
			if not (bar.holes as Dictionary).has(col):
				var hits: Array = tr[0]
				hits.append([d, {"bar": col}])
				hits.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
				while hits.size() > want:
					hits.pop_back()
				return [hits, stop if hits.size() < want else float(hits.back()[0])]
		d += CELL * 0.2
	return tr


func _weapon_paw(o: Vector2, f: float, lv: int) -> void:
	super(o, f, lv)
	if bar.is_empty() or int(bar.s) == BAR_LAND_S:
		return
	var r := Weapons.stat("paw", "reach", lv) / 10.0 * CELL
	var arc := deg_to_rad(float(Weapons.stat("paw", "arc", lv)))
	var t := deg_to_rad(Weapons.PAW_TILT)
	var mid := Vector2(f * cos(t), -sin(t))
	for x in COLS:
		var v := Vector2((x + 0.5) * CELL, (float(bar.y) + 0.5) * CELL) - o
		if v.length() <= r and absf(mid.angle_to(v)) <= arc * 0.5 + 0.05:
			weapon_hits.append([PAW_WINDUP, {"bar": x}])


func _weapon_land(target: Variant) -> void:
	if target is Dictionary and (target as Dictionary).has("bar"):
		if bar.is_empty() or int(bar.s) == BAR_LAND_S:
			return
		var col := int(target.bar)
		if (bar.holes as Dictionary).has(col):
			return
		bar.holes[col] = true
		var c := Vector2i(col, int(floor(float(bar.y))))
		_spawn_shards(_cell_rect(c).get_center() + Vector2(0.0, fposmod(float(bar.y), 1.0) * CELL), BAR_COLOR, 4, 1.2)
		weapon_breaks += 1
		Sfx.play("break", 1.1)
		if bar_cells().is_empty():
			bar = {}
			bar_wait = Rules.BAR_GAP
		_send_state()
		return
	super(target)


func _draw() -> void:
	super()
	if bar.is_empty():
		return
	var y := float(bar.y) * CELL
	if int(bar.s) == BAR_WARN_S:
		# 경고: 막대가 떨어질 너비에 빨간 띠 + 화면 맨 위의 막대가 깜빡인다
		var blink := 0.5 + 0.5 * sin(float(bar.t) * TAU * 3.0)
		var top := _view_top_y()
		var bottom := _view_bottom_y()
		draw_rect(Rect2(0.0, top, COLS * CELL, bottom - top), Color(1.0, 0.25, 0.2, 0.08 + 0.08 * blink))
		for x in COLS:
			if not (bar.holes as Dictionary).has(x):
				var p := Vector2(x * CELL, maxf(y, top - CELL * 0.35))
				draw_set_transform(Vector2.ZERO)
				paint_block(self, p, CELL, BAR_COLOR.lerp(Color("ff5a4e"), blink * 0.6))
		return
	for x in COLS:
		if not (bar.holes as Dictionary).has(x):
			paint_block(self, Vector2(x * CELL, y), CELL, BAR_COLOR)


func _process(delta: float) -> void:
	super(delta)
	if not playing or is_paused:
		return
	match_t += delta
	_pay_climb()
	if hitstop <= 0.0:
		_bar_step(delta)
		if not bar.is_empty():
			queue_redraw()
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
			"lv": snappedf(lava_y / CELL, 0.01),
			"ph": 1 if block_turn() else 0,
			"pt": Board.PIECES.find(piece_type) if piece_type != "" else -1,
			"pr": piece_rot, "px": piece_pos.x, "py": piece_pos.y,
			"br": [] if bar.is_empty() else [snappedf(float(bar.y), 0.01), int(bar.s), _hole_bits()]})


func _hole_bits() -> int:
	var b := 0
	for x: int in bar.holes:
		b |= 1 << x
	return b


func _send_grid() -> void:
	var now := {}
	for c: Vector2i in grid:
		now[c] = Feed.type_index(str(grid[c]))
	var e := Feed.diff(_shadow, now)
	if not e.is_empty():
		_shadow = now
		stream.emit(e)


# 기록선은 그리지 않는다 (혼자 하는 판의 내 최고 기록 — 대전과 상관없다).
func _draw_record_line(_w: float) -> void:
	pass
