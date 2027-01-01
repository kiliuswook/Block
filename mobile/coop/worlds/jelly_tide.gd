extends RefCounted
## Render only. Board coordinates are mapped to the approved 480 px study.
const Route := preload("res://mobile/coop/worlds/ascent_route.gd")
const Art := preload("res://mobile/coop/worlds/jelly_tide.svg")
const INK := [Color("532331"),Color("542437"),Color("632134"),Color("462039"),Color("38213d")]
const TOP := [Color("ff9d32"),Color("ffa254"),Color("ffbc50"),Color("ff955d"),Color("ff8365")]
const MID := [Color("fb652b"),Color("ff7371"),Color("fc6d32"),Color("e34c83"),Color("a53979")]
const LOW := [Color("da4032"),Color("d04b65"),Color("bc2946"),Color("652486"),Color("362063")]
const BACK := [Color("f56b28"),Color("ff8353"),Color("ff742f"),Color("ee6558"),Color("f4506a")]
const CUTS := [0,6,10,11,12]
const Batch := preload("res://mobile/coop/worlds/fx_batch.gd")
var _lava_art := preload("res://mobile/coop/worlds/lava_details.gd").new()
var _clouds := preload("res://mobile/coop/worlds/danger_clouds.gd").new()
var _strip:=Batch.Strip.new(81)
var _loops:=Batch.Prominences.new()
var _front:=PackedVector2Array()
var _rear:=PackedVector2Array()
var _upper:=PackedVector2Array()
var _lower:=PackedVector2Array()
var _crest:=PackedVector2Array()
var _rim:=PackedVector2Array()
var _spark:=PackedVector3Array()

func _init() -> void:
	_front.resize(81)
	_rear.resize(81)
	_upper.resize(81)
	_lower.resize(81)
	_crest.resize(81)
	_rim.resize(81)
	_spark.resize(6)

var canvas: EscapeBoard
var base := Transform2D.IDENTITY
var t := 0.0
var alpha := 1.0

func _wave(x:float) -> float:
	return 1.+3.1*sin(x*.049-t*1.78)+1.9*sin(x*.079-t*1.15+2.)+1.2*sin(x*.019+t)

func _band(y:float,h:float,a:Color,b:Color) -> void:
	canvas.draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(480,y),Vector2(480,y+h),Vector2(0,y+h)]),PackedColorArray([a,a,b,b]))

func _tile(id:int,x:float,y:float,s:float=1.,angle:float=0.,fade:float=1.) -> void:
	var visible := Rect2(0,-80,480,320)
	var anchor := Vector2(70,30 if id in [4,5,8,9] else 70)
	var cell := Vector2(id%4,floori(id/4.))*140.
	var box := Rect2(Vector2(x,y)-anchor*s,Vector2(140,140)*s)
	var tint := Color(1.,1.,1.,alpha*fade)
	if id==6:
		var tr := Transform2D(-.25,Vector2(x,y)).scaled_local(Vector2(s,.52*s)).rotated_local(angle)
		canvas.draw_set_transform_matrix(base*tr)
		canvas.draw_texture_rect_region(Art,Rect2(-70,-70,140,140),Rect2(cell*2.,Vector2(280,280)),tint)
		canvas.draw_set_transform_matrix(base)
		return
	var clipped := box.intersection(visible)
	if clipped.has_area():
		canvas.draw_texture_rect_region(Art,clipped,Rect2((cell+(clipped.position-box.position)/s)*2.,clipped.size*2./s),tint)

func _details(kind:int,opacity:float,local:float) -> void:
	if opacity<=0.001: return
	alpha=opacity
	match kind:
		0:
			_lava_art.paint(canvas,_front,opacity)
		1:
			_clouds.paint(canvas,base,local,t,opacity)
		2:
			_plasma()
			return
		3:
			_galaxy()
			return
		4:
			_rift()
			return
	for i in 6:
		var u:=fposmod(t/(1.65+EscapeBoard._lava_rand(i+72.))+EscapeBoard._lava_rand(i+91.),1.)
		var x:=12.+456.*EscapeBoard._lava_rand(i+84.)+6.*sin(u*5.+i)
		var y:=-11.-u*(14.+20.*EscapeBoard._lava_rand(i+56.))
		var a:=sin(u*PI)*.88
		Batch.disc(canvas,Vector2(x,y),2.,Color(1.,.79,.39,a*alpha))

