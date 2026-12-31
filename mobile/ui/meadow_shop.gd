extends "res://mobile/ui/meadow_collection.gd"
const Motion := preload("res://core/scripts/ui_motion.gd")
const P := preload("res://core/scripts/packages.gd")
const W := preload("res://core/scripts/weapons.gd")
const ICE := Color("e4f6ff")
const LILAC := Color("eae1ff")
const SUN := Color("fff2ac")
const RED := Color("ff3659")
const PURPLE := Color("6233b1")
const KINDS := [P.KIND_GEAR,P.KIND_CAT]
var host
var body := Control.new()
var categories := Control.new()
var catalog_scroll := ScrollContainer.new()
var catalog_space := Control.new()
var layer := Control.new()
var pop := Control.new()
var safe_bottom := 0.0
var content_h := 0.0
var offer_top := 0.0
var offer_h := 0.0
var hero_top := 0.0
var hero_floor := 0.0
var shortcuts_y := 0.0
var page := 0
var from_energy := false
var clock := 0.0
var state := ""
var sku := ""
var index := 0
var quote := []
var busy := false
var roll := 0.0
var got := 0
var message := ""
var item := ""
var reward := ""
var gain := Vector2i.ZERO
var last_flip := -1
var opened := 0.0

func setup(owner_title,view: Vector2,safe: Vector2,bottom: float) -> void:
	host = owner_title
	ko = TranslationServer.get_locale().begins_with("ko")
	inset_shadow = true
	scale = Vector2.ONE*view.x/390
	size = view/scale
	inset = safe.x/scale.y
	safe_bottom = safe.y/scale.y
	body.size = Vector2(390,766)
	content_h = bottom/scale.y-inset
	offer_h = clampf(145+(content_h-617)*0.18,145,172)
	offer_top = clampf(content_h-offer_h-78,340,501)
	hero_top = 213 if Bm.web_mock() else 185
	hero_floor = offer_top-52
	shortcuts_y = offer_top+offer_h+12
	# Keep the tab strip fixed. Only scroll when the full-size catalog cannot fit.
	categories.position.y = inset
	categories.size = Vector2(390,170)
	add_child(categories)
	categories.draw.connect(paint_categories)
	catalog_scroll.position.y = inset+170
	catalog_scroll.size = Vector2(390,maxf(1,content_h-170))
	catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(catalog_scroll)
	catalog_scroll.add_child(catalog_space)
	catalog_space.add_child(body)
	body.position.y = -170
	body.draw.connect(paint)
	layer.name = "MeadowStoreDialog"
	layer.size = view
	layer.hide()
	host.get_node("UI").add_child(layer)
	host._overlays.append(layer)
	layer.draw.connect(func(): layer.draw_rect(Rect2(Vector2.ZERO,view),Color("041239aa")))
	layer.add_child(pop)
	pop.draw.connect(paint_pop)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	history.load(HISTORY)
	if Bm.attend_on():
		install_attendance()
	change(0)

# The launcher lives on the play page, while the existing dialog keeps its
# wallet overlay, reward flight and the same automatic check-in entry point.
var daily_dot := false
var daily_timer := 0.0

func install_attendance() -> void:
	var anchor := Control.new()
	anchor.name = "DailyCheckIn"
	anchor.scale = scale
	anchor.position.y = inset*scale.y
	anchor.mouse_filter = MOUSE_FILTER_IGNORE
	host._battle.add_child(anchor)
	attend_button = button(anchor,Rect2(18,99,56,64),host._open_attend,word("출석체크","Check-in"))
	attend_button.draw.connect(draw_attendance)
	attend_button.button_down.connect(attend_button.queue_redraw)
	attend_button.button_up.connect(attend_button.queue_redraw)
	attend_button.visibility_changed.connect(sync_attendance)
	Bm.changed.connect(sync_attendance)
	sync_attendance()

func sync_attendance() -> void:
	if not is_instance_valid(attend_button): return
	var pending := not Bm.attend_done() or Bm.dice_left()
	if pending!=daily_dot:
		daily_dot = pending
		attend_button.queue_redraw()

func draw_attendance() -> void:
	var c := attend_button
	var dy := 4.0*UI.press_depth(c)
	box(c,Rect2(0,dy,56,64-dy),Color("bcdcff"),16,2)
	box(c,Rect2(2,dy+2,52,55),WHITE,14)
	icon(c,"art_attend",Rect2(11,4+dy,34,34))
	label(c,word("출석","Daily"),Rect2(0,35+dy,56,23),16)
	if daily_dot:
		c.draw_circle(Vector2(51,4+dy),7,WHITE,true,-1,true)
		c.draw_circle(Vector2(51,4+dy),5,RED,true,-1,true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),ICE)
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,(offer_top+84 if page==0 else 600)+inset),false)

func _process(delta: float) -> void:
	if attend_button!=null and attend_button.is_visible_in_tree():
		daily_timer -= delta
		if daily_timer<=0:
			daily_timer = 1.0
			sync_attendance()
	if not layer.visible and not is_visible_in_tree():
		return
	clock += delta
	if fmod(clock,0.5)<delta:
		sync_home()
	if layer.visible:
		if roll>0:
			roll -= delta
			if roll<=0:
				Sfx.play("record")
				fly(Vector2(177,497),Vector2i(got,0))
				layout()
			elif int(roll*9)!=last_flip:
				last_flip = int(roll*9)
				Sfx.play("click")
				pop.queue_redraw()
		if roll>0 or fmod(clock,0.05 if state in ["vip","attend","pack","starter","can","gold"] else 0.5)<delta:
			pop.queue_redraw()
	elif fmod(clock,0.05 if page==0 else 1.0)<delta:
		categories.queue_redraw()
		body.queue_redraw()

func reset(c: Control) -> void:
	for child in c.get_children():
		child.hide()
		child.queue_free()

func change(i: int) -> void:
	page = i
	reset(categories)
	categories.queue_redraw()
	catalog_scroll.scroll_vertical = 0
	var end_y: float = [shortcuts_y+66,758,720,748][page]
	catalog_space.custom_minimum_size = Vector2(390,end_y-170)
	queue_redraw()
	reset(body)
	for j in 4:
		button(categories,Rect2(18+88*j,85,88,49),change.bind(j),tab_name(j))
	if host.wallet_pending() and page in [1,2] and not from_energy:
		button(body,Rect2(16,174,150,42),host.wallet_back,word("돌아가기","Back"))
	match page:
		0:
			vip_button = button(body,Rect2(16,shortcuts_y,175,54),detail.bind("vip",0),"VIP")
			starter_button = button(body,Rect2(199,shortcuts_y,175,54),detail.bind("starter",0),tr("BM_STARTER"))
			if Bm.iap_on():
				for j in 2:
					button(body,Rect2(arrow_x(j)-25,hero_center()-25,50,50),turn.bind(2*j-1),word("상품 넘기기","Browse"))
				# Yield horizontal gestures to the showcase inside the lobby pager.
				var pad := HSlider.new()
				pad.position = Vector2(arrow_x(0)+26,hero_top-40)
				pad.size = Vector2(390-2*pad.position.x,offer_top-hero_top+40)
				pad.modulate.a = 0
				pad.gui_input.connect(swipe)
				body.add_child(pad)
				button(body,Rect2(16,offer_top,358,offer_h),show_offer,word("구성 보기","Details"))
		1:
			if from_energy:
				button(body,Rect2(16,174,150,42),host._back_to_energy,word("행동력 충전","Energy"))
			if Bm.iap_on():
				for j in Bm.PACKS.size():
					button(body,Rect2(16,218+97*j,358,86),detail.bind("can",j),tr(Bm.PRODUCTS[Bm.PACKS[j]].name))
			button(body,Rect2(75,704,240,42),detail.bind("policy",0),word("구매 및 환불 안내","Refunds"))
		2:
			for j in 2:
				button(body,Rect2(16+184*j,302,174,249),detail.bind("gold",j),word("골드 교환","Exchange"))
			button(body,Rect2(16,593,358,54),change.bind(1),tab_name(1))
			button(body,Rect2(75,662,240,46),detail.bind("policy",0),word("구매 및 환불 안내","Refunds"))
		3:
			if Bm.iap_on():
				for j in 2:
					button(body,Rect2(16,224+238*j,358,228),detail.bind("pack",j),kind_name(j))
	sync_home()
	body.queue_redraw()

