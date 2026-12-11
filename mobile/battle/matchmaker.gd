extends Node
## 매칭 — 대기 화면(matching_overlay.gd)이 이 노드의 신호만 본다.
##   - 실매칭(서버 · WebRTC 를 쓸 수 있을 때): Supabase 대기열(battle_queue)에 들어가 1초마다 물어본다.
##     서버가 트로피 ±100 → ±200(5초)으로 넓혀 찾고, 10초가 지나면(2026-12-09 원더, 예전 20초) ±400 안 사람만으로 빈자리를 AI 로 채워
##     판을 만든다(battle_queue_poll). 판 정보가 오면 자리를 채우고 matched 를 낸다(setup 에 "net").
##   - 오프라인(서버가 꺼짐 · 표가 없음 · WebRTC 없음 · 요청이 거듭 실패): MATCH_FAKE_TIME 동안 빈자리를
##     하나씩 AI 로 채우는 연출만 한다.
## battle_rules.gd MATCH_*, docs/systems/battle.md 3.2·8절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Server := preload("res://mobile/battle/battle_server.gd")
const CoopServer := preload("res://mobile/coop/coop_server.gd")  # 협동 줄 (2026-12-10, coop.md 6절)
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CoopLedger := preload("res://mobile/coop/coop_ledger.gd")  # 못 올린 판 결과 먼저 올리기 (2026-12-11)

const POLL_STEP := 1.0  # 대기열 물어보기 간격
const POLL_FAILS := 3  # 이만큼 거듭 실패하면 오프라인으로
const ONLINE_GIVE_UP := 20.0  # 서버가 10초에 AI 로 채워 주므로, 이만큼 지나도 판이 없으면 오프라인으로

## 자리 i 가 찼다 (0 = 나). p = {"id", "nick", "cat", "trophy", "ai", "me"}
signal slot_filled(i: int, p: Dictionary)
## 네 자리가 다 찼다 — battle_main 이 받는 판 설정 {"seed", "players"}
signal matched(setup: Dictionary)

var waited := 0.0
var searching := false
var _setup := {}
var _next := 1
var _step := 0.0
var online := false  # 실매칭 중
var _run := 0  # 찾기 회차 — 취소 뒤 늦게 온 답을 버린다
var _fake_time := Rules.MATCH_FAKE_TIME
## 시험용: 참이면 서버를 보지 않는다
var force_offline := false
## 협동 판 매칭 (2026-12-10): 줄은 coop_queue, 판 설정은 자리 순서 그대로(CoopRules.online_setup)
var coop := false
## 서버에 붙으려다 못 해서 AI 판으로 바꿨다 — 대기 화면이 안내 한 줄을 띄운다 (2026-12-11, coop.md 6.5절)
var fell_back := false
const AWAY_RESTART := 6.0  # 찾는 중에 앱이 이만큼 넘게 뒤에 있었으면 줄에 다시 선다 (그사이 잡힌 판은 이미 시작됐다)
var _paused_at := -1.0


func start(fake_time := Rules.MATCH_FAKE_TIME) -> void:
	_run += 1
	_fake_time = fake_time
	waited = 0.0
	searching = true
	fell_back = false
	online = not force_offline and can_go_online()
	if online:
		var me := _me(Store.trophy())
		slot_filled.emit(0, me)
		_online(_run)
	else:
		_start_offline()


func _start_offline() -> void:
	if online:
		fell_back = true  # 서버에 붙으려다 실패해 AI 판으로
	online = false
	_setup = offline_setup(Store.trophy())
	_next = 1
	_step = _fake_time / float(Rules.PLAYERS - 1)
	waited = 0.0
	slot_filled.emit(0, _setup.players[0])


func cancel() -> void:
	searching = false
	_run += 1
	if online:
		online = false
		_leave()


## 서버 대전을 할 수 있는가: 서버 설정이 있고, 이 기기에서 WebRTC 를 쓸 수 있다.
## (로그인은 익명 계정이어도 된다 — 서버 트로피는 그 계정에 붙는다.)
static func can_go_online() -> bool:
	if not Server.available():
		return false
	var c := WebRTCPeerConnection.new()
	var ok := c.initialize({"iceServers": []}) == OK
	c.close()
	return ok


func _online(run: int) -> void:
	await CoopLedger.flush()  # 못 올린 결과·끝을 못 본 판부터 서버에 맞춘다 — 트로피 범위가 바르게
	if run != _run:
		return
	await Server.pull_trophy()
	if run != _run:
		return
	var joined := false
	if coop:
		joined = await CoopServer.join(GameState.nickname, GameState.selected_cat)
	else:
		joined = await Server.join(GameState.nickname, GameState.selected_cat)
	if not joined:
		if run == _run:
			_start_offline()
		return
	var fails := 0
	while run == _run and searching:
		await get_tree().create_timer(POLL_STEP).timeout
		if run != _run or not searching:
			return
		var r: Dictionary = {}
		if coop:
			r = await CoopServer.poll()
		else:
			r = await Server.poll()
		if run != _run or not searching:
			return
		if r.has("match"):
			_on_online_match(r)
			return
		if r.is_empty() or r.has("gone"):
			fails += 1
		else:
			fails = 0
		if fails >= POLL_FAILS or waited >= ONLINE_GIVE_UP:
			_leave()
			_start_offline()
			return


