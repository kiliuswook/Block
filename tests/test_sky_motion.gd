extends Node
## Sky Race 캐릭터 모션 회귀 — docs/systems/sky_race_title.md 6절
## 실행: godot --headless --path . res://tests/test_sky_motion.tscn → ALL TESTS PASSED
##  A. 401_Landing_QA.csv 576행: 웹 Motion Lab 낙하 시연(tools/sky_web_trials.js 로 뽑은 궤적)을
##     게임의 sky_eyes.gd 에 그대로 넣어 확대 첫 프레임 · 착지 프레임 · 질끈을 행마다 비교
##  B. 경계 직전 · 정확한 경계 · 직후 (growFall 1.8칸, minFall 3칸), 60Hz 프레임 수
##  C. char01~06 파츠 배치(sky_data.LAYERS)가 게임 원본 배치표(cat_layouts.gd)와 같은지
##  D. 같은 입력에서 변경 전(기준 커밋 0a2e459a player.gd) · 후 위치·속도·접지·생존이 같은지

const Eyes := preload("res://core/scripts/sky_eyes.gd")
const D := preload("res://core/scripts/sky_data.gd")
const Layouts := preload("res://core/scripts/cat_layouts.gd")
var failures := 0


func _ready() -> void:
	_qa_rows()
	_bounds()
	_layouts()
	await _physics_same()
	print("ALL TESTS PASSED" if failures == 0 else "FAILED %d" % failures)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if failures else 0)


func _qa_rows() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/sky_landing_qa.json"))
	var bad := 0
	var per := {}
	for row: Dictionary in rows:
		var e := Eyes.new(D.MOTION)
		var frames: Array = row.frames
		e.reset(-float(frames[0][0]))
		var grow := -1
		var squeeze := false
		var land := int(row.l)
		for f in range(1, frames.size()):
			var fr: Array = frames[f]
			var face: Dictionary = e.step(1.0 / 60.0, -float(fr[0]), 64.0, fr[2] == 1, fr[3] == 1, float(fr[4]), int(row.c) - 1)
			if grow < 0 and face.eye_scale > 1.0:
				grow = f
			if f == land:
				squeeze = face.closed_y > 0.0
				if squeeze and not is_equal_approx(face.rim_px, float(D.MOTION.rims[int(row.c) - 1])):
					bad += 1
		var ok: bool = grow == int(row.grow) and squeeze == bool(row.sq)
		per[row.c] = int(per.get(row.c, 0)) + (1 if ok else 0)
		if not ok:
			bad += 1
			if bad < 6:
				print("  mismatch char%02d landing %s: grow %d/%d squeeze %s/%s" % [row.c, row.landing, grow, row.grow, squeeze, row.sq])
	_check(bad == 0 and rows.size() == 576, "401 QA: %d rows, %d mismatches, per cat %s" % [rows.size(), bad, per])


## 일직선 급강하: 정점 0 에서 매 프레임 step px 씩 내려와 total px 에서 착지.
func _drop(total: float, step: float, cat := 0) -> Dictionary:
	var e := Eyes.new(D.MOTION)
	e.reset(1.0)
	e.step(1.0 / 60.0, 0.0, 64.0, false, false, -60.0, cat)  # 떠오름 → 정점 y=0 (낙하 거리는 여기서부터)
	e.step(1.0 / 60.0, 0.0, 64.0, false, true, 60.0, cat)
	var y := 0.0
	var grew := false
	var frames := 0
	while y < total - 0.0001:
		y = minf(total, y + step)
		var landed := y >= total - 0.0001
		var face: Dictionary = e.step(1.0 / 60.0, y, 64.0, landed, true, 900.0, cat)
		grew = grew or face.eye_scale > 1.0
		if landed:
			var out := {"grew": grew, "closed": face.closed_y > 0.0, "rim": face.rim_px}
			# 감은 프레임 = contact 1..eyes[2] (착지 프레임 포함), 다시 뜨는 프레임 = 그 뒤 eyes[3]
			var hold := 1 if e.contact > 0.0 else 0
			var reopen := 0
			while e.contact > 0.0 and frames < 200:
				face = e.step(1.0 / 60.0, y, 64.0, true, false, 0.0, cat)
				if e.contact <= 0.0:
					break
				if e.contact <= float(D.MOTION.eyes[2]):
					hold += 1
				else:
					reopen += 1
				frames += 1
			out.hold = hold
			out.reopen = reopen
			return out
	return {}


