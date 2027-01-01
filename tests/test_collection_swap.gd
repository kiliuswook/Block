extends Node
## --fixed-fps 30 res://tests/test_collection_swap.tscn -- --mobile --motion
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
	for id in Weapons.IDS:
		GameState.weapon_copies[id] = 1
		GameState.weapon_levels[id] = 1
	GameState.equip_weapon("")
	await frames(3)
	var t = Title.instantiate()
	add_child(t)
	t._dismiss_splash()
	t._lobby_goto(t.TAB_CHARS,false)
	await frames(66)
	var cats=t._book
	var gear=t._wpn.book
	var initial=GameState.selected_cat
	for k in 2:
		var book=cats if k==0 else gear
		if k==1: t._lobby_goto(t.TAB_ITEMS,false)
		await frames(50)
		var ids=book.tiles.keys()
		check(ids.size()==(25 if k==0 else 9),"roster")
		for i in ids.size():
			var from=book.featured
			if k==0: book.select_preview(ids[i])
			else: book.choose_tile(ids[i])
			if from!=ids[i] and not Motion._skip(): check(book.swap_t==0,"start "+str(i))
			await frames(2)
			check(book.featured==ids[i],"latest")
		book.cycle(-1)
		await frames(7,str(k)+"-compact")
		await frames(6)
		book.scroll.scroll_vertical = 0
		book.unfold()
		await frames(14)
		if k==0: book.select_preview(ids[1])
		else: book.choose_tile(ids[1])
		await frames(2,str(k)+"-out")
		await frames(3,str(k)+"-in")
		if k==0 and not Motion._skip():
			check(is_equal_approx(cats.actor.position.x,80.0) and cats.actor.position.y<42,"Drop vertically above the island")
		await frames(2,str(k)+"-star")
		await frames(6,str(k)+"-done")
		check(book.swap_t==1 and book.featured==ids[1],"finish "+str(k))
		if k==0: check(not cats.previous_actor.visible and cats.actor.position.is_equal_approx(Vector2(80,42)) and cats.actor.scale.is_equal_approx(Vector2.ONE) and cats.actor.self_modulate.a==1,"restore cat")
		else: check(gear.age>0 and gear.age<1.08,"gear signature")
		check(GameState.selected_cat==initial and GameState.equipped_weapon()=="","selection changed")
	t.queue_free()
	print("SWAP ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
