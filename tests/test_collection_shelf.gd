extends Node
## --fixed-fps 30 res://tests/test_collection_shelf.tscn -- --mobile --motion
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
		var y: float = book.scroll.position.y
		var initial: String = book.featured
		await frames(2,tag+"-open")
		book._fold_to(true)
		await frames(2,tag+"-early")
		if not Motion._skip(): check(book.folding() and book.scroll.position.y<y,"moving")
		await frames(2,tag+"-mid")
		await frames(2,tag+"-late")
		await frames(5,tag+"-closed")
		check(book.fold_amount==1 and book.expand_key.visible and not book.fold_card.visible,"closed")
		if k==1:
			# All nine fit after collapse. A downward pull over a tile should
			# expand the shelf without selecting the item or firing its action.
			var pos: Vector2 = book.scroll.get_global_rect().get_center()
			_press(pos,true)
			_move(pos+Vector2(0,60))
			await frames(2)
			_press(pos+Vector2(0,60),false)
			await frames(14)
			check(not book.compact and book.fold_amount==0,"pull down on short gear list")
			check(not t._wpn.pop_open() and book.featured==initial,"drag consumed click")
			book._fold_to(true)
			await frames(12)
		book.expand_key.pressed.emit()
		await frames(10)
		check(book.fold_amount==0 and book.scroll.position.y==y,"expanded")
		book._scroll_shelf(24)
		await frames(3)
		var at: float = book.fold_amount
		book._scroll_shelf(0)
		if not Motion._skip(): check(book.fold_amount==at,"interrupt jumped")
		await frames(11)
		check(book.fold_amount==0 and not book.compact and book.detail_key.visible,"interrupt")
		check(book.featured==initial,"selection")
		if output!="":
			if k==0: book.open_cat(book.tiles.keys()[0])
			else: book.open_item("claw")
			await frames(40)
			for n in range(1,5):
				book.preview(n)
				for j in 18:
					await frames(2)
					await RenderingServer.frame_post_draw
					var rect := Rect2i(35,185,320,226) if k==0 else Rect2i(32,151,326,285)
					var shot := get_viewport().get_texture().get_image()
					shot.get_region(rect).save_png(output.path_join(tag+"-clip"+str(n)+"-"+str(j)+".png"))
					if j==17: shot.save_png(output.path_join(tag+"-stage"+str(n)+".png"))
			if k==0: t._close_char_pop()
			else: t._wpn.close_pop()
			await frames(12)
	t.queue_free()
	print("SHELF ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)


func _press(pos: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)
