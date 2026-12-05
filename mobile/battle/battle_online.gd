extends Node
## 네트워크 대전 한 판의 진행 — 대전 판(battle_main)·심판(battle_match)과 P2P 연결(battle_net) 사이.
##   - 연결: 같은 판 사람끼리 WebRTC 메시. 다 이어지면(또는 CONNECT_WAIT 뒤) 방장이 "go" 를 보내고
##     모두 3·2·1 을 시작한다. 끝내 안 이어진 사람은 시작과 함께 탈락.
##   - 보내기: 내 판 스트림 전부(10Hz 상태는 잃어도 되는 길, 나머지는 확실한 길). 방장은 AI 자리의
##     스트림도 보낸다. 메시지마다 "p" = 누구의 판인가(Feed id).
##   - 받기: 상대 판 스트림을 그 자리 Feed 에 넣는다. 블록 놓음·방해 줄은 battle_verify 로 다시 맞춰 보고
##     맞지 않으면 버린다. 나에게 온 방해 줄은 내 받을 줄에, 방장이면 AI 에게 온 것도 그 AI 에게.
##   - 판 방장(자리 번호가 가장 작은, 이어져 있는 사람 — 처음엔 매칭 함수가 정한 자리 0): 판 시계(1초마다
##     "clk"), AI 자리 굴리기, 탈락 순위("rank"), 끝("end" + 모두의 순위), 끊긴 사람 탈락("out").
##     방장이 사라지면 다음 사람이 AI 판을 거울에서 이어받는다(ai_player.adopt).
##   - 끊김: LOST_AFTER 초 동안 아무것도 안 오면 그 사람은 탈락. 스스로 나가면 "quit" 를 보내 바로 탈락.
##   - 결과: 판이 끝나면(또는 내가 나가면) battle_server.submit_and_settle — 내 순위 + 모두의 순위 표를 내고,
##     서버가 사람 과반이 같은 순위를 냈을 때만 트로피를 바꾼다.
## docs/systems/battle.md 8절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")
const NET := preload("res://mobile/battle/battle_net.gd")
const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const Server := preload("res://mobile/battle/battle_server.gd")
const Verify := preload("res://mobile/battle/battle_verify.gd")

const CONNECT_WAIT := 10.0  # 이만큼 지나도 안 이어진 사람은 놓고 시작한다
const GO_WAIT := 16.0  # 방장의 "go" 를 이만큼 못 받으면 방장을 다시 정한다
const LOST_AFTER := 15.0  # 이만큼 아무 메시지도 없으면 탈락
const CLOCK_STEP := 1.0  # 방장의 판 시계 알림 간격
const CLOCK_SNAP := 0.3  # 내 시계가 이보다 어긋나면 방장 시계로 맞춘다
const END_WAIT := 4.0  # 판이 끝날 때가 됐는데 방장의 "end" 가 없으면 이만큼 뒤 스스로 끝낸다
const HI_STEP := 1.0  # 판 규칙 버전 인사("hi")를 시작 전까지 이 간격으로 보낸다
const HI_WAIT := 3.0  # 이어진 뒤 이만큼 "hi" 가 없으면 옛 버전으로 보고 끊는다

## 3·2·1 을 시작해도 된다
signal go()
## 방장이 나를 탈락시켰다 (오래 끊겨 있었다) — 내 판을 끝내야 한다
signal kicked()
## 방장이 바뀌었다
signal host_changed(seat: int)

var battle: Node  # battle_match.gd
var net: Node  # battle_net.gd
var verify: RefCounted  # battle_verify.gd
var match_id := ""
var my_seat := 0
var humans := 1
var ids: Array = []  # 자리 -> 사람 Feed id
var host_seat := 0
var started := false
var submitted := false
var _t := 0.0  # 연결을 시작한 뒤 흐른 시간
var _go_sent := false
var _heard := {}  # 자리 -> 마지막으로 무언가 받은 때 (판 시간이 아니라 실제 초)
var _gone := {}  # 자리 -> true (탈락 처리한 사람)
var _applying := false
var _clk_t := 0.0
var _end_t := -1.0
var _sent_ranks := {}  # Feed id -> 보낸 순위 (방장)
var _ver := {}  # 자리 -> 받은 판 규칙 버전
var _first := {}  # 자리 -> "hi" 없이 처음 무언가 받은 때
var _hi_t := 0.0
var bad := {}  # 자리 -> true (판 규칙 버전이 달라 끊은 사람)


