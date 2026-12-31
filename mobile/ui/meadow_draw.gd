extends "res://mobile/ui/meadow_collection.gd"
const W := preload("res://core/scripts/weapons.gd")
const Machine := preload("res://core/scripts/gacha_machine.gd")
const RED := Color("ff385a")
const ICE := Color("e6f8ff")
enum { CLOSED, ODDS, RESULT, CONFIRM }
var host
var machine := Control.new()
var shelf := Control.new()
var free_btn: Button
var pop := Control.new()
var state := CLOSED
var gear := false
var mode := GameState.GACHA_RANDOM
var pool: Array = []
var hits: Array = []
var groups: Array = []
var ordered := false
var fresh := 0
var busy := false
var skipped := false
var elapsed := 0.0
var age := 0.0
var floor_y := 0.0
var zoom := 1.0
var available := 0.0
var quote := []

func setup(owner_title,view: Vector2,safe: Vector2,bottom: float) -> void:
	host = owner_title
	inset_shadow = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ko = TranslationServer.get_locale().begins_with("ko")
	scale = Vector2.ONE*view.x/390
	size = view/scale
	inset = safe.x/scale.y
	available = size.y-inset-safe.y/scale.y
	var h := bottom/scale.y-inset
	# Preserve button, text and currency proportions. Fit only the machine.
	shelf.size = Vector2(390,240)
	shelf.position.y = inset+h-shelf.size.y
	zoom = clampf((shelf.position.y-inset-145)/374,0.01,1.0)
	machine.size = Vector2(390,374)*zoom
	machine.position = Vector2(195-machine.size.x/2,inset+145+(shelf.position.y-inset-145-machine.size.y)/2)
	setup_balls()
	machine.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(machine)
	machine.draw.connect(paint_machine)
	for m in host._gacha_modes():
		host._gacha_machines[m] = machine
	for i in 2:
		button(self,Rect2(18+i*177,inset+86,177,52),select.bind(i),word("캐릭터 뽑기","Cats") if i==0 else word("장비 뽑기","Gear"))
	add_child(shelf)
	shelf.draw.connect(paint_shelf)
	button(shelf,Rect2(210,0,166,56),open_odds,word("확률 보기","Odds"))
	free_btn = button(shelf,Rect2(16,68,358,50),claim,tr("BM_FREE_GACHA"))
	for i in 2:
		button(shelf,Rect2(16+184*i,141,174,87),buy.bind(i),word("뽑기","Draw"))
	host._gacha_result.get_meta("card").hide()
	host._gacha_result.add_child(pop)
	pop.draw.connect(paint_popup)
	host._gacha_show.classic = self
	host._gacha_show.add_child(overlay)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.scale = scale
	overlay.size = size
	overlay.draw.connect(paint_overlay)
	skip_btn = button(overlay,Rect2(268,inset+24,106,42),skip_show,word("전체 스킵 »","Skip all »"))
	init_notice()
	visibility_changed.connect(refresh)
	refresh()

func skip_show() -> void:
	if not host._gacha_show.visible:
		return
	skipped = true
	host._gacha_show.finish()

func select(i: int) -> void:
	if busy:
		return
	Sfx.play("click")
	clear_notice()
	var changed: bool = host._gacha_tab != i
	host._set_gacha_tab(i)
	refresh()
	if changed:
		jostle()

func refresh() -> void:
	gear = host._gacha_tab==1
	mode = GameState.GACHA_GEAR if gear else GameState.GACHA_RANDOM
	pool = GameState.weapon_pool() if gear else GameState.gacha_pool(mode)

	free_btn.visible = Bm.free_gacha_on() and (Bm.ads_on() or Bm.vip_on()) and not pool.is_empty()
	free_btn.disabled = not Bm.free_gacha_ready(place()) or busy or not Bm.ad_ready(place())
	shelf.queue_redraw()
	machine.queue_redraw()
	queue_redraw()

var settle_left := 0.0
const DrawMotion := preload("res://core/scripts/ui_motion.gd")

func jostle() -> void:
	if busy or state != CLOSED or host._gacha_show.visible or DrawMotion._skip():
		return
	settle_left = 1.1
	for i in speeds.size():
		# A small impulse under the pile. Let the existing wall and ball contacts settle it.
		speeds[i] = Vector2(115*sin(2.37*i+int(gear)), -85-(i*41)%112)
	machine.queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	animate_notice(delta)
	elapsed += delta
	age += delta
	result_lock = maxf(0,result_lock-delta)
	if host._gacha_show.visible:
		return
	if state!=CLOSED:
		if state==RESULT and age-delta<1.6:
			pop.queue_redraw()
		return
	if host._pager.page != host.TAB_GACHA:
		settle_left = 0
		return
	if gear!=(host._gacha_tab==1) or fmod(elapsed,1.0)<delta:
		refresh()
	if settle_left > 0 and not busy:
		var dt := minf(settle_left,minf(delta,0.05))
		settle_left -= dt
		var steps := maxi(1,ceili(dt*120))
		for j in steps:
			ball_step(dt/steps)
		machine.queue_redraw()
	if fmod(elapsed,0.033)<delta:
		machine.queue_redraw()
		queue_redraw()

func place() -> String:
	return Bm.FREE_GEAR if gear else Bm.FREE_GACHA

func wallet() -> int:
	return GameState.cans if gear else GameState.gold

func claim() -> void:
	if busy or state!=CLOSED or host._gacha_show.visible or not Bm.free_gacha_ready(place()):
		return
	clear_notice()
	busy = true
	skipped = false
	free_btn.disabled = true
	await host._on_free_gacha(place())
	busy = false
	if is_inside_tree():
		refresh()

func buy(i: int) -> void:
	if busy or state!=CLOSED or host._gacha_show.visible:
		return
	var n: int = 1 if i==0 else host._gacha_bulk_n(mode)
	var cost: int = host._gacha_price(n,mode)
	if not host._gacha_sold_out(mode) and cost>wallet():
		Sfx.play("error")
		notify_short(i,n,cost)
		return
	clear_notice()
	purchase(n)

func purchase(n: int) -> void:
	busy = true
	skipped = false
	host._gacha_n[mode] = n
	host._on_gacha(mode)
	busy = false
	refresh()

