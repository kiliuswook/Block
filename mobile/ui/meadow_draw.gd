extends "res://mobile/ui/meadow_collection.gd"
const Marks := preload("res://mobile/ui/growth_marks.gd")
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
	dialog.mount(host._gacha_result,pop,request_close)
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
	if not host._gacha_show.visible or phase==GATHER:
		return
	skipped = true
	skip_btn.hide()
	if prizes.size()>1 and current<prizes.size() and not DrawMotion._skip():
		phase = GATHER
		clock = 0
		crank = -1
		Sfx.play("puff")
		overlay.queue_redraw()
		return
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
		if state==ODDS and _odds_time<_odds_end:
			_odds_time = _odds_end if DrawMotion._skip() else minf(_odds_end,_odds_time+delta)
			_pose_odds()
		if state==CONFIRM and _retry_time<RETRY_TIME:
			_retry_time = RETRY_TIME if DrawMotion._skip() else minf(RETRY_TIME,_retry_time+delta)
			pop.queue_redraw()
		if state==RESULT:
			if _applied_time<APPLIED_TIME:
				_applied_time = APPLIED_TIME if DrawMotion._skip() else minf(APPLIED_TIME,_applied_time+delta)
				pop.queue_redraw()
			if _pick_time<PICK_TIME:
				_pick_time = PICK_TIME if DrawMotion._skip() else minf(PICK_TIME,_pick_time+delta)
				_pose_pick()
				pop.queue_redraw()
			var goal := 0.0 if ordered else 1.0
			if _group_phase!=goal:
				_group_phase = goal if DrawMotion._skip() else move_toward(_group_phase,goal,delta/GROUP_TIME)
				pop.queue_redraw()
			elif age-delta<1.6:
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
enum { SPIN, WAITING, OPENING, NEXT, GATHER }
const ARRIVE := 0.52
const HOLD := 0.18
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
	if phase in [SPIN,GATHER]: return
	if current>=prizes.size():
		if phase==NEXT:
			phase = WAITING
			host._gacha_show.finish()
		return
	if phase==OPENING:
		if prizes.size()==1:
			if clock>=0.97: next_prize()
			return
		if not next_prize(): return
	phase = OPENING
	clock = 0
	Sfx.play("click")
	overlay.queue_redraw()

func next_prize(animate_last := false) -> bool:
	current += 1
	if current>=prizes.size() and not animate_last:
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
		GATHER:
			if before<ARRIVE and clock>=ARRIVE:
				Sfx.play("reveal")
			if clock>=ARRIVE+HOLD:
				current = prizes.size()
				host._gacha_show.finish()
				return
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
			if clock>=(0.96 if multi else 1.25): next_prize(multi and not DrawMotion._skip())
		NEXT:
			if clock>=0.18:
				phase = WAITING
				clock = 0
				if current>=prizes.size():
					host._gacha_show.finish()
					return
		WAITING:
			if floori(before*24)==floori(clock*24): return
	overlay.queue_redraw()

func tray_rect(i: int) -> Rect2:
	var h := available/844.0
	return Rect2(17+(i%5)*72.4,inset+(599+86*(i/5))*h,66,78*h)

func prize_id(i: int) -> String:
	return str(prizes[i].get("gear",prizes[i].cat))

func paint_overlay() -> void:
	var arrived := phase==GATHER and clock>=ARRIVE
	var last_arrival := phase==NEXT and current==prizes.size() and current>1
	if current>=prizes.size() and not last_arrival: return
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
		label(c,"%d / %d"%[prizes.size() if arrived else mini(current+1,prizes.size()),prizes.size()] if multi else prompt,Rect2(0,inset+130*h,390,38*h),27*k,YELLOW if multi else WHITE)
		if skip_btn.visible:
			var sr := skip_btn.get_rect()
			sr.position.y += 2.7*UI.press_depth(skip_btn)
			box(c,sr,Color("bbcff0"),16)
			box(c,sr.grow(-2),Color("21386a"),14)
			label(c,skip_btn.accessibility_name,sr,17,WHITE)
		if phase==WAITING:
			label(c,word("캡슐을 터치해 주세요","Tap the capsule"),Rect2(0,inset+504*h+sin(clock*3)*3,390,33*h),23*k,WHITE)
			if multi: label(c,word("연속 터치로 빠르게 열 수 있어요","Keep tapping to open faster"),Rect2(0,inset+541*h,390,23*h),16*k,Color("cde2ff"))
		if multi:
			for i in prizes.size():
				var r := tray_rect(i)
				if i>=current and not arrived:
					var active := i==current and phase!=GATHER
					box(c,r,Color("ffe75b" if active else "586893"),14)
					box(c,r.grow(-2),Color("101b45"),12)
					label(c,str(i+1),r,19,YELLOW if active else Color("8394b9"))
				else:
					box(c,r,Color("faf3ff" if gear else "fff9e5"),14,2,Color("d9b9ff" if gear else "ffda73"))
					var id := prize_id(i)
					art(c,id,Rect2(r.position+Vector2(7,3),Vector2(52,r.size.y*0.62)))
					label(c,item_name(id),Rect2(r.position+Vector2(3,r.size.y*0.66),Vector2(60,r.size.y*0.26)),15*k)
					if prizes[i].fresh: badge(c,Rect2(r.position-Vector2(1,4),Vector2(34,17)),"NEW",RED,12)
	if phase==GATHER:
		paint_gather(center,k)
	elif not last_arrival:
		paint_capsule(center,k,multi)
	if multi and phase==NEXT and current>0 and not DrawMotion._skip():
		var slot := tray_rect(current-1)
		var pulse := sin(PI*clampf(clock/0.18,0,1))
		if pulse>0.001:
			box(c,slot.grow(-2),Color(1,0.91,0.39,0.29*pulse),12)
			for i in 2:
				var point := slot.get_center()+slot.size*0.51*Vector2.from_angle(-0.86+PI*i)
				Kit.art_icon(c,"art_sparkle.png",point,19*pulse*k)

