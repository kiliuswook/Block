extends "res://tests/mobile_shots.gd"
## 서바이벌 대기룸 (2026-12-13, docs/systems/coop.md 6.6절) — 서버 대신 가짜 방으로 화면을 찍고 흐름을 본다.
## 실행(저장 격리 권장): godot --path . res://tests/room_shots.tscn -- --sizes=1080x1920,1080x2400 [--audit]
## → .tmp_shots/room/<화면>@<크기>.png, 끝에 ROOM TESTS PASSED / FAILED

const MATCHING := preload("res://mobile/battle/matching_overlay.gd")
const C := "res://mobile/coop/coop_main.tscn"

var _fails := 0


class FakeRoom:
	extends RefCounted
	var views: Array = []  # enter 가 첫 장, poll 이 다음 장 (마지막 장에서 멈춘다)
	var at := 0
	var left := 0
	func enter() -> Dictionary:
		at = 0
		return views[0]
	func poll() -> Dictionary:
		at = mini(at + 1, views.size() - 1)
		return views[at]
	func leave() -> void:
		left += 1


func _ready() -> void:
	_out = OUT + "/room"
	super()
	

static func _m(seat: int, name: String, cat: String, tr: int, in_game := false) -> Dictionary:
	return {"seat": seat, "id": "u%d" % seat, "name": name, "cat": cat, "trophy": tr, "in_game": in_game}


func _view(state: String, members: Array, extra := {}) -> Dictionary:
	var v := {"room": "room-1", "state": state, "seat": 0, "games": 0, "fill_in": 7.4, "start_in": null,
			"seed": null, "ai": [], "members": members}
	v.merge(extra, true)
	return v


func _me() -> Dictionary:
	return _m(0, GameState.nickname, GameState.selected_cat, 1180)


func _open(i: Node, views: Array) -> Node:
	i._dismiss_splash()
	i._lobby_goto(i.TAB_BATTLE, false)
	var o: Control = MATCHING.new()
	o.name = "Matching"
	o.room_ok = 1
	o.coop = true
	o.go_scene = false
	i._matching = o
	i.get_node("UI").add_child(o)
	var f := FakeRoom.new()
	f.views = views
	o.room.fake = f
	o.open()
	return o


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _run_all() -> void:
	var two := [_me(), _m(2, "Mango", "baker", 1240)]
	await _shot(T, "room_open", func(i: Node) -> void:
		_open(i, [_view("open", two)]))
	await _shot(T, "room_count_bots", func(i: Node) -> void:
		_open(i, [_view("count", two, {"start_in": 3.6, "seed": 4242, "ai": [1150, 1210]})]))
	await _shot(T, "room_count_full", func(i: Node) -> void:
		_open(i, [_view("count", [_me(), _m(1, "Mango", "baker", 1240), _m(2, "Kiwi", "pirate", 990),
				_m(3, "Toto", "space", 1320)], {"start_in": 4.2})]))
	await _shot(T, "room_wait_game", func(i: Node) -> void:
		_open(i, [_view("play", [_me(), _m(1, "Mango", "baker", 1240, true), _m(3, "Toto", "space", 1320, true)])]))
	# 결과창 — [대기룸으로 (n)]
	await _shot(C, "room_result", func(i: Node) -> void:
		await get_tree().process_frame
		i._count = 0.0
		i.board.is_paused = true
		i.board.playing = false
		i.coop.visible = false
		i.peaks = [23, 31, 18, 12]
		i.cat_downs = [1, 0, 2, 2]
		i.board.out_place = {2: 3, 3: 4}
		var bc := GameState.battle_cat()
		i.result.size = i.get_viewport_rect().size
		i.result.open(i.result_rows(), 2, 1180, 6, {"cat": bc, "n": 1, "grade_up": false,
				"grade": GameState.cat_grade(bc), "week_cards": 9},
				{"gold": 40, "xp": 45, "levels": [], "level_gold": 0},
				{"coop": true, "floors": 31, "record": true, "again": "COOP_ROOM_BACK", "auto_again": 15.0})
		i.result.skip()
		i.result._auto = 11.4, 30)
	if _tag == "1080x1920" or _only.is_empty():
		await _flow()


## 흐름: 들어감(open) → 10초 지나 AI 로 채움(count) → 판 시작(play + game) → matched 에 방 id · 사람 2 + AI 2
func _flow() -> void:
	print("ROOM FLOW")
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await get_tree().process_frame
	var two := [_me(), _m(2, "Mango", "baker", 1240)]
	var game := {"match": "m-1", "seed": 4242, "seat": 0, "ids": ["u0", "u2"],
			"names": [GameState.nickname, "Mango"], "cats": [GameState.selected_cat, "baker"],
			"trophies": [1180, 1240], "ai": [1150, 1210]}
	var o: Node = _open(inst, [_view("open", two), _view("count", two, {"start_in": 1.0, "seed": 4242, "ai": [1150, 1210]}),
			_view("play", [_m(0, "", "", 1180, true), _m(2, "Mango", "baker", 1240, true)], {"game": game})])
	var got := {}
	o.room.matched.connect(func(s: Dictionary) -> void: got.merge(s))  # 람다는 값으로 잡는다 — 사전은 같은 것
	_check(o.room_mode, "서바이벌 + 서버 있음 → 대기룸")
	await get_tree().create_timer(0.2).timeout
	_check(o.room.state == "open" and o.room.member_at(2).get("name") == "Mango", "들어가면 open · 자리 2 에 Mango")
	await get_tree().create_timer(1.1).timeout
	_check(o.room.state == "count" and o.room.bots.size() == 2 and o.room.bots.has(1) and o.room.bots.has(3),
			"count — 빈자리 1·3 에 AI")
	var bot_nick := str(o.room.bots.get(1, {}).get("nick", ""))
	await get_tree().create_timer(1.1).timeout
	_check(not got.is_empty() and str(got.get("room", "")) == "room-1", "판 시작 → matched 에 방 id")
	var ps: Array = got.get("players", [])
	var ais := ps.filter(func(p: Dictionary) -> bool: return bool(p.ai))
	_check(ps.size() == 4 and ais.size() == 2, "판 = 사람 2 + AI 2")
	_check(ais.size() > 0 and str(ais[0].nick) == bot_nick, "대기룸에 보인 AI 이름 = 판의 AI 이름 (%s)" % bot_nick)
	_check(o._done >= 0.0, "대기 화면이 '모두 모였어요'")
	inst.queue_free()
	await get_tree().process_frame
	# 나가기 → 서버 leave
	inst = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await get_tree().process_frame
	o = _open(inst, [_view("open", two)])
	await get_tree().create_timer(0.3).timeout
	var f: RefCounted = o.room.fake
	o.close()
	_check(f.left == 1 and not o.room.active and not o.visible, "[나가기] → 방에서 나감")
	inst.queue_free()
	await get_tree().process_frame
	# 서버 실패 → AI 판으로
	inst = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await get_tree().process_frame
	o = _open(inst, [{}])
	await get_tree().create_timer(0.3).timeout
	_check(not o.room_mode and o.mm.fell_back and o.mm.searching, "방에 못 들어감 → 예전처럼 AI 판 (안내 줄)")
	inst.queue_free()
	await get_tree().process_frame
	print("ROOM TESTS PASSED" if _fails == 0 else "ROOM TESTS FAILED (%d)" % _fails)