const BASE := preload("res://mobile/ui/classic/base.png")
const BODY := [preload("res://mobile/ui/classic/cat.png"),preload("res://mobile/ui/classic/gear.png")]
const WHEEL := preload("res://mobile/ui/classic/wheel.png")
const LID := preload("res://mobile/ui/classic/lidtop0.png")
const CUP := [preload("res://mobile/ui/classic/cupfront0.png"),preload("res://mobile/ui/classic/cupfront1.png")]
const MARK := [preload("res://mobile/ui/classic/markB0.png"),preload("res://mobile/ui/classic/markB1.png")]
const BALLS := [preload("res://mobile/ui/classic/ball0.png"),preload("res://mobile/ui/classic/ball1.png"),preload("res://mobile/ui/classic/ball2.png"),preload("res://mobile/ui/classic/ball3.png"),preload("res://mobile/ui/classic/ball4.png"),preload("res://mobile/ui/classic/ball5.png"),preload("res://mobile/ui/classic/ball6.png"),preload("res://mobile/ui/classic/ball7.png")]
var centers := PackedVector2Array()
var speeds := PackedVector2Array()
var angles := PackedFloat32Array()
var overlay := Control.new()
var skip_btn: Button
var prizes: Array
var current := 0
enum { SPIN, WAITING, OPENING, NEXT }
var phase := SPIN
var clock := 0.0
var crank := -1.0
var halo := GradientTexture2D.new()

func setup_balls() -> void:
	halo.width = 256
	halo.height = 256
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1,0.5)
	halo.gradient = Gradient.new()
	halo.gradient.colors = PackedColorArray([Color("fffdef"),Color("fff1aff5"),Color("ffc24100")])
	halo.gradient.offsets = PackedFloat32Array([0,0.48,1])
	for i in 15:
		centers.append(Vector2(195+(i%4-1.5)*42,142+(i/4-1.7)*36.75))
		speeds.append(Vector2(sin(i*3.71)*95,0))
		angles.append(deg_to_rad((i*73+12)%200-80))
	for i in 150:
		ball_step(0.01)

func ball_step(dt: float) -> void:
	for i in centers.size():
		if crank>=0.12 and crank<0.65:
			var a := (crank-0.17)*11+i*3.74
			speeds[i] += Vector2(sin(a)*1100,cos(a)*690-550)*dt
		speeds[i] = (speeds[i]+Vector2(0,850*dt))*Vector2(0.988,0.995)
		centers[i] += speeds[i]*dt
		angles[i] += deg_to_rad(speeds[i].x*dt*1.3)
	for pass_i in 4:
		for i in centers.size():
			for j in range(i+1,centers.size()):
				var v := centers[j]-centers[i]
				if v.length_squared()>=1714: continue
				var n := v.normalized()
				var offset := n*(41.4-v.length())*0.5
				centers[i] -= offset
				centers[j] += offset
				var impulse := n*maxf(0,(speeds[i]-speeds[j]).dot(n))*0.69
				speeds[i] -= impulse
				speeds[j] += impulse
			var radial := centers[i]-Vector2(195,142)
			if radial.length()>88:
				var normal := radial.normalized()
				centers[i] = Vector2(195,142)+normal*88
				speeds[i] -= normal*maxf(0,speeds[i].dot(normal))*1.52
			if centers[i].y>211:
				centers[i].y = 211
				speeds[i].y = -absf(speeds[i].y)*0.43

func paint_machine() -> void:
	machine.draw_texture_rect(BASE,Rect2(Vector2.ZERO,machine.size),false)
	for i in centers.size():
		machine.draw_set_transform(centers[i]*zoom,angles[i],Vector2.ONE*zoom)
		machine.draw_texture_rect(BALLS[i*3%8],Rect2(-23,-23,46,46),false)
	machine.draw_set_transform(Vector2.ZERO)
	machine.draw_texture_rect(BODY[int(gear)],Rect2(Vector2.ZERO,machine.size),false)
	# White reflections are baked into both glass textures. Pulse the tips in place.
	if not DrawMotion._skip():
		for i in 3:
			var phase_at := fposmod(elapsed*0.51-0.29*i,1.0)
			if phase_at >= 0.32: continue
			var amount := pow(sin(PI*phase_at/0.32),2.0)
			if amount < 0.01: continue
			var origin: Vector2 = [Vector2(90,179),Vector2(131,162),Vector2(268,93)][i]
			var length := (9.0 if i==1 else 15.0)*zoom*amount
			var center := origin*zoom
			for ray in 4:
				var dir := Vector2.RIGHT.rotated(ray*PI*0.5)
				var side := dir.orthogonal()*2.6*zoom
				machine.draw_colored_polygon(PackedVector2Array([center-side,center+dir*length*1.5,center+side]), Color(1,1,1,amount))
	var spin := TAU*smoothstep(0,0.64,crank) if crank>=0 else sin(elapsed*2)*0.085
	machine.draw_set_transform(Vector2(244,280)*zoom,spin,Vector2.ONE*zoom)
	machine.draw_texture_rect(WHEEL,Rect2(-40,-40,80,80),false)
	machine.draw_set_transform(Vector2.ZERO)

# All awards are already committed. The presentation cursor never calls purchase.
func begin_draw(data: Array) -> void:
	settle_left = 0
	prizes = data
	current = 0
	phase = SPIN
	clock = 0
	crank = 0
	skip_btn.visible = false
	Sfx.play("dash",0.8)
	overlay.queue_redraw()

func touch_draw() -> void:
	if phase==SPIN or current>=prizes.size(): return
	if phase==OPENING:
		if prizes.size()==1: return
		if not next_prize(): return
	phase = OPENING
	clock = 0
	Sfx.play("click")
	overlay.queue_redraw()

func next_prize() -> bool:
	current += 1
	if current>=prizes.size():
		host._gacha_show.finish()
		return false
	phase = NEXT
	clock = 0
	return true

