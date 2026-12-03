extends Control
## 터치 조작판 (시제품) — 조작 방식(`GameState.TOUCH_*`) 네 가지를 맡는다. 튕기기·톡 판정은
## 모두 같은 코드와 값을 쓰고, 이동을 정하는 법(`_steer_*`)과 톡의 뜻만 다르다.
##   PAD     2안: ◀▶ 패드 자리만 판이다. 누른 쪽으로 이동, 엄지를 위로 쓸면 점프.
##   COLUMN  3안: 덱 가로 폭 = 우물 10칸. 손가락이 가리키는 칸으로 달려가 멈춘다.
##   HALVES  4안: 덱 왼쪽/오른쪽 반을 누르고 있으면 그쪽으로, 짧은 톡 = 점프.
##   GESTURE 1안: 덱 전체가 판. 손가락이 닿은 자리가 기준점(플로팅)이고 하나로 전부 한다:
##   좌우로 밀기 = 이동 · 위로 튕기기 = 점프(떼지 않고 또 튕기면 또 점프) ·
##   아래로 튕기기 = 낙하(떼지 않고 머물면 누르고 있기) · 톡 = 회전 · 옆으로 휙 = 대시.
## 판정만 하고 게임은 모른다 — 기존 액션을 InputEventAction으로 흘려보낼 뿐이라
## player.gd·escape_board.gd의 물리와 규칙(벽 점프·풍선 점프·하드드롭)은 그대로다.
## 켜고 끄는 것은 `GameState.touch_scheme`(설정 > 조작 방식), 자리는 main.gd가 잡는다.

## 제스처 하나가 판정될 때마다 — "jump" "soft_drop" "rotate_cw" "dash" (테스트·표시용).
signal fired(action: String, dir: int)

## GameState.TOUCH_* 와 같은 값 (0 = 기본 버튼은 이 판을 쓰지 않는다).
const GESTURE := 1
const PAD := 2
const COLUMN := 3
const HALVES := 4

const UiKit := preload("res://core/scripts/ui_kit.gd")

const MOVE := {-1: "move_left", 1: "move_right"}
const FLASH_TIME := 0.3
const MIN_DT := 1.0 / 120.0
const MOUSE := -100  # 마우스 왼쪽 버튼이 차지하는 손가락 번호 (PC에서 미리 해 보기)

@export_group("이동")
## 기준점에서 이만큼 옆으로 밀면 이동을 누른다 (px)
@export var deadzone := 24.0
## 한 번 들어간 방향은 붙잡아 둔다(래치) — 그 방향으로 가장 멀리 간 자리에서 이만큼
## 되돌아와야 멈춘다. 거기서 deadzone만큼 더 가면 반대 방향이다 (px)
@export var reverse_distance := 32.0
## 튕기기처럼 빠르고 선 움직임의 옆 흐름은 이동으로 치지 않지만, 그렇더라도 실제로
## 옆으로 이만큼 갔으면 무조건 이동이다 (px)
@export var move_commit := 56.0
## 이 각도 이상 선 움직임의 옆 흐름은 래치를 풀지 않는다 (도)
@export_range(40.0, 80.0) var arc_angle := 55.0
## 멈춰 있을 때 옆 흐름을 무시하려면 세로로 이만큼은 빨라야 한다 (px/s)
@export var arc_speed := 350.0
## 기준점 표시 원의 반지름 (그림만)
@export var ring_radius := 90.0

@export_group("튕기기 (점프 · 낙하)")
## 이 시간 안의 움직임만 본다 (초)
@export var flick_window := 0.12
## 위로 이만큼 (px)
@export var jump_distance := 70.0
## 위로 이 속도 이상 (px/s)
@export var jump_speed := 700.0
## 아래로 이만큼 (px) — 잘못 놓으면 손해가 커서 점프보다 길다
@export var drop_distance := 90.0
## 아래로 이 속도 이상 (px/s)
@export var drop_speed := 800.0
## 수평에서 이 각도 이상 서 있어야 튕기기다 (도)
@export_range(10.0, 80.0) var flick_angle := 40.0
## 튕긴 뒤 이만큼 되돌아오면 다음 튕기기를 받는다 (px)
@export var rearm_distance := 12.0
## 되돌아오지 않아도 이 시간 동안 멈칫하면 다음 튕기기를 받는다 (초)
@export var rearm_pause := 0.1
## 튕긴 뒤 손가락이 제자리로 돌아오는 움직임을 반대 튕기기로 보지 않는 시간 (초).
## 이 동안은 튕기기를 시작한 자리를 지나쳐야만 반대 방향으로 친다.
@export var return_guard := 0.35
## 아래로 튕긴 뒤 떼지 않으면 낙하를 계속 누른다 (빠른 낙하)
@export var drop_hold := true
## 누르고 있다가 이만큼 위로 돌아오면 놓는다 (px)
@export var drop_hold_release := 40.0