func tab_name(i: int) -> String:
	return tr(["SHOP_CAT_PICK","SHOP_CAT_CANS","SHOP_CAT_GOLD","SHOP_CAT_PKG"][i])

func kind_name(i: int) -> String:
	return word("장비 패키지","Gear pack") if i==0 else word("냥이 패키지","Cat pack")

func who(i: int,id: String) -> String:
	return tr(W.NAME_KEY[id]) if i==0 else tr(str(GameState.get_cat(id).name))

func time_left() -> String:
	var s := GameState.pickup_left_sec()
	return tr("SHOP_PKG_LEFT").format({"d":s/86400,"h":s%86400/3600}) if s>=3600 else word("%d분 남음","%dm left")%ceili(s/60.0)

func txt(c: Control,s: String,x: float,y: float,w: float,h: float,fs:=18,col:=INK,left:=false) -> void:
	label(c,s,Rect2(x,y,w,h),fs,col,not left)

func chip(c: Control,s: String,r: Rect2,col:=WHITE,fs:=14) -> void:
	box(c,r,col,13,2)
	label(c,s,r.grow(-3),fs,WHITE if col==RED else INK)

func card(c: Control,r: Rect2,color:=WHITE) -> void:
	box(c,r,color,18,2,Color("b8dafa"))

func icon(c: Control,k: String,r: Rect2) -> void:
	Kit.draw_tex(c,k+".png",r)

func art(c: Control,i: int,id: String,r: Rect2,tier: int) -> void:
	if i==1:
		Player.paint_cat(c,r.get_center()+Vector2(0,r.size.y*0.12),r.size.y*0.52,0.0,true,false,GameState.cat_skin(id,clampi(tier,1,3)))
	else:
		var tex := W.icon_tex(id,clampi(1 if state=="success" and c==pop else tier+1,1,4))
		if tex:
			var dim := tex.get_size()
			dim *= minf(r.size.x/dim.x,r.size.y/dim.y)
			c.draw_texture_rect(tex,Rect2(r.get_center()-dim/2,dim),false)

func spark(c: Control,at: Vector2,r: float) -> void:
	for k in [1.0,0.7]:
		var points := PackedVector2Array()
		for i in 8:
			points.append(at+Vector2.RIGHT.rotated(i*PI/4)*r*k*(1.0 if i%2==0 else 0.42))
		c.draw_colored_polygon(points,INK if k==1 else YELLOW)

func paint_categories() -> void:
	var c := categories
	box(c,Rect2(14,85,362,52),Color("cbedff"),23,3,MUTED)
	for i in 4:
		var r := Rect2(20+i*87.5,90,87.5,40)
		if i==page:
			face(c,r,tab_name(i),YELLOW,19)
		else:
			label(c,tab_name(i),r,19,MUTED)
	if notify_pack:
		c.draw_circle(Vector2(356,92),8,WHITE)
		c.draw_circle(Vector2(356,92),6,RED)
	if Bm.web_mock() and page in [0,3]:
		box(c,Rect2(107,142,176,27),Color("074da9"),14)
		txt(c,word("웹 체험판 · 실제 결제 없음","Demo · No real charges"),112,142,166,27,14,WHITE)
	elif Bm.web_mock():
		box(c,Rect2(53,142,284,27),Color("074da9"),14)
		txt(c,word("웹 체험판 · 실제 결제와 광고 없이 보상을 받아요","Web demo · No real payments or ads"),58,142,274,27,14,WHITE)

func paint() -> void:
	var c := body
	if not Bm.iap_on() and page in [1,3]:
		txt(c,word("상품 준비 중","Coming soon"),15,220,360,60,21)
		return
	match page:
		0: home()
		1: cans()
		2: gold()
		3:
			txt(c,word("이번 기간 패키지","Featured packs"),16,176,205,37,21,INK,true)
			chip(c,time_left(),Rect2(247,183,125,28),SUN)
			for j in 2:
				pack_card(j)
			txt(c,word("각 상품은 현재 구매할 수 있는 회차만 표시돼요.","Tap a pack to see all rewards."),16,695,358,40,16,MUTED)

# Local presentation history only. Rewards are still granted exclusively by Bm.
const PLAN := preload("res://core/scripts/service_plan.gd")
const HISTORY := "user://meadow_store.cfg"
var history := ConfigFile.new()
var notify_pack := false
var starter_visible := false
var attend_button: Button
var vip_button: Button
var starter_button: Button

func record_benefit(key: String,n: int) -> void:
	if not Bm.vip_on():
		return
	var id := GameState.player_id
	var today := Bm.today()
	if history.get_value(id,"date","")!=today:
		history.set_value(id,"date",today)
		for field in ["check","dice","welcome"]:
			history.set_value(id,field,0)
	history.set_value(id,key,n)
	history.save(HISTORY)

func sync_home() -> void:
	var key := "%d/%s/%s"%[PLAN.period_of(Ranks.week_id()),GameState.package_item(P.KIND_GEAR),GameState.package_item(P.KIND_CAT)]
	var id := GameState.player_id
	var previous := notify_pack
	notify_pack = Bm.iap_on() and history.get_value(id,"packs","")!=key and (GameState.package_tier(P.KIND_CAT)<=3 or GameState.package_tier(P.KIND_GEAR)<=3)
	if page==3 and notify_pack and is_visible_in_tree() and not layer.visible:
		history.set_value(id,"packs",key)
		history.save(HISTORY)
		notify_pack = false
	if previous!=notify_pack:
		if host._tabs!=null: host._tabs.queue_redraw()
		body.queue_redraw()
	if page!=0:
		return
	starter_visible = Bm.on_sale(Bm.STARTER)
	vip_button.visible = Bm.iap_on()
	vip_button.size.x = 175 if starter_visible else 358
	starter_button.visible = starter_visible
	slide = mini(slide,slide_count()-1)

const CROWN := preload("res://mobile/ui/store_art/vip-crown.png")
const CROWN_MINI := preload("res://mobile/ui/store_art/vip-small.png")
const DIE := preload("res://mobile/ui/store_art/bonus-cube.png")
const DIE_MINI := preload("res://mobile/ui/store_art/die-small.png")
const BOWLS := [preload("res://shared/assets/cats/parts/hidden_a01/Cat_Prop_Belly.png"),preload("res://shared/assets/cats/parts/hidden_a02/Cat_Prop_Belly.png"),preload("res://shared/assets/cats/parts/hidden_a03/Cat_Prop_Belly.png")]
var slide := 0
var slide_at := -1.0
var drag_start := 0.0
var days := 7

