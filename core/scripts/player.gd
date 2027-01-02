class_name Player
extends Node2D
## Cube-cat character: run, double-tap dash, jump with air control,
## wall jump, balloon float (jump again in the air), fast fall. Custom AABB physics against the EscapeBoard grid.

const CatArt := preload("res://core/scripts/cat_art.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const DeathGhost := preload("res://core/scripts/death_ghost.gd")

const SIZE := 50.0
const SQUASH_TIME := 0.12
const SCARE_EASE := 7.0  # 놀람이 풀리는 속도 (놀라는 건 즉시, 푸는 건 천천히)
const JOLT_TIME := 0.22  # 착지 충격에 몸이 튀는 시간

const BODY_COLOR := Color("f4e3c8")
const EAR_COLOR := Color("d9a05c")
const DEAD_BODY_COLOR := Color("a8a29a")
const DEAD_EAR_COLOR := Color("7d7770")
const INK_COLOR := Color("4a3b30")
const RUN_SPEED := 330.0
const DASH_SPEED := 850.0
const DASH_TIME := 0.22
const DASH_COOLDOWN := 0.25
const DOUBLE_TAP := 0.3
const BREAK_PROBE := 10.0
const KNOCKBACK_SPEED := 420.0
const KNOCKBACK_TIME := 0.15
const WALL_SLIDE_SPEED := 160.0
const WALL_JUMP_PUSH := 430.0
const WALL_JUMP_TIME := 0.18
## 공중 동작 (board.air_moves — 모바일 규칙 판, docs/systems/air_moves.md)
const CLING_HOLD := 0.45  # 벽 쪽을 누르고 있으면 이만큼 딱 붙어 멈춘다 (초)
const CLING_SLIDE := 70.0  # 그 뒤로는 이 속도로 천천히 미끄러진다 (px/s)
const CLING_HEAD_GAP := 6.0  # 머리 위 이 안에 블록 아랫면이 있으면 벽에 붙지 않는다 (px)
const WALL_GRACE := 0.1  # 벽에서 막 떨어진 뒤에도 벽 점프로 받아 주는 시간 (초)
const AIR_JUMPS := 1  # 공중 점프 수 (땅·벽 점프에서 다시 찬다)
const DOUBLE_JUMP_FACTOR := 0.88  # 이단 점프 세기 (× 땅 점프)
const DJ_GROUND_SKIP := 18.0  # 땅 바로 위에서 누른 점프는 이단 점프 대신 착지 점프로 미룬다 (px)
const DJ_RING_TIME := 0.24  # 이단 점프 발밑 고리
const FLAP_TIME := 0.18  # 날갯짓 한 번에 몸이 출렁이는 시간
const PUFF_TIME := 0.14  # 부풀고 꺼지는 데 걸리는 시간
const GAUGE_SIZE := Vector2(58.0, 10.0)  # 머리 위 풍선 게이지 막대
const GAUGE_LINGER := 0.7  # 게이지가 다 찬 뒤 막대가 남아 있는 시간
const GAUGE_FLASH := 0.25  # 게이지가 모자라 거절당했을 때 막대가 번쩍이는 시간
const GRAVITY := 2300.0
const FAST_FALL_FACTOR := 2.2
const MAX_FALL := 1300.0
const JUMP_VEL := -840.0
const COYOTE := 0.1
const JUMP_BUFFER := 0.12
const STEP := 4.0

## 풍선 점프 (커비식): 공중에서 점프를 다시 누르면 몸을 부풀려 뜨고, 연타하면
## 더 오른다. 테스트 중인 값이라 인스펙터에서 바로 만질 수 있게 열어 둔다.
@export_group("풍선 점프")
## 공중에서 점프를 누를 때마다 위로 붙는 속도 (px/s, × jump 능력치)
@export var float_flap_velocity := -430.0
## 부푼 동안의 중력 (px/s²) — 평소 GRAVITY 보다 훨씬 가볍다
@export var float_gravity := 900.0
## 부푼 채 가만히 있으면 이 속도로 천천히 가라앉는다 (px/s)
@export var float_max_fall := 140.0
## 부푼 동안의 좌우 이동 배율
@export var float_move_factor := 0.75
## 마지막으로 디딘 자리에서 몇 칸 위까지 뜰 수 있는가 (칸 = board.CELL)
@export var float_max_height_cells := 5.0
## 부풀었을 때 몸 그림 배율 (판정 크기는 그대로)
@export var float_puff_scale := 1.28
## 풍선 게이지(0~1): 공중에서 점프를 한 번 누를 때마다 드는 양
@export var float_gauge_flap_cost := 0.12
## 부풀어 떠 있는 동안 초당 줄어드는 양
@export var float_gauge_drain := 0.25
## 바닥에 서 있는 동안 초당 차는 양 (공중에서는 차지 않는다)
@export var float_gauge_refill := 0.18
## 착지한 뒤 차기 시작할 때까지의 뜸 (초)
@export var float_gauge_refill_delay := 0.4

var velocity := Vector2.ZERO
var alive := true
var on_floor := false
var dash_timer := 0.0
var dash_dir := 0
var dash_cooldown := 0.0
var coyote_timer := 0.0
var jump_buffer := 0.0
var knockback_timer := 0.0
var knockback_vx := 0.0
var wall_dir := 0  # -1: wall on the left, 1: on the right, 0: none
var squash_timer := 0.0
var wall_jumps_left := 1
var air_jumps_left := AIR_JUMPS  # 공중 동작 판: 남은 이단 점프
var last_wall_side := 0  # 공중 동작 판: 마지막으로 차고 나온 벽 (-1/1, 0 = 착지 뒤 아직 없음)
var cling_side := 0  # 지금 붙어 있는 벽 (-1/1, 0 = 안 붙음) — 그림·리플레이용
var _wall_step := 0.0
var cling_t := 0.0
var wall_grace := 0.0
var wall_grace_side := 0
var dj_ring := 0.0  # 이단 점프 고리가 남은 시간
## 갈고리 무기 (docs/systems/weapons.md) — 줄이 박히면(hook_wait 뒤) hook_target 으로 끌려간다.
var hook_on := false
var hook_wait := 0.0
var hook_t := 0.0
var hook_target := Vector2.ZERO
var hook_wall := 0  # 벽에 건 갈고리 (-1/1) — 닿으면 그 벽에 붙는다 (2026-12-14 원더 "벽에도 사용")
var hook_hold := 0.0  # 벽에 끌려가 붙은 뒤 누르지 않아도 붙어 있는 남은 시간
const HOOK_WALL_HOLD := 0.8  # 그 시간 (초) — 그동안 벽 점프로 이어 갈 수 있다
const HOOK_MAX_T := 0.7  # 이만큼 끌려가도 못 닿으면 거기서 놓는다
var dj_ring_pos := Vector2.ZERO  # 고리 자리 (보드 좌표)
var floating := false  # 풍선처럼 부풀어 떠 있는 중
var float_base_y := 0.0  # 마지막으로 디딘 자리 — 뜰 수 있는 높이의 기준
var flap_timer := 0.0
var float_gauge := 1.0  # 풍선 게이지 (0~1) — 바닥에서만 찬다
var gauge_wait := 0.0  # 착지 뒤 게이지가 차기 시작할 때까지 남은 시간
var gauge_show := 0.0  # 머리 위 게이지 막대가 보이는 남은 시간
var gauge_flash := 0.0
var puff := 0.0  # 부푼 정도 (0~1) — 그림만 따라간다
var facing := 1
var head_cd := 0.0  # 간편 규칙: 머리 받기 쿨다운
var hold_flap := 0.0  # 간편 규칙: 점프를 누르고 있는 동안 다음 날갯짓까지
## 간편 규칙에서 점프를 누르고 있을 때 날갯짓 간격 (초) — 연타하면 더 빨리도 된다.
const HOLD_FLAP_TIME := 0.22
var last_tap := {-1: -1e9, 1: -1e9}
var skin_override := ""
var _alert_age := 0.0
var scare := 0.0  # 머리 위 블록이 얼마나 가까운가 (0~1) — 움츠림·놀란 표정을 몬다
var jolt := 0.0  # 근처에 블록이 박힌 충격 (0~1) — 몸이 한 번 튄다
# Per-cat stat multipliers, refreshed from GameState on respawn.
var stat_speed := 1.0
var stat_jump := 1.0
var stat_dash := 1.0
var stat_weight := 1.0
var stat_push := 2  # dash shove power, in cells
@onready var board: EscapeBoard = get_parent()


var _sky := preload("res://core/scripts/sky_cat.gd").new()
var _sky_drop := false

func _ready() -> void:
	_sky.reset(position.y + SIZE / 2.0)
	_refresh_stats()


# --- 몸짓 (그림만, 판정과 무관) — docs/systems/cat_motion.md -------------------------
## 2026-12-15 원더 "캐릭터 이미지 애니메이션을 좀더 과장되고 찰지게": 몸 크기를 용수철로 몰아
## 착지·도약·머리 박기·방향 전환에 한 번 크게 눌렸다가 출렁이며 돌아온다. 달릴 땐 통통 튀고
## 가는 쪽으로 기울며, 서 있으면 숨을 쉰다. 내 냥이·동료·AI·리플레이 모두 같은 _process 로 돈다.
const MOTION_K := 520.0  # 용수철 세기 — 클수록 빨리 돌아온다
const MOTION_DAMP := 13.0  # 감쇠 — 작을수록 더 오래 출렁인다 (임계 감쇠 ≈ 45.6)
const LAND_KICK := 16.0  # 착지 눌림 세기 (× 떨어진 속도 비율)
const TAKEOFF_KICK := 9.0  # 도약 늘어남 세기
const RUN_HOP := 7.0  # 달릴 때 통통 튀는 높이 (px)
const RUN_HOP_RATE := 15.0  # 그 빠르기 (rad/s)
const LEAN_MAX := 0.2  # 달릴 때 기울기 최대 (rad ≈ 11°)
const DASH_LEAN := 0.34  # 대시 기울기 (rad ≈ 19°)
const BREATH := 0.035  # 서 있을 때 숨쉬기 폭
var _m_scale := Vector2.ONE  # 지금 몸 크기 배율 (용수철)
var _m_vel := Vector2.ZERO  # 그 속도
var _m_lean := 0.0  # 지금 기울기 (rad)
var _m_hop := 0.0  # 달리기 통통 위상
var _m_breath := 0.0  # 숨쉬기 위상
var _m_floor := true  # 지난 프레임 상태 — 사건(착지·도약) 알아채기
var _m_vy := 0.0
var _m_vx := 0.0
var _m_dash := 0.0


var gear_pose := preload("res://core/scripts/gear_pose.gd").new()


func _process(delta: float) -> void:
	if board != null and not board.is_paused:
		gear_pose.step(delta)
	if delta <= 0.0:
		return
	_ghost_step()
	_motion_step(minf(delta, 1.0 / 30.0))


## 쓰러지는 순간 몸은 사라지고 유령이 스르륵 올라간다 (2026-12-22 원더, 캣트리스 런과 같은 연출 — cat_motion.md 7절).
## alive 가 바뀐 것만 보므로 동료·원격 냥이·리플레이도 같다. 세로(모바일)만 — 가로(PC)는 예전 X 눈 모습 그대로.
var _was_alive := true
var _ghost: Node2D


func _ghost_step() -> void:
	if alive == _was_alive:
		return
	_was_alive = alive
	if is_instance_valid(_ghost):
		_ghost.queue_free()  # 되살아났거나 리플레이를 되감았다
	_ghost = null
	queue_redraw()
	if alive or not board._portrait():
		return
	_ghost = DeathGhost.new()
	_ghost.position = position
	_ghost.lava = position.y + SIZE / 2.0 > board.lava_y - 0.5
	board.add_child(_ghost)


## 상태 변화를 사건으로 읽어 용수철을 튕기고, 상태에 맞는 목표 몸 크기로 끌어당긴다.
func _motion_step(delta: float) -> void:
	if not alive:
		_m_scale = Vector2.ONE
		_m_vel = Vector2.ZERO
		_m_lean = 0.0
		_m_floor = on_floor
		return
	var vy := velocity.y
	var vx := velocity.x
	# 착지: 떨어진 속도만큼 납작하게 퍼진다.
	if on_floor and not _m_floor and _m_vy > 120.0:
		var p := clampf(_m_vy / 1300.0, 0.25, 1.0)
		_m_vel += Vector2(0.7, -1.0) * LAND_KICK * p
	# 도약 (땅·벽·이단·풍선 점프): 위로 쭉 늘어난다.
	elif vy < -300.0 and _m_vy > -120.0:
		_m_vel += Vector2(-0.6, 1.0) * TAKEOFF_KICK
	# 머리 박기: 위로 가다 딱 멈추면 위아래로 찌그러진다.
	elif not on_floor and _m_vy < -300.0 and absf(vy) < 1.0:
		_m_vel += Vector2(0.6, -1.0) * TAKEOFF_KICK * 0.8
	# 대시 시작: 옆으로 쭉 늘어난다.
	if dash_timer > 0.0 and _m_dash <= 0.0:
		_m_vel += Vector2(1.0, -0.7) * TAKEOFF_KICK
	# 땅에서 방향을 홱 바꾸면 한 번 휘청.
	if on_floor and signf(vx) != 0.0 and signf(_m_vx) == -signf(vx) and absf(vx) > 150.0:
		_m_vel += Vector2(0.4, -0.5) * TAKEOFF_KICK * 0.5
	# 목표 몸 크기: 공중에서는 오를 때 길쭉, 꼭대기에서 살짝 동그랗게, 빨리 떨어지면 다시 길쭉.
	var want := Vector2.ONE
	if dash_timer > 0.0:
		want = Vector2(1.22, 0.84)
	elif not on_floor and not floating and cling_side == 0:
		if vy < -150.0:
			var u := clampf(-vy / 840.0, 0.0, 1.0)
			want = Vector2(1.0 - 0.16 * u, 1.0 + 0.22 * u)
		elif vy < 200.0:
			want = Vector2(1.06, 0.95)  # 꼭대기 — 잠깐 붕 뜬다
		else:
			var u := clampf((vy - 200.0) / 1000.0, 0.0, 1.0)
			want = Vector2(1.0 - 0.12 * u, 1.0 + 0.18 * u)
	# 용수철 (반암시적 오일러).
	_m_vel += ((want - _m_scale) * MOTION_K - _m_vel * MOTION_DAMP) * delta
	_m_scale += _m_vel * delta
	_m_scale = _m_scale.clamp(Vector2(0.55, 0.55), Vector2(1.6, 1.6))
	# 달리기 통통 + 기울기.
	var run := on_floor and absf(vx) > 40.0
	var spd := clampf(absf(vx) / RUN_SPEED, 0.0, 1.0)
	if run:
		_m_hop += delta * RUN_HOP_RATE * (0.7 + 0.3 * spd)
	else:
		# 내려앉을 때 통통이 바닥(0)으로 마저 떨어지게 위상을 반 바퀴 끝까지 민다.
		var rest := ceilf(_m_hop / PI) * PI
		_m_hop = move_toward(_m_hop, rest, delta * RUN_HOP_RATE)
	var lean_want := 0.0
	if dash_timer > 0.0:
		lean_want = DASH_LEAN * float(dash_dir)
	elif cling_side == 0:
		lean_want = LEAN_MAX * clampf(vx / RUN_SPEED, -1.3, 1.3) * (1.0 if on_floor else 0.6)
	_m_lean = lerpf(_m_lean, lean_want, clampf(delta * 14.0, 0.0, 1.0))
	_m_breath = fmod(_m_breath + delta * TAU / 1.7, TAU)
	_m_floor = on_floor
	_m_vy = vy
	_m_vx = vx
	_m_dash = dash_timer
	queue_redraw()


## 그릴 때 쓰는 몸짓: [크기 배율, 기울기(rad), 위로 뜬 높이(px)].
func _motion_pose() -> Array:
	var sc := _m_scale
	var lift := 0.0
	if on_floor and alive:
		var hop := absf(sin(_m_hop))
		lift = hop * RUN_HOP * (0.6 + 0.4 * clampf(absf(velocity.x) / RUN_SPEED, 0.0, 1.0))
		# 통통 튈 때 바닥에 닿는 순간 살짝 눌린다.
		var touch := 1.0 - hop
		if absf(velocity.x) > 40.0:
			sc *= Vector2(1.0 + 0.08 * touch * touch, 1.0 - 0.1 * touch * touch)
		elif absf(_m_scale.y - 1.0) < 0.02:
			# 서 있을 땐 숨을 쉰다.
			var b := sin(_m_breath) * BREATH
			sc *= Vector2(1.0 - b * 0.6, 1.0 + b)
	return [sc, _m_lean, lift]


## Reads the selected (or override) cat's stat multipliers.
func _refresh_stats() -> void:
	var skin_id := skin_override
	if skin_id == "":
		skin_id = GameState.selected_cat
	var stats: Dictionary = GameState.cat_stats(skin_id)
	stat_speed = stats.get("speed", 1.0)
	stat_jump = stats.get("jump", 1.0)
	stat_dash = stats.get("dash", 1.0)
	stat_weight = stats.get("weight", 1.0)
	stat_push = int(stats.get("push", 2))


func respawn(pos: Vector2) -> void:
	_refresh_stats()
	position = pos
	_sky.reset(position.y + SIZE / 2.0)
	velocity = Vector2.ZERO
	alive = true
	on_floor = false
	scare = 0.0
	jolt = 0.0
	dash_timer = 0.0
	dash_cooldown = 0.0
	coyote_timer = 0.0
	jump_buffer = 0.0
	knockback_timer = 0.0
	wall_dir = 0
	wall_jumps_left = 1
	_reset_air_moves()
	floating = false
	float_base_y = pos.y
	flap_timer = 0.0
	float_gauge = 1.0
	gauge_wait = 0.0
	gauge_show = 0.0
	gauge_flash = 0.0
	puff = 0.0
	facing = 1
	hook_on = false
	queue_redraw()


func die() -> void:
	alive = false
	hook_on = false
	queue_redraw()


## 턴 규칙: 블록을 놓는 데 쓴 점프 — 손을 뗄 때까지 냥이는 점프로 받지 않는다.
var eat_jump := false


## 입력·소리 — 기본은 이 기기의 입력과 소리. 협동 판의 AI·원격 동료 냥이는 덮어 쓴다
## (mobile/coop/coop_cat.gd, docs/systems/coop.md).
func _pressed(action: String) -> bool:
	return Input.is_action_pressed(action)


func _just(action: String) -> bool:
	return Input.is_action_just_pressed(action)


func _axis() -> float:
	return Input.get_axis("move_left", "move_right")


func _sfx(sound: String, pitch := 1.0, vol_db := 0.0) -> void:
	Sfx.play(sound, pitch, vol_db)


func rect() -> Rect2:
	return Rect2(position - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE)


func _physics_process(delta: float) -> void:
	if board.puppet:
		return  # 리플레이: replay_driver.gd 가 자리·자세를 넣는다
	if not alive or not board.playing or board.is_paused:
		return
	if board.fever_on():
		# 피버타임: 중력도 블록도 없다. 저 혼자 솟구치고, 조작은 좌우뿐 —
		# 별을 훑으러 다니라고 남겨 둔 폭이다.
		_fever_motion(delta)
		queue_redraw()
		return
	if hook_on:
		hook_wait -= delta
		if hook_wait <= 0.0:
			_hook_motion(delta)
			queue_redraw()
			return
	squash_timer = maxf(squash_timer - delta, 0.0)
	flap_timer = maxf(flap_timer - delta, 0.0)
	hook_hold = maxf(hook_hold - delta, 0.0)
	var was_floating := floating
	# 머리 위 블록: 놀라는 건 즉시, 푸는 건 천천히 — 스쳐 지나가도 여운이 남는다.
	scare = maxf(board.overhead_threat(rect()), scare - delta * SCARE_EASE)
	jolt = maxf(jolt - delta / JOLT_TIME, 0.0)
	if eat_jump and not _pressed("jump"):
		eat_jump = false
	# 냥이 조준 규칙(board.aim)은 블록 차례에도 냥이를 움직인다 — 냥이가 곧 조준점이다.
	var aiming: bool = board.aim and board.block_turn()
	var frozen: bool = board.block_turn() and not aiming
	# 턴 규칙의 블록 차례: 조작은 블록 몫이라 냥이는 입력을 받지 않는다. 공중이었다면
	# 얼리지 않고 가로 속도만 0으로 — 중력으로 그대로 내려앉는다.
	modulate = modulate.lerp(Color(0.72, 0.74, 0.8) if frozen else Color.WHITE,
			clampf(delta * 10.0, 0.0, 1.0))
	_sky_drop = false
	if frozen:
		velocity.x = 0.0
		dash_timer = 0.0
		knockback_timer = 0.0
		jump_buffer = 0.0
		hold_flap = 0.0
		floating = false
		cling_side = 0
		coyote_timer = COYOTE if on_floor else 0.0
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	else:
		_handle_input(delta)
	dj_ring = maxf(dj_ring - delta, 0.0)
	var x_before := position.x
	if aiming:
		_aim_lava_stop(delta)
	# Capture velocity before vertical resolution and sample feet after it, in board space.
	var incoming_y := velocity.y
	var before_dash := dash_timer
	_apply_motion(delta)
	_sky.sample(delta, position.y + SIZE / 2.0, board.CELL, on_floor, _sky_drop,
			incoming_y, position.x - x_before, dash_timer, facing,
			(incoming_y < -300 and velocity.y == 0 and not on_floor) or (before_dash > 0 and dash_timer == 0))
	if aiming:
		# 누르는데 못 나아갔다(벽·쌓인 블록·용암 턱) → 조준만 그쪽으로 더 간다 (escape_board._aim_track).
		var ax := _axis()
		board.aim_push = int(signf(ax)) if ax != 0.0 and absf(position.x - x_before) < 0.5 else 0
	else:
		board.aim_push = 0
	if was_floating and not floating:
		# 바람이 빠지는 순간: 발밑으로 훅 불어 낸다.
		board.land_dust(Vector2(position.x, rect().end.y), 0.35)
	puff = move_toward(puff, 1.0 if floating else 0.0, delta / PUFF_TIME)
	gauge_flash = maxf(gauge_flash - delta, 0.0)
	gauge_show = GAUGE_LINGER if float_gauge < 1.0 else maxf(gauge_show - delta, 0.0)
	queue_redraw()


## 냥이 조준의 블록 차례: 바닥을 딛고 걷다가 다음 칸 아래가 디딜 곳 없는 용암이면 턱에서 멈춘다
## (무한의 계단만 — escape_board.aim_lava_col). 멈춘 채 더 누르면 조준이 용암 위로 나아간다.
func _aim_lava_stop(delta: float) -> void:
	if not on_floor or velocity.x == 0.0:
		return
	var d := signf(velocity.x)
	var lead := position.x + d * SIZE / 2.0 + velocity.x * delta
	var col := int(floor((lead - d * 0.01) / board.CELL))
	if not board.aim_lava_col(col, rect().end.y):
		return
	velocity.x = 0.0
	dash_timer = 0.0
	var edge := float(col if d > 0.0 else col + 1) * board.CELL
	var want := edge - d * SIZE / 2.0
	if (want - position.x) * d < 0.0:
		return  # 이미 턱 너머에 걸쳐 있으면 끌어당기지 않는다
	position.x = want


## 피버타임 상승: 위로는 보드가 정한 속도로 일정하게, 좌우만 조작이 먹는다.
## 벽 안쪽으로만 가둬 두고 블록 충돌은 아예 재지 않는다 — 스택을 뚫고 오른다.
## 리플레이 재생 — 기록이 넣어 준 상태 위에서 그림만 흐르게 한다 (착지 눌림·충격 떨림·차례 색).
func puppet_step(delta: float, frozen: bool) -> void:
	squash_timer = maxf(squash_timer - delta, 0.0)
	jolt = maxf(jolt - delta / JOLT_TIME, 0.0)
	if dash_timer > 0.0:
		dash_timer = maxf(dash_timer - delta, 0.0)
	dj_ring = maxf(dj_ring - delta, 0.0)
	modulate = modulate.lerp(Color(0.72, 0.74, 0.8) if frozen else Color.WHITE,
			clampf(delta * 10.0, 0.0, 1.0))
	queue_redraw()


func _fever_motion(delta: float) -> void:
	squash_timer = 0.0
	scare = 0.0
	jolt = maxf(jolt - delta / JOLT_TIME, 0.0)
	dash_timer = 0.0
	knockback_timer = 0.0
	on_floor = false
	coyote_timer = 0.0
	wall_dir = 0
	wall_jumps_left = 1
	_reset_air_moves()
	floating = false
	puff = 0.0
	gauge_show = 0.0
	float_base_y = position.y
	var axis := _axis()
	if axis != 0.0:
		facing = int(signf(axis))
	velocity = Vector2(axis * RUN_SPEED * stat_speed * board.FEVER_STEER, -board.fever_rise())
	position += velocity * delta
	position.x = clampf(position.x, SIZE / 2.0,
			board.COLS * board.CELL - SIZE / 2.0)


## 스프링 발판 (escape_board._weapon_spring) — 위로 vy(음수) 로 튀어 오른다. 갈고리·벽 붙기·풍선은 끊고,
## 이단 점프·벽 점프를 다시 채운다(튀어 오른 꼭대기에서 이어 갈 수 있게).
func spring_launch(vy: float) -> void:
	hook_on = false
	hook_wall = 0
	hook_hold = 0.0
	floating = false
	dash_timer = 0.0
	knockback_timer = 0.0
	velocity.y = vy
	on_floor = false
	coyote_timer = 0.0
	jump_buffer = 0.0
	wall_jumps_left = 1
	_reset_air_moves()
	squash_timer = 0.0


## 갈고리가 쏘였다 — wait 초 뒤(줄이 닿으면) target 으로 끌려간다 (escape_board._weapon_hook).
func hook_start(target: Vector2, wait: float, wall := 0) -> void:
	hook_on = true
	hook_wall = wall
	hook_hold = 0.0
	hook_wait = wait
	hook_t = 0.0
	hook_target = target
	floating = false


## 끌려가는 중: 중력 없이 곧장 — 세로 먼저, 가로 다음으로 움직여 턱 모서리에 걸리지 않는다.
func _hook_motion(delta: float) -> void:
	hook_t += delta
	var to := hook_target - position
	if absf(to.x) > 1.0:
		facing = int(signf(to.x))
	var step := Weapons.HOOK_PULL * delta
	var mv := to if to.length() <= step else to.normalized() * step
	var by := _move_axis(Vector2(0.0, mv.y))
	var bx := _move_axis(Vector2(mv.x, 0.0))
	var stuck := by and bx
	if (hook_target - position).length() < 2.0 or stuck or hook_t >= HOOK_MAX_T:
		hook_on = false
		velocity = Vector2(0.0, -140.0)  # 놓는 순간 살짝 떠서 턱 위에 사뿐히
		dash_timer = 0.0
		on_floor = false
		wall_jumps_left = 1
		_reset_air_moves()  # 매달린 곳에서 다시 뛸 수 있다
		if hook_wall != 0 and board.air_moves and _can_cling(hook_wall):
			# 벽에 건 갈고리: 그 벽에 붙는다 — 누르지 않아도 HOOK_WALL_HOLD 동안, 벽 점프로 이어 간다.
			velocity = Vector2.ZERO
			wall_dir = hook_wall
			cling_side = hook_wall
			cling_t = 0.001
			facing = -hook_wall
			hook_hold = HOOK_WALL_HOLD
		hook_wall = 0
		board.land_dust(Vector2(position.x, rect().end.y), 0.3)
		_sfx("land", 1.2)


## 옆에서 블록이 쿵 하고 박혔다 — 몸이 한 번 튄다 (escape_board가 부른다).
func shock(power: float) -> void:
	board._rec_fx(["ck", power])
	jolt = maxf(jolt, clampf(power, 0.0, 1.0))
	squash_timer = maxf(squash_timer, SQUASH_TIME * 0.7 * power)


func _handle_input(delta: float) -> void:
	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	# 풍선 게이지는 바닥을 딛고 잠깐 숨을 고른 뒤에만 찬다.
	if on_floor:
		gauge_wait = maxf(gauge_wait - delta, 0.0)
		if gauge_wait <= 0.0:
			float_gauge = minf(float_gauge + float_gauge_refill * delta, 1.0)
	else:
		gauge_wait = float_gauge_refill_delay
	var now := Time.get_ticks_msec() / 1000.0
	# 대시는 간편·턴 규칙에서도 쓴다 (2026-12-06 원더: 다시 열기 — docs/systems/simple_rules.md)
	var simple := board.simple  # 간편 규칙: 풍선은 누르고 있기, 낙하 키 없음
	head_cd = maxf(head_cd - delta, 0.0)
	for dir in [-1, 1]:
		var action := "move_left" if dir == -1 else "move_right"
		if _just(action):
			if now - last_tap[dir] <= DOUBLE_TAP and dash_cooldown <= 0.0 and not board.no_dash:
				dash_timer = DASH_TIME
				dash_dir = dir
				dash_cooldown = DASH_COOLDOWN / stat_dash
				_sfx("dash")
			last_tap[dir] = now
	var axis := _axis()
	if axis != 0.0:
		facing = int(signf(axis))
	# Shift dash: dashes toward the held direction, or the way we last faced.
	if _just("dash") and dash_cooldown <= 0.0 and not board.no_dash:  # 대시 없음 판 (2026-12-17 원더)
		dash_timer = DASH_TIME
		dash_dir = int(signf(axis)) if axis != 0.0 else facing
		dash_cooldown = DASH_COOLDOWN / stat_dash
		_sfx("dash")
	if knockback_timer > 0.0:
		knockback_timer -= delta
		velocity.x = knockback_vx
	elif dash_timer > 0.0:
		dash_timer -= delta
		velocity.x = dash_dir * DASH_SPEED * stat_dash
	else:
		var target_x := float(axis) * RUN_SPEED * stat_speed
		velocity.x = board.treats.slip(board,self,target_x,delta,RUN_SPEED*stat_speed) if board.treats != null else target_x
		if floating:
			velocity.x *= float_move_factor
	if dash_timer > 0.0:
		floating = false  # 대시는 바람을 빼고 나간다
	if _just("jump") and not eat_jump:
		jump_buffer = JUMP_BUFFER
	else:
		jump_buffer = maxf(jump_buffer - delta, 0.0)
	coyote_timer = COYOTE if on_floor else maxf(coyote_timer - delta, 0.0)
	wall_dir = _wall_contact()
	if board.air_moves:
		# 벽에서 막 떨어진 뒤에도 잠깐은 그 벽을 차고 나갈 수 있다 (손이 한 박자 늦어도 받아 준다).
		if wall_dir != 0 and not on_floor:
			wall_grace = WALL_GRACE
			wall_grace_side = wall_dir
		else:
			wall_grace = maxf(wall_grace - delta, 0.0)
	var jump_vel := JUMP_VEL * stat_jump
	if jump_buffer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_vel
		jump_buffer = 0.0
		coyote_timer = 0.0
		_sfx("jump")
	elif _just("jump") and not on_floor and not eat_jump:
		_air_jump()
		hold_flap = HOLD_FLAP_TIME
	elif simple and not board.no_float and _pressed("jump") and not on_floor \
			and velocity.y >= 0.0:
		# 간편 규칙: 공중에서 점프를 누르고 있으면 내려오기 시작할 때부터 저절로 퍼덕인다
		# (게이지 규칙은 그대로 — 가득 차야 부풀기 시작하고, 다 쓰면 바람이 빠진다).
		hold_flap -= delta
		if hold_flap <= 0.0:
			hold_flap = HOLD_FLAP_TIME
			if floating or float_gauge >= 1.0:
				_flap()
	elif not _pressed("jump"):
		hold_flap = 0.0
	var fast_fall := not simple and not board.no_spin and _pressed("soft_drop")
	if floating and fast_fall:
		floating = false  # 낙하 키는 바람을 빼고 곧장 떨어진다
	if floating:
		float_gauge = maxf(float_gauge - float_gauge_drain * delta, 0.0)
		if float_gauge <= 0.0:
			floating = false  # 게이지가 바닥나면 바람이 빠진다
	if floating:
		velocity.y = minf(velocity.y + float_gravity * delta, float_max_fall)
		# 뜰 수 있는 높이는 마지막으로 디딘 자리 기준으로 정해져 있다.
		var top_y := float_base_y - float_max_height_cells * board.CELL
		if velocity.y < 0.0:
			velocity.y = maxf(velocity.y, minf((top_y - position.y) / delta, 0.0))
	else:
		var g := GRAVITY
		if velocity.y > 0.0 and fast_fall:
			_sky_drop = true
			g *= FAST_FALL_FACTOR * stat_weight
		velocity.y = minf(velocity.y + g * delta, MAX_FALL)
	# 벽 붙기 (공중 동작 판): 공중에서 벽 쪽을 누르고 있으면 딱 붙어 멈췄다가(CLING_HOLD)
	# 천천히 미끄러진다. 방금 차고 나온 벽에는 다시 붙지 않는다 — 한쪽 벽만 타고 오르는 길을 막는다.
	if last_wall_side != 0 and cling_side == last_wall_side and (wall_dir != last_wall_side or int(signf(axis)) != wall_dir):
		cling_t = 0.0  # 이전 벽의 미끄럼 시간이 반대편 벽의 붙기 시간을 깎지 않게 한다.
	cling_side = 0
	if board.air_moves and not on_floor and wall_dir != 0 \
			and (int(signf(axis)) == wall_dir or (hook_hold > 0.0 and axis == 0.0)) \
			and knockback_timer <= 0.0 and dash_timer <= 0.0 \
			and velocity.y >= 0.0 and _can_cling(wall_dir):
		if wall_dir == last_wall_side:
			# 같은 벽에 돌아오면 미끄럼 자세만 복원한다. 정지·재도약은 주지 않는다.
			if not fast_fall:
				cling_side = wall_dir
				cling_t = maxf(cling_t, CLING_HOLD) + delta
				facing = -wall_dir
		else:
			if cling_t <= 0.0:
				_sfx("land", 1.3, -6.0)  # 착 — 붙는 순간
			cling_side = wall_dir
			cling_t += delta
			velocity.y = 0.0 if cling_t < CLING_HOLD else CLING_SLIDE
			facing = -wall_dir
	# Hug a wall while falling to slide down it slowly (unless fast-falling).
	if not on_floor and wall_dir != 0 and not fast_fall and velocity.y > WALL_SLIDE_SPEED:
		velocity.y = WALL_SLIDE_SPEED


## 공중에서 누른 점프: 벽에 붙어 있고 벽 점프가 남아 있으면 벽 점프가 먼저,
## 아니면 풍선 점프다. 풍선 점프는 입력 버퍼를 그대로 둬서, 바닥 직전에 누른
## 점프는 착지하자마자 평소 점프로 나간다.
func _air_jump() -> void:
	if board.air_moves:
		_air_move_jump()
		return
	if wall_dir != 0 and wall_jumps_left > 0:
		# Wall jump: leap up and away from the wall, once per airtime.
		velocity.y = JUMP_VEL * stat_jump
		knockback_timer = WALL_JUMP_TIME
		knockback_vx = -wall_dir * WALL_JUMP_PUSH
		wall_jumps_left -= 1
		jump_buffer = 0.0
		dash_timer = 0.0
		floating = false  # 부푼 채 벽을 차면 바람이 빠진다
		_sfx("walljump")
	elif not board.no_float:
		_flap()


## 공중 동작 판의 공중 점프 (docs/systems/air_moves.md):
## ① 벽에 붙어 있거나 막 떨어졌으면(WALL_GRACE) 벽 점프 — 벽 반대편 위로 튀어 나간다.
##    같은 벽은 착지하기 전까지 한 번뿐이고(last_wall_side), 벽 점프는 이단 점프를 다시 채운다.
## ② 아니면 이단 점프 (체공 중 AIR_JUMPS번) — 벽 점프로 튕겨 나가는 중이면 그 밀림을 끊고 다시 조종한다.
## 땅 바로 위로 떨어지는 중에 누른 점프는 쓰지 않고 입력 버퍼에 남겨 착지 점프로 나가게 한다.
func _air_move_jump() -> void:
	var side := wall_dir if wall_dir != 0 else (wall_grace_side if wall_grace > 0.0 else 0)
	if side != 0 and side != last_wall_side:
		velocity.y = JUMP_VEL * stat_jump
		knockback_timer = WALL_JUMP_TIME
		knockback_vx = -side * WALL_JUMP_PUSH
		last_wall_side = side
		air_jumps_left = AIR_JUMPS
		cling_side = 0
		cling_t = 0.0
		wall_grace = 0.0
		jump_buffer = 0.0
		dash_timer = 0.0
		facing = -side
		_sfx("walljump")
		board.land_dust(Vector2(position.x + side * SIZE / 2.0, position.y), 0.35)
		return
	if air_jumps_left <= 0 or _near_ground():
		return
	air_jumps_left -= 1
	velocity.y = JUMP_VEL * stat_jump * DOUBLE_JUMP_FACTOR
	knockback_timer = 0.0
	jump_buffer = 0.0
	dj_ring = DJ_RING_TIME
	dj_ring_pos = Vector2(position.x, rect().end.y)
	_sfx("jump", 1.25)
	board.land_dust(dj_ring_pos, 0.3)


## 떨어지는 중인데 발밑 DJ_GROUND_SKIP 안에 디딜 곳이 있다.
func _near_ground() -> bool:
	if velocity.y <= 0.0:
		return false
	var probe := Rect2(position.x - SIZE / 2.0 + 2.0, position.y + SIZE / 2.0, SIZE - 4.0, DJ_GROUND_SKIP)
	return board.rect_blocked_for_player(probe)


## 착지·되살아남: 공중 동작을 처음 상태로 (고리 연출은 제 시간대로 사라지게 둔다).
func _reset_air_moves() -> void:
	air_jumps_left = AIR_JUMPS
	last_wall_side = 0
	cling_side = 0
	cling_t = 0.0
	wall_grace = 0.0
	wall_grace_side = 0


## 풍선 점프 한 번: 처음이면 부풀고, 이미 부풀어 있으면 한 번 더 떠오른다.
## 부풀기 시작하는 건 게이지가 가득 찼을 때만 된다 — 일단 뜨면 남은 게이지만큼
## 더 누를 수 있다. 안 될 때는 아무 일도 없고 머리 위 막대만 번쩍인다.
func _flap() -> void:
	var need := float_gauge_flap_cost if floating else 1.0
	if float_gauge < need:
		gauge_flash = GAUGE_FLASH
		return
	float_gauge -= float_gauge_flap_cost
	floating = true
	velocity.y = float_flap_velocity * stat_jump
	flap_timer = FLAP_TIME
	dash_timer = 0.0
	_sfx("puff")
	board.land_dust(Vector2(position.x, rect().end.y), 0.2)


func _apply_motion(delta: float) -> void:
	var hit_h := _move_axis(Vector2(velocity.x * delta, 0.0))
	if hit_h and dash_timer > 0.0 and velocity.x != 0.0:
		# Dash impact shoves the falling piece sideways (push stat = cells),
		# or smashes one locked block — either way the player bounces off.
		var dirx := signf(velocity.x)
		var side := rect()
		side.position.x += dirx * BREAK_PROBE
		var probe := side.grow_individual(0.0, -6.0, 0.0, -6.0)
		if board.piece_hits_rect(probe):
			board.shove_piece(int(dirx), stat_push)
			dash_timer = 0.0
			knockback_timer = KNOCKBACK_TIME
			knockback_vx = -dirx * KNOCKBACK_SPEED / stat_weight
		elif board.break_cell_in_rect(probe):
			dash_timer = 0.0
			knockback_timer = KNOCKBACK_TIME
			knockback_vx = -dirx * KNOCKBACK_SPEED / stat_weight
	var hit_v := _move_axis(Vector2(0.0, velocity.y * delta))
	if hit_v:
		if velocity.y > 0.0:
			if not on_floor and velocity.y > 300.0:
				squash_timer = SQUASH_TIME
				_sfx("land")
				# 내려앉은 발밑에서 먼지가 인다 — 세기는 떨어진 속도를 따른다.
				board.land_dust(Vector2(position.x, rect().end.y),
						clampf(velocity.y / 1400.0, 0.2, 1.0))
			on_floor = true
		elif velocity.y < 0.0 and not floating:
			# Head-bump smashes the single block above (부푼 몸으로는 못 부순다).
			var head := rect()
			head.position.y -= BREAK_PROBE
			if not board.simple:
				board.break_cell_in_rect(head.grow_individual(-6.0, 0.0, -6.0, 0.0))
			elif head_cd <= 0.0:
				# 간편 규칙: 머리로 받으면 한 번에 깨진다 (쿨다운 사이엔 그냥 막힌다).
				if board.break_cell_in_rect(head.grow_individual(-6.0, 0.0, -6.0, 0.0), true):
					head_cd = board.HEAD_BREAK_COOLDOWN
		velocity.y = 0.0
	else:
		var feet := Rect2(position.x - SIZE / 2.0, position.y + SIZE / 2.0, SIZE, 2.0)
		on_floor = velocity.y >= 0.0 and board.rect_blocked_for_player(feet)
	if on_floor:
		wall_jumps_left = 1
		_reset_air_moves()
		floating = false
		float_base_y = position.y


## Returns which side has a wall/block flush against the player.
func _wall_contact() -> int:
	var half := SIZE / 2.0
	var left := Rect2(position.x - half - 2.0, position.y - half + 6.0, 2.0, SIZE - 12.0)
	var right := Rect2(position.x + half, position.y - half + 6.0, 2.0, SIZE - 12.0)
	if board.rect_blocked_for_player(left):
		return -1
	if board.rect_blocked_for_player(right):
		return 1
	return 0


## 벽 붙기는 블록 옆면에만 (2026-12-13 원더): 몸 가운데 높이가 옆면에 닿아 있어야 하고(모서리만 걸치면 안 됨),
## 머리가 블록 아랫면에 닿아 있으면 붙지 않고 떨어진다.
func _can_cling(side: int) -> bool:
	var half := SIZE / 2.0
	var x := position.x - half - 2.0 if side < 0 else position.x + half
	if not board.rect_blocked_for_player(Rect2(x, position.y - 1.0, 2.0, 2.0)):
		return false
	var head := Rect2(position.x - half + 2.0, position.y - half - CLING_HEAD_GAP, SIZE - 4.0, CLING_HEAD_GAP)
	return not board.rect_blocked_for_player(head)


## Moves along one axis in small steps; returns true if blocked.
func _move_axis(motion: Vector2) -> bool:
	var remaining := motion.length()
	if remaining <= 0.0:
		return false
	var dir := motion.normalized()
	while remaining > 0.0:
		var step := minf(remaining, STEP)
		var next := position + dir * step
		if board.rect_blocked_for_player(Rect2(next - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE)):
			# Creep up to the surface pixel by pixel.
			while not board.rect_blocked_for_player(
					Rect2(position + dir - Vector2.ONE * SIZE / 2.0, Vector2.ONE * SIZE)):
				position += dir
			return true
		position = next
		remaining -= step
	return false


# Optional presentation width; SIZE remains the physics size.
var visual_width := 0.0
const SqueezeMotion := preload("res://core/scripts/cat_squeeze.gd")
var _squeeze: SqueezeMotion
var _gear_drop := 0.0

# Portrait contact B. World units, relative to a 64-unit tile. The colored
# surface starts about four units below its collision edge.
const CONTACT_INSET := 4.0
static var _paw_shadow: GradientTexture2D


static func _contact_texture() -> GradientTexture2D:
	if _paw_shadow == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.78), Color(1,1,1,0)])
		_paw_shadow = GradientTexture2D.new()
		_paw_shadow.width = 64
		_paw_shadow.height = 24
		_paw_shadow.gradient = gradient
		_paw_shadow.fill = GradientTexture2D.FILL_RADIAL
		_paw_shadow.fill_from = Vector2(0.5, 0.5)
		_paw_shadow.fill_to = Vector2(1.0, 0.5)
	return _paw_shadow


