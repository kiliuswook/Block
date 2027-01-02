extends RefCounted
## Only instantiated by the solo board. Never consumes the piece generator's RNG.
const INK := Color("0b183f")
const SNOW := Color("eaffff")
const AQUA := Color("56f7e2")
const BLUE := Color("66caff")
const FONT := preload("res://shared/assets/fonts/Paperlogy-8ExtraBold.ttf")
const FISH_BODY := preload("res://mobile/coop/snack_body.svg")
const FISH_TAIL := preload("res://mobile/coop/snack_tail.svg")
const FISH_EYES := preload("res://mobile/coop/snack_eyes.svg")
var on_ice := false
var slide_age := 0.0
var ice := {}
var upcoming := []
var active := []
var fish := []
var rewards := []
var chips := []
var left := 0.0
var last_search := -1.0
var time := 0.0
var rest := 0.0
var used := -1
var rng := RandomNumberGenerator.new()
var button: Control
var merging := []

func _init() -> void:
	rng.randomize()

func variants() -> Array:
	var a := [0,1,2,3]
	for i in range(3,0,-1):
		var j := rng.randi_range(0,i)
		var v: int = a[i]
		a[i] = a[j]
		a[j] = v
	return a

func gate(b) -> int:
	var h: int = b.best_height
	var band := floori(h/10.0)
	if band < 1 or h%10 >= 5 or used >= band or rest > 0 or not fish.is_empty():
		return 0
	if b.solo_t <= 5 or b.lava_y - b.me.position.y - 25 <= 128 or b._hazard_busy() or not b.ride.is_empty():
		return 0
	return band

func try_next(b) -> void:
	upcoming = []
	var band := gate(b)
	if band < 2 or b.next_spike or (band%2 == 1 and b.weapon_cd >= 4 and b.weapon_id != ""):
		return
	if band < 4 and not b.next_type in ["I","O"]:
		return
	var shape: Array = Board.SHAPES[b.next_type][b.next_rot]
	for p: Vector2i in shape:
		if p + Vector2i.RIGHT in shape and not p+Vector2i.UP in shape and not p+Vector2i(1,-1) in shape:
			upcoming = variants()
			used = band
			rest = 8
			return

func open_path(b,a: Vector2i,d: Vector2i) -> bool:
	if absi(d.x-a.x)>3 or d.y < a.y-2 or d.y > a.y+2:
		return false
	for x in range(mini(a.x,d.x),maxi(a.x,d.x)+1):
		for y in range(mini(a.y,d.y)-3,mini(a.y,d.y)):
			if b.grid.has(Vector2i(x,y)):
				return false
	return true

func spawn_fish(b,band: int) -> void:
	var blocked := {}
	for e in b.loose:
		for p in b._loose_cells(e):
			blocked[p.x] = true
	if b.piece_type != "":
		for p in b._cells(b.piece_type,b.piece_rot,b.piece_pos):
			blocked[p.x] = true
	var feet := Vector2i(floori(b.me.position.x/64),roundi((b.me.position.y+25)/64))
	var choices := []
	for p: Vector2i in b.grid:
		if not b.grid[p] in Board.PIECES or blocked.has(p.x) or ice.has(p) or p == feet:
			continue
		if absi(p.y-feet.y)>3 or p.y*64 > b.lava_y-96 or b.grid.has(p+Vector2i.UP) or b.grid.has(p+Vector2i(0,-2)):
			continue
		choices.append(p)
	var best := INF
	for p: Vector2i in choices:
		if not open_path(b,feet,p):
			continue
		for q: Vector2i in choices:
			if q.x == p.x or not open_path(b,p,q):
				continue
			var score := Vector2(p-feet).length()*3 + absi(q.x-p.x) + maxi(0,q.y-p.y)*2
			if band >= 7:
				for ix in range(mini(p.x,q.x)+1,maxi(p.x,q.x)):
					if ice.has(Vector2i(ix,p.y)):
						score -= 3
			if band >= 5 and q.y < p.y:
				score -= 2
			if score < best:
				best = score
				fish = [p,q]
	if fish.size()==2:
		left = 6
		rest = 8
		used = band