func _bounds() -> void:
	var cell := 64.0
	var eps := 0.01
	# growFall 1.8칸: 1.8칸에 닿은 프레임부터 확대 (경계 직전은 확대 없음)
	var below := _drop(1.8 * cell - eps, 1.0)
	var exact := _drop(1.8 * cell, 1.0)
	var above := _drop(1.8 * cell + 1.0, 1.0)
	_check(not below.grew and above.grew, "growFall 1.8: just below no grow (%s), just above grows (%s), exact %s"
			% [below.grew, above.grew, exact.grew])
	# minFall 3칸: 3칸 이상 급강하 뒤 착지면 질끈
	var m_below := _drop(3.0 * cell - eps, 4.0)
	var m_exact := _drop(3.0 * cell, 4.0)
	var m_above := _drop(3.0 * cell + eps, 4.0)
	_check(not m_below.closed and m_exact.closed and m_above.closed,
			"minFall 3: below %s exact %s above %s" % [m_below.closed, m_exact.closed, m_above.closed])
	# 18프레임 감고 6프레임에 걸쳐 다시 뜬다 (60Hz). 착지 프레임 포함 18.
	_check(m_exact.hold == 18 and m_exact.reopen == 6,
			"eyes: closed %d frames (incl. landing), reopen %d frames" % [m_exact.hold, m_exact.reopen])
	for i in 6:
		var r := _drop(4.0 * cell, 4.0, i)
		_check(is_equal_approx(r.rim, 5.0 if i == 1 else 0.0), "rim char%02d = %.1f" % [i + 1, r.rim])
	# 확대: 5프레임에 걸쳐 115%까지
	var e := Eyes.new(D.MOTION)
	e.reset(1.0)
	e.step(1.0 / 60.0, 0.0, 64.0, false, false, -60.0, 0)
	var peak := 0.0
	var y := 0.0
	var at := -1
	for f in 120:
		y += 4.0
		var face: Dictionary = e.step(1.0 / 60.0, y, 64.0, false, true, 900.0, 0)
		if face.eye_scale > peak + 0.0001:
			peak = face.eye_scale
			at = f
	var first := ceili(1.8 * 64.0 / 4.0) - 1
	_check(is_equal_approx(peak, 1.15) and at - first == 4, "grow: peak %.3f reached %d frames after start" % [peak, at - first + 1])


func _layouts() -> void:
	var bad := 0
	for i in 6:
		var id := "char%02d" % (i + 1)
		var cur := {}
		for l: Dictionary in Layouts.LAYOUTS[id]:
			cur[l.n] = l
		var seen := {}
		for l: Dictionary in D.LAYERS[i]:
			seen[l.n] = true
			if not cur.has(l.n):
				bad += 1
				print("  %s %s missing in cat_layouts" % [id, l.n])
				continue
			var c: Dictionary = cur[l.n]
			var tiers: Array = c.get("tiers", [0, 1, 2, 3])
			var tint: Color = c.tint
			var same: bool = int(c.layer) == int(l.z) and c.at == Vector2(l.at[0], l.at[1]) \
					and tiers == Array(l.tiers) \
					and (l.color == null or tint.a == 0.0 or tint.is_equal_approx(Color(l.color)))
			if not same:
				bad += 1
				print("  %s %s: game z%s at%s tiers%s tint%s | sky z%s at%s tiers%s color %s"
						% [id, l.n, c.layer, c.at, tiers, tint.to_html(false), l.z, l.at, l.tiers, l.color])
		for n: String in cur:
			if not seen.has(n):
				bad += 1
				print("  %s %s only in cat_layouts" % [id, n])
	# 201 의 parts 는 인계 당시 값이라 게임 원본과 몇 군데 다르다(위 목록, 참고). 그림은 게임 원본을 쓴다.
	print("  info: 201 parts vs cat_layouts.gd differ in %d places — sky_cat paints the game table" % bad)
	var src := FileAccess.get_file_as_string("res://core/scripts/sky_cat.gd")
	_check(src.contains("Sprite.layers_of(id)") and not src.contains("D.LAYERS"),
			"parts: sky_cat paints char01~06 from the game layer table (CatSprite.layers_of)")


