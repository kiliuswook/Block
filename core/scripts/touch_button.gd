class_name TouchButton
extends Control
## 화면 위 액션 버튼(점프·회전·낙하·일시정지). 컨셉 키트와 같은 통통한 베벨
## 버튼으로 그리고, 손가락마다 터치 index를 따로 기억해 여러 버튼이 동시에
## 먹는다(멀티터치). 액션은 InputEventAction으로 흘려보내서 `Input.is_action_*`
## 뿐 아니라 `_unhandled_input`의 `is_action_pressed()`(일시정지)도 받는다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const BEVEL := 10.0  # 아래 두께감 — 눌리면 그만큼 내려앉는다
const HIT_MARGIN := 12.0  # 손가락이 조금 빗나가도 잡아 주는 여유
const TouchFx := preload("res://core/scripts/touch_fx.gd")
## 누름 연출 (2026-12-06, 장난감 블록 톤 — docs/systems/touch_gesture.md "버튼 누름 연출")
const PRESS_SQUASH := Vector2(0.10, 0.14)  # 누르는 순간 옆으로 퍼지고(x) 납작해지는(y) 몫
const RELEASE_POP := Vector2(0.05, 0.09)  # 떼는 순간 위로 튀어 오르는 몫
const BITS := 6  # 누를 때 튀는 블록 조각 수

const MOUSE := -100  # 마우스 왼쪽 버튼 (세로 화면만 — PC에서 모바일판을 해 보기)

@export var action := ""
@export var label := ""  # 버튼 역할의 번역 키 — 2026-12-04부터 화면에 그리지 않는다(아이콘만, SHOW_LABEL)
@export var font_size := 26
@export_enum("none", "jump", "rotate", "drop", "pause", "title", "skill") var icon := "none"
@export var accent: Color = Color("ffffff")  # 버튼 얼굴색
@export var deep: Color = Color("c9c6d0")  # 아래 베벨색
@export var round := true  # 원형 (false = 둥근 사각)
## 옆에서 미끄러져 들어온 손가락도 누르는가. 이동 패드는 그래야 자연스럽지만
## 액션 버튼은 엄지가 흘러 옆 버튼을 잘못 누르는 일이 잦아 기본은 끈다.
@export var slide_in := false

## 무기 스킬 버튼 (2026-12-09, docs/systems/weapons.md) — 그림 이름 · 쿨타임(0~1 남은 몫, 남은 초)
var art := ""
var cool := 0.0
var cool_left := 0.0
var _t_ready := 9.0  # 쿨타임이 끝난 뒤 지난 시간 — 다 차면 한 번 튄다

var touch_index := -1
var _t_press := 9.0  # 누른 뒤 지난 시간 (초)
var _t_release := 9.0  # 뗀 뒤 지난 시간 (초)
var _fx := TouchFx.new()
var _xf := Transform2D.IDENTITY  # 지금 몸통에 걸린 늘고 줄기 변환 (아이콘 회전이 그 위에 얹힌다)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1 and _hit(event.position):
			_press(event.index)
		elif not event.pressed and event.index == touch_index:
			_release()
	elif event is InputEventScreenDrag:
		var inside := _hit(event.position)
		if event.index == touch_index and not inside:
			_release()
		elif slide_in and touch_index == -1 and inside:
			_press(event.index)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse(event as InputEventMouse)


