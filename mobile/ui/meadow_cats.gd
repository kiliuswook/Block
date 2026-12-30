extends "res://mobile/ui/meadow_collection.gd"
const SEEN := "user://meadow_seen_cats.cfg"
var host
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var pop := Control.new()
var primary: Button
var choose: Button
var filters: Array[Button] = []
var filter := 0
var roster: Array
var selected: String
var known := ConfigFile.new()
var fresh: Array[String] = []
var fall := 0.0
var owned := 0
var stage := 1
var viewed := ""
var tiles := {}

func setup(title, view: Vector2, safe: float, bottom: float) -> void:
	host = title
	ko = TranslationServer.get_locale().begins_with("ko")
	scale = Vector2.ONE * (view.x / 390.0)
	size = view / scale
	inset = safe / scale.y
	selected = GameState.selected_cat
	roster = GameState.design_cats()
	if known.load(SEEN) != OK:
		for cat in roster:
			if GameState.is_unlocked(cat.id):
				known.set_value("seen",cat.id,true)
		known.save(SEEN)
	inset_shadow = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	featured = selected
	reload_routes()
	head.position.y = inset+84
	head.size = Vector2(390,414)
	add_child(head)
	head.draw.connect(paint_head)
	# Leave the next row's ears visible on compact phones. Tall screens
	# keep the extra space for scrolling instead of stretching the artwork.
	var room := bottom/scale.y-head.position.y
	var next_row := 144.0 + 10.0 + 36.0
	var arena_top := -30.0
	var shrink := clampf((room-148.0-next_row-arena_top)/268.0,0.68,0.94)
	# Distribute surplus height without changing the card or text size.
	var extra := clampf(room-148.0-next_row-arena_top-268.0*shrink,0.0,148.0)
	row_gap = roundf(extra*0.10)
	arena.position.y = arena_top + extra*0.40
	arena.size = Vector2(390,268)
	arena.scale = Vector2.ONE*shrink
	arena.position.x = 195*(1-shrink)
	head.add_child(arena)
	arena.draw.connect(paint_island)
	var wind := Lobby.Breeze.new()
	wind.position = Vector2(195,165)
	wind.scale = Vector2.ONE*0.52
	arena.add_child(wind)
	actor.mouse_filter = MOUSE_FILTER_IGNORE
	arena.add_child(actor)
	actor.draw.connect(paint_actor.bind(actor))
	for j in 2:
		button(arena,Rect2(16+j*310,117,48,49),cycle.bind(j*2-1),word("이전","Previous") if j==0 else word("다음","Next"))
	# LobbyPager reserves horizontal slider gestures for the child.
	var pad := HSlider.new()
	pad.modulate.a = 0
	pad.position = Vector2(70,42)
	pad.size = Vector2(241,213)
	pad.gui_input.connect(gesture)
	pad.accessibility_name = word("고양이 쓰다듬기 · 좌우로 넘기기","Pet or swipe to browse")
	arena.add_child(pad)
	card_y = 268*shrink + (arena_top + extra*0.65)
	button(head,Rect2(14,card_y,362,82),show_featured,tr("CHAR_INFO_TITLE"))
	for i in 3:
		filters.append(button(head,Rect2(15+120*i,card_y+row_gap+91,120,45),set_filter.bind(i),""))
	scroll.position = Vector2(13,head.position.y+card_y+2*row_gap+148)
	scroll.size = Vector2(364,maxf(64,bottom/scale.y-scroll.position.y))
	head.size.y = card_y+2*row_gap+148


	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	add_child(scroll)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",10+int(row_gap*0.5))
	scroll.add_child(grid)
	build_pop(view,safe)
	style_confirmation(view)
	set_filter(0)
func open_cat(id: String) -> void:
	host._on_tile_pressed(GameState.get_cat(id))

const Packs := preload("res://core/scripts/packages.gd")
const Coop := preload("res://mobile/coop/coop_cat.gd")
const LIME := Color("60efae")
const ICE := Color("e8f5ff")
var head := Control.new()
var arena := Control.new()
var actor := Control.new()
var model := Control.new()
var motion := PetMotion.new()
var row_gap := 0.0
var card_y := 268.0
var featured := ""
var pool: Array[String] = []
var period := -1
var gesture_x := 0.0
var clock := 0.0
var touched := -5.0
var compare := false
var exit_btn: Button
var shown_route := ""
var elapsed := 0.0
var last_skin := ""
var skin := {}

func reload_routes() -> void:
	pool = GameState.gacha_pool(GameState.GACHA_RANDOM)
	period = Ranks.week_id()

func route(id: String) -> String:
	if GameState.copies_left(id)<=0:
		return "full"
	if id in pool:
		return "draw"
	if GameState.is_package_cat(id) and GameState.package_item(Packs.KIND_CAT)==id:
		var t := GameState.package_tier(Packs.KIND_CAT)
		if t<=Packs.BUY_MAX and Bm.on_sale(Packs.sku_of(Packs.KIND_CAT,t)):
			return "pack"
	if GameState.battle_cats_on() and GameState.is_battle_cat(id) and GameState.battle_cat()==id:
		return "reward"
	return "off"

func source_name(k: String) -> String:
	match k:
		"draw": return word("이번 뽑기","In draw")
		"pack": return word("상점 패키지","Shop pack")
		"reward": return word("서바이벌","Survival")
		"full": return word("수집 완료","Complete")
	return word("기간 외","Unavailable")

func repaint() -> void:
	head.queue_redraw()
	arena.queue_redraw()
	actor.queue_redraw()

func set_filter(n: int) -> void:
	filter = n
	scroll.scroll_vertical = 0
	var first := ""
	for id in tiles:
		var has := GameState.is_unlocked(id)
		var show_it := n==0 or (n==1 and has) or (n==2 and not has)
		tiles[id].visible = show_it
		if show_it and first=="":
			first = id
	if first!="" and (not tiles.has(featured) or not tiles[featured].visible):
		select_preview(first)
	repaint()
	queue_redraw()

func select_preview(id: String) -> void:
	queued_pet = false
	var before := featured
	featured = id
	touched = -5
	for k in [before,id]:
		if tiles.has(k):
			tiles[k].queue_redraw()
	repaint()

func tile_pressed(id: String) -> void:
	if featured==id:
		open_cat(id)
	else:
		select_preview(id)

func show_featured() -> void:
	open_cat(featured)

