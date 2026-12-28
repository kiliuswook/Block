extends RefCounted
## 대전 AI 상대 — 무한의 계단 우물(위로 끝없음 · 아래에서 용암)을 가볍게 흉내 내는 판 하나를 혼자 굴리고,
## 그 결과를 상대 판 스트림(board_feed.gd)으로 내보낸다. 미니 판은 AI 인지 사람인지 모른 채 스트림만 그린다.
## 블록은 냥이가 걸어 오를 계단이 되게 놓고(오를 높이 · 처마 피하기 · 줄 지우기), 층을 오르면 방해(on_climb),
## 받은 방해 막대는 경고 뒤 하늘에서 떨어진다 — 숨거나(꼭대기에서 내려오기) 스킬로 뚫는다
## (battle_board.gd 와 같은 규칙, battle.md 2절).
## (2026-12-06 스테이지 우물 → 2026-12-09 다시 무한의 계단.)
## 실력(skill 0~1)은 생각 시간 · 좋은 자리를 고를 확률 · 큰 실수 확률을 바꾼다 (battle_rules.gd).
## class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

const COLS := 10
const ROWS := 20  # 출발 바닥 = 암반 (escape_board 의 PIT_ROWS) — 위로는 끝이 없다
const SPAWN_ABOVE := 12  # 블록이 냥이 발 위 이만큼에서 나온다 (세로 화면의 맨 윗줄 쯤)
const LAVA_START := 3.0  # 용암 윗면은 출발 바닥 아래 3줄 (escape_board LAVA_START_OFFSET)
const LAVA_MAX_GAP := 980.0 / 64.0  # 용암은 냥이 아래 이만큼보다 멀어지지 않는다 (칸)
const HALF := 0.39  # 냥이 판정 반폭 (칸)
const GRAVITY := 36.0  # 칸/초² (player.gd 2300px/s² ÷ 64)
const JUMP_V := 13.1  # 두 칸 남짓 (player.gd 840 ÷ 64)
## 오를 수 있는 높이 — 모바일 규칙 판의 공중 동작(이단 점프 + 벽 점프, air_moves.md)으로 블록 탑을
## 타고 한 번에 여섯 줄까지 오른다. 공중 점프는 막힌 쪽(벽·탑)을 짚고 두 번까지.
const CLIMB_UP := 6
const AIR_JUMPS := 2
const RETARGET := 0.35  # 떨어지는 동안에도 이 간격으로 오를 곳을 다시 본다 (초)
const WALK := 5.2  # 칸/초 (player.gd 330px/s ÷ 64)
const GRACE := 0.6  # escape_board TURN_LAND_GRACE
const STATE_STEP := 0.1  # 상태 메시지 간격 (10Hz)
const MOVE_STEP := 0.12  # 블록 차례에 한 칸씩 옮겨 보이는 간격

enum { SPAWN, THINK, FALL, GRACE_T, DEAD }

