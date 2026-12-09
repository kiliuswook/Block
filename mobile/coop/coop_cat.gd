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
		super(sound, pitch, vol_db)  # 동료 냥이의 점프·대시 소리는 내지 않는다 (판이 시끄러워진다)


func _physics_process(delta: float) -> void:
	invuln = maxf(invuln - delta, 0.0)
	if ai and alive and board.playing and not board.is_paused:
		_brain(delta)
	super(delta)
	_jump_now = false  # 막 누름은 한 프레임만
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
	for c: Vector2i in _falling_cells():
		if c.x == x and c.y <= feet_row and c.y >= feet_row - DANGER_ROWS:
			return true
	return false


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
		score += _rng.randf_range(0.0, 3.0)  # 동료마다 조금씩 다른 곳으로
		if score > best:
			best = score
			best_x = x
			best_row = s
	_target_x = (float(best_x) + 0.5) * cell
	_target_row = best_row
