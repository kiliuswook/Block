extends "res://mobile/ui/meadow_buttons.gd"
## One dialog per lobby. Rewards and debits always go through Bm.
signal shop_requested
signal play_requested(mode: int)

enum { MAIN, CONFIRM, FLY, RETURN }
var phase := MAIN
var mode := -1
var target: Control
var ad: Button
var buy: Button
var badge: Control
var art: Control
var caption: Control
var timer := 0.0
var age := 0.0
var energy := 0
var previous := 0
var seconds := 0
var gain_step := 0.0
var busy := false
var error := ""
var spent := 0
var allow_shop := false
var launched := false
var resume_key: Button
var store_key: Button

func _ready() -> void:
	super()
	visibility_changed.connect(_web_tools)

func _web_tools() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.documentElement.classList.toggle('play-paused',%s)" % ("true" if is_visible_in_tree() else "false"),true)

func _exit_tree() -> void:
	if visible and OS.has_feature("web"):
		JavaScriptBridge.eval("document.documentElement.classList.remove('play-paused')",true)

func _fit() -> void:
	if panel.size.y<=0: return
	var vp := ScreenFit.ui_size(self)
	var safe := ScreenFit.safe(self)
	var h := vp.y-safe.x-safe.y
	var k := minf(vp.x/390.0,h/(panel.size.y+24))
	panel.scale = Vector2.ONE*k
	panel.position = Vector2(vp.x/2,safe.x+h/2)-panel.size*k/2

func open(origin: int,pill: Control,store_available: bool) -> void:
	if visible: return
	target = pill
	mode = origin
	allow_shop = store_available
	energy = Bm.energy()
	seconds = Bm.energy_next_sec()
	error = ""
	launched = false
	show()
	move_to_front()
	_main()

func close() -> void:
	if busy or phase==FLY: return
	if phase==CONFIRM:
		_main()
	else:
		dialog.dismiss(hide)

func _reset(next: int) -> void:
	phase = next
	age = 0
	gain_step = 0
	for child in panel.get_children():
		child.hide()
		child.queue_free()
	panel.show()
	queue_redraw()

func _main() -> void:
	_reset(MAIN)
	_sheet(_ko("행동력이 부족해요","Out of energy") if energy==0 else _ko("행동력 충전","Energy"),442)
	art = _plate(Rect2(18,66,318,112),_energy_meter)
	caption = _plate(Rect2(18,178,318,71),_hint)
	ad = _key(Rect2(18,249,318,55),"",_watch,SUN,19,15,_action.bind(true))
	buy = _key(Rect2(18,317,318,55),"",_confirm,WHITE,19,15,_action.bind(false))
	badge = _plate(Rect2(18,380,318,43),_balance)
	store_key = _hit(Rect2(18,380,318,44),_shop,badge)
	_refresh()

func _shop() -> void:
	if busy or not visible or phase!=MAIN or not _short() or not allow_shop: return
	Sfx.play("click")
	hide()
	shop_requested.emit()

func _short() -> bool:
	return GameState.cans<Bm.ENERGY_BUY_CANS

func _can_ad() -> bool:
	return not busy and not Bm.busy and (Bm.vip_on() or (Bm.play_ad_offered(Bm.PLAY_MULTI) and Bm.ad_ready(Bm.MORE_PLAYS)))

func _refresh() -> void:
	var n := Bm.energy()
	if n>energy: gain_step = 0.55
	var changed := (n==0)!=(energy==0)
	energy = n
	seconds = Bm.energy_next_sec()
	if phase==MAIN:
		if changed:
			_main()
			return
		ad.disabled = not _can_ad()
		buy.disabled = busy or Bm.busy or _short()
		ad.queue_redraw()
		buy.queue_redraw()
		badge.queue_redraw()
		caption.queue_redraw()
	elif phase==CONFIRM:
		caption.queue_redraw()
	art.queue_redraw()

func _process(dt: float) -> void:
	if not visible: return
	age += dt
	if phase==FLY:
		queue_redraw()
		if age>=2.30:
			if mode<0: hide()
			else: _resume_prompt()
		return
	if phase==RETURN:
		if age-dt<=0.72 and not M.Motion._skip():
			art.queue_redraw()
			resume_key.queue_redraw()
		return
	if phase==CONFIRM and age-dt<=0.795:
		caption.queue_redraw()
	timer -= dt
	if timer<=0:
		timer = 0.25
		_refresh()
	gain_step = maxf(0,gain_step-dt)
	art.queue_redraw()

