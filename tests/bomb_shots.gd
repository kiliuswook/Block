extends Node
## 무한 폭탄 점검 (docs/systems/endless_bomb.md) — 1080×1920 세로, 무한의 계단.
## 예고 → 낙하 → 앉음(3×3 위험 범위·남은 초) → 폭발(3×3 부숨·냥이 즉사(2026-12-09)·덩어리 내려앉음),
## 줄로 지우면 불발, 이어하기 저장에 폭탄이 담기는지, 리플레이에서 같은 폭탄이 다시 보이는지.
## 실행: godot --path . res://tests/bomb_shots.tscn → .tmp_shots/bomb/*.png, 끝에 ALL TESTS PASSED

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/bomb"
const RunSuspend := preload("res://core/scripts/run_suspend.gd")

var _fail := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_AIM
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	await _fit(Vector2i(1080, 1920))
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = true
	await _secs(0.4)
	var b: EscapeBoard = inst.get_node("Board")
	_check(b.bombs, "bombs rule on (mobile endless)")
	var bottom := b.rows - 1
	# 구멍 난 3줄 스택 (줄이 지워지지 않게 x=0 을 비운다)
	for y in range(bottom - 2, bottom + 1):
		for x in range(1, 10):
			b.grid[Vector2i(x, y)] = "T" if x % 2 == 0 else "L"
	b.player.position = Vector2(6.5 * b.CELL, (bottom - 3) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	b.floor_bonus = 12  # 줄로 번 층 — best_height = 오른 높이 + 이것
	b.lava_y = (bottom + 6) * b.CELL
	await _frames(2)
	b.bomb_t = 0.05
	await _secs(0.35)
	_check(b.bomb_drops.size() == 1, "warning shown")
	if b.bomb_drops.size() == 1:
		var bx := int(b.bomb_drops[0][0])
		var piece_cols := {}
		if b.piece_type != "":
			for pc: Vector2i in b._cells(b.piece_type, b.piece_rot, b.piece_pos):
				piece_cols[pc.x] = true
		_check(not piece_cols.is_empty() or b.no_spin, "a block hangs at the top meanwhile (no_spin 판은 매달린 블록이 없다)")
		_check(not piece_cols.has(bx) and not piece_cols.has(bx - 1) and not piece_cols.has(bx + 1), "bomb falls alone, a column clear of the block (bomb %d, block %s)" % [bx, piece_cols.keys()])
	# 폭탄을 여러 번 띄워 봐도 블록 열에는 안 떨어진다
	var bad := 0
	for k in 30:
		var keep: Array = b.bomb_drops.duplicate(true)
		b.bomb_drops.clear()
		b._bomb_spawn()
		var busy := {}
		if b.piece_type != "":
			for pc: Vector2i in b._cells(b.piece_type, b.piece_rot, b.piece_pos):
				busy[pc.x] = true
		for e: Array in b.bomb_drops:
			if busy.has(int(e[0])):
				bad += 1
		b.bomb_drops = keep
	_check(bad == 0, "30 spawns never share a column with the block (%d bad)" % bad)
	_shot("1_warn")
	var t0 := Time.get_ticks_msec()
	var fall_shot := false
	while b.bomb_fuse.is_empty() and Time.get_ticks_msec() - t0 < 5000:
		b.lava_y = (bottom + 6) * b.CELL
		if not fall_shot and not b.bomb_drops.is_empty() and float(b.bomb_drops[0][2]) <= 0.0 \
				and float(b.bomb_drops[0][1]) > b._view_top_y() + b.CELL * 5.0:
			fall_shot = true
			_shot("1b_fall")  # 블록은 맨 위에 매달린 채, 폭탄만 떨어진다
		await get_tree().process_frame
	_check(b.bomb_fuse.size() == 1, "bomb landed")
	var c: Vector2i = b.bomb_fuse.keys()[0] if not b.bomb_fuse.is_empty() else Vector2i(-1, -1)
	_check(c.y == bottom - 3, "landed on top of the stack (row %d)" % c.y)
	_check(b.grid.get(c, "") == EscapeBoard.BOMB, "bomb is a grid cell")
	await _secs(0.8)
	_shot("2_landed")
	# 이어하기 저장에 담기는가
	var snap := RunSuspend.capture(b, {})
	_check((snap.board as Dictionary).get("bomb_fuse", {}).has(c), "suspend saves bomb fuse")
	_check((snap.rules as Dictionary).get("bombs", false), "suspend keeps bombs rule")
	# 냥이를 폭발 범위 안에 둔다
	b.player.position = Vector2((c.x + 1.5) * b.CELL, (c.y + 0.5) * b.CELL - 6.0)
	var below: Array = []
	for dx in range(-1, 2):
		if b.grid.has(c + Vector2i(dx, 1)):
			below.append(c + Vector2i(dx, 1))
	t0 = Time.get_ticks_msec()
	while b.bomb_count == 0 and Time.get_ticks_msec() - t0 < 5000:
		b.lava_y = (bottom + 6) * b.CELL
		await get_tree().process_frame
	_check(b.bomb_count == 1, "exploded")
	await _secs(0.12)
	_shot("3_boom")
	var left := 0
	for q: Vector2i in below:
		if b.grid.has(q) and b.grid[q] != "X":
			left += 1
	_check(not b.grid.has(c), "bomb cell gone")
	_check(not b.player.alive, "cat dies in the blast (2026-12-09 원더: 즉시 사망)")
	print("  cells below bomb left after blast+settle: %d (settle may refill)" % left)
	await _secs(0.6)
	_shot("4_after")
	# 줄로 지우면 불발
	b.grid.clear()
	b.bomb_fuse.clear()
	for x in range(0, 9):
		b.grid[Vector2i(x, bottom)] = "O"
	b.grid[Vector2i(9, bottom)] = EscapeBoard.BOMB
	b.bomb_fuse[Vector2i(9, bottom)] = 2.0
	var n := b._clear_lines()
	_check(n == 1 and b.bomb_fuse.is_empty(), "line clear defuses bomb")
	# 리플레이 기록
	var rep: Dictionary = b.rec_export()
	var bm := 0
	for e: Array in rep.fx:
		bm += 1 if str(e[1]) == "bm" else 0
	_check(bm >= 3, "replay has bomb snapshots (%d)" % bm)
	var has8 := false
	for e: Dictionary in rep.events:
		var a: PackedInt32Array = e.get("a", PackedInt32Array())
		for j in range(2, a.size(), 3):
			has8 = has8 or (a[j] & 15) == 8
	_check(has8, "replay grid events carry bomb cells")
	_check(bool((rep.rules as Dictionary).get("bombs", false)), "replay rules carry bombs")
	var slim := Replays.slim(rep, Replays.SLIM_LEVELS)
	var bm5 := 0
	for e: Array in slim.fx:
		bm5 += 1 if str(e[1]) == "bm" else 0
	_check(bm5 == bm, "slimmest replay keeps bombs")
	inst.queue_free()
	await _frames(4)
	# 리플레이 재생: 폭탄이 앉아 있던 시각에 같은 칸에 폭탄이 보이는가
	Replays._pending = Replays.normalize(Replays.decode(Replays.encode(rep, 10000000)))
	Replays._pending_head = "테스트냥  ·  12층"
	var view: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(view)
	await _frames(2)
	var drv: Node = view.replay_driver
	var vb: EscapeBoard = view.board
	var saw := false
	drv.speed = 2.0
	t0 = Time.get_ticks_msec()
	while not drv.done and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
		if not saw and vb.bomb_fuse.has(c) and vb.grid.get(c, "") == EscapeBoard.BOMB:
			saw = true
			drv.running = false
			await _frames(3)
			_shot("5_replay_landed")
			drv.running = true
	_check(saw, "replay shows the landed bomb")
	drv.seek_ratio(0.0)
	drv.seek_ratio(0.6)
	await _frames(2)
	print("  replay seek bombs: drops=%d fuses=%d" % [vb.bomb_drops.size(), vb.bomb_fuse.size()])
	view.queue_free()
	await _frames(3)
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  FAIL ") + what)
	if not ok:
		_fail += 1


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(name: String) -> Image:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])
	return img


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
