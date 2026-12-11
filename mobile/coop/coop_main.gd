extends "res://core/scripts/main.gd"
## 협동 판 — 모바일 무한의 계단 인게임(main.gd)을 그대로 쓰고 판만 coop_board.gd 로 바꾼다.
## 판 설정은 Engine 메타 "coop_setup"(없으면 나 + AI 동료 셋, coop_rules.offline_setup).
## 1단계(2026-12-09)는 오프라인 — 2단계에서 방장 권한 동기화로 사람끼리 잇는다(docs/systems/coop.md 6절).
## 결과: 판 순위(탈락 순서 — CoopRules.final_place) → 트로피(대전과 같은 식, 멀티 트로피) + 대전과 같은 보상
## (이번 주 대전 냥이 카드, BattleReward.award_match) + 경험치. 혼자 판의 랭킹·기록·업적 누적에는 넣지 않는다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const COOP_HUD := preload("res://mobile/coop/coop_hud.gd")
const CoopLedger := preload("res://mobile/coop/coop_ledger.gd")  # 결과 올리기·끝을 못 본 판 (coop.md 6.5절)
const TrophyStore := preload("res://mobile/battle/trophy_store.gd")  # 대전과 함께 쓰는 트로피
const BattleReward := preload("res://mobile/battle/battle_reward.gd")
const SCENE := "res://mobile/coop/coop_main.tscn"
const ONLINE := preload("res://mobile/coop/coop_online.gd")  # 온라인 판 (2026-12-10, coop.md 6절)
const TITLE_MOBILE := "res://mobile/ui/title_mobile.gd"
const RESULT := preload("res://mobile/battle/battle_result.gd")  # 결과창은 대전과 같은 것 (2026-12-10, result_fx.md)

var coop: Control  # coop_hud.gd
var _setup := {}
var _count := 0.0
var _coop_done := false
var peaks: Array = []  # 자리마다 판 동안 가장 높이 오른 층 (끝까지 남은 냥이끼리 순위 — CoopRules.final_place)
var cat_downs: Array = []  # 자리마다 쓰러진 횟수
var _gave_up := false  # 포기하기로 끝냈다 — 판 순위 4위
var online: Node  # coop_online.gd — 매칭으로 잡힌 판만 (없으면 혼자 + AI)
var result: Control  # battle_result.gd — 대전과 같은 결과창 + 등장 연출
var _net_out := false  # 연결 문제로 판에서 빠졌다 (coop.md 6.5절) — 그 순간 탈락 순위로 끝낸다
const NET_OUT_WAIT := 2.2  # 빠진 뒤 결과창까지 — 알림 띠를 읽을 시간


func _ready() -> void:
	GameState.mode = GameState.MODE_ENDLESS  # 우물·용암·카메라는 무한의 계단 (coop.md 1절)
	_setup = Engine.get_meta("coop_setup", {}) if Engine.has_meta("coop_setup") else {}
	if Engine.has_meta("coop_setup"):
		Engine.remove_meta("coop_setup")
	if _setup.is_empty():
		_setup = CoopRules.offline_setup()
	$Board.setup_team(_setup.get("players", []))
	# 판 평균 트로피로 난이도 앞당김 (대전과 같은 식, docs/systems/match_difficulty.md). 혼자 판은 AI 동료가
	# 내 트로피라(서버 coop_delta 와 같은 가정) 평균 = 내 트로피, 온라인 판은 서버가 준 자리별 트로피.
	var avg := CoopRules.BattleRules.avg_trophy(_setup.get("players", []), float(TrophyStore.trophy()))
	$Board.diff_head = CoopRules.BattleRules.head_floors(avg)
	# AI 실력도 같은 평균으로 (docs/systems/coop_ai.md) — 혼자 판이면 내 트로피에 맞춘 AI 다
	$Board.set_ai_skill(avg, int(_setup.get("seed", 1)), _setup.get("players", []))
	if _setup.has("net"):
		# 판을 열기 전에 방장을 정해 둔다 — 방장 판만 기록(=동료에게 보내는 판 흐름)을 켜고 연다.
		online = ONLINE.new()
		online.name = "CoopOnline"
		add_child(online)
		# 시험: Engine 메타 "coop_test_signal" = 연결 정보 통로(battle_signal.gd dir 방식 — tests/coop_net_peer)
		var sig: RefCounted = Engine.get_meta("coop_test_signal") if Engine.has_meta("coop_test_signal") else null
		online.begin(self, $Board, _setup, sig)
		online.go.connect(_on_net_go)
		online.seat_left.connect(_on_seat_left)
		online.net_out.connect(_on_net_out)
		online.net_alone.connect(func() -> void:
			if coop != null:
				coop.toast(tr("COOP_NET_ALONE")))
	super()
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	coop = COOP_HUD.new()
	coop.board = board
	layer.add_child(coop)
	_place_coop_hud()
	get_viewport().size_changed.connect(_place_coop_hud)
	board.cat_down.connect(_on_cat_down)
	result = RESULT.new()
	result.name = "CoopResult"
	result.lobby_pressed.connect(_to_title)
	result.again_pressed.connect(_restart)
	$PopupLayer.add_child(result)
	if online != null and not online.started:
		# 동료와 연결하는 동안은 판을 멈춰 두고 "연결하는 중" — 방장의 시작 신호(go)에 다 같이 3·2·1
		board.is_paused = true
		coop.waiting = true
		_count = 0.0
		for i in board.cats.size():
			peaks.append(0)
			cat_downs.append(0)
	else:
		_begin_countdown()


