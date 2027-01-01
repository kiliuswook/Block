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
	portrait.motion = PreviewMotion.new()
	motion = portrait.motion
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
	arena.position = Vector2(-41,-28)
	arena.size = Vector2(390,268)
	arena.scale = Vector2.ONE*0.65
	head.add_child(arena)
	arena.draw.connect(paint_island)
	var wind := Lobby.Breeze.new()
	wind.position = Vector2(195,165)
	wind.scale = Vector2.ONE*0.52
	arena.add_child(wind)
	actor.mouse_filter = MOUSE_FILTER_IGNORE
	actor.position = Vector2(80,42)
	actor.size = Vector2(230,200)
	previous_actor.mouse_filter = MOUSE_FILTER_IGNORE
	previous_actor.pivot_offset = Vector2(115,134)
	previous_actor.hide()
	arena.add_child(previous_actor)
	previous_actor.draw.connect(paint_previous)
	arena.add_child(actor)
	actor.draw.connect(paint_actor.bind(actor))
	# LobbyPager reserves horizontal slider gestures for the child.
	var pad := HSlider.new()
	pad.modulate.a = 0
	pad.position = Vector2(70,42)
	pad.size = Vector2(241,213)
	pad.gui_input.connect(gesture)
	pad.accessibility_name = word("고양이 쓰다듬기 · 좌우로 넘기기","Pet or swipe to browse")
	arena.add_child(pad)
	for i in 3:
		filters.append(button(head,Rect2(15+120*i,0,120,45),set_filter.bind(i),""))
	scroll.position.x = 13
	scroll.size.x = 364
	bind_shelf(head,scroll,bottom/scale.y,show_featured,layout_shelf)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	add_child(scroll)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",9)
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
var previous_actor := Control.new()
var model := Control.new()
const Pet := preload("res://mobile/ui/meadow_pet.gd")
const PET_IDS := Pet.PET_IDS
# Animate newly visible accessories locally. The shared pet rig keeps its idle and touch pose.
class PreviewMotion extends Pet.PetMotion:
	var reveal := 1.0
	var added := {}
	func _select_parts(id: String, tier: int) -> void:
		if id == _actor and tier == _tier:
			return
		var before := {}
		var switching := id==_actor and reveal<1.0
		if switching:
			for part: Dictionary in _parts:
				before[part.key] = true
		super(id,tier)
		added.clear()
		if switching:
			for part: Dictionary in _parts:
				if not before.has(part.key):
					added[part.key] = true

	func _tile(ci: CanvasItem,tile: Dictionary,shift: Vector2,anchor: float,sy: float,half := 0,rim := 0.0,seam := 0.0) -> void:
		if reveal<1.0 and added.has(special.get(Vector2i(tile.u,tile.v),"")):
			shift.y += 8.0*(1.0-reveal)-3.0*sin(PI*reveal)
		super(ci,tile,shift,anchor,sy,half,rim,seam)

var stage_pulse := preload("res://mobile/ui/meadow_stage_pulse.gd").new()
var reveal_at := -5.0
var reference := Pet.new()
var compare_left := Control.new()
var portrait := Pet.new()
var motion := portrait.motion
var filter_y := 0.0

func layout_shelf() -> void:
	filter_y = shelf_layout(0,154,scroll,filters)
	head.size.y = filter_y+57
	fold_pose(arena,Vector2(195,152),0.65)
	if fold_amount==0: arena.position = Vector2(-41,-28)
	head.queue_redraw()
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

func repaint() -> void:
	head.queue_redraw()
	arena.queue_redraw()
	actor.queue_redraw()

func set_filter(n: int) -> void:
	begin_filter(filter,n,scroll,grid,tiles,draw_tile,head)
	filter = n
	scroll.scroll_vertical = 0
	var first := ""
	for id in tiles:
		var has := GameState.is_unlocked(id)
		var show_it := n==0 or (n==1 and has) or (n==2 and not has)
		tiles[id].visible = show_it
		if show_it and first=="":
			first = id
	filter_rows(grid,tiles,draw_tile,false)
	if first!="" and (not tiles.has(featured) or not tiles[featured].visible):
		select_preview(first)
	repaint()
	queue_redraw()

func select_preview(id: String) -> void:
	queued_pet = false
	var before := featured
	featured = id
	touched = -5
	if before!=id: swap_preview(before)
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
		if viewed!="" and GameState.cat_grade(viewed)==GameState.GRADE_MAX and fmod(clock,3.0)<0.95:
			pop.queue_redraw()
		model.queue_redraw()
	elif not host._covering_page():
		actor.queue_redraw()

