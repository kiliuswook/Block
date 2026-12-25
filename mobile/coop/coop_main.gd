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
const SoloRules := preload("res://mobile/coop/solo_rules.gd")
const SoloRecord := preload("res://mobile/coop/solo_record.gd")
const SoloReward := preload("res://mobile/coop/solo_reward.gd")
const SOLO_DOWN := preload("res://mobile/coop/solo_down.gd")  # 싱글 무한모드 쓰러짐 창 (solo_endless.md 1.2절)
const VOICE_BTN := preload("res://mobile/coop/voice_button.gd")  # 마이크 버튼 (음성 채팅, docs/systems/voice_chat.md)
const RESULT := preload("res://mobile/battle/battle_result.gd")  # 결과창은 대전과 같은 것 (2026-12-10, result_fx.md)

var coop: Control  # coop_hud.gd
var solo := false  # 싱글 무한모드 — 혼자·쉽게 시작해 점점 어려움·최고 층수 순위·소량 보상 (2026-12-12 원더, docs/systems/solo_endless.md)
var solo_floor := -1  # 순위·보상에 쓸 층 = 판이 끝날 때까지 오른 층 (부활 뒤 오른 층 포함, -1 = 아직)
var solo_ups := 0  # 이 판에서 부활한 횟수 (SoloRules.revives 까지)
var solo_down: Control  # solo_down.gd — 싱글 무한모드에서만
var _setup := {}
var _count := 0.0
var _coop_done := false
var peaks: Array = []  # 자리마다 판 동안 가장 높이 오른 층 (끝까지 남은 냥이끼리 순위 — CoopRules.final_place)
var cat_downs: Array = []  # 자리마다 쓰러진 횟수
var _gave_up := false  # 포기하기로 끝냈다 — 판 순위 4위
var online: Node  # coop_online.gd — 매칭으로 잡힌 판만 (없으면 혼자 + AI)
var result: Control  # battle_result.gd — 대전과 같은 결과창 + 등장 연출
var see_btn: Button  # 탈락 뒤 관전 중 [결과 보기] — 판 끝을 기다리지 않고 결과창으로 (2026-12-11 원더)
var _left_early := false  # [결과 보기]로 먼저 나왔다 — 남은 판은 여기서 멈춘다
var _net_out := false  # 연결 문제로 판에서 빠졌다 (coop.md 6.5절) — 그 순간 탈락 순위로 끝낸다
const NET_OUT_WAIT := 2.2  # 빠진 뒤 결과창까지 — 알림 띠를 읽을 시간
## 대기룸 판 (2026-12-13 원더 "멀티 대기룸", coop.md 6.6절) — 방 id. 판이 끝나면 [대기룸으로]로 같은 방에 돌아간다.
var room_id := ""
var friend := false  # 비공개 방(친구) 판 — 트로피가 오르내리지 않는다 (서버 kind 'coop_friend', coop.md 6.9절)
const CoopServer := preload("res://mobile/coop/coop_server.gd")
const ROOM_PING := 3.0  # 판·결과창 동안 방에 "아직 있다" (서버는 30초 소식이 없으면 뺀다)
const ROOM_BACK_AUTO := 15.0  # 결과창 버튼이 나온 뒤 이만큼 지나면 저절로 대기룸으로 (⚠ 제안값)
const ROOM_GO := 0.8  # 대기룸에서 5초를 셌으니 판 안 3·2·1 대신 '시작!' 한 번
var _ping_t := 0.0
var mic_btn: Control  # voice_button.gd — 사람과 이어진 판에서만, ⏸ 아래
var _mic_tip := false  # 이번 판에 '이어폰' 안내를 띄웠다
const MIC_AIR := 24.0  # ⏸ ↔ 마이크 버튼


