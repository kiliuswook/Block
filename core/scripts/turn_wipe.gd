extends Control
## 턴 규칙: 블록 차례 ↔ 냥이 차례가 바뀔 때 다음 차례 대상(블록·냥이)에 잠깐 눈을 모으는 연출.
## 2026-12-04 원더: 화면을 가로지르던 띠·글자는 플레이를 가려서 뺐다 → **밝기로 집중**.
## 화면 전체가 살짝 어두워지고 대상 둘레만 동그랗게 밝게 남는다(스포트라이트). 빛 원은 넓게 시작해
## 대상 크기로 오므라들고, 대상 둘레에 옅은 흰 테가 한 번 퍼진 뒤 전체가 원래 밝기로 돌아온다.
## 입력은 막지 않고(MOUSE_FILTER_IGNORE) 게임 상태도 건드리지 않는다. 대상이 움직이면 빛도 따라간다.
## main.gd가 차례가 바뀌는 순간 play()를 부른다. class_name 없음 — preload로 참조한다.

const FOCUS_TIME := 0.55  # 전체 길이 (초) — 냥이 차례가 1초 남짓일 수 있어 짧게 둔다
const DIM_IN := 0.08  # 어두워지는 데 걸리는 시간
const DIM_OUT := 0.25  # 끝에서 원래 밝기로 돌아오는 시간
const DIM_MAX := 0.42  # 가장 어두울 때 바깥 어둠 (0~1)
const IRIS_START := 3.2  # 빛 원이 대상 반지름의 몇 배에서 출발하나
const IRIS_TIME := 0.22  # 빛 원이 대상 크기로 오므라드는 시간
const SOFT := 0.55  # 빛 원 가장자리 번짐 (반지름 비율)
const RING_TIME := 0.35  # 대상 둘레 흰 테가 퍼지는 시간

const SHADER := """
shader_type canvas_item;
uniform vec2 center;
uniform float radius;
uniform float soft;
uniform float dim;
varying vec2 local;
void vertex() { local = VERTEX; }
void fragment() {
	float d = distance(local, center);
	float k = smoothstep(radius, radius * (1.0 + soft), d);
	COLOR = vec4(0.02, 0.03, 0.07, dim * k);
}
"""

var _t := -1.0  # 흐른 시간, < 0 = 쉬는 중
var _target := Callable()  # () -> Vector2 : 대상의 화면 좌표 (매 프레임 다시 읽는다)
var _radius := 80.0  # 대상 반지름 (화면 px)
var _mat: ShaderMaterial
var _dim: ColorRect  # 어둠 (셰이더로 빛 원만 뚫는다)
var _ring: Control  # 대상 둘레 흰 테 (셰이더가 안 걸리게 따로 그린다)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_dim = ColorRect.new()
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.material = _mat
	add_child(_dim)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	set_process(false)
	visible = false


## target: 대상의 화면 좌표를 돌려주는 함수. radius: 대상이 들어갈 반지름 (화면 px).
func play(target: Callable, radius: float) -> void:
	_target = target
	_radius = maxf(radius, 20.0)
	_t = 0.0
	visible = true
	set_process(true)
	_update()


func playing() -> bool:
	return _t >= 0.0


## 지금 어둠 세기 (0~DIM_MAX) — 테스트·캡처용.
func dim_now() -> float:
	if _t < 0.0:
		return 0.0
	var a := clampf(_t / DIM_IN, 0.0, 1.0)
	var b := clampf((FOCUS_TIME - _t) / DIM_OUT, 0.0, 1.0)
	return DIM_MAX * minf(a, b)


func _process(delta: float) -> void:
	_t += delta
	if _t >= FOCUS_TIME:
		_t = -1.0
		visible = false
		set_process(false)
		return
	_update()


func _update() -> void:
	# 부모(CanvasLayer 아래 Control)의 크기가 0일 수 있어 화면 크기를 직접 맞춘다.
	_dim.position = Vector2.ZERO
	_dim.size = get_viewport_rect().size
	var iris := ease(clampf(_t / IRIS_TIME, 0.0, 1.0), 0.4)
	_mat.set_shader_parameter("center", _center())
	_mat.set_shader_parameter("radius", _radius * lerpf(IRIS_START, 1.0, iris))
	_mat.set_shader_parameter("soft", SOFT)
	_mat.set_shader_parameter("dim", dim_now())
	_ring.queue_redraw()


func _center() -> Vector2:
	if _target.is_valid():
		var p: Variant = _target.call()
		if p is Vector2:
			return p
	return get_viewport_rect().size / 2.0


## 대상 둘레 흰 테 — 빛 원이 거의 오므라든 뒤 한 번 바깥으로 퍼지며 사라진다.
func _draw_ring() -> void:
	if _t < 0.0:
		return
	var rt := (_t - IRIS_TIME * 0.6) / RING_TIME
	if rt > 0.0 and rt < 1.0:
		var rr := _radius * (1.0 + 0.45 * ease(rt, 0.5))
		_ring.draw_arc(_center(), rr, 0.0, TAU, 48, Color(1, 1, 1, 0.55 * (1.0 - rt)), 5.0, true)
