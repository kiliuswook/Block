extends RefCounted
## 대전 AI 상대 — 무한의 계단 턴 규칙을 가볍게 흉내 내는 판 하나를 혼자 굴리고, 그 결과를
## 상대 판 스트림(board_feed.gd)으로 내보낸다. 미니 판은 AI 인지 사람인지 모른 채 스트림만 그린다.
## 모드 소개 데모(core/scripts/mode_demo.gd)의 무한 계단 쌓기 규칙을 가져왔다.
## 실력(skill 0~1)은 생각 시간 · 좋은 자리를 고를 확률 · 큰 실수 확률을 바꾼다 (battle_rules.gd).
## class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

const COLS := 10
const ROWS := 20  # 출발 바닥 (escape_board 의 PIT_ROWS)
const HALF := 0.39  # 냥이 판정 반폭 (칸)
const GRAVITY := 36.0  # 칸/초² (player.gd 2300px/s² ÷ 64)
const JUMP_V := 13.1  # 두 칸 남짓 (player.gd 840 ÷ 64)
const WALK := 5.2  # 칸/초 (player.gd 330px/s ÷ 64)
const SPAWN_ABOVE := 12  # 블록이 냥이 발 위 이만큼에서 기다린다 (세로 화면의 맨 윗줄 쯤)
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
var _blunder := false
var _move_t := 0.0
var _cx := 5.0
var _cy := 20.0 - HALF
var _vx := 0.0
var _vy := 0.0
var _ground := true
var _target := 5.0
var _dir := 1
var _garb_top := ROWS  # 방해 줄 맨 윗줄
var _lift := 0  # 방해 줄에 밀려 올라간 줄 수 — 층수에서 뺀다
var _best := 0  # 실제로 오른 최고 높이
var _bonus := 0  # 지운 줄 수 = 줄로 얻은 층 (층수 = _best + _bonus)
var _placed := 0
var _state_t := 0.0


var _seed := 1


func setup(seed_value: int, ai_seed: int, s: float) -> void:
	_seed = seed_value
	_bag_rng.seed = seed_value
	_rng.seed = ai_seed
	skill = s
	_send_state()


func alive() -> bool:
	return _state != DEAD


func floors() -> int:
	return _best + _bonus


# --- 시간 ---------------------------------------------------------------------


func pace() -> int:
	return mini(int(clock / 20.0), 10)


func turn_time() -> float:
	return maxf(6.0 * pow(0.88, pace()), 1.8)


func fall_interval() -> float:
	return maxf(0.26 * pow(0.86, pace()), 0.12)


func tick(delta: float) -> void:
	if _state == DEAD:
		return
	delta = minf(delta, 0.05)
	_t += delta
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
			if _t >= GRACE and (settled or _t > 2.5):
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
	_prot = 0
	_px = clampi(int(_cx) - 1, 0, COLS - 3)
	var feet := _feet_row()
	var top := feet - SPAWN_ABOVE
	for c: Vector2i in _grid:
		if absi(c.y - feet) < 16:
			top = mini(top, c.y - 4)
	_py = float(top)
	if not _fits(_pt, 0, _px, top):
		# 냥이 둘레에서 들어갈 자리를 찾고, 어디에도 없을 때만 막혀 탈락 (블록 아웃)
		var ok := false
		for dx in [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7]:
			if _fits(_pt, 0, _px + dx, top):
				_px += dx
				ok = true
				break
		if not ok:
			_die("top")
			return
	_choose(top)
	_think = Rules.ai_think(skill, turn_time(), _rng.randf())
	_state = THINK
	_t = 0.0
	_move_t = 0.0


## 놓을 자리 고르기: 냥이가 걸어서 오를 수 있는 높이 · 줄 지우기 · 처마(밑이 빈 칸) 피하기.
func _choose(top: int) -> void:
	var feet := _feet_row()
	var cc := clampi(int(_cx), 0, COLS - 1)
	if cc <= 1:
		_dir = 1
	elif cc >= COLS - 2:
		_dir = -1
	var cat_lo := int(floorf(_cx - HALF))
	var cat_hi := int(floorf(_cx + HALF))
	_blunder = _rng.randf() < Rules.ai_blunder(skill)
	var cands: Array = []  # [점수, x, rot]
	for rot in 4:
		for x in range(-2, COLS):
			var y := _drop_y(_pt, rot, x, top)
			if y == -9999:
				continue
			var cells := _cells(_pt, rot, x, y)
			var on_cat := false
			var mid := 0.0
			var high := 0  # 냥이가 닿을 수 없을 만큼 솟은 칸 (탑 쌓기 벌점)
			var depth := 0.0
			for c: Vector2i in cells:
				high += maxi(0, feet - 3 - c.y)
				depth += c.y
				if c.x >= cat_lo and c.x <= cat_hi and c.y < feet:
					on_cat = true
				mid += c.x + 0.5
			if on_cat != _blunder:
				continue
			mid /= cells.size()
			var eaves := 0
			for c: Vector2i in cells:
				var below := Vector2i(c.x, c.y + 1)
				if below.y < ROWS and not _grid.has(below) and not below in cells:
					eaves += 1
			for c: Vector2i in cells:
				_grid[c] = _pt
			var gain: int = feet - int(_best_reach(feet)[0])
			var full := _full_rows().size()
			var packed := 0.0  # 놓은 줄이 얼마나 꽉 찼나 — 여러 줄 지우기(공격)를 노린다
			for r in _rows_of(cells):
				var n := 0
				for cx in COLS:
					if _grid.has(Vector2i(cx, r)):
						n += 1
				packed += n * n
			for c: Vector2i in cells:
				_grid.erase(c)
			var score := mini(gain, 3) * 3.0 - eaves * 2.5 + full * (7.0 + 3.0 * full) + packed * 0.08 * (0.5 + skill) - high * 1.2 \
					+ (depth / cells.size() - feet) * 0.35 - absf(mid - (_cx + _dir * 2.2)) * 0.3 \
					+ _rng.randf() * 0.5
			cands.append([score, x, rot])
	if cands.is_empty():
		_blunder = false
		_goal_x = _px
		_goal_rot = 0
		return
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var pick: Array = cands[0]
	if _rng.randf() > Rules.ai_best_chance(skill) and cands.size() > 1:
		pick = cands[_rng.randi_range(1, mini(4, cands.size() - 1))]
	_goal_x = int(pick[1])
	_goal_rot = int(pick[2])


