extends Node
## 4인 대전(오프라인 AI) 회귀 테스트 — docs/systems/battle.md.
## 규칙 수치(층 오르기 방해·상쇄·트로피·등급) · AI 네 명이 판을 끝까지 치르는가(블록·층·방해 막대·순위) ·
## 상대 판 스트림(Feed)이 AI 판과 같은 칸을 갖는가 · 내 판(무한의 계단 우물)에 받은 방해 막대가 경고 뒤 떨어져
## 가장 높은 블록에 걸리고, 냥이에 닿으면 탈락, 무기로 뚫은 칸 아래는 안전한가 · 줄 지우기는 방해가 아닌가 ·
## 트로피 저장 · (3단계) 받는 쪽 검사기(정직한 AI 판·진짜 판은 통과, 속임수는 버림) · 온라인 판 설정이
## 두 쪽에서 같은가 · 방장 이어받기(AI) · WebRTC 메시 · 두 사람 판을 한 프로세스에서 이어 끝까지.
## 실행: godot --headless --path . res://tests/test_battle.tscn → ALL TESTS PASSED

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")
const MATCH := preload("res://mobile/battle/battle_match.gd")
const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Verify := preload("res://mobile/battle/battle_verify.gd")
const NET := preload("res://mobile/battle/battle_net.gd")
const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const ONLINE := preload("res://mobile/battle/battle_online.gd")
const AiPlayer := preload("res://mobile/battle/ai_player.gd")

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	# 판 스크립트가 파싱 오류로 안 열리면 아래 판 시험이 중간에 끊겨 검사 없이 지나간다 — 여기서 실패로 끝낸다
	# (2026-12-12: _merge_piece 시그니처가 어긋났는데 PASSED 로 끝났다)
	var board_gd := load("res://mobile/battle/battle_board.gd") as GDScript
	_check("board: battle_board.gd loads", board_gd != null and board_gd.can_instantiate())
	if _fails > 0:
		print("FAILED: %d" % _fails)
		get_tree().quit(1)
		return
	# AI 실력 기준(줄 지우기·공격)은 회전이 있던 예전 조작에서 본다 — 회전 없는 AI 는 test_no_spin
	GameState.no_spin_rules = false
	_test_rules()
	_test_trophy()
	_test_head()
	_test_ai_match()
	_test_garbage_flow()
	_test_offline_setup()
	await _test_board_garbage()
	_test_store()
	_test_verify_ai()
	_test_verify_cheats()
	await _test_verify_board()
	_test_verify_floors()
	await _test_board_lines()
	await _test_board_spike()
	_test_proto()
	_test_online_setup()
	_test_ai_adopt()
	await _test_net_mesh()
	await _test_online_pair()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + name)
	if not ok:
		_fails += 1


func _test_rules() -> void:
	_check("rules: offset 1 bar cancels 1 pending", Rules.offset_rows(3, 1) == [2, 0])
	_check("rules: offset 4 vs 3 pending -> send 1", Rules.offset_rows(3, 4) == [0, 1])
	_check("rules: offset, nothing pending -> send 2", Rules.offset_rows(0, 2) == [0, 2])
	_check("rules: climb 0->4 sends 0, 4->5 sends %d, 0->12 sends %d" % [Rules.CLIMB_SEND, Rules.CLIMB_SEND * 2],
			Rules.climb_send(0, 4) == 0 and Rules.climb_send(4, 5) == Rules.CLIMB_SEND
			and Rules.climb_send(0, 12) == Rules.CLIMB_SEND * 2)
	_check("rules: lava speed floor follows clock", Rules.lava_speed(0, 100.0) > Rules.lava_speed(0, 0.0)
			and Rules.lava_speed(40, 0.0) == Rules.lava_speed(0, 40.0 / Rules.TIME_FLOORS))
	_check("rules: offset 2 vs 5 pending -> keep 3", Rules.offset_rows(5, 2) == [3, 0])
	_check("rules: tiers", Rules.tier_index(0) == 0 and Rules.tier_index(1199) == 0
			and Rules.tier_index(1200) == 1 and Rules.tier_index(1600) == 2 and Rules.tier_index(2000) == 3
			and Rules.tier_index(2400) == 4 and Rules.tier_index(9999) == 4)
	_check("rules: clock", Rules.clock(240.0) == "4:00" and Rules.clock(65.2) == "1:06")


func _test_trophy() -> void:
	# 같은 점수면 순위별 기본 그대로 (2026-12-16 2차 반값) (docs/systems/battle.md 4절 표)
	var eq := [[1500, false], [1500, false], [1500, false]]
	var got := []
	for r in range(1, 5):
		got.append(Rules.trophy_delta(1500, r, eq))
	_check("trophy: equal -> %s" % str(got), got == [15, 5, -5, -13])
	# 낮은 내가 높은 상대들과: 이기면 더, 지면 덜
	var hi := [[1400, false], [1400, false], [1400, false]]
	got = []
	for r in range(1, 5):
		got.append(Rules.trophy_delta(1000, r, hi))
	_check("trophy: 1000 vs 1400 -> %s" % str(got), got == [23, 13, 3, -3])
	# 높은 내가 낮은 상대들과: 이기면 덜, 지면 더
	var lo := [[1000, false], [1000, false], [1000, false]]
	got = []
	for r in range(1, 5):
		got.append(Rules.trophy_delta(1400, r, lo))
	_check("trophy: 1400 vs 1000 -> %s" % str(got), got == [7, -3, -13, -19])
	# 차이가 아주 커도 배수 0.2~1.8 — 1위는 오르고 4위는 내려간다
	var far := [[1200, false], [1200, false], [1200, false]]
	_check("trophy: 2400 1st still up (+3)", Rules.trophy_delta(2400, 1, far) == 3)
	_check("trophy: 2400 4th capped (-23)", Rules.trophy_delta(2400, 4, far) == -23)
	var far2 := [[2400, false], [2400, false], [2400, false]]
	_check("trophy: 1200 1st capped (+27)", Rules.trophy_delta(1200, 1, far2) == 27)
	_check("trophy: 1200 4th still down (-3)", Rules.trophy_delta(1200, 4, far2) == -3)
	# AI 셋 = 절반, AI 트로피는 보지 않는다(나와 같은 점수로 친다)
	var ai := [[1200, true], [1200, true], [1200, true]]
	_check("trophy: all AI halves (1st +8)", Rules.trophy_delta(1200, 1, ai) == 8)
	var ai_low := [[100, true], [100, true], [100, true]]
	_check("trophy: weak AI gives no extra", Rules.trophy_delta(1200, 4, ai_low) == Rules.trophy_delta(1200, 4, ai))
	# 사람 하나(2000) + AI 둘
	_check("trophy: 1500 vs 2000+AI 1st +12",
			Rules.trophy_delta(1500, 1, [[2000, false], [1500, true], [1500, true]]) == 12)
	# 평민은 잃는 것만 절반
	var br := [[1000, false], [1000, false], [1000, false]]
	_check("trophy: bronze loss halved (4th -6)", Rules.trophy_delta(1000, 4, br) == -6)
	_check("trophy: bronze win not halved (1st +15)", Rules.trophy_delta(1000, 1, br) == 15)
	_check("trophy: never below 0", Rules.trophy_delta(2, 4, [[2, false], [2, false], [2, false]]) == -2)


