extends Node
## 냥이 몸짓 캡처 (docs/systems/cat_motion.md) — 1080×1920 세로 판에서 서 있기 → 달리기 → 점프 → 착지 → 대시를
## 0.04초 간격으로 냥이 둘레만 잘라 한 장에 늘어놓는다.
## 실행: godot --path . res://tests/cat_motion_shots.tscn → .tmp_shots/cat_motion/cat_motion_sheet.png (+ 낱장 fNN.png)

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/cat_motion"
const CROP := 220
const COLS := 10
const STEP := 0.04


var _frames_out: Array[Image] = []
var _p: Node2D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.mode = GameState.MODE_ENDLESS
	await _fit(Vector2i(1080, 1920))
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await _secs(0.4)
	var board: Node2D = inst.get_node("Board")
	board.lava_y = (board.rows + 6) * board.CELL
	_p = board.player
	_p.position = Vector2(board.CELL * 2.5, (board.rows - 1) * board.CELL - _p.SIZE / 2.0)
	_p.velocity = Vector2.ZERO
	await _grab(6)  # 서 있기 (숨쉬기)
	Input.action_press("move_right")
	await _grab(8)  # 달리기
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _grab(14)  # 도약 → 꼭대기 → 낙하 → 착지
	Input.action_release("move_right")
	await _grab(8)  # 착지 출렁임
	# 대시 (왼쪽 두 번 두드리기)
	for i in 2:
		Input.action_press("move_left")
		await _frames(2)
		Input.action_release("move_left")
		await _frames(2)
	Input.action_press("move_left")
	await _grab(8)
	Input.action_release("move_left")
	await _grab(6)
	var rows := ceili(float(_frames_out.size()) / COLS)
	var sheet := Image.create(CROP * COLS, CROP * rows, false, _frames_out[0].get_format())
	sheet.fill(Color.WHITE)
	for i in _frames_out.size():
		sheet.blit_rect(_frames_out[i], Rect2i(0, 0, CROP, CROP), Vector2i(CROP * (i % COLS), CROP * (i / COLS)))
	sheet.save_png(OUT + "/cat_motion_sheet.png")
	print("cat_motion_shots done: %d frames" % _frames_out.size())
	get_tree().quit()


func _grab(n: int) -> void:
	for i in n:
		await _secs(STEP)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
		var at := (_p.get_global_transform_with_canvas().origin * k).round()
		var side := int(_p.SIZE * 3.2 * k.x)
		var r := Rect2i(Vector2i(at) - Vector2i(side / 2, side / 2 + int(_p.SIZE * 0.4 * k.x)), Vector2i(side, side))
		r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var c := img.get_region(r)
		c.resize(CROP, CROP, Image.INTERPOLATE_LANCZOS)
		c.save_png("%s/f%02d.png" % [OUT, _frames_out.size()])
		_frames_out.append(c)


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz
	await get_tree().process_frame
	await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