func _on_net_go() -> void:
	if coop != null:
		coop.waiting = false
	if online != null and online.humans > 1 and not online.out:
		# 사람과 함께하는 판 — 앱을 꺼서 끝을 못 보면 다음 로비에서 꼴찌로 정산 (coop.md 6.5절)
		CoopLedger.begin_match(online.match_id, _mates())
	_begin_countdown()


func _on_seat_left(seat: int) -> void:
	if coop != null and seat >= 0 and seat < board.cats.size():
		coop.toast(tr("COOP_NET_LEFT").format({"name": str((board.cats[seat] as Player).get("nick"))}))


func _begin_countdown() -> void:
	_coop_done = false
	peaks.clear()
	cat_downs.clear()
	for i in board.cats.size():
		peaks.append(0)
		cat_downs.append(0)
	_count = CoopRules.COUNTDOWN
	board.is_paused = true
	if coop:
		coop.count = _count


## 협동 판 규칙 — 휴대폰 무한의 규칙 그대로, 블록은 늘 무작위(냥이만 조작).
func _rules_now() -> Dictionary:
	var r := super()
	r.simple = true
	r.turn = false
	r.aim = false
	r.no_float = true
	r.air_moves = true
	r.no_fever = true
	r.clear_floors = true
	r.no_spin = true
	r.bombs = true
	r.hazards = true  # 가시 블록·번개·불덩이 (2026-12-09, docs/systems/hazards.md)
	r.weapons = true
	r.hard_jam = true  # 방해 막대 블록은 냥이가 못 부순다 — 폭탄으로만 (2026-12-11 원더)
	return r


func _best_floor() -> int:
	return CoopRules.best()


func _can_suspend() -> bool:
	return false  # 협동 판은 저장해 두고 나갈 수 없다 (나가기 = 포기)


func _place_coop_hud() -> void:
	if coop == null:
		return
	var vp := get_viewport_rect().size
	var deck_top := vp.y - _deck_h
	coop.strip = Rect2(SIDE, deck_top + STRIP_AIR, vp.x - SIDE * 2.0, STRIP_H)
	coop.center = Vector2(vp.x * 0.5, (board.portrait_top + deck_top) * 0.5)
	coop.toast_y = board.portrait_top + 60.0