func cycle(dir: int) -> void:
	var visible_ids := tiles.keys().filter(func(k): return tiles[k].visible)
	if visible_ids.is_empty():
		return
	var id: String = visible_ids[posmod(visible_ids.find(featured)+dir,visible_ids.size())]
	select_preview(id)
	scroll.ensure_control_visible(tiles[id])

func gesture(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			gesture_x = e.position.x
		elif absf(e.position.x-gesture_x)>32:
			cycle(1 if e.position.x<gesture_x else -1)
		else:
			pet()

func pet() -> void:
	var detail: bool = host._char_pop.visible
	var id := viewed if detail else featured
	if signature and id in PET_IDS and clock-touched < 1.24 and reaction_id==id and reaction_detail==detail:
		queued_pet = true
		return
	reaction_id = id
	reaction_detail = detail
	reaction_count += 1
	queued_pet = false
	touched = clock

func _process(delta: float) -> void:
	if not is_node_ready() or host==null or host._char_pop==null:
		return
	var detail: bool = host._char_pop.visible
	if not detail and not is_visible_in_tree():
		return
	clock += delta
	if queued_pet and clock-touched>=1.24:
		queued_pet = false
		if reaction_detail==detail and reaction_id==(viewed if detail else featured):
			pet()
	if fmod(clock,1.0)<delta and period!=Ranks.week_id():
		reload_routes()
		if is_visible_in_tree():
			enter()
		if detail:
			update_pop()
	elapsed += delta
	if elapsed<0.032:
		return
	elapsed = 0
	if detail:
		model.queue_redraw()
	elif not host._covering_page():
		actor.queue_redraw()

func wave(t: float) -> float:
	var n := sin(PI*clampf(t,0,1))
	return n*n

# Match the game's three breaths and stretch. Keep the feet fixed to the island.
func paint_actor(c: Control) -> void:
	var detail := c==model
	var id := viewed if detail else featured
	if id=="": return
	var level := stage-1 if detail else GameState.cat_tier(id)
	var has_reaction := id in PET_IDS
	var token := id+":"+str(level)
	if last_skin!=token:
		skin = GameState.cat_skin(id,level)
		last_skin = token
	var side := detail and compare
	var width := (86.0 if side else 119.0) if detail else 98.0
	if level>=2:
		width *= 0.91
	var foot := (Vector2(249,224) if side else Vector2(178,240)) if detail else Vector2(195,176-fall)
	var phase := fmod(clock,2.6)/2.6
	var rise := 0.047*sin(TAU*phase)
	var mix := smoothstep(0.0,0.21,phase)*(1-smoothstep(0.71,1.0,phase)) if fmod(clock,10.4)>=7.8 else 0.0
	var dip := wave((phase-0.21)/0.22)
	rise = lerpf(rise,-0.085*dip+0.074*wave((phase-0.43)/0.28),mix)
	var dt := clock-touched
	if reaction_id!=id or detail!=reaction_detail:
		dt = 5
	if has_reaction and signature and motion.reviewed_skin(skin):
		signature_pose(c,id,dt,width,foot)
		return
	var bounce := wave((dt-0.09)/0.48)
	var style := int(str(skin.get("sprite","char01")).trim_prefix("char"))%4
	var lean := 0.03*sin(clock*2.0+style)*float([0.15,0.3,1,0.55][style])
	lean += 0.11*sin(11*dt)*wave(dt/0.8)
	rise += -0.12*wave(dt/0.18)+0.08*bounce-0.10*wave((dt-0.48)/0.23)
	var jump := float([3,8,13,5][style])*bounce
	motion.ear_stretch = (wave((phase-0.39)/0.26)-0.78*dip-0.18*wave((phase-0.65)/0.12))*mix
	var flick := Coop._flick_pair(2,phase*2.6)
	motion.ear_flick = (Vector2(flick.y,flick.x) if int(clock/10.4)%2 else flick)*mix
	motion.ear_flick += Vector2.ONE*0.17*sin(dt*18)*wave(dt/0.73)
	motion.tail_lag = 0.10*sin(clock*3.5)+0.24*bounce
	motion._blink = maxf(0,0.16-fmod(clock+style,4.15)) if dt>0.16 else 0.16-dt
	var pose := Transform2D(Vector2(1-rise*0.45,0),Vector2(lean,1+rise),Vector2.ZERO)
	pose.origin = foot-pose.basis_xform(foot)-Vector2(0,jump)
	if not motion.reviewed_skin(skin) or not motion.paint(c,skin,width,foot,pose,0):
		c.draw_set_transform_matrix(pose)
		Player.paint_cat(c,foot-Vector2(0,width/2),width,0,true,false,skin)
	c.draw_set_transform(Vector2.ZERO)
	if dt<0.86:
		var pos := foot+Vector2(-width*0.58,-width*0.82-39*dt)
		c.draw_set_transform(pos,0,Vector2.ONE*minf(1.0,(0.86-dt)*6))
		heart(c,Vector2.ZERO,true,1.18)
		c.draw_set_transform(Vector2.ZERO)



func enter() -> void:
	queued_pet = false
	touched = -5
	reload_routes()
	featured = GameState.selected_cat
	last_skin = ""
	roster = GameState.design_cats()
	fresh.clear()
	for cat in roster:
		if GameState.is_unlocked(cat.id) and not known.has_section_key("seen",cat.id):
			fresh.append(cat.id)
	if not fresh.is_empty():
		filter = 0
		scroll.scroll_vertical = 0
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	tiles.clear()
	for group in 3:
		for cat in roster:
			var id := str(cat.id)
			var category := 0 if id in fresh else (1 if GameState.is_unlocked(id) else 2)
			if group != category:
				continue
			var b := button(grid,Rect2(),tile_pressed.bind(id),tr(str(cat.name)))
			b.custom_minimum_size = Vector2(115,144)
			b.draw.connect(draw_tile.bind(b,id))
			tiles[id] = b
	set_filter(filter)
	refresh()
	if not fresh.is_empty():
		reveal()

func reveal() -> void:
	await get_tree().create_timer(0.32).timeout
	if not is_visible_in_tree() or host._covering_page():
		return
	for id in fresh:
		var b: Button = tiles[id]
		known.set_value("seen",id,true)
		var tw := b.create_tween()
		tw.tween_method(func(t: float):
			b.set_meta("unlock",t)
			b.queue_redraw(),0.0,1.0,1.15)
	known.save(SEEN)

func refresh() -> void:
	last_skin = ""
	reload_routes()
	repaint()
	owned = 0
	for cat in roster:
		if GameState.is_unlocked(cat.id):
			owned += 1
	if selected != GameState.selected_cat:
		selected = GameState.selected_cat
		featured = selected
		set_filter(0)
		if host._char_pop.visible:
			host._close_char_pop()
		host._battle.queue_redraw()
		var tw := create_tween()
		tw.tween_method(land,42.0,0.0,0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(land,0.0,8.0,0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(land,8.0,0.0,0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for b in tiles.values():
		b.queue_redraw()
	if host._char_pop.visible:
		viewed = host._char_view
		stage = host._char_stage
		update_pop()
	queue_redraw()

func land(h: float) -> void:
	fall = h
	actor.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("e7f8ff"))
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,head.position.y+card_y+row_gap+122),false)
func heart(c: Control,p: Vector2,filled: bool,k: float) -> void:
	var points := PackedVector2Array()
	for v in [Vector2(0,-6),Vector2(3,-9),Vector2(7,-9.5),Vector2(10,-8),Vector2(11.5,-5),Vector2(11.5,-2),Vector2(10,1),Vector2(0,10.5),Vector2(-10,1),Vector2(-11.5,-2),Vector2(-11.5,-5),Vector2(-10,-8),Vector2(-7,-9.5),Vector2(-3,-9)]:
		points.append(p+k*v)
	c.draw_colored_polygon(points,Color("ff5079") if filled else WHITE)
	points.append(points[0])
	c.draw_polyline(points,INK,2*k,true)

func pill(c: Control,r: Rect2,s: String,col: Color,fs:=15,outline:=false) -> void:
	box(c,r,col,int(r.size.y/2),2 if outline else 0)
	label(c,s,r.grow(-3),fs)

func paint_island() -> void:
	var c := arena
	c.draw_texture_rect(Lobby.ISLAND,Rect2(84,157,222,111),false)
	for j in 2:
		var r := Rect2(18+310*j,119,44,44)
		browse_arrow(c,r,j==1,held(c,r))
		var p := Vector2(70,155) if j==0 else Vector2(302,102)
		for scale_factor in [1.0,0.69]:
			var pts := PackedVector2Array()
			for n in 8:
				pts.append(p+Vector2.RIGHT.rotated(n*PI/4)*scale_factor*(10 if n%2==0 else 4))
			c.draw_colored_polygon(pts,INK if scale_factor==1 else YELLOW)

func paint_head() -> void:
	var c := head
	pill(c,Rect2(275,8,98,29),word("수집  %d / %d","%d / %d")%[owned,roster.size()],YELLOW,16,true)
	var y := card_y
	var id := featured
	var has := GameState.is_unlocked(id)
	box(c,Rect2(14,y,362,82),WHITE,19,2,Color("bbdcff"))
	label(c,tr(str(GameState.get_cat(id).name)),Rect2(33,y+9,151,34),24,INK,false)
	var sub := word("미보유 · ","Locked · ")+source_name(route(id))
	if has:
		sub = (word("대표 · ","Main · ") if selected==id else word("보유 · ","Owned · "))+word("%d단계","Stage %d")%GameState.cat_grade(id)
	label(c,sub,Rect2(33,y+43,157,24),15,MUTED,false)
	var ready := GameState.can_upgrade_cat(id)
	var action := word("성장 정보","Growth") if has else word("자세히 보기","Details")
	face(c,Rect2(204,y+13,156,53),(tr("CHAR_UPGRADE") if ready else action)+"  ›",LIME if ready else YELLOW,19)
	box(c,Rect2(15,y+row_gap+91,360,45),Color("cde7ff"),23)
	var names := [word("전체","All"),word("보유","Owned"),word("미보유","Locked")]
	var nums := [roster.size(),owned,roster.size()-owned]
	for j in 3:
		var r := Rect2(18+j*118,y+row_gap+94,118,39)
		if j==filter:
			r = cap(c,r,YELLOW,19,filters[j].button_pressed)
		var s := "%s %d"%[names[j],nums[j]]
		filters[j].accessibility_name = s
		label(c,s,r.grow(-3),16,INK if j==filter else MUTED)



func counts(id: String) -> String:
	return "%d / %d"%[GameState.copies_have_raw(id),maxi(1,GameState.copies_need(id))]

func draw_tile(b: Button,id: String) -> void:
	var main := selected == id
	var has := GameState.is_unlocked(id)
	var t := float(b.get_meta("unlock",0.0 if id in fresh else 1.0))
	var glow := sin(PI*t)
	var r := Rect2(1,1,113,141)
	box(b,r,(YELLOW if main else (Color("b1f9ff") if id==featured else WHITE)).lerp(Color("fff183"),glow),20,3,Color("ffad08") if main else Color("bfdef7"))
	var art := GameState.cat_skin(id) if t>=0.25 else GameState.cat_shadow_skin(id)
	Player.paint_cat(b,Vector2(57,50-3*glow),47.0+glow*5,0.0,true,false,art)
	label(b,tr(str(GameState.get_cat(id).name)),Rect2(7,79,101,26),18)
	var k := route(id)
	var state := source_name(k)
	var tint: Color = {"draw":Color("d6ecff"),"pack":Color("efe1ff"),"reward":Color("fff0af")}.get(k,Color("edf1f7"))
	if has:
		state = (word("대표 · ","Main · ") if main else word("보유 · ","Owned · "))+word("%d단계","Stage %d")%GameState.cat_grade(id)
		tint = ICE
	pill(b,Rect2(13,106,89,23),state,tint,14)
	if has and t<0.42:
		var lift := 25*t if has else 0.0
		b.draw_arc(Vector2(96,16-lift),4.5,PI,TAU,16,INK,2.2,true)
		box(b,Rect2(88,16-lift,16,12),Color("c3d7ef"),4,2)
		b.draw_line(Vector2(96,20-lift),Vector2(96,24-lift),INK,2,true)
	elif GameState.can_upgrade_cat(id):
		b.draw_circle(Vector2(96,19),12,INK)
		b.draw_circle(Vector2(96,19),10,Color("54f39b"))
		b.draw_polyline(PackedVector2Array([Vector2(90,19),Vector2(96,13),Vector2(102,19)]),INK,3,true)
		b.draw_line(Vector2(96,13),Vector2(96,26),INK,3,true)
	elif main:
		Kit.draw_tex(b,"art_crown.png",Rect2(86,6,23,23))
	if t>0 and t<1:
		for i in 7:
			var p := Vector2(57,57)+Vector2.UP.rotated(i*TAU/7)*(32+21*t)
			b.draw_line(p-Vector2(5,0)*glow,p+Vector2(5,0)*glow,Color.ORANGE,2,true)
			b.draw_line(p-Vector2(0,6)*glow,p+Vector2(0,6)*glow,Color.ORANGE,2,true)

func build_pop(view: Vector2,safe: float) -> void:
	var root: Control = host._char_pop
	(root.get_meta("card") as Control).hide()
	pop.texture_filter = texture_filter
	pop.size = Vector2(356,684)
	var top := safe+81*scale.y
	var ratio := minf(scale.x,(view.y-top-15*scale.y)/684)
	pop.scale = Vector2.ONE*ratio
	pop.position = Vector2((view.x-pop.size.x*ratio)/2,top+(view.y-top-684*ratio)*0.5)
	root.add_child(pop)
	pop.draw.connect(draw_pop)
	model.mouse_filter = MOUSE_FILTER_IGNORE
	pop.add_child(model)
	model.draw.connect(paint_actor.bind(model))
	close_key(pop,host._close_char_pop)
	button(pop,Rect2(24,70,248,178),pet,word("쓰다듬기","Pet"))
	button(pop,Rect2(238,344,101,44),toggle_compare,word("성장 비교","Compare"))
	for i in 4:
		button(pop,Rect2(19+i*81,390,75,99),preview.bind(i+1),tr("CHAR_REWARD_STEP").format({"n":i+1}))
	primary = button(pop,Rect2(140,606,197,54),act,"")
	choose = button(pop,Rect2(19,606,112,54),host._open_feature_ask,tr("CHAR_FEATURE_SET_BTN"))
	exit_btn = button(pop,choose.get_rect(),host._close_char_pop,word("닫기","Close"))
	root.visibility_changed.connect(func():
		compare = false
		queued_pet = false
		touched = -5
		last_skin = ""
		if not root.visible:
			repaint())

func toggle_compare() -> void:
	compare = not compare
	if compare and stage==maxi(1,GameState.cat_grade(viewed)):
		preview(4 if stage<4 else 1)
	else:
		pop.queue_redraw()
		model.queue_redraw()

func preview(n: int) -> void:
	stage = n
	host._char_stage = n
	Sfx.play("click")
	pop.queue_redraw()
	model.queue_redraw()

func update_pop() -> void:
	reload_routes()
	shown_route = route(viewed)
	choose.visible = GameState.is_unlocked(viewed) and selected!=viewed
	exit_btn.visible = not choose.visible
	primary.disabled = GameState.cat_grade(viewed)>=GameState.GRADE_MAX or (shown_route=="off" and not GameState.cat_cards_ready(viewed))
	pop.queue_redraw()
	model.queue_redraw()

func act() -> void:
	if not host._char_pop.visible or viewed!=host._char_view or primary.disabled:
		return
	if GameState.cat_cards_ready(viewed):
		if GameState.gold<GameState.cat_upgrade_gold(viewed):
			host.wallet_help("cat",viewed,false,GameState.cat_upgrade_gold(viewed))
			return
		compare = false
		host._do_char_upgrade()
		return
	var before := shown_route
	update_pop()
	if before!=shown_route:
		return
	Sfx.play("click")
	host._close_char_pop()
	match shown_route:
		"pack":
			host._lobby_goto(host.TAB_SHOP,false)
			if host._store!=null:
				host._store.change(3)
				host._store.detail("pack",1)
		"reward": host._battle.reward_pressed.emit("multi")
		"draw":
			host._set_gacha_tab(0)
			if host._draw_book!=null: host._draw_book.refresh()
			host._lobby_goto(host.TAB_GACHA)

func draw_pop() -> void:
	if viewed=="": return
	var c := pop
	var id := viewed
	var cat := GameState.get_cat(id)
	var grade := GameState.cat_grade(id)
	var actual := maxi(1,grade)
	var full := grade>=GameState.GRADE_MAX
	box(c,Rect2(Vector2.ZERO,pop.size),WHITE,29,3,Color("bedfff"))
	label(c,tr(str(cat.name)),Rect2(64,14,147,38),25)
	pill(c,Rect2(210,20,78,27),word("미보유","Locked") if not grade else word("%d단계","Stage %d")%grade,ICE)
	box(c,Rect2(19,65,318,225),Color("f2e7ff") if compare else Color("fff5c9"),19)
	if compare:
		Player.paint_cat(c,Vector2(99,179),85,0,true,false,GameState.cat_skin(id,actual-1))
		label(c,"›",Rect2(164,147,28,43),29)
		pill(c,Rect2(40,246,120,30),word("현재 %d단계","Current %d")%actual if grade else word("첫 모습","First look"),WHITE)
	else:
		for n in 16:
			var p := Vector2(178,169)
			var a := n*TAU/16
			c.draw_polygon(PackedVector2Array([p,p+Vector2.RIGHT.rotated(a)*102,p+Vector2.RIGHT.rotated(a+0.19)*102]),PackedColorArray([WHITE,Color("ffffff44"),Color("ffffff44")]))
		for p in [Vector2(67,167),Vector2(270,130)]:
			for k in [1.0,0.72]:
				var pts := PackedVector2Array()
				for j in 8: pts.append(p+Vector2.RIGHT.rotated(j*PI/4)*k*(11 if j%2==0 else 4))
				c.draw_colored_polygon(pts,INK if k==1 else YELLOW)
	var badge := word("현재 모습","Current") if grade==stage else word("%d단계 미리보기","Stage %d preview")%stage
	pill(c,Rect2(191 if compare else 112,246,132,30),badge,YELLOW,15,true)
	var desc := tr("%s_DESC"%str(cat.name))
	var fs := 16
	var lines := PackedStringArray()
	while fs>=11:
		lines.clear()
		var current := ""
		for part in desc.split(" ",false):
			var candidate := (current+" "+part).strip_edges()
			if current!="" and UI.FONT.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,fs*2).x>604:
				lines.append(current)
				current = part
			else:
				current = candidate
		lines.append(current)
		if lines.size()<=2: break
		fs -= 1
	if lines.size()>2:
		lines = PackedStringArray([desc.left(desc.length()/2),desc.substr(desc.length()/2)])
	for j in lines.size():
		label(c,lines[j],Rect2(24,309-10*(lines.size()-1)+j*20,308,20),fs,MUTED)
	label(c,word("성장 모습","Growth"),Rect2(22,346,193,38),18,INK,false)
	face(c,Rect2(240,346,96,39),word("크게 보기","Enlarge") if compare else word("비교 보기","Compare"),BLUE if compare else WHITE,15)
	for i in 4:
		var x := 19+81*i
		var active := stage==i+1
		box(c,Rect2(x,390,75,99),Color("a4f5ff") if active else Color("edf5ff"),14,2 if active else 0,Color("42dbed") if active else Color("cee2f9"))
		Player.paint_cat(c,Vector2(x+37,430),40,0,true,false,GameState.cat_skin(id,i))
		label(c,word("%d단계","Stage %d")%(i+1),Rect2(x+4,455,67,24),15)
	box(c,Rect2(19,499,318,94),ICE,16)
	var ready := GameState.cat_cards_ready(id) and not full
	var action := ""
	if full:
		label(c,tr("CHAR_COPIES_MAX"),Rect2(30,516,296,57),18)
		action = tr("CHAR_UPGRADE_MAX")
	else:
		var need := maxi(1,GameState.copies_need(id))
		var ratio := clampf(float(GameState.copies_have_raw(id))/need,0,1)
		label(c,word("%d단계까지","To stage %d")%(grade+1) if grade else word("첫 만남까지","First meeting"),Rect2(33,505,126,26),16,INK,false)
		box(c,Rect2(160,513,91,11),WHITE,6,1)
		if ratio>0: box(c,Rect2(161,514,89*ratio,9),LIME,5)
		label(c,counts(id),Rect2(253,505,76,26),16)
		if grade:
			label(c,word("성장 비용","Upgrade"),Rect2(33,531,130,24),16,INK,false)
			Kit.draw_tex(c,"coin.png",Rect2(198,531,23,23))
			label(c,gold_cost(id),Rect2(221,531,105,24),16)
		var y := 559 if grade else 547
		var info := source_name(shown_route)
		match shown_route:
			"draw":
				info = word("이번 캐릭터 뽑기","Current cat draw")
				action = word("뽑기로 이동  ›","Go to draw  ›")
			"reward":
				info = word("서바이벌 보상","Survival rewards")
				action = word("보상 보기  ›","Rewards  ›")
			"pack": action = word("패키지 보기  ›","View pack  ›")
			"off":
				info = word("이번 기간에는 등장하지 않아요","Not available this period")
				action = word("현재 획득 불가","Unavailable")
		if ready:
			var low := GameState.gold<GameState.cat_upgrade_gold(id)
			action = gold_guide() if low else tr("CHAR_UPGRADE")+"  "+gold_cost(id)
			info = tr("UPG_NEED_GOLD").format({"g":GameState.cat_upgrade_gold(id)-GameState.gold}) if low else tr("CHAR_UPGRADE_READY")
		label(c,word("획득처","Source") if not ready else word("성장","Growth"),Rect2(33,y,64,25),16,INK,false)
		if not ready and shown_route in ["pack","draw","reward"]:
			var file := {"pack":"sky_prize.png","draw":"can.png","reward":"gift.png"}
			var icon_pos := Vector2(168,y+12)
			if shown_route=="draw":
				c.draw_texture_rect(preload("res://mobile/ui/classic/ball1.png"),Rect2(icon_pos-Vector2.ONE*11,Vector2.ONE*22),false)
			else:
				Kit.draw_tex(c,file[shown_route],Rect2(icon_pos-Vector2.ONE*12,Vector2.ONE*24))
			label(c,info,Rect2(185,y,141,25),15,MUTED,false)
		else:
			label(c,info,Rect2(99,y,225,25),15,MUTED)
	face(c,choose.get_rect(),word("대표 설정","Set main") if choose.visible else word("닫기","Close"),BLUE if choose.visible else WHITE,18)
	primary.accessibility_name = action
	face(c,primary.get_rect(),action,Color("d6e4ef") if primary.disabled else YELLOW,18)



