extends "res://mobile/ui/meadow_collection.gd"
## Portrait gear collection. The panel owns game state, replay and navigation.
const W := preload("res://core/scripts/weapons.gd")
var panel
var wallet_host
var scroll := ScrollContainer.new()
var grid := GridContainer.new()
var tiles := {}
var tile_art := {}
var filters: Array[Button] = []
var filter := 0
var owned := 0
var equipped := ""
var pop := Control.new()
var clip: SubViewportContainer
var zoom := false
var stage_pulse := preload("res://mobile/ui/meadow_stage_pulse.gd").new()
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
var baseline_window := Control.new()
var practice := Practice.new()
var featured := ""
var page := "detail"
var baseline := 1
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
var controls: Array[Button] = []
var down := {}
var prev_time := ""
var shelf := 450.0
var demo_h := 164.0
var practice_layer := CanvasLayer.new()

func setup(owner_panel, view: Vector2, safe: Vector2, bottom: float) -> void:
	panel = owner_panel
	get_viewport().size_changed.connect(fit_popup)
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
		var area := Rect2(15+120*i,filter_y+inset,120,45) if gallery else Rect2(18+118*i,shelf+46+inset,118,38)
		filters.append(button(self,area,select_filter.bind(i),""))
	scroll.position = Vector2(13,inset+(filter_y+57 if gallery else shelf+91))
	scroll.size = Vector2(364,maxf(72,bottom/scale.y-scroll.position.y-(0 if gallery else 3)))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	add_child(scroll)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",9 if gallery else 6)
	scroll.add_child(grid)
	for id in W.IDS:
		var b := button(grid,Rect2(),choose_tile.bind(id),tr(W.NAME_KEY[id]))
		b.custom_minimum_size = Vector2(115,121 if gallery else 102)
		# DragScroll blocks button signals while dragging, including draw.
		var art := Control.new()
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.size = b.custom_minimum_size
		b.add_child(art)
		art.draw.connect(draw_tile.bind(art,id))
		tile_art[id] = art
		tiles[id] = b
	if gallery:
		bind_shelf(self,scroll,bottom/scale.y,hero_action,layout_shelf)
		scroll.gui_input.connect(_shelf_gesture)
	var root: Control = panel._pop
	(root.get_meta("card") as Control).hide()
	dialog.mount(root,pop,request_close)
	root.add_child(practice_layer)
	practice_layer.layer = 95
	practice_layer.hide()
	pop.draw.connect(draw_popup)
	clip = panel._clip
	clip.reparent(pop,false)
	baseline_window.mouse_filter = MOUSE_FILTER_IGNORE
	baseline_window.clip_contents = true
	pop.add_child(baseline_window)
	baseline_window.add_child(other)
	pop.add_child(practice)
	for layer in [fit_cat,fit_icon]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.hide()
		pop.add_child(layer)
	fit_cat.draw.connect(func():
		Player.paint_cat(fit_cat,fit_center(panel._view,panel._stage),42,0.0,true,false,GameState.cat_skin(GameState.selected_cat)))
	fit_icon.draw.connect(paint_fit_icon)
	pop.add_child(stage_pulse)
	if not gallery:
		button(self,Rect2(73,91+inset,60,58),trigger,word("장비 동작 재생","Play gear animation"))
	visibility_changed.connect(sync_demo)
	refresh()

func select_filter(n: int) -> void:
	if gallery:
		unfold()
		begin_filter(filter,n,scroll,grid,tiles,draw_tile,self)
	filter = n
	scroll.scroll_vertical = 0
	var old := featured
	refresh()
	filter_rows(grid,tiles,draw_tile,false)
	if gallery and old!=featured: swap_gear(old)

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
		tile_art[id].queue_redraw()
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
		display_key.visible = fold_amount==0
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
		stage_pulse.cancel()
		panel._view = featured
		baseline = maxi(1,GameState.weapon_level(featured))
		panel._stage = (4 if baseline!=4 else 1) if page=="compare" else baseline
		layout_pop()
	refresh_tiles()
	sync_demo()
	restart_touch(active)

func refresh_tiles() -> void:
	for art in tile_art.values():
		art.queue_redraw()
	queue_redraw()

func hero_action() -> void:
	open_item(featured)

func start_trial() -> void:
	open_from_list("play")

func open_from_list(dest: String) -> void:
	if panel.pop_open(): return
	from_list = featured
	saved_scroll = scroll.scroll_vertical
	open_item(featured)
	switch(dest)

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
	stat_flash = 0.0
	var split := animated and not UI.Motion._skip() and ((page=="detail" and dest=="compare") or (page=="compare" and dest=="detail"))
	stage_pulse.cancel()
	stop_touch()
	page = dest
	zoom = page!="detail"
	if page=="compare":
		baseline = maxi(1,GameState.weapon_level(panel._view))
		if panel._stage==baseline:
			panel._stage = 4 if baseline!=4 else 1
	layout_pop(split)
	if split: animate_comparison(page=="compare",update_comparison)