# Solar prominences. Each pair of footpoints stays on the lower wave.
func _flux(index:int,origin:Vector2, scale:float, phase:float, lean:float) -> void:
	var a := .5-.5*cos(phase)
	var h := (17.+30.*a)*1.04
	var w := 35.+5.*sin(phase+.2)
	var dx := lean*(11.+16.*a)
	var start := origin+Vector2(-w,3)*scale
	var end := origin+Vector2(w,5)*scale
	var first := origin+Vector2(-w-18.+dx,-h*1.28)*scale
	var last := origin+Vector2(w+25.+dx,-h*1.42)*scale
	_loops.update(index,start,first,last,end,scale)
	for i in 2:
		var u := fposmod(phase/TAU+i*.5,1.)
		var pos := start.bezier_interpolate(first,last,end,u)
		_spark[index*2+i]=Vector3(pos.x,pos.y,scale*(2.8+1.5*sin(PI*u)))

func _tint() -> Color:
	return Color(1.,1.,1.,alpha)

func _plasma() -> void:
	_flux(0,Vector2(92,61),1.06,1.7*t+.8,1.)
	_flux(1,Vector2(320,64),.72,1.32*t+3.6,-1.)
	_flux(2,Vector2(386,65),.94,1.69*t+2.,-1.)
	for j in 4:
		_light(Vector2(60.+123.*j,42.),Vector2(82,40),Color(1.,.96,.64,.23+.15*sin(j+t*2.)))
	_loops.draw(canvas,alpha)
	for p in _spark:
		Batch.disc(canvas,Vector2(p.x,p.y),p.z,Color("fff6ae")*_tint())
	for i in 81:
		var x := i*6.
		_crest[i]=Vector2(x,57.+6.*sin(.037*x+t*.98)+2.2*sin(.078*x-1.52*t))
	_strip.draw(canvas,_crest,82.,Color("ffaf31")*_tint(),Color("f0482a")*_tint())
	_band(82.,24.,Color("f0482a")*_tint(),Color(1.,.28,.16,0.))
	canvas.draw_polyline(_crest,Color("ffdb58")*_tint(),3.,true)
	for i in 81:
		var u:=i/80.
		_crest[i]=Vector2(u*480.,69.+3.*sin(25.*u+t)+4.*cos(18.*u-t*1.4))
	_strip.draw(canvas,_crest,101.,Color("ea462f99")*_tint(),Color(1.,.3,.2,0.))
	canvas.draw_polyline(_crest,Color("ffb434")*_tint(),2.3,true)
	for i in 11:
		var u := fposmod(t/(1.6+EscapeBoard._lava_rand(i+13.))+EscapeBoard._lava_rand(i+4.),1.)
		var pt := Vector2(10.+445.*EscapeBoard._lava_rand(i+21.)+13.*u,53.-u*(26.+EscapeBoard._lava_rand(i+3.)*21.))
		Batch.disc(canvas,pt,2.3*sin(PI*u),Color("fff090")*_tint())
	for i in 5:
		var u := fposmod(t*(.34+.18*EscapeBoard._lava_rand(i+49.))+EscapeBoard._lava_rand(i+55.),1.)
		var x := 22.+431.*EscapeBoard._lava_rand(i+14.)+5.*sin(t+i*7.)
		var pt := Vector2(x,-6.+3.5*sin(x*.058+t*1.57)+1.7*sin(x*.092+t)-sin(PI*u)*(7.+EscapeBoard._lava_rand(i+9.)*9.))
		Batch.disc(canvas,pt,4.*sin(PI*u),Color("bd4925")*_tint())
		Batch.disc(canvas,pt,2.8*sin(PI*u),Color("ffca48")*_tint())

# A single spiral mesh is reused by the primary and satellite galaxies.
var _arm_vertices:=PackedVector2Array()
var _arm_colors:=PackedColorArray()
var _arm_indices:=PackedInt32Array()
var _halo:GradientTexture2D

func _init_light() -> void:
	_halo=GradientTexture2D.new()
	_halo.gradient=Gradient.new()
	_halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	_halo.fill=GradientTexture2D.FILL_RADIAL
	_halo.fill_from=Vector2(.5,.5)
	_halo.fill_to=Vector2(1.,.5)

func _light(at:Vector2,radius:Vector2,color:Color) -> void:
	if not _halo: _init_light()
	canvas.draw_texture_rect(_halo,Rect2(at-radius,radius*2.),false,color*_tint())

