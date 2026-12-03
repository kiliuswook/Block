extends Node
## 턴 규칙 차례별 캡처 — 두 모드 × (블록 차례 시작 · 블록 옮긴 뒤 · 냥이 차례).
## 실행: godot --path . res://tests/turn_shots.tscn → .tmp_shots/turn/turn_sheet.png

var _out := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/turn"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.size = Vector2i(540, 960)
	GameState.rules = GameState.RULES_TURN
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var imgs: Array[Image] = []
	for m: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		GameState.mode = m
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		add_child(inst)
		inst.get_node("TouchControls").visible = true
		await _secs(0.4)
		imgs.append(_shot("%d_block_start" % m))
		for i in 3:
			Input.action_press("move_left")
			await _frames(3)
			Input.action_release("move_left")
			await _frames(3)
		await _secs(1.2)
		imgs.append(_shot("%d_block_moved" % m))
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		Input.action_press("move_right")
		await _secs(0.5)
		Input.action_release("move_right")
		imgs.append(_shot("%d_cat_turn" % m))
		inst.queue_free()
		await _frames(3)
	var sz := imgs[0].get_size()
	var sheet := Image.create(sz.x * 3, sz.y * 2, false, imgs[0].get_format())
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, sz), Vector2i(sz.x * (i % 3), sz.y * (i / 3)))
	sheet.resize(sz.x * 3 / 2, sz.y)
	sheet.save_png("%s/turn_sheet.png" % _out)
	print("turn_shots done")
	get_tree().quit()


func _shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [_out, name])
	return img


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