var feed: Feed
var skill := 0.5
## 판 시간 (초) — 경기가 넣어 준다. 난이도 단계(pace)가 이것으로 정해진다.
var clock := 0.0
## 판 난이도 앞당김 (층, Rules.head_floors) — 사람 판의 diff_head 와 같은 값. 경기가 넣어 준다.
var head := 0
## 받은 방해 막대를 꺼낸다: func(max) -> [[개수, 안 씀], ...]
var take_garbage: Callable
## 받을 방해 막대가 몇 개 남았나: func() -> int
var pending_rows: Callable
## 층을 올라 공격한다: func(보낼 줄 수)
var on_climb: Callable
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
var _air_jump := AIR_JUMPS  # 남은 공중 점프 (땅에 닿으면 다시)
var _retarget_t := 0.0
var _cx := 5.0
var _cy := 20.0 - HALF
var _lava := float(ROWS) + LAVA_START  # 용암 윗면 (줄, 아래로 클수록 낮다)
var _best := 0  # 실제로 오른 최고 높이
var _paid := 0  # 방해로 이미 바꾼 층수
var _bar := {}  # 받은 방해 막대 {"y", "v", "s" 0 경고·1 떨어짐, "t", "holes"} (battle_board.bar 와 같다)
var _bar_wait := 0.0
var _bomb_t := 0.0  # 다음 폭탄까지 (초)
var _bomb_fuse := {}  # 앉은 폭탄 칸 -> 남은 초
var _revives := Rules.REVIVES  # 남은 부활 (사람 판과 같다)
var _down_t := 0.0  # 쓰러져 부활까지 남은 초 (0 = 쓰러지지 않았거나 탈락)
## 방해 요소 셋(가시·번개·불덩이, 2026-12-09 — core/scripts/hazards.gd 와 같은 주기). AI 는 피하는 동작을 흉내 내지
## 않고, 하나가 올 때마다 실력에 따라 정한 확률(_haz_hit)로 맞아 탈락한다. 미니 판에는 그림이 없다.
var _haz_t := [EscapeBoard.HAZARDS.FIRST_DELAY, EscapeBoard.HAZARDS.FIRST_DELAY, EscapeBoard.HAZARDS.FIRST_DELAY]
var _plan_t := 0.0  # 막대를 피할 길을 다시 볼 때까지 (초)
var _hiding := false  # 막대가 있는 동안 오르지 않는다 (오를 곳 다시 보기를 멈춘다)
var _hide_x := -1.0  # 막대를 피해 가 있을 열 (가운데, -1 = 없음)
var _wcd := 0.0  # AI 스킬 쿨타임 (초, 무기 COOLDOWN 과 같다)
var _vx := 0.0
var _vy := 0.0
var _ground := true
var _target := 5.0
var _dir := 1
var _bonus := 0  # 지운 줄 수 = 줄로 얻은 층 (층수 = _best + _bonus)
var _placed := 0
var _state_t := 0.0
var _since := 0.0  # 지금 블록이 나온 뒤 흐른 시간 (no_spin 블록 간격)
var _land_rows := 0.0  # 지금 블록이 떨어질 줄 수 (no_spin 낙하 속도 맞추기)


var _seed := 1


func setup(seed_value: int, ai_seed: int, s: float) -> void:
	_seed = seed_value
	_bag_rng.seed = seed_value
	_rng.seed = ai_seed
	skill = s
	_send_state()


func alive() -> bool:
	return _state != DEAD or _down_t > 0.0


## 층수 (스트림 "f") = 오른 높이 + 지운 줄 (사람 판 best_height 와 같다).
func floors() -> int:
	return _best + _bonus


# --- 시간 ---------------------------------------------------------------------


func pace() -> int:
	return mini(int((clock + Rules.head_time(head)) / 20.0), 10)


func turn_time() -> float:
	return maxf(6.0 * pow(0.88, pace()), 3.0)  # 사람 판과 같은 바닥 (escape_board TURN_TIME_MIN)


## 냥이만 조작하는 판: 블록이 나오는 간격 (사람 판 escape_board.spawn_gap() 과 같은 값).
## AI 는 블록을 하나씩만 굴리므로, 앞 블록이 간격보다 오래 떨어지면 닿자마자 다음 블록이 나온다.
func spawn_gap() -> float:
	return maxf(2.0 * pow(0.9, pace()), 0.8)


func fall_interval() -> float:
	return maxf(0.26 * pow(0.86, pace()), 0.12)


## 한 칸 낙하 간격 — no_spin 사람 판은 앞 블록이 떨어지는 동안에도 spawn_gap() 마다 다음 블록이 나온다.
## AI 는 블록을 하나씩만 굴리므로, 대신 블록이 생성 간격 안에 닿을 만큼 빨리 떨어뜨려 놓는 수를 맞춘다.
func _fall_step() -> float:
	var iv := fall_interval()
	if no_spin and _land_rows > 0.0:
		iv = minf(iv, maxf(spawn_gap() - _since, 0.15) / _land_rows)
	return iv


