extends Node
## 세로 화면에서 새 블록이 기다리는 자리 — 예전(카메라 가운데에서 9칸 위) / 지금(계기판 카드
## 바로 아래)을 무한·스테이지 × 두 화면비로 나란히 찍는다.
## 실행: godot --path . res://tests/spawn_shots.tscn → .tmp_shots/spawn/spawn_sheet.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/spawn"
const M := "res://mobile/ui/main_mobile.tscn"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	var shots: Array[Image] = []
	for sz: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2400)]:
		var w := get_window()
		w.content_scale_size = Vector2i(1080, 1920)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(Vector2(sz) * 0.5)
		for i in 3:
			await get_tree().process_frame
		for mode: int in [GameState.MODE_ENDLESS, GameState.MODE_CLASSIC]:
			for old: bool in [true, false]:
				GameState.mode = mode
				var inst: Node = (load(M) as PackedScene).instantiate()
				add_child(inst)
				inst.get_node("TouchControls").visible = true
				var board: Node2D = inst.get_node("Board")
				if old:
					board.portrait_top = 0.0
				for i in 30:
					if old:
						board.portrait_top = 0.0
					await get_tree().process_frame
				var img := get_viewport().get_texture().get_image()
				img.save_png("%s/%s_%s_%dx%d.png" % [OUT, "endless" if mode == 1 else "classic",
						"before" if old else "after", sz.x, sz.y])
				img.resize(270, int(270.0 * img.get_height() / img.get_width()))
				shots.append(img)
				inst.queue_free()
				await get_tree().process_frame
	var h := 0
	for s in shots:
		h = maxi(h, s.get_height())
	var sheet := Image.create(270 * shots.size(), h, false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(270 * i, 0))
	sheet.save_png(OUT + "/spawn_sheet.png")
	print("spawn_shots done")
	get_tree().quit()
