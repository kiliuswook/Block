extends Node
## 온라인 협동 판 (2026-12-10 원더 "협동모드도 멀티플레이로 매칭되어야해") — docs/systems/coop.md 6절.
## 연결은 대전과 같은 WebRTC 그물(battle_net.gd · battle_signal.gd — 연결 정보는 서버 battle_signal_* 를 같이 쓴다).
##
## 방장 기준 동기화:
##  - 방장(이어진 사람 중 자리 번호가 가장 작은 사람)이 판 전체(블록·용암·폭탄·방해 요소·AI 동료·쓰러짐·부활·끝)를
##    굴린다. 판 흐름은 리플레이 기록(escape_board "Replay recording (v2)")을 그대로 쓴다 — 0.1초마다 생기는
##    기록 한 줄 · 격자 바뀜 · 연출을 모아 "st" 로 보낸다(확실한 길).
##  - 따라가는 기기는 판을 꼭두각시(board.puppet)로 두고 "st" 를 넣어 그린다(리플레이 재생과 같은 방식).
##    내 냥이 몸만 여기서 움직인다(coop_cat). 블록 깨기·밀기·무기는 여기서 먼저 보여 주고 방장에게 부탁한다.
##  - 냥이 자리: 사람은 저마다 자기 냥이를 모두에게 직접 보낸다("s", 초당 20번, 빠른 길). AI 동료는 방장이 "st" 에 싣는다.
##  - 쓰러짐·부활·탈락·판 끝은 방장만 정하고 알린다("dn"·"up"·"end").
##  - 방장이 나가면 남은 사람 중 다음 자리가 판을 이어받는다(_take_over). 나간 사람 자리는 AI 냥이가 맡는다("ai").

const NET := preload("res://mobile/battle/battle_net.gd")
const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const VOICE := preload("res://mobile/coop/voice_chat.gd")  # 음성 채팅 (2026-12-14, docs/systems/voice_chat.md)
const RC := EscapeBoard.Rc

signal go()  # 판 시작 (모두 3·2·1 을 센다)
signal seat_left(seat: int)  # 사람이 나가 AI 가 이어받았다 (알림 띠)
## 내가 판에서 빠졌다 — 앱이 AWAY_OUT 넘게 뒤에 있었거나, 다른 기기가 내 자리를 AI 로 바꿨다 (2026-12-11, coop.md 6.5절).
## 받는 쪽(coop_main)은 그 순간 탈락으로 판을 끝낸다.
signal net_out()
## 다른 사람과 한꺼번에 다 끊겼다 — 여기 판은 AI 동료와 이어서 한다 (2026-12-11)
signal net_alone()

const CONNECT_WAIT := 10.0  # 이만큼 지나도 안 이어진 사람은 놓고 시작한다 (그 자리는 AI)
const GO_WAIT := 16.0  # 방장의 "go" 를 이만큼 못 받으면 방장을 다시 정한다
const LOST_AFTER := 10.0  # 이만큼 아무 메시지도 없으면 나간 것으로 친다
const HI_STEP := 1.0  # 판 규칙 버전 인사("hi") 간격 (시작 전)
const CAT_STEP := 0.05  # 내 냥이 자리 보내기 간격 (초)
const ALIVE_STEP := 1.0  # 탈락해 관전하는 동안 '아직 있다'("bk") 보내기 간격 — LOST_AFTER 보다 훨씬 짧게
const LAVA_EASE := 10.0  # 받은 용암 높이로 부드럽게 따라가는 빠르기
const HT_STEP := 0.3  # 가시 닿음 알림("ht")을 다시 보내기까지 (방장이 쓰러짐을 알리기 전 중복 방지)
const WF_WAIT := 1.0  # 무기 부탁의 답을 기다리는 최대 시간 (그동안 다시 못 쓴다)
## 네트워크 문제 대응 (2026-12-11 원더 "멀티 플레이 네트워크 이슈상황 대응", coop.md 6.5절) — ⚠ 제안값
const LAG_WARN := 2.0  # 한 사람에게서 이만큼 소식이 없으면 '연결 불안정' 표시 (방장이면 우물 위 알림)
const AWAY_OUT := 6.0  # 앱이 이만큼 넘게 뒤에 있다 돌아오면 판에서 빠진다 (다른 기기가 LOST_AFTER 에 AI 로 바꾸기 전에 끊는다)
# 방장 = 지연이 가장 짧은 사람 (2026-12-19 원더 "A만 진행해줘" — 한국·동남아가 섞인 판, coop.md 6.2절).
# 시작 전에 서로 왕복 지연을 재고, 시작 신호를 내는 사람(이어진 사람 중 가장 낮은 자리)이 방장과 이어받을 순서를 정해 "go" 에 싣는다.
const RTT_STEP := 0.15  # 시작 전 지연 재기("pg") · 잰 값 알리기("rt") 간격 (초)
const RTT_WAIT := 1.5  # 모두 이어진 뒤 지연을 더 재는 최대 시간 — 넘으면 잰 만큼으로 정한다
const RTT_SAMPLES := 3  # 한 사람과의 지연은 표본이 이만큼 모여야 쓴다 (가운데 값)
const RTT_KEEP := 9  # 사람마다 최근 표본을 이만큼 둔다
const HOST_SWITCH_MS := 30.0  # 기본 방장(가장 낮은 자리)보다 지연 합이 이만큼 넘게 짧아야 바꾼다 (ms, ⚠ 제안값)