func tick(delta: float) -> void:
	if _state == DEAD:
		if _down_t > 0.0:
			_down_t -= delta
			if _down_t <= 0.0:
				_revive()
		return
	delta = minf(delta, 0.05)
	_t += delta
	_since += delta
	_tick_lava(delta)
	if _state == DEAD:
		return
	_bar_step(delta)
	if _state == DEAD:
		return
	_bomb_step(delta)
	if _state == DEAD:
		return
	_haz_step(delta)
	if _state == DEAD:
		return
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
				var land := _drop_y(_pt, _prot, _px, int(floorf(_py)))
				_land_rows = maxf(float(land) - _py, 1.0) if land != -9999 else 0.0
		FALL:
			_tick_cat(delta)
			if _dodge < 0.0:
				_retarget(delta)
			_py += delta / _fall_step()
			var land := _drop_y(_pt, _prot, _px, int(floorf(_py)))
			if land == -9999 or _py >= land:
				if land != -9999:
					_py = land
				_lock()
		GRACE_T:
			_tick_cat(delta)
			_retarget(delta)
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
	_pay_climb()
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
	_pt = _next_type()
	_since = 0.0
	_prot = _rng.randi_range(0, 3) if no_spin and Board.PIECES[_pt] != "O" else 0
	_px = clampi(int(_cx) - 1, 0, COLS - 3)
	var feet := _feet_row()
	var top := feet - SPAWN_ABOVE  # 냥이 발 위 맨 윗줄 쯤에서 나온다
	if no_spin:
		# 사람 판과 같다: 냥이 머리 위가 아니라 무작위 열에서, 기다림 없이 바로 떨어진다.
		# 블록 아웃 판(escape_board.topout_rules, 2026-12-10 원더): 블록은 늘 화면 맨 윗줄에서 나오고, 열은 쌓인
		# 블록을 피해 고르지 않는다 — 나온 자리가 막혔거나 한 칸도 못 내려오면 부활 없이 탈락.
		_py = float(top)
		var cols: Array[int] = []
		for x in range(-3, COLS):
			var inside := true
			for c: Vector2i in _cells(_pt, _prot, x, top):
				if c.x < 0 or c.x >= COLS:
					inside = false
			if inside:
				cols.append(x)
		_px = cols[_rng.randi_range(0, cols.size() - 1)]
		# 한 줄 탑 막기 (사람 판 escape_board._random_col 과 같은 규칙, TOWER_MAX)
		var surf := EscapeBoard.col_surface(_grid, top, ROWS, COLS)
		var shape: Array = Board.SHAPES[Board.PIECES[_pt]][_prot]
		if EscapeBoard.makes_tower(shape, _px, surf):
			var calm: Array[int] = []
			for x: int in cols:
				if EscapeBoard.makes_tower(shape, x, surf) == false:
					calm.append(x)
			if not calm.is_empty():
				_px = calm[_rng.randi_range(0, calm.size() - 1)]
		if not _fits(_pt, _prot, _px, top + 1) or not _fits(_pt, _prot, _px, top):
			_die("top", false)
			return
		_choose(top)
		_think = 0.0  # 사람처럼 기다림 없이 바로 떨어진다
		_state = THINK
		_t = 0.0
		_move_t = 0.0
		return
	for c: Vector2i in _grid:  # 쌓인 탑보다 위에서 나온다 (사람 판은 화면 맨 위 — 미니 판은 차이가 안 보인다)
		top = mini(top, c.y - 4)
	_py = float(top)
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


## 놓을 자리 고르기 (무한의 계단): 냥이가 걸어 오를 수 있게 되는 높이 · 줄 지우기(층 + 용암 밀기) ·
## 처마(밑이 빈 칸) 피하기 · 냥이가 닿지 못할 만큼 솟은 탑 벌점. 냥이 자리에 떨어질 블록은 냥이가 블록이
## 떨어지는 동안 걸어서 비킬 곳이 있을 때만 고른다 — 사람도 그렇게 한다. 큰 실수일 때만 냥이 머리 위로.
## no_spin(회전·내리기 없음)은 자리가 정해져 있어 피할 곳만 고른다.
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
	_dodge = -1.0
	var reach: Dictionary = _best_reach(feet)[2]  # 냥이가 걸어서 갈 수 있는 열
	var cands: Array = []  # [점수, x, rot, 피할 곳]
	for rot: int in ([_prot] if no_spin else [0, 1, 2, 3]):
		for x: int in ([_px] if no_spin else range(-2, COLS)):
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
				mid += c.x + 0.5
				if c.x >= cat_lo and c.x <= cat_hi and c.y < feet:
					on_cat = true
			if _blunder and not on_cat and not no_spin:
				continue
			mid /= cells.size()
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
				if (dodge < 0.0 or best_d > 5) and not no_spin:
					continue
			var eaves := 0
			for c: Vector2i in cells:
				var below := Vector2i(c.x, c.y + 1)
				if below.y < ROWS and not _grid.has(below) and not below in cells:
					eaves += 1
			for c: Vector2i in cells:
				_grid[c] = _pt
			var gain: int = feet - int(_best_reach(feet)[0])
			var full := _full_rows().size()
			for c: Vector2i in cells:
				_grid.erase(c)
			var score := mini(gain, 3) * 3.0 - eaves * 2.5 + full * (7.0 + 3.0 * full) * (0.5 + skill) \
					- high * 1.2 + (depth / cells.size() - feet) * 0.35 \
					- absf(mid - (_cx + _dir * 2.2)) * 0.3 \
					- (absf(dodge - _cx) * 0.25 + 0.6 if dodge >= 0.0 else 0.0) \
					+ _rng.randf() * 0.5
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
		if _cat_hits(_cx, _cy):
			_die("crush")
			return
	if not full.is_empty():
		_lava += float(EscapeBoard.LAVA_PUSH[mini(full.size(), 4)])  # 줄을 지우면 용암이 밀려난다
		_send_state()  # 층수(f)가 공격보다 먼저 가게 (battle_verify)
		if on_clear.is_valid():
			on_clear.call(full.size())
	_prune()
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


