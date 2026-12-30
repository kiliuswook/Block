extends Control
## 모든 고양이가 공유하는 방울꼬리. 위 3줄은 상승, 아래 3줄은 팝업의 작은 꼬리 동작.
const SHEET := preload("res://shared/assets/ui/ghost_e2.png")
const FRAMES := 24
const CELL := 192.0
var _time := 0.0


static func paint(canvas: CanvasItem, center: Vector2, width: float, phase: float,
		idle: bool, angle: float, opacity: float = 1.0) -> void:
	var frame := floori(phase * FRAMES) % FRAMES + (FRAMES if idle else 0)
	var source := Rect2(Vector2(frame % 8, floori(frame / 8.0)) * CELL, Vector2.ONE * CELL)
	canvas.draw_set_transform(center, angle, Vector2.ONE)
	canvas.draw_texture_rect_region(SHEET, Rect2(Vector2.ONE * (-width * 0.5), Vector2.ONE * width),
			source, Color(1.0, 1.0, 1.0, opacity))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visibility_changed.connect(_sync_visibility)


func _ready() -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	_time = 0.0
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	_time = fmod(_time + delta, 3.6)
	queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var bob := TAU * _time / 1.8
	var offset := Vector2(3.0 * sin(bob), 6.0 * cos(bob)) * side / 112.0
	paint(self, size * 0.5 + offset, side, _time / 1.2, true, deg_to_rad(3.0) * sin(bob))
