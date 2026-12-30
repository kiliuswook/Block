extends Node2D
## Only this small layer redraws for the ten-second breeze cycle.
const INK := Color("071043")
var elapsed := 0.0

func _ready() -> void:
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	set_process(is_visible_in_tree())

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, 10.0)
	queue_redraw()

func _draw() -> void:
	var w := TAU * elapsed / 10.0
	_stem(Vector2(-145, 9), 39, 0.25*sin(3*w) + 0.09*sin(6*w+0.4) + 0.035*sin(2*w), true)
	_stem(Vector2(144, 9), 53, 0.205*sin(3*w-0.85) + 0.085*sin(5*w-0.5), false)

func _leaf(p: Vector2, angle: float, color: Color) -> void:
	draw_set_transform(p, angle, Vector2(1.5, 1))
	draw_circle(Vector2.ZERO, 12, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 8, color, true, -1, true)

func _stem(base: Vector2, h: float, wind: float, sprout: bool) -> void:
	draw_set_transform(Vector2.ZERO)
	var end := base + Vector2(wind*h, -h + wind*wind*h*0.45)
	var mid := base + Vector2(0, -24)
	var last := base
	for i in range(1, 7):
		var f := i / 6.0
		var next := base.lerp(mid, f).lerp(mid.lerp(end, f), f)
		draw_line(last, next, INK, 7, true)
		last = next
	if sprout:
		_leaf(end + Vector2(-11,-4).rotated(wind), wind+0.48, Color("a8ef34"))
		_leaf(end + Vector2(12,-7).rotated(wind), wind-0.55, Color("7edd14"))
	else:
		_leaf(mid + Vector2(12 + wind*19,0), wind*0.7-0.52, Color("8bdc1a"))
		draw_set_transform(end, wind*1.25)
		for radius in [12, 7]:
			for j in 6:
				draw_circle(Vector2(0,13).rotated(TAU*j/6.0), radius, INK if radius == 12 else Color.WHITE, true, -1, true)
		draw_circle(Vector2.ZERO, 9, Color("ffca09"), true, -1, true)