var main: Node  # coop_main.gd
var board: Node  # coop_board.gd
var net: Node  # battle_net.gd
var match_id := ""
var my_seat := 0
var humans := 1
var host_seat := 0
var started := false
var _t := 0.0
var _go_sent := false
var _heard := {}  # 자리 -> 마지막으로 받은 때 (실제 초)
var _gone := {}  # 자리 -> true (나간 사람 — AI 가 맡았다)
var _ver := {}  # 자리 -> 받은 판 규칙 버전
var _hi_t := 0.0
var _cat_t := 0.0
var _ht_t := 0.0  # 가시 닿음 알림 간격
var _alive_t := 0.0
var _full_next := true  # 다음 "st" 는 격자 전체 (받는 쪽이 비우고 넣는다)
var _lava_to := NAN
var _wf_wait := 0.0
var _left := false
var _paused_at := -1.0  # 앱이 뒤로 간 때 (실제 초, -1 = 앞에 있다)
var _away := {}  # 자리 -> true (그 사람이 앱을 뒤로 보냈다고 알렸다 "pz")
var _quiet := false  # 한꺼번에 다 끊겼을 때 — 자리마다 알림 띠를 띄우지 않는다
var out := false  # 내가 판에서 빠졌다 (net_out)
var voice: Node  # voice_chat.gd — 사람과 이어진 판만 (혼자·AI 판은 null)
var trace := OS.get_cmdline_user_args().has("--net-log")  # 시험: 연결·방장·시작을 한 줄씩 찍는다
var _rtt := {}  # 자리 -> Array[float] 내가 잰 왕복 지연 표본 (ms)
var _rtt_rep := {}  # 자리 -> Dictionary(자리 -> ms) 그 사람이 잰 값 ("rt")
var _rtt_t := 0.0
var _measure_left := -1.0  # >= 0 이면 시작 신호를 낼 사람이 지연을 더 재는 중 (남은 초)
var host_order: Array = []  # "go" 에 실려 온 방장 순서 — 방장이 나가면 이 순서로 이어받는다 (비면 가장 낮은 자리)
var rtt_ms := {}  # 시험·기록용: 방장을 정할 때 본 자리별 지연 합 (ms, 모르면 -1)
var _lag_ms := 0  # 시험(--rtt-lag=ms): 지연 재기 답("po")을 이만큼 늦게 보낸다 — 먼 사람 흉내
var _po_wait: Array = []  # [보낼 때(초), 메시지]


func _log(msg: String) -> void:
	if trace:
		print("[coop %d t=%.1f] %s" % [my_seat, _t, msg])


func is_host() -> bool:
	return host_seat == my_seat


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--rtt-lag="):
			_lag_ms = a.get_slice("=", 1).to_int()


## setup = CoopRules.online_setup() 결과 ({"seed", "players", "net": {"match", "seat", "ids"}}).
## 판을 열기 전(coop_main._ready 의 super() 앞)에 부른다 — 방장 판만 기록을 켜고 판을 열어야 한다.
## sig = 시험용 연결 정보 통로(battle_signal.gd, dir 방식) — 없으면 서버 통로.
func begin(main_node: Node, board_node: Node, setup: Dictionary, sig: RefCounted = null) -> void:
	main = main_node
	board = board_node
	var info: Dictionary = setup.get("net", {})
	match_id = str(info.get("match", ""))
	my_seat = int(info.get("seat", 0))
	humans = maxi(1, Array(info.get("ids", [])).size())
	var now := _now()
	for s in humans:
		_heard[s] = now
	board.cat_down.connect(_on_cat_down)
	board.cat_up.connect(_on_cat_up)
	board.net_request.connect(_on_net_request)
	board.local_shot_pose.connect(func(seat: int, pose: Array) -> void:
		_send({"k": "wr", "s": seat, "ok": true, "pose": pose})
	)
	EventBus.game_over.connect(_on_game_over)
	if sig == null:
		sig = SIGNAL.new()
		sig.match_id = match_id
	sig.seat = my_seat
	net = NET.new()
	net.name = "Net"
	add_child(net)
	net.received.connect(_on_received)
	net.all_connected.connect(_on_all_connected)
	net.peer_lost.connect(_drop_seat)
	net.fetch_ice = not match_id.begins_with("test-")  # 진짜 판만 TURN 계정을 받는다
	var ok: bool = humans > 1 and net.begin(my_seat, humans, sig)
	if not ok:
		# 혼자 잡힌 판 · WebRTC 를 못 쓴다 — 다른 사람 자리는 AI 로 두고 내가 방장으로 연다.
		for s in humans:
			if s != my_seat:
				_gone[s] = true
				_to_ai(s, false)
		_set_host(my_seat)
		_start_go.call_deferred()
		return
	_set_host(0)
	if not GameState.voice_feature():  # 2026-12-15 원더 "음성대화 잠시 막아줘" — 음성 노드 없음 = 마이크·받기 없음
		return
	voice = VOICE.new()
	voice.name = "Voice"
	voice.my_seat = my_seat
	voice.send = func(e: Dictionary) -> void: _send(e, false)  # 잃어도 되는 길 — 늦은 말은 버린다
	add_child(voice)


func _process(delta: float) -> void:
	if board == null or _left:
		return
	_t += delta
	_flush_po()
	if not started:
		_hi_t += delta
		if _hi_t >= HI_STEP:
			_hi_t = 0.0
			_send({"k": "hi", "v": CoopRules.PROTO})
		_rtt_t += delta
		if _rtt_t >= RTT_STEP and net != null and net._done:  # 길이 다 열린 뒤에만 (열리기 전 길로 보내면 오류)
			_rtt_t = 0.0
			_send({"k": "pg", "t": Time.get_ticks_usec()}, false)
			_send({"k": "rt", "r": _rtt_table()}, false)
		if _measure_left >= 0.0 and not _go_sent:
			_measure_left -= delta
			if _measure_left <= 0.0 or _rtt_ready():
				_measure_left = -1.0
				_start_go(true)
		if net != null and not net._done and _t >= CONNECT_WAIT:
			net.give_up_waiting()
		if _t >= GO_WAIT and not _go_sent:
			_pick_host()
			if is_host():
				_start_go()
			else:
				_t = CONNECT_WAIT  # 새 방장에게 기회를 한 번 더
		return
	if not board.playing:
		return
	var now := _now()
	var up_before := 0
	var silent: Array = []
	for s in humans:
		if s == my_seat or _gone.has(s):
			continue
		up_before += 1
		if now - float(_heard.get(s, now)) > LOST_AFTER:
			silent.append(s)
	if not silent.is_empty():
		# 남은 사람 모두가 한꺼번에 조용해졌다 = 끊긴 쪽은 아마 나 — 자리마다 띠 대신 한 번만 알린다
		var alone := silent.size() == up_before
		_quiet = alone
		for s: int in silent:
			_drop_seat(s)
		_quiet = false
		if alone:
			_log("alone")
			net_alone.emit()
	# 내 냥이 자리 — 모두에게 (빠른 길)
	_cat_t += delta
	var me: Player = board.me
	if _cat_t >= CAT_STEP and me != null and me.alive:
		_cat_t = 0.0
		_send({"k": "s", "n": int(me.get("life")), "c": me.call("net_state")}, false)
	# 쓰러진 냥이는 자리를 보내지 않는다 — 소식이 끊긴 사람으로 쳐서(LOST_AFTER) AI 로 바꾸고 판에서 내보내지 않게
	# 관전 중에도 알린다 (2026-12-12: 사람 3명 판에서 먼저 탈락한 사람이 10초 뒤 쫓겨나며 앱이 죽던 원인).
	# "bk" 는 예전 빌드도 받는 메시지라 판 규칙 버전(PROTO)은 그대로다.
	_alive_t += delta
	if _alive_t >= ALIVE_STEP and me != null and not me.alive:
		_alive_t = 0.0
		_send({"k": "bk"})
	if is_host():
		_stream()
	else:
		_follow_flow(delta)
		_follow_weapon(delta)
		_follow_spike(delta)


