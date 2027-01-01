extends Node
## --fixed-fps 30 res://tests/test_lobby_dialog.tscn -- --mobile --motion
const Title := preload("res://mobile/ui/title_mobile.tscn")
const Fit := preload("res://core/scripts/screen_fit.gd")
const Motion := preload("res://core/scripts/ui_motion.gd")
var failed := false
var output := ""
var recording := false
var frame_index := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func frames(n: int, shot := "") -> void:
	for i in n:
		await get_tree().process_frame
		var named := i==n-1 and shot!=""
		if output!="" and (recording or named):
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			if named:
				image.save_png(output.path_join(shot+".png"))
			if recording:
				image.save_png(output.path_join("frame-%02d.png"%frame_index))
				frame_index += 1

func inspect(d, action: Callable, label: String) -> void:
	check(d.layer.visible and is_equal_approx(d.scale.x,0.94),label+" entry")
	await frames(1,label+"-entry")
	await frames(4,label+"-peak")
	check(d.scale.x>1 and d.scale.x<=1.011,label+" peak")
	var center: Vector2 = d.card.get_global_rect().get_center()
	await frames(4,label+"-open")
	check(d.scale==Vector2.ONE and center.distance_to(d.card.get_global_rect().get_center())<1,label+" pivot")
	action.call()
	action.call()
	await frames(3,label+"-exit")
	check(d.closing and d.layer.modulate.a<1 and d.scale.x<1,label+" exit")
	check(d.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED,label+" input lock")
	await frames(5)
	check(not d.layer.visible and not d.closing and d.scale==Vector2.ONE,label+" reset")
	print(label," checked")

func _ready() -> void:
	GameState.save_enabled = false
	GameState.nick_custom = true
	TranslationServer.set_locale("ko")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	var w := get_window()
	w.content_scale_size = Fit.BASE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(320,640) if "--compact" in OS.get_cmdline_user_args() else Vector2i(390,844)
	await frames(3)
	var t = Title.instantiate()
	add_child(t)
	t._dismiss_splash()
	t._lobby_goto(t.TAB_SHOP,false)
	await frames(65,"shop")
	var shop = t._store
	shop.detail("vip",0)
	if Motion._skip():
		check(shop.dialog.scale==Vector2.ONE,"Immediate mode")
		shop.request_close()
		check(not shop.layer.visible,"Immediate close")
	else:
		recording = true
		await inspect(shop.dialog,shop.request_close,"vip")
		recording = false
		shop.detail("vip",0)
		await frames(2,"early")
		shop.request_close()
		await frames(1)
		shop.dismiss()
		shop.detail("attend",0)
		await frames(10)
		check(shop.layer.visible and shop.state=="attend" and shop.dialog.scale==Vector2.ONE,"Interrupted close")
		shop.layout()
		check(shop.dialog.scale==Vector2.ONE,"Internal layout replay")
		shop.dismiss()
		t._lobby_goto(t.TAB_ITEMS,false)
		await frames(8)
		var gear = t._wpn.book
		gear.open_item("claw")
		await inspect(gear.dialog,gear.request_close,"gear")
		gear.open_item("claw")
		await frames(10)
		gear.preview(3)
		check(gear.dialog.scale==Vector2.ONE,"Stage switch replay")
		t._wpn.close_pop()
		t._lobby_goto(t.TAB_CHARS,false)
		await frames(8)
		t._book.open_cat(GameState.selected_cat)
		await inspect(t._book.dialog,t._char_pop.get_meta("user_close"),"cat")
		t._lobby_goto(t.TAB_GACHA,false)
		await frames(8)
		t._draw_book.open_odds()
		await inspect(t._draw_book.dialog,t._draw_book.request_close,"odds")
		t._lobby_goto(t.TAB_BATTLE,false)
		await frames(8)
		t._show_preferences()
		await inspect(t._preferences.dialog,t._preferences.close,"settings")
		t._open_achv()
		await inspect(t._achv.dialog,t._achv.close,"achievements")
		t._profile.open_mine()
		await inspect(t._profile.dialog,t._profile.close,"profile")
		# Offline test runs may omit the online inbox launcher.
		var inbox = t._mail_pop
		if inbox == null:
			inbox = preload("res://mobile/ui/mail_popup.gd").new()
			t.get_node("UI").add_child(inbox)
		inbox.open_with([])
		await inspect(inbox.dialog,inbox.close,"mail")
		var energy = preload("res://mobile/ui/meadow_energy.gd").new()
		t.get_node("UI").add_child(energy)
		energy.open(-1,t._energy_btn,true)
		await inspect(energy.dialog,energy.close,"energy")
		var wallet = preload("res://mobile/ui/meadow_wallet.gd").new()
		t.get_node("UI").add_child(wallet)
		wallet.open(true,50)
		await inspect(wallet.dialog,wallet.close,"wallet")
		wallet.open(true,50)
		await frames(2)
		wallet._go(1)
		check(not wallet.visible and not wallet.dialog.closing,"Wallet navigation clears overlay")
		var guide = t.get_node("UI/SurvivalGuide")
		guide.open(false)
		await inspect(guide.dialog,guide.close,"guide")
		var rank_view = t.get_node("UI/MeadowRank")
		rank_view.open(false)
		await inspect(rank_view.dialog,rank_view.close,"rank")
		shop.detail("attend",0)
		await inspect(shop.dialog,shop.request_close,"attend")
	t.queue_free()
	await frames(4)
	print("Dialog B ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)
