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
var _jump_seq := 0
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
	gear_pose.gameplay_pose = true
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


var _waiting_for_start := false

func respawn(pos: Vector2) -> void:
	_waiting_for_start = true
	_m_scale = Vector2.ONE
	_m_vel = Vector2.ZERO
	_m_lean = 0.0
	_m_hop = 0.0
	_m_floor = true
	_m_vy = 0.0
	_m_vx = 0.0
	squash_timer = 0.0
	if _pivot_applied and _rim_art != null:
		_rim_art.transform = _pivot_base
		_pivot_applied = false
	_remote_pose = Transform2D.IDENTITY
	_jump_seq = 0
	_net_has = false
	_kick_age = 1.0
	dj_ring = 0.0
	cling_t = 0.0
	_tool_clearance = 0.0
	_landing_age = 1.0
	_jump_age = 1.0
	_ground_sample = false
	_run_age = 1.0
	_run_dir = 0.0
	_pivot_age = 1.0
	_brake_age = 1.0
	_launch_age = 1.0
	_launch_rest = 0.0
	_ledge_age = 1.0
	_gaze = 0.0
	_bonk_age = 1.0
	_apex_armed = false
	_apex_peak = 0.0
	_bump_age = 1.0
	_approach = 0.0
	_last_stride = 0.0
	_run_x = position.x
	super(pos)
	if _squeeze == null:
		_squeeze = SqueezeMotion.new()
	_squeeze.reset()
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
	var check_cap: bool = mine and board.treats!=null and board.treats.cap.x>=0 and alive and board.playing and not board.is_paused and not board.fever_on() and not hook_on
	var foot := position.y+SIZE*0.5
	if not check_cap or board.treats.cap_press<=0:
		super(delta)
	if check_cap and alive and board.playing:
		board.treats.cap_move(board,self,foot,delta)
	_jump_now = false  # 막 누름은 한 프레임만
	_blink()


func _blink() -> void:
	if invuln > 0.0:
		modulate.a = 0.45 + 0.55 * absf(sin(invuln * 14.0))
	elif modulate.a < 1.0:
		modulate.a = 1.0


# Local player accents. Keep the mark on the surface when the player moves.
const LandingArt := preload("res://mobile/coop/play_art.gd")
var _landing_age := 1.0
var _recontact := 0
var _landing_at := Vector2.ZERO
var _landing_power := 0.0
var _landing_style := 0

var _ground_sample := false
var _ground_at := Vector2.ZERO
var _jump_at := Vector2.ZERO
var _jump_age := 1.0
var _jump_style := 0
var _vault_dir := 0.0

func _track_jump(delta: float) -> void:
	if not mine or not alive or LandingArt.jump_mode == 0:
		_ground_sample = false
		_jump_age = 1.0
		return
	if board.is_paused:
		return
	_jump_age += delta
	if on_floor:
		_ground_at = position + Vector2.DOWN * SIZE * 0.5
		_jump_age = 1.0
	elif _ground_sample and velocity.y < -300.0 and not floating:
		_vault_dir = _run_dir if _landing_age >= 0.32 and velocity.x*_run_dir > 40 else 0.0
		_chain_start = _sky.elastic_height
		_chain_active = board.chain_style if _landing_age < 0.32 else 0
		_jump_at = _ground_at
		_jump_style = LandingArt.jump_mode
		_jump_age = 0.0
	_ground_sample = on_floor


# Same soft white as landing. A low puff, paired lift, or trailing wisps.
const CLOUD_INK := Color("f3fcff")
const LIFT_PROFILES := [
	Vector4(0.20, 0.095, 0.25, 0.07),
	Vector4(0.26, 0.126, 0.13, 0.32),
	Vector4(0.28, 0.115, 0.24, 0.48)
]

func _draw_jump() -> void:
	if _jump_style == 0 or _jump_style != LandingArt.jump_mode:
		return
	var profile: Vector4 = LIFT_PROFILES[_jump_style - 1]
	var t := _jump_age / profile.x
	if t >= 1.0:
		return
	var e := t * (2.0 - t)
	var u := float(EscapeBoard.CELL)
	var at := _jump_at - position
	var white := CLOUD_INK
	white.a = 0.95 * (1.0 - t * t)
	var r := u * profile.y * (0.65 + 0.35 * sin(PI * minf(t * 2.0, 0.5))) * (1.0 - t * t)
	for side: int in [-1, 1]:
		var x := side * (0.20 + e * profile.z)
		var y := -0.065 - e * profile.w
		for j: int in [-1, 0, 1]:
			var offset := Vector2(side * j * (1.0 + e * 0.4), -0.52 if j == 0 else 0.0)
			var center := at + Vector2(x, y) * u + offset * profile.y * u
			draw_circle(center, r * (1.1 if j == 0 else 0.77), white, true, -1, true)
		if _jump_style == 3:
			for j in 2:
				var tail := Vector2(side * (0.19 + e * (0.14 - j * 0.1)), -0.04 - e * (0.24 - j * 0.17))
				draw_circle(at + tail * u, r * (0.68 - j * 0.23), white, true, -1, true)


# Local comparison. Use actual travel so holding into a wall cannot emit steps.
var _run_x := 0.0
var _run_dir := 0.0
var _run_at := Vector2.ZERO
var _run_side := 0.0
var _run_age := 1.0
var _run_style := 0
var _pivot_age := 1.0
var _pivot_dir := 0.0
var _last_stride := 0.0
var _stride_gap := 1.0
var _pivot_base := Transform2D.IDENTITY
var _pivot_applied := false


func _track_pivot(dx: float, delta: float) -> void:
	if board.is_paused:
		return
	_pivot_age += delta
	_stride_gap += delta
	if not board.pivot_style or not mine or not alive or not on_floor or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_pivot_age = 1.0
		_last_stride = 0.0
		return
	if absf(velocity.x) < 40.0 or dx*velocity.x <= 0.0 or absf(dx) > EscapeBoard.CELL*0.6:
		return
	var dir := signf(dx)
	if dir*_last_stride < 0.0 and _stride_gap < 0.12 and _landing_age > 0.18:
		_pivot_age = 0.0
		_pivot_dir = dir
	_last_stride = dir
	_stride_gap = 0.0


func _pose_pivot() -> void:
	if _rim_art == null or _pivot_age >= 0.21 or board.pivot_style < 2 or absf(velocity.x) < 40:
		return
	var f := _pivot_age/0.21
	var kick := sin(TAU*f)*(1.0-f)
	var dip := sin(PI*minf(1.0,f*1.8))
	var feet := Vector2(0,SIZE*0.5+CONTACT_INSET)
	var pose := Transform2D(Vector2(1.0+0.045*dip,0),Vector2(_pivot_dir*0.17*kick,1.0-0.085*dip),Vector2.ZERO)
	pose.origin = feet-pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true


func _draw_pivot() -> void:
	var t := _pivot_age/0.17
	var ink := Color(CLOUD_INK,0.94*(1.0-t*t))
	var x := -_pivot_dir
	var at := Vector2(x*(28+16*t),SIZE*0.5-2)
	if board.pivot_style == 1:
		for j in 2:
			var a := at+Vector2(0,-14-j*6)
			draw_line(a,a+Vector2(x*(22-7*j)*(1-t),0),ink,3.5,true)
	elif board.pivot_style == 3:
		for j in 3:
			var a := at+Vector2(x*5,-17)
			var v := Vector2(x,-0.64).rotated(x*(j-1)*0.50)
			draw_line(a+v*6,a+v*(6+14*(1-t)),ink,4,true)


var _brake_age := 1.0
var _brake_dir := 0.0


func _track_brake(delta: float) -> void:
	if board.is_paused:
		return
	if not board.brake_style or not mine or not alive or not on_floor or absf(velocity.x) > 1.0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_brake_age = 1.0
		return
	if _run_dir != 0.0 and _landing_age >= 0.18:
		_brake_dir = _run_dir
		_brake_age = 0.0
	else:
		_brake_age += delta


func _pose_brake() -> void:
	if _rim_art == null or _brake_age >= 0.25 or _brake_age < 0.04 or board.brake_style == 0:
		return
	var t := (_brake_age-0.04)/0.21
	var dip := sin(PI*minf(t*1.65,1.0))
	var lean := 0.0
	if board.brake_style >= 2:
		lean = -_brake_dir * sin(TAU*t) * (1.0-t) * 0.19
	var feet := Vector2(0,SIZE*0.5+CONTACT_INSET)
	var pose := Transform2D(Vector2(1+0.04*dip,0),Vector2(lean,1-0.08*dip),Vector2.ZERO)
	pose.origin = feet-pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true


func _draw_brake() -> void:
	var t := (_brake_age-0.04)/0.16
	var ink := Color(CLOUD_INK,0.94*(1.0-t*t))
	for j in 2:
		var at := Vector2(_brake_dir*(28+15*t+j*7),SIZE*0.5-3-12*j*t)
		draw_circle(at,(6-j*2)*(1-t*t),ink,true,-1,true)


var _launch_age := 1.0
var _launch_rest := 0.0
var _launch_dir := 0.0


func _track_launch(dx: float, delta: float) -> void:
	if board.is_paused:
		return
	if not board.launch_style or not mine or not alive or not on_floor or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_launch_age = 1.0
		_launch_rest = 0.0
		return
	if absf(velocity.x) < 1.0:
		_launch_rest += delta
		_launch_age = 1.0
		return
	if dx * velocity.x <= 0 or absf(dx) >= EscapeBoard.CELL * 0.6:
		_launch_age = 1.0
	elif _launch_rest >= 0.15 and _landing_age >= 0.18:
		_launch_age = 0.0
		_launch_dir = signf(dx)
	elif dx * _launch_dir <= 0:
		_launch_age = 1.0
	else:
		_launch_age += delta
	_launch_rest = 0.0


