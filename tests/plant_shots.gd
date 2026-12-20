extends Node
## 째깍 폭탄(장비, 2026-12-20) 판 캡처 — 놓은 직후 · 마지막 1초 · 터진 순간 (세로 1080×1920 휴대폰 판).
## 실행: godot --path . res://tests/plant_shots.tscn -- --bm-test [--lv=3] → .tmp_shots/plant/plant_<단계>_<때>.png
## 문서: docs/systems/weapons.md 2.6절

const Weapons := preload("res://core/scripts/weapons.gd")
const OUT := "res://.tmp_shots/plant"


func _ready() -> void:
	if not "--bm-test" in OS.get_cmdline_user_args():
		print("FAILED run with -- --bm-test (sandboxed save)")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var lvs: Array[int] = [1, 4]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lv="):
			lvs = [int(a.substr(5))]
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	Sfx.live_mute = true
	for lv in lvs:
		await _one(lv)
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.weapon_levels = {}
	GameState.save_game()
	print("ALL TESTS PASSED")
	get_tree().quit()


func _one(lv: int) -> void:
	var n := 0
	for i in lv:
		n += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {"bomb": n}
	GameState.weapon_equipped = "bomb"
	GameState.weapon_levels = {"bomb": lv}
	GameState.mode = GameState.MODE_CLASSIC
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await _secs(0.6)
	var b: EscapeBoard = inst.get_node("Board")
	print("  start cooldown %.1f s (ready=%s)" % [b.weapon_cd, str(b.weapon_ready())])
	await _snap("plant_%d_start_cd" % lv)
	b.grid.clear()
	b.loose.clear()
	b.piece_type = ""
	b.await_spawn = true
	b.spawn_wait = 1.0e6
	var fl := b.rows - 4
	for y in range(fl, b.rows):
		for x in range(0, 9):
			b.grid[Vector2i(x, y)] = "T" if (x + y) % 2 == 0 else "L"
	for y in range(fl - 3, fl):
		for x in range(5, 8):
			b.grid[Vector2i(x, y)] = "J" if (x + y) % 2 == 0 else "S"
	b.player.position = Vector2(4.5 * b.CELL, (fl - 1) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	b.weapon_cd = 0.0
	await _secs(0.3)
	b.weapon_fire(0)
	Input.action_press("move_left")
	await _secs(0.8)  # 왼쪽 끝까지
	Input.action_release("move_left")
	await _secs(0.5)
	await _snap("plant_%d_set" % lv)
	await _secs(3.1)
	await _snap("plant_%d_last" % lv)
	while not b.plants.is_empty():
		await get_tree().process_frame
	await _secs(0.05)
	await _snap("plant_%d_boom" % lv)
	await _secs(0.6)
	await _snap("plant_%d_after" % lv)
	print("  lv%d cat alive=%s" % [lv, str(b.player.alive)])
	inst.queue_free()
	await _secs(0.2)


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	pass
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, name]))


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame
