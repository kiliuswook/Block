extends Node
## godot --path . --fixed-fps 30 res://tests/test_lobby_shop.tscn -- --mobile --motion
const Title := preload("res://mobile/ui/title_mobile.tscn")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
var failed := false
var output := ""

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func frames(count: int, shot := "") -> void:
	for i in count:
		await get_tree().process_frame
	if output != "" and shot != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output.path_join(shot+".png"))

func _ready() -> void:
	GameState.save_enabled = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	TranslationServer.set_locale("ko")
	get_window().content_scale_size = ScreenFit.BASE
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().size = Vector2i(390,844)
	GameState.weapon_copies["claw"] = 1
	GameState.weapon_levels["claw"] = 1
	check(GameState.equip_weapon("claw"),"Missing test weapon")
	await frames(2)
	var t = Title.instantiate()
	add_child(t)
	t._dismiss_splash()
	t._lobby_goto(t.TAB_SHOP,false)
	await frames(15)
	var store = t._store
	store.change(0)
	check(store.tab_name(0)=="VIP","VIP must be the first tab")
	await frames(15,"vip")
	t._gear_btn.button_down.emit()
	await frames(6,"turn")
	await frames(9)
	store.detail("attend",0)
	await frames(12,"ready")
	var hud = t._user_hud
	var start := GameState.cans
	GameState.add_cans(6,false)
	store.show_roll(6)
	await frames(10,"roll")
	await frames(8,"spin")
	await frames(10,"land")
	await frames(14,"fan")
	check(hud._cans_shown == start,"Balance must wait until arrival")
	await frames(12,"fly")
	await frames(16,"arrival")
	await frames(12,"result")
	check(hud._cans_shown == -1 and GameState.cans == start+6,"Reward total")
	GameState.add_cans(10,false)
	store.show_roll(10)
	await frames(35,"ten")
	check(store.got==10 and store.roll<=0,"Two digit dice result")
	store.dismiss()
	check(hud._cans_shown == -1,"Interrupted reward")
	GameState.add_currency(120,false)
	GameState.add_cans(2,false)
	hud.celebrate(Vector2(480,950),120,2)
	await frames(32)
	check(hud._gold_shown>=0 and hud._cans_shown==-1,"Independent arrival times")
	await frames(16)
	check(hud._gold_shown==-1 and hud._cans_shown==-1,"Mixed reward totals")
	t._lobby_goto(t.TAB_ITEMS,false)
	await frames(15)
	var book = t._wpn.book
	book.open_item("claw")
	await frames(16,"equipped")
	book.equip.pressed.emit()
	await frames(6,"empty")
	check(book.pop.is_visible_in_tree() and GameState.equipped_weapon()=="","Unequip in place")
	var path := "user://test_lobby_shop.json"
	check(GameState.write_save_text(path,JSON.stringify(GameState.save_dict())),"Test save")
	GameState.equip_weapon("claw")
	GameState.load_game(path)
	GameState.grant_starter_gear()
	GameState.draw_weapons(1,true)
	check(GameState.equipped_weapon()=="","Explicit empty selection lost")
	book.equip.pressed.emit()
	check(GameState.equipped_weapon()=="claw" and not GameState.weapon_unequipped,"Re-equip")
	var legacy := GameState.save_dict()
	legacy.erase("weapon_unequipped")
	legacy.weapon_equipped = ""
	check(GameState.write_save_text(path,JSON.stringify(legacy)),"Legacy save")
	GameState.load_game(path)
	GameState.grant_starter_gear()
	check(GameState.equipped_weapon()==GameState.STARTER_GEAR,"Legacy auto-equip")
	# Exercise expiry boundaries without purchasing or changing the real profile.
	var old_platform := Platform.impl
	var mock: PlatformBase = load("res://mobile/mobile_platform.gd").new()
	mock.set("mock",true)
	Platform.impl = mock
	var until := GameState.vip_until
	var buys := GameState.vip_buys
	var player_id := GameState.player_id
	GameState.player_id = "test-vip-"+str(Time.get_ticks_usec())
	GameState.vip_buys = 1
	t._lobby_goto(t.TAB_SHOP,false)
	await frames(12)
	store.change(3)
	GameState.vip_until = Bm.day_after(Bm.today(),4)
	store.sync_home()
	check(not store.notify_vip,"4 days should not notify")
	GameState.vip_until = Bm.day_after(Bm.today(),3)
	store.sync_home()
	check(store.notify_vip,"3 days should notify")
	store.change(0)
	check(not store.notify_vip and not Bm.on_sale(Bm.vip_sku()),"VIP visit clears dot and preserves purchase lock")
	store.change(3)
	check(not store.notify_vip,"Expiry notice must not repeat")
	GameState.vip_until = Bm.today()
	store.sync_home()
	check(not Bm.on_sale(Bm.vip_sku()),"Last day is still active")
	GameState.vip_until = Bm.day_after(Bm.today(),-1)
	store.sync_home()
	check(not store.notify_vip and Bm.vip_sku()==Bm.VIP and Bm.on_sale(Bm.VIP),"Renewal uses regular SKU after expiry")
	GameState.vip_until = until
	GameState.vip_buys = buys
	GameState.player_id = player_id
	Platform.impl = old_platform
	t.queue_free()
	print("LOBBY_SHOP ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if failed else 0)
