extends Node
## --fixed-fps 30 res://tests/test_collection_stage.tscn -- --mobile --motion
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

func capture_motion(tag: String,rect: Rect2i) -> void:
	if output=="": return
	for i in 20:
		await frames(2)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.get_region(rect).save_png(output.path_join(tag+"-"+str(i)+".png"))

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
	for id in Weapons.IDS:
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

		var tag := str(k)
		var wallet := Vector2i(GameState.gold,GameState.cans)
		if k==0:
			for cat in GameState.design_cats():
				for n in [2,3,4]:
					var bounds: Rect2 = book.stage_pulse.part_bounds(cat.char,n)
					check(bounds.has_area(),"missing part "+str(cat.id)+" "+str(n))
			book.open_cat(GameState.selected_cat)
		else:
			book.open_item("claw")
		await frames(40)
		for n in [2,3,4,3,1,4]:
			book.preview(n)
			await frames(3,tag+"-pulse"+str(n))
			check((book.stage_pulse.progress<1)!=Motion._skip(),"motion")
			await frames(6)
			check(book.stage_pulse.progress==1,"settled")
		for n in [1,3,2,4]:
			book.preview(n)
			await frames(1)
		await frames(35,tag+"-solo")
		if k==1: await capture_motion("solo",Rect2i(37,242,316,190))
		if k==0: book.toggle_compare()
		else: book.switch("compare")
		await frames(18,tag+"-pair")
		if k==1: await capture_motion("pair",Rect2i(37,247,316,155))
		book.preview(2)
		await frames(3,tag+"-compare2")
		if k==0:
			t._close_char_pop()
		else:
			book.switch("detail")
			book.toggle_fit()
			book.preview(3)
			await frames(3,tag+"-fit")
			t._wpn.close_pop()
			await frames(12)
			for id in Weapons.IDS:
				book.open_item(id)
				await frames(9)
				book.preview(4)
				await frames(3)
				check((book.stage_pulse.progress<1)!=Motion._skip(),"gear "+id)
				t._wpn.close_pop()
				await frames(10)
		await frames(12)
		check(book.stage_pulse.progress==1,"closed")
		check(wallet==Vector2i(GameState.gold,GameState.cans),"wallet")
	t.queue_free()
	print("STAGE ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