# --- 연결 · 방장 ---------------------------------------------------------------


func _on_all_connected() -> void:
	_log("all_connected")
	_send({"k": "hi", "v": CoopRules.PROTO})
	if started:
		return
	_pick_host()
	if is_host():
		# 시작 신호를 내기 전에 지연을 잰다 — 다 모이면 바로, 아니면 RTT_WAIT 뒤 (_process)
		_measure_left = RTT_WAIT


## choose = 잰 지연으로 방장을 정해 "go" 에 싣는다 (모두 이어진 뒤). 그 밖(혼자 · 시작 신호가 늦은 다음 사람)은 나 그대로.
func _start_go(choose := false) -> void:
	if _go_sent:
		return
	_go_sent = true
	var e := {"k": "go"}
	if choose:
		var pick := _choose_host()
		host_order = pick
		e["h"] = int(pick[0])
		e["ho"] = pick
		e["ms"] = rtt_ms
		if int(pick[0]) != host_seat:
			_set_host(int(pick[0]))
	_log("start_go host=%d order=%s ms=%s" % [host_seat, str(host_order), str(rtt_ms)])
	_send({"k": "hi", "v": CoopRules.PROTO})
	_send(e)
	_begin_play()


func _begin_play() -> void:
	if started:
		return
	started = true
	_log("begin_play host=%d" % host_seat)
	var now := _now()
	for s in humans:
		_heard[s] = now
	if is_host():
		for s in humans:
			if s != my_seat and net != null and not net.is_up(s):
				_drop_seat(s)  # 끝내 안 이어진 사람 — 그 자리는 AI
		# 3·2·1 동안에도 동료가 우물을 보게 첫 판 모습을 바로 보낸다
		board._rec_frame()
		_stream()
	go.emit()


## 방장 = "go" 에 실려 온 순서(지연이 짧은 차례)에서 남아 있는(이어진) 첫 사람. 순서가 없으면(시작 전) 자리 번호가 가장 작은 사람.
func _pick_host() -> void:
	for s in host_order:
		var si := int(s)
		if si == my_seat or (not _gone.has(si) and (net == null or net.is_up(si))):
			_set_host(si)
			return
	var h := my_seat
	for s in humans:
		if s == my_seat or _gone.has(s):
			continue
		if net != null and not net.is_up(s):
			continue
		h = mini(h, s)
	_set_host(h)


func _set_host(s: int) -> void:
	var was_host: bool = board.net_role == board.NET_HOST
	host_seat = s
	if is_host():
		board.net_role = board.NET_HOST
		board.puppet = false
		if not was_host and board.playing:
			_take_over()
	else:
		board.net_role = board.NET_FOLLOW
		board.puppet = true
		if was_host:
			board._rec_begin()  # 방장을 넘겼다 (시작 전 지연으로 다른 사람이 됨) — 판 기록(=판 흐름)을 끈다
	_apply_roles()


# --- 지연 재기 (2026-12-19) ---------------------------------------------------------


## 자리 s 와의 왕복 지연 — 내가 잰 표본의 가운데 값 (ms). 표본이 모자라면 -1.
func _rtt_med(s: int) -> float:
	var a: Array = _rtt.get(s, [])
	if a.size() < RTT_SAMPLES:
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])


## 내가 잰 값 — 남에게 알린다 ("rt").
func _rtt_table() -> Dictionary:
	var r := {}
	for s in humans:
		if s != my_seat and net != null and net.is_up(s):
			var m := _rtt_med(s)
			if m >= 0.0:
				r[s] = m
	return r


## 두 사람 사이 지연 — 양쪽이 잰 값의 평균 (ms). 아무도 못 쟀으면 -1. both = 양쪽 다 쟀을 때만.
func _pair_ms(a: int, b: int, both := false) -> float:
	var vals: Array = []
	for x in [[a, b], [b, a]]:
		var src := int(x[0])
		var to := int(x[1])
		var v := -1.0
		if src == my_seat:
			v = _rtt_med(to)
		else:
			var rep: Dictionary = _rtt_rep.get(src, {})
			if rep.has(to):
				v = float(rep[to])
		if v >= 0.0:
			vals.append(v)
	if vals.is_empty() or (both and vals.size() < 2):
		return -1.0
	var sum := 0.0
	for v: float in vals:
		sum += v
	return sum / vals.size()


## 지금 이어진 사람 (나 포함, 자리 순서).
func _live_seats() -> Array:
	var out_s: Array = []
	for s in humans:
		if s == my_seat or (not _gone.has(s) and net != null and net.is_up(s)):
			out_s.append(s)
	return out_s


## 다 쟀다 = 이어진 사람끼리 모든 짝의 지연을 양쪽에서 다 쟀다 (못 다 재면 RTT_WAIT 뒤 아는 만큼으로).
func _rtt_ready() -> bool:
	var live := _live_seats()
	for i in live.size():
		for j in range(i + 1, live.size()):
			if _pair_ms(int(live[i]), int(live[j]), true) < 0.0:
				return false
	return true