# One playhead for every remaining prize. Never mutate the purchased pull.
func paint_gather(center: Vector2,k: float) -> void:
	var u := clampf(clock/ARRIVE,0,1)
	var fan := 1.0-pow(1.0-u,3)
	var fall := smoothstep(0.24,1.0,u)
	var arc := sin(PI*u)
	if u<1.0:
		_pop_light(center,Vector2.ONE*205*k,0.84*(1.0-u))
		overlay.draw_set_transform(center,0,Vector2.ONE*k)
		_pop_burst(0.548+0.455*u)
		overlay.draw_set_transform(Vector2.ZERO)
	for i in range(current,prizes.size()):
		var slot := tray_rect(i)
		if u>=1.0:
			var pulse := sin(PI*clampf((clock-ARRIVE)/HOLD,0,1))
			if pulse>0.01:
				box(overlay,slot.grow(-2),Color(1,0.91,0.39,0.24*pulse),12)
				Kit.art_icon(overlay,"art_sparkle.png",slot.position+Vector2(slot.size.x-6,7),18*k*pulse)
			continue
		var dim := Vector2(52,slot.size.y*0.62)
		var dest := slot.position+Vector2(7,3)+dim*0.5
		var pos := Vector2(lerpf(center.x,dest.x,fan),lerpf(center.y,dest.y,fall))
		pos.y += ((i/5)*78.0-94.0)*arc*k
		var size_px := dim*(0.35+0.65*smoothstep(0,0.23,u)+0.24*arc)
		_pop_light(pos,Vector2.ONE*40*k,0.42*arc)
		if arc>0.1: star(overlay,pos+Vector2(-16,-25)*k,7*k*arc,YELLOW)
		art(overlay,prize_id(i),Rect2(pos-size_px/2,size_px))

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
	var fly := smoothstep(1.08,1.44,t) if multi else 0.0
	var wind := smoothstep(0.04,0.21,t)
	var twist := smoothstep(0.19,0.46,t)
	var press := _pop_wave(t,0.315,0.556)
	var gap := smoothstep(0.489,0.572,t)
	var kick := 1.0-pow(1.0-clampf((t-0.536)/0.285,0,1),2)
	var lip := 7*gap+86*kick+115*smoothstep(0.73,1.025,t)
	var alpha := 1-smoothstep(0.708,0.948,t)
	var flash := _pop_wave(t,0.527,0.698)
	rot += 0.12*(twist-wind)
	if phase!=SPIN:
		_pop_light(pos-Vector2(0,18*k),Vector2.ONE*(203+50*gap)*k,(0.55+0.29*gap)*(1-fly))
		if flash>0: _pop_light(pos,Vector2.ONE*(112+150*flash)*k,flash*0.94)
	var root := Transform2D(0,Vector2(1+0.041*press,1-0.064*press)*scale_ball,0,pos+Vector2(0,6*press*k))
	var cup := root*Transform2D(rot,Vector2(0,lip))
	if gap>0 and alpha>0:
		c.draw_set_transform_matrix(cup)
		var h := 12+10*gap
		_pop_oval(Vector2.ZERO,Vector2(102.5,h),Color("0a1642"),alpha)
		_pop_oval(Vector2.ZERO,Vector2(97.5,h-4),Color("d1a7ff" if gear else "fff3a0"),alpha)
		_pop_oval(Vector2(0,2),Vector2(92,h-6),Color("402373" if gear else "a74a13"),alpha)
		_pop_oval(Vector2(0,5),Vector2(87,h-9),Color("7444b9" if gear else "e88016"),alpha)
	var u := clampf((t-0.53)/0.316,0,1)
	var lift := 1.0-pow(1-u,3)
	var lid := root*Transform2D(rot-0.44*lift-0.94*u,Vector2(-45*lift-155*u,-10*gap-98*lift+46*u*u))
	_pop_half(lid,true,-0.58-0.58*wind+1.16*twist,1-smoothstep(0.28,0.88,u),gap)
	if t>=0.548:
		c.draw_set_transform_matrix(root)
		_pop_burst(t)
		c.draw_set_transform(Vector2.ZERO)
	if t>=0.55: _pop_reward(center,k,t,lip,multi)
	_pop_half(cup,false,0.12+0.64*wind-0.76*twist,alpha,gap)
	if t>0.44 and t<0.67:
		_pop_light(pos+Vector2(0,6*k),Vector2(139,23+33*flash)*k,_pop_wave(t,0.44,0.67))
	if t>0.912 and fly==0:
		label(c,item_name(prize_id(current)),Rect2(20,center.y+123*k,350,36*k),24*k,Color(WHITE,smoothstep(0.912,1.055,t)))