func update_comparison() -> void:
	# Resize the replay camera with the panel. Scaling the image would flatten the cat.
	var q := compare_mix
	var left := smoothstep(0.18,0.88,q)
	var paired := page=="compare"
	var a := Vector2(20,147)
	var b := Vector2(184,135)
	var pos := a.lerp(b,q)
	var extent := Vector2(316,190).lerp(Vector2(152,155),q)
	if paired:
		extent.y = minf(extent.y,290-pos.y)
	else:
		pos.y = maxf(pos.y,147)
	clip.position = pos.round()
	clip.size = extent.round()
	other.modulate.a = left
	# Reveal a centered slice instead of squeezing the baseline replay camera.
	baseline_window.position = Vector2(20,clip.position.y)
	baseline_window.size = Vector2(maxf(2,clip.position.x-32),minf(155,clip.size.y))
	other.position.x = roundf((baseline_window.size.x-other.size.x)*0.5)
	if q==0 and not paired:
		other.hide()
		other.stop()
	pop.queue_redraw()

func replay_frame(c: Control) -> void:
	if compare_mix>0 and other.visible:
		box(c,baseline_window.get_rect().grow(3),Color(INK,other.modulate.a),9)
	box(c,Rect2(clip.position,clip.size).grow(3),INK,9 if page=="compare" else 10)

func toggle_zoom() -> void:
	if from_list!="":
		zoom = false
		panel.close_pop()
	else:
		switch("detail")

func preview(n: int) -> void:
	if page=="compare" and n==baseline:
		swap()
		return
	var changed: bool = panel._stage!=n
	panel._stage = n
	Sfx.play("click")
	layout_pop()
	restart_touch(true)
	if changed: pulse_stage()

func swap() -> void:
	var tmp := baseline
	baseline = panel._stage
	panel._stage = tmp
	layout_pop()
	pulse_stage()

func pulse_stage() -> void:
	if not animated or UI.Motion._skip(): return
	stat_flash = 0.30
	var rect := stage_rect(panel._stage-1)
	if page=="detail":
		stage_pulse.play(rect,Vector2(52,85),24,clip)
	elif page=="compare":
		stage_pulse.play(rect,rect.position+Vector2(38,27),22,clip)
	elif page=="play":
		stage_pulse.play(rect,rect.position+Vector2(43,24),20)

# Fitting B only moves the preview. The equipped weapon is changed by apply_gear.
const FIT_TIME := 0.23
var fit_cat := Control.new()
var fit_icon := Control.new()
var fit_progress := 0.0
var fit_moving := false

func finish_fit() -> void:
	fit_moving = false
	fit_progress = float(fitting)
	fit_cat.hide()
	fit_icon.hide()

func toggle_fit() -> void:
	if page!="detail" or not panel.pop_open() or dialog.closing: return
	stage_pulse.cancel()
	var start := fit_progress if fit_moving else float(fitting)
	stop_touch()
	fitting = not fitting
	try_on.accessibility_name = word("장비 보기","Gear") if fitting else word("착용 보기","Try on")
	if animated and not UI.Motion._skip() and start!=float(fitting):
		fit_progress = start
		fit_moving = true
		fit_icon.show()
		fit_cat.show()
		fit_cat.queue_redraw()
		position_fit()
	else:
		finish_fit()
	pop.queue_redraw()

const PREVIEW_CENTER := Vector2(56,96)
var icon_bounds := {}

func art_bounds(id: String,n: int) -> Rect2:
	var key := id+str(n)
	if not icon_bounds.has(key):
		var tex := W.icon_tex(id,n)
		var img := tex.get_image() if tex else null
		var r := Rect2(0,0,192,192)
		if img and (not img.is_compressed() or img.decompress()==OK):
			r = Rect2(img.get_used_rect())
		icon_bounds[key] = r
	return icon_bounds[key]

func icon_center(id: String,n: int) -> Vector2:
	return PREVIEW_CENTER+(Vector2(96,96)-art_bounds(id,n).get_center())*(51.0/192)

func fit_center(id: String,n: int) -> Vector2:
	var cfg: Dictionary = fitting_pose.SETUP[id]
	var height := 42.0*247/194
	var offset := Vector2(cfg.dx+cfg.x,cfg.y-cfg.dy)
	if fitting_pose.polish: offset += fitting_pose.REST_SHIFT[id]
	var xf := Transform2D(cfg.base,Vector2(0,21)+offset*height/76.8)
	xf = xf.scaled_local(Vector2.ONE*height*0.009*float(cfg.idle)/192)
	var bounds := art_bounds(id,n)
	bounds.position -= Vector2(cfg.ax,cfg.ay)
	var cat := Rect2(-21,21-height,42,height)
	return PREVIEW_CENTER-cat.merge(xf*bounds).get_center()

func position_fit() -> void:
	fit_cat.position.x = -7*(1-smoothstep(0,1,fit_progress))
	fit_cat.self_modulate.a = smoothstep(0.18,0.86,fit_progress)
	fit_icon.queue_redraw()

