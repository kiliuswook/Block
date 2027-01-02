extends RefCounted
## 100-unit art coordinates. Draw in the caller's coordinate system (including NEXT).
const INK := Color("10153e")
const TEETH := Color("fff1cf")
var clock := 0.0
var _shapes := {}

func tick(delta: float) -> void:
	clock = fmod(clock + delta, 55.5)

func _box(node: CanvasItem, r: Rect2, box: Rect2, radius: int, color: Color) -> void:
	# Cache geometry rather than per-frame colours or warning alpha.
	var key := Vector3(box.size.x, box.size.y, radius)
	if not _shapes.has(key):
		var points := PackedVector2Array()
		var rad := Vector2.ONE * radius
		for i in 4:
			var corner := [Vector2(box.size.x,0), box.size, Vector2(0,box.size.y), Vector2.ZERO][i] as Vector2
			var center := corner + Vector2(rad.x if corner.x == 0 else -rad.x, rad.y if corner.y == 0 else -rad.y)
			for j in 6:
				points.append(center + Vector2.from_angle((i - 1 + j / 5.0) * PI * 0.5) * radius)
		_shapes[key] = points
	var scale := r.size.x / 100.0
	var tx := Transform2D(0.0, Vector2.ONE * scale, 0.0, r.position + box.position * scale)
	node.draw_colored_polygon(tx * (_shapes[key] as PackedVector2Array), color)

# One atlas for both poses and the movable pupils. Keep the board transform for riding cells.
const JAM_FACE := preload("res://mobile/coop/jam_face.svg")

func _jam(node: CanvasItem, r: Rect2, gaze: Vector2, tint: Color, closed: bool) -> void:
	var u := r.size.x * 0.01
	node.draw_texture_rect_region(JAM_FACE, r.grow(6.0 * u), Rect2(224 if closed else 0, 0, 224, 224), tint)
	if not closed:
		for x in [31, 69]:
			var center := r.position + (Vector2(x, 36) + gaze * 5.0) * u
			node.draw_texture_rect_region(JAM_FACE, Rect2(center - Vector2.ONE * 12 * u, Vector2.ONE * 24 * u),
					Rect2(464, 14, 48, 48), tint)


func paint(node: CanvasItem, r: Rect2, jam: bool, gaze: Vector2, tint := Color.WHITE, preview := false) -> void:
	var u := r.size.x / 100.0
	var p := r.position
	var ink := INK * tint
	var phase := floorf(p.x / r.size.x) * 0.12
	var closed := not preview and fposmod(clock + phase, 3.7) > 3.56
	if jam:
		_jam(node, r, gaze, tint, closed)
		return
	var edge := 4.0
	for side in range(4):
		var rot := side * PI * 0.5
		for i in 3:
			var x := 18.0 + i * 32.0
			var tip := -10.0 - 4.0 * (1 if i == 1 else 0)
			var triangle := PackedVector2Array([Vector2(x-15,edge), Vector2(x,tip), Vector2(x+15,edge)])
			for j in 3:
				triangle[j] = r.get_center() + (triangle[j] - Vector2(50,50)).rotated(rot) * u
			node.draw_colored_polygon(triangle, TEETH * tint)
			node.draw_polyline(triangle, ink, 3.5*u, true)
	_box(node,r,Rect2(0,0,100,100),20,ink)
	_box(node,r,Rect2(6,6,88,88),15,Color("5734ae")*tint)
	_box(node,r,Rect2(6,6,88,74),15,Color("9561ef")*tint)
	var shine := Vector2(15,16)
	node.draw_line(p+shine*u,p+(shine+Vector2(24,0))*u,Color.WHITE*tint,5*u,true)
	node.draw_circle(p+(shine+Vector2(33,0))*u,3*u,Color.WHITE*tint)
	for sign_x in [-1.0,1.0]:
		var eye := p + Vector2(50 + 19*sign_x,47)*u
		if closed:
			node.draw_line(eye-Vector2(11,0)*u,eye+Vector2(11,0)*u,ink,5*u,true)
		else:
			node.draw_circle(eye,18*u,ink,true,-1,true)
			node.draw_circle(eye,14*u,Color.WHITE*tint,true,-1,true)
			var look := gaze * 5.5
			var pupil := eye + look*u
			node.draw_circle(pupil,9*u,ink,true,-1,true)
			node.draw_circle(pupil-Vector2(2,3)*u,3*u,Color.WHITE*tint)
		node.draw_line(eye+Vector2(16*sign_x,-18)*u,eye+Vector2(-12*sign_x,-11)*u,ink,6*u,true)
		node.draw_line(eye+Vector2(-7,21)*u,eye+Vector2(7,21)*u,Color("ff91b4")*tint,5*u,true)



# Study 171 B. 48 heat levels and 16 burst frames. Eyes follow the live target.
const SPIKE_SHEET := preload("res://mobile/coop/spike_b172.png")
const POP_TIME := 0.43


func _frame(n: int) -> Rect2:
	return Rect2((n % 8) * 160, floori(n / 8.0) * 160, 160, 160)

func burst(node: CanvasItem, rect: Rect2, age: float) -> void:
	var size := rect.size * (160.0 / 88.0)
	node.draw_texture_rect_region(SPIKE_SHEET, Rect2(rect.get_center() - size * 0.5, size),
			_frame(48 + clampi(int(age * 16.0 / POP_TIME), 0, 15)))