func _draw_contact(half: float, sky_pose: bool) -> float:
	if visual_width <= 0.0 or not alive or cling_side != 0 or floating or puff > 0.0 or board.fever_on():
		return 0.0
	var feet_y := position.y + half
	var gap := snappedf(feet_y, EscapeBoard.CELL) - feet_y
	# Only project onto a nearby support. Never move the collider or snap in air.
	if not on_floor and (gap < 0.0 or gap >= 20.0):
		return 0.0
	if on_floor and absf(gap) > 2.0:
		gap = 0.0
	var fade := 1.0 - smoothstep(0.0, 20.0, gap)
	var landing := clampf(squash_timer / SQUASH_TIME, 0.0, 1.0)
	var stride := sin(_m_hop) * clampf(absf(velocity.x) / RUN_SPEED, 0.0, 1.0)
	if sky_pose:
		stride = -sin(_sky.step) * absf(_sky.lean)
	for side in [-1.0, 1.0]:
		var x := float(side) * visual_width * 0.35
		var probe := position + Vector2(x, half + gap + 1.0)
		if probe.x < 0.0 or probe.x >= board.COLS * board.CELL:
			continue
		if not board.rect_blocked_for_player(Rect2(probe, Vector2.ONE)):
			continue
		var lift := maxf(0.0, -float(side) * stride)
		var opacity := fade * (0.32 + 0.14 * landing) * (1.0 - 0.85 * lift)
		var center := Vector2(x, half + gap + CONTACT_INSET + 1.0)
		draw_texture_rect(_contact_texture(), Rect2(center - Vector2(14, 3), Vector2(28, 6)), false, Color(0.067, 0.031, 0.192, opacity))
	return CONTACT_INSET + gap if on_floor else 0.0