# Opening B uses the same local clock for single and multi draws.
const POP_SPRITE := preload("res://core/scripts/cat_sprite.gd")
const GEM_CENTERS := {
	"claw":Vector2(61,82), "yarn":Vector2(60,82), "paw":Vector2(96,147),
	"hook":Vector2(96,68), "drill":Vector2(50,81), "nade":Vector2(91,120),
	"spring":Vector2(96,146), "gust":Vector2(65,82), "bomb":Vector2(96,135)
}

func _pop_wave(t: float, start: float, end: float) -> float:
	return sin(PI*smoothstep(start,end,t))

func _pop_light(at: Vector2, radii: Vector2, alpha: float) -> void:
	if alpha>0:
		overlay.draw_texture_rect(halo,Rect2(at-radii,radii*2),false,Color(1,1,1,alpha))

func _pop_oval(at: Vector2, radii: Vector2, color: Color, alpha: float) -> void:
	var points := PackedVector2Array()
	for i in 64:
		points.append(at+Vector2.from_angle(i*TAU/64)*radii)
	overlay.draw_colored_polygon(points,Color(color,alpha))

func _pop_half(tf: Transform2D, upper: bool, twist: float, alpha: float, gap: float) -> void:
	if alpha<=0: return
	var c := overlay
	var bounds := Rect2(-105,-105,210,210)
	c.draw_set_transform_matrix(tf)
	c.draw_texture_rect(LID if upper else CUP[int(gear)],bounds,false,Color(1,1,1,alpha))
	for i in range(1,18):
		var b := twist+i*TAU/18
		if cos(b)<=0.15: continue
		var p := Vector2(94*sin(b),10*cos(b)+(-14 if upper else 12))
		var col := Color("79ccf1" if upper else ("7045d2" if gear else "ffa128"))
		c.draw_line(p-Vector2(0,4),p+Vector2(0,4),Color(col,0.78*alpha),3*cos(b),true)
	if cos(twist)>0:
		var at := Vector2((94 if upper else 79)*sin(twist),10*cos(twist)-1)
		c.draw_set_transform_matrix(tf*Transform2D(0,Vector2(cos(twist),1),0,at))
		if upper:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-10,-8),Vector2(0,-20),Vector2(10,-8)]),Color(INK,alpha))
		else:
			c.draw_texture_rect(MARK[int(gear)],bounds,false,Color(1,1,1,alpha))
	if upper and gap>0:
		c.draw_set_transform_matrix(tf)
		_pop_oval(Vector2(0,3),Vector2(102,13.6),Color("0a1642"),alpha*gap)
		_pop_oval(Vector2(0,3),Vector2(96,9.6),Color("8cbede"),alpha*gap)
		_pop_oval(Vector2(0,4),Vector2(88,6),Color("c4f1ff"),alpha*gap)
	c.draw_set_transform(Vector2.ZERO)

func _pop_spark(at: Vector2, width: float, pulse: float) -> void:
	if pulse>0.01:
		Kit.art_icon(overlay,"art_sparkle.png",at,width*pulse,Color(1,1,1,pulse))

func _pop_gem(id: String, level: int, t: float) -> void:
	if not GEM_CENTERS.has(id): return
	var gem: Vector2 = (GEM_CENTERS[id]-Vector2(96,96))*(152.0/192)
	var glint := _pop_wave(t,0.63,1.045)
	if glint>0:
		var radius := 22.0
		var shape := PackedVector2Array()
		var sides: int = [0,32,4,5,10][clampi(level,1,4)]
		for i in sides:
			var r := radius*(0.52 if sides==10 and i%2==1 else 1.0)
			shape.append(gem+Vector2.from_angle(-PI/2+i*TAU/sides)*r)
		var x := lerpf(-35,35,smoothstep(0.63,1.045,t))
		var band := PackedVector2Array()
		for point in [Vector2(8,-29),Vector2(19,-29),Vector2(-8,29),Vector2(-19,29)]:
			band.append(gem+Vector2(x,0)+point)
		for piece in Geometry2D.intersect_polygons(shape,band):
			if piece.size()>=3:
				overlay.draw_colored_polygon(piece,Color(1,1,1,glint*0.68))
	_pop_spark(gem+Vector2(12,-14),29,_pop_wave(t,0.81,1.25))
	_pop_spark(gem+Vector2(-15,9),13,_pop_wave(t,0.705,0.985))

# Only expose pixels above the lip while the reward is still inside the cup.
func _pop_crop(tex: Texture2D, rect: Rect2, lip: float) -> void:
	var f := clampf((lip+15-rect.position.y)/rect.size.y,0,1)
	if f<=0: return
	rect.size.y *= f
	overlay.draw_texture_rect_region(tex,rect,Rect2(Vector2.ZERO,tex.get_size()*Vector2(1,f)))