## 줄을 지우고 위를 통째로 내린다 (escape_board 무한은 받칠 것을 잃은 덩어리만 내려앉지만,
## 미니 판에서는 차이가 거의 보이지 않는다).
func _clear_rows(rows: Array) -> void:
	_grid = _without_rows(_grid, rows)
	var feet := _feet_row()
	var down := 0
	for r: int in rows:
		if feet <= r:
			down += 1
	_cy += down


## 방해 막대 (battle_board._bar_step 과 같은 규칙) — 경고 BAR_WARN 초 → 칸마다 같이 떨어져(BAR_V0 에서 BAR_G 로
## 빨라짐) 열마다 받칠 것에 닿으면 방해 블록으로 쌓인다. 떨어지는 칸이 냥이 몸에 닿으면 탈락.
## 빈 칸 수는 판 시간(clock)으로 Rules.bar_gaps.
func _bar_step(delta: float) -> void:
	_wcd = maxf(_wcd - delta, 0.0)
	if _bar.is_empty():
		_bar_wait = maxf(_bar_wait - delta, 0.0)
		if _bar_wait <= 0.0 and pending_rows.is_valid() and int(pending_rows.call()) > 0 				and take_garbage.is_valid() and not (take_garbage.call(1) as Array).is_empty():
			var gaps := Rules.bar_gap_cols(Rules.bar_gaps(clock + Rules.head_time(head)), _rng)
			_bar = {"y": _bar_top(), "s": 0, "t": 0.0, "v": 0.0, "holes": gaps}
			_plan_t = lerpf(0.9, 0.25, skill)  # 알아채는 시간
			if _rng.randf() < 0.4 * (1.0 - skill):
				_plan_t = 99.0  # 놓쳤다 — 사람처럼 가끔 막대를 못 피한다 (실력이 낮을수록 자주)
			_hide_x = -1.0
			feed.push({"k": "gin", "n": 1})
			_send_state()
		return
	_bar.t = float(_bar.t) + delta
	_plan_t -= delta
	if _plan_t <= 0.0:
		_plan_t = 0.2  # 블록이 쌓이며 숨을 곳이 바뀌므로 자주 다시 본다
		_bar_dodge()
	if _hide_x >= 0.0:
		_target = _hide_x
	match int(_bar.s):
		0:
			_bar.y = _bar_top()
			if float(_bar.t) >= Rules.BAR_WARN:
				_bar.s = 1
				_bar.t = 0.0
				_bar.v = Rules.BAR_V0
		1:
			var y0 := float(_bar.y)
			_bar.v = minf(float(_bar.v) + Rules.BAR_G * delta, Rules.BAR_VMAX)
			var ny := y0 + float(_bar.v) * delta
			var top := _cy - HALF + 0.12
			var bottom := _cy + HALF - 0.12
			var landed: Array = []
			for x in COLS:
				if (_bar.holes as Dictionary).has(x):
					continue
				var land := int(floorf(y0))
				while land + 1 < ROWS and not _grid.has(Vector2i(x, land + 1)):
					land += 1
				var y := minf(ny, float(land))
				if y < bottom and y + 1.0 > top and x + 1.0 > _cx - HALF + 0.12 and x < _cx + HALF - 0.12:
					_bar_clear()
					_die("bar")
					return
				if ny >= float(land) - 0.001:
					landed.append(Vector2i(x, land))
			_bar.y = ny
			for c: Vector2i in landed:
				_grid[c] = Feed.GARBAGE_T
				_bar.holes[c.x] = true
				if _bomb_fuse.has(c + Vector2i(0, 1)):
					_bomb_fuse[c + Vector2i(0, 1)] = 0.0  # 방해 블록이 폭탄에 닿았다 — 곧바로 터진다 (사람 판과 같다, 2026-12-28)
			if not landed.is_empty():
				_send_grid()
			if (_bar.holes as Dictionary).size() >= COLS:
				_bar_clear()
				_bar_wait = Rules.BAR_GAP
			_send_state()