## 방장과 이어받을 순서를 정한다: 다른 사람들과의 지연 합이 가장 짧은 사람부터. 첫 자리는 기본(가장 낮은 자리 = 나)보다
## HOST_SWITCH_MS 넘게 짧을 때만 바꾼다 (비슷하면 바꾸지 않는다). 모르는 짝이 있는 사람은 뒤로.
func _choose_host() -> Array:
	var live := _live_seats()
	rtt_ms = {}
	var score := {}
	for c: int in live:
		var sum := 0.0
		var known := true
		for o: int in live:
			if o == c:
				continue
			var v := _pair_ms(c, o)
			if v < 0.0:
				known = false
				break
			sum += v
		score[c] = sum if known else INF
		rtt_ms[c] = int(round(sum)) if known else -1
	var order := live.duplicate()
	order.sort_custom(func(x: int, y: int) -> bool:
		if float(score[x]) != float(score[y]):
			return float(score[x]) < float(score[y])
		return x < y)
	var base := host_seat if live.has(host_seat) else int(live[0])
	if is_inf(float(score[base])) or float(score[int(order[0])]) < float(score[base]) - HOST_SWITCH_MS:
		if not is_inf(float(score[int(order[0])])):
			return order
	order.erase(base)
	order.push_front(base)
	return order


## 시험(--rtt-lag): 늦춰 둔 지연 재기 답을 보낸다.
func _flush_po() -> void:
	if _po_wait.is_empty():
		return
	var now := _now()
	while not _po_wait.is_empty() and float(_po_wait[0][0]) <= now:
		_send(_po_wait.pop_front()[1], false)


## 누가 어느 냥이를 모나: 내 냥이는 여기, AI 는 방장, 사람 동료는 그 사람 기기.
func _apply_roles() -> void:
	for i in board.cats.size():
		var c: Player = board.cats[i]
		if i == my_seat:
			c.set("remote", false)
		elif bool(c.get("ai")):
			c.set("remote", not is_host())
		else:
			c.set("remote", true)


## 방장을 이어받았다 — 꼭두각시였던 판을 여기서부터 굴린다(받아 둔 상태 그대로), 기록(=판 흐름)을 다시 켠다.
func _take_over() -> void:
	board.puppet = false
	board._rec_begin()  # 그림자 격자가 비어 다음 "st" 가 격자 전체를 싣는다
	_full_next = true
	if not is_nan(_lava_to):
		board.lava_y = _lava_to


## 자리 s 가 나갔다 · 끊겼다 — AI 가 이어받는다. 방장이었으면 새 방장을 정한다.
func _drop_seat(s: int) -> void:
	if s == my_seat or _gone.has(s) or s < 0 or s >= humans:
		return
	_log("drop %d" % s)
	_gone[s] = true
	if s == host_seat:
		_pick_host()
	_to_ai(s, started)


func _to_ai(s: int, tell: bool) -> void:
	if s >= board.cats.size():
		return
	var c: Player = board.cats[s]
	if bool(c.get("ai")):
		return
	c.set("ai", true)
	_apply_roles()
	if tell and not _quiet:
		seat_left.emit(s)
		if is_host():
			_send({"k": "ai", "s": s})


## 판에 이어진 사람 중 지금 소식이 끊긴 자리 (LAG_WARN 넘게 조용함 · 앱을 뒤로 보냄). 팀 줄 '연결 확인 중' 표시.
func lag_seats() -> Array:
	var out_seats: Array = []
	if not started or _left:
		return out_seats
	var now := _now()
	for s in humans:
		if s == my_seat or _gone.has(s):
			continue
		if _away.has(s) or now - float(_heard.get(s, now)) > LAG_WARN:
			out_seats.append(s)
	return out_seats


## 방장의 판 흐름이 끊겼다 (따라가는 기기 — 우물이 멈춰 보인다). 우물 위 '연결이 불안정해요'.
func host_lagging() -> bool:
	return not is_host() and host_seat in lag_seats()


## 판에서 빠진다 — 연결을 닫고 알린다. 다시 들어오기(재접속)는 없다 (⚠ 제안).
func _go_out(why: String) -> void:
	if out or _left:
		return
	_log("out: " + why)
	out = true
	leave()
	net_out.emit()


## 앱이 뒤로 간다 / 돌아온다 (홈 버튼·전화·앱 전환). 웹은 탭을 가려도 판이 계속 돌아 따로 보지 않는다.
func _notification(what: int) -> void:
	if not started or _left or board == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_paused_at = _now()
		_send({"k": "pz"})  # 다른 기기가 기다리지 않고 바로 '연결 확인 중'을 띄우게
	elif what == NOTIFICATION_APPLICATION_RESUMED and _paused_at >= 0.0:
		var away := _now() - _paused_at
		_paused_at = -1.0
		_log("resumed after %.1fs" % away)
		if away >= AWAY_OUT and board.playing:
			_go_out("away %.1fs" % away)
			return
		var now := _now()
		for s in humans:
			_heard[s] = now  # 멈춰 있던 동안의 공백으로 남을 끊지 않는다 (밀린 메시지는 곧 들어온다)
		_full_next = true  # 방장이면 다음 판 흐름에 격자 전체를 실어 어긋남을 바로잡는다
		_send({"k": "bk"})


## 판을 떠난다 — 남은 사람에게 알리고 닫는다.
func leave() -> void:
	if _left:
		return
	_send({"k": "quit"})  # _left 보다 먼저 — _send 는 떠난 뒤에는 보내지 않는다
	_left = true
	if voice != null:
		voice.shut()
	if net != null:
		net.close()


func _send(e: Dictionary, reliable := true) -> void:
	if net != null and not _left:
		net.send(e, reliable)


# --- 방장: 판 흐름 보내기 ---------------------------------------------------------