func play_appearance() -> Dictionary:
	return GameState.cat_skin(skin_override if skin_override != "" else GameState.selected_cat)


func _draw() -> void:
	if not alive and board._portrait():
		return  # 쓰러진 몸은 숨고 유령(death_ghost.gd)만 보인다
	var half := SIZE / 2.0
	var body := Rect2(-Vector2.ONE * half, Vector2.ONE * SIZE)
	var look := signf(velocity.x) * 4.0
	if cling_side != 0:
		look = -cling_side * 4.0  # 붙어 있을 땐 차고 나갈 쪽을 본다
	if dj_ring > 0.0:
		_draw_dj_ring()
	var skin := play_appearance()
	var sprite_id := str(skin.get("sprite", "")).trim_prefix("char").to_int()
	var sky_pose: bool = alive and sprite_id >= 1 and sprite_id <= 6 and not board.puppet and not board.fever_on() and cling_side == 0 and puff <= 0 and not skin.get("gray", false)
	var contact := _draw_contact(half, sky_pose and (_squeeze == null or _squeeze.weight == 0))
	var trail: Color = skin.get("body", BODY_COLOR)
	# 피버 상승 잔상: 지나온 자리에 몸이 길게 늘어져 남는다 — 속도를 몸으로 말한다.
	if board.fever_on():
		var speed := board.fever_rise()
		var stretch := clampf(speed / board.FEVER_RISE, 0.0, 1.0)
		for i in range(1, 6):
			var ghost := body
			ghost.position.y += float(i) * SIZE * 0.42 * stretch
			draw_rect(ghost, Color(trail, (0.30 - float(i) * 0.05) * stretch))
	if dash_timer > 0.0:
		draw_rect(body.grow(5.0), Color(trail, 0.22))
		for i in range(1, 4):
			var ghost := body
			ghost.position.x -= dash_dir * i * 16.0
			draw_rect(ghost, Color(trail, 0.2 - i * 0.05))
	if _rim_picture != null and _rim_picture.visible:
		_rim_pose = _paint_actor.bind(_rim_art, half, look, skin, sprite_id, sky_pose, contact)
		_rim_art.queue_redraw()
		_rim_front.queue_redraw()
	else:
		_paint_actor(self, half, look, skin, sprite_id, sky_pose, contact)
		_paint_alerts(self, half)


