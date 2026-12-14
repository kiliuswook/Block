extends Node
## 음성 채팅 회귀 (2026-12-14, docs/systems/voice_chat.md).
##  - 코덱: 440 Hz 사인 한 묶음을 눌렀다 풀면 원래 소리와 거의 같다(SNR), 크기는 3 + 320 바이트.
##  - 줄이기: 48 kHz 마이크 조각을 16 kHz 로 줄인다(샘플 수 1/3).
##  - 두 기기 흉내: A 의 시험음(--voice-tone 과 같은 길)이 B 에 닿고, 말 없는 구간은 보내지 않는다(소리 세기 감지).
##  - 음소거하면 B 는 받기만 하고 재생하지 않는다, 판을 떠나면(shut) 더 받지 않는다.
##   godot --headless --path . res://tests/test_voice.tscn → ALL TESTS PASSED

const Codec := preload("res://mobile/coop/voice_codec.gd")
const VOICE := preload("res://mobile/coop/voice_chat.gd")

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	# 1) 코덱
	var pcm := PackedFloat32Array()
	for i in Codec.FRAME:
		pcm.append(0.4 * sin(TAU * 440.0 * i / Codec.RATE))
	var enc := Codec.encode(pcm)
	_check(enc.size() == 3 + Codec.FRAME / 2, "묶음 크기 %d 바이트" % enc.size())
	var dec := Codec.decode(enc)
	_check(dec.size() == Codec.FRAME, "푼 샘플 수 %d" % dec.size())
	var sig := 0.0
	var err := 0.0
	for i in mini(dec.size(), pcm.size()):
		sig += pcm[i] * pcm[i]
		err += (pcm[i] - dec[i]) * (pcm[i] - dec[i])
	var snr := 10.0 * log(sig / maxf(err, 1e-12)) / log(10.0)
	_check(snr > 30.0, "SNR %.1f dB (> 30)" % snr)
	_check(Codec.decode(PackedByteArray([1, 2])).is_empty(), "망가진 묶음은 빈 소리")
	# 2) 줄이기
	var down := Codec.Down.new(48000)
	var frames := PackedVector2Array()
	frames.resize(4800)
	var got := down.feed(frames)
	_check(absi(got.size() - 1600) <= 1, "48 kHz 4800 → 16 kHz %d" % got.size())
	# 3) 두 기기 흉내
	var a: Node = VOICE.new()
	var b: Node = VOICE.new()
	a.my_seat = 0
	b.my_seat = 1
	add_child(a)
	add_child(b)
	a.enabled = true
	b.enabled = true
	a.tone = true
	a.send = func(e: Dictionary) -> void: b.receive(0, var_to_bytes_roundtrip(e))
	a.set_mic(true)
	_check(a.mic_on, "마이크 켜짐 (시험음)")
	var heard_speaking := false
	var t := 0.0
	while t < 2.4:
		await get_tree().process_frame
		t += get_process_delta_time()
		if b.speaking(0):
			heard_speaking = true
	var sent: int = a.sent_frames
	var rx: int = b.got_frames.get(0, 0)
	# 2.4 초 = 말하기 0.6 · 쉬기 0.6 두 번 → 말 1.2초(30묶음) + 말끝·말머리 여유, 전부(60)보다는 적다
	_check(sent >= 25 and sent <= 50, "말하는 동안만 보냄: %d 묶음 / 2.4초" % sent)
	_check(rx == sent, "B 가 다 받음 %d / %d" % [rx, sent])
	_check(heard_speaking, "B 가 A 를 '말하는 중' 으로 봄")
	_check(float(b.got_rms.get(0, 0.0)) > 0.05, "받은 소리 세기 %.3f" % float(b.got_rms.get(0, 0.0)))
	# 4) 음소거
	_check(b.toggle_mute(0) == true, "음소거 켬")
	_check(not b.speaking(0), "음소거면 '말하는 중' 표시 없음")
	_check(b.toggle_mute(0) == false, "음소거 끔")
	# 5) 나가기
	b.shut()
	var before: int = b.got_frames.get(0, 0)
	b.receive(0, {"k": "vo", "q": 99999, "a": enc})
	_check(int(b.got_frames.get(0, 0)) == before, "판을 떠나면 받지 않음")
	a.set_mic(false)
	_check(not a.mic_on and not a.talking(), "마이크 끔")
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED %d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


## 실제 길처럼 var_to_bytes → bytes_to_var 를 거친다 (battle_net 이 이렇게 보낸다)
func var_to_bytes_roundtrip(e: Dictionary) -> Dictionary:
	return bytes_to_var(var_to_bytes(e))