func slide_count() -> int:
	return 4 if starter_visible else 3

func turn(delta: int) -> void:
	slide = posmod(slide+delta,slide_count())
	slide_at = clock
	body.queue_redraw()

func show_offer() -> void:
	if slide<2:
		detail("pack",1-slide)
	else:
		detail("vip" if slide==2 else "starter",0)

func swipe(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start = event.position.x
		elif absf(event.position.x-drag_start)>34:
			turn(1 if event.position.x<drag_start else -1)
		else:
			show_offer()

func picture(c: Control,texture: Texture2D,center: Vector2,width: float) -> void:
	var dim := texture.get_size()*width/texture.get_width()
	c.draw_texture_rect(texture,Rect2(center-dim/2,dim),false)

func platter(c: Control,y: float,w: float,h: float,col: Color) -> void:
	c.draw_set_transform(Vector2(195,y),0,Vector2(w,h))
	c.draw_circle(Vector2.ZERO,1,col)
	c.draw_set_transform(Vector2.ZERO)

func details_text(i: int) -> String:
	var t := GameState.package_tier(KINDS[i])
	return kind_name(i)+" · "+(word("%d차","Step %d")%t if t<=3 else word("완료","Done"))

func offer_row(i: int,y: float,main: bool) -> void:
	var k: String = KINDS[i]
	var t := GameState.package_tier(k)
	var x := 57 if main else 186
	var key := P.sku_of(k,t) if t<=3 else ""
	var caption := tr("PKG_DONE")
	if key!="":
		var refund := GameState.package_next_refund(k)
		var p: Dictionary = Bm.PRODUCTS[key]
		var cards := GameState.package_next_cards(k)-refund
		txt(body,word("카드 %d장","%d cards")%cards,x,y,133,32,18)
		var xx := 178 if main else 189
		var yy := y if main else y+31
		icon(body,"can",Rect2(xx,yy+5,22,22))
		txt(body,str(p.cans+refund*GameState.PKG_REFUND_CANS),xx+23,yy,42,32,18)
		icon(body,"coin",Rect2(xx+66,yy+5,22,22))
		txt(body,Kit.commas(p.gold),xx+89,yy,72,32,18,INK,true)
		caption = Bm.price_text(key)+word("    구성 보기 ›","    Details ›")
	else:
		txt(body,tr("PKG_DONE"),x,y,155,34,16,MUTED)
	face(body,Rect2(34,y+(33 if main else 84),322,54),caption,YELLOW if key!="" else ICE,20)

func arrow_x(i: int) -> float:
	# Clear the floating web test tools on compact screens.
	var edge := 59.0 if OS.has_feature("web") and content_h<740 else 41.0
	return edge if i==0 else 390-edge

func hero_center() -> float:
	return (hero_top+hero_floor)*0.5

func home() -> void:
	var c := body
	if not Bm.iap_on():
		txt(c,word("상품 준비 중","Coming soon"),16,320,358,54,22)
		return
	var i := 1-slide
	var id := GameState.package_item(KINDS[i]) if i>=0 else ""
	var title := who(i,id) if i>=0 else (word("VIP 30일 이용권","VIP 30 days") if slide==2 else tr("BM_STARTER"))
	var mid := Vector2(195,hero_center())
	var span := clampf(hero_floor-hero_top,54,226)
	var center := mid + Vector2(0,1.5*sin(clock*2)+5*maxf(0,1-(clock-slide_at)*5))
	for n in 16:
		var a := n*TAU/16+clock*0.07
		var ray := minf(238,span*1.12)
		var points := PackedVector2Array([mid])
		for sector in 7:
			var dir := Vector2.RIGHT.rotated(a+0.20*sector/6)
			var limit := minf(ray,(mid.y-171)/maxf(0.01,-dir.y))
			points.append(mid+dir*limit)
		var clear := Color("fff7a000")
		c.draw_polygon(points,PackedColorArray([Color("fff7a07f"),clear,clear,clear,clear,clear,clear,clear]))
	for n in 8:
		txt(c,title,45+2*cos(n*PI/4),maxf(172,hero_top-42)+2*sin(n*PI/4),300,42,27)
	txt(c,title,45,maxf(172,hero_top-42),300,42,27,WHITE)
	for j in 2:
		var arrow := Rect2(arrow_x(j)-21,mid.y-21,42,42)
		browse_arrow(c,arrow,j==1,held(c,arrow))
	for j in 3:
		spark(c,mid+[Vector2(-125,-40),Vector2(121,-55),Vector2(118,56)][j],9+2*sin(clock*3+j))
	var base := hero_floor+3
	platter(c,base,108,20,INK)
	platter(c,base,105,17,Color("ffb337"))
	platter(c,base-7,108,18,INK)
	platter(c,base-7,105,15,Color("fff8dd"))
	platter(c,base-7,69,10,Color("eabd77"))
	# Match the cat's visual weight, allowing for wider wings and transparent padding.
	var cat_size := minf(212,span*1.04)
	var focus := center+Vector2(0,cat_size*0.055)
	if i>=0:
		var side := cat_size if i==1 else cat_size*0.84
		if i==1:
			focus = center
		art(c,i,id,Rect2(focus-Vector2.ONE*side/2,Vector2.ONE*side),clampi((4 if GameState.package_tier(KINDS[i])>3 else GameState.package_next_grade(KINDS[i]))-1,1,3))
	elif slide==2:
		picture(c,CROWN,focus+Vector2(0,4),cat_size*0.79*1.25)
	else:
		var side := cat_size*0.75
		icon(c,"sky_prize",Rect2(focus-Vector2.ONE*side/2,Vector2.ONE*side))
	for j in slide_count():
		box(c,Rect2(195+26*(j-(slide_count()-1)*0.5)-(11 if j==slide else 5),offer_top-20,22 if j==slide else 10,11),YELLOW if j==slide else WHITE,6,2)
	card(c,Rect2(16,offer_top,358,offer_h))
	var line := offer_top+9+(offer_h-145)*0.25
	var action_y := offer_top+offer_h-69
	if i>=0:
		txt(c,details_text(i),34,line,203,36,19,INK,true)
		chip(c,time_left(),Rect2(245,line+5,112,28),SUN)
		offer_row(i,action_y-33,true)
	else:
		var vip := slide==2
		var key := Bm.vip_sku() if vip else Bm.STARTER
		txt(c,title,34,line,190,34,19,INK,true)
		chip(c,(word("이용 중","Active") if Bm.vip_active() else word("자동 결제 없음","No renewal")) if vip else word("%d일 남음","%dd left")%Bm.starter_days_left(),Rect2(237,line+3,119,28),LILAC)
		txt(c,word("매일 출석 시 최대 %d캔","Up to %d cans")%Bm.vip_total_cans() if vip else bonus(key,0),33,(line+action_y-30)*0.5+16,324,30,18)
		face(c,Rect2(34,action_y,322,54),("" if vip and Bm.vip_active() else Bm.price_text(key))+word("  구성 보기 ›","  Details ›"),YELLOW)
	var offset := 0 if starter_visible else 91
	var vip_y := face(c,Rect2(16,shortcuts_y,175 if starter_visible else 358,54),"",WHITE)
	picture(c,CROWN_MINI,Vector2(59+offset,shortcuts_y+25+vip_y),35)
	txt(c,word("VIP 30일권","VIP 30 days"),78+offset,shortcuts_y+2+vip_y,106,44,17)
	if starter_visible:
		var pack_y := face(c,Rect2(199,shortcuts_y,175,54),"",WHITE)
		icon(c,"sky_prize",Rect2(230,shortcuts_y+6+pack_y,40,40))
		txt(c,tr("BM_STARTER"),274,shortcuts_y+2+pack_y,90,44,17)

func pack_card(i: int) -> void:
	var y := 224+238*i
	var k: String = KINDS[i]
	var id := GameState.package_item(k)
	card(body,Rect2(16,y,358,228))
	txt(body,who(i,id),34,y+9,195,40,21,INK,true)
	chip(body,details_text(i),Rect2(233,y+17,122,29),SUN if not i else LILAC)
	art(body,i,id,Rect2(68,y+44,110,110) if i else Rect2(72,y+54,102,90),clampi((4 if GameState.package_tier(k)>3 else GameState.package_next_grade(k))-1,1,3))
	offer_row(i,y+68,false)



func bonus(key: String,refund: int) -> String:
	var p: Dictionary = Bm.PRODUCTS[key]
	var text := word("캔 %d개 + 골드 %s","%d cans + %s gold")%[p.cans,Kit.commas(p.gold)]
	if refund>0:
		text += word(" · 초과분 +%d캔"," · +%d excess cans")%(refund*GameState.PKG_REFUND_CANS)
	return text

func cans() -> void:
	var c := body
	if host.wallet_pending() and not from_energy:
		face(c,Rect2(16,174,150,42),word("〈 돌아가기","Back"),WHITE,16)
	elif from_energy:
		face(c,Rect2(16,174,150,42),word("〈 행동력 충전","Back to energy"),WHITE,16)
	else:
		txt(c,word("캔 충전","Cans"),16,171,140,40,21,INK,true)
	if Bm.PACKS.any(func(k): return Bm.is_first_buy(k)):
		chip(c,word("상품별 첫 구매 기본 캔 2배","First purchase · 2× base"),Rect2(193,177,178,29),RED)
	for j in Bm.PACKS.size():
		var key: String = Bm.PACKS[j]
		var p: Dictionary = Bm.PRODUCTS[key]
		var y := 218+j*97
		card(c,Rect2(16,y,358,86))
		icon(c,"shop_can_%d"%(j+1),Rect2(26,y+13,58,55))
		txt(c,tr(p.name),91,y+6,89 if j in [2,4] else 145,22,17,INK,true)

		txt(c,Kit.commas(Bm.pack_cans(key))+word("개"," cans"),91,y+27,149,29,22,INK,true)
		var line := word("기본 %d","Base %d")%p.cans
		if Bm.is_first_buy(key):
			line += " × 2"
		if p.bonus:
			line += word(" + 덤 %d"," + %d bonus")%p.bonus
		txt(c,line,91,y+57,148,21,14,MUTED,true)
		face(c,Rect2(252,y+18,110,47),Bm.price_text(key),YELLOW,18)
	txt(c,word("구매 및 환불 안내  >","Purchase and refund policy >"),50,704,290,37,15,MUTED)

func gold() -> void:
	var c := body
	if host.wallet_pending():
		face(c,Rect2(16,174,150,42),word("〈 돌아가기","Back"),WHITE,16)
	else:
		txt(c,word("골드 교환","Gold exchange"),16,174,210,40,21,INK,true)
	chip(c,word("보유 캔 %d개","%d cans")%GameState.cans,Rect2(244,182,130,29),SUN)
	card(c,Rect2(16,225,358,65))
	icon(c,"coin",Rect2(34,234,42,42))
	txt(c,word("보유 골드","Gold"),86,235,112,36,19,INK,true)
	txt(c,Kit.commas(GameState.gold),203,235,156,36,19)
	for j in 2:
		var x := 16+j*184
		var n: int = Bm.EXCHANGES[j][0]
		var left := GameState.cans-n
		card(c,Rect2(x,302,174,249))
		txt(c,Kit.commas(Bm.EXCHANGES[j][1])+word("골드"," gold"),x+12,311,150,38,21,INK,true)
		icon(c,"shop_gold_%d"%(j+1),Rect2(x+39,354,96,86))
		txt(c,word("캔 %d개 부족","Need %d more")%(-left) if left<0 else word("교환 후 캔 %d개","%d cans left")%left,x+6,443,162,27,16,RED if left<0 else Color("08714c"))
		var cost_y := face(c,Rect2(x+11,475,152,54),"",YELLOW)
		icon(c,"can",Rect2(x+51,487+cost_y,25,24))
		txt(c,str(n)+word("개",""),x+76,481+cost_y,49,36,19)
	txt(c,word("교환 후에는 취소할 수 없어요.","Exchanges are final."),20,553,350,32,15,MUTED)
	face(c,Rect2(16,593,358,54),word("캔 충전하러 가기    ›","Get cans   ›"),BLUE,19)
	txt(c,word("구매 및 환불 안내  ›","Purchase and refund policy ›"),50,655,290,46,16,MUTED)

func paint_money(can: bool) -> void:
	var x := GameState.cans
	var p: Dictionary = Bm.PRODUCTS[sku] if can else {}
	var first := can and Bm.is_first_buy(sku)
	var n := Bm.pack_cans(sku) if can else int(Bm.EXCHANGES[index][0])
	var total := int(Bm.EXCHANGES[index][1]) if not can else n
	var y := 280 if can else 290
	if can:
		header(tr(p.name),word("상품별 첫 구매 · 기본 캔 2배","First purchase · 2× base") if first else word("캔 충전","Cans"))
	else:
		header(word("골드 교환","Gold exchange"),word("교환 후에는 취소할 수 없어요.","Exchanges are final."))
	rays(Rect2(19,91,316,y-145))
	icon(pop,("shop_can_" if can else "shop_gold_")+str(index+1),Rect2(115,104,124,112))
	txt(pop,word("총 %s캔 지급","%s cans total")%Kit.commas(n) if can else Kit.commas(total)+word("골드"," gold"),20,y-54,314,50,24)
	box(pop,Rect2(19,y,316,144),ICE,16)
	if can:
		line(y+3,word("기본 캔","Base"),str(p.cans))
		line(y+35,word("첫 구매 추가","First purchase"),"+"+str(p.cans if first else 0))
		line(y+67,word("보너스","Bonus"),"+"+str(p.bonus))
		line(y+99,word("구매 후 보유 캔","Balance"),"%d → %d"%[x,x+n])
		txt(pop,word("다음 구매부터는 %d캔이 지급돼요.","Next purchase gives %d cans.")%(p.cans+p.bonus) if first else word("첫 구매 혜택 사용 완료","First purchase bonus used"),18,545,318,32,15,MUTED)
	else:
		line(y+3,word("보유 캔","Owned"),str(x))
		line(y+35,word("필요한 캔","Cost"),str(n))
		line(y+67,word("부족한 캔","Missing") if x<n else word("교환 후 보유 캔","Balance"),str(absi(n-x)))
		line(y+99,word("교환 후 골드","Gold"),"%d → %d"%[GameState.gold,GameState.gold+total])
	box(pop,Rect2(19,y+156,316,106),Color("fff5bf"),16)
	var mode := GameState.GACHA_GEAR if can else GameState.GACHA_RANDOM
	var cost: int = host._gacha_price(10,mode)
	txt(pop,word("사용 예시      장비 10회 뽑기","Example · 10 gear draws") if can else word("캐릭터 10회 뽑기 · %d골드","10 cat draws · %d gold")%cost,28,y+165,298,32,18)
	var msg := word("%d캔을 쓰면 %d캔이 남아요.","Spend %d cans, keep %d.")%[cost,x+n-cost] if can else word("교환한 골드로 10회 뽑기를 %d번 할 수 있어요.","Enough for %d sets of 10 draws.")%(total/maxi(1,cost))
	if host._gacha_bulk_n(mode)<10:
		msg = word("남은 카드에 따라 뽑기 횟수가 제한돼요.","Remaining cards limit draw count.")
	txt(pop,msg,24,y+202,306,24,15,MUTED)
	txt(pop,word("뽑기는 별도로 진행해요.","Draws are separate."),24,y+225,306,24,15,MUTED)



func snapshot() -> Array:
	if state=="gold":
		return [GameState.cans,index,GameState.gold]
	if sku=="":
		return []
	var data := [sku,Bm.price_text(sku),Bm.on_sale(sku),GameState.cans]
	if state=="pack":
		data.append(GameState.package_item(KINDS[index]))
		data.append(GameState.package_steps(KINDS[index]))
	if state=="can":
		data.append(Bm.pack_cans(sku))
	return data

func detail(which: String,i: int) -> void:
	if busy:
		return
	state = which
	index = i
	message = ""
	sku = ""
	match state:
		"vip": sku = Bm.vip_sku()
		"starter":
			if not Bm.on_sale(Bm.STARTER):
				dismiss()
				state = ""
				return
			sku = Bm.STARTER
		"pack":
			var k: String = KINDS[index]
			if GameState.package_tier(k)<=3:
				sku = P.sku_of(k,GameState.package_tier(k))
		"can": sku = Bm.PACKS[index]
	quote = snapshot()
	layout()

func layout() -> void:
	var h: float = {"guide":666,"vip":609,"pack":646,"can":668,"gold":650,"starter":552,"attend":702,"policy":472,"success":486}.get(state,500)
	if state=="pack" and GameState.package_next_refund(KINDS[index])>0: h += 26
	reset(pop)
	pop.size = Vector2(354,h)
	var top := inset+87
	var room := size.y-top-safe_bottom-12
	var ratio := minf(1,room/h)
	pop.scale = scale*ratio
	pop.position = Vector2(195-177*ratio,top+(room-h*ratio)*0.5)*scale
	close_key(pop,dismiss)
	var single := state=="policy" or (state=="success" and item=="")
	if state=="guide":
		button(pop,Rect2(19,589,316,54),detail.bind("pack",index),word("상품으로 돌아가기","Back"))
	else:
		if not single:
			button(pop,cancel_rect(h),dismiss,word("닫기","Close"))
		button(pop,buy_rect(h,single),activate,action_name())
	if state=="pack":
		button(pop,Rect2(19,h-141,316,44),guide,word("성장 모습과 가격","Growth and prices"))
	if state=="vip":
		var track := Control.new()
		track.position = Vector2(23,269)
		track.size = Vector2(305,44)
		track.gui_input.connect(estimate)
		pop.add_child(track)
	if state=="attend" and not Bm.vip_on() and Bm.iap_on():
		button(pop,Rect2(19,320,316,53),open_vip,"VIP")
	layer.show()
	host._raise(layer)
	host._sync_hud()
	opened = clock
	pop.queue_redraw()

func dismiss() -> void:
	if busy or roll>0:
		return
	state = ""
	if layer.visible:
		host._user_hud.finish_reward()
	layer.hide()
	sync_home()
	host._sync_hud()
	body.queue_redraw()

func open_vip() -> void:
	if busy or roll>0:
		return
	dismiss()
	host._lobby_goto(host.TAB_SHOP,false)
	detail("vip",0)

func attend() -> void:
	if layer.visible or not Bm.attend_on():
		return
	got = 0
	roll = 0
	var r := Bm.attend_check()
	detail("attend",0)
	refresh_game()
	if not r.is_empty():
		Sfx.play("record")
		var count := int(r.cans)+(int(Bm.ATTEND_BONUS.cans) if r.bonus else 0)
		record_benefit("check",count)
		fly(day_rect(int(r.day)-1).get_center(),Vector2i(count,0))

func refresh_game() -> void:
	sync_attendance()
	host._refresh_currency()
	host._tabs.queue_redraw()
	body.queue_redraw()
	pop.queue_redraw()

func action_name() -> String:
	if busy:
		return word("처리 중","Processing")
	match state:
		"attend":
			if roll>0:
				return tr("ATTEND_DICE_ROLLING")
			if not Bm.dice_left():
				return tr("ATTEND_DICE_DONE")
			return word("굴리기","Roll") if Bm.vip_on() else word("광고 보고 굴리기","Watch ad & roll")
		"gold":
			var n: int = Bm.EXCHANGES[index][0]
			return word("캔 상점 보기","Get cans") if GameState.cans<n else word("캔 %d개로 교환","Trade %d cans")%n
		"policy": return tr("UI_CONFIRM")
		"success":
			if item!="":
				return word("장비 상세 보기","Gear details") if index==0 else word("고양이 상세 보기","Cat details")
			return tr("UI_CONFIRM")
	if sku=="" or not Bm.on_sale(sku):
		return word("이용 중","Active") if state=="vip" else word("구매 완료","Complete")
	return Bm.price_text(sku)+word(" 구매"," Buy")

func cancel_rect(h: float) -> Rect2:
	return Rect2(19,h-78,128 if state=="pack" else 140,54)

func buy_rect(h: float,single: bool) -> Rect2:
	var x := 19 if single else (157 if state=="pack" else 169)
	return Rect2(x,h-78,335-x,54)

func activate() -> void:
	if busy or Bm.busy or roll>0 or not layer.visible or clock-opened<0.27:
		return
	if state=="policy":
		dismiss()
		return
	if state=="success":
		dismiss()
		if item!="":
			host._lobby_goto(host.TAB_ITEMS if index==0 else host.TAB_CHARS,false)
			if index==0:
				host._wpn.book.call_deferred("open_item",item)
			elif host._book!=null:
				host._book.call_deferred("open_cat",item)
		return
	if state=="attend":
		if not Bm.dice_left():
			return
		busy = true
		pop.queue_redraw()
		var n := await Bm.claim_dice()
		if not is_inside_tree():
			return
		busy = false
		if n<=0:
			message = Bm.fail_text(true)
		else:
			record_benefit("dice",n)
			show_roll(n)
		refresh_game()
		return
	if state=="gold" and GameState.cans<int(Bm.EXCHANGES[index][0]):
		dismiss()
		change(1)
		return
	if quote!=snapshot():
		detail(state,index)
		message = word("상품 정보를 다시 확인해 주세요.","Review the updated offer.")
		pop.queue_redraw()
		return
	if state!="gold" and (sku=="" or not Bm.on_sale(sku) or Bm.price_text(sku)==""):
		return
	busy = true
	pop.queue_redraw()
	item = ""
	reward = ""
	var before := Vector2i(GameState.cans,GameState.gold)
	var ok := false
	if state=="gold":
		ok = Bm.exchange(index)>0
	else:
		Bm.last_package = {}
		ok = await Bm.buy(sku)
	if not is_inside_tree():
		return
	busy = false
	if not ok:
		message = Bm.fail_text(false) if state!="gold" else tr("SHOP_NO_CANS")
		pop.queue_redraw()
		return
	gain = Vector2i(GameState.cans,GameState.gold)-before
	if state=="pack" and not Bm.last_package.is_empty():
		var data := Bm.last_package
		item = str(data.id)
		reward = who(index,item)+word(" 카드 %d장"," ×%d")%data.cards
		host._wpn.refresh()
		host._refresh_tiles()
	elif state=="vip":
		record_benefit("welcome",gain.x)
		reward = tr("BM_VIP_THANKS")
	elif state=="starter":
		reward = tr("BM_STARTER_GOT")
	else:
		reward = word("골드 교환 완료","Gold exchanged") if state=="gold" else tr(Bm.PRODUCTS[sku].name)
	state = "success"
	message = ""
	Sfx.play("record")
	refresh_game()
	layout()
	fly(Vector2(177,165),gain)

func fly(p: Vector2,delta: Vector2i) -> void:
	var hud: CanvasLayer = host._user_hud
	var origin := hud.get_final_transform().affine_inverse()*pop.get_global_transform_with_canvas()*p
	host._user_hud.celebrate(origin,delta.y,delta.x)

func header(s: String,sub: String) -> void:
	txt(pop,s,49,16,256,38,23)
	txt(pop,sub,18,57,318,26,16,MUTED)

func stage(k: String,violet:=false,at:=Vector2(177,166)) -> void:
	box(pop,Rect2(at-Vector2(158,73),Vector2(316,146)),LILAC if violet else SUN,19)
	for i in 15:
		var a := TAU*i/15
		pop.draw_colored_polygon(PackedVector2Array([at,at+Vector2.RIGHT.rotated(a)*73,at+Vector2.RIGHT.rotated(a+0.20)*73]),Color(1,1,1,0.65))
	if k!="":
		icon(pop,k,Rect2(at-Vector2(73,60),Vector2(146,120)))
		if k.begins_with("shop_") or k=="art_dice":
			spark(pop,at+Vector2(-73,-28),10)
			spark(pop,at+Vector2(70,9),8)

func line(y: float,l: String,v: String) -> void:
	txt(pop,l,31,y,145,36,17,INK,true)
	txt(pop,v,178,y,144,36,18,INK if state!="success" else Color("0757ac"))

func paint_pop() -> void:
	var h := pop.size.y
	box(pop,Rect2(Vector2.ZERO,pop.size),WHITE,28,3,Color("bfe6ff"))
	match state:
		"attend": paint_attend()
		"vip": paint_vip()
		"pack": paint_pack()
		"can","gold": paint_money(state=="can")
		"guide":
			paint_guide()
			return
		"starter": paint_starter()
		"policy":
			header(word("구매 및 환불 안내","Purchase policy"),"")
			var lines := Kit.wrap_lines(tr("BM_REFUND"),17,true,496,16)
			for j in lines.size():
				txt(pop,lines[j],27,80+j*19,300,20,17,INK,true)
		"success":
			header(word("보상 획득!","Rewards received!"),"")
			stage("" if item!="" else ("shop_gold_1" if gain.x<0 else "sky_prize"))
			if item!="":
				art(pop,index,item,Rect2(104,101,146,128),P.step_of(sku))
			txt(pop,reward,19,249,316,45,23)
			box(pop,Rect2(18,302,318,81),ICE,16)
			line(305,word("캔","Cans"),("+" if gain.x>=0 else "")+Kit.commas(gain.x))
			if gain.y!=0:
				line(341,word("골드","Gold"),"+"+Kit.commas(gain.y))
			else:
				line(341,word("보유 캔","Balance"),Kit.commas(GameState.cans))
	if message!="":
		box(pop,Rect2(15,h-129,324,40),WHITE,10)
		txt(pop,message,20,h-128,314,38,16,RED)
	var single := state=="policy" or (state=="success" and item=="")
	if not single:
		face(pop,cancel_rect(h),word("닫기","Close"),WHITE,19)
	var off := busy or (state=="attend" and (roll>0 or not Bm.dice_left())) or (state in ["vip","pack","can","starter"] and (sku=="" or not Bm.on_sale(sku)))
	face(pop,buy_rect(h,single),action_name(),Color("cedbea") if off else YELLOW,19)

func rays(r: Rect2,violet:=false) -> void:
	box(pop,r,Color("f5edff") if violet else Color("fffbdd"),18)
	var mid := r.get_center()
	for i in 16:
		var points := PackedVector2Array([mid])
		for j in 9:
			var dir := Vector2.RIGHT.rotated((i+j/16.0)*TAU/16)
			var extent := r.size/2
			var v := dir/maxf(absf(dir.x)/extent.x,absf(dir.y)/extent.y)
			var edge := v.abs()-(extent-Vector2(18,18))
			if minf(edge.x,edge.y)>0:
				v = (extent-Vector2(18,18)+edge.normalized()*18)*v.sign()
			points.append(mid+v)
		pop.draw_colored_polygon(points,Color("e5d1ff") if violet else Color("fff1ac"))
	for i in 3:
		spark(pop,mid+[Vector2(-107,-22),Vector2(71,-46),Vector2(98,14)][i],10+2*sin(3*clock+i))

func tile(x: float,y: float,w: float,title: String,value: String,key:="",bg:=WHITE) -> void:
	box(pop,Rect2(x,y,w,68),bg,13)
	txt(pop,title,x+3,y+5,w-6,26,14,MUTED)
	if key!="":
		var left := x+(w-minf(w-8,24+value.length()*11))/2
		icon(pop,key,Rect2(left,y+36,22,22))
		txt(pop,value,left+23,y+29,x+w-left-25,33,18,INK,true)
	else:
		txt(pop,value,x+4,y+29,w-8,33,18,PURPLE)

func paint_pack() -> void:
	var k: String = KINDS[index]
	var id := GameState.package_item(k)
	var t := GameState.package_tier(k)
	header(who(index,id)+word(" 패키지"," pack"),time_left())
	rays(Rect2(19,91,316,178),index==1)
	var grade := clampi(GameState.package_next_grade(k),2,4) if t<=3 else 4
	art(pop,index,id,Rect2(96,86,162,160) if index==1 else Rect2(106,99,142,134),grade-1)
	txt(pop,word("%d단계 성장 예시","Stage %d preview")%grade,22,233,310,29,15,MUTED)
	var y := pop.size.y-197
	if t<=3 and sku==P.sku_of(k,t) and (GameState.package_next_refund(k)<=0 or pop.size.y>646):
		var p: Dictionary = Bm.PRODUCTS[sku]
		var have := int(GameState.package_cards(k,id)[0])
		var refund := GameState.package_next_refund(k)
		var count := GameState.package_next_cards(k)-refund
		box(pop,Rect2(19,281,316,y-288),Color("fff5bf"),17,2)
		txt(pop,word("이번에 받는 보상","You'll receive"),32,290,203,35,20,INK,true)
		chip(pop,word("%d차 상품","Step %d")%t,Rect2(251,296,69,27),RED)
		tile(32,335,92,word("카드","Cards"),word("%d장","%d")%count)
		tile(130,335,92,word("캔","Cans"),word("%d개","%d")%(p.cans+refund*GameState.PKG_REFUND_CANS),"can")
		tile(228,335,92,word("골드","Gold"),Kit.commas(p.gold),"coin")
		txt(pop,word("보유 카드   %d장 → %d장","Cards   %d → %d")%[have,have+count],22,403,310,30,15,MUTED)
		if refund:
			txt(pop,word("기본 캔 %d개 + 초과 카드 교환분 %d개","Base %d + %d cans from excess cards")%[p.cans,refund*GameState.PKG_REFUND_CANS],23,430,308,27,15,MUTED)
		txt(pop,word("%d차 구매 후 %d차 상품이 열려요.","Step %d unlocks step %d.")%[t,t+1] if t<3 else word("마지막 회차 상품이에요.","Final step."),20,y,314,25,16,MUTED)
		txt(pop,word("성장은 도감에서 직접 진행해요.","Upgrade in your collection."),20,y+23,314,25,15,PURPLE)
	else:
		txt(pop,tr("PKG_DONE") if t>3 else word("상품이 변경되었어요.","Offer updated."),20,320,314,68,20)
	face(pop,Rect2(19,y+56,316,44),word("성장 모습과 회차별 가격 보기                 ›","Growth and step prices    ›"),ICE,16)

func guide() -> void:
	if busy or state!="pack": return
	state = "guide"
	layout()

func paint_guide() -> void:
	var k: String = KINDS[index]
	var id := GameState.package_item(k)
	header(who(index,id)+word(" 성장 모습"," growth"),word("모습만 미리 볼 수 있어요","Preview only"))
	box(pop,Rect2(19,91,316,164),Color("f7efff"),17)
	box(pop,Rect2(19,321,316,200),Color("eff6ff"),17)
	for row in GameState.package_steps(k):
		var n := int(row.n)
		var x := 73+102*(n-1)
		art(pop,index,id,Rect2(x-55,98,110,110) if index else Rect2(x-47,110,94,90),n)
		txt(pop,word("%d단계","Stage %d")%(n+1),x-43,209,86,32,17)
		if n<3: txt(pop,"›",x+41,142,20,40,18,MUTED)
		var key := P.sku_of(k,n)
		var p: Dictionary = Bm.PRODUCTS[key]
		var y := 326+66*(n-1)
		var desc: String = {"done":word("구매 완료","Bought"),"have":word("보유 달성","Reached"),"next":word("이후 상품","Later"),"now":word("현재 상품","Current")}[row.state]
		txt(pop,word("%d차","%d")%n,30,y,40,32,17,INK,true)
		txt(pop,desc,71,y,140,32,17,PURPLE if row.state=="now" else INK,true)
		txt(pop,Bm.price_text(key),220,y,105,32,17)
		var info := word("캔 %d개 · %s골드 · ","%d cans · %s gold · ")%[p.cans,Kit.commas(p.gold)]
		info += word("누적 %d장까지","to %d cards")%P.cards_total(n) if index else word("카드 %d장","%d cards")%P.cards_at(n)
		txt(pop,info,30,y+29,296,26,14,MUTED,true)
		if n<3: pop.draw_line(Vector2(30,y+62),Vector2(322,y+62),Color("bfdbff"))
	txt(pop,word("카드를 모으면 도감에서 골드를 사용해","Collect cards and spend gold"),20,263,314,23,15,MUTED)
	txt(pop,word("직접 성장시킬 수 있어요.","in your collection to upgrade."),20,285,314,23,15,MUTED)
	txt(pop,word("목표를 달성한 회차는 건너뛰고","Reached goals are skipped.") if index else word("장비는 순서대로 구매하며","Buy gear steps in order."),20,529,314,24,15,MUTED)
	txt(pop,word("모자란 카드만 지급돼요.","Only missing cards are granted.") if index else word("초과 카드 1장당 %d캔을 받아요.","%d can per excess card.")%GameState.PKG_REFUND_CANS,20,552,314,24,15,MUTED)
	face(pop,Rect2(19,589,316,54),word("상품으로 돌아가기","Back to offer"),BLUE)


func estimate(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		days = clampi(roundi((event.position.x-12)*Bm.VIP_DAYS/276.0)+1,1,Bm.VIP_DAYS+1)
		pop.queue_redraw()

func paint_vip() -> void:
	var first := sku==Bm.VIP_FIRST and not Bm.vip_active()
	var sub := word("자동 결제 없음","No auto-renewal")
	if Bm.vip_active():
		sub += word(" · %d일 남음"," · %dd left")%Bm.vip_days_left()
	elif first:
		sub = word("첫 결제 50% 할인 · ","First purchase 50% off · ")+sub
	header(word("VIP 30일 이용권","VIP · 30 days"),sub)
	box(pop,Rect2(19,94,316,124),Color("eee7ff"),16)
	picture(pop,CROWN,Vector2(108,155+2.5*sin(clock*2.5)),127)
	spark(pop,Vector2(62,134),7+sin(clock*3))
	spark(pop,Vector2(154,126),9+2*sin(clock*3))
	var base := int(Bm.PRODUCTS[sku].cans)
	txt(pop,word("즉시 %d캔","%d cans now")%base,183,115,144,29,19,INK,true)
	txt(pop,word("출석일마다 %d캔","%d cans daily")%Bm.VIP_DAILY_CANS,183,142,144,29,19,INK,true)
	txt(pop,word("구매일 포함 최대 %d일","Up to %d days")%(Bm.VIP_DAYS+1),183,171,144,24,14,MUTED,true)
	box(pop,Rect2(19,230,316,111),Color("fff5bf"),16)
	txt(pop,word("출석 %d일 기준","%d check-ins")%days,32,240,133,32,18,INK,true)
	txt(pop,word("총 %d캔","%d cans total")%(base+days*Bm.VIP_DAILY_CANS),185,237,142,37,23,PURPLE)
	var w := 276.0*(days-1)/Bm.VIP_DAYS
	box(pop,Rect2(31,287,284,8),Color("e2e6ef"),4)
	box(pop,Rect2(31,287,w+4,8),PURPLE,4)
	pop.draw_circle(Vector2(35+w,291),8,PURPLE)
	txt(pop,word("매일 출석하면 최대 %d캔을 받아요.","Up to %d cans with daily check-ins.")%Bm.vip_total_cans(),25,305,304,25,14,MUTED)
	var top := [word("판당 골드 · 레벨업","Match & level"),word("행동력 충전","Energy refill"),word("보너스 주사위","Bonus dice"),word("프로필","Profile")]
	var bottom := [word("보상 2배","2× rewards"),word("속도 10배","10× speed"),word("광고 없이","No ads"),word("VIP 테두리","VIP frame")]
	for j in 4:
		var x := 19+162*(j%2)
		var y := 353+66*(j/2)
		box(pop,Rect2(x,y,154,58),ICE,13)
		if j==2: picture(pop,DIE_MINI,Vector2(x+22,y+29),32)
		else: icon(pop,["coin","art_energy","","art_crown"][j],Rect2(x+5,y+12,34,34))
		txt(pop,top[j],x+43,y+6,107,22,14,MUTED,true)
		txt(pop,bottom[j],x+43,y+25,107,25,16,INK,true)
	if first:
		txt(pop,word("정상가 ","Regular ")+Bm.price_text(Bm.VIP),24,485,127,32,15,MUTED,true)
		pop.draw_line(Vector2(65,502),Vector2(118,502),MUTED,1.5)
		txt(pop,word("첫 결제 ","First ")+Bm.price_text(sku),166,484,160,33,18,RED)
	else:
		txt(pop,sub,21,484,312,33,16,MUTED)

func paint_starter() -> void:
	var p: Dictionary = Bm.PRODUCTS[Bm.STARTER]
	header(tr("BM_STARTER"),word("%d일 남음 · 계정당 1회 구매","%dd left · Once per account")%Bm.starter_days_left())
	rays(Rect2(19,92,316,132))
	for j in 3:
		picture(pop,BOWLS[j],Vector2(92+85*j,158),90)
	txt(pop,word("라면 세트의 그릇 3종 미리보기","Ramen set · three bowls"),19,230,316,30,15,MUTED)
	tile(19,268,155,word("캔","Cans"),word("%d개","%d")%p.cans,"can",ICE)
	tile(180,268,155,word("골드","Gold"),Kit.commas(p.gold),"coin",ICE)
	box(pop,Rect2(19,348,316,105),Color("fff5bf"),16)
	txt(pop,word("꾸미기 파츠 · 라면 세트","Cosmetics · Ramen set"),22,357,310,34,19)
	if GameState.MYCAT_HIDDEN:
		txt(pop,word("현재 꾸미기 메뉴가 닫혀 있어","Customization is unavailable."),23,395,308,22,15,MUTED)
		txt(pop,word("지금은 파츠를 착용할 수 없어요.","Parts cannot be equipped yet."),23,416,308,22,15,MUTED)

# The reward is already credited by Bm.claim_dice. Only defer its display.
func show_roll(n: int) -> void:
	got = n
	last_flip = -1
	message = ""
	roll = 0.0 if Motion._skip() else 1.12
	if roll>0:
		host._user_hud.pre_hold(0,n)
	else:
		layout()
	pop.queue_redraw()

func dice() -> void:
	rays(Rect2(19,423,316,149))
	if got<=0:
		var drift := -2*sin(clock*2.6)
		pop.draw_set_transform(Vector2(177,552),0,Vector2(51+drift,8))
		pop.draw_circle(Vector2.ZERO,1,Color("bb661d38"))
		pop.draw_set_transform(Vector2.ZERO)
		picture(pop,DIE,Vector2(177,493+drift),129)
		return
	var t := 1.12-maxf(roll,0)
	var k := clampf((t-0.12)/0.68,0,1)
	var lift := sin(PI*k)
	var prep := sin(PI*clampf(t/0.14,0,1))
	var bounce := sin(PI*clampf((t-0.8)/0.21,0,1))
	var hit := sin(PI*clampf((t-0.76)/0.14,0,1))
	var remaining := pow(1-k,2.15)
	var spin := Basis(Vector3.BACK,-0.09*remaining+0.12*lift+0.055*bounce) * \
		Basis(Vector3.RIGHT,(0.32-TAU)*remaining) * \
		Basis(Vector3.UP,(TAU-0.44)*remaining+0.12*lift)
	var center := Vector2(177,499-26*lift-7*bounce+5*prep+3*hit)
	var radius := 45-10*lift
	var squash := Vector2(1+0.06*prep+0.05*hit,1-0.11*prep-0.085*hit)
	pop.draw_set_transform(Vector2(177,552),0,Vector2(49-21*lift,8))
	pop.draw_circle(Vector2.ZERO,1,Color("bb661d38"))
	# Local right and down axes on each face of the orthographic cube.
	var normals := [Vector3.BACK,Vector3.RIGHT,Vector3.UP,Vector3.FORWARD,Vector3.LEFT,Vector3.DOWN]
	var rights := [Vector3.RIGHT,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.RIGHT]
	var order := [0,1,2,3,4,5]
	order.sort_custom(func(a,b): return (spin*normals[a]).z < (spin*normals[b]).z)
	for i in order:
		var normal: Vector3 = spin*normals[i]
		if normal.z<0.015:
			continue
		var right: Vector3 = spin*rights[i]
		var down := normal.cross(right)
		pop.draw_set_transform_matrix(Transform2D(Vector2(right.x,right.y)*squash*radius/50,
			Vector2(down.x,down.y)*squash*radius/50,center+Vector2(normal.x,normal.y)*squash*radius))
		die_face(i,t>=0.69)
	pop.draw_set_transform(Vector2.ZERO)
	if hit>0.05:
		for side in [-1,1]:
			spark(pop,center+Vector2(side*(53+11*hit),27),8*hit)

func die_face(i: int,reveal: bool) -> void:
	var color := Color(["fffdf0","ff4957","ffe043","30d3ef","ffbf2f","fff7da"][i])
	box(pop,Rect2(-51,-51,102,102),color,11,5)
	box(pop,Rect2(-43,-44,86,6),Color("ffffff8c"),3)
	if i==0:
		UI.label(pop,str(got) if reveal else "?",Rect2(-44,-44,88,88),75,Color("6740bd") if reveal else INK)
	elif i in [2,4]:
		var brown := Color("a04c20")
		pop.draw_circle(Vector2(0,12),18,brown,true,-1,true)
		for side in [-1,1]:
			pop.draw_circle(Vector2(side*24,-5),7.5,brown,true,-1,true)
			pop.draw_circle(Vector2(side*9,-22),8.5,brown,true,-1,true)
	else:
		for j in range(-1,2):
			pop.draw_circle(Vector2(22*j,-22*j),9.75,Color("d68c33") if i==5 else Color("fff9cc"),true,-1,true)


func day_rect(i: int) -> Rect2:
	return Rect2(18+(i%4)*81,94+(i/4)*109,156 if i==6 else 75,102)

func paint_attend() -> void:
	var today := Bm.attend_streak()
	var streak := word("연속 출석 %d일째","Day %d")%today
	if today<7:
		streak += word(" · %d일 더 오면 7일 선물!"," · Bonus in %dd")%(7-today)
	header(word("출석체크","Daily check-in"),streak)
	for i in 7:
		var r := day_rect(i)
		var x := r.position.x
		var y := r.position.y
		var w := r.size.x
		box(pop,r,SUN if i+1==today else (LILAC if i==6 else ICE),15,2)
		txt(pop,word("%d일","Day %d")%(i+1),x,y+5,w,24,17)
		icon(pop,"gift" if i==6 else "can",Rect2(x+w/2-19,y+32,38,38))
		var sub := word("캔 %d","%d can" if Bm.attend_cans()==1 else "%d cans")%Bm.attend_cans()
		if i==6:
			sub = word("캔 %d · 행동력 %d","%d cans · %d energy")%[Bm.attend_cans()+Bm.ATTEND_BONUS.cans,Bm.ATTEND_BONUS.energy]
		if i<today:
			sub = word("받음","Claimed") if i!=6 else "✓ "+sub
		txt(pop,sub,x+3,y+73,w-6,26,16)
	card(pop,Rect2(19,320,316,53))
	icon(pop,"art_crown",Rect2(69,327,36,35))
	txt(pop,word("VIP 출석 캔 10배","VIP · 10× check-in cans")+("  >" if not Bm.vip_on() and Bm.iap_on() else ""),107,323,190,41,19)
	txt(pop,word("보너스 주사위","Bonus dice"),18,377,318,39,22)
	dice()
	var hint := word("하루 한 번 · 캔 %d~%d개","Once daily · %d–%d cans")%[Bm.DICE_MIN,Bm.dice_max()]
	if got>0 and roll<=0:
		hint = tr("BM_GOT_CANS").format({"n":got})
	txt(pop,hint,18,579,318,27,17,MUTED)



