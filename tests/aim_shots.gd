extends Node
## 냥이 조준 규칙 캡처 (docs/systems/aim_rules.md) — 1080×1920 세로, 두 모드 나란히.
## ① 스테이지: 냥이를 따라오는 블록 ② 스테이지: 쌓인 벽에 막혀 조준만 왼쪽으로
## ③ 무한: 용암 턱에서 멈추고 조준이 용암 위로 ④ 무한: 놓은 뒤 냥이 차례
## 실행: godot --path . res://tests/aim_shots.tscn → .tmp_shots/aim/aim_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/aim"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_AIM
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	await _fit(Vector2i(1080, 1920))
	var imgs: Array[Image] = []
	# 스테이지
	GameState.mode = GameState.MODE_CLASSIC
	var inst := await _open()
	var board: Node2D = inst.get_node("Board")
	Input.action_press("move_right")
	await _secs(0.45)
	Input.action_release("move_right")
	await _secs(0.3)
	imgs.append(_shot("stage_follow"))
	var bottom: int = board.rows - 1
	for y in range(bottom - 4, bottom + 1):
		board.grid[Vector2i(3, y)] = "I"
	board.player.position.x = 5.5 * board.CELL
	Input.action_press("move_left")
	await _secs(1.2)
	imgs.append(_shot("stage_push"))
	Input.action_release("move_left")
	inst.queue_free()
	await _frames(3)
	# 무한
	GameState.mode = GameState.MODE_ENDLESS
	inst = await _open()
	board = inst.get_node("Board")
	bottom = board.rows - 1
	for x in range(5, 10):
		for y in range(bottom - 2, bottom + 1):
			board.grid[Vector2i(x, y)] = "O"
	board.player.position = Vector2(7.5 * board.CELL, (bottom - 3) * board.CELL)
	board.lava_y = (bottom - 1) * board.CELL
	await _secs(0.3)
	Input.action_press("move_left")
	await _secs(1.3)
	board.lava_y = (bottom - 1) * board.CELL
	imgs.append(_shot("endless_lava_aim"))
	Input.action_release("move_left")
	Input.action_press("soft_drop")
	await _frames(3)
	Input.action_release("soft_drop")
	Input.action_press("move_right")
	await _secs(0.35)
	Input.action_release("move_right")
	imgs.append(_shot("endless_cat_turn"))
	inst.queue_free()
	await _frames(3)
	var isz := imgs[0].get_size()
	var sheet := Image.create(isz.x * imgs.size(), isz.y, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, isz), Vector2i(isz.x * i, 0))
	sheet.save_png(OUT + "/aim_sheet.png")
	GameState.rules = GameState.RULES_TURN
	print("aim_shots done")
	get_tree().quit()


func _open() -> Node:
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = true
	await _secs(0.4)
	return inst


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])
	return img


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
