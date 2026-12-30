extends RefCounted
const SHEET := preload("res://mobile/coop/support_fx.png")

static func paint(ci: CanvasItem, at: Vector2, u: float, f: float, style: int) -> void:
	if style == 0:
		var frame := clampi(int(f * 18), 0, 17)
		var size := Vector2(512,128)
		var extent := size * (u / 48.0)
		ci.draw_texture_rect_region(SHEET,Rect2(at-extent*0.5,extent),Rect2(Vector2(frame%3,floori(frame/3.0))*size,size))
		return
	var t := 1.0 - clampf(f,0,1)
	for i in 10:
		var x := i - 4.5
		var p := at + Vector2(x*u,0)
		var k := t
		if style == 2:
			k = 1.0 - clampf((f - (absf(x)-0.5)*0.105)/0.58,0,1)
		elif style == 3:
			p.x = at.x + x*u*(1.0-f*f)
		var half := u * (0.46 if style != 3 else 0.46*(1.0-f*f))
		var a := p - Vector2(half,0)
		var b := p + Vector2(half,0)
		var glow := Color("83ddff") if style != 3 else Color("ffd16a")
		ci.draw_line(a,b,Color(glow,0.55*k),u*0.84*k,true)
		ci.draw_line(a,b,Color(1,1,1,k),u*(0.07+0.31*k*k),true)
		if style == 2 and k > 0 and k < 1:
			ci.draw_circle(p,u*0.22*sin(k*PI),Color.WHITE,true,-1,true)