func _ready() -> void:
	GameState.mode = GameState.MODE_ENDLESS  # 우물·용암·카메라는 무한의 계단 (coop.md 1절)
	_setup = Engine.get_meta("coop_setup", {}) if Engine.has_meta("coop_setup") else {}
	if Engine.has_meta("coop_setup"):
		Engine.remove_meta("coop_setup")
	if _setup.is_empty():
		_setup = CoopRules.offline_setup()
	solo = bool(_setup.get("solo", false))
	room_id = str(_setup.get("room", ""))
	friend = bool(_setup.get("private", false))
	$Board.setup_team(_setup.get("players", []))
	# 판 평균 트로피로 난이도 앞당김 (대전과 같은 식, docs/systems/match_difficulty.md). 혼자 판은 AI 동료가
	# 내 트로피라(서버 coop_delta 와 같은 가정) 평균 = 내 트로피, 온라인 판은 서버가 준 자리별 트로피.
	var avg := CoopRules.BattleRules.avg_trophy(_setup.get("players", []), float(TrophyStore.trophy()))
	$Board.diff_head = CoopRules.BattleRules.head_floors(avg)
	# AI 실력도 같은 평균으로 (docs/systems/coop_ai.md) — 혼자 판이면 내 트로피에 맞춘 AI 다
	$Board.set_ai_skill(avg, int(_setup.get("seed", 1)), _setup.get("players", []))
	var played := GameState.games_played
	if solo:
		$Board.diff_head = 0  # 내 트로피가 높아도 늘 같은 쉬운 판
		$Board.set_solo()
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
	if solo:
		GameState.games_played = played  # 업적 '플레이 횟수'에 넣지 않는다
		settings_panel.give_up_body = "SOLO_GIVE_UP_BODY"
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	coop = COOP_HUD.new()
	coop.board = board
	if solo:
		coop.count_text = "SOLO_START_LINE"
	layer.add_child(coop)
	see_btn = Button.new()
	see_btn.name = "SeeResult"
	see_btn.text = tr("BATTLE_SEE_RESULT")
	UiKit.btn_cta(see_btn, 34)
	see_btn.visible = false
	see_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_see_result())
	layer.add_child(see_btn)
	_build_voice(layer)
	_place_coop_hud()
	get_viewport().size_changed.connect(_place_coop_hud)
	board.cat_down.connect(_on_cat_down)
	if solo:
		solo_down = SOLO_DOWN.new()
		solo_down.name = "SoloDown"
		solo_down.revive_pressed.connect(_on_solo_revive)
		solo_down.quit_pressed.connect(_finish_solo.bind(0.0))
		$PopupLayer.add_child(solo_down)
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


## 음성 채팅 (2026-12-14 원더 "인게임 플레이중 유저들끼리 음성대화") — 사람과 이어진 판에서만.
## 마이크 버튼은 ⏸ 아래, 팀 줄 칸의 스피커를 누르면 그 사람 소리를 끈다. 설정 '음성 채팅'을 끄면 둘 다 없다.
func _build_voice(layer: CanvasLayer) -> void:
	if online == null or online.voice == null:
		return
	var v: Node = online.voice
	coop.voice = v
	coop.mute_pressed.connect(func(seat: int) -> void:
		Sfx.play("click")
		var off: bool = v.toggle_mute(seat)
		var nick := str((board.cats[seat] as Player).get("nick"))
		coop.toast(tr("VOICE_MUTED" if off else "VOICE_UNMUTED").format({"name": nick})))
	if not GameState.voice_chat:
		return
	mic_btn = VOICE_BTN.new()
	mic_btn.name = "MicButton"
	mic_btn.voice = v
	mic_btn.size = Vector2(96.0, 96.0)
	layer.add_child(mic_btn)
	mic_btn.toggled_mic.connect(func() -> void:
		Sfx.play("click")
		v.set_mic(not bool(v.get("mic_on"))))
	v.mic_changed.connect(func(on: bool) -> void:
		if on and not _mic_tip:
			_mic_tip = true
			coop.toast(tr("VOICE_MIC_ON_TIP")))
	v.mic_failed.connect(func() -> void: coop.toast(tr("VOICE_MIC_FAIL")))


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
	if room_id != "":
		_count = ROOM_GO
	board.is_paused = true
	if coop:
		coop.count = _count
		coop.count_word = "COOP_ROOM_GO" if room_id != "" else ""


## 협동 판 규칙 — 휴대폰 무한의 규칙 그대로, 블록은 늘 무작위(냥이만 조작).
func _rules_now() -> Dictionary:
	var r := super()
	r.simple = true
	r.turn = false
	r.aim = false
	r.no_float = true
	r.air_moves = true
	r.no_dash = true  # 좌우 대시 없음 (2026-12-17 원더) — 블록 옆으로 보내기는 장비 '냥냥 장풍'
	r.no_fever = true
	r.clear_floors = true
	r.no_spin = true
	r.bombs = true
	r.hazards = true  # 싱글 무한모드는 시간에 따라 하나씩 (coop_board._solo_step) · 가시 블록·번개·불덩이 (2026-12-09, docs/systems/hazards.md)
	r.weapons = true
	r.hard_jam = true  # 방해 막대 블록은 냥이가 못 부순다 — 폭탄으로만 (2026-12-11 원더)
	return r


func _best_floor() -> int:
	return SoloRecord.best() if solo else CoopRules.best()


func _can_suspend() -> bool:
	return false  # 협동 판은 저장해 두고 나갈 수 없다 (나가기 = 포기)