func _bar_top() -> float:
	var top := _feet_row() - SPAWN_ABOVE - 2
	for c: Vector2i in _grid:
		top = mini(top, c.y - 1)
	return float(top)


## x 열에 발 줄 feet 로 서 있으면 막대 칸에 안 깔리나 — 그 열이 빈 칸·부순 칸이거나, 머리 위 같은 열에
## 블록이 있으면(칸이 거기 쌓인다) 안전하다.
func _bar_safe_at(x: int, feet: int) -> bool:
	if (_bar.holes as Dictionary).has(x):
		return true
	for c: Vector2i in _grid:
		if c.x == x and c.y <= feet - 2:
			return true
	return false


func _bar_clear() -> void:
	_bar = {}
	_hiding = false
	_hide_x = -1.0


## 막대 피하기 (경고를 알아챈 뒤 0.2초마다): 지금 선 자리(또는 가 있는 자리)가 안전하면 그대로,
## 아니면 갈 수 있는 곳 중 가장 가까운 안전한 자리(빈 칸 열·처마 밑)로 간다. 없거나 실력만큼 가끔 스킬로 머리 위 칸을 부순다.
## 막대가 있는 동안은 더 오르지 않는다.
func _bar_dodge() -> void:
	_hiding = true
	var col := clampi(int(floorf(_cx)), 0, COLS - 1)
	var feet := _feet_row()
	if _bar_safe_at(col, feet) and absf(_cx - (col + 0.5)) < 0.15:
		_hide_x = col + 0.5
		return
	if _hide_x >= 0.0 and absf(_hide_x - _cx) > 0.2:
		return  # 숨을 곳으로 가는 중
	var states: Dictionary = _best_reach(feet)[3]
	var best := -1.0
	var best_d := 99.0
	for q: Vector2i in states:
		if q.y >= feet and _bar_safe_at(q.x, q.y):
			var d := absf(q.x + 0.5 - _cx) + (q.y - feet) * 0.3
			if d < best_d:
				best_d = d
				best = q.x + 0.5
	if best >= 0.0 and not (_wcd <= 0.0 and _rng.randf() < 0.3 * skill):
		_hide_x = best
	elif _wcd <= 0.0:
		_bar_shoot()


func _bar_shoot() -> void:
	_wcd = 10.0  # Weapons.COOLDOWN
	var col := int(floorf(_cx))
	_bar.holes[col] = true
	_hide_x = col + 0.5  # 구멍 아래에 선다
	_send_state()


## 용암: 대전 곡선(Rules.lava_speed — 층수와 판 시간)으로 오른다. 회전이 있는 판의 블록 차례(THINK)는
## 0.6배(escape_board LAVA_BLOCK_RATE). 냥이 아래 LAVA_MAX_GAP 보다 멀어지지 않고, 발이 잠기면 진다.
func _tick_lava(delta: float) -> void:
	var rate := EscapeBoard.LAVA_BLOCK_RATE if (_state == THINK and not no_spin) else 1.0
	_lava -= Rules.lava_speed(floors(), clock, head) / 64.0 * rate * delta
	_lava = minf(_lava, _cy + LAVA_MAX_GAP)
	if _cy + HALF > _lava:
		_die("lava")


## 층을 올랐다 — ATK_FLOORS 층마다 공격 (사람 판 battle_board._pay_climb 과 같다).
func _pay_climb() -> void:
	var f := floors()
	if f <= _paid:
		return
	var send := Rules.climb_send(_paid, f)
	_paid = f
	if send > 0 and on_climb.is_valid():
		_send_state()  # 층수가 공격보다 먼저 가게 (battle_verify)
		on_climb.call(send)


