extends Node
## 턴 규칙 차례별 버튼 캡처 — 세 화면 비율(폰 9:16 · 태블릿 10:16 · 긴 폰 9:19.5) × 두 모드 ×
## (블록 차례: ◀▶ 블록 패드 + 회전 / 냥이 차례: ◀▶ 냥이 패드 + 점프).
## 실행: godot --path . res://tests/turn_shots.tscn → .tmp_shots/turn/turn_sheet_<가로>x<세로>.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/turn"
const SIZES := [Vector2i(1080, 1920), Vector2i(1200, 1920), Vector2i(1080, 2340)]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_TURN
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	for sz: Vector2i in SIZES:
		await _fit(sz)
		var imgs: Array[Image] = []
		for m: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
			GameState.mode = m
			var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
			add_child(inst)
			inst.get_node("TouchControls").visible = true
			await _secs(0.3)
			for i in 2:
				Input.action_press("move_left")
				await _frames(3)
				Input.action_release("move_left")
				await _frames(3)
			await _secs(0.25)
			imgs.append(_shot("%dx%d_%d_block" % [sz.x, sz.y, m]))
			Input.action_press("soft_drop")
			await _frames(3)
			Input.action_release("soft_drop")
			Input.action_press("move_right")
			await _secs(0.4)
			Input.action_release("move_right")
			imgs.append(_shot("%dx%d_%d_cat" % [sz.x, sz.y, m]))
			inst.queue_free()
			await _frames(3)
		var isz := imgs[0].get_size()
		var sheet := Image.create(isz.x * 4, isz.y, false, imgs[0].get_format())
		for i in imgs.size():
			sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, isz), Vector2i(isz.x * i, 0))
		sheet.resize(isz.x * 2, isz.y / 2)
		sheet.save_png("%s/turn_sheet_%dx%d.png" % [OUT, sz.x, sz.y])
	# 다섯 조작 방식 × 두 차례 (블록 차례 "바로 내리기" · 냥이 차례 "빨리 내리기") → scheme_sheet.png
	await _fit(Vector2i(1080, 1920))
	GameState.mode = GameState.MODE_CLASSIC
	var rows: Array[Image] = []
	for k: int in range(GameState.TOUCH_MAX + 1):
		GameState.touch_scheme = k
		var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
		add_child(inst)
		inst.get_node("TouchControls").visible = true
		await _secs(0.5)
		rows.append(_shot("scheme%d_block" % k))
		Input.action_press("soft_drop")
		await _secs(0.35)
		rows.append(_shot("scheme%d_cat" % k))
		Input.action_release("soft_drop")
		inst.queue_free()
		await _frames(3)
	var rs := rows[0].get_size()
	var sh := Image.create(rs.x * rows.size(), rs.y, false, rows[0].get_format())
	for i in rows.size():
		sh.blit_rect(rows[i], Rect2i(Vector2i.ZERO, rs), Vector2i(rs.x * i, 0))
	sh.resize(rs.x * rows.size() / 2, rs.y / 2)
	sh.save_png(OUT + "/scheme_sheet.png")
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	print("turn_shots done")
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