func _place_coop_hud() -> void:
	if coop == null:
		return
	if _land():
		_place_land()
		return
	var vp := get_viewport_rect().size
	var deck_top := vp.y - _deck_h
	# 왼쪽 띠: ⏸ → NEXT 판(+ NEXT 글자) → 아래 칸(싱글 = 지금 층 판, 서바이벌 = 마이크 → 팀 카드 넷)
	var nx := _next_rect()
	var below := nx.end.y + NEXT_LABEL_H + COL_AIR
	coop.column = true
	if solo:
		coop.strip = Rect2()
	else:
		var n := CoopRules.PLAYERS
		var team_y := below + (96.0 + COL_AIR if mic_btn != null else 0.0)
		coop.strip = Rect2(EDGE, team_y, COL_W, COOP_HUD.CARD_H * n + COOP_HUD.CARD_GAP * (n - 1))
	if solo:  # 지금 층 판 (순위가 층수라 혼자 판에서는 보여 준다)
		coop.floor_rect = Rect2(EDGE, below, nx.size.x, 132.0)
	var well := _well_rect()
	coop.center = Vector2(well.get_center().x, (board.portrait_top + deck_top) * 0.5)
	if mic_btn != null:  # NEXT 아래, 같은 띠 가운데
		var menu := $TouchControls.get_node_or_null("MenuButton") as Control
		if menu != null:
			mic_btn.size = menu.size
			mic_btn.position = Vector2(menu.position.x, below)
	coop.toast_y = board.portrait_top + 60.0
	if see_btn != null:
		# 탈락 상자(가운데 위 160·아래 140, coop_hud._draw) 바로 아래 — 틈 28
		see_btn.size = Vector2(320.0, 100.0)
		see_btn.position = Vector2(coop.center.x - 160.0, coop.center.y + 140.0 + 28.0)


# --- 세로 배치: 플레이 영역 넓히기 (2026-12-11 원더 "게임 플레이 화면 공간을 조금 더 확보") ---------
# 위: 계기판 줄이 없다(2026-12-11 원더 2차 "최고층·현재층 표시는 하지 말고 다음 블록만"). 우물이
#     화면 맨 위(안전 여백 아래)에서 시작한다. 지금 층·최고 층 카드, 층 +n 알림, 우물 속 최고 층 점선은 그리지 않는다.
#     SCORE · LINES 도 없다(판 순위는 층수·탈락 순서로 정한다 — 결과창이 보여 준다).
# 옆: ⏸ · NEXT 판 · (마이크 / 싱글은 지금 층 판)은 모두 왼쪽 띠 한 줄기에 서고, 우물은 그 오른쪽부터 화면 오른쪽 끝
#     가까이까지 가로를 꽉 채운다(2026-12-15 원더 3차 "Next 블록 UI 를 왼쪽으로 이동하여 영역 확보, 가로를 늘려서
#     플레이 화면 꽉 차게" — 1080 폭에서 칸 77 → 89px). 우물이 화면 가운데에서 오른쪽으로 비켜 서므로
#     카메라를 escape_board.portrait_shift_x 만큼 민다.
# 아래: 덱은 버튼 한 줄 높이(touch_layout.gd DECK_H_NO_SPIN)뿐. 팀 넷은 왼쪽 띠에 세로 아이콘 카드로 선다
#     (2026-12-15 원더 4차 "하단 캐릭터 정보 4인을 아이콘화해서 왼쪽에 상태 표시 — 세로 길이 확보", coop_hud.column).
# 값은 docs/systems/mobile_layout.md 2.1절, 간격은 docs/art/ui_spacing.md.
const EDGE := 14.0  # 화면 끝 ↔ 왼쪽 띠 칸(⏸·NEXT), 우물 테 ↔ 화면 오른쪽 끝
const COL_W := 112.0  # 왼쪽 띠 칸 폭 (NEXT 판 폭, ⏸ 96 은 이 안 가운데)
const WELL_AIR := 10.0  # 왼쪽 띠 칸 ↔ 우물 테
const COL_AIR := 20.0  # 왼쪽 띠 안 칸 사이 (⏸ ↔ NEXT ↔ 아래 칸)
const NEXT_LABEL_H := 34.0  # NEXT 판 아래 글자 줄 (틈 4 + 글자 30)
const WELL_TOP := 16.0  # 화면 위(안전 여백 아래) ↔ 우물 위 끝
const NEXT_H := 1.2  # NEXT 판 높이 = 폭 × 이 값
const COOP_MAX_ZOOM := 1.5  # 우물 배율 상한 (넓은 태블릿용) — 1080 폭 휴대폰은 폭에 맞춘 1.4(칸 89px)가 먼저 걸린다
const COOP_CAT_AT := 0.72  # 냥이가 서는 높이(덱 윗선까지의 비율) — 머리 위로 보이는 줄을 넉넉히 남긴다