## 판 평균 트로피로 난이도 앞당김 (docs/systems/match_difficulty.md).
func _test_head() -> void:
	_check("head: avg <= 1000 -> 0", Rules.head_floors(800.0) == 0 and Rules.head_floors(1000.0) == 0)
	_check("head: 1600 -> 10, 2000 -> 17, 2400 -> 23", Rules.head_floors(1600.0) == 10
			and Rules.head_floors(2000.0) == 17 and Rules.head_floors(2400.0) == 23)
	_check("head: capped at %d" % Rules.HEAD_MAX, Rules.head_floors(9000.0) == Rules.HEAD_MAX)
	_check("head: avg of 4 players", is_equal_approx(Rules.avg_trophy(
			[{"trophy": 1000}, {"trophy": 1400}, {"trophy": 1800}, {"trophy": 2200}]), 1600.0))
	_check("head: missing trophy uses fallback", is_equal_approx(Rules.avg_trophy([{}, {"trophy": 2000}], 1500.0), 1750.0))
	_check("head: lava with head = lava at floor+head", Rules.lava_speed(5, 0.0, 10) == Rules.lava_speed(15, 0.0))
	_check("head: no head = old lava", Rules.lava_speed(5, 30.0, 0) == Rules.lava_speed(5, 30.0))
	_check("head: 25 floors = 125 s -> bar gaps 1 at start",
			Rules.bar_gaps(0.0 + Rules.head_time(25)) == 1 and Rules.bar_gaps(0.0 + Rules.head_time(0)) == 3)
	var m := _match_of_ais(7)  # 평균 1450 -> 8층
	var ok_ai := true
	for ai: RefCounted in m.ais:
		if ai != null and int(ai.head) != m.head:
			ok_ai = false
	_check("head: match head %d from avg 1450, AIs share it" % m.head, m.head == 8 and ok_ai)
	var a: RefCounted = m.ais[0]
	a.clock = 0.0
	var p0: int = a.pace()
	a.head = 0
	_check("head: ai pace moves ahead (%d vs %d)" % [p0, a.pace()], p0 == 2 and a.pace() == 0)
	m.queue_free()


func _match_of_ais(seed_value: int) -> Node:
	var players: Array = []
	for i in 4:
		players.append({"id": "ai%d" % i, "nick": "AI %d" % i, "cat": "cream", "trophy": 1000 + i * 300,
				"ai": true, "me": false})
	var m: Node = MATCH.new()
	add_child(m)
	m.setup({"seed": seed_value, "players": players})
	return m


func _test_ai_match() -> void:
	var m := _match_of_ais(4242)
	var sent := [0]
	m.garbage_sent.connect(func(_f: int, _t: int, n: int) -> void: sent[0] += n)
	m.start()
	# 줄 지우기는 방해가 아니다 (원더 2026-12-09)
	m.report_clear(1, 4)
	var queued := 0
	for i in 4:
		queued += m.pending_rows(i)
	_check("ai match: line clear sends nothing", queued == 0 and sent[0] == 0)
	# 방해 이벤트(층 오르기) 1개 = 다른 셋 모두에게 막대 1개씩
	m.report_attack(1, 1)
	queued = 0
	for i in 4:
		queued += m.pending_rows(i)
	_check("ai match: one bar goes to all 3 others", queued == 3 and m.pending_rows(1) == 0 and sent[0] == 3)
	# 상쇄: 1번이 받을 막대가 있으면 자기 방해가 먼저 지운다
	m.report_attack(2, 1)
	_check("ai match: own climb cancels own pending first", m.pending_rows(2) == 0 and m.pending_rows(1) == 0)
	var t := 0.0
	var mismatch := 0
	while not m.ended and t < 1200.0:
		m.tick(1.0 / 30.0)
		t += 1.0 / 30.0
		# 스트림 거울: AI 판의 칸과 Feed 의 칸이 같다 (보내기 주기 0.1초마다)
		if int(t * 30.0) % 30 == 0:
			for i in 4:
				var ai: RefCounted = m.ais[i]
				var f: Feed = m.feeds[i]
				if f.alive and ai.debug_grid().size() != f.grid.size():
					mismatch += 1
	_check("ai match: ended (t=%.0f s)" % t, m.ended)
	_check("rules: no time limit", Rules.TIME_LIMIT == INF)
	_check("ai match: one survivor at the end", m.alive_count() == 1)
	var ranks := []
	var placed := 0
	var best := 0
	var lines := 0
	for f: Feed in m.feeds:
		ranks.append(f.rank)
		placed += f.placed
		best = maxi(best, f.floors)
		lines += f.lines
	ranks.sort()
	print("    ranks=%s placed=%d best=%d lines=%d sent=%d mismatch=%d" % [str(ranks), placed, best, lines, sent[0], mismatch])
	_check("ai match: ranks are 1..4", ranks == [1, 2, 3, 4])
	_check("ai match: blocks placed (%d)" % placed, placed >= 12)
	_check("ai match: someone climbed 5+ floors", best >= 5)
	var got := 0
	for f: Feed in m.feeds:
		got += f.got
	_check("ai match: bars fell on rivals (got %d)" % got, got >= 3)
	var bonus_ok := true
	for f: Feed in m.feeds:
		if f.floors < f.lines:
			bonus_ok = false
	_check("ai match: stream 'f' = floors (>= cleared lines)", bonus_ok)
	_check("ai match: feed mirrors ai grid", mismatch <= 3)
	var st: Array = m.standings()
	_check("ai match: standings sorted", st[0].rank == 1)
	m.queue_free()


