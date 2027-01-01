extends RefCounted
## Presentation only. Atlas cells are 64 game units. All origins are board-local.
const CLOUD := preload("res://mobile/coop/jelly_fx/cloud.png")
const FIRE := preload("res://mobile/coop/jelly_fx/fire.png")
const ARC := preload("res://mobile/coop/jelly_fx/bolt.png")
const IMPACT := preload("res://mobile/coop/jelly_fx/hit.png")
const BURST := {
	0: preload("res://mobile/coop/jelly_fx/burst0.png"),
	1: preload("res://mobile/coop/jelly_fx/burst1.png"),
	4: preload("res://mobile/coop/jelly_fx/burst4.png"),
	5: preload("res://mobile/coop/jelly_fx/burst5.png"),
	6: preload("res://mobile/coop/jelly_fx/burst6.png"),
	7: preload("res://mobile/coop/jelly_fx/burst7.png"),
	8: preload("res://mobile/coop/jelly_fx/burst8.png")
}

static func _src(i: int, size: Vector2) -> Rect2:
	return Rect2(Vector2(i % 4, floori(i / 4.0)) * size, size)

func cloud(ci: CanvasItem, at: Vector2, left: float, duration: float) -> void:
	var frame := clampi(floori((1.0 - left / duration) * 16.0), 0, 15)
	ci.draw_texture_rect_region(CLOUD, Rect2(at - Vector2.ONE * 54, Vector2.ONE * 108), _src(frame, Vector2.ONE * 144))

func fire(ci: CanvasItem, at: Vector2, dir: int, alpha: float, clock: float) -> void:
	var frame := floori(clock * 32.0) % 12
	ci.draw_set_transform(at, 0.0, Vector2(dir, 1))
	ci.draw_texture_rect_region(FIRE, Rect2(-103,-56,144,112).abs(), _src(frame, Vector2(144,112)), Color(1,1,1,alpha))
	ci.draw_set_transform(Vector2.ZERO)

func bolt(ci: CanvasItem, at: Vector2, end: float, elapsed: float, k: float) -> void:
	var i := floori(elapsed * 16) % 4
	var y := at.y
	var tint := Color(1,1,1,minf(1.0, k * 1.6))
	while y < end:
		var h := minf(128.0, end - y)
		var src := _src(i, Vector2(64,128))
		src.size.y = h
		ci.draw_texture_rect_region(ARC, Rect2(at.x-32,y,64,h), src, tint)
		y += 128
		i = (i+1) % 4
	if end > at.y:
		ci.draw_texture_rect_region(IMPACT, Rect2(at.x-56,end-54,112,64), _src(clampi(floori((1-k)*4),0,3),Vector2(112,64)), tint)

func burst(ci: CanvasItem, center: Vector2, id: int, progress: float, width: float) -> void:
	# IDs 0 and 1..4 are lethal, 5..8 are block-only. Duplicate shapes share sheets.
	var sheet: Texture2D = BURST[1 if id == 2 else (0 if id == 3 else id)]
	var size := Vector2.ONE * (sheet.get_width() / 4.0)
	var src := _src(clampi(floori(progress * 16), 0, 15), size)
	var box := Rect2(center-size*0.5,size)
	var visible := box.intersection(Rect2(0,box.position.y,width,size.y))
	if visible.has_area():
		ci.draw_texture_rect_region(sheet,visible,Rect2(src.position+visible.position-box.position,visible.size))


# Preview 146 B. Cache the two faces and their vertex gradients across frames.
var _timer_cases: Array[StyleBoxFlat] = []
var _timer_points := PackedVector2Array()
var _timer_colors: Array[PackedColorArray] = []

func _prepare_timer() -> void:
	for corner in 4:
		var center := Vector2(16 if corner in [0,3] else -16, 8 if corner < 2 else -8)
		for step in 9:
			_timer_points.append(center + Vector2.from_angle((corner + step / 8.0) * PI * 0.5) * 10.0)
	for hot in [false,true]:
		var shell := StyleBoxFlat.new()
		shell.bg_color = Color("a6244a" if hot else "b64a33")
		shell.border_color = Color("251a3b")
		shell.set_border_width_all(4)
		shell.set_corner_radius_all(15)
		_timer_cases.append(shell)
		var top := Color("ff9084" if hot else "ffe987")
		var bottom := Color("f63349" if hot else "ffab33")
		var colors := PackedColorArray()
		for point in _timer_points:
			colors.append(top.lerp(bottom, (point.y + 19.0) / 39.0))
		_timer_colors.append(colors)