@export_group("대시")
## 옆으로 휙 = 대시 (끄면 같은 쪽 두 번 밀기만 남는다)
@export var dash_flick := true
## 튕기기 시간 안에 옆으로 이만큼 (px)
@export var dash_distance := 130.0
## 옆으로 이 속도 이상 (px/s)
@export var dash_speed := 1600.0
## 수평에서 이 각도 안쪽 (도)
@export_range(5.0, 60.0) var dash_angle := 25.0

@export_group("2안 패드 위로 밀기")
## 패드 윗선을 이만큼 넘으면 천천히 밀어도 점프 한 번 (px). 다시 안으로 내려오면 또 받는다
@export var pad_over := 20.0
## 좌우가 갈리는 가운데 선의 여유 — 이만큼 넘어가야 방향이 바뀐다 (px)
@export var pad_center_slack := 12.0

@export_group("3안 손가락 위치 = 칸")
@export var column_count := 10
## 눈금의 양옆 여백 (px)
@export var column_margin := 40.0
## 목표 칸 한가운데에서 이 안이면 멈춘다 (칸)
@export var column_stop := 0.16
## 멈춘 뒤에는 이만큼 벗어나야 다시 움직인다 — 칸 경계 떨림 방지 (칸)
@export var column_start := 0.32
## 톡이 아닌 것으로 보고 목표 칸을 잡기까지 (초)
@export var column_delay := 0.12
## 짧게 옆으로 휙 긋고 떼면 대시 (거리·속도·각도는 대시 묶음 값)
@export var column_dash := true

@export_group("4안 좌우 반쪽")
## 누르고 이만큼 지나야 이동한다 — 톡 점프와 가르는 뜸 (초)
@export var halves_delay := 0.1
## 가운데 선의 여유 (px)
@export var halves_slack := 24.0
## 톡 점프 뒤 톡한 쪽으로 이동을 눌러 두는 시간 (초). 0 = 제자리 점프
@export var halves_hop := 0.0
## 꾹 누르다 뗀 뒤 이 안에 같은 쪽을 다시 누르고 있으면 대시 (초). 0 = 끔
@export var halves_dash_gap := 0.18

@export_group("톡")
## 이 안에 떼야 톡이다 (초)
@export var tap_time := 0.2
## 닿은 자리에서 이만큼까지 움직여도 톡이다 (px)
@export var tap_move := 16.0

@export_group("공통")
## 한 번 누른 액션을 붙잡고 있는 최소 시간 — 게임이 못 보고 지나가지 않게 (초)
@export var press_time := 0.05

## 어느 조작 방식인가 (GESTURE · PAD · COLUMN · HALVES).
var mode := GESTURE:
	set(v):
		if v != mode:
			release_all()
		mode = v
		queue_redraw()
## COLUMN: 냥이가 지금 선 가로 자리를 칸 단위(0~10)로 돌려준다. main.gd가 건다.
var cat_x: Callable
## 이동을 누르기 직전에 부른다 — COLUMN·HALVES는 짧게 눌렀다 떼는 일이 잦아, 냥이의
## 더블탭 대시 기록을 지워 엉뚱한 대시가 나가지 않게 한다. main.gd가 건다.
var calm: Callable
## 간편 규칙: 아래로 튕기기(낙하)와 대시 손짓을 받지 않는다.
## 턴 규칙 (차례마다 손짓의 뜻·안내가 바뀐다 — block_phase).
var turn := false:
	set(v):
		turn = v
		queue_redraw()
## 턴 규칙의 블록 차례인가 (main.gd가 차례가 바뀔 때마다 넣는다) — 4안 톡이 점프 대신 회전,
## 안내 카드는 차례에 맞는 것만.
var block_phase := false:
	set(v):
		block_phase = v
		queue_redraw()
var simple := false:
	set(v):
		simple = v
		queue_redraw()
## PAD: 이 판이 그리지 않고 ◀▶ 패드가 눌린 쪽을 대신 그린다.
var pad_view: Control
## 지금 입력을 받아도 되는가 (일시정지 · 결과창이면 거짓). main.gd가 건다.
var gate: Callable
## 덱 위에 얹힌 다른 버튼 — 그 위에서 시작한 손가락은 받지 않는다.
var blockers: Array[Control] = []
var show_hint := false:
	set(v):
		show_hint = v
		queue_redraw()
## 테스트가 시간을 직접 넣는다 (음수 = 실제 시간).
var test_now := -1.0

var _fingers: Dictionary = {}  # 터치 index → Finger
var _main := -1  # 이동을 맡은 손가락 (먼저 닿은 것)
var _dir := 0
var _drop_finger := -1  # 아래로 튕긴 채 낙하를 누르고 있는 손가락
var _drop_low := 0.0
var _down: Dictionary = {}  # 눌린 액션 → 누른 뒤 지난 시간
var _pending: Dictionary = {}  # 최소 시간을 채우면 놓을 액션
var _flash := ""
var _flash_dir := 0
var _flash_t := 0.0
var _flash_at := Vector2.ZERO
var _hint_a := 1.0
var _was_open := true
var _target := -1  # COLUMN: 손가락이 가리키는 칸 (-1 = 없음)
var _hop_t := 0.0  # HALVES: 톡 점프 뒤 남은 이동
var _last_side := 0  # HALVES: 마지막으로 꾹 눌렀던 쪽과 뗀 시각
var _last_side_t := -1e9


