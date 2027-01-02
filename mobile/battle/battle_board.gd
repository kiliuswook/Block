extends EscapeBoard
## 대전 판 — 무한의 계단 우물(위로 열린 10칸 폭, 아래에서 용암)에서 피버·폭탄·골드 블록·부활을 끄고,
## 4명이 같은 시드의 7-bag 블록 순서를 받는다. 용암은 혼자 하는 무한의 계단 곡선을 따르되 판 시간으로도
## 빨라진다(Rules.lava_speed). **방해 = 뿌요뿌요식 방해 막대**(2026-12-09 원더): 층을 ATK_FLOORS 층 오를
## 때마다 다른 모든 사람에게 막대를 보내고, 받은 막대는 경고 뒤 하늘에서 떨어진다. 막대 칸은 중간에 부서지지
## 않고 칸마다 따로 제 열의 블록·바닥까지 떨어져 방해 블록으로 쌓인다(2026-12-09 원더 개선). 막대에는 피할 빈 칸이
## 있고 판 시간이 갈수록 줄어 마지막엔 꽉 찬다. 칸에 깔리면 탈락 — 빈 칸·처마 밑으로 숨거나 무기 스킬로 친다.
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
## 지금 받은 방해 막대 — {} = 없음. {"y": 떨어지는 칸들의 윗줄(칸, 실수 — 같이 출발해 같은 속도라 하나),
## "v": 속도(칸/초), "s": BAR_WARN_S/FALL_S, "t": 그 상태로 흐른 초, "gaps": {열: true} 처음부터 빈 칸,
## "holes": {열: true} 지금 떨어지고 있지 않은 열(빈 칸 + 무기로 부순 칸 + 이미 쌓인 칸)}.
## 한 번에 하나, 다음 것은 앞 막대가 다 쌓이고 BAR_GAP 뒤.
var bar := {}
var bar_wait := 0.0
## 떨어지는 블록 위에 멈춘 방해 칸 — 받침이 내려가면 같이 내려가고, 받침이 없어지면 다시 떨어진다(물리 항상).
## 바닥·박힌 블록 위에 멈추면 그때 격자의 방해 블록("G")이 된다. 각 항목 {"x": 열, "y": 윗변 줄(실수), "v": 낙하 속도}.
var ride: Array = []
var _die_why := ""
var placed := 0
var piece_no := 0  # 지금 블록이 판 블록 순서의 몇 번째인가 (1부터) — 상대가 순서를 맞춰 본다
var match_t := 0.0  # 판 시간 (용암 속도의 바닥, Rules.TIME_FLOORS)
var _paid_floors := 0  # 층 오르기 공격을 낸 층수
var _cleared_now := 0  # 이번 블록이 지운 줄 — "place" 를 보낸 뒤에 공격으로 넘긴다
var _bag_rng := RandomNumberGenerator.new()
var _gap_rng := RandomNumberGenerator.new()
var _shadow := {}
var _stream_t := 0.0


func start_game() -> void:
	_bag_rng.seed = seed_value
	_gap_rng.seed = seed_value * 7919 + 17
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
	ride = []
	_die_why = ""
	clear_floors = true  # 줄을 지우면 지운 만큼 층이 오른다 — 혼자 하는 무한(모바일)과 같다
	no_fever = true
	hazards = true  # 가시 블록·번개·불덩이 (2026-12-09 원더 "폭탄 블록 같은 방해요소 2~3가지" — docs/systems/hazards.md)
	bombs = true  # 무한의 계단 폭탄 그대로 (2026-12-09 원더 "일반 대전에도 동일하게") — 10층부터, docs/systems/endless_bomb.md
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


## 부활 — 한 판에 Rules.REVIVES 번(지금 1번, escape_board 의 revived 한 번과 같다). battle_main 이 REVIVE_WAIT 뒤 부른다.
func can_revive() -> bool:
	return Rules.REVIVES > 0 and super()


func revive() -> bool:
	if not super():
		return false
	bar = {}
	bar_wait = 0.0
	if haz != null:
		haz.reset()  # 떨어지던 가시·번개·불덩이도 치운다 — 일어나자마자 맞지 않게
	_die_why = ""
	_send_state()
	stream.emit({"k": "rv"})
	return true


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


func _merge_piece(t: String, r: int, pos: Vector2i, _ore_idx := -1, spike := false, gone := 0) -> bool:
	var before := total_lines
	_cleared_now = 0
	var ok := super(t, r, pos, -1, spike, gone)
	placed += 1
	stream.emit({"k": "place", "n": placed, "i": piece_no, "t": Feed.type_index(t), "r": r, "x": pos.x, "y": pos.y,
			"c": total_lines - before, "g": gone})  # g = 장비에 부서져 빠진 모양 칸 비트 (2026-12-15)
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
	return Rules.lava_speed(best_height, match_t, diff_head)


