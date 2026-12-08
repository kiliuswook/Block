extends Node
## 냥이 공중 동작 캡처 (docs/systems/air_moves.md) — 1080×1920 세로, 스테이지·무한.
## 벽 붙기 → 반대편 벽 점프 → 이단 점프 고리, 무한도 같은 동작.
## 실행: godot --path . res://tests/air_shots.tscn → .tmp_shots/air/air_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/air"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await _fit(Vector2i(1080, 1920))
	var imgs: Array[Image] = []
	for m in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		GameState.mode = m
		var tag := "stage" if m == GameState.MODE_CLASSIC else "endless"
		var inst := await _open()
		var board: Node2D = inst.get_node("Board")
		var p: Node2D = board.player
		if m == GameState.MODE_ENDLESS:
			board.lava_y = (board.rows + 6) * board.CELL
		p.position = Vector2(p.SIZE / 2.0, (board.rows - 7) * board.CELL)
		p.velocity = Vector2.ZERO
		p.on_floor = false
		Input.action_press("move_left")
		await _secs(0.25)
		imgs.append(_shot(tag + "_cling"))
		Input.action_release("move_left")
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		await _secs(0.12)
		imgs.append(_shot(tag + "_walljump"))
		await _secs(0.2)
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		await _secs(0.06)
		imgs.append(_shot(tag + "_double"))
		print("%s: air_moves=%s cling_side? last_wall=%d air_jumps=%d" % [tag, board.air_moves, p.last_wall_side, p.air_jumps_left])
		inst.queue_free()
		await _frames(3)
	var isz := imgs[0].get_size()
	var sheet := Image.create(isz.x * 3, isz.y * 2, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, isz), Vector2i(isz.x * (i % 3), isz.y * (i / 3)))
	sheet.save_png(OUT + "/air_sheet.png")
	print("air_shots done")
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
