extends RefCounted
## 뽑기 기계 한 대 — 피그마 기계 그림(machine_*.png) 위에 살아 있는 부분만 코드로 얹는다.
## 유리통 속 캡슐(간단한 공 물리) · 유리 반사광(machine_*_glass.png) · 돌아가는 손잡이 · 출구 캡슐.
## 상점 열(title.gd)과 뽑기 진행 연출(gacha_show.gd)이 같이 쓴다. class_name 없음 — preload.
## 좌표는 전부 기계 그림 픽셀(폭 540)이고, draw()가 rect 폭에 맞춰 통째로 줄인다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const KEYS := ["random", "pick", "can"]
## [유리통 중심, 안쪽 반지름, 천장 y, 바닥 y, 손잡이 중심, 손잡이 반지름, 출구 중심]
const GEOM := [
	[Vector2(271, 354), 244.0, 172.0, 528.0, Vector2(271, 638), 51.0, Vector2(272, 778)],
	[Vector2(269, 368), 248.0, 176.0, 542.0, Vector2(269, 651), 51.0, Vector2(269, 794)],
	[Vector2(270, 366), 246.0, 176.0, 541.0, Vector2(270, 646), 49.0, Vector2(269, 788)],
]
const CAP_COLORS := ["red", "orange", "blue", "navy", "purple", "green", "yellow", "mint",
		"pink", "cream"]
const BALLS := 9
const BALL_R := 55.0
const GRAVITY := 1500.0
const SWIRL_SPIN := TAU / 0.55  # 통 속 회오리 각속도 (한 바퀴 0.55초)

var mode := 0
var dial := 0.0  # 손잡이 각도 (라디안)
var balls: Array[Dictionary] = []
var awake := 0.0  # 이 시간(초) 동안만 물리를 돌린다 — 가라앉으면 멈춰 다시 그리지 않는다
var out_color := ""  # 출구에 걸려 있는 캡슐 색 ("" = 없음)
var out_pos := Vector2.ZERO  # 출구 캡슐 위치 (기계 그림 좌표)
var out_rot := 0.0
var swirl := 0.0  # 이 시간(초) 동안 캡슐이 통 안을 한 바퀴 돈다 (뽑기 시작 연출)
var picked := -1  # 빛나며 뽑혀 나가는 캡슐 (통 물리·그림에서 빠진다)