func tick(b,dt: float) -> void:
	time += dt
	rest = maxf(0,rest-dt)
	for items in [chips,rewards]:
		for i in range(items.size()-1,-1,-1):
			items[i].age += dt
			if items[i].age > 0.94:
				items.remove_at(i)
	if not fish.is_empty():
		left -= dt
		for i in range(fish.size()-1,-1,-1):
			var p: Vector2i = fish[i]
			if left <= 0 or b.weapon_cd <= 0 or not b.grid.has(p) or b.grid.has(p+Vector2i.UP):
				fish.remove_at(i)
				continue
			var pt := Vector2(p)*64+Vector2(32,-21)
			if b.me.rect().intersects(Rect2(pt-Vector2(24,17),Vector2(48,34))):
				b.weapon_cd = maxf(0,b.weapon_cd-1)
				fish.remove_at(i)
				Sfx.play("gulp",1.0 if fish.size() else 1.09,-2.0)
				rewards.append({"pt":pt,"age":0.0,"ready":b.weapon_cd<=0})
				if b.weapon_cd <= 0:
					fish.clear()
					break
	if b.me.on_floor and b.weapon_id != "" and b.weapon_cd >= 4 and time-last_search >= 0.18:
		last_search = time
		var band := gate(b)
		if band%2==1:
			spawn_fish(b,band)
	if is_instance_valid(button):
		if not rewards.is_empty():
			button.set_meta("fish_pop",rewards.back().age)
			button.set_meta("fish_ready",rewards.back().ready)
			button.queue_redraw()
		elif button.has_meta("fish_pop"):
			button.remove_meta("fish_pop")
			button.queue_redraw()
	if fish.size() or rewards.size() or chips.size() or on_ice:
		b.queue_redraw()

func slip(b,cat,request: float,dt: float,top: float) -> float:
	on_ice = false
	if not cat.on_floor:
		slide_age = 0.0
		return request
	var p := Vector2i(floori(cat.position.x/64),floori((cat.position.y+26)/64))
	var icy := ice.has(p)
	if not icy:
		for e in b.loose:
			if e.has("coat") and e.s==b.PieceState.LANDED and p in b._loose_cells(e):
				icy = true
				break
	if not icy:
		slide_age = 0.0
		return request
	var v: float = clampf(cat.velocity.x,-top,top)
	on_ice = absf(v)>22.0
	slide_age = slide_age+dt if on_ice else 0.0
	if request*v>0 or is_zero_approx(v):
		return request
	var dist := 217.6 if is_zero_approx(request) else 38.4
	return move_toward(v,request,dt*top*top/(2*dist))

func peel(p: Vector2i) -> void:
	ice.erase(p)
	chips.append({"pt":Vector2(p)*64+Vector2(32,36),"age":0.0})
	Sfx.play("crack")

func coat(b,rc: Rect2,v: int) -> void:
	var w := rc.size.x
	var u := w/64
	var a := rc.position
	var mid := rc.get_center()
	var poly := PackedVector2Array()
	for pt in [Vector2(9,2),Vector2(55,2),Vector2(62,9),Vector2(62,55),Vector2(55,62),Vector2(9,62),Vector2(2,55),Vector2(2,9),Vector2(9,2)]:
		poly.append(a+pt*u)
	b.draw_colored_polygon(poly.slice(0,8),Color("80e5ff91"))
	b.draw_polyline(poly,Color("95f0ff"),3*u,true)
	b.draw_colored_polygon(PackedVector2Array([a+Vector2(4,11)*u,a+Vector2(11,3)*u,a+Vector2(55,3)*u,a+Vector2(60,11)*u,a+Vector2(42,9)*u,a+Vector2(35,15)*u,a+Vector2(17,10)*u,a+Vector2(5,19)*u]),SNOW)
	b.draw_line(a+Vector2(9,43)*u,a+Vector2(36,16)*u,Color("ffffff78"),6*u,true)
	match v:
		0:
			for i in 6:
				var d := Vector2.from_angle(i*PI/3)*u
				b.draw_line(mid,mid+d*17,SNOW,2.6*u,true)
				for side in [-1,1]:
					b.draw_line(mid+d*9,mid+d*13+d.orthogonal()*side*4,SNOW,2*u,true)
		1:
			for k in [11,28,49]:
				var p := a+Vector2(k,57)*u
				b.draw_colored_polygon(PackedVector2Array([p-Vector2(6,0)*u,p+Vector2(0,8+k%7)*u,p+Vector2(5,-2)*u]),SNOW)
		2:
			for j in [0,1]:
				var s := u if j==0 else -u
				b.draw_colored_polygon(PackedVector2Array([mid+Vector2(-28,1)*s,mid+Vector2(-15,14)*s,mid+Vector2(-13,7)*s,mid+Vector2(1,27)*s,mid+Vector2(-26,26)*s]),SNOW)
		3:
			for f in [Vector3(16,39,5),Vector3(28,30,3),Vector3(43,42,7),Vector3(48,21,3)]:
				b.draw_arc(a+Vector2(f.x,f.y)*u,f.z*u,0,TAU,14,SNOW,2*u,true)

