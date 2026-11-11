extends Node2D
## 무대 냥이 앞발 흔들기 점검 — 시안([세기 feet_wave_gain, 회전 축 높이 feet_pivot])별로 크림 냥이를 나란히 그리고
## 2초를 20칸으로 찍는다. 실행: godot --path E:\WonderWheel\Games\CatTris\dev res://tests/paw_wave_sheet.tscn
## 결과: .tmp_shots/paw_wave_f00~19.png (gif 는 tools 없이 파이썬으로 묶는다)

const CatSprite := preload("res://core/scripts/cat_sprite.gd")
## [세기, 축 높이(0 위 · 0.5 가운데 · 1 아래)]
const VARIANTS := [[0.7, 0.5], [0.7, 1.0], [1.0, 1.0]]
const W := 900
const H := 380

var _t := 0.0


func _ready() -> void:
	var w := get_window()
	w.size = Vector2i(W, H)
	w.content_scale_size = Vector2i(W, H)
	DirAccess.make_dir_recursive_absolute("res://.tmp_shots")
	for f in 20:
		_t = f * 0.1
		queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("res://.tmp_shots/paw_wave_f%02d.png" % f)
	CatSprite.feet_wave_gain = 0.7
	CatSprite.feet_pivot = 0.5
	print("paw_wave_sheet done")
	get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color("95dfff"))
	for i in VARIANTS.size():
		CatSprite.feet_wave_gain = float(VARIANTS[i][0])
		CatSprite.feet_pivot = float(VARIANTS[i][1])
		var skin: Dictionary = GameState.cat_skin("cream").duplicate()
		skin["wave"] = _t
		Player.paint_cat(self, Vector2(150 + i * 300, 175), 240.0, 0.0, true, false, skin)
	CatSprite.feet_wave_gain = 0.7
	CatSprite.feet_pivot = 0.5
