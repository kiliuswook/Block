extends RefCounted
## 대전 AI 상대 — 스테이지 우물(닫힌 10×20) 턴 규칙을 가볍게 흉내 내는 판 하나를 혼자 굴리고, 그 결과를
## 상대 판 스트림(board_feed.gd)으로 내보낸다. 미니 판은 AI 인지 사람인지 모른 채 스트림만 그린다.
## 자리 고르기는 테트리스 AI 의 흔한 판 평가(높이 합 · 구멍 · 울퉁불퉁 · 지운 줄)에 냥이 안전을 더했다
## (2026-12-06 무한의 계단 → 스테이지 기준).
## 실력(skill 0~1)은 생각 시간 · 좋은 자리를 고를 확률 · 큰 실수 확률을 바꾼다 (battle_rules.gd).
## class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

const COLS := 10
const ROWS := 20  # 우물 바닥 (escape_board 의 PIT_ROWS) — 줄 0~19, 위로 넘치면 진다
const HALF := 0.39  # 냥이 판정 반폭 (칸)
const GRAVITY := 36.0  # 칸/초² (player.gd 2300px/s² ÷ 64)
const JUMP_V := 13.1  # 두 칸 남짓 (player.gd 840 ÷ 64)
const WALK := 5.2  # 칸/초 (player.gd 330px/s ÷ 64)
const GRACE := 0.6  # escape_board TURN_LAND_GRACE
const STATE_STEP := 0.1  # 상태 메시지 간격 (10Hz)
const MOVE_STEP := 0.12  # 블록 차례에 한 칸씩 옮겨 보이는 간격

enum { SPAWN, THINK, FALL, GRACE_T, DEAD }

var feed: Feed
var skill := 0.5
## 판 시간 (초) — 경기가 넣어 준다. 난이도 단계(pace)가 이것으로 정해진다.
var clock := 0.0
## 블록 차례가 시작될 때 받을 방해 줄 묶음을 꺼낸다: func(max_rows) -> [[줄 수, 구멍 열], ...]
var take_garbage: Callable
## 줄을 지웠다: func(지운 줄 수)
var on_clear: Callable
## 탈락했다: func(원인)
var on_die: Callable

var _bag_rng := RandomNumberGenerator.new()
var _rng := RandomNumberGenerator.new()
var _bag: Array = []
var _grid := {}  # Vector2i -> 종류 번호
var _shadow := {}
var _state := SPAWN
var _t := 0.0
var _think := 1.0
var _pt := -1
var _prot := 0
var _px := 3
var _py := 0.0
var _goal_x := 3
var _goal_rot := 0
## 회전·내리기 없음 (GameState.no_spin_rules, 사람과 같은 조건) — 블록은 무작위 열·방향에서 나와
## 기다림 없이 바로 떨어지고, AI 는 냥이만 움직여 피한다. docs/systems/no_spin.md
var no_spin := GameState.no_spin_rules
var _blunder := false
var _dodge := -1.0  # 블록이 냥이 자리로 떨어질 때 냥이 차례에 피할 곳 (열 가운데, -1 = 안 피함)
var _move_t := 0.0
var _cx := 5.0
var _cy := 20.0 - HALF
var _vx := 0.0
var _vy := 0.0
var _ground := true
var _target := 5.0
var _dir := 1
var _bonus := 0  # 지운 줄 수 (스트림 "f")
var _placed := 0
var _state_t := 0.0
var _since := 0.0  # 지금 블록이 나온 뒤 흐른 시간 (no_spin 블록 간격)


var _seed := 1


func setup(seed_value: int, ai_seed: int, s: float) -> void:
	_seed = seed_value
	_bag_rng.seed = seed_value
	_rng.seed = ai_seed
	skill = s
	_send_state()


func alive() -> bool:
	return _state != DEAD


## 지운 줄 수 (스트림 "f" — 이름은 무한의 계단 시절 그대로).
func floors() -> int:
	return _bonus


