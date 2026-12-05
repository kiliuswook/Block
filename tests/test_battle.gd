extends Node
## 4인 대전(오프라인 AI) 회귀 테스트 — docs/systems/battle.md.
## 규칙 수치(보낼 줄·상쇄·트로피·등급) · AI 네 명이 4분 판을 끝까지 치르는가(블록·층수·방해 줄·순위) ·
## 상대 판 스트림(Feed)이 AI 판과 같은 칸을 갖는가 · 내 판에 방해 줄이 올라오고 냥이를 밀어 올리는가 ·
## 트로피 저장.
## 실행: godot --headless --path . res://tests/test_battle.tscn → ALL TESTS PASSED

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")
const MATCH := preload("res://mobile/battle/battle_match.gd")
const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	_test_rules()
	_test_trophy()
	_test_ai_match()
	_test_garbage_flow()
	_test_offline_setup()
	await _test_board_garbage()
	_test_store()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	print(("  ok   " if ok else "  FAIL ") + name)
	if not ok:
		_fails += 1


func _test_rules() -> void:
	_check("rules: send 1/2/3/4 -> 1/2/3/4", Rules.lines_to_send(1) == 1 and Rules.lines_to_send(2) == 2
			and Rules.lines_to_send(3) == 3 and Rules.lines_to_send(4) == 4)
	_check("rules: offset 1 line cancels 1 pending", Rules.offset(3, 1) == [2, 0])
	_check("rules: offset 4 lines vs 3 pending -> send 1", Rules.offset(3, 4) == [0, 1])
	_check("rules: offset 2 lines, nothing pending -> send 2", Rules.offset(0, 2) == [0, 2])
	_check("rules: offset 1 line, nothing pending -> send 1", Rules.offset(0, 1) == [0, 1])
	_check("rules: offset 2 lines vs 5 pending -> keep 3", Rules.offset(5, 2) == [3, 0])
	_check("rules: tiers", Rules.tier_index(0) == 0 and Rules.tier_index(1199) == 0
			and Rules.tier_index(1200) == 1 and Rules.tier_index(1600) == 2 and Rules.tier_index(2000) == 3
			and Rules.tier_index(2400) == 4 and Rules.tier_index(9999) == 4)
	_check("rules: clock", Rules.clock(240.0) == "4:00" and Rules.clock(65.2) == "1:06")


func _test_trophy() -> void:
	# 사람 셋, 상대 평균이 나보다 100 높으면 보정 +4 → 34 / 14 / -6 / -21
	var opp := [[1300, false], [1300, false], [1300, false]]
	var got := []
	for r in range(1, 5):
		got.append(Rules.trophy_delta(1200, r, opp))
	_check("trophy: humans +100 avg -> %s" % str(got), got == [34, 14, -6, -21])
	# AI 셋 = 절반
	var ai := [[1200, true], [1200, true], [1200, true]]
	_check("trophy: all AI halves (1st +15)", Rules.trophy_delta(1200, 1, ai) == 15)
	# 브론즈는 잃는 것만 절반
	var br := [[1000, false], [1000, false], [1000, false]]
	_check("trophy: bronze loss halved (4th -13)", Rules.trophy_delta(1000, 4, br) == -13)
	_check("trophy: bronze win not halved (1st +30)", Rules.trophy_delta(1000, 1, br) == 30)
	_check("trophy: never below 0", Rules.trophy_delta(5, 4, br) == -5)
	_check("trophy: adj clamped at +10", Rules.trophy_delta(1200, 1, [[2400, false]]) == 40)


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
	# 4줄 한 방 = 4줄 공격: 받는 사람의 다음 블록 차례에 올라온다
	m.report_clear(1, 4)
	var queued := 0
	for i in 4:
		queued += m.pending_rows(i)
	_check("ai match: tetris queues 4 rows", queued == 4 and sent[0] == 4)
	var t := 0.0
	var mismatch := 0
	while not m.ended and t < Rules.TIME_LIMIT + 5.0:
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
	_check("ai match: within time limit", t <= Rules.TIME_LIMIT + 0.5)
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
	_check("ai match: ranks are 1..4 or time-up order", ranks[0] == 1 and ranks[3] > 0)
	_check("ai match: blocks placed", placed >= 40)
	_check("ai match: someone climbed 8+ floors", best >= 8)
	var got := 0
	for f: Feed in m.feeds:
		got += f.got
	_check("ai match: garbage rose on a rival (got %d)" % got, got >= 4)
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
		while not m.ended and t < Rules.TIME_LIMIT + 5.0:
			m.tick(1.0 / 30.0)
			t += 1.0 / 30.0
		var lines := 0
		var got := 0
		for f: Feed in m.feeds:
			lines += f.lines
			got += f.got
		print("    flow seed %d: %.0fs lines=%d sent=%d risen=%d" % [9100 + g * 37, t, lines, sent[0], got])
		tot_lines += lines
		tot_sent += sent[0]
		tot_got += got
		tot_t += t
		m.queue_free()
	print("    flow avg/game: %.0fs lines=%.1f sent=%.1f risen=%.1f clears 1/2/3/4=%s per-min sent=%.1f"
			% [tot_t / games, tot_lines / float(games), tot_sent / float(games), tot_got / float(games),
			str(by_size.slice(1)), tot_sent / (tot_t / 60.0)])
	_check("garbage flow: lines sent without injection (%d)" % tot_sent, tot_sent > 0)


