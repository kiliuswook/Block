extends Control
## 좌우 이동 패드 — ◀ ▶ 두 칸이 붙은 알약 하나. 엄지를 떼지 않고 왼쪽 반에서
## 오른쪽 반으로 미끄러지면 방향이 바로 바뀌고(격투 게임의 슬라이드 패드),
## 한 번 잡힌 손가락은 패드 밖으로 흘러도 **놓기 전까지 붙잡는다** — 화면을
## 안 보고 누르는 자리라 조금 빗나가도 이동이 끊기면 안 된다. 같은 쪽을 두 번
## 두드리면 그대로 대시(`player.gd`의 더블탭)가 된다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const BEVEL := 10.0
const HIT_MARGIN := 16.0
# Half of the 8-unit gap between the two 82-unit portrait keys.
const CENTER_HALF_RATIO := 4.0 / 172.0
const ACTIONS := {-1: "move_left", 1: "move_right"}

const TouchFx := preload("res://core/scripts/touch_fx.gd")
const ARROW_KICK := 0.16  # 누른 쪽 화살표가 그 방향으로 튀는 거리 (패드 높이 배)
const PAD_SQUASH := 0.07  # 누를 때 알약이 납작해지는 몫

const MOUSE := -100  # 마우스 왼쪽 버튼 (세로 화면만 — PC에서 모바일판을 해 보기)

## 남이 대신 정한 눌린 쪽 (조작 2안 — 입력은 touch_gesture.gd가 받고 여기는 그리기만).
var forced_dir := 0:
	set(v):
		if v != forced_dir:
			forced_dir = v
			if v != 0:
				_kick(v)
			queue_redraw()
## 터치 index → 방향(-1/1). 손가락 둘이 양쪽을 따로 누를 수도 있다.
var _touches: Dictionary = {}
## 턴 규칙: 지금 무엇을 움직이나 — "block"(블록 색 + 블록 그림) / "cat"(발바닥) / ""(예전 그대로).
var look := ""
var look_color := Color("f7861d")
## 누름 연출 (2026-12-06): 방향마다 누른 뒤 지난 시간 + 튀는 블록 조각.
var _t_up := {-1: 9.0, 1: 9.0}
var _t_kick := {-1: 9.0, 1: 9.0}
var _fx := TouchFx.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and not _touches.has(event.index) and _hit(event.position):
			_set_dir(event.index, _dir_at(event.position, event.index))
		elif not event.pressed and _touches.has(event.index):
			_set_dir(event.index, 0)
	elif event is InputEventScreenDrag:
		if _touches.has(event.index):
			_set_dir(event.index, _dir_at(event.position, event.index))
		elif _hit(event.position):
			_set_dir(event.index, _dir_at(event.position, event.index))
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse(event as InputEventMouse)


## 터치가 흉내 낸 마우스(DEVICE_ID_EMULATION)는 위에서 걸렀다.
func _mouse(event: InputEventMouse) -> void:
	var vp := get_viewport_rect().size
	if vp.x >= vp.y or not is_visible_in_tree():
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and _hit(mb.position):
			# Keep a neutral mouse press so dragging out of the gap also works.
			_set_dir(MOUSE, _dir_at(mb.position))
			_touches.get_or_add(MOUSE, 0)
		elif not mb.pressed and _touches.has(MOUSE):
			_set_dir(MOUSE, 0)
	elif _touches.has(MOUSE):
		_set_dir(MOUSE, _dir_at(event.position) if event.button_mask & MOUSE_BUTTON_MASK_LEFT else 0)


func _hit(p: Vector2) -> bool:
	return get_global_rect().grow(0.0 if play_painter.is_valid() else HIT_MARGIN).has_point(p)


func _dir_at(p: Vector2, index := MOUSE) -> int:
	var dx := p.x - get_global_rect().get_center().x
	if play_painter.is_valid() and absf(dx) <= size.x * CENTER_HALF_RATIO:
		# Keep only this finger's direction. Starting in the gap is neutral.
		return int(_touches.get(index, 0))
	return -1 if dx < 0.0 else 1