# --- 세로 배치: 플레이 영역 넓히기 (2026-12-11 원더 "게임 플레이 화면 공간을 조금 더 확보") ---------
# 위: 계기판을 한 줄(⏸ · NEXT · 지금 층 · 최고 층)로 몰아 우물이 화면 폭을 쓴다 — 예전 side 배치는
#     왼쪽 NEXT 카드 · 오른쪽 기록 카드가 우물 옆을 막아 우물 폭이 590 px 였다.
#     협동에 뜻이 없는 SCORE · LINES 는 뺐다(판 순위는 층수·탈락 순서로 정한다).
# 아래: 덱은 버튼 한 줄 높이(touch_layout.gd DECK_H_NO_SPIN) + 그 위 팀 줄. 팀 줄은 덱 위에 앉아
#     더는 우물 아랫부분을 가리지 않는다.
# 값은 docs/systems/mobile_layout.md 2.1절, 간격은 docs/art/ui_spacing.md.
const SIDE := 24.0  # 화면 옆 여백
const BAR_Y := 12.0  # 화면 위(안전 여백 아래) ↔ 계기판 줄
const BAR_H := 176.0  # 계기판 카드 높이 (블록 테는 카드 안에 그린다 — main._draw_hud_cards)
const BAR_GAP := 22.0  # 카드 사이 (블록 테 옆 두께가 rect 밖으로 조금 나온다)
const WELL_GAP := 12.0  # 계기판 줄 ↔ 우물 위 끝
const STRIP_H := 96.0  # 팀 줄 칸 높이 (coop_hud.gd)
const STRIP_AIR := 16.0  # 덱 윗선 ↔ 팀 줄
const STRIP_ZONE := STRIP_AIR + STRIP_H + 8.0  # 덱에 더하는 높이 (팀 줄 아래 8 + 버튼 칸 EDGE)
const COOP_MAX_ZOOM := 1.2  # 우물 배율 상한 — 칸 77 px (예전 59 px). 더 키우면 한 화면에 보이는 줄이 줄어든다
const COOP_CAT_AT := 0.72  # 냥이가 서는 높이(덱 윗선까지의 비율) — 머리 위로 보이는 줄을 예전만큼 남긴다


func _layout_portrait() -> void:
	super()
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		return
	# 덱 = 버튼 한 줄 + 팀 줄
	_deck_h += STRIP_ZONE
	board.portrait_deck = _deck_h
	var deck := $TouchControls.get_node_or_null("Deck") as Control
	if deck != null:
		deck.position = Vector2(0.0, vp.y - _deck_h)
		deck.size = Vector2(vp.x, _deck_h)
		deck.queue_redraw()
	_place_skip_button()
	milestone_label.offset_bottom = -_deck_h - 120.0
	# 우물: 계기판 줄 아래 ~ 덱 위, 화면 폭에 맞춘 배율 (상한 COOP_MAX_ZOOM)
	var frame := EscapeBoard.FRAME_OUT
	var top := _safe.x + BAR_Y + BAR_H + WELL_GAP
	var fit := (vp.x - SIDE * 2.0 - frame * 2.0) / (EscapeBoard.COLS * EscapeBoard.CELL)
	_p_strip = false
	_p_scale = minf(fit, COOP_MAX_ZOOM)
	board.portrait_top = top
	board.portrait_zoom = _p_scale
	board.portrait_cat_at = COOP_CAT_AT
	_layout_coop_bar()
	_place_coop_hud()


## 계기판 한 줄의 카드 자리 [NEXT, 지금 층, 최고 층] — ⏸ 오른쪽부터 화면 끝까지.
func _coop_bar_rects() -> Array:
	var vp := get_viewport_rect().size
	var y := _safe.x + BAR_Y
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	var x := SIDE + (menu.size.x if menu != null else 96.0) + BAR_GAP
	var w := vp.x - SIDE - x - BAR_GAP * 2.0
	var a := roundf(w * 0.28)
	var b := roundf(w * 0.40)
	return [Rect2(x, y, a, BAR_H), Rect2(x + a + BAR_GAP, y, b, BAR_H),
			Rect2(x + a + b + BAR_GAP * 2.0, y, w - a - b, BAR_H)]