func _make_arms() -> void:
	for side in 2:
		var tint:=Color("ffbdba") if side==0 else Color("ffe2aa")
		for i in 49:
			var u:=i/48.
			var ray:=Vector2.from_angle(PI*side+u*4.4)
			var normal:=(ray+ray.orthogonal()*(-4.4*u)).normalized().orthogonal()
			var start:=_arm_vertices.size()
			for j in 4:
				var half_width:=.19 if j==0 or j==3 else .12-.095*u
				_arm_vertices.append(ray*u+normal*half_width*(-1. if j<2 else 1.))
				_arm_colors.append(Color(tint,0. if j==0 or j==3 else 1.-u*u))
			if i==48: continue
			for j in 3:
				var k:=start+j
				_arm_indices.append_array(PackedInt32Array([k,k+1,k+4,k+1,k+5,k+4]))

func _spiral(x:float,y:float,r:float,opacity:float) -> void:
	var pos:=Vector2(x+4.*sin(t*.6+x),y+2.*cos(t+x))
	var squash:=Transform2D(-.19,pos).scaled_local(Vector2(1.,.42))
	canvas.draw_set_transform_matrix(base*squash)
	_light(Vector2.ZERO,Vector2(1.6,1.4)*r,Color("ffddaf")*Color(1,1,1,.8*opacity))
	canvas.draw_set_transform_matrix(base*squash.rotated_local(t*.53+x).scaled_local(Vector2.ONE*r))
	var cloth:=_arm_colors.duplicate()
	for i in cloth.size():
		cloth[i]=cloth[i]*Color(1.,1.,1.,opacity*alpha)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),_arm_indices,_arm_vertices,cloth)
	canvas.draw_set_transform_matrix(base*squash)
	_light(Vector2.ZERO,Vector2(.54,.65)*r,Color(1.,.99,.83,opacity))
	Batch.disc(canvas,Vector2.ZERO,.17*r,Color("fff7bb")*Color(1,1,1,opacity)*_tint())
	canvas.draw_set_transform_matrix(base)

func _galaxy() -> void:
	if _arm_vertices.is_empty(): _make_arms()
	for i in 81:
		var u:=i/80.
		_crest[i]=Vector2(480.*u,48.+11.*sin(u*9.+.33*t)+7.*sin(u*14.-1.1*t))
	canvas.draw_polyline(_crest,Color("ffabb554")*_tint(),18.,true)
	canvas.draw_polyline(_crest,Color("ffddbd77")*_tint(),2.,true)
	_spiral(112.,41.,67.,1.)
	_spiral(375.,45.,38.,.65)
	for i in 17:
		var high:=i>=13
		var u:=fposmod(t*(.37 if high else .27)+EscapeBoard._lava_rand(i+7.),1.)
		var pulse:=sin(PI*u)
		var x:=15.+EscapeBoard._lava_rand(i+36.)*450.+8.*sin(i+t*.8)
		var y:=(-21. if high else 22.)+(12. if high else 47.)*EscapeBoard._lava_rand(i+71.)-u*7.
		_tile(7,x,y,(.22+.38*EscapeBoard._lava_rand(i+21.))*pulse,0.,pulse)

# The six inner contours follow the B silhouette. C contributes only inward stars.
func _rift() -> void:
	var phase:=t*1.45+.8
	for i in 81:
		var u:=i/80.
		var centre:=45.-11.*u+3.*sin(8.*u+t*.84)
		var width:=1.+(19.+3.*sin(phase))*sqrt(maxf(0.,sin(PI*u)))*(.94+.06*cos(9.*u+t))
		_upper[i]=Vector2(i*6.,centre-width)
		_lower[i]=Vector2(i*6.,centre+width)
		_crest[i]=Vector2(i*6.,centre)
	for line in [_upper,_lower]:
		canvas.draw_polyline(line,Color("da467688")*_tint(),16.,true)
		canvas.draw_polyline(line,Color("ff928799")*_tint(),10.,true)
	_strip.draw(canvas,_upper,0.,Color("70255f")*_tint(),Color("1b123f")*_tint(),_crest)
	_strip.draw(canvas,_crest,0.,Color("1b123f")*_tint(),Color("431e62")*_tint(),_lower)
	for line in [_upper,_lower]:
		for j in range(1,4):
			for i in 81:
				_crest[i]=_upper[i].lerp(_lower[i],.5).lerp(line[i],.86-.18*j+.13*sin(9.*i/80.+t+j))
			canvas.draw_polyline(_crest,Color("97459a66")*_tint(),2.7,true)
		canvas.draw_polyline(line,Color("692262")*_tint(),5.,true)
		canvas.draw_polyline(line,Color("ff96ab")*_tint(),2.6,true)
	canvas.draw_polyline(_upper.slice(4,38),Color("ffb496")*_tint(),2.6,true)
	var glint:=_upper[roundi(24.+9.*sin(phase))]
	_tile(7,glint.x,glint.y,.55+.14*cos(phase))
	for i in 25:
		var u:=fposmod(t*.27+EscapeBoard._lava_rand(i),1.)
		var location:=40.+(39. if i%2 else -39.)*(1.-u)
		var idx:=floori(location)
		var q:=lerpf(.18+.64*EscapeBoard._lava_rand(i+9.),.5,u*u)
		var p:=_upper[idx].lerp(_lower[idx],q).lerp(_upper[idx+1].lerp(_lower[idx+1],q),location-idx)
		var fade:=smoothstep(0.,.14,u)*(1.-smoothstep(.86,1.,u))
		_tile(7,p.x,p.y,.18+.25*EscapeBoard._lava_rand(i+12.),0.,fade*(.6+.38*sin(phase*2.+i)))
	for i in 9:
		var u:=fposmod(t*.42+EscapeBoard._lava_rand(i+43.),1.)
		var x:=12.+441.*EscapeBoard._lava_rand(i+19.)+u*12.
		_tile(7,x,12.+u*11.,.31,0.,sin(PI*u))
	for i in 5:
		var u:=fposmod(t*.4+EscapeBoard._lava_rand(i+78.),1.)
		_tile(7,20.+440.*EscapeBoard._lava_rand(i+23.),-21.+17.*u,.37,0.,sin(PI*u))