func tick_draw(dt: float) -> void:
	var before := clock
	clock += minf(dt,0.09)
	var multi := prizes.size()>1
	match phase:
		SPIN:
			crank = clock
			if before<0.12 and clock>=0.12:
				for i in speeds.size():
					speeds[i] = Vector2(238*sin(i*2.2),-225-(i*51)%280)
			if before<0.54 and clock>=0.54: Sfx.play("puff")
			var steps := ceili((clock-before)*120)
			for j in steps: ball_step((clock-before)/steps)
			machine.queue_redraw()
			if clock>=1.09:
				phase = WAITING
				clock = 0
				crank = -1
				skip_btn.visible = multi
		OPENING:
			var cue := 0.37 if multi else 0.55
			if before<cue and clock>=cue:
				Sfx.play("capsule")
				Sfx.play("record" if prizes[current].grade_up else "reveal")
				GameState.haptic(0.3,0.2)
			if clock>=(0.96 if multi else 0.97): next_prize()
		NEXT:
			if clock>=0.18:
				phase = WAITING
				clock = 0
		WAITING:
			if floori(before*24)==floori(clock*24): return
	overlay.queue_redraw()

func tray_rect(i: int) -> Rect2:
	var h := available/844.0
	return Rect2(17+(i%5)*72.4,inset+(599+86*(i/5))*h,66,78*h)

func prize_id(i: int) -> String:
	return str(prizes[i].get("gear",prizes[i].cat))

func paint_overlay() -> void:
	if current>=prizes.size(): return
	var c := overlay
	var multi := prizes.size()>1
	var h := available/844.0
	var k := minf(h,1)
	var tint := smoothstep(0.78,1.09,clock) if phase==SPIN else 1.0
	var center := Vector2(195,inset+373*h)
	c.draw_rect(Rect2(Vector2.ZERO,size),Color("171443" if gear else "0c235d",0.94*tint))
	if tint>0:
		for i in 16:
			var a := i*TAU/16.0
			c.draw_colored_polygon(PackedVector2Array([center,center+Vector2.RIGHT.rotated(a)*550,center+Vector2.RIGHT.rotated(a+0.16)*550]),Color(1,1,1,0.034*tint))
	if phase!=SPIN:
		label(c,word("장비 뽑기","Gear") if gear else word("캐릭터 뽑기","Cats"),Rect2(0,inset+102*h,390,24*h),18*k,Color("daeaff"))
		var prompt := word("어떤 장비가 나올까?","Which gear will it be?") if gear else word("어떤 고양이가 나올까?","Which cat will it be?")
		label(c,"%d / %d"%[current+1,prizes.size()] if multi else prompt,Rect2(0,inset+130*h,390,38*h),27*k,YELLOW if multi else WHITE)
		if skip_btn.visible:
			var sr := skip_btn.get_rect()
			if skip_btn.button_pressed: sr.position.y += 2
			box(c,sr,Color("bbcff0"),16)
			box(c,sr.grow(-2),Color("21386a"),14)
			label(c,skip_btn.accessibility_name,sr,17,WHITE)
		if phase==WAITING:
			label(c,word("캡슐을 터치해 주세요","Tap the capsule"),Rect2(0,inset+504*h+sin(clock*3)*3,390,33*h),23*k,WHITE)
			if multi: label(c,word("연속 터치로 빠르게 열 수 있어요","Keep tapping to open faster"),Rect2(0,inset+541*h,390,23*h),16*k,Color("cde2ff"))
		if multi:
			for i in prizes.size():
				var r := tray_rect(i)
				if i>=current:
					box(c,r,Color("ffe75b" if i==current else "586893"),14)
					box(c,r.grow(-2),Color("101b45"),12)
					label(c,str(i+1),r,19,YELLOW if i==current else Color("8394b9"))
				else:
					box(c,r,Color("faf3ff" if gear else "fff9e5"),14,2,Color("d9b9ff" if gear else "ffda73"))
					var id := prize_id(i)
					art(c,id,Rect2(r.position+Vector2(7,3),Vector2(52,r.size.y*0.62)))
					label(c,item_name(id),Rect2(r.position+Vector2(3,r.size.y*0.66),Vector2(60,r.size.y*0.26)),15*k)
					if prizes[i].fresh: badge(c,Rect2(r.position-Vector2(1,4),Vector2(34,17)),"NEW",RED,12)
	paint_capsule(center,k,multi)