## 용암 아래로 잠긴 칸은 버린다 (다시 쓸 일이 없고, 판 평가가 느려진다).
func _prune() -> void:
	var cut := int(ceilf(_lava)) + 2
	var drop: Array = []
	for c: Vector2i in _grid:
		if c.y > cut:
			drop.append(c)
	for c: Vector2i in drop:
		_grid.erase(c)
	if not drop.is_empty():
		_send_grid()  # 다음 블록 놓음(place)보다 먼저 — 받는 쪽 거울에서 지운 칸이 남아 겹침으로 버려지지 않게


## 폭탄 (사람 판 escape_board._bomb_step 을 줄인 것, 2026-12-09) — BOMB_FIRST_FLOOR 층부터 bomb_gap(층) 초마다
## 냥이 열 ± BOMB_REACH 의 쌓인 블록 위에 폭탄이 앉고 BOMB_FUSE 초 뒤 3×3 을 부순다. AI 냥이는 휘말려도 죽지 않는다
## (사람 판도 튕기기만 한다). 낙하·예고 연출은 없다 — 미니 판에는 앉은 폭탄(종류 8)과 부서진 칸만 보인다.
func _bomb_step(delta: float) -> void:
	if floors() + head < EscapeBoard.BOMB_FIRST_FLOOR:
		_bomb_t = EscapeBoard.BOMB_FIRST_DELAY
	else:
		_bomb_t -= delta
		if _bomb_t <= 0.0:
			var f := floors() + head
			var last: Array = EscapeBoard.BOMB_CURVE[-1]
			_bomb_t = EscapeBoard.lava_curve_speed(EscapeBoard.BOMB_CURVE, f) if f < int(last[0]) else float(last[1])
			if _bomb_fuse.size() < EscapeBoard.BOMB_MAX:
				_bomb_drop()
	var due: Array = []
	for c: Vector2i in _bomb_fuse.keys():
		if int(_grid.get(c, -1)) != Feed.BOMB_T:
			_bomb_fuse.erase(c)  # 줄로 지워졌다 (불발)
			continue
		_bomb_fuse[c] = float(_bomb_fuse[c]) - delta
		if float(_bomb_fuse[c]) <= 0.0:
			due.append(c)
	if due.is_empty():
		return
	var hit := false
	for c: Vector2i in due:
		_bomb_fuse.erase(c)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				_grid.erase(c + Vector2i(dx, dy))
		# 3×3 안에 냥이가 있으면 즉사 (2026-12-09 원더 "폭탄이 터지면 즉시 사망처리") — 사람처럼 3초 동안 비키는 것은
		# 실력 확률로 흉내 낸다.
		# 사람 판처럼 몸 가장자리(KIND_BOMB)만 걸치면 산다 (2026-12-10 사망 판정 봐주기).
		var reach := 1.5 + HALF - EscapeBoard.KIND_BOMB / EscapeBoard.CELL
		if absf(_cx - (c.x + 0.5)) < reach and absf(_cy - (c.y + 0.5)) < reach and _rng.randf() < _haz_hit():
			hit = true
	_send_grid()
	if hit:
		_die("bomb")


## 방해 요소에 맞을 확률 — 실력 0 은 3할, 실력 1 은 5푼.
func _haz_hit() -> float:
	return lerpf(0.3, 0.05, clampf(skill, 0.0, 1.0))


func _haz_step(delta: float) -> void:
	var H := EscapeBoard.HAZARDS
	var f := floors() + head  # 판 난이도 앞당김 포함 (사람 판 hazards.gd 와 같다)
	var kinds := [[H.SPIKE_FIRST_FLOOR, H.SPIKE_CURVE, "spike"], [H.BOLT_FIRST_FLOOR, H.BOLT_CURVE, "bolt"],
			[H.FIRE_FIRST_FLOOR, H.FIRE_CURVE, "fire"]]
	for i in kinds.size():
		var k: Array = kinds[i]
		if f < int(k[0]):
			_haz_t[i] = H.FIRST_DELAY
			continue
		_haz_t[i] = float(_haz_t[i]) - delta
		if float(_haz_t[i]) > 0.0:
			continue
		_haz_t[i] = H.gap_of(k[1], f)
		if _rng.randf() < _haz_hit():
			_die(str(k[2]))
			return