## 무한 카메라는 그대로, 가로 자리만 대전 배치(cam_x)로.
func _follow_cam(delta: float) -> void:
	super(delta)
	if cam and cam_x >= 0.0:
		cam.position.x = cam_x


## 방해 요소(폭탄·가시·번개·불덩이)에 맞으면 즉사 — 상대에게는 그 까닭으로 알린다.
func hazard_kill(_p: Player, why: String) -> void:
	if _die_why == "":
		_die_why = why
	_kill_player()


func _kill_player() -> void:
	var was := playing
	var feet := player.position.y + Player.SIZE / 2.0 if player != null else 0.0
	var why := _die_why if _die_why != "" else ("lava" if feet > lava_y - 0.5 else "crush")
	if topped_out:
		why = "top"  # 블록 아웃 — 부활 없이 탈락 (escape_board.topout_rules)
	super()
	if was:
		_send_state()
		if can_revive():
			stream.emit({"k": "down"})  # 쓰러졌지만 부활이 남았다 — 탈락이 아니다
		else:
			stream.emit({"k": "die", "f": best_height, "why": why})


# --- 방해 막대 (뿌요뿌요식, 2026-12-09 원더 — battle.md 2절) ----------------------------

const BAR_WARN_S := 0
const BAR_FALL_S := 1
const BAR_COLOR := EscapeBoard.GARBAGE_COLOR  # 회색 — 쌓이면 격자의 방해 블록("G")이 된다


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
				bar.v = Rules.BAR_V0
				Sfx.play("harddrop", 0.8)
		BAR_FALL_S:
			_bar_fall(delta)


## 칸마다 따로 떨어진다 — 모두 같은 줄·같은 속도로 내려가고, 열마다 받칠 것(블록·떨어지는 블록·바닥)에 닿으면
## 그 자리에 방해 블록으로 쌓인다. 떨어지는 칸이 냥이 몸에 닿으면 깔려 탈락.
func _bar_fall(delta: float) -> void:
	var y0 := float(bar.y)
	bar.v = minf(float(bar.v) + Rules.BAR_G * delta, Rules.BAR_VMAX)
	var ny := y0 + float(bar.v) * delta
	var landed: Array = []
	for x in bar_cells():
		var land := _bar_land_row(x, int(floor(y0)))
		if ny >= float(land) - 0.001:
			landed.append(Vector2i(x, land))
	bar.y = ny
	var stop := {}
	for c: Vector2i in landed:
		stop[c.x] = c.y
	for x in bar_cells():  # 지나가며 닿은 째깍 폭탄은 곧바로 터진다 (2026-12-28)
		jam_touch(Rect2(x * CELL, (float(stop[x]) if stop.has(x) else ny) * CELL, CELL, CELL))
	# 아직 떨어지는 칸이 냥이에 닿았나 (쌓일 칸은 그 자리에서 본다)
	if _bar_hits_cat(landed):
		_bar_crush()
		return
	if not landed.is_empty():
		for c: Vector2i in landed:
			bar.holes[c.x] = true
			var below := c + Vector2i(0, 1)
			if below.y < rows and not grid.has(below):
				ride.append({"x": c.x, "y": float(c.y), "v": 0.0})  # 떨어지는 블록·방해 칸 위 — 같이 내려간다
			else:
				grid[c] = GARBAGE
				jam_settled(c)  # 아래가 폭탄이면 곧바로 터진다 (2026-12-28 원더)
		_impact(landed, BAR_COLOR, 0.7)
		Sfx.play("land", 0.9)
		if player != null and player.alive and rect_hits_solid(player.rect().grow(-CRUSH_MARGIN)):
			_free_player_from_grid()  # 옆 열에 쌓인 칸에 몸이 걸쳤으면 밀어내기(못 밀면 깔림)
		_send_grid()
	if bar_cells().is_empty():
		bar = {}
		bar_wait = Rules.BAR_GAP
	_send_state()


## x 열에서 from 줄부터 내려가 칸이 멈출 줄 — 바로 아래(줄+1)가 블록·떨어지는 블록·바닥이면 거기.
func _bar_land_row(x: int, from: int) -> int:
	var r := from
	while r + 1 < rows and not grid.has(Vector2i(x, r + 1)) and not _cells_hit_loose([Vector2i(x, r + 1)], -1) 			and _ride_index(Vector2i(x, r + 1)) < 0:
		r += 1
	return r


# --- 떨어지는 블록 위의 방해 칸 (2026-12-09 원더 "방해블록은 물리가 항상 적용") -------------------