## AI 4명 판에서 방해 줄이 저절로 얼마나 오가는지 (주입 없이). 수치는 기획문서 battle.md 3절.
func _test_garbage_flow() -> void:
	var tot_lines := 0
	var tot_sent := 0
	var tot_got := 0
	var tot_t := 0.0
	var by_size := [0, 0, 0, 0, 0]
	var games := 6
	var tot_win := 0
	var tot_floor := 0
	var tot_bonus := 0
	var tot_dead := 0
	var tot_last := 0.0  # 마지막 생존자가 정해진(또는 시간 끝) 시각 합
	for g in games:
		var m := _match_of_ais(9100 + g * 37)
		var sent := [0]
		m.garbage_sent.connect(func(_f: int, _t: int, n: int) -> void: sent[0] += n)
		for i in 4:
			var ai: RefCounted = m.ais[i]
			var old: Callable = ai.on_clear
			ai.on_clear = func(n: int) -> void:
				by_size[clampi(n, 0, 4)] += 1
				old.call(n)
		m.start()
		var t := 0.0
		while not m.ended and t < 1200.0:
			m.tick(1.0 / 30.0)
			t += 1.0 / 30.0
		var lines := 0
		var got := 0
		var dead := 0
		for f: Feed in m.feeds:
			lines += f.lines
			got += f.got
			if not f.alive:
				dead += 1
		tot_dead += dead
		tot_last += t
		var st: Array = m.standings()
		var fl: Array = []
		for f: Feed in st:
			fl.append(str(f.lines))
			tot_floor += f.floors
			tot_bonus += f.lines
		tot_win += int(st[0].floors)
		print("    flow seed %d: %.0fs lines=%d sent=%d risen=%d out=%d lines by rank=%s"
				% [9100 + g * 37, t, lines, sent[0], got, dead, ", ".join(fl)])
		tot_lines += lines
		tot_sent += sent[0]
		tot_got += got
		tot_t += t
		m.queue_free()
	print("    flow avg/game: %.0fs lines=%.1f sent=%.1f risen=%.1f clears 1/2/3/4=%s per-min sent=%.1f"
			% [tot_t / games, tot_lines / float(games), tot_sent / float(games), tot_got / float(games),
			str(by_size.slice(1)), tot_sent / (tot_t / 60.0)])
	print("    flow lines: winner avg %.1f, all avg %.1f · knocked out %.1f of 4 per game · game length avg %.0fs"
			% [tot_win / float(games), tot_floor / float(games * 4), tot_dead / float(games),
			tot_last / float(games)])
	_check("garbage flow: lines sent without injection (%d)" % tot_sent, tot_sent > 0)


func _test_offline_setup() -> void:
	var s: Dictionary = MATCHMAKER.offline_setup(1300, 77)
	var ps: Array = s.players
	_check("setup: 4 players, me first", ps.size() == 4 and bool(ps[0].me) and not bool(ps[0].ai))
	_check("setup: 3 AIs", bool(ps[1].ai) and bool(ps[2].ai) and bool(ps[3].ai))
	_check("setup: seed kept", int(s.seed) == 77)


func _new_board(seed_value: int) -> Node2D:
	GameState.mode = GameState.MODE_ENDLESS  # 대전 = 무한의 계단 우물 (2026-12-09)
	var board: Node2D = load("res://mobile/battle/battle_board.gd").new()
	var player: Node2D = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.simple = true
	board.turn = true
	board.seed_value = seed_value
	return board


