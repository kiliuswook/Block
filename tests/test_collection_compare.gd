extends Node
## --fixed-fps 30 res://tests/test_collection_compare.tscn -- --mobile --motion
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
		if k==0: book.open_cat(GameState.selected_cat)
		else: book.open_item("claw")
		await frames(18)
		book.preview(4)
		await frames(18,tag+"-single")
		change(book,k,true)
		await frames(3,tag+"-into")
		if not Motion._skip(): check(book.compare_mix>0 and book.compare_mix<1,"split progress")
		await frames(7,tag+"-pair")
		check(book.compare_mix==1,"pair")
		if k==1: check(book.clip.size==Vector2(152,155) and book.other.visible,"two cameras")
		else: check(book.compare_left.visible,"reference cat")
		change(book,k,false)
		await frames(3,tag+"-back")
		await frames(8,tag+"-rest")
		check(book.compare_mix==0,"single")
		if k==1: check(book.clip.size==Vector2(316,190) and not book.other.visible,"one camera")
		else: check(not book.compare_left.visible,"no reference")
		change(book,k,true)
		await frames(3)
		var before: float = book.compare_mix
		change(book,k,false)
		if not Motion._skip(): check(is_equal_approx(before,book.compare_mix),"reversal")
		await frames(2)
		change(book,k,true)
		await frames(2)
		book.preview(3)
		await frames(11)
		check(book.compare_mix==1,"stage while splitting")
		change(book,k,false)
		await frames(2)
		if k==0: t._close_char_pop()
		else: t._wpn.close_pop()
		await frames(14)
		check(book.compare_mix==0 and not book.compare_motion,"closed")
		check(wallet==Vector2i(GameState.gold,GameState.cans),"wallet")
	t.queue_free()
	print("COMPARE ", "FAIL" if failed else "PASS")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(),1 if failed else 0)

func change(book,k: int,paired: bool) -> void:
	if k==0: book.toggle_compare()
	else: book.switch("compare" if paired else "detail")