func _layout_portrait() -> void:
	super()
	var vp := get_viewport_rect().size
	if _land():
		_layout_land()
		return
	if vp.y <= vp.x:
		return
	# 덱 = 버튼 한 줄뿐 — 팀 줄은 왼쪽 띠의 세로 카드로 옮겼다 (2026-12-15)
	board.portrait_deck = _deck_h
	var deck := $TouchControls.get_node_or_null("Deck") as Control
	if deck != null:
		deck.position = Vector2(0.0, vp.y - _deck_h)
		deck.size = Vector2(vp.x, _deck_h)
		deck.queue_redraw()
	_place_skip_button()
	milestone_label.offset_bottom = -_deck_h - 120.0
	# 우물: 화면 위 ~ 덱 위, 왼쪽 띠 오른쪽 ~ 화면 오른쪽 끝에 맞춘 배율 (상한 COOP_MAX_ZOOM)
	var frame := EscapeBoard.FRAME_OUT
	var fit := (vp.x - _left_w() - EDGE - frame * 2.0) / (EscapeBoard.COLS * EscapeBoard.CELL)
	_p_strip = false
	_p_scale = minf(fit, COOP_MAX_ZOOM)
	board.portrait_top = _safe.x + WELL_TOP
	board.portrait_zoom = _p_scale
	board.portrait_cat_at = COOP_CAT_AT
	board.set("portrait_shift_x", _well_rect().get_center().x - vp.x / 2.0)
	board.refit()
	_layout_coop_bar()
	_place_coop_hud()


## 왼쪽 띠 폭 (화면 끝 ~ 우물 테 바깥).
func _left_w() -> float:
	return EDGE + COL_W + WELL_AIR


## 우물 테 바깥 상자(화면 좌표, 가로만 뜻이 있다) — 왼쪽 띠 오른쪽에 붙고, 배율 상한에 걸리면 남는 폭의 가운데.
## Play PC 가로는 화면 가운데.
func _well_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var w := EscapeBoard.COLS * EscapeBoard.CELL * _p_scale + EscapeBoard.FRAME_OUT * 2.0
	if _land():
		return Rect2((vp.x - w) / 2.0, LAND_TOP, w, vp.y - LAND_TOP - LAND_BOTTOM)
	var room := vp.x - _left_w() - EDGE
	var x := _left_w() + maxf((room - w) / 2.0, 0.0)
	return Rect2(x, board.portrait_top, w, vp.y - _deck_h - board.portrait_top)


## NEXT 판 자리 — 왼쪽 띠, ⏸ 바로 아래.
func _next_rect() -> Rect2:
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	var top := _safe.x + WELL_TOP
	var y := (top + menu.size.y if menu != null else top + 96.0) + COL_AIR
	return Rect2(EDGE, y, COL_W, roundf(COL_W * NEXT_H))


func _layout_coop_bar() -> void:
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	var top := _safe.x + WELL_TOP
	if menu != null:  # ⏸ — 왼쪽 띠 맨 위, 칸 가운데
		menu.position = Vector2(EDGE + (COL_W - menu.size.x) / 2.0, top)
	# NEXT 판 하나만 — 카드 없이 남색 판(= 다음 블록)이 ⏸ 아래에 서고, 판 바로 아래 작은 NEXT 글자.
	var next_prev: Control = $UI/NextPreview
	var nx := _next_rect()
	var next_title: Label = $UI/NextTitle
	next_title.visible = true
	next_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_title.add_theme_font_size_override("font_size", 24)
	next_title.position = Vector2(nx.position.x, nx.end.y + 4.0)
	next_title.size = Vector2(nx.size.x, 30.0)
	next_prev.position = nx.position
	next_prev.size = nx.size
	next_prev.set("pad", 14.0)  # 좁은 띠라 판 안 여백을 줄여 블록을 키운다 (next_preview.gd)
	next_prev.queue_redraw()
	# 층수 표시는 없다 (원더 2026-12-11)
	for c: Control in [height_title, height_label, best_title, best_label, record_label,
			score_title, score_label, level_title, level_label, lines_title, lines_label]:
		c.visible = false
	if goal_meter != null:
		goal_meter.visible = false
	if fever_meter != null:
		fever_meter.visible = false


func _rebuild_hud_groups() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x and not _land():
		super()
		return
	hud_groups = []  # 계기판 카드 없음 — ⏸·NEXT 만 왼쪽 띠에 선다


func _process(delta: float) -> void:
	super(delta)
	_track_peaks()
	if see_btn != null:
		see_btn.visible = can_see_result()
	if mic_btn != null:
		mic_btn.visible = not _coop_done and online != null and not online.out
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
	if room_id != "":
		_ping_t += delta
		if _ping_t >= ROOM_PING:
			_ping_t = 0.0
			CoopServer.room_poll()  # 판 중에도 방 자리를 지킨다
	if _count > 0.0 and not settings_panel.visible:
		_count -= delta
		coop.count = maxf(_count, 0.0)
		if _count <= 0.0:
			board.is_paused = false
			Voice.say(GameState.selected_cat, "go", 0, true)  # 출발 한마디 — 내 냥이만 (voice.md 3절)


func _on_cat_down(seat: int) -> void:
	if seat >= 0 and seat < cat_downs.size():
		cat_downs[seat] = int(cat_downs[seat]) + 1
	if seat < board.cats.size() and board.cats[seat] == board.me:
		Voice.say(GameState.selected_cat, "down", 0, true)  # 내 냥이가 쓰러졌을 때만 (voice.md 3절)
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


