extends Node
## 한 줄 탑 막기 회귀 (docs/systems/no_spin.md 5절, 2026-12-10 원더 "한라인으로 너무 길게 올라오는 경우에만
## 다른 위치로 블록이 생성되도록").
##  - makes_tower(): 평지 위 I 세로(4칸)는 탑 아님, 4칸 탑 위 I 세로는 탑, 옆 열도 높으면 탑 아님(벽), 벽 쪽은 한쪽만 본다.
##  - 실제 대전 판에서 한 열만 높은 판을 만들고 _random_col() 을 300번 — 그 탑을 더 키우는 자리는 한 번도 안 고른다.
##  - 탑이 없으면 여전히 여러 열에 고루 나온다(6열 이상).
##   godot --headless --path . res://tests/test_tower_spawn.tscn → ALL TESTS PASSED

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	GameState.no_spin_rules = true
	_unit()
	await _board("res://mobile/battle/battle_main.tscn")
	await _board("res://mobile/coop/coop_main.tscn")
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _unit() -> void:
	var I_V: Array = Board.SHAPES["I"][1]  # 세로 I
	var flat := PackedInt32Array([20, 20, 20, 20, 20, 20, 20, 20, 20, 20])
	var ix := 0
	for c: Vector2i in I_V:
		ix = c.x
	# I 세로를 3열에 세우려면 원점 x = 3 - ix
	_check(not EscapeBoard.makes_tower(I_V, 3 - ix, flat), "평지 위 I 세로 4칸은 탑 아님")
	var tall := flat.duplicate()
	tall[3] = 16
	_check(EscapeBoard.makes_tower(I_V, 3 - ix, tall), "4칸 탑 위 I 세로(8칸)는 탑")
	var wall := flat.duplicate()
	for x in range(0, 3):
		wall[x] = 12
	wall[3] = 16
	# 3열에 I 세로 → 꼭대기 12, 왼쪽 2열 12, 오른쪽 4열 20 → 낮은 쪽(20)보다 8칸 → 탑
	_check(EscapeBoard.makes_tower(I_V, 3 - ix, wall), "한쪽만 높은 벽도 낮은 쪽보다 길게 솟으면 탑")
	var edge := flat.duplicate()
	edge[0] = 16
	_check(EscapeBoard.makes_tower(I_V, 0 - ix, edge), "벽에 붙은 열은 한쪽 옆만 본다")
	_check(not EscapeBoard.makes_tower(Board.SHAPES["O"][0], 4, flat), "평지 위 O 는 탑 아님")


func _board(scene: String) -> void:
	var tag := "battle" if scene.contains("battle") else "coop"
	var inst: Node = (load(scene) as PackedScene).instantiate()
	add_child(inst)
	var b: Node2D = inst.get_node("Board")
	var t0 := Time.get_ticks_msec()
	while not b.playing and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	b.is_paused = true
	b.loose.clear()
	var spawn_y: int = b._endless_top_row()
	b.piece_pos = Vector2i(0, spawn_y)
	var floor_y: int = spawn_y + 14
	b.grid.clear()
	for x in b.COLS:
		b.grid[Vector2i(x, floor_y)] = "G"
	var tx := 6
	for y in range(floor_y - 5, floor_y):
		b.grid[Vector2i(tx, y)] = "T"  # 6열만 5칸 솟은 탑
	var bad := 0
	var tries := 0
	for k in 300:
		b.piece_type = Board.PIECES[k % Board.PIECES.size()]
		b.piece_rot = k % 4 if b.piece_type != "O" else 0
		var x: int = b._random_col()
		tries += 1
		var surf: PackedInt32Array = EscapeBoard.col_surface(b.grid, spawn_y, b.rows, b.COLS)
		if EscapeBoard.makes_tower(Board.SHAPES[b.piece_type][b.piece_rot], x, surf):
			bad += 1
	_check(bad == 0, "%s: 탑을 키우는 자리 고른 횟수 %d / %d" % [tag, bad, tries])
	b.grid.clear()
	for x in b.COLS:
		b.grid[Vector2i(x, floor_y)] = "G"
	var seen := {}
	for k in 200:
		b.piece_type = "O"
		b.piece_rot = 0
		seen[b._random_col()] = true
	_check(seen.size() >= 6, "%s: 탑이 없으면 고루 나옴 (%d열)" % [tag, seen.size()])
	inst.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
