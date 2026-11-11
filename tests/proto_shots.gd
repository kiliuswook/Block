extends Node
## 피그마 프로토타입 반영 점검 캡처 — 흐르는 배경·무대 냥이 앞발(0초/0.5초 두 장),
## 상점 판 호버, 랭킹(주간·누적), 일시정지, 설정, 세로 1080×1920 타이틀·상점·랭킹.
## 실행: godot --path E:\WonderWheel\Games\CatTris\dev res://tests/proto_shots.tscn
## 결과: .tmp_shots/proto_*.png, 로그 끝줄 proto_shots done

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots"
const T := "res://core/scenes/title.tscn"
const M := "res://core/scenes/main.tscn"
const TM := "res://mobile/ui/title_mobile.tscn"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.size = Vector2i(1920, 1080)
	w.content_scale_size = Vector2i(1920, 1080)
	await get_tree().process_frame
	# 흐름·앞발: 같은 화면을 0.5초 간격으로 두 번 찍는다.
	await _pair("menu", T, func(i: Node) -> void: i._dismiss_splash())
	await _pair("shop_flow", T, func(i: Node) -> void: i._open_gacha())
	await _shot("shop", T, func(i: Node) -> void: i._open_gacha())
	await _shot("shop_hover", T, func(i: Node) -> void: i._open_gacha(), _hover_first)
	await _shot("ranks_weekly", T, func(i: Node) -> void: i._open_ranks())
	await _shot("ranks_alltime", T, func(i: Node) -> void:
			i._open_ranks()
			i._rank_weekly = false
			i._refresh_rank_list())
	await _shot("ranks_alltime_mine", T, func(i: Node) -> void:
			_seed_ranks()
			i._open_ranks()
			i._rank_weekly = false
			i._refresh_rank_list())
	await _shot("settings", T, func(i: Node) -> void: i._settings.open())
	await _shot("pause", M, func(i: Node) -> void:
			i.get_node("Board").is_paused = true
			i.settings_panel.open(false))
	# 세로 1080×1920
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("p_title", TM, func(i: Node) -> void: i._dismiss_splash())
	await _shot("p_shop", TM, func(i: Node) -> void: i._open_gacha())
	await _shot("p_ranks", TM, func(i: Node) -> void: i._open_ranks())
	print("proto_shots done")
	get_tree().quit()


## 누적 보드에 가짜 줄을 채우고 내 줄을 5위에 넣는다 (나의 랭킹 별 확인용).
func _seed_ranks() -> void:
	var list: Array = []
	for n in 9:
		list.append({"id": "bot-%d" % n, "name": "냥이%d" % n, "v": 90000 - n * 8000,
				"cat": "cream"})
	list.insert(4, {"id": Ranks.my_id(), "name": GameState.display_name(), "v": 60000,
			"cat": "cream"})
	Ranks.board["classic"] = list
	GameState.classic_best = 60000


func _hover_first(inst: Node) -> void:
	for c: Dictionary in inst._gacha_cols:
		var col: Control = c.col
		if col.is_visible_in_tree():
			get_viewport().warp_mouse(col.get_global_rect().get_center())
			break
	for f in 5:
		await get_tree().process_frame
	print("shop hover = ", inst._gacha_hover)


func _open(path: String, setup: Callable) -> Node:
	var inst: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	setup.call(inst)
	for f in 30:
		await get_tree().process_frame
	return inst


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(OUT + "/proto_%s.png" % name)


func _shot(name: String, path: String, setup: Callable, after := Callable()) -> void:
	var inst: Node = await _open(path, setup)
	if after.is_valid():
		await after.call(inst)
	_save(name)
	inst.queue_free()
	await get_tree().process_frame


func _pair(name: String, path: String, setup: Callable) -> void:
	var inst: Node = await _open(path, setup)
	_save(name + "_0s")
	await get_tree().create_timer(0.5).timeout
	await get_tree().process_frame
	_save(name + "_05s")
	inst.queue_free()
	await get_tree().process_frame
