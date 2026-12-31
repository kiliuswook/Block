extends "res://mobile/ui/meadow_collection.gd"
## Portrait gear collection. The panel owns game state, replay and navigation.
const W := preload("res://core/scripts/weapons.gd")
var panel
var wallet_host
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var tiles := {}
var filters: Array[Button] = []
var filter := 0
var owned := 0
var equipped := ""
var pop := Control.new()
var clip: SubViewportContainer
var zoom := false
var fitting := false
var fitting_pose := preload("res://core/scripts/gear_pose.gd").new()
var action: Button
var equip: Button
var try_on: Button
var enlarge: Button
var stage_buttons: Array[Button] = []
var hero_btn: Button

const Replay := preload("res://core/scripts/gear_clip.gd")
const Practice := preload("res://mobile/ui/gear_practice.gd")
var showcase := Replay.new()
var other := Replay.new()
var practice := Practice.new()
var featured := ""
var page := "detail"
var baseline := 1
var viewport_px: Vector2
var margins: Vector2
var controls: Array[Button] = []
var down := {}
var prev_time := ""
var shelf := 450.0
var demo_h := 164.0
var practice_layer := CanvasLayer.new()

func setup(owner_panel, view: Vector2, safe: Vector2, bottom: float) -> void:
	panel = owner_panel
	viewport_px = view
	margins = safe
	inset_shadow = true
	ko = TranslationServer.get_locale().begins_with("ko")
	scale = Vector2.ONE * view.x / 390.0
	size = view / scale
	inset = safe.x / scale.y
	shelf = clampf(bottom/scale.y-inset-314,343,450)
	demo_h = shelf-286
	add_child(showcase)
	showcase.position = Vector2(28,156+inset)
	showcase.size = Vector2(334,demo_h)
	if gallery:
		setup_gallery(bottom/scale.y-inset)
	else:
		button(self,Rect2(24,95+inset,47,50),cycle.bind(-1),"‹")
		button(self,Rect2(319,95+inset,47,50),cycle.bind(1),"›")
		button(self,Rect2(26,shelf-79+inset,164,53),hero_action,tr("WPN_INFO_TITLE"))
		button(self,Rect2(198,shelf-79+inset,164,53),start_trial,word("체험하기","Practice"))
	for i in 3:
		var area := Rect2(15+120*i,card_y+gap+91+inset,120,45) if gallery else Rect2(18+118*i,shelf+46+inset,118,38)
		filters.append(button(self,area,select_filter.bind(i),""))
	scroll.position = Vector2(13,inset+(card_y+2*gap+148 if gallery else shelf+91))
	scroll.size = Vector2(364,maxf(72,bottom/scale.y-scroll.position.y-(0 if gallery else 3)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	add_child(scroll)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",10+int(gap*0.5) if gallery else 6)
	scroll.add_child(grid)
	for id in W.IDS:
		var b := button(grid,Rect2(),choose_tile.bind(id),tr(W.NAME_KEY[id]))
		b.custom_minimum_size = Vector2(115,144 if gallery else 102)
		b.draw.connect(draw_tile.bind(b,id))
		tiles[id] = b
	var root: Control = panel._pop
	(root.get_meta("card") as Control).hide()
	root.add_child(pop)
	root.add_child(practice_layer)
	practice_layer.layer = 95
	practice_layer.hide()
	pop.draw.connect(draw_popup)
	clip = panel._clip
	clip.reparent(pop,false)
	pop.add_child(other)
	pop.add_child(practice)
	if not gallery:
		button(self,Rect2(73,91+inset,60,58),trigger,word("장비 동작 재생","Play gear animation"))
	visibility_changed.connect(sync_demo)
	refresh()

func select_filter(n: int) -> void:
	filter = n
	scroll.scroll_vertical = 0
	var old := featured
	refresh()
	if gallery and old!=featured and not show_play: restart_touch(false)

func refresh() -> void:
	owned = 0
	var old := equipped
	equipped = GameState.equipped_weapon()
	if featured=="" or (old!=equipped and equipped!=""):
		featured = equipped if equipped!="" else "nade"
	for id in W.IDS:
		var b: Button = tiles[id]
		var has := GameState.weapon_level(id)>0
		if has:
			grid.move_child(b,owned)
			owned += 1
		b.visible = filter==0 or (filter==1)==has
		b.queue_redraw()
	if gallery and not tiles[featured].visible:
		for tile in grid.get_children():
			if tile.visible and not tile.is_queued_for_deletion():
				featured = tiles.find_key(tile)
				stop_touch()
				break
	if panel.pop_open():
		layout_pop()
	sync_demo()
	queue_redraw()

func sync_demo() -> void:
	if gallery:
		display_key.visible = not show_play
		stream_key.accessibility_name = word("장비로 돌아가기","Back to gear") if show_play else word("사용 장면","Watch demo")
		for key in arrows: key.visible = not show_play
		if not show_play:
			showcase.stop()
			showcase.hide()
			showcase.set_process(false)
			return
	if not is_visible_in_tree() or panel.pop_open():
		if not is_visible_in_tree(): showcase.stop()
		showcase.set_process(false)
		showcase.visible = is_visible_in_tree() and panel.pop_open()
	else:
		showcase.set_process(true)
		showcase.visible = showcase.play(featured,maxi(1,GameState.weapon_level(featured)))

func cycle(dir: int) -> void:
	var active: bool = panel.pop_open()
	if gallery and not active:
		var visible_ids := []
		for tile in grid.get_children():
			if tile.visible: visible_ids.append(tiles.find_key(tile))
		if visible_ids.size()<2: return
		choose_tile(visible_ids[posmod(visible_ids.find(featured)+dir,visible_ids.size())])
		return
	var id: String = panel._view if active else featured
	featured = W.IDS[posmod(W.IDS.find(id)+dir,W.IDS.size())]
	Sfx.play("click")
	if active:
		panel._view = featured
		baseline = maxi(1,GameState.weapon_level(featured))
		panel._stage = (4 if baseline!=4 else 1) if page=="compare" else baseline
		layout_pop()
	refresh_tiles()
	sync_demo()
	restart_touch(active)

func refresh_tiles() -> void:
	for b in tiles.values():
		b.queue_redraw()
	queue_redraw()

func hero_action() -> void:
	open_item(featured)

func start_trial() -> void:
	open_item(featured)
	switch("play")

func open_item(id: String) -> void:
	featured = id
	fitting = false
	Sfx.play("click")
	refresh_tiles()
	panel._open_pop(id)
	restart_touch(true)

func badge(c: Control,r: Rect2,text: String,tint: Color) -> void:
	box(c,r,tint,13)
	label(c,text,r.grow(-2),15)

func status(id: String) -> String:
	var lv := GameState.weapon_level(id)
	if lv==0:
		return word("미보유","Locked")
	return (tr("WPN_EQUIPPED") if equipped==id else word("보유","Owned"))+" · "+step(lv)

func metric(id: String,lv: int) -> String:
	var kind := tr(W.KIND_KEY[id])
	if id in ["nade","bomb"]:
		kind = word("최대 폭발 범위","Max area")
	return kind+"  "+stat_text(id,lv)

func _draw() -> void:
	draw_set_transform(Vector2(0,inset))
	var lv := maxi(1,GameState.weapon_level(featured))
	if gallery:
		paint_gallery(lv)
		return
	box(self,Rect2(14,86,362,shelf-93),WHITE,22,3,Color("bedfff"))
	face(self,Rect2(26,98,44,45),"‹",WHITE,28)
	face(self,Rect2(320,98,44,45),"›",WHITE,28)
	paint_touch(self,featured,lv,Vector2(106,120),54)
	label(self,tr(W.NAME_KEY[featured]),Rect2(139,91,169,31),23)
	badge(self,Rect2(135,122,112,25),status(featured),Color("e4f3ff"))
	badge(self,Rect2(252,122,58,25),tr(W.KIND_KEY[featured]),YELLOW)
	box(self,Rect2(25,153,340,demo_h+6),INK,9)
	label(self,metric(featured,lv),Rect2(26,shelf-120,194,37),18,INK,false)
	badge(self,Rect2(222,shelf-115,141,26),word("행동력 소모 없음","No energy cost"),Color("bfffe9"))
	face(self,Rect2(26,shelf-79,164,53),tr("WPN_INFO_TITLE"),WHITE)
	face(self,Rect2(198,shelf-79,164,53),word("▶ 체험하기","▶ Practice"),YELLOW)
	box(self,Rect2(-2,shelf,394,size.y-shelf+24),Color("eff9ff"),25,3)
	label(self,word("장비 도감","Gear collection"),Rect2(17,shelf+5,219,38),23,INK,false)
	badge(self,Rect2(262,shelf+11,109,26),word("수집   ","Owned  ")+"%d / %d"%[owned,W.IDS.size()],Color("d7ecff"))
	box(self,Rect2(15,shelf+43,360,44),Color("c4e6fb"),22)
	for i in 3:
		var r := Rect2(18+118*i,shelf+46,118,38)
		if i==filter:
			r = cap(self,r,YELLOW,19,UI.press_depth(filters[i]))
		var txt := "%s %d"%[[word("전체","All"),word("보유","Owned"),word("미보유","Locked")][i],[W.IDS.size(),owned,W.IDS.size()-owned][i]]
		filters[i].accessibility_name = txt
		label(self,txt,r.grow(-2),18)
	if filter==1 and owned==0:
		label(self,word("미보유 장비도 체험할 수 있어요.","Try a locked item for free."),Rect2(36,shelf+124,318,41),19,MUTED)

func tool(r: Rect2,fn: Callable,title: String) -> Button:
	var key := button(pop,r,fn,title)
	controls.append(key)
	return key

func switch(dest: String) -> void:
	page = dest
	zoom = page!="detail"
	if page=="compare":
		baseline = maxi(1,GameState.weapon_level(panel._view))
		if panel._stage==baseline:
			panel._stage = 4 if baseline!=4 else 1
	layout_pop()

func toggle_zoom() -> void:
	switch("detail")

func preview(n: int) -> void:
	if page=="compare" and n==baseline:
		swap()
		return
	panel._stage = n
	Sfx.play("click")
	layout_pop()
	restart_touch(true)

func swap() -> void:
	var tmp := baseline
	baseline = panel._stage
	panel._stage = tmp
	layout_pop()

func toggle_fit() -> void:
	fitting = not fitting
	restart_touch(true)
	pop.queue_redraw()

func can_pack() -> bool:
	return Bm.iap_on() and GameState.package_item("gear")==panel._view and GameState.package_tier("gear")<=3 and Bm.on_sale(preload("res://core/scripts/packages.gd").sku_of("gear",GameState.package_tier("gear")))

func to_pack() -> void:
	if not can_pack():
		layout_pop()
		return
	zoom = false
	panel.close_pop()
	wallet_host._lobby_goto(wallet_host.TAB_SHOP,false)
	wallet_host._store.change(3)
	wallet_host._store.detail("pack",0)

func to_draw() -> void:
	zoom = false
	panel.close_pop()
	panel.gacha_wanted.emit()

func on_closed() -> void:
	stop_touch()
	if pop.get_parent()==practice_layer:
		pop.reparent(panel._pop,false)
	practice_layer.hide()
	practice.stop()
	other.stop()
	other.hide()
	page = "detail"
	zoom = false
	down.clear()

func layout_pop() -> void:
	for b in controls:
		b.hide()
		b.queue_free()
	controls.clear()
	down.clear()
	practice.stop()
	other.stop()
	other.hide()
	clip.stop()
	clip.hide()
	var id: String = panel._view
	var n: int = panel._stage
	var has := GameState.weapon_level(id)>0
	var h := 724 if has else 664
	if page=="compare": h = 690
	if page=="play": h = 844
	if page=="route": h = 443 if can_pack() else 379
	var host: Node = practice_layer if page=="play" else panel._pop
	if pop.get_parent()!=host:
		pop.reparent(host,false)
	practice_layer.visible = page=="play"
	pop.size = Vector2(390 if page=="play" else 356,h)
	var top: float = margins.x+(0 if page=="play" else 70*scale.x)
	var room: float = viewport_px.y-top-margins.y
	pop.scale = Vector2.ONE*minf(scale.x,room/h)
	pop.position = Vector2((viewport_px.x-pop.size.x*pop.scale.x)/2,top+(room-h*pop.scale.y)/2)
	close_key(pop,panel.close_pop)
	controls.append(pop.get_child(-1))
	if page=="detail":
		try_on = tool(Rect2(17,56,75,78),toggle_fit,word("착용 보기","Try on"))
		clip.position = Vector2(20,147)
		clip.size = Vector2(316,190)
		clip.visible = clip.play(id,n)
		tool(Rect2(182,380,158,38),switch.bind("compare"),word("두 단계 비교","Compare"))
		tool(Rect2(17,522,322,62),switch.bind("route"),word("획득 방법","Get cards"))
		if has:
			equip = tool(Rect2(182,592,155,53),apply_gear,equip_label(id))
			action = tool(Rect2(17,652,322,53),primary_action,tr("CHAR_UPGRADE"))
			action.disabled = not GameState.weapon_cards_ready(id)
		else:
			tool(Rect2(17,592,155,53),switch.bind("route"),word("획득 방법","Get gear"))
		tool(Rect2(17 if has else 182,592,155,53),switch.bind("play"),word("체험하기","Practice"))
	elif page=="compare":
		other.position = Vector2(20,135)
		clip.position = Vector2(184,135)
		clip.size = Vector2(152,155)
		other.size = clip.size
		other.visible = other.play(id,baseline)
		clip.visible = clip.play(id,n)
		tool(Rect2(17,617,155,54),swap,word("기준 바꾸기","Swap"))
		tool(Rect2(182,617,155,54),switch.bind("play"),word("체험하기","Practice"))
	elif page=="play":
		practice.position = Vector2(17,236)
		practice.size = Vector2(356,388)
		practice.begin(id,n)
		tool(Rect2(190,185,94,45),change_map,word("맵 변경","Map"))
		tool(Rect2(290,185,65,45),layout_pop,word("다시","Reset"))
		tool(Rect2(16,767,173,56),switch.bind("compare"),word("단계 비교","Compare"))
		tool(Rect2(201,767,173,56),switch.bind("route"),word("획득 방법","Get gear"))
	else:
		tool(Rect2(18,233,320,54),to_draw,tr("WPN_GACHA"))
		if can_pack():
			tool(Rect2(18,297,320,54),to_pack,word("장비 패키지 보기","Gear pack"))
		tool(Rect2(18,h-81,320,54),switch.bind("play"),word("체험하기","Practice"))
	if page!="route":
		for t in 4:
			tool(stage_rect(t),preview.bind(t+1),step(t+1))
	if page in ["play","compare"]:
		tool(Rect2(16,53,46,47),cycle.bind(-1),"‹")
		tool(Rect2(pop.size.x-62,53,46,47),cycle.bind(1),"›")
	pop.queue_redraw()

func change_map() -> void:
	practice.variant = not practice.variant
	layout_pop()

func stage_rect(i: int) -> Rect2:
	if page=="play": return Rect2(15+91*i,110,86,67)
	if page=="compare": return Rect2(17+82*i,397,76,162)
	return Rect2(17+82*i,422,76,81)

func pad(i: int) -> Rect2:
	return Rect2(15+i*87,678,98 if i==3 else 80,74)

func _input(e: InputEvent) -> void:
	if not practice.board or not pop.is_visible_in_tree():
		return
	if not (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventScreenDrag):
		return
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var key: int = -1 if e is InputEventMouseButton else e.index
	var p: Vector2 = pop.get_global_transform_with_canvas().affine_inverse()*e.position
	var was: int = down.get(key,-1)
	down.erase(key)
	if e is InputEventScreenDrag or e.pressed:
		for j in 4:
			if pad(j).grow(3).has_point(p):
				down[key] = j
				if j==2 and was!=2: practice.cat.leap = true
				if j==3 and was!=3: practice.fire()
	var keys := down.values()
	practice.cat.direction = int(keys.has(1))-int(keys.has(0))
	if was!=-1 or down.has(key):
		pop.queue_redraw()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and practice and practice.cat:
		down.clear()
		practice.cat.direction = 0
		practice.cat.leap = false

func _process(_dt: float) -> void:
	update_touch(_dt)
	if not practice.board:
		return
	var txt := trial_tip()
	if txt!=prev_time:
		prev_time = txt
		pop.queue_redraw()

func trial_tip() -> String:
	var b := practice.board
	if not b.playing: return word("다시 시작해요!","Restarting…")
	if practice.failed>0: return word("대상이 없어요. 위치를 바꿔 보세요.","No target. Try moving.")
	if b.weapon_chain>0: return word("한 번 더!  ","Again! ")+str(ceili(b.weapon_chain_t))+word("초","s")
	return instructions(b.weapon_id)

func draw_popup() -> void:
	var id: String = panel._view
	var n: int = panel._stage
	var lv := GameState.weapon_level(id)
	var c := pop
	var h := c.size.y
	var ice := Color("e7f4ff")
	var play := page=="play"
	var yellow := Color("fff2b4")
	var blue := Color("105999")
	var trial := word("▶ 체험하기","▶ Practice")
	var route := word("획득 방법","Get gear")
	var title := tr(W.NAME_KEY[id])
	if play:
		c.draw_rect(Rect2(-600,-600,1590,2044),Color("132445"))
	else:
		box(c,Rect2(Vector2.ZERO,c.size),WHITE,28,3,Color("bedfff"))
		label(c,{"compare":word("단계별 성능 비교","Compare stages"),"route":route,"detail":tr("WPN_INFO_TITLE")}[page],Rect2(53,9,250,45),24)
	if page=="route":
		icon(c,id,n,Rect2(128,56,100,87))
		label(c,title,Rect2(22,147,312,34),23)
		badge(c,Rect2(18,185,320,36),word("장비 뽑기에서 무작위로 획득해요.","Random drop from gear draws."),ice)
		face(c,Rect2(18,233,320,54),word("장비 뽑기로 이동","Gear draw")+"  ›",YELLOW)
		if h>400: face(c,Rect2(18,297,320,54),word("장비 패키지 보기","Gear pack")+"  ›",WHITE)
		face(c,Rect2(18,h-81,320,54),trial,BLUE)
		return
	if page in ["play","compare"]:
		browse_arrow(c,Rect2(17,54,44,44),false,held(c,Rect2(16,53,46,47)))
		browse_arrow(c,Rect2(c.size.x-61,54,44,44),true,held(c,Rect2(c.size.x-62,53,46,47)))
		label(c,title+("   "+step(n) if play else ""),Rect2(66,55,c.size.x-132,40),22,WHITE if play else INK)
	for j in 4:
		var r := stage_rect(j)
		var sel := j+1==n
		var base := page=="compare" and baseline==j+1
		box(c,r,yellow if base else (Color("a0f6ff") if sel else ice),15,2 if sel or base else 0,Color("6ad9eb") if sel else Color("cddff6"))
		var x := r.position.x
		var y := r.position.y
		icon(c,id,j+1,Rect2(x+9,y+5,r.size.x-18,39 if play else 45))
		label(c,step(j+1),Rect2(x+2,y+(40 if play else 51),r.size.x-4,23),16)
		if page=="compare":
			label(c,stat_text(id,j+1),Rect2(x+3,y+76,70,24),17,blue)
			if id in ["nade","bomb"]:
				for offset in W.area(id,j+1):
					box(c,Rect2(Vector2(x+35,y+112)+Vector2(offset)*6,Vector2(5,5)),Color("fb8840"),1)
			else:
				label(c,"%d"%int(W.cooldown(id,j+1))+word("초","s"),Rect2(x+4,y+103,68,24),15,MUTED)
			label(c,word("기준","Base") if base else (word("비교","Preview") if sel else ""),Rect2(x+4,y+132,68,23),15)
	if play:
		badge(c,Rect2(15,20,91,28),word("연습 모드","Practice"),Color("c1ffed"))
		label(c,word("행동력 소모 · 보상 없음","No cost or rewards"),Rect2(112,13,200,42),17,WHITE)
		label(c,metric(id,n),Rect2(17,184,168,44),17,WHITE,false)
		face(c,Rect2(190,185,94,45),word("맵 변경","Map"),BLUE,16)
		face(c,Rect2(290,185,65,45),word("다시","Reset"),WHITE,16)
		box(c,Rect2(14,233,362,394),Color("1b2943"),10,3)
		if practice.board:
			label(c,trial_tip(),Rect2(14,629,362,42),16,WHITE)
		for j in 4:
			var r := cap(c,pad(j),[WHITE,WHITE,BLUE,YELLOW][j],17,1.0 if down.values().has(j) else 0.0)
			if j<3: label(c,["◀","▶","▲"][j],r,27)
			else: icon(c,id,n,r.grow(-6))
		face(c,Rect2(16,767,173,56),word("단계 비교","Compare"),WHITE)
		face(c,Rect2(201,767,173,56),route,YELLOW)
		return
	if page=="compare":
		for j in 2:
			var x := 17+164*j
			var t := baseline if not j else n
			badge(c,Rect2(x,100,158,27),step(t)+(word(" · 보유"," · Owned") if t==lv else ""),yellow if not j else ice)
			box(c,Rect2(x,132,158,161),INK,9)
		box(c,Rect2(17,302,322,48),yellow,15)
		var summary := stat_text(id,baseline)+"  →  "+stat_text(id,n)
		if id in ["nade","bomb"]:
			var diff := W.area(id,n).size()-W.area(id,baseline).size()
			if diff!=0: summary += "   %+d"%diff+word("칸"," tiles")
		label(c,summary,Rect2(26,302,304,48),21,Color("6434ac"))
		label(c,word("비교할 단계를 선택하세요.","Select a stage to compare."),Rect2(17,352,322,40),17,MUTED)
		label(c,instructions(id),Rect2(17,564,322,42),16,MUTED)
		face(c,Rect2(17,617,155,54),word("기준 바꾸기","Swap"),WHITE,18)
		face(c,Rect2(182,617,155,54),step(n)+word(" 체험"," · Try"),YELLOW,18)
		return
	box(c,Rect2(16,57,324,78),ice,16)
	if fitting: dressed(c,id,n,Vector2(45,84),42)
	else: paint_touch(c,id,n,Vector2(55,85.5),51)
	label(c,word("장비 보기","Gear") if fitting else word("착용 보기","Try on"),Rect2(19,111,71,22),14)
	label(c,title,Rect2(97,64,134,30),21,INK,false)
	badge(c,Rect2(233,66,100,26),status(id),YELLOW)
	label(c,step(n)+" · "+metric(id,n),Rect2(97,96,233,32),17,INK,false)
	box(c,Rect2(17,144,322,196),INK,10)
	label(c,instructions(id),Rect2(18,341,320,37),16,MUTED)
	label(c,word("단계별 성능","Stages"),Rect2(18,379,148,39),19,INK,false)
	face(c,Rect2(182,380,158,38),word("두 단계 비교  ›","Compare  ›"),ice,16)
	box(c,Rect2(17,516,322,64),ice,14)
	label(c,word("카드  ","Cards  ")+progress(id),Rect2(28,520,143,30),17,INK,false)
	label(c,word("카드 얻기  ›","Get cards  ›") if lv else word("장비 뽑기에서 획득","Gear draw"),Rect2(168,520,159,30),16,blue)
	bar(c,Rect2(28,555,300,13),id)
	face(c,Rect2(17,592,155,53),trial if lv else route,YELLOW if lv else WHITE,18)
	if not lv:
		face(c,Rect2(182,592,155,53),trial,YELLOW,18)
		return
	face(c,equip.get_rect(),equip_label(id),Color("eff6ff") if equipped==id else BLUE,18)
	var cost := GameState.weapon_upgrade_gold(id)
	var r := action.get_rect()
	if lv>=W.LV_MAX:
		face(c,r,tr("WPN_MAX"),Color("cedbea"))
	elif GameState.weapon_cards_ready(id) and cost>GameState.gold:
		face(c,r,gold_guide(),YELLOW)
	else:
		var dy := face(c,r,"",Color("cedbea") if action.disabled else YELLOW)
		label(c,step(lv+1)+word("로 성장"," · Upgrade"),Rect2(30,655+dy,172,41),19)
		Kit.draw_tex(c,"coin.png",Rect2(210,664+dy,23,23))
		label(c,Kit.commas(cost),Rect2(238,655+dy,82,41),19,INK,false)



func icon(c: Control,id: String,lv: int,r: Rect2) -> void:
	var tex := W.icon_tex(id,maxi(1,lv))
	if tex:
		var dim := tex.get_size()
		dim *= minf(r.size.x/dim.x,r.size.y/dim.y)
		c.draw_texture_rect(tex,Rect2(r.get_center()-dim*0.5,dim),false)

func dressed(c: Control,id: String,lv: int,p: Vector2,d: float) -> void:
	Player.paint_cat(c,p,d,0.0,true,false,GameState.cat_skin(GameState.selected_cat))
	var origin := Vector2(0,inset) if c==self else Vector2.ZERO
	fitting_pose.paint(c,id,lv,1.0,d*247.0/194.0,d*0.5,0.0,0.0,origin+p)
	c.draw_set_transform(origin)

func progress(id: String) -> String:
	if GameState.weapon_level(id)>=W.LV_MAX:
		return "MAX"
	return "%d / %d"%GameState.weapon_progress(id)

func bar(c: Control,r: Rect2,id: String) -> void:
	var data := GameState.weapon_progress(id)
	var k := 1.0 if data[1]==0 else clampf(float(data[0])/data[1],0,1)
	box(c,r,Color("ddf2ff"),6,2)
	if k>0:
		var fill := r.grow(-2)
		fill.size.x *= k
		box(c,fill,Color("48e4ac"),4)

func step(lv: int) -> String:
	return tr("CHAR_REWARD_STEP").format({"n":lv})

func draw_tile(b: Button,id: String) -> void:
	var main := equipped==id
	var lv := GameState.weapon_level(id)
	var ready := GameState.can_upgrade_weapon(id)
	box(b,Rect2(1,1,113,141) if gallery else Rect2(1,1,114,100),YELLOW if main else (Color("b1f9ff") if id==featured else WHITE),19,3,Color("ffae0a") if main else Color("c4e4f9"))
	if gallery and id==featured:
		box(b,Rect2(1,1,113,141) if gallery else Rect2(1,1,114,100),Color("fff4ae") if main else Color("cdf6ff"),19,3,Color("26b3fa"))
		if not (ready and main):
			b.draw_circle(Vector2(17,18),8,Color("087bcb"))
			b.draw_circle(Vector2(17,18),3.5,WHITE)
	icon(b,id,lv,Rect2(17,12,81,64) if gallery else Rect2(24,6,67,46))
	label(b,tr(W.NAME_KEY[id]),Rect2(5,79,105,26) if gallery else Rect2(5,51,105,23),18 if gallery else 17)
	var info := word("밀기",tr(W.KIND_KEY[id])) if id=="gust" else tr(W.KIND_KEY[id])
	if main:
		info = tr("WPN_EQUIPPED")
	elif ready:
		info = word("성장 가능","Ready")
	if lv>0:
		info += " · "+step(lv)
	if gallery:
		box(b,Rect2(13,106,89,23),Color("d6ecff"),12)
		label(b,info,Rect2(13,106,89,23),14,INK)
	else:
		label(b,info,Rect2(6,73,103,20),15,INK if main else MUTED)
	if lv==0:
		b.draw_arc(Vector2(96,16),4.5,PI,TAU,16,INK,2.2,true)
		box(b,Rect2(88,16,16,12),Color("c3d7ef"),4,2)
		b.draw_line(Vector2(96,20),Vector2(96,24),INK,2,true)
	if main:
		b.draw_circle(Vector2(96,19),11,INK)
		b.draw_circle(Vector2(96,19),9,Color("59ef9c"))
		b.draw_polyline(PackedVector2Array([Vector2(91,19),Vector2(95,23),Vector2(101,14)]),INK,2,true)
	if ready:
		var p := Vector2(19 if main else 96,19)
		b.draw_circle(p,12,INK)
		b.draw_circle(p,10,Color("54f39b"))
		b.draw_polyline(PackedVector2Array([p+Vector2(-6,0),p-Vector2(0,6),p+Vector2(6,0)]),INK,3,true)
		b.draw_line(p-Vector2(0,6),p+Vector2(0,7),INK,3,true)


func primary_action() -> void:
	var id: String = panel._view
	if GameState.weapon_level(id)==0:
		panel.close_pop()
		panel.gacha_wanted.emit()
	else:
		if GameState.weapon_cards_ready(id) and GameState.gold<GameState.weapon_upgrade_gold(id):
			wallet_host.wallet_help("gear",id,false,GameState.weapon_upgrade_gold(id))
			return
		panel._do_upgrade()

func equip_label(id: String) -> String:
	return tr("WPN_UNEQUIP") if equipped==id else tr("WPN_EQUIP")

func apply_gear() -> void:
	var id: String = panel._view
	if not GameState.equip_weapon("" if equipped==id else id):
		return
	Sfx.play("click")
	equipped = GameState.equipped_weapon()
	equip.accessibility_name = equip_label(id)
	refresh_tiles()
	pop.queue_redraw()

func stat_text(id: String,n: int) -> String:
	match id:
		"claw": return "%d"%W.stat(id,"shots",n)+word("발"," shots")
		"yarn": return "%d"%W.stat(id,"rays",n)+word("발"," shots")+" · %d°"%W.stat(id,"spread",n)
		"paw": return ("%.1f칸 · %d°" if ko else "%.1f · %d°")%[W.stat(id,"reach",n)/10.0,W.stat(id,"arc",n)]
		"hook","spring":
			return "%d"%W.stat(id,"range" if id=="hook" else "height",n)+word("칸"," tiles")+" ×%d"%W.stat(id,"charges",n)
		"nade","bomb":
			var cd := " · %d"%int(W.cooldown(id,n))+word("초","s") if id=="bomb" else ""
			return str(W.area(id,n).size())+word("칸"," tiles")+cd
	return str(W.stat(id,"cells",n))+word("칸"," tiles")

func instructions(id: String) -> String:
	if ko:
		match id:
			"claw": return "머리 위가 막히면 스킬을 눌러 위쪽으로 길을 내세요."
			"yarn": return "머리 위를 넓게 비울 때 스킬을 누르세요."
			"paw": return "블록에 가까이 다가가 스킬을 누르세요."
			"hook": return "위쪽 벽이나 블록을 향해 갈고리를 쏘세요."
			"drill": return "좌우 버튼을 누르면 옆으로, 손을 떼면 아래로 파고들어요."
			"nade": return "부수려는 블록 쪽을 향해 수류탄을 던지세요."
			"spring": return "공중에서도 스킬을 눌러 더 높이 뛰어오르세요."
			"gust": return "가만히 쓰면 위로, 이동하며 쓰면 옆으로 밀어요."
			"bomb": return "설치 후 바로 피하세요. 나와 팀원도 폭발에 휘말려요!"
	return tr(W.HOWTO_KEY[id])


# The public book uses actual levels. Only the review link has a stage override.
const SAMPLES := ["claw","yarn","nade","gust","spring","drill","paw","hook","bomb"]
const ART_INK := Color("211d32")
var animated := true
var age := 2.0
var repeat_once := false
var detail_touch := false
func stop_touch() -> void:
	age = 2
	repeat_once = false
	detail_touch = false
	queue_redraw()

func restart_touch(detail: bool) -> void:
	stop_touch()
	if detail and (page!="detail" or fitting): return
	detail_touch = detail
	if animated: age = 0
	if detail: pop.queue_redraw()

func trigger() -> void:
	if panel.pop_open() or featured not in SAMPLES: return
	if animated and age<1.08:
		repeat_once = true
		return
	repeat_once = false
	age = 0 if animated else 2
	queue_redraw()

func update_touch(dt: float) -> void:
	if gallery and not greeted and wallet_host!=null and is_visible_in_tree() and not wallet_host._splash and wallet_host._pager!=null and wallet_host._pager.page==wallet_host.TAB_ITEMS and not wallet_host._covering_page() and absf(global_position.x)<2.0:
		greeted = true
		if not show_play and not panel.pop_open(): restart_touch(false)
	if age>=1.08: return
	if not is_visible_in_tree() or panel.pop_open()!=detail_touch or (detail_touch and (page!="detail" or fitting)):
		stop_touch()
		return
	age += dt
	if age>=1.08 and repeat_once:
		repeat_once = false
		age = 0
	if detail_touch: pop.queue_redraw()
	else: queue_redraw()

func beat(start: float,duration: float) -> float:
	var t := clampf((age-start)/duration,0,1)
	return 0.5-0.5*cos(TAU*t)

func paint_touch(canvas: Control,gear: String,level: int,pos: Vector2,d: float) -> void:
	var tex := W.icon_tex(gear,level)
	if not tex: return
	var origin := Vector2(0,inset) if canvas==self else Vector2.ZERO
	var k := d/192.0
	canvas.draw_set_transform(pos+origin-Vector2.ONE*d/2,0,Vector2.ONE*k)
	if age>=1.08 or not animated or detail_touch!=(canvas==pop) or gear not in SAMPLES:
		canvas.draw_texture(tex,Vector2.ZERO)
	elif gear=="claw":
		claw_pulse(canvas,tex)
	elif gear=="gust":
		fan_burst(canvas,level,tex)
	elif gear=="drill":
		canvas.draw_texture_rect_region(tex,Rect2(0,0,118,192),Rect2(0,0,118,192))
		spin_bit(canvas)
	elif gear=="bomb":
		canvas.draw_texture(tex,Vector2.ZERO)
		tick_fuse(canvas)
	else:
		flex_parts(canvas,gear,level,tex)
	canvas.draw_set_transform(origin)

func flex_parts(canvas: Control,gear: String,level: int,tex: Texture2D) -> void:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var tri := PackedInt32Array()
	var press := 16*beat(0,0.37)-10*beat(0.34,0.24)+5*beat(0.56,0.18)-2*beat(0.74,0.17)
	var pull := beat(0,0.27)
	var hit := beat(0.21,0.36)
	var recoil := beat(0.55,0.28)
	var spread := smoothstep(0,0.29,age)*(1-smoothstep(0.58,0.91,age))
	var shoot := smoothstep(0.22,0.43,age)*(1-smoothstep(0.55,0.81,age))
	var top := float([62,64,62,62][level-1])
	# Reuse original UVs. The bases, gem mounts and grip rings stay anchored.
	for j in 49:
		for i in 33:
			var p := Vector2(i*6,j*4)
			var q := p
			if gear=="nade":
				# Fade to zero before the safety ring, shoulder and stem.
				var left := p.x<91
				var delay := 0.0 if left else 0.105
				var amount := 0.176*beat(delay,0.41)-0.094*beat(delay+0.39,0.29)+0.039*beat(delay+0.66,0.25)
				var weight := smoothstep(2,22,absf(p.x-91))*(1.0-smoothstep(38,64,p.y))
				if not left:
					var join := 132.0+floorf((level-1)*0.5)*6
					var guard := join-0.70*maxf(0,p.y-36)
					weight *= 1.0-smoothstep(guard-16,guard,p.x)
				var root := Vector2(91,67)
				q += ((p-root).rotated(amount if left else -amount)-(p-root))*weight
			elif gear=="yarn":
				var axis := Vector2(151,80)
				var twist := -0.16*pull+0.55*beat(0.18,0.42)-0.19*beat(0.58,0.32)
				var blend := smoothstep(119,149,p.x)*(1-smoothstep(20,48,p.distance_to(axis)))
				q += ((p-axis).rotated(twist)-(p-axis))*blend
				q.x += (8*hit-5*pull)*smoothstep(122,176,p.x)
				q.y += smoothstep(112,132,p.y)*smoothstep(127,150,p.x)*8*sin(age*18)*beat(0.02,0.94)
			elif gear=="spring":
				q.y += press*clampf((116-p.y)/(116-top),0,1)
			elif gear=="paw":
				var rise := 10*pull-10*hit+3*recoil
				var weight := 1-smoothstep(84,119,p.y)
				q += Vector2((p.x-96)*(0.093*hit+0.045*pull-0.025*recoil),rise)*weight
				for pad: Vector2 in [Vector2(47,74),Vector2(78,51),Vector2(114,51),Vector2(145,74),Vector2(96,97)]:
					var dist := p-pad
					var delay := absf(pad.x-96)*0.0014
					var pulse := 0.16*beat(0.28+delay,0.38)-0.09*pull
					q += dist*pulse*(1-smoothstep(9,32,dist.length()))
			else:
				var side := signf(p.x-96)
				var hinge := Vector2(96+side*31,53)
				var w := smoothstep(31,59,absf(p.x-96))
				q = p.lerp(hinge+(p-hinge).rotated(-side*0.37*spread),w)
				q.y += (5*pull-17*shoot+3*beat(0.77,0.22))*(1-smoothstep(102,145,p.y))
			uv.append(p/192.)
			v.append(q)
			if i>0 and j>0:
				var a := v.size()-1
				tri.append_array(PackedInt32Array([a-34,a-33,a,a-34,a,a-1]))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),tri,v,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),tex.get_rid())

