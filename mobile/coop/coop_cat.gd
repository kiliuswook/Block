extends "res://core/scripts/player.gd"
## 협동 판의 냥이 하나 — docs/systems/coop.md.
## 내 냥이(mine)는 이 기기의 입력, AI 동료(ai)는 스스로 고른 입력으로 움직인다(물리는 player.gd 그대로).
## 쓰러지면 숨고(revive_left 초 뒤 coop_board 가 부활시킨다), 부활 직후 invuln 동안은 깜빡이며 무적이다.
## 냥이끼리는 부딪히지 않는다(서로 통과).

const CoopRules := preload("res://mobile/coop/coop_rules.gd")

var seat := 0
var nick := ""
var mine := false
var ai := false
var invuln := 0.0  # 남은 무적 시간 (초)
var revive_left := 0.0  # 쓰러진 뒤 부활까지 남은 시간 (초)
var out := false  # 부활을 다 쓰고 탈락했다 (coop_board.out_place)
## 온라인 판 (2026-12-10, coop.md 6절): 다른 기기가 모는 냥이 — 사람 동료, 또는 방장이 모는 AI(내가 방장이 아닐 때).
## 물리를 돌리지 않고 받은 자리(net_apply)를 부드럽게 따라간다. 쓰러짐·부활은 방장이 알린다.
var remote := false
var life := 0  # 몇 번째 삶인가 (판 시작 1, 부활할 때마다 +1) — 쓰러지기 전에 보낸 늦은 자리 알림을 버린다
var _net_pos := Vector2.ZERO
var _net_vel := Vector2.ZERO
var _net_age := 0.0  # 마지막으로 받은 뒤 흐른 초
var _net_has := false
const NET_EXTRAP := 0.25  # 받은 속도로 이만큼까지만 앞질러 그린다 (초)
const NET_SNAP := 160.0  # 이만큼 넘게 벌어지면 미끄러지지 않고 바로 옮긴다 (px)

# --- AI 입력 ---------------------------------------------------------------
var _ax := 0.0
var _jump_held := false
var _jump_now := false
var _hold_t := 0.0
var _think_t := 0.0
var _target_x := -1.0
var _target_row := 0
var _rng := RandomNumberGenerator.new()

const THINK_MIN := 0.16  # AI 가 갈 곳을 다시 고르는 간격 (초)
const THINK_MAX := 0.34
const LOOK_UP := 8  # 발 위로 몇 줄까지 디딜 곳을 찾나
const LOOK_DOWN := 8
const REACH := 3  # 한 번에 확실히 오르는 칸 (점프 2.4칸 + 이단 점프 1.9칸 — 4칸은 아슬아슬해 벽 타기 후보로만)
const HAZ_SPIKE := "K"  # hazards.gd SPIKE — 격자의 가시 칸
const URG_ROWS := 5  # 발과 용암 사이가 이 줄 이하면 급해지기 시작 (2026-12-15)
const URG_WALL := 0.6  # 가장 급할 때 벽 타기 감점을 이만큼 덜어 준다
const URG_CLIMB := 0.8  # 가장 급할 때 오르는 한 칸에 더 주는 값 (한 칸 값의 배수)
const URG_STAY := 30.0  # 가장 급할 때 제자리 감점
var _urg := 0.0  # 지금 급한 정도 0~1
## 실력 (0~1, 2026-12-11) — 판을 열 때 coop_board.setup_team 이 넣는다 (CoopRules.ai_skill, coop_ai.md).
var skill := 0.5
var saves := 0  # 남은 버팀 (CoopRules.ai_saves — AI 만 쓴다)
var shield := 0.0  # 버틴 뒤 남은 숨은 무적 (초, 깜빡이지 않는다)
var _tuned := false
var _think_lo := THINK_MIN
var _think_hi := THINK_MAX
var _noise := 3.0
var _notice := 1.0  # 방해 요소 하나를 알아챌 확률 (생각할 때마다)
var _margin := 0.0  # 깔리기 전 비키는 여유 (초)
var _climb_w := 12.0  # 한 칸 높이의 값
var _keep := 4.0  # 고른 곳을 이어 가는 덤
var _crowd := 9.0  # 동료와 같은 열 감점
var _keep_x := -1
var _dbg := ""  # 시험: 마지막 판단
var _jump_row := 0  # 지금 실제로 디딜 목표 면 (블록이 앉기 전이면 그 아래 면)
# 위협 지도 (_scan)
var _snap_t := 0.0
var _sweeps := {}  # 열 → [[위 줄, 아래 줄, 한 칸 간격]] — 떨어지는 칸이 쓸고 갈 줄
var _future := {}  # 떨어지는 블록이 앉을 칸
var _bombs: Array = []  # [칸, 터지기까지 초]
var _bolts: Array = []  # 번개 예고 열
var _fires: Array = []  # 불덩이 예고 줄
var _spikes: Array = []  # 가시 예고 열


func _ready() -> void:
	super()
	_rng.seed = 7919 * (seat + 1) + int(Time.get_ticks_usec() % 100000)


func _pressed(action: String) -> bool:
	if not ai:
		return super(action)
	return action == "jump" and _jump_held


func _just(action: String) -> bool:
	if not ai:
		return super(action)
	return action == "jump" and _jump_now


func _axis() -> float:
	if not ai:
		return super()
	return _ax