func spike(node: CanvasItem, rect: Rect2, gaze: Vector2, preview: bool, left: float, mask: int) -> void:
	if preview:
		_mini(node,rect)
		return
	var t := clampf(1.0 - left * 0.5, 0.0, 1.0)
	var seed := floorf(rect.position.x / rect.size.x)
	var wave := TAU * (9.0 * t + 7.0 * t * t) + seed * 2.41 + rect.position.y * 0.01
	var shake := Vector2(sin(wave), 0.48 * sin(wave * 1.39)) * 4.0 * pow(t, 0.86)
	var bend := 0.7 * (0.078 * sin(PI * clampf((t-0.83)/0.12, 0, 1)) - 0.065 * smoothstep(0.94,1.0,t))
	var unit := rect.size.x * 0.01
	node.draw_set_transform(rect.get_center(),0,Vector2(1+bend,1-bend)*unit)
	for side in 4:
		if mask & (1 << side):
			continue
		var angle := side * PI * 0.5
		for i in (2):
			var x := -23 + 46*i
			var w := 22
			var a := Vector2(x-w,-44).rotated(angle)
			var b := Vector2(x,-65).rotated(angle)
			var c := Vector2(x+w,-44).rotated(angle)
			var points := PackedVector2Array([a,b,c])
			node.draw_colored_polygon(points, Color("fffdf1"))
			node.draw_colored_polygon(PackedVector2Array([a.lerp(c,0.32),b,c]), Color("ffda91"))
			node.draw_polyline(points,INK,4.6,true)
	var span := 16000.0/148.0
	node.draw_texture_rect_region(SPIKE_SHEET,Rect2(-span/2,-span/2,span,span),_frame(roundi(t*47)))
	var anger := smoothstep(0,1,t*1.35)
	var brow := smoothstep(0,1,(t-0.12)*1.37)
	var closed := t == 0 and fposmod(clock+seed*0.12,3.7)>3.56
	for sign_x in [-1.0,1.0]:
		var dx := float(sign_x)
		var eye := Vector2(dx*20,-2+3*anger+shake.y*0.25)+shake
		if closed:
			node.draw_line(eye-Vector2(11,0),eye+Vector2(11,0),INK,5.8,true)
		else:
			node.draw_circle(eye,19.5,INK,true,-1,true)
			node.draw_circle(eye,15.6,Color.WHITE,true,-1,true)
			var pupil := eye + gaze*Vector2(1-0.66*anger,1-0.8*anger)*5 + Vector2(-dx*2,1)*brow
			node.draw_circle(pupil,10.1-2.4*brow,INK,true,-1,true)
			node.draw_circle(pupil-Vector2(3,3),3.3,Color.WHITE)
			node.draw_circle(pupil+Vector2(2,3),1.4,Color("cabde9"))
		var cheek := Vector2(eye.x,22+shake.y)
		node.draw_line(cheek-Vector2(6,0),cheek+Vector2(6,0),Color("ffb188" if t>0.5 else "ff90b9"),5.5,true)
		if t>0:
			var outer := eye+Vector2(dx*15,-21-6*brow)
			var inner := eye+Vector2(-dx*15,-21+15*brow)
			var width := 5.4+3.4*anger
			var tint := Color(INK,smoothstep(0,1,t*4.5))
			node.draw_line(outer,inner,tint,width,true)
			node.draw_circle(outer,width/2,tint)
			node.draw_circle(inner,width/2,tint)
			if brow>0.3:
				node.draw_line(outer+Vector2(0,6),inner+Vector2(0,4),Color(INK,(brow-0.3)/0.7),4,true)
		if t>0.22 and not (mask & (2 if dx>0 else 8)):
			var alpha := smoothstep(0,1,(t-0.22)*3)*(0.65+0.3*sin(wave))
			for j in 2:
				var x := dx*(57+7*j)+shake.x*0.45
				var line := PackedVector2Array([Vector2(x,-18+5*j),Vector2(x+dx*3,-8),Vector2(x,2-4*j)])
				node.draw_polyline(line,Color(INK,alpha),5,true)
				node.draw_polyline(line,Color(Color("ffe3a2"),alpha),2.5,true)
	node.draw_set_transform(Vector2.ZERO)


# NEXT applies its own transform to all four cells.
func _mini(node: CanvasItem, rect: Rect2) -> void:
	var u := rect.size.x * 0.01
	var center := rect.get_center()
	for j in 4:
		var points := PackedVector2Array()
		for p: Vector2 in [Vector2(-32,-44),Vector2(0,-69),Vector2(32,-44)]:
			points.append(center + p.rotated(j*PI*0.5)*u)
		node.draw_colored_polygon(points,Color("fffdf1"))
		node.draw_polyline(points,INK,6*u,true)
	node.draw_texture_rect_region(SPIKE_SHEET,rect.grow(u*6.0/1.48),_frame(0))
	for i in [-20,20]:
		var at := center+Vector2(i,-2)*u
		node.draw_circle(at,18*u,INK)
		node.draw_circle(at,13*u,Color.WHITE)
		node.draw_circle(at,9*u,INK)