func _leave() -> void:
	if coop:
		CoopServer.leave()
	else:
		Server.leave()


func _on_online_match(info: Dictionary) -> void:
	_setup = CoopRules.online_setup(info) if coop else online_setup(info, GameState.nickname, GameState.selected_cat)
	_next = 1
	_step = 0.25  # 이미 다 모였다 — 자리를 차례로 보여 준다
	waited = 0.0
	online = false  # 대기열에서는 이미 빠졌다
	slot_filled.emit(0, _setup.players[0])


## 찾는 중에 앱이 오래 뒤에 있다 돌아오면 다시 찾는다 — 그사이 잡혔던 판은 다른 사람들이 이미 AI 와 시작했다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_paused_at = Time.get_ticks_msec() / 1000.0
	elif what == NOTIFICATION_APPLICATION_RESUMED and _paused_at >= 0.0:
		var away := Time.get_ticks_msec() / 1000.0 - _paused_at
		_paused_at = -1.0
		if searching and online and away >= AWAY_RESTART:
			cancel()
			start(_fake_time)


func _process(delta: float) -> void:
	if not searching:
		return
	waited += delta
	if online:
		return
	while searching and _next < Rules.PLAYERS and waited >= _step * _next:
		slot_filled.emit(_next, _setup.players[_next])
		_next += 1
	if _next >= Rules.PLAYERS and waited >= _step * (Rules.PLAYERS - 1) + 0.35:
		searching = false
		matched.emit(_setup)


## 나 + AI 셋. AI 트로피는 내 점수 둘레(±120), 냥이는 출시된 디자인 냥이 중에서.
static func offline_setup(my_trophy: int, seed_value := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var players: Array = [{"id": GameState.player_id if GameState.player_id != "" else "me",
			"nick": GameState.nickname, "cat": GameState.selected_cat, "trophy": my_trophy,
			"ai": false, "me": true}]
	var cats: Array = []
	for c: Dictionary in GameState.design_cats():
		if str(c.id) != GameState.selected_cat:
			cats.append(str(c.id))
	for i in range(1, Rules.PLAYERS):
		var cat := "cream" if cats.is_empty() else str(cats.pop_at(rng.randi_range(0, cats.size() - 1)))
		players.append({"id": "ai%d" % i,
				"nick": TranslationServer.translate("BATTLE_AI_NICK").format({"n": rng.randi_range(10, 99)}),
				"cat": cat, "trophy": maxi(my_trophy + rng.randi_range(-120, 120), 0), "ai": true,
				"me": false, "skill_jitter": rng.randf_range(-0.08, 0.08)})
	var sd := seed_value if seed_value >= 0 else rng.randi_range(1, 1 << 30)
	return {"seed": sd, "players": players}


static func _me(trophy: int) -> Dictionary:
	return {"id": GameState.player_id if GameState.player_id != "" else "me",
			"nick": GameState.nickname, "cat": GameState.selected_cat, "trophy": trophy,
			"ai": false, "me": true}


## 서버 판 정보 → 판 설정. 나를 0번에, 다른 사람은 자리 순서로, 빈자리는 AI.
## AI 의 이름·냥이·실력 흔들림은 판 씨앗으로 정해 같은 판 모두가 같게 만든다(방장이 바뀌어도 이어 굴린다).
## info = {"match", "seed", "seat", "ids", "names", "cats", "trophies", "ai"}
static func online_setup(info: Dictionary, nick: String, cat: String) -> Dictionary:
	var seat := int(info.get("seat", 0))
	var ids: Array = Array(info.get("ids", []))
	var names: Array = Array(info.get("names", []))
	var cats: Array = Array(info.get("cats", []))
	var trs: Array = Array(info.get("trophies", []))
	var ai_t: Array = Array(info.get("ai", []))
	var sd := int(info.get("seed", 1))
	var at := func(a: Array, k: int, d: Variant) -> Variant: return a[k] if k < a.size() else d
	var players: Array = [{"id": str(at.call(ids, seat, "me")), "nick": nick, "cat": cat,
			"trophy": int(at.call(trs, seat, Rules.TROPHY_START)), "ai": false, "me": true}]
	var taken := [cat]
	for s in ids.size():
		if s == seat:
			continue
		var c := str(at.call(cats, s, "cream"))
		if not GameState.has_cat(c):
			c = "cream"
		taken.append(c)
		players.append({"id": str(ids[s]), "nick": str(at.call(names, s, "")), "cat": c,
				"trophy": int(at.call(trs, s, Rules.TROPHY_START)), "ai": false, "me": false})
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919 + 17
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if not (str(c.id) in taken):
			pool.append(str(c.id))
	for k in ai_t.size():
		var c := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		players.append({"id": "ai%d" % (k + 1),
				"nick": TranslationServer.translate("BATTLE_AI_NICK").format({"n": rng.randi_range(10, 99)}),
				"cat": c, "trophy": int(ai_t[k]), "ai": true, "me": false,
				"skill_jitter": rng.randf_range(-0.08, 0.08)})
	return {"seed": sd, "players": players,
			"net": {"match": str(info.get("match", "")), "seat": seat, "ids": ids}}
