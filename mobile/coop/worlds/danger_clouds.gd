extends RefCounted
## 156 B. Local coordinates use the same 480-wide basis as the danger line.
const Route := preload("res://mobile/coop/worlds/ascent_route.gd")
const COLORS := [
	[Color("ffd290"),Color("ff926c"),Color("ed5263"),Color("a6345f"),Color("6e2c59")],
	[Color("ffdfa3"),Color("ffa889"),Color("f76478"),Color("be4068"),Color("7f3269")],
	[Color("ffd183"),Color("ff925d"),Color("f15455"),Color("aa325c"),Color("642755")],
	[Color("ffd29b"),Color("ff9288"),Color("da517c"),Color("843678"),Color("482765")]
]
const RATE := [1.08,.81,.94,.72]
const WIDTH := [1.,1.16,.96,1.06]
const DEPTH := [1.,3.,4.4]
const SWAY := [7.,6.,8.]
const LAYERS := [
	[Vector3(-14,18,30),Vector3(34,12,43),Vector3(74,22,27),Vector3(119,14,39),Vector3(175,22,40),Vector3(244,12,52),Vector3(300,23,27),Vector3(357,13,43),Vector3(409,22,30),Vector3(471,12,55)],
	[Vector3(-9,27,45),Vector3(55,34,28),Vector3(109,23,49),Vector3(169,35,24),Vector3(216,26,39),Vector3(279,33,38),Vector3(333,21,51),Vector3(394,32,36),Vector3(458,24,52),Vector3(500,35,31)],
	[Vector3(-6,42,48),Vector3(67,53,29),Vector3(131,45,47),Vector3(188,56,28),Vector3(258,40,62),Vector3(324,55,29),Vector3(398,42,52),Vector3(462,54,38),Vector3(514,46,37)]
]
const SAMPLES := 12
const ROWS := 6
var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var centers := PackedVector3Array()
var palette := PackedColorArray()
var phase := 0.
var last := -1.
var bolt := PackedVector2Array([Vector2(-2,-12),Vector2(9,-12),Vector2(2,-2),Vector2(8,-2),Vector2(-7,13),Vector2(-4,2),Vector2(-10,2),Vector2(-2,-12)])

func _init() -> void:
	centers.resize(10)
	palette.resize(5)
	points.resize(centers.size()*SAMPLES*ROWS)
	colors.resize(points.size())
	for i in centers.size()*SAMPLES-1:
		for j in ROWS-1:
			var k := i*ROWS+j
			indices.append_array(PackedInt32Array([k,k+1,k+ROWS,k+1,k+ROWS+1,k+ROWS]))

func paint(canvas:CanvasItem,base:Transform2D,local:float,t:float,alpha:float) -> void:
	var a := 0
	var b := 0
	var blend := 0.
	for i in range(1,4):
		var d := local-float(Route.START[6+i])
		if d < -Route.BLEND*.5: break
		a=i-1
		b=i
		blend=smoothstep(-Route.BLEND*.5,Route.BLEND*.5,d)
	for j in 5:
		palette[j]=COLORS[a][j].lerp(COLORS[b][j],blend)
	# Integrate the rate so a palette change cannot jump the animation clock.
	var rate := lerpf(RATE[a],RATE[b],blend)
	phase = t*rate if last<0. or t<last else phase+(t-last)*rate
	last=t
	var width := lerpf(WIDTH[a],WIDTH[b],blend)
	for layer in 3:
		_bank(canvas,layer,width,2.*blend if b==3 else 0.,alpha)
	for j in 2:
		var pos := Vector2(103.+260.*j+4.*sin(phase+j*3.),34.+2.7*sin(phase*1.4+j*1.9))
		canvas.draw_set_transform_matrix(base*Transform2D(-.06,pos).scaled_local(Vector2(.96,.96)))
		canvas.draw_polyline(bolt,Color(Color("76283a"),alpha),3.6,true)
		canvas.draw_colored_polygon(bolt.slice(0,7),Color(Color("ffdf77"),alpha))
	canvas.draw_set_transform_matrix(base)

func _bank(canvas:CanvasItem,layer:int,width:float,lift:float,alpha:float) -> void:
	var source:Array=LAYERS[layer]
	for i in source.size():
		var p:Vector3=source[i]
		p.x+=sin(.84*phase+1.3*i+DEPTH[layer])*SWAY[layer]
		p.y+=sin(1.48*phase+2.35*i+DEPTH[layer])*3.2+lift
		p.z*=width
		centers[i]=p
	var light:=palette[layer]
	var top:=palette[layer+1]
	var shade:=palette[layer+2]
	for i in source.size():
		var peak:=centers[i]
		for side in 2:
			var dir:=side*2-1
			var other:=centers[clampi(i+dir,0,source.size()-1)]
			var end:=Vector2((peak.x+other.x)*.5,maxf(peak.y,other.y)+minf(peak.z,other.z)*.36)
			if i+dir<0 or i+dir>=source.size():
				end=Vector2(-60. if side==0 else 540.,peak.y+15.)
			var start:=Vector2(peak.x,peak.y)
			var cp1:=Vector2(lerpf(start.x,end.x,.54),start.y)
			var cp2:=end.lerp(start, .14)
			cp2.y=lerpf(end.y,start.y,.74)
			for j in 6:
				var u:=(6.-j)/6. if side==0 else j/6.
				var at:=start.bezier_interpolate(cp1,cp2,end,u)
				at.x=clampf(at.x,0.,480.)
				var k:=(i*SAMPLES+side*6+j)*ROWS
				var glow:=maxf(0.,1.-absf((at.x-peak.x)/peak.z+.23)*.9)
				var body:=top.lerp(shade,clampf((at.y-12.)/74.,0.,1.))
				var lit:=body.lerp(light,glow*(.65 if layer==1 else .46))
				points[k]=at
				points[k+1]=at+Vector2(0,1.8)
				points[k+2]=at+Vector2(0,3.)
				points[k+3]=at+Vector2(0,13.)
				points[k+4]=Vector2(at.x,maxf(at.y+14.,86.))
				points[k+5]=Vector2(at.x,112.)
				colors[k]=Color(lit.lerp(light,.55),alpha)
				colors[k+1]=Color(lit.lerp(light,.32),alpha)
				colors[k+2]=Color(lit,alpha)
				colors[k+3]=Color(lit.lerp(shade,.38),alpha)
				colors[k+4]=Color(shade,alpha)
				colors[k+5]=Color(shade,0.)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors)
