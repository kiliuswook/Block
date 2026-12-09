extends "res://core/scripts/main.gd"
## 냥이 대전(4인) 판 — 모바일 인게임(main.gd)을 그대로 쓰고 세로 배치만 대전용으로 바꾼다:
## 위 바(남은 시간 · 지운 줄 · 생존) · 왼쪽 내 우물(받을 방해 줄 막대) · 오른쪽 상대 셋의 미니 판.
## 우물은 스테이지 모드의 닫힌 10×20 (2026-12-06 원더 결정) — 보드 노드를 내 우물 자리에 맞춰 줄인다.
## 판 설정은 매칭이 Engine 메타 "battle_setup" 으로 넘긴다(없으면 오프라인 AI 판을 새로 짠다).
## 설정에 "net" 이 있으면 네트워크 대전 — battle_online.gd 가 상대와 잇고, 다 이어지면 3·2·1 을 시작한다.
## 네트워크 대전은 멈추지 않는다(⏸ 는 메뉴만 연다).
## 결과창에서 [로비로] 는 로비 대전 탭으로 돌아간다. docs/systems/battle.md

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")
const MATCH := preload("res://mobile/battle/battle_match.gd")
const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const MINI := preload("res://mobile/battle/mini_board.gd")
const HUD := preload("res://mobile/battle/battle_hud.gd")
const RESULT := preload("res://mobile/battle/battle_result.gd")
const ONLINE := preload("res://mobile/battle/battle_online.gd")
const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const TITLE_MOBILE := "res://mobile/ui/title_mobile.gd"
const SCENE := "res://mobile/battle/battle_main.tscn"

const BAR_H := 118.0
const SIDE := 24.0  # 화면 양옆 여백
const MINI_W := 236.0  # 오른쪽 상대 미니 판 폭 (흰 면 — 블록 테는 바깥으로 더 나간다)
const MINI_GAP := 16.0  # 미니 판 테와 테 사이 (2026-12-05: 테가 서로 겹치던 것을 띄움)
const METER_W := 24.0  # 받을 방해 줄 막대

var battle: Node  # battle_match.gd
var bhud: Control
var minis: Array = []
var spectate: Control  # 내가 탈락하면 내 우물 자리에 크게 뜨는 상대 판
var watch_btn: Button  # 관전 중 [결과 보기]
var result: Control
var _setup := {}
var _count := 0.0
var _recorded := false
var _well := Rect2()  # 내 우물이 보이는 화면 자리
var _watch := 1
var _layer: CanvasLayer
var online: Node  # battle_online.gd — 네트워크 대전일 때만
var _net_wait := false  # 상대와 연결하는 중 (3·2·1 전)


func _ready() -> void:
	GameState.mode = GameState.MODE_CLASSIC  # 스테이지 우물 (battle.md 1절)
	_setup = Engine.get_meta("battle_setup", {}) if Engine.has_meta("battle_setup") else {}
	if Engine.has_meta("battle_setup"):
		Engine.remove_meta("battle_setup")
	if _setup.is_empty():
		_setup = MATCHMAKER.offline_setup(Store.trophy())
	battle = MATCH.new()
	battle.name = "BattleMatch"
	add_child(battle)
	battle.setup(_setup)
	var b := $Board
	b.seed_value = int(_setup.get("seed", 1))
	b.take_garbage = func(mx: int) -> Array: return battle.take(0, mx)
	b.on_clear = func(n: int) -> void: battle.report_clear(0, n)
	b.stream.connect(_on_my_stream)
	super()
	_build_battle_ui()
	_layout_battle()
	battle.garbage_sent.connect(_on_garbage_sent)
	battle.player_out.connect(_on_player_out)
	battle.finished.connect(_on_finished)
	# 3·2·1 — 그동안 판은 멈춰 있다.
	_count = Rules.COUNTDOWN
	board.is_paused = true
	if _setup.has("net"):
		_start_online(_setup.net)