func _pose_launch() -> void:
	if _rim_art == null or _launch_age >= 0.20 or not board.launch_style or _pivot_applied:
		return
	var t := _launch_age / 0.20
	var dip := sin(PI * minf(t * 1.65, 1.0))
	var lean := -_launch_dir * 0.14 * sin(PI*t) if board.launch_style >= 2 else 0.0
	var feet := Vector2(0,SIZE*0.5+CONTACT_INSET)
	var pose := Transform2D(Vector2(1.0+0.04*dip,0),Vector2(lean,1.0-0.075*dip),Vector2.ZERO)
	pose.origin = feet-pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true


var _ledge_age := 1.0
var _ledge_dir := 0.0


# Read the previous floor sample before Player updates it.
func _track_ledge(delta: float) -> void:
	if board.is_paused:
		return
	if not board.ledge_style or not mine or not alive or on_floor or floating or cling_side != 0 or velocity.y < 0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_ledge_age = 1.0
	elif _m_floor and absf(velocity.x) > 40.0 and velocity.x * _m_vx > 0 and velocity.y < 180:
		_ledge_age = 0.0
		_ledge_dir = signf(velocity.x)
	elif velocity.x * _ledge_dir < 0:
		_ledge_age = 1.0
	else:
		_ledge_age += delta


func _pose_ledge() -> void:
	if _rim_art == null or _ledge_age >= 0.20 or not board.ledge_style or _pivot_applied:
		return
	var t := _ledge_age / 0.20
	var reach := sin(PI * t)
	var lean := -_ledge_dir * 0.15 * reach if board.ledge_style >= 2 else 0.0
	var pose := Transform2D(Vector2(1.0-0.05*reach,0),Vector2(lean,1.0+0.09*reach),Vector2.ZERO)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base * pose
	_pivot_applied = true


var _bump_age := 1.0
var _bump_dir := 0.0
var _approach := 0.0


func _track_bump(dx: float, delta: float) -> void:
	if board.is_paused:
		return
	if not board.bump_style or not mine or not alive or not on_floor or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_bump_age = 1.0
		_approach = 0.0
		return
	# Held input keeps horizontal velocity even after a wall blocks travel.
	if absf(dx) > 0.01 and dx * velocity.x > 0 and absf(dx) < EscapeBoard.CELL * 0.6:
		_approach = dx if dx * _approach <= 0 else _approach + dx
		_bump_age = 1.0
		return
	if _approach * wall_dir >= 12.0 and wall_dir * velocity.x > 40.0 and _landing_age > 0.18:
		_bump_age = 0.0
		_bump_dir = wall_dir
	elif velocity.x * _bump_dir <= 0 or wall_dir != _bump_dir:
		_bump_age = 1.0
	else:
		_bump_age += delta
	_approach = 0.0


func _pose_bump() -> void:
	if _rim_art == null or _bump_age >= 0.20 or not board.bump_style or _pivot_applied:
		return
	var t := _bump_age / 0.20
	var press := sin(PI * minf(t * 1.55, 1.0))
	var recoil := _bump_dir * 0.14 * sin(PI*t) if board.bump_style >= 2 else 0.0
	var feet := Vector2(0,SIZE*0.5+CONTACT_INSET)
	var pose := Transform2D(Vector2(1.0-0.09*press,0),Vector2(recoil,1.0+0.035*press),Vector2.ZERO)
	pose.origin = feet-pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true


var _apex_armed := false
var _apex_peak := 0.0


# Use vertical speed as a visual clock. No change to flight time.
func _track_apex() -> void:
	if board.is_paused:
		return
	_apex_peak = 0.0
	if not board.apex_style or not mine or not alive or on_floor or floating or cling_side != 0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_apex_armed = false
	elif velocity.y < -320.0:
		_apex_armed = true
	elif velocity.y >= 440.0 or (is_zero_approx(velocity.y) and _m_vy < -100.0):
		_apex_armed = false
	elif _apex_armed:
		_apex_peak = 1.0 - smoothstep(0.0,240.0,absf(velocity.y))


func _pose_apex() -> void:
	if _rim_art == null or not board.apex_style or not _apex_armed or _pivot_applied:
		return
	var spread := 0.075 * _apex_peak
	if board.apex_style >= 2:
		spread += 0.045 * _apex_peak - 0.08 * (1.0 - smoothstep(0.0,195.0,absf(velocity.y-245.0)))
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base * Transform2D(0.0, Vector2(1.0+spread,1.0-spread),0.0,Vector2.ZERO)
	_pivot_applied = true


var _bonk_age := 1.0


func _track_bonk(delta: float) -> void:
	if board.is_paused:
		return
	if not mine or not alive or on_floor or floating or cling_side != 0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_bonk_age = 1.0
	elif _m_vy < -300.0 and absf(velocity.y) < 1.0:
		_bonk_age = 0.0
	elif velocity.y < 0:
		_bonk_age = 1.0
	else:
		_bonk_age += delta


func _pose_bonk() -> void:
	if _rim_art == null or not board.bonk_style or _bonk_age >= 0.20 or _pivot_applied:
		return
	var press := sin(PI * minf(1.0, _bonk_age / 0.10))
	var spread := 0.08 * press
	if board.bonk_style >= 2:
		spread += 0.045 * press - 0.065 * sin(PI * maxf(0.0, (_bonk_age-0.10)/0.10))
	var pose := Transform2D(0.0,Vector2(1.0+spread*0.75,1.0-spread),0.0,Vector2(0,press*2.0))
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base * pose
	_pivot_applied = true


func _track_steps(delta: float, contact: bool) -> void:
	var dx := position.x - _run_x
	_run_x = position.x
	_track_pivot(dx,delta)
	_track_brake(delta)
	_track_launch(dx,delta)
	_track_bump(dx,delta)
	if not (mine or remote) or not alive or not on_floor or LandingArt.run_mode == 0:
		_run_dir = 0.0
		_run_age = 1.0
		return
	if board.is_paused:
		return
	_run_age += delta
	if absf(velocity.x) < 40.0:
		_run_dir = 0.0
		return
	if dx * velocity.x <= 0.0 or absf(dx) > EscapeBoard.CELL * 0.6:
		return
	var dir := signf(dx)
	var start := dir != _run_dir
	_run_dir = dir
	if _landing_age < 0.18 or not (start or (contact and LandingArt.run_mode != 3 and _run_age > 0.13)):
		return
	_run_style = LandingArt.run_mode
	_run_age = 0.0
	_run_side = -dir
	_run_at = position + Vector2(_run_side * EscapeBoard.CELL * 0.32, SIZE * 0.5)


func _draw_step() -> void:
	if _run_style == 0 or _run_style != LandingArt.run_mode:
		return
	var t := _run_age / (0.16 if _run_style == 1 else (0.20 if _run_style == 2 else 0.26))
	if t >= 1.0:
		return
	var e := t * (2.0 - t)
	var white := CLOUD_INK
	white.a = 0.92 * (1.0 - t * t)
	var u := float(EscapeBoard.CELL)
	var scale_px := u * (0.067 if _run_style == 1 else (0.094 if _run_style == 2 else 0.13))
	var r := scale_px * (1.0 - t * t)
	var at := _run_at - position + Vector2(_run_side * 0.18 * e * u, -scale_px * (0.55 + e))
	for j in (2 if _run_style == 1 else 3):
		var offset := Vector2(_run_side * j * (1.05 + e * 0.3), -0.7 if j == 1 and _run_style > 1 else 0.0)
		draw_circle(at + offset * scale_px, r * (1.1 if j == 1 and _run_style > 1 else 0.78), white, true, -1, true)


# Anchor the entire equipped silhouette at the paw contact line.
var _idle_base := Transform2D.IDENTITY
var _idle_style := 0
var _idle_time := 0.0
var _flick_next_right := false
var _flick_right := false
var _flick_started := false

# One quick outward flick, then a smaller spring back. Values are radians.
static func _flick(t: float) -> float:
	if t <= 0.0 or t >= 0.29:
		return 0.0
	var out := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.08, 0.18, t))
	var back := sin(PI * clampf((t - 0.18) / 0.11, 0, 1))
	return deg_to_rad(8.0) * (out - 0.19 * back * back)


static func _flick_pair(style: int, sec: float) -> Vector2:
	var pair := Vector2.ZERO
	match style:
		1:
			pair = Vector2.ONE * _flick(sec - 1.34)
		2:
			pair = Vector2(_flick(sec - 1.34), _flick(sec - 1.44))
		3:
			pair = Vector2(_flick(sec - 1.29) + 0.68 * _flick(sec - 1.78), 0.85 * _flick(sec - 1.48))
	return pair


var _relief_armed := false
var _relief_age := 1.0


func _update_relief(delta: float) -> void:
	if board.is_paused:
		return
	_sky.relief_blink = 0.0
	if not board.relief_style or not mine or not alive or not on_floor or puff > 0 or board.fever_on() or dash_timer > 0 or knockback_timer > 0 or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_relief_armed = false
		_relief_age = 1.0
		return
	if scare > 0:
		_relief_armed = _relief_armed or scare >= 0.47
		_relief_age = 1.0
		return
	if _relief_armed:
		_relief_armed = false
		_relief_age = 0.0
	if absf(velocity.x) > 1.0 or _landing_age < 0.34:
		_relief_age = 1.0
	if _relief_age < 0.4:
		_relief_age += delta
		_sky.relief_blink = smoothstep(0.015, 0.085, _relief_age) * (1.0 - smoothstep(0.15, 0.24, _relief_age))