## 터치가 흉내 낸 마우스(DEVICE_ID_EMULATION)는 위에서 걸렀다. 가로 화면은 예전처럼 안 받는다.
func _mouse(event: InputEventMouse) -> void:
	var vp := get_viewport_rect().size
	if vp.x >= vp.y or not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and touch_index == -1 and _hit(mb.position):
			_press(MOUSE)
		elif not mb.pressed and touch_index == MOUSE:
			_release()
	elif touch_index == MOUSE and (not _hit(event.position) \
			or not event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_release()


func _hit(p: Vector2) -> bool:
	var r := get_global_rect()
	if play_painter.is_valid() and icon != "pause":
		return r.has_point(p)
	if round:
		var rad := minf(r.size.x, r.size.y) / 2.0 + HIT_MARGIN
		return p.distance_to(r.get_center()) <= rad
	return r.grow(HIT_MARGIN).has_point(p)


func _press(index: int) -> void:
	touch_index = index
	_send(true)
	_t_press = 0.0
	_t_release = 9.0
	var body_c := Vector2(size.x / 2.0, (size.y - BEVEL) / 2.0)
	var r := minf(size.x, size.y - BEVEL) / 2.0
	# 버튼 윗가장자리에서 위쪽 부채꼴로 블록 조각이 튄다 (낙하는 아래로 쏟아지듯 옆으로 넓게).
	var spread := 2.4 if icon != "drop" else 3.0
	_fx.burst(body_c + Vector2(0.0, -r * 0.95), BITS, -PI / 2.0, spread, 760.0,
			[accent, accent.lightened(0.35), UiKit.WHITE], maxf(r * 0.24, 14.0))
	set_process(true)
	queue_redraw()


func _release() -> void:
	touch_index = -1
	_send(false)
	_t_release = 0.0
	set_process(true)
	queue_redraw()


func _send(pressed: bool) -> void:
	if action == "":
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


## 스킬이 다 찼다 — 버튼이 한 번 튀어 오른다.
func ready_pop() -> void:
	_t_ready = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_t_press += delta
	_t_release += delta
	_t_ready += delta
	var busy := _fx.step(delta)
	if not busy and _t_press > TouchFx.SPRING_TIME and _t_release > TouchFx.SPRING_TIME 			and _t_ready > TouchFx.SPRING_TIME:
		set_process(false)
	queue_redraw()


## 지금 몸통의 늘고 줄기 (바닥 가운데 기준). 누르면 납작·옆으로 퍼졌다 통 하고 돌아오고,
## 떼면 위로 쭉 늘었다 돌아온다.
func _squash() -> Vector2:
	var p := TouchFx.spring(_t_press)
	var q := TouchFx.spring(_t_release) + TouchFx.spring(_t_ready) * 1.6
	return Vector2(1.0 + PRESS_SQUASH.x * p - RELEASE_POP.x * q,
			1.0 - PRESS_SQUASH.y * p + RELEASE_POP.y * q)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE:
		if touch_index != -1:
			_release()


# --- 그리기 --------------------------------------------------------------------


## Optional presenter; input and the existing user layout remain owned by this control.
var play_painter: Callable

func _draw() -> void:
	if play_painter.is_valid():
		play_painter.call(self)
		return
	var down := touch_index != -1
	var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - BEVEL))
	var face := accent.darkened(0.08) if down else accent
	var lift := BEVEL if down else 0.0
	if UiKit.jelly_on():  # 젤리 스킨: 얼굴색으로 물든 진주 젤리 (흰 버튼은 그대로 흰 젤리)
		var jr := Rect2(body.position + Vector2(0.0, lift), body.size + Vector2(0.0, BEVEL - lift))
		_begin_squash()
		var mod := Color.WHITE if accent.s < 0.1 else accent.lightened(0.15)
		if down:
			mod = mod.darkened(0.1)
		if round:
			UiKit.draw_jelly_circle(self, "circle_white", jr.get_center(),
					minf(jr.size.x, jr.size.y) / 2.0, mod)
		else:
			UiKit.draw_jelly(self, "btn_white", jr, false, minf(jr.size.x, jr.size.y) * 0.4, 0.0, mod)
		_draw_icon(body.get_center() + Vector2(0.0, lift), minf(body.size.x, body.size.y))
		_draw_cool(body.get_center() + Vector2(0.0, lift), minf(body.size.x, body.size.y) / 2.0)
		_end_fx(jr.get_center(), minf(body.size.x, body.size.y) / 2.0)
		_draw_key(body, lift)
		return
	# 아래 두께 → 얼굴 → 잉크 외곽선. 눌리면 두께가 접히며 얼굴이 내려앉는다.
	_begin_squash()
	if not down:
		_shape(body.position + Vector2(0.0, BEVEL), body.size, deep, true)
	_shape(body.position + Vector2(0.0, lift), body.size, face, true)
	_shape(body.position + Vector2(0.0, lift), body.size, UiKit.INK, false)
	_draw_icon(body.get_center() + Vector2(0.0, lift), minf(body.size.x, body.size.y))
	_draw_cool(body.get_center() + Vector2(0.0, lift), minf(body.size.x, body.size.y) / 2.0)
	_end_fx(body.get_center() + Vector2(0.0, lift), minf(body.size.x, body.size.y) / 2.0)
	_draw_key(body, lift)