# --- 시간 ---------------------------------------------------------------------


func pace() -> int:
	return mini(int(clock / 20.0), 10)


func turn_time() -> float:
	return maxf(6.0 * pow(0.88, pace()), 3.0)  # 사람 판과 같은 바닥 (escape_board TURN_TIME_MIN)


## 냥이만 조작하는 판: 블록이 나오는 간격 (사람 판 escape_board.spawn_gap() 과 같은 값).
## AI 는 블록을 하나씩만 굴리므로, 앞 블록이 간격보다 오래 떨어지면 닿자마자 다음 블록이 나온다.
func spawn_gap() -> float:
	return maxf(2.0 * pow(0.9, pace()), 0.8)


func fall_interval() -> float:
	return maxf(0.26 * pow(0.86, pace()), 0.12)


func tick(delta: float) -> void:
	if _state == DEAD:
		return
	delta = minf(delta, 0.05)
	_t += delta
	_since += delta
	match _state:
		SPAWN:
			_spawn()
		THINK:
			_move_t += delta
			if _move_t >= MOVE_STEP:
				_move_t = 0.0
				if _prot != _goal_rot:
					_prot = _goal_rot
				elif _px != _goal_x:
					_px += signi(_goal_x - _px)
			if _t >= _think:
				_px = _goal_x
				_prot = _goal_rot
				if _dodge >= 0.0:
					_target = _dodge  # 냥이 차례: 블록이 떨어질 자리에서 비킨다
				_state = FALL
				_t = 0.0
		FALL:
			_tick_cat(delta)
			_py += delta / fall_interval()
			var land := _drop_y(_pt, _prot, _px, int(floorf(_py)))
			if land == -9999 or _py >= land:
				if land != -9999:
					_py = land
				_lock()
		GRACE_T:
			_tick_cat(delta)
			var settled := _ground and absf(_target - _cx) < 0.15
			if no_spin:
				if _since >= spawn_gap():
					_state = SPAWN
					_t = 0.0
			elif _t >= GRACE and (settled or _t > 2.5):
				_state = SPAWN
				_t = 0.0
	if _state == DEAD:
		return
	_state_t += delta
	if _state_t >= STATE_STEP:
		_state_t = 0.0
		_send_state()


# --- 블록 ---------------------------------------------------------------------


func _next_type() -> int:
	if _bag.is_empty():
		_bag = range(Board.PIECES.size())
		for i in range(_bag.size() - 1, 0, -1):
			var j := _bag_rng.randi_range(0, i)
			var tmp: int = _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = tmp
	return _bag.pop_back()


func _cells(t: int, rot: int, x: int, y: int) -> Array:
	var out: Array = []
	for c: Vector2i in Board.SHAPES[Board.PIECES[t]][rot]:
		out.append(Vector2i(x + c.x, y + c.y))
	return out


func _fits(t: int, rot: int, x: int, y: int) -> bool:
	for c: Vector2i in _cells(t, rot, x, y):
		if c.x < 0 or c.x >= COLS or c.y >= ROWS or _grid.has(c):
			return false
	return true


func _drop_y(t: int, rot: int, x: int, from_y: int) -> int:
	if not _fits(t, rot, x, from_y):
		return -9999
	var y := from_y
	while _fits(t, rot, x, y + 1):
		y += 1
	return y


func _feet_row() -> int:
	return int(floorf(_cy + HALF + 0.01))