# Compose just the local cat, outfit and weapon before drawing the outside edge.
# The contact shadow stays on this node. Alerts stay in front of the sprite.
var _rim_picture: Sprite2D
var _rim_art: Node2D
var _rim_front: Node2D
var _rim_pose: Callable


func _set_local_rim(enabled: bool) -> void:
	if _rim_picture != null:
		_rim_picture.visible = enabled
		_rim_front.visible = enabled
		return
	if not enabled:
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(480, 384)
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	_rim_art = Node2D.new()
	_rim_art.position = Vector2(240, 224)
	_rim_art.scale = Vector2.ONE * 2.0
	vp.add_child(_rim_art)
	_rim_art.draw.connect(_draw_rim_art)
	_rim_picture = Sprite2D.new()
	_rim_picture.texture = vp.get_texture()
	_rim_picture.position.y = -16
	_rim_picture.scale = Vector2.ONE * 0.5
	_rim_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://core/scripts/play_rim.gdshader")
	# Title ratio 1.7 / 60 at twice the board resolution.
	mat.set_shader_parameter("radius", 2.0 * EscapeBoard.CELL * SqueezeMotion.WIDTH_CELLS * 1.7 / 60.0)
	_rim_picture.material = mat
	add_child(_rim_picture)
	_rim_front = Node2D.new()
	add_child(_rim_front)
	_rim_front.draw.connect(_paint_alerts.bind(_rim_front, SIZE / 2.0))
	queue_redraw()