func paint_fit_icon() -> void:
	var id: String = panel._view
	var tex := W.icon_tex(id,panel._stage)
	if not tex or not fitting_pose.SETUP.has(id): return
	# Reconstruct the rest pose around the texture center for continuous rotation.
	var cfg: Dictionary = fitting_pose.SETUP[id]
	var height := 42.0*247/194
	var d := height*0.009*float(cfg.idle)
	var offset := Vector2(cfg.dx+cfg.x,cfg.y-cfg.dy)
	if fitting_pose.polish: offset += fitting_pose.REST_SHIFT[id]
	var pivot := (fit_center(id,panel._stage)+Vector2(0,21))+offset*height/76.8
	var center := pivot+Vector2(96-cfg.ax,96-cfg.ay).rotated(cfg.base)*d/192
	var q := smoothstep(0,0.92,fit_progress)
	var arc := sin(PI*q)
	var at := icon_center(id,panel._stage).lerp(center,q)-Vector2(0,6*arc)
	var size_px := lerpf(51,d,q)-1.4*arc
	fit_icon.draw_set_transform(at,float(cfg.base)*q,Vector2.ONE*size_px/192)
	fit_icon.draw_texture_rect(tex,Rect2(-96,-96,192,192),false)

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
	if panel._view not in GameState.weapon_pool(): return
	zoom = false
	panel.close_pop()
	panel.gacha_wanted.emit()

func request_close() -> void:
	if zoom:
		toggle_zoom()
	else:
		dialog.dismiss(panel.close_pop)

func on_closed() -> void:
	if from_list!="":
		featured = from_list
		from_list = ""
		scroll.scroll_vertical = saved_scroll
	reset_comparison(false)
	stage_pulse.cancel()
	stop_touch()
	if pop.get_parent()==practice_layer:
		pop.reparent(dialog,false)
	practice_layer.hide()
	practice.stop()
	other.stop()
	other.hide()
	page = "detail"
	zoom = false
	down.clear()

# Mobile title defers rebuilding the lobby while a popup is open.
# Refit in place to preserve the current replay and practice board.
func fit_popup() -> void:
	if not panel.pop_open() or pop.size.y<=0: return
	var view := ScreenFit.ui_size(self)
	var safe := ScreenFit.safe(self)
	var unit := view.x/390.0
	var top := safe.x+(0.0 if page=="play" else 70*unit)
	var room := maxf(1,view.y-top-safe.y)
	pop.scale = Vector2.ONE*minf(unit,room/pop.size.y)
	pop.position = Vector2((view.x-pop.size.x*pop.scale.x)/2,top+(room-pop.size.y*pop.scale.y)/2)

