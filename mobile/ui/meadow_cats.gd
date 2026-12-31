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
const Pet := preload("res://mobile/ui/meadow_pet.gd")
const PET_IDS := Pet.PET_IDS
var portrait := Pet.new()
var motion := portrait.motion
var row_gap := 0.0
var card_y := 268.0
var featured := ""
var pool: Array[String] = []
var period := -1
var gesture_x := 0.0
var clock := 0.0
var touched := -5.0
var signature := true
var queued_pet := false
var reaction_id := ""
var reaction_detail := false
var reaction_count := 0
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
	if signature and id in PET_IDS and clock-touched < Pet.DURATION and reaction_id==id and reaction_detail==detail:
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
	if not detail and (not is_visible_in_tree() or host._pager.page != host.TAB_CHARS):
		return
	clock += delta
	if queued_pet and clock-touched>=Pet.DURATION:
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
	var dt := clock-touched
	if reaction_id!=id or detail!=reaction_detail:
		dt = Pet.DURATION + clock
	if has_reaction and signature and motion.reviewed_skin(skin):
		portrait.paint(c,id,skin,dt,width,foot,clock,reaction_count)
		return
	var phase := fmod(clock,2.6)/2.6
	var rise := 0.047*sin(TAU*phase)
	var mix := smoothstep(0.0,0.21,phase)*(1-smoothstep(0.71,1.0,phase)) if fmod(clock,10.4)>=7.8 else 0.0
	var dip := wave((phase-0.21)/0.22)
	rise = lerpf(rise,-0.085*dip+0.074*wave((phase-0.43)/0.28),mix)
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
			r = cap(c,r,YELLOW,19,UI.press_depth(filters[j]))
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