## 판 기록에 새 줄이 생겼으면 그 줄 · 격자 바뀜 · 연출 · 냥이 상태 · 방해 요소를 한 묶음으로 보낸다.
func _stream() -> void:
	var b := board
	var stride: int = EscapeBoard.REC_STRIDE
	var nrows: int = b.rec_frames.size() / stride
	if nrows <= 0:
		return
	var row: PackedInt32Array = b.rec_frames.slice((nrows - 1) * stride, nrows * stride)
	# 떨어지는 덩어리는 종류 글자 그대로 (기록 칸 값은 가시 블록을 방해 블록으로 접는다)
	var lo: Array = []
	for e: Dictionary in b.loose:
		var p: Vector2i = e.p
		lo.append([str(e.t), int(e.r), p.x, p.y, int(e.s), int(e.get("o", -1)), int(float(e.get("lt", 0.0)) * 1000.0),
				1 if e.get("k", false) else 0, int(e.get("x", 0)),
				roundi(float(e.get("ft",0.0))*1000.0) if p.y > int(e.get("f0",p.y)) else -1]) # Optional visual trail age, ms
	var g: Array = []
	for e: Dictionary in b.rec_events:
		g.append({"a": e.get("a", PackedInt32Array()), "d": e.get("d", PackedInt32Array())})
	var fx: Array = []
	for e: Array in b.rec_fx:
		var kind := str(e[1])
		if kind == "ck":
			continue  # 방장 냥이 떨림 — 받는 쪽의 냥이와 상관없다
		if kind == "bus" and str(e[2]) == "ore_collected":
			continue  # 금 블록 몫은 방장 지갑에 들어갔다 — 동료 화면에 코인을 날리지 않는다
		fx.append(e.slice(1))
	var cats: Array = []
	for i in b.cats.size():
		var c: Player = b.cats[i]
		var ent: Array = [i, 1 if c.alive else 0, int(c.get("life")),
				int(minf(float(c.get("revive_left")), 99.0) * 1000.0), int(float(c.get("invuln")) * 1000.0)]
		if bool(c.get("ai")) and c.alive:
			ent.append_array(c.call("net_state"))
		cats.append(ent)
	var pkt := {"k": "st", "f": row, "lo": lo, "g": g, "fx": fx, "c": cats, "rv": b.revives.duplicate(),
			"full": _full_next}
	if b.haz != null:
		pkt["hz"] = _haz_pack(b.haz)
	pkt["jb"] = b.jam_pack()  # 방해 막대·떨어지는 방해 칸 (2026-12-11, PROTO 3)
	_full_next = false
	b.rec_frames = PackedInt32Array()
	b.rec_events = []
	b.rec_fx = []
	b.rec_ln = PackedByteArray()
	b.rec_lo = PackedInt32Array()
	_send(pkt)


func _haz_pack(h: Node) -> Dictionary:
	var life := []
	for c: Vector2i in h.spike_life:
		life.append_array([c.x, c.y, int(float(h.spike_life[c]) * 1000.0)])
	# 가시 블록은 블록 순서 안에 있다 — 매달린 블록·NEXT 가 가시인지 실어 보낸다 (2026-12-11, PROTO 6)
	var pops := []
	for cell: Vector2i in h.spike_pops:
		pops.append_array([cell.x, cell.y, int(h.spike_pops[cell] * 1000)])
	return {"sp": pops, "sd": h.spike_drops.duplicate(true), "sl": life, "bo": h.bolts.duplicate(true),
			"fi": h.fires.duplicate(true), "ps": 1 if board.piece_spike else 0, "ns": 1 if board.next_spike else 0}


func _on_cat_down(seat: int) -> void:
	if not is_host() or not started or board.net_role != board.NET_HOST:
		return
	var out: bool = board.out_place.has(seat)
	_send({"k": "dn", "s": seat, "o": out, "p": int(board.out_place.get(seat, 0)),
			"l": int(board.revives[seat]) if seat < board.revives.size() else 0})


func _on_cat_up(seat: int) -> void:
	if not is_host() or not started or board.net_role != board.NET_HOST:
		return
	var c: Player = board.cats[seat]
	_send({"k": "up", "s": seat, "p": [c.position.x, c.position.y]})


func _on_game_over() -> void:
	if _left or not started or not is_host() or board.net_role != board.NET_HOST:
		return
	board._rec_frame()
	_stream()  # 마지막 모습
	var op := []
	for s: int in board.out_place:
		op.append_array([s, int(board.out_place[s])])
	_send({"k": "end", "op": op})


## 방장: 동료가 부탁한 일 (블록 깨기·밀기·무기).
## 따라가는 기기: 내 냥이가 가시에 닿으면 방장에게 알린다 ("ht", 2026-12-15 원더 "멀티에서 가시블록을 밟았는데 죽지 않았어").
## 쓰러짐은 방장이 정하는데, 방장 화면의 내 냥이는 받은 자리를 부드럽게 따라가느라 몇 px~반 칸 늦어서
## 가시를 살짝 밟고 떠나면 방장 판에서는 닿지 않은 것으로 끝났다. 닿았는지는 내 냥이가 정확히 있는 이 기기가 본다.
func _follow_spike(delta: float) -> void:
	_ht_t = maxf(_ht_t - delta, 0.0)
	var me: Player = board.me
	if _ht_t > 0.0 or me == null or not me.alive or float(me.get("invuln")) > 0.0 or board.haz == null:
		return
	if board.haz.spike_hit(me):
		_ht_t = HT_STEP
		_send({"k": "ht", "w": "spike", "n": int(me.get("life"))})


func _host_request(from_seat: int, e: Dictionary) -> void:
	if from_seat < 0 or from_seat >= board.cats.size() or not board.playing:
		return
	var c: Player = board.cats[from_seat]
	match str(e.get("k", "")):
		"ht":
			# 동료 기기가 본 가시 닿음
			# 목숨 번호는 자리 알림("s")과 같은 기준 — 받은 번호가 방장이 아는 지금 목숨보다 작으면 쓰러지기 전에 보낸 늦은 알림
			if bool(c.get("remote")) and not bool(c.get("ai")) and c.alive and int(e.get("n", -1)) >= int(c.get("life")):
				board.hazard_kill(c, "spike")
		"brk":
			var r: Array = e.get("r", [0, 0, 0, 0])
			var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
			var one := bool(e.get("o", false))
			board.as_cat(c, func() -> Variant: return board.break_cell_in_rect(rect, one))
		"shv":
			var d := int(e.get("d", 0))
			var m := int(e.get("m", EscapeBoard.COLS))
			board.as_cat(c, func() -> Variant: return board.shove_piece(d, m))
		"wf":
			_host_weapon(from_seat, c, e)