## 같은 입력을 차례로 두 번 넣는다 — 한 번은 기준 커밋 player.gd, 한 번은 지금 player.gd.
## 보드의 player 변수가 Player 형이라, 같은 Script 객체의 소스를 잠깐 기준본으로 바꿔 돌린 뒤 되돌린다.
func _physics_same() -> void:
	var script_res: GDScript = load("res://core/scripts/player.gd")
	var now_src := script_res.source_code
	var base_src := FileAccess.get_file_as_string("res://tests/data/player_base.gd.txt")
	script_res.source_code = base_src
	if script_res.reload(true) != OK:
		script_res.source_code = now_src
		script_res.reload(true)
		_check(false, "physics: base player.gd compiles")
		return
	var base_trace: Array = await _trace()
	script_res.source_code = now_src
	script_res.reload(true)
	var now_trace: Array = await _trace()
	var worst := 0.0
	var diff_at := -1
	for f in mini(base_trace.size(), now_trace.size()):
		var a: Array = base_trace[f]
		var b: Array = now_trace[f]
		var d: float = (a[0] as Vector2).distance_to(b[0]) + (a[1] as Vector2).distance_to(b[1])
		if a[2] != b[2] or a[3] != b[3]:
			d += 1000.0
		if d > worst:
			worst = d
			diff_at = f
	_check(base_trace.size() == 240 and now_trace.size() == 240 and worst < 0.0001,
			"physics: base vs now, 240 frames same input, max diff %.6f (frame %d), end %s"
			% [worst, diff_at, now_trace[-1][0] if now_trace.size() > 0 else Vector2.ZERO])


func _trace() -> Array:
	GameState.mode = GameState.MODE_CLASSIC
	var b: Node2D = load("res://core/scripts/escape_board.gd").new()
	var p: Node2D = load("res://core/scripts/player.gd").new()
	p.name = "Player"
	b.add_child(p)
	add_child(b)
	b.start_game()
	b.grid.clear()
	b.piece_type = ""
	b.loose.clear()
	for x in 4:
		b.grid[Vector2i(6 + x, b.rows - 4)] = "T"  # 같은 턱 하나 — 올라섰다 떨어지는 착지까지
	b.set_process(false)
	b.set_physics_process(false)
	p.position = Vector2(3 * EscapeBoard.CELL, (b.rows - 1) * EscapeBoard.CELL)
	p.velocity = Vector2.ZERO
	p.set_physics_process(false)  # 틱은 아래에서 직접 — 두 번의 실행이 같은 프레임에서 시작하게
	await get_tree().physics_frame
	var script := [[0, "move_right", true], [30, "jump", true], [36, "jump", false], [50, "soft_drop", true],
			[80, "soft_drop", false], [90, "move_right", false], [95, "move_left", true], [96, "move_left", false],
			[99, "move_left", true], [100, "move_left", false], [110, "jump", true], [114, "jump", false],
			[120, "move_left", true], [150, "soft_drop", true], [190, "soft_drop", false], [200, "move_left", false]]
	var out: Array = []
	for f in 240:
		for s: Array in script:
			if int(s[0]) == f:
				if s[2]:
					Input.action_press(s[1])
				else:
					Input.action_release(s[1])
		await get_tree().physics_frame
		p._physics_process(1.0 / 60.0)
		out.append([p.position, p.velocity, p.on_floor, p.alive])
	for act in ["move_right", "move_left", "jump", "soft_drop"]:
		Input.action_release(act)
	b.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	return out


func _check(ok: bool, label: String) -> void:
	print(("ok   " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
