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


## PC용 Google Play Games 세로 화면 (2026-12-16, docs/systems/play_pc.md 12절) — 터치 버튼 위에
## 그 동작의 키보드 키를 작은 키캡 칩으로 얹는다. 휴대폰에서는 그리지 않는다.
static func key_chips_on() -> bool:
	var pf: Node = Engine.get_main_loop().root.get_node_or_null("Platform") \
			if Engine.get_main_loop() is SceneTree else null
	return pf != null and pf.has_method("is_play_pc") and pf.is_play_pc()


## 동작에 달린 키 이름 (입력 맵 첫 키, 점프는 SPACE 를 먼저).
static func key_label(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	var names: Array[String] = []
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			names.append(OS.get_keycode_string(code).to_upper())
	if names.is_empty():
		return ""
	if "SPACE" in names:
		return "SPACE"
	var n := names[0]
	return {"LEFT": "←", "RIGHT": "→", "UP": "↑", "DOWN": "↓"}.get(n, n)


## 키캡 칩 하나 — 가운데 `c`, 글자 높이 `fs`.
static func draw_key_chip(ci: CanvasItem, c: Vector2, text: String, fs: int) -> void:
	if text == "":
		return
	var font := UiKit.font_bold()
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(c - Vector2(tw / 2.0 + fs * 0.45, fs * 0.72), Vector2(tw + fs * 0.9, fs * 1.44))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiKit.INK, 0.82)
	box.set_corner_radius_all(int(fs * 0.4))
	box.border_color = Color(1, 1, 1, 0.9)
	box.set_border_width_all(2)
	ci.draw_style_box(box, r)
	ci.draw_string(font, Vector2(r.position.x + fs * 0.45, c.y + fs * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