## info = {"match", "seat", "humans", "ids"} (매칭 판 정보). sig = battle_signal.gd (없으면 서버 통로).
func begin(match_node: Node, info: Dictionary, sig: RefCounted = null) -> void:
	battle = match_node
	match_id = str(info.get("match", ""))
	my_seat = int(info.get("seat", 0))
	ids = Array(info.get("ids", []))
	humans = maxi(1, ids.size())
	verify = Verify.new(battle.seed_value)
	for i in battle.feeds.size():
		var f: Feed = battle.feeds[i]
		var idx: int = i
		f.pushed.connect(func(e: Dictionary) -> void: _relay(idx, e))
	battle.player_out.connect(_on_player_out)
	battle.finished.connect(_on_finished)
	var now := _now()
	for s in humans:
		_heard[s] = now
	if sig == null:
		sig = SIGNAL.new()
		sig.match_id = match_id
	sig.seat = my_seat
	net = NET.new()
	net.name = "Net"
	add_child(net)
	net.received.connect(_on_received)
	net.all_connected.connect(_on_all_connected)
	net.fetch_ice = not match_id.begins_with("test-")  # 진짜 판만 TURN 계정을 받는다
	net.relay_only = Engine.has_meta("battle_relay_only")  # 시험: TURN 길만
	var ok: bool = humans > 1 and net.begin(my_seat, humans, sig)
	if not ok:
		# WebRTC 를 못 쓴다 · 혼자 잡힌 판 — 다른 사람은 다 놓고 내가 방장으로 AI 와 치른다.
		for s in humans:
			if s != my_seat:
				_gone[s] = true
		_set_host(my_seat)
		_start_go()
		return
	_set_host(0)


func is_host() -> bool:
	return host_seat == my_seat


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	if battle == null:
		return
	_t += delta
	if not started:
		_hi_t += delta
		if _hi_t >= HI_STEP:
			_hi_t = 0.0
			_send({"k": "hi", "v": Rules.PROTO})
		if net != null and not net._done and _t >= CONNECT_WAIT:
			net.give_up_waiting()  # 다 못 이었어도 시작한다 (못 이은 사람은 시작과 함께 탈락)
		if _t >= GO_WAIT and not _go_sent:
			_pick_host()
			if is_host():
				_start_go()
			else:
				_t = CONNECT_WAIT  # 새 방장에게 기회를 한 번 더
		return
	if battle.ended:
		return
	# 끊긴 사람
	var now := _now()
	for s in humans:
		if s == my_seat or _gone.has(s):
			continue
		if now - float(_heard.get(s, now)) > LOST_AFTER:
			_drop_seat(s)
	if is_host():
		_clk_t += delta
		if _clk_t >= CLOCK_STEP:
			_clk_t = 0.0
			_send({"k": "clk", "t": battle.clock})
	else:
		# 끝날 때가 됐는데 방장이 말이 없다 — 조금 기다린 뒤 스스로 끝낸다.
		var due: bool = battle.running and (battle.clock >= Rules.TIME_LIMIT or battle.alive_count() <= 1)
		if due:
			if _end_t < 0.0:
				_end_t = 0.0
			_end_t += delta
			if _end_t >= END_WAIT:
				battle.finish_local()
		else:
			_end_t = -1.0


# --- 연결 · 방장 ---------------------------------------------------------------


func _on_all_connected() -> void:
	_send({"k": "hi", "v": Rules.PROTO})
	if started:
		return
	_pick_host()
	if is_host():
		_start_go()


func _start_go() -> void:
	if _go_sent:
		return
	_go_sent = true
	_send({"k": "hi", "v": Rules.PROTO})  # 같은 확실한 길이라 "go" 보다 먼저 닿는다
	_send({"k": "go"})
	_begin_play()