func _lock() -> void:
	var cells := _cells(_pt, _prot, _px, int(_py))
	for c: Vector2i in cells:
		_grid[c] = _pt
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
	if crushed:
		if _blunder:
			_die("crush")
			return
		var guard := 0
		while _cat_hits(_cx, _cy) and guard < 40:
			_cy -= 1.0
			guard += 1
	if not full.is_empty() and on_clear.is_valid():
		on_clear.call(full.size())
	_target = _step_target()
	_state = GRACE_T
	_t = 0.0


func _rows_of(cells: Array) -> Array:
	var out: Array = []
	for c: Vector2i in cells:
		if not c.y in out:
			out.append(c.y)
	return out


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


## 줄을 지우고 위를 내려앉힌다 (escape_board 무한은 받칠 것을 잃은 덩어리만 내려앉지만,
## 미니 판에서는 차이가 보이지 않을 만큼 작다).
func _clear_rows(rows: Array) -> void:
	var ng := {}
	for c: Vector2i in _grid:
		if c.y in rows:
			continue
		var shift := 0
		for r: int in rows:
			if c.y < r:
				shift += 1
		ng[Vector2i(c.x, c.y + shift)] = _grid[c]
	_grid = ng
	var feet := _feet_row()
	var down := 0
	for r: int in rows:
		if feet <= r:
			down += 1
	_cy += down


## 방해 줄: 블록 차례가 시작될 때 한꺼번에 (escape_board 쪽은 battle_board.gd 의 같은 규칙).
func _apply_garbage() -> void:
	if not take_garbage.is_valid():
		return
	var batches: Array = take_garbage.call(Rules.RISE_MAX)
	var total := 0
	for b: Array in batches:
		var n := int(b[0])
		var hole := int(b[1])
		var base := mini(_garb_top, _feet_row() + Rules.RISE_GAP)
		for i in n:
			var y := base - 1 - i
			for x in COLS:
				if x == hole:
					_grid.erase(Vector2i(x, y))
				else:
					_grid[Vector2i(x, y)] = Feed.GARBAGE_T
		_garb_top = base - n
		total += n
		# 냥이가 올라온 줄 안이면 함께 밀려 올라간다. 머리 위가 막혔을 때만 깔린다.
		var top := float(_garb_top)
		if _cy + HALF > top + 0.01:
			var push := _cy + HALF - top
			_cy -= push
			_lift += int(ceil(push - 0.01))
			_vy = 0.0
			if _cat_hits(_cx, _cy):
				_send_grid()
				_die("crush")
				return
	if total > 0:
		feed.push({"k": "gin", "n": total})
		_send_grid()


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
			if int(h[i]) - int(h[j]) <= 2 and int(h[j]) - int(h[i]) <= 4:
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
	return c < 0 or c >= COLS or r >= ROWS or _grid.has(Vector2i(c, r))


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
	if _cat_hits(nx, _cy):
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
	var f := int(round(float(ROWS) - (_cy + HALF))) - _lift
	_best = maxi(_best, f)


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
	_best = maxi(0, f.floors - f.lines)
	_garb_top = ROWS
	for c: Vector2i in _grid:
		if int(_grid[c]) == Feed.GARBAGE_T:
			_garb_top = mini(_garb_top, c.y)
	_lift = maxi(0, int(round(float(ROWS) - f.cat_goal.y)) - _best)
	_pt = -1
	_t = 0.0
	_state = SPAWN if f.alive else DEAD
	_target = _cx


# --- 테스트용 --------------------------------------------------------------------


func debug_grid() -> Dictionary:
	return _grid


func debug_cat() -> Vector2:
	return Vector2(_cx, _cy + HALF)
