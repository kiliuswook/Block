extends Node
## godot --path . --fixed-fps 30 res://tests/test_lobby_motion.tscn -- --mobile --motion
const Title := preload("res://mobile/ui/title_mobile.tscn")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	GameState.save_enabled = false
	Bm.plays_force = 1
	get_window().content_scale_size = ScreenFit.BASE
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().size = Vector2i(390,844)
	await frames(2)
	var title = Title.instantiate()
	add_child(title)
	title._dismiss_splash()
	title._lobby_goto(title.TAB_BATTLE,false)
	await frames(50)
	var play = title._battle
	var key: Button = play.solo_btn
	var bounds := key.get_rect()
	key.button_down.emit()
	await frames(4)
	check(is_equal_approx(play.MeadowUI.press_depth(key),1.0),"Button must settle while held")
	key.button_up.emit()
	await frames(4)
	check(play.MeadowUI.press_depth(key)<0,"Button B rebound")
	key.button_down.emit()
	await frames(2)
	key.mouse_exited.emit()
	key.button_up.emit()
	await frames(8)
	check(play.MeadowUI.press_depth(key)==0 and key.get_rect()==bounds,"Cancel restores the face without moving input")
	var book = title._book
	var draw = title._draw_book
	check(play._take == 1 and play._age >= play.Pet.DURATION,"Play entry must finish once")
	check(play._actor_picture.material == null,"Play cat should match the collection without a white rim")
	var stage: float = 0.65 * 1.35 * play.view.x / 390.0
	check(is_equal_approx(play.island_scale*420,222*stage),"Play island at 135% on a tall phone")
	check(is_equal_approx(play._actor_picture.scale.x*play.ACTOR_WIDTH,106*stage),"Play cat and island must scale together")
	var help := (play.info_btns[0] as Button).get_global_rect()
	var gift := (play.reward_btn as Button).get_global_rect()
	check(help.size.is_equal_approx(gift.size) and is_equal_approx(help.position.y,gift.position.y) and help.end.x<=gift.position.x,"Guide and reward must share one row")
	title._lobby_goto(title.TAB_CHARS,true)
	await frames(60)
	check(book.reaction_count == 1 and book.clock-book.touched >= book.Pet.DURATION,"Book entry must finish once")
	title._lobby_goto(title.TAB_CHARS,false)
	await frames(5)
	check(book.reaction_count == 1,"Reselecting the current tab must not replay")
	for id in book.PET_IDS:
		for tier in [0,3]:
			check(book.motion.reviewed_skin(GameState.cat_skin(id,tier)),str(id))
	var wallet := Vector2i(GameState.gold,GameState.cans)
	for tab in [0,1]:
		var before: PackedVector2Array = draw.centers.duplicate()
		if tab == 0:
			title._lobby_goto(title.TAB_GACHA,false)
		else:
			draw.select(tab)
		await frames(8)
		check(draw.centers != before and draw.settle_left > 0,"Capsules must move")
		await frames(36)
		var settled: PackedVector2Array = draw.centers.duplicate()
		await frames(6)
		check(draw.settle_left == 0 and draw.centers == settled,"Capsules must settle")
		check(draw.crank < 0 and not title._gacha_show.visible,"Tab entry must not run a draw")
	check(wallet == Vector2i(GameState.gold,GameState.cans),"Entry must not spend currency")
	title._lobby_goto(title.TAB_BATTLE,true)
	await frames(60)
	check(play._take == 2 and book.reaction_count == 1,"Re-entry must play exactly once")
	play._pet_button.pressed.emit()
	check(play._take == 3 and play._age == 0.0, "Touch must restart the play cat reaction")
	# Play, currency labels and hit regions must use the same two rectangles.
	var pills := [title._energy_btn.get_global_rect(),title._achv_btn.get_global_rect()]
	for page in [title.TAB_SHOP,title.TAB_CHARS,title.TAB_ITEMS,title.TAB_GACHA]:
		title._lobby_goto(page,false)
		await frames(10)
		for i in 2:
			var pill: Button = title._user_hud._wallet_keys[i]
			check(pill.is_visible_in_tree() and pill.get_global_rect()==pills[i],"Currency alignment")
	GameState.gold = 1500
	GameState.cans = 150
	for j in 3:
		draw.select(j%2)
		await frames(8)
		draw.purchase(10)
		await frames(38)
		check(draw.prizes.size()==10 and draw.skip_btn.visible,"ten draws ready")
		if j==2:
			draw.touch_draw()
			await frames(37)
			draw.touch_draw()
			await frames(36)
			draw.touch_draw()
			await frames(10)
			check(draw.current==2,"two revealed")
		var committed := [GameState.gold,GameState.cans,GameState.copies.duplicate(),GameState.weapon_copies.duplicate()]
		var pull: Array = draw.prizes.duplicate(true)
		draw.skip_btn.pressed.emit()
		draw.skip_show()
		draw.touch_draw()
		await frames(12)
		check(draw.phase==draw.GATHER and not title._gacha_result.visible,"skip waits for flight")
		await frames(5)
		check(title._gacha_show.visible and draw.clock>=draw.ARRIVE,"tray visible after arrival")
		await frames(24)
		check(draw.hits.size()==10 and title._gacha_result.visible and not title._gacha_show.visible,"result after landing")
		check(pull==draw.prizes and committed==[GameState.gold,GameState.cans,GameState.copies,GameState.weapon_copies],"skip must not repeat rewards")
		draw.request_close()
		await frames(22)
	title.queue_free()
	await frames(3)
	print("Lobby motion ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if failed else 0)
