extends Node
## 모바일 타이틀 메인 메뉴 캡처 — 세 화면비(폰 1080×1920 · 긴 폰 1080×2400 · 폴드 펼침 1800×2160).
## 메뉴 + 캐릭터 페이지(뒤로가기 자리) + 설정 페이지. 실행: godot --path . res://tests/title_menu_shots.tscn
## → .tmp_shots/title_menu/<이름>_<가로>x<세로>.png, menu_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/title_menu"
const SIZES := [Vector2i(1080, 1920), Vector2i(1080, 2400), Vector2i(1800, 2160)]
const TITLE := "res://mobile/ui/title_mobile.tscn"


func _ready() -> void:
	var tag_arg := ""
	for a in OS.get_cmdline_user_args():
		tag_arg = a
	DirAccess.make_dir_recursive_absolute(OUT)
	await get_tree().process_frame
	var menus: Array[Image] = []
	for sz: Vector2i in SIZES:
		await _fit(sz)
		var tag := "%dx%d" % [sz.x, sz.y]
		menus.append(await _shot("menu_" + tag + tag_arg, func(i: Node) -> void: i._dismiss_splash()))
		await _shot("chars_" + tag + tag_arg, func(i: Node) -> void: i._open_chars(true))
		await _shot("settings_" + tag + tag_arg, func(i: Node) -> void: i._settings.open())
	var h := 960
	var sheet := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var ws: Array[int] = []
	var total := 0
	for im in menus:
		var w := int(im.get_width() * float(h) / im.get_height())
		ws.append(w)
		total += w + 20
	sheet = Image.create(total, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.2, 0.2, 0.2))
	var x := 0
	for i in menus.size():
		var im := menus[i]
		im.convert(Image.FORMAT_RGBA8)
		im.resize(ws[i], h)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 0))
		x += ws[i] + 20
	sheet.save_png(OUT + "/menu_sheet" + tag_arg + ".png")
	print("title_menu_shots done")
	get_tree().quit()


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(name: String, setup: Callable) -> Image:
	var inst: Node = (load(TITLE) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	setup.call(inst)
	for i in range(40):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + "/" + name + ".png")
	inst.queue_free()
	await get_tree().process_frame
	return img
