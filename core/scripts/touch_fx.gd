extends RefCounted
## 터치 조작 버튼·패드의 누름 연출 공용 조각 (2026-12-06, D안 장난감 블록 톤).
## class_name 없음 — preload 로 쓴다. 그리기는 부르는 Control 의 _draw() 안에서 한다.
##   - spring(t): 눌림·튕김 한 번의 감쇠 진동 (1 → 0)
##   - 블록 조각: 잉크 테 두른 작은 네모가 튀어 올랐다 떨어진다 (장난감 블록 부스러기)
##   - 링: 잉크 테 + 버튼 색 두꺼운 고리가 퍼진다

const UiKit := preload("res://core/scripts/ui_kit.gd")

const SPRING_DECAY := 14.0  # 감쇠 (클수록 빨리 멈춘다)
const SPRING_FREQ := 30.0  # 흔들림 빠르기 (rad/s)
const SPRING_TIME := 0.4  # 이 뒤로는 0으로 본다
const BIT_LIFE := 0.45  # 조각 수명 (초)
const BIT_GRAVITY := 2400.0  # px/s²
const RING_TIME := 0.3

## 조각: [pos, vel, life, size, color, angle, spin]
var bits: Array = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## 누른 뒤 t초의 감쇠 진동. 0초에 1, 점점 0으로 (음수로 살짝 넘어가며 튄다).
static func spring(t: float) -> float:
	if t < 0.0 or t > SPRING_TIME:
		return 0.0
	return exp(-t * SPRING_DECAY) * cos(t * SPRING_FREQ)


## 감쇠만 (넘치지 않고 1 → 0).
static func fade(t: float, length: float) -> float:
	if t < 0.0 or t >= length:
		return 0.0
	return 1.0 - t / length


## at 에서 조각 n개를 dir 쪽(라디안) 부채꼴로 뿌린다.
func burst(at: Vector2, n: int, dir: float, spread: float, speed: float, cols: Array,
		size := 16.0) -> void:
	for i in n:
		var a := dir + spread * (float(i) / maxf(n - 1, 1) - 0.5) + _rng.randf_range(-0.15, 0.15)
		var v := Vector2(cos(a), sin(a)) * speed * _rng.randf_range(0.7, 1.15)
		bits.append([at, v, BIT_LIFE * _rng.randf_range(0.8, 1.1), size * _rng.randf_range(0.8, 1.2),
				cols[i % cols.size()], _rng.randf_range(-0.6, 0.6), _rng.randf_range(-9.0, 9.0)])


## 조각을 움직인다. 남은 게 있으면 참.
func step(delta: float) -> bool:
	for i in range(bits.size() - 1, -1, -1):
		var b: Array = bits[i]
		b[2] = float(b[2]) - delta
		if float(b[2]) <= 0.0:
			bits.remove_at(i)
			continue
		var v: Vector2 = b[1]
		v.y += BIT_GRAVITY * delta
		b[1] = v
		b[0] = (b[0] as Vector2) + v * delta
		b[5] = float(b[5]) + float(b[6]) * delta
	return not bits.is_empty()


func draw_bits(ci: CanvasItem) -> void:
	for b: Array in bits:
		var k := clampf(float(b[2]) / BIT_LIFE, 0.0, 1.0)
		var s: float = float(b[3]) * (0.55 + 0.45 * k)
		var col: Color = b[4]
		ci.draw_set_transform(b[0], float(b[5]), Vector2.ONE)
		var r := Rect2(Vector2(-s, -s) / 2.0, Vector2(s, s))
		ci.draw_rect(r.grow(3.0), Color(UiKit.INK, minf(1.0, k * 2.0)))
		ci.draw_rect(r, Color(col, minf(1.0, k * 2.0)))
		# 윗면 하이라이트 (빛은 위에서) — 블록 조각처럼 보이게
		ci.draw_rect(Rect2(r.position, Vector2(s, s * 0.28)), Color(1, 1, 1, 0.45 * k))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 누름 링: 버튼 가장자리에서 퍼지는 두꺼운 장난감 고리 (잉크 테 + 색).
static func draw_ring(ci: CanvasItem, c: Vector2, r0: float, t: float, col: Color) -> void:
	var k := fade(t, RING_TIME)
	if k <= 0.0:
		return
	var e := 1.0 - k  # 0 → 1
	var rr := r0 * (1.0 + 0.5 * (1.0 - pow(1.0 - e, 3.0)))
	var w := 4.0 + 12.0 * k
	ci.draw_arc(c, rr, 0.0, TAU, 56, Color(UiKit.INK, k), w + 6.0, true)
	ci.draw_arc(c, rr, 0.0, TAU, 56, Color(col, k), w, true)


## 바닥 가운데(pivot)를 기준으로 sx·sy 만큼 늘이고 줄이는 변환을 건다.
static func squash(ci: CanvasItem, pivot: Vector2, sx: float, sy: float) -> void:
	var tf := Transform2D(0.0, Vector2(sx, sy), 0.0, pivot) * Transform2D(0.0, -pivot)
	ci.draw_set_transform_matrix(tf)