func gold_cost(id: String) -> String:
	return Kit.commas(GameState.cat_upgrade_gold(id))+word(" 골드"," G")


# Preserve the title's existing save, voice, cancel and back-button handlers.
func style_confirmation(view: Vector2) -> void:
	var root: Control = host._feature_ask
	var body: Control = root.get_meta("body")
	var actions := body.find_children("*","Button",false,false)
	if actions.size()!=2:
		return
	(root.get_meta("card") as Control).hide()
	var panel := Control.new()
	panel.size = Vector2(354,306)
	panel.scale = scale
	panel.position = (view-panel.size*scale)*0.5
	root.add_child(panel)
	for i in 2:
		var original: Button = actions[i]
		button(panel,Rect2(18+163*i,226,155,55),func(): original.pressed.emit(),original.text)
	panel.draw.connect(func():
		box(panel,Rect2(0,0,354,306),WHITE,27,3,Color("c7edff"))
		label(panel,tr("CHAR_FEATURE_TITLE"),Rect2(29,16,296,38),26)
		Player.paint_cat(panel,Vector2(177,119),83,0.0,true,false,GameState.cat_skin(viewed))
		var title := tr(str(GameState.get_cat(viewed).name))
		label(panel,word(title+" 고양이를 대표로 설정할까요?",tr("CHAR_FEATURE_ASK")),Rect2(28,181,298,34),18)
		face(panel,Rect2(18,226,155,55),tr("UI_CANCEL"),WHITE)
		face(panel,Rect2(181,226,155,55),tr("CC_SAVE"),YELLOW))
	root.visibility_changed.connect(panel.queue_redraw)