## 내 냥이가 탈락했고 판은 아직 돈다 — [결과 보기]를 띄운다.
func can_see_result() -> bool:
	var me: Player = board.me
	return me != null and board.playing and not _coop_done and not _net_out \
			and board.out_place.has(int(me.get("seat")))


## [결과 보기] (2026-12-11 원더 "먼저 탈락되고 플레이 지켜보는 중에 결과화면으로 나갈 수 있게"):
## 내 순위는 탈락 때 이미 정해졌으니 판 끝을 기다리지 않고 정산·결과창을 연다. 온라인이면 판을 떠난다
## (남은 기기는 내 자리를 '나갔다'로 받는다 — 이미 탈락한 냥이라 판은 그대로, 방장이었으면 다음 사람이 잇는다).
## 여기 판은 그 자리에서 멈춘다. 남은 냥이의 순위는 그 순간 높이로 매긴 잠정 순위다.
func _see_result() -> void:
	if not can_see_result():
		return
	_left_early = true
	if online != null:
		online.leave()
		board.net_role = board.NET_OFF
		board.puppet = false
	board.is_paused = true
	_coop_done = true
	_finish_coop(0.0)


func _on_game_over() -> void:
	if _coop_done:
		return
	_coop_done = true
	if solo:
		# 부활은 한 판에 한 번, 광고(VIP 는 무료)가 지금 될 때만 — 안 되면 창 없이 결과로 (스테이지 부활 창과 같다)
		if _gave_up or solo_ups >= SoloRules.revives or not Bm.revive_ready():
			_finish_solo()
		else:
			_open_solo_down()
		return
	_finish_coop(NET_OUT_WAIT if _net_out else 0.9)


## 싱글 무한모드에서 쓰러졌다 — 쓰러진 모습을 잠깐 보여 주고 쓰러짐 창을 연다 (2026-12-12 원더 "죽었다는 표현을
## 해주고 다시 살아나게 해줘 (팝업으로)"). 판은 멈춰 있고, 고를 때까지 기다린다.
func _open_solo_down() -> void:
	var why := str(board.down_why.get(int(board.me.get("seat")), ""))
	var tw := create_tween()
	tw.tween_interval(SoloRules.DOWN_WAIT)
	tw.tween_callback(func() -> void: solo_down.open(why))


## [부활하기] — 광고를 끝까지 보면(VIP 는 바로) 가장 높은 블록 위에서 이어 한다 (2026-12-20 원더).
## 광고를 못 봤으면 결과로 (스테이지 부활과 같다).
func _on_solo_revive() -> void:
	var ok: bool = await Bm.claim_revive()
	if not is_inside_tree() or not _coop_done:
		return
	solo_down.close()
	if ok:
		solo_ups += 1
		GameState.revives += 1  # 업적 '부활' — 판이 끝날 때 저장된다
		_coop_done = false
		if board.solo_revive():
			return
		_coop_done = true
	_finish_solo(0.15)