## 손가락 하나의 방향을 갱신한다. 방향이 바뀌면 이전 액션을 놓고 새 액션을 누른다
## (다른 손가락이 아직 그쪽을 누르고 있으면 놓지 않는다).
func _set_dir(index: int, dir: int) -> void:
	var prev: int = _touches.get(index, 0)
	if prev == dir:
		if dir == 0:
			_touches.erase(index)
		return
	if dir == 0:
		_touches.erase(index)
	else:
		_touches[index] = dir
	if prev != 0 and not _held(prev):
		if play_painter.is_valid():
			_t_up[prev] = 0.0
			set_process(true)
		_send(ACTIONS[prev], false)
	if dir != 0 and _count(dir) == 1:
		_send(ACTIONS[dir], true)
		if forced_dir != dir:
			_kick(dir)
	queue_redraw()


## 한쪽이 새로 눌렸다: 그쪽 화살표가 튀고 알약 끝에서 블록 조각이 그 방향으로 튄다.
func _kick(dir: int) -> void:
	_t_kick[dir] = 0.0
	_t_up[dir] = 9.0
	var h := size.y - BEVEL
	var at := Vector2(size.x / 2.0 + dir * size.x * 0.3, 4.0)
	var col := look_color if look == "block" else UiKit.ORANGE
	_fx.burst(at, 4, -PI / 2.0 + dir * 0.75, 1.3, 620.0, [col, col.lightened(0.35), UiKit.WHITE],
			maxf(h * 0.13, 11.0))
	set_process(true)


func _process(delta: float) -> void:
	for d: int in [-1, 1]:
		_t_up[d] = float(_t_up[d]) + delta
		_t_kick[d] = float(_t_kick[d]) + delta
	var busy := _fx.step(delta)
	if not busy and minf(_t_up[-1], _t_up[1]) > TouchFx.SPRING_TIME and float(_t_kick[-1]) > TouchFx.SPRING_TIME 			and float(_t_kick[1]) > TouchFx.SPRING_TIME:
		set_process(false)
	queue_redraw()


func _held(dir: int) -> bool:
	return _count(dir) > 0


func _lit(dir: int) -> bool:
	return forced_dir == dir or _held(dir)


func _count(dir: int) -> int:
	var n := 0
	for d: int in _touches.values():
		if d == dir:
			n += 1
	return n