func bit_point(t: float,u: float) -> Vector2:
	var x := lerpf(117,184,t)
	var half := 31.1-12*t-18*t*t
	return Vector2(x,80+u*half)

func spin_bit(canvas: Control) -> void:
	var phase := smoothstep(0.0,1.02,age)*5
	# Draw the changing helix inside the fixed outline, narrowing toward the tip.
	for band in 2:
		var pts := PackedVector2Array()
		var start := -1.0 if band==0 else 0.34
		var end := 0.34 if band==0 else 1.0
		for j in 25: pts.append(bit_point(j/24.,start))
		for j in range(24,-1,-1): pts.append(bit_point(j/24.,end))
		canvas.draw_colored_polygon(pts,Color("e7f7ff") if band==0 else Color("93a9ce"))
	for j in range(-1,4):
		var line := PackedVector2Array()
		for i in 37:
			var u := i/18.0-1.0
			var t := (j+fposmod(phase,1.0))*0.385+0.225-0.11*u*u
			if t>=0.04 and t<=0.91:
				line.append(bit_point(t,u))
			elif line.size()>1:
				canvas.draw_polyline(line,ART_INK,4.8,true)
				line.clear()
		if line.size()>1: canvas.draw_polyline(line,ART_INK,4.8,true)
	var rim := PackedVector2Array()
	for i in 25: rim.append(bit_point(i/24.0,-1))
	for i in range(24,-1,-1): rim.append(bit_point(i/24.0,1))
	canvas.draw_polyline(rim,ART_INK,5.8,true)
	canvas.draw_line(Vector2(116,49),Vector2(116,111),ART_INK,5,true)
	canvas.draw_line(Vector2(145,64),Vector2(151,68),WHITE,4,true)