class Finger:
	var start := Vector2.ZERO
	var start_t := 0.0
	var pos := Vector2.ZERO
	var anchor := Vector2.ZERO
	var ext := 0.0  # 래치된 방향으로 가장 멀리 간 x (호를 그린 몫은 뺀다)
	var raw := 0.0  # 호를 빼지 않은 기준 x (멈춰 있을 때 = 시작 자리, 래치 중 = 가장 먼 자리)
	var comp := 0.0  # 튕기는 동안 호를 그리며 옆으로 흐른 몫 (PAD·COLUMN·HALVES)
	var steep_t := -1e9
	var over := false  # PAD: 패드 윗선을 넘어가 있다
	var far := 0.0  # 닿은 자리에서 가장 멀어졌던 거리
	var acted := false  # 이미 튕기기를 했다 (뗄 때 톡이 아니다)
	var samples: Array[Vector3] = []  # (x, y, 시각)
	var v_lock := 0  # 방금 튕긴 세로 방향 — 다음 튕기기를 받을 때까지 잠근다
	var v_peak := 0.0
	var v_mark := 0.0
	var v_mark_t := 0.0
	var guard_dir := 0
	var guard_y := 0.0
	var guard_until := 0.0
	var h_lock := 0
	var h_mark := 0.0
	var h_mark_t := 0.0
	var h_until := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _now() -> float:
	return test_now if test_now >= 0.0 else Time.get_ticks_usec() / 1000000.0


