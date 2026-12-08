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
	_check("%s: block turn" % tag, board.block_turn())
	var rot: Control = t.get_node("RotateButton")
	var drop: Control = t.get_node("DropButton")
	var pad: Control = t.get_node("MovePad")
	_check("%s: block turn - no rotate button" % tag, not rot.visible and not rot.is_processing_input())
	_check("%s: block turn - no drop button" % tag, not drop.visible and not drop.is_processing_input())
	_check("%s: pad shown" % tag, pad.visible)
	# NEXT 에 보이던 방향 그대로 나온다
	var want_t: String = board.next_type
	var want_r: int = board.next_rot
	# 낙하 키·회전 키는 아무 일도 하지 않는다
	var r0: int = board.piece_rot
	await _tap("rotate_cw")
	await _tap("rotate_ccw")
	_check("%s: rotate keys do nothing (%d -> %d)" % [tag, r0, board.piece_rot], board.piece_rot == r0)
	await _tap("soft_drop")
	_check("%s: drop key does not place" % tag, board.block_turn())
	# 블록 차례는 제한 시간으로 끝난다
	var lim: float = board.turn_time()
	var t0 := Time.get_ticks_msec()
	while board.block_turn() and (Time.get_ticks_msec() - t0) / 1000.0 < lim + 2.0:
		await get_tree().process_frame
	var took := (Time.get_ticks_msec() - t0) / 1000.0
	_check("%s: block turn ends on the timer (%.1f s, limit %.1f)" % [tag, took, lim], not board.block_turn())
	await _frames(3)
	_check("%s: cat turn - no drop button" % tag, not drop.visible and not rot.visible)
	# 다음 블록 = 아까 NEXT
	t0 = Time.get_ticks_msec()
	while not board.block_turn() and board.playing and (Time.get_ticks_msec() - t0) < 15000:
		await get_tree().process_frame
	if board.playing and board.block_turn():
		_check("%s: next piece came as previewed (%s r%d -> %s r%d)" % [tag, want_t, want_r, board.piece_type, board.piece_rot],
				board.piece_type == want_t and (board.piece_rot == want_r or want_t == "O"))
	# 무작위 회전: 여러 번 뽑으면 네 방향이 다 나온다
	var seen := {}
	for i in 200:
		var r: int = board._roll_rot("T")
		seen[r] = true
	_check("%s: random rotation covers 4 ways (%s)" % [tag, str(seen.keys())], seen.size() == 4)
	_check("%s: O stays 0" % tag, board._roll_rot("O") == 0)
	inst.queue_free()
	await _frames(3)
	for a: String in ["move_left", "move_right", "jump", "rotate_cw", "rotate_ccw", "soft_drop"]:
		Input.action_release(a)


func _test_editor_nodes() -> void:
	_check("editor: pad + jump only (%s)" % str(TouchLayout.nodes()),
			TouchLayout.nodes() == ["MovePad", "JumpButton"])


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
				if int(ai.get("_goal_rot")) != int(ai.get("_prot")):
					bad += 1
	_check("ai: keeps the spawn rotation (%d / %d bad)" % [bad, checked], checked > 0 and bad == 0)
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