## 싱글 판 끝 — 최고 층수만 남기고 서버 순위에 올린다. 골드·캔·경험치·트로피·카드·업적은 없다.
func _finish_solo(wait := 0.9) -> void:
	var sec := int(board.run_time)
	solo_floor = board.best_height
	var record := SoloRecord.note(solo_floor)
	SoloRecord.submit()  # 못 올리면 로비·순위 창에서 다시
	var pay := SoloReward.pay(solo_floor)  # 소량 골드·경험치, 하루 상한 (solo_endless.md 3절)
	Cloud.log_play("single", sec, solo_floor, 0, 1, GameState.selected_cat, _my_gear())  # 운영툴 지표
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void:
		coop.visible = false
		# 결과창 = 서바이벌과 같은 battle_result 틀에 싱글 갈래 (2026-12-25 UI/UX 2차 — 예전 death_popup 은 모양이 달랐다)
		var me := RESULT.Row.new()
		me.id = "me"
		me.nick = GameState.nickname
		me.is_me = true
		me.cat = GameState.selected_cat
		me.gear = _my_gear()
		me.rank = 1
		me.floors = solo_floor
		result.size = get_viewport_rect().size
		result.open([me], 1, 0, 0, {}, pay,
				{"solo": true, "floors": solo_floor, "best": SoloRecord.best(), "record": record,
				"time": sec, "note": tr("SOLO_REWARD_CAPPED") if pay.capped else "", "again": "POP_RETRY"}))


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
	var match_id: String = online.match_id if online != null else ""
	if friend or (match_id == "" and CoopLedger.CoopServer.available()):
		# 서버 판이 없는 판(대기룸 서버에 못 붙어 AI 셋과 한 판)은 서버가 트로피를 바꾸지 않는다
		# (ops/coop_submit_guard.sql, coop.md 8절) — 기기도 같이 0 으로 둬 결과창과 서버 값이 같게.
		trophy = 0
	if trophy != 0:
		TrophyStore.add(trophy)
	CoopLedger.end_match()  # 판 끝을 봤다 — 꼴찌 정산 기록을 지운다
	if friend and match_id == "":
		pass  # 친구 판인데 판 id 가 없다 — p_match 없이 올리면 서버가 최근 공개 판을 짐작해 트로피를 바꿀 수 있어 올리지 않는다
	else:
		CoopLedger.submit(floors, place, match_id)  # 못 올리면 남겨 두고 로비에서 다시 (서버가 꺼져 있으면 아무것도 하지 않는다)
	# 보상은 대전과 같다 (2026-12-09 원더 "대전, 협동 모두 같은 보상을 받도록 — 캐릭터"): 판 순위별 이번 주 대전
	# 냥이 카드(1위 2장 · 2위 1장, 주 30장까지 — 대전과 함께 센다). 판 수도 이번 주 멀티 판 수에 들어간다.
	var cards := BattleReward.award_match(place, false)
	if bool(cards.get("grade_up", false)):
		var q: Array = Engine.get_meta("battle_unlocks", []) if Engine.has_meta("battle_unlocks") else []
		q.append({"cat": str(cards.cat), "grade": int(cards.grade)})
		Engine.set_meta("battle_unlocks", q)  # 로비로 돌아가면 해금 팝업 (대전과 같다)
	# 판 순위 골드·경험치 — 대전과 같은 표 (2026-12-10 원더). 금 블록 몫은 판 중에 이미 지갑에 들어갔다.
	# 2026-12-16 원더: 순위 골드는 반으로 + 내가 오른 최고 층만큼 골드 (팀 기록이 아니라 내 냥이의 최고 층).
	var seat: int = board.cats.find(board.me)
	var my_floors: int = int(peaks[seat]) if seat >= 0 and seat < peaks.size() else floors
	var pay := BattleReward.pay_match(place, false, my_floors)
	GameState.save_game()
	Cloud.log_play("multi", int(board.run_time),
			int(peaks[seat]) if seat >= 0 and seat < peaks.size() else floors, place,
			int(online.humans) if online != null else 1, GameState.selected_cat, _my_gear())  # 운영툴 지표
	if wait < 0.0:
		return
	# 결과창 = 대전 결과창(battle_result.gd)에 협동 갈래 — 순위 발표 · 트로피 · 냥이 카드 · 골드·경험치가 차례로 (2026-12-10)
	var rows := result_rows(place)
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void:
		if not board.playing or _left_early:
			coop.visible = false  # 팀 줄이 결과창 위로 올라오지 않게
			result.size = get_viewport_rect().size
			result.open(rows, place, trophy_before, trophy, cards, pay,
					{"coop": true, "floors": floors, "record": record,
					"again": "COOP_ROOM_BACK" if room_id != "" else "POP_RETRY",
					"auto_again": ROOM_BACK_AUTO if room_id != "" else 0.0}))


## 이 판에서 내 냥이가 든 장비 ("장비id:레벨", 맨손이면 "") — 운영툴 지표용.
func _my_gear() -> String:
	var me: Player = board.me
	if me == null:
		return ""
	return Weapons.gear_code(str(me.call("_held_id")), int(me.call("_held_lv")))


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
		r.gear = Weapons.gear_code(str(c.call("_held_id")), int(c.call("_held_lv")))  # 판에서 든 장비 그대로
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
	if _left_early:
		# [결과 보기]로 먼저 나옴 — 아직 버티는 냥이는 그 순간 높이 순으로 1위부터 잠정 순위(같은 층이면 자리 순)
		var live: Array = []
		for r: RefCounted in out:
			if not board.out_place.has(int(str(r.id).trim_prefix("seat"))):
				live.append(r)
		live.sort_custom(func(a: RefCounted, b: RefCounted) -> bool:
			return a.floors > b.floors if a.floors != b.floors else str(a.id) < str(b.id))
		for k in live.size():
			live[k].rank = k + 1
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
	# 하루 플레이 횟수 (2026-12-13 원더, play_limit.md): 오늘 판이 없으면 로비로 — 로비가 그 모드의 충전 창을 연다.
	# 대기룸 판이면 방에서도 나간다(빈자리는 서버가 AI 로 채운다).
	var mode: int = Bm.PLAY_SINGLE if solo else Bm.PLAY_MULTI
	if not Bm.play_ok(mode):
		GameState.save_game()
		Bm.out_mode = mode
		(load(TITLE_MOBILE) as GDScript).call("set_return_kind", "coop")
		_to_title()
		return
	if solo:  # 혼자라 매칭 없이 곧바로 새 판
		Bm.use_play(Bm.PLAY_SINGLE)
		Engine.set_meta("coop_setup", SoloRules.setup())
		preload("res://core/scripts/scene_fade.gd").go(get_tree(), SCENE)  # 짧은 페이드 (12-25 UI/UX 3차)
		return
	# [다시 도전] = 동료를 새로 찾는다 (2026-12-10 — 협동도 매칭). 로비 멀티 탭에서 곧바로 매칭을 연다.
	# 대기룸 판이면 [대기룸으로] — 같은 길로 로비가 대기 화면을 열고, 서버가 같은 방으로 돌려 보낸다 (2026-12-13).
	GameState.save_game()
	if online != null:
		online.leave()
	Engine.set_meta("coop_rematch", true)
	(load(TITLE_MOBILE) as GDScript).call("set_return_kind", "coop")
	preload("res://core/scripts/scene_fade.gd").go(get_tree(), "res://core/scenes/boot.tscn")