func _pop_reward(center: Vector2, k: float, t: float, lip: float, multi: bool) -> void:
	var id := prize_id(current)
	var rise := 1.0-pow(1.0-clampf((t-0.55)/0.204,0,1),3)
	var arc := rise*(1-smoothstep(0.754,0.968,t))
	var target := center
	var fly := smoothstep(1.08,1.44,t) if multi else 0.0
	if multi:
		var dest := tray_rect(current).get_center()-Vector2(0,9)
		var motion := not DrawMotion._skip()
		var bend := Vector2(-24*k if motion else 0.0,-32)
		var arc_height := sin(fly*PI)
		target = center.lerp(dest,fly)+bend*arc_height
		if motion and arc_height>0.001:
			for i in range(1,3):
				var z := maxf(0,fly-i*0.105)
				var point := center.lerp(dest,z)+bend*sin(PI*z)
				point += Vector2(21 if i==1 else -18,-16)*k
				Kit.art_icon(overlay,"art_sparkle.png",point,(27-i*3)*arc_height*k)
	var scale_px := k*lerpf(1,24.0/76,fly)
	if gear:
		var level := maxi(1,GameState.weapon_level(id))
		var tex := W.icon_tex(id,level)
		if not tex: return
		var y := 89*(1-rise)-44*arc
		overlay.draw_set_transform(target+Vector2(0,y*k),0,Vector2.ONE*scale_px)
		_pop_crop(tex,Rect2(-76,-76,152,152),lip-y)
		_pop_gem(id,level,t)
	else:
		var sy := 1-0.105*1.85*(1-rise)+0.105*_pop_wave(t,0.555,0.799)-0.0693*_pop_wave(t,0.799,1.084)
		var feet := 159*(1-rise)+56*rise-49*arc
		var width := 152*0.697
		var skin := GameState.cat_skin(id)
		overlay.draw_set_transform(target+Vector2(0,feet*scale_px),0,Vector2(1/sqrt(sy),sy)*scale_px)
		var sprite := str(skin.get("sprite",""))
		var tex := POP_SPRITE.tier_texture(sprite,int(skin.get("tier",0))) if sprite!="" and feet>lip else null
		if tex:
			var tf := POP_SPRITE._place(Vector2(0,-56),width)
			var rect := Rect2(tf.origin-POP_SPRITE._pad(tex)*tf.get_scale(),tex.get_size()*tf.get_scale())
			_pop_crop(tex,rect,(lip-feet)/sy)
		elif feet<=lip+15:
			Player.paint_cat(overlay,Vector2(0,-56),width,0.0,true,false,skin)
		overlay.draw_set_transform(target,0,Vector2.ONE*scale_px)
		_pop_spark(Vector2(-74,-57),20,_pop_wave(t,0.79,1.22))
		_pop_spark(Vector2(70,-85),29,_pop_wave(t,0.9,1.34))
	overlay.draw_set_transform(Vector2.ZERO)

func _pop_burst(t: float) -> void:
	var u := (t-0.548)/0.455
	if u<=0 or u>=1: return
	for i in 9:
		var a := -1.45+TAU*i/9+0.16*sin(i*7.1)
		var v := clampf((u-0.025*(i%4))*1.12,0,1)
		var f := 1.0-pow(1-v,3)
		var r := 25+f*(122+17*sin(i*19.3))
		var pos := Vector2(r*cos(a),r*sin(a)*0.89-30*f+52*v*v)
		var w := (26 if i%3==0 else 15)*sin(PI*pow(v,0.72))
		if w>0.5: Kit.art_icon(overlay,"art_sparkle.png",pos,w,Color(1,1,1,1-smoothstep(0.64,1,v)))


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

func price(c: Control,x: float,y: float,cost: int,zoom := 1.0) -> void:
	box(c,Rect2(x,y,105*zoom,31*zoom),WHITE,16,2)
	Kit.draw_tex(c,"can.png" if gear else "coin.png",Rect2(x+17*zoom,y+4*zoom,23*zoom,23*zoom))
	label(c,str(cost),Rect2(x+41*zoom,y,50*zoom,30*zoom),roundi(20*zoom),INK if wallet()>=cost else Color("cc1c39"))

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
	_group_phase = 0.0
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

func request_close() -> void:
	if state==CONFIRM:
		back()
	elif state!=RESULT or result_lock<=0:
		dialog.dismiss(back)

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

const GROUP_TIME := 0.32
# Keep a single playhead so reversing mid-flight retraces the same path.
var _group_phase := 0.0

func toggle_order() -> void:
	selected_row = 0
	ordered = not ordered
	if DrawMotion._skip():
		_group_phase = 0.0 if ordered else 1.0
	age = 2
	layout(RESULT)

func retry_data() -> Array:
	var n := mini(hits.size(),host._gacha_cap(mode))
	return [n,host._gacha_price(n,mode),wallet(),host._gacha_sold_out(mode)]

const RETRY_TIME := 0.81
var _retry_time := RETRY_TIME
var _retry_origin := Vector2.ZERO

func retry() -> void:
	if state==RESULT and result_lock<=0 and age>0.3:
		quote = retry_data()
		var start := pop.position+pop.scale*Vector2(231.5,pop.size.y-113.5)
		layout(CONFIRM)
		if not quote[3] and not DrawMotion._skip():
			_retry_origin = (start-pop.position)/pop.scale
			_retry_time = 0.0

