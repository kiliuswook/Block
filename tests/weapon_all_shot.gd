extends Node
## 장비 스킬이 폭탄·가시·방해 블록까지 부수는 모습 (2026-12-13 원더) — 서바이벌 규칙 판, 쓰기 전/후.
## 실행: godot --path . res://tests/weapon_all_shot.tscn -- --mobile --bm-test → .tmp_shots/weapons/all_<id>_{0,1,2}.png

const OUT := "res://.tmp_shots/weapons/"
const Weapons := preload("res://core/scripts/weapons.gd")
const PLAN := [["claw", 4, 0], ["drill", 3, 1], ["paw", 3, 0], ["nade", 2, 0]]


func _ready() -> void:
	if not "--bm-test" in OS.get_cmdline_user_args():
		print("run with -- --bm-test (sandboxed save)")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Sfx.live_mute = true
	get_window().size = Vector2i(1080, 1920)
	for p: Array in PLAN:
		await _one(str(p[0]), int(p[1]), int(p[2]))
	print("DONE")
	get_tree().quit()


func _one(id: String, lv: int, side: int) -> void:
	var n := 0
	for i in lv:
		n += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {id: n}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = id
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await get_tree().create_timer(0.5).timeout
	var b: EscapeBoard = inst.get_node("Board")
	b.hazards = true
	b.hard_jam = true
	b.haz_manual = true
	b._haz_node()
	b.grid.clear()
	b.ore.clear()
	b.loose.clear()
	var r := b.rows - 1
	for x in 9:
		b.grid[Vector2i(x, r)] = "L" if x % 2 == 0 else "T"
	var special: Array = []
	match id:
		"claw": special = [[4, r - 3, "B"], [4, r - 4, "K"], [4, r - 5, "G"], [4, r - 6, "J"]]
		"drill": special = [[5, r - 1, "B"], [6, r - 1, "G"], [7, r - 1, "J"]]
		"paw": special = [[5, r - 2, "B"], [6, r - 2, "G"], [5, r - 3, "G"], [6, r - 3, "J"]]
		"nade":
			for y in range(r - 4, r):
				for x in range(6, 10):
					special.append([x, y, ["G", "B", "K", "J"][(x + y * 3) % 4]])
	for s: Array in special:
		var c := Vector2i(s[0], s[1])
		b.grid[c] = s[2]
		if s[2] == "B":
			b.bomb_fuse[c] = 3.0
	b.player.position = Vector2(4.5, float(r) - 0.5) * b.CELL
	b.player.velocity = Vector2.ZERO
	b.player.facing = 1
	await _shot("%s_0" % id)
	var before := b.grid.size()
	print(id, " fired ", b.weapon_fire(side))
	await get_tree().create_timer(0.16).timeout
	await _shot("%s_1" % id)
	await get_tree().create_timer(0.8).timeout
	await _shot("%s_2" % id)
	print("  blocks %d -> %d, exploded %d, alive %s" % [before, b.grid.size(), b.bomb_count, b.player.alive])
	inst.queue_free()
	await get_tree().process_frame


func _shot(tag: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "all_%s.png" % tag)