func _paint_alerts(ci: CanvasItem, half: float) -> void:
	super(ci, half)
	if board.relief_style != 3 or _relief_age >= 0.4 or not alive:
		return
	var t := smoothstep(0.04, 0.4, _relief_age)
	var cloud := Vector2(float(facing) * (1.48 + 0.65 * t), -0.28 - 0.46 * t) * half
	var r := half * 0.25 * sin(PI * t)
	if r > 0.1:
		for offset: Vector2 in [Vector2.ZERO, Vector2(0.94,-0.25), Vector2(0.35,-0.77)]:
			ci.draw_circle(cloud + offset * r, r, Color(0.9,0.97,1.0,1.0-t*t),true,-1.0,true)


func _animate_idle(delta: float) -> void:
	if _rim_art == null or board.is_paused:
		return
	var mode := LandingArt.idle_mode
	_sky.ear_stretch = 0.0
	_sky.ear_flick = Vector2.ZERO
	if _squeeze != null:
		_squeeze.ear_stretch = 0.0
		_squeeze.ear_flick = Vector2.ZERO
	if not mine or not alive or not on_floor or absf(velocity.x) > 1.0 or puff > 0 or scare > 0.0 or board.fever_on() or _landing_age < 0.34 or (_squeeze != null and (_squeeze.weight > 0.0 or _squeeze.rebound > 0.0)):
		mode = 0
	if mode != _idle_style:
		if _idle_style != 0:
			_rim_art.transform = _idle_base
		_idle_base = _rim_art.transform
		_idle_style = mode
		_idle_time = 0.0
		_flick_started = false
	if mode == 0:
		return
	_idle_time += delta
	var phase := fmod(_idle_time, 2.6) / 2.6
	if phase < 0.45:
		_flick_started = false
	var rise := 0.0
	var lean := 0.0
	# Three breaths, then one stretch. Crossfade at the neutral ends.
	var mix := 0.0
	if mode == LandingArt.DEFAULT_IDLE:
		mode = 1
		if fmod(_idle_time, 10.4) >= 7.8:
			mix = smoothstep(0.0, 0.21, phase) * (1.0 - smoothstep(0.71, 1.0, phase))
	match mode:
		1:
			rise = 0.047 * sin(TAU * phase)
		2:
			lean = 0.102 * sin(TAU * phase) * smoothstep(0.0, 0.12, phase)
			rise = -0.026 * absf(sin(TAU * phase))
		3:
			mix = 1.0
	if mix > 0:
		var dip := sin(PI * clampf((phase - 0.21) / 0.22, 0, 1))
		var lift := sin(PI * clampf((phase - 0.43) / 0.28, 0, 1))
		rise = lerpf(rise, -0.085 * dip * dip + 0.074 * lift * lift, mix)
		var perk := sin(PI * clampf((phase - 0.39) / 0.26, 0, 1))
		var settle := sin(PI * clampf((phase - 0.65) / 0.12, 0, 1))
		_sky.ear_stretch = (perk * perk - 0.78 * dip * dip - 0.18 * settle * settle) * mix
		if LandingArt.flick_mode > 0:
			var flick := _flick_pair(LandingArt.flick_mode, phase * 2.6)
			if not _flick_started and not flick.is_zero_approx():
				_flick_started = true
				_flick_right = _flick_next_right
				_flick_next_right = not _flick_next_right
			_sky.ear_flick = Vector2(flick.y, flick.x) if _flick_right else flick
		if _squeeze != null:
			_squeeze.ear_stretch = _sky.ear_stretch
			_squeeze.ear_flick = _sky.ear_flick
	if board.relief_style >= 2 and _relief_age < 0.4:
		var sigh := sin(PI * _relief_age / 0.4)
		rise -= 0.085 * sigh * sigh
		_sky.ear_stretch = -0.72 * sigh
		if _squeeze:
			_squeeze.ear_stretch = _sky.ear_stretch
	var feet := Vector2(0, SIZE * 0.5 + CONTACT_INSET)
	var pose := Transform2D(Vector2(1 - rise * 0.45, 0), Vector2(lean, 1 + rise), Vector2.ZERO)
	pose.origin = feet - pose.basis_xform(feet)
	_rim_art.transform = _idle_base * pose


func _landing_tail() -> float:
	if not board.tail_style or not on_floor or _landing_age >= 0.44 or (_squeeze and _squeeze.weight > 0):
		return 0.0
	var t := clampf((_landing_age-0.025)/0.41,0.0,1.0)
	var lift := sin(PI*minf(t*2.1,1.0))
	var strength := clampf(_landing_power*1.7,0.6,1.0)
	if board.tail_style == 1:
		return -0.20*lift*strength
	var settle := sin(PI*maxf(0,(t-1.0/2.1)/(1.0-1.0/2.1)))
	var angle := -0.36*lift+0.105*settle
	if board.tail_style == 3:
		angle = -0.50*lift + 0.18*settle
	return angle*strength


var _gaze := 0.0


func _look_up(delta: float) -> void:
	if board.is_paused:
		return
	if not board.gaze_style or not mine or not alive or not on_floor or puff > 0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_gaze = 0.0
	else:
		var target := smoothstep(0.29,0.72,scare)
		_gaze = move_toward(_gaze,target,delta*6.0)
	_sky.look_lift = _gaze * [0.0,9.0,16.0,20.0][board.gaze_style]
	if _squeeze:
		_squeeze.look_lift = _sky.look_lift
	if _gaze > 0 and board.gaze_style >= 2:
		var perk := _gaze * (0.85 if board.gaze_style == 2 else 1.35)
		_sky.ear_stretch = perk
		if _squeeze:
			_squeeze.ear_stretch = perk


var _handoff_tilt := 0.0
var _handoff_paws: Array[Vector3] = []
var _last_lean := 0.0
var _previous_ring := 0.0

var _remote_pose := Transform2D.IDENTITY

func _motion_pose() -> Array:
	var body := super()
	if remote and _remote_pose != Transform2D.IDENTITY:
		body[0] *= _remote_pose.get_scale()
		body[1] += _remote_pose.get_rotation()
		body[2] -= _remote_pose.origin.y
	return body

func _motion_step(delta: float) -> void:
	# No floor collision has run during the countdown. Zero speed there
	# is a resting pose, not the apex of a jump.
	if _waiting_for_start:
		if board.is_paused or (not on_floor and velocity.is_zero_approx()):
			return
		_waiting_for_start = false
	_remote_pose = Transform2D.IDENTITY
	gear_pose.polish = board.motion_polish
	if board.motion_polish and not board.is_paused:
		_last_lean = _rim_art.rotation - _pivot_base.get_rotation() if _pivot_applied and _rim_art else 0.0
		if dj_ring > _previous_ring:
			_handoff_tilt = _last_lean
		_previous_ring = dj_ring
	var prev_step := floori(_m_hop / PI)
	_track_jump(delta)
	_track_ledge(delta)
	_track_apex()
	_track_bonk(delta)
	var wince := 0.0
	if _bonk_age < 0.15:
		wince = 0.5 + 0.5 * smoothstep(0.0,0.025,_bonk_age) * (1.0-smoothstep(0.10,0.15,_bonk_age))
	_sky.wince = wince
	if _squeeze != null:
		_squeeze.wince = wince
	if not mine or not alive or LandingArt.landing_mode == 0:
		_landing_age = 1.0
	elif not board.is_paused:
		_landing_age += delta
		if on_floor and not _m_floor and _m_vy > 300.0:
			_landing_at = position + Vector2.DOWN * SIZE * 0.5
			_landing_age = 0.0
			_recontact = board.recontact_style if board.recontact_style and board.landing_on_loose(rect()) else 0
			_landing_style = LandingArt.landing_mode
			_landing_power = clampf(_m_vy / 1300.0, 0.35, 1.0)
	_sky.tail_lag = _landing_tail()
	if _squeeze != null:
		_squeeze.tail_lag = _sky.tail_lag
	super(delta)
	_track_steps(delta, floori(_m_hop / PI) != prev_step)
	if _pivot_applied:
		if _rim_art != null:
			_rim_art.transform = _pivot_base
		_pivot_applied = false
	_update_relief(delta)
	_animate_idle(delta)
	if not board.is_paused:
		_alert_age = minf(1.0, _alert_age + delta) if scare >= 0.47 and alive else 0.0
	_look_up(delta)
	_pose_pivot()
	_pose_brake()
	_pose_launch()
	_pose_ledge()
	_pose_bump()
	if board.motion_polish and dj_ring > 0 and velocity.y < 0:
		_pose_double_jump()
	else:
		_pose_vault()
	_pose_apex()
	_pose_bonk()
	_pose_balance(delta)
	_wall_grip()
	_pose_wall_jump(delta)
	if not board.motion_polish:
		_pose_double_jump()
	_pose_plunge()
	_pose_brace()
	_pose_elastic(delta)
	_pose_airturn(delta)
	_pose_action_paws(delta)
	_sky.ice_feet = false
	if mine and board.treats!=null and board.treats.cap_press>0:
		_sky.relief_blink = smoothstep(0,0.09,board.treats.cap_press)
		_sky.paw_pose.assign([Vector3(-13,0,0),Vector3(13,0,0)])
	elif mine and board.treats!=null and board.treats.cap_jump and board.treats.cap_burst<0.32 and velocity.y<0:
		var spread := sin(PI*board.treats.cap_burst/0.32)
		_sky.paw_pose.assign([Vector3(-20,25,0)*spread,Vector3(20,25,0)*spread])
	elif mine and board.treats != null and board.treats.on_ice and alive and on_floor and absf(velocity.x)>20 and not cling_side and knockback_timer<=0:
		_ice_balance(board.treats.slide_age)
	elif mine and board.treats != null and board.treats.panic > 0 and alive and on_floor and not cling_side:
		var age: float = board.treats.panic
		var beat := sin(age * 40) * smoothstep(0.08,0.38,age)
		_sky.paw_pose.assign([Vector3(-4,maxf(0,beat)*19,0),Vector3(4,maxf(0,-beat)*19,0)])
		_sky.brace = Vector2(beat*6,5)