func _paint_retry_cost(c: Control,shortfall: bool) -> void:
	var target := Vector2(62,117) if shortfall else Vector2(176.5,142.5)
	var q := smoothstep(0.0,0.273,_retry_time)
	var bump := _pop_wave(_retry_time,0.246,0.43)
	var at := _retry_origin.lerp(target,q)
	at.x += (-24.0 if shortfall else 34.0)*sin(PI*q)
	if shortfall:
		var side := lerpf(23,58,q)+5*bump
		Kit.draw_tex(c,"can.png" if gear else "coin.png",Rect2(at-Vector2.ONE*side/2,Vector2.ONE*side))
	else:
		var zoom := 1.0+0.07*bump
		price(c,at.x-52.5*zoom,at.y-15.5*zoom-3*bump,quote[1],zoom)
	var alpha := smoothstep(0.258,0.368,_retry_time)*(1.0-smoothstep(0.605,0.808,_retry_time))
	if alpha>0:
		var pos := Vector2(131,118) if shortfall else Vector2(96,199)
		var width := (162.0 if shortfall else 160.0)*smoothstep(0.265,0.47,_retry_time)
		if width>0:
			box(c,Rect2(pos,Vector2(width,4)),Color(Color("fa8468" if shortfall else "16bfa0"),alpha),2)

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

func _result_rect(i: int, grouped: bool) -> Rect2:
	var x := 18+(i%5)*64
	if grouped and groups.size()<=5:
		return Rect2(x,382,61,89)
	return Rect2(x,375+(i/5)*56,61,51)

func grid_rect(i: int) -> Rect2:
	if state==RESULT:
		return _result_rect(i,not ordered)
	var odds := state==ODDS
	var n := pool.size() if odds else (hits.size() if ordered else groups.size())
	var cols := 3 if odds else (5 if ordered else (2 if n<=4 else 3))
	var rows := ceili(float(n)/cols)
	var y := 107 if odds else 171
	var h := (384.0 if odds else 306.0)/maxi(2,rows)
	var w := 326.0/cols
	return Rect2(18+(i%cols)*w,y+(i/cols)*h,w-8,h-10)

func layout(next: int) -> void:
	_odds_rows.clear()
	_retry_time = RETRY_TIME
	_applied_time = APPLIED_TIME
	_pick_time = PICK_TIME
	_pick_layers.clear()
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
	close_key(pop,request_close)
	if next==ODDS:
		_start_odds()
		button(pop,Rect2(18,h-80,318,55),request_close,tr("UI_CONFIRM"))
	else:
		if next==CONFIRM:
			button(pop,Rect2(18,h-80,155,55),back,word("취소","Cancel"))
		else:
			result_action = button(pop,Rect2(18,h-80,155,55),apply_prize,action_name())
			sync_result_action()
		button(pop,Rect2(181,h-80,155,55),accept if next==CONFIRM else request_close,tr("UI_CONFIRM"))
		if next==RESULT:
			if not host._gacha_sold_out(mode):
				button(pop,Rect2(53,h-134,248,46),retry,word("다시 뽑기","Draw again"))
			button(pop,Rect2(43,76,268,224),inspect_prize,book_name())
			if not single:
				button(pop,Rect2(36,483,282,36),toggle_order,word("순서 변경","Change view"))
				var rows := hits if ordered else groups
				for i in rows.size():
					button(pop,grid_rect(i),pick_row.bind(i),item_name(rows[i].id))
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

const ODDS_DELAY := 0.082
const ODDS_RISE := 0.288
var _odds_rows: Array[Control] = []
var _odds_time := 0.0
var _odds_end := 0.0

func _start_odds() -> void:
	# Cache each row's artwork while its position and opacity change together.
	var count := ceili(pool.size()/3.0)
	_odds_end = ODDS_RISE+maxi(0,count-1)*ODDS_DELAY
	_odds_time = _odds_end if DrawMotion._skip() else 0.0
	for i in count:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.draw.connect(_draw_odds_row.bind(row,i*3))
		pop.add_child(row)
		_odds_rows.append(row)
	_pose_odds()

func _pose_odds() -> void:
	for i in _odds_rows.size():
		var p := clampf((_odds_time-i*ODDS_DELAY)/ODDS_RISE,0,1)
		_odds_rows[i].position.y = 0.0 if _odds_time>=_odds_end else 16*pow(1-p,3)-1.8*pow(sin(PI*p),2)
		_odds_rows[i].modulate.a = minf(1,p*2.5)

func _draw_odds_row(c: Control,first: int) -> void:
	for i in range(first,mini(first+3,pool.size())):
		var id: String = pool[i]
		var owned := (GameState.weapon_level(id) if gear else GameState.cat_grade(id))>0
		var r := grid_rect(i)
		box(c,r,Color("ecf8ff") if owned else Color("fff5b9"),15,2,Color("c9e3ff") if owned else Color("ffdc65"))
		art(c,id,Rect2(r.position+Vector2(5,13),r.size-Vector2(10,45)))
		label(c,item_name(id),Rect2(r.position.x+4,r.end.y-32,r.size.x-8,22),16)
		if owned:
			badge(c,Rect2(r.position-Vector2(1,6),Vector2(49,21)),word("보유","Owned"),Color("93f6dc"),14)