func _draw_rim_art() -> void:
	if _rim_pose.is_valid() and alive:
		_rim_pose.call()


func _paint_alerts(ci: CanvasItem, half: float) -> void:
	if alive and gauge_show > 0.0 and not board.fever_on():
		_draw_float_gauge(ci, half)
	if alive and scare > 0.2:
		_draw_scare(ci, half)


func _paint_actor(ci: CanvasItem, half: float, look: float, skin: Dictionary, sprite_id: int, sky_pose: bool, contact: float) -> void:
	# 몸짓 (용수철 눌림·늘어남, 달리기 통통·기울기, 숨쉬기) — _motion_step() 이 몬다.
	var pose := _motion_pose()
	var scale_xy: Vector2 = pose[0]
	var lean: float = pose[1]
	var lift: float = pose[2]
	# 풍선 점프: 빵 하고 부풀었다(살짝 넘쳤다 돌아온다) 날갯짓마다 위로 출렁인다.
	# 벽 붙기: 벽 쪽으로 납작 달라붙는다.
	var cling_shift := 0.0
	if cling_side != 0 and alive:
		scale_xy = Vector2(0.86, 1.08)
		cling_shift = cling_side * half * 0.14
		if board.slide_style > 0 and cling_t > 0 and not on_floor and puff <= 0 and not board.fever_on():
			var press := sin(PI * minf(1.0, cling_t / 0.17))
			var release := sin(PI * clampf((cling_t - 0.17) / 0.20, 0, 1))
			var slide := maxf(0.0, cling_t - CLING_HOLD)
			var weight := smoothstep(0, 0.12, slide)
			var beat := sin(TAU * slide / 0.46)
			var power := [0.0,0.4,1.0,1.55][board.slide_style] as float
			var stretch := 0.09 * press - 0.035 * release + weight * power * (0.025 + 0.045 * beat)
			scale_xy += Vector2(-stretch, stretch * 0.7)
			cling_shift = cling_side * half * (1.0 - scale_xy.x)
	var inflate := _puff_ease(puff)
	if puff > 0.0:
		var pulse := flap_timer / FLAP_TIME
		var breathe := sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.03
		var full := Vector2(float_puff_scale + 0.06, float_puff_scale) \
				+ Vector2(-0.1, 0.12) * pulse + Vector2(breathe, -breathe)
		scale_xy = scale_xy.lerp(full, inflate)
	# 머리 위에서 블록이 내려오면 납작하게 움츠린다 — 놀랄수록 더 눌린다.
	if alive and scare > 0.0:
		scale_xy *= Vector2(1.0 + 0.14 * scare, 1.0 - 0.16 * scare)
	# 옆에서 블록이 박힌 충격은 짧게 떨리는 흔들림으로 나온다.
	var jitter := Vector2.ZERO
	if jolt > 0.0:
		jitter = Vector2(sin(jolt * 47.0), cos(jolt * 61.0)) * 3.5 * jolt
	# 발밑 가운데를 축으로 눌리고 기운다 — 발은 바닥에 붙은 채 몸만 출렁인다.
	var pivot := Vector2(0.0, half)
	var xf := Transform2D(lean, scale_xy, 0.0, Vector2.ZERO)
	xf.origin = pivot - xf.basis_xform(pivot) + jitter + Vector2(cling_shift, -lift)
	ci.draw_set_transform_matrix(xf)
	var mouth_open := (not on_floor and not floating and velocity.y < -100.0) or scare > 0.45
	if puff > 0.0:
		_draw_balloon_back(ci, half, inflate, skin)
	_gear_drop = 0.0
	var fitted := false
	var sky_parts: Array = []
	if sky_pose and _squeeze != null and _squeeze.weight == 0 and _squeeze.rebound == 0 and _squeeze.reviewed_skin(skin):
		sky_parts = _squeeze.sky_layers(skin.sprite, int(skin.get("tier",0)))
	var normal_pose: bool = not board.fever_on() and puff <= 0 and cling_side == 0
	if sky_parts.is_empty() and _squeeze != null and visual_width > 0 and alive and not skin.get("gray", false) and (normal_pose or _squeeze.reviewed_skin(skin)):
		# Keep the same reviewed art during wall, balloon and fever transforms.
		if not normal_pose:
			_squeeze.reset()
		var stride := sin(_m_hop) * clampf(absf(velocity.x) / RUN_SPEED, 0, 1)
		if cling_side != 0 and board.slide_style >= 2:
			stride = _wall_step
		fitted = _squeeze.paint(ci, skin, visual_width, pivot + Vector2(0, contact), xf, stride, facing)
		if fitted:
			_gear_drop = _squeeze.compression()
	# SkyCat and CatSprite use y=280, while the compressed pose uses y=285.
	if not fitted and sky_parts.is_empty() and contact > 0.0:
		contact -= 5.0 * visual_width / 194.0
		xf.origin.y += contact
		ci.draw_set_transform_matrix(xf)
	if not fitted and sky_pose:
		var stress := Vector2(1.0 + 0.14 * scare, 1.0 - 0.16 * scare)
		var anchor := Transform2D(0, stress, 0, pivot + jitter + Vector2(0, contact))
		_sky.paint(ci, anchor, visual_width if visual_width > 0.0 else SIZE, sprite_id, int(skin.get("tier", 0)), skin.get("tints", {}), sky_parts)
		ci.draw_set_transform_matrix(xf)
	elif not fitted:
		var width := visual_width if visual_width > 0.0 else SIZE
		paint_cat(ci, Vector2(0.0, (SIZE - width) * 0.5), width, look, alive, mouth_open, skin)
	if puff > 0.0:
		_draw_balloon_shine(ci, half, inflate)
	if alive:
		_draw_held_weapon(half + contact, ci)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 이단 점프 발밑 고리: 차고 오른 자리에 납작한 고리가 퍼지며 사라진다 (크림 + 잉크 테).
