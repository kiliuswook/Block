extends RefCounted
## Preview 158 B rocks with softer 158 A bubbles. Coordinates are in tide space.
const Art := preload("res://mobile/coop/worlds/lava_details.svg")
const Route := preload("res://mobile/coop/worlds/ascent_route.gd")
const Batch := preload("res://mobile/coop/worlds/fx_batch.gd")
const PALETTES := [
	[Color("ffbe43"),Color("fa5727"),Color("bc2830")],
	[Color("ffac41"),Color("eb533c"),Color("9a3053")],
	[Color("ffb755"),Color("ef5561"),Color("932f73")],
	[Color("ffc154"),Color("ef6a2e"),Color("ae3d2b")],
	[Color("ffc95e"),Color("ff7242"),Color("b34846")],
	[Color("ffcb75"),Color("ff815a"),Color("cb435b")]
]
const ROCKS := [
	[Vector2(64,1),Vector2(228,.63),Vector2(391,.92)],
	[Vector2(99,.91),Vector2(344,.72)],
	[Vector2(85,.85),Vector2(284,.67),Vector2(406,.94)],
	[Vector2(52,.78),Vector2(198,1.05),Vector2(356,.77)],
	[Vector2(130,.7),Vector2(394,.5)],
	[Vector2(288,.58)]
]
const RATE := [1.09,.86,.8,.91,1.03,.79]
const COUNT := [7,6,7,6,10,8]
var start := 0
var finish := 0
var blend := 0.
var clock := 0.
var last := -1.
var palette := PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE])
var strip := Batch.Strip.new(81)
var edge := PackedVector2Array()

func _init() -> void:
	edge.resize(81)

func prepare(local:float,t:float) -> void:
	# At the end of a cycle, the next illustration is the first lava zone.
	var row:=local-Route.CYCLE if local>Route.CYCLE*.5 else local
	start=0
	finish=0
	blend=0.
	for i in range(1,6):
		var delta:=row-float(Route.START[i])
		if delta < -Route.BLEND*.5: break
		start=i-1
		finish=i
		blend=smoothstep(-Route.BLEND*.5,Route.BLEND*.5,delta)
	for j in 3:
		palette[j]=PALETTES[start][j].lerp(PALETTES[finish][j],blend)
	var rate:=lerpf(RATE[start],RATE[finish],blend)
	clock=t*rate if last<0. or t<last else clock+(t-last)*rate
	last=t

func _sprite(c:CanvasItem,col:int,row:int,pos:Vector2,scale:Vector2,opacity:float) -> void:
	var size:=Vector2(96,64)*scale
	c.draw_texture_rect_region(Art,Rect2(pos-size*.5,size),Rect2(col*192,row*128,192,128),Color(1,1,1,opacity))

func paint(c:CanvasItem,front:PackedVector2Array,opacity:float) -> void:
	for j in 2:
		for i in 81:
			var x:=6.*i
			var a:=x*.024+clock*(-1. if j else 1.)+j*3.2
			var b:=x*.053-clock*1.4+j
			edge[i]=Vector2(x,24.+j*26.+7.*sin(a)+3.*cos(b)+3.*sin(2.*a+b*.31))
		strip.draw(c,edge,94.,Color(palette[1+j],.48*opacity),Color(palette[2],0.))
		c.draw_polyline(edge,Color(palette[0] if j else Color("ffe18a"),.32*opacity),2.,true)
	_zone(c,front,start,opacity*(1.-blend))
	_zone(c,front,finish,opacity*blend)

func _zone(c:CanvasItem,front:PackedVector2Array,z:int,opacity:float) -> void:
	if opacity<.001: return
	var count:int=COUNT[z]
	for i in count:
		var seed_id:=53.*z+i*11.+4.
		var q:=clock/(1.8+2.2*EscapeBoard._lava_rand(seed_id))+EscapeBoard._lava_rand(seed_id+4.)
		var u:=fposmod(q,1.)
		var cycle:=floorf(q)
		var x:=22.+436./count*(i+.22+.56*EscapeBoard._lava_rand(cycle*19.+seed_id))+6.*sin(u*TAU+seed_id)
		var y:=front[roundi(x/6.)].y+12.
		var radius:=1.03*(4.+9.*EscapeBoard._lava_rand(2.*cycle+seed_id+1.))
		if u<.76:
			var f:=u/.76
			var r:=radius*(.32+.68*f)*minf(1.,f*5.)
			if r>.1:
				_sprite(c,z,1,Vector2(x,y+49.*pow(1.-f,1.7)),Vector2.ONE*r/24.,opacity)
		else:
			var f:=(u-.76)/.24
			_sprite(c,1,2,Vector2(x,y+2.),Vector2(radius*(1.+1.7*f)/40.,(2.+3.*f)/9.),opacity*(1.-f))
			for side in [-1.,1.]:
				var pt:=Vector2(x+float(side)*(5.+1.5*radius*f),y-4.*f*(1.-f)*(13. if side>0 else 19.))
				Batch.disc(c,pt,radius*.28,Color(Color("ffde77"),opacity*(1.-f)))
	for i in ROCKS[z].size():
		var rock:Vector2=ROCKS[z][i]
		var pos:=Vector2(rock.x+9.*sin(.72*clock+i*3.),25.+7.*cos(i*8.+clock*1.25))
		_sprite(c,z,0,pos,Vector2(rock.y,rock.y*(1.+.045*sin(clock+i))),opacity)
	if z==5:
		for i in 4:
			var q:=clock/(2.2+EscapeBoard._lava_rand(i+8.))+i*.37
			var f:=fposmod(q,1.)
			var x:=32.+412.*EscapeBoard._lava_rand(77.+i+floorf(q)*25.)+12.*sin(f*4.+i)
			_sprite(c,0,2,Vector2(x,10.-57.*f),Vector2(.45+.8*f,.37+.7*f),opacity*.47*pow(sin(PI*f),1.6))
