extends "res://core/scripts/main.gd"
## 협동 판 — 모바일 무한의 계단 인게임(main.gd)을 그대로 쓰고 판만 coop_board.gd 로 바꾼다.
## 판 설정은 Engine 메타 "coop_setup"(없으면 나 + AI 동료 셋, coop_rules.offline_setup).
## 1단계(2026-12-09)는 오프라인 — 2단계에서 방장 권한 동기화로 사람끼리 잇는다(docs/systems/coop.md 6절).
## 결과: 판 순위(탈락 순서 — CoopRules.final_place) → 트로피(대전과 같은 식, 멀티 트로피) + 대전과 같은 보상
## (이번 주 대전 냥이 카드, BattleReward.award_match) + 경험치. 혼자 판의 랭킹·기록·업적 누적에는 넣지 않는다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const COOP_HUD := preload("res://mobile/coop/coop_hud.gd")
const CoopServer := preload("res://mobile/coop/coop_server.gd")  # 협동 판 트로피 (docs/systems/coop.md 8절)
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
	$Board.diff_head = CoopRules.BattleRules.head_floors(
			CoopRules.BattleRules.avg_trophy(_setup.get("players", []), float(TrophyStore.trophy())))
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
	return r


func _best_floor() -> int:
	return CoopRules.best()


func _can_suspend() -> bool:
	return false  # 협동 판은 저장해 두고 나갈 수 없다 (나가기 = 포기)


func _place_coop_hud() -> void:
	if coop == null:
		return
	var vp := get_viewport_rect().size
	var top := vp.y - _deck_h - 112.0
	coop.strip = Rect2(24.0, top, vp.x - 48.0, 96.0)
	coop.center = Vector2(vp.x * 0.5, (board.portrait_top + top) * 0.5)
	coop.toast_y = board.portrait_top + 60.0


func _process(delta: float) -> void:
	super(delta)
	_track_peaks()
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
	if coop != null and board.out_place.has(seat) and seat < board.cats.size():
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
	_finish_coop()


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
	CoopServer.submit(floors, place)  # 서버가 꺼져 있으면(시험·스팀) 아무것도 하지 않는다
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