## c 칸을 차지한 방해 칸 번호 (-1 = 없음). 떨어지는 중이면 걸친 두 줄 다 차지한다.
func _ride_index(c: Vector2i, skip := -1) -> int:
	for i in ride.size():
		if i == skip or int(ride[i].x) != c.x:
			continue
		var y := float(ride[i].y)
		if c.y == int(floor(y + 0.001)) or c.y == int(ceil(y - 0.001)):
			return i
	return -1


## 아래부터 한 칸씩: 받침(떨어지는 블록·방해 칸)이 한 칸 내려갔으면 같이 내려가고, 받침이 없으면
## 막대와 같은 중력으로 떨어지고, 바닥·박힌 블록에 닿으면 격자의 방해 블록이 된다.
func _ride_step(delta: float) -> void:
	if ride.is_empty():
		return
	ride.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.y) > float(b.y))
	var moved := false
	var to_grid: Array = []
	for i in ride.size():
		var r: Dictionary = ride[i]
		var x := int(r.x)
		if float(r.v) > 0.0:
			var land := _ride_land_row(x, int(floor(float(r.y) + 0.001)), i)
			r.v = minf(float(r.v) + Rules.BAR_G * delta, Rules.BAR_VMAX)
			var ny := float(r.y) + float(r.v) * delta
			if ny >= float(land) - 0.001:
				r.y = float(land)
				r.v = 0.0
			else:
				r.y = ny
			moved = true
			continue
		var row := int(round(float(r.y)))
		var below := Vector2i(x, row + 1)
		if below.y >= rows or grid.has(below):
			to_grid.append(i)
		elif _cells_hit_loose([below], -1) or _ride_index(below, i) >= 0:
			pass  # 받침 위에 그대로
		elif _cells_hit_loose([below + Vector2i(0, 1)], -1) or _ride_index(below + Vector2i(0, 1), i) >= 0:
			r.y = float(row + 1)  # 받침이 한 칸 내려갔다 — 같이 내려간다
			moved = true
		else:
			r.v = Rules.BAR_V0  # 받침이 없어졌다 — 다시 떨어진다
	if not to_grid.is_empty():
		var cells: Array = []
		for k in range(to_grid.size() - 1, -1, -1):
			var r: Dictionary = ride[to_grid[k]]
			var c := Vector2i(int(r.x), int(round(float(r.y))))
			grid[c] = GARBAGE
			jam_settled(c)
			cells.append(c)
			ride.remove_at(to_grid[k])
		_impact(cells, BAR_COLOR, 0.4)
		if player != null and player.alive and rect_hits_solid(player.rect().grow(-CRUSH_MARGIN)):
			_free_player_from_grid()
		_send_grid()
	if moved:
		for r: Dictionary in ride:
			jam_touch(Rect2(float(r.x) * CELL, float(r.y) * CELL, CELL, CELL))
		if _ride_hits_cat():
			_die_why = "bar"
			_kill_player()
		queue_redraw()


## x 열에서 from 줄부터 내려가 멈출 줄 (자기 자신 i 는 빼고 본다).
func _ride_land_row(x: int, from: int, i: int) -> int:
	var r := from
	while r + 1 < rows and not grid.has(Vector2i(x, r + 1)) and not _cells_hit_loose([Vector2i(x, r + 1)], -1) 			and _ride_index(Vector2i(x, r + 1), i) < 0:
		r += 1
	return r


func _ride_rect(r: Dictionary) -> Rect2:
	return Rect2(float(r.x) * CELL, float(r.y) * CELL, CELL, CELL)


func _ride_hits_cat() -> bool:
	if player == null or not player.alive:
		return false
	var pr := player.rect().grow(-crush_margin())  # 봐주기: 몸 가장자리만 걸치면 산다
	for r: Dictionary in ride:
		if pr.intersects(_ride_rect(r)):
			return true
	return false


## 떨어지는 블록이 방해 칸에 막힌다 (위에서 내려오는 블록이 그 위에 앉는다).
func _loose_blocked(i: int, dir: Vector2i) -> bool:
	if super(i, dir):
		return true
	if ride.is_empty():
		return false
	var e: Dictionary = loose[i]
	for c: Vector2i in _loose_cells_at(e, e.p + dir):
		if _ride_index(c) >= 0:
			return true
	return false


## 방해 칸은 떨어지는 블록을 막는다 (escape_board._rests_on_falling).
func _solid_for_loose(c: Vector2i) -> bool:
	return _ride_index(c) >= 0


## 냥이에게도 단단하다 — 밟고 설 수 있다.
func rect_hits_solid(r: Rect2) -> bool:
	if super(r):
		return true
	for e: Dictionary in ride:
		if r.intersects(_ride_rect(e)):
			return true
	return false