func _bomb_drop() -> void:
	var col := clampi(int(floorf(_cx)), 0, COLS - 1)
	var cols: Array = []
	for x in range(maxi(col - EscapeBoard.BOMB_REACH, 0), mini(col + EscapeBoard.BOMB_REACH, COLS - 1) + 1):
		cols.append(x)
	while not cols.is_empty():
		var x: int = cols.pop_at(_rng.randi_range(0, cols.size() - 1))
		var y := ROWS - 1
		for c: Vector2i in _grid:
			if c.x == x:
				y = mini(y, c.y - 1)
		if float(y) + 1.0 > _cy - HALF and float(y) < _cy + HALF and absf(x + 0.5 - _cx) < 0.9:
			continue  # 냥이가 선 자리 — 다른 열
		_grid[Vector2i(x, y)] = Feed.BOMB_T
		var on_jam := int(_grid.get(Vector2i(x, y + 1), -1)) == Feed.GARBAGE_T
		_bomb_fuse[Vector2i(x, y)] = 0.0 if on_jam else EscapeBoard.BOMB_FUSE  # 방해 블록 위면 곧바로 터진다
		_send_grid()
		return


## revive = false 면 부활이 남아 있어도 바로 탈락 (블록 아웃).
func _die(why: String, revive := true) -> void:
	_state = DEAD
	_send_state()
	if revive and _revives > 0:
		_revives -= 1
		_down_t = Rules.REVIVE_WAIT
		feed.push({"k": "down"})
		return
	feed.push({"k": "die", "f": floors(), "why": why})
	if on_die.is_valid():
		on_die.call(why)


## 부활 — 사람 판 escape_board.revive() 와 같은 정리: 냥이 머리 위 줄부터 위 전부 + 선 칸과 양옆 칸의 머리 위를 치우고,
## 받던 막대·폭탄을 버리고, 용암을 발밑 LAVA_MAX_GAP × REVIVE_LAVA_GAP 까지 밀어낸다.
func _revive() -> void:
	_down_t = 0.0
	var col := clampi(int(floorf(_cx)), 0, COLS - 1)
	var row := int(floorf(_cy))
	var cut := row - EscapeBoard.REVIVE_CLEAR_ABOVE
	for c: Vector2i in _grid.keys():
		if c.y < cut or (absi(c.x - col) <= 1 and c.y <= row):
			_grid.erase(c)
			_bomb_fuse.erase(c)
	_send_grid()
	_bar = {}
	_bar_wait = 0.0
	_hiding = false
	_hide_x = -1.0
	var hz := EscapeBoard.HAZARDS.FIRST_DELAY
	_haz_t = [hz, hz, hz]
	_lava = maxf(_lava, _cy + HALF + LAVA_MAX_GAP * EscapeBoard.REVIVE_LAVA_GAP)
	_vx = 0.0
	_vy = 0.0
	if _pt >= 0:
		_bag.append(_pt)  # 쓰러질 때 떨어지던 블록은 놓지 않았다 — 순서를 지키려 그 블록부터 다시 낸다 (검사기 = 놓은 수번째 블록)
	_pt = -1
	_t = 0.0
	_since = 0.0
	_target = _cx
	_state = SPAWN
	feed.push({"k": "rv"})
	_send_state()


# --- 냥이 ----------------------------------------------------------------------


## 냥이가 걸어서·뛰어서 갈 수 있는 자리 (선 줄) 찾기 — 옆 칸이 비었으면 걸어 들어가 그 아래 바닥까지
## 내려앉고(4줄까지), 막혔으면 그 칸 위의 쌓인 덩어리 꼭대기로 오른다(CLIMB_UP 줄까지, 제 머리 위가 비어야).
## 처마(밑이 빈 덩어리)는 오를 곳이 아니라 지나갈 굴로 본다. [가장 높은 선 줄, 그 열, {갈 수 있는 열}]
func _best_reach(feet: int) -> Array:
	var cc := clampi(int(_cx), 0, COLS - 1)
	var start := Vector2i(cc, feet)
	var seen := {start: true}
	var cols := {cc: true}
	var queue := [start]
	var best_row := feet
	var best_col := cc
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for j in [p.x - 1, p.x + 1]:
			if j < 0 or j >= COLS:
				continue
			var f := p.y
			var nf := -1
			if not _grid.has(Vector2i(j, f - 1)):
				nf = f  # 걸어 들어가 아래로 내려앉는다
				while nf < ROWS and not _grid.has(Vector2i(j, nf)):
					nf += 1
				if nf - f > 4:
					continue
			else:
				nf = f - 1  # 막혔다 — 덩어리 꼭대기로
				while _grid.has(Vector2i(j, nf - 1)):
					nf -= 1
				if f - nf > CLIMB_UP:
					continue
				var clear := true
				for r in range(nf - 1, f - 1):
					if _grid.has(Vector2i(p.x, r)):
						clear = false
						break
				if not clear:
					continue
			var q := Vector2i(j, nf)
			if seen.has(q):
				continue
			seen[q] = true
			cols[j] = true
			queue.append(q)
			if nf < best_row or (nf == best_row and absi(j - cc) < absi(best_col - cc)):
				best_row = nf
				best_col = j
	return [best_row, best_col, cols, seen]