func _energy_meter(c: Control) -> void:
	_sky(c)
	for side in [0,1]:
		var poly := PackedVector2Array()
		for i in 17:
			var v := i*PI/32.0
			poly.append(Vector2(18-18*cos(v) if side==0 else 300+18*cos(v),94+18*sin(v)))
		for i in 17:
			var v := i*PI/32.0
			poly.append(Vector2(57*cos(v) if side==0 else 318-57*cos(v),112-29*sin(v)))
		c.draw_colored_polygon(poly,Color("d8f5ff"))
	var dy := 0.0 if phase==RETURN else 2.1*sin(age*3.4)
	M.icon(c,M.BOLT,Rect2(15,16+dy,76,76))
	_star(c,Vector2(91,23),8+dy*0.5)
	_star(c,Vector2(18,78),5)
	_box(c,Rect2(101,13,205,86),Color.WHITE,17)
	_txt(c,_ko("행동력","Energy"),115,43,70,19,INK,true)
	var lift := _pulse(age-0.03,0.31) if phase==RETURN and not M.Motion._skip() else 0.0
	_txt(c,str(energy),184,43-2*lift,49,33,DANGER if energy==0 else Color("065eed"),true,1+0.10*lift)
	_txt(c,"/ %d"%Bm.ENERGY_MAX,233,44,48,18,MUTED,true)
	_box(c,Rect2(113,67,181,15),INK,7)
	var step := 179.0/Bm.ENERGY_MAX
	for i in Bm.ENERGY_MAX:
		var filled := i<energy
		var delta := 0.0
		if filled and i==energy-1: delta = sin(PI*gain_step/0.55)*2
		_box(c,Rect2(115+step*i,69-delta,step-2,11+delta),Color("ffaf19") if filled else Color("dce7ff"),3)
		if filled: _box(c,Rect2(115+step*i,69-delta,step-2,8+delta),SUN,3)

func _hint(c: Control) -> void:
	var wait := _ko("%d분 %02d초","%d:%02d")%[seconds/60,seconds%60]
	var line := _ko("다음 회복까지 ","Next in ")+wait
	var sub := _ko("%d분마다 1개씩 %d개까지 회복해요","1 every %d min, up to %d")%[Bm.energy_regen_sec()/60,Bm.ENERGY_MAX]
	if energy>=Bm.ENERGY_MAX:
		line = _ko("자연 회복이 끝났어요","Energy is full")
		sub = _ko("%d개를 넘어도 추가로 충전할 수 있어요","Refills can take you above %d")%Bm.ENERGY_MAX
	elif energy==0:
		sub = line+" · +1"
		line = _ko("한 판에 행동력 %d개가 필요해요","You need %d energy to play")%Bm.ENERGY_COST
	if not error.is_empty():
		line = error
		sub = _ko("잠시 후 다시 시도해 주세요","Please try again shortly")
	_txt(c,line,0,24,318,18,DANGER if error!="" else INK,true)
	_txt(c,sub,0,48,318,15,Color("085beb") if energy==0 else MUTED,true)

func _balance(c: Control) -> void:
	var short := _short()
	var x := 4 if short and allow_shop else (57 if short else 103)
	_picture(c,"can.png",Rect2(x,10,23,23))
	_txt(c,_ko("보유 캔 %d개","Cans %d")%GameState.cans,x+28,22,91,16,MUTED)
	if short:
		_txt(c,_ko("%d개 부족","Need %d more")%(Bm.ENERGY_BUY_CANS-GameState.cans),x+118,22,78,15,DANGER,true)
		if allow_shop:
			var dy := 2.7*M.press_depth(store_key)
			_box(c,Rect2(209,6+dy,109,32-dy),ICE,13,2)
			_txt(c,_ko("캔 상점  〉","Get cans  >"),212,22+dy,103,16,INK,true)

