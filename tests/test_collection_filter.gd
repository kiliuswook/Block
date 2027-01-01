extends Node
## --fixed-fps 30 res://tests/test_collection_filter.tscn -- --mobile --motion
const Title := preload("res://mobile/ui/title_mobile.tscn")
const Fit := preload("res://core/scripts/screen_fit.gd")
const Motion := preload("res://core/scripts/ui_motion.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
var failed := false
var output := ""

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func frames(n: int, name_tag := "") -> void:
	for i in n:
		await get_tree().process_frame
	if output!="" and name_tag!="":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join(name_tag+".png"))

func _ready() -> void:
	GameState.save_enabled = false
	GameState.nick_custom = true
	TranslationServer.set_locale("ko")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	var w := get_window()
	w.content_scale_size = Fit.BASE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(390,844)
	for id in Weapons.IDS.slice(0,4):
		GameState.weapon_copies[id] = 1
		GameState.weapon_levels[id] = 1
	for cat in GameState.design_cats().slice(0,6):
		GameState.copies[cat.id]=1
		GameState.cat_levels[cat.id]=1
	GameState.equip_weapon("")
	await frames(3)
	var t = Title.instantiate()
	add_child(t)
	t._dismiss_splash()
	for k in 2:
		t._lobby_goto(t.TAB_CHARS if k==0 else t.TAB_ITEMS,false)
		await frames(84)
		var book=t._book if k==0 else t._wpn.book
		var tag=str(k)
		await frames(2,tag+"-open")
		book._fold_to(true)
		await frames(10,tag+"-closed")
		book.unfold()
		await frames(12)
		for f in [1,2,0]:
			book.filters[f].pressed.emit()
			await frames(1,tag+"-"+str(f)+"-move")
			if not Motion._skip(): check(is_instance_valid(book.filter_layer),"no filter layer")
			await frames(2,tag+"-"+str(f)+"-rows")
			await frames(8,tag+"-"+str(f)+"-end")
			check(book.filter_x==f and book.filter_layer==null and book.grid.modulate.a==1,"restore")
			var shown=0
			for b in book.grid.get_children():
				if b.visible: shown+=1
			var total=book.tiles.size()
			check(shown==[total,book.owned,total-book.owned][f],"count")
		for i in [1,2,0,2,1]:
			book.filters[i].pressed.emit()
			await frames(1)
		await frames(12)
		check(book.filter==1 and book.filter_x==1 and book.grid.modulate.a==1,"rapid")
		book.filters[0].pressed.emit()
		await frames(2)
		book.scroll.scroll_vertical=30
		await frames(10)
		check(book.filter_layer==null and book.grid.modulate.a==1,"scroll")
	t.queue_free()
	print("FILTER ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