func layout_pop(split := false) -> void:
	if not split:
		reset_comparison(page=="compare")
		other.modulate.a = 1
	for b in controls:
		b.hide()
		b.queue_free()
	controls.clear()
	down.clear()
	practice.stop()
	if not split:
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
	var host: Node = practice_layer if page=="play" else dialog
	if pop.get_parent()!=host:
		pop.reparent(host,false)
	practice_layer.visible = page=="play"
	pop.size = Vector2(390 if page=="play" else 356,h)
	fit_popup()
	close_key(pop,request_close)
	controls.append(pop.get_child(-1))
	if page=="detail":
		try_on = tool(Rect2(240,69,91,52),toggle_fit,word("장비 보기","Gear") if fitting else word("착용 보기","Try on"))
		if not split:
			clip.position = Vector2(20,147)
			clip.size = Vector2(316,190)
		clip.visible = clip.play(id,n)
		tool(Rect2(182,380,158,38),switch.bind("compare"),word("비교 보기","Compare"))
		tool(Rect2(17,592,155,53),switch.bind("play"),word("체험하기","Practice"))
		if has:
			equip = tool(Rect2(182,592,155,53),apply_gear,equip_label(id))
			action = tool(Rect2(17,652,322,53),primary_action,tr("CHAR_UPGRADE"))
			action.disabled = GameState.weapon_level(id)>=W.LV_MAX
		else:
			tool(Rect2(182,592,155,53),switch.bind("route"),word("획득 방법","Get gear"))
	elif page=="compare":
		baseline_window.position = Vector2(20,135)
		baseline_window.size = Vector2(152,155)
		other.position = Vector2.ZERO
		if not split:
			clip.position = Vector2(184,135)
			clip.size = Vector2(152,155)
		other.size = Vector2(152,155)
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
		tool(Rect2(18,233,320,54),to_draw,tr("WPN_GACHA")).disabled = id not in GameState.weapon_pool()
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
	if page=="compare": return Rect2(17+82*i,397,76,162 if panel._view in ["nade","bomb"] else 134)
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
	quick_cooldown = maxf(0,quick_cooldown-_dt)
	if panel.pop_open() and page in ["detail","compare"]:
		spark_time += _dt
		if stat_flash>0 or (animated and not UI.Motion._skip() and GameState.weapon_level(panel._view)==W.LV_MAX and fmod(spark_time,3)<0.96):
			stat_flash = maxf(0,stat_flash-_dt)
			pop.queue_redraw()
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
		if page!="detail": label(c,route if page=="route" else word("단계별 성능 비교","Compare stages"),Rect2(53,9,250,45),24)
	if page=="route":
		icon(c,id,maxi(1,lv),Rect2(128,50,100,83))
		label(c,title,Rect2(22,132,312,34),23)
		var in_pool := id in GameState.weapon_pool()
		var info := word("장비 뽑기에서 무작위로 획득해요.","Random drop from gear draws.") if in_pool else word("현재 뽑기 대상이 아니에요.","Not in the current draw.")
		box(c,Rect2(18,168,320,55),ice,14)
		label(c,info,Rect2(22,171 if not lv else 183,312,24),16)
		if not lv: label(c,word("처음 얻으면 1단계로 시작해요.","First copy starts at stage 1."),Rect2(22,195,312,24),15,MUTED)
		face(c,Rect2(18,233,320,54),word("장비 뽑기로 이동","Gear draw")+"  ›",YELLOW if in_pool else Color("cedbea"))
		if h>400: face(c,Rect2(18,297,320,54),word("장비 패키지 보기","Gear pack")+"  ›",WHITE)
		face(c,Rect2(18,h-81,320,54),trial,MINT)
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
		if play:
			label(c,step(j+1),Rect2(x+2,y+40,r.size.x-4,23),16)
		else:
			stars(c,Vector2(x+38,y+62),j+1,7.5)
		if page=="compare":
			label(c,stat_text(id,j+1),Rect2(x+3,y+76,70,24),17,blue)
			if id in ["nade","bomb"]:
				for offset in W.area(id,j+1):
					box(c,Rect2(Vector2(x+35,y+112)+Vector2(offset)*6,Vector2(5,5)),Color("fb8840"),1)
			label(c,word("기준","Base") if base else (word("비교","Preview") if sel else ""),Rect2(x+4,r.end.y-30,68,23),15)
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
			badge(c,Rect2(x,100,158,27),(word("기준 · ","Base · ") if not j else word("비교 · ","Test · "))+step(t)+(word(" · 보유"," · Owned") if t==lv else ""),yellow if not j else ice)
		replay_frame(c)
		box(c,Rect2(17,302,322,48),yellow,15)
		var summary := stat_text(id,baseline)+"  →  "+stat_text(id,n)
		if id=="claw":
			summary = word("직선  ","Line  ")+summary+"   %+d"% (n-baseline)+word("발"," shots")
		if id in ["nade","bomb"]:
			var diff := W.area(id,n).size()-W.area(id,baseline).size()
			if diff!=0: summary += "   %+d"%diff+word("칸"," tiles")
		label(c,summary,Rect2(26,302,304,48),21+stat_flash*6,Color("6434ac"))
		var cd := word("재사용 시간","Cooldown")
		var value := word("모든 단계 %d초","All stages %ds")%int(W.cooldown(id,1))
		if id=="bomb": value = word("%d초  →  %d초","%ds  →  %ds")%[int(W.cooldown(id,baseline)),int(W.cooldown(id,n))]
		label(c,cd,Rect2(20,352,135,40),16,MUTED,false)
		right_text(c,value,356,175)
		if id not in ["nade","bomb"]: label(c,instructions(id),Rect2(17,545,322,53),16,MUTED)
		else: label(c,word("폭발 범위는 색칠된 칸을 확인하세요.","Colored tiles show the blast area."),Rect2(17,562,322,45),16,MUTED)
		face(c,Rect2(17,617,155,54),word("기준 바꾸기","Swap"),WHITE,18)
		face(c,Rect2(182,617,155,54),step(n)+word(" 체험"," · Try"),YELLOW,18)
		return
	box(c,Rect2(16,57,324,78),ice,16)
	if not fit_moving:
		if fitting: dressed(c,id,n,fit_center(panel._view,panel._stage),42)
		else: paint_touch(c,id,n,icon_center(id,n),51)
	var wearing := fit_progress>0.5 if fit_moving else fitting
	face(c,try_on.get_rect(),word("장비 보기","Gear") if wearing else word("착용 보기","Try on"),WHITE,15)
	var title_w := minf(122,ceilf(UI.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,46).x/2)+2)
	label(c,title,Rect2(17,10,title_w,40),23,INK,false)
	if lv:
		stars(c,Vector2(68+title_w,30),lv,9.0,lv==W.LV_MAX)
		var k := check_progress(id)
		draw_check(c,Vector2(239,30),k)
		if equipped==id: label(c,tr("WPN_EQUIPPED"),Rect2(251,14,45,32),14,MUTED)
	else:
		Kit.draw_tex(c,"art_lock.png",Rect2(24+title_w,19,20,20))
		label(c,word("미보유","Locked"),Rect2(44+title_w,12,68,36),15,MUTED)
	var heading := word("현재 성능","Current") if n==lv else word("%d단계 미리보기","Stage %d preview")%n
	label(c,heading,Rect2(96,64,137,29),16,blue,false)
	label(c,word("폭발 ","Blast ")+stat_text(id,n) if id=="bomb" else metric(id,n),Rect2(96,94,137,34),18+stat_flash*5,INK.lerp(blue,stat_flash*3),false)
	replay_frame(c)
	label(c,instructions(id),Rect2(18,341,320,37),16,MUTED)
	label(c,word("단계별 성능","Stages"),Rect2(18,379,148,39),19,INK,false)
	face(c,Rect2(182,380,158,38),word("비교 보기  ›","Compare  ›"),WHITE,16)
	box(c,Rect2(17,513,322,68),ice,14)
	face(c,Rect2(17,592,155,53),trial,MINT,18)
	if not lv:
		label(c,word("첫 획득","Unlock"),Rect2(30,530,93,34),17,INK,false)
		right_text(c,word("%s 카드 1장","1 %s card")%title,531,195)
		face(c,Rect2(182,592,155,53),route+"  ›",YELLOW,18)
		return
	face(c,equip.get_rect(),equip_label(id),WHITE if equipped==id else BLUE,18)
	if lv>=W.LV_MAX:
		label(c,word("모든 성능을 열었어요","All stages unlocked"),Rect2(25,526,306,40),18)
		action.accessibility_name = word("성장 완료","Fully upgraded")
		face(c,action.get_rect(),action.accessibility_name,Color("cedbea"),19)
		return
	var cost := GameState.weapon_upgrade_gold(id)
	label(c,word("다음 성장 · %d단계","To stage %d")%(lv+1),Rect2(30,515,126,31),16,INK,false)
	bar(c,Rect2(159,525,74,12),id)
	right_text(c,progress(id)+word("장",""),515,88)
	label(c,word("성장 비용","Cost"),Rect2(30,545,130,31),16,INK,false)
	right_text(c,Kit.commas(cost)+word(" 골드"," G"),545,145,true)
	var text := word("카드 얻기  ›","Get cards  ›")
	if GameState.weapon_cards_ready(id):
		text = gold_guide() if cost>GameState.gold else word("%d단계로 성장","Upgrade to stage %d")%(lv+1)
	action.accessibility_name = text
	face(c,action.get_rect(),text,YELLOW,19)

