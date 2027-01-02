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

var feedback: Node2D
var coop: Control  # coop_hud.gd
var solo := false  # 싱글 무한모드 — 혼자·쉽게 시작해 점점 어려움·최고 층수 순위·소량 보상 (2026-12-12 원더, docs/systems/solo_endless.md)
var _solo_record := false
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


func _make_settings_panel() -> Control:
	if _land() or CRAZY.desktop():
		return super()
	var view := preload("res://mobile/coop/play_pause.gd").new()
	view.game = self
	return view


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
	milestone_label.add_theme_font_override("font",preload("res://shared/assets/fonts/meadow_font.tres"))
	milestone_label.add_theme_color_override("font_color",Color("ffe139"))
	milestone_label.add_theme_color_override("font_outline_color",Color("091445"))
	milestone_label.add_theme_constant_override("outline_size",18)
	milestone_label.add_theme_color_override("font_shadow_color",Color("091445"))
	milestone_label.add_theme_constant_override("shadow_offset_y",7)
	$UI/NextPreview.set("block_tiles", PlayArt.TILES)
	if solo:
		GameState.games_played = played  # 업적 '플레이 횟수'에 넣지 않는다
		settings_panel.give_up_body = "SOLO_GIVE_UP_BODY"
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	coop = COOP_HUD.new()
	coop.board = board
	if solo or board.cats.size() == 4:
		feedback = preload("res://mobile/coop/play_feedback.gd").new()
		board.add_child(feedback)
	board.connect("clear_reward", coop.show_clear)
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
		death_popup.solo_view = preload("res://mobile/coop/solo_result.gd").new()
		death_popup.add_child(death_popup.solo_view)
		death_popup.move_child(death_popup.solo_view,death_popup._lvup.get_index())
		death_popup.get_node("ResultDim").color = Color("06133ab8")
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
	add_child(preload("res://mobile/coop/camera_follow.gd").new())
	# Last child receives drags before the slide-in buttons.
	add_child(preload("res://mobile/coop/camera_peek.gd").new())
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
		_milestone_pending = false
		coop.reset_rewards()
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
	board.set("use_reward_hud", not _land())
	if _land():
		coop.top_unit = 0.0
		_place_land()
		return
	var vp := get_viewport_rect().size
	var unit := _unit()
	coop.has_mic = mic_btn != null
	coop.top_unit = unit
	coop.top_origin = Vector2((vp.x - 390.0 * unit) / 2.0, _safe.x)
	coop.column = false
	coop.floor_rect = Rect2()
	coop.strip = Rect2() if solo else Rect2(coop.top_origin + Vector2(131, 3) * unit, Vector2(168, 58) * unit)
	coop.center = Vector2(vp.x / 2.0, (board.portrait_top + vp.y - _deck_h) / 2.0)
	if mic_btn != null:
		mic_btn.size = Vector2.ONE * 38.0 * unit
		mic_btn.position = coop.top_origin + Vector2(89, 13) * unit
	coop.toast_y = board.portrait_top + 60.0
	if see_btn != null:
		# 탈락 상자(가운데 위 160·아래 140, coop_hud._draw) 바로 아래 — 틈 28
		FinishUI.key(see_btn,true,unit)
		see_btn.size = Vector2(125,50)*unit
		see_btn.position = Vector2(vp.x/2+45*unit,vp.y-_safe.y-80*unit)
		coop.watch_bottom = vp.y-_safe.y


# Legacy camera dimensions still define spawn/top-out and landscape parity.
const PlayArt := preload("res://mobile/coop/play_art.gd")
var _top_bg: ColorRect


func _build_backdrop() -> void:
	super()
	if not _land() and _backdrop != null:
		var sky := ColorRect.new()
		sky.color = Color("c7dff3")
		sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_backdrop.add_child(sky)
		sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _launch_handoff(type: String) -> void:
	# A spawn point can now be behind the HUD. Never fly through labels.
	if not _land() and board.portrait_top > 0.0:
		return
	super(type)

func _unit() -> float:
	var vp := get_viewport_rect().size
	return minf(vp.x / 390.0, (vp.y - _safe.x - _safe.y) / 690.0)


const PlayLayout := preload("res://mobile/ui/play_layout.gd")

func _modern_layout() -> bool:
	return GameState.touch_layout.is_empty() or GameState.touch_layout.has(PlayLayout.MARK)