func _layout_coop_bar() -> void:
	var r := _coop_bar_rects()
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	if menu != null:
		menu.position = Vector2(SIDE, (r[0] as Rect2).get_center().y - menu.size.y / 2.0 + 8.0)
	var head := 46.0  # 카드 위 블록 테(귀) 아래 — 소제목 자리
	var foot := 30.0  # 카드 아래 테
	var nx: Rect2 = r[0]
	var next_title: Label = $UI/NextTitle
	var next_prev: Control = $UI/NextPreview
	# NEXT 판이 카드 안을 다 쓴다 — 소제목까지 넣으면 판이 낮아져 블록이 콩알만 해졌다(남색 판 = 다음 블록).
	next_title.visible = false
	next_prev.position = nx.position + Vector2(22.0, head - 12.0)
	next_prev.size = Vector2(nx.size.x - 44.0, nx.size.y - head + 12.0 - foot)
	next_prev.queue_redraw()
	var big: Rect2 = r[1]
	height_title.position = big.position + Vector2(0.0, head - 10.0)
	height_title.size = Vector2(big.size.x, 26.0)
	height_label.add_theme_font_size_override("font_size", 72)
	_set_height_label(Rect2(big.position + Vector2(0.0, head + 16.0),
			Vector2(big.size.x, big.size.y - head - 16.0 - foot)))
	var st: Rect2 = r[2]
	best_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_title.position = st.position + Vector2(12.0, head - 10.0)
	best_title.size = Vector2(st.size.x - 24.0, 26.0)
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	best_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	best_label.clip_text = true
	best_label.position = st.position + Vector2(12.0, head + 16.0)
	best_label.size = Vector2(st.size.x - 24.0, st.size.y - head - 16.0 - foot)
	best_label.add_theme_font_size_override("font_size", UiKit.fit_size(best_label.get_theme_font("font"),
			best_label.text, best_label.size.x, 44, 24))
	record_label.visible = false  # 기록 갱신 줄 — 협동 판은 최고 층 숫자가 대신한다
	for c: Control in [score_title, score_label, level_title, level_label, lines_title, lines_label]:
		c.visible = false
	if goal_meter != null:
		goal_meter.visible = false
	if fever_meter != null:
		fever_meter.visible = false


func _rebuild_hud_groups() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		super()
		return
	hud_groups = []
	for r: Rect2 in _coop_bar_rects():
		hud_groups.append({"nodes": [], "rect": r})


func _process(delta: float) -> void:
	super(delta)
	_track_peaks()
	if online != null and coop != null:
		# 연결 표시 (2026-12-11): 소식이 끊긴 자리 · 방장의 판 흐름이 끊김
		var live: bool = board.playing and not _coop_done and not online.out
		coop.lag = online.lag_seats() if live else []
		coop.net_note = tr("COOP_NET_SLOW") if live and online.host_lagging() else ""
	if board.is_paused and board.playing and not board.puppet and board.cam != null:
		# 3·2·1 · 연결 기다림 동안에도 카메라는 내 냥이에 맞춘다 (판이 멈춰 있어 _update_endless 가 돌지 않는다)
		var keep: Player = board.player
		board.player = board.view_cat()
		board._follow_cam(delta)
		board.player = keep
	if _count > 0.0 and not settings_panel.visible:
		_count -= delta
		coop.count = maxf(_count, 0.0)
		if _count <= 0.0:
			board.is_paused = false


func _on_cat_down(seat: int) -> void:
	if seat >= 0 and seat < cat_downs.size():
		cat_downs[seat] = int(cat_downs[seat]) + 1
	# 탈락 알림 띠 — 나 말고 동료가 탈락했을 때 (내 것은 가운데 상자가 보여 준다)
	if coop != null and not _net_out and board.out_place.has(seat) and seat < board.cats.size():
		var c: Player = board.cats[seat]
		if c != board.me and board.standing_count() > 1:
			coop.toast(tr("COOP_OUT_TOAST").format({"name": str(c.get("nick")),
					"rank": int(board.out_place[seat])}))


## 냥이마다 오른 최고 층 — 발 높이(줄로 얻은 층 몫 포함, 팀 층수와 같은 잣대).
func _track_peaks() -> void:
	if not board.playing or peaks.size() != board.cats.size():
		return
	var bonus: int = board.floor_bonus
	for i in board.cats.size():
		var c: Player = board.cats[i]
		if not c.alive:
			continue
		var h := int(round((board.rows * board.CELL - c.rect().end.y) / board.CELL)) + bonus
		if h > int(peaks[i]):
			peaks[i] = h