func _draw_dj_ring() -> void:
	var t := 1.0 - dj_ring / DJ_RING_TIME
	var a := 1.0 - t
	var at := dj_ring_pos - position
	var r := SIZE * (0.35 + 0.45 * t)
	draw_set_transform(at, 0.0, Vector2(1.0, 0.32))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(INK_COLOR, 0.8 * a), 9.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(1.0, 0.97, 0.88, a), 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 부푸는 곡선: 끝에서 살짝 넘쳤다 돌아온다 (back-out).
func _puff_ease(t: float) -> float:
	var u := t - 1.0
	return 1.0 + 2.7 * u * u * u + 1.7 * u * u


## 풍선 몸: 네모난 몸 뒤로 둥근 배가 사방으로 불룩 나온다 (몸 색 + 잉크 외곽선).
func _draw_balloon_back(ci: CanvasItem, half: float, inflate: float, skin: Dictionary) -> void:
	var a := clampf(inflate, 0.0, 1.0)
	var r := half * (0.8 + 0.46 * a)
	ci.draw_circle(Vector2.ZERO, r + 3.0, Color(skin.get("ink", INK_COLOR), a))
	ci.draw_circle(Vector2.ZERO, r, Color(skin.get("body", BODY_COLOR), a))


## 풍선 광택: 빛은 늘 위에서 — 왼쪽 위에 흰 호 하나와 점 하나.
func _draw_balloon_shine(ci: CanvasItem, half: float, inflate: float) -> void:
	var a := clampf(inflate, 0.0, 1.0) * 0.8
	ci.draw_arc(Vector2.ZERO, half * 1.1, PI * 1.12, PI * 1.36, 10, Color(1, 1, 1, a), 4.0)
	ci.draw_circle(Vector2.from_angle(PI * 1.44) * half * 1.1, 2.6, Color(1, 1, 1, a))