func tick_fuse(canvas: Control) -> void:
	var center := Vector2(96,80)
	canvas.draw_circle(center,20,Color("fffaf1"),true,-1,true)
	var turn := 0.0
	for i in 6:
		var dt := age-0.145*i
		turn += smoothstep(0,0.055,dt)+0.052*beat(0.05+0.145*i,0.075)
	var tip := center+Vector2.UP.rotated(PI/3+TAU*turn/6)*16
	canvas.draw_line(center,tip,Color("ff535a"),5,true)
	canvas.draw_circle(tip,2.5,Color("ff535a"),true,-1,true)
	canvas.draw_line(center,Vector2(89,66),ART_INK,6,true)
	canvas.draw_circle(Vector2(89,66),3,ART_INK,true,-1,true)
	canvas.draw_circle(center,4.5,ART_INK,true,-1,true)
	var flame := Vector2(142,25)
	for i in 3:
		var f := beat(0.09+i*0.27,0.26)
		if f<0.01: continue
		canvas.draw_circle(flame,5+5*f,Color("fff4b3"),true,-1,true)
		for j in 3:
			var dir := Vector2.RIGHT.rotated(-1.1+j*0.73)
			var origin := flame+dir*(19+6*f)
			canvas.draw_line(origin,origin+dir*9*f,Color("f6832c"),3.8,true)

