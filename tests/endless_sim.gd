extends Node
## 무한의 계단 난이도 시뮬레이션 — 실제 판(main_mobile, 턴 규칙·모바일 세로)을 봇이 끝까지 논다.
## 실행 (화면 없이 빨리):
##   godot --headless --fixed-fps 60 --path . res://tests/endless_sim.tscn -- [--runs=3] [--skill=pro|mid|new]
##        [--cap=400] [--seed=1] [--aim]
## 봇:
##   - 블록 차례: 놓을 자리를 판에서 골라(테트리스 평가 + 용암이 가까우면 높이 쌓기) 그 자리로 옮기고
##     `skill` 별 생각 시간 뒤 `바로 내리기`. 냥이 차례: `빨리 내리기`를 누르고 있다.
##   - 냥이: 떨어지는 블록 밑이 아닌 가장 높은 기둥 위로 옮겨 둔다(순간 이동 — 오르는 손놀림은
##     완벽하다고 본다). 그래서 이 봇은 "손이 아주 좋은 사람"의 위쪽 한계에 가깝다.
## 결과: 판마다 죽은 층·시간·지운 줄, 끝에 10층 단위 생존 곡선. docs/systems/endless_difficulty.md 참고.

const SKILLS := {
	# think = 블록 차례에 쓰는 시간(초), noise = 자리 평가에 섞는 흔들림, look = 용암 경계 칸 수
	"pro": {"think": 0.6, "noise": 0.0, "look": 9.0},
	"mid": {"think": 1.6, "noise": 6.0, "look": 6.0},
	"new": {"think": 3.0, "noise": 14.0, "look": 4.0},
}

var _rng := RandomNumberGenerator.new()
var _skill: Dictionary = SKILLS.pro
var _skill_name := "pro"
var _cap := 400
var _plan := {}  # 이번 블록 차례에 고른 자리 {rot, x, t}
var _turn_id := -1
var _think_left := 0.0
var _curve: Array = []  # --curve=0:12,20:20,... (비우면 게임 값)
var _block_rate := -1.0  # --block-rate=0.6 (비우면 규칙 값)
var _bomb_gap := 1.0  # --bomb-gap=0 폭탄 없이 · 0.5 두 배 자주 (무한 폭탄, docs/systems/endless_bomb.md)


func _ready() -> void:
	var runs := 3
	var seed0 := 1
	var aim := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--skill="):
			_skill_name = a.get_slice("=", 1)
			_skill = SKILLS[_skill_name]
		elif a.begins_with("--cap="):
			_cap = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed0 = int(a.get_slice("=", 1))
		elif a.begins_with("--look="):
			_skill = _skill.duplicate()
			_skill.look = float(a.get_slice("=", 1))
		elif a == "--aim":
			aim = true
		elif a.begins_with("--curve="):
			for pt: String in a.get_slice("=", 1).split(","):
				_curve.append([int(pt.get_slice(":", 0)), float(pt.get_slice(":", 1))])
		elif a.begins_with("--block-rate="):
			_block_rate = float(a.get_slice("=", 1))
		elif a.begins_with("--bomb-gap="):
			_bomb_gap = float(a.get_slice("=", 1))
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	GameState.mode = GameState.MODE_ENDLESS
	GameState.rules = GameState.RULES_AIM if aim else GameState.RULES_TURN
	Sfx.live_mute = true
	var results: Array = []
	for r in runs:
		_rng.seed = seed0 + r
		seed(seed0 + r)
		results.append(await _one_run())
		var res: Dictionary = results[-1]
		print("[sim %s] run %d: floor=%d climb=%d bonus=%d lines=%d time=%.0fs blocks=%d bombs=%d death=%s" % [
				_skill_name, r + 1, res.floor, res.climb, res.bonus, res.lines, res.time,
				res.blocks, res.bombs, res.death])
	var floors: Array = results.map(func(x: Dictionary) -> int: return x.floor)
	floors.sort()
	print("[sim %s] floors sorted: %s  median=%d" % [_skill_name, floors, floors[floors.size() / 2]])
	get_tree().quit()


