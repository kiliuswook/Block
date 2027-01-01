extends Node
## 목록(ScrollContainer)을 손가락이나 마우스로 끌어서 스크롤한다. 놓으면 관성으로 조금 더 간다.
## 버튼 위에서 시작해도 DRAG_START 이상 움직이면 스크롤로 보고 그 버튼은 눌리지 않는다.
## 화면 루트에 하나만 붙이면 그 아래 모든 스크롤 영역을 맡는다. 위를 덮은 팝업이 있으면
## 뒤의 목록은 끌지 않는다(`_covered()`). (class_name 없음 — preload)

const DRAG_START := 8.0
const FRICTION := 6.0  # 클수록 관성이 빨리 멈춘다

## 참이면 처음 움직임이 가로 쪽일 때 목록을 끌지 않고 놓아준다 — 모바일 로비처럼 페이지를
## 좌우로 넘기는 화면(`mobile/ui/lobby_pager.gd`)이 그 손짓을 받는다.
var yield_horizontal := false

var _bar: ScrollBar
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _dragging := false
var _vel := 0.0  # 초당 스크롤 양
var _last_t := 0
var _fling_bar: ScrollBar
var _blocked: Array[BaseButton] = []


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_unblock()
			_bar = _find_bar(event.position)
			_start = event.position
			_last = event.position
			_dragging = false
			_vel = 0.0
			_fling_bar = null
			_last_t = Time.get_ticks_msec()
		else:
			if _dragging:
				# 떼기는 GUI로 그대로 보내 눌림 상태를 풀되, 신호를 막아 둔 버튼은 반응하지 않는다.
				if Time.get_ticks_msec() - _last_t < 100:
					_fling_bar = _bar
				else:
					_vel = 0.0
				_unblock.call_deferred()
			_dragging = false
			_bar = null
	elif event is InputEventMouseMotion and _bar != null:
		if not is_instance_valid(_bar):
			_bar = null
			return
		if not _dragging and event.position.distance_to(_start) >= DRAG_START:
			var d: Vector2 = event.position - _start
			if yield_horizontal and absf(d.x) > absf(d.y):
				_bar = null  # 가로 손짓 — 페이지 넘기기 몫
				return
			_dragging = true
			_block_button_at(_start)
			# A collapsed shelf can fill less than one screen. Only a new pull,
			# never inertia or the viewport resizing, should expand it.
			if d.y>0 and _bar.value<=0 and _bar.has_meta("pull_at_top"):
				var pull: Callable = _bar.get_meta("pull_at_top")
				if pull.is_valid(): pull.call()
		if _dragging:
			# 팝업은 통째로 확대돼 있을 수 있다 — 화면에서 움직인 만큼만 따라오게 나눈다.
			var dy: float = (event.position.y - _last.y) \
					/ maxf(0.05, _bar.get_global_transform().get_scale().y)
			_bar.value -= dy
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, (now - _last_t) / 1000.0)
			_vel = lerpf(_vel, -dy / dt, 0.5)
			_last_t = now
			get_viewport().set_input_as_handled()
		_last = event.position


func _process(delta: float) -> void:
	if _dragging or _fling_bar == null:
		return
	if not is_instance_valid(_fling_bar) or absf(_vel) < 10.0:
		_fling_bar = null
		_vel = 0.0
		return
	var before := _fling_bar.value
	_fling_bar.value += _vel * delta
	if is_equal_approx(before, _fling_bar.value):
		_vel = 0.0  # 끝에 닿음
	_vel *= exp(-FRICTION * delta)


## 끌기 시작하면 손가락 아래 버튼의 신호를 잠시 막아, 손을 떼도 눌린 것으로 치지 않는다.
func _block_button_at(pos: Vector2) -> void:
	var area := _bar.get_parent() as Control
	if area == null:
		return
	for c in area.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() and _hit(b, pos):
			b.set_block_signals(true)
			_blocked.append(b)


func _unblock() -> void:
	for b in _blocked:
		if is_instance_valid(b):
			b.set_block_signals(false)
	_blocked.clear()


func _find_bar(pos: Vector2) -> ScrollBar:
	var best: ScrollBar = null
	for c in get_parent().find_children("*", "ScrollContainer", true, false):
		var sc := c as ScrollContainer
		if not sc.is_visible_in_tree() or not _hit(sc, pos):
			continue
		var bar := sc.get_v_scroll_bar()
		# 스크롤바를 직접 잡은 것은 엔진에 맡긴다.
		if bar.is_visible_in_tree() and _hit(bar, pos):
			continue
		if (bar.max_value <= bar.page and not bar.has_meta("pull_at_top")) or _covered(sc, pos):
			continue
		best = bar
	return best


## 이 영역보다 나중에 그려지는(위에 덮인) 무언가가 그 자리를 막고 있는가.
func _covered(sc: Control, pos: Vector2) -> bool:
	var n: Node = sc
	var root := get_parent()
	while n != null and n != root:
		var p := n.get_parent()
		for i in range(n.get_index() + 1, p.get_child_count()):
			if _blocks(p.get_child(i), pos):
				return true
		n = p
	return false


func _blocks(n: Node, pos: Vector2) -> bool:
	if n is CanvasLayer:
		if not (n as CanvasLayer).visible:
			return false
	elif n is Control:
		var c := n as Control
		if not c.is_visible_in_tree():
			return false
		if c.mouse_filter == Control.MOUSE_FILTER_STOP and _hit(c, pos):
			return true
	else:
		return false
	for ch in n.get_children():
		if _blocks(ch, pos):
			return true
	return false


## 화면 좌표 pos 가 컨트롤 위에 있나 — UI 층이 밀려 있어도(PC 가로 로비의 왼쪽 레일) 맞게 잰다.
static func _hit(c: Control, pos: Vector2) -> bool:
	return (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(pos)
