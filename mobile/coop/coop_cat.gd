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
const REACH := 4  # 한 번에 오를 수 있다고 보는 칸 (점프 2.4칸 + 이단 점프 1.9칸)
const DANGER_ROWS := 9  # 디딜 곳 위로 이만큼 안에 떨어지는 블록이 있으면 위험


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
		return  # 쓰러진 냥이는 숨는다 — 부활 카운트는 화면 위 팀 줄이 보여 준다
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


func _draw_held_weapon(half: float) -> void:
	if mine:
		super(half)  # 무기는 내 냥이만 든다 (동료는 1단계에서 스킬을 쓰지 않는다)


# --- AI 동료 ---------------------------------------------------------------


func _solid(x: int, y: int) -> bool:
	if x < 0 or x >= board.COLS:
		return true
	if y >= board.rows:
		return true  # 출발 바닥 아래
	return board.grid.has(Vector2i(x, y))


## 떨어지는 블록이 차지한 칸 (지금 매달린 블록 + 떨어져 나간 블록들).
func _falling_cells() -> Array:
	var out: Array = []
	if board.piece_type != "":
		out.append_array(board._cells(board.piece_type, board.piece_rot, board.piece_pos))
	for e: Dictionary in board.loose:
		out.append_array(board._loose_cells(e))
	return out


## x 열에서 디딜 수 있는 가장 높은 면의 줄(그 위 한 칸이 비어 있는 칸) — 발 기준 창 안에서. 없으면 -1.
func _surface(x: int, feet_row: int) -> int:
	for y in range(feet_row - LOOK_UP, feet_row + LOOK_DOWN + 1):
		if _solid(x, y) and not _solid(x, y - 1):
			return y
	return -1


func _brain(delta: float) -> void:
	var cell: float = board.CELL
	var feet_row := int(floor((rect().end.y - 1.0) / cell))  # 몸이 있는 줄
	var col := int(floor(position.x / cell))
	_think_t -= delta
	if _think_t <= 0.0 or _target_x < 0.0 or (_danger_over(col, feet_row) and _think_t > 0.08):
		_think_t = _rng.randf_range(THINK_MIN, THINK_MAX)
		_pick_target(col, feet_row)
	var dx := _target_x - position.x
	_ax = 0.0 if absf(dx) < 6.0 else signf(dx)
	# 머리 위로 블록이 내려오면 지금 자리에서 비킨다.
	if _danger_over(col, feet_row) and _ax == 0.0:
		_ax = 1.0 if col < board.COLS / 2 else -1.0
	var stand_row := feet_row + 1  # 지금 디딘 면
	var want_up := _target_row < stand_row
	var blocked := false
	if _ax != 0.0:
		var probe := rect()
		probe.position.x += _ax * 10.0
		blocked = board.rect_blocked_for_player(probe)
	var press := false
	if on_floor:
		press = blocked or (want_up and absf(dx) < cell * 2.2)
	elif want_up or blocked:
		# 꼭대기쯤에서 아직 모자라면 이단 점프, 벽에 닿아 있으면 벽 점프
		var low := position.y > float(_target_row) * cell - SIZE * 0.6
		press = (velocity.y > -160.0 and low and air_jumps_left > 0) or wall_dir != 0
	if press and _hold_t <= 0.0:
		_jump_now = true
		_jump_held = true
		_hold_t = 0.22
	_hold_t = maxf(_hold_t - delta, 0.0)
	if _hold_t <= 0.0:
		_jump_held = false


func _danger_over(x: int, feet_row: int) -> bool:
	if _jam_threat(x, feet_row):
		return true
	for c: Vector2i in _falling_cells():
		if c.x == x and c.y <= feet_row and c.y >= feet_row - DANGER_ROWS:
			return true
	return false


## 방해 막대(coop_board "방해 막대" 절)가 이 열 row 줄에 선 냥이를 깔까.
func _jam_threat(x: int, row: int) -> bool:
	return board.has_method("jam_threat") and bool(board.call("jam_threat", x, row))


func _pick_target(col: int, feet_row: int) -> void:
	var cell: float = board.CELL
	var stand_row := feet_row + 1
	var falling := _falling_cells()
	var lava_row := int(floor(board.lava_y / cell))
	var best := -INF
	var best_x := col
	var best_row := stand_row
	for x in range(board.COLS):
		var s := _surface(x, feet_row)
		if s < 0:
			continue
		var gain := stand_row - s  # 양수 = 더 높은 곳
		var score := 0.0
		if gain > REACH:
			# 한 번에는 못 오르지만 벽 점프로 타 볼 수 있다 — 낮은 구덩이에 갇히는 것보다 낫다
			score += float(REACH) * 12.0 - 20.0 - float(gain - REACH) * 4.0
		else:
			score += float(clampi(gain, -4, REACH)) * 12.0
		score -= absf(float(x - col)) * 1.0
		for c: Vector2i in falling:
			if c.x == x and c.y < s and c.y >= s - DANGER_ROWS:
				score -= 60.0
				break
		# 동료와 한 자리에 뭉치지 않는다 — 블록 하나에 같이 깔린다
		for m in board.cats:
			if m == self or not m.alive:
				continue
			var mx := int(floor(m.position.x / cell))
			var mt := int(floor(float(m.get("_target_x")) / cell)) if m.get("_target_x") != null else mx
			if mx == x or mt == x:
				score -= 9.0
		if s >= lava_row - 1:
			score -= 60.0
		if _jam_threat(x, s):
			score -= 80.0  # 방해 막대가 떨어질 열 — 빈 칸 열·처마 밑으로 (2026-12-11)
		score += _rng.randf_range(0.0, 3.0)  # 동료마다 조금씩 다른 곳으로
		if score > best:
			best = score
			best_x = x
			best_row = s
	_target_x = (float(best_x) + 0.5) * cell
	_target_row = best_row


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