func _sfx(sound: String, pitch := 1.0, vol_db := 0.0) -> void:
	if mine:
		# 동료 냥이의 점프·대시 소리는 내지 않는다 (판이 시끄러워진다). 온라인 방장의 판 기록(=동료에게 가는
		# 소리)에도 넣지 않는다 — 동료 기기는 내 냥이 소리를 내지 않는다.
		var sink: Callable = Sfx.rec_sink
		Sfx.rec_sink = Callable()
		super(sound, pitch, vol_db)
		Sfx.rec_sink = sink


func respawn(pos: Vector2) -> void:
	super(pos)
	life += 1


func _physics_process(delta: float) -> void:
	invuln = maxf(invuln - delta, 0.0)
	shield = maxf(shield - delta, 0.0)
	if remote:
		_remote_step(delta)
		return
	if board.puppet:
		# 온라인 판의 따라가는 기기: 판은 방장이 굴리고(꼭두각시) 내 냥이 몸만 여기서 움직인다.
		if mine and alive:
			if ai and board.playing and not board.is_paused:
				_brain(delta)  # 시험(tests/coop_net_peer): 내 냥이를 AI 손으로
			board.puppet = false
			super(delta)
			board.puppet = true
		_jump_now = false
		_blink()
		return
	if ai and alive and board.playing and not board.is_paused:
		_brain(delta)
	super(delta)
	_jump_now = false  # 막 누름은 한 프레임만
	_blink()


func _blink() -> void:
	if invuln > 0.0:
		modulate.a = 0.45 + 0.55 * absf(sin(invuln * 14.0))
	elif modulate.a < 1.0:
		modulate.a = 1.0


func _draw() -> void:
	if not alive:
		return  # 쓰러진 냥이는 숨고 유령만 오른다(player.gd _ghost_step) — 부활 카운트는 화면 위 팀 줄이 보여 준다
	super()
	if not mine and nick != "":
		_draw_tag()