func paint(board:EscapeBoard,w:float,surface:float,height:float,clock:float) -> void:
	canvas=board
	t=clock
	base=Transform2D(0.,Vector2(0,surface)).scaled_local(Vector2.ONE*w/480.)
	canvas.draw_set_transform_matrix(base)
	var local:=fposmod(height,Route.CYCLE)
	var kind:=0
	var prev:=0
	var mix:=1.
	for i in CUTS.size():
		var boundary:float=Route.START[CUTS[i]]
		var d:=local-boundary
		if i==0 and local>Route.CYCLE*.5: d-=Route.CYCLE
		if i==0 and height<Route.BLEND*.5: continue
		if d>=-Route.BLEND*.5:
			kind=i
			prev=posmod(i-1,CUTS.size())
			mix=smoothstep(-Route.BLEND*.5,Route.BLEND*.5,d)
			if mix<1.: break
	var ink:Color=INK[prev].lerp(INK[kind],mix)
	var hot:Color=TOP[prev].lerp(TOP[kind],mix)
	var mid:Color=MID[prev].lerp(MID[kind],mix)
	var low:Color=LOW[prev].lerp(LOW[kind],mix)
	var lava_weight:=mix if kind==0 else (1.-mix if prev==0 else 0.)
	if lava_weight>0.:
		_lava_art.prepare(local,t)
		var other:=prev if kind==0 else kind
		hot=TOP[other].lerp(_lava_art.palette[0],lava_weight)
		mid=MID[other].lerp(_lava_art.palette[1],lava_weight)
		low=LOW[other].lerp(_lava_art.palette[2],lava_weight)
	# Fade the galaxy highlight with the surface, including both adjacent zones.
	var galaxy := mix if kind==3 else (1.-mix if prev==3 else 0.)
	if not board.get("solo") and board.get("cats").size()!=4:
		galaxy = 0.
	hot=hot.lerp(Color("ff718a"),.36*galaxy)
	mid=mid.lerp(Color("b33183"),.33*galaxy)
	_band(-55.,56.,Color("ff8a2600").lerp(Color("ff719e00"),galaxy),Color("ff762948").lerp(Color("ff719e48"),galaxy))
	for j in 81:
		var x:=j*6.
		_rear[j]=Vector2(x,-6.+3.5*sin(x*.058+t*1.57)+1.7*sin(x*.092+t))
		_front[j]=Vector2(x,_wave(x))
		_rim[j]=_front[j]+Vector2(0,3)
	var back:Color=BACK[prev].lerp(BACK[kind],mix)
	_strip.draw(canvas,_rear,13.,back,back)
	canvas.draw_polyline(_rear,ink,2.4,true)
	_strip.draw(canvas,_front,47.,hot,mid)
	_band(47.,46.,mid,low)
	_band(93.,120.,low,low.darkened(.42))
	canvas.draw_rect(Rect2(0,213,480,1600),low.darkened(.42))
	_details(prev,1.-mix,local)
	_details(kind,mix,local)
	canvas.draw_polyline(_rim,Color("ffdd75").lerp(Color("ffe4d9"),galaxy),6.-1.2*galaxy,true)
	canvas.draw_polyline(_front,ink,3.3,true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	canvas=null