## 풍선 게이지: 머리 위 작은 막대. 다 차 있으면 숨고, 쓰기 시작하면 뜬다.
## 떠 있는 동안은 하늘색(날갯짓 두 번이 안 남으면 빨강), 충전 중에는 회색,
## 못 쓰는데 눌러서 거절당하면 번쩍인다.
func _draw_float_gauge(ci: CanvasItem, half: float) -> void:
	var a := clampf(gauge_show / 0.3, 0.0, 1.0)
	var head_y := half - SIZE * lerpf(1.0, float_puff_scale, clampf(puff, 0.0, 1.0))
	var bar := Rect2(Vector2(-GAUGE_SIZE.x / 2.0, head_y - 24.0 - GAUGE_SIZE.y), GAUGE_SIZE)
	ci.draw_rect(bar.grow(3.0), Color(0.17, 0.11, 0.09, a))
	ci.draw_rect(bar, Color(1.0, 1.0, 1.0, 0.92 * a))
	var col := Color("3ec1f3")
	if not floating:
		col = Color("a9b4c2")  # 충전 중 — 가득 찰 때까지는 못 쓴다
	elif float_gauge < float_gauge_flap_cost * 2.0:
		col = Color("ff5a4d")
	if gauge_flash > 0.0:
		col = col.lerp(Color.WHITE, gauge_flash / GAUGE_FLASH)
		ci.draw_rect(bar.grow(3.0), Color(1.0, 0.35, 0.3, a * gauge_flash / GAUGE_FLASH), false, 3.0)
	var fill := bar
	fill.size.x = bar.size.x * clampf(float_gauge, 0.0, 1.0)
	ci.draw_rect(fill, Color(col, a))


# One cached vector droplet shared by the portrait actors.
func _draw_bead(ci: CanvasItem, drop: Vector2, size: Vector2, opacity: float) -> void:
	ci.draw_texture_rect(_sweat_art(),Rect2(drop-size*0.5,size),false,Color(1,1,1,opacity))


static var _sweat_texture: ImageTexture