# Shared touch roster.
const PET_IDS := [
	"black","cheese","sleepy","gray","pirate",
	"space","ninja","painter","prince","cow",
	"detective","mushroom","rockstar","mummy","gardener",
	"onsen","knight","cinema_clerk","acorn_fairy","astronomer",
	"cream","baker","wizard","robot","vampire"]
var signature := true
var queued_pet := false
var reaction_id := ""
var reaction_detail := false
var reaction_count := 0

class PetMotion extends "res://core/scripts/cat_squeeze.gd":
	var tail_wing := 0.0
	var hat_turn := 0.0
	var gaze := Vector2.ZERO
	var wing := 0.0
	var pixel_heart := false
	var happy := false
	var special := {}
	var props := {}
	var lens := 0.0
	var bell := 0.0
	func prop(key: String,pivot: Vector2,angle: float,offset := Vector2.ZERO) -> void:
		if absf(angle)<0.0001 and offset.is_zero_approx(): return
		var tf := Transform2D(angle,Vector2.ZERO)
		tf.origin = pivot-tf.basis_xform(pivot)+offset
		props[key] = tf
	func _select_parts(id: String, tier: int) -> void:
		if id == _actor and tier == _tier:
			return
		super(id,tier)
		special.clear()
		for part: Dictionary in _parts:
			var tile: Dictionary = part.tiles[0]
			special[Vector2i(tile.u,tile.v)] = part.key

	func _tile(ci: CanvasItem,tile: Dictionary,shift: Vector2,anchor: float,sy: float,half := 0,rim := 0.0,seam := 0.0) -> void:
		var key: String = special.get(Vector2i(tile.u,tile.v),"")
		if bell!=0 and key=="Cat_Prop_Chest":
			# Preserve the collar and swing just the pendant below its ring.
			var h := 0
			for cut in [212,218,224,231,239,250]:
				var y := float(tile.y)+h
				var w := float(tile.w)
				var top := bell*maxf(0,y-212)
				var bottom := bell*maxf(0,cut-212)
				var pts := PackedVector2Array([Vector2(tile.x+top,y),Vector2(tile.x+top+w,y),Vector2(tile.x+bottom+w,cut),Vector2(tile.x+bottom,cut)])
				var uv := PackedVector2Array()
				for q in [Vector2(0,h),Vector2(w,h),Vector2(w,cut-tile.y),Vector2(0,cut-tile.y)]:
					uv.append((q+Vector2(tile.u,tile.v))/_atlas.get_size())
				ci.draw_colored_polygon(pts,Color.WHITE,uv,_atlas)
				h = cut-int(tile.y)
			return
		if happy and key.begins_with("Cat_Eyes"):
			if key=="Cat_Eyes_Color":
				for x in [87,163]:
					if _actor=="char13":
						ci.draw_arc(Vector2(x,138),15,0.31,PI-0.31,18,Color("251937"),5,true)
					else:
						ci.draw_arc(Vector2(x,146),10,PI+0.15,TAU-0.15,16,Color("191327"),5.5,true)
			return
		if pixel_heart and key=="Cat_Eyes_Color":
			for x in [89,161]:
				var pattern := ["0110110","1111111","1111111","0111110","0011100","0001000"]
				for y in 6:
					for j in 7:
						if pattern[y][j]=="1":
							ci.draw_rect(Rect2(x-14+j*4,135+y*4,4.2,4.2),Color("27ffe4"))
			return
		if key=="Prop_Head" and absf(hat_turn)>0.0001:
			prop(key,Vector2(125,tile.y+tile.h-12),hat_turn)
		if props.has(key):
			# Pivot around the attachment, keeping the outline and fill together.
			var xf: Transform2D = props[key]
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var offset := corner*Vector2(tile.w,tile.h)
				pts.append(xf*(Vector2(tile.x,tile.y)+offset))
				uv.append((Vector2(tile.u,tile.v)+offset)/_atlas.get_size())
			ci.draw_colored_polygon(pts,Color.WHITE,uv,_atlas)
			if lens>0 and key=="Cat_Prop_Belly":
				var center: Vector2 = xf*Vector2(106,218)
				for eye: Dictionary in _parts:
					if not str(eye.key).begins_with("Cat_Eyes"): continue
					var part: Dictionary = eye.tiles[0]
					var size := Vector2(25 if eye.key=="Cat_Eyes_Color" else 8,part.h)
					var pos := Vector2(part.x,part.y)-Vector2(86,151)
					ci.draw_texture_rect_region(_atlas,Rect2(center+pos*1.5,size*1.5),Rect2(Vector2(part.u,part.v),size),Color(1,1,1,lens))
			return
		if (key=="Prop_Head" and wing!=0) or (key.begins_with("Cat_Tail") and tail_wing!=0):
			flap(ci,tile,key=="Prop_Head")
			return
		var offset := gaze if key.begins_with("Cat_Eyes") else Vector2.ZERO
		super(ci,tile,shift+offset,anchor,sy,half,rim,seam)

	func flap(ci: CanvasItem,tile: Dictionary,hat: bool) -> void:
		# Keep the ruby and the tail root stationary. Rotate only the outer wing tips.
		var center := Vector2(126,72) if hat else Vector2(255,187)
		var vertices := PackedVector2Array()
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		for j in 13:
			for i in 17:
				var delta := Vector2(tile.w*i/16.0,tile.h*j/12.0)
				var point := Vector2(tile.x,tile.y)+delta
				var x := point.x-center.x
				var mask := smoothstep(10,35,absf(x))
				if not hat:
					mask *= 1.0-smoothstep(192,211,point.y)
				var hinge := center+Vector2(signf(x)*11,0)
				var angle := (wing if hat else tail_wing)*mask*signf(x)
				vertices.append(hinge+(point-hinge).rotated(angle))
				uv.append((Vector2(tile.u,tile.v)+delta)/_atlas.get_size())
				if i and j:
					var k := vertices.size()-1
					indices.append_array(PackedInt32Array([k-18,k-17,k,k-18,k,k-1]))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(),indices,vertices,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),_atlas.get_rid())

