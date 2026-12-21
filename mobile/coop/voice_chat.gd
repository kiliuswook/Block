extends Node
## 서바이벌 판 음성 채팅 (2026-12-14 원더 "인게임 플레이중 유저들끼리 음성대화 가능하도록") — docs/systems/voice_chat.md.
## 별도 서버 없이 판의 WebRTC 그물(battle_net.gd)로 음성 묶음을 주고받는다 — 메시지 "vo" (잃어도 되는 길).
##  - 말하기: 마이크 버튼을 켜야만 마이크를 연다(권한도 그때 처음 묻는다). 말소리가 날 때만 보낸다(소리 세기 감지).
##  - 듣기: 사람 자리마다 재생기 하나(AudioStreamGenerator 16 kHz). 받은 묶음을 바로 밀어 넣고, 비었다 다시 오면
##    짧은 여유(PREROLL)를 앞에 깔아 끊김을 줄인다. 너무 밀리면(MAX_LAG) 버린다 — 늦은 말보다 짧은 끊김이 낫다.
##  - 자리마다 음소거(내 기기에서만). 설정 '음성 채팅'을 끄면 듣지도 말하지도 않는다.
##  - 스피커 소리가 다시 마이크로 들어가는 메아리를 줄이려고 남의 말이 나오는 동안은 감지 문턱을 올린다(ECHO_*).
## class_name 없음 — preload.

const Codec := preload("res://mobile/coop/voice_codec.gd")

signal mic_changed(on: bool)
## 마이크를 못 연다 (권한 거절 · 기기에 마이크 없음) — 받는 쪽이 알림 띠를 띄운다
signal mic_failed()

const PREROLL := 0.08  # 비었다 다시 시작할 때 앞에 까는 조용한 몫 (초) — 늦게 온 묶음을 기다리는 여유
const MAX_LAG := 0.40  # 재생기에 이만큼 넘게 밀려 있으면 새 묶음을 버린다
const SPEAK_HOLD := 0.30  # 마지막 묶음 뒤 이만큼은 '말하는 중'으로 본다
const VAD_MIN := 0.012  # 이보다 작은 소리는 보내지 않는다 (소리 세기, 0~1)
const VAD_FLOOR_K := 3.0  # 바닥 소음의 이 배수를 넘어야 말소리
const VAD_HANG := 0.35  # 말이 멎은 뒤 이만큼 더 보낸다 (말끝이 잘리지 않게)
const ECHO_HOLD := 0.25  # 남의 말이 끝난 뒤 이만큼 메아리 막기를 유지
const ECHO_K := 3.0  # 메아리 막기 동안 문턱 배수
const MIC_WAIT := 4.0  # 마이크를 켰는데 이만큼 소리 조각이 하나도 안 오면 실패로 친다
const GAIN := 1.6  # 보내기 전 키우기 (휴대폰 마이크는 작게 들어온다) — 넘치면 자른다

var send: Callable  # func(e: Dictionary) — coop_online 이 잃어도 되는 길로 보낸다
var my_seat := 0
var enabled := true  # 설정 '음성 채팅'
var mic_on := false
var muted := {}  # 자리 -> true (내 기기에서 그 사람 소리를 끔)
var tone := false  # 시험: 마이크 대신 0.6초 말하기 · 0.6초 쉬기 사인파를 보낸다 (--voice-tone)
var sent_frames := 0  # 시험·표시: 보낸 묶음 수
var got_frames := {}  # 자리 -> 받은 묶음 수 (시험)
var got_rms := {}  # 자리 -> 받은 소리 세기 평균 (시험)

var _players := {}  # 자리 -> {"p": AudioStreamPlayer, "pb": playback, "end": 재생이 끝나는 때, "q": 마지막 번호}
var _last_rx := {}  # 자리 -> 마지막으로 받은 때
var _seq := 0
var _down: Codec.Down
var _pcm := PackedFloat32Array()  # 16 kHz 로 줄였지만 아직 묶음이 안 된 몫
var _floor := 0.01
var _hang := 0.0
var _talk := false
var _prev := PackedByteArray()  # 말이 시작되기 바로 앞 묶음 (첫소리가 잘리지 않게 같이 보낸다)
var _echo_until := 0.0
var _mic_t := 0.0
var _mic_got := false
var _tone_t := 0.0
var _wait_perm := false


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	enabled = GameState.voice_chat and not CrazyGames.chat_disabled()  # CrazyGames 채팅 끔 설정을 따른다
	tone = OS.get_cmdline_user_args().has("--voice-tone")
	var tree := get_tree()
	if tree.has_signal("on_request_permissions_result"):
		tree.on_request_permissions_result.connect(_on_permission)