func _host_weapon(seat: int, c: Player, e: Dictionary) -> void:
	var b := board
	var keep := [b.weapon_id, b.weapon_lv, b.weapon_cd, b.weapon_chain, b.weapon_chain_t, b.weapon_uses]
	b.weapon_id = str(e.get("w", ""))
	b.weapon_lv = int(e.get("l", 1))
	b.weapon_cd = 0.0
	b.weapon_chain = int(e.get("ch", 0))
	b.weapon_chain_t = Weapons.HOOK_CHAIN if b.weapon_chain > 0 else 0.0
	var side := int(e.get("d", 0))
	var ok: bool = c.alive and bool(b.as_cat(c, func() -> Variant: return b.weapon_fire(side)))
	var reply := {"k": "wr", "s": seat, "ok": ok, "cd": b.weapon_cd, "ch": b.weapon_chain, "ct": b.weapon_chain_t}
	if ok:
		# The host already resolved the hook ray and directional tools.
		# Append cosmetic data to the existing success reply for followers.
		reply["pose"] = [c.gear_pose.shot_face, c.gear_pose.extra_angle]
	if bool(c.get("hook_on")):
		var tg: Vector2 = c.get("hook_target")
		reply["hk"] = [tg.x, tg.y, float(c.get("hook_wait")), int(c.get("hook_wall"))]
		c.set("hook_on", false)  # 끌려가는 몸은 그 사람 기기에서 움직인다
	if ok and b.weapon_id == "spring":
		reply["sp"] = c.velocity.y  # 튀어 오르는 몸도 그 사람 기기에서 움직인다
	b.weapon_id = keep[0]
	b.weapon_lv = keep[1]
	b.weapon_cd = keep[2]
	b.weapon_chain = keep[3]
	b.weapon_chain_t = keep[4]
	b.weapon_uses = keep[5]
	_send(reply)


func _on_net_request(e: Dictionary) -> void:
	_send(e)


# --- 따라가는 기기: 받아 그리기 ----------------------------------------------------


func _apply_st(e: Dictionary) -> void:
	var b := board
	# 같은 생성 위치의 블록은 수신 때마다 진입을 다시 시작하지 않는다.
	var animate_entry: bool = b.cats.size() == 4 and not bool(e.get("full", false))
	var prior := {}
	if animate_entry:
		if b.piece_type != "":
			prior[[b.piece_type, b.piece_rot, b.piece_pos]] = b.entry_age
		for prev: Dictionary in b.loose:
			prior[[prev.t, prev.r, prev.p]] = prev.get("entry_age", EscapeBoard.ENTRY_TIME)
	var grid_moved := false
	if bool(e.get("full", false)):
		b.grid.clear()
		b.ore.clear()
		b.cracked.clear()
		b.anchor.clear()
		grid_moved = true
	for ev: Dictionary in e.get("g", []):
		var dels: PackedInt32Array = ev.get("d", PackedInt32Array())
		for j in range(0, dels.size() - 1, 2):
			var c := Vector2i(dels[j], dels[j + 1])
			b.grid.erase(c)
			b.ore.erase(c)
			b.cracked.erase(c)
			b.anchor.erase(c)
		var adds: PackedInt32Array = ev.get("a", PackedInt32Array())
		for j in range(0, adds.size() - 2, 3):
			var c := Vector2i(adds[j], adds[j + 1])
			var v := adds[j + 2]
			b.grid[c] = EscapeBoard.rec_piece(v & 15)
			_flag(b.ore, c, v & 16)
			_flag(b.cracked, c, v & 32)
			_flag(b.anchor, c, v & 64)
		grid_moved = true
	var f: PackedInt32Array = e.get("f", PackedInt32Array())
	if f.size() >= EscapeBoard.REC_STRIDE:
		var pt := f[RC.PT]
		b.piece_type = EscapeBoard.rec_piece(pt) if pt >= 0 else ""
		b.piece_rot = f[RC.PR]
		b.piece_pos = Vector2i(f[RC.PPX], f[RC.PPY])
		b.piece_state = f[RC.PS] as EscapeBoard.PieceState
		b.piece_ore = f[RC.PO]
		var nx := f[RC.NEXT]
		b.next_type = EscapeBoard.rec_piece(nx & 15) if nx >= 0 else ""
		b.next_rot = (nx >> 4) & 3 if nx >= 0 else 0
		b.combo = f[RC.COMBO]
		b.best_height = f[RC.BEST]
		b.floor_bonus = f[RC.FBON]
		b.run_score = f[RC.SCORE]
		b.track_timer = f[RC.TT] / 1000.0
		b.drop_t = f[RC.DT] / 1000.0
		b.hover_t = f[RC.HT] / 1000.0
		b.land_timer = f[RC.LT] / 1000.0
		b.turn_tag = f[RC.TAG] / 1000.0
		b.run_time = f[RC.RUN] / 1000.0
		b.creep_time = f[RC.CREEP] / 1000.0
		_lava_to = float(f[RC.LAVA])
		if bool(e.get("full", false)):
			b.lava_y = _lava_to
	if b.cats.size() == 4:
		b.entry_age = prior.get([b.piece_type, b.piece_rot, b.piece_pos], 0.0) if animate_entry and b.piece_type != "" else EscapeBoard.ENTRY_TIME
	b.loose.clear()
	for l: Array in e.get("lo", []):
		b.loose.append({"t": str(l[0]), "r": int(l[1]), "p": Vector2i(int(l[2]), int(l[3])),
				"s": int(l[4]) as EscapeBoard.PieceState, "ft": 0.0, "lt": float(l[6]) / 1000.0,
				"o": int(l[5]), "f0": int(l[3]), "k": l.size() > 7 and int(l[7]) != 0,
				"x": int(l[8]) if l.size() > 8 else 0})
		if l.size() > 9 and int(l[9]) >= 0:
			b.loose.back()["trail_age"] = float(l[9])/1000.0
		elif animate_entry and l.size() > 9:
			var item: Dictionary = b.loose.back()
			if item.s == EscapeBoard.PieceState.FALLING and not item.k:
				var age := float(prior.get([item.t, item.r, item.p], 0.0))
				# Keep the visual clock through the variable-length top entry.
				if age < EscapeBoard.ENTRY_TIME:
					item.entry_age = age
	for fx: Array in e.get("fx", []):
		_fire(fx)
	var rv: Array = e.get("rv", [])
	for i in mini(rv.size(), b.revives.size()):
		b.revives[i] = int(rv[i])
	for ent: Array in e.get("c", []):
		var s := int(ent[0])
		if s < 0 or s >= b.cats.size():
			continue
		var c: Player = b.cats[s]
		if not c.alive and not bool(c.get("out")):
			c.set("revive_left", float(ent[3]) / 1000.0)
		if s == my_seat:
			continue
		c.set("invuln", float(ent[4]) / 1000.0)
		if bool(c.get("remote")) and bool(c.get("ai")) and ent.size() > 5 and c.alive \
				and int(ent[2]) >= int(c.get("life")):
			c.call("net_apply", ent.slice(5))
	if e.has("hz"):
		_haz_apply(e.hz)
	if e.has("jb"):
		b.jam_apply(e.jb)
	if grid_moved:
		b.net_unstick_me()