func claw_pulse(canvas: Control,tex: Texture2D) -> void:
	# Each claw retracts into its socket, then releases a short flash in order.
	canvas.draw_texture_rect_region(tex,Rect2(0,0,140,192),Rect2(0,0,140,192))
	for i in 3:
		var start := i*0.145
		var travel := -9*beat(start,0.215)+11*beat(start+0.17,0.27)
		var y := float([42,69,89][i])
		var height := float([27,20,30][i])
		canvas.draw_texture_rect_region(tex,Rect2(140,y,52+travel,height),Rect2(140,y,52,height))
		var light := beat(start+0.18,0.37)
		if light>0.01:
			var point := Vector2(162,58+i*21)
			var end := point+Vector2(47*light,0)
			canvas.draw_line(point,end,Color(0.10,0.68,1,light),10*light,true)
			canvas.draw_line(point,end,Color(1,1,1,light),4*light,true)
			canvas.draw_circle(end,3.8*light,WHITE,true)

func fan_burst(canvas: Control,level: int,tex: Texture2D) -> void:
	canvas.draw_texture(tex,Vector2.ZERO)
	var center := Vector2(65,81)
	# Spin only the blade disc. Restore the gem in place above it.
	var turn := TAU*2.0*smoothstep(0.0,1.02,age)
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	canvas.draw_circle(center,49.5,ART_INK,true,-1,true)
	canvas.draw_circle(center,47.5,Color("34374e"),true,-1,true)
	for j in 3:
		var angle := turn+TAU*j/3
		var path := PackedVector2Array()
		var edges := [
			[Vector2(-18,-9),Vector2(-29,-35),Vector2(-22,-45),Vector2(5,-45)],
			[Vector2(5,-45),Vector2(20,-45),Vector2(25,-40),Vector2(26,-31)],
			[Vector2(26,-31),Vector2(10,-29),Vector2(6,-18),Vector2(6,-5)],
			[Vector2(6,-5),Vector2.ZERO,Vector2(-10,-2),Vector2(-18,-9)]]
		for curve: Array in edges:
			var start: Vector2 = curve[0]
			for n in 10:
				var v := start.bezier_interpolate(curve[1],curve[2],curve[3],n/10.0)
				path.append(center+v.rotated(angle))
		canvas.draw_colored_polygon(path,Color("85f8ff"))
		path.append(path[0])
		canvas.draw_polyline(path,ART_INK,3.2,true)
	var sides := int([48,4,5,10][level-1])
	for i in sides:
		var r := float([27.5,33.0,31.0,34.0][level-1])
		if level==4 and i%2: r = 20.0
		var pt := center+Vector2.UP.rotated(i*TAU/sides)*r
		pts.append(pt)
		uv.append(pt/192.)
	canvas.draw_colored_polygon(pts,Color.WHITE,uv,tex)
	pts.append(pts[0])
	canvas.draw_polyline(pts,ART_INK,3.5,true)
	# Air travels out of the nozzle. Each trailing edge follows its leading edge.
	for i in 3:
		var start := 0.12+0.105*i
		var t := clampf((age-start)/0.68,0.0,1.0)
		if t<0.05 or t>0.95: continue
		var phase := clampf((start+0.18)/1.02,0,1)
		var speed := 4.0*phase*(1-phase)
		var reach := (46.0 if i==1 else 38.0)*(0.80+speed*0.20)
		var offset := float([-9,1,10][i])
		var head := 1.0-pow(1.0-t,4.8)
		var tail := pow(t,5.0)
		var strength := sin(t*PI)*speed
		var stream := PackedVector2Array()
		for n in 17:
			var u := n/16.0
			var x := lerpf(tail,head,u)
			var y := 81+offset*(1+0.55*x*x)-6.0*x*x+2.1*sin(TAU*(x-t))*sin(PI*x)
			var radius := (2.7-1.3*u)*sin(PI*u)*sqrt(strength)
			stream.append(Vector2(181+reach*x,y-radius))
			stream.insert(0,Vector2(181+reach*x,y+radius))
		canvas.draw_colored_polygon(stream,Color(0.11,0.64,0.85,0.93*strength))