func _ice_balance(age: float) -> void:
	var strength := smoothstep(0.0,0.075,age)*smoothstep(16.0,120.0,absf(velocity.x))
	var dir := signf(velocity.x)
	# Close and spread the paws with a slight delay on the trailing side.
	var phase := age * TAU * 3.65
	_sky.ice_feet = true
	_sky.paw_pose.clear()
	_sky.run_lift = 0.0
	_sky.brace = Vector2.ZERO
	if _squeeze:
		_squeeze.run_lift = 0.0
		_squeeze.brace = Vector2.ZERO
		_squeeze.paw_pose = _sky.paw_pose
	for side: float in [-1.0,1.0]:
		var reach := -5.0 + 23.0*sin(phase + side*dir*0.45)
		_sky.paw_pose.append(Vector3(side*reach*strength,0,0))
	if _rim_art != null:
		if not _pivot_applied:
			_pivot_base = _rim_art.transform
		# Horizontal shear has no vertical component at either contact point.
		var shear := (dir*0.095+0.155*sin(phase*0.5-0.6))*strength
		var pivot_y := SIZE*0.5+CONTACT_INSET
		var pose := Transform2D(Vector2.RIGHT,Vector2(shear,1),Vector2(-pivot_y*shear,0))
		_rim_art.transform = _pivot_base*pose
		_pivot_applied = true

func _ice_spray(age: float) -> void:
	var dir := signf(velocity.x)
	var speed := smoothstep(15,240,absf(velocity.x))
	for i in 12:
		var u := fposmod(age*3.1+i*0.618,1.0)
		var x := -dir*(23+u*(36+i%4*14)*speed)
		var y := SIZE*0.5-4.0-(11+i%5*5)*4*u*(1-u)
		var pt := Vector2(x,y)
		var alpha := (1.0-u*u)*sqrt(speed)
		if i%3==0:
			var v := Vector2.from_angle(age*10+i)*8*alpha
			draw_line(pt-v,pt+v,Color("ffffff",alpha),2.4,true)
			draw_line(pt-v.orthogonal(),pt+v.orthogonal(),Color("a9ffff",alpha),2.4,true)
		else:
			draw_circle(pt,(4.1+i%3)*alpha,Color("80eeff" if i%2 else "ffffff",alpha))
	for i in 2:
		var origin := Vector2(-dir*27,21-i*5)
		draw_line(origin,origin+Vector2(-dir*(27-i*9)*speed,0),Color("9af8ff",speed*0.84),2.6,true)


# Both rigs use the same 194-unit art width. Leave the planted paw anchored.
const RUN_LIFT := 24.0
var _tool_clearance := 0.0

func _pose_action_paws(delta: float) -> void:
	if board.is_paused:
		return
	var visible_action := (board.motion_polish and (mine or remote) and alive and not floating
			and puff <= 0 and not board.fever_on() and dash_timer <= 0 and knockback_timer <= 0)
	var running := visible_action and on_floor and not cling_side and absf(velocity.x) > 40
	_sky.run_lift = RUN_LIFT if running else 0.0
	if _squeeze:
		_squeeze.run_lift = _sky.run_lift
	var jumping := (visible_action and board.double_style >= 2 and dj_ring > 0
			and not on_floor and not cling_side and velocity.y < 0 and _bonk_age >= 0.15)
	var moving := running or jumping or (visible_action and cling_side and board.two_paws)
	var free := not _squeeze or (_squeeze.weight == 0 and _squeeze.rebound == 0)
	_tool_clearance = move_toward(_tool_clearance, 1.0 if moving and free else 0.0, delta * 12.0)
	if not jumping or not free or not _sky.paw_pose.is_empty():
		return
	# _pose_airturn clears and shares this array with the reviewed rig.
	var t := clampf(1.0 - dj_ring / DJ_RING_TIME, 0.0, 1.0)
	var tuck := sin(PI * minf(t / 0.31, 1.0))
	var spread := sin(PI * clampf((t - 0.24) / 0.76, 0.0, 1.0))
	for side: int in [-1, 1]:
		_sky.paw_pose.append(Vector3(side * (12.0*spread - 7.0*tuck),
				-12.0*tuck - 4.0*spread, side * (0.16*spread - 0.10*tuck)))


var _air_heading := 0.0
var _air_gap := 1.0
var _airturn_age := 1.0
var _resume_age := 1.0
var _resume_gap := 1.0
var _drift_ready := false
var _drift_age := 1.0

func _pose_airturn(delta: float) -> void:
	if board.is_paused:
		return
	if board.motion_polish and _air_heading != 0 and _air_gap+delta >= 0.12 and absf(velocity.x)>40:
		_handoff_paws.assign(_sky.paw_pose)
	_sky.paw_pose.clear()
	if _squeeze:
		_squeeze.paw_pose = _sky.paw_pose
	var mode := board.airturn_style
	if not mode or not mine or not alive or on_floor or floating or cling_side or wall_dir or dash_timer > 0 or knockback_timer > 0 or dj_ring > 0 or puff > 0 or board.fever_on() or _bonk_age < 0.15 or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_drift_ready = false
		_drift_age = 1.0
		_air_heading = 0.0
		_airturn_age = 1.0
		_resume_age = 1.0
		return
	_resume_age += delta
	_drift_age += delta
	if _jump_age == 0.0:
		_drift_ready = _chain_active == 0 and _vault_dir == 0 and absf(velocity.x) <= 40
	_airturn_age += delta
	_air_gap += delta
	if absf(velocity.x) > 40:
		var dir := signf(velocity.x)
		if _drift_ready and board.drift_style and _jump_age >= 0.04:
			_drift_age = 0.0
		_drift_ready = false
		if dir*_air_heading < 0 and _air_gap < 0.12:
			_airturn_age = 0.0
			_resume_age = 1.0
		elif board.resume_style and _air_heading != 0 and _air_gap >= 0.12 and (_airturn_age >= 0.26 or board.motion_polish):
			_resume_gap = _air_gap if dir == _air_heading else 1.0
			if board.motion_polish:
				_handoff_tilt = _last_lean
				if _airturn_age < 0.26:
					_airturn_age = 1.0
					_resume_gap = 1.0
			_resume_age = 0.0
		_air_heading = dir
		_air_gap = 0.0
	else:
		_drift_age = 1.0
	if not _rim_art:
		return
	if mode == 2 and _airturn_age < 0.26:
		for side in [-1,1]:
			_sky.paw_pose.append(_turn_paw(side,_air_heading,_airturn_age))
	elif board.coast_style and _air_heading != 0 and _air_gap > 0.03 and _air_gap < 0.27 and _airturn_age >= 0.26:
		_pose_coast(board.coast_style,_air_gap-0.03)
	elif board.resume_style and _air_gap == 0 and _resume_age < 0.24:
		_pose_resume(board.resume_style,_resume_age)
	elif board.drift_style and _drift_age < 0.24 and _airturn_age >= 0.26:
		_pose_resume(board.drift_style,_drift_age,true)
	if _airturn_age >= 0.24:
		return
	# Keep the apex squash, then ease out before the landing brace.
	var fade := 1.0-smoothstep(440,740,velocity.y)
	var w := smoothstep(0,0.085,_airturn_age)*(1.0-smoothstep(0.09,0.24,_airturn_age))*fade
	var lean := [0.0,0.075,0.165,0.26][mode] as float
	var tuck := [0.0,0.0,0.04,0.085][mode] as float
	var pose := Transform2D(_air_heading*lean*w,Vector2(1.0+tuck*w,1.0-tuck*w),0.0,Vector2.ZERO)
	if not _pivot_applied:
		_pivot_base = _rim_art.transform
	_rim_art.transform = _rim_art.transform*pose
	_pivot_applied = true
	if mode >= 2:
		var follow := smoothstep(0.025,0.12,_airturn_age)*(1.0-smoothstep(0.12,0.24,_airturn_age))*fade
		_sky.tail_lag -= _air_heading*lean*2.8*follow
		_sky.ear_flick = Vector2(-1,1)*_air_heading*lean*3.0*w
		if _squeeze:
			_squeeze.tail_lag = _sky.tail_lag
			_squeeze.ear_flick = _sky.ear_flick


func _turn_paw(side: int, heading: float, t: float) -> Vector3:
	var swing := smoothstep(0.0,0.085,t)*(1.0-smoothstep(0.10,0.24,t))
	var lag := smoothstep(0.04,0.135,t)*(1.0-smoothstep(0.145,0.255,t))
	var counter := -heading*0.165*swing
	if side*heading > 0:
		return Vector3(side*(26*swing-5*lag),-19*swing+16*lag,counter+side*0.28*swing)
	return Vector3(side*(13*swing-16*lag),18*swing-29*lag,counter+side*0.26*lag)


# Visual follow-through only. Horizontal speed already follows input.
func _pose_coast(mode: int, t: float) -> void:
	var fade := 1.0-smoothstep(390,700,velocity.y)
	var w := smoothstep(0,0.066,t)*(1.0-smoothstep(0.075,0.21,t))*fade
	var lag := smoothstep(0.025,0.125,t)*(1.0-smoothstep(0.125,0.24,t))*fade
	var power := [0.0,0.52,1.0,1.5][mode] as float
	var tilt := _air_heading*power*(0.15*w-0.075*lag)
	if not _pivot_applied:
		_pivot_base = _rim_art.transform
	_rim_art.transform = _rim_art.transform*Transform2D(tilt,Vector2.ZERO)
	_pivot_applied = true
	for side in [-1,1]:
		var lead: bool = side*_air_heading > 0
		var shift := Vector2(_air_heading*(21*w-9*lag),(-14*w+20*lag) if lead else (13*w-12*lag))
		_sky.paw_pose.append(Vector3(shift.x,shift.y,side*0.22*lag)*power)
	if mode >= 2:
		_sky.tail_lag += _air_heading*0.32*power*lag
		_sky.ear_flick = Vector2(1,-1)*tilt*3.0
		if _squeeze:
			_squeeze.tail_lag = _sky.tail_lag
			_squeeze.ear_flick = _sky.ear_flick