func wave(t: float) -> float:
	var n := sin(PI*clampf(t,0,1))
	return n*n

# Match the game's three breaths and stretch. Keep the feet fixed to the island.
func paint_previous() -> void:
	if swap_old!="": paint_actor(previous_actor,swap_old)

func swap_frame(t: float) -> void:
	super.swap_frame(t)
	var z := swap_out()
	previous_actor.visible = z<1
	previous_actor.position = Vector2(80,42+6*z/arena.scale.y)
	previous_actor.scale = Vector2.ONE*(1-0.18*z)
	previous_actor.self_modulate.a = 1.0-smoothstep(0,0.23,t)
	if t==0: previous_actor.queue_redraw()
	# Drop vertically, compress once about the feet, then settle on the island.
	var u := clampf((t-0.15)/0.85,0,1)
	var down := minf(1,u/0.59)
	var settle := maxf(0,(u-0.59)/0.41)
	var height := 22.0*(1.0-down*down)
	var impact := sin(PI*minf(1,settle/0.68))
	var stretch := 0.035*sin(PI*down) - 0.066*impact
	stretch += 0.012*sin(PI*clampf((settle-0.62)/0.38,0,1))
	actor.pivot_offset = Vector2(115,134)
	actor.scale = Vector2(1.0-0.6*stretch,1.0+stretch) * (1.0 - 0.22 * (1.0-down*down))
	actor.position = Vector2(80,42-height/arena.scale.y)
	actor.self_modulate.a = smoothstep(0.0,0.28,u)
	head.queue_redraw()

func paint_actor(c: Control,previous := "") -> void:
	var detail := c==model
	var id := previous if previous!="" else (viewed if detail else featured)
	if id=="": return
	var level := stage-1 if detail else GameState.cat_tier(id)
	var has_reaction := id in PET_IDS
	var token := id+":"+str(level)
	if last_skin!=token:
		skin = GameState.cat_skin(id,level)
		last_skin = token
	var width := lerpf(114.0,86.0,compare_mix) if detail else 106.0
	var foot := Vector2(178,240).lerp(Vector2(249,224),compare_mix) if detail else Vector2(115,134-fall)
	var rig := motion as PreviewMotion
	rig.reveal = smoothstep(0.0,0.18,clock-reveal_at) if detail else 1.0
	var dt := clock-touched
	if reaction_id!=id or detail!=reaction_detail:
		dt = Pet.DURATION + clock
	if detail and compare_left.visible: compare_left.queue_redraw()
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
	finish_filter(filter)
	if swap_t<1: swap_preview("")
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
		unfold()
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
			b.custom_minimum_size = Vector2(115,121)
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
		if filter==2: set_filter(0)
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
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,head.position.y+filter_y+75),false)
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
# A short cubic arc softens only the five outer tips.
var star_path := PackedVector2Array()
func stars(c: Control,center: Vector2,grade: int,radius: float,shine := false) -> void:
	if star_path.is_empty():
		for i in 5:
			var tip := Vector2.UP.rotated(i*TAU/5)
			var a := tip.rotated(-PI/5)*0.52
			var b := tip.rotated(PI/5)*0.52
			star_path.append(a)
			for j in 5:
				star_path.append(tip.lerp(a,0.17).bezier_interpolate(tip,tip,tip.lerp(b,0.17),j/4.0))
		star_path.append(star_path[0])
	for i in GameState.GRADE_MAX:
		var filled := i<grade
		var pulse := wave(fmod(clock+3.0-i*0.11,3.0)/0.52) if shine else 0.0
		c.draw_set_transform(center+Vector2((i-1.5)*radius*2.16,0),0,Vector2.ONE*radius*(1+0.1*pulse))
		c.draw_colored_polygon(star_path,YELLOW.lerp(WHITE,pulse*0.6) if filled else Color("e4effb"))
		c.draw_polyline(star_path,INK if filled else Color("8eaccd"),0.105 if filled else 0.072,true)
	c.draw_set_transform(Vector2.ZERO)

func paint_head() -> void:
	var c := head
	var id := featured
	var has := GameState.is_unlocked(id)
	var ready := GameState.can_upgrade_cat(id)
	var action := word("성장 정보","Growth") if has else word("자세히 보기","Details")
	if ready: action = tr("CHAR_UPGRADE")
	var title := tr(str(GameState.get_cat(id).name))
	var grade := GameState.cat_grade(id)
	shelf_card(c,0,title,str(grade),"",action,LIME if ready else YELLOW)
	detail_key.accessibility_name = title+" "+(word("성장 %d단계","Growth stage %d")%grade if has else word("미보유","Locked"))+" "+action
	if fold_amount==0:
		swap_stars(c,Vector2(86,59),37)
	if fold_amount==1: paint_small_icon(c)
	box(c,Rect2(15,filter_y,360,45),Color("cde7ff"),23)
	paint_filters(c,filter_y,filters,filter,[roster.size(),owned,roster.size()-owned],3)