func right_text(c: Control,text: String,y: float,limit: float,coin := false) -> void:
	var w := minf(limit,ceilf(UI.FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x/2)+2)
	if coin: Kit.draw_tex(c,"coin.png",Rect2(296-w,y+4,23,23))
	label(c,text,Rect2(325-w,y,w,31),16)

func icon(c: Control,id: String,lv: int,r: Rect2) -> void:
	var tex := W.icon_tex(id,maxi(1,lv))
	if tex:
		var dim := tex.get_size()
		dim *= minf(r.size.x/dim.x,r.size.y/dim.y)
		c.draw_texture_rect(tex,Rect2(r.get_center()-dim*0.5,dim),false)

func dressed(c: Control,id: String,lv: int,p: Vector2,d: float) -> void:
	Player.paint_cat(c,p,d,0.0,true,false,GameState.cat_skin(GameState.selected_cat))
	var origin := Vector2(0,inset) if c==self else Vector2.ZERO
	fitting_pose.paint(c,id,lv,1.0,d*247.0/194.0,d*0.5,0.0,fit_motion(),origin+p)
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

func draw_tile(b: Control,id: String) -> void:
	var main := equipped==id
	var lv := GameState.weapon_level(id)
	var ready := GameState.can_upgrade_weapon(id)
	var picked := gallery and id==featured
	var tint := (Color("fff4ae") if picked else YELLOW) if main else (Color("b6f5ff") if picked else (WHITE if lv else Color("eff6ff")))
	box(b,Rect2(1,1,113,118) if gallery else Rect2(1,1,114,100),tint,19,3 if picked else 2,Color("ffae0a") if main else (Color("51d3f8") if picked else Color("c4e4f9")))
	var name_text := tr(W.NAME_KEY[id])
	tiles[id].accessibility_name = name_text+" "+status(id)
	icon(b,id,lv,Rect2(20,7,74,55) if gallery else Rect2(24,5,67,46))
	if not lv: box(b,Rect2(18,5,76,60),Color(tint,0.17),10)
	label(b,name_text,Rect2(5,(64 if lv else 75) if gallery else 51,105,23),17)
	if lv:
		stars(b,Vector2(57,99 if gallery else 83),lv,8.2)
	else:
		Kit.draw_tex(b,"art_lock.png",Rect2(88,8,18,18))
	draw_check(b,Vector2(96,19),check_progress(id))
	if ready:
		var p := Vector2(18,19)
		b.draw_circle(p,12,INK)
		b.draw_circle(p,10,Color("54f39b"))
		b.draw_polyline(PackedVector2Array([p+Vector2(-6,0),p-Vector2(0,6),p+Vector2(6,0)]),INK,3,true)
		b.draw_line(p-Vector2(0,6),p+Vector2(0,7),INK,3,true)


func primary_action() -> void:
	if page!="detail" or not panel.pop_open() or dialog.closing: return
	var id: String = panel._view
	if GameState.weapon_level(id)>=W.LV_MAX: return
	if not GameState.weapon_cards_ready(id):
		switch("route")
	elif GameState.gold<GameState.weapon_upgrade_gold(id):
		wallet_host.wallet_help("gear",id,false,GameState.weapon_upgrade_gold(id))
	else:
		panel._do_upgrade()

# The check follows the saved selection. Previewing another stage never equips it.
const EQUIP_IN := 0.84
const EQUIP_OUT := 0.30
var equip_elapsed := EQUIP_IN
var attaching := false
var check_from := 0.0

func check_progress(id: String) -> float:
	var target := 1.0 if equipped==id else 0.0
	if equip_elapsed>=EQUIP_IN: return target
	if id==former and id!=last_changed: return 1-smoothstep(0,0.16,equip_elapsed)
	if id!=last_changed: return target
	return lerpf(check_from,target,clampf(equip_elapsed/(0.215 if attaching else 0.19),0,1))

func draw_check(c: Control,center: Vector2,k: float) -> void:
	if k<=0: return
	var radius := 10.0*minf(1,k*3)
	c.draw_circle(center,radius,INK,true,-1,true)
	if radius>1.8:
		c.draw_circle(center,radius-1.8,Color("62efaa"),true,-1,true)
	var pen := clampf((k-0.18)/0.82,0,1)
	if pen<=0: return
	var a := center+Vector2(-5,0)
	var b := center+Vector2(-1,4)
	var tip := b+Vector2(6,-8)
	var elbow := a.lerp(b,minf(1,pen/0.36))
	c.draw_line(a,elbow,INK,2.6,true)
	if pen>0.36:
		c.draw_line(b,b.lerp(tip,(pen-0.36)/0.64),INK,2.6,true)