# Keep the chosen preview independent of the equipped item.
var gallery := true
var show_play := false
var greeted := false
var display_key: Button
var stream_key: Button
var arrows: Array[Button] = []
var card_y := 279.0
var gap := 0.0
var mid := Vector2.ZERO
var rad := 60.0
var art_scale := 1.0

func setup_gallery(bottom: float) -> void:
	# Match meadow_cats: one 144-unit card, gutter and the next row's top.
	var room := bottom-84
	art_scale = clampf((room-308)/268,0.68,0.94)
	var extra := clampf(room-308-268*art_scale,0,148)
	gap = roundf(extra*0.1)
	card_y = 54+268*art_scale+extra*0.65
	mid = Vector2(195,(card_y+29)/2)
	rad = minf(96,(card_y-155)*0.49)
	for i in 2:
		var r := arrow_rect(i)
		arrows.append(button(self,Rect2(r.get_center()+Vector2(-24,inset-24),Vector2(48,48)),cycle.bind(i*2-1),word("이전","Previous") if i==0 else word("다음","Next")))
	display_key = button(self,Rect2(mid-Vector2.ONE*rad+Vector2(0,inset),Vector2.ONE*2*rad),trigger,word("장비 동작 재생","Play gear animation"))
	stream_key = button(self,Rect2(42,card_y-55+inset,149,46),toggle_stream,word("사용 장면","Watch demo"))
	button(self,Rect2(199,card_y-55+inset,149,46),start_trial,word("체험하기","Practice"))
	button(self,Rect2(14,card_y+inset,362,82),hero_action,word("자세히 보기","Details"))
	var h := minf(140,card_y-153)
	showcase.size = Vector2(h*342/140,h)
	showcase.position = Vector2(195-showcase.size.x/2,mid.y+inset-h/2)