## 동료 머리 위 이름표 (작은 흰 알약).
func _draw_tag() -> void:
	var font: Font = UiKit.font_bold()
	var fs := 22
	var text := nick
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
	var r := Rect2(Vector2(-w / 2.0, -SIZE / 2.0 - 40.0), Vector2(w, 30.0))
	draw_style_box(_tag_box(), r)
	draw_string(font, Vector2(r.position.x + 10.0, r.position.y + 23.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.TEXT)


var _tag_sb: StyleBoxFlat
func _tag_box() -> StyleBoxFlat:
	if _tag_sb == null:
		_tag_sb = StyleBoxFlat.new()
		_tag_sb.bg_color = Color(1, 1, 1, 0.92)
		_tag_sb.set_corner_radius_all(15)
		_tag_sb.border_color = UiKit.INK
		_tag_sb.set_border_width_all(2)
	return _tag_sb


## 다른 유저·AI 냥이가 든 장비 (2026-12-14 원더 "대기실, 플레이 등에서 다른 유저의 장비 아이템도 모습에 보이도록")
## — 판 설정의 "gear"(Weapons.gear_code)를 coop_board.setup_team 이 넣는다. 내 냥이는 판의 무기 그대로.
var gear_id := ""
var gear_lv := 0


func _held_id() -> String:
	return super() if mine else gear_id


func _held_lv() -> int:
	return super() if mine else gear_lv


## 쏜 뒤 치켜들기 — 판의 무기 그림(wfx)은 누가 쐈든 한 목록이라 시작점이 이 냥이 곁인 것만 본다.
func _held_kick() -> float:
	var kick := 0.0
	if board == null:
		return kick
	for e: Array in board.wfx:
		var age := float(e[3])
		if age >= 0.0 and age < HELD_KICK and (e[1] as Vector2).distance_to(position) < SIZE * 2.0:
			kick = maxf(kick, 1.0 - age / HELD_KICK)
	return kick


# --- AI 동료 (2026-12-11 실력 단계 — docs/systems/coop_ai.md) ------------------------
## 머리는 생각할 때마다(_think 간격) 판을 한 번 훑어 "위협 지도"를 만든다 — 떨어지는 블록이 쓸고 갈 칸과 그 시각,
## 블록이 앉은 뒤의 쌓인 모양(future), 폭탄·번개·불덩이·가시·방해 막대·용암. 그 지도로 오를 곳을 고르고, 매 프레임
## 지금 칸·다음 칸이 곧 깔릴 칸이면 비키거나 멈춘다. 지도는 생각할 때만 새로 만든다 — 생각 간격이 곧 반응 속도다.
## 실력(skill 0~1)이 바꾸는 것: 생각 간격 · 위험을 알아챌 확률 · 오를 곳 고르기의 흔들림(실수) · 안전 여유 시간.


func _solid(x: int, y: int) -> bool:
	if x < 0 or x >= board.COLS:
		return true
	if y >= board.rows:
		return true  # 출발 바닥 아래
	return board.grid.has(Vector2i(x, y))


func _fsolid(x: int, y: int) -> bool:
	return _solid(x, y) or _future.has(Vector2i(x, y))


## x 열에서 디딜 수 있는 가장 높은 면의 줄(그 위 한 칸이 비어 있는 칸) — 발 기준 창 안에서. 없으면 -1.
## future = 떨어지는 블록이 다 앉은 뒤의 모양으로 본다.
func _surface(x: int, feet_row: int, future := false) -> int:
	for y in range(feet_row - LOOK_UP, feet_row + LOOK_DOWN + 1):
		var here := _fsolid(x, y) if future else _solid(x, y)
		var above := _fsolid(x, y - 1) if future else _solid(x, y - 1)
		if here and not above:
			return y
	return -1


## 실력 → 머리 수치. setup 이 skill 을 넣은 뒤 한 번 (값은 Claude 제안값, coop_ai.md 2절).
func _tune() -> void:
	var s := clampf(skill, 0.0, 1.0)
	_think_lo = lerpf(0.32, 0.06, s)
	_think_hi = lerpf(0.50, 0.12, s)
	_noise = lerpf(20.0, 1.5, s)
	_notice = lerpf(0.60, 1.0, s)
	_margin = lerpf(0.10, 0.32, s)
	_climb_w = lerpf(10.0, 15.0, s)
	_keep = lerpf(0.0, 6.0, s)
	_crowd = lerpf(6.0, 26.0, s)
	_tuned = true


## 떨어지는 블록·놓을 블록마다 [칸들, 앉을 때까지 내려갈 줄 수] — 앉는 자리는 쌓인 블록만 보고 정한다.
func _falling_bodies() -> Array:
	var out: Array = []
	if board.piece_type != "":
		out.append(board._cells(board.piece_type, board.piece_rot, board.piece_pos))
	for e: Dictionary in board.loose:
		if int(e.s) != EscapeBoard.PieceState.LANDED:
			out.append(board._loose_cells(e))
	# 낮은 덩어리부터 앉힌다 — 위 덩어리는 아래 덩어리가 앉은 자리 위에 앉는다
	out.sort_custom(func(a: Array, b: Array) -> bool: return _low(a) > _low(b))
	var res: Array = []
	_future = {}
	for cells: Array in out:
		var d := 60
		for c: Vector2i in cells:
			var k := 0
			while k < d and not _fsolid(c.x, c.y + k + 1):
				k += 1
			d = mini(d, k)
		res.append([cells, d])
		for c: Vector2i in cells:
			_future[Vector2i(c.x, c.y + d)] = true
	return res


static func _low(cells: Array) -> int:
	var m := -1000000
	for c: Vector2i in cells:
		m = maxi(m, c.y)
	return m


## 위협 지도 만들기 (생각할 때마다).
func _scan() -> void:
	_snap_t = board.run_time
	_sweeps = {}
	var iv: float = board._fall_interval()
	for body: Array in _falling_bodies():
		var d := int(body[1])
		for c: Vector2i in body[0]:
			# 이 칸은 c.y 에서 c.y + d 줄까지 쓸고 내려간다. 줄 r 에 닿는 시각 ≈ (r − c.y) × 한 칸 간격
			if not _sweeps.has(c.x):
				_sweeps[c.x] = []
			(_sweeps[c.x] as Array).append([c.y, c.y + d, iv])
	# 폭탄: 떨어지는 것은 그 열 맨 위에 앉을 자리, 앉은 것은 그 칸 — 3×3 이 터진다
	_bombs = []
	if _sees():
		for e: Array in board.bomb_drops:
			var x := int(e[0])
			var top := _top_row(x)
			var on_jam := str(board.grid.get(Vector2i(x, top), "")) == EscapeBoard.GARBAGE  # 방해 블록 위면 앉자마자 터진다
			_bombs.append([Vector2i(x, top - 1), (0.0 if on_jam else EscapeBoard.BOMB_FUSE) + float(e[2]) + 0.6])
		for c: Vector2i in board.bomb_fuse:
			_bombs.append([c, float(board.bomb_fuse[c])])
	var hz: Node = board.haz
	_bolts = []
	_fires = []
	_spikes = []
	if hz != null:
		if _sees():
			for e: Array in hz.bolts:
				if float(e[2]) < 0.0:
					_bolts.append(int(e[0]))
		if _sees():
			for e: Array in hz.fires:
				_fires.append(int(e[0]))
		if _sees():
			# 가시 블록은 일반 블록 순서로 나온다(2026-12-11) — 떠 있는 가시 블록이 덮는 열
			for cells: Array in hz._spike_pieces():
				for c: Vector2i in cells:
					if not _spikes.has(c.x):
						_spikes.append(c.x)


func _sees() -> bool:
	return _rng.randf() < _notice


## 열 x 맨 위 쌓인 칸의 줄 (없으면 rows).
func _top_row(x: int) -> int:
	var y := int(floor(position.y / board.CELL)) - 30
	var bottom: int = board.rows
	while y < bottom:
		if board.grid.has(Vector2i(x, y)):
			return y
		y += 1
	return bottom


## 열 x 에서 줄 rt..rb (몸) 를 떨어지는 블록이 언제 쓸고 지나가나 — 지금부터 초. 안 지나가면 INF.
func _hit_eta(x: int, rt: int, rb: int) -> float:
	if not _sweeps.has(x):
		return INF
	var best := INF
	var since: float = board.run_time - _snap_t
	for sw: Array in _sweeps[x]:
		var iv := float(sw[2])
		var y1 := int(sw[1])
		var y0 := mini(int(sw[0]) + int(since / iv), y1)  # 지도를 만든 뒤 내려온 만큼
		if y0 > rb or y1 < rt:
			continue  # 이미 몸 아래로 지나갔거나 몸 위에 앉는다
		var eta := maxf(0.0, float(rt - y0 - 1)) * iv
		best = minf(best, eta)
	return best


## 몸이 차지한 줄 (위, 아래).
func _body_rows() -> Vector2i:
	var r := rect()
	var cell: float = board.CELL
	return Vector2i(int(floor(r.position.y / cell)), int(floor((r.end.y - 1.0) / cell)))


## 열 x · 몸 줄 row 자리가 방해 요소(폭탄·번개·불덩이·가시) 때문에 위험한가 — 감점.
func _haz_penalty(x: int, row: int, arrive: float) -> float:
	var pen := 0.0
	for b: Array in _bombs:
		var c: Vector2i = b[0]
		if absi(c.x - x) <= 1 and absi(c.y - row) <= 1 and float(b[1]) < arrive + 2.5:
			pen += 90.0
	for bx: int in _bolts:
		if bx == x and _top_row(x) > row:
			pen += 90.0  # 처마 없이 그 열 맨 위 — 번개에 맞는다
	for fr: int in _fires:
		if fr == row:
			pen += 50.0
	for sx: int in _spikes:
		if sx == x:
			pen += 60.0
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var q := Vector2i(x + dx, row + dy)
			if board.grid.has(q) and str(board.grid[q]) == HAZ_SPIKE:
				pen += 70.0
	return pen


func _brain(delta: float) -> void:
	if not _tuned:
		_tune()
	var cell: float = board.CELL
	var feet_row := int(floor((rect().end.y - 1.0) / cell))  # 몸이 있는 줄
	var col := int(floor(position.x / cell))
	_think_t -= delta
	if _think_t <= 0.0 or _target_x < 0.0:
		_think_t = _rng.randf_range(_think_lo, _think_hi)
		_scan()
		_pick_target(col, feet_row)
	var dx := _target_x - position.x
	_ax = 0.0 if absf(dx) < 6.0 else signf(dx)
	_dbg = ""
	# 지금 자리·들어갈 칸이 곧 깔리면 — 비키거나 멈춘다 (지도는 생각할 때 만든 것)
	var band := _body_rows()
	var here := _danger_at(col, band)
	if here < 0.9 + _margin:
		var away := _escape_dir(col, band)
		_dbg = "esc%d" % away
		if away != 0:
			_ax = float(away)
	elif _ax != 0.0 and on_floor:
		var lead_x := int(floor((position.x + _ax * (SIZE * 0.5 + 8.0)) / cell))
		if lead_x != col and lead_x >= 0 and lead_x < board.COLS and _danger_at(lead_x, band) < 0.55 + _margin:
			_ax = 0.0  # 앞 칸이 곧 깔린다 — 지나갈 때까지 기다린다
			_dbg = "wait"
	var stand_row := feet_row + 1  # 지금 디딘 면
	var want_up := _jump_row < stand_row
	var blocked := false
	if _ax != 0.0:
		var probe := rect()
		probe.position.x += _ax * 10.0
		blocked = board.rect_blocked_for_player(probe)
	var press := false
	if on_floor:
		press = blocked or (want_up and _ax != 0.0 and absf(dx) < cell * 1.8)
	elif want_up or blocked:
		# 꼭대기쯤에서 아직 모자라면 이단 점프, 벽에 닿아 있으면 벽 점프
		var low := position.y > float(_jump_row) * cell - SIZE * 0.6
		press = (velocity.y > -160.0 and low and air_jumps_left > 0) or wall_dir != 0
	if press and not blocked and _jump_into_block(col, band):
		press = false  # 위로 뛰면 떨어지는 블록에 머리를 들이민다 — 옆으로 비키기만 (2026-12-15)
	if press and _hold_t <= 0.0:
		_jump_now = true
		_jump_held = true
		_hold_t = 0.22
	_hold_t = maxf(_hold_t - delta, 0.0)
	if _hold_t <= 0.0:
		_jump_held = false
	_weapon_think(delta, col, band, feet_row, blocked, want_up)


# --- AI 장비 쓰기 (2026-12-14 원더 "AI도 무기 사용") — docs/systems/coop_ai.md 6절 ----------------------
## AI 냥이도 든 장비(gear_id·gear_lv)의 스킬을 쓴다. 쿨타임(Weapons.cooldown — 10초, 째깍 폭탄은 단계마다 16~10초)·갈고리 이어 쓰기는 사람과 같고
## 냥이마다 따로 든다. 판을 굴리는 쪽(혼자·방장)만 쏘고, 맞은 칸·그림은 판 흐름으로 동료 기기에 간다.
## 쓰는 때 (상황 → 장비):
##   곧 깔린다(위에서 블록·막대)        → 총기·부채꼴(위로 쏴 부순다)·근접(앞 위를 친다)·갈고리(빠져나간다)
##   곧 깔리는데 비킬 곳이 없다         → 드릴(옆 벽을 뚫어 자리를 낸다)
##   곁에 폭탄·가시                     → 총기·부채꼴(위에 있으면)·근접(가까우면)·수류탄(바라보는 쪽에 있으면)·드릴(몸 옆이면)
##   높은 벽에 막혀 못 오른다           → 갈고리(턱 위로) · 드릴(옆으로 뚫기) · 수류탄(벽에 던지기)
##   용암이 발밑 가까이                 → 갈고리(위로 끌려 올라간다)
## 실력(skill)이 바꾸는 것: 판을 살피는 간격(W_LOOK) · 기회를 알아채 쓰는 확률(W_USE) · 막힘을 견디는 시간(W_STUCK).
static var ai_weapons := true  # 시험(coop_ai_sim --no-ai-weapons)이 끄고 견준다
const W_LOOK := [0.7, 0.2]  # 살피는 간격 (초, 실력 0 → 1)
const W_USE := [0.35, 0.95]  # 쓸 만한 때를 알아채 쓰는 확률
const W_STUCK := [1.6, 0.5]  # 막혀 이만큼 못 움직이면 벽 뚫기·갈고리 (초)
const W_DANGER := 0.9  # 이 초 안에 깔릴 참이면 위를 쏜다
const W_LAVA := 3  # 발과 용암 사이가 이 칸 이하면 갈고리로 오른다
var w_cd := Weapons.START_COOLDOWN  # 남은 쿨타임 (초) — 판 시작에도 쿨타임부터 (사람과 같다, 2026-12-20). 첫 생각 때 장비에 맞춘다
var _w_cd_set := false  # 판 시작 쿨타임을 든 장비(째깍 폭탄 16초)에 맞췄나
var w_chain := 0  # 갈고리 이어 쓰기 남은 횟수
var w_chain_t := 0.0
var w_used := 0  # 이 판에 쓴 횟수 (시험)
var _w_look := 0.0
var _w_stuck := 0.0
var _w_last_x := 0.0


func _weapon_think(delta: float, col: int, band: Vector2i, feet_row: int, blocked: bool, want_up: bool) -> void:
	if mine or gear_id == "" or not ai_weapons:
		return
	if not _w_cd_set:
		_w_cd_set = true
		w_cd = Weapons.start_cooldown(gear_id, gear_lv)
	w_cd = maxf(w_cd - delta, 0.0)
	if w_chain > 0:
		w_chain_t -= delta
		if w_chain_t <= 0.0:
			w_chain = 0
			w_cd = Weapons.cooldown(gear_id, gear_lv)
	# 막힘: 바닥에서 가려는 쪽이 막혀 몸이 거의 안 움직인다
	if on_floor and blocked and want_up and absf(position.x - _w_last_x) < 2.0:
		_w_stuck += delta
	else:
		_w_stuck = maxf(_w_stuck - delta * 2.0, 0.0)
	_w_last_x = position.x
	if w_cd > 0.0 or not board.has_method("ai_weapon_fire"):
		return
	_w_look -= delta
	if _w_look > 0.0:
		return
	var s := clampf(skill, 0.0, 1.0)
	_w_look = lerpf(W_LOOK[0], W_LOOK[1], s) * _rng.randf_range(0.8, 1.2)
	var side: Variant = _weapon_plan(col, band, feet_row, s)
	if side == null or _rng.randf() > lerpf(W_USE[0], W_USE[1], s):
		return
	var dir := int(side)
	if dir != 0:
		facing = dir  # 근접·갈고리·수류탄은 바라보는 쪽으로 나간다
	if bool(board.call("ai_weapon_fire", self, dir if gear_id in ["drill", "gust"] else 0)):
		_w_stuck = 0.0
		_think_t = 0.0  # 판이 바뀌었다 — 바로 다시 고른다


## 지금 쓸 만한가 — 쓸 쪽(-1·0·1, 드릴은 0 = 아래), 아니면 null.
func _weapon_plan(col: int, band: Vector2i, feet_row: int, s: float) -> Variant:
	var cell: float = board.CELL
	var face: int = facing if facing != 0 else 1
	var toward := int(signf(_target_x - position.x))
	if toward == 0:
		toward = face
	# 1) 곧 깔린다
	var doom := _danger_at(col, band) < W_DANGER
	if doom:
		match gear_id:
			"claw", "yarn":
				return 0
			"paw":
				return face
			"hook":
				return toward
			"drill":
				if _escape_dir(col, band) == 0:
					return toward  # 비킬 곳이 없다 — 옆 벽을 뚫어 자리를 낸다
			"gust":
				return 0  # 머리 위로 오는 블록을 위로 날려 보낸다 (2026-12-17)
	# 2) 곁의 폭탄·가시
	var near: Variant = _near_threat(col, band)
	if near != null:
		var q: Vector2i = near
		var dx := q.x - col
		match gear_id:
			"claw":
				if dx == 0 and q.y < band.x:
					return 0
			"yarn":
				if absi(dx) <= 1 and q.y < band.x:
					return 0
			"paw":
				if absi(dx) <= 1 and q.y <= band.y:
					return signi(dx) if dx != 0 else face
			"nade":
				if dx != 0 and absi(dx) <= 4:
					return signi(dx)
			"drill":
				if dx != 0 and q.y >= band.x and q.y <= band.y:
					return signi(dx)  # 몸 옆 — 옆으로 뚫는다
	# 3) 높은 벽에 막혔다
	if _w_stuck >= lerpf(W_STUCK[0], W_STUCK[1], s):
		match gear_id:
			"hook", "drill", "nade":
				return int(_ax) if _ax != 0.0 else toward
			"spring":
				if _sky_clear(col, band):
					return 0  # 튀어 올라 벽을 넘는다
			"bomb":
				if _plant_escape(col, band):
					return 0  # 발밑에 놓고 비킨다 — 터지면 막던 벽이 사라진다
	# 4) 용암이 발밑까지 — 위로
	if gear_id == "spring" and _sky_clear(col, band):
		var lava_row2 := int(floor(board.lava_y / cell))
		if lava_row2 - feet_row <= W_LAVA:
			return 0
	if gear_id == "hook":
		var lava_row := int(floor(board.lava_y / cell))
		if lava_row - feet_row <= W_LAVA:
			return toward
	return null


## 째깍 폭탄을 놓아도 되나 — 범위 밖으로 걸어서 닿는 열이 있다(4칸 안). 없으면 놓지 않는다(자폭 막기).
const PLANT_LEAD := 2.0  # 놓인 째깍 폭탄은 실제보다 이만큼 일찍 터질 것으로 보고 비킨다 (초)
func _plant_escape(col: int, band: Vector2i) -> bool:
	var h := 0  # 범위가 옆으로 닿는 칸 수 (4단계 12칸은 좌우 2칸)
	for d: Vector2i in Weapons.area("bomb", maxi(gear_lv, 1)):
		h = maxi(h, absi(d.x))
	var reach := _reach_map(col, band.y + 1)
	for x: int in reach:
		if absi(x - col) > h and absi(x - col) <= 4 and int((reach[x] as Array)[0]) >= 0:
			return true
	return false


## 스프링 발판을 써도 되나 — 머리 위 SPRING_SKY 줄에 쌓인 블록도, 떨어지는 블록도 없다.
const SPRING_SKY := 3
func _sky_clear(col: int, band: Vector2i) -> bool:
	for y in range(band.x - SPRING_SKY, band.x):
		if board.grid.has(Vector2i(col, y)):
			return false
	return _danger_at(col, band) >= W_DANGER * 2.0


## 몸 곁(가로 2칸 · 몸 위 3줄~발 아래 1줄)의 앉은 폭탄·가시 칸 — 가장 가까운 하나. 알아챈 것만(_sees).
func _near_threat(col: int, band: Vector2i) -> Variant:
	var best: Variant = null
	var bd := 99
	for b: Array in _bombs:
		var c: Vector2i = b[0]
		var d := absi(c.x - col) + absi(c.y - band.y)
		if absi(c.x - col) <= 2 and c.y >= band.x - 3 and c.y <= band.y + 1 and d < bd:
			bd = d
			best = c
	for dx in range(-2, 3):
		for y in range(band.x - 3, band.y + 2):
			var q := Vector2i(col + dx, y)
			if board.grid.has(q) and str(board.grid[q]) == HAZ_SPIKE:
				var d := absi(dx) + absi(y - band.y)
				if d < bd:
					bd = d
					best = q
	return best


## 열 x 에 몸 band 가 있으면 몇 초 뒤 깔리나 (블록·방해 막대). 안전하면 INF.
func _danger_at(x: int, band: Vector2i) -> float:
	var eta := _hit_eta(x, band.x, band.y)
	if _jam_threat(x, band.y + 1):
		eta = minf(eta, 0.5)
	if _bolts.has(x) and _top_row(x) > band.y:
		eta = minf(eta, 0.5)
	# 폭탄 3×3 · 가시(떨어지는 열 · 옆에 앉은 가시) · 불덩이 줄 — 알아챈 것만
	var since: float = board.run_time - _snap_t
	for b: Array in _bombs:
		var c: Vector2i = b[0]
		if absi(c.x - x) <= 1 and c.y >= band.x - 1 and c.y <= band.y + 1:
			eta = minf(eta, maxf(float(b[1]) - since, 0.0))
	if _spikes.has(x) and _top_row(x) > band.y:
		eta = minf(eta, 0.6)
	# 째깍 폭탄(장비, 2026-12-20) — 놓인 것은 늘 보인다. 범위가 넓어 PLANT_LEAD 초 일찍 비킨다.
	for pl: Array in board.plants:
		var pc: Vector2i = pl[0]
		for d: Vector2i in Weapons.area("bomb", int(pl[2])):
			if pc.x + d.x == x and pc.y + d.y >= band.x - 1 and pc.y + d.y <= band.y + 1:
				eta = minf(eta, maxf(float(pl[1]) - PLANT_LEAD, 0.0))
				break
	for dx in range(-1, 2):
		for y in range(band.x, band.y + 2):
			var q := Vector2i(x + dx, y)
			if board.grid.has(q) and str(board.grid[q]) == HAZ_SPIKE and (dx == 0 or y <= band.y):
				eta = minf(eta, 0.3)
	for fr: int in _fires:
		if fr >= band.x and fr <= band.y:
			eta = minf(eta, 0.7)
	return eta


## 지금 열에서 뛰어오르면(몸 위 JUMP_LOOK 줄) 곧 내려오는 블록에 닿나 — 실력이 낮으면 덜 살핀다(_notice 확률).
const JUMP_LOOK := 3
const JUMP_RISK := 0.7  # 이 초 안에 몸 위 줄을 쓸고 갈 블록이 있으면 뛰지 않는다
func _jump_into_block(col: int, band: Vector2i) -> bool:
	if _hit_eta(col, band.x - JUMP_LOOK, band.x - 1) >= JUMP_RISK:
		return false
	return _rng.randf() < _notice


## 깔릴 자리에서 빠져나갈 쪽 (-1 · 1 · 0 = 못 찾음): 걸어서 닿는 열 가운데 안전하고, 가깝고, 덜 내려가는 곳.
func _escape_dir(col: int, band: Vector2i) -> int:
	var stand := band.y + 1
	var reach := _reach_map(col, stand)
	var best := -INF
	var dir := 0
	for x: int in reach:
		if x == col or absi(x - col) > 3:
			continue
		var sf := int((reach[x] as Array)[0])
		if sf < 0:
			continue
		var arrive := absf(float(x - col)) / 5.0
		if _danger_at(x, Vector2i(sf - 1, sf - 1)) < arrive + 0.8 + _margin:
			continue
		var sc := -absf(float(x - col)) * 2.0 - float(maxi(sf - stand, 0)) * 6.0
		if sc > best:
			best = sc
			dir = signi(x - col)
	return dir


func _jam_threat(x: int, row: int) -> bool:
	return board.has_method("jam_threat") and bool(board.call("jam_threat", x, row))


## 열 x 로 떨어지는 블록이 모두 앉기까지 (초). 없으면 0.
func _land_eta(x: int) -> float:
	if not _sweeps.has(x):
		return 0.0
	var since: float = board.run_time - _snap_t
	var t := 0.0
	for sw: Array in _sweeps[x]:
		t = maxf(t, float(int(sw[1]) - int(sw[0])) * float(sw[2]) - since)
	return maxf(t, 0.0)


## 디딜 곳 하나의 값. s = 디딜 면, wait = 그 면이 생기기까지(블록이 앉기까지) 초.
func _spot_score(x: int, s: int, wait: float, col: int, stand_row: int, lava_row: int) -> float:
	var cell: float = board.CELL
	var gain := stand_row - s  # 양수 = 더 높은 곳
	var score := 0.0
	if gain > REACH:
		# 한 번에는 못 오르지만 벽 점프로 타 볼 수 있다 — 낮은 구덩이에 갇히는 것보다 낫다
		score += float(REACH) * _climb_w - 20.0 - float(gain - REACH) * 4.0
	elif gain >= 0:
		score += float(gain) * _climb_w
	else:
		score += float(maxi(gain, -6)) * _climb_w * 1.5  # 내려가는 것은 더 아깝다
	if gain > 0:
		score += float(mini(gain, REACH)) * _climb_w * URG_CLIMB * _urg  # 용암이 가까우면 한 칸이라도 위로
	elif gain == 0 and x == col and _urg >= 1.0:
		score -= URG_STAY  # 용암이 코앞인데 제자리 — 어디든 오를 곳을 찾는다
	if x == _keep_x:
		score += _keep  # 고른 곳을 자꾸 바꾸지 않는다
	var dist := absf(float(x - col))
	score -= dist * 1.0
	var arrive := dist / 5.0 + 0.2
	score -= wait * 5.0  # 아직 없는 면 — 기다리는 만큼 덜
	# 그 면에 서 있을 때 위로 떨어질 블록 — 닿은 뒤 금방 깔릴 자리면 크게 감점
	var eta := _hit_eta(x, s - 1, s - 1)
	if eta < INF and eta < maxf(arrive, wait) + 1.2:
		score -= 45.0
	# 가는 길에 지나갈 열이 깔릴 참이면 감점
	if x != col:
		var step := 1 if x > col else -1
		var k := col + step
		while k != x:
			var t_k := absf(float(k - col)) / 5.0
			var e_k := _hit_eta(k, mini(s, stand_row) - 2, stand_row - 1)
			if e_k < INF and absf(e_k - t_k) < 0.5:
				score -= 18.0
				break
			k += step
	# 동료와 한 자리에 뭉치지 않는다 — 블록 하나에 같이 깔린다. 용암이 가까우면 높은 곳이 먼저다
	var crowd := _crowd * clampf(float(lava_row - s - 3) / 4.0, 0.0, 1.0)
	for m in board.cats:
		if m == self or not m.alive:
			continue
		var mx := int(floor(m.position.x / cell))
		var mt := int(floor(float(m.get("_target_x")) / cell)) if m.get("_target_x") != null else mx
		if mx == x or mt == x:
			score -= crowd  # 한 자리에 모이면 방해 요소·블록 하나에 같이 쓰러진다
		elif absi(mx - x) == 1 or absi(mt - x) == 1:
			score -= crowd * 0.4
	if s >= lava_row - 1:
		score -= 60.0
	elif s >= lava_row - 4:
		score -= float(s - (lava_row - 5)) * 6.0  # 용암 가까운 곳은 덜
	if _jam_threat(x, s):
		score -= 80.0  # 방해 막대가 떨어질 열 — 빈 칸 열·처마 밑으로 (2026-12-11)
	score -= _haz_penalty(x, s - 1, arrive)
	return score


## 열 x 에서 높이 h(디딘 면 줄)에서 건너올 때 디딜 면 — h 보다 REACH 줄 위까지 오를 수 있고, 아래로는 떨어진다.
## 없으면 -1 (벽처럼 막혔다). future = 떨어지는 블록이 앉은 뒤의 모양.
func _surface_from(x: int, h: int, future := false) -> int:
	for y in range(h - REACH, h + LOOK_DOWN + 1):
		var here := _fsolid(x, y) if future else _solid(x, y)
		var above := _fsolid(x, y - 1) if future else _solid(x, y - 1)
		if here and not above:
			return y
		if y >= h and above:
			# 몸 높이부터 아래까지 막힌 벽이다 — 벽 밑 빈 굴은 걸어서 못 간다 (2026-12-15: 예전엔 굴 바닥을 "내려갈 곳"으로
			# 봐서 높은 벽이 막힌 벽(벽 타기 후보)으로 안 잡혔고, 구덩이에 선 채 용암을 기다리다 쓰러졌다)
			return -1
	return -1


## 열 px 의 면 h 에서 옆 열의 더 높은 면 s 로 뛰어오를 때 머리 위(px 열의 s−1 ~ h−2 줄)가 비었나.
## 예전엔 처마 밑 굴에서 처마 너머 높은 면으로 오를 수 있다고 보고 처마에 머리를 박으며 용암을 기다렸다 (2026-12-15).
func _headroom(px: int, s: int, h: int) -> bool:
	for y in range(s - 1, h - 1):
		if _solid(px, y):
			return false
	return true


## 지금 자리에서 걸어서(점프·이단 점프로) 닿는 열마다 [지금 면, 앉은 뒤 면, 지나온 앞 열 면] — 왼쪽·오른쪽으로 이어 간다.
## 한 번에 REACH 줄보다 높은 벽에 막히면 그 너머는 못 간다(벽 점프 후보로만 남긴다).
func _reach_map(col: int, stand_row: int) -> Dictionary:
	var out := {col: [stand_row, _surface_from(col, stand_row, true), stand_row]}
	for dir: int in [-1, 1]:
		var h := stand_row
		var x := col + dir
		while x >= 0 and x < board.COLS:
			var s := _surface_from(x, h, false)
			if s >= 0 and s < h and not _headroom(x - dir, s, h):
				s = -1  # 머리 위가 막혀(처마 밑) 뛰어오를 수 없다 (2026-12-15)
			if s < 0:
				out[x] = [-1, -1, h]  # 막혔다 — 벽 타기 후보
				break
			out[x] = [s, _surface_from(x, h, true), h]
			h = s
			x += dir
	return out


func _pick_target(col: int, feet_row: int) -> void:
	var cell: float = board.CELL
	var stand_row := feet_row + 1
	if not on_floor:
		# 공중이면 발밑에 디딜 면부터 — 공중 높이를 디딘 면으로 보면 허공을 목표로 뛰어오른다
		var y := stand_row
		while y < board.rows + 1 and not (_solid(col, y) and not _solid(col, y - 1)):
			y += 1
		stand_row = mini(y, board.rows)
	var lava_row := int(floor(board.lava_y / cell))
	# 용암이 발밑 가까이 오면 급하다 — 오르기 값을 올리고 벽 타기 감점을 줄인다 (2026-12-15, coop_ai.md 2.3절)
	_urg = clampf((float(URG_ROWS) - float(lava_row - stand_row)) / float(URG_ROWS - 1), 0.0, 1.0)
	var best := -INF
	var best_x := col
	var best_row := stand_row
	var best_real := stand_row
	var reach := _reach_map(col, stand_row)
	for x: int in reach:
		var r: Array = reach[x]
		var now_s := int(r[0])
		var fut_s := int(r[1])
		var opts: Array = []
		if now_s >= 0:
			opts.append([now_s, 0.0, 0.0])
			if fut_s >= 0 and fut_s != now_s and fut_s >= int(r[2]) - REACH:
				opts.append([fut_s, _land_eta(x), 0.0])
		else:
			# 막힌 벽 — 벽 점프로 타 볼 수는 있다 (그 열 맨 위 면, 크게 덜)
			var top := _surface(x, feet_row, false)
			if top >= 0 and top < int(r[2]):
				opts.append([top, 0.0, (35.0 + float(int(r[2]) - REACH - top) * 8.0) * (1.0 - URG_WALL * _urg)])
		for o: Array in opts:
			var sc := _spot_score(x, int(o[0]), float(o[1]), col, stand_row, lava_row) - float(o[2])
			sc += _rng.randf_range(0.0, _noise)  # 실력이 낮을수록 엉뚱한 곳도 고른다
			if sc > best:
				best = sc
				best_x = x
				best_row = int(o[0])
				best_real = now_s if now_s >= 0 else int(o[0])
	_target_x = (float(best_x) + 0.5) * cell
	_target_row = best_row
	_keep_x = best_x
	# 아직 블록이 앉지 않은 자리면 지금 디딜 면으로 점프한다 (허공으로 뛰지 않는다)
	_jump_row = best_real


# --- 온라인: 받은 자리 따라가기 (2026-12-10) ----------------------------------


const NF_FLOOR := 1
const NF_DASH := 2
const NF_DASH_R := 4
const NF_FLOAT := 8
const NF_CLING_L := 16
const NF_CLING_R := 32
const NF_FACE_L := 64


## 이 냥이 상태 한 줄 — [x, y, vx, vy, 깃발, 부풀기 0~255]. 내 냥이(또는 방장의 AI)가 보낸다.
func net_state() -> Array:
	var f := 0
	f |= NF_FLOOR if on_floor else 0
	f |= NF_DASH if dash_timer > 0.0 else 0
	f |= NF_DASH_R if dash_dir > 0 else 0
	f |= NF_FLOAT if floating else 0
	f |= NF_CLING_L if cling_side < 0 else (NF_CLING_R if cling_side > 0 else 0)
	f |= NF_FACE_L if facing < 0 else 0
	return [int(round(position.x)), int(round(position.y)), int(round(velocity.x)), int(round(velocity.y)), f,
			int(puff * 255.0)]


func net_apply(a: Array) -> void:
	if a.size() < 6:
		return
	var p := Vector2(float(a[0]), float(a[1]))
	if not _net_has or position.distance_to(p) > NET_SNAP:
		position = p
	_net_has = true
	_net_pos = p
	_net_vel = Vector2(float(a[2]), float(a[3]))
	_net_age = 0.0
	var f := int(a[4])
	var floor_now := f & NF_FLOOR != 0
	if floor_now and not on_floor:
		squash_timer = SQUASH_TIME
	on_floor = floor_now
	if f & NF_DASH != 0:
		dash_timer = maxf(dash_timer, DASH_TIME * 0.6)
		dash_dir = 1 if f & NF_DASH_R != 0 else -1
	floating = f & NF_FLOAT != 0
	cling_side = -1 if f & NF_CLING_L != 0 else (1 if f & NF_CLING_R != 0 else 0)
	facing = -1 if f & NF_FACE_L != 0 else 1
	puff = float(a[5]) / 255.0


func _remote_step(delta: float) -> void:
	_net_age += delta
	if alive and _net_has:
		var want := _net_pos + _net_vel * minf(_net_age, NET_EXTRAP)
		position = position.lerp(want, clampf(delta * 14.0, 0.0, 1.0))
		velocity = _net_vel
	puppet_step(delta, false)
	_blink()
