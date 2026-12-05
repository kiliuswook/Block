extends Node
## 대전 P2P 연결 — 같은 판 사람끼리 WebRTC 로 서로 다 잇는다(메시, 최대 4명).
## 연결 정보는 battle_signal.gd 가 건네고(서버는 거기까지), 판 데이터(상대 판 스트림 메시지,
## board_feed.gd 머리 참고)는 여기 데이터 채널로만 오간다. STUN 만 쓰고 TURN 은 자리만 있다(TURN).
## 안드로이드·iOS·윈도는 webrtc-native 확장(addons/webrtc_native), 웹은 브라우저 WebRTC.
## 자리(seat) = 서버가 정한 사람 순서 0..humans-1, 피어 id = 자리 + 1. 작은 자리가 제안(offer)을 낸다.
## docs/systems/battle.md 8절. class_name 없음 — preload.

const SIGNAL := preload("res://mobile/battle/battle_signal.gd")

const STUN := ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]
## TURN 서버 자리 — 비어 있으면 안 쓴다. 예: [{"urls": ["turn:turn.example.com:3478"], "username": "", "credential": ""}]
const TURN: Array = []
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
	for s in humans:
		if s == seat:
			continue
		var c := WebRTCPeerConnection.new()
		if c.initialize(_config()) != OK:
			return false  # 확장이 없다(예: 지원하지 않는 플랫폼)
		c.session_description_created.connect(_on_sdp.bind(s))
		c.ice_candidate_created.connect(_on_ice.bind(s))
		conns[s] = c
		mp.add_peer(c, s + 1)
		if seat < s:
			c.create_offer()
	ok = true
	if humans <= 1:
		_finish_connect()
	return true


func _config() -> Dictionary:
	var servers: Array = [{"urls": STUN}]
	servers.append_array(TURN)
	return {"iceServers": servers}


func _on_sdp(type: String, sdp: String, s: int) -> void:
	conns[s].set_local_description(type, sdp)
	signaler.send(s, type, sdp)


func _on_ice(media: String, index: int, name: String, s: int) -> void:
	signaler.send(s, "ice", JSON.stringify([media, index, name]))


func _process(delta: float) -> void:
	if mp == null:
		return
	mp.poll()
	while mp.get_available_packet_count() > 0:
		var from := mp.get_packet_peer() - 1
		var pkt := mp.get_packet()
		var v: Variant = bytes_to_var(pkt)
		if v is Dictionary:
			received.emit(from, v)
	if _since_all >= 0.0:
		_since_all += delta
	if signaler == null or (_since_all > POLL_AFTER):
		return
	_poll_t += delta
	if _poll_t >= POLL_STEP:
		_poll_t = 0.0
		_pull()


func _pull() -> void:
	var msgs: Array = await signaler.poll()
	for m: Array in msgs:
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
			if _remote_set.has(s):
				c.add_ice_candidate(str(v[0]), int(v[1]), str(v[2]))
			else:
				var q: Array = _ice_wait.get(s, [])
				q.append(v)
				_ice_wait[s] = q
		"bye":
			_lose(s)


func _check_all() -> void:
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


func is_up(s: int) -> bool:
	return s == seat or (connected.has(s) and not lost.has(s))


## 같은 판 모두에게. reliable = 확실하게·순서대로(블록 놓음·방해 줄·탈락 …),
## 아니면 잃어도 되는 길(10Hz 냥이 상태 — 다음 것이 곧 온다).
func send(e: Dictionary, reliable := true) -> void:
	if mp == null or not ok:
		return
	mp.set_target_peer(MultiplayerPeer.TARGET_PEER_BROADCAST)
	mp.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable
			else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	mp.put_packet(var_to_bytes(e))


## 지금 이어져 있는 사람 수 (나 빼고).
func up_count() -> int:
	var n := 0
	for s: int in conns:
		if is_up(s):
			n += 1
	return n


## 판을 떠난다 — 남은 사람에게 알리고 닫는다.
func close() -> void:
	if signaler != null:
		for s: int in conns:
			if not lost.has(s):
				signaler.send(s, "bye", "")
	if mp != null:
		mp.close()
	mp = null