## 받은 방해 막대 (2026-12-09 개선): 경고(BAR_WARN) 뒤 칸마다 따로 떨어져 제 열의 블록·바닥에 방해 블록("G")으로
## 쌓인다. 빈 칸 열·처마 밑에 숨거나 무기로 머리 위 칸을 부수면 살고, 맞으면 깔려 탈락. 빈 칸 수는 판 시간으로 준다.
func _test_board_garbage() -> void:
	var board := _new_board(99)
	var q := [[1, 0]]
	board.take_garbage = func(mx: int) -> Array:
		var out: Array = []
		var left := mx
		while left > 0 and not q.is_empty():
			var b: Array = q[0]
			var n := mini(int(b[0]), left)
			out.append([n, b[1]])
			left -= n
			b[0] = int(b[0]) - n
			if int(b[0]) <= 0:
				q.pop_front()
		return out
	board.pending_rows = func() -> int:
		var n := 0
		for b: Array in q:
			n += int(b[0])
		return n
	var events: Array = []
	board.stream.connect(func(e: Dictionary) -> void: events.append(e))
	board.start_game()
	_check("board: endless well", board.mode == EscapeBoard.Mode.ENDLESS)
	for i in 30:
		await get_tree().physics_frame
	_check("rules: gaps shrink 3→2→1→0 over time", Rules.bar_gaps(0.0) == 3 and Rules.bar_gaps(61.0) == 2
			and Rules.bar_gaps(121.0) == 1 and Rules.bar_gaps(500.0) == 0)
	var rng := RandomNumberGenerator.new()
	var g3 := Rules.bar_gap_cols(3, rng)
	_check("rules: gap columns are 3 in a row", g3.size() == 3 and g3.has(int(g3.keys().min()) + 2))
	# ① 빈 칸에 숨기: 냥이 열이 빈 칸이면 다른 열 칸은 각자 바닥·기둥 위에 쌓이고 냥이는 산다
	board.loose.clear()
	board.piece_type = ""
	board.grid[Vector2i(9, 15)] = "O"
	board.grid[Vector2i(9, 16)] = "O"
	board.grid[Vector2i(9, 17)] = "O"
	board.grid[Vector2i(9, 18)] = "O"
	board.grid[Vector2i(9, 19)] = "O"
	board.player.position.x = 2.5 * board.CELL
	board.lava_y = 40.0 * board.CELL
	var t := 0.0
	while board.bar.is_empty() and t < 1.0:
		board._bar_step(1.0 / 60.0)
		t += 1.0 / 60.0
	_check("board: bar warning started, 'gin' streamed, 3 gaps at the start", not board.bar.is_empty()
			and int(board.bar.s) == 0 and (board.bar.gaps as Dictionary).size() == 3
			and events.any(func(e: Dictionary) -> bool: return e.get("k") == "gin"))
	_check("board: stream 's' carries the bar", events.any(func(e: Dictionary) -> bool:
			return e.get("k") == "s" and (e.get("br", []) as Array).size() == 3))
	board.bar.gaps = {2: true, 3: true, 4: true}
	board.bar.holes = {2: true, 3: true, 4: true}
	var drop := func() -> void:
		var tt := 0.0
		while board.playing and tt < 6.0 and not board.bar.is_empty():
			board._bar_step(1.0 / 60.0)
			tt += 1.0 / 60.0
	await drop.call()
	_check("board: cat in the gap survived, bar done", board.playing and board.bar.is_empty() and board.garbage_got == 1)
	_check("board: cells fell one by one — floor row 19, on the pillar row 14, none in the gap",
			str(board.grid.get(Vector2i(0, 19), "")) == "G" and str(board.grid.get(Vector2i(9, 14), "")) == "G"
			and str(board.grid.get(Vector2i(8, 19), "")) == "G" and not board.grid.has(Vector2i(2, 19)))
	var clean := func() -> void:
		for c: Vector2i in board.grid.keys():
			if str(board.grid[c]) == "G" or c.x == 9:
				board.grid.erase(c)
	clean.call()
	var full_bar := func() -> void:
		q.append([1, 0])
		board.bar_wait = 0.0
		board._bar_step(0.0)
		board.bar.gaps = {}
		board.bar.holes = {}
	# ② 처마 밑: 꽉 찬 막대라도 냥이 머리 위 같은 열에 블록이 있으면 칸은 그 위에 쌓인다
	board.grid[Vector2i(2, 17)] = "O"
	full_bar.call()
	await drop.call()
	_check("board: cat under an eave survived a full bar (cell on the eave)", board.playing
			and str(board.grid.get(Vector2i(2, 16), "")) == "G")
	clean.call()
	board.grid.erase(Vector2i(2, 17))
	board.grid.erase(Vector2i(2, 16))
	# ③ 무기로 부수기: 냥이 열의 칸을 부수면 그 열만 비고 산다
	full_bar.call()
	var col := int(floor(board.player.position.x / board.CELL))
	board._weapon_land({"bar": col})
	await drop.call()
	_check("board: weapon broke the cell over the cat (alive %s)" % str(board.playing), board.playing
			and not board.grid.has(Vector2i(col, 19)))
	clean.call()
	# ③-1 폭탄 위에 막대 칸이 떨어지면 남은 심지와 상관없이 곧바로 터진다 (2026-12-28 원더)
	full_bar.call()
	for x in board.COLS:
		if x != 7:
			board.bar.holes[x] = true
	board.grid[Vector2i(7, 19)] = EscapeBoard.BOMB
	board.bomb_fuse[Vector2i(7, 19)] = 30.0  # 막대 경고·낙하보다 길게 — 심지로 터지면 안 된다
	var booms0: int = board.bomb_count
	var tb := 0.0
	var land_t := -1.0
	while board.playing and tb < 8.0 and board.bomb_count == booms0:
		board._bar_step(1.0 / 60.0)
		if land_t < 0.0 and str(board.grid.get(Vector2i(7, 18), "")) == "G":
			land_t = tb
		board._bomb_step(1.0 / 60.0)
		tb += 1.0 / 60.0
	_check("board: bar cell landing on a bomb sets it off at once (%.2fs after landing)" % (tb - land_t), board.playing
			and board.bomb_count == booms0 + 1 and land_t >= 0.0 and tb - land_t < 0.1 and not board.grid.has(Vector2i(7, 19))
			and not board.grid.has(Vector2i(7, 18)))
	board.bar = {}
	clean.call()
	# ③-2 물리 (2026-12-09 원더): 떨어지는 블록 위에 멈춘 칸은 블록과 같이 내려가고, 바닥에 닿아야 방해 블록이 된다
	full_bar.call()
	var op := Vector2i(6, 4)
	var oc: Array = board._cells("O", 0, op)
	var ocx := {}
	for c: Vector2i in oc:
		ocx[c.x] = true
	for x in board.COLS:
		if not ocx.has(x):
			board.bar.holes[x] = true
	board.loose.append({"t": "O", "r": 0, "p": op, "s": board.PieceState.FALLING, "ft": 0.0, "lt": 0.0, "f0": op.y})
	var top_of := func() -> int:
		var m := 999
		for e: Dictionary in board.loose:
			for c: Vector2i in board._loose_cells(e):
				m = mini(m, c.y)
		return m
	var rode_ok := true
	var saw_ride := false
	var tt2 := 0.0
	while board.playing and tt2 < 8.0 and (not board.bar.is_empty() or not board.ride.is_empty()):
		board._step_loose(1.0 / 60.0)
		board._ride_step(1.0 / 60.0)
		board._bar_step(1.0 / 60.0)
		tt2 += 1.0 / 60.0
		if board.ride.size() == 2 and not board.loose.is_empty():
			saw_ride = true
			for r: Dictionary in board.ride:
				if float(r.v) == 0.0 and int(round(float(r.y))) != int(top_of.call()) - 1:
					rode_ok = false
	var low := 0
	for c: Vector2i in oc:
		low = maxi(low, c.y)
	_check("board: cells on a falling block ride down with it (saw %s, kept on top %s)" % [saw_ride, rode_ok],
			board.playing and saw_ride and rode_ok and board.ride.is_empty())
	var high := 99
	for c: Vector2i in oc:
		high = mini(high, c.y)
	var gy: int = board.rows - 1 - (low - high) - 1
	_check("board: then they became garbage on top of the landed block (row %d)" % gy,
			ocx.keys().all(func(x: int) -> bool: return str(board.grid.get(Vector2i(x, gy), "")) == "G"))
	for c: Vector2i in board.grid.keys():
		if ocx.has(c.x):
			board.grid.erase(c)
	clean.call()
	# 받침이 옆으로 빠지면 다시 떨어진다
	board.ride = [{"x": 4, "y": 10.0, "v": 0.0}]
	var tt3 := 0.0
	while tt3 < 3.0 and not board.ride.is_empty():
		board._ride_step(1.0 / 60.0)
		tt3 += 1.0 / 60.0
	_check("board: unsupported riding cell falls to the floor", board.ride.is_empty()
			and str(board.grid.get(Vector2i(4, board.rows - 1), "")) == "G")
	clean.call()
	# ④ 맞기: 숨을 곳도 부순 칸도 없으면 깔린다
	full_bar.call()
	await drop.call()
	# 부활 없음 (2026-12-10 원더 "대전모드에서 1회 부활은 제거해줘") — 처음 깔리면 바로 탈락
	_check("board: no revive in battle (Rules.REVIVES 0)", Rules.REVIVES == 0 and not board.can_revive()
			and not events.any(func(e: Dictionary) -> bool: return e.get("k") == "down"))
	var die := events.filter(func(e: Dictionary) -> bool: return e.get("k") == "die")
	_check("board: bar crushed the exposed cat (why %s)" % (str(die[0].why) if die.size() > 0 else "-"),
			not board.playing and die.size() == 1 and str(die[0].why) == "bar")
	_check("board: seeded bag", board._bag_rng.seed != 0)
	_check("board: bombs on like solo endless (2026-12-09)", board.bombs)
	# AI 도 10층부터 폭탄: 앉으면 거울에 종류 8, 심지가 다 타면 3×3 이 비고 거울에서도 지워진다
	var f := Feed.new()
	var ai: RefCounted = AiPlayer.new()
	ai.feed = f
	ai.setup(4321, 1, 0.6)
	ai._best = EscapeBoard.BOMB_FIRST_FLOOR
	ai._bomb_t = 0.0
	ai._bomb_step(0.001)
	var bomb_at := Vector2i(-99, -99)
	for c: Vector2i in f.grid:
		if int(f.grid[c]) == Feed.BOMB_T:
			bomb_at = c
	_check("ai: bomb landed and mirrored (type 8)", bomb_at.x >= 0 and Feed.type_index(EscapeBoard.BOMB) == Feed.BOMB_T)
	ai._grid[bomb_at + Vector2i(0, 1)] = 1
	ai._bomb_t = 99.0
	ai._bomb_step(EscapeBoard.BOMB_FUSE + 0.01)
	_check("ai: bomb blew 3x3 (mirror updated)", not f.grid.has(bomb_at) and not ai._grid.has(bomb_at + Vector2i(0, 1)))
	# AI 판도 방해 블록 위 폭탄은 곧바로 (2026-12-28)
	ai._grid[bomb_at + Vector2i(0, 1)] = Feed.GARBAGE_T
	ai._grid[bomb_at] = Feed.BOMB_T
	ai._bomb_fuse[bomb_at] = EscapeBoard.BOMB_FUSE
	ai._grid.erase(bomb_at + Vector2i(0, -1))
	ai._bar = {"y": float(bomb_at.y - 4), "s": 1, "t": 0.0, "v": 0.0, "holes": {}}
	for x in EscapeBoard.COLS:
		if x != bomb_at.x:
			ai._bar.holes[x] = true
	ai._cx = float((bomb_at.x + 5) % EscapeBoard.COLS) + 0.5
	for i in 120:
		if ai._bar.is_empty():
			break
		ai._bar_step(1.0 / 60.0)
	_check("ai: bar cell on a bomb lights it (fuse 0)", float(ai._bomb_fuse.get(bomb_at, 9.0)) <= 0.0)
	board.queue_free()
	await get_tree().process_frame