func growth_line(c: Control,id: String,single: bool,y: float,elapsed: float,added: int) -> void:
	var p := status(id)
	if not p[1]:
		badge(c,Rect2(138,y-15,78,30),"MAX",YELLOW,17)
		return
	if single: box(c,Rect2(29,y-21,296,42),ICE,15)
	var ready := ready_up(id)
	var enough: bool = p[0]>=p[1]
	# One representative card per reward, even when several copies were drawn.
	var progress := smoothstep(0.35,0.64,elapsed)
	var count := lerpf(maxf(0,p[0]-added),p[0],progress)
	var amount := word("%d / %d장","%d / %d")%[roundi(count),p[1]]
	var glow := _pop_wave(elapsed,0.64,0.96) if added>0 else 0.0
	if enough and (elapsed>=0.69 or added<=0):
		var gold := (GameState.weapon_upgrade_gold(id) if gear else GameState.cat_upgrade_gold(id))-GameState.gold
		var hint := word("성장 가능","Ready") if ready else word("골드 %s 부족","Need %s gold")%Kit.commas(maxi(0,gold))
		badge(c,Rect2(47,y-14,145,28),hint,Color("68efb3").lerp(WHITE,glow*0.43) if ready else Color("ffedaa"),16)
		if ready and glow>0.01:
			for side in [-1,1]:
				Kit.art_icon(c,"art_sparkle.png",Vector2(119+side*74,y-6*side),19*glow)
		label(c,amount,Rect2(196,y-16,119,32),17,MUTED)
		return
	label(c,word("다음 성장","Next"),Rect2(31,y-16,86,32),17,MUTED)
	label(c,amount,Rect2(244,y-16,87,32),17,MUTED)
	var bar := Rect2(119,y-7,120,14)
	box(c,bar,Color("cee6ff"),6,1)
	var fill := bar.grow(-1)
	var ratio := clampf(count/p[1],0,1)
	if not single and _pick_time<PICK_TIME:
		ratio = lerpf(_pick_ratio,ratio,smoothstep(0.16,1.0,_pick_time/PICK_TIME))
	fill.size.x *= ratio
	if fill.size.x>=1:
		box(c,fill,Color("3de6aa").lerp(WHITE,0.4*glow),mini(5,int(fill.size.x*0.5)))
	if added<=0: return
	var q := smoothstep(0.06,0.42,elapsed)
	if q>0 and q<1:
		var pos := Vector2(58,91).lerp(Vector2(fill.end.x,y),q)+Vector2(-47*sin(PI*q),0)
		var sz := Vector2(27,33)*(1-0.74*q)
		c.draw_set_transform(pos,-0.17*(1-q))
		Kit.draw_jelly(c,"tile_yellow",Rect2(-sz/2,sz),false,4)
		art(c,id,Rect2(-sz*0.4,sz*0.8))
		c.draw_set_transform(Vector2.ZERO)
	var shine := _pop_wave(elapsed,0.35,0.61)
	if shine>0.01:
		Kit.art_icon(c,"art_sparkle.png",Vector2(fill.end.x,y-4),20*shine)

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
			var percent := ("≈" if 10000%n else "")+str(snappedf(100.0/n,0.01)).trim_suffix(".0")
			label(c,word("%d종 · 각 %s%%","%d items · %s%% each")%[n,percent],Rect2(20,57,314,34),18,MUTED)
		label(c,word("카드를 최대 수량까지 모으면 뽑기에서 제외돼요.","Fully collected items leave the pool."),Rect2(15,505,324,25),16,MUTED)
		face(c,Rect2(18,h-80,318,55),tr("UI_CONFIRM"),YELLOW)
	elif state==CONFIRM:
		title = word("다시 뽑기","Draw again")
		if short_retry():
			paint_short_retry(c,h)
			label(c,title,Rect2(54,15,246,43),25)
			return
		label(c,kind+word(" %d회 · 유료 뽑기"," ×%d · Paid draw")%quote[0],Rect2(20,70,314,35),21)
		box(c,Rect2(20,116,314,98),ICE,16)
		var ok: bool = quote[2]>=quote[1] and not quote[3]
		var msg := word("잔액 %s → %s","Balance %s → %s")%[Kit.commas(quote[2]),Kit.commas(quote[2]-quote[1])]
		if not ok:
			msg = tr("SHOP_GACHA_SOLD_OUT" if quote[3] else ("SHOP_NO_CANS" if gear else "SHOP_NO_GOLD"))
		label(c,msg,Rect2(28,162,298,43),19,INK if ok else RED)
		face(c,Rect2(18,h-80,155,55),word("취소","Cancel"),WHITE)
		face(c,Rect2(181,h-80,155,55),word("뽑기","Draw") if ok else word("불가","Unavailable"),YELLOW if ok else Color("bad1e6"))
		_paint_retry_cost(c,false)
	else:
		title = paint_result(kind)
		if not host._gacha_sold_out(mode):
			var data := retry_data()
			var retry_y := face(c,Rect2(53,h-134,248,46),"",WHITE)
			label(c,word("다시 %d회","Again ×%d")%data[0],Rect2(68,h-137+retry_y,110,46),18)
			price(c,179,h-129+retry_y,data[1])
		var action := Rect2(18,h-80,155,55)
		face(c,action,action_name(),Color("d6e4ef") if result_action.disabled else BLUE)
		if _applied_time<APPLIED_TIME:
			_draw_applied(c,action)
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
	box(c,Rect2(100,81,224,72),WHITE,16)
	label(c,word("%s %s개 더 필요해요","%s · Need %s more")%[kind,Kit.commas(quote[1]-quote[2])],Rect2(103,86,218,32),20,Color("b43232"))
	label(c,word("필요 %s개    보유 %s개","Cost %s   Have %s")%[Kit.commas(quote[1]),Kit.commas(quote[2])],Rect2(104,118,216,28),16,MUTED)
	label(c,(word("장비","Gear") if gear else word("캐릭터","Cat"))+word(" %d회 · 유료 뽑기"," ×%d · Paid draw")%quote[0],Rect2(20,177,314,39),18,MUTED)
	face(c,Rect2(18,h-80,155,55),word("취소","Cancel"),WHITE,19)
	face(c,Rect2(181,h-80,155,55),kind+word(" 획득 방법"," guide"),YELLOW,18)
	_paint_retry_cost(c,true)