func _send(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_EXIT_TREE:
		for i: int in _touches.keys():
			_set_dir(i, 0)


# --- 그리기 --------------------------------------------------------------------


## Optional presenter; input and the existing user layout remain owned by this control.
var play_painter: Callable

func _draw() -> void:
	if play_painter.is_valid():
		play_painter.call(self)
		return
	var h := size.y - BEVEL
	var r := h / 2.0
	var w := size.x
	var p := maxf(TouchFx.spring(_t_kick[-1]), TouchFx.spring(_t_kick[1]))
	TouchFx.squash(self, Vector2(w / 2.0, size.y), 1.0 + PAD_SQUASH * 0.6 * p, 1.0 - PAD_SQUASH * p)
	# 아래 두께 → 흰 알약 → 눌린 반쪽 → 잉크 외곽선.
	var jelly := UiKit.jelly_on()
	if jelly:  # 젤리 스킨: 흰 젤리 알약 (블록 차례는 블록 색으로 물든다), 눌린 쪽은 반투명 색
		UiKit.draw_jelly(self, "btn_white", Rect2(0.0, 0.0, w, size.y), false, h * 0.48, 0.0,
				Color.WHITE.lerp(look_color, 0.3) if look == "block" else Color.WHITE)
		for dir: int in [-1, 1]:
			if _lit(dir):
				_half(dir, w, h, _flash(dir, Color(look_color if look == "block" else UiKit.ORANGE, 0.45)))
	else:
		_pill(Vector2(0.0, BEVEL), w, h, UiKit.INK.lerp(UiKit.WHITE, 0.72))
		_pill(Vector2.ZERO, w, h, UiKit.WHITE)
		if look == "block":
			_pill(Vector2.ZERO, w, h, UiKit.WHITE.lerp(look_color, 0.28))
		for dir: int in [-1, 1]:
			if _lit(dir):
				_half(dir, w, h, _flash(dir, look_color if look == "block" else UiKit.ORANGE))
		_pill_outline(Vector2.ZERO, w, h, UiKit.INK)
	if look == "":
		# 가운데 구분선
		draw_line(Vector2(w / 2.0, h * 0.22), Vector2(w / 2.0, h * 0.78),
				Color(UiKit.INK, 0.25), 3.0)
	else:
		_draw_look(Vector2(w / 2.0, h / 2.0), h * 0.2)
	# ◀ ▶ 화살표
	var s := h * 0.24
	for dir: int in [-1, 1]:
		var k := TouchFx.spring(_t_kick[dir])
		var c := Vector2(w / 2.0 + dir * (w * 0.25 + h * ARROW_KICK * k), h / 2.0)
		var col: Color = UiKit.skin_opt("pad_ink") if jelly else UiKit.INK  # 토이 스킨은 파란 화살표
		var sz := s * (1.0 + 0.18 * k)
		var tri := PackedVector2Array([c + Vector2(dir * sz, 0.0), c + Vector2(-dir * sz * 0.7, -sz * 0.9),
				c + Vector2(-dir * sz * 0.7, sz * 0.9)])
		draw_colored_polygon(tri, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if TouchFx.key_chips_on():  # PC용 플레이 게임즈: 키보드 키 칩 (2026-12-16, play_pc.md 12절)
		var fs := int(clampf(h * 0.17, 16.0, 26.0))
		for dir: int in [-1, 1]:
			TouchFx.draw_key_chip(self, Vector2(w / 2.0 + dir * w * 0.25, h - fs * 0.3),
					TouchFx.key_label("move_left" if dir < 0 else "move_right"), fs)
	_fx.draw_bits(self)


## 막 눌린 쪽은 잠깐 하얗게 번쩍였다가 제 색으로 돌아온다.
func _flash(dir: int, col: Color) -> Color:
	var k := TouchFx.fade(_t_kick[dir], 0.18)
	return col.lerp(Color(UiKit.WHITE, col.a), k * 0.7)


## 가운데 배지: 블록 차례 = 작은 블록(2×2 칸), 냥이 차례 = 발바닥.
func _draw_look(c: Vector2, s: float) -> void:
	draw_circle(c, s * 1.45, UiKit.INK)
	draw_circle(c, s * 1.45 - 4.0, UiKit.WHITE)
	if look == "block":
		var k := s * 0.62
		for i in 4:
			var at := c + Vector2((i % 2) * k - k, (i / 2) * k - k)
			draw_rect(Rect2(at + Vector2(1.5, 1.5), Vector2(k - 3.0, k - 3.0)), look_color)
			draw_rect(Rect2(at + Vector2(1.5, 1.5), Vector2(k - 3.0, k - 3.0)), UiKit.INK, false, 2.5)
	else:
		draw_circle(c + Vector2(0.0, s * 0.28), s * 0.46, UiKit.INK)
		for i in 3:
			var a := -PI / 2.0 + (float(i) - 1.0) * 0.72
			draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.66 + Vector2(0.0, s * 0.12), s * 0.2, UiKit.INK)


## 알약(양 끝이 반원인 가로 막대)을 채운다.
func _pill(at: Vector2, w: float, h: float, col: Color) -> void:
	var r := h / 2.0
	draw_circle(at + Vector2(r, r), r, col)
	draw_circle(at + Vector2(w - r, r), r, col)
	draw_rect(Rect2(at + Vector2(r, 0.0), Vector2(w - h, h)), col)


func _pill_outline(at: Vector2, w: float, h: float, col: Color) -> void:
	var r := h / 2.0
	var bw := float(UiKit.BORDER)
	var ri := r - bw / 2.0
	draw_arc(at + Vector2(r, r), ri, PI / 2.0, PI * 1.5, 24, col, bw, true)
	draw_arc(at + Vector2(w - r, r), ri, -PI / 2.0, PI / 2.0, 24, col, bw, true)
	draw_line(at + Vector2(r, bw / 2.0), at + Vector2(w - r, bw / 2.0), col, bw)
	draw_line(at + Vector2(r, h - bw / 2.0), at + Vector2(w - r, h - bw / 2.0), col, bw)


## 알약의 왼쪽/오른쪽 반만 색을 채운다 (눌린 쪽).
func _half(dir: int, w: float, h: float, col: Color) -> void:
	var r := h / 2.0
	if dir == -1:
		draw_circle(Vector2(r, r), r, col)
		draw_rect(Rect2(Vector2(r, 0.0), Vector2(w / 2.0 - r, h)), col)
	else:
		draw_circle(Vector2(w - r, r), r, col)
		draw_rect(Rect2(Vector2(w / 2.0, 0.0), Vector2(w / 2.0 - r, h)), col)
