extends Node
## 장비 탭 화면만 따로 찍는다 (로비 전체가 다른 작업으로 열리지 않을 때) — 로비와 같은 900×1600 뷰포트(UI 1.2배).
## 실행: godot --path . res://tests/weapon_panel_shot.tscn -- --bm-test --mobile → .tmp_shots/weapons/panel_*.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/weapons"
const Weapons := preload("res://core/scripts/weapons.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")


func _enter_tree() -> void:
	ScreenFit.use_zoom(self, ScreenFit.UI_ZOOM)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	get_window().size = Vector2i(1080, 1920)
	await get_tree().create_timer(0.3).timeout
	GameState.weapon_copies = {"claw": 2, "yarn": 15, "hook": 1, "nade": 40}
	GameState.weapon_equipped = "hook"
	GameState.gold = 5000
	var p: Control = load("res://mobile/ui/weapon_panel.gd").new()
	p.content_top = 200.0  # 로비 위 바 아래 (title_mobile PAGE_AIR)
	p.content_bottom = 1430.0
	add_child(p)
	await get_tree().create_timer(0.4).timeout
	_shot("panel_items")
	var lst: ScrollContainer = p.get("_list")
	lst.scroll_vertical = 2400
	await get_tree().create_timer(0.3).timeout
	_shot("panel_items_scrolled")
	# 다른 장비 · 못 연 단계 보기 · 사용 영상 몇 칸
	lst.scroll_vertical = 0
	p.set("_view", "drill")
	p.set("_stage", 3)
	p.refresh()
	await get_tree().create_timer(0.3).timeout
	_shot("panel_drill_stage3")
	p.set("_view", "nade")
	p.set("_stage", 2)
	p.refresh()
	lst.scroll_vertical = 520
	for i in 3:
		await get_tree().create_timer(0.7).timeout
		_shot("panel_nade_clip_%d" % i)
	# 장비 정보 팝업 — 사용 장면(gear_clip.gd)이 기록을 다시 그린다 (2026-12-20)
	p.call("_open_pop", "nade")
	for i in 3:
		await get_tree().create_timer(0.6).timeout
		_shot("pop_nade_clip_%d" % i)
	p.call("close_pop")
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.save_game()
	print("ALL TESTS PASSED")
	get_tree().quit()


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
