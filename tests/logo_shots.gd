extends Node
## 타이틀 스플래시 로고 점검 캡처 — 조각 로고 애니메이션(0.25초 간격 8장), Press to play 호버,
## 세로 1080×1920 스플래시. 실행: godot --path E:\WonderWheel\Games\CatTris\dev res://tests/logo_shots.tscn
## 결과: .tmp_shots/logo_t*.png · logo_hover.png · logo_portrait.png, 로그 끝줄 logo_shots done

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots"
const T := "res://core/scenes/title.tscn"
const TM := "res://mobile/ui/title_mobile.tscn"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.size = Vector2i(1920, 1080)
	w.content_scale_size = Vector2i(1920, 1080)
	await get_tree().process_frame
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	get_viewport().warp_mouse(Vector2(200, 200))
	for f in 20:
		await get_tree().process_frame
	for i in 8:
		_save("logo_t%d" % i)
		await get_tree().create_timer(0.25).timeout
		await get_tree().process_frame
	get_viewport().warp_mouse(Vector2(960, 945))
	for f in 30:
		await get_tree().process_frame
	_save("logo_hover")
	inst.queue_free()
	await get_tree().process_frame
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	inst = (load(TM) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	for f in 30:
		await get_tree().process_frame
	_save("logo_portrait")
	print("logo_shots done")
	get_tree().quit()


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(OUT + "/%s.png" % name)