func _pose_resume(mode: int, t: float, from_vertical := false) -> void:
	# Finish any remaining release motion while the leading paw reaches forward.
	if not from_vertical and board.coast_style and _resume_gap+t < 0.27:
		_pose_coast(board.coast_style,_resume_gap+t-0.03)
	var fade := 1.0-smoothstep(390,700,velocity.y)
	var w := smoothstep(0,0.078,t)*(1.0-smoothstep(0.085,0.21,t))*fade
	var lag := smoothstep(0.035,0.125,t)*(1.0-smoothstep(0.125,0.24,t))*fade
	var power := [0.0,0.5,1.0,1.48][mode] as float
	var tilt := _air_heading*power*0.155*w
	var carry := 0.0
	if board.motion_polish and not from_vertical and _resume_gap >= 1.0:
		carry = 1.0-smoothstep(0.0,0.065,t)
		tilt += _handoff_tilt*carry
	if from_vertical:
		# Let the leading paw open before the torso follows.
		tilt = _air_heading*power*0.17*smoothstep(0.018,0.1,t)*(1.0-smoothstep(0.105,0.23,t))*fade
	if not _pivot_applied:
		_pivot_base = _rim_art.transform
	_rim_art.transform = _rim_art.transform*Transform2D(tilt,Vector2.ZERO)
	_pivot_applied = true
	if _sky.paw_pose.is_empty():
		_sky.paw_pose.assign([Vector3.ZERO,Vector3.ZERO])
	for side in [-1,1]:
		var lead: bool = side*_air_heading > 0
		var reach := Vector3(24*w-7*lag,-20*w+13*lag,0.21*w) if lead else Vector3(-14*w+17*lag,12*w-24*lag,-0.24*lag)
		if from_vertical:
			var extension := smoothstep(0,0.055,t)*(1.0-smoothstep(0.07,0.19,t))*fade
			reach = Vector3(27*extension-5*lag,-17*extension+14*lag,0.27*extension) if lead else Vector3(-12*w+16*lag,15*w-25*lag,-0.24*lag)
		var index := int(side > 0)
		_sky.paw_pose[index] += reach*Vector3(_air_heading,1,_air_heading)*power
		if carry > 0 and _handoff_paws.size()==2:
			_sky.paw_pose[index] += _handoff_paws[index]*carry
	if mode >= 2:
		_sky.tail_lag -= _air_heading*0.38*power*lag
		_sky.ear_flick = Vector2(-1,1)*tilt*3.0
		if _squeeze:
			_squeeze.tail_lag = _sky.tail_lag
			_squeeze.ear_flick = _sky.ear_flick


func _pose_vault() -> void:
	if not board.vault_style or _vault_dir == 0 or _jump_age >= 0.26 or board.is_paused:
		return
	if on_floor or not alive or floating or cling_side or dj_ring > 0 or wall_dir or dash_timer > 0 or knockback_timer > 0 or velocity.y >= 0 or velocity.x*_vault_dir < 0 or board.fever_on() or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_vault_dir = 0.0
		return
	if not _rim_art or _pivot_applied:
		return
	var mode := board.vault_style
	var rise := smoothstep(0.0,0.075,_jump_age)
	var w := rise*(1.0-smoothstep(0.085,0.26,_jump_age))
	var tilt := [0.0,0.065,0.145,0.235][mode] as float
	var stretch := [0.0,0.0,0.042,0.085][mode] as float
	var pose := Transform2D(_vault_dir*tilt*w,Vector2(1.0-stretch*w*0.5,1.0+stretch*w),0.0,Vector2.ZERO)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true
	if mode >= 2:
		var follow := smoothstep(0.02,0.115,_jump_age)*(1.0-smoothstep(0.115,0.26,_jump_age))
		_sky.ear_stretch = 3.8*tilt*w
		_sky.tail_lag = -2.8*tilt*follow
		if _squeeze:
			_squeeze.ear_stretch = _sky.ear_stretch
			_squeeze.tail_lag = _sky.tail_lag


var _edge_side := 0.0
var _edge_age := 1.0


func _pose_balance(delta: float) -> void:
	if board.is_paused:
		return
	var style := board.balance_style
	if not style or not mine or not alive or not on_floor or _rim_art == null or absf(velocity.x) > 1.0 or scare > 0 or _relief_age < 0.4 or puff > 0 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_edge_side = 0.0
		_edge_age = 1.0
		return
	if _pivot_applied or _brake_age < 0.25 or _landing_age < 0.18:
		return
	# Only react once per stop, with one paw beyond the support.
	var foot := position + Vector2.DOWN * (SIZE * 0.5 + 1.0)
	var left := board.rect_blocked_for_player(Rect2(foot + Vector2(-18,0), Vector2(3,3)))
	var right := board.rect_blocked_for_player(Rect2(foot + Vector2(15,0), Vector2(3,3)))
	var side := float(int(left) - int(right))
	if side != _edge_side:
		_edge_side = side
		_edge_age = 0.0
	if side == 0 or _edge_age >= 0.62:
		return
	_edge_age += delta
	var peek := smoothstep(0,0.16,_edge_age) * (1.0 - smoothstep(0.16,0.38,_edge_age))
	var recoil := sin(PI * clampf((_edge_age - 0.20) / 0.42,0,1))
	var tilt := 0.085 * peek
	if style >= 2:
		tilt = 0.145 * peek - 0.082 * recoil * recoil
		_sky.tail_lag -= side * (0.36 * peek - 0.18 * recoil)
	if style == 3:
		tilt = 0.20 * peek - 0.15 * recoil * sin(TAU * (_edge_age - 0.20) / 0.42)
		_sky.ear_flick = Vector2(-0.6,0.6) * recoil
	_sky.look_lift -= peek * 9.0
	if _squeeze:
		_squeeze.look_lift = _sky.look_lift
		_squeeze.tail_lag = _sky.tail_lag
		_squeeze.ear_flick = _sky.ear_flick
	var feet := Vector2(0, SIZE * 0.5 + CONTACT_INSET)
	var pose := Transform2D(Vector2.RIGHT, Vector2(-side * tilt,1.0 - 0.04 * peek),Vector2.ZERO)
	pose.origin = feet - pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base * pose
	_pivot_applied = true


var _kick_age := 1.0
var _kick_side := 0
var _kick_at := Vector2.ZERO


func _air_move_jump() -> void:
	var previous := last_wall_side
	var jumps := air_jumps_left
	super()
	if air_jumps_left < jumps and dj_ring > 0:
		_jump_seq += 1
	if mine and board.kick_style and previous != last_wall_side and last_wall_side != 0:
		_kick_age = 0.0
		_kick_side = last_wall_side
		_kick_at = position + Vector2(_kick_side * SIZE * 0.5, 10.0)


func _pose_wall_jump(delta: float) -> void:
	if board.is_paused or _kick_age >= 0.24:
		return
	if not board.kick_style or not alive or on_floor or cling_side or dash_timer > 0 or velocity.y >= 0 or board.fever_on() or (_squeeze and _squeeze.weight > 0):
		_kick_age = 1.0
		return
	_kick_age += delta
	if (_rim_art == null and not remote) or _pivot_applied:
		return
	var reach := smoothstep(0.0,0.06,_kick_age) * (1.0-smoothstep(0.06,0.23,_kick_age))
	var tuck := sin(PI*minf(1.0,_kick_age/0.085))
	var power := [0.0,0.55,1.0,1.35][board.kick_style] as float
	var lean := _kick_side * 0.22 * power * reach
	var pose := Transform2D(-lean,Vector2(1.0-0.028*reach,1.0+power*(0.052*reach-0.082*tuck)),0.0,Vector2.ZERO)
	var pivot := Vector2(0,-10)
	pose.origin = pivot-pose.basis_xform(pivot)
	if remote:
		_remote_pose = pose
	else:
		_pivot_base = _rim_art.transform
		_rim_art.transform = _pivot_base*pose
		_pivot_applied = true
	if board.kick_style >= 2:
		_sky.tail_lag = _kick_side * 0.38 * reach
		_sky.ear_stretch = -0.7 * reach
		if _squeeze:
			_squeeze.tail_lag = _sky.tail_lag
			_squeeze.ear_stretch = _sky.ear_stretch


var _plunge_time := 0.0
var _plunge_weight := 0.0


func _pose_plunge() -> void:
	if board.is_paused:
		return
	var mode := board.plunge_style
	_plunge_weight = 0.0
	if not mode or not mine or not alive or on_floor or floating or cling_side or puff > 0 or velocity.y <= 240 or dash_timer > 0 or knockback_timer > 0 or board.fever_on() or (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0)):
		_plunge_time = _sky.time
		return
	var w := smoothstep(240.0,780.0,velocity.y)
	_plunge_weight = w
	var wave := sin((_sky.time - _plunge_time) * TAU / 18.0)
	_sky.ear_stretch = w * (0.64 + 0.22 * wave)
	_sky.look_lift = -w * 8.0
	if mode >= 2:
		_sky.tail_lag = -w * (0.42 + 0.22 * wave)
		_sky.ear_flick = Vector2(wave,-wave) * 0.36 * w
	if _squeeze:
		_squeeze.ear_stretch = _sky.ear_stretch
		_squeeze.look_lift = _sky.look_lift
		_squeeze.tail_lag = _sky.tail_lag
		_squeeze.ear_flick = _sky.ear_flick
	if mode < 2 or _pivot_applied or _rim_art == null:
		return
	var angle := wave * w * (0.087 if mode == 2 else 0.14)
	var anchor := Vector2(0,-10)
	var pose := Transform2D(angle,Vector2.ONE,0.0,Vector2.ZERO)
	pose.origin = anchor - pose.basis_xform(anchor)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true