## 폭탄 3×3 안의 방해 칸도 부서진다.
func _bomb_explode(c: Vector2i, airborne_top := INF) -> void:
	super(c, airborne_top)
	var gone := false
	for i in range(ride.size() - 1, -1, -1):
		var q := Vector2i(int(ride[i].x), int(round(float(ride[i].y))))
		if absi(q.x - c.x) <= 1 and absi(q.y - c.y) <= 1:
			_spawn_shards(_cell_rect(q).get_center(), BAR_COLOR, 3, 1.4)
			ride.remove_at(i)
			gone = true
	if gone:
		_send_grid()


## 받을 막대 하나를 꺼내 경고를 시작한다. 빈 칸 수는 판 시간으로 정한다(Rules.bar_gaps).
func _bar_begin() -> void:
	var got: Array = take_garbage.call(1) if take_garbage.is_valid() else []
	if got.is_empty():
		return
	var gaps := Rules.bar_gap_cols(Rules.bar_gaps(match_t + Rules.head_time(diff_head)), _gap_rng)
	bar = {"y": _bar_top_row(), "s": BAR_WARN_S, "t": 0.0, "v": 0.0, "gaps": gaps, "holes": gaps.duplicate()}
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


## 떨어지는 칸(쌓일 칸 빼고)이 냥이 몸에 닿았나. 쌓일 칸은 멈출 자리에서 본다.
func _bar_hits_cat(landed: Array) -> bool:
	if player == null or not player.alive:
		return false
	var r := player.rect().grow(-crush_margin())  # 봐주기: 몸 가장자리만 걸치면 산다
	var stop := {}
	for c: Vector2i in landed:
		stop[c.x] = c.y
	for x in bar_cells():
		var y := float(stop[x]) if stop.has(x) else float(bar.y)
		if r.intersects(Rect2(x * CELL, y * CELL, CELL, CELL)):
			return true
	return false


func _bar_crush() -> void:
	_bar_burst(1.0)
	bar = {}
	_die_why = "bar"
	_kill_player()


func _bar_burst(power: float) -> void:
	for x in bar_cells():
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
func _weapon_movers() -> Array:
	var out: Array = super()
	for x: int in bar_cells():
		out.append([Rect2(x * CELL, float(bar.y) * CELL, CELL, CELL), {"bar": x}])
	for r: Dictionary in ride:
		out.append([_ride_rect(r), {"ride": r}])
	return out


func _weapon_land(target: Variant) -> void:
	if target is Dictionary and (target as Dictionary).has("bar"):
		if bar.is_empty():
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
	if target is Dictionary and (target as Dictionary).has("ride"):
		var r: Dictionary = target["ride"]
		var c := Vector2i(int(r.x), int(round(float(r.y))))
		for i in ride.size():
			if is_same(ride[i], r):
				ride.remove_at(i)
				_spawn_shards(_cell_rect(c).get_center(), BAR_COLOR, 4, 1.2)
				_add_score(BREAK_SCORE)
				weapon_breaks += 1
				Sfx.play("break", 1.1)
				_send_grid()
				return
		if str(grid.get(c, "")) == GARBAGE:
			super(c)  # 발사체가 날아가는 사이 앉았다
		return
	super(target)


func _draw() -> void:
	super()
	for r: Dictionary in ride:
		paint_block(self, Vector2(float(r.x) * CELL, float(r.y) * CELL), CELL, BAR_COLOR)
	if bar.is_empty():
		return
	var y := float(bar.y) * CELL
	if int(bar.s) == BAR_WARN_S:
		# 경고: 칸이 떨어질 열마다 빨간 띠(빈 칸 열은 비워 둔다 — 숨을 곳) + 화면 맨 위의 막대가 깜빡인다
		var blink := 0.5 + 0.5 * sin(float(bar.t) * TAU * 3.0)
		var top := _view_top_y()
		var bottom := _view_bottom_y()
		for x in COLS:
			if not (bar.holes as Dictionary).has(x):
				draw_rect(Rect2(x * CELL, top, CELL, bottom - top), Color(1.0, 0.25, 0.2, 0.08 + 0.08 * blink))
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
		_ride_step(delta)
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
			"ph": 1 if block_turn() and turn_ui() else 0,  # 상대 미니 우물의 블록 차례 깜빡임 — no_spin 판은 차례 없음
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
	for r: Dictionary in ride:
		now[Vector2i(int(r.x), int(round(float(r.y))))] = Feed.GARBAGE_T
	var e := Feed.diff(_shadow, now)
	if not e.is_empty():
		_shadow = now
		stream.emit(e)


# 기록선은 그리지 않는다 (혼자 하는 판의 내 최고 기록 — 대전과 상관없다).
func _draw_record_line(_w: float) -> void:
	pass
