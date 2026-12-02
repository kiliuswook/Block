extends Node
## 간편 규칙 "곧 떨어진다" 연출 캡처 — 머문 시간 0 · 0.4 · 0.7 · 0.95초와 놓인 직후.
## 실행: godot --path . res://tests/simple_shots.tscn -- --out=<폴더>
## → <out>/simple_hover_<n>.png + simple_hover_sheet.png (우물 위쪽만 잘라 이어 붙임)

var _out := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/simple"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.size = Vector2i(540, 960)
	GameState.mode = GameState.MODE_CLASSIC
	GameState.simple_rules = true
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = true
	var board: Node2D = inst.get_node("Board")
	for i in 20:
		await get_tree().process_frame
	board.playing = false  # 시간을 멈추고 머문 정도만 바꿔 가며 찍는다
	var imgs: Array[Image] = []
	var n := 0
	# 머무름 0 · 0.6초 → 자리 확정 직후 · 예고 0.5초 · 예고 0.9초 → (아래) 떨어지는 중
	for st: Array in [[0.0, 0.0], [0.6, 0.0], [1.0, 1.0], [1.0, 0.5], [1.0, 0.1]]:
		board.hover_t = float(st[0]) * board.HOVER_DROP_TIME
		board.drop_t = float(st[1]) * board.DROP_DELAY
		board.track_timer = 1.5
		board.queue_redraw()
		for i in 3:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/simple_hover_%d.png" % [_out, n])
		imgs.append(img)
		n += 1
	board.playing = true
	board.drop_t = 0.02
	board.track_timer = 1.5
	for i in 6:
		await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("%s/simple_hover_%d.png" % [_out, n])
	imgs.append(img2)
	var sz := imgs[0].get_size()
	var crop := Rect2i(0, 0, sz.x, int(sz.y * 0.62))
	var sheet := Image.create(crop.size.x * imgs.size(), crop.size.y, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], crop, Vector2i(crop.size.x * i, 0))
	sheet.save_png("%s/simple_hover_sheet.png" % _out)
	print("simple_shots done")
	get_tree().quit()