## 판 순위 (1~4) — 탈락 순서(먼저 탈락할수록 아래), 끝까지 남은 냥이끼리는 높이 오른 순.
## 포기하기로 나가면 4위.
func my_place() -> int:
	if _gave_up:
		return board.cats.size()
	var seat := int(board.me.get("seat")) if board.me != null else 0
	if peaks.size() != board.cats.size() or seat < 0 or seat >= peaks.size():
		return 1
	return CoopRules.final_place(board.out_place, peaks, cat_downs, seat)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed or \
			event is InputEventMouseButton and event.pressed:
		if coop and coop.try_press(event.position):
			_watch(coop_seat_at(event.position))
			get_viewport().set_input_as_handled()
			return
	super(event)


func coop_seat_at(at: Vector2) -> int:
	var n: int = board.cats.size()
	for i in n:
		if coop.slot_rect(i, n).has_point(at):
			return i
	return -1


func _watch(seat: int) -> void:
	if seat >= 0 and seat < board.cats.size() and (board.cats[seat] as Player).alive:
		board.watch = seat


# --- 판 끝 -----------------------------------------------------------------


func _on_game_over() -> void:
	if _coop_done:
		return
	_coop_done = true
	_finish_coop(NET_OUT_WAIT if _net_out else 0.9)


## 연결 문제로 판에서 빠졌다 (앱이 오래 뒤에 있었다 · 다른 기기가 내 자리를 AI 로 바꿨다).
## 그 순간 탈락으로 친다 — 내 순위 = 그때 남아 있던 인원(쓰러지는 것과 같다, ⚠ 제안). 이미 탈락했으면 그 순위 그대로.
## 남은 냥이도 여기 판에서는 함께 끝내 결과창을 연다 (다른 기기의 판은 AI 가 내 자리를 맡아 계속된다).
func _on_net_out() -> void:
	if _coop_done or not board.playing:
		return
	_net_out = true
	board.net_role = board.NET_OFF
	board.puppet = false
	var me: Player = board.me
	var place: int = board.standing_count()
	if me != null and board.out_place.has(int(me.get("seat"))):
		place = int(board.out_place[int(me.get("seat"))])
	if coop != null:
		coop.toast(tr("COOP_NET_OUT").format({"rank": place}))
	if me != null and me.alive:
		board._kill_cat(me, true)
	if board.playing:
		for c: Player in board.cats:
			if c.alive:
				board._kill_cat(c, true)


## 정산 — 팀 기록(층) → 보상. 혼자 판의 기록·랭킹·리플레이는 건드리지 않는다.
func _finish_coop(wait := 0.9) -> void:
	var floors: int = board.best_height
	var record := CoopRules.note_best(floors)
	_track_peaks()
	var place := my_place()
	var trophy_before := TrophyStore.trophy()
	# 트로피는 대전과 함께 쓰는 멀티 트로피 — 판마다(보상 판 수와 상관없이) 팀 몫 + 팀 안 순위 몫.
	# 기기 값을 먼저 바꾸고, 서버가 있으면 submit 이 서버 값으로 맞춘다.
	var trophy := CoopRules.trophy_delta(trophy_before, place, _mates())
	if trophy != 0:
		TrophyStore.add(trophy)
	CoopLedger.end_match()  # 판 끝을 봤다 — 꼴찌 정산 기록을 지운다
	CoopLedger.submit(floors, place)  # 못 올리면 남겨 두고 로비에서 다시 (서버가 꺼져 있으면 아무것도 하지 않는다)
	# 보상은 대전과 같다 (2026-12-09 원더 "대전, 협동 모두 같은 보상을 받도록 — 캐릭터"): 판 순위별 이번 주 대전
	# 냥이 카드(1위 2장 · 2위 1장, 주 30장까지 — 대전과 함께 센다). 판 수도 이번 주 멀티 판 수에 들어간다.
	var cards := BattleReward.award_match(place, false)
	if bool(cards.get("grade_up", false)):
		var q: Array = Engine.get_meta("battle_unlocks", []) if Engine.has_meta("battle_unlocks") else []
		q.append({"cat": str(cards.cat), "grade": int(cards.grade)})
		Engine.set_meta("battle_unlocks", q)  # 로비로 돌아가면 해금 팝업 (대전과 같다)
	# 판 순위 골드·경험치 — 대전과 같은 표 (2026-12-10 원더). 금 블록 몫은 판 중에 이미 지갑에 들어갔다.
	var pay := BattleReward.pay_match(place, false)
	GameState.save_game()
	if wait < 0.0:
		return
	# 결과창 = 대전 결과창(battle_result.gd)에 협동 갈래 — 순위 발표 · 트로피 · 냥이 카드 · 골드·경험치가 차례로 (2026-12-10)
	var rows := result_rows(place)
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void:
		if not board.playing:
			coop.visible = false  # 팀 줄이 결과창 위로 올라오지 않게
			result.size = get_viewport_rect().size
			result.open(rows, place, trophy_before, trophy, cards, pay,
					{"coop": true, "floors": floors, "record": record, "again": "POP_RETRY"}))