## 네트워크 대전: 상대와 잇는다. 다 이어지면(또는 기다림이 끝나면) 3·2·1.
func _start_online(info: Dictionary) -> void:
	_net_wait = true
	bhud.waiting = tr("BATTLE_CONNECTING")
	online = ONLINE.new()
	online.name = "Online"
	add_child(online)
	online.go.connect(func() -> void:
		_net_wait = false
		bhud.waiting = "")
	online.kicked.connect(func() -> void:
		if board.playing:
			board._kill_player())
	var sig: RefCounted = null
	if Engine.has_meta("battle_signal_dir"):  # 시험: 폴더로 연결 정보를 건넨다 (tests/battle_net_peer)
		sig = SIGNAL.new()
		sig.dir = str(Engine.get_meta("battle_signal_dir"))
	online.begin(battle, info, sig)


## 대전에는 무기가 없다 (제안, 2026-12-09) — 무기 레벨이 승패를 가르지 않게, 판정(battle_verify)도 그대로.
func _rules_now() -> Dictionary:
	var r := super()
	r["weapons"] = false
	return r


## 판을 열기 전 main.gd 가 부른다: 대전은 늘 턴 규칙 + 대전 배치.
func _layout_portrait() -> void:
	board.turn = true
	board.simple = true
	board.no_float = true
	board.weapons = false  # docs/systems/weapons.md 6절
	board.air_moves = true  # 벽 붙기·벽 점프·이단 점프 — 휴대폰 판과 같다 (docs/systems/air_moves.md)
	board.no_spin = GameState.no_spin_rules  # 회전·내리기 없음 — 휴대폰 판과 같다 (docs/systems/no_spin.md)
	super()
	if is_node_ready() or bhud != null:
		_layout_battle()
	else:
		_battle_well()


## PC용 Google Play Games 가로 화면인가 — 왼쪽 내 우물 · 오른쪽 위 바 + 상대 셋 나란히 (docs/systems/play_pc.md).
func _wide() -> bool:
	var vp := get_viewport_rect().size
	return vp.x > vp.y


const WIDE_WELL_X := 110.0  # 가로: 내 우물 왼쪽 끝 (받을 방해 줄 막대가 그 왼쪽)
const WIDE_HINT_H := 152.0  # 가로: 오른쪽 아래 조작 안내 카드 높이 (main.gd _build_key_hint)


## 내 우물 자리를 정한다 (판을 열기 전에도 불린다) — 스테이지 우물 20줄이 다 들어가는 배율.
## 세로: 위 바 아래 ~ 덱 위, 왼쪽(받을 방해 줄 막대 옆) ~ 오른쪽 미니 판 열 앞. 남는 폭은 양옆으로.
## 가로(Play PC): 화면 왼쪽, 위아래 여백 안.
func _battle_well() -> void:
	var vp := get_viewport_rect().size
	var rim := UiKit.card_rim()
	var frame := EscapeBoard.FRAME_OUT
	var pit := Vector2(EscapeBoard.COLS, EscapeBoard.PIT_ROWS) * EscapeBoard.CELL
	var area: Rect2
	if _wide():
		area = Rect2(WIDE_WELL_X, 40.0 + frame, pit.x, vp.y - 80.0 - frame * 2.0)
	else:
		var top := _bar_rect().end.y + rim[3] + 16.0 + frame
		var bottom := vp.y - _deck_h - frame - 2.0
		var left := SIDE + METER_W + 10.0 + frame
		var right := vp.x - SIDE - rim[2] - MINI_W - rim[0] - 14.0 - frame
		area = Rect2(left, top, right - left, bottom - top)
	var s := minf(area.size.x / pit.x, area.size.y / pit.y)
	if _wide():
		s = minf(s, 1.0)
	var size := pit * s
	# 세로는 우물을 덱 위에 붙인다 (냥이 · 발판이 엄지 가까이) — 스테이지 모드 _fit_board 와 같은 규칙.
	_well = Rect2(Vector2(area.position.x + (area.size.x - size.x) / 2.0, area.end.y - size.y), size)
	if _wide():
		_well.position.y = area.position.y


## 고정 우물 맞추기 (main.gd 의 스테이지 규칙 대신) — 보드 노드를 내 우물 자리에 앉힌다.
func _fit_board() -> void:
	_battle_well()
	var s := _well.size.x / (EscapeBoard.COLS * EscapeBoard.CELL)
	board.scale = Vector2(s, s)
	board.position = _well.position
	board.base_pos = board.position