func _flag(d: Dictionary, c: Vector2i, on: int) -> void:
	if on != 0:
		d[c] = true
	else:
		d.erase(c)


func _haz_apply(hz: Dictionary) -> void:
	var h: Node = board._haz_node()
	h.spike_drops = (hz.get("sd", []) as Array).duplicate(true)
	h.bolts = (hz.get("bo", []) as Array).duplicate(true)
	h.fires = (hz.get("fi", []) as Array).duplicate(true)
	board.piece_spike = int(hz.get("ps", 0)) != 0
	var ns := int(hz.get("ns", 0)) != 0
	if ns != board.next_spike:
		board.next_spike = ns
		EventBus.next_piece_changed.emit(board.next_type)  # NEXT 판을 가시 모습으로 다시 그린다
	var pops: Array = hz.get("sp", [])
	for i in range(0, pops.size() - 2, 3):
		var cell := Vector2i(int(pops[i]), int(pops[i+1]))
		h.spike_pops[cell] = maxf(float(h.spike_pops.get(cell, 0)), float(pops[i+2]) / 1000.0)
	h.spike_life.clear()
	var sl: Array = hz.get("sl", [])
	for j in range(0, sl.size() - 2, 3):
		var c := Vector2i(int(sl[j]), int(sl[j + 1]))
		h.spike_life[c] = float(sl[j + 2]) / 1000.0
		if board.grid.has(c):
			board.grid[c] = h.SPIKE  # 판 흐름은 가시 칸을 방해 블록(G)으로 접어 보낸다 — 가시로 되돌린다
	h.queue_redraw()


## 방장 판 연출 하나를 여기서 일으킨다 (replay_driver._fire 와 같은 종류).
func _fire(e: Array) -> void:
	var b := board
	match str(e[0]):
		"sh":
			b.shake(float(e[1]))
		"du":
			b._spawn_dust(e[1], int(e[2]), float(e[3]), e[4])
		"sd":
			var art := int(e[5]) if e.size() > 5 and e[5] is int else EscapeBoard.HitArt.DEFAULT
			b._spawn_shards(e[1], e[2], int(e[3]), float(e[4]), clampi(art, 0, EscapeBoard.HitArt.WEAPON))
		"sf":
			var name_s := str(e[1])
			if e.size() >= 5 and e[4] is int:
				b.play_shot_for(int(e[4]), name_s, float(e[2]))
			elif name_s == "jelly_bomb":
				b._blast_sound(float(e[2]), 0.9, 0.125)
			elif name_s == "break" and e.size() >= 5 and str(e[4]) == "weapon_break":
				b.play_break_for_match(float(e[2]), float(e[3]))
				b._break_pulse()
			else:
				Sfx.play(name_s, float(e[2]), float(e[3]))
		"bus":
			EventBus.callv("emit_signal", [StringName(str(e[1]))] + (e[2] as Array))
		"kv":
			b.set(str(e[1]), float(e[2]))
		"ar":
			var arr: Array = b.get(str(e[1]))
			var item: Array = (e[2] as Array).duplicate(true)
			var fields := int(EscapeBoard.REC_FX_ARRAYS.get(str(e[1]), item.size()))
			if e[1] in ["break_fx", "row_flash"] and item.size() >= 3 and item[2] is int:
				fields = 3
			item.resize(fields)
			item.append(true)  # 받아 그린 것 — 여기서 다시 기록하지 않는다
			arr.append(item)
			if e[1] == "wfx" and e.size() > 3 and e[3] is int:
				b.bind_remote_shot(item, e[3])
		"bn":
			b.banner_key = str(e[1])
			b.banner_y = float(e[2])
			b.banner_age = float(e[3])
		"fp":
			b.floor_pop_n = int(e[1])
			b.floor_pop_age = float(e[2])
			b.emit_signal("clear_reward", b.floor_pop_n, b.combo)
		"bm":
			b.bomb_load(e[1], e[2])


## 받은 것 사이를 매 프레임 흐르게 — 연출 나이 · 흔들림 · 카메라 · 용암 · 폭탄 심지 · 부활 카운트.
func _follow_flow(dt: float) -> void:
	var b := board
	if not b.puppet:
		return
	b._age_fx(dt)
	for piece: Dictionary in b.loose:
		if piece.has("entry_age"):
			piece.entry_age += dt
		if piece.has("trail_age"):
			piece.trail_age += dt
	b._update_shake(dt)
	b.lava_phase += dt
	if not is_nan(_lava_to):
		b.lava_y = lerpf(b.lava_y, _lava_to, clampf(dt * LAVA_EASE, 0.0, 1.0))
	var keep: Player = b.player
	b.player = b.view_cat()
	b._follow_cam(dt)
	b.player = keep
	b.bomb_look(dt)
	for c: Player in b.cats:
		if not c.alive and not bool(c.get("out")):
			c.set("revive_left", maxf(float(c.get("revive_left")) - dt, 0.0))
	if b.haz != null:
		b.haz.queue_redraw()
	b.queue_redraw()