func _spawn() -> void:
	_apply_garbage()
	if _state == DEAD:
		return
	_pt = _next_type()
	_since = 0.0
	_prot = _rng.randi_range(0, 3) if no_spin and Board.PIECES[_pt] != "O" else 0
	_px = clampi(int(_cx) - 1, 0, COLS - 3)
	var top := 0  # 우물 맨 윗줄에서 기다린다 (escape_board 스테이지 _spawn_row)
	_py = float(top)
	if no_spin:
		# 사람 판과 같다: 냥이 머리 위가 아니라 무작위 열에서, 기다림 없이 바로 떨어진다
		var cols: Array[int] = []
		for x in range(-3, COLS):
			if _fits(_pt, _prot, x, top):
				cols.append(x)
		if not cols.is_empty():
			_px = cols[_rng.randi_range(0, cols.size() - 1)]
	if not _fits(_pt, _prot, _px, top):
		# 냥이 둘레에서 들어갈 자리를 찾고, 어디에도 없을 때만 막혀 탈락 (블록 아웃)
		var ok := false
		for dx in [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7]:
			if _fits(_pt, _prot, _px + dx, top):
				_px += dx
				ok = true
				break
		if not ok:
			_die("top")
			return
	_choose(top)
	_think = Rules.ai_think(skill, turn_time(), _rng.randf())
	if no_spin:
		_think = 0.0  # 사람처럼 기다림 없이 바로 떨어진다
	_state = THINK
	_t = 0.0
	_move_t = 0.0


## 놓을 자리 고르기: 놓고 줄을 지운 뒤의 판을 평가한다 — 높이 합 · 구멍 · 울퉁불퉁 · 지운 줄
## (여러 줄일수록 공격이 세서 실력만큼 더 노린다) · 우물 위가 가까우면 큰 벌점 · 냥이가 갇히는 구덩이 벌점.
## 냥이 자리에 떨어질 블록은 냥이가 블록이 떨어지는 동안(냥이 차례) 걸어서 비킬 곳이 있을 때만 고른다 —
## 사람도 그렇게 한다. 큰 실수일 때만 피할 곳 없이 냥이 머리 위로 떨어뜨린다.
func _choose(top: int) -> void:
	var feet := _feet_row()
	var cat_lo := int(floorf(_cx - HALF))
	var cat_hi := int(floorf(_cx + HALF))
	_blunder = _rng.randf() < Rules.ai_blunder(skill)
	_dodge = -1.0
	var reach: Dictionary = _best_reach(feet)[2]  # 냥이가 걸어서 갈 수 있는 열
	var cc := clampi(int(_cx), 0, COLS - 1)
	var cands: Array = []  # [점수, x, rot, 피할 곳]
	for rot: int in ([_prot] if no_spin else [0, 1, 2, 3]):
		for x: int in ([_px] if no_spin else range(-2, COLS)):  # no_spin: 자리는 정해져 있고 피할 곳만 본다
			var y := _drop_y(_pt, rot, x, top)
			if y == -9999:
				continue
			var cells := _cells(_pt, rot, x, y)
			var on_cat := false
			var spill := false
			for c: Vector2i in cells:
				if c.x >= cat_lo and c.x <= cat_hi and c.y < feet:
					on_cat = true
				if c.y < 0:
					spill = true
			if spill or (_blunder and not on_cat):
				continue
			var dodge := -1.0
			if on_cat and not _blunder:
				var cols := {}
				for c: Vector2i in cells:
					cols[c.x] = true
				var best_d := 99
				for j: int in reach:
					if not cols.has(j) and absi(j - cc) < best_d:
						best_d = absi(j - cc)
						dodge = j + 0.5
				if dodge < 0.0 or best_d > 5:
					continue
			for c: Vector2i in cells:
				_grid[c] = _pt
			var full := _full_rows()
			var g := _grid.duplicate() if full.is_empty() else _without_rows(_grid, full)
			for c: Vector2i in cells:
				_grid.erase(c)
			var ev := _eval(g)  # [높이 합, 구멍, 울퉁불퉁, 가장 높은 열 높이]
			var n := full.size()
			var score := -0.51 * float(ev[0]) - 3.6 * float(ev[1]) - 0.18 * float(ev[2]) \
					+ n * 7.6 + n * (n - 1) * 2.0 * (0.3 + skill) \
					- maxf(0.0, float(ev[3]) - 12.0) * 4.0 \
					- _pit_penalty(g, dodge) \
					- (absf(dodge - _cx) * 0.25 + 0.6 if dodge >= 0.0 else 0.0) \
					+ _rng.randf() * 0.8
			cands.append([score, x, rot, dodge])
	if cands.is_empty():
		_blunder = false
		_goal_x = _px
		_goal_rot = _prot
		return
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var pick: Array = cands[0]
	if _rng.randf() > Rules.ai_best_chance(skill) and cands.size() > 1:
		pick = cands[_rng.randi_range(1, mini(4, cands.size() - 1))]
	_goal_x = int(pick[1])
	_goal_rot = int(pick[2])
	_dodge = float(pick[3])


