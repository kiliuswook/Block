extends "res://tests/mobile_shots.gd"
## 4인 대전 화면 캡처 — 로비 대전 탭 · 매칭 대기(찾는 중/다 참) · 대전 판(3·2·1 / 1분쯤 지난 판) ·
## 관전 · 결과창. docs/systems/battle.md.
## 실행(저장 격리 권장): godot --path . res://tests/battle_shots.tscn -- --sizes=1080x1920,1080x2400
## → .tmp_shots/battle/<화면>@<크기>.png

const B := "res://mobile/battle/battle_main.tscn"
const C := "res://mobile/coop/coop_main.tscn"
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
		i._lobby_goto(i.TAB_BATTLE, false)
		i._battle.refresh())
	await _shot(T, "battle_reward_info", func(i: Node) -> void:
		_week_cat(4, 7)
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		i._battle.refresh()
		i._battle.reward_btn.pressed.emit())  # 예전 info_btn 은 없다 (4차 67: 여기서 멈춰 뒤 캡처가 빠졌다)
	await _shot(T, "battle_rank", func(i: Node) -> void:  # 상위 10 + ⋯ + 내 위아래 (나 26위)
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		i._battle.refresh()
		(i.get_node("UI/BattleRankView") as Node).open_with(_rank_data(26, 120, 6)))
	await _shot(T, "battle_rank_gap", func(i: Node) -> void:  # 상위 10 과 내 주변 사이 ⋯ (나 22위)
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		i._battle.refresh()
		(i.get_node("UI/BattleRankView") as Node).open_with(_rank_data(22, 60, 8)))
	await _shot(T, "battle_rank_out", func(i: Node) -> void:  # 아직 5판 안 친 나
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		i._battle.refresh()
		(i.get_node("UI/BattleRankView") as Node).open_with(_rank_data(0, 37, 2)))
	await _shot(T, "solo_rank", func(i: Node) -> void:  # 싱글 순위 — 같은 칸 짜임, 등급 칸 없음 (2026-12-15)
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		var rows: Array = []
		for r: int in range(1, 11) + range(27, 48):
			rows.append({"rank": r, "id": "u%d" % r, "name": "냥이-%d" % (2000 + r), "cat": "cream", "floors": 180 - r * 3})
		(i.get_node("UI/SoloRankView") as Node).open_with({"total": 1234, "me": {"rank": 37, "floors": 69}, "rows": rows}))
	await _shot(T, "matching", func(i: Node) -> void:
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
		i._open_matching()
		i._matching.go_scene = false, 70)
	await _shot(T, "matched", func(i: Node) -> void:
		i._dismiss_splash()
		i._lobby_goto(i.TAB_BATTLE, false)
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
	# 뿌요뿌요식 방해 막대 (2026-12-09): 경고 — 우물 맨 위 막대가 붉게 깜빡이고, 상대 미니 판에도 보인다
	await _shot(B, "battle_bar_warn", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 20.0)
		i.battle.pending[0].append([1, 0])
		for k in range(1, 4):
			i.battle.pending[k].append([1, 0])
		for k in 30:
			for a in range(1, 4):
				i.battle.ais[a].tick(1.0 / 30.0), 24)
	_battle_meta()
	# 떨어지는 막대 — 칸마다 따로 떨어져 쌓인다. 빈 칸 두 열, 냥이 머리 위 칸은 스킬로 부숨
	await _shot(B, "battle_bar_fall", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 20.0)
		var b: Node = i.board
		var col := int(floor(b.player.position.x / b.CELL))
		var feet := int(round((b.player.position.y + 24.0) / b.CELL))
		var gx := clampi(col + 3, 0, 8)
		for x in 10:  # 앞서 떨어진 칸이 쌓인 모습
			if x != col and x != gx and x != gx + 1:
				b.grid[Vector2i(x, b._bar_land_row(x, feet - 8))] = "G"
		b.bar = {"y": float(feet - 5) - 0.4, "s": 1, "t": 0.0, "v": 8.0, "gaps": {gx: true, gx + 1: true},
				"holes": {col: true, gx: true, gx + 1: true}}
		b.garbage_got = 1, 2)
	_battle_meta()
	# 폭탄 (2026-12-09 원더: 일반 대전에도 무한과 같이) — 냥이 옆 블록 위에 앉은 폭탄 + 떨어지는 폭탄 예고
	await _shot(B, "battle_bomb", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 20.0)
		var b: Node = i.board
		var col := int(floor(b.player.position.x / b.CELL))
		var x := clampi(col + 2, 0, 9)
		var c := Vector2i(x, b._bar_land_row(x, int(b.player.position.y / b.CELL) - 6))
		b.grid[c] = EscapeBoard.BOMB
		b.bomb_fuse[c] = 1.6
		b.bomb_drops.append([clampi(col - 2, 0, 9), b._view_top_y() - b.CELL, 0.5]), 2)
	_battle_meta()
	# 블록 차례 남은 시간 = 우물 테두리 게이지 + 마지막 3초 큰 숫자 (2026-12-06)
	await _shot(B, "battle_timer", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 70.0)
		i.board.track_timer = i.board.turn_time() - 2.3, 30)
	_battle_meta()
	# 부활 카운트다운 화면은 2026-12-10 부활을 없애며 뺐다 (Rules.REVIVES 0)
	await _shot(B, "battle_spectate", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 70.0)
		i.board.revived = true  # 부활을 이미 썼다 — 탈락
		i.board._kill_player(), 60)
	_battle_meta()
	await _shot(B, "battle_result", func(i: Node) -> void:
		await get_tree().process_frame
		_skip_ahead(i, 90.0)
		i._recorded = true  # 캡처는 트로피를 저장하지 않는다
		var bc := GameState.battle_cat()
		i._setup["result"] = {"rank": 2, "delta": 9, "before": 1180, "cards": {"cat": bc, "n": 1,
				"want": 1, "grade_up": false, "grade": GameState.cat_grade(bc), "week_cards": 8},
				"pay": {"gold": 40, "xp": 45, "levels": [], "level_gold": 0}}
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
		i._show_result()
		i.result.skip(), 90)
	# 결과 등장 연출 — 시각별로 멈춰 찍는다 (docs/systems/result_fx.md)
	for at: float in [0.45, 1.2, 2.3, 3.5]:
		_battle_meta()
		await _shot(B, "battle_result_fx_%d" % int(at * 10), func(i: Node) -> void:
			await get_tree().process_frame
			_skip_ahead(i, 90.0)
			i._recorded = true
			var bc := GameState.battle_cat()
			i._setup["result"] = {"rank": 1, "delta": 15, "before": 1190, "cards": {"cat": bc, "n": 2,
					"want": 2, "grade_up": false, "grade": GameState.cat_grade(bc), "week_cards": 10},
					"pay": {"gold": 60, "xp": 60, "levels": [], "level_gold": 0}}
			var m: Node = i.battle
			var order := [0, 2, 3, 1]
			for k in 4:
				m.feeds[order[k]].rank = k + 1
				if k > 0:
					m.feeds[order[k]].alive = false
			m.ended = true
			m.running = false
			i.board.playing = false
			i._show_result()
			i.result.speed = 0.0
			i.result._t = at, 30)
	# 협동 결과창 — 대전과 같은 창, 둘째 줄이 팀 기록
	await _shot(C, "coop_result", func(i: Node) -> void:
		await get_tree().process_frame
		i._count = 0.0
		i.board.is_paused = true
		i.board.playing = false
		i.coop.visible = false  # 실제 판 끝처럼 팀 줄을 걷는다
		i.peaks = [23, 31, 18, 12]
		i.cat_downs = [1, 0, 2, 2]
		i.board.out_place = {2: 3, 3: 4}
		for k in [2, 3]:
			(i.board.cats[k] as Player).alive = false
		var bc := GameState.battle_cat()
		i.result.size = i.get_viewport_rect().size
		i.result.open(i.result_rows(), i.my_place(), 1180, 6, {"cat": bc, "n": 1, "grade_up": false,
				"grade": GameState.cat_grade(bc), "week_cards": 9},
				{"gold": 40, "xp": 45, "levels": [], "level_gold": 0},
				{"coop": true, "floors": 31, "record": true, "again": "POP_RETRY"})
		i.result.skip(), 60)
	# 먼저 탈락하고 관전 중 [결과 보기] — 남은 냥이 셋은 아직 살아 있다 (2026-12-11, 잠정 순위)
	await _shot(C, "coop_result_early", func(i: Node) -> void:
		await get_tree().process_frame
		i._count = 0.0
		i.board.is_paused = true
		i.coop.visible = false
		i.peaks = [9, 27, 21, 14]
		i.cat_downs = [1, 0, 0, 0]
		i.board.out_place = {0: 4}
		(i.board.cats[0] as Player).alive = false
		i._coop_done = true  # 게임에서도 [결과 보기]를 누르면 판이 끝난 것으로 쳐서 버튼이 숨는다
		var bc := GameState.battle_cat()
		i.result.size = i.get_viewport_rect().size
		i.result.open(i.result_rows(4), 4, 1180, -8, {"cat": bc, "n": 0, "grade_up": false,
				"grade": GameState.cat_grade(bc), "week_cards": 9},
				{"gold": 12, "xp": 20, "levels": [], "level_gold": 0},
				{"coop": true, "floors": 27, "record": false, "again": "POP_RETRY"})
		i.result.skip(), 60)
	# 싱글 무한모드 결과 — 서바이벌과 같은 결과창 틀(battle_result 의 solo 갈래, 2026-12-25 UI/UX 2차), 정산이 끝난 모습
	await _shot(C, "solo_result", func(i: Node) -> void:
		await get_tree().process_frame
		i._count = 0.0
		i.board.is_paused = true
		i.board.playing = false
		i.coop.visible = false
		var me: RefCounted = i.RESULT.Row.new()
		me.nick = GameState.nickname
		me.is_me = true
		me.alive = true
		me.cat = GameState.selected_cat
		me.rank = 1
		me.floors = 34
		var pay := {"gold": 17, "gold_from": GameState.gold, "xp": 34, "xp_from": GameState.xp, "levels": [],
				"level_gold": 0, "vip": false}
		i.result.size = i.get_viewport_rect().size
		i.result.open([me], 1, 0, 0, {}, pay, {"solo": true, "floors": 34, "best": 51, "record": false,
				"time": 252, "note": "", "again": "POP_RETRY"})
		i.result.skip(), 60)
	await _shot(C, "solo_result_record", func(i: Node) -> void:
		await get_tree().process_frame
		i._count = 0.0
		i.board.is_paused = true
		i.board.playing = false
		i.coop.visible = false
		var me: RefCounted = i.RESULT.Row.new()
		me.nick = GameState.nickname
		me.is_me = true
		me.alive = true
		me.cat = GameState.selected_cat
		me.rank = 1
		me.floors = 58
		var pay := {"gold": 0, "gold_from": GameState.gold, "xp": 40, "xp_from": GameState.xp, "levels": [],
				"level_gold": 0, "vip": false}
		i.result.size = i.get_viewport_rect().size
		i.result.open([me], 1, 0, 0, {}, pay, {"solo": true, "floors": 58, "best": 58, "record": true,
				"time": 431, "note": tr("SOLO_REWARD_CAPPED"), "again": "POP_RETRY"})
		i.result.skip(), 60)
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
		i._show_result()
		i.result.skip(), 90)