var _chain_start := 0.0
var _chain_active := 0


static func _landing_height(f: float) -> float:
	if f < 4.0:
		return lerpf(-0.047,-0.169,smoothstep(0,4,f))
	if f < 10.0:
		return lerpf(-0.169,0.063,smoothstep(4,10,f))
	if f < 16.0:
		return lerpf(0.063,-0.063*0.29,smoothstep(10,16,f))
	return lerpf(-0.063*0.29,0.0,smoothstep(16,23,f))


var _stride_age := 1.0
var _stride_dir := 0.0

func _pose_stride(delta: float, eligible: bool) -> float:
	if not on_floor or not board.stride_style:
		_stride_dir = 0.0
		_stride_age = 1.0
		return 0.0
	if not eligible or not mine or _run_dir == 0 or wall_dir or dash_timer > 0 or knockback_timer > 0:
		_stride_age = 1.0
		return 0.0
	if _stride_dir == 0 and _landing_age < 0.18:
		_stride_dir = _run_dir
		_stride_age = 0.0
	if _stride_dir != _run_dir:
		_stride_age = 1.0
	_stride_age += delta
	if _stride_age >= 0.28 or _pivot_applied or not _rim_art:
		return 0.0
	var mode := board.stride_style
	var w := smoothstep(0,0.092,_stride_age)*(1.0-smoothstep(0.105,0.28,_stride_age))
	var lean := [0.0,0.06,0.13,0.21][mode] as float
	var feet := Vector2(0,SIZE*0.5+CONTACT_INSET)
	var pose := Transform2D(Vector2.RIGHT,Vector2(-_stride_dir*lean*w,1.0),Vector2.ZERO)
	pose.origin = feet-pose.basis_xform(feet)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true
	if mode >= 2:
		_sky.ear_stretch = w*lean*4.0
		_sky.tail_lag = -w*lean*2.5
		if _squeeze:
			_squeeze.ear_stretch = _sky.ear_stretch
			_squeeze.tail_lag = _sky.tail_lag
	return w*(0.8 if mode == 3 else 0.55 if mode == 2 else 0.0)


func _pose_elastic(delta: float) -> void:
	if board.is_paused:
		return
	var height := 0.0
	var blend := 0.0
	var takeoff := 0.0
	var eligible := board.elastic_landing and alive and not floating and not cling_side and puff <= 0 and not board.fever_on() and not (_squeeze and (_squeeze.weight > 0 or _squeeze.rebound > 0))
	var push := _pose_stride(delta,eligible)
	if on_floor or not eligible or velocity.y >= 0 or dj_ring > 0 or knockback_timer > 0:
		_chain_active = 0
	if eligible and on_floor and _sky.land < 28:
		height = _landing_height(_sky.land)*_sky.power
		if height > 0:
			height *= 1.0-push
		blend = 1.0
	elif _chain_active and _jump_age < 0.20:
		var t := _jump_age / 0.20
		var follow := 1.0-smoothstep(0.0,0.52,t)
		var lift := sin(PI*clampf((t-0.1)/0.90,0,1))
		var power := [0.0,0.028,0.078,0.135][_chain_active] as float
		blend = 1.0-smoothstep(0.52,1.0,t)
		takeoff = 0.105*follow
		height = _chain_start*follow+power*lift*lift
		if _chain_active >= 2:
			_sky.ear_stretch = 0.78*lift
			_sky.tail_lag = -0.34*lift
			if _squeeze:
				_squeeze.ear_stretch = _sky.ear_stretch
				_squeeze.tail_lag = _sky.tail_lag
		if _chain_active == 3 and _rim_art and not _pivot_applied:
			_pivot_base = _rim_art.transform
			_rim_art.transform = _pivot_base*Transform2D(0.105*facing*lift,Vector2.ZERO)
			_pivot_applied = true
	# SkyCat already lengthens the body on takeoff. Cancel it during the handoff.
	_sky.elastic_height = height - takeoff
	_sky.landing_blend = blend
	if _squeeze:
		_squeeze.elastic_height = height
		_squeeze.landing_blend = blend


# Read the first supporting row without moving the player or changing collisions.
func _pose_brace() -> void:
	if board.is_paused:
		return
	_sky.brace = Vector2.ZERO
	if _squeeze:
		_squeeze.brace = Vector2.ZERO
	var mode := board.brace_style
	if not mode or _plunge_weight <= 0 or velocity.y < 460 or _pivot_applied:
		return
	var feet := position.y + SIZE * 0.5
	var cell := float(EscapeBoard.CELL)
	var row := ceilf(feet / cell) * cell
	while row - feet < velocity.y * 0.18:
		var eta := (row-feet) / velocity.y
		var x := position.x + velocity.x * eta
		if x >= SIZE/2 and x <= board.COLS*cell-SIZE/2 and board.rect_blocked_for_player(Rect2(x-SIZE*0.4,row+0.1,SIZE*0.8,1.0)):
			var w := _plunge_weight * (1.0-smoothstep(0.025,0.18,eta))
			var reach := [Vector2.ZERO,Vector2(0,12),Vector2(6,19),Vector2(14,23)][mode] as Vector2
			_sky.brace = reach * w
			if _squeeze:
				_squeeze.brace = _sky.brace
			if mode >= 2 and _rim_art:
				var tuck := w * (0.065 if mode == 2 else 0.115)
				_pivot_base = _rim_art.transform
				_rim_art.transform = _pivot_base * Transform2D(0,Vector2(1+tuck*0.45,1-tuck),0,Vector2(0,-tuck*26))
				_pivot_applied = true
			return
		row += cell


func _pose_double_jump() -> void:
	if not board.double_style or not (mine or remote) or not alive or dj_ring <= 0 or on_floor or cling_side or velocity.y >= 0 or dash_timer > 0 or _pivot_applied or (_rim_art == null and not remote) or board.fever_on():
		return
	var t := 1.0 - dj_ring / DJ_RING_TIME
	var tuck := sin(PI * minf(t / 0.31, 1.0))
	var lift := sin(PI * clampf((t-0.19)/0.81, 0.0, 1.0))
	var power := [0.0,0.55,1.0,1.25][board.double_style] as float
	var rise := power * (0.125 * lift - 0.11 * tuck)
	var tilt := 0.0
	if board.motion_polish:
		rise *= 0.64 if rise > 0 else 0.84
		tilt = _handoff_tilt*(1.0-smoothstep(0,0.065,DJ_RING_TIME-dj_ring))
	var pose := Transform2D(tilt,Vector2(1.0-0.54*rise,1.0+rise),0.0,Vector2(0,8*rise))
	if remote:
		_remote_pose = pose
	else:
		_pivot_base = _rim_art.transform
		_rim_art.transform = _pivot_base*pose
		_pivot_applied = true
	if board.double_style >= 2:
		_sky.ear_stretch = 0.88 * (lift - tuck)
		_sky.tail_lag = -0.42 * lift
		if _squeeze:
			_squeeze.ear_stretch = _sky.ear_stretch
			_squeeze.tail_lag = _sky.tail_lag