func arrow_rect(i: int) -> Rect2:
	var side := 44*art_scale
	return Rect2(195+(18+310*i-195)*art_scale,mid.y-side/2,side,side)

func toggle_stream() -> void:
	show_play = not show_play
	stop_touch()
	sync_demo()
	if not show_play: restart_touch(false)

func choose_tile(id: String) -> void:
	if not gallery or id==featured:
		open_item(id)
		return
	featured = id
	Sfx.play("click")
	refresh_tiles()
	sync_demo()
	if not show_play: restart_touch(false)

func paint_gallery(lv: int) -> void:
	var y := card_y
	draw_rect(Rect2(0,0,390,size.y),Color("e7f8ff"))
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,y+gap+122),false)
	if show_play:
		box(self,Rect2(showcase.position-Vector2(3,inset+3),showcase.size+Vector2(6,6)),INK,6)
	else:
		box(self,Rect2(275,92,98,29),YELLOW,15,2)
		label(self,word("수집  %d / %d","%d / %d")%[owned,W.IDS.size()],Rect2(275,92,98,29),16)
		for j in 2:
			var arrow := arrow_rect(j)
			browse_arrow(self,arrow,j==1,UI.press_depth(arrows[j]))
		draw_circle(mid,rad,Color("ffffff48"),true,-1,true)
		draw_circle(mid,rad*0.88,Color("ffffffc8"),true,-1,true)
		for pos: Vector2 in [mid+Vector2(-rad-14,-24),mid+Vector2(rad+13,28)]:
			for k in [1.0,0.72]:
				var shape := PackedVector2Array()
				for j in 8: shape.append(pos+Vector2.RIGHT.rotated(PI*j/4)*k*(10 if j%2==0 else 4))
				draw_colored_polygon(shape,INK if k==1 else YELLOW)
		paint_touch(self,featured,lv,mid,rad*1.91)
	var replay := word("장비로 돌아가기","Back to gear") if show_play else word("▶ 사용 장면","▶ Watch demo")
	face(self,Rect2(42,y-55,149,46),replay,WHITE,17 if show_play else 18)
	face(self,Rect2(199,y-55,149,46),word("체험하기","Practice"),Color("9df5ec"),18)
	box(self,Rect2(14,y,362,82),WHITE,19,2,Color("bbdcff"))
	label(self,tr(W.NAME_KEY[featured]),Rect2(33,y+9,151,34),24,INK,false)
	label(self,status(featured) if GameState.weapon_level(featured)>0 else status(featured)+" · "+step(lv),Rect2(33,y+43,157,24),15,MUTED,false)
	face(self,Rect2(204,y+13,156,53),word("자세히 보기  ›","Details  ›"),YELLOW,19)
	box(self,Rect2(15,y+gap+91,360,45),Color("cde7ff"),22)
	for i in 3:
		var r := Rect2(18+118*i,y+gap+94,118,39)
		if i==filter: r=cap(self,r,YELLOW,19,UI.press_depth(filters[i]))
		var txt := "%s %d"%[[word("전체","All"),word("보유","Owned"),word("미보유","Locked")][i],[W.IDS.size(),owned,W.IDS.size()-owned][i]]
		label(self,txt,r.grow(-2),16,INK if i==filter else MUTED)
	if filter==1 and owned==0:
		label(self,word("미보유 장비도 체험할 수 있어요.","Try a locked item."),Rect2(25,scroll.position.y-inset+16,340,42),18,MUTED)