func _init(m: int) -> void:
	mode = clampi(m, 0, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + mode * 31  # 판마다 같은 더미 (캡처·비교가 흔들리지 않게)
	var c: Vector2 = GEOM[mode][0]
	for i in BALLS:
		balls.append({"p": c + Vector2(-150.0 + (i % 4) * 100.0 + rng.randf_range(-12, 12),
				-130.0 + (i / 4) * 92.0), "v": Vector2.ZERO,
				"a": rng.randf_range(-0.6, 0.6), "w": 0.0,
				"c": CAP_COLORS[i % CAP_COLORS.size()]})
	for i in 220:
		_sub(1.0 / 60.0)
	for b: Dictionary in balls:
		b.v = Vector2.ZERO
		b.w = 0.0


func tex_size() -> Vector2:
	var t := UiKit.tex("machine_%s.png" % KEYS[mode])
	return t.get_size() if t != null else Vector2(540, 862)


func slot_pos() -> Vector2:
	return GEOM[mode][4]


func exit_pos() -> Vector2:
	return GEOM[mode][6]


## 캡슐을 휘젓는다 — power 1 = 손잡이 한 번.
func kick(power := 1.0) -> void:
	awake = maxf(awake, 1.6)
	for b: Dictionary in balls:
		b.v += Vector2(randf_range(-1.0, 1.0) * 420.0, randf_range(-900.0, -250.0)) * power
		b.w += randf_range(-7.0, 7.0) * power


## 통 속 캡슐을 회오리처럼 돌린다.
func start_swirl(sec: float) -> void:
	swirl = sec
	awake = maxf(awake, sec + 1.2)


## 뽑혀 나갈 캡슐 하나를 고른다 — 나올 캡슐과 같은 색 (없으면 한 알을 그 색으로).
func pick_ball(color: String) -> int:
	picked = 0
	for i in balls.size():
		if str(balls[i].c) == color:
			picked = i
	balls[picked].c = color
	awake = maxf(awake, 1.0)
	return picked


## 통 안쪽 바닥 가운데에 앉은 캡슐 자리 (그림 좌표).
func floor_pos() -> Vector2:
	return Vector2((GEOM[mode][0] as Vector2).x, float(GEOM[mode][3]) - BALL_R)


func dial_r() -> float:
	return GEOM[mode][5]


## 깨어 있으면 한 걸음 — 다시 그려야 하면 true.
func step(delta: float) -> bool:
	if awake <= 0.0:
		return false
	awake -= delta
	swirl = maxf(0.0, swirl - delta)
	var d := minf(delta, 1.0 / 30.0)
	_sub(d * 0.5)
	_sub(d * 0.5)
	return true


func _sub(d: float) -> void:
	var c: Vector2 = GEOM[mode][0]
	var rr: float = float(GEOM[mode][1]) - BALL_R
	var top: float = float(GEOM[mode][2]) + BALL_R
	var bot: float = float(GEOM[mode][3]) - BALL_R
	for b: Dictionary in balls:
		if swirl > 0.0:
			var arm: Vector2 = b.p - c
			var spin := Vector2(-arm.y, arm.x) * SWIRL_SPIN
			b.v = (b.v as Vector2).lerp(spin, minf(1.0, d * 14.0))
		else:
			b.v.y += GRAVITY * d
		b.v *= 0.995
		b.p += b.v * d
		b.a += float(b.w) * d
		b.w *= 0.985
	for k in 2:
		for i in balls.size():
			if i == picked:
				continue
			var a: Dictionary = balls[i]
			for j in range(i + 1, balls.size()):
				if j == picked:
					continue
				var o: Dictionary = balls[j]
				var dv: Vector2 = o.p - a.p
				var l := dv.length()
				if l >= BALL_R * 2.0 or l < 0.01:
					continue
				var n := dv / l
				var push := (BALL_R * 2.0 - l) * 0.5
				a.p -= n * push
				o.p += n * push
				var rel: float = (o.v - a.v).dot(n)
				if rel < 0.0:
					a.v += n * rel * 0.7
					o.v -= n * rel * 0.7
					a.w += rel * 0.002
					o.w -= rel * 0.002
		for b: Dictionary in balls:
			if b.p.y > bot:
				b.p.y = bot
				b.v.y = -absf(b.v.y) * 0.3
				b.v.x *= 0.96
				b.w = lerpf(float(b.w), b.v.x / BALL_R, 0.2)
			elif b.p.y < top:
				b.p.y = top
				b.v.y = absf(b.v.y) * 0.4
			var off: Vector2 = b.p - c
			if off.length() > rr:
				var n := off.normalized()
				b.p = c + n * rr
				var vn: float = b.v.dot(n)
				if vn > 0.0:
					b.v -= n * vn * 1.4


## rect 폭에 맞춰 그린다. base = 이미 걸린 변환(밀림·기울임)을 그대로 겹친다.
func draw(ci: CanvasItem, rect: Rect2, base := Transform2D.IDENTITY) -> void:
	var t := UiKit.tex("machine_%s.png" % KEYS[mode])
	if t == null:
		return
	var s := rect.size.x / t.get_size().x
	var m := base * Transform2D(0.0, Vector2(s, s), 0.0, rect.position)
	ci.draw_set_transform_matrix(m)
	ci.draw_texture(t, Vector2.ZERO)
	for i in balls.size():
		if i == picked:
			continue
		var b: Dictionary = balls[i]
		draw_capsule(ci, m * Transform2D(float(b.a), b.p), BALL_R * 2.0, str(b.c))
	ci.draw_set_transform_matrix(m)
	var g := UiKit.tex("machine_%s_glass.png" % KEYS[mode])
	if g != null:
		ci.draw_texture(g, Vector2.ZERO)
	if absf(fmod(dial, TAU)) > 0.001:
		_draw_dial(ci, t, m)
	if out_color != "":
		draw_capsule(ci, m * Transform2D(out_rot, out_pos), 108.0, out_color)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## 손잡이 원판만 오려 돌려 그린다.
func _draw_dial(ci: CanvasItem, t: Texture2D, m: Transform2D) -> void:
	var c: Vector2 = GEOM[mode][4]
	var r: float = GEOM[mode][5]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 36:
		var v := Vector2.from_angle(TAU * i / 36.0) * r
		pts.append(v)
		uvs.append((c + v) / t.get_size())
	ci.draw_set_transform_matrix(m * Transform2D(dial, c))
	ci.draw_colored_polygon(pts, Color.WHITE, uvs, t)
	ci.draw_set_transform_matrix(m)


## 닫힌 캡슐 한 알 (가운데 원점, 지름 d) — 피그마 뚜껑 + 색 아래통.
static func draw_capsule(ci: CanvasItem, m: Transform2D, d: float, color: String,
		tint := Color.WHITE) -> void:
	ci.draw_set_transform_matrix(m)
	var k := d / 200.0
	var lid := UiKit.tex("capsule_lid.png")
	var bot := UiKit.tex("capsule_bot_%s.png" % color)
	if lid == null or bot == null:
		return
	ci.draw_texture_rect(lid, Rect2(-100.0 * k, -101.5 * k, 200.0 * k, 132.2 * k), false, tint)
	ci.draw_texture_rect(bot, Rect2(-100.0 * k, 5.7 * k, 200.0 * k, 95.7 * k), false, tint)
