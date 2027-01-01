extends Node
## 대전 P2P 연결 — 같은 판 사람끼리 WebRTC 로 서로 다 잇는다(메시, 최대 4명).
## 연결 정보는 battle_signal.gd 가 건네고(서버는 거기까지), 판 데이터(상대 판 스트림 메시지,
## board_feed.gd 머리 참고)는 여기 데이터 채널로만 오간다. STUN(공개) + TURN(Cloudflare — 판마다 서버 함수
## turn-credentials 에서 10분짜리 계정을 받는다, battle_server.gd ice_servers). TURN 을 못 받으면 STUN 만으로 잇는다.
## 안드로이드·iOS·윈도는 webrtc-native 확장(addons/webrtc_native), 웹은 브라우저 WebRTC.
## 자리(seat) = 서버가 정한 사람 순서 0..humans-1, 피어 id = 자리 + 1. 작은 자리가 제안(offer)을 낸다.
## docs/systems/battle.md 8절. class_name 없음 — preload.

const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const Server := preload("res://mobile/battle/battle_server.gd")

const STUN := ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]
## TURN 서버 자리 — 비어 있으면 안 쓴다. 예: [{"urls": ["turn:turn.example.com:3478"], "username": "", "credential": ""}]
const TURN: Array = []
const ICE_WAIT := 3.0  # TURN 계정을 이만큼만 기다린다 — 넘으면 STUN 만으로
const POLL_STEP := 0.3  # 연결 정보 받아 보기 간격 (연결 중에만)
const POLL_AFTER := 4.0  # 다 이어진 뒤에도 이만큼 더 받아 본다 (늦게 온 ICE)

## 같은 판 사람이 다 이어졌다
signal all_connected()
## 판 메시지를 받았다 (보낸 자리 · 메시지)
signal received(from_seat: int, e: Dictionary)
## 한 사람이 끊겼다
signal peer_lost(seat: int)

var seat := 0
var humans := 1
var signaler: RefCounted  # battle_signal.gd
var mp: WebRTCMultiplayerPeer
var conns := {}  # 자리 -> WebRTCPeerConnection
var connected := {}  # 자리 -> true (한 번이라도 이어진 사람)
var lost := {}  # 자리 -> true
var ok := false  # 확장·브라우저에서 WebRTC 를 쓸 수 있었다
var _remote_set := {}  # 자리 -> 상대 설명을 받았다
var _ice_wait := {}  # 자리 -> 상대 설명보다 먼저 온 ICE
var _poll_t := 0.0
var _since_all := -1.0
var _done := false
var fetch_ice := false  # 참이면 연결 전에 서버에서 TURN 계정을 받는다 (진짜 판만 — 시험 통로는 거짓)
var relay_only := false  # 시험: TURN 을 거친 길(relay 후보)만 쓴다 — TURN 이 실제로 되는지 볼 때
var ice_servers: Array = []  # 서버에서 받은 TURN(·STUN) 목록
var _opening := false  # 연결을 만드는 중 (TURN 계정 기다림) — 그동안은 연결 정보를 받아 보지 않는다


## 연결을 시작한다. 실패(WebRTC 없음)면 false — 부르는 쪽이 오프라인으로.
func begin(my_seat: int, n_humans: int, sig: RefCounted) -> bool:
	seat = my_seat
	humans = n_humans
	signaler = sig
	mp = WebRTCMultiplayerPeer.new()
	if mp.create_mesh(seat + 1) != OK:
		return false
	mp.peer_disconnected.connect(_on_peer_disconnected)
	mp.peer_connected.connect(func(_id: int) -> void: _check_all())
	# 이 기기에서 WebRTC 를 쓸 수 있는가 (확장이 없는 플랫폼이면 여기서 실패)
	var probe := WebRTCPeerConnection.new()
	if probe.initialize({"iceServers": []}) != OK:
		return false
	probe.close()
	if fetch_ice:
		_opening = true
		_open_after_ice.call_deferred()
	else:
		_open_conns()
	ok = true
	if humans <= 1:
		_finish_connect()
	return true


func _open_after_ice() -> void:
	var got := {"done": false, "list": []}
	var fetch := func() -> void:
		got.list = await Server.ice_servers()
		got.done = true
	fetch.call()
	var t := 0.0
	while not got.done and t < ICE_WAIT and mp != null:
		await get_tree().process_frame
		t += get_process_delta_time()
	ice_servers = got.list if got.done else []
	_opening = false
	if mp == null:
		return  # 기다리는 사이 판을 떠났다
	_open_conns()


func _open_conns() -> void:
	for s in humans:
		if s == seat:
			continue
		var c := WebRTCPeerConnection.new()
		if c.initialize(_config()) != OK and c.initialize({"iceServers": [{"urls": STUN}]}) != OK:
			continue  # 받은 TURN 목록이 이상하면 STUN 만으로 다시
		c.session_description_created.connect(_on_sdp.bind(s))
		c.ice_candidate_created.connect(_on_ice.bind(s))
		conns[s] = c
		mp.add_peer(c, s + 1)
		if seat < s:
			c.create_offer()


func _config() -> Dictionary:
	if signaler != null and signaler.dir != "":
		return {"iceServers": []}
	var servers: Array = [{"urls": STUN}]
	servers.append_array(TURN)
	servers.append_array(ice_servers)
	return {"iceServers": servers}


func _on_sdp(type: String, sdp: String, s: int) -> void:
	conns[s].set_local_description(type, sdp)
	signaler.send(s, type, sdp)


func _on_ice(media: String, index: int, name: String, s: int) -> void:
	if relay_only and name.find("typ relay") < 0:
		return
	signaler.send(s, "ice", JSON.stringify([media, index, name]))