var result_action: Button
var selected_row := 0
var result_lock := 0.0

func active_row() -> Dictionary:
	return hits[selected_row] if ordered else groups[selected_row]

const PICK_TIME := 0.32
var _pick_time := PICK_TIME
var _pick_ratio := 0.0
var _pick_layers: Array[Control] = []

# Separate alpha layers preserve custom cat artwork and the original gear size.
func _paint_pick(layer: Control) -> void:
	art(layer,layer.get_meta("item"),Rect2(-73,-73,146,146))

func _pose_pick() -> void:
	if _pick_layers.is_empty(): return
	var q := _pick_time/PICK_TIME
	var fade := smoothstep(0,0.32,q)
	var rise := smoothstep(0.08,0.56,q)
	var center := Vector2(177,170)
	_pick_layers[0].position = center-Vector2(0,5*fade)
	_pick_layers[0].modulate.a = 1-fade
	_pick_layers[1].position = center+Vector2(0,19*(1-rise)-4*_pop_wave(q,0.34,1))
	_pick_layers[1].modulate.a = rise
	for layer in _pick_layers:
		layer.visible = q<1 and layer.modulate.a>0

func pick_row(i: int) -> void:
	var rows := hits if ordered else groups
	if result_lock>0 or state!=RESULT or i<0 or i>=rows.size(): return
	var old_id: String = active_row().id
	var new_id: String = rows[i].id
	if old_id!=new_id: _applied_time = APPLIED_TIME
	if old_id!=new_id and not DrawMotion._skip():
		var previous := status(old_id)
		var ratio := clampf(float(previous[0])/maxi(1,previous[1]),0,1)
		_pick_ratio = lerpf(_pick_ratio,ratio,smoothstep(0.16,1.0,_pick_time/PICK_TIME))
		# Retain the most visible outgoing image on a rapid second tap.
		if _pick_time<PICK_TIME*0.22 and not _pick_layers.is_empty():
			old_id = _pick_layers[0].get_meta("item")
		if _pick_layers.is_empty():
			for slot in 2:
				var layer := Control.new()
				layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
				layer.draw.connect(_paint_pick.bind(layer))
				pop.add_child(layer)
				_pick_layers.append(layer)
		_pick_layers[0].set_meta("item",old_id)
		_pick_layers[1].set_meta("item",new_id)
		for layer in _pick_layers: layer.queue_redraw()
		_pick_time = 0.0
	elif DrawMotion._skip():
		_pick_time = PICK_TIME
	_pose_pick()
	selected_row = i
	_group_phase = 0.0 if ordered else 1.0
	age = 2.0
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

func action_name() -> String:
	var id: String = active_row().id
	if gear:
		return tr("WPN_EQUIPPED") if GameState.equipped_weapon()==id else word("바로 장착","Equip")
	return word("대표 설정 완료","Selected") if GameState.selected_cat==id else word("대표 설정","Select cat")

const APPLIED_TIME := 0.80
var _applied_time := APPLIED_TIME