func _action(c: Button,y: float,is_ad: bool) -> void:
	var label := _ko("캔 %d개로 충전","Use %d cans")%Bm.ENERGY_BUY_CANS
	if is_ad:
		label = _ko("광고 보고 충전","Watch ad")
		if Bm.vip_on():
			label = _ko("VIP 무료 충전","VIP refill")
			_picture(c,"art_crown.png",Rect2(15,y-13,26,26))
		else:
			if busy: label = _ko("광고 확인 중","Checking ad")
			elif not Bm.ads_on() or Bm.showcase(): label = _ko("광고 이용 불가","Ads unavailable")
			elif not Bm.play_ad_offered(Bm.PLAY_MULTI): label = _ko("오늘 광고 완료","Daily limit reached")
			elif not _can_ad(): label = tr("BM_AD_WAIT")
			elif error!="": label = _ko("광고 다시 보기","Try again")
			_box(c,Rect2(15,y-10,26,20),INK,5)
			c.draw_colored_polygon(PackedVector2Array([Vector2(25,y-5),Vector2(25,y+5),Vector2(34,y)]),Color.WHITE)
	else:
		_picture(c,"can.png",Rect2(15,y-13,26,26))
	_txt(c,label,49,y,169,19,MUTED if c.disabled else INK)
	_box(c,Rect2(233,y-15,70,30),Color.WHITE,13,2)
	M.icon(c,M.BOLT,Rect2(239,y-11,22,22))
	_txt(c,"+%d"%Bm.ENERGY_REFILL,262,y,36,18,INK,true)

func _confirm() -> void:
	if phase!=MAIN or busy or _short() or not visible: return
	_reset(CONFIRM)
	_sheet(_ko("캔으로 충전할까냥?","Use cans?"),397)
	art = _plate(Rect2(18,66,318,112),_energy_meter)
	caption = _plate(Rect2(18,190,318,108),_cost)
	_key(Rect2(18,317,154,55),tr("UI_CANCEL"),close,WHITE,19,15)
	_key(Rect2(182,317,154,55),"",_purchase,SUN,19,15,func(b,y):
		_picture(b,"can.png",Rect2(32,y-13,26,26))
		_txt(b,_ko("%d개 사용","Use %d")%Bm.ENERGY_BUY_CANS,60,y,77,19,INK,true))

func _cost(c: Control) -> void:
	_box(c,Rect2(0,0,318,108),ICE,18)
	c.draw_line(Vector2(13,54),Vector2(305,54),Color("c8dff9"),1)
	_picture(c,"can.png",Rect2(13,15,26,26))
	for i in 2:
		var y := 29+i*50
		var elapsed := age-0.045-i*0.22
		var shift := 5.0*_pulse(elapsed,0.35)
		var pulse := _pulse(elapsed-0.065,0.465)
		if i==1:
			var bolt := Rect2(13,65-2*pulse,26,26).grow(1.43*pulse)
			M.icon(c,M.BOLT,bolt)
		var before := GameState.cans if i==0 else energy
		var after := before+(-Bm.ENERGY_BUY_CANS if i==0 else Bm.ENERGY_REFILL)
		_txt(c,_ko("보유 캔","Cans") if i==0 else _ko("행동력","Energy"),47,y,98,17)
		_txt(c,str(before),146,y,51,17,MUTED,true)
		c.draw_set_transform(Vector2(shift,0))
		c.draw_line(Vector2(208,y),Vector2(228,y),MUTED,2)
		c.draw_polyline(PackedVector2Array([Vector2(222,y-5),Vector2(228,y),Vector2(222,y+5)]),MUTED,2,true)
		c.draw_set_transform(Vector2.ZERO)
		_txt(c,str(after),239,y-2*pulse,60,19,Color("065eed"),true,1+0.09*pulse)
		if pulse>0:
			var length := 28.0*clampf((elapsed-0.065)/0.19,0,1)
			var tint := Color("ff993b") if i==0 else Color("03b8a1")
			_box(c,Rect2(254,y+11.5,length+3,3),Color(tint,pulse),2)

func _pulse(elapsed: float,duration: float) -> float:
	if elapsed<=0 or elapsed>=duration: return 0.0
	var weight := sin(PI*elapsed/duration)
	return weight*weight

func _purchase() -> void:
	if busy or Bm.busy or phase!=CONFIRM or not visible: return
	busy = true
	previous = Bm.energy()
	var ok := Bm.buy_energy()
	busy = false
	if not ok:
		error = _ko("보유 캔을 확인해 주세요","Check your cans")
		_main()
		return
	_reward(Bm.ENERGY_BUY_CANS)

func _watch() -> void:
	if phase!=MAIN or not visible or not _can_ad(): return
	Sfx.play("click")
	previous = Bm.energy()
	busy = true
	error = ""
	_refresh()
	var vip := Bm.vip_on()
	var ok := false
	if vip:
		ok = Bm.vip_refill_energy()
	else:
		ok = await Bm.claim_more_plays(mode if mode>=0 else Bm.PLAY_MULTI)
	if not is_inside_tree(): return
	busy = false
	if not ok:
		error = _ko("광고가 중단되었거나 완료되지 않았어요","Ad did not complete") if not vip else _ko("VIP 상태를 확인해 주세요","Check VIP status")
		_refresh()
		return
	_reward(0)