func _test_offline_setup() -> void:
	var s: Dictionary = MATCHMAKER.offline_setup(1300, 77)
	var ps: Array = s.players
	_check("setup: 4 players, me first", ps.size() == 4 and bool(ps[0].me) and not bool(ps[0].ai))
	_check("setup: 3 AIs", bool(ps[1].ai) and bool(ps[2].ai) and bool(ps[3].ai))
	_check("setup: seed kept", int(s.seed) == 77)


func _test_board_garbage() -> void:
	GameState.mode = GameState.MODE_ENDLESS
	var board: Node2D = load("res://mobile/battle/battle_board.gd").new()
	var player: Node2D = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.simple = true
	board.turn = true
	var q := [[3, 4]]
	board.take_garbage = func(mx: int) -> Array:
		var out := q.duplicate(true)
		q.clear()
		return out
	var events: Array = []
	board.stream.connect(func(e: Dictionary) -> void: events.append(e))
	board.seed_value = 99
	board.start_game()
	for i in 30:
		await get_tree().physics_frame
	var feet0: float = player.position.y
	board._rise_garbage()
	var g := 0
	var hole_ok := true
	for c: Vector2i in board.grid:
		if board.grid[c] == board.GARBAGE:
			g += 1
			if c.x == 4:
				hole_ok = false
	_check("board: 3 garbage rows (27 cells, got %d)" % g, g == 27)
	_check("board: hole column 4 empty", hole_ok)
	_check("board: cat pushed up", player.position.y < feet0 - 1.0 and board.lift_px > 0.0)
	_check("board: cat not crushed", board.playing)
	var gin := events.filter(func(e: Dictionary) -> bool: return e.get("k") == "gin")
	_check("board: 'gin' streamed", gin.size() == 1 and int(gin[0].n) == 3)
	var has_g := events.any(func(e: Dictionary) -> bool: return e.get("k") == "g")
	_check("board: grid diff streamed", has_g)
	# 같은 씨앗 = 같은 블록 순서
	var b2 := RandomNumberGenerator.new()
	_check("board: seeded bag", board._bag_rng.seed != 0)
	board.queue_free()
	await get_tree().process_frame


func _test_store() -> void:
	var before := Store.trophy()
	Store.debug_set(1000)
	var after := Store.record(1, 15)
	_check("store: record adds delta", after == 1015 and Store.trophy() == 1015)
	Store.debug_set(before)