func _begin_play() -> void:
	if started:
		return
	started = true
	var now := _now()
	for s in humans:
		_heard[s] = now
	go.emit()
	# 끝내 안 이어진 사람은 시작과 함께 탈락 (방장이 정하고 알린다)
	if is_host() and net != null:
		for s in humans:
			if s != my_seat and not net.is_up(s):
				_drop_seat(s)


## 방장 = 남아 있는(이어진) 사람 중 자리 번호가 가장 작은 사람.
func _pick_host() -> void:
	var h := my_seat
	for s in humans:
		if s == my_seat:
			continue
		if _gone.has(s):
			continue
		if net != null and not net.is_up(s):
			continue
		h = mini(h, s)
	_set_host(h)


func _set_host(s: int) -> void:
	var changed := s != host_seat
	host_seat = s
	battle.follower = not is_host()
	battle.run_ais = is_host()
	if changed and is_host() and started:
		_take_over()
	if changed:
		host_changed.emit(s)


## 방장을 이어받았다 — AI 자리를 거울에서 이어 굴리고, 이미 끝났어야 할 판이면 끝낸다.
func _take_over() -> void:
	for i in battle.ais.size():
		var ai: RefCounted = battle.ais[i]
		if ai != null:
			ai.adopt(battle.feeds[i])
	for f: Feed in battle.feeds:
		if f.rank > 0:
			_sent_ranks[f.id] = f.rank
	if battle.running and (battle.clock >= Rules.TIME_LIMIT or battle.alive_count() <= 1):
		battle.finish_local()


## 자리 s 가 끊겼다 · 나갔다 — 탈락으로 친다. 방장이면 순위를 알리고, 방장이 나간 것이면 새 방장을 정한다.
func _drop_seat(s: int) -> void:
	if _gone.has(s) or s == my_seat:
		return
	_gone[s] = true
	var i := _index_of(str(ids[s]) if s < ids.size() else "")
	var was_host := s == host_seat
	if was_host:
		_pick_host()
	if i > 0 and battle.feeds[i].alive and started:
		if is_host():
			_send({"k": "out", "p": battle.feeds[i].id})
		battle.report_death(i)


## 판 규칙 버전이 다른 사람 — 연결을 끊고 탈락으로 친다(시작 전이면 시작할 때 탈락).
func _mismatch(s: int) -> void:
	if bad.has(s):
		return
	bad[s] = true
	if net != null:
		net.kick(s)
	push_warning("battle: seat %d rule version %s != %d — dropped" % [s, str(_ver.get(s, "?")), Rules.PROTO])
	if started:
		_drop_seat(s)


func _index_of(id: String) -> int:
	for i in battle.feeds.size():
		if battle.feeds[i].id == id:
			return i
	return -1


func _seat_of(id: String) -> int:
	return ids.find(id)


# --- 보내기 ---------------------------------------------------------------------


func _send(e: Dictionary) -> void:
	if net != null:
		net.send(e, str(e.get("k", "")) != "s")


## 내 판 · (방장이면) AI 판의 스트림을 같은 판 모두에게.
func _relay(i: int, e: Dictionary) -> void:
	if _applying:
		return  # 받은 메시지를 Feed 에 넣는 중 — 되돌려 보내지 않는다
	var f: Feed = battle.feeds[i]
	if not (f.is_me or (f.is_ai and is_host())):
		return
	var out := e.duplicate()
	out["p"] = f.id
	_send(out)


func _on_player_out(i: int, rank: int) -> void:
	if not is_host():
		return
	var f: Feed = battle.feeds[i]
	_sent_ranks[f.id] = rank
	_send({"k": "rank", "p": f.id, "r": rank})


func _on_finished() -> void:
	if is_host():
		var r := {}
		for f: Feed in battle.feeds:
			r[f.id] = f.rank
		_send({"k": "end", "r": r})
	submit()


## 판을 떠난다 — 남은 사람에게 알리고 닫는다 (판 도중이면 결과도 낸다: 4등).
func leave() -> void:
	_send({"k": "quit"})
	if not submitted and started:
		submit(4)
	if net != null:
		net.close()


