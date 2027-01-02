extends Node
## 방해 요소 셋 점검 (docs/systems/hazards.md) — 1080×1920 세로, 무한의 계단 우물.
## 가시 블록(블록 순서 안 → NEXT 에 가시 → 차례에 떨어짐 → 앉음 → 닿으면 즉사 → 시간 지나면 부서짐) · 번개(냥이 열 즉사 · 처마 밑은 산다) ·
## 불덩이(냥이 줄 즉사 · 블록을 뚫고 지나간다).
## 판은 무한 판(main_mobile)에 hazards 를 켜서 쓴다 — 대전·협동 판과 같은 코드(core/scripts/hazards.gd).
## 실행: godot --path . res://tests/hazard_shots.tscn → .tmp_shots/hazards/*.png, 끝에 ALL TESTS PASSED

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/hazards"
const H := preload("res://core/scripts/hazards.gd")

var _fail := 0
var _inst: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_AIM
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	await _fit(Vector2i(1080, 1920))
	await _spike()
	await _bolt(false)
	await _bolt(true)
	await _fire(false)
	await _fire(true)
	await _sweep()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


## 새 판: 구멍 난 3줄 스택 위에 냥이(x 열), 층은 40 (셋 다 켜지는 높이). 폭탄은 끈다.
func _open(cat_col: int) -> EscapeBoard:
	if _inst != null:
		_inst.queue_free()
		await _frames(3)
	GameState.mode = GameState.MODE_ENDLESS
	_inst = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(_inst)
	_inst.get_node("TouchControls").visible = true
	await _secs(0.4)
	var b: EscapeBoard = _inst.get_node("Board")
	b.bombs = false
	b.hazards = true
	var bottom := b.rows - 1
	for y in range(bottom - 2, bottom + 1):
		for x in range(1, 10):
			b.grid[Vector2i(x, y)] = "T" if x % 2 == 0 else "L"
	b.floor_bonus = 40
	_put(b, cat_col)
	await _frames(2)
	var hz: Node2D = b._haz_node()
	hz.spike_t = 99.0
	hz.bolt_t = 99.0
	hz.fire_t = 99.0
	return b