func _reward(price: int) -> void:
	var total := Bm.energy()
	if total<previous+Bm.ENERGY_REFILL:
		error = _ko("충전 결과를 확인할 수 없어요","Refill not confirmed")
		_main()
		return
	spent = price
	energy = total
	phase = FLY
	age = 0
	panel.hide()
	Sfx.play("record")
	target.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if phase!=FLY:
		draw_rect(Rect2(Vector2.ZERO,size),Color("06133ab8"))
		return
	var k := panel.scale.x
	var center := size/2
	var r := target.get_global_rect()
	var end := r.get_center()
	var start := center+Vector2(0,28)*k
	for i in 5:
		var f := (age-i*0.075)/0.655
		if f<0 or f>1: continue
		var bend := start.lerp(end,0.44)+Vector2((i-2)*62,-8)*k
		var point := start.lerp(bend,f).lerp(bend.lerp(end,f),f)
		var d := k*(19+18*sin(PI*f))
		M.icon(self,M.BOLT,Rect2(point-Vector2.ONE*d/2,Vector2.ONE*d))
	var pulse := sin(PI*clampf((age-0.59)/0.46,0,1))
	if age<1.16:
		var pill := r.grow(4*k*pulse)
		if pulse>0: _box(self,pill.grow(4*k*pulse),SUN,roundi(18*k))
		_box(self,pill,INK,roundi(16*k))
		_box(self,pill.grow(-3*k),Color.WHITE,roundi(13*k))
		M.icon(self,M.BOLT,Rect2(pill.position.x+6*k,end.y-13*k,26*k,26*k))
		var count := roundi(lerpf(previous,energy,clampf((age-0.55)/0.43,0,1)))
		M.label(self,"%d/%d"%[count,Bm.ENERGY_MAX],Rect2(pill.position.x+32*k,pill.position.y,pill.size.x-38*k,pill.size.y),roundi(18*k),INK,true,profile_font)
	if age<0.65: return
	var t := clampf(minf((age-0.65)*5,(2.3-age)*5),0,1)
	var y := r.end.y+(11+8*(1-t))*k
	var w := 260 if energy>Bm.ENERGY_MAX and spent==0 else 220
	var box := Rect2(center.x-w*k/2,y,w*k,39*k)
	_box(self,box,Color(INK,t),roundi(17*k))
	var part := _ko("충전 완료","Charged")
	if spent>0: part = _ko("캔 −%d","Cans −%d")%spent
	elif energy>Bm.ENERGY_MAX: part = _ko("자연 회복 멈춤","Regen paused")
	M.icon(self,M.BOLT,Rect2(box.position.x+10*k,y+8*k,23*k,23*k))
	M.label(self,_ko("행동력 +%d","Energy +%d")%Bm.ENERGY_REFILL,Rect2(box.position.x+35*k,y,86*k,39*k),roundi(18*k),Color(SUN,t),true,profile_font)
	M.label(self,part,Rect2(box.position.x+126*k,y,(w-135)*k,39*k),roundi(16*k),Color(Color.WHITE,t),true,profile_font)

func _resume_prompt() -> void:
	_reset(RETURN)
	_sheet(_ko("충전 완료","Energy refilled"),291)
	art = _plate(Rect2(18,66,318,112),_energy_meter)
	var solo := mode==Bm.PLAY_SINGLE
	_key(Rect2(18,211,154,55),_ko("로비로","Lobby"),close,WHITE,19,15)
	resume_key = _key(Rect2(182,211,154,55),_ko("싱글 시작","Start solo") if solo else _ko("4인 매칭 시작","Find match"),_launch,SUN,18,15)
	resume_key.button_down.connect(_finish_resume)
	resume_key.draw.connect(_resume_face)

func _finish_resume() -> void:
	age = maxf(age,0.73)
	art.queue_redraw()
	_resume_face()

func _resume_face() -> void:
	if M.Motion._skip(): return
	var rise := _pulse(age-0.225,0.365)
	var settle := _pulse(age-0.545,0.175)
	var zoom := Vector2(1+0.045*rise+0.012*settle,1+0.075*rise-0.045*settle)
	var offset := Vector2(0,-5*rise+1.3*settle)
	M.Motion.paint_button(resume_key,zoom,offset)

func _launch() -> void:
	if launched or phase!=RETURN or not visible: return
	launched = true
	hide()
	play_requested.emit(mode)