## 위 바 자리 — 블록 테가 화면 위·옆 끝에 잘리지 않게 테 두께만큼 안으로 (2026-12-05).
func _bar_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var rim := UiKit.card_rim()
	if _wide():
		var x := _well.end.x + EscapeBoard.FRAME_OUT + 50.0 + rim[0]
		return Rect2(x, 12.0 + rim[1], vp.x - SIDE - rim[2] - x, BAR_H)
	return Rect2(SIDE + rim[0], _safe.x + 12.0 + rim[1], vp.x - SIDE * 2.0 - rim[0] - rim[2], BAR_H)


func _layout_battle() -> void:
	_fit_board()
	var vp := get_viewport_rect().size
	var bar := _bar_rect()
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	if menu != null:
		menu.position = Vector2(bar.position.x + 14.0, bar.get_center().y - menu.size.y / 2.0)
	var next := $UI/NextPreview as Control
	var nr := Rect2(bar.position.x + 130.0, bar.position.y + 14.0, 150.0, bar.size.y - 28.0)
	if _wide() and user_hud != null:
		user_hud.visible = false  # 가로 인게임은 Lv 카드를 늘 띄우지만 대전은 위 바가 그 몫이다
	next.position = nr.position
	next.size = nr.size
	next.visible = true
	next.queue_redraw()
	for n: String in ["NextTitle", "ScoreTitle", "ScoreLabel", "LevelTitle", "LevelLabel", "LinesTitle",
			"LinesLabel", "HeightTitle", "HeightLabel", "BestTitle", "BestLabel", "RecordLabel", "GoalLabel",
			"HelpLabel"]:
		var c := get_node_or_null("UI/" + n) as Control
		if c != null:
			c.visible = false
	if hud_cards != null:
		hud_cards.visible = false
	if goal_meter != null:
		goal_meter.visible = false  # 스테이지의 LEVEL 목표 줄 — 대전에는 없다
	if is_instance_valid(_skip_btn):
		_skip_btn.visible = false
	if bhud == null:
		return
	bhud.size = vp
	bhud.bar = bar
	bhud.next_rect = nr
	bhud.row_px = EscapeBoard.CELL * board.scale.y
	bhud.focus = _well.get_center()
	# 받을 방해 줄 막대: 우물 틀 바로 왼쪽, 아래 끝 = 우물 바닥 (1줄 = 우물 한 줄 높이)
	var mx := _well.position.x - EscapeBoard.FRAME_OUT - 8.0 - METER_W
	bhud.meter = Rect2(mx, _well.position.y, METER_W, _well.size.y)
	# 미니 판 셋: 블록 테(위 귀·아래 입술·옆 테)까지 넣어 서로·화면 끝·덱에 닿지 않게 쌓는다.
	var rim := UiKit.card_rim()
	var col_x := vp.x - SIDE - rim[2] - MINI_W
	var col_top := bar.end.y + rim[3] + 16.0 + rim[1]
	var pitch_pad := rim[3] + MINI_GAP + rim[1]
	if _wide():
		# 가로: 위 바 아래에 상대 셋을 나란히, 그 아래 조작 안내 카드.
		var side_pad := rim[0] + MINI_GAP + rim[2]
		var mw := (bar.size.x - side_pad * 2.0) / 3.0
		var foot := vp.y - 24.0 - WIDE_HINT_H - 20.0 - rim[3]
		for i in minis.size():
			var m: Control = minis[i]
			m.position = Vector2(bar.position.x + i * (mw + side_pad), col_top)
			m.size = Vector2(mw, foot - col_top)
		if key_hint != null:
			key_hint.position = Vector2(bar.position.x, vp.y - 24.0 - WIDE_HINT_H)
	var mh := (vp.y - _deck_h - 14.0 - rim[3] - col_top - pitch_pad * 2.0) / 3.0
	for i in minis.size():
		if _wide():
			break
		var m: Control = minis[i]
		m.position = Vector2(col_x, col_top + i * (mh + pitch_pad))
		m.size = Vector2(MINI_W, mh)
	if spectate != null:  # 관전 판도 블록 테가 미니 판 · 덱에 닿지 않게 테 두께만큼 안으로
		spectate.position = _well.position + Vector2(rim[0], rim[1])
		spectate.size = _well.size - Vector2(rim[0] + rim[2], rim[1] + rim[3] + 8.0)
	if watch_btn != null:
		watch_btn.size = Vector2(300.0, 100.0)
		watch_btn.position = Vector2(_well.get_center().x - 150.0, _well.end.y - 130.0)
	if result != null:
		result.size = vp


