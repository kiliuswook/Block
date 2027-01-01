extends Node2D
const Batch := preload("res://mobile/coop/worlds/fx_batch.gd")
const Route := preload("res://mobile/coop/worlds/ascent_route.gd")
## Presentation-only contact pool. No scene spawning or gameplay random numbers.
const COLORS := [Color("ffaf49"),Color("81e3ff"),Color("ffadf2"),Color("74efd3"),
 Color("b7e94f"),Color("fff1a2"),Color("c4eeff"),Color("f3faff"),Color("ffd6b4"),
 Color("fff1ac"),Color("80deff"),Color("ffc4f3"),Color("aca1ff")]
const LIMIT := 40
# Artwork y positions for left and right walls in 153.
const SITES := {
 4:[[.04,.15,.34,.51,.68,.93],[.04,.20,.33,.54,.77,.87]],
 5:[[.05,.43,.49,.9],[.06,.28,.37,.71,.82]],
 7:[[.07,.26,.63,.9],[.04,.23,.4,.62,.92]]
}
class Mote:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var age := 1.0
	var life := 0.0
	var kind := 0
	var scale := 1.0
	var spin := 0.0

var pool: Array[Mote] = []
var rng := RandomNumberGenerator.new()
var previous := {}
var last := {}
var clock := 0.0
var scroll := 0.0
var polished := false
var drift := 0.0
const LEAF := [Vector2(-9,0),Vector2(-4,-6),Vector2(1,-7),Vector2(9,0),Vector2(4,6),Vector2(-1,7)]
var _leaf := PackedVector2Array(LEAF)
var _star := PackedVector2Array()
var wall_margin := 0.0


func _init() -> void:
	for k in 8:
		_star.append(Vector2.UP.rotated(k*PI/4)*(1. if k%2==0 else .32))
	for j in LIMIT:
		pool.append(Mote.new())

func clear() -> void:
	previous.clear()
	last.clear()
	for part in pool:
		part.life = 0.
	queue_redraw()

func tick(board: EscapeBoard, view: ColorRect, dt: float) -> void:
	var vp := board.get_viewport_rect().size
	var span := vp.y - board.portrait_top - board.portrait_deck
	if span <= 0.0:
		return
	var screen: Transform2D = get_parent().get_global_transform_with_canvas()
	transform = screen.affine_inverse() * Transform2D(0., Vector2(vp.x/591.,span/887.),0.,Vector2(0,board.portrait_top))
	if dt <= 0.:
		return
	wall_margin = clampf(view._last_margin*591.,0.,240.)
	advance_particles(view,dt)
	var cats: Array = board.get("cats")
	for cat: Player in cats:
		var key := cat.get_instance_id()
		var side := -1
		if cat.alive and cat.visible:
			var bounds:=cat.rect()
			if bounds.position.x < 1.5:
				side = 0
			elif bounds.end.x > board.CELL * board.COLS - 1.5:
				side = 1
		var was: int = previous.get(key,-1)
		if side < 0:
			previous.erase(key)
			continue
		var pt := cat.get_global_transform_with_canvas().origin
		var y := (pt.y-board.portrait_top)/span
		if y < .018 or y > .982:
			continue
		var kind := contact_kind(scroll,y,side)
		if kind<0:
			previous.erase(key)
			continue
		previous[key]=side
		if was==side or clock-float(last.get(key,-1.)) < .15:
			continue
		last[key]=clock
		var mine := cat==board.player
		var wall := board.get_global_transform_with_canvas()*Vector2(side*board.COLS*board.CELL,0)
		view.paint.set_shader_parameter("touch_left" if side==0 else "touch_right",Vector4(y,clock,1. if mine else .52,0.))
		burst(Vector2(wall.x*591./vp.x,y*887.),kind,side,mine,24 if cats.size()==1 else LIMIT)
	queue_redraw()

func burst(at: Vector2, kind: int, side: int, mine: bool, cap: int) -> void:
	var count := (8 if polished and kind==4 else 13) if mine else rng.randi_range(3,5)
	for j in cap:
		var part := pool[j]
		if part.age < part.life:
			continue
		part.kind=kind
		part.age=-rng.randf_range(0.,.07)
		part.life=rng.randf_range(.42,.83)
		part.pos=at
		part.vel=Vector2((1-2*side)*rng.randf_range(28.,124.),rng.randf_range(-123.,26.))
		if kind==0:
			part.vel.y=-rng.randf_range(44.,138.)
		part.scale=rng.randf_range(.58,1.18)*(1. if mine else .64)
		if polished and kind==4:
			part.vel.x*=.76
			part.vel.y-=36.
			part.scale*=1.18
		part.spin=rng.randf_range(-5.,5.)
		count-=1
		if count<=0:
			break