func _draw_dj_ring() -> void:
	var style := board.double_style
	if style == 0 or not (mine or remote):
		super()
		return
	var t := 1.0 - dj_ring / DJ_RING_TIME
	var at := dj_ring_pos - position
	var r := SIZE * (0.28 + 0.60 * (1.0 - pow(1.0-t, 3)))
	var ink := Color(INK_COLOR,0.85*(1.0-t*t))
	var cream := Color(1.0,0.97,0.87,1.0-t*t)
	draw_set_transform(at,0.0,Vector2(1,0.34))
	draw_arc(Vector2.ZERO,r,0,TAU,48,ink,9.0*(1.0-t),true)
	draw_arc(Vector2.ZERO,r,0,TAU,48,cream,5.5*(1.0-t),true)
	if style == 3:
		draw_arc(Vector2(0,24*t),r*0.76,0,TAU,48,cream,3.5*(1.0-t),true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if style >= 2:
		for side in [-1,1]:
			var end := at + Vector2(side*(r+3+7*t),-10*t)
			draw_circle(end,4.0*sin(PI*sqrt(t)),cream,true,-1.0,true)
			if style == 3:
				for i in [-1,1]:
					var ray := Vector2(side*0.85,i*0.55)
					draw_line(end+ray*5,end+ray*(5+12*sin(PI*t)),cream,2.6,true)


func _draw_wall_jump() -> void:
	if _kick_age >= 0.18 or board.kick_style < 2:
		return
	var t := _kick_age / 0.18
	var origin := _kick_at - position
	var ink := Color(CLOUD_INK,1.0-t*t)
	for i in [-1,0,1]:
		var dir := Vector2(-_kick_side * (1.0-0.55*absf(i)),i*0.82)
		var at := origin + dir*(4.0+18.0*t)
		var radius := (5.4 if i == 0 else 3.8)*sin(PI*sqrt(t))
		draw_circle(at,radius,ink,true,-1.0,true)
		if board.kick_style == 3:
			draw_line(at+dir*8,at+dir*(8+radius*3.4),ink,2.8,true)


func _wall_grip() -> void:
	_wall_step = 0.0
	if _squeeze:
		_squeeze.wall_paws.fill(Vector2.ZERO)
	if not (mine or remote) or not alive or not cling_side or on_floor or board.slide_style < 2 or puff > 0 or board.fever_on() or _squeeze == null:
		return
	var slide := maxf(0.0, cling_t - CLING_HOLD)
	var grip := smoothstep(0.0, 0.10, cling_t)
	var power := 1.0 if board.slide_style == 2 else 1.45
	var wave := sin(TAU * slide / 0.46)
	_wall_step = -cling_side * grip * power * (1.55 + 0.85 * wave)
	if board.two_paws:
		# Cancel the single-foot lift before applying the alternating grip.
		for h in [-1,1]:
			var phase := 0.0 if h == cling_side else PI
			var angle := TAU * (minf(cling_t,CLING_HOLD)/0.42 + slide/0.29) + phase
			var reach := 5.0 if board.motion_polish else 0.0
			var lift := 13.0 + reach + (16.0 + reach)*sin(angle) + 2.0*cos(2*angle)
			_squeeze.wall_paws[int(h > 0)] = Vector2((5.0 + 0.3*reach)*cos(angle)*grip,8.0*maxf(0,-h*_wall_step)-lift*grip)
	_squeeze.tail_lag = -grip * power * (0.23 + 0.16 * wave)
	_squeeze.ear_stretch = grip * power * (0.35 - 0.48 * wave)
	_squeeze.look_lift = -grip * 7.0 * smoothstep(0,0.13,slide)
	if board.catch_style and cling_t < 0.30 and board.two_paws and not board.is_paused:
		_pose_wall_catch(board.catch_style)


# Offset the existing alternating grip, then hand back to the slide before CLING_HOLD.
func _pose_wall_catch(mode: int) -> void:
	var reach := smoothstep(0,0.060,cling_t)*(1.0-smoothstep(0.085,0.21,cling_t))
	var follow := smoothstep(0.055,0.15,cling_t)*(1.0-smoothstep(0.16,0.30,cling_t))
	var power := [0.0,0.62,1.0,1.42][mode] as float
	var near_wall := int(cling_side > 0)
	_squeeze.wall_paws[near_wall] += Vector2(cling_side*10*reach,-20*reach+10*follow)*power
	_squeeze.wall_paws[1-near_wall] += Vector2(cling_side*(19*follow-9*reach),14*reach-22*follow)*power
	if mode == 1 or not _rim_art or _pivot_applied:
		return
	var recoil := power*(reach-0.64*follow)
	var anchor := Vector2(cling_side*SIZE*0.5,0)
	var pose := Transform2D(-cling_side*0.105*recoil,Vector2.ZERO)
	pose.origin = anchor-pose.basis_xform(anchor)+Vector2(0,4.0*recoil)
	_pivot_base = _rim_art.transform
	_rim_art.transform = _pivot_base*pose
	_pivot_applied = true
	_squeeze.tail_lag -= power*0.39*follow
	_squeeze.ear_flick = Vector2(-1,1)*cling_side*0.52*recoil


func _wall_dust() -> void:
	if not (mine or remote) or not cling_side or on_floor or board.slide_style < 2 or velocity.y <= 0 or puff > 0 or board.fever_on():
		return
	var slide := cling_t - CLING_HOLD
	if board.friction_style > 0:
		_contact_dust(slide, board.friction_style)
		return
	var strong := board.slide_style == 3
	for i in (4 if strong else 2):
		var age := slide - i * 0.115
		if age <= 0:
			continue
		var t := fmod(age, 0.46) / 0.31
		if t >= 1:
			continue
		var at := Vector2(cling_side * (SIZE * 0.5 + 5 + 6 * sin(PI*t)), 12 - t * (42 if strong else 32))
		var r := (4.8 if strong else 3.5) * sin(PI * t) * (1.0 if i % 2 == 0 else 0.66)
		var ink := Color(CLOUD_INK, 0.92 * (1.0-t*t))
		draw_circle(at, r, ink, true, -1.0, true)
		if strong:
			draw_line(at + Vector2(cling_side * 6, 0), at + Vector2(cling_side * 6,-r*2.6), ink, 2.3,true)


# Anchor each puff to the wall at birth. The cat moves past it.
func _contact_dust(slide: float, style: int) -> void:
	if slide <= 0:
		return
	for i in 3:
		var age := slide - i * 0.145
		if age <= 0:
			continue
		age = fmod(age, 0.435)
		var life := 0.29 if style == 1 else 0.36
		var t := age / life
		if t >= 1.0:
			continue
		var high := style == 3 and i == 1
		var y := -37.0 if high else (10.0 if style == 2 and i == 1 else 16.0)
		var rise := [0.0, 1.0, 10.0, 14.0][style] as float
		var x := SIZE * 0.5 + 6.5 + 2.0 * sin(PI*t) - (5.0 if high else 1.0) * t
		var at := Vector2(cling_side*x, y - CLING_SLIDE*age - rise*t)
		var r := (4.3 if i == 0 else 3.5) * sin(PI*pow(t,0.75))
		var ink := Color(CLOUD_INK, 0.96*(1.0-t*t))
		if board.motion_polish and style == 2:
			at.x += cling_side * 3.0
			draw_circle(at, r*1.35, Color("25365b", 0.48*ink.a), true, -1.0, true)
		draw_circle(at,r,ink,true,-1.0,true)
		if style >= 2:
			draw_circle(at+Vector2(cling_side*2.4*t,-r*1.16),r*0.66,ink,true,-1.0,true)


func _draw_recontact() -> void:
	var t := _landing_age / 0.18
	if t >= 1.0:
		return
	var at := _landing_at-position
	var u := EscapeBoard.CELL
	var ease := 1.0-(1.0-t)*(1.0-t)
	var ink := Color(CLOUD_INK,0.93*(1.0-t*t))
	for side in [-1.0,1.0]:
		var dx: float = u*side
		var p := at+Vector2(dx*(0.36+0.26*ease),-2)
		match _recontact:
			1:
				draw_circle(p,5.5*(1.0-t),ink,true,-1,true)
				draw_circle(p+Vector2(dx*0.12,-5*ease),3.5*(1.0-t),ink,true,-1,true)
			2:
				var start := p+Vector2(0,-1)
				var end := start+Vector2(dx*0.22*(1.0-t),-1)
				draw_line(start,end,ink,3,true)
				draw_circle(end,1.5,ink,true,-1,true)
				draw_circle(start,1.5,ink,true,-1,true)
			3:
				var center := p+Vector2(dx*0.09,-13*ease)
				var r := 8.0*(1.0-t)
				draw_line(center-Vector2.UP*r,center+Vector2.UP*r,ink,3,true)
				draw_line(center-Vector2.RIGHT*r,center+Vector2.RIGHT*r,ink,3,true)


func _draw_landing() -> void:
	if _landing_style != LandingArt.landing_mode or _landing_age >= 0.34:
		return
	if _recontact > 0:
		_draw_recontact()
		return
	var t := _landing_age / 0.34
	var ease: float = 1.0 - pow(1.0 - t, 3)
	var u := EscapeBoard.CELL * (0.72 + 0.28 * _landing_power)
	var at := _landing_at - position
	var white := CLOUD_INK
	white.a = (1.0 - t * t) * 0.95
	if board.motion_polish and _jump_age < _landing_age and _landing_age-_jump_age < 0.18:
		white.a *= 1.0-smoothstep(0,0.05,_jump_age+0.016)
		if white.a <= 0.001:
			return
	for side: int in [-1, 1]:
		var x := side * u
		match _landing_style:
			1:
				var pts := PackedVector2Array()
				for j in 17:
					var a := lerpf(-0.95, 1.25, j / 16.0)
					pts.append(at + Vector2(x * (0.38 + 0.58 * ease) * cos(a), u * 0.115 * sin(a)))
				draw_polyline(pts, white, u * 0.055 * (1 - t), true)
			2:
				for j in 3:
					var pos := at + Vector2(x * (0.32 + ease * (0.27 + j * 0.17)), -u * (0.04 + sin(PI * t) * (0.12 + 0.15 * (j % 2))))
					draw_circle(pos, u * (0.115 + j * 0.018) * (1 - t * t), white, true, -1, true)
			3:
				for j in 2:
					var pos := at + Vector2(x * (0.35 + ease * (0.28 + j * 0.28)), -u * (0.04 + (0.45 - 0.27 * j) * ease - 0.14 * t * t))
					var r := u * (0.16 - j * 0.055) * sin(PI * sqrt(t))
					if r < 0.2:
						continue
					var gold := Color(1, 0.84, 0.26, white.a) if j == 0 else white
					for k in 4:
						var axis := Vector2.from_angle(k * PI * 0.5 + side * t * 0.65)
						draw_colored_polygon(PackedVector2Array([pos + axis * r, pos + axis.orthogonal() * r * 0.29, pos - axis.orthogonal() * r * 0.29]), gold)


func _process(delta: float) -> void:
	_set_local_rim(mine and alive)
	super(delta)
	if not alive:
		if _squeeze != null:
			_squeeze.reset()
		return
	if not board.is_paused and delta > 0:
		if _squeeze == null:
			_squeeze = SqueezeMotion.new()
		_squeeze.press_style = board.pressure_style if mine and on_floor and not board.fever_on() else 0
		_squeeze.recover_style = board.recover_style if mine else 0
		_squeeze.sample(board, position + Vector2(0, SIZE / 2), minf(delta, 0.05))


# Draw in local space; these offline previews do not alter the trajectory.
func _draw_fall(style := LandingArt.fall_mode) -> void:
	if not mine or on_floor or floating or cling_side != 0 or dash_timer > 0 or velocity.y <= 130 or board.fever_on():
		return
	var strength := smoothstep(130.0, 690.0, velocity.y)
	var ink := CLOUD_INK
	ink.a = 0.88 * strength
	var u := float(EscapeBoard.CELL)
	for side: int in [-1, 1]:
		for j in 2:
			var t := fposmod(_sky.time / 17.0 + j * 0.5 + side * 0.09, 1.0)
			var at := Vector2(side * (0.57 + j * 0.105), -0.14 - t * 0.77) * u
			var r := u * sin(PI * t) * strength
			match style:
				1:
					draw_line(at, at + Vector2.DOWN * r * 0.38, ink, 2.6, true)
				2:
					for k: int in [-1,0,1]:
						draw_circle(at + Vector2(k * 0.061, absf(k) * 0.048) * r, r * (0.09 - 0.027 * absf(k)), ink, true, -1, true)
				3:
					if r > 1.0:
						var gold := Color(1,0.85,0.36,ink.a) if j == 0 else ink
						for k in 4:
							var axis := Vector2.from_angle(k * PI * 0.5 + side * t * 0.5)
							draw_colored_polygon(PackedVector2Array([at + axis * r * 0.15, at + axis.orthogonal() * r * 0.04, at - axis.orthogonal() * r * 0.04]), gold)


# A separate canvas item keeps the shot above the body but below the tool.
var _tool: Node2D
var _tool_feet := SIZE * 0.5

func enable_tool_layer() -> void:
	if _tool != null:
		return
	_tool = Node2D.new()
	_tool.z_index = 2
	if mine:
		var rim := ShaderMaterial.new()
		rim.shader = preload("res://core/scripts/play_rim.gdshader")
		_tool.material = rim
	add_child(_tool)
	_tool.draw.connect(_paint_tool)


func _separate_tool() -> bool:
	# In a crowd, keep other cats' idle equipment behind the local player.
	return _tool != null and (mine or (gear_pose.active_id == _held_id() and gear_pose.age < gear_pose.hold + 0.23))


func _draw_held_weapon(half: float, ci: CanvasItem = self) -> void:
	if not _separate_tool():
		super(half, ci)
	else:
		_tool_feet = half


func _tool_basis() -> Transform2D:
	if _rim_picture == null or not _rim_picture.visible:
		return Transform2D.IDENTITY
	# The local cat is drawn at 2x in the rim viewport. Map back to actor space.
	return _rim_picture.transform * Transform2D(0.0, -_rim_picture.texture.get_size() * 0.5) * _rim_art.transform


func _paint_tool() -> void:
	var id := _held_id()
	if not alive or id == "" or visual_width <= 0 or not _separate_tool():
		return
	var basis := _tool_basis()
	# Keep the firing socket and the approved active pose unchanged.
	var kick := _held_kick()
	if (mine or remote) and _tool_clearance > 0:
		var rest := 1.0 - kick
		if gear_pose.active_id == id and gear_pose.age < gear_pose.hold + 0.23:
			rest = smoothstep(gear_pose.hold + 0.12, gear_pose.hold + 0.23, gear_pose.age)
		basis.origin += Vector2(5.5 * facing, -1.5) * _tool_clearance * rest
	if mine and _tool.material != null:
		var xf := gear_pose.pose_transform(id, float(facing) if facing else 1.0,
				visual_width * 247.0 / 194.0, _tool_feet, _gear_drop, kick)
		_tool.material.set_shader_parameter("radius", visual_width * 1.7 / (60.0 * xf.x.length()))
	gear_pose.paint(_tool, id, _held_lv(), float(facing) if facing else 1.0,
			visual_width * 247.0 / 194.0, _tool_feet, _gear_drop, kick, Vector2.ZERO, basis)


func tool_socket() -> Vector2:
	var id := _held_id()
	var xf := gear_pose.pose_transform(id, float(facing) if facing else 1.0,
			visual_width * 247.0 / 194.0, _tool_feet, _gear_drop, _held_kick())
	return transform * (_tool_basis() * gear_pose.socket(id, xf))


func _draw() -> void:
	if _tool != null:
		_tool.queue_redraw()
	if not alive:
		_set_local_rim(false)
		return  # 쓰러진 냥이는 숨고 유령만 오른다(player.gd _ghost_step) — 부활 카운트는 화면 위 팀 줄이 보여 준다
	# Art units are body widths. The original 194 x 247 sprite stands on its feet.
	if board.plunge_style == 3 and _plunge_weight > 0:
		_draw_fall(1)
	elif LandingArt.fall_mode != 0:
		_draw_fall()
	if _run_age < 0.26:
		_draw_step()
	if board.bonk_style == 3 and _bonk_age < 0.15:
		var flash := sin(PI * _bonk_age / 0.15)
		for side in [-1,1]:
			for j in 2:
				var at := Vector2(side*36,-23+j*9)
				draw_line(at,at+Vector2(side*(13-j*4),-6+j*8)*flash,Color(CLOUD_INK,flash),3,true)
	if board.apex_style == 3 and _apex_peak > 0.01:
		for side in [-1,1]:
			var center := Vector2(side*(48-6*_apex_peak),-16 if side == 1 else -4)
			var star := PackedVector2Array()
			for j in 8:
				star.append(center + Vector2.UP.rotated(j*PI/4.0) * (8 if j%2 == 0 else 3) * _apex_peak)
			draw_colored_polygon(star,Color("ffdf77"))
	if board.bump_style == 3 and _bump_age < 0.16:
		var flash := sin(PI * _bump_age / 0.16)
		var origin := Vector2(_bump_dir * 24,-33)
		for j in 3:
			var ray := Vector2.UP.rotated(_bump_dir * (j-1) * 0.68)
			draw_line(origin+ray*5,origin+ray*(5+11*flash),Color(CLOUD_INK,flash),3,true)
	if board.ledge_style == 3 and _ledge_age < 0.18:
		var trail := sin(PI * _ledge_age / 0.18)
		for j in 2:
			var at := Vector2(-_ledge_dir*(34+j*8),-14+j*9)
			draw_line(at,at+Vector2(-_ledge_dir*9,-12)*trail,Color(CLOUD_INK,trail),3,true)
	if board.launch_style == 3 and _launch_age < 0.16:
		var streak := 1.0 - _launch_age / 0.16
		for j in 2:
			var start := Vector2(-_launch_dir*34,-5-j*9)
			draw_line(start,start+Vector2(-_launch_dir*(18-6*j)*streak,0),Color(CLOUD_INK,streak),3,true)
	if board.treats != null and board.treats.on_ice and on_floor and absf(velocity.x)>20:
		_ice_spray(board.treats.slide_age)
	if _pivot_age < 0.17:
		_draw_pivot()
	if board.brake_style == 3 and _brake_age >= 0.04 and _brake_age < 0.20:
		_draw_brake()
	if _jump_age < 0.28:
		_draw_jump()
	if _landing_age < 0.34:
		_draw_landing()
	visual_width = EscapeBoard.CELL * SqueezeMotion.WIDTH_CELLS
	super()
	_wall_dust()
	_draw_wall_jump()
	if not mine and nick != "" and board.cats.size() != 4:
		_draw_tag()


## 동료 머리 위 이름표 (작은 흰 알약).
func _draw_tag() -> void:
	var font: Font = UiKit.font_bold()
	var fs := 22
	var compact: bool = board.get("rules_zoom") > 0.0
	var text := str(seat + 1) if compact else nick
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
	var y := -SIZE / 2.0 - 40.0
	if compact:
		y = SIZE * 0.5 - visual_width * 1.28 - 33.0 - (34.0 if scare > 0.35 else 0.0)
		# Names are compact seat numbers. Near players use separate rows.
		var occupied: Array[Rect2] = []
		for other: Player in board.cats:
			if other.get("mine") or not other.alive:
				continue
			var badge := Rect2(other.position + Vector2(-20, y), Vector2(40, 32))
			for attempt in occupied.size():
				for rect: Rect2 in occupied:
					if badge.intersects(rect):
						badge.position.y = rect.position.y - badge.size.y
			if other == self:
				y = badge.position.y - position.y
				break
			occupied.append(badge)
	var r := Rect2(Vector2(-w / 2.0, y), Vector2(w, 30.0))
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
			if e.size() > 3:
				_bombs.append([Vector2i(x, roundi(float(e[1]) / EscapeBoard.CELL)), float(e[3])])
				continue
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
			int(puff * 255.0), roundi(fmod(_m_hop, TAU) * 100), roundi(cling_t * 1000) if cling_side else 0,
			roundi(dj_ring * 1000), roundi(dj_ring_pos.x), roundi(dj_ring_pos.y), roundi(_kick_age * 1000), _kick_side,
			roundi(_kick_at.x) if _kick_age < 0.24 else 0, roundi(_kick_at.y) if _kick_age < 0.24 else 0, _jump_seq]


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
	# Optional visual phase after the legacy six physics fields.
	if not cling_side:
		cling_t = 0.0
	if a.size() >= 16:
		_m_hop = float(a[6]) * 0.01
		cling_t = maxf(0.0, float(a[7]) * 0.001) if cling_side else 0.0
		# A delayed frame can drain several snapshots at once. Remember
		# the jump until this client has played its short takeoff pose.
		var next_jump := int(a[15])
		if on_floor or cling_side:
			dj_ring = 0.0
		elif next_jump != _jump_seq and _net_vel.y < 0:
			dj_ring = clampf(float(a[8]) * 0.001, 0.15, DJ_RING_TIME)
		_jump_seq = next_jump
		if dj_ring > 0.0:
			dj_ring_pos = Vector2(float(a[9]), float(a[10]))
		_kick_age = clampf(float(a[11]) * 0.001, 0.0, 1.0)
		_kick_side = clampi(int(a[12]), -1, 1)
		_kick_at = Vector2(float(a[13]), float(a[14]))


func _remote_step(delta: float) -> void:
	_net_age += delta
	if alive and _net_has:
		if cling_side:
			cling_t += delta
		var want := _net_pos + _net_vel * minf(_net_age, NET_EXTRAP)
		position = position.lerp(want, clampf(delta * 14.0, 0.0, 1.0))
		velocity = _net_vel
	puppet_step(delta, false)
	_blink()