func fit_motion() -> float:
	if equip_elapsed>=EQUIP_IN: return 0.0
	if not attaching: return 0.22*pow(sin(PI*equip_elapsed/EQUIP_OUT),2)
	return smoothstep(0,0.14,equip_elapsed)*(1-smoothstep(0.32,0.72,equip_elapsed))

func equip_label(id: String) -> String:
	return tr("WPN_UNEQUIP") if equipped==id else word("장착하기",tr("WPN_EQUIP"))

func apply_gear() -> void:
	if page!="detail" or not panel.pop_open() or dialog.closing: return
	change_equipment(panel._view,true)

func change_equipment(id: String,detail: bool) -> void:
	if quick_cooldown>0 or GameState.weapon_level(id)<=0: return
	var previous := equipped
	var progress_before := check_progress(id)
	if not GameState.equip_weapon("" if equipped==id else id):
		return
	Sfx.play("click")
	equipped = GameState.equipped_weapon()
	quick_cooldown = 0.18
	former = previous
	last_changed = id
	stop_touch()
	if animated and not UI.Motion._skip():
		attaching = equipped==id
		check_from = progress_before
		equip_elapsed = 0.0
		detail_touch = detail
		age = 0.0
	if detail: equip.accessibility_name = equip_label(id)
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
			return str(W.area(id,n).size())+word("칸"," tiles")+("" if page=="compare" else cd)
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
	if fit_moving: finish_fit()
	if swap_t<1: swap_preview("")
	equip_elapsed = EQUIP_IN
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
	if fit_moving:
		if not pop.is_visible_in_tree() or page!="detail" or not animated or UI.Motion._skip():
			finish_fit()
			pop.queue_redraw()
			return
		var was_wearing := fit_progress>0.5
		fit_progress = move_toward(fit_progress,float(fitting),dt/FIT_TIME)
		if was_wearing!=(fit_progress>0.5): pop.queue_redraw()
		if fit_progress==float(fitting):
			finish_fit()
			if not fitting: restart_touch(true)
			pop.queue_redraw()
		else:
			position_fit()
		return
	if gallery and not greeted and wallet_host!=null and is_visible_in_tree() and not wallet_host._splash and wallet_host._pager!=null and wallet_host._pager.page==wallet_host.TAB_ITEMS and not wallet_host._covering_page() and absf(global_position.x)<2.0:
		greeted = true
		if not panel.pop_open(): restart_touch(false)
	if equip_elapsed<EQUIP_IN:
		if panel.pop_open()!=detail_touch or (detail_touch and page!="detail") or not animated or UI.Motion._skip():
			stop_touch()
			pop.queue_redraw()
			return
		equip_elapsed += dt
		if equip_elapsed>=(EQUIP_IN if attaching else EQUIP_OUT):
			stop_touch()
		elif attaching:
			age = equip_elapsed if last_changed=="claw" else equip_elapsed*1.08/EQUIP_IN
		else:
			# Only the wind-up, played out and back. No projectile or flash.
			age = 0.13*pow(sin(PI*equip_elapsed/EQUIP_OUT),2)
		queue_redraw()
		if tile_art.has(last_changed): tile_art[last_changed].queue_redraw()
		if tile_art.has(former): tile_art[former].queue_redraw()
		if detail_touch: pop.queue_redraw()
		return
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
	if age<0 or age>=1.08 or not animated or detail_touch!=(canvas==pop) or gear not in SAMPLES:
		canvas.draw_texture(tex,Vector2.ZERO)
	elif gear=="claw":
		claw_pulse(canvas,tex)
	elif gear=="gust":
		fan_burst(canvas,level,tex)
	elif gear=="drill":
		# Each tier has a wider collar. Keep its original ink edge as the only seam.
		var seam := 110.0+2.0*(level-1)
		var body := Rect2(0,0,seam+2,192)
		canvas.draw_texture_rect_region(tex,body,body)
		spin_bit(canvas,seam)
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

func bit_point(t: float,u: float,seam: float) -> Vector2:
	var x := lerpf(seam+1,184,t)
	var half := 31.1-12*t-18*t*t
	return Vector2(x,80+u*half)