func _one_run() -> Dictionary:
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: EscapeBoard = inst.get_node("Board")
	await get_tree().process_frame
	if not _curve.is_empty():
		b.lava_curve_m = _curve
	b.lava_block_rate = _block_rate
	b.bomb_gap_scale = _bomb_gap
	var t := 0.0
	_turn_id = -1
	var last_floor_t := 0.0
	var last_floor := 0
	var death := "lava"
	var gap := 99.0
	while b.playing:
		gap = b.lava_y - (b.player.position.y + Player.SIZE / 2.0)
		await get_tree().physics_frame
		var dt := 1.0 / 60.0
		t += dt
		_drive(b, dt)
		if b.best_height != last_floor:
			last_floor = b.best_height
			last_floor_t = t
		if b.best_height >= _cap:
			death = "cap"
			break
		if int(t * 60.0) % 1800 == 0 and "--trace" in OS.get_cmdline_user_args():
			print("   t=%.0f floor=%d climb=%d lava_gap=%.1f v=%.0f" % [t, b.best_height, b.climb_height,
					(b.lava_y - b.player.position.y) / EscapeBoard.CELL, b._lava_speed()])
		if t - last_floor_t > 240.0:
			death = "stall"
			break
	if b.playing == false:
		death = "lava" if gap < 8.0 else "crush/top"
	for a in ["soft_drop", "move_left", "move_right", "jump"]:
		Input.action_release(a)
	var res := {"floor": b.best_height, "climb": b.climb_height, "bonus": b.floor_bonus,
			"lines": b.total_lines, "time": b.run_time, "blocks": b.turn_count, "death": death, "bombs": b.bomb_count}
	b.playing = false
	inst.queue_free()
	for i in 3:
		await get_tree().process_frame
	return res


func _drive(b: EscapeBoard, dt: float) -> void:
	if b.block_turn():
		Input.action_release("soft_drop")
		if _turn_id != b.turn_count:
			_turn_id = b.turn_count
			_plan = _choose(b)
			_think_left = float(_skill.think)
			_park_cat(b, _plan)
			return
		_think_left -= dt
		if _think_left > 0.0:
			return
		if not _plan.is_empty():
			var p := Vector2i(int(_plan.x), b.piece_pos.y)
			if not b._piece_collides(int(_plan.rot), p, false):
				b.piece_rot = int(_plan.rot)
				b.piece_pos = p
		Input.action_press("soft_drop")  # 바로 내리기 (just_pressed — 다음 프레임에 뗀다)
		_think_left = 999.0
	else:
		# 냥이 차례: 빨리 내리기를 누르고 있는다. 블록이 박히면 냥이를 가장 높은 곳으로.
		if not Input.is_action_pressed("soft_drop"):
			Input.action_press("soft_drop")
		if b.loose.is_empty():
			_park_cat(b, {})


## 판 칸을 기둥 높이로 읽는다 — tops[x] = 그 기둥에서 가장 위 칸의 y (없으면 rows).
func _tops(b: EscapeBoard) -> PackedInt32Array:
	var tops := PackedInt32Array()
	tops.resize(EscapeBoard.COLS)
	tops.fill(b.rows)
	for c: Vector2i in b.grid:
		if c.y < tops[c.x]:
			tops[c.x] = c.y
	return tops


## 냥이를 떨어질 블록 밑이 아닌 가장 높은 기둥 위에 세운다.
func _park_cat(b: EscapeBoard, plan: Dictionary) -> void:
	var tops := _tops(b)
	var avoid := {}
	if not plan.is_empty():
		for c: Vector2i in b._cells(b.piece_type, int(plan.rot), Vector2i(int(plan.x), 0)):
			avoid[c.x] = true
	var best := -1
	for x in EscapeBoard.COLS:
		if avoid.has(x):
			continue
		if best < 0 or tops[x] < tops[best]:
			best = x
	if best < 0:
		return
	var p: Player = b.player
	var want := Vector2((best + 0.5) * EscapeBoard.CELL, tops[best] * EscapeBoard.CELL - Player.SIZE / 2.0 - 1.0)
	if p.position.distance_to(want) > 4.0:
		p.position = want
		p.velocity = Vector2.ZERO


## 놓을 자리 고르기 — 모든 회전·칸을 떨어뜨려 본다.
func _choose(b: EscapeBoard) -> Dictionary:
	var tops := _tops(b)
	var top := b.rows
	for v in tops:
		top = mini(top, v)
	var lava_rows: float = (b.lava_y - top * EscapeBoard.CELL) / EscapeBoard.CELL  # 꼭대기~용암 칸 수
	var danger := clampf(1.0 - lava_rows / float(_skill.look), 0.0, 1.0)
	var best := {}
	var best_v := -INF
	var y0: int = b.piece_pos.y
	for rot in 4:
		for x in range(-2, EscapeBoard.COLS + 2):
			if b._piece_collides(rot, Vector2i(x, y0), false):
				continue
			var y := y0
			while not b._piece_collides(rot, Vector2i(x, y + 1), false):
				y += 1
				if y > b.rows + 2:
					break
			var cells: Array = b._cells(b.piece_type, rot, Vector2i(x, y))
			var v := _eval(b, tops, cells, danger) + _rng.randf_range(-1.0, 1.0) * float(_skill.noise)
			if v > best_v:
				best_v = v
				best = {"rot": rot, "x": x}
	return best