## 판 평가 값: [높이 합, 구멍(위가 막힌 빈칸), 이웃 열 높이 차의 합, 가장 높은 열 높이].
static func _eval(g: Dictionary) -> Array:
	var tops: Array = []
	for x in COLS:
		tops.append(ROWS)
	for c: Vector2i in g:
		if c.x >= 0 and c.x < COLS and c.y < int(tops[c.x]):
			tops[c.x] = c.y
	var agg := 0
	var holes := 0
	var bump := 0
	var hi := 0
	for x in COLS:
		var h: int = ROWS - int(tops[x])
		agg += h
		hi = maxi(hi, h)
		for y in range(int(tops[x]) + 1, ROWS):
			if not g.has(Vector2i(x, y)):
				holes += 1
		if x > 0:
			bump += absi(h - (ROWS - int(tops[x - 1])))
	return [agg, holes, bump, hi]


## 냥이가 갇히는 판 벌점 — 놓은 뒤 판에서 냥이가 걸어 오를 수 있는 가장 높은 곳이 쌓인 블록 꼭대기보다
## 3줄 넘게 낮으면 (구덩이에 갇혀 그 열이 채워지지 않고, 결국 깔린다). 냥이가 블록을 피해 갈 자리(dodge)에서 잰다.
func _pit_penalty(g: Dictionary, dodge: float) -> float:
	var keep_g := _grid
	var keep_x := _cx
	_grid = g
	if dodge >= 0.0:
		_cx = dodge
	var feet := _feet_row()
	var best_row: int = _best_reach(feet)[0]
	_grid = keep_g
	_cx = keep_x
	var top := ROWS
	for c: Vector2i in g:
		top = mini(top, c.y)
	var gap := best_row - top
	return float(maxi(0, gap - 2)) * 3.0


## 줄을 지운 판 (격자 사본) — 위가 통째로 내려온다.
static func _without_rows(g: Dictionary, rows: Array) -> Dictionary:
	var ng := {}
	for c: Vector2i in g:
		if c.y in rows:
			continue
		var shift := 0
		for r: int in rows:
			if c.y < r:
				shift += 1
		ng[Vector2i(c.x, c.y + shift)] = g[c]
	return ng


func _lock() -> void:
	var cells := _cells(_pt, _prot, _px, int(_py))
	var spill := false
	for c: Vector2i in cells:
		_grid[c] = _pt
		if c.y < 0:
			spill = true  # 우물 위로 넘쳤다 (스테이지 패배)
	_placed += 1
	var crushed := _cat_hits(_cx, _cy)
	var full := _full_rows()
	if not full.is_empty():
		_clear_rows(full)
		_bonus += full.size()
	feed.push({"k": "place", "n": _placed, "i": _placed, "t": _pt, "r": _prot, "x": _px, "y": int(_py),
			"c": full.size()})
	_send_grid()
	_pt = -1
	if spill:
		_die("top")
		return
	if crushed:
		if _blunder:
			_die("crush")
			return
		var guard := 0
		while _cat_hits(_cx, _cy) and guard < ROWS:
			_cy -= 1.0
			guard += 1
		if _cat_hits(_cx, _cy):
			_die("crush")
			return
	if not full.is_empty() and on_clear.is_valid():
		on_clear.call(full.size())
	_target = _step_target()
	_state = GRACE_T
	_t = 0.0