func paint_capsule(center: Vector2,k: float,multi: bool) -> void:
	var c := overlay
	var t := clock*(1.5 if multi else 1.0) if phase==OPENING else 0.0
	var rot := 0.0
	var pos := center
	var scale_ball := k
	if phase==SPIN:
		if clock<0.49: return
		var emerge := smoothstep(0.49,0.65,clock)
		var rise := smoothstep(0.72,1.09,clock)
		pos = (machine.position+Vector2(146,269+63*emerge)*zoom).lerp(center,rise)
		pos.y -= 34*sin(rise*PI)
		scale_ball = lerpf(0.03+0.22*emerge,rise*0.04+k,rise)
		rot = TAU*smoothstep(0.57,1.09,clock)
	elif phase==NEXT:
		var arrive := smoothstep(0,0.18,clock)
		pos.y += 72*(1-arrive)
		scale_ball *= arrive
		rot = -1.1*(1-arrive)
	if scale_ball<0.001: return
	var pop_t := smoothstep(0.55,0.91,t)
	var fly := smoothstep(1.08,1.44,t) if multi else 0.0
	var wind := smoothstep(0,0.15,t)
	var twist := smoothstep(0.13,0.41,t)
	var unlock := smoothstep(0.42,0.54,t)
	rot += -0.16*wind+0.21*twist-0.05*unlock
	var gap := 12*unlock
	if phase!=SPIN:
		var glow_radius := 200*k*(1+0.35*pop_t)
		c.draw_texture_rect(halo,Rect2(pos-Vector2(0,22*k)-Vector2.ONE*glow_radius,Vector2.ONE*2*glow_radius),false,Color(1,1,1,(0.52+0.48*unlock)*(1-fly)))
	if pop_t<1:
		var bounds := Rect2(-105,-105,210,210)
		for j in 2:
			var alpha := 1-smoothstep(0.12,0.95,pop_t)
			var offset := Vector2(120*pop_t*pop_t,-gap-200*pop_t) if j==0 else Vector2(0,gap+135*pop_t)
			var base := pos+offset*scale_ball
			var angle := rot+(0.84*pop_t if j==0 else 0.0)
			c.draw_set_transform(base,angle,Vector2.ONE*scale_ball)
			c.draw_texture_rect(LID if j==0 else CUP[int(gear)],bounds,false,Color(1,1,1,alpha))
			var a := -0.58-0.82*wind+1.4*twist if j==0 else 0.12+0.74*wind-0.86*twist
			for i in range(1,18):
				var b := a+i*TAU/18
				if cos(b)>0:
					var q := Vector2(94*sin(b),10*cos(b)+(-14 if j==0 else 12))
					c.draw_line(q-Vector2(0,4),q+Vector2(0,4),Color("79ccf1" if j==0 else ("7045d2" if gear else "ffa128"),0.78*alpha),3*cos(b),true)
			if cos(a)>0:
				c.draw_set_transform(base+Vector2((94 if j==0 else 79)*sin(a),10*cos(a)-1).rotated(angle)*scale_ball,angle,Vector2(cos(a),1)*scale_ball)
				if j==0:
					c.draw_colored_polygon(PackedVector2Array([Vector2(-10,-8),Vector2(0,-20),Vector2(10,-8)]),Color(INK,alpha))
				else: c.draw_texture_rect(MARK[int(gear)],bounds,false,Color(1,1,1,alpha))
		var glow := smoothstep(0.26,0.52,t)*(1-pop_t)
		if glow>0:
			c.draw_set_transform(pos+Vector2(0,6),rot,Vector2(1,0.12)*scale_ball)
			c.draw_circle(Vector2.ZERO,101,Color(1,0.99,0.79,glow))
		c.draw_set_transform(Vector2.ZERO)
	if t<0.55: return
	var jump := sin(PI*clampf((t-0.55)/0.43,0,1))
	var radius := (76+14*jump)*k*smoothstep(0.55,0.71,t)
	pos.y -= 34*jump
	if multi:
		pos = pos.lerp(tray_rect(current).get_center()-Vector2(0,9),fly)
		pos.y -= 32*sin(fly*PI)
		radius = lerpf(radius,24*k,fly)
	if radius>5: art(c,prize_id(current),Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2))
	var burst := clampf((t-0.55)/0.61,0,1)
	if burst>0.07 and burst<0.93:
		for i in 18:
			var dir := Vector2.RIGHT.rotated(i*2.4)
			var p: Vector2 = center+dir*k*(110+i%4*23)*(1-pow(1-burst,3))
			star(c,p,(5+i%3*2)*sin(burst*PI),[WHITE,YELLOW,BLUE,RED][i%4])
	if t<0.72: c.draw_circle(center,165*k,Color(1,1,0.88,0.78*sin((t-0.55)/0.17*PI)))
	if t>0.68 and fly==0:
		label(c,item_name(prize_id(current)),Rect2(20,center.y+123*k,350,36*k),24*k,WHITE)




func star(c: Control,p: Vector2,r: float,col: Color) -> void:
	if r<1.4: return
	for k in [1.0,0.68]:
		var points := PackedVector2Array()
		for j in 8:
			points.append(p+Vector2.RIGHT.rotated(j*PI/4)*r*k*(1.0 if j%2==0 else 0.4))
		c.draw_colored_polygon(points,INK if k==1 else col)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),ICE)
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,shelf.position.y+10),false)
	draw_set_transform(Vector2(0,inset))
	box(self,Rect2(14,86,362,55),Color("cbecff"),24,3,MUTED)
	for i in 2:
		var r := Rect2(20+175*i,92,176,41)
		var text := word("캐릭터 뽑기","Cats") if i==0 else word("장비 뽑기","Gear")
		if gear==(i==1):
			face(self,r,text,YELLOW,20)
		else:
			label(self,text,r,20,MUTED)
	var origin := Vector2(195,machine.position.y-inset+178*zoom)
	for i in 16:
		var a := TAU*i/16
		var edge := PackedVector2Array([origin])
		for j in 2:
			var dir := Vector2.RIGHT.rotated(a+j*0.18)
			edge.append(origin+dir*minf(290,175*zoom/maxf(0.01,absf(dir.y))))
		draw_colored_polygon(edge,Color(1,1,1,0.05))
	for i in 4:
		var p: Vector2 = [Vector2(-142,48),Vector2(156,80),Vector2(140,293),Vector2(-160,248)][i]
		var t := 0.28 if DrawMotion._skip() else fposmod(elapsed/(1.65+0.13*i)+0.37*i,1.0)
		var shimmer := smoothstep(0.0,0.28,t)*(1.0-smoothstep(0.28,0.78,t))
		var at := Vector2(195,machine.position.y-inset)+(p+Vector2(0,4-8*shimmer))*zoom
		draw_set_transform(at,0.45*(shimmer-0.5))
		star(self,Vector2.ZERO,(3.4+9*shimmer)*zoom,YELLOW if i%2==0 else WHITE)
		draw_set_transform(Vector2.ZERO)

func art(c: Control,id: String,r: Rect2) -> void:
	if gear:
		var tex := W.icon_tex(id,maxi(1,GameState.weapon_level(id)))
		if tex:
			var dim := tex.get_size()
			dim *= minf(r.size.x/dim.x,r.size.y/dim.y)
			c.draw_texture_rect(tex,Rect2(r.get_center()-dim/2,dim),false)
	else:
		Player.paint_cat(c,r.get_center(),minf(r.size.y*0.697,r.size.x),0.0,true,false,GameState.cat_skin(id))

func badge(c: Control,r: Rect2,text: String,col := RED,fs := 14) -> void:
	box(c,r,col,10,2)
	label(c,text,r.grow(-2),fs,WHITE if col==RED else INK)

func price(c: Control,x: float,y: float,cost: int) -> void:
	box(c,Rect2(x,y,105,31),WHITE,16,2)
	Kit.draw_tex(c,"can.png" if gear else "coin.png",Rect2(x+17,y+4,23,23))
	label(c,str(cost),Rect2(x+41,y,50,30),20,INK if wallet()>=cost else Color("cc1c39"))