func _exit_tree() -> void:
	if mic_on and not tone:
		AudioServer.set_input_device_active(false)


# --- 말하기 ---------------------------------------------------------------------


## 마이크 켜기/끄기 (마이크 버튼). 처음 켤 때 기기가 권한을 묻는다(안드로이드 RECORD_AUDIO · iOS · 웹 getUserMedia).
func set_mic(on: bool) -> void:
	if on == mic_on or (on and not enabled):
		return
	mic_on = on
	_talk = false
	_hang = 0.0
	_pcm = PackedFloat32Array()
	_prev = PackedByteArray()
	_mic_t = 0.0
	_mic_got = false
	if tone:
		mic_changed.emit(on)
		return
	if on:
		_down = Codec.Down.new(AudioServer.get_input_mix_rate())
		var err := AudioServer.set_input_device_active(true)
		if err != OK:
			if OS.get_name() == "Android":
				_wait_perm = true  # 권한 창이 떠 있다 — 답이 오면 다시 연다 (_on_permission)
			else:
				_fail()
				return
	else:
		_wait_perm = false
		AudioServer.set_input_device_active(false)
	mic_changed.emit(mic_on)


func _on_permission(permission: String, granted: bool) -> void:
	if not _wait_perm or permission.find("RECORD_AUDIO") < 0:
		return
	_wait_perm = false
	if not mic_on:
		return
	if granted and AudioServer.set_input_device_active(true) == OK:
		_mic_t = 0.0
		return
	_fail()


func _fail() -> void:
	mic_on = false
	_wait_perm = false
	AudioServer.set_input_device_active(false)
	mic_changed.emit(false)
	mic_failed.emit()


func _process(delta: float) -> void:
	if not mic_on:
		return
	if tone:
		_tone_step(delta)
	else:
		if _wait_perm:
			return
		var n := AudioServer.get_input_frames_available()
		if n > 0:
			_mic_got = true
			_pcm.append_array(_down.feed(AudioServer.get_input_frames(n)))
		else:
			_mic_t += delta
			if not _mic_got and _mic_t >= MIC_WAIT:
				_fail()  # 권한 거절(웹·iOS) · 마이크 없음 — 소리 조각이 한 번도 안 왔다
				return
	while _pcm.size() >= Codec.FRAME:
		var frame := _pcm.slice(0, Codec.FRAME)
		_pcm = _pcm.slice(Codec.FRAME)
		_frame_out(frame)


func _tone_step(delta: float) -> void:
	var need := int((_tone_t + delta) * Codec.RATE) - int(_tone_t * Codec.RATE)
	for i in need:
		var t := _tone_t + float(i) / Codec.RATE
		var on := fmod(t, 1.2) < 0.6
		_pcm.append(0.3 * sin(TAU * 440.0 * t) if on else 0.0)
	_tone_t += delta
	_mic_got = true


func _frame_out(frame: PackedFloat32Array) -> void:
	for i in frame.size():
		frame[i] = clampf(frame[i] * GAIN, -1.0, 1.0)
	var r := Codec.rms(frame)
	var gate := maxf(VAD_MIN, _floor * VAD_FLOOR_K)
	if _now() < _echo_until:
		gate *= ECHO_K
	# 바닥 소음: 조용할 때 천천히 따라 내려가고 올라간다 (말소리에는 끌려 올라가지 않게 아주 천천히)
	if r < _floor:
		_floor = lerpf(_floor, r, 0.2)
	else:
		_floor = minf(_floor * 1.01, 0.08)
	var loud := r > gate
	if loud:
		_hang = VAD_HANG
	else:
		_hang -= Codec.FRAME_SEC
	var data := Codec.encode(frame)
	if loud or _hang > 0.0:
		if not _talk and not _prev.is_empty():
			_send(_prev)  # 말머리
		_talk = true
		_send(data)
		_prev = PackedByteArray()
	else:
		_talk = false
		_prev = data


