extends Node
## 모바일 로비 캡처 (docs/systems/lobby.md) — 네 화면비(폰 9:16 · 긴 폰 9:20 + 노치 · 태블릿 10:16 ·
## 폴드 펼침) × 다섯 탭(상점 · 뽑기[캐릭터|선택|장비] · 멀티 · 캐릭터 · 장비) + 넘기는 중간 + 설정 · 모드 선택 · 종료 확인.
## 실행: godot --path . res://tests/title_menu_shots.tscn
## → .tmp_shots/title_menu/<탭>_<가로>x<세로>.png, lobby_sheet_<가로>x<세로>.png, menu_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/title_menu"
const SIZES := [Vector2i(1080, 1920), Vector2i(1080, 2400), Vector2i(1200, 1920),
		Vector2i(1800, 2160)]
const SAFE := [Vector2.ZERO, Vector2(110, 60), Vector2.ZERO, Vector2(40, 30)]  # 위 · 아래 여백
const TITLE := "res://mobile/ui/title_mobile.tscn"
const ScreenFit := preload("res://core/scripts/screen_fit.gd")


func _ready() -> void:
	var tag_arg := ""
	for a in OS.get_cmdline_user_args():
		tag_arg = a
	DirAccess.make_dir_recursive_absolute(OUT)
	await get_tree().process_frame
	var menus: Array[Image] = []
	for k in SIZES.size():
		var sz: Vector2i = SIZES[k]
		ScreenFit.debug_safe = SAFE[k]
		await _fit(sz)
		var tag := "%dx%d" % [sz.x, sz.y]
		var row: Array[Image] = []
		# 2026-12-12 탭 = 상점 · 뽑기(열 3) · 멀티 · 캐릭터 · 장비
		var shots := [["shop_", 0, 0], ["gacha_", 1, 0], ["gachapick_", 1, 1], ["geargacha_", 1, 2],
				["battle_", 2, 0], ["chars_", 3, 0], ["items_", 4, 0]]
		for sh: Array in shots:
			var img := await _shot(str(sh[0]) + tag + tag_arg, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(int(sh[1]), false)
				if int(sh[1]) == i.TAB_GACHA:
					i._set_gacha_tab(int(sh[2])))
			row.append(img)
			if str(sh[0]) == "battle_":
				menus.append(img)
		row.append(await _shot("swipe_" + tag + tag_arg, func(i: Node) -> void:
			i._dismiss_splash()
			i._pager._set_x(-1.5 * i.vw)
			i._tabs.at = 1.5))
		await _shot("settings_" + tag + tag_arg, func(i: Node) -> void: i._settings.open())
		await _shot("modes_" + tag + tag_arg, func(i: Node) -> void: i._open_modes())
		await _shot("quit_" + tag + tag_arg, func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_back())
		_sheet(row, 960).save_png(OUT + "/lobby_sheet_" + tag + tag_arg + ".png")
	ScreenFit.debug_safe = Vector2(-1.0, -1.0)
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


func _sheet(imgs: Array[Image], h: int) -> Image:
	var total := 0
	var ws: Array[int] = []
	for im in imgs:
		var w := int(im.get_width() * float(h) / im.get_height())
		ws.append(w)
		total += w + 20
	var sheet := Image.create(total, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.2, 0.2, 0.2))
	var x := 0
	for i in imgs.size():
		var im := imgs[i].duplicate() as Image
		im.convert(Image.FORMAT_RGBA8)
		im.resize(ws[i], h)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 0))
		x += ws[i] + 20
	return sheet