func signature_pose(c: Control,id: String,dt: float,width: float,foot: Vector2) -> void:
	# Use the exact same body transform for the resting sample and every reaction frame.
	var m := motion
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var side := 1 if reaction_count%2 else -1
	m.ear_stretch = 0
	m.ear_flick = Vector2.ZERO
	m.tail_lag = 0.055*sin(clock*2.8)
	m._blink = 0
	var early := wave(dt/0.44)
	var reply := wave((dt-0.32)/0.49)
	var finish := wave((dt-0.72)/0.47)
	var hold := smoothstep(0.01,0.29,dt)*(1.0-smoothstep(0.68,1.10,dt))
	var glint := 0.0
	match id:
		"cream":
			var paw := smoothstep(0.06,0.34,dt)*(1.0-smoothstep(0.69,1.02,dt))
			var brush := wave((dt-0.33)/0.32)
			var lift := Vector3((-9+9*brush)*paw,(-49-10*brush)*paw,(-0.32+0.23*brush)*paw)
			if side>0:
				a = lift
			else:
				b = Vector3(-lift.x,lift.y,-lift.z)
			m._blink = 0.08*smoothstep(0.09,0.19,dt)*(1.0-smoothstep(0.73,0.84,dt))
			m.happy = m._blink>0.04
			m.ear_flick = Vector2(0.23*wave(dt/0.29),0.16*wave((dt-0.15)/0.34))
			if side<0: m.ear_flick = Vector2(m.ear_flick.y,m.ear_flick.x)
			m.tail_lag += 0.21*wave((dt-0.18)/0.89)
			m.hat_turn = 0.067*wave((dt-0.12)/0.34)*side
		"baker":
			var left := wave(dt/0.40)+0.82*wave((dt-0.54)/0.40)
			var right := wave((dt-0.26)/0.40)+0.65*wave((dt-0.79)/0.41)
			a = Vector3(8,-30,0.21)*left
			b = Vector3(-8,-30,-0.21)*right
			m.hat_turn = 0.063*(left-right)
			m.ear_flick = Vector2(0.11*right,0.11*left)
			m.tail_lag += 0.17*wave((dt-0.11)/0.61)-0.09*wave((dt-0.68)/0.54)
		"wizard":
			var cast := smoothstep(0.08,0.41,dt)*(1.0-smoothstep(0.62,1.02,dt))
			a = Vector3(20,-38,0.46)*cast
			b = Vector3(-9,-14,-0.21)*wave((dt-0.23)/0.77)
			m.gaze = Vector2(-5,4)*wave(dt/0.92)
			m.hat_turn = -0.065*wave((dt-0.16)/0.67)
			m.ear_flick = Vector2(0.18,0.09)*wave((dt-0.22)/0.48)
			m.tail_lag -= 0.23*wave((dt-0.11)/1.07)
			glint = wave((dt-0.27)/0.68)
		"robot":
			m.hat_turn = -0.145*wave(dt/0.25)+0.086*wave((dt-0.24)/0.24)-0.035*wave((dt-0.47)/0.20)
			m.pixel_heart = dt>0.23 and dt<0.92
			m._blink = 0.08*(wave((dt-0.09)/0.18)+wave((dt-0.89)/0.16))
			m.tail_lag += 0.18*wave((dt-0.17)/0.42)-0.11*wave((dt-0.58)/0.45)
			a = Vector3(7,-12,0.13)*wave((dt-0.19)/0.53)
			b = Vector3(-7,-12,-0.13)*wave((dt-0.22)/0.53)
			m.ear_flick = Vector2(0.13,0.13)*wave((dt-0.18)/0.24)
		"vampire":
			var beat := func(s: float) -> float:
				return -0.29*wave(s/0.32)+0.12*wave((s-0.28)/0.19)-0.20*wave((s-0.45)/0.32)
			m.wing = beat.call(dt-0.08)
			m.tail_wing = beat.call(dt-0.23)
			m.ear_flick = Vector2(0.23*wave(dt/0.36),0.21*wave((dt-0.11)/0.36))
			m.tail_lag += 0.20*wave((dt-0.12)/0.88)
			m.gaze = Vector2(4,-4)*wave((dt-0.03)/0.82)
			m._blink = 0.08*wave((dt-0.86)/0.22)
			b = Vector3(-7,-19,-0.20)*wave((dt-0.28)/0.68)
		"black":
			# Push the glasses up at the temple. Keep the badge in place.
			var adjust := wave((dt-0.16)/0.58)
			b = Vector3(9,-81,-0.24)*hold
			m.prop("Prop_Face",Vector2(125,142),-0.045*adjust,Vector2(0,-9*adjust))
			m.gaze = Vector2(3,-5)*adjust
			m.ear_flick.x = 0.27*reply
			m.tail_lag -= 0.14*finish
		"cheese":
			var l := wave(dt/0.29)+wave((dt-0.46)/0.29)
			var r := wave((dt-0.23)/0.29)+wave((dt-0.69)/0.29)
			a = Vector3(34,-8,0.21)*hold+Vector3(2,-20,0.1)*l
			b = Vector3(-34,-8,-0.21)*hold+Vector3(-2,-20,-0.1)*r
			m.gaze = Vector2(3*(r-l),5*hold)
			m.ear_flick = Vector2(l,r)*0.12
			m.tail_lag += 0.10*(r-l)
		"sleepy":
			var yawn := wave((dt-0.05)/1.1)
			a = Vector3(39,-47,0.40)*yawn
			b = Vector3(-7,-12,-0.1)*finish
			m.prop("Prop_Head",Vector2(125,90),0.038*yawn,Vector2(0,6*yawn))
			m.prop("Cat_Mouse",Vector2(125,160),0,Vector2(0,4*yawn))
			m.ear_flick = Vector2(0.23,0.19)*yawn
			m.tail_lag -= 0.18*yawn
		"gray":
			var read := wave((dt-0.06)/0.99)
			m.gaze = Vector2(5*(reply-early),5*read)
			m.prop("Cat_Prop_Belly",Vector2(125,268),0.076*(reply-early),Vector2(0,-14*read))
			m.prop("Prop_Face",Vector2(125,135),0,Vector2(0,4*read))
			a = Vector3(23,-17,0.14)*read
			b = Vector3(-25,-24,-0.18)*read
			m.ear_flick.y = 0.20*finish
		"pirate":
			var salute := smoothstep(0.02,0.31,dt)*(1-smoothstep(0.62,0.98,dt))
			a = Vector3(-17,-113,-0.62)*salute
			m.hat_turn = 0.042*reply
			m.ear_flick.y = 0.18*finish
			m.gaze = Vector2(2,-5)*salute
			m.tail_lag -= 0.26*wave(dt/0.8)
		"space":
			var orbit := wave((dt-0.12)/0.98)
			m.prop("Cat_Prop_Belly",Vector2(125,243),0.10*(reply-finish),Vector2(0,-14*orbit))
			m.hat_turn = 0.063*(early-reply)
			m.gaze = Vector2(5*(reply-early),-5*orbit)
			m.ear_flick = Vector2(early,reply)*0.21
			a = Vector3(-10,-29,-0.32)*orbit
			b = Vector3(10,-29,0.32)*orbit
			m.tail_lag += 0.20*finish
		"ninja":
			var guard := smoothstep(0.03,0.21,dt)*(1-smoothstep(0.67,1.02,dt))
			a = Vector3(42,-43,0.54)*guard
			b = Vector3(-42,-28,-0.52)*guard
			m.gaze = Vector2(6*(early-reply),0)
			m.ear_flick = Vector2(reply,early)*0.22
			m.tail_lag -= 0.23*guard
		"painter":
			var stroke := wave((dt-0.04)/0.86)
			m.prop("Cat_Prop_Belly",Vector2(120,247),-0.19*stroke+0.08*finish)
			b = Vector3(-19,-43,-0.42)*stroke+Vector3(9,-15,0.12)*finish
			m.gaze = Vector2(5,3)*stroke
			m.prop("Prop_Head",Vector2(79,91),-0.09*reply)
			m.ear_flick.y = 0.21*finish
			m.tail_lag += 0.17*reply
		"prince":
			var greet := wave((dt-0.06)/1.07)
			a = Vector3(-10,-47,-0.23)*hold
			a.z += 0.25*(early-reply)
			m.hat_turn = 0.074*greet-0.035*finish
			m._blink = 0.08*wave((dt-0.18)/0.35)
			m.happy = m._blink>0.035
			m.ear_flick = Vector2(0.11,0.14)*greet
			m.tail_lag += 0.23*greet
		"cow":
			var ring := 0.24*early-0.18*reply+0.09*finish
			m.bell = ring
			m.prop("Cat_Nose",Vector2.ZERO,0,Vector2(0,-3*(early+finish)))
			a = Vector3(34,-27,0.44)*early
			m.ear_flick = Vector2(reply,finish)*0.31
			m.tail_lag -= 0.27*reply
		"detective":
			var inspect := smoothstep(0,0.35,dt)*(1.0-smoothstep(0.72,1.1,dt))
			m.prop("Cat_Prop_Belly",Vector2(167,259),-0.07*inspect,Vector2(-17,-70)*inspect)
			m.lens = smoothstep(0.70,0.98,inspect)
			b = Vector3(-34,-48,-0.35)*inspect
			m.gaze = Vector2(-4,2)*inspect
			m.ear_flick.y = 0.23*reply
			m.hat_turn = -0.039*inspect
			m.tail_lag += 0.14*finish
		"mushroom":
			var cradle := wave((dt-0.03)/1.08)
			b = Vector3(-26,-32,-0.25)*cradle
			a = Vector3(8,-14,0.16)*reply
			m.gaze = Vector2(5,5)*cradle
			m.hat_turn = 0.05*(early-reply)
			m.ear_flick.x = 0.24*finish
			m.tail_lag -= 0.22*cradle
		"rockstar":
			var strum := wave(dt/0.37)+0.8*wave((dt-0.41)/0.34)+0.56*wave((dt-0.78)/0.32)
			a = Vector3(41,-12,0.29)*hold+Vector3(0,-32,-0.45)*strum
			b = Vector3(-6,-39,-0.24)*hold
			m.prop("Cat_Prop_Belly",Vector2(110,239),-0.081*strum)
			m.hat_turn = -0.115*strum
			m.ear_flick.y = 0.18*strum
			m.tail_lag += 0.14*strum
		"mummy":
			var peek := wave((dt-0.09)/0.82)
			a = Vector3(27,-61,0.43)*peek
			b = Vector3(-30,-53,-0.35)*wave((dt-0.23)/0.81)
			m.gaze = Vector2(4*(early-finish),4*peek)
			m.gaze.y += 2*reply
			m.ear_flick = Vector2(0.20*reply,0.25*finish)
			m.tail_lag += 0.22*finish
		"gardener":
			var bloom := wave((dt-0.17)/0.93)
			m.prop("Cat_Prop_Belly",Vector2(125,277),0.066*(early-finish),Vector2(0,-10*bloom))
			a = Vector3(21,-22,0.27)*bloom
			b = Vector3(-23,-20,-0.26)*bloom
			m.gaze = Vector2(0,5)*bloom
			m.ear_flick = Vector2(0.15,0.18)*reply
			m.tail_lag += 0.16*bloom
		"onsen":
			var soak := wave(dt/1.21)
			m.prop("Prop_Head",Vector2(125,74),0.061*soak)
			a = Vector3(25,-28,0.24)*soak
			b = Vector3(-25,-28,-0.24)*soak
			m.ear_flick = Vector2(0.23,0.22)*soak
			m.tail_lag -= 0.21*soak
		"knight":
			var block := smoothstep(0.02,0.23,dt)*(1.0-smoothstep(0.62,1.02,dt))
			m.prop("Cat_Prop_Belly",Vector2(125,228),0.057*reply,Vector2(0,-29*block))
			a = Vector3(20,-29,0.37)*block
			b = Vector3(-20,-29,-0.37)*block
			m.gaze = Vector2(0,-4)*block
			m.tail_lag -= 0.20*early
			m.ear_flick = Vector2(0.12,0.12)*finish
		"cinema_clerk":
			var pop := wave((dt-0.16)/0.39)+0.53*wave((dt-0.59)/0.38)
			m.prop("Cat_Prop_Belly",Vector2(125,265),0.06*(early-reply),Vector2(0,-9*pop))
			m.hat_turn = -0.092*pop
			a = Vector3(24,-19,0.20)*pop
			b = Vector3(-23,-19,-0.18)*pop
			m.ear_flick = Vector2(pop,reply)*0.17
			m.tail_lag -= 0.27*reply
		"acorn_fairy":
			var hug := wave((dt-0.06)/1.06)
			a = Vector3(29,-24,0.31)*hug
			b = Vector3(-30,-26,-0.29)*hug
			m.prop("Cat_Prop_Belly",Vector2(124,263),-0.08*hug,Vector2(0,-9*hug))
			m.hat_turn = 0.09*(early-reply)
			m.ear_flick = Vector2(early,finish)*0.20
			m.tail_lag -= 0.24*hug
			m.gaze = Vector2(0,4)*hug
		"astronomer":
			var aim := wave((dt-0.03)/1.13)
			m.prop("Cat_Prop_Belly",Vector2(127,272),-0.14*aim)
			m.gaze = Vector2(5,-6)*aim
			a = Vector3(21,-18,0.13)*aim
			b = Vector3(-18,-41,-0.42)*aim
			m.hat_turn = 0.06*reply
			m.ear_flick.y = 0.20*early
			m.tail_lag -= 0.27*aim
	m.paw_pose.assign([a,b])
	m.paint(c,skin,width,foot,Transform2D.IDENTITY,0)
	c.draw_set_transform(foot-Vector2(125,285)*width/194.0,0,Vector2.ONE*width/194.0)
	if glint>0.02:
		# The sparkle is local to the orb, or to the raised paw before the orb unlocks.
		var p := Vector2(138,220) if int(skin.tier)>=2 else Vector2(55+a.x,201+a.y)
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-15)*glint,p+Vector2(3,-3)*glint,p+Vector2(12,0)*glint,p+Vector2(3,3)*glint,p+Vector2(0,15)*glint,p+Vector2(-3,3)*glint,p+Vector2(-12,0)*glint,p+Vector2(-3,-3)*glint]),Color("fffbd3"))
	c.draw_set_transform(Vector2.ZERO)
	m.bell = 0
	m.lens = 0
	m.props.clear()
	m.paw_pose.clear()
	m.pixel_heart = false
	m.happy = false
	m.wing = 0
	m.tail_wing = 0
	m.hat_turn = 0
	m.gaze = Vector2.ZERO