func _step_target() -> float:
	var feet := _feet_row()
	var r := _best_reach(feet)
	if int(r[0]) < feet:
		return int(r[1]) + 0.5
	return _cx  # 더 오를 곳이 없으면 선 자리를 지킨다 (내려가면 용암이 가깝다)


## 오를 곳을 다시 본다 — 블록이 쌓이는 사이에도 냥이는 쉬지 않고 오른다.
func _retarget(delta: float) -> void:
	_retarget_t += delta
	if _retarget_t < RETARGET or not _ground or _hiding:
		return
	_retarget_t = 0.0
	_target = _step_target()
	# 갇혔다(더 오를 곳이 없고 머리 위가 막혔다) — 사람처럼 머리로 받아 깬다 (간편 규칙: 머리로 받으면 한 번에 깨짐).
	var feet := _feet_row()
	var head := Vector2i(clampi(int(_cx), 0, COLS - 1), feet - 2)
	if int(_best_reach(feet)[0]) >= feet and _grid.has(head) and _rng.randf() < 0.4 + skill * 0.5:
		_grid.erase(head)
		feed.push({"k": "brk", "x": head.x, "y": head.y})
		_send_grid()
		_vy = -JUMP_V * 0.6
		_ground = false


func _solid(c: int, r: int) -> bool:
	return c < 0 or c >= COLS or r >= ROWS or _grid.has(Vector2i(c, r))  # 위로는 끝이 없다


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
			if not _solid(ahead, row - CLIMB_UP - 1) and not _cat_hits(_cx, _cy - 0.3):
				_vy = -JUMP_V
				_ground = false
			else:
				_target = _cx
		elif not _ground and _air_jump > 0 and _vx != 0.0 and _vy > -3.0 and not _cat_hits(_cx, _cy - 0.3):
			_vy = -JUMP_V  # 이단 점프 · 벽 점프 — 아직 턱에 못 미쳤다
			_air_jump -= 1
	else:
		_cx = nx
	_vy = minf(_vy + GRAVITY * delta, 30.0)
	var ny := _cy + _vy * delta
	if _cat_hits(_cx, ny):
		if _vy > 0.0:
			var snapped := floorf(ny + HALF) - HALF
			ny = snapped if not _cat_hits(_cx, snapped) else _cy
			_ground = true
			_air_jump = AIR_JUMPS
		else:
			ny = _cy
		_vy = 0.0
	else:
		_ground = false
	_cy = ny
	if _ground:  # 선 자리로만 센다 (뛰어오른 꼭대기는 세지 않는다 — AI 는 쉬지 않고 뛴다)
		_best = maxi(_best, int(round(float(ROWS) - (_cy + HALF))))


# --- 스트림 -------------------------------------------------------------------


func _send_state() -> void:
	if feed == null:
		return
	var br: Array = []
	if not _bar.is_empty():
		var bits := 0
		for x: int in _bar.holes:
			bits |= 1 << x
		br = [snappedf(float(_bar.y), 0.01), int(_bar.s), bits]
	feed.push({"k": "s", "x": _cx, "y": _cy + HALF, "f": floors(), "lv": snappedf(_lava, 0.01), "br": br,
			"ph": 1 if _state == THINK and not no_spin else 0, "pt": _pt if _state in [THINK, FALL] else -1,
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
	_paid = f.floors
	_lava = f.lava
	_pt = -1
	_t = 0.0
	_state = SPAWN if f.alive and not f.down else DEAD
	_revives = 0 if f.revived or f.down else Rules.REVIVES
	_down_t = Rules.REVIVE_WAIT if f.alive and f.down else 0.0
	_target = _cx


# --- 테스트용 --------------------------------------------------------------------


func debug_grid() -> Dictionary:
	return _grid


func debug_cat() -> Vector2:
	return Vector2(_cx, _cy + HALF)


func debug_lava() -> float:
	return _lava