func _play_buttons() -> bool:
	var vp := get_viewport_rect().size
	return vp.y > vp.x and not _land() and not replaying and not CRAZY.desktop() and GameState.touch_scheme == GameState.TOUCH_BUTTONS


func _layout_touch(dy: float) -> void:
	super(dy)
	var active := _play_buttons()
	var vp := get_viewport_rect().size
	var u := _unit()
	var layout := PlayLayout.read(GameState.touch_layout)
	for key: String in ["MovePad", "JumpButton", "Deck", "MenuButton"]:
		var node = $TouchControls.get_node(key)
		node.play_painter = PlayArt.paint if active or (key=="MenuButton" and not _land()) else Callable()
		node.queue_redraw()
		if active and _modern_layout() and key in PlayLayout.KEYS:
			var r := PlayLayout.rect(layout,PlayLayout.KEYS.find(key),Vector2(vp.x/2,vp.y-_safe.y),u)
			node.position = r.position
			node.size = r.size


# Fix the denominator at the start of each cooldown. In particular, the
# initial 16s bomb countdown must not restart its ring at the 14s reuse time.
var skill_span := 0.0

func _update_skill_button() -> void:
	if board != null and board.treats != null:
		board.treats.button = _skill_btn
	if _skill_btn == null or not _skill_btn.visible:
		return
	var left := board.weapon_cd
	if left <= 0.0:
		skill_span = 0.0
	elif skill_span <= 0.0 or (_skill_cool_seen >= 0.0 and left > _skill_cool_seen):
		skill_span = Weapons.cooldown(board.weapon_id, board.weapon_lv)
		if left > skill_span:
			skill_span = Weapons.start_cooldown(board.weapon_id, board.weapon_lv)
	# A sub-frame remainder must never leave a 1 on a ready button.
	if left == 0.0 and _skill_cool_seen > 0.0 and is_equal_approx(left,_skill_cool_seen):
		_skill_cool_seen = 0.001
	super()
	if skill_span > 0.0:
		_skill_btn.set("cool",clampf(left / skill_span,0.0,1.0))


func _layout_skill() -> void:
	super()
	if _skill_btn == null:
		return
	var active := _play_buttons()
	_skill_btn.set("play_painter", PlayArt.paint if active else Callable())
	if active and _modern_layout():
		var vp := get_viewport_rect().size
		var r := PlayLayout.rect(PlayLayout.read(GameState.touch_layout),1,Vector2(vp.x/2,vp.y-_safe.y),_unit())
		_skill_btn.position = r.position
		_skill_btn.size = r.size


const EDGE := 14.0  # 화면 끝 ↔ 왼쪽 띠 칸(⏸·NEXT), 우물 테 ↔ 화면 오른쪽 끝
const COL_W := 112.0  # 왼쪽 띠 칸 폭 (NEXT 판 폭, ⏸ 96 은 이 안 가운데)
const WELL_AIR := 10.0  # 왼쪽 띠 칸 ↔ 우물 테
const COL_AIR := 20.0  # 왼쪽 띠 안 칸 사이 (⏸ ↔ NEXT ↔ 아래 칸)
const NEXT_LABEL_H := 34.0  # NEXT 판 아래 글자 줄 (틈 4 + 글자 30)
const BELOW_FEET_ROWS := 4.0
const WELL_TOP := 16.0  # 화면 위(안전 여백 아래) ↔ 우물 위 끝
const NEXT_H := 1.2  # NEXT 판 높이 = 폭 × 이 값
const COOP_MAX_ZOOM := 1.5  # 우물 배율 상한 (넓은 태블릿용) — 1080 폭 휴대폰은 폭에 맞춘 1.4(칸 89px)가 먼저 걸린다
const COOP_CAT_AT := 0.72  # 냥이가 서는 높이(덱 윗선까지의 비율) — 머리 위로 보이는 줄을 넉넉히 남긴다


