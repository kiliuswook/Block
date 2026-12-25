extends Control
## 모바일 로비 — 페이지 여럿을 가로로 나란히 두고 좌우로 넘긴다 (docs/systems/lobby.md).
##
## 슬롯(`slots[i]`, 화면 크기 Control)에 페이지를 담는다. 손가락을 따라 움직이다 놓으면
## 가까운 페이지로 붙고, 빠르게 튕기면 그 방향 이웃으로 간다. `goto(i)`는 미끄러져 이동.
## 방향 판정: 처음 SWIPE_START 만큼 움직인 축이 가로일 때만 넘긴다 — 세로면 목록 스크롤
## (DragScroll, `yield_horizontal`) 몫이고, 가로로 끄는 요소(슬라이더 등) 위에서 시작한 누름도
## 넘기지 않는다. 넘기기 시작하면 손가락 아래 버튼은 신호를 막아 눌린 것으로 치지 않는다.
## 화면 밖 슬롯은 숨겨 그리기·연출이 돌지 않게 한다.
## (class_name 없음 — preload)

signal page_changed(index: int)

const SWIPE_START := 12.0  # 이만큼 움직여야 방향을 정한다
const FLICK_SPEED := 650.0  # px/s — 이보다 빠르게 놓으면 이웃 페이지로
const SNAP_TIME := 0.24
const CONTENT_IN := 0.15  # 새 탭 내용이 떠오르는 시간 (docs/art/ui_motion.md TAB)
const UiMotion := preload("res://core/scripts/ui_motion.gd")
var _goto_gen := 0
const EDGE_PULL := 0.3  # 양 끝에서 더 끌면 이 비율만큼만 따라온다

var page := 0
var slots: Array[Control] = []
## 참이면 넘기지 않는다 (위를 덮은 페이지·팝업이 있을 때 — 타이틀이 준다).
var blocked: Callable = func() -> bool: return false
## 넘기기를 시작할 수 있는 자리 (화면 좌표) — 위·아래 바를 뺀 본문. 비면 이 Control 전체.
var swipe_rect := Rect2()

var _strip: Control
var _x := 0.0  # 띠의 가로 위치 (0 = 첫 페이지, -w = 둘째 …)
var _press := false
var _yield := false
var _dragging := false
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _last_t := 0
var _vel := 0.0
var _blocked: Array[BaseButton] = []
var _tw: Tween


func setup(count: int, area: Vector2, first: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = area
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strip)
	for i in count:
		var s := Control.new()
		s.name = "Slot%d" % i
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.position = Vector2(i * area.x, 0.0)
		s.size = area
		_strip.add_child(s)
		slots.append(s)
	page = first
	_set_x(-first * area.x)


## 페이지 i로 (animate = 미끄러져).
func goto(i: int, animate := true) -> void:
	i = clampi(i, 0, slots.size() - 1)
	var changed := i != page
	page = i
	if _tw != null:
		_tw.kill()
	if changed:
		page_changed.emit(i)  # 들어설 페이지를 먼저 새로 그린다(상점은 무겁다)
	if animate and is_inside_tree() and changed and not _dragging and not UiMotion._skip():
		# 2026-12-25 UI/UX 2차: 무거운 새로 그리기가 든 프레임 다음에 미끄러지기 시작 — 그 프레임의 긴 시간이
		# 트윈 첫 칸에 들어가 띠가 거의 순간 이동했다. 새 페이지 내용은 0.15초에 걸쳐 떠오른다.
		var gen := _goto_gen + 1
		_goto_gen = gen
		await get_tree().process_frame
		if gen != _goto_gen or not is_inside_tree():
			return
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(_set_x, _x, -i * size.x, SNAP_TIME)
		if i < slots.size() and slots[i] is CanvasItem:
			var sl := slots[i] as CanvasItem
			sl.modulate.a = 0.55
			var tw2 := create_tween()
			tw2.tween_property(sl, "modulate:a", 1.0, CONTENT_IN).set_delay(SNAP_TIME * 0.25)
	elif animate and is_inside_tree():
		_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_method(_set_x, _x, -i * size.x, SNAP_TIME)
	else:
		_set_x(-i * size.x)


