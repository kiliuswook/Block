extends Node
## 앉은 블록 고정 회귀 (docs/systems/pin_landed.md, 2026-12-10 원더 "이미 바닥에 닿은 블록들은 아래블록이
## 부셔져도 물리적용으로 내려오지 않도록").
## 실제 대전 판(battle_main.tscn)·협동 판(coop_main.tscn)을 세로로 열고:
##  - 규칙 pin_landed 가 켜져 있다.
##  - 받치던 칸을 지우고 _settle_grid() 를 돌려도 위 칸(일반 블록·방해 블록 G)이 그 자리에 남는다.
##  - 줄을 지워도 그 위 칸이 내려오지 않는다.
##  - 앉은(LANDED) 덩어리는 아래가 사라져도 다시 떨어지지 않고, 대시로 밀려 난 덩어리만 떨어진다.
##  - pin_landed 를 끄면(PC) 예전처럼 내려앉는다.
##   godot --headless --path . res://tests/test_pin_landed.tscn → ALL TESTS PASSED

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
	for scene: String in ["res://mobile/battle/battle_main.tscn", "res://mobile/coop/coop_main.tscn"]:
		await _case(scene)
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _case(scene: String) -> void:
	var tag := "battle" if scene.contains("battle") else "coop"
	var inst: Node = (load(scene) as PackedScene).instantiate()
	add_child(inst)
	var b: Node2D = inst.get_node("Board")
	var t0 := Time.get_ticks_msec()
	while not b.playing and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_check(b.playing, "%s: 판 시작" % tag)
	_check(b.pin_landed, "%s: 앉은 블록 고정 규칙 켜짐" % tag)
	b.is_paused = true  # 판이 저절로 움직이지 않게 (블록·용암·방해 막대)
	b.loose.clear()
	# 냥이를 멀리(왼쪽 벽 쪽 위)로 치워 두고, 오른쪽에 탑을 쌓는다.
	var base: int = b.rows - 6
	var x: int = b.COLS - 2
	b.grid.clear()
	b.anchor.clear()
	b.grid[Vector2i(x, base)] = "I"  # 받침
	b.grid[Vector2i(x, base - 1)] = "T"  # 받침 위 일반 블록
	b.grid[Vector2i(x - 1, base - 1)] = "G"  # 옆에 붙은 방해 블록
	b.grid[Vector2i(x, base - 3)] = "O"  # 떠 있는 섬 하나 더
	# 1) 받침을 지우고 내려앉히기
	b.grid.erase(Vector2i(x, base))
	var drop: int = b._settle_grid()
	_check(drop == 0, "%s: 받침이 부서져도 내려앉지 않음 (drop %d)" % [tag, drop])
	_check(b.grid.get(Vector2i(x, base - 1)) == "T", "%s: 일반 블록 제자리" % tag)
	_check(b.grid.get(Vector2i(x - 1, base - 1)) == "G", "%s: 방해 블록도 제자리" % tag)
	_check(b.grid.get(Vector2i(x, base - 3)) == "O", "%s: 떠 있는 섬도 제자리" % tag)
	# 2) 줄 지우기
	var row: int = b.rows - 2
	for cx in b.COLS:
		b.grid[Vector2i(cx, row)] = "L"
	b.grid[Vector2i(2, row - 1)] = "S"
	b._clear_lines()
	_check(not b.grid.has(Vector2i(0, row)), "%s: 꽉 찬 줄은 지워짐" % tag)
	_check(b.grid.get(Vector2i(2, row - 1)) == "S", "%s: 지운 줄 위 칸은 제자리" % tag)
	# 3) 앉은 덩어리
	b.grid.clear()
	b.grid[Vector2i(4, base)] = "I"
	var e := {"t": "O", "r": 0, "p": Vector2i(3, base - 2), "s": b.PieceState.LANDED, "ft": 0.0, "lt": 0.0, "o": -1}
	b.loose.append(e)
	if not b._loose_blocked(0, Vector2i(0, 1)):
		# O 모양 칸 자리가 달라 받침이 안 맞으면 받침을 덩어리 바로 아래 줄에 깐다
		var low := -99
		for c: Vector2i in b._loose_cells(e):
			low = maxi(low, c.y)
		for c: Vector2i in b._loose_cells(e):
			b.grid[Vector2i(c.x, low + 1)] = "I"
	_check(b._loose_blocked(0, Vector2i(0, 1)), "%s: 덩어리가 받침 위에 앉음" % tag)
	for c: Vector2i in b.grid.keys():
		b.grid.erase(c)  # 받침이 부서졌다
	b.is_paused = false
	b._step_loose(0.01)
	_check(b.loose.is_empty() or int(b.loose[0].s) == b.PieceState.LANDED, "%s: 앉은 덩어리는 다시 떨어지지 않음" % tag)
	var e2 := {"t": "O", "r": 0, "p": Vector2i(3, base - 8), "s": b.PieceState.LANDED, "ft": 0.0, "lt": 0.0, "o": -1, "shoved": true}
	b.loose.clear()
	b.loose.append(e2)
	b._step_loose(0.01)
	_check(int(b.loose[0].s) == b.PieceState.FALLING, "%s: 대시로 밀려 난 덩어리는 떨어짐" % tag)
	# 4) 끄면 예전처럼
	b.loose.clear()
	b.grid.clear()
	b.pin_landed = false
	b.grid[Vector2i(x, base - 3)] = "O"
	var drop2: int = b._settle_grid()
	_check(drop2 > 0 and not b.grid.has(Vector2i(x, base - 3)), "%s: 규칙을 끄면 내려앉음 (drop %d)" % [tag, drop2])
	b.pin_landed = true
	inst.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