func _full_rows() -> Array:
	var out: Array = []
	var seen := {}
	for c: Vector2i in _grid:
		seen[c.y] = int(seen.get(c.y, 0)) + 1
	for r: int in seen:
		if int(seen[r]) >= COLS:
			out.append(r)
	out.sort()
	return out


## 줄을 지우고 위를 통째로 내린다 (escape_board 스테이지와 같다).
func _clear_rows(rows: Array) -> void:
	_grid = _without_rows(_grid, rows)
	var feet := _feet_row()
	var down := 0
	for r: int in rows:
		if feet <= r:
			down += 1
	_cy += down


## 방해 줄: 블록 차례가 시작될 때 한꺼번에 — 우물 바닥에 회색 줄이 끼고 쌓인 블록이 통째로 올라간다
## (escape_board 쪽은 battle_board.gd 의 같은 규칙). 넘치면 진다, 냥이는 블록에 걸리면 같이 밀려 올라가고
## 밀 곳이 없으면 깔린다.
func _apply_garbage() -> void:
	if not take_garbage.is_valid():
		return
	var batches: Array = take_garbage.call(Rules.RISE_MAX)
	var total := 0
	for b: Array in batches:
		var n := int(b[0])
		var hole := int(b[1])
		var ng := {}
		for c: Vector2i in _grid:
			ng[Vector2i(c.x, c.y - n)] = _grid[c]
		_grid = ng
		for i in n:
			var y := ROWS - 1 - i
			for x in COLS:
				if x != hole:
					_grid[Vector2i(x, y)] = Feed.GARBAGE_T
		total += n
	if total <= 0:
		return
	feed.push({"k": "gin", "n": total})
	_send_grid()
	for c: Vector2i in _grid:
		if c.y < 0:
			_die("top")
			return
	var pushed := 0
	while _cat_hits(_cx, _cy) and pushed < total:
		_cy -= 1.0
		pushed += 1
	if pushed > 0:
		_vy = minf(_vy, 0.0)
	if _cat_hits(_cx, _cy) or _cy - HALF < 0.0:
		_die("crush")


func _die(why: String) -> void:
	_state = DEAD
	_send_state()
	feed.push({"k": "die", "f": floors(), "why": why})
	if on_die.is_valid():
		on_die.call(why)


# --- 냥이 ----------------------------------------------------------------------


func _best_reach(feet: int) -> Array:
	var cc := clampi(int(_cx), 0, COLS - 1)
	var h: Array = []
	for col in COLS:
		h.append(ROWS)
	for c: Vector2i in _grid:
		if c.x >= 0 and c.x < COLS and c.y < h[c.x] and c.y > feet - 8:
			h[c.x] = c.y
	h[cc] = feet
	var seen := {cc: true}
	var queue := [cc]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j in [i - 1, i + 1]:
			if j < 0 or j >= COLS or seen.has(j):
				continue
			# 오르기 2줄 · 내려가기 2줄까지 — 닫힌 우물에서는 깊은 구덩이로 내려가면 못 나온다
			if int(h[i]) - int(h[j]) <= 2 and int(h[j]) - int(h[i]) <= 2:
				seen[j] = true
				queue.append(j)
	var best_row := feet
	var best_col := cc
	for j: int in seen:
		var row: int = h[j]
		if row < best_row or (row == best_row and absi(j - cc) < absi(best_col - cc)):
			best_row = row
			best_col = j
	return [best_row, best_col, seen]


func _step_target() -> float:
	var feet := _feet_row()
	var r := _best_reach(feet)
	var cc := clampi(int(_cx), 0, COLS - 1)
	if int(r[0]) < feet:
		return int(r[1]) + 0.5
	var seen: Dictionary = r[2]
	for tries in 2:
		for step in [3, 2, 1]:
			var j: int = cc + _dir * step
			if seen.has(j):
				return j + 0.5
		_dir = -_dir
	return _cx