func draw(b) -> void:
	for i in fish.size():
		var p: Vector2i = fish[i]
		var k := time*8+i*2
		var hop := pow(maxf(0,sin(k)),2)
		var center := Vector2(p)*64+Vector2(32,-22-hop*13)
		var dir := -1 if b.me.position.x<center.x else 1
		var pose := Transform2D(-dir*hop*0.21,Vector2(dir*(1.05-0.05*hop),0.96+0.07*hop),0,center)
		var rc := Rect2(-32,-23,64,46)
		var pivot := Vector2(-15,2)
		var wag := Transform2D(sin(k*2)*0.44,Vector2.ZERO)
		wag.origin=pivot-wag.basis_xform(pivot)
		b.draw_set_transform_matrix(pose*wag)
		b.draw_texture_rect(FISH_TAIL,rc,false)
		b.draw_set_transform_matrix(pose)
		b.draw_texture_rect(FISH_BODY,rc,false)
		var look := Vector2(absf(b.me.position.x-center.x),b.me.position.y-center.y).normalized()
		b.draw_texture_rect(FISH_EYES,Rect2(rc.position+look*1.85,rc.size),false)
		b.draw_set_transform(Vector2.ZERO)
		var face := center+Vector2(0,-35)
		b.draw_circle(face,12,INK)
		b.draw_arc(face,9,-PI/2,TAU*left/6-PI/2,22,AQUA if left>1.5 else Color("ffbd46"),2.6,true)
		b.draw_line(face,face+Vector2(0,-6),SNOW,2)
		b.draw_line(face,face+Vector2(4,2),SNOW,2)
	for chip in chips:
		var t: float = chip.age
		if t>0.51:
			continue
		for i in 15:
			var q: Vector2 = chip.pt + Vector2.from_angle(i*2.4)*(110+(i*83)%240)*t+Vector2(0,480*t*t-135*t)
			var d := Vector2.from_angle(t*13+i)*(1-t/0.56)
			var tri := PackedVector2Array([q+d*16,q+d.orthogonal()*7,q-d*8-d.orthogonal()*5])
			b.draw_colored_polygon(tri,SNOW if i%2 else BLUE)
			b.draw_line(tri[0],tri[1],Color.WHITE,2)
	for fx in rewards:
		var t: float = fx.age
		var end: Vector2 = fx.pt+Vector2(0,-76)
		if is_instance_valid(button) and button.visible:
			end = b.get_global_transform_with_canvas().affine_inverse()*(button.get_global_transform_with_canvas()*(button.size*0.5))
		var u := minf(t/0.36,1.0)
		if t < 0.42:
			var pop := 1-t/0.42
			for i in 8:
				var d := Vector2.from_angle(i*TAU/8)
				var pt: Vector2 = fx.pt+d*(30+48*(1-pop))
				b.draw_line(pt,pt+d*pop*22,Color("ffe453"),pop*6+1,true)
			var tag: Vector2 = fx.pt+Vector2(-75,-61-84*t)
			b.draw_string_outline(FONT,tag,"−1",HORIZONTAL_ALIGNMENT_CENTER,150,46,11,INK)
			b.draw_string(FONT,tag,"−1",HORIZONTAL_ALIGNMENT_CENTER,150,46,Color("fff366"))
		if u<1:
			var pos: Vector2 = fx.pt
			for i in range(6,-1,-1):
				var v := maxf(0,u-i*0.033)
				pos = fx.pt.lerp(end,v)+Vector2(65,-48)*sin(PI*v)
				b.draw_circle(pos,14-i*1.9,AQUA if i%2 else SNOW)
			b.draw_circle(pos,26,INK)
			b.draw_circle(pos,22,Color("ffdb32"))
			b.draw_circle(pos,17,INK)
			b.draw_line(pos,pos+Vector2(0,-12),SNOW,4,true)
			b.draw_line(pos,pos+Vector2(9,5),SNOW,4,true)
