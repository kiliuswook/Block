extends Node
## --fixed-fps 30 res://tests/test_gear_equip.tscn -- --mobile --motion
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
	t._lobby_goto(t.TAB_ITEMS,false)
	await frames(58)
	var book = t._wpn.book
	var wallet := Vector2i(GameState.gold,GameState.cans)
	for id in Weapons.IDS:
		book.open_item(id)
		await frames(10)
		book.equip.pressed.emit()
		check(GameState.equipped_weapon()==id and book.equipped==id,id+" equip")
		await frames(4,id+"-start")
		if not Motion._skip():
			check(book.age<1.08 and book.check_progress(id)>0 and book.check_progress(id)<1,id+" check animation")
		await frames(8,id+"-on")
		await frames(16)
		check(book.check_progress(id)==1 and book.age>=1.08,id+" settle")
		book.equip.pressed.emit()
		await frames(4,id+"-off")
		check(GameState.equipped_weapon()=="" and book.pop.is_visible_in_tree(),id+" remove")
		await frames(7)
		check(book.check_progress(id)==0 and t._wpn._stage==1,id+" preview retained")
		t._wpn.close_pop()
		print(id," checked")
	book.open_item("claw")
	await frames(10)
	book.preview(4)
	book.equip.pressed.emit()
	await frames(2)
	book.equip.pressed.emit()
	await frames(1)
	book.equip.pressed.emit()
	await frames(9)
	check(GameState.equipped_weapon()=="claw" and t._wpn._stage==4 and book.check_progress("claw")==1,"rapid toggle")
	book.toggle_fit()
	book.equip.pressed.emit()
	await frames(3)
	t._wpn.close_pop()
	book.open_item("yarn")
	await frames(10)
	check(book.check_progress("yarn")==0 and GameState.equipped_weapon()=="","interrupted preview")
	t._wpn.close_pop()
	check(wallet==Vector2i(GameState.gold,GameState.cans),"wallet changed")
	t.queue_free()
	print("Gear B ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
