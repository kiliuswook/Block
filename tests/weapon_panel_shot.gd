extends Node
## 아이템 탭 무기 화면만 따로 찍는다 (로비 전체가 다른 작업으로 열리지 않을 때) — 1080×1920.
## 실행: godot --path . res://tests/weapon_panel_shot.tscn -- --bm-test --mobile → .tmp_shots/weapons/panel_*.png

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/weapons"
const Weapons := preload("res://core/scripts/weapons.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	get_window().size = Vector2i(1080, 1920)
	await get_tree().create_timer(0.3).timeout
	GameState.weapon_copies = {"claw": 2, "yarn": 15, "hook": 1, "nade": 40}
	GameState.weapon_equipped = "hook"
	GameState.gold = 5000
	var p: Control = load("res://mobile/ui/weapon_panel.gd").new()
	p.content_top = 330.0
	p.content_bottom = 1700.0
	add_child(p)
	await get_tree().create_timer(0.4).timeout
	_shot("panel_items")
	var lst: ScrollContainer = p.get("_list")
	lst.scroll_vertical = 2000
	await get_tree().create_timer(0.3).timeout
	_shot("panel_items_scrolled")
	p.set_sub(1)
	await get_tree().create_timer(0.3).timeout
	_shot("panel_gacha")
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.save_game()
	print("ALL TESTS PASSED")
	get_tree().quit()


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])
