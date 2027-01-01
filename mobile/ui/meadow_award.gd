extends RefCounted
## Coordinates are measured on the original 256px icons and the 720x600 VIP image.
const Kit := preload("res://core/scripts/ui_kit.gd")
const CENTER := Vector2(177,166)
const STARS := {
	"sky_prize":[Vector4(215,36,27,27),Vector4(27.5,130.5,22,22)],
	"shop_gold_1":[Vector4(204.5,51.5,30.5,31.5)],
	"shop_can_1":[Vector4(41,66.5,26,26.5),Vector4(220.5,79,18.5,19)],
	"shop_gold_2":[Vector4(43.5,77,24.5,25)],
	"vip-crown":[Vector4(621,132,57,66),Vector4(96,177,48,54)]
}
const STROKE := 13.0*128/600
static var panel: StyleBoxFlat

static func wave(t: float,a: float,b: float) -> float:
	return sin(PI*smoothstep(a,b,t))

static func rays(c: Control,t: float) -> void:
	if panel==null:
		panel = StyleBoxFlat.new()
		panel.bg_color = Color("fff2ac")
		panel.set_corner_radius_all(19)
	c.draw_style_box(panel,Rect2(19,93,316,146))
	var angle := 0.08+0.035*smoothstep(0.0,1.02,t)+t*PI/18
	var flash := wave(t,0.025,0.56)
	var colors := PackedColorArray([Color("fffef7",0.94+0.06*flash),Color("fffef1",0),Color("fffef1",0)])
	for i in 16:
		var a := angle+i*TAU/16
		var half := 0.079 if i%2 else 0.104
		var points := PackedVector2Array([CENTER])
		for edge in [a-half,a+half]:
			var dir := Vector2.from_angle(edge)*Vector2(1,0.68)
			var length := minf(150+7*flash,72.0/maxf(0.001,absf(dir.y)))
			points.append(CENTER+dir*length)
		c.draw_polygon(points,colors)

static func shape(rx: float,ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 4:
		var a := Vector2.UP.rotated(i*PI/2)
		var b := Vector2.UP.rotated((i+1)*PI/2)
		for j in 8:
			var p := j/8.0
			var mid := a.lerp(b,0.5)*0.35
			points.append(a.lerp(mid,p).lerp(mid.lerp(b,p),p)*Vector2(rx,ry))
	return points

static func outline(c: Control,pts: PackedVector2Array,color: Color,width: float) -> void:
	# Round the four tips instead of joining the strokes at an acute angle.
	pts.append(pts[0])
	for j in range(0,32,8):
		c.draw_polyline(pts.slice(j,j+9),color,width,true)
		c.draw_circle(pts[j],width/2,color,true,-1,true)

static func yellow(c: Control,at: Vector2,r: Vector2,t: float,i: int,vip: bool) -> void:
	var local := t-0.474-i*0.154
	if local<=0: return
	var alpha := smoothstep(0.0,0.143,local)
	var scale := 1.0
	var shine := 0.0
	if local<0.46:
		scale = 0.45+0.67*smoothstep(0.0,0.208,local)-0.12*smoothstep(0.208,0.413,local)
		shine = smoothstep(0.022,0.183,local)*(1-smoothstep(0.183,0.451,local))
	elif t>=1.58+i*1.14:
		var u := fposmod(t-1.58-i*1.14,2.6)
		scale += -0.15*smoothstep(0.0,0.195,u)+0.30*smoothstep(0.195,0.46,u)-0.15*smoothstep(0.46,0.87,u)
		shine = smoothstep(0.16,0.45,u)*(1-smoothstep(0.45,0.825,u))
	var radius := r*scale-Vector2.ONE*STROKE/2
	c.draw_set_transform(at)
	var pts := shape(radius.x,radius.y)
	var fill := Color("ffea51" if vip else "ffe32e",alpha)
	# A center fan keeps the light inside the concave four-point star.
	var colors := PackedColorArray([fill.lerp(Color("ffffed",alpha),shine),fill,fill])
	if shine>0:
		for j in pts.size():
			c.draw_polygon(PackedVector2Array([Vector2.ZERO,pts[j],pts[(j+1)%pts.size()]]),colors)
	else:
		c.draw_colored_polygon(pts,fill)
	outline(c,pts,Color("0e1a46",alpha),STROKE)
	c.draw_set_transform(Vector2.ZERO)

static func paint(c: Control,key: String,t: float) -> void:
	var still := t<0
	rays(c,maxf(t,0))
	var vip := key=="vip-crown"
	var tex := Kit.tex("reward_parts/"+key+(".png" if still else "_base.png"))
	if tex==null: return
	var k := (128.0 if vip else 120.0)/tex.get_height()
	var size := tex.get_size()*k
	var rise := wave(t,0,0.376)
	var settle := wave(t,0.376,0.54)
	var zoom := 1+0.054*rise-0.018*settle
	c.draw_set_transform(CENTER+Vector2(0,-12*rise+2*settle),(0.046 if key=="shop_gold_1" else -0.062)*rise,Vector2.ONE*zoom)
	c.draw_texture_rect(tex,Rect2(-size/2,size),false)
	c.draw_set_transform(Vector2.ZERO)
	if still: return
	for i in 2:
		var delay := 0.089+i*0.089
		var p := smoothstep(delay,delay+0.379,t)
		var d := sin(PI*p)*(12.0 if i==0 else 9.5)
		if d>0.3:
			var gap := 93 if vip else 76
			c.draw_set_transform(CENTER+Vector2(gap if i==0 else -gap,(-32 if i==0 else 19)-7*p))
			var pts := shape(d,d)
			c.draw_colored_polygon(pts,Color("fffdf0"))
			outline(c,pts,Color("b2741c"),1.15)
			c.draw_set_transform(Vector2.ZERO)
	for i in STARS[key].size():
		var v: Vector4 = STARS[key][i]
		yellow(c,CENTER-size/2+Vector2(v.x,v.y)*k,Vector2(v.z,v.w)*k,t,i,vip)