func _put(b: EscapeBoard, col: int, row := -1) -> void:
	if row < 0:
		row = b.rows - 4
	b.player.position = Vector2((col + 0.5) * b.CELL, row * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO


func _hold(b: EscapeBoard, col: int, row := -1) -> void:
	# 시험 중에는 냥이를 그 자리에 붙잡아 두고 용암을 멀리 둔다
	_put(b, col, row)
	b.lava_y = (b.rows + 6) * b.CELL


func _spike() -> void:
	# 2026-12-11 원더: 가시 블록은 일반 블록 순서 안에서 나오고, 다음 블록(NEXT)에도 가시로 보인다
	var b := await _open(0)
	var hz: Node2D = b.haz
	hz.spike_t = 0.05
	var t0 := Time.get_ticks_msec()
	while not b.next_spike and Time.get_ticks_msec() - t0 < 6000:
		_hold(b, 0)
		await get_tree().process_frame
	_check(b.next_spike and hz.spike_drops.is_empty(), "spike: the next block in the queue is a spike block (NEXT)")
	await _frames(3)
	_shot("1_spike_next")
	var spike_type: String = b.next_type
	t0 = Time.get_ticks_msec()
	var seen := false
	while not seen and Time.get_ticks_msec() - t0 < 8000:
		_hold(b, 0)
		await get_tree().process_frame
		seen = (b.piece_spike and b.piece_type != "") or b.loose.any(func(e: Dictionary) -> bool: return e.get("k", false))
	_check(seen, "spike: comes out in turn as a %s block" % spike_type)
	_check(not b.next_spike, "spike: the block after it is a normal block")
	await _frames(4)
	_shot("2_spike_falling")
	t0 = Time.get_ticks_msec()
	while hz.spike_life.size() < 4 and b.player.alive and Time.get_ticks_msec() - t0 < 8000:
		_hold(b, 0)
		await get_tree().process_frame
	var landed: Array = hz.spike_life.keys()
	var all_k := landed.size() == 4
	for c: Vector2i in landed:
		all_k = all_k and b.grid.get(c, "") == H.SPIKE
	if b.player.alive:
		_check(all_k, "spike: all 4 cells landed as spike cells")
		await _secs(0.3)
		_shot("3_spike_landed")
		var top: Vector2i = landed[0] if not landed.is_empty() else Vector2i(5, b.rows - 4)
		for c: Vector2i in landed:
			if c.y < top.y:
				top = c
		b.player.position = Vector2((top.x + 0.5) * b.CELL, (top.y - 1) * b.CELL + b.CELL * 0.5)
		# Render frames can finish before the next physics tick.
		for tick in 12:
			if not b.player.alive:
				break
			await get_tree().physics_frame
		_check(not b.player.alive, "spike: touching it kills the cat")
	else:
		_check(true, "spike: the falling spike block killed the cat on contact")
	_shot("4_spike_dead")
	# 시간이 지나면 부서진다
	var b2 := await _open(2)
	b2.grid[Vector2i(7, b2.rows - 4)] = H.SPIKE
	await _frames(2)
	b2.haz.spike_life[Vector2i(7, b2.rows - 4)] = 0.3
	await _secs(0.6)
	_check(not b2.grid.has(Vector2i(7, b2.rows - 4)), "spike: crumbles after its life")
	# 2026-12-10: 놓은 S 블록(테트로미노 "S")은 가시가 아니다 — 예전엔 칸 값이 겹쳐 갑자기 가시로 바뀌었다
	var b3 := await _open(2)
	var sc := Vector2i(7, b3.rows - 4)
	b3.grid[sc] = "S"
	b3.grid[sc + Vector2i(1, 0)] = "S"
	await _secs(H.SPIKE_LIFE + 0.5)
	_check(str(b3.grid.get(sc, "")) == "S" and b3.haz.spike_life.is_empty(), "spike: a placed S block stays a normal block")


func _bolt(roof: bool) -> void:
	var b := await _open(4)
	var hz: Node2D = b.haz
	if roof:
		# 냥이 머리 위 두 칸에 처마 (옆 기둥에 붙여 떠 있지 않게)
		for y in range(b.rows - 7, b.rows - 3):
			b.grid[Vector2i(5, y)] = "O"
		b.grid[Vector2i(4, b.rows - 7)] = "O"
	hz.bolt_t = 0.05
	await _secs(0.5)
	_check(hz.bolts.size() == 1 and int(hz.bolts[0][0]) == 4, "bolt%s: aims the cat's column" % (" roof" if roof else ""))
	_shot("4_bolt_warn" + ("_roof" if roof else ""))
	var t0 := Time.get_ticks_msec()
	while hz.counts.bolt > 0 and not hz.bolts.is_empty() and float(hz.bolts[0][2]) < 0.0 and Time.get_ticks_msec() - t0 < 4000:
		_hold(b, 4)
		await get_tree().process_frame
	await _frames(2)
	_shot("5_bolt_strike" + ("_roof" if roof else ""))
	if roof:
		_check(b.player.alive, "bolt roof: cat under the eaves survives")
		_check(not b.grid.has(Vector2i(4, b.rows - 7)), "bolt roof: the eave block is broken")
	else:
		_check(not b.player.alive, "bolt: cat in the open column dies")


func _sweep() -> void:
	var b := await _open(4)
	var hz: Node2D = b.haz
	var row := b.rows - 7
	b.pin_landed = true
	for dir in [1, -1]:
		for x in b.COLS:
			b.grid[Vector2i(x, row)] = "T"
			b.grid[Vector2i(x, row - 1)] = "I"
		var start := (-0.6 if dir > 0 else b.COLS + 0.6) * b.CELL
		hz.fires = [[row, dir, 0.0, start]]
		hz._step_fires(0.5)
		for x in b.COLS:
			var passed := x < 4 if dir > 0 else x >= b.COLS - 4
			_check(b.grid.has(Vector2i(x, row)) != passed, "fire advances in order %d/%d" % [dir, x])
		hz._step_fires(1.2)
		_check(hz.fires.is_empty() and b.player.alive, "fire exits after crossing the board")
		for x in b.COLS:
			_check(not b.grid.has(Vector2i(x, row)) and b.grid.has(Vector2i(x, row - 1)), "only target row %d" % x)


func _fire(wall: bool) -> void:
	var b := await _open(4)
	var hz: Node2D = b.haz
	var row := b.rows - 4
	if wall:
		b.grid[Vector2i(3, row)] = "O"
		b.grid[Vector2i(5, row)] = "O"
	if wall:
		_hold(b, 4)
		_check(hz._spawn_fire(), "spawn fire against cover")
	else:
		hz.fire_t = 0.05
	await _secs(0.3)
	_check(hz.fires.size() == 1 and int(hz.fires[0][0]) == row, "fire%s: aims the cat's row" % (" wall" if wall else ""))
	_shot("6_fire_warn" + ("_wall" if wall else ""))
	var t0 := Time.get_ticks_msec()
	var flew := false
	while not hz.fires.is_empty() and b.player.alive and Time.get_ticks_msec() - t0 < 5000:
		_hold(b, 4)
		if not flew and float(hz.fires[0][2]) <= 0.0:
			var fx := float(hz.fires[0][3])
			if fx > b.CELL * 1.5 and fx < b.CELL * 8.5:
				flew = true
				_shot("7_fire_fly" + ("_wall" if wall else ""))
		await get_tree().process_frame
	if wall:
		_check(not b.player.alive, "fire wall: the fire passes through cover")
		_check(not (b.grid.has(Vector2i(3, row)) and b.grid.has(Vector2i(5, row))), "fire wall: the blocking cell burned")
	else:
		_check(not b.player.alive, "fire: cat in its row dies")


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


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, name])


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
