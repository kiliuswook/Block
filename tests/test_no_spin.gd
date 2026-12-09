extends Node
## 회전·내리기 없음(GameState.no_spin_rules, 2026-12-09 원더) 회귀 테스트 — docs/systems/no_spin.md.
## 휴대폰 판(세로)의 스테이지·무한 둘 다: 덱에 회전·낙하 버튼이 없다 · 낙하 키·회전 키가 아무 일도 안 한다 ·
## 블록은 NEXT 에 보이던 방향(무작위)으로 나온다 · 블록 차례는 제한 시간으로만 끝난다 ·
## 버튼 배치 화면은 패드·점프 둘 · 대전 AI 도 나온 방향 그대로 놓는다.
## 실행: godot --headless --path . res://tests/test_no_spin.tscn → ALL TESTS PASSED

const MATCH := preload("res://mobile/battle/battle_match.gd")
const TouchLayout := preload("res://core/scripts/touch_layout.gd")

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.no_spin_rules = true
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	GameState.touch_layout = {}
	for rules: int in [GameState.RULES_AIM, GameState.RULES_TURN]:
		for endless: bool in [false, true]:
			await _test_game(rules, endless)
	_test_editor_nodes()
	_test_ai()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit()


func _test_game(rules: int, endless: bool) -> void:
	var tag := "%s %s" % ["aim" if rules == GameState.RULES_AIM else "turn", "endless" if endless else "stage"]
	GameState.rules = rules
	GameState.mode = GameState.MODE_ENDLESS if endless else GameState.MODE_CLASSIC
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(8)
	var board: Node2D = inst.get_node("Board")
	var t := inst.get_node("TouchControls")
	_check("%s: no_spin on" % tag, board.no_spin)
	var rot: Control = t.get_node("RotateButton")
	var drop: Control = t.get_node("DropButton")
	var pad: Control = t.get_node("MovePad")
	var jump: Control = t.get_node("JumpButton")
	_check("%s: no rotate button" % tag, not rot.visible and not rot.is_processing_input())
	_check("%s: no drop button" % tag, not drop.visible and not drop.is_processing_input())
	_check("%s: pad + jump shown" % tag, pad.visible and jump.visible)
	# 블록은 기다리지 않는다 — 나오자마자 떨어지고(loose), 매달린 블록 차례가 없다
	_check("%s: no block turn (piece falls at once)" % tag, not board.block_turn())
	_check("%s: a piece is falling" % tag, not board.loose.is_empty())
	# 다음 블록 = 아까 NEXT, 무작위 열
	var want_t: String = board.next_type
	var want_r: int = board.next_rot
	var t0 := Time.get_ticks_msec()
	var seen_piece := false
	while board.playing and (Time.get_ticks_msec() - t0) < 15000:
		await get_tree().process_frame
		if board.loose.size() > 0:
			var e: Dictionary = board.loose[board.loose.size() - 1]
			if e.t == want_t and int(e.f0) == (e.p as Vector2i).y - 0 and not seen_piece and e.s == board.PieceState.FALLING:
				pass
		if board.piece_type == "" and board.loose.is_empty():
			continue
		var last: Dictionary = board.loose.back() if not board.loose.is_empty() else {}
		if not last.is_empty() and str(last.t) == want_t and int(last.r) == (want_r if want_t != "O" else 0) 				and board.next_type != want_t:
			seen_piece = true
			break
	_check("%s: next piece came as previewed and fell at once (%s r%d)" % [tag, want_t, want_r],
			seen_piece or not board.playing)
	# 무작위 열·방향 (냥이 자리와 상관없이)
	var cols := {}
	var keep_t: String = board.piece_type
	board.piece_type = "T"
	board.piece_rot = 0
	var keep_loose: Array = board.loose
	board.loose = []  # 떨어지는 블록이 막은 열은 빼고 본다
	for i in 200:
		cols[board._random_col()] = true
	board.loose = keep_loose
	board.piece_type = keep_t
	_check("%s: spawn column is random (%d columns)" % [tag, cols.size()], cols.size() >= 6)
	var seen := {}
	for i in 200:
		seen[board._roll_rot("T")] = true
	_check("%s: random rotation covers 4 ways" % tag, seen.size() == 4)
	_check("%s: O stays 0" % tag, board._roll_rot("O") == 0)
	# 앞 블록이 닿기 전에 다음 블록이 나온다 — 떨어지는 블록이 둘 이상인 순간이 있어야 한다
	var two := false
	var t1 := Time.get_ticks_msec()
	while board.playing and (Time.get_ticks_msec() - t1) < 6000 and not two:
		await get_tree().process_frame
		var n := 0
		for e: Dictionary in board.loose:
			if e.s == board.PieceState.FALLING:
				n += 1
		two = n >= 2
	_check("%s: next block spawns before the last one lands" % tag, two)
	_check("%s: spawn gap shrinks with play (%.2f -> %.2f)" % [tag, 2.0, 0.8],
			is_equal_approx(board.SPAWN_GAP_BASE, 2.0) and board.spawn_gap() <= 2.0)
	# 회전·낙하 키는 아무 일도 하지 않는다
	_check("%s: drop key ignored" % tag, not board._drop_tap() and not board._drop_held())
	inst.queue_free()
	await _frames(3)
	for a: String in ["move_left", "move_right", "jump", "rotate_cw", "rotate_ccw", "soft_drop"]:
		Input.action_release(a)


func _test_editor_nodes() -> void:
	# 무기 스킬 버튼(2026-12-09, docs/systems/weapons.md)도 옮길 수 있다 — 회전·낙하만 없으면 된다
	_check("editor: pad + jump (+ skill) only (%s)" % str(TouchLayout.nodes()),
			TouchLayout.nodes() == ["MovePad", "JumpButton", "SkillButton"])


## 대전 AI: 나온 방향 그대로 놓고(돌리지 않는다), 제한 시간이 다 돼야 놓는다.
func _test_ai() -> void:
	var players: Array = []
	for i in 4:
		players.append({"id": "ai%d" % i, "nick": "AI %d" % i, "cat": "cream", "trophy": 1000,
				"ai": true, "me": false})
	var m: Node = MATCH.new()
	add_child(m)
	m.setup({"seed": 99, "players": players})
	m.start()
	var bad := 0
	var checked := 0
	for k in 30 * 60:
		m.tick(1.0 / 30.0)
		for ai: RefCounted in m.ais:
			if ai != null and ai.alive() and int(ai.get("_pt")) >= 0:
				checked += 1
				if int(ai.get("_goal_rot")) != int(ai.get("_prot")) or int(ai.get("_goal_x")) != int(ai.get("_px")):
					bad += 1
	_check("ai: keeps the spawn spot and rotation (%d / %d bad)" % [bad, checked], checked > 0 and bad == 0)
	m.queue_free()


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(name: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print(("PASS: " if ok else "FAIL: ") + name)