func _layout_portrait() -> void:
	super()
	var vp := get_viewport_rect().size
	if _land():
		board.rules_zoom = 0.0
		if _top_bg != null:
			_top_bg.size = Vector2.ZERO
		$UI/NextPreview.set("caption_h", 0.0)
		_layout_land()
		return
	if vp.y <= vp.x:
		return
	var u := _unit()
	if _play_buttons() and _modern_layout():
		_deck_h = PlayLayout.height(PlayLayout.read(GameState.touch_layout)) * u + _safe.y
	board.portrait_deck = _deck_h
	var deck := $TouchControls.get_node_or_null("Deck") as Control
	if deck != null:
		deck.position = Vector2(0.0, vp.y - _deck_h)
		deck.size = Vector2(vp.x, _deck_h)
		deck.queue_redraw()
	_place_skip_button()
	milestone_label.offset_bottom = -_deck_h - 120.0
	# Keep the leader-based spawn and top-out camera independent of the visible board.
	var frame := EscapeBoard.FRAME_OUT
	var fit := (vp.x - _left_w() - EDGE - frame * 2.0) / (EscapeBoard.COLS * EscapeBoard.CELL)
	board.rules_zoom = minf(fit, COOP_MAX_ZOOM)
	board.rules_top = _safe.x + WELL_TOP
	board.rules_deck = TouchLayout.deck_h() + _safe.y
	board.rules_at = COOP_CAT_AT
	_p_strip = false
	board.portrait_top = _safe.x + 64.0 * u
	var bottom := vp.y - _deck_h
	# Match CoopBoard._endless_top_row() for a grounded leader. Measure from
	# grid-aligned feet, so ceil(top / CELL) becomes floor(distance / CELL).
	# Use layout values only: jumps, lead changes and spawn clearance must not zoom the board.
	var rules_center: float = (vp.y - board.rules_deck + 30.0) * COOP_CAT_AT
	var headroom: float = (rules_center - board.rules_top) / maxf(board.rules_zoom, 0.05) + Player.SIZE * 0.5
	var rows_above := maxf(1.0, floorf(headroom / EscapeBoard.CELL))
	var cell := minf((bottom - board.portrait_top) / (rows_above + BELOW_FEET_ROWS),
			(vp.x - 2 * frame) / EscapeBoard.COLS)
	_p_scale = cell / EscapeBoard.CELL
	board.portrait_zoom = _p_scale
	board.portrait_cat_at = (bottom - BELOW_FEET_ROWS * cell - Player.SIZE * 0.5 * _p_scale) / (bottom + 30.0)
	board.portrait_shift_x = 0.0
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
	return Rect2((vp.x - w) / 2.0, board.portrait_top, w, vp.y - _deck_h - board.portrait_top)


func _layout_coop_bar() -> void:
	var u := _unit()
	var vp := get_viewport_rect().size
	var base := Vector2((vp.x - 390.0 * u) / 2.0, _safe.x)
	if _top_bg == null:
		_top_bg = ColorRect.new()
		_top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top_bg.color = Color("f2f7ff")
		$UI.add_child(_top_bg)
		$UI.move_child(_top_bg, 0)
	_top_bg.size = Vector2(vp.x, board.portrait_top)
	var menu := $TouchControls/MenuButton as Control
	menu.position = base + Vector2(3, 10) * u
	menu.size = Vector2.ONE * 44 * u
	var preview := $UI/NextPreview as Control
	preview.position = base + Vector2(306, 6) * u
	preview.size = Vector2(74, 52) * u
	preview.set("pad", 6.0 * u)
	preview.set("caption_h", 14.0 * u)
	preview.queue_redraw()
	$UI/NextTitle.visible = false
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
	hud_groups = []  # 게임별 HUD에서 표시


# Keep the original audio and flash. Only sequence the center label.
var _milestone_pending := false

func _pop_milestone() -> void:
	if coop != null and coop.top_unit > 0 and (coop.center_busy() or board.floor_pop_age == 0.0):
		_milestone_pending = true
		return
	_milestone_pending = false
	super()