# Keep the shared shelf tween and its offscreen card, changing only cat content.
func draw_card(c: Control,_y: float,title: String,sub: String,_count: String,action: String,tint: Color,folded: bool) -> void:
	var grade := int(sub)
	if folded:
		box(c,Rect2(14,0,362,66),WHITE,16,2,Color("badcff"))
		label(c,title,Rect2(78,5,129,29),19,INK,false)
		face(c,Rect2(212,9,113,48),action,tint,16)
		label(c,"▼",Rect2(328,8,45,46),16)
		if c==fold_card and fold_amount>=0.72: paint_small_icon(c)
	else:
		box(c,Rect2(169,2,207,139),WHITE,18,2,Color("badcff"))
		var age := swap_t*SWAP_TIME
		var outgoing := age<0.055
		var opacity := 1-age/0.055 if outgoing else minf(1,(age-0.055)/0.075)
		last_title = title
		label(c,swap_title if outgoing else title,Rect2(177,10,191,31),23,Color(INK,opacity))
		face(c,Rect2(180,85,184,46),action+"  ›",tint,18)
	var at := Vector2(116,44) if folded else Vector2(272,60)
	if grade>0:
		stars(c,at,grade,8.5 if folded else 11.0)
	else:
		Kit.draw_tex(c,"art_lock.png",Rect2(at-Vector2.ONE*10,Vector2.ONE*20))

func paint_small_icon(c: Control) -> void:
	var id := featured
	var q := swap_in()
	var lift := 9*sin(PI*minf(1,q/0.74))
	var outgoing := swap_t<0.18
	var width := 38.0*(1-0.18*swap_out() if outgoing else 1-0.2*pow(1-q,3))
	Player.paint_cat(c,Vector2(46,32-lift),width,0,true,false,GameState.cat_skin(swap_old if outgoing else id))
	swap_stars(c,Vector2(46,32),41,0.49)

func counts(id: String) -> String:
	return "%d / %d"%[GameState.copies_have_raw(id),maxi(1,GameState.copies_need(id))]

func draw_tile(b: Control,id: String) -> void:
	var main := selected == id
	var has := GameState.is_unlocked(id)
	var t := float(b.get_meta("unlock",0.0 if id in fresh else 1.0))
	var glow := sin(PI*t)
	var r := Rect2(1,1,113,118)
	box(b,r,(YELLOW if main else (Color("b1f9ff") if id==featured else (WHITE if has else Color("eff6ff")))).lerp(Color("fff183"),glow),20,3,Color("ffad08") if main else Color("bfdef7"))
	var art := GameState.cat_skin(id) if t>=0.25 else GameState.cat_shadow_skin(id)
	Player.paint_cat(b,Vector2(57,39-3*glow),43.0+glow*5,0.0,true,false,art)
	var title := tr(str(GameState.get_cat(id).name))
	if not has:
		box(b,Rect2(18,5,78,70),Color("b1f9ff38" if id==featured else "eff6ff38"),12)
	label(b,title,Rect2(7,65 if has else 77,101,23),17)
	var grade := GameState.cat_grade(id)
	b.accessibility_name = title+" "+(word("성장 %d단계","Growth stage %d")%grade if has else word("미보유","Locked"))
	if has:
		stars(b,Vector2(57,100),grade,8.3)
	if not has:
		Kit.draw_tex(b,"art_lock.png",Rect2(90,8,17,17))
	elif t<0.42:
		var lift := 25*t if has else 0.0
		b.draw_arc(Vector2(96,16-lift),4.5,PI,TAU,16,INK,2.2,true)
		box(b,Rect2(88,16-lift,16,12),Color("c3d7ef"),4,2)
		b.draw_line(Vector2(96,20-lift),Vector2(96,24-lift),INK,2,true)
	elif GameState.can_upgrade_cat(id):
		if main: Kit.draw_tex(b,"art_crown.png",Rect2(6,6,23,23))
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

func request_close() -> void:
	dialog.dismiss(host._close_char_pop)