## PC용 플레이 게임즈: 버튼 아래 가장자리에 키보드 키 칩 (2026-12-16, play_pc.md 12절).
func _draw_key(body: Rect2, lift: float) -> void:
	if not TouchFx.key_chips_on():
		return
	var fs := int(clampf(minf(body.size.x, body.size.y) * 0.17, 16.0, 26.0))
	TouchFx.draw_key_chip(self, Vector2(body.get_center().x, body.end.y + lift - fs * 0.3),
			TouchFx.key_label(action), fs)


## 쿨타임 덮개 — 남은 몫만큼 어두운 부채꼴(12시부터 시계 방향으로 걷힌다) + 남은 초.
func _draw_cool(c: Vector2, r: float) -> void:
	if cool <= 0.0:
		return
	var a0 := -PI / 2.0
	var a1 := a0 + TAU * clampf(cool, 0.0, 1.0)
	var pts := PackedVector2Array([c])
	var n := maxi(int(48.0 * cool), 3)
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
	draw_colored_polygon(pts, Color(0.08, 0.06, 0.12, 0.55))
	var txt := str(int(ceil(cool_left)))
	var fs := int(r * 0.75)
	var font := UiKit.font_extra()
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var at := c + Vector2(-tw.x / 2.0, fs * 0.36)
	draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, UiKit.INK)
	draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.WHITE)


func _begin_squash() -> void:
	var k := _squash()
	TouchFx.squash(self, Vector2(size.x / 2.0, size.y), k.x, k.y)
	var pv := Vector2(size.x / 2.0, size.y)
	_xf = Transform2D(0.0, k, 0.0, pv) * Transform2D(0.0, -pv)


## 몸통 변환을 풀고, 링(손가락이 먹었다는 확인)과 블록 조각을 그 위에 그린다.
func _end_fx(c: Vector2, r: float) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	TouchFx.draw_ring(self, c, r, _t_press, accent.lightened(0.25))
	_fx.draw_bits(self)


func _shape(at: Vector2, sz: Vector2, col: Color, filled: bool) -> void:
	if round:
		var c := at + sz / 2.0
		var r := minf(sz.x, sz.y) / 2.0
		if filled:
			draw_circle(c, r, col)
		else:
			draw_arc(c, r - UiKit.BORDER / 2.0, 0.0, TAU, 64, col, UiKit.BORDER, true)
		return
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(minf(sz.x, sz.y) * 0.28))
	if filled:
		sb.bg_color = col
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_border_width_all(UiKit.BORDER)
		sb.border_color = col
	draw_style_box(sb, Rect2(at, sz))


const SHOW_LABEL := false  # 조작 버튼에는 글자를 넣지 않는다 (원더 2026-12-04)