## 캡처용: 이번 주 대전 냥이를 have 마리 모았고 이번 주 카드 cards 장을 받은 상태 (파일에 쓰지 않는다).
func _week_cat(have: int, cards: int) -> void:
	var bc := GameState.battle_cat()
	GameState.copies[bc] = have
	Store.week_set({"id": Ranks.week_id(), "games": 5, "cards": cards}, false)


## 캡처용 대전 순위 응답 (서버 battle_rank_board 모양). me = 내 순위(0 = 순위 밖), total = 순위에 든 사람 수.
func _rank_data(me: int, total: int, games: int) -> Dictionary:
	var names := ["냥냥펀치", "BlockKing", "츄르중독", "고등어", "Mochi", "까망이", "SkyCat", "구름빵", "Nyan99",
			"치즈냥", "보리", "Tofu", "호박", "LunaCat", "삼색이", "감자", "Kitty", "두부", "Momo", "별이"]
	var cats: Array = GameState.design_cats()
	var rows: Array = []
	for r in range(1, total + 1):
		if r > 10 and (me == 0 or absi(r - me) > 10):
			continue
		var e := {"rank": r, "id": "u%d" % r, "trophy": 2480 - r * 17, "games": 5 + r % 7,
				"name": names[r % names.size()], "cat": str(cats[r % cats.size()].id)}
		if r == me:
			e["id"] = Ranks.my_id()
		rows.append(e)
	var mine := 2480 - me * 17 if me > 0 else 1180
	return {"week": Ranks.week_id(), "total": total, "min_games": 5,
			"me": {"rank": me, "trophy": mine, "games": games}, "rows": rows}
