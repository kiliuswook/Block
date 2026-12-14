extends Node
## 갈고리 사거리·벽 걸기 (2026-12-14 원더 "좀 더 멀리까지, 벽에도 사용") — 서바이벌 규칙 판 세로 캡처.
## 실행: godot --path . res://tests/hook_wall_shot.tscn -- --mobile --bm-test → .tmp_shots/weapons/hook_<장면>_{0,1,2}.png

const OUT := "res://.tmp_shots/weapons/"
const Weapons := preload("res://core/scripts/weapons.gd")


func _ready() -> void:
	if not "--bm-test" in OS.get_cmdline_user_args():
		print("run with -- --bm-test (sandboxed save)")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Sfx.live_mute = true
	get_window().size = Vector2i(1080, 1920)
	await _one("mid", 1, 4, false)  # 판 가운데 바닥에서 → 오른쪽 벽에 붙는다
	await _one("cross", 4, 0, true)  # 왼쪽 벽에 붙어서 → 반대편 벽까지
	print("DONE")
	get_tree().quit()


func _one(tag: String, lv: int, col: int, on_wall: bool) -> void:
	var n := 0
	for i in lv:
		n += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {"hook": n}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = "hook"
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await get_tree().create_timer(0.5).timeout
	var b: EscapeBoard = inst.get_node("Board")
	b.grid.clear()
	b.ore.clear()
	b.loose.clear()
	b.piece_type = ""
	var r := b.rows - 1
	for x in b.COLS:
		b.grid[Vector2i(x, r)] = "L" if x % 2 == 0 else "T"
	var p: Player = b.player
	p.velocity = Vector2.ZERO
	if on_wall:
		p.position = Vector2(p.SIZE * 0.5 + 0.5, (float(r) - 3.5) * b.CELL)
		p.on_floor = false
		p.cling_side = -1
		p.facing = 1
	else:
		p.position = Vector2((col + 0.5) * b.CELL, (float(r) - 0.5) * b.CELL)
		p.facing = 1
	await _shot("%s_0" % tag)
	print(tag, " fired ", b.weapon_fire(), " air_moves ", b.air_moves)
	await get_tree().create_timer(0.12).timeout
	await _shot("%s_1" % tag)
	await get_tree().create_timer(0.8).timeout
	await _shot("%s_2" % tag)
	print("  at ", p.position, " cling ", p.cling_side)
	inst.queue_free()
	await get_tree().process_frame


func _shot(tag: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "hook_%s.png" % tag)