func _process(delta: float) -> void:
	super(delta)
	if coop != null and coop.center_busy():
		milestone_label.visible = false
	elif _milestone_pending and board.playing and not board.is_paused and not _coop_done:
		_pop_milestone()
	_track_peaks()
	if see_btn != null:
		see_btn.visible = can_see_result()
		if see_btn.visible and coop.top_unit>0:
			$TouchControls.visible = false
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
			coop.out_notice(seat, str(c.get("nick")), int(board.out_place[seat]))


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
	# 관전 중에는 결과 보기와 관전 대상 선택을 유지하고 플레이 단축키만 막는다.
	if can_see_result() and (event.is_action_pressed("pause") or event.is_action_pressed("to_title") or event.is_action_pressed("restart")):
		get_viewport().set_input_as_handled()
		return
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
		if board.watch != seat:
			Sfx.play_local("click", 0.94, linear_to_db(0.44))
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
	settings_panel.hide()
	if solo:
		# 부활은 한 판에 한 번, 광고(VIP 는 무료)가 지금 될 때만 — 안 되면 창 없이 결과로 (스테이지 부활 창과 같다)
		coop.show_down_hint = not _gave_up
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
	tw.tween_callback(func() -> void:
		coop.show_down_hint = false
		coop.queue_redraw()
		solo_down.open(why, board.best_height))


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


