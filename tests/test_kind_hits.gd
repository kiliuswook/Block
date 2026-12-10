extends Node
## 사망 판정 봐주기 회귀 (docs/systems/kind_hits.md, 2026-12-10 원더 "사망 판정을 너프 — 폭탄이 터지거나
## 블록에 깔리는 경우 살짝 걸쳤을 때는 봐주도록").
## 실제 대전 판·협동 판을 세로로 열고:
##  - 폭탄 3×3 에 몸 가장자리만(KIND_BOMB 보다 덜) 걸치면 산다 / 깊이 들어가면 죽는다.
##  - 밀어낼 곳 없는 블록 깔림: 가장자리만(KIND_CRUSH 보다 덜) 겹치면 산다 / 몸 안쪽까지 들어오면 죽는다.
##   godot --headless --path . res://tests/test_kind_hits.tscn → ALL TESTS PASSED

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
		for kind: String in ["bomb_graze", "bomb_deep", "crush_graze", "crush_deep", "bomb_graze_off", "crush_graze_off"]:
			await _case(scene, kind)
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _case(scene: String, kind: String) -> void:
	var tag := "%s %s" % ["battle" if scene.contains("battle") else "coop", kind]
	var inst: Node = (load(scene) as PackedScene).instantiate()
	add_child(inst)
	var b: Node2D = inst.get_node("Board")
	var t0 := Time.get_ticks_msec()
	while not b.playing and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_check(b.playing and b.kind_hits, "%s: 판 시작 · 봐주기 켜짐" % tag)
	b.is_paused = true  # 손으로 만든 자리 그대로 판정만 본다
	var off := kind.ends_with("_off")  # 봐주기를 끄면 같은 걸침에도 죽는다 (예전 판정, PC)
	if off:
		b.kind_hits = false
		kind = kind.trim_suffix("_off")
	b.loose.clear()
	var p: Player = b.player
	var cell: float = b.CELL
	var cx := 5
	var cy := int(floor(p.position.y / cell))
	var px := (cx + 0.5) * cell  # 냥이는 cx 열 가운데
	p.position = Vector2(px, (cy + 0.5) * cell)
	var half := Player.SIZE / 2.0
	match kind:
		"bomb_graze", "bomb_deep":
			# 폭탄 3×3 의 오른쪽 끝이 냥이 왼쪽 가장자리를 g px 만큼 걸친다
			var g := 8.0 if kind == "bomb_graze" else 24.0
			var bx := int(round((px - half + g) / cell)) - 2  # 3×3 오른쪽 끝 = (bx+2)*cell
			p.position.x = (bx + 2) * cell + half - g
			var c := Vector2i(bx, cy)
			b.grid[c] = EscapeBoard.BOMB
			b._bomb_explode(c)
			if off:
				_check(not p.alive, "%s: 봐주기 끄면 %.0fpx 걸침도 죽는다 (예전)" % [tag, g])
			elif kind == "bomb_graze":
				_check(b.playing and p.alive, "%s: 가장자리 %.0fpx 걸침 — 산다" % [tag, g])
			else:
				_check(not p.alive, "%s: %.0fpx 들어감 — 죽는다" % [tag, g])
		"crush_graze", "crush_deep":
			# 냥이 양옆을 벽처럼 막고, 오른쪽에서 떨어지는 칸이 몸을 g px 만큼 파고든다 — 밀어낼 곳이 없다
			var g := 10.0 if kind == "crush_graze" else 30.0
			for y in range(cy - 3, cy + 2):
				b.grid[Vector2i(cx - 1, y)] = "G"
			b.grid[Vector2i(cx, cy + 1)] = "G"
			var ox := p.position.x + half - g  # 칸의 왼쪽 끝
			var col := int(floor(ox / cell))
			p.position.x += (col * cell) - ox  # 칸 경계에 맞춰 냥이를 옮긴다(겹침 g 유지)
			for y in range(cy - 3, cy + 2):
				b.grid[Vector2i(col - 2, y)] = "G"  # 왼쪽 벽 (냥이 왼쪽 바로 옆 칸)
			var killed: bool = b._resolve_overlap_cells([Vector2i(col, cy)])
			if off:
				_check(not p.alive, "%s: 봐주기 끄면 %.0fpx 겹침도 깔린다 (예전)" % [tag, g])
			elif kind == "crush_graze":
				_check(p.alive, "%s: %.0fpx 겹침 — 산다" % [tag, g])
			else:
				_check(not p.alive, "%s: %.0fpx 겹침 — 깔린다 (killed %s, invuln %s)" % [tag, g, killed, p.get("invuln")])
	inst.queue_free()
	await get_tree().process_frame