## 평가: 엘 테트리스(Dellacherie) 계열 + 용암이 가까울수록 "가장 높은 곳" 을 크게 친다.
func _eval(b: EscapeBoard, tops0: PackedInt32Array, cells: Array, danger: float) -> float:
	var occ := {}
	var lo := 1 << 30
	for c: Vector2i in cells:
		occ[c] = true
		lo = mini(lo, c.y)
	var top0 := b.rows
	for v in tops0:
		top0 = mini(top0, v)
	var y_from := mini(lo, top0) - 1
	var y_to := y_from + 14
	var solid := func(x: int, y: int) -> bool:
		if x < 0 or x >= EscapeBoard.COLS:
			return true
		if y >= b.rows:
			return true
		if y > y_to:
			return true
		return occ.has(Vector2i(x, y)) or b.grid.has(Vector2i(x, y))
	# 지워지는 줄
	var cleared := 0
	var eroded := 0
	var rows_hit := {}
	for c: Vector2i in cells:
		rows_hit[c.y] = true
	for y: int in rows_hit:
		var full := true
		for x in EscapeBoard.COLS:
			if not solid.call(x, y):
				full = false
				break
		if full:
			cleared += 1
			for c: Vector2i in cells:
				if c.y == y:
					eroded += 1
	var landing := float(b.rows - lo)  # 클수록 높게 놓임
	var holes := 0
	var col_tr := 0
	var row_tr := 0
	var wells := 0
	var tops := PackedInt32Array()
	tops.resize(EscapeBoard.COLS)
	for x in EscapeBoard.COLS:
		var t := y_to + 1
		for y in range(y_from, y_to + 1):
			if solid.call(x, y):
				t = y
				break
		tops[x] = t
		var prev := false
		for y in range(t, y_to + 1):
			var s: bool = solid.call(x, y)
			if not s:
				holes += 1
			if s != prev:
				col_tr += 1
			prev = s
	for y in range(y_from, y_to + 1):
		var prev := true
		for x in range(-1, EscapeBoard.COLS + 1):
			var s: bool = solid.call(x, y)
			if s != prev:
				row_tr += 1
			prev = s
	for x in EscapeBoard.COLS:
		var l := tops[x - 1] if x > 0 else -999
		var r := tops[x + 1] if x < EscapeBoard.COLS - 1 else -999
		var depth := mini(tops[x] - (l if x > 0 else tops[x] - 99), tops[x] - (r if x < EscapeBoard.COLS - 1 else tops[x] - 99))
		if depth > 0:
			wells += depth * (depth + 1) / 2
	var top := y_to + 1
	for v in tops:
		top = mini(top, v)
	var gain := float(top0 - top)  # 가장 높은 곳이 몇 칸 올랐나
	# 계단: 냥이가 뛰어오를 수 있게(점프 약 2.4칸) 이웃 기둥과의 높이 차를 2칸 안으로.
	var steep := 0.0
	var tall := 0
	for x in EscapeBoard.COLS:
		if tops[x] <= top + 2:
			tall += 1
		if x > 0:
			steep += maxf(absf(float(tops[x] - tops[x - 1])) - 2.0, 0.0)
	# 블록이 떨어지는 동안 냥이가 설 곳(블록 밑이 아닌 가장 높은 기둥)이 지금보다 낮으면 위험.
	var park := b.rows
	var pcols := {}
	for c: Vector2i in cells:
		pcols[c.x] = true
	for x in EscapeBoard.COLS:
		if not pcols.has(x):
			park = mini(park, tops0[x])
	var drop := float(maxi(park - top0, 0))
	var calm := 1.0 - danger
	return -25.0 * danger * drop + calm * (-4.5 * landing + 3.4 * float(eroded * cleared) - 3.2 * row_tr - 9.3 * col_tr
			- 7.9 * holes - 3.4 * wells) \
			+ danger * (30.0 * minf(gain, 3.0) + 6.0 * float(tall) - 10.0 * steep
			+ 12.0 * cleared - 1.0 * holes)
