extends Node
## --fixed-fps 30 res://tests/test_gear_fitting.tscn -- --mobile --motion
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
		for n in range(1,5):
			book.preview(n)
			await frames(35 if n==1 and output!="" else 10,id+"-start" if n==1 else "")
			var tag: String = id if n==1 else ""
			book.try_on.pressed.emit()
			await frames(2,tag+"-mid" if tag else "")
			check(book.fit_moving!=Motion._skip(),id+" motion")
			await frames(7,tag+"-wear" if tag else "")
			check(book.fitting and not book.fit_moving and not book.fit_icon.visible,id+" settle")
			book.toggle_fit()
			await frames(9)
			check(not book.fitting and not book.fit_cat.visible and t._wpn._stage==n,id+" return")
			if not Motion._skip(): check(book.detail_touch and book.age<1.08,id+" signature")
		book.toggle_fit()
		await frames(3)
		var progress: float = book.fit_progress
		book.toggle_fit()
		if not Motion._skip(): check(progress==book.fit_progress,id+" reverse")
		await frames(9)
		book.toggle_fit()
		await frames(2)
		book.preview(2)
		check(not book.fit_moving and book.fitting,"stage interrupt")
		book.toggle_fit()
		await frames(1)
		t._wpn.close_pop()
		await frames(10)
		check(not book.fit_moving and not book.fit_cat.visible,"close")
		check(GameState.equipped_weapon()=="" and wallet==Vector2i(GameState.gold,GameState.cans),"state")
	t.queue_free()
	print("FITTING ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
