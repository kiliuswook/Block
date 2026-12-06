extends Node
## 무한의 계단 용암 연출 캡처 (모바일 세로 1080×1920).
## 실행: godot --path . res://tests/lava_shots.tscn -- --out=<폴더> [--tag=after] [--full] [--wide]
##   --full = 1080×1920 그대로(기본은 반 크기 창) · --wide = PC용 Google Play Games 가로 판
## → <out>/lava_<tag>_near.png(발끝 바로 아래) · lava_<tag>_mid.png(화면 가운데쯤)
##   · lava_<tag>_crop.png(두 장의 용암 부분을 잘라 이어 붙임, 시간 세 점)

var _out := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/lava"
var _tag := "now"
const ScreenFit := preload("res://core/scripts/screen_fit.gd")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var w := get_window()
	# -- --wide: PC용 Google Play Games 가로 판 (ScreenFit.landscape, 규칙은 휴대전화와 같다)
	var wide := "--wide" in OS.get_cmdline_user_args()
	if wide:
		ScreenFit.landscape = true
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = ScreenFit.LAND_BASE
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(1280, 720)
		for i in 3:
			await get_tree().process_frame
	else:
		w.content_scale_size = Vector2i(1080, 1920)
	if not wide:
		w.size = Vector2i(1080, 1920) if "--full" in OS.get_cmdline_user_args() else Vector2i(540, 960)
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = not wide
	var b: Node2D = inst.get_node("Board")
	for i in 20:
		await get_tree().process_frame
	b.fever_gauge = 0.0
	# 출발 바닥보다 10줄 위에 발판을 깔고 냥이를 올린다 — 용암을 화면 가운데쯤에 둘 수 있게.
	for x in range(EscapeBoard.COLS):
		b.grid[Vector2i(x, -10)] = Board.PIECES[x % 7]
	b.best_height = 11
	var p: Node2D = b.get_node("Player")
	p.position = Vector2(EscapeBoard.COLS * EscapeBoard.CELL * 0.5,
			-10.0 * EscapeBoard.CELL - Player.SIZE / 2.0)
	b.lava_y = p.position.y + EscapeBoard.CELL * 12.0
	for i in 40:  # 카메라가 냥이를 따라 올라오게 몇 프레임 돌린다
		await get_tree().process_frame
	var crops: Array[Image] = []
	# 발끝 1.4칸 아래 (발끝 세이브 열기 띠까지 보인다) · 발끝 4칸 아래
	for shot: Array in [["near", 1.4], ["mid", 5.0]]:
		for t: float in [0.0, 0.7, 1.9]:
			b.playing = false
			b.lava_phase = 10.0 + t
			var feet: float = p.position.y + Player.SIZE / 2.0
			b.lava_y = feet + EscapeBoard.CELL * float(shot[1])
			b.fever_near = 1.0 if shot[0] == "near" else 0.0
			b.queue_redraw()
			for i in 3:
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			if t == 0.0:
				img.save_png("%s/lava_%s_%s.png" % [_out, _tag, shot[0]])
			# 용암 수면 주변을 잘라 둔다 (화면 좌표로 바꿔서).
			var sy: float = (b.get_global_transform_with_canvas() * Vector2(0, b.lava_y)).y
			var top := clampi(int(sy) - 260, 0, img.get_height() - 520)
			crops.append(img.get_region(Rect2i(0, top, img.get_width(), 520)))
	var sheet := Image.create(crops[0].get_width(), 520 * crops.size(), false, crops[0].get_format())
	for i in crops.size():
		sheet.blit_rect(crops[i], Rect2i(0, 0, crops[i].get_width(), 520), Vector2i(0, 520 * i))
	sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2)
	sheet.save_png("%s/lava_%s_crop.png" % [_out, _tag])
	print("lava shots -> ", _out)
	get_tree().quit()
