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
		if not b.grid[p] in Board.PIECES or blocked.has(p.x) or ice.has(p) or stones.has(p) or p == cap or p == feet:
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
	cap_tick(b,dt)
	stone_tick(b,dt)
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
	if panic>0 or fish.size() or rewards.size() or chips.size() or on_ice:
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
	if cap.x>=0 or cap_burst<0.52:
		cap_art(b)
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

# A negative age is an untouched tile. Once started a countdown never resets.
var stones := {}
var panic := 0.0
var next_bridge := 47
var scan_after := 0.0
const FALL_DELAY := 0.8

func bridge_search(b,feet: Vector2i) -> void:
	var h: int = b.best_height
	var base := h-h%410
	if h<maxi(next_bridge,base+47) or h>=base+70 or time<scan_after:
		return
	scan_after = time+0.24
	if b._hazard_busy() or not b.ride.is_empty() or not fish.is_empty():
		return
	# Only change existing terrain. Never insert solids over the player.
	for dy in [-1,-2,0,1]:
		for x in range(7):
			var start := Vector2i(x,feet.y+dy)
			if start.y*64 > b.lava_y-135 or feet.x in range(x,x+4):
				continue
			var valid := true
			for j in 4:
				var c := start+Vector2i(j,0)
				if not b.grid.get(c,"") in Board.PIECES or b.anchor.has(c) or b.cracked.has(c) or b.ore.has(c) or ice.has(c) or stones.has(c) or b.grid.has(c+Vector2i.UP) or b.grid.has(c+Vector2i(0,-2)):
					valid = false
					break
				if h<base+53 and not (b.grid.get(c+Vector2i.DOWN,"") in Board.PIECES or b.grid.get(c+Vector2i(0,2),"") in Board.PIECES):
					valid = false
					break
			if valid:
				for j in 4:
					stones[start+Vector2i(j,0)] = -1.0
				next_bridge = h+rng.randi_range(6,8)
				b.queue_redraw()
				return

func stone_tick(b,dt: float) -> void:
	panic = 0
	if stones.is_empty() and (b.best_height%410<47 or b.best_height%410>=70):
		return
	var feet := Vector2i(floori(b.me.position.x/64),floori((b.me.position.y+26)/64))
	if b.me.on_floor:
		bridge_search(b,feet)
	if stones.is_empty():
		return
	var fell := false
	for c: Vector2i in stones.keys():
		if not b.grid.has(c):
			stones.erase(c)
			continue
		var here: bool = b.me.on_floor and b.me.alive and c==feet
		var age: float = stones[c]
		if age<0:
			if not here:
				continue
			age = 0
			Sfx.play("land",0.84,-6.0)
		if age<0.35 and age+dt>=0.35:
			Sfx.play("break",1.33,-10.0)
		age += dt
		stones[c] = age
		if here:
			panic = age
		b.queue_redraw()
		if age+0.000001>=FALL_DELAY:
			stones.erase(c)
			b.grid.erase(c)
			b.cracked.erase(c)
			b._break_fx_at(c,Color("d69950"))
			b.break_fx.append([c,0.0,1])
			fell = true
	if fell:
		Sfx.play("break",0.85,-2.0)
		b._settle_grid()

func draw_stone(b,c: Vector2i) -> void:
	var age: float = stones[c]
	var o := Vector2(c)*64
	if age>=0:
		o += Vector2(sin(age*64)*age*3,3)
	var edge := Color("492f39")
	var gold := Color("ffce80")
	var moss := Color("8bb54e")
	var shape := PackedVector2Array([Vector2(9,3),Vector2(54,3),Vector2(61,10),Vector2(61,53),Vector2(54,61),Vector2(9,61),Vector2(3,53),Vector2(3,10),Vector2(9,3)])
	for i in shape.size():
		shape[i] += o
	b.draw_colored_polygon(shape,Color("bd7843"))
	b.draw_rect(Rect2(o+Vector2(5,6),Vector2(54,44)),gold)
	b.draw_line(o+Vector2(9,8),o+Vector2(53,8),Color("fff0b3"),6)
	b.draw_polyline(shape,edge,5,true)
	var spiral := PackedVector2Array()
	for i in 22:
		spiral.append(o+Vector2(31,30)+Vector2.RIGHT.rotated(i*0.44+c.x*1.57)*(3+i*0.85))
	b.draw_polyline(spiral,Color("995435"),5,true)
	for j in 3:
		b.draw_circle(o+Vector2(10+j*6 if c.x%2==0 else 54-j*6,9),6-j,moss)
	if age<0:
		return
	var k := clampf(age/FALL_DELAY,0,1)
	var crack := PackedVector2Array([o+Vector2(21,1),o+Vector2(34,18),o+Vector2(25,30),o+Vector2(40,41),o+Vector2(26,63)])
	b.draw_polyline(crack.slice(0,mini(5,2+int(k*5))),edge,3+k*5,true)
	if age>=0.35:
		b.draw_line(o+Vector2(27,30),o+Vector2(60,16),edge,5,true)
		b.draw_line(o+Vector2(34,37),o+Vector2(3,48),edge,5,true)
		for i in 7:
			var t := fposmod(age*2.8+i*0.31,1)
			b.draw_circle(o+Vector2(7+(i*19)%52,63+60*t*t),3.6-t*2,Color(gold,1-t))