func _build_battle_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "BattleLayer"
	_layer.layer = 1  # 판 위 · 터치 덱(2)·팝업 아래
	add_child(_layer)
	move_child(_layer, $UI.get_index())  # 같은 층의 UI(NEXT 판)가 위 바 위에 그려지게
	bhud = HUD.new()
	bhud.name = "BattleHud"
	bhud.match_node = battle
	bhud.board = board
	_layer.add_child(bhud)
	# 미니 판 셋 (1~3번 자리)
	for i in range(1, battle.feeds.size()):
		var m: Control = MINI.new()
		m.name = "Mini%d" % i
		m.feed = battle.feeds[i]
		var idx := i
		m.pressed.connect(func() -> void: _watch_pick(idx))
		_layer.add_child(m)
		minis.append(m)
	# 결과창은 팝업 층(설정·결과 위)
	result = RESULT.new()
	result.name = "BattleResult"
	result.lobby_pressed.connect(_to_lobby)
	result.again_pressed.connect(_again)
	$PopupLayer.add_child(result)


func _process(delta: float) -> void:
	super(delta)
	if battle == null:
		return
	if _net_wait:
		return
	if _count > 0.0:
		if settings_panel != null and settings_panel.visible and online == null:
			return
		var before := int(ceil(_count))
		_count -= delta
		bhud.countdown = maxf(_count, 0.0)
		if int(ceil(_count)) != before and _count > 0.0:
			Sfx.play("click", 1.2)
		if _count <= 0.0:
			bhud.countdown = 0.0
			board.is_paused = false
			battle.start()
			Sfx.play("record", 1.2)
		return
	if board.is_paused and board.playing:
		return  # 일시정지 (오프라인 판만 멈춘다 — 네트워크 판은 멈추지 않게 바꿀 자리)
	battle.tick(delta)


func _on_height_changed(v: int) -> void:
	height = v  # 층 팝업·마일스톤은 띄우지 않는다 (위 바가 층수를 보여 준다)


func _on_fever(_gauge: float, _time_left: float) -> void:
	pass


func _build_fever_meter() -> void:
	pass


func _on_viewport_resized() -> void:
	super()
	_layout_battle()


func _on_my_stream(e: Dictionary) -> void:
	if battle == null or battle.feeds.is_empty():
		return
	battle.feeds[0].push(e)  # 네트워크 대전이면 battle_online 이 이 스트림을 상대에게 보낸다


## 내가 탈락했다 — 부활 없이 순위가 정해지고, 판이 이어지면 살아 있는 상대를 크게 본다.
func _on_game_over() -> void:
	if battle == null:
		return
	battle.report_death(0)
	if battle.ended:
		return
	for n: String in ["MovePad", "RotateButton", "DropButton", "JumpButton"]:
		var c := $TouchControls.get_node_or_null(n) as CanvasItem
		if c != null:
			c.modulate.a = 0.3  # 관전 중 — 눌러도 아무 일 없다
	_watch = _leader()
	spectate = MINI.new()
	spectate.name = "Spectate"
	spectate.big = true
	spectate.feed = battle.feeds[_watch]
	_layer.add_child(spectate)
	watch_btn = Button.new()
	watch_btn.text = tr("BATTLE_SEE_RESULT")
	UiKit.btn_cta(watch_btn, 34)
	watch_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_show_result())
	_layer.add_child(watch_btn)
	_layout_battle()
	_mark_watch()


func _leader() -> int:
	var best := -1
	for i in range(1, battle.feeds.size()):
		var f: Feed = battle.feeds[i]
		if f.alive and (best < 0 or f.floors > battle.feeds[best].floors):
			best = i
	return maxi(best, 1)


func _watch_pick(i: int) -> void:
	if spectate == null:
		return
	_watch = i
	spectate.feed = battle.feeds[i]
	_mark_watch()


func _mark_watch() -> void:
	for k in minis.size():
		minis[k].picked = spectate != null and k + 1 == _watch