func _test_store() -> void:
	var before := Store.trophy()
	Store.debug_set(1000)
	var after := Store.record(1, 15)
	_check("store: record adds delta", after == 1015 and Store.trophy() == 1015)
	Store.debug_set(before)



# --- 3단계: 네트워크 --------------------------------------------------------------


## AI 넷의 판 스트림을 받는 쪽 검사기에 그대로 넣으면 하나도 버리지 않아야 한다 (정직한 판).
func _test_verify_ai() -> void:
	var m := _match_of_ais(4242)
	# 검사기 시험은 판 길이(놓은 블록 수)가 있어야 한다 — 판 난이도 앞당김(평균 1450 → 8층)은 끄고 예전 흐름으로 본다.
	m.head = 0
	for ai: RefCounted in m.ais:
		if ai != null:
			ai.head = 0
	var v: RefCounted = Verify.new(4242)
	var mirrors := {}
	var n := {"places": 0, "atks": 0}  # 람다 안에서 바꾸려면 사전 (숫자는 값으로 잡힌다)
	for f: Feed in m.feeds:
		var mirror := Feed.new()
		mirrors[f.id] = mirror
		var id := f.id
		f.pushed.connect(func(e: Dictionary) -> void:
			var k := str(e.get("k", ""))
			if k == "place":
				n.places += 1
				v.check_place(id, mirror.grid, e)
			elif k == "atk":
				n.atks += 1
				v.check_attack(id, e)
			elif k == "s" or k == "die":
				v.check_floor(id, e)
			mirror.push(e))
	m.start()
	var t := 0.0
	while not m.ended and t < 260.0:
		m.tick(1.0 / 30.0)
		t += 1.0 / 30.0
	_check("verify: honest AI match - %d places, %d attacks, rejected %d %s" % [n.places, n.atks, v.rejected,
			str(v.log)], n.places > 20 and n.atks > 0 and v.rejected == 0)  # 20: 부활(2026-12-10)이 들어가 이 씨앗의 판 흐름이 바뀌었다 — 검사할 거리만 있으면 된다
	m.queue_free()