# Mushroom cave. Cells are keyed by their support, never by the cap's overhang.
const CAP_H := 53.0
const CAP_W := 64.0*1.14
const WARN := 0.60
const READY := WARN+0.25
const PRESS := 0.13
var cap := Vector2i(-1,-1)
var cap_age := 0.0
var cap_kind := ""
var cap_press := 0.0
var cap_burst := 1.0
var cap_origin := Vector2.ZERO
var cap_jump := false
var cap_next := 17
var cap_scan := 0.0
var cap_shade: GradientTexture2D

func plant(b,c: Vector2i) -> void:
	cap = c
	cap_kind = b.grid[c]
	cap_age = 0
	cap_press = 0
	b.queue_redraw()

func find_cap(b) -> void:
	var h: int = b.best_height
	var local := h%410
	if local<17 or local>=30 or h<cap_next or time<cap_scan:
		return
	cap_scan = time+0.35
	if b._hazard_busy() or not b.ride.is_empty() or not fish.is_empty() or not b.me.on_floor:
		return
	var feet := Vector2i(floori(b.me.position.x/64),roundi((b.me.position.y+25)/64))
	var options: Array[Vector2i] = []
	for x in range(maxi(0,feet.x-3),mini(10,feet.x+4)):
		if x==feet.x:
			continue
		for y in range(feet.y-1,feet.y+3):
			var c := Vector2i(x,y)
			if not b.grid.get(c,"") in Board.PIECES or ice.has(c) or stones.has(c) or b.cracked.has(c) or b.ore.has(c) or b.anchor.has(c) or y*64>b.lava_y-110:
				continue
			var room := Rect2(x*64,(y-6)*64,64,384)
			if b.piece_hits_rect(room) or b.me.rect().intersects(room) or not open_path(b,feet,c):
				continue
			var clear := true
			for j in range(1,7):
				if b.grid.has(c+Vector2i(0,-j)):
					clear = false
					break
			if clear:
				options.append(c)
	if not options.is_empty():
		plant(b,options[rng.randi_range(0,options.size()-1)])
		cap_next = h+rng.randi_range(5,7)

func covered(b) -> bool:
	return b.grid.get(cap,"")!=cap_kind or b.grid.has(cap+Vector2i.UP) or b.piece_hits_rect(Rect2(Vector2(cap)*64+Vector2(1,-53),Vector2(62,53)))

func burst_cap(b,launch: bool) -> void:
	if cap.x<0:
		return
	cap_origin = Vector2(cap)*64+Vector2(32,-18)
	cap_jump = launch
	cap_burst = 0
	cap = Vector2i(-1,-1)
	cap_press = 0
	if not launch:
		Sfx.play("puff",1.28,-4.0)
	b.queue_redraw()

func cap_tick(b,dt: float) -> void:
	if cap_burst<0.52:
		cap_burst += dt
		b.queue_redraw()
	if cap.x<0:
		if cap_burst>=0.52:
			find_cap(b)
		return
	if covered(b) or (b.lava_y<=cap.y*64):
		burst_cap(b,false)
		return
	cap_age += dt
	b.queue_redraw()

func cap_move(b,cat,old_foot: float,dt: float) -> void:
	if cap.x<0 or cap_age<READY:
		return
	if covered(b):
		burst_cap(b,false)
		return
	var top := cap.y*64-CAP_H
	if cap_press<=0:
		if cat.velocity.y<0 or floori(cat.position.x/64)!=cap.x or old_foot>top+1 or cat.position.y+25<top:
			return
		Sfx.play("land",1.35,-7.0)
	elif cat.velocity.y<0:
		burst_cap(b,false)
		return
	cap_press = minf(PRESS,cap_press+dt)
	cat.position.y = top-25+CAP_H*0.53*smoothstep(0,PRESS,cap_press)
	cat.on_floor = false
	cat.velocity = Vector2.ZERO
	cat.coyote_timer = 0
	cat.jump_buffer = 0
	cat.squash_timer = cat.SQUASH_TIME*cap_press/PRESS
	if cap_press>=PRESS:
		cat.squash_timer = 0
		cat._reset_air_moves()
		cat.air_jumps_left = 2
		cat.velocity.y = cat.JUMP_VEL*sqrt(1.7)*cat.stat_jump
		cat.floating = false
		cat.dash_timer = 0
		Sfx.play("jump",0.83,-1.0)
		burst_cap(b,true)