func _ambient() -> void:
	for j in 25:
		var x := 14.+fposmod(j*.618+.32,1.)*(wall_margin+62.)+sin(clock+j)*7.
		var y := fposmod(j*.38197+scroll*.017,1.)
		var kind := contact_kind(scroll,y,j%2)
		if kind<0 or kind==7:
			continue
		var phase := fposmod(j*.733+clock*(.06+.011*(j%11)),1.)
		var col: Color = COLORS[kind]
		col.a=.52*pow(sin(phase*PI),2.)
		var pt:=Vector2(591.-x if j%2 else x,887.*y)
		if polished and kind==12:
			pt+=Vector2(sin(phase*TAU+j)*9.,-phase*37.)
			draw_set_transform(pt,0.,Vector2.ONE*float(2+j%5)*1.2)
			draw_colored_polygon(_star,Color("ffcce5" if j%3==0 else "b3bcff",col.a*1.25))
		elif kind==0:
			Batch.disc(self,pt-Vector2(0,61.*phase),1.+j%4,col)
		elif kind==1 or kind==6:
			draw_set_transform(pt+Vector2(0,95.*phase*phase),0.,Vector2(.7,1.6))
			Batch.disc(self,Vector2.ZERO,2.3,col)
		elif kind==4 or kind==5:
			draw_set_transform(pt+Vector2(0,32.*phase),clock+j,Vector2(1.,.54))
			Batch.disc(self,Vector2.ZERO,3.8,col)
		else:
			var r:=float(2+j%5)
			draw_line(pt-Vector2(r,0),pt+Vector2(r,0),col,1.6,true)
			draw_line(pt-Vector2(0,r),pt+Vector2(0,r),col,1.6,true)
		draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	_ambient()
	for part in pool:
		if part.age<0. or part.age>=part.life:
			continue
		var f := part.age/part.life
		var col: Color=COLORS[part.kind]
		col.a=.84*(1.-f*f)
		var k:=part.kind
		var r:=part.scale*(1.-.44*f)
		draw_set_transform(part.pos,part.spin*(.25+part.age),Vector2.ONE*r)
		if k in [2,9,10,11]:
			draw_line(Vector2(-5,0),Vector2(5,0),col,1.9,true)
			draw_line(Vector2(0,-7),Vector2(0,7),col,1.9,true)
		elif k in [1,3,12]:
			draw_arc(Vector2.ZERO,2.+f*7.,0.,TAU,14,col,1.5,true)
		elif k in [4,5]:
			draw_set_transform(part.pos,part.spin*(.25+part.age),Vector2(r,.53*r))
			if polished and k==4:
				draw_colored_polygon(_leaf,Color("b6ee70" if part.spin>0 else "fff19a",col.a))
				draw_line(Vector2(-6,0),Vector2(4,0),Color("527656",col.a*.78),1.6,true)
			else:
				Batch.disc(self,Vector2.ZERO,7.,col)
		elif k in [6,7,8]:
			col.a*=.42
			Batch.disc(self,Vector2.ZERO,8.,col)
			Batch.disc(self,Vector2(7.,1.),5.,col)
			Batch.disc(self,Vector2(-6.,2.),6.,col)
		else:
			Batch.disc(self,Vector2.ZERO,3.2,col)
	draw_set_transform(Vector2.ZERO)




func advance_particles(view: ColorRect, dt: float) -> void:
	clock = view.elapsed
	var advance: float = view.rise - scroll
	scroll = view.rise
	for part in pool:
		if part.age >= part.life:
			continue
		part.age += dt
		if part.kind>=10:
			part.vel=part.vel.rotated((4. if part.kind==11 else 1.8)*dt*signf(part.spin))
		part.pos += part.vel * dt
		part.pos.y += advance * 11.
		if part.kind not in [0,6,7,8,9,10,11,12]:
			part.vel.y += 330.*dt
		if part.pos.y < 10. or part.pos.y > 877. or part.pos.x < 0. or part.pos.x > 591.:
			part.age = part.life

func contact_kind(scroll_height: float,y: float,side: int) -> int:
	var kind := Route.zone(Route.row_at(scroll_height,y))
	if not SITES.has(kind):
		return kind
	var edge := wall_margin/591.
	var v := .5+(y-.5)*.735-Route.offset(scroll_height,kind)+drift*lerpf(1.,.18,smoothstep(.08,.40,edge))
	for anchor:float in SITES[kind][side]:
		if absf(anchor-v)<(.122 if kind==7 else .065):
			return kind
	return -1