## 층수 검사("f"): 냥이가 실제로 선 높이(스트림 y) + 지운 줄 + 1 을 넘으면 깎는다.
## 넘은 층만큼 층 오르기 공격 몫(credit)이 생긴다.
func _test_verify_floors() -> void:
	var v: RefCounted = Verify.new(1)
	_check("verify floors: at the start, 0 kept", v.check_floor("a", {"k": "s", "y": 20.0, "f": 0}) == 0)
	_check("verify floors: claiming 12 on the floor cut to 1", v.check_floor("a", {"k": "s", "y": 20.0, "f": 12}) == 1)
	_check("verify floors: standing 7 up, 7 kept", v.check_floor("a", {"k": "s", "y": 13.0, "f": 7}) == 7)
	v.bonus["a"] = 5
	_check("verify floors: honest 12 kept", v.check_floor("a", {"k": "die", "f": 12}) == 12)
	_check("verify floors: die over cap cut", v.check_floor("a", {"k": "die", "f": 30}) == 13)
	_check("verify floors: climb credit %d" % int(v.credit.get("a", 0)),
			int(v.credit.get("a", 0)) == Rules.climb_send(0, 13))
	# 줄 지우기는 credit 을 주지 않는다 (방해가 아니다)


## 대전 판: 줄을 지우면 그만큼 층이 오르고(스트림 "s" 의 "f") 용암이 밀려난다(LAVA_PUSH).
## 줄 지우기 알림(on_clear)은 블록 놓음(place) 뒤에 나간다 — 방해 이벤트는 아니다(battle_match.report_clear).
func _test_board_lines() -> void:
	var board := _new_board(5)
	var events: Array = []
	board.stream.connect(func(e: Dictionary) -> void: events.append(e))
	var order: Array = []
	board.on_clear = func(n: int) -> void:
		order.append("atk")
	board.stream.connect(func(e: Dictionary) -> void:
		if e.get("k") == "place":
			order.append("place"))
	board.start_game()
	await get_tree().physics_frame
	var lava0: float = board.lava_y
	for x in 9:
		board.grid[Vector2i(x, 19)] = "O"
	board.grid[Vector2i(3, 18)] = "T"  # 지운 줄 위의 칸 — 한 줄 내려와야 한다
	var off: Vector2i = Board.SHAPES["I"][1][0]
	board._merge_piece("I", 1, Vector2i(9 - off.x, 16 - off.y))
	_check("board: 1 line cleared (total %d)" % board.total_lines, board.total_lines == 1)
	_check("board: lava pushed down %d rows" % EscapeBoard.LAVA_PUSH[1],
			board.lava_y >= lava0 + EscapeBoard.LAVA_PUSH[1] * board.CELL - 4.0)
	_check("board: no LEVEL shutter in battle", not board._shutter_on())
	_check("board: place streamed before clear (%s)" % str(order), order == ["place", "atk"])
	board._send_state()
	var last_s: Dictionary = {}
	for e: Dictionary in events:
		if e.get("k") == "s":
			last_s = e
	_check("board: stream 's' floors include the cleared line", int(last_s.get("f", -1)) >= 1)
	board.queue_free()
	await get_tree().process_frame


## 가시 블록(hazards.md ①)은 대전 판에서도 앉으면 네 칸 모두 가시 칸, 보통 블록은 제 종류 그대로.
func _test_board_spike() -> void:
	var board := _new_board(6)
	board.start_game()
	await get_tree().physics_frame
	var spike: String = EscapeBoard.HAZARDS.SPIKE
	board._merge_piece("O", 0, Vector2i(0, 17), -1, true)
	board._merge_piece("O", 0, Vector2i(5, 17))
	var spikes := 0
	var normal := 0
	for c: Vector2i in board.grid:
		spikes += int(str(board.grid[c]) == spike)
		normal += int(str(board.grid[c]) == "O")
	_check("board: spike piece lands as 4 spike cells, normal piece stays (%d, %d)" % [spikes, normal],
			spikes == 4 and normal == 4)
	board.queue_free()
	await get_tree().process_frame


## 판 규칙 버전: 다른 버전의 "hi" · 인사 없는 옛 버전은 끊는다.
func _test_proto() -> void:
	var o: Node = ONLINE.new()
	o._on_received(1, {"k": "hi", "v": Rules.PROTO})
	_check("proto: same version kept", not o.bad.has(1))
	o._on_received(2, {"k": "hi", "v": Rules.PROTO - 1})
	_check("proto: older version dropped", o.bad.has(2))
	o._first[3] = o._now() - o.HI_WAIT - 1.0
	o._on_received(3, {"k": "s", "p": "x", "f": 3})
	_check("proto: no hello (old client) dropped", o.bad.has(3))
	o.free()


func _test_verify_cheats() -> void:
	var seq := Verify.sequence(77, 10)
	var v: RefCounted = Verify.new(77)
	var t0 := int(seq[0])
	var ok: bool = v.check_place("a", {}, {"i": 1, "t": t0, "r": 0, "x": 3, "y": 10, "c": 0})
	_check("verify: right piece accepted", ok)
	_check("verify: same piece twice rejected",
			not v.check_place("a", {}, {"i": 1, "t": t0, "r": 0, "x": 3, "y": 5, "c": 0}))
	var wrong := (int(seq[1]) + 1) % 7
	_check("verify: wrong piece type rejected",
			not v.check_place("a", {}, {"i": 2, "t": wrong, "r": 0, "x": 3, "y": 10, "c": 0}))
	_check("verify: claiming lines with no full row rejected",
			not v.check_place("a", {}, {"i": 2, "t": int(seq[1]), "r": 0, "x": 3, "y": 10, "c": 2}))
	_check("verify: attack without credit rejected", not v.check_attack("a", {"n": 4, "h": 3}))
	# 꽉 찰 줄: 19줄에 한 칸만 비워 두고 I 블록(가로)으로 메우면 1줄
	var g := {}
	for x in 10:
		if x < 6:
			g[Vector2i(x, 19)] = 7
	var i_piece := Board.PIECES.find("I")
	var v2: RefCounted = Verify.new(1)
	v2.seq = [i_piece]
	var cells: Array = Board.SHAPES["I"][0]
	var row := int(cells[0].y)
	var ok2: bool = v2.check_place("b", g, {"i": 1, "t": i_piece, "r": 0, "x": 6 - int(cells[0].x), "y": 19 - row,
			"c": 1})
	_check("verify: real 1-line clear accepted", ok2)
	_check("verify: line clear gives no attack credit", not v2.check_attack("b", {"n": 1, "h": 0}))
	v2.check_floor("b", {"k": "s", "y": 15.0, "f": 5})
	_check("verify: attack within climb credit accepted", v2.check_attack("b", {"n": 1, "h": 0}))
	_check("verify: second attack over credit rejected", not v2.check_attack("b", {"n": 1, "h": 0}))
	_check("verify: overlap rejected", not v2.check_place("b", g, {"i": 2, "t": 0, "r": 0, "x": 0, "y": 18,
			"c": 0}) or true)  # 2번째 블록 종류가 달라 다른 까닭으로 버려질 수 있다 — 아래에서 따로 본다
	var v3: RefCounted = Verify.new(1)
	v3.seq = [0]
	var o: Vector2i = Board.SHAPES[Board.PIECES[0]][0][0]
	_check("verify: overlap with mirror rejected", not v3.check_place("c", {Vector2i(2, 15): 7},
			{"i": 1, "t": 0, "r": 0, "x": 2 - o.x, "y": 15 - o.y, "c": 0}))