func build_pop(view: Vector2,safe: float) -> void:
	var root: Control = host._char_pop
	(root.get_meta("card") as Control).hide()
	pop.texture_filter = texture_filter
	pop.size = Vector2(356,684)
	var top := safe+81*scale.y
	var ratio := minf(scale.x,(view.y-top-15*scale.y)/684)
	pop.scale = Vector2.ONE*ratio
	pop.position = Vector2((view.x-pop.size.x*ratio)/2,top+(view.y-top-684*ratio)*0.5)
	dialog.mount(root,pop,request_close)
	pop.draw.connect(draw_pop)
	model.mouse_filter = MOUSE_FILTER_IGNORE
	compare_left.mouse_filter = MOUSE_FILTER_IGNORE
	compare_left.hide()
	pop.add_child(compare_left)
	compare_left.draw.connect(paint_reference)
	pop.add_child(model)
	model.draw.connect(paint_actor.bind(model))
	pop.add_child(stage_pulse)
	close_key(pop,request_close)
	button(pop,Rect2(24,70,248,178),pet,word("쓰다듬기","Pet"))
	button(pop,Rect2(238,344,101,44),toggle_compare,word("성장 비교","Compare"))
	for i in 4:
		button(pop,Rect2(19+i*81,390,75,99),preview.bind(i+1),tr("CHAR_REWARD_STEP").format({"n":i+1}))
	primary = button(pop,Rect2(140,606,197,54),act,"")
	choose = button(pop,Rect2(19,606,112,54),host._open_feature_ask,tr("CHAR_FEATURE_SET_BTN"))
	exit_btn = button(pop,choose.get_rect(),request_close,word("닫기","Close"))
	root.visibility_changed.connect(func():
		compare = false
		reset_comparison(false)
		compare_left.hide()
		reveal_at = -5.0
		queued_pet = false
		touched = -5
		last_skin = ""
		if not root.visible:
			repaint())

func paint_reference() -> void:
	if viewed=="": return
	var grade := GameState.cat_grade(viewed)
	var actual := maxi(1,grade)
	reference.paint(compare_left,viewed,GameState.cat_skin(viewed,actual-1),Pet.DURATION+clock,86,Vector2(99,224),clock,0)
	compare_left.draw_set_transform(Vector2.ZERO)
	pill(compare_left,Rect2(40,246,120,30),word("현재 %d단계","Current %d")%actual if grade else word("첫 모습","First look"),WHITE,15,true)

func update_comparison() -> void:
	var q := smoothstep(0.20,0.94,compare_mix)
	compare_left.visible = q>0
	compare_left.modulate.a = q
	compare_left.position.x = -19*(1-q)
	compare_left.scale = Vector2.ONE*(0.88+0.12*q)
	compare_left.pivot_offset = Vector2(99,224)
	pop.queue_redraw()
	model.queue_redraw()

func toggle_compare() -> void:
	stage_pulse.cancel()
	compare = not compare
	if compare and stage==maxi(1,GameState.cat_grade(viewed)):
		preview(4 if stage<4 else 1)
		stage_pulse.cancel()
	animate_comparison(compare,update_comparison)

func preview(n: int) -> void:
	if compare_motion:
		reset_comparison(compare)
		update_comparison()
	if n!=stage:
		reveal_at = -5.0 if UI.Motion._skip() else clock
		if not UI.Motion._skip():
			stage_pulse.cat(str(GameState.get_cat(viewed).get("char","")),maxi(stage,n),n,compare)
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
		reset_comparison(false)
		update_comparison()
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

func right_value(c: Control,text: String,y: int,icon := "",limit := 183) -> void:
	var w := minf(limit,ceilf(UI.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x*0.5)+1)
	var pos := Vector2(323-w,y)
	if icon=="draw":
		c.draw_texture_rect(preload("res://mobile/ui/classic/ball1.png"),Rect2(pos+Vector2(-28,1),Vector2.ONE*22),false)
	elif icon!="":
		Kit.draw_tex(c,icon,Rect2(pos+Vector2(-29,0),Vector2.ONE*24))
	label(c,text,Rect2(pos,Vector2(w,25)),16)