func _solid(c: int, r: int) -> bool:
	return c < 0 or c >= COLS or r < 0 or r >= ROWS or _grid.has(Vector2i(c, r))  # r < 0 = 우물 천장


func _cat_hits(x: float, y: float) -> bool:
	for c in range(int(floorf(x - HALF + 0.001)), int(floorf(x + HALF - 0.001)) + 1):
		for r in range(int(floorf(y - HALF + 0.001)), int(floorf(y + HALF - 0.001)) + 1):
			if _solid(c, r):
				return true
	return false


func _tick_cat(delta: float) -> void:
	var dx := _target - _cx
	_vx = clampf(dx * 8.0, -WALK, WALK) if absf(dx) > 0.04 else 0.0
	var nx := _cx + _vx * delta
	# 땅에서는 머리 바로 위가 막힌 칸(처마 밑 굴)로 걸어 들어가지 않는다 — 갇혀서 그 열이 영영 안 찬다.
	# 막힌 벽처럼 보고 뛰어올라 처마 위에 선다.
	var cave := false
	if _ground and _vx != 0.0:
		var edge := int(floorf(nx + signf(_vx) * HALF))
		cave = edge != int(floorf(_cx)) and _solid(edge, _feet_row() - 2) and not _solid(edge, _feet_row() - 1)
	if cave or _cat_hits(nx, _cy):
		if _ground and _vx != 0.0:
			var ahead := int(floorf(_cx + signf(_vx) * (HALF + 0.3)))
			var row := _feet_row()
			if not _solid(ahead, row - 3) and not _cat_hits(_cx, _cy - 0.3):
				_vy = -JUMP_V
				_ground = false
			else:
				_target = _cx
	else:
		_cx = nx
	_vy = minf(_vy + GRAVITY * delta, 30.0)
	var ny := _cy + _vy * delta
	if _cat_hits(_cx, ny):
		if _vy > 0.0:
			var snapped := floorf(ny + HALF) - HALF
			ny = snapped if not _cat_hits(_cx, snapped) else _cy
			_ground = true
		else:
			ny = _cy
		_vy = 0.0
	else:
		_ground = false
	_cy = ny


# --- 스트림 -------------------------------------------------------------------


func _send_state() -> void:
	if feed == null:
		return
	feed.push({"k": "s", "x": _cx, "y": _cy + HALF, "f": floors(),
			"ph": 1 if _state == THINK else 0, "pt": _pt if _state in [THINK, FALL] else -1,
			"pr": _prot, "px": _px, "py": int(floorf(_py))})


func _send_grid() -> void:
	var e := Feed.diff(_shadow, _grid)
	if not e.is_empty():
		feed.push(e)
		_shadow = _grid.duplicate()


# --- 방장 이어받기 -----------------------------------------------------------------


## 판 방장이 나가 내가 AI 자리를 이어받는다 — 지금까지 받아 본 그 AI 의 판(feed)에서 이어 간다.
## 블록 순서는 이미 놓은 수만큼 건너뛰고, 냥이는 마지막 자리에서 다시 선다.
func adopt(f: Feed) -> void:
	feed = f
	_grid = f.grid.duplicate()
	_shadow = _grid.duplicate()
	_placed = f.placed
	_bag.clear()
	_bag_rng.seed = _seed
	for k in _placed:
		_next_type()
	_cx = f.cat_goal.x
	_cy = f.cat_goal.y - HALF
	_vx = 0.0
	_vy = 0.0
	_ground = false
	_bonus = f.lines
	_pt = -1
	_t = 0.0
	_state = SPAWN if f.alive else DEAD
	_target = _cx


# --- 테스트용 --------------------------------------------------------------------


func debug_grid() -> Dictionary:
	return _grid


func debug_cat() -> Vector2:
	return Vector2(_cx, _cy + HALF)