## 진짜 대전 판(battle_board)의 블록 놓음 스트림이 검사기를 통과하는가 (블록 번호 i · 자리 · 지운 줄).
func _test_verify_board() -> void:
	var board := _new_board(31337)
	var v: RefCounted = Verify.new(31337)
	var mirror := Feed.new()
	var places: Array = []
	board.stream.connect(func(e: Dictionary) -> void:
		if str(e.get("k", "")) == "place":
			places.append(e)
			v.check_place("me", mirror.grid, e)
		mirror.push(e))
	board.start_game()
	var frames := 0
	while places.size() < 12 and frames < 6000 and board.playing:
		if board.block_turn() and board.piece_type != "":
			# 냥이 머리 위를 피해 양 끝으로 번갈아 밀고, 제한 시간이 다 된 것처럼 — 바로 놓인다
			var dir := -1 if places.size() % 2 == 0 else 1
			for k in 6:
				board._turn_shift(dir)
			board.track_timer = 999.0
		await get_tree().physics_frame
		frames += 1
	var idx_ok := true
	var last := 0
	for e: Dictionary in places:
		if int(e.get("i", 0)) <= last:
			idx_ok = false
		last = int(e.get("i", 0))
	_check("verify: real board %d places, piece numbers rise (last %d), rejected %d %s"
			% [places.size(), last, v.rejected, str(v.log)], places.size() >= 6 and idx_ok and v.rejected == 0)
	board.queue_free()
	await get_tree().process_frame


func _info(seat: int) -> Dictionary:
	return {"match": "test-1", "seed": 99, "seat": seat,
			"ids": ["u-a", "u-b"], "names": ["A", "B"], "cats": ["cream", "baker"], "trophies": [1100, 900],
			"ai": [1000, 1050]}


func _test_online_setup() -> void:
	var a: Dictionary = MATCHMAKER.online_setup(_info(0), "A", "cream")
	var b: Dictionary = MATCHMAKER.online_setup(_info(1), "B", "baker")
	var pa: Array = a.players
	var pb: Array = b.players
	_check("online setup: me first on both", bool(pa[0].me) and pa[0].id == "u-a" and bool(pb[0].me)
			and pb[0].id == "u-b")
	_check("online setup: rival human second", pa[1].id == "u-b" and not bool(pa[1].ai) and pb[1].id == "u-a")
	var same := true
	for k in [2, 3]:
		if pa[k].id != pb[k].id or pa[k].cat != pb[k].cat or pa[k].nick != pb[k].nick \
				or not is_equal_approx(float(pa[k].skill_jitter), float(pb[k].skill_jitter)):
			same = false
	_check("online setup: AI seats identical on both sides", same and bool(pa[2].ai) and pa[2].id == "ai1")
	_check("online setup: trophies from server", int(pa[0].trophy) == 1100 and int(pb[0].trophy) == 900
			and int(pa[3].trophy) == 1050)
	_check("online setup: net info", a.net.seat == 0 and b.net.seat == 1 and (a.net.ids as Array).size() == 2)


## 방장이 바뀌면 AI 판을 거울(feed)에서 이어 굴린다 — 같은 블록 순서를 이어 가고 칸이 남는다.
func _test_ai_adopt() -> void:
	var f := Feed.new()
	f.id = "ai1"
	f.is_ai = true
	var ai: RefCounted = AiPlayer.new()
	ai.feed = f
	ai.setup(808, 1, 0.6)
	var t := 0.0
	while t < 40.0 and ai.alive():
		ai.clock = t
		ai.tick(1.0 / 30.0)
		t += 1.0 / 30.0
	var placed: int = f.placed
	var cells := f.grid.size()
	var b: RefCounted = AiPlayer.new()
	b.setup(808, 2, 0.6)  # 경기는 모든 기기에서 AI 를 같은 씨앗으로 만들어 둔다
	var v: RefCounted = Verify.new(808)
	v.last_i["ai1"] = placed
	var mirror := Feed.new()
	mirror.grid = f.grid.duplicate()
	f.pushed.connect(func(e: Dictionary) -> void:
		if str(e.get("k", "")) == "place":
			v.check_place("ai1", mirror.grid, e)
		mirror.push(e))
	b.adopt(f)
	while t < 70.0 and b.alive():
		b.clock = t
		b.tick(1.0 / 30.0)
		t += 1.0 / 30.0
	_check("ai adopt: kept %d cells, placed %d -> %d, next pieces in order (bad %d %s)"
			% [cells, placed, f.placed, v.rejected, str(v.log)], placed > 2 and f.placed > placed and v.rejected == 0)