## 결과창 순위 줄 — 자리마다 판 순위(CoopRules.final_place) · 오른 최고 층. 순위 순.
func result_rows(my := -1) -> Array:
	var out: Array = []
	var ps: Array = _setup.get("players", [])
	for i in board.cats.size():
		var c: Player = board.cats[i]
		var p: Dictionary = ps[i] if i < ps.size() else {}
		var r: RefCounted = RESULT.Row.new()
		r.id = "seat%d" % i
		r.nick = str(c.get("nick"))
		r.is_me = c == board.me
		r.cat = GameState.selected_cat if r.is_me else str(p.get("cat", ""))
		r.is_ai = bool(c.get("ai"))
		r.alive = c.alive
		r.floors = int(peaks[i]) if i < peaks.size() else 0
		if r.is_me and my > 0:
			r.rank = my
		elif peaks.size() == board.cats.size():
			r.rank = CoopRules.final_place(board.out_place, peaks, cat_downs, i)
		else:
			r.rank = i + 1
		out.append(r)
	out.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.rank < b.rank)
	return out


## 동료들의 [트로피, AI인가] — 트로피 식의 상대 몫 (매칭 정보가 없으면 빈 배열 = 내 트로피의 AI 셋).
func _mates() -> Array:
	var out: Array = []
	var ps: Array = _setup.get("players", [])
	for p: Dictionary in ps:
		if bool(p.get("me", false)) or not p.has("trophy"):
			continue
		out.append([int(p.trophy), bool(p.get("ai", true))])
	return out if out.size() == ps.size() - 1 else []


func _restart() -> void:
	# [다시 도전] = 동료를 새로 찾는다 (2026-12-10 — 협동도 매칭). 로비 멀티 탭에서 곧바로 매칭을 연다.
	GameState.save_game()
	if online != null:
		online.leave()
	Engine.set_meta("coop_rematch", true)
	(load(TITLE_MOBILE) as GDScript).call("set_return_kind", "coop")
	get_tree().change_scene_to_file("res://core/scenes/boot.tscn")


func _to_title() -> void:
	if online != null:
		online.leave()
	super()


func _give_up() -> void:
	# 일시정지의 포기하기 = 모두 쓰러진 것으로 치고 나는 꼴찌(4위)
	_gave_up = true
	settings_panel.close()
	if online != null:
		# 온라인: 나만 판을 떠난다 (동료 판은 계속된다 — 내 자리는 AI 가 이어받는다). 여기 판은 혼자 판으로 끝낸다.
		online.leave()
		board.net_role = board.NET_OFF
		board.puppet = false
	if board.playing:
		for c: Player in board.cats:
			if c.alive:
				board._kill_cat(c, true)


## 기록 갱신 — 협동은 위 줄 최고 층 숫자만 밝힌다 (기록 갱신 줄은 자리가 없다, 예전엔 우물 위에 떴다).
func _show_new_record() -> void:
	super()
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		record_label.visible = false