## 지금 페이지 내용이 0.15 초에 떠오른다 — 덮었던 설정·업적 화면이 닫힐 때 (2026-12-25 UI/UX 2차, ui_motion.md PAGE).
func content_in() -> void:
	if page < 0 or page >= slots.size() or UiMotion._skip() or not is_inside_tree():
		return
	var sl := slots[page]
	sl.modulate.a = 0.55
	create_tween().tween_property(sl, "modulate:a", 1.0, CONTENT_IN)


## 지금 띠 위치를 페이지 단위로 (2.0 = 셋째 페이지에 딱 붙음). 탭 바가 강조를 따라 움직인다.
func position_pages() -> float:
	return -_x / maxf(size.x, 1.0)


func moving() -> bool:
	return _dragging or (_tw != null and _tw.is_running())


func _set_x(x: float) -> void:
	_x = x
	if _strip == null:
		return
	_strip.position.x = roundf(x)
	for i in slots.size():
		var left := i * size.x + x
		slots[i].visible = left < size.x - 0.5 and left + size.x > 0.5


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_unblock()
			var zone := swipe_rect if swipe_rect.has_area() else get_global_rect()
			# 레일 로비는 UI 층이 밀려 있다 — 화면 좌표를 층 좌표로 바꿔 잰다
			_press = zone.has_point(get_canvas_transform().affine_inverse() * event.position) 					and not blocked.call()
			_yield = _press and _starts_on_range()
			_dragging = false
			_start = event.position
			_last = event.position
			_last_t = Time.get_ticks_msec()
			_vel = 0.0
		elif _press:
			_press = false
			if _dragging:
				_dragging = false
				_release()
				_unblock.call_deferred()
	elif event is InputEventMouseMotion and _press and not _yield:
		var d: Vector2 = event.position - _start
		if not _dragging:
			if d.length() < SWIPE_START:
				return
			if absf(d.x) <= absf(d.y):
				_yield = true  # 세로 — 목록 스크롤 몫
				return
			_dragging = true
			if _tw != null:
				_tw.kill()
			_block_buttons_at(_start)
		var dx: float = event.position.x - _last.x
		var lo := -(slots.size() - 1) * size.x
		var nx := _x + dx
		if nx > 0.0 or nx < lo:
			nx = _x + dx * EDGE_PULL
		_set_x(nx)
		var now := Time.get_ticks_msec()
		var dt := maxf(0.001, (now - _last_t) / 1000.0)
		_vel = lerpf(_vel, dx / dt, 0.5)
		_last_t = now
		_last = event.position
		get_viewport().set_input_as_handled()


func _release() -> void:
	var at := -_x / size.x
	var target := int(roundf(at))
	if Time.get_ticks_msec() - _last_t > 120:
		_vel = 0.0  # 멈췄다가 놓았다
	if _vel <= -FLICK_SPEED:
		target = int(floorf(at)) + 1
	elif _vel >= FLICK_SPEED:
		target = int(ceilf(at)) - 1
	goto(clampi(target, page - 1, page + 1) if absf(at - page) < 1.0 else target)


## 가로로 끄는 요소(슬라이더·가로 스크롤바) 위에서 시작한 누름은 페이지를 넘기지 않는다.
func _starts_on_range() -> bool:
	var c: Node = get_viewport().gui_get_hovered_control()
	while c != null and c != self:
		if c is Slider or c is HScrollBar:
			return true
		c = c.get_parent()
	return false


func _block_buttons_at(pos: Vector2) -> void:
	for c in find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() 				and (b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)).has_point(pos):
			b.set_block_signals(true)
			_blocked.append(b)


func _unblock() -> void:
	for b in _blocked:
		if is_instance_valid(b):
			b.set_block_signals(false)
	_blocked.clear()