## 따라가는 기기의 무기 — 쿨타임은 여기서 세고, 쏘는 것은 방장에게 부탁한다(맞는 판정이 방장 판에 있다).
func _follow_weapon(dt: float) -> void:
	var b := board
	if b.weapon_id == "" or not b.puppet:
		return
	_wf_wait = maxf(_wf_wait - dt, 0.0)
	var frozen: bool = b.is_paused or not b.playing
	if not frozen:
		b.weapon_cd = maxf(b.weapon_cd - dt, 0.0)
		if b.weapon_chain > 0:
			b.weapon_chain_t -= dt
			if b.weapon_chain_t <= 0.0:
				b.weapon_chain = 0
				b.weapon_cd = Weapons.cooldown(b.weapon_id, b.weapon_lv)
	var me: Player = b.me
	if frozen or me == null or not me.alive or not Input.is_action_just_pressed("skill"):
		return
	if b.weapon_cd > 0.0 or _wf_wait > 0.0:
		Sfx.play("error")
		return
	_wf_wait = WF_WAIT
	_send({"k": "wf", "d": int(signf(me._axis())), "w": b.weapon_id, "l": maxi(b.weapon_lv, 1),
			"ch": b.weapon_chain})


func _show_weapon_pose(seat: int, pose: Variant) -> void:
	if not pose is Array or pose.size() != 2 or board == null or seat < 0 or seat >= board.cats.size():
		return
	var cat: Player = board.cats[seat]
	if cat == null or not cat.alive or cat._held_id() == "":
		return
	cat.gear_pose.start(cat._held_id(), cat._held_lv(), 0, float(pose[0]), [])
	cat.gear_pose.extra_angle = float(pose[1])


func _on_weapon_reply(e: Dictionary) -> void:
	_wf_wait = 0.0
	var b := board
	if not bool(e.get("ok", false)):
		Sfx.play("error")
		return
	b.weapon_cd = float(e.get("cd", Weapons.cooldown(b.weapon_id, b.weapon_lv)))
	b.weapon_chain = int(e.get("ch", 0))
	b.weapon_chain_t = float(e.get("ct", 0.0))
	b.weapon_uses += 1
	GameState.haptic(0.5, 0.04, 40)
	if e.has("sp") and b.me != null:
		b.me.spring_launch(float(e.sp))
	if e.has("hk") and b.me != null:
		var hk: Array = e.hk
		b.me.hook_start(Vector2(float(hk[0]), float(hk[1])), float(hk[2]), int(hk[3]) if hk.size() > 3 else 0)


# --- 받기 -------------------------------------------------------------------------


func _on_received(from_seat: int, e: Dictionary) -> void:
	if _left:
		return
	_heard[from_seat] = _now()
	var k := str(e.get("k", ""))
	if k == "pz":
		_away[from_seat] = true
		return
	_away.erase(from_seat)
	if k == "bk":
		return
	if k == "vo":
		if voice != null and not _gone.has(from_seat):
			voice.receive(from_seat, e)
		return
	if k == "pg":
		var po := {"k": "po", "to": from_seat, "t": e.get("t", 0)}
		if _lag_ms > 0:
			_po_wait.append([_now() + _lag_ms / 1000.0, po])
		else:
			_send(po, false)
		return
	if k == "po":
		if int(e.get("to", -1)) == my_seat:
			var a: Array = _rtt.get(from_seat, [])
			a.append((Time.get_ticks_usec() - int(e.get("t", 0))) / 1000.0)
			if a.size() > RTT_KEEP:
				a.pop_front()
			_rtt[from_seat] = a
		return
	if k == "rt":
		_rtt_rep[from_seat] = e.get("r", {})
		return
	if k != "s" and k != "st":
		_log("got %s from %d" % [k, from_seat])
	match k:
		"hi":
			_ver[from_seat] = int(e.get("v", 0))
			if int(e.get("v", 0)) != CoopRules.PROTO:
				push_warning("coop: seat %d rule version %s != %d — dropped" % [from_seat, str(e.get("v")),
						CoopRules.PROTO])
				if net != null:
					net.kick(from_seat)
				_drop_seat(from_seat)
		"go":
			if not started:
				# 방장 = "go" 에 실린 자리(지연이 가장 짧은 사람), 없으면 먼저 "go" 를 낸 사람
				var h := int(e.get("h", from_seat))
				host_order = e.get("ho", [])
				rtt_ms = e.get("ms", {})
				if h != host_seat:
					_set_host(h)
				_log("go from %d host=%d order=%s" % [from_seat, h, str(host_order)])
				_begin_play()
		"s":
			if from_seat >= 0 and from_seat < board.cats.size() and from_seat != my_seat:
				var c: Player = board.cats[from_seat]
				if bool(c.get("remote")) and not bool(c.get("ai")) and c.alive and int(e.get("n", 0)) >= int(c.get("life")):
					c.call("net_apply", e.get("c", []))
		"st":
			if not is_host() and from_seat == host_seat:
				_apply_st(e)
		"dn":
			if not is_host():
				board.net_down(int(e.get("s", -1)), bool(e.get("o", false)), int(e.get("p", 0)), int(e.get("l", 0)))
		"up":
			if not is_host():
				var p: Array = e.get("p", [0, 0])
				board.net_up(int(e.get("s", -1)), Vector2(float(p[0]), float(p[1])))
		"end":
			if not is_host():
				var op: Array = e.get("op", [])
				for j in range(0, op.size() - 1, 2):
					board.out_place[int(op[j])] = int(op[j + 1])
				board._team_over()
		"ai":
			var s := int(e.get("s", -1))
			if s == my_seat:
				if started and board.playing:
					_go_out("replaced")  # 다른 기기에서는 이미 내 자리를 AI 가 맡았다 — 두 판으로 갈라지지 않게 빠진다
			elif s >= 0:
				_gone[s] = true
				_to_ai(s, true)
		"quit":
			_drop_seat(from_seat)
		"wr":
			var seat := int(e.get("s", -1))
			if from_seat == host_seat and not is_host() and bool(e.get("ok", false)):
				_show_weapon_pose(seat, e.get("pose"))
			if from_seat == host_seat and not is_host() and seat == my_seat:
				_on_weapon_reply(e)
		"brk", "shv", "wf", "ht":
			if is_host():
				_host_request(from_seat, e)