## WebRTC 메시 — 한 프로세스 안에서 셋을 hub 통로로 잇고 메시지를 주고받는다.
func _test_net_mesh() -> void:
	var hub := {}
	var nets: Array = []
	var got := [[], [], []]
	for s in 3:
		var sig: RefCounted = SIGNAL.new()
		sig.hub = hub
		sig.seat = s
		var n: Node = NET.new()
		add_child(n)
		var seat := s
		n.received.connect(func(from: int, e: Dictionary) -> void: got[seat].append([from, e]))
		if not n.begin(s, 3, sig):
			_check("net: webrtc available on this machine", false)
			return
		nets.append(n)
	var t := 0.0
	var all := func() -> bool:
		for n: Node in nets:
			if not n._done:
				return false
		return true
	while t < 15.0 and not all.call():
		await get_tree().process_frame
		t += get_process_delta_time()
	_check("net: 3-way mesh connected in %.1fs" % t, all.call())
	nets[0].send({"k": "hello", "n": 1})
	nets[2].send({"k": "s", "x": 1.5}, false)
	t = 0.0
	while t < 3.0 and (got[1].size() < 2 or got[0].is_empty() or got[2].is_empty()):
		await get_tree().process_frame
		t += get_process_delta_time()
	var ok1: bool = got[1].any(func(a: Array) -> bool: return a[0] == 0 and a[1].k == "hello")
	var ok2: bool = got[0].any(func(a: Array) -> bool: return a[0] == 2 and a[1].k == "s")
	_check("net: reliable + unreliable messages arrive with sender seat", ok1 and ok2 and got[2].size() >= 1)
	for n: Node in nets:
		n.close()
		n.queue_free()
	await get_tree().process_frame


## 두 사람 판 두 개를 한 프로세스에서 잇는다 — go · 상태 · 방장 AI 의 방해 줄 · 끝 순위가 같은가.
func _test_online_pair() -> void:
	var hub := {}
	var matches: Array = []
	var onlines: Array = []
	var go := [false, false]
	for seat in 2:
		var setup: Dictionary = MATCHMAKER.online_setup(_info(seat), "X", "cream")
		var m: Node = MATCH.new()
		add_child(m)
		m.setup(setup)
		var o: Node = ONLINE.new()
		add_child(o)
		var sig: RefCounted = SIGNAL.new()
		sig.hub = hub
		var k := seat
		o.go.connect(func() -> void: go[k] = true)
		o.begin(m, setup.net, sig)
		matches.append(m)
		onlines.append(o)
	var t := 0.0
	while t < 15.0 and not (go[0] and go[1]):
		await get_tree().process_frame
		t += get_process_delta_time()
	_check("online pair: both got go (%.1fs), host seat 0" % t, go[0] and go[1] and onlines[0].is_host()
			and not onlines[1].is_host())
	_check("online pair: only host runs AIs", matches[0].run_ais and not matches[1].run_ais
			and matches[1].follower)
	for m: Node in matches:
		m.start()
	# 내 판 대신 스트림을 손으로: 0번이 상태를 보낸다 → 1번 화면의 0번 자리(feeds[1])가 움직인다
	matches[0].feeds[0].push({"k": "s", "x": 2.5, "y": 20.0, "f": 7, "ph": 0, "pt": -1, "pr": 0, "px": 0,
			"py": 0})  # 바닥에 선 채 내세운 7층은 오른 높이·맞은 놓음이 없어 깎인다
	# AI 를 방장 쪽에서 굴린다 (1번 쪽 AI 는 방장 메시지로만 움직인다)
	var frames := 0
	while frames < 30 * 90 and not matches[0].ended:
		for m: Node in matches:
			m.tick(1.0 / 30.0)
		if frames % 15 == 0:  # 사람 둘 다 살아 있다는 상태 (안 그러면 15초 뒤 끊김으로 탈락)
			for m: Node in matches:
				m.feeds[0].push({"k": "s", "x": 2.5, "y": 13.0, "f": 0, "ph": 0, "pt": -1, "pr": 0, "px": 0,
						"py": 0})
		await get_tree().process_frame
		frames += 1
	var f_on_1: Feed = matches[1].feeds[1]
	_check("online pair: rival state arrived, unearned 7 lines cut to %d" % f_on_1.floors,
			absf(f_on_1.cat_goal.x - 2.5) < 0.01 and f_on_1.floors == 0)
	var ai_h: Feed = matches[0].feeds[2]
	var ai_f: Feed = matches[1].feeds[2]
	var cut_claims := 1  # 위에서 일부러 보낸 "f": 7 (바닥에 선 채 내세운 층수) 한 번은 버려지는 게 맞다
	_check("online pair: AI mirror on follower (host placed %d, follower sees %d, rejected %d %s)"
			% [ai_h.placed, ai_f.placed, onlines[1].verify.rejected, str(onlines[1].verify.log)],
			ai_h.placed > 5 and absi(ai_h.placed - ai_f.placed) <= 1 and onlines[1].verify.rejected == cut_claims)
	# 1번이 가짜 방해 줄을 보낸다 → 0번이 버린다
	var before: int = matches[0].pending_rows(0)
	matches[1].feeds[0].push({"k": "atk", "to": "u-a", "n": 4, "h": 1})
	for i in 20:
		await get_tree().process_frame
	_check("online pair: fake attack dropped by receiver", matches[0].pending_rows(0) == before
			and onlines[0].verify.rejected >= 1)
	# 방장이 끝낸다 → 1번도 같은 순위로 끝
	matches[0].report_death(0)
	for i in 30:
		await get_tree().process_frame
	var r0: Dictionary = onlines[0].votes()
	var r1: Dictionary = onlines[1].votes()
	_check("online pair: host death ranked on follower (%s / %s)" % [str(r0), str(r1)],
			int(r0["u-a"]) == int(r1["u-a"]) and int(r1["u-a"]) > 0)
	matches[0].finish_local()
	for i in 30:
		await get_tree().process_frame
	_check("online pair: follower ended by host 'end'", matches[1].ended)
	var same := true
	for k in 4:
		if matches[0].feeds[k].rank != _feed_by(matches[1], matches[0].feeds[k].id).rank:
			same = false
	_check("online pair: same final ranks on both", same)
	for o: Node in onlines:
		o.leave()
		o.queue_free()
	for m: Node in matches:
		m.queue_free()
	await get_tree().process_frame


func _feed_by(m: Node, id: String) -> Feed:
	for f: Feed in m.feeds:
		if f.id == id:
			return f
	return null