func spin_bit(canvas: Control,seam: float) -> void:
	var phase := smoothstep(0.0,1.02,age)*5
	# Draw the changing helix inside the fixed outline, narrowing toward the tip.
	for band in 2:
		var pts := PackedVector2Array()
		var start := -1.0 if band==0 else 0.34
		var end := 0.34 if band==0 else 1.0
		for j in 25: pts.append(bit_point(j/24.,start,seam))
		for j in range(24,-1,-1): pts.append(bit_point(j/24.,end,seam))
		canvas.draw_colored_polygon(pts,Color("e7f7ff") if band==0 else Color("93a9ce"))
	for j in range(-1,4):
		var line := PackedVector2Array()
		for i in 37:
			var u := i/18.0-1.0
			var t := (j+fposmod(phase,1.0))*0.385+0.225-0.11*u*u
			if t>=0.085 and t<=0.91:
				line.append(bit_point(t,u,seam))
			elif line.size()>1:
				canvas.draw_polyline(line,ART_INK,4.8,true)
				line.clear()
		if line.size()>1: canvas.draw_polyline(line,ART_INK,4.8,true)
	var rim := PackedVector2Array()
	for i in 25: rim.append(bit_point(i/24.0,-1,seam))
	for i in range(24,-1,-1): rim.append(bit_point(i/24.0,1,seam))
	canvas.draw_polyline(rim,ART_INK,5.8,true)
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
	if not attaching and equip_elapsed<EQUIP_OUT: return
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
		if not attaching and equip_elapsed<EQUIP_OUT:
			travel = -22*pow(sin(PI*clampf((equip_elapsed-i*0.04)/0.22,0,1)),2)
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
	if not attaching and equip_elapsed<EQUIP_OUT: return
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
var greeted := false
var display_key: Button
var quick_key: Button
var quick_cooldown := 0.0
var last_changed := ""
var former := ""
var spark_time := 0.0
var stat_flash := 0.0
var from_list := ""
var saved_scroll := 0
const MINT := Color("a1f6eb")

var trial_key: Button
var filter_y := 204.0
var mid := Vector2(86,155)
var rad := 64.0

var moving_icon: Control
var moving_keys: Control

func setup_gallery(_bottom: float) -> void:
	moving_icon = Control.new()
	moving_keys = Control.new()
	for layer in [moving_icon,moving_keys]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(layer)
	moving_icon.draw.connect(func():
		var center := Vector2(86,71)
		moving_icon.draw_circle(center,rad,Color("ffffff60"),true,-1,true)
		moving_icon.draw_circle(center,rad*0.88,Color("ffffffe0"),true,-1,true)
		paint_touch(moving_icon,featured,maxi(1,GameState.weapon_level(featured)),center,rad*1.80))
	moving_keys.draw.connect(func(): paint_shelf_keys(moving_keys,0))
	display_key = button(self,Rect2(mid-Vector2.ONE*rad+Vector2(0,inset),Vector2.ONE*2*rad),trigger,word("장비 동작 재생","Play gear animation"))
	trial_key = button(self,Rect2(14,232+inset,177,46),start_trial,word("체험하기","Practice"))
	quick_key = button(self,Rect2(199,232+inset,177,46),quick_action,"")

func _shelf_gesture(e: InputEvent) -> void:
	if compact and not panel.pop_open() and scroll.scroll_vertical==0 and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_WHEEL_UP:
		unfold()

func _scroll_shelf(value: float) -> void:
	# Growing the viewport can clamp the bar to zero when all nine items fit.
	# Ignore layout-only changes. A downward pull can still expand the shelf.
	if compact and value<=0 and scroll.scroll_vertical==0 and grid.size.y<=scroll.size.y+1 and fold_amount>0.5:
		_last_scroll = 0
		return
	super(value)

func layout_shelf() -> void:
	var bar := scroll.get_v_scroll_bar()
	if compact:
		bar.set_meta("pull_at_top",unfold)
	elif bar.has_meta("pull_at_top"):
		bar.remove_meta("pull_at_top")
	filter_y = shelf_layout(84+inset,204,scroll,filters)-inset
	var full := fold_amount==0
	fold_pose(moving_icon,Vector2(86,71),1.0)
	moving_icon.position.y += 84+inset
	moving_icon.visible = folding() and fold_amount<0.74
	moving_keys.position = Vector2(0,232+inset-25*fold_amount)
	moving_keys.modulate.a = 1-smoothstep(0,0.34,fold_amount)
	moving_keys.visible = folding() and fold_amount<0.34
	display_key.visible = full
	quick_key.visible = full
	trial_key.visible = full
	detail_key.visible = (fold_amount<0.2 or fold_amount>=0.72)

func quick_action() -> void:
	if panel.pop_open() or fold_amount!=0 or dialog.closing: return
	if GameState.weapon_level(featured)>0:
		change_equipment(featured,false)
	else:
		open_from_list("route")

func choose_tile(id: String) -> void:
	if not gallery or id==featured:
		open_item(id)
		return
	var previous := featured
	featured = id
	Sfx.play("click")
	refresh_tiles()
	sync_demo()
	swap_gear(previous)

func swap_gear(previous: String) -> void:
	restart_touch(false)
	swap_preview(previous,animated)
	if swap_t<1: age = -SWAP_TIME*0.56

func paint_gear_swap(lv: int) -> void:
	var z := swap_out()
	if z<1:
		var old := W.icon_tex(swap_old,maxi(1,GameState.weapon_level(swap_old)))
		var extent := Vector2.ONE*rad*1.8*(1-0.18*z)
		if old: draw_texture_rect(old,Rect2(mid+Vector2(0,6*z)-extent/2,extent),false,Color(1,1,1,1-z))
	var q := swap_in()
	var d := rad*1.8*(1-0.33*pow(1-q,3)+0.09*sin(PI*q))
	if q<1.0/3:
		var tex := W.icon_tex(featured,lv)
		if tex: draw_texture_rect(tex,Rect2(mid-Vector2.ONE*d/2,Vector2.ONE*d),false,Color(1,1,1,3*q))
	else:
		paint_touch(self,featured,lv,mid,d)
	swap_stars(self,mid-Vector2(0,12),46)

