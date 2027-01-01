extends RefCounted
## A안 편집기의 한 칸은 100단위다. 각 오프셋은 확대 전에 적용한다.
const SCALE := 1.05
const BAND_Y := 7
const TIMER_Y := 5
const INK := Color("10153e")
var _body: Texture2D
var _spark: Texture2D
var _area := StyleBoxFlat.new()

func _texture(content: String, view: String, size: int) -> ImageTexture:
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s" stroke-linejoin="round" stroke-linecap="round">%s</svg>' % [size,size,view,content]
	var err := image.load_svg_from_string(svg)
	if err != OK:
		push_error("Dynamite SVG: " + error_string(err))
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _prepare() -> void:
	var art := '<path d="M51 20Q49 -5 77 3" fill="none" stroke="#10153e" stroke-width="10"/><path d="M51 20Q49 -5 77 3" fill="none" stroke="#ffb54a" stroke-width="5"/>'
	for j in [-1,1,0]:
		var y := 8 if j == 0 else 16
		art += '<g transform="translate(%d %d)"><rect x="-16" width="32" height="%d" rx="8" fill="#b71b42" stroke="#10153e" stroke-width="5"/><rect x="-13" y="3" width="20" height="%d" rx="5" fill="#ff4046"/><rect x="-10" y="9" width="5" height="66" rx="2" fill="#ff9992"/><rect x="-11" y="3" width="22" height="6" rx="3" fill="#ffb779"/></g>' % [50+28*j,y,97-y,88-y]
	art += '<g transform="translate(0 %d)"><rect x="2" y="35" width="96" height="33" rx="6" fill="#10153e" stroke="#10153e" stroke-width="3"/><rect x="5" y="41" width="90" height="6" rx="2" fill="#67668b"/><rect x="5" y="57" width="90" height="6" rx="2" fill="#67668b"/></g>' % BAND_Y
	art += '<rect x="18" y="%d" width="64" height="57" rx="10" fill="#10153e" stroke="#ffcb60" stroke-width="4"/>' % (23+TIMER_Y)
	_body = _texture(art,"-10 -10 120 120",240)
	_spark = _texture('<path d="M-16 -2L-7 -5 -8 -16 0 -9 9 -16 8 -6 18 -3 9 3 12 14 2 10 -7 18 -9 7 -18 6Z" fill="#ff6431" stroke="#10153e" stroke-width="3"/><circle r="8" fill="#ffed68"/><circle r="4" fill="white"/>',"-20 -20 40 40",80)
	_area.set_corner_radius_all(12)
	_area.set_border_width_all(4)

func draw(node: CanvasItem, center: Vector2, cell: float, seconds: float, alpha := 1.0, floor_y := INF) -> void:
	if _body == null:
		_prepare()
	var active := seconds >= 0.0
	var last := active and seconds <= 1.0
	var pulse := 0.5 + 0.5 * cos(seconds * TAU * (3.0 if last else 1.0))
	var unit := cell * SCALE / 100.0
	var tint := Color(1,1,1,alpha)
	if active:
		_area.bg_color = Color(1,0.31,0.3,0.07+0.11*pulse)
		_area.border_color = Color("ff422f") if last else Color("ff6660")
		var zone := Rect2(center - Vector2.ONE * cell * 1.5, Vector2.ONE * cell * 3)
		zone.end.y = minf(zone.end.y, floor_y - 1.0)
		node.draw_style_box(_area, zone)
		for i in 4:
			var corner := center + Vector2(-1.31,-1.31).rotated(i*PI/2)*cell
			if i >= 2:
				corner.y -= 3.0 * cell - zone.size.y
			var points := PackedVector2Array()
			for k in 9:
				points.append(corner + Vector2.from_angle(PI+i*PI/2+k*PI/16)*cell*0.15)
			points.insert(0, points[0] + Vector2(0, 0.19 * cell).rotated(i * PI / 2))
			points.append(points[-1] + Vector2(0.19 * cell, 0).rotated(i * PI / 2))
			node.draw_polyline(points, Color("902334"), 10, true)
			node.draw_polyline(points, Color("fff2cb") if last else Color("ffb989"), 6 + int(pulse * 2), true)
	node.draw_texture_rect(_body,Rect2(center-Vector2.ONE*60*unit,Vector2.ONE*120*unit),false,tint)
	var half := Vector2.ONE*20*unit*(0.82+0.19*pulse)
	node.draw_texture_rect(_spark,Rect2(center+Vector2(31,-47)*unit-half,half*2),false,tint)
	var label := str(maxi(1,ceili(seconds))) if active else "!"
	var font := preload("res://core/scripts/ui_kit.gd").font_bold()
	var size := roundi(42 * unit)
	# Center the digit inside the 57-unit window, leaving space for its outline.
	var pos := center + Vector2(0, 1.5 + TIMER_Y + 0.36 * 42) * unit
	pos.x -= font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
	var color := Color("ffcf55")*tint if last else tint
	node.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,1,color)
	node.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