func paint_shelf() -> void:
	var c := shelf
	var n := pool.size()
	var title := word("획득 가능 장비 %d종","Available gear · %d") if gear else word("고양이 %d종","Featured cats · %d")
	label(c,title%n,Rect2(16,0,195,29),21,INK,false)
	var sub := word("각 1/%d · 동일 확률","Equal chance · 1/%d")%n
	if not gear and GameState.weekly_gacha_on():
		var sec := GameState.pickup_left_sec()
		sub = word("%d일 %d시간 후 교체","Refresh in %dd %dh")%[sec/86400,sec%86400/3600] if sec>=3600 else word("%d분 후 교체","Refresh in %dm")%ceili(sec/60.0)
	label(c,sub if n else tr("SHOP_GACHA_SOLD_OUT"),Rect2(16,27,249,25),16,MUTED,false)
	face(c,Rect2(213,4,161,45),word("목록 및 확률 보기 >","List & odds >"),WHITE,17)
	if free_btn.visible:
		var free_y := face(c,Rect2(16,68,358,50),"",Color("cedbea") if free_btn.disabled else WHITE)
		var txt := tr("BM_FREE_GACHA").format({"n":Bm.free_gacha_n(place())})
		if Bm.free_gacha_left(place())<=0:
			txt = tr("BM_FREE_DONE")
		elif not Bm.vip_on():
			txt = word("광고 보고  ","Watch ad · ")+txt
			if not free_btn.disabled and ko:
				box(c,Rect2(98,80+free_y,27,20),INK,7)
				c.draw_colored_polygon(PackedVector2Array([Vector2(109,84+free_y),Vector2(118,90+free_y),Vector2(109,96+free_y)]),WHITE)
		label(c,txt,Rect2(128 if ko and not free_btn.disabled and not Bm.vip_on() else 72,70+free_y,242 if not ko or free_btn.disabled or Bm.vip_on() else 174,40),19,MUTED if free_btn.disabled else INK)
	for i in 2:
		var count: int = 1 if i==0 else host._gacha_bulk_n(mode)
		var cost: int = host._gacha_price(count,mode)
		var x := 16+184*i
		var cost_y := face(c,Rect2(x,141,174,87),"",BLUE if i==0 else YELLOW)
		label(c,word("%d회 뽑기","Draw ×%d")%count if n else word("완료","Complete"),Rect2(x,146+cost_y,174,39),24)
		if n:
			price(c,x+35,186+cost_y,cost)
		var full: int = count*host._gacha_price(1,mode)
		if n and cost<full:
			badge(c,Rect2(x+88,124,73,26),word("%d%% 할인","-%d%%")%roundi(100.0*(full-cost)/full))

func open_odds() -> void:
	refresh()
	if not pool.is_empty():
		layout(ODDS)

func show_results(pull: Array) -> void:
	refresh()
	hits.clear()
	groups.clear()
	fresh = 0
	ordered = true
	selected_row = 0
	result_lock = 0.32
	age = 2.0 if skipped else 0.0
	var seen := {}
	for hit in pull:
		var id := str(hit.get("gear",hit.get("cat","")))
		var row := {"id":id,"new":hit.fresh,"count":1}
		hits.append(row)
		if hit.fresh:
			fresh += 1
		if seen.has(id):
			seen[id].count += 1
		else:
			seen[id] = row.duplicate()
			groups.append(seen[id])
	layout(RESULT)

func back() -> void:
	if result_lock>0 and state==RESULT: return
	if state==CONFIRM:
		layout(RESULT)
	else:
		state = CLOSED
		host._gacha_result.hide()
		host._sync_hud()
		refresh()

func go_book(id := "") -> void:
	if age<0.28:
		return
	back()
	host._lobby_goto(host.TAB_ITEMS if gear else host.TAB_CHARS,false)
	if not id.is_empty():
		if gear:
			host._wpn.book.call_deferred("open_item",id)
		elif host._book!=null:
			host._book.call_deferred("open_cat",id)

func toggle_order() -> void:
	selected_row = 0
	ordered = not ordered
	age = 2
	layout(RESULT)

func retry_data() -> Array:
	var n := mini(hits.size(),host._gacha_cap(mode))
	return [n,host._gacha_price(n,mode),wallet(),host._gacha_sold_out(mode)]

func retry() -> void:
	if state==RESULT and result_lock<=0 and age>0.3:
		quote = retry_data()
		layout(CONFIRM)

func accept() -> void:
	if state!=CONFIRM or busy or host._gacha_show.visible:
		return
	if short_retry() and quote==retry_data():
		host.wallet_help("retry","",gear,quote[1])
		return
	if quote!=retry_data() or quote[3] or quote[1]>quote[2]:
		quote = retry_data()
		layout(CONFIRM)
		return
	state = CLOSED
	host._gacha_result.hide()
	purchase(quote[0])

func grid_rect(i: int) -> Rect2:
	if state==RESULT:
		var col := i%5
		return Rect2(18+col*64,375+(i/5)*56,61,51) if ordered or groups.size()>5 else Rect2(18+col*64,382,61,89)
	var odds := state==ODDS
	var n := pool.size() if odds else (hits.size() if ordered else groups.size())
	var cols := 3 if odds else (5 if ordered else (2 if n<=4 else 3))
	var rows := ceili(float(n)/cols)
	var y := 107 if odds else 171
	var h := (384.0 if odds else 306.0)/maxi(2,rows)
	var w := 326.0/cols
	return Rect2(18+(i%cols)*w,y+(i/cols)*h,w-8,h-10)

