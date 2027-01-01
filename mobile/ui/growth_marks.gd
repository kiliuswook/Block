extends RefCounted
## Shared four-slot growth indicator. Purchase steps and card counts are separate.
static var outline := PackedVector2Array()
static var face := PackedVector2Array()

static func one(c: Control, p: Vector2, r: float, filled: bool, light := 0.0, alpha := 1.0) -> void:
	if r <= 0.01 or alpha <= 0: return
	if face.is_empty():
		for i in 5:
			var tip := Vector2.UP.rotated(i*TAU/5)
			var a := tip.rotated(-PI/5)*0.52
			var b := tip.rotated(PI/5)*0.52
			face.append(a)
			for j in 5:
				face.append(tip.lerp(a,0.17).bezier_interpolate(tip,tip,tip.lerp(b,0.17),j/4.0))
		outline = face.duplicate()
		outline.append(face[0])
	var color := Color("ffe229").lerp(Color.WHITE,light*0.78) if filled else Color("e4effb")
	var edge := Color("101e49") if filled else Color("86a6d5")
	c.draw_set_transform(p,0,Vector2.ONE*r)
	c.draw_colored_polygon(face,Color(color,alpha))
	c.draw_polyline(outline,Color(edge,alpha),0.108 if filled else 0.087,true)
	c.draw_set_transform(Vector2.ZERO)

static func row(c: Control, p: Vector2, level: int, r: float, elapsed := 2.0, fresh := false) -> void:
	for i in 4:
		var flash := sin(PI*clampf((elapsed-0.16-i*0.13)/0.32,0,1)) if level==4 else 0.0
		var bounce := sin(PI*clampf((elapsed-0.09)/0.32,0,1)) if fresh and i==0 else 0.0
		one(c,p+Vector2((i-1.5)*2.15*r,-r*bounce*0.22),r*(1+0.21*bounce+0.12*flash),i<level,flash)