static func _sweat_art() -> Texture2D:
	if _sweat_texture == null:
		var image := Image.new()
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="80" height="100" viewBox="0 0 80 100">
<path d="M40 10 C35 10 11 45 11 60 C11 100 69 100 69 60 C69 45 45 10 40 10Z" fill="#75e2ff" stroke="white" stroke-width="17"/>
<path d="M13 56 Q40 88 67 50 C80 100 7 102 13 56Z" fill="#389cf4"/>
<path d="M40 10 C35 10 11 45 11 60 C11 100 69 100 69 60 C69 45 45 10 40 10Z" fill="none" stroke="#161932" stroke-width="8"/>
<path d="M26 56 Q27 49 34 40" fill="none" stroke="white" stroke-width="9" stroke-linecap="round"/>
</svg>"""
		image.load_svg_from_string(svg)
		_sweat_texture = ImageTexture.create_from_image(image)
	return _sweat_texture


## 머리 위 블록이 코앞이라는 신호: 볼 옆 땀방울과, 가까우면 머리 위 느낌표.
## 냥이 그림 위에 코드로 얹는다 — 스프라이트든 코드 렌더든 똑같이 붙고, 어두운
## 우물에서도 읽히도록 크림색 + 잉크 외곽선으로 그린다.
func _draw_alert(ci: CanvasItem, at: Vector2, a: float, unit: float) -> void:
	var t := clampf(_alert_age / 0.26, 0.0, 1.0)
	var pop := sin(PI * minf(t * 1.8, 1.0))
	var kick := sin(TAU * t) * (1.0 - t)
	var size := unit * (1.0 + (0.12 * pop if board.alert_style == 1 else 0.32 * kick))
	if board.alert_style >= 2:
		at.y -= 7.0 * pop * unit
	var lower := at + Vector2.UP * 13.0 * size
	var upper := at + Vector2.UP * 23.0 * size
	var ink := Color(0.08, 0.09, 0.21, a)
	var gold := Color(1.0, 0.84, 0.23, a)
	for outer in [true, false]:
		var radius := (6.6 if outer else 4.2) * size
		var color := ink if outer else gold
		ci.draw_line(lower, upper, color, radius * 2.0, true)
		for point: Vector2 in [at, lower, upper]:
			ci.draw_circle(point, radius, color, true, -1.0, true)
	ci.draw_circle(upper - Vector2.ONE * size, 1.6 * size, Color(1, 1, 1, a), true, -1.0, true)
	if board.alert_style == 3 and pop > 0.01:
		for side in [-1.0, 1.0]:
			for slope in [-0.55, 0.25]:
				var ray := Vector2(side, slope) * size
				var start := lower + Vector2.UP * 4.0 * size + ray * 10.0
				ci.draw_line(start, start + ray * 8.0 * pop, gold, 3.0 * size, true)


func _draw_scare(ci: CanvasItem, half: float) -> void:
	var t := clampf((scare - 0.2) / 0.8, 0.0, 1.0)
	# 땀방울 — 놀란 쪽(바라보는 반대편) 볼 옆에서 흘러내린다.
	var sx := -float(facing)
	if board.sweat_preview:
		var press := _squeeze._pressure if _squeeze != null else 0.0
		var amount := smoothstep(0.0,1.0,t)
		var drop := Vector2(sx*(half*1.43+press*2.5),half*(-0.96+0.61*amount)+press*6.0)
		if board.sweat_fit:
			# Mirror the horizontal adjustment with the face. Keep the upper
			# cheek clear as the head settles, including during a side escape.
			drop = Vector2(sx*(half*1.16 + press*2.0 - board.sweat_adjust.x),
					half*(-1.02 + 0.46*amount) + press*7.5 + board.sweat_adjust.y)
		var size := Vector2(16,20) * (0.78+0.22*amount)
		_draw_bead(ci,drop,size,smoothstep(0,0.6,t))
	else:
		var rr := half * 0.24
		var drop := Vector2(sx * half * 0.95, -half * 0.45 + half * 0.6 * t)
		var tear := PackedVector2Array([
			drop + Vector2(0.0, -rr * 1.9), drop + Vector2(rr, rr * 0.45),
			drop + Vector2(0.0, rr * 1.2), drop + Vector2(-rr, rr * 0.45),
		])
		ci.draw_polyline(tear + PackedVector2Array([tear[0]]),
				Color(0.17, 0.16, 0.20, 0.9 * t), rr * 0.5)
		ci.draw_colored_polygon(tear, Color(0.62, 0.87, 1.0, 0.95 * t))
		ci.draw_circle(drop + Vector2(-rr * 0.32, -rr * 0.25), rr * 0.33,
				Color(1.0, 1.0, 1.0, 0.9 * t))
	if scare < 0.35:
		return
	# 더 가까워지면 머리 위에 느낌표가 튀어 오른다. 어두운 우물에서 묻히지 않게
	# 뜨자마자 제 색을 내고(짧은 페이드인), 가까울수록 더 높이 뛴다.
	var a := clampf((scare - 0.35) / 0.12, 0.0, 1.0)
	var e := clampf((scare - 0.35) / 0.5, 0.0, 1.0)
	var w := half * 0.3
	var bx := half * 0.55 * float(facing) - w / 2.0
	var by := -half * (1.55 + 0.25 * e)
	if visual_width > 0.0:
		# Keep the existing warning above the 120% silhouette.
		by -= visual_width * 247.0 / 194.0 - half * 1.3
	if board.alert_style > 0:
		_draw_alert(ci, Vector2(bx + w * 0.5, by + half * 0.8 + w * 0.5), a, half / 32.0)
		return
	var bar := Rect2(bx, by, w, half * 0.66)
	var dot := Rect2(bx, by + half * 0.8, w, w)
	for r: Rect2 in [bar, dot]:
		ci.draw_rect(r.grow(w * 0.4), Color(0.17, 0.16, 0.20, a))
		ci.draw_rect(r, Color(1.0, 0.86, 0.32, a))


## 큐브 고양이 렌더는 파츠 레이어 방식으로 cat_art.gd가 담당한다.
## (아래는 다른 스크립트가 쓰는 얇은 위임 래퍼 — 호출부는 그대로 Player.* 사용)


## Small heart glyph (forehead marks, UI 장식).
static func paint_heart(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	CatArt.heart(ci, at, r, col)


## Four-point twinkle star (UI 반짝임).
static func paint_sparkle(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	CatArt.sparkle(ci, at, r, col)


## Draws the cube cat onto any canvas item (player, title screen, ...).
## skin carries the part set: {"body", "ear", "ink", "parts"}.
static func paint_cat(ci: CanvasItem, center: Vector2, s: float, look := 0.0,
		cat_alive := true, mouth_open := false, skin: Dictionary = {}) -> void:
	CatArt.paint(ci, center, s, look, cat_alive, mouth_open, skin)


## 냥이 무기 (2026-12-09 원더 "무기는 캐릭터 위에 겹쳐서 파지해도 좋아"): 바라보는 쪽 앞발 자리에
## 무기 그림을 겹쳐 든다. 스킬을 쓴 직후 잠깐 위로 치켜든다(근접은 앞으로 휘두른다).
const HELD_SIZE := 1.5  # 몸 크기 대비 — 2026-12-10 원더 "장착했을 때 조금 더 크게, 약간 과장돼도 좋아" (예전 0.82)
const HELD_KICK := 0.28  # 쏜 뒤 치켜드는 시간 (초)
func _draw_held_weapon(half: float, ci: CanvasItem = self) -> void:
	var id := _held_id()
	if id == "":
		return
	var direction := float(facing) if facing != 0 else 1.0
	if visual_width > 0.0:
		var height := visual_width * 247.0 / 194.0
		gear_pose.paint(ci, id, _held_lv(), direction, height, half, _gear_drop, _held_kick())
	else:
		paint_held(ci, Vector2.ZERO, half, id, _held_lv(), direction, _held_kick())
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 든 무기 그림 · 단계 · 쏜 뒤 치켜드는 정도 — 내 냥이는 판의 무기. 다른 유저 냥이는 coop_cat.gd 가 바꾼다
## (2026-12-14 원더 "다른 유저의 장비 아이템도 모습에 보이도록").
func _held_id() -> String:
	return "" if board == null else board.held_weapon


func _held_lv() -> int:
	return 0 if board == null else board.weapon_lv


func _held_kick() -> float:
	var kick := 0.0
	if board == null:
		return kick
	for e: Array in board.wfx:
		var age := float(e[3])
		if age >= 0.0 and age < HELD_KICK:
			kick = maxf(kick, 1.0 - age / HELD_KICK)
	return kick


## 냥이(가운데 center, 몸 반 폭 half)가 무기를 든 모습 — 판 위 냥이와 대기룸·결과창 얼굴이 같은 자세로 든다.
## lv = 장비 단계(1~4, 단계마다 그림이 다르다), f = 바라보는 쪽(±1), kick = 쏜 뒤 치켜들기(0~1).
## base = 부른 쪽이 걸어 둔 변환(카드 배율 등), k = 몸 크기 대비 무기 크기(작은 UI 는 줄여 쓴다).
## 그린 뒤 변환을 되돌리지 않는다 — 부른 쪽이 draw_set_transform(_matrix) 로 돌려놓는다.
static func paint_held(ci: CanvasItem, center: Vector2, half: float, id: String, lv: int, f := 1.0,
		kick := 0.0, base := Transform2D.IDENTITY, k := HELD_SIZE) -> void:
	var tex: Texture2D = Weapons.icon_tex(id, lv)  # 단계마다 모습이 다르다 (2026-12-10)
	if tex == null:
		return
	var sz := half * 2.0 * k * (1.0 + 0.18 * kick)  # 쏠 때 한 번 더 부푼다
	var at := Vector2(f * half * 1.05, half * 0.02)  # 커진 만큼 몸 앞으로 내밀어 얼굴을 덜 가린다
	var rot := -0.35 * f
	if id in ["paw", "nade"]:
		rot += 0.9 * f * kick  # 휘두르기·던지기
		at.x += f * half * 0.25 * kick
	elif id == "spring":
		rot = -0.12 * f  # 발판은 세워 든다 — 쓰면 아래로 눌린다
		at.y += half * 0.3 * kick
	elif id == "drill":
		at.x += f * half * 0.2 * kick + sin(kick * 60.0) * 2.0 * kick  # 앞으로 밀며 떤다
	else:
		rot -= 0.9 * f * kick  # 총기: 총구를 위로
		at.y -= half * 0.35 * kick
	ci.draw_set_transform_matrix(base * Transform2D(rot, Vector2(-1.0 if f < 0.0 else 1.0, 1.0), 0.0, center + at))
	ci.draw_texture_rect(tex, Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)

