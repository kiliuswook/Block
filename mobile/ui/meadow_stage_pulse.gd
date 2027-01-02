extends Control
## Stage B. All positions use popup coordinates, independent of the screen scale.
const Motion := preload("res://core/scripts/ui_motion.gd")
const Rig := preload("res://core/scripts/cat_squeeze.gd")
const DURATION := 0.24
var progress := 1.0
var tween: Tween
var focus := Vector2.ZERO
var radius := 0.0
var card := Rect2()
var replay: Control

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visibility_changed.connect(func():
		if not is_visible_in_tree(): cancel())

func cancel() -> void:
	if tween: tween.kill()
	progress = 1
	replay = null
	queue_redraw()

func play(rect: Rect2,at: Vector2,r: float,clip: Control = null) -> void:
	cancel()
	if Motion._skip() or not is_visible_in_tree(): return
	card = rect
	focus = at
	radius = r
	replay = clip
	progress = 0
	tween = create_tween()
	tween.tween_method(func(t: float):
		progress = t
		queue_redraw(),0.0,1.0,DURATION)

# Compare adjacent tiers at the highest changed stage, also when stepping down.
# Read the same cropped tiles as the pet renderer without changing its pose cache.
func part_bounds(sprite: String,grade: int) -> Rect2:
	return changed_bounds(sprite,grade)

static func changed_bounds(sprite: String,grade: int) -> Rect2:
	if not Rig.Art235.has(sprite) and not Rig.Reviewed.DATA.has(sprite): return Rect2()
	var probe := Rig.new()
	probe._select_parts(sprite,grade-2)
	var before := {}
	for part in probe._parts: before[part.key] = true
	probe._select_parts(sprite,grade-1)
	var bounds := Rect2()
	for part in probe._parts:
		if before.has(part.key): continue
		for tile in part.tiles:
			var piece := Rect2(tile.x,tile.y,tile.w,tile.h)
			bounds = bounds.merge(piece) if bounds.has_area() else piece
	return bounds

func cat(sprite: String,grade: int,selected: int,side: bool) -> void:
	var rect := Rect2(19+81*(selected-1),390,75,99)
	var bounds := part_bounds(sprite,grade)
	var k := (86.0 if side else 114.0)/194.0
	var foot := Vector2(249,224) if side else Vector2(178,240)
	var r := clampf(bounds.size.length()*0.39,36,55)*k
	var at := foot+(bounds.get_center()-Rig.FOOT)*k
	at.y = clampf(at.y,69+r,243-r)
	at.x = clampf(at.x,185+r if side else 24+r,333-r)
	play(rect,at,r if bounds.has_area() else 0.0)

func sparkle(at: Vector2,size_px: float,opacity: float) -> void:
	if size_px<0.6: return
	var points := PackedVector2Array()
	for i in 8:
		points.append(at+Vector2.RIGHT.rotated(i*PI/4)*size_px*(0.32 if i%2 else 1.0)*Vector2(1,1.16))
	draw_colored_polygon(points,Color("ffea52",opacity))
	points.append(points[0])
	draw_polyline(points,Color("693c12",opacity),1.5,true)

func _draw() -> void:
	if progress>=1: return
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(17)
	edge.set_border_width_all(3)
	edge.border_color = Color("038cca",sin(PI*progress))
	draw_style_box(edge,card.grow(2))
	var q := clampf((progress-0.12)/0.88,0,1)
	var pulse := sin(q*PI)
	if pulse<0.01: return
	if radius>0:
		var r := radius*(0.7+0.51*q)
		draw_arc(focus,r,0,TAU,48,Color(1,1,1,pulse),4,true)
		draw_arc(focus,r,0,TAU,48,Color("ffb21a",pulse),2,true)
		sparkle(focus+radius*Vector2(0.63+0.33*q,-0.58-0.31*q),8*pulse,pulse)
	if is_instance_valid(replay) and replay.visible:
		var board = replay.get("_board")
		var vp := replay.get("_vp") as SubViewport
		if is_instance_valid(board) and is_instance_valid(board.player) and vp and vp.size.x>0 and vp.size.y>0:
			var pos: Vector2 = board.player.get_global_transform_with_canvas().origin
			pos = pos*replay.size/Vector2(vp.size)+Vector2(29,-10-12*q)
			if Rect2(Vector2.ZERO,replay.size).grow(-9).has_point(pos):
				sparkle(replay.position+pos,7*pulse,pulse)
