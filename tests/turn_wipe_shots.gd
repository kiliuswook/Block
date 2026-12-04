extends Node
## 턴 규칙 차례 전환 집중 연출(turn_wipe.gd) 캡처 — 1080×1920 스테이지 모드에서
## 블록 → 냥이 차례(바로 내리기 직후)와 냥이 → 블록 차례(새 블록이 나온 직후)를 세 순간씩.
## 실행: godot --path . res://tests/turn_wipe_shots.tscn → .tmp_shots/turn/turn_wipe_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/turn"
const MOMENTS := [0.06, 0.2, 0.4]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_TURN
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	GameState.mode = GameState.MODE_CLASSIC
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await _frames(2)
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = true
	await _secs(0.5)
	var board: Node2D = inst.get("board")
	var wipe: Control = inst.get("turn_wipe")
	var imgs: Array[Image] = []
	# 블록 → 냥이 차례
	board.piece_pos.x = board.COLS - 4
	Input.action_press("soft_drop")
	await _frames(2)
	Input.action_release("soft_drop")
	imgs.append_array(await _moments(wipe, "to_cat"))
	# 냥이 → 블록 차례
	var t0 := Time.get_ticks_msec()
	while not board.block_turn() and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
	imgs.append_array(await _moments(wipe, "to_block"))
	var isz := imgs[0].get_size()
	var sheet := Image.create(isz.x * imgs.size(), isz.y, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, isz), Vector2i(isz.x * i, 0))
	sheet.save_png(OUT + "/turn_wipe_sheet.png")
	print("turn_wipe_shots done (%s)" % ("played" if imgs.size() == 6 else "?"))
	get_tree().quit()


func _moments(wipe: Control, tag: String) -> Array[Image]:
	var out: Array[Image] = []
	var t0 := Time.get_ticks_msec()
	while not wipe.playing() and Time.get_ticks_msec() - t0 < 2000:
		await get_tree().process_frame
	var start := Time.get_ticks_msec()
	for m: float in MOMENTS:
		while (Time.get_ticks_msec() - start) / 1000.0 < m:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/wipe_%s_%d.png" % [OUT, tag, int(m * 100)])
		out.append(img)
	return out


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