func _to_title() -> void:
	if online != null:
		online.leave()
	if room_id != "":
		CoopServer.room_leave()  # [로비로] = 대기룸에서도 나간다
		if friend:
			CrazyGames.left_room()
		room_id = ""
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


## 기록 갱신 — 세로 협동은 층수를 보이지 않으므로 기록 갱신 줄도 띄우지 않는다 (결과창이 알린다).
func _show_new_record() -> void:
	if solo:
		if SoloRecord.best() > 0 and coop != null:  # 첫 판은 모든 층이 기록이라 알리지 않는다
			coop.toast(tr("POP_NEW_RECORD"))
		return
	super()
	var vp := get_viewport_rect().size
	if vp.y > vp.x or _land():
		record_label.visible = false


## 층 +n 알림 — 지금 층 숫자 옆에 붙던 것이라 세로 협동에는 없다.
func _spawn_floor_popup(delta_floors: int) -> void:
	var vp := get_viewport_rect().size
	if vp.y > vp.x or _land():
		return
	super(delta_floors)


## 다시 하기 — 부모가 큰 층수 카드를 되살리므로 세로 협동은 다시 접는다.
func _hide_result_hud() -> void:
	super()
	if _land() and user_hud != null:  # 가로 PC: 판 위 프로필 카드는 결과창 때만 (세로와 같다)
		user_hud.visible = false
		user_hud.show_wallet = false
	var vp := get_viewport_rect().size
	if vp.y > vp.x or _land():
		height_title.visible = false
		height_label.visible = false
		hud_groups = []
		if is_instance_valid(hud_cards):
			hud_cards.queue_redraw()


# --- PC용 Google Play Games 가로 (2026-12-16 원더 "추천안대로 진행", docs/systems/play_pc.md 11절) ----------
# 휴대폰과 같은 판(서버·규칙·랭킹을 같이 쓴다)이라 **보이는 줄 수도 휴대폰 세로와 같게** 우물 배율을 정한다
# (더 많이 보이면 PC 쪽이 유리해진다). 우물은 화면 가운데에 위아래를 꽉 채워 서고,
# 왼쪽 = NEXT 판 + 팀 카드 넷(싱글은 지금 층 판), 오른쪽 = ⏸ · 마이크 · 무기 버튼 + 아래 키 안내 카드.
# SCORE·LINES 계기판 카드와 판 위 프로필(Lv) 카드는 없다 — 프로필 카드는 결과창 때만 뜬다(세로와 같다).
const LAND_TOP := 20.0  # 화면 위 ↔ 우물 위 끝
const LAND_BOTTOM := 20.0  # 우물 아래 끝 ↔ 화면 아래
const LAND_GAP := 40.0  # 우물 테 ↔ 옆 칸
const LAND_COL_W := 150.0  # 왼쪽 칸(NEXT 판·팀 카드) 폭
const LAND_BTN := 104.0  # 오른쪽 ⏸·마이크 버튼
const LAND_SKILL := 140.0  # 오른쪽 무기 버튼
const LAND_EDGE := 40.0  # 키 안내 카드 ↔ 화면 오른쪽·아래 끝
const LAND_HINT_K := 1.15  # 키 안내 카드 배율 (카드 552×152 → 635×175)
const PORTRAIT_REF := Vector2(1080.0, 1920.0)  # 보이는 줄 수를 맞출 휴대폰 세로 인게임 화면
var _land_vp := Vector2.ZERO  # 마지막으로 가로 배치를 낸 화면 크기 (창 크기를 바꾸면 다시 낸다)


## Play PC 가로 화면인가 (휴대폰 세로·스팀 가로는 거짓).
func _land() -> bool:
	var vp := get_viewport_rect().size
	return ScreenFit.landscape and vp.x >= vp.y


## 휴대폰 세로(PORTRAIT_REF) 서바이벌 판에서 우물이 보여 주는 줄 수 — `_layout_portrait()` 의 배율 식 그대로.
func _portrait_rows() -> float:
	var frame := EscapeBoard.FRAME_OUT
	var z := minf((PORTRAIT_REF.x - _left_w() - EDGE - frame * 2.0) / (EscapeBoard.COLS * EscapeBoard.CELL),
			COOP_MAX_ZOOM)
	var h := PORTRAIT_REF.y - TouchLayout.deck_h() - WELL_TOP
	return h / (EscapeBoard.CELL * z)