## 싱글 판 끝 — 최고 층수를 올리고 한도 내에서 골드와 경험치를 한 번만 지급한다.
func _finish_solo(wait := 0.9) -> void:
	var sec := int(board.run_time)
	solo_floor = board.best_height
	var record := SoloRecord.note(solo_floor)
	_solo_record = record
	SoloRecord.submit()  # 못 올리면 로비·순위 창에서 다시
	var pay := SoloReward.pay(solo_floor)  # 소량 골드·경험치, 하루 상한 (solo_endless.md 3절)
	Cloud.log_play("single", sec, solo_floor, 0, 1, GameState.selected_cat, _my_gear())  # 운영툴 지표
	if user_hud:
		user_hud.hold(int(pay.gold_from), int(pay.xp_from))  # 연출이 끝날 때까지 판 전 값
	var cols := [[tr("SOLO_STAT_FLOOR"), tr("HUD_FLOOR").format({"n": solo_floor})],
			[tr("SOLO_STAT_BEST"), tr("HUD_FLOOR").format({"n": SoloRecord.best()})],
			[tr("SOLO_STAT_TIME"), "%d:%02d" % [sec / 60, sec % 60]]]
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void:
		coop.visible = false
		if user_hud:
			_reveal_user_hud()
		death_popup.solo_view.show_stats(solo_floor,SoloRecord.best(),sec,record,pay)
		_fade_result(death_popup)
		death_popup.open("", record, tr("SOLO_REWARD_CAPPED") if pay.capped else "", tr("SOLO_RESULT_TITLE"), "", pay, cols))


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
	# 포기는 순위만 4위로 표시하고 주간 보상 판수와 종료 보상에서 제외한다.
	var cards := BattleReward.award_match(place, _gave_up)
	if bool(cards.get("grade_up", false)):
		var q: Array = Engine.get_meta("battle_unlocks", []) if Engine.has_meta("battle_unlocks") else []
		q.append({"cat": str(cards.cat), "grade": int(cards.grade)})
		Engine.set_meta("battle_unlocks", q)  # 로비로 돌아가면 해금 팝업 (대전과 같다)
	# 판 순위 골드·경험치 — 대전과 같은 표 (2026-12-10 원더). 금 블록 몫은 판 중에 이미 지갑에 들어갔다.
	# 2026-12-16 원더: 순위 골드는 반으로 + 내가 오른 최고 층만큼 골드 (팀 기록이 아니라 내 냥이의 최고 층).
	var seat: int = board.cats.find(board.me)
	var my_floors: int = int(peaks[seat]) if seat >= 0 and seat < peaks.size() else floors
	var pay := BattleReward.pay_match(place, _gave_up, my_floors)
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
			_fade_result(result)
			result.open(rows, place, trophy_before, trophy, cards, pay,
					{"coop": true, "floors": floors, "record": record, "early": _left_early, "forfeit": _gave_up, "match": match_id,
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


# Keep the last result across the intermediate boot scene. This layer owns
# the snapshot, never a reference to the old scene or its game state.
class RetryCover extends CanvasLayer:
	const Motion := preload("res://core/scripts/ui_motion.gd")
	var solo_target := false
	var still := TextureRect.new()
	var elapsed := 0.0

	func _ready() -> void:
		layer = 120
		process_mode = Node.PROCESS_MODE_ALWAYS
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(still)
		still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(delta: float) -> void:
		elapsed += delta
		var scene := get_tree().current_scene
		# A failed load, cancelled match or unexpected modal must not block input.
		if elapsed > 2.0:
			queue_free()
			return
		if scene == null or not scene.is_node_ready():
			return
		if solo_target:
			if scene.scene_file_path != SCENE:
				return
			if scene._play_buttons():
				var jump := scene.get_node_or_null("TouchControls/JumpButton") as Control
				if jump == null or not jump.is_visible_in_tree() or jump.size.x <= 0:
					return
		else:
			var match_ui := scene.get_node_or_null("UI/Matching") as Control
			if match_ui == null or not match_ui.is_visible_in_tree() or match_ui.modulate.a < 1.0:
				return
		set_process(false)
		await RenderingServer.frame_post_draw
		if Motion._skip():
			queue_free()
			return
		still.texture = null
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shade := ColorRect.new()
		shade.color = Color(0.067, 0.141, 0.267, 0.53)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fade := create_tween()
		fade.tween_property(shade, "modulate:a", 0.0, 0.13)
		fade.tween_callback(queue_free)


var _retry_started := false

func _cover_retry() -> void:
	_retry_started = true
	if DisplayServer.get_name() == "headless":
		return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	var cover := RetryCover.new()
	cover.name = "RetryCover"
	cover.solo_target = solo
	cover.still.texture = ImageTexture.create_from_image(image)
	get_tree().root.add_child(cover)


func _restart() -> void:
	if _retry_started:
		return
	if not solo and Engine.has_meta("battle_unlocks"):
		_to_title()
		return
	# 하루 플레이 횟수 (2026-12-13 원더, play_limit.md): 오늘 판이 없으면 로비로 — 로비가 그 모드의 충전 창을 연다.
	# 대기룸 판이면 방에서도 나간다(빈자리는 서버가 AI 로 채운다).
	var mode: int = Bm.PLAY_SINGLE if solo else Bm.PLAY_MULTI
	if not Bm.play_ok(mode):
		GameState.save_game()
		Bm.out_mode = mode
		(load(TITLE_MOBILE) as GDScript).call("set_return_kind", "coop")
		_to_title()
		return
	if solo or room_id == "":
		_cover_retry()
	if solo:  # 혼자라 매칭 없이 곧바로 새 판
		Bm.use_play(Bm.PLAY_SINGLE)
		Engine.set_meta("coop_setup", SoloRules.setup())
		get_tree().change_scene_to_file(SCENE)
		return
	# [다시 도전] = 동료를 새로 찾는다 (2026-12-10 — 협동도 매칭). 로비 멀티 탭에서 곧바로 매칭을 연다.
	# 대기룸 판이면 [대기룸으로] — 같은 길로 로비가 대기 화면을 열고, 서버가 같은 방으로 돌려 보낸다 (2026-12-13).
	GameState.save_game()
	if online != null:
		online.leave()
	Engine.set_meta("coop_rematch", true)
	(load(TITLE_MOBILE) as GDScript).call("set_return_kind", "coop")
	get_tree().change_scene_to_file("res://core/scenes/boot.tscn")


func _to_title() -> void:
	if solo and _solo_record and death_popup.visible:
		Engine.set_meta("solo_record_return",solo_floor)
	if not solo and result!=null and result.visible and not Engine.has_meta("battle_unlocks"):
		Engine.set_meta("survival_return",true)
	if online != null:
		online.leave()
	if room_id != "":
		CoopServer.room_leave()  # [로비로] = 대기룸에서도 나간다
		if friend:
			CrazyGames.left_room()
		room_id = ""
	super()


func _give_up() -> void:
	if can_see_result():
		settings_panel.close()
		return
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
			coop.record_notice(board.best_height)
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
		board.rules_zoom = 0.0
		if _top_bg != null:
			_top_bg.size = Vector2.ZERO
		$UI/NextPreview.set("caption_h", 0.0)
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

const FinishUI := preload("res://mobile/ui/meadow_finish.gd")
func _show_milestone(floors: int) -> void:
	if not solo and coop!=null and coop.top_unit>0 and can_see_result():
		Sfx.play("milestone")
		coop.toast(_milestone_text(floors), true)
		_screen_flash(0.22 if floors%50==0 else 0.14)
		return
	super(floors)

func _fade_result(view: Control) -> void:
	if feedback == null: return
	view.modulate.a = 0.0
	view.create_tween().set_trans(Tween.TRANS_SINE).tween_property(view,"modulate:a",1.0,0.205)