func _draw_applied(c: Control, action: Rect2) -> void:
	var glow := _pop_wave(_applied_time,0,0.42)
	if glow>0.01:
		box(c,action.grow(-2),Color(0.77,1,0.77,0.26*glow),14)
		for side in [-1,1]:
			var at := action.get_center()+Vector2(75*side,20*side-10*_applied_time)
			Kit.art_icon(c,"art_sparkle.png",at,22*glow)
	var t := _applied_time-0.07
	if t<=0: return
	var anchor := Vector2(255,206 if hits.size()==1 else 222)
	var strength := (smoothstep(0,0.115,t)+0.11*_pop_wave(t,0.07,0.24))*(1-smoothstep(0.52,0.73,t))
	if strength<0.01: return
	c.draw_set_transform(anchor+Vector2(0,9*(1-strength)),0,Vector2.ONE*strength)
	c.draw_circle(Vector2.ZERO,20,INK,true,-1,true)
	c.draw_circle(Vector2.ZERO,17,Color("31e1a3"),true,-1,true)
	var pts := PackedVector2Array([Vector2(-8,-1),Vector2(-2,6),Vector2(9,-7)])
	c.draw_polyline(pts,INK,4.3,true)
	for point in pts: c.draw_circle(point,2.15,INK,true,-1,true)
	c.draw_set_transform(Vector2.ZERO)
	var pulse := _pop_wave(t,0.02,0.45)
	if pulse>0.01:
		for i in 3:
			var angle: float = [-0.77,-2.33,0.37][i]
			var at := anchor+Vector2.from_angle(angle)*(24+17*smoothstep(0,0.45,t))
			Kit.art_icon(c,"art_sparkle.png",at,(13+i*4)*pulse)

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
	# Verify that the requested item really became active before showing success.
	if (GameState.equipped_weapon() if gear else GameState.selected_cat)!=id: return
	_applied_time = APPLIED_TIME if DrawMotion._skip() else 0.0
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
	badge(c,Rect2(23,61,69,30),"NEW" if hit.new else (word("카드 +1","+1") if single else word("중복","Duplicate")),RED if hit.new else BLUE,16)
	var r := 73+7*sin(PI*clampf(age/0.28,0,1))
	var picking := not single and _pick_time<PICK_TIME
	if picking:
		var q := _pick_time/PICK_TIME
		var sparkle := _pop_wave(q,0.4,1)
		if sparkle>0.01:
			Kit.art_icon(c,"art_sparkle.png",center+Vector2(76,-49-16*q),22*sparkle)
	else:
		art(c,id,Rect2(center-Vector2.ONE*r,Vector2.ONE*2*r))
	var y := 244 if single else 259
	var amount := 0
	var first := false
	for row in hits:
		if row.id==id:
			amount+=1
			first = first or row.new
	var stage := GameState.weapon_level(id) if gear else GameState.cat_grade(id)
	var fx_time := 2.0 if DrawMotion._skip() else age
	if single:
		box(c,Rect2(67,y,220,43),rgb,16,3,Color("683ecc" if gear else "c1284b"))
		label(c,item_name(id),Rect2(73,y,208,38),23,WHITE)
		Marks.row(c,Vector2(177,309),stage,13,fx_time,hit.new)
		if gear:
			box(c,Rect2(67,333,220,31),ICE,15)
			label(c,host._wpn.book.metric(id,stage),Rect2(76,333,202,31),17)
		growth_line(c,id,true,395 if gear else 373,fx_time,amount-int(first))
	else:
		box(c,Rect2(20,y,314,42),rgb,16,3,Color("683ecc" if gear else "c1284b"))
		var suffix := "  ×%d"%amount if ordered and amount>1 else ""
		var opacity := smoothstep(0,0.16,_pick_time) if picking else 1.0
		label(c,item_name(id)+suffix,Rect2(26,y,180,39),21,Color(WHITE,opacity))
		box(c,Rect2(207,y+4,117,30),WHITE,15)
		Marks.row(c,Vector2(265,y+19),stage,11,fx_time,hit.new)
		growth_line(c,id,false,321,fx_time,amount-int(first))
		label(c,word("신규 %d종    ·    중복 %d장","New %d    ·    Duplicates %d")%[fresh,hits.size()-fresh],Rect2(13,337,328,32),18)
		if _group_phase!=(0.0 if ordered else 1.0):
			_draw_group_motion(c)
		else:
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
		var link := word("중복 합쳐 보기","Group duplicates") if ordered else word("뽑은 순서로 보기","Show in order")
		label(c,link+" 〉",Rect2(40,482,274,36),16,MUTED)
		c.draw_line(Vector2(109,510),Vector2(245,510),MUTED)
	return kind+word(" 뽑기 결과"," results")


func _draw_group_motion(c: Control) -> void:
	var f := smoothstep(0,1,_group_phase)
	var indices := {}
	for i in groups.size():
		indices[groups[i].id] = i
	# Representatives stay underneath the incoming duplicates.
	for copies in [false,true]:
		var seen := {}
		for i in hits.size():
			var row: Dictionary = hits[i]
			var duplicate_card := seen.has(row.id)
			seen[row.id] = true
			if copies!=duplicate_card: continue
			var ix: int = indices[row.id]
			var src := _result_rect(i,false)
			var dst := _result_rect(ix,true)
			var center := src.get_center().lerp(dst.get_center(),f)
			var dim := src.size.lerp(dst.size,f)
			var fade := 1.0
			if duplicate_card:
				fade = 1.0-smoothstep(0.32,0.93,f)
				if fade<=0: continue
				center.y -= 9*sin(PI*f)
				dim = src.size*(1-0.64*f)
			var tile := Rect2(center-dim/2,dim)
			if not duplicate_card and ix==0: box(c,tile.grow(2),Color("00a0ff"),14)
			var bg := Color("fff4c6") if row.new else ICE
			var edge := Color("ffda62" if row.new else "bdd9ff")
			box(c,tile,Color(bg,fade),12,2,Color(edge,fade))
			var expand := f if dst.size.y>60 and not duplicate_card else 0.0
			var r := lerpf(21,24.5,expand)
			if duplicate_card: r *= 1-smoothstep(0.23,1,f)
			var at := center-Vector2(0,lerpf(2,11,expand))
			if r>0.1: art(c,row.id,Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2))
			if duplicate_card: continue
			if expand>0.66:
				label(c,item_name(row.id),Rect2(tile.position+Vector2(3,59),Vector2(55,22)),15,Color(INK,smoothstep(0.66,1,f)))
			var count: int = groups[ix].count
			if count>1 and f>0.76:
				var gain := smoothstep(0.76,1,f)
				var sz := Vector2(28,18)*gain
				if gain>0.35:
					badge(c,Rect2(tile.position+Vector2(49,6)-sz/2,sz),"×%d"%count,WHITE,maxi(6,roundi(13*gain)))