func paint_gallery(lv: int) -> void:
	draw_rect(Rect2(0,0,390,size.y),Color("e7f8ff"))
	draw_texture_rect(Lobby.SKY,Rect2(0,0,390,filter_y+75),false)
	shelf_card(self,84,tr(W.NAME_KEY[featured]),featured,"",word("자세히 보기","Details"),YELLOW)
	if fold_amount==1:
		paint_small_icon(self)
	elif folding():
		moving_icon.queue_redraw()
		moving_keys.queue_redraw()
	else:
		draw_circle(mid,rad,Color("ffffff60"),true,-1,true)
		draw_circle(mid,rad*0.88,Color("ffffffe0"),true,-1,true)
		if swap_t<1: paint_gear_swap(lv)
		else: paint_touch(self,featured,lv,mid,rad*1.80)
	if fold_amount==0: paint_shelf_keys(self,232)
	box(self,Rect2(15,filter_y,360,45),Color("cde7ff"),22)
	paint_filters(self,filter_y,filters,filter,[W.IDS.size(),owned,W.IDS.size()-owned],2)
	if filter==1 and owned==0:
		label(self,word("미보유 장비도 체험할 수 있어요.","Try a locked item."),Rect2(25,scroll.position.y-inset+16,340,42),18,MUTED)

func paint_small_icon(c: Control) -> void:
	var y := 84 if c==self else 0
	var outgoing := swap_t<0.18
	var id := swap_old if outgoing else featured
	var q := swap_in()
	var factor := 1-0.18*swap_out() if outgoing else 1-0.33*pow(1-q,3)+0.09*sin(PI*q)
	icon(c,id,maxi(1,GameState.weapon_level(id)),Rect2(20,y+5,52,52).grow(26*(factor-1)))
	swap_stars(c,Vector2(46,y+30),43,0.48)

func paint_shelf_keys(c: Control,y: float) -> void:
	var has := GameState.weapon_level(featured)>0
	var right := equip_label(featured) if has else word("획득 방법  ›","Get gear  ›")
	quick_key.accessibility_name = right
	face(c,Rect2(14,y,177,46),word("▶ 체험하기","▶ Practice"),MINT,18)
	face(c,Rect2(199,y,177,46),right,(WHITE if equipped==featured else BLUE) if has else YELLOW,18)

func draw_card(c: Control,y: float,title: String,id: String,_count: String,action_name: String,tint: Color,small: bool) -> void:
	var grade := GameState.weapon_level(id)
	detail_key.accessibility_name = title+" "+status(id)+" "+action_name
	var at := Vector2(117,y+44) if small else Vector2(272,y+60)
	if small:
		box(c,Rect2(14,y,362,66),WHITE,16,2,Color("badcff"))
		label(c,title,Rect2(78,y+5,129,29),19,INK,false)
		face(c,Rect2(212,y+9,113,48),action_name,tint,16)
		label(c,"▼",Rect2(328,y+8,45,46),16)
		if c==fold_card and fold_amount>=0.72: paint_small_icon(c)
	else:
		box(c,Rect2(169,y+2,207,139),WHITE,18,2,Color("badcff"))
		var t := swap_t*SWAP_TIME
		var outgoing := t<0.055
		last_title = title
		label(c,swap_title if outgoing else title,Rect2(177,y+10,191,31),23,Color(INK,1-t/0.055 if outgoing else minf(1,(t-0.055)/0.075)))
		face(c,Rect2(180,y+85,184,46),action_name+"  ›",tint,18)
	if grade:
		var k := check_progress(id)
		if k>0: draw_check(c,at-Vector2(33 if small else 45,0),k)
		stars(c,at+Vector2(14 if k>0 else 0,0),grade,8 if small else 10)
	else:
		Kit.draw_tex(c,"art_lock.png",Rect2(at-Vector2(37,10),Vector2.ONE*19))
		label(c,word("미보유","Locked"),Rect2(at-Vector2(16,12),Vector2(60,24)),15,MUTED)

var star_path := PackedVector2Array()
func stars(c: Control,center: Vector2,grade: int,radius: float,shine := false) -> void:
	var origin := Vector2(0,inset) if c==self else Vector2.ZERO
	if star_path.is_empty():
		for i in 5:
			var tip := Vector2.UP.rotated(i*TAU/5)
			var a := tip.rotated(-PI/5)*0.52
			var b := tip.rotated(PI/5)*0.52
			star_path.append(a)
			for j in 5:
				star_path.append(tip.lerp(a,0.17).bezier_interpolate(tip,tip,tip.lerp(b,0.17),j/4.0))
		star_path.append(star_path[0])
	for i in W.LV_MAX:
		var filled := i<grade
		var pulse := sin(PI*clampf(fmod(spark_time+3.0-i*0.11,3.0)/0.52,0,1)) if shine and animated and not UI.Motion._skip() else 0.0
		c.draw_set_transform(origin+center+Vector2((i-1.5)*radius*2.16,0),0,Vector2.ONE*radius*(1+0.1*pulse))
		c.draw_colored_polygon(star_path,YELLOW.lerp(WHITE,pulse*0.6) if filled else Color("e4effb"))
		c.draw_polyline(star_path,INK if filled else Color("8eaccd"),0.105 if filled else 0.072,true)
	c.draw_set_transform(origin)
