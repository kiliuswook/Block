extends "res://tests/mobile_shots.gd"
## 4인 대전 화면 캡처 — 로비 대전 탭 · 매칭 대기(찾는 중/다 참) · 대전 판(3·2·1 / 1분쯤 지난 판) ·
## 관전 · 결과창. docs/systems/battle.md.
## 실행(저장 격리 권장): godot --path . res://tests/battle_shots.tscn -- --sizes=1080x1920,1080x2400
## → .tmp_shots/battle/<화면>@<크기>.png

const B := "res://mobile/battle/battle_main.tscn"
const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")


func _ready() -> void:
	_out = OUT + "/battle"
	super()


func _battle_meta() -> void:
	var s: Dictionary = MATCHMAKER.offline_setup(1180, 20261205)
	Engine.set_meta("battle_setup", s)


## 3·2·1 을 건너뛰고 AI 판을 sec 초만큼 미리 돌린다 (내 판은 그대로 — 내 냥이는 출발 바닥).
func _skip_ahead(i: Node, sec: float) -> void:
	i._count = 0.0
	i.bhud.countdown = 0.0
	i.board.is_paused = false
	i.battle.start()
	var t := 0.0
	while t < sec:
		for k in range(1, i.battle.ais.size()):
			i.battle.ais[k].clock = t
			i.battle.ais[k].tick(1.0 / 30.0)
		i.battle.clock = t
		t += 1.0 / 30.0
	for f: RefCounted in i.battle.feeds:
		f.cat_pos = f.cat_goal


func _run_all() -> void:
	await _shot(T, "lobby_battle", func(i: Node) -> void:
		_week_cat(4, 7)
		i._dismiss_splash()
		i._lobby_goto(3, false)
		i._battle.refresh())
	await _shot(T, "battle_reward_info", func(i: Node) -> void:
		_week_cat(4, 7)
		i._dismiss_splash()
		i._lobby_goto(3, false)
		i._battle.refresh()
		i._battle.info_btn.pressed.emit())
	await _shot(T, "matching", func(i: Node) -> void:
		i._dismiss_splash()
		i._lobby_goto(3, false)
		i._open_matching()
		i._matching.go_scene = false, 70)
	await _shot(T, "matched", func(i: Node) -> void:
		i._dismiss_splash()
		i._lobby_goto(3, false)
		i._open_matching()
		i._matching.go_scene = false, 200)
	_battle_meta()
	await _shot(B, "battle_countdown", Callable(), 12)
	_battle_meta()
	await _shot(B, "battle", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 70.0)
		i.battle.pending[0].append([3, 6])
		i.battle.feeds[2].flash = 1.0, 30)
	_battle_meta()
	# 블록 차례 남은 시간 = 우물 테두리 게이지 + 마지막 3초 큰 숫자 (2026-12-06)
	await _shot(B, "battle_timer", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 70.0)
		i.board.track_timer = i.board.turn_time() - 2.3, 30)
	_battle_meta()
	await _shot(B, "battle_spectate", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 70.0)
		i.board._kill_player(), 60)
	_battle_meta()
	await _shot(B, "battle_result", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 90.0)
		i._recorded = true  # 캡처는 트로피를 저장하지 않는다
		var bc := GameState.battle_cat()
		i._setup["result"] = {"rank": 2, "delta": 9, "before": 1180, "cards": {"cat": bc, "n": 1,
				"want": 1, "grade_up": false, "grade": GameState.cat_grade(bc), "week_cards": 8}}
		var m: Node = i.battle
		m.feeds[0].floors = 12  # 지운 줄 수 (스트림 "f")
		i.board.total_lines = 12  # 위 바의 "지운 줄"은 내 판에서 읽는다
		var order := [2, 0, 3, 1]
		for k in 4:
			m.feeds[order[k]].rank = k + 1
			if k > 0:
				m.feeds[order[k]].alive = false
		m.ended = true
		m.running = false
		i.board.playing = false
		i._show_result(), 90)
	# 1등 + 첫 카드로 합류
	_battle_meta()
	await _shot(B, "battle_result_join", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 90.0)
		i._recorded = true
		var bc := GameState.battle_cat()
		GameState.copies[bc] = 2
		i._setup["result"] = {"rank": 1, "delta": 15, "before": 1180, "cards": {"cat": bc, "n": 2,
				"want": 2, "grade_up": true, "grade": 1, "week_cards": 2}}
		var m: Node = i.battle
		var order := [0, 2, 3, 1]
		for k in 4:
			m.feeds[order[k]].rank = k + 1
			if k > 0:
				m.feeds[order[k]].alive = false
		m.ended = true
		m.running = false
		i.board.playing = false
		i._show_result(), 90)


## 캡처용: 이번 주 대전 냥이를 have 마리 모았고 이번 주 카드 cards 장을 받은 상태 (파일에 쓰지 않는다).
func _week_cat(have: int, cards: int) -> void:
	var bc := GameState.battle_cat()
	GameState.copies[bc] = have
	Store.week_set({"id": Ranks.week_id(), "games": 5, "cards": cards}, false)
