extends Node
## 서바이벌 대기룸 (2026-12-13 원더 "멀티 대기룸 시스템 적용") — docs/systems/coop.md 6.6절.
## 서버(server/supabase/ops/coop_room.sql)가 방 상태를 정하고, 이 노드는 1초마다 물어 화면에 넘긴다.
##   open  : 사람을 기다린다 — fill_left 초 뒤 빈자리는 AI. 누가 나가면 서버가 10초를 다시 센다.
##   count : start_left 초 뒤 시작 (5초). AI 자리는 서버가 정한 씨앗으로 미리 보여 준다(판과 같은 이름·냥이).
##   play  : 판이 시작됐다 → matched(판 설정). 내가 먼저 돌아왔으면 다른 사람 판이 끝나기를 기다린다.
## 서버에 못 붙으면 failed → 대기 화면이 예전처럼 AI 판으로 바꾼다. 방은 판 사이에도 서버에 남아 있어서,
## 판을 마치고 로비가 이 노드를 다시 열면(enter) 같은 방으로 돌아온다. class_name 없음 — preload.

const CoopServer := preload("res://mobile/coop/coop_server.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CoopLedger := preload("res://mobile/coop/coop_ledger.gd")
const BattleServer := preload("res://mobile/battle/battle_server.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

const POLL_STEP := 1.0  # 방 물어보기 간격 — 서버는 6초 소식이 없으면 방에서 뺀다
const POLL_FAILS := 3  # 이만큼 거듭 실패하면 failed
const SEATS := 4

signal changed()
signal matched(setup: Dictionary)
signal failed()
signal join_failed(why: String)  # 비공개 방 만들기·코드 입장 실패 — "not_found" · "version" · "full" · "server"

var room_id := ""
var state := ""  # "" = 들어가는 중 · open · count · play
var seat := -1  # 방 안 내 자리
var members: Array = []  # [{seat, id, name, cat, gear, trophy, in_game}] 자리 순 (gear 는 예전 서버면 없다)
var fill_left := -1.0  # open: AI 로 채울 때까지 남은 초
var start_left := -1.0  # count: 시작까지 남은 초
var bots := {}  # count: {자리: AI 판 설정 한 줄} — 빈자리에 서는 AI
var games := 0  # 이 방에서 치른 판 수
var active := false  # 물어보는 중
var _run := 0
## 시험: 서버 대신 이 객체에 enter/poll/leave 를 부른다 (tests/room_shots)
var fake: Object = null
# 비공개 방 (2026-12-21, coop.md 6.9절 · ops/coop_private.sql) — 지금은 CrazyGames 판만 연다
var join_code := ""  # 다음 enter() 가 이 코드로 들어간다 (초대 링크)
var make_private := false  # 다음 enter() 가 새 비공개 방을 만든다
var private := false  # 지금 방이 비공개 방
var code := ""  # 비공개 방 코드
var host := -1  # 방장 자리 (가장 앞 자리) — 시작은 방장만
var _first_private := false  # 이번 enter 가 만들기·코드 입장이었다
var _cg_room := ""  # 마지막으로 SDK 에 알린 방 (코드 + 들어올 수 있나)


static func can_use() -> bool:
	return CoopServer.available() and preload("res://mobile/battle/matchmaker.gd").can_go_online()


func enter() -> void:
	_run += 1
	active = true
	state = ""
	_loop(_run)


## 방에서 나간다 (대기 화면 [나가기] · 판 뒤 [로비로]).
func leave() -> void:
	_run += 1
	if private:
		CrazyGames.left_room()
	private = false
	code = ""
	_cg_room = ""
	if active or room_id != "":
		if fake != null:
			fake.call("leave")
		else:
			CoopServer.room_leave()
	active = false
	room_id = ""


func _enter_call() -> Dictionary:
	if fake != null:
		return fake.call("enter")
	var jc := join_code
	var mk := make_private
	join_code = ""
	make_private = false
	_first_private = mk or jc != ""
	if mk:
		return await CoopServer.room_private(GameState.nickname, GameState.selected_cat, Weapons.my_gear())
	if jc != "":
		return await CoopServer.room_join(jc, GameState.nickname, GameState.selected_cat, Weapons.my_gear())
	return await CoopServer.room_enter(GameState.nickname, GameState.selected_cat, Weapons.my_gear())


## 방장 [시작] — 빈자리를 AI 로 채우고 5초 뒤 시작 (서버).
func start() -> void:
	if not private or seat != host:
		return
	var v := await CoopServer.room_start()
	if active and not v.is_empty() and not v.has("error"):
		_apply(v)


func is_host() -> bool:
	return private and seat >= 0 and seat == host


func _poll_call() -> Dictionary:
	if fake != null:
		return fake.call("poll")
	return await CoopServer.room_poll()


func _loop(run: int) -> void:
	if fake == null:
		await CoopLedger.flush()  # 못 올린 결과부터 — 방에 실리는 트로피가 바르게
		if run != _run:
			return
		await BattleServer.pull_trophy()
		if run != _run:
			return
	var v := await _enter_call()
	if run != _run:
		return
	if _first_private and (v.is_empty() or v.has("error")):
		# 비공개 방을 못 만들었거나 코드로 못 들어갔다 — AI 판으로 바꾸지 않고 까닭을 보인다
		active = false
		join_failed.emit(str(v.get("error", "server")))
		return
	if v.is_empty() or v.has("gone"):
		_fail()
		return
	if _apply(v):
		return
	var fails := 0
	while run == _run:
		await get_tree().create_timer(POLL_STEP).timeout
		if run != _run:
			return
		v = await _poll_call()
		if run != _run:
			return
		if v.has("gone"):
			# 앱이 오래 뒤에 있어 방에서 빠졌다 — 새로 들어간다 (비공개 방이면 같은 코드로)
			if private and code != "":
				join_code = code
			v = await _enter_call()
			if run != _run:
				return
			if v.has("error"):
				active = false
				join_failed.emit(str(v.error))
				return
		if v.is_empty() or v.has("gone"):
			fails += 1
			if fails >= POLL_FAILS:
				_fail()
				return
			continue
		fails = 0
		if _apply(v):
			return


func _fail() -> void:
	active = false
	failed.emit()


## 서버 답을 반영한다. 판이 시작됐으면 matched 를 내고 참.
func _apply(v: Dictionary) -> bool:
	room_id = str(v.get("room", room_id))
	state = str(v.get("state", "open"))
	seat = int(v.get("seat", -1)) if v.get("seat") != null else -1
	games = int(v.get("games", 0))
	members = Array(v.get("members", []))
	fill_left = float(v.get("fill_in", -1.0)) if v.get("fill_in") != null else -1.0
	start_left = float(v.get("start_in", -1.0)) if v.get("start_in") != null else -1.0
	bots = _bots(v) if state == "count" else {}
	private = bool(v.get("private", false))
	code = str(v.get("code")) if v.get("code") != null else ""
	host = int(v.get("host")) if v.get("host") != null else -1
	if private:
		var tag := code + ("+" if members.size() < SEATS else "-")
		if tag != _cg_room:  # 바뀔 때만 SDK 에 알린다
			_cg_room = tag
			CrazyGames.update_room(code, members.size() < SEATS)
	changed.emit()
	if state == "play" and v.get("game") is Dictionary:
		active = false
		_run += 1  # 판 중에는 판(coop_main)이 3초마다 알린다
		var setup := CoopRules.online_setup(v.game)
		setup["room"] = room_id
		setup["private"] = private
		matched.emit(setup)
		return true
	return false


## count 동안 빈자리에 설 AI — 판을 만들 때와 같은 씨앗·순서(CoopRules.online_setup)라 이름·냥이가 판과 같다.
func _bots(v: Dictionary) -> Dictionary:
	var ai: Array = Array(v.get("ai", []))
	if ai.is_empty() or v.get("seed") == null:
		return {}
	var info := {"seed": int(v.seed), "ai": ai, "ids": [], "names": [], "cats": [], "gears": [], "trophies": [],
			"seat": 0}
	for m: Dictionary in members:
		if int(m.get("seat", -1)) == seat:
			info.seat = (info.ids as Array).size()
		(info.ids as Array).append(str(m.get("id", "")))
		(info.names as Array).append(str(m.get("name", "")))
		(info.cats as Array).append(str(m.get("cat", "")))
		(info.gears as Array).append(str(m.get("gear", "")) if m.get("gear") != null else "")
		(info.trophies as Array).append(int(m.get("trophy", 1000)))
	var ps: Array = CoopRules.online_setup(info).players
	var free: Array = []
	for s in SEATS:
		if member_at(s).is_empty():
			free.append(s)
	var out := {}
	var k := 0
	for p: Dictionary in ps:
		if bool(p.get("ai", false)) and k < free.size():
			out[free[k]] = p
			k += 1
	return out


func member_at(s: int) -> Dictionary:
	for m: Dictionary in members:
		if int(m.get("seat", -1)) == s:
			return m
	return {}


## 판 중인 사람 수 (내가 먼저 돌아와 기다리는 동안)
func in_game_count() -> int:
	var n := 0
	for m: Dictionary in members:
		if bool(m.get("in_game", false)):
			n += 1
	return n


func _process(delta: float) -> void:
	if not active:
		return
	if fill_left > 0.0:
		fill_left = maxf(fill_left - delta, 0.0)
	if start_left > 0.0:
		start_left = maxf(start_left - delta, 0.0)