## 결과를 낸다 (한 번만). rank_override > 0 이면 그 순위 (중간에 나감 = 4).
func submit(rank_override := 0) -> void:
	if submitted or match_id == "" or match_id.begins_with("test"):
		submitted = true
		return
	submitted = true
	var me: Feed = battle.me()
	var rank := rank_override if rank_override > 0 else me.rank
	if rank <= 0:
		rank = battle.alive_count()
	Server.submit_and_settle(match_id, rank, me.floors, votes(rank))


## 내가 본 사람들의 순위 {사람 Feed id: 순위} — 서버가 과반이 같은 순위인지 본다.
func votes(my_rank := 0) -> Dictionary:
	var v := {}
	for f: Feed in battle.feeds:
		if f.is_ai:
			continue
		var r := f.rank
		if f.is_me and my_rank > 0:
			r = my_rank
		if r <= 0:
			r = 4
		v[f.id] = r
	return v


# --- 받기 ---------------------------------------------------------------------


func _on_received(from_seat: int, e: Dictionary) -> void:
	var k := str(e.get("k", ""))
	# 판 규칙 버전이 같은 사람하고만 판을 한다 — 옛 버전은 "hi" 를 보내지 않는다.
	if k == "hi":
		_ver[from_seat] = int(e.get("v", 0))
		if int(_ver[from_seat]) != Rules.PROTO:
			_mismatch(from_seat)
		return
	if not _ver.has(from_seat):
		if not _first.has(from_seat):
			_first[from_seat] = _now()
		if _now() - float(_first[from_seat]) > HI_WAIT:
			_mismatch(from_seat)
		return  # 인사 전 메시지는 버린다
	_heard[from_seat] = _now()
	var host_msg := from_seat == host_seat
	match k:
		"go":
			if not started or from_seat < host_seat:
				_set_host(from_seat)
			_begin_play()
			return
		"clk":
			if host_msg and not is_host() and absf(battle.clock - float(e.get("t", 0.0))) > CLOCK_SNAP:
				battle.clock = float(e.get("t", 0.0))
			return
		"rank":
			if host_msg:
				var i := _index_of(str(e.get("p", "")))
				if i >= 0:
					var f: Feed = battle.feeds[i]
					f.rank = int(e.get("r", f.rank))
					if f.rank > 1:
						f.alive = false
			return
		"out":
			if host_msg:
				var id := str(e.get("p", ""))
				var i := _index_of(id)
				if i == 0:
					kicked.emit()
				elif i > 0:
					var s := _seat_of(id)
					if s >= 0:
						_gone[s] = true
					if battle.feeds[i].alive:
						battle.report_death(i)
			return
		"end":
			if host_msg and not battle.ended:
				battle.finish_with(Dictionary(e.get("r", {})))
			return
		"quit":
			_drop_seat(from_seat)
			return
	_on_feed_msg(from_seat, e)


## 상대 판 스트림 메시지 하나.
func _on_feed_msg(from_seat: int, e: Dictionary) -> void:
	var id := str(e.get("p", ""))
	var i := _index_of(id)
	if i <= 0:
		return  # 모르는 자리 · 내 판을 사칭
	var f: Feed = battle.feeds[i]
	# 사람 판은 그 사람만, AI 판은 지금 방장만 보낼 수 있다 (내가 방장이면 AI 판은 내가 굴린다).
	if f.is_ai:
		if from_seat != host_seat or is_host():
			return
	elif _seat_of(id) != from_seat:
		return
	if not f.alive and str(e.get("k", "")) != "s":
		return
	var k := str(e.get("k", ""))
	if k == "place" and not verify.check_place(id, f.grid, e):
		return
	if k == "atk" and not verify.check_attack(id, e):
		return
	if k == "s" or k == "die":
		var f_ok: int = verify.check_floor(id, e)
		if f_ok != int(e.get("f", 0)):
			e = e.duplicate()
			e["f"] = f_ok
	_applying = true
	f.push(e)
	_applying = false
	match k:
		"atk":
			var to := _index_of(str(e.get("to", "")))
			var n := int(e.get("n", 0))
			var hole := int(e.get("h", 0))
			if to == 0:
				battle.pending[0].append([n, hole])
			elif to > 0 and battle.feeds[to].is_ai and is_host():
				battle.pending[to].append([n, hole])
			if to >= 0:
				battle.garbage_sent.emit(i, to, n)
		"die":
			battle.report_death(i)