func _process(delta: float) -> void:
	if mp == null:
		return
	# 받은 메시지·끊김을 처리하는 쪽이 그 자리에서 판을 떠나 close() 를 부를 수 있다(mp = null). 출시용 엔진은
	# 빈 객체를 부르면 오류 대신 앱이 죽는다 — 메시지마다 아직 같은 연결인지 본다 (2026-12-12 판 끝 크래시).
	var cur := mp
	cur.poll()
	while mp == cur and cur.get_available_packet_count() > 0:
		var from := cur.get_packet_peer() - 1
		var pkt := cur.get_packet()
		var v: Variant = bytes_to_var(pkt)
		if v is Dictionary and not kicked.has(from):
			received.emit(from, v)
	if mp == null:
		return
	if _since_all >= 0.0:
		_since_all += delta
	if signaler == null or _opening or (_since_all > POLL_AFTER):
		return
	_poll_t += delta
	if _poll_t >= POLL_STEP:
		_poll_t = 0.0
		_pull()


func _pull() -> void:
	var msgs: Array = await signaler.poll()
	for m: Array in msgs:
		if mp == null:
			return  # 기다리는 사이 · 앞 메시지("bye")를 처리하다 판을 떠났다
		_apply(int(m[0]), str(m[1]), str(m[2]))


func _apply(s: int, kind: String, payload: String) -> void:
	if not conns.has(s):
		return
	var c: WebRTCPeerConnection = conns[s]
	match kind:
		"offer", "answer":
			c.set_remote_description(kind, payload)
			_remote_set[s] = true
			for ice: Array in _ice_wait.get(s, []):
				c.add_ice_candidate(str(ice[0]), int(ice[1]), str(ice[2]))
			_ice_wait.erase(s)
		"ice":
			var v: Variant = JSON.parse_string(payload)
			if not (v is Array) or (v as Array).size() < 3:
				return
			if relay_only and str(v[2]).find("typ relay") < 0:
				return
			if _remote_set.has(s):
				c.add_ice_candidate(str(v[0]), int(v[1]), str(v[2]))
			else:
				var q: Array = _ice_wait.get(s, [])
				q.append(v)
				_ice_wait[s] = q
		"bye":
			_lose(s)


func _check_all() -> void:
	if _opening or mp == null:
		return
	for s: int in conns:
		if mp.has_peer(s + 1) and (mp.get_peer(s + 1) as Dictionary).get("connected", false):
			connected[s] = true
	var n := 0
	for s: int in conns:
		if connected.has(s) or lost.has(s):
			n += 1
	if n >= conns.size():
		_finish_connect()


func _finish_connect() -> void:
	if _done:
		return
	_done = true
	_since_all = 0.0
	all_connected.emit()


## 시간이 다 됐는데 안 이어진 사람은 놓는다 (battle_main 이 부른다).
func give_up_waiting() -> void:
	for s: int in conns:
		if not connected.has(s):
			_lose(s)
	_finish_connect()


func _on_peer_disconnected(id: int) -> void:
	_lose(id - 1)


func _lose(s: int) -> void:
	if lost.has(s) or s == seat:
		return
	lost[s] = true
	peer_lost.emit(s)
	_check_all()


## 이 사람과는 판을 하지 않는다 (판 규칙 버전이 다름 — battle_online) — 연결을 끊고 놓는다.
var kicked := {}


func kick(s: int) -> void:
	if s == seat or kicked.has(s):
		return
	kicked[s] = true
	if mp != null and mp.has_peer(s + 1):
		mp.remove_peer(s + 1)
	_lose(s)


func is_up(s: int) -> bool:
	return s == seat or (connected.has(s) and not lost.has(s))


## 같은 판 모두에게. reliable = 확실하게·순서대로(블록 놓음·방해 줄·탈락 …),
## 아니면 잃어도 되는 길(10Hz 냥이 상태 — 다음 것이 곧 온다).
func send(e: Dictionary, reliable := true) -> void:
	if mp == null or not ok:
		return
	mp.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable
			else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	# During the mesh handshake some data channels are still opening.
	var packet := var_to_bytes(e)
	for s: int in conns:
		if not is_up(s) or not mp.has_peer(s + 1):
			continue
		var channels: Array = mp.get_peer(s + 1).get("channels", [])
		if channels.size() >= 3 and channels.all(func(ch: WebRTCDataChannel) -> bool:
			return ch.get_ready_state() == WebRTCDataChannel.STATE_OPEN):
			mp.set_target_peer(s + 1)
			mp.put_packet(packet)


## 지금 이어져 있는 사람 수 (나 빼고).
func up_count() -> int:
	var n := 0
	for s: int in conns:
		if is_up(s):
			n += 1
	return n


## 판을 떠난다 — 남은 사람에게 알리고 닫는다. 받은 메시지를 처리하는 도중에도 불린다 — 진짜로 닫는 일은
## 그 처리가 끝난 뒤로 미룬다(엔진이 사람 목록을 도는 중에 닫으면 안 된다).
func close() -> void:
	if mp == null:
		return
	if signaler != null:
		for s: int in conns:
			if not lost.has(s):
				signaler.send(s, "bye", "")
	_shut.call_deferred(mp, conns.values())
	mp = null


static func _shut(p: WebRTCMultiplayerPeer, cs: Array) -> void:
	p.close()
	for c: WebRTCPeerConnection in cs:
		c.close()


## 씬이 사라질 때 열린 채로 남지 않게 (앱 종료 · 로비로).
func _exit_tree() -> void:
	if mp != null:
		var p := mp
		mp = null
		_shut(p, conns.values())