func _open() -> bool:
	return is_visible_in_tree() and (not gate.is_valid() or bool(gate.call()))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not t.canceled:
			if is_visible_in_tree() and _hit(t.position):
				_begin(t.index, t.position)
		elif _fingers.has(t.index):
			_end(t.index, t.position, t.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse(event as InputEventMouse)


## PC에서는 마우스 왼쪽 버튼이 손가락 하나다. 폰의 터치는 마우스 이벤트로도 한 번 더 오지만
## (emulate_mouse_from_touch, DEVICE_ID_EMULATION) 위에서 걸러서 두 번 먹지 않는다.
func _mouse(event: InputEventMouse) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if is_visible_in_tree() and _hit(mb.position):
				_begin(MOUSE, mb.position)
		elif _fingers.has(MOUSE):
			_end(MOUSE, mb.position)
	elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag(MOUSE, event.position)
	elif _fingers.has(MOUSE):
		_end(MOUSE, event.position, true)  # 창 밖에서 뗀 것을 놓쳤다


func _drag(index: int, p: Vector2) -> void:
	if not is_visible_in_tree():
		return
	if _fingers.has(index):
		_move(index, p)
	elif _hit(p):
		# 덱 바로 위(우물)에서 시작해 미끄러져 들어온 손가락도 받는다 (톡은 아니다).
		_begin(index, p)
		(_fingers[index] as Finger).acted = true


func _hit(p: Vector2) -> bool:
	# 아래로는 화면 끝(홈 바 여백)까지 받는다 — 엄지가 낮게 놓여도 이동이 끊기지 않게.
	if not get_global_rect().grow_individual(0.0, 0.0, 0.0, 400.0).has_point(p):
		return false
	for c: Control in blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return false
	return true


func _begin(index: int, p: Vector2) -> void:
	var f := Finger.new()
	f.start = p
	f.pos = p
	f.anchor = p
	f.raw = p.x
	f.acted = not _open()  # 일시정지 중에 댄 손가락은 톡이 아니다
	f.start_t = _now()
	f.samples.append(Vector3(p.x, p.y, f.start_t))
	_fingers[index] = f
	if _main == -1 or mode == PAD:
		_main = index
	if mode == PAD and _open():
		_steer(index, f)
	queue_redraw()


func _move(index: int, p: Vector2) -> void:
	var f: Finger = _fingers[index]
	var t := _now()
	var step := p - f.pos
	f.pos = p
	f.far = maxf(f.far, p.distance_to(f.start))
	_push_sample(f, p, t)
	_rearm(f, t)
	# 세로로 튕기는 동안 엄지가 호를 그리며 옆으로 흐르는 몫은 이동으로 치지 않는다 —
	# 기준점을 같이 옮겨 튕기기 전의 방향(또는 멈춤)을 지킨다. 멈춰 있을 때는 정말 튕기는
	# 속도일 때만이다: 비스듬히 천천히 민 것까지 빼면 밀고 있는데 안 움직인다.
	var seg := p - Vector2(f.samples[0].x, f.samples[0].y)
	var seg_t := maxf(t - f.samples[0].z, MIN_DT)
	if absf(seg.y) >= tap_move and _steep(seg, arc_angle) \
			and ((index == _main and _dir != 0) or absf(seg.y) / seg_t >= arc_speed):
		f.anchor.x += step.x
		f.ext += step.x
		f.steep_t = t
		if absf(seg.y) / seg_t >= arc_speed:
			f.comp += step.x
	if not _open():
		f.acted = true
		_reset_samples(f, t)
	else:
		_flick_vertical(index, f, p, t)
		_check_drop_hold(index, p)
		_flick_dash(index, f, p, t)
		_steer(index, f)
	f.anchor.y = clampf(f.anchor.y, p.y - ring_radius, p.y + ring_radius)
	queue_redraw()


func _end(index: int, p: Vector2, canceled := false) -> void:
	var f: Finger = _fingers[index]
	if not canceled and _open():
		if not p.is_equal_approx(f.pos):
			_move(index, p)  # 마지막 조각까지 본다 (프레임이 낮으면 뗀 자리에 다 들어 있다)
		_lift(f)
	_fingers.erase(index)
	if _drop_finger == index:
		_drop_release()
	if _main == index:
		if mode == HALVES and _dir != 0:
			_last_side = _dir
			_last_side_t = _now()
		if _hop_t <= 0.0:
			_set_dir(0)
		_main = -1
		_target = -1
		for i: int in _fingers:  # 남은 손가락이 이동을 이어받는다 (지금 자리부터)
			_main = i
			_settle(_fingers[i])
			break
	queue_redraw()


## 손가락을 떼는 순간: 톡이면 회전(HALVES는 점프), COLUMN은 짧게 긋고 떼면 대시.
func _lift(f: Finger) -> void:
	var held := _now() - f.start_t
	if f.acted or held > tap_time:
		return
	if f.far <= tap_move:
		if mode == HALVES and turn and block_phase:
			_fire("rotate_cw", 0, f.start)  # 턴 규칙 블록 차례: 톡 = 회전
		elif mode == HALVES:
			_fire("jump", 0, f.start)
			if halves_hop > 0.0 and _dir == 0:
				_set_dir(_side(f.start.x))
				_hop_t = halves_hop
		elif mode != PAD:
			_fire("rotate_cw", 0, f.start)
	elif mode == COLUMN and column_dash and not simple:
		var v := f.pos - f.start
		if absf(v.x) >= dash_distance and not _steep(v, dash_angle) \
				and absf(v.x) / maxf(held, MIN_DT) >= dash_speed * 0.6:
			var dir := int(signf(v.x))
			_set_dir(dir)
			_fire("dash", dir, f.pos)


# --- 판정 ----------------------------------------------------------------------


## 튕기기 창 안의 자취. 창보다 오래된 것은 마지막 하나만 창의 시작 시각으로 당겨 남긴다
## (가만히 있던 손가락이 갑자기 튕겨도 출발점을 안다).
func _push_sample(f: Finger, p: Vector2, t: float) -> void:
	f.samples.append(Vector3(p.x, p.y, t))
	var from := t - flick_window
	while f.samples.size() >= 2 and f.samples[1].z <= from:
		f.samples.pop_front()
	if f.samples[0].z < from:
		f.samples[0] = Vector3(f.samples[0].x, f.samples[0].y, from)


## 수평에서 deg도 이상 서 있는 움직임인가.
func _steep(v: Vector2, deg: float) -> bool:
	return absf(v.y) >= absf(v.x) * tan(deg_to_rad(deg))


## 튕긴 뒤 다음 튕기기를 받을 준비: 되돌아오거나, 잠깐 멈칫하면 풀린다.
## 한 번 길게 튕긴 것이 두 번으로 세지지 않게 하는 자물쇠다.
func _rearm(f: Finger, t: float) -> void:
	if f.v_lock != 0:
		var y := f.pos.y * f.v_lock  # 튕긴 방향이 커지는 쪽
		f.v_peak = maxf(f.v_peak, y)
		if f.v_peak - f.v_mark >= rearm_distance:
			f.v_mark = f.v_peak
			f.v_mark_t = t
		if y <= f.v_peak - rearm_distance or t - f.v_mark_t >= rearm_pause:
			f.v_lock = 0
			f.guard_until = t + return_guard
			_reset_samples(f, t)
	if f.h_lock != 0:
		if absf(f.pos.x - f.h_mark) >= rearm_distance:
			f.h_mark = f.pos.x
			f.h_mark_t = t
		elif t - f.h_mark_t >= rearm_pause and t >= f.h_until:
			f.h_lock = 0
			_reset_samples(f, t)


func _reset_samples(f: Finger, t: float) -> void:
	f.samples.clear()
	f.samples.append(Vector3(f.pos.x, f.pos.y, t))


func _flick_vertical(index: int, f: Finger, p: Vector2, t: float) -> void:
	if f.v_lock != 0:
		return
	for dir: int in [-1, 1]:
		if dir == 1 and (mode == PAD or mode == HALVES or simple):
			continue  # 낙하 버튼이 따로 있다
		var need := jump_distance if dir == -1 else drop_distance
		var speed := jump_speed if dir == -1 else drop_speed
		# 창 안에서 반대쪽으로 가장 멀었던 자리가 이 튕기기의 출발점이다.
		var base := f.samples[0]
		for s: Vector3 in f.samples:
			if (s.y - base.y) * dir <= 0.0:
				base = s
		var v := p - Vector2(base.x, base.y)
		var d := v.y * dir
		if d < need or d / maxf(t - base.z, MIN_DT) < speed or not _steep(v, flick_angle):
			continue
		if f.guard_dir == -dir and t < f.guard_until and (p.y - f.guard_y) * dir < need:
			continue  # 방금 반대로 튕긴 손가락이 제자리로 돌아오는 중
		f.v_lock = dir
		f.v_peak = p.y * dir
		f.v_mark = f.v_peak
		f.v_mark_t = t
		f.guard_dir = dir
		f.guard_y = base.y
		f.guard_until = t + return_guard
		f.acted = true
		f.anchor.y = p.y
		_reset_samples(f, t)
		if dir == -1:
			_drop_release()
			_fire("jump", 0, p)
		else:
			_fire("soft_drop", 0, p)
			if drop_hold:
				_pending.erase("soft_drop")
				_drop_finger = index
				_drop_low = p.y
		return


func _check_drop_hold(index: int, p: Vector2) -> void:
	if _drop_finger != index:
		return
	_drop_low = maxf(_drop_low, p.y)
	if p.y < _drop_low - drop_hold_release:
		_drop_release()


func _drop_release() -> void:
	if _drop_finger != -1:
		_drop_finger = -1
		_release("soft_drop")


func _flick_dash(index: int, f: Finger, p: Vector2, t: float) -> void:
	if not dash_flick or simple or mode != GESTURE or index != _main or f.h_lock != 0:
		return
	for dir: int in [-1, 1]:
		var base := f.samples[0]
		for s: Vector3 in f.samples:
			if (s.x - base.x) * dir <= 0.0:
				base = s
		var v := p - Vector2(base.x, base.y)
		var d := v.x * dir
		if d < dash_distance or d / maxf(t - base.z, MIN_DT) < dash_speed \
				or _steep(v, dash_angle):
			continue
		f.h_lock = dir
		f.h_mark = p.x
		f.h_mark_t = t
		f.h_until = t + return_guard
		f.acted = true
		# 대시는 누르고 있는 쪽으로 나가므로 방향부터 확실히 잡는다.
		_latch(f, dir)
		_fire("dash", dir, p)
		return


func _steer(index: int, f: Finger) -> void:
	match mode:
		PAD:
			_steer_pad(index, f)
		COLUMN:
			_steer_column(f)
		HALVES:
			_steer_halves()
		_:
			_steer_free(index, f)


## 튕기는 동안 흐른 몫을 뺀 손가락의 가로 자리.
func _eff_x(f: Finger) -> float:
	return f.pos.x - f.comp


func _side(x: float) -> int:
	return -1 if x < get_global_rect().get_center().x else 1


## 2안: 패드의 어느 반쪽을 누르고 있는가. 윗선을 넘으면 천천히 밀어도 점프 한 번.
func _steer_pad(index: int, f: Finger) -> void:
	if index == _main:
		var off := _eff_x(f) - get_global_rect().get_center().x
		if _dir == 0 or absf(off) > pad_center_slack:
			_set_dir(-1 if off < 0.0 else 1)
	var top := global_position.y
	if not f.over and f.pos.y < top - pad_over:
		f.over = true
		# 이 올림에서 이미 튕겨 점프했으면(잠겨 있다) 한 번 더 치지 않는다.
		if f.v_lock != -1 and not (f.guard_dir == -1 and _now() < f.guard_until):
			f.acted = true
			_fire("jump", 0, f.pos)
	elif f.over and f.pos.y > top:
		f.over = false


## 3안: 손가락이 가리키는 칸의 한가운데로 달려가 멈춘다. 매 프레임 부른다.
func _steer_column(f: Finger) -> void:
	if f.far <= tap_move and _now() - f.start_t < column_delay:
		return  # 톡일 수 있다 — 아직 목표를 잡지 않는다
	var left := global_position.x + column_margin
	var w := (size.x - column_margin * 2.0) / column_count
	_target = clampi(floori((_eff_x(f) - left) / w), 0, column_count - 1)
	if not cat_x.is_valid():
		return
	var diff := _target + 0.5 - float(cat_x.call())
	var dir := int(signf(diff))
	if _dir != 0:
		if dir != _dir or absf(diff) <= column_stop:
			_set_dir(0)
	elif absf(diff) >= column_start:
		_set_dir(dir)


## 4안: 가장 나중에 누르고 있는 손가락의 쪽으로 간다 (톡은 손대지 않는다).
func _steer_halves() -> void:
	var t := _now()
	var best: Finger = null
	for i: int in _fingers:
		var f: Finger = _fingers[i]
		if t - f.start_t >= halves_delay and (best == null or f.start_t >= best.start_t):
			best = f
			_main = i
	if best == null:
		return
	_hop_t = 0.0
	var off := _eff_x(best) - get_global_rect().get_center().x
	if _dir != 0 and absf(off) <= halves_slack:
		return
	var dir := -1 if off < 0.0 else 1
	if dir == _dir:
		return
	var again := not simple and _dir == 0 and dir == _last_side \
			and best.start_t - _last_side_t <= halves_dash_gap
	_set_dir(dir)
	if again and halves_dash_gap > 0.0:
		_last_side_t = -1e9
		_fire("dash", dir, best.pos)


## 1안: 닿은 자리가 기준점, 방향은 래치.
func _steer_free(index: int, f: Finger) -> void:
	var x := f.pos.x
	if index != _main:
		# 다른 손가락이 덱에 그냥 닿아 있을 뿐이면, 실제로 미는 손가락이 이동을 가져간다.
		if _dir != 0 or absf(x - f.raw) < deadzone:
			return
		_main = index
	if _dir != 0:
		if (x - f.ext) * _dir > 0.0:
			f.ext = x
		if (x - f.raw) * _dir > 0.0:
			f.raw = x
		var back := (f.ext - x) * _dir
		var raw_back := (f.raw - x) * _dir
		if back < reverse_distance and raw_back < reverse_distance + move_commit:
			f.anchor.x = f.ext - _dir * reverse_distance  # 표시: 여기까지 되돌리면 멈춘다
			return
		_set_dir(0)
		# 멈춘 자리가 새 기준 — 한 번에 많이 되돌렸으면 바로 반대 방향까지 이어진다.
		if back - reverse_distance >= deadzone:
			_latch(f, int(signf(x - f.ext)))
		else:
			_settle(f)
		return
	var dx := x - f.anchor.x
	var raw_dx := x - f.raw
	if absf(dx) >= deadzone:
		_latch(f, int(signf(dx)))
	elif absf(raw_dx) >= move_commit:
		_latch(f, int(signf(raw_dx)))


## 지금 자리를 새 기준점으로.
func _settle(f: Finger) -> void:
	f.anchor = f.pos
	f.raw = f.pos.x


func _latch(f: Finger, dir: int) -> void:
	f.ext = f.pos.x
	f.raw = f.pos.x
	f.anchor.x = f.pos.x - dir * reverse_distance
	_set_dir(dir)


# --- 액션 ----------------------------------------------------------------------


func _set_dir(dir: int) -> void:
	if dir == _dir:
		return
	if _dir != 0:
		_release(MOVE[_dir], mode == COLUMN)  # 칸에 맞춰 서려면 바로 놓는다
	_dir = dir
	if pad_view != null:
		pad_view.forced_dir = dir
	if dir != 0 and _open():
		if _down.has(MOVE[-dir]):
			_send_release(MOVE[-dir])  # 반대쪽은 최소 시간을 기다리지 않고 바로 놓는다
		if (mode == COLUMN or mode == HALVES) and calm.is_valid():
			calm.call(dir)
		_press(MOVE[dir])


## 눌렀다 바로 떼는 액션 한 번.
func _fire(action: String, dir: int, at: Vector2) -> void:
	_press(action)
	_release(action)
	_flash = action
	_flash_dir = dir
	_flash_t = FLASH_TIME
	_flash_at = at
	fired.emit(action, dir)


func _press(action: String) -> void:
	if _down.has(action):
		_send_release(action)
	_pending.erase(action)
	_down[action] = 0.0
	_send(action, true)


func _release(action: String, at_once := false) -> void:
	if not _down.has(action):
		return
	if not at_once and float(_down[action]) < press_time:
		_pending[action] = true
	else:
		_send_release(action)


func _send_release(action: String) -> void:
	_down.erase(action)
	_pending.erase(action)
	_send(action, false)


func _send(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func release_all() -> void:
	_fingers.clear()
	_main = -1
	_dir = 0
	_drop_finger = -1
	_target = -1
	_hop_t = 0.0
	if pad_view != null:
		pad_view.forced_dir = 0
	for a: String in _down.keys():
		_send_release(a)
	queue_redraw()


func _process(delta: float) -> void:
	var open := _open()
	if not open and _was_open:
		# 막히는 동안 액션만 놓고 손가락은 기억한다 — 다시 열리면 밀던 방향을 이어 간다.
		for a: String in _down.keys():
			_send_release(a)
		_drop_finger = -1
	elif open and not _was_open and _dir != 0:
		_press(MOVE[_dir])
	_was_open = open
	for a: String in _down.keys():
		_down[a] = float(_down[a]) + delta
		if _pending.has(a) and float(_down[a]) >= press_time:
			_send_release(a)
	var t := _now()
	for f: Finger in _fingers.values():
		_rearm(f, t)
		if t - f.steep_t > return_guard:
			f.comp = move_toward(f.comp, 0.0, 300.0 * delta)
	if open and _main != -1:
		if mode == COLUMN:
			_steer_column(_fingers[_main])
			queue_redraw()
		elif mode == HALVES:
			_steer_halves()
	if _hop_t > 0.0:
		_hop_t -= delta
		if _hop_t <= 0.0 and _main == -1:
			_set_dir(0)
	var want := 0.3 if not _fingers.is_empty() else 1.0
	if _hint_a != want or _flash_t > 0.0:
		_hint_a = move_toward(_hint_a, want, delta * 4.0)
		_flash_t = maxf(_flash_t - delta, 0.0)
		queue_redraw()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, \
				NOTIFICATION_EXIT_TREE:
			release_all()
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				release_all()


# --- 그리기 --------------------------------------------------------------------


func _draw() -> void:
	match mode:
		PAD:
			pass  # 패드는 touch_pad.gd가 그린다
		COLUMN:
			_draw_columns()
		HALVES:
			_draw_halves()
	if show_hint:
		_draw_hint()
	elif mode == GESTURE:
		# 안내가 끝난 뒤에는 판 한가운데 옅은 표시만 남긴다.
		var c := size / 2.0
		var col := Color(1, 1, 1, 0.28 * _hint_a)
		draw_arc(c, 64.0, 0.0, TAU, 48, col, 5.0, true)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_tri(c + d * 92.0, d, 20.0, col)
	if _main != -1 and mode == GESTURE:
		var f: Finger = _fingers[_main]
		var o := f.anchor - global_position
		var p := f.pos - global_position
		draw_circle(o, ring_radius, Color(1, 1, 1, 0.16))
		draw_arc(o, ring_radius, 0.0, TAU, 48, Color(UiKit.INK, 0.35), 4.0, true)
		draw_circle(o, deadzone, Color(1, 1, 1, 0.3))
		for dir: int in [-1, 1]:
			_tri(o + Vector2(dir * (ring_radius + 30.0), 0.0), Vector2(dir, 0.0), 22.0,
					UiKit.ORANGE if _dir == dir else Color(1, 1, 1, 0.55))
		draw_line(o, p, Color(UiKit.INK, 0.3), 6.0, true)
		draw_circle(p, 46.0, UiKit.INK)
		draw_circle(p, 41.0, UiKit.ORANGE if _dir != 0 else UiKit.WHITE)
	if _flash_t > 0.0:
		var k := _flash_t / FLASH_TIME
		var at := _flash_at - global_position + Vector2(0.0, -160.0 - (1.0 - k) * 30.0)
		at.x = clampf(at.x, 70.0, size.x - 70.0)
		draw_circle(at, 50.0, Color(UiKit.INK, k))
		draw_circle(at, 45.0, Color(UiKit.WHITE, k))
		_icon(_flash, _flash_dir, at, 24.0, Color(UiKit.INK, k))


## 3안: 우물 10칸 눈금 — 목표 칸은 주황, 냥이가 선 칸은 흰 점.
func _draw_columns() -> void:
	var w := (size.x - column_margin * 2.0) / column_count
	var y0 := 24.0
	var h := size.y - 48.0
	for i in column_count:
		var r := Rect2(column_margin + i * w + 4.0, y0, w - 8.0, h)
		var on := i == _target
		UiKit.round_rect(self, r, Color(UiKit.ORANGE, 0.75) if on \
				else Color(1, 1, 1, 0.16 if i % 2 == 0 else 0.1), 18)
	if cat_x.is_valid():
		var cx := column_margin + clampf(float(cat_x.call()), 0.0, column_count) * w
		_tri(Vector2(cx, y0 + 30.0), Vector2.UP, 20.0, UiKit.WHITE)
	if _main != -1:
		var p := (_fingers[_main] as Finger).pos - global_position
		draw_circle(p, 46.0, UiKit.INK)
		draw_circle(p, 41.0, UiKit.WHITE)


## 4안: 덱을 두 쪽으로 가르고 누른 쪽을 물들인다.
func _draw_halves() -> void:
	var half := size.x / 2.0
	for dir: int in [-1, 1]:
		var r := Rect2(16.0 if dir == -1 else half + 8.0, 170.0, half - 24.0, size.y - 190.0)
		UiKit.round_rect(self, r, Color(UiKit.ORANGE, 0.7) if _dir == dir \
				else Color(1, 1, 1, 0.16), 28)
		if not show_hint:
			_tri(r.get_center(), Vector2(dir, 0.0), 54.0,
					UiKit.INK if _dir == dir else Color(1, 1, 1, 0.55))


const HINT_MOVE := ["move", "TOUCH_G_MOVE"]
const HINT_JUMP := ["jump", "TOUCH_G_JUMP"]
const HINT_ROTATE := ["rotate_cw", "TOUCH_G_ROTATE"]
const HINT_DROP := ["soft_drop", "TOUCH_G_DROP"]
const HINTS := {
	GESTURE: [HINT_MOVE, HINT_JUMP, HINT_ROTATE, HINT_DROP],
	PAD: [["jump", "TOUCH_G_PAD_JUMP"]],
	COLUMN: [["move", "TOUCH_G_COLUMN"], HINT_JUMP, HINT_ROTATE, HINT_DROP],
	HALVES: [["move", "TOUCH_G_HOLD"], ["tap", "TOUCH_G_TAP_JUMP"], ["jump", "TOUCH_G_RUN_JUMP"]],
}


func _draw_hint() -> void:
	var cards: Array = HINTS[mode]
	if simple:
		cards = cards.filter(func(c: Array) -> bool: return c[0] != "soft_drop")
	if turn:
		# 차례에 맞는 안내만: 블록 차례엔 점프가, 냥이 차례엔 회전이 없다.
		var out: Array = []
		for c: Array in cards:
			var k := str(c[1])
			if block_phase and k in ["TOUCH_G_JUMP", "TOUCH_G_PAD_JUMP", "TOUCH_G_RUN_JUMP"]:
				continue
			if block_phase and k == "TOUCH_G_TAP_JUMP":
				out.append(["rotate_cw", "TOUCH_G_ROTATE"])
				continue
			if not block_phase and c[0] == "rotate_cw":
				continue
			out.append(c)
		cards = out
		if cards.is_empty():
			return
	var font := UiKit.font_bold()
	if mode == PAD:
		# 패드 바로 위에 한 줄짜리 알약 하나.
		var pill := Rect2(0.0, -96.0, size.x, 84.0)
		UiKit.round_rect(self, pill, Color(1, 1, 1, 0.86 * _hint_a), 20)
		_icon("jump", 0, pill.position + Vector2(58.0, 42.0), 24.0, Color(UiKit.INK, _hint_a))
		UiKit.text(self, tr(str(cards[0][1])), pill.position + Vector2(100.0, 53.0), 30,
				Color(UiKit.INK, _hint_a), true, 0, size.x - 120.0)
		return
	var gap := 16.0
	var n := cards.size()
	var w := (size.x - 80.0 - gap * (n - 1)) / n
	var h := 190.0
	var y := (size.y - h) / 2.0 + (70.0 if mode == HALVES else 10.0)
	for i in n:
		var r := Rect2(40.0 + i * (w + gap), y, w, h)
		UiKit.round_rect(self, r, Color(1, 1, 1, 0.86 * _hint_a), 20)
		var c := Vector2(r.get_center().x, r.position.y + 78.0)
		_icon(str(cards[i][0]), 0, c, 34.0, Color(UiKit.INK, _hint_a))
		var text := tr(str(cards[i][1]))
		var fs := UiKit.fit_size(font, text, w - 16.0, 28, 12)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(font, Vector2(c.x - ts.x / 2.0, r.end.y - 28.0), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiKit.INK, _hint_a))


## 제스처 그림: 손끝 점 + 움직이는 방향 화살표 (글리프 대신 도형).
func _icon(kind: String, dir: int, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"move":
			draw_circle(c, s * 0.38, col)
			for d: int in [-1, 1]:
				draw_line(c, c + Vector2(d * s * 0.95, 0.0), col, s * 0.24)
				_tri(c + Vector2(d * s * 1.15, 0.0), Vector2(d, 0.0), s * 0.5, col)
		"jump":
			_swipe(c, Vector2.UP, s, col)
		"tap":
			draw_circle(c, s * 0.36, col)
			draw_arc(c, s * 0.75, 0.0, TAU, 32, col, s * 0.16, true)
		"soft_drop":
			_swipe(c, Vector2.DOWN, s, col)
		"dash":
			_swipe(c, Vector2(dir, 0.0), s, col)
		"rotate_cw":
			draw_circle(c, s * 0.3, col)
			var r := s * 0.85
			draw_arc(c, r, deg_to_rad(-60.0), deg_to_rad(210.0), 32, col, s * 0.22, true)
			# 화살촉은 TouchButton 회전 아이콘과 같은 방향(시계)이 되게 호의 시작이 아니라
			# 끝에 단다: 각도가 커지는 쪽이 화면에서 시계 방향이다.
			var a := deg_to_rad(210.0)
			var tip := c + Vector2(cos(a), sin(a)) * r
			_tri(tip, Vector2(-sin(a), cos(a)), s * 0.45, col)


func _swipe(c: Vector2, d: Vector2, s: float, col: Color) -> void:
	draw_circle(c - d * s * 0.75, s * 0.38, col)
	draw_line(c - d * s * 0.75, c + d * s * 0.5, col, s * 0.26)
	_tri(c + d * s * 0.85, d, s * 0.62, col)


func _tri(at: Vector2, d: Vector2, s: float, col: Color) -> void:
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([at + d * s * 0.7, at - d * s * 0.5 + n * s * 0.8,
			at - d * s * 0.5 - n * s * 0.8]), col)