func cap_art(b) -> void:
	if cap_burst<0.52:
		var t := cap_burst/0.52
		for j in 18:
			var d := Vector2(cos(j*2.4)*(52+j%4*18),-50-j%6*28)
			var p := cap_origin+d*t+Vector2(0,95*t*t)
			b.draw_circle(p,(3+j%4)*(1-t),Color(AQUA if j%3 else Color("fff29a"),1-t*t))
	if cap.x<0:
		return
	var center := Vector2(cap)*64+Vector2(32,0)
	var grow := smoothstep(WARN,READY,cap_age)
	var load_k := smoothstep(0,PRESS,cap_press)
	var pulse := 0.5+0.5*sin(cap_age*8)
	if cap_shade==null:
		cap_shade = GradientTexture2D.new()
		cap_shade.width = 96
		cap_shade.height = 32
		cap_shade.fill = GradientTexture2D.FILL_RADIAL
		cap_shade.fill_from = Vector2(0.5,0.5)
		cap_shade.fill_to = Vector2(1,0.5)
		cap_shade.gradient = Gradient.new()
		cap_shade.gradient.offsets = PackedFloat32Array([0.0,0.38,0.72,1.0])
		cap_shade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.74),Color(1,1,1,0.22),Color(1,1,1,0)])
	b.draw_texture_rect(cap_shade,Rect2(center-Vector2(40,57),Vector2(80,72)),false,Color(AQUA,0.2+0.13*pulse))
	if grow<1:
		b.draw_texture_rect(cap_shade,Rect2(center-Vector2(31,9),Vector2(62,16)),false,Color("fcffc4",1-grow))
	for j in 6:
		var k := fposmod(cap_age*1.35+float(j)/6,1)
		var at := center+Vector2(24*sin(j*8.4+k*1.3),-3-k*(36+grow*45))
		var radius := 4*sin(k*PI)
		b.draw_circle(at,radius,Color("fffaac") if j%2 else AQUA)
		if j%2:
			b.draw_line(at-Vector2(0,radius*1.9),at+Vector2(0,radius*1.9),Color.WHITE,1.8)
	if grow<=0:
		return
	# Soft ambient occlusion stays on the top bevel, separate from the luminous cap.
	var w := (48+10*load_k)*grow
	b.draw_texture_rect(cap_shade,Rect2(center+Vector2(1-w/2,0),Vector2(w,10+3*load_k)),false,Color("232044",0.32+0.18*load_k))
	b.draw_texture_rect(cap_shade,Rect2(center+Vector2(-15,0),Vector2(30,7)),false,Color("311831",0.55*grow))
	b.draw_set_transform(center,0,Vector2(grow,grow*(1-0.53*load_k)))
	var stem := PackedVector2Array([Vector2(-12,1),Vector2(-8,-10),Vector2(-11,-22),Vector2(11,-22),Vector2(8,-10),Vector2(12,1),Vector2(-12,1)])
	b.draw_colored_polygon(stem,Color("fff5c7"))
	b.draw_polyline(stem,INK,3.5,true)
	var r := (CAP_W-3.6)/2
	var outline := PackedVector2Array()
	var colors := PackedColorArray()
	for j in 25:
		var a := PI*j/24
		outline.append(Vector2(-r*cos(a),-19-32*sin(a)))
		colors.append(Color("0d95bf").lerp(Color("58fff0"),sin(a)))
	for j in 13:
		var a := PI*j/12
		outline.append(Vector2((r-1)*cos(a),-18+7*sin(a)))
		colors.append(Color("2e94b0"))
	b.draw_polygon(outline,colors)
	outline.append(outline[0])
	b.draw_polyline(outline,INK,3.6,true)
	b.draw_polyline(PackedVector2Array([Vector2(-33,-18),Vector2(-16,-21),Vector2(16,-21),Vector2(33,-18)]),INK,3,true)
	for j in range(-3,4):
		b.draw_line(Vector2(j*7,-18),Vector2(j*6,-14),AQUA,2)
	for side in [-1,1]:
		b.draw_circle(Vector2(side*21,-29),4.4,SNOW)
	b.draw_arc(Vector2(-1,-16),30,3.87,4.43,10,SNOW,3,true)
	var arrow := PackedVector2Array([Vector2(-10,-30),Vector2(0,-41),Vector2(10,-30)])
	b.draw_polyline(arrow,Color("13718b"),8,true)
	b.draw_polyline(arrow,Color("fff892"),5.5,true)
	b.draw_set_transform(Vector2.ZERO)