func plant_timer(ci: CanvasItem, at: Vector2, left: float, font: Font) -> void:
	if _timer_cases.is_empty():
		_prepare_timer()
	var seconds := ceili(left)
	var phase := seconds - left
	var hot := seconds == 1
	var u := maxf(0.0, 1.0 - phase / 0.23)
	var pulse := sin(u * PI) * u
	var beat := (1.0 - cos(phase * TAU * 2.0)) * 0.5 if hot else 0.0
	var scale := (1.0 + 0.145 * pulse + 0.065 * beat) * Vector2(1.0 + 0.05 * pulse, 1.0 - 0.05 * pulse)
	ci.draw_set_transform(at + Vector2(0,-56 - 3 * pulse), 0.0, scale)
	ci.draw_style_box(_timer_cases[int(hot)], Rect2(-30,-22,60,49))
	ci.draw_polygon(_timer_points, _timer_colors[int(hot)])
	var shine := Color("fff8ce")
	ci.draw_line(Vector2(-17,-13), Vector2(-10,-13), shine, 3.4, true)
	for x in [-17,-10,-6]:
		ci.draw_circle(Vector2(x,-13), 1.45 if x == -6 else 1.7, shine, true, -1, true)
	var label := str(seconds)
	var ink := Color("251a3b")
	var pos := Vector2(-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x * 0.5,13)
	if hot:
		ci.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,34,2,ink)
	ci.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,34,Color.WHITE if hot else ink)
	ci.draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


func warning(ci: CanvasItem, center: Vector2, offsets: Array, width: float, blink: float, rim_only := false, floor_y := INF) -> void:
	for d: Vector2i in offsets:
		var p := center + Vector2(d)*64.0
		if p.x < 0 or p.x >= width:
			continue
		if not rim_only:
			ci.draw_rect(Rect2(p-Vector2.ONE*32,Vector2.ONE*64),Color(1,.31,.22,.12+.18*blink))
		for axis: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v := Vector2(axis)
			var edge := p+v*32
			if rim_only and edge.y >= floor_y:
				continue
			if offsets.has(d+axis) and edge.x > 0 and edge.x < width:
				continue
			var side := v.orthogonal()*32
			ci.draw_line(edge-side-v*3,edge+side-v*3,Color("ff4e36"),6)
			ci.draw_line(edge-side-v,edge+side-v,Color("ffd298"),2)



# Study 175 B. Cache geometry in piece-local coordinates, never by world height.
const RIM_DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var _landing_paths := {}

func landing_rim(canvas: CanvasItem, cells: Array, progress: float, unit: float) -> void:
	if cells.is_empty():
		return
	var origin: Vector2i = cells[0]
	var local := []
	for c: Vector2i in cells:
		local.append(c - origin)
	if not _landing_paths.has(local):
		_landing_paths[local] = _make_rims(local, unit)
	var shift := Transform2D(0.0, Vector2(origin) * unit)
	for path: PackedVector2Array in _landing_paths[local]:
		var line: PackedVector2Array = shift * path
		canvas.draw_polyline(line, Color("ffcb53", 0.66 * (1.0 - progress * 0.5)), 6.0, true)
		canvas.draw_polyline(line, Color("fffad2", 0.95 - progress * 0.42), 3.0, true)
		var tip := line[mini(int(line.size() * progress), line.size() - 1)]
		canvas.draw_circle(tip, 4.0, Color("fffcee", 0.98), true, -1, true)


func _make_rims(local: Array, unit: float) -> Array:
	# A missing cell can split a piece, even into diagonally touching islands.
	var remaining := local.duplicate()
	var paths := []
	while not remaining.is_empty():
		var group := [remaining.pop_back()]
		var cursor := 0
		while cursor < group.size():
			var here: Vector2i = group[cursor]
			cursor += 1
			for dir: Vector2i in RIM_DIRS:
				if remaining.has(here + dir):
					remaining.erase(here + dir)
					group.append(here + dir)
		var edges := {}
		for pos: Vector2i in local:
			if not group.has(pos):
				continue
			var corners := [pos, pos + Vector2i.RIGHT, pos + Vector2i.ONE, pos + Vector2i.DOWN]
			for side in 4:
				if not group.has(pos + RIM_DIRS[side]):
					edges[corners[side]] = corners[(side + 1) % 4]
		var vertex: Vector2i = edges.keys()[0]
		var raw := PackedVector2Array()
		for i in edges.size():
			raw.append(Vector2(vertex) * unit)
			vertex = edges[vertex]
		var path := PackedVector2Array()
		for i in raw.size():
			var cur := raw[i]
			var incoming := (cur - raw[i - 1]).normalized()
			var outgoing := (raw[(i + 1) % raw.size()] - cur).normalized()
			if incoming == outgoing:
				continue
			var corner := cur + (incoming + outgoing).rotated(PI / 2.0) * 2.7
			var radius := 9.0 if incoming.cross(outgoing) > 0.0 else 5.0
			for j in 6:
				var a := j / 5.0
				path.append(corner - incoming * radius * (1.0 - a) * (1.0 - a) + outgoing * radius * a * a)
		path.append(path[0])
		paths.append(path)
	return paths