## 가로 우물 배율 — 위아래를 꽉 채우고 휴대폰과 같은 줄 수가 보이게.
func _layout_land() -> void:
	var vp := get_viewport_rect().size
	_land_vp = vp
	var z := (vp.y - LAND_TOP - LAND_BOTTOM) / (_portrait_rows() * EscapeBoard.CELL)
	# 아주 넓지 않은 창(4:3 등)에서 옆 칸이 들어갈 자리는 남긴다
	var side := LAND_COL_W + LAND_GAP + 24.0
	var max_w := vp.x - side * 2.0 - EscapeBoard.FRAME_OUT * 2.0
	z = clampf(minf(z, max_w / (EscapeBoard.COLS * EscapeBoard.CELL)), 0.4, COOP_MAX_ZOOM)
	_p_strip = false
	_p_scale = z
	_deck_h = LAND_BOTTOM
	board.set("fit_land", true)
	board.portrait_top = LAND_TOP
	board.portrait_deck = LAND_BOTTOM
	board.portrait_zoom = z
	board.portrait_cat_at = COOP_CAT_AT
	board.set("portrait_shift_x", 0.0)
	board.refit()
	if _backdrop != null:
		_backdrop.size = vp
		_backdrop.queue_redraw()
	_place_coop_hud()


func _place_land() -> void:
	var vp := get_viewport_rect().size
	if not _land_vp.is_equal_approx(vp):
		_layout_land()  # 창 크기가 바뀌었다 — 배율부터 다시 (끝에 다시 여기로 온다)
		return
	var well := _well_rect()
	var lx := well.position.x - LAND_GAP - LAND_COL_W
	var rx := well.end.x + LAND_GAP
	# 왼쪽: NEXT 판 + 글자
	var next_title: Label = $UI/NextTitle
	var next_prev: Control = $UI/NextPreview
	var nx := Rect2(lx, LAND_TOP, LAND_COL_W, roundf(LAND_COL_W * NEXT_H))
	next_title.visible = true
	next_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_title.add_theme_font_size_override("font_size", 24)
	next_title.position = Vector2(nx.position.x, nx.end.y + 4.0)
	next_title.size = Vector2(nx.size.x, 30.0)
	next_prev.position = nx.position
	next_prev.size = nx.size
	next_prev.set("pad", 16.0)
	next_prev.queue_redraw()
	for c: Control in [height_title, height_label, best_title, best_label, record_label,
			score_title, score_label, level_title, level_label, lines_title, lines_label, goal_label]:
		c.visible = false
	if goal_meter != null:
		goal_meter.visible = false
	if fever_meter != null:
		fever_meter.visible = false
	hud_groups = []
	hud_dividers.clear()  # 계기판 열의 구분선도 없다
	if is_instance_valid(hud_cards):
		hud_cards.queue_redraw()
	# 왼쪽 아래: 팀 카드 넷 (싱글 = 지금 층 판)
	var below := nx.end.y + NEXT_LABEL_H + COL_AIR
	coop.column = true
	if solo:
		coop.strip = Rect2()
		coop.floor_rect = Rect2(lx, below, LAND_COL_W, 132.0)
	else:
		var n := CoopRules.PLAYERS
		coop.strip = Rect2(lx, below, LAND_COL_W, COOP_HUD.CARD_H * n + COOP_HUD.CARD_GAP * (n - 1))
	coop.center = well.get_center()
	coop.toast_y = LAND_TOP + 60.0
	# 오른쪽: ⏸ → 마이크 → 무기 버튼
	var y := LAND_TOP
	var menu := $TouchControls.get_node_or_null("MenuButton") as Control
	if menu != null:
		menu.size = Vector2(LAND_BTN, LAND_BTN)
		menu.position = Vector2(rx, y)
		y += LAND_BTN + COL_AIR
	if mic_btn != null:
		mic_btn.size = Vector2(LAND_BTN, LAND_BTN)
		mic_btn.position = Vector2(rx, y)
		y += LAND_BTN + COL_AIR
	skill_land = Rect2(rx, y + 8.0, LAND_SKILL, LAND_SKILL)
	_layout_skill()
	# 오른쪽 아래: 키 안내 카드
	if key_hint != null:
		# PC 모니터 거리에서 읽히게 키운다 — 오른쪽 칸 폭을 넘지 않게
		var k := minf(LAND_HINT_K, (vp.x - rx - 16.0) / maxf(key_hint.size.x, 1.0))
		key_hint.scale = Vector2(k, k)
		var hs := key_hint.size * k
		key_hint.position = Vector2(maxf(rx, vp.x - LAND_EDGE - hs.x), vp.y - LAND_EDGE - hs.y)
		key_hint.queue_redraw()
	if see_btn != null:
		see_btn.size = Vector2(320.0, 100.0)
		see_btn.position = Vector2(coop.center.x - 160.0, coop.center.y + 140.0 + 28.0)
	if user_hud != null and not death_popup.visible and not (result != null and result.visible):
		user_hud.visible = false