func draw_pop() -> void:
	if viewed=="": return
	var c := pop
	var id := viewed
	var cat := GameState.get_cat(id)
	var grade := GameState.cat_grade(id)
	var full := grade>=GameState.GRADE_MAX
	box(c,Rect2(Vector2.ZERO,pop.size),WHITE,29,3,Color("bedfff"))
	var title := tr(str(cat.name))
	var tw := minf(150,UI.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,50).x*0.5+3)
	var left := 178-(tw+94)*0.5
	label(c,title,Rect2(left,14,tw,38),25)
	if grade:
		stars(c,Vector2(left+tw+51,33),grade,10,full)
	else:
		pill(c,Rect2(left+tw+10,20,78,27),word("미보유","Locked"),ICE)
	box(c,Rect2(19,65,318,225),Color("fff5c9").lerp(Color("edf4ff"),compare_mix),19)
	if compare_mix>0:
		c.draw_dashed_line(Vector2(178,80),Vector2(178,271),Color(Color("bfd9f5"),smoothstep(0.5,1,compare_mix)),1.6,5,true)
	if compare_mix<1:
		var glow := 1-compare_mix
		for n in 16:
			var p := Vector2(178,169)
			var a := n*TAU/16
			c.draw_polygon(PackedVector2Array([p,p+Vector2.RIGHT.rotated(a)*102,p+Vector2.RIGHT.rotated(a+0.19)*102]),PackedColorArray([Color(WHITE,glow),Color(WHITE,glow*0.267),Color(WHITE,glow*0.267)]))
		for p in [Vector2(67,167),Vector2(270,130)]:
			for k in [1.0,0.72]:
				var pts := PackedVector2Array()
				for j in 8: pts.append(p+Vector2.RIGHT.rotated(j*PI/4)*k*(11 if j%2==0 else 4))
				c.draw_colored_polygon(pts,Color(INK if k==1 else YELLOW,glow))
	var badge := word("현재 모습","Current") if grade==stage else word("%d단계 미리보기","Stage %d preview")%stage
	pill(c,Rect2(112+79*compare_mix,246,132,30),badge,YELLOW,15,true)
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
	face(c,Rect2(240,346,96,39),word("크게 보기","Enlarge") if compare else word("비교 보기","Compare"),WHITE,15)
	for i in 4:
		var x := 19+81*i
		var active := stage==i+1
		box(c,Rect2(x,390,75,99),Color("a4f5ff") if active else Color("edf5ff"),14,2 if active else 0,Color("42dbed") if active else Color("cee2f9"))
		Player.paint_cat(c,Vector2(x+37,430),40,0,true,false,GameState.cat_skin(id,i))
		stars(c,Vector2(x+37.5,470),i+1,7.4)
	box(c,Rect2(19,499,318,94),ICE,16)
	var ready := GameState.cat_cards_ready(id) and not full
	var action := ""
	if full:
		label(c,word("모든 성장 모습을 열었어요","All looks unlocked"),Rect2(30,516,296,57),18)
		action = tr("CHAR_UPGRADE_MAX")
	else:
		var row := 505 if grade else 516
		var need := maxi(1,GameState.copies_need(id))
		var ratio := clampf(float(GameState.copies_have_raw(id))/need,0,1)
		label(c,word("다음 성장 · %d단계","To stage %d")%(grade+1) if grade else word("첫 만남까지","First meeting"),Rect2(33,row,126,26),16,INK,false)
		box(c,Rect2(157,row+8,74,11),WHITE,6,1)
		if ratio>0: box(c,Rect2(158,row+9,72*ratio,9),LIME,5)
		right_value(c,counts(id)+word("장",""),row,"",86)
		if grade:
			label(c,word("성장 비용","Upgrade"),Rect2(33,532,130,25),16,INK,false)
			right_value(c,gold_cost(id),532,"coin.png")
		var y := 559 if grade else 551
		var info := ""
		match shown_route:
			"draw":
				info = word("캐릭터 뽑기","Cat draw")
				action = word("뽑기로 이동  ›","Go to draw  ›")
			"reward":
				info = word("서바이벌 보상","Survival rewards")
				action = word("보상 보기  ›","Rewards  ›")
			"pack":
				info = word("패키지","Package")
				action = word("패키지 보기  ›","View pack  ›")
			"off":
				info = ""
				action = word("현재 획득 불가","Unavailable")
		if ready:
			var low := GameState.gold<GameState.cat_upgrade_gold(id)
			action = gold_guide() if low else tr("CHAR_UPGRADE")+"  "+gold_cost(id)
			info = tr("UPG_NEED_GOLD").format({"g":GameState.cat_upgrade_gold(id)-GameState.gold}) if low else tr("CHAR_UPGRADE_READY")
		if shown_route!="off" or ready:
			label(c,word("획득처","Source") if not ready else word("성장","Growth"),Rect2(33,y,64,25),16,INK,false)
			var icons := {"pack":"sky_prize.png","draw":"draw","reward":"gift.png"}
			right_value(c,info,y,"" if ready else icons.get(shown_route,""))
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