func _send(data: PackedByteArray) -> void:
	_seq += 1
	sent_frames += 1
	if send.is_valid():
		send.call({"k": "vo", "q": _seq, "a": data})


## 내가 지금 말하는 중인가 (마이크 버튼 테·팀 줄 내 칸)
func talking() -> bool:
	return mic_on and _talk


# --- 듣기 -----------------------------------------------------------------------


## 남의 음성 묶음 하나 (coop_online 이 "vo" 를 넘긴다).
func receive(seat: int, e: Dictionary) -> void:
	if not enabled or seat == my_seat:
		return
	var data: Variant = e.get("a")
	if not (data is PackedByteArray):
		return
	var pcm := Codec.decode(data)
	if pcm.is_empty():
		return
	var now := _now()
	_last_rx[seat] = now
	got_frames[seat] = int(got_frames.get(seat, 0)) + 1
	var r := Codec.rms(pcm)
	got_rms[seat] = lerpf(float(got_rms.get(seat, r)), r, 0.1)
	if muted.has(seat):
		return
	var pl := _player(seat)
	var q := int(e.get("q", 0))
	if q <= int(pl.q) and q > int(pl.q) - 1000:
		return  # 늦게 온 묶음 (번호가 되감기면 상대가 다시 시작한 것 — 받는다)
	pl.q = q
	var pb: AudioStreamGeneratorPlayback = pl.pb
	if pb == null:
		return
	var end := float(pl.end)
	if end < now:  # 비어 있었다 — 여유를 깔고 시작
		_push(pb, PackedFloat32Array(), int(PREROLL * Codec.RATE))
		end = now + PREROLL
	if end - now > MAX_LAG:
		return
	_push(pb, pcm, 0)
	pl.end = end + Codec.FRAME_SEC
	_echo_until = maxf(_echo_until, pl.end + ECHO_HOLD)


func _push(pb: AudioStreamGeneratorPlayback, pcm: PackedFloat32Array, silence: int) -> void:
	var n := pcm.size() if silence == 0 else silence
	if pb.get_frames_available() < n:
		return
	var buf := PackedVector2Array()
	buf.resize(n)
	if silence == 0:
		for i in n:
			buf[i] = Vector2(pcm[i], pcm[i])
	pb.push_buffer(buf)


func _player(seat: int) -> Dictionary:
	if _players.has(seat):
		return _players[seat]
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = Codec.RATE
	gen.buffer_length = 0.6
	var p := AudioStreamPlayer.new()
	p.name = "Voice%d" % seat
	p.stream = gen
	p.bus = "Master"
	add_child(p)
	p.play()
	var pl := {"p": p, "pb": p.get_stream_playback(), "end": 0.0, "q": -1}
	_players[seat] = pl
	return pl


## 그 자리 사람이 지금 말하는 중인가 (팀 줄 표시)
func speaking(seat: int) -> bool:
	if seat == my_seat:
		return talking()
	return enabled and not muted.has(seat) and _now() - float(_last_rx.get(seat, -9.0)) < SPEAK_HOLD


## 그 자리 사람의 소리를 끄기/켜기 (내 기기에서만)
func toggle_mute(seat: int) -> bool:
	if muted.has(seat):
		muted.erase(seat)
	else:
		muted[seat] = true
		if _players.has(seat):
			var pl: Dictionary = _players[seat]
			(pl.p as AudioStreamPlayer).stop()  # 밀려 있던 말까지 바로 끊는다
			(pl.p as AudioStreamPlayer).play()
			pl.pb = (pl.p as AudioStreamPlayer).get_stream_playback()
			pl.end = 0.0
	return muted.has(seat)


## 판을 떠날 때 — 마이크를 닫고 소리를 끊는다.
func shut() -> void:
	set_mic(false)
	for s: int in _players:
		(_players[s].p as AudioStreamPlayer).stop()
	enabled = false