func layout(next: int) -> void:
	clear_notice()
	state = next
	for child in pop.get_children():
		child.hide()
		child.queue_free()
	var single := hits.size()==1
	var h := 655 if not single else 568
	if next==ODDS:
		h = 649
	elif next==CONFIRM:
		h = 320
	pop.size = Vector2(354,h)
	var s := minf(1,(available-88)/h)
	pop.scale = scale*s
	pop.position = Vector2(195-177*s,inset+maxf(78,(available-h*s)/2))*scale
	close_key(pop,back)
	if next==ODDS:
		button(pop,Rect2(18,h-80,318,55),back,tr("UI_CONFIRM"))
	else:
		if next==CONFIRM:
			button(pop,Rect2(18,h-80,155,55),back,word("취소","Cancel"))
		else:
			result_action = button(pop,Rect2(18,h-80,155,55),apply_prize,action_name())
			sync_result_action()
		button(pop,Rect2(181,h-80,155,55),accept if next==CONFIRM else back,tr("UI_CONFIRM"))
		if next==RESULT:
			if not host._gacha_sold_out(mode):
				button(pop,Rect2(53,h-134,248,46),retry,word("다시 뽑기","Draw again"))
			button(pop,Rect2(43,76,268,224),inspect_prize,book_name())
			if not single:
				button(pop,Rect2(36,483,282,36),toggle_order,word("순서 변경","Change view"))
				var rows := hits if ordered else groups
				for i in rows.size():
					button(pop,grid_rect(i),pick_row.bind(i),item_name(rows[i].id))
	if next==RESULT and age<0.01:
		var dest := pop.position
		pop.position.y += 21*scale.y
		var tween := pop.create_tween()
		tween.tween_property(pop,"position",dest,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	host._raise(host._gacha_result)
	host._gacha_result.show()
	host._sync_hud()
	pop.queue_redraw()

func item_name(id: String) -> String:
	return tr(W.NAME_KEY[id]) if gear else tr(str(GameState.get_cat(id).name))

func book_name() -> String:
	return word("장비 도감","Gear") if gear else word("고양이 도감","Cats")

func status(id: String) -> Array:
	return GameState.weapon_progress(id) if gear else [GameState.copies_have_raw(id),GameState.copies_need(id)]

func ready_up(id: String) -> bool:
	return GameState.can_upgrade_weapon(id) if gear else GameState.can_upgrade_cat(id)

func gauge(id: String,r: Rect2) -> String:
	var p := status(id)
	var ratio := clampf(float(p[0])/maxi(p[1],1),0.0,1.0) if p[1] else 1.0
	box(pop,r,Color("cee6ff"),5,1)
	var fill := r.grow(-1)
	fill.size.x *= ratio
	if fill.size.x>0:
		box(pop,fill,Color("3de6aa"),4)
	return "%d / %d"%p if p[1] else "MAX"

func reveal(id: String,r: Rect2,is_new: bool,i: int) -> void:
	var t := age-i*0.078
	if state!=RESULT or not is_new or t>0.67:
		art(pop,id,r)
		return
	if t<0.24:
		Machine.draw_capsule(pop,Transform2D(t*2,r.get_center()),minf(r.size.x,r.size.y)*0.77,"yellow")
		pop.draw_set_transform(Vector2.ZERO)
	else:
		art(pop,id,r)
		for j in 5:
			var offset := Vector2.RIGHT.rotated(j*TAU/5+t)*minf(r.size.x,r.size.y)*(0.35+t*0.39)
			star(pop,r.get_center()+offset,1+(0.67-t)*16,YELLOW)

func draw_tile(r: Rect2,id: String,is_new: bool,count: int,i: int) -> void:
	var odds := state==ODDS
	var small := ordered and not odds
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var bottom := r.end.y
	box(pop,r,Color("fff5b9") if is_new else Color("ecf8ff"),15,2,Color("ffdc65") if is_new else Color("c9e3ff"))
	var dense := r.size.y<100 and not odds
	var h := r.size.y-65 if not odds else r.size.y-45
	var area := Rect2(x+5,y+13,w-10,h)
	if dense:
		area = Rect2(x+17,y+7,w-35,36)
	elif not odds:
		area = area.grow(-6)
	reveal(id,area,is_new,i)
	label(pop,item_name(id),Rect2(x+4,bottom-(32 if odds else (51 if dense else 56)),w-8,22),16)
	if is_new:
		badge(pop,Rect2(x+1,y-6,35 if small else 40,21),"NEW",RED,12)
	if odds:
		return
	if not small:
		badge(pop,Rect2(r.end.x-29,y+5,27,23),"×"+str(count),WHITE,14)
	else:
		badge(pop,Rect2(x+w-20,y+2,20,19),str(i+1),WHITE,12)
	var txt := gauge(id,Rect2(x+9,bottom-(29 if dense else 34),w-18,7))
	label(pop,txt,Rect2(x+3,bottom-(23 if dense else 26),w-6,19),15,MUTED)
	if ready_up(id):
		badge(pop,Rect2(x-3,y+19,23,23),"↑",Color("45f499"),19)

func paint_popup() -> void:
	var h := pop.size.y
	var c := pop
	box(c,Rect2(Vector2.ZERO,c.size),WHITE,29,3,Color("bfe7ff"))
	var kind := word("장비","Gear") if gear else word("캐릭터","Cat")
	var title := word("뽑기 결과","Draw results")
	if state==ODDS:
		title = kind+word(" 뽑기 확률"," odds")
		var n := pool.size()
		if n>0:
			label(c,word("%d종 · 각 1/%d (약 %.2f%%)","%d items · 1/%d (%.2f%%)")%[n,n,100.0/n],Rect2(20,57,314,34),18,MUTED)
		for i in n:
			var id: String = pool[i]
			draw_tile(grid_rect(i),id,(GameState.weapon_level(id) if gear else GameState.cat_grade(id))==0,0,i)
		label(c,word("NEW는 아직 보유하지 않은 대상이에요.","NEW means you do not own this yet."),Rect2(15,492,324,25),16)
		label(c,word("최대 수량을 모으면 뽑기에서 제외돼요.","Fully collected items leave the pool."),Rect2(15,517,324,25),16,MUTED)
		face(c,Rect2(18,h-80,318,55),tr("UI_CONFIRM"),YELLOW)
	elif state==CONFIRM:
		title = word("다시 뽑기","Draw again")
		if short_retry():
			paint_short_retry(c,h)
			label(c,title,Rect2(54,15,246,43),25)
			return
		label(c,kind+word(" %d회 · 유료 뽑기"," ×%d · Paid draw")%quote[0],Rect2(20,70,314,35),21)
		box(c,Rect2(20,116,314,98),ICE,16)
		price(c,124,127,quote[1])
		var ok: bool = quote[2]>=quote[1] and not quote[3]
		var msg := word("잔액 %s → %s","Balance %s → %s")%[Kit.commas(quote[2]),Kit.commas(quote[2]-quote[1])]
		if not ok:
			msg = tr("SHOP_GACHA_SOLD_OUT" if quote[3] else ("SHOP_NO_CANS" if gear else "SHOP_NO_GOLD"))
		label(c,msg,Rect2(28,162,298,43),19,INK if ok else RED)
		face(c,Rect2(18,h-80,155,55),word("취소","Cancel"),WHITE)
		face(c,Rect2(181,h-80,155,55),word("뽑기","Draw") if ok else word("불가","Unavailable"),YELLOW if ok else Color("bad1e6"))
	else:
		title = paint_result(kind)
		if not host._gacha_sold_out(mode):
			var data := retry_data()
			var retry_y := face(c,Rect2(53,h-134,248,46),"",WHITE)
			label(c,word("다시 %d회","Again ×%d")%data[0],Rect2(68,h-137+retry_y,110,46),18)
			price(c,179,h-129+retry_y,data[1])
		face(c,Rect2(18,h-80,155,55),action_name(),Color("d6e4ef") if result_action.disabled else BLUE)
		face(c,Rect2(181,h-80,155,55),tr("UI_CONFIRM"),YELLOW)
	label(c,title,Rect2(54,15,246,43),25)

var notice_box := Control.new()
var highlight := Control.new()
var remaining := 0.0
var choice := 0
var count_requested := 0
var required := 0

func init_notice() -> void:
	add_child(notice_box)
	notice_box.size = Vector2(358,84)
	notice_box.position = Vector2(16,shelf.position.y-94)
	notice_box.draw.connect(paint_notice)
	button(notice_box,Rect2(241,15,105,48),guide,word("획득 방법","How to get"))
	shelf.add_child(highlight)
	highlight.mouse_filter = MOUSE_FILTER_IGNORE
	highlight.draw.connect(func():
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_corner_radius_all(18)
		frame.set_border_width_all(3)
		frame.border_color = Color("0972ff")
		highlight.draw_style_box(frame,Rect2(14+184*choice,139,178,91))
		var full: int = count_requested*host._gacha_price(1,mode)
		if choice==1 and required<full:
			badge(highlight,Rect2(288,124,73,26),word("%d%% 할인","-%d%%")%roundi(100.0*(full-required)/full)))
	clear_notice()
	visibility_changed.connect(clear_notice)

func clear_notice() -> void:
	notice_box.hide()
	highlight.hide()
	remaining = 0

func notify_short(i: int,n: int,cost: int) -> void:
	choice = i
	count_requested = n
	required = cost
	remaining = 4
	notice_box.show()
	notice_box.queue_redraw()
	highlight.show()
	highlight.queue_redraw()
	animate_notice(0.0)

func animate_notice(dt: float) -> void:
	if remaining<=0: return
	if host._pager.page!=host.TAB_GACHA or wallet()>=required or host._gacha_show.visible or state!=CLOSED:
		clear_notice()
		return
	if host._wallet_visible(): return
	remaining -= dt
	if remaining<=0:
		clear_notice()
		return
	var t := 4-remaining
	var ease := clampf(t/0.22,0,1)
	notice_box.position.y = shelf.position.y-94+11*pow(1-ease,3)
	notice_box.modulate.a = minf(ease,remaining/0.18)
	highlight.modulate.a = sin(PI*clampf(t/1.2,0,1))

func paint_notice() -> void:
	var c := notice_box
	box(c,Rect2(0,0,358,84),WHITE,22,3,Color("bce5ff"))
	box(c,Rect2(12,16,46,46),ICE,15)
	Kit.draw_tex(c,"can.png" if gear else "coin.png",Rect2(18,22,34,34))
	var kind := word("캔","Cans") if gear else word("골드","Gold")
	var missing := Kit.commas(maxi(0,required-wallet()))
	label(c,kind,Rect2(65,12,34,29),18,INK,false)
	var x := 65+(31 if kind=="골드" else 19) if ko else 106
	label(c,missing+word("개",""),Rect2(x,12,57,29),18,Color("ba3025"),false)
	label(c,word("더 필요해요","needed"),Rect2(x+22+missing.length()*10 if ko else 155,12,83,29),17,INK,false)
	label(c,word("%d회 · 필요 %s개   보유 %s개","×%d · Cost %s   Have %s")%[count_requested,Kit.commas(required),Kit.commas(wallet())],Rect2(65,41,171,24),15,MUTED,false)
	face(c,Rect2(241,15,105,48),word("획득 방법","How to get"),YELLOW,17)

func guide() -> void:
	if remaining>0 and wallet()<required:
		host.wallet_help("draw","",gear,required)

func short_retry() -> bool:
	return state==CONFIRM and not quote[3] and quote[1]>quote[2]

func paint_short_retry(c: Control,h: int) -> void:
	var kind := word("캔","Cans") if gear else word("골드","Gold")
	box(c,Rect2(18,70,318,94),Color("129fff"),18)
	Kit.draw_tex(c,"can.png" if gear else "coin.png",Rect2(33,88,58,58))
	box(c,Rect2(100,81,224,72),WHITE,16)
	label(c,word("%s %s개 더 필요해요","%s · Need %s more")%[kind,Kit.commas(quote[1]-quote[2])],Rect2(103,86,218,32),20,Color("b43232"))
	label(c,word("필요 %s개    보유 %s개","Cost %s   Have %s")%[Kit.commas(quote[1]),Kit.commas(quote[2])],Rect2(104,118,216,28),16,MUTED)
	label(c,(word("장비","Gear") if gear else word("캐릭터","Cat"))+word(" %d회 · 유료 뽑기"," ×%d · Paid draw")%quote[0],Rect2(20,177,314,39),18,MUTED)
	face(c,Rect2(18,h-80,155,55),word("취소","Cancel"),WHITE,19)
	face(c,Rect2(181,h-80,155,55),kind+word(" 획득 방법"," guide"),YELLOW,18)


var result_action: Button
var selected_row := 0
var result_lock := 0.0

func active_row() -> Dictionary:
	return hits[selected_row] if ordered else groups[selected_row]

func pick_row(i: int) -> void:
	if result_lock>0: return
	selected_row = i
	sync_result_action()
	Sfx.play("click")
	pop.queue_redraw()

func inspect_prize() -> void:
	if result_lock<=0: go_book(active_row().id)

func sync_result_action() -> void:
	var id: String = active_row().id
	result_action.disabled = gear and (GameState.equipped_weapon()==id or GameState.weapon_level(id)<=0)
	result_action.accessibility_name = action_name()
	result_action.mouse_default_cursor_shape = Control.CURSOR_ARROW if result_action.disabled else Control.CURSOR_POINTING_HAND

func gear_hint(id: String, is_new: bool) -> String:
	if GameState.weapon_level(id)>=W.LV_MAX:
		return word("최대 단계에 도달했어요!","Maximum stage reached!")
	if GameState.weapon_cards_ready(id):
		if GameState.can_upgrade_weapon(id):
			return word("장비 탭에서 강화할 수 있어요!","Upgrade in the Gear tab!")
		var missing := GameState.weapon_upgrade_gold(id)-GameState.gold
		return word("강화에 골드 %s개가 더 필요해요","Need %s more gold to upgrade")%Kit.commas(missing)
	if GameState.equipped_weapon()==id:
		return word("새 장비를 장착했어요!","New gear equipped!") if is_new else word("현재 장착 중인 장비예요","Currently equipped")
	return word("새 장비를 바로 장착해 보세요!","Equip your new gear!") if is_new else word("장비 카드를 1장 더 모았어요","Collected 1 more gear card")

func action_name() -> String:
	var id: String = active_row().id
	if gear:
		return tr("WPN_EQUIPPED") if GameState.equipped_weapon()==id else word("바로 장착","Equip")
	return word("대표 설정 완료","Selected") if GameState.selected_cat==id else word("대표 설정","Select cat")

func apply_prize() -> void:
	if state!=RESULT or result_lock>0: return
	var id: String = active_row().id
	if gear:
		if GameState.equipped_weapon()==id or not GameState.equip_weapon(id): return
		host._on_gear_pulled()
	else:
		if GameState.selected_cat==id or not GameState.is_unlocked(id): return
		GameState.set_feature_cat(id)
		host._refresh_seats()
		host._refresh_currency()
	Sfx.play("record")
	host._sync_hud()
	sync_result_action()
	pop.queue_redraw()

func paint_result(kind: String) -> String:
	var c := pop
	var single := hits.size()==1
	var hit := active_row()
	var id: String = hit.id
	var rgb := Color("9964ff" if gear else "ff5067")
	var center := Vector2(177,154 if single else 170)
	c.draw_texture_rect(halo,Rect2(center-Vector2(173,114),Vector2(346,228)),false,Color(0.9,0.76,1,0.43) if gear else Color(1,1,1,0.7))
	var rays := Color("ece0ff" if gear else "fff4bb")
	for i in 16:
		var a := TAU*i/16+0.07
		var poly := PackedVector2Array([center])
		for j in 2:
			var d := Vector2.RIGHT.rotated(a+0.18*j)
			poly.append(center+Vector2(d.x*171,d.y*119))
		c.draw_colored_polygon(poly,rays)
	for point in [Vector2(36,155),Vector2(280,102),Vector2(312,181),Vector2(65,215)]:
		star(c,point,11,YELLOW)
	badge(c,Rect2(23,61,69,30),"NEW" if hit.new else word("카드 +%d","+%d")%hit.count,RED if hit.new else BLUE,16)
	var r := 73+7*sin(PI*clampf(age/0.28,0,1))
	art(c,id,Rect2(center-Vector2.ONE*r,Vector2.ONE*2*r))
	var y := 244 if single else 259
	box(c,Rect2(67,y,220,43),rgb,16,3,Color("683ecc" if gear else "c1284b"))
	star(c,Vector2(89,y+20),8,YELLOW)
	star(c,Vector2(265,y+20),8,YELLOW)
	var amount := 0
	for row in hits:
		if row.id==id: amount+=1
	label(c,item_name(id)+("  ×%d"%amount if not single else ""),Rect2(102,y,150,38),22,WHITE)
	var stage := GameState.weapon_level(id) if gear else GameState.cat_grade(id)
	var txt := gauge(id,Rect2(119,315,132,14))
	var goal := word("%d단계까지","Stage %d")%(stage+1) if txt!="MAX" else "MAX"
	if gear and txt=="MAX":
		goal = word("최대 단계","Max stage")
	label(c,goal,Rect2(24,306,89,31),17,MUTED)
	label(c,txt,Rect2(258,306,72,31),17,MUTED)
	if single:
		box(c,Rect2(29,353,296,51),ICE,16)
		if gear:
			var summary: String = word("%d단계","Stage %d")%stage+" · "+host._wpn.book.metric(id,stage)
			label(c,summary,Rect2(34,354,286,24),16,INK)
			label(c,gear_hint(id,hit.new),Rect2(34,377,286,24),15,MUTED)
		else:
			var info := word("대표 고양이로 설정해 보세요!","Set as your main cat!")
			if GameState.selected_cat==id: info = word("현재 대표 고양이예요!","Your current main cat!")
			label(c,info,Rect2(34,355,286,47),18,MUTED)
	else:
		label(c,word("총 %d장    ·    신규 %d종    ·    중복 %d장","Total %d    ·    New %d    ·    Duplicates %d")%[hits.size(),fresh,hits.size()-fresh],Rect2(13,337,328,32),18)
		var rows := hits if ordered else groups
		for i in rows.size():
			var tile := grid_rect(i)
			var enter := smoothstep(0.026*i,0.026*i+0.16,age)
			tile.position.y += 10*(1-enter)
			var row: Dictionary = rows[i]
			if selected_row==i: box(c,tile.grow(2),Color("00a0ff"),14)
			box(c,tile,Color("fff4c6") if row.new else ICE,12,2,Color("ffda62") if row.new else Color("bdd9ff"))
			if tile.size.y>60:
				art(c,row.id,Rect2(tile.position+Vector2(6,9),Vector2(49,49)))
				label(c,item_name(row.id),Rect2(tile.position+Vector2(3,59),Vector2(55,22)),15)
			else:
				art(c,row.id,Rect2(tile.get_center()-Vector2(21,23),Vector2(42,42)))
			if not ordered and row.count>1:
				badge(c,Rect2(tile.position+Vector2(35,-3),Vector2(28,18)),"×%d"%row.count,WHITE,13)
		var link := word("중복 합쳐 보기","Group duplicates") if ordered else word("뽑은 순서대로 %d개 보기","Show %d in order")%hits.size()
		label(c,link+" 〉",Rect2(40,482,274,36),16,MUTED)
		c.draw_line(Vector2(109,510),Vector2(245,510),MUTED)
	if single and hit.new: return word("새 %s 획득!","New %s!")%kind
	return kind+word(" 뽑기 결과"," results")