func _on_player_out(i: int, _rank: int) -> void:
	if i != 0 and spectate != null and i == _watch:
		_watch_pick(_leader())


func _on_garbage_sent(from: int, to: int, n: int) -> void:
	var a := _seat_center(from)
	var b := _seat_center(to)
	bhud.shoot(a, b, n)


func _seat_center(i: int) -> Vector2:
	if i == 0:
		return _well.get_center()
	return (minis[i - 1] as Control).get_rect().get_center()


func _on_finished() -> void:
	if board.playing:
		board.playing = false  # 4분 · 마지막 생존 — 판을 멈춘다
	_record()
	var tw := create_tween()
	tw.tween_interval(0.8)
	tw.tween_callback(_show_result)


## 트로피를 한 번만 적는다. 판 도중 나가면 4위.
func _record(forfeit := false) -> void:
	if _recorded:
		return
	_recorded = true
	var rank: int = 4 if forfeit else battle.me().rank
	if rank <= 0:
		rank = battle.alive_count()
	var d: int = battle.my_delta(rank)
	# 대전 냥이 카드 — 트로피를 적기 전에(주가 바뀌었으면 지난주 끝 트로피로 주 끝 보상을 먼저 정산한다).
	var cards := Reward.award_match(rank, forfeit)
	_setup["result"] = {"rank": rank, "delta": d, "before": battle.me().trophy, "cards": cards}
	Store.record(rank, d)
	if bool(cards.get("grade_up", false)):
		# 로비로 돌아가면 뽑기와 같은 해금 팝업을 띄운다 (title.gd _unlock_queue).
		var q: Array = Engine.get_meta("battle_unlocks", []) if Engine.has_meta("battle_unlocks") else []
		q.append({"cat": str(cards.cat), "grade": int(cards.grade)})
		Engine.set_meta("battle_unlocks", q)


func _show_result() -> void:
	if result.visible:
		return
	_record()
	var r: Dictionary = _setup.get("result", {})
	if spectate != null:
		spectate.visible = false
	if watch_btn != null:
		watch_btn.visible = false
	result.open(battle.standings(), int(r.get("rank", 4)), int(r.get("before", Store.trophy())),
			int(r.get("delta", 0)), r.get("cards", {}))


## 네트워크 대전은 멈추지 않는다 — ⏸ 는 메뉴(이어하기 · 타이틀로)만 연다.
func _unhandled_input(event: InputEvent) -> void:
	if online != null and event.is_action_pressed("pause") and board.playing:
		if settings_panel.visible:
			settings_panel.close()
		else:
			Sfx.play("pause")
			settings_panel.open(false)
		get_viewport().set_input_as_handled()
		return
	super(event)


func _on_settings_closed() -> void:
	if online != null:
		if _count <= 0.0 and not _net_wait:
			board.is_paused = false
		return
	if _count > 0.0:
		return  # 3·2·1 중에는 판을 그대로 멈춰 둔다
	super()


func _to_title() -> void:
	_leave(true)


## 대전은 저장해 두고 나갈 수 없다 — 일시정지의 `포기하기`가 곧 나가기(4위로 적힌다).
func _can_suspend() -> bool:
	return false


func _give_up() -> void:
	_leave(true)


func _restart() -> void:
	_again()


func _to_lobby() -> void:
	_leave(true)


## 판을 떠난다 — 끝나기 전이면 4위로 적고, 로비는 대전 탭으로 연다.
func _leave(lobby: bool) -> void:
	if battle != null and not battle.ended and not _recorded:
		_record(battle.me().alive)
	if online != null:
		online.leave()
	var tm: GDScript = load(TITLE_MOBILE)
	tm.call("set_return_tab", 3)  # 로비를 대전 탭으로 연다
	if lobby:
		get_tree().change_scene_to_file("res://core/scenes/boot.tscn")


func _again() -> void:
	if online != null:
		# 네트워크 대전은 새로 찾아야 한다 — 로비 대전 탭에서 곧바로 매칭을 연다.
		Engine.set_meta("battle_rematch", true)
		_leave(true)
		return
	if battle != null and not battle.ended and not _recorded:
		_record(battle.me().alive)
	Engine.set_meta("battle_setup", MATCHMAKER.offline_setup(Store.trophy()))
	get_tree().change_scene_to_file(SCENE)