## 아이콘은 글리프 대신 도형으로 그린다 — 폰트마다 ⟳·▲ 모양이 달라 보이는
## 것을 피하고, 잉크 외곽선 컨셉과 같은 선 굵기로 맞춘다.
func _draw_icon(c: Vector2, d: float) -> void:
	var ink := UiKit.INK
	var has_label := SHOW_LABEL and label != ""
	var s := d * (0.26 if has_label else 0.36)  # 아이콘 반지름
	var ic := c + Vector2(0.0, -d * 0.13 if has_label else 0.0)  # 글자 자리를 비워 위로
	var w := maxf(d * 0.075, 6.0)
	# 아이콘이 자기 동작을 한 번 흉내 낸다: 점프 ↑ 솟기 · 낙하 ↓ 내리꽂기 · 회전 한 바퀴.
	var kick := TouchFx.spring(_t_press)
	match icon:
		"jump":
			ic.y -= d * 0.12 * kick
		"drop":
			ic.y += d * 0.10 * kick
		"rotate":
			var e := clampf(_t_press / 0.32, 0.0, 1.0)
			var ang := TAU * (1.0 - pow(1.0 - e, 3.0)) if _t_press < 0.32 else 0.0
			draw_set_transform_matrix(_xf * Transform2D(ang, ic) * Transform2D(0.0, -ic))
	if icon == "skill":  # 무기 그림 (wpn_<id>.png) — 들고 나온 무기가 곧 아이콘
		var wt := UiKit.tex(art) if art != "" else null
		if wt != null:
			var ww := s * 2.4
			draw_texture_rect(wt, Rect2(ic - Vector2(ww, ww) / 2.0, Vector2(ww, ww)), false)
		draw_set_transform_matrix(_xf)
		return
	# 그림 아이콘 (힉스필드, 2026-12-06 원더 "코드로 그린 것은 아트로") — 없으면 아래 도형.
	var art_tex := UiKit.tex("art_%s.png" % icon) if icon in ["jump", "rotate", "drop"] else null
	if art_tex != null:
		var aw := s * 2.1
		draw_texture_rect(art_tex, Rect2(ic - Vector2(aw, aw) / 2.0, Vector2(aw, aw)), false)
		draw_set_transform_matrix(_xf)
		return
	match icon:
		"jump":
			# 위로 솟는 화살표 + 아래 작은 착지선 두 줄
			var head := PackedVector2Array([ic + Vector2(0.0, -s), ic + Vector2(-s * 0.85, -s * 0.15),
					ic + Vector2(s * 0.85, -s * 0.15)])
			draw_colored_polygon(head, ink)
			draw_line(ic + Vector2(0.0, -s * 0.2), ic + Vector2(0.0, s * 0.55), ink, w * 1.6)
			draw_line(ic + Vector2(-s * 0.5, s * 0.95), ic + Vector2(s * 0.5, s * 0.95), ink, w * 0.9)
		"rotate":
			# 270도 원호 + 화살촉
			var r := s * 0.75
			draw_arc(ic, r, deg_to_rad(-60.0), deg_to_rad(210.0), 32, ink, w * 1.3, true)
			var tip_ang := deg_to_rad(-60.0)
			var tip := ic + Vector2(cos(tip_ang), sin(tip_ang)) * r
			var tang := Vector2(-sin(tip_ang), cos(tip_ang))  # 원호 진행 방향(-)
			var head := PackedVector2Array([tip + tang * -s * 0.42,
					tip + tang.rotated(PI / 2.0) * s * 0.34, tip + tang.rotated(-PI / 2.0) * s * 0.34])
			draw_colored_polygon(head, ink)
		"drop":
			# 아래로 떨어지는 화살표 + 바닥선 (⤓)
			draw_line(ic + Vector2(0.0, -s * 0.9), ic + Vector2(0.0, s * 0.05), ink, w * 1.6)
			var head := PackedVector2Array([ic + Vector2(0.0, s * 0.55), ic + Vector2(-s * 0.8, -s * 0.2),
					ic + Vector2(s * 0.8, -s * 0.2)])
			draw_colored_polygon(head, ink)
			draw_line(ic + Vector2(-s * 0.85, s * 0.95), ic + Vector2(s * 0.85, s * 0.95), ink, w * 1.1)
		"pause":
			var bw := s * 0.34
			for k: float in [-1.0, 1.0]:
				var x: float = ic.x + k * s * 0.42 - bw / 2.0
				var sb := StyleBoxFlat.new()
				sb.bg_color = ink
				sb.set_corner_radius_all(int(bw * 0.35))
				draw_style_box(sb, Rect2(Vector2(x, ic.y - s * 0.8), Vector2(bw, s * 1.6)))
		"title":
			# 집 모양 — 타이틀로
			var roof := PackedVector2Array([ic + Vector2(0.0, -s * 0.95), ic + Vector2(-s, s * 0.05),
					ic + Vector2(s, s * 0.05)])
			draw_colored_polygon(roof, ink)
			draw_rect(Rect2(ic + Vector2(-s * 0.62, 0.0), Vector2(s * 1.24, s * 0.9)), ink)
	draw_set_transform_matrix(_xf)
	if has_label:
		var font := ThemeDB.fallback_font
		var text := tr(label)
		var fs := UiKit.fit_size(font, text, d * 0.8, font_size, 14)
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var pos := Vector2(c.x - ts.x / 2.0, c.y + d * 0.33 + ts.y * 0.35)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
