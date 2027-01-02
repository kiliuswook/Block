extends Node
## Audio engine. SFX and BGM come from files under shared/assets/audio/
## (2026-12-06 사운드 개선, docs/systems/sound.md):
## - sfx/<name>.ogg — 44.1kHz 장난감 블록 톤 효과음 (tools/make_sfx.py 가 굽는다)
## - bgm/<track>.ogg — 힉스필드(ElevenLabs Music) 생성곡을 마디 맞춰 루프로 다듬은 것
##   (tools/make_bgm_loop.py)
## 파일이 없는 이름은 예전처럼 코드에서 합성한 소리로 떨어진다(_build_sounds /
## _render_*). Creates BGM/SFX buses at runtime; volume settings live in
## GameState (save.json) and are applied here.

const SFX_DIR := "res://shared/assets/audio/sfx/"
const BGM_DIR := "res://shared/assets/audio/bgm/"
## 효과음 파일 이름. 코드 합성에 없는 "coin"(피버 코인 비)도 여기서 생긴다.
const SFX_FILES := [
	"jelly_impact", "jelly_press", "jelly_escape", "jelly_bomb", "jelly_death",
	"bomb", "break", "buy", "capsule", "clear", "click", "coin", "gulp", "combo", "crack", "crank",
	"dash", "death", "error", "escape", "fever", "fuse", "gold", "harddrop", "impact",
	"jump", "land", "lock", "milestone", "pause", "puff", "record", "reveal",
	"rotate", "shove", "shutter", "walljump",
]
## 생성곡은 마스터링이 커서(평균 -16 dBFS) 효과음 아래로 내려 깐다.
const BGM_FILE_DB := -9.0

const RATE := 22050
const POOL_SIZE := 12
const BGM_FADE := 0.8
const LOOP_TAIL := 256  # samples copied past loop_end (see _wav)

enum { SINE, SQUARE, TRIANGLE, SAW, NOISE }

var _sounds := {}  # name -> AudioStream (OGG file, else synthesized WAV)
var _bgm_tracks := {}  # name -> AudioStream (OGG file or rendered WAV), cached
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _web_last := {}
var _mix: JavaScriptObject
var _native_music := false
var _retry := 0.0
var _deadline := 0
var _bank_wait := 0
var _bank: JavaScriptObject

func _process(dt: float) -> void:
	# The bank may finish decoding after the first play request on a cold load.
	_retry -= dt
	if _retry > 0:
		return
	if _bank_wait > 0:
		_retry = 0.04
		if _mix.music(_bgm_name, 0.0):
			_native_music = true
			_bank_wait = 0
			set_process(false)
		elif Time.get_ticks_msec() >= _bank_wait or _bank.done:
			_bank_wait = 0
			_start_engine_track(_bgm_name)
		return
	_retry = 0.25
	if Time.get_ticks_msec() > _deadline or _bgm_name.is_empty() or _native_music:
		set_process(false)
		return
	if _bgm_player.playing and _mix.music(_bgm_name, _bgm_player.get_playback_position()):
		_native_music = true
		if _bgm_tween:
			_bgm_tween.kill()
		_bgm_tween = create_tween()
		_bgm_tween.tween_property(_bgm_player,"volume_db",-65.0,0.12)
		_bgm_tween.tween_callback(_bgm_player.stop)
		set_process(false)
var _bgm_player: AudioStreamPlayer
var _bgm_name := ""
var _bgm_tween: Tween


func _ready() -> void:
	set_process(false)
	if OS.has_feature("web"):
		_bank = JavaScriptBridge.get_interface("catAudio30")
		_mix = JavaScriptBridge.get_interface("catMixer")
	for bus in ["BGM", "SFX", "Voice"]:  # Voice = 냥이 목소리 (autoload Voice, voice.md)
		if AudioServer.get_bus_index(bus) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	# Web sample playback can stay silent even with a running AudioContext.
	# Mix music and effects through the same Godot stream and volume buses.
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		if OS.has_feature("web"):
			p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	if OS.has_feature("web"):
		var ceiling := AudioEffectLimiter.new()
		ceiling.ceiling_db = -1.5
		ceiling.threshold_db = 0.0
		AudioServer.add_bus_effect(0,ceiling)
	_bgm_player = AudioStreamPlayer.new()
	if OS.has_feature("web"):
		_bgm_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_bgm_player.bus = "BGM"
	add_child(_bgm_player)
	_build_sounds()
	_load_sound_files()
	apply_volumes()


## 리플레이 기록 받는 곳 (escape_board.gd `_rec_sound`) — 판에서 난 소리를 그대로 다시 틀려고.
var rec_sink := Callable()
## 리플레이 재생 중: 화면 코드가 스스로 내는 소리는 막고, 기록된 소리만 `play_rec()` 로 낸다.
var live_mute := false
var _last_ms := {}  # 소리마다 마지막으로 낸 시각 (ms) — 팝업 열림 소리가 누른 버튼의 click 과 겹치지 않게 (12-25 UI/UX 4차 53)


## 이 소리를 최근 ms 안에 냈나.
func played_within(sound: String, ms: int) -> bool:
	return Time.get_ticks_msec() - int(_last_ms.get(sound, -100000)) <= ms


## Fire-and-forget SFX through a rotating player pool (oldest gets cut off).
func play(sound: String, pitch := 1.0, vol_db := 0.0) -> void:
	if rec_sink.is_valid():
		rec_sink.call(sound, pitch, vol_db)
	play_local(sound, pitch, vol_db)


# Local feedback must not be echoed to the rest of the room.
func play_local(sound: String, pitch := 1.0, vol_db := 0.0) -> void:
	if live_mute:
		return
	_last_ms[sound] = Time.get_ticks_msec()
	play_rec(sound, pitch, vol_db)


## 막지 않고 바로 낸다 (리플레이가 기록된 소리를 틀 때 · 리플레이 조작 버튼).
var _hit_frame := -1
var _hit_keys := {}


func play_rec(sound: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not _sounds.has(sound):
		return
	# Only combine background collisions. Keep warnings, local actions and replay events intact.
	if sound in ["land", "impact", "lock", "break"] and get_tree().get_first_node_in_group(&"mobile_play_fx") != null:
		var frame := Engine.get_process_frames()
		if frame != _hit_frame:
			_hit_frame = frame
			_hit_keys.clear()
		if _hit_keys.has(sound):
			return
		if not _hit_keys.is_empty():
			vol_db -= 3.0
		_hit_keys[sound] = true
	if OS.has_feature("web"):
		var now := Time.get_ticks_msec()
		var gap := 85 if sound in ["land","jelly_impact","lock","break","harddrop","impact"] else 46
		if now-int(_web_last.get(sound,-1000))<gap:
			return
		if _mix != null and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and _mix.effect(sound,pitch,vol_db):
			_web_last[sound]=now
			return
		var busy := 0
		var same := 0
		var free := -1
		for j in POOL_SIZE:
			var idx := (_pool_i+j)%POOL_SIZE
			var voice := _pool[idx]
			if not voice.playing:
				if free<0:
					free=idx
			else:
				busy+=1
				if voice.stream==_sounds[sound]:
					same+=1
		if free<0 or same>=2 or (busy>=7 and sound in ["land","lock","break","impact","harddrop","jelly_impact"]):
			return
		_pool_i = free
		_web_last[sound]=now
		vol_db -= minf(7.0,busy*1.35)
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL_SIZE
	p.stream = _sounds[sound]
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()


## Starts a looping BGM track ("title" / "game"); ignores repeat requests for
## the track already playing. Tracks render on first request (a few hundred ms)
## and stay cached for the session.
func play_bgm(track: String) -> void:
	if _bgm_name == track and (_bank_wait > 0 or _native_music or _bgm_player.playing):
		return
	_bank_wait = 0
	_bgm_name = track
	if _mix != null:
		if _bgm_tween:
			_bgm_tween.kill()
		_native_music = _mix.music(track,0.0)
		if _native_music:
			_bgm_player.stop()
			set_process(false)
			return
		_mix.stop()
		_deadline = Time.get_ticks_msec()+20000
		set_process(true)
		if _bank != null and not _bank.done:
			_bgm_player.stop()
			_bank_wait = Time.get_ticks_msec() + 1600
			_retry = 0.04
			return
	_start_engine_track(track)


func _start_engine_track(track: String) -> void:
	if not _bgm_tracks.has(track):
		_bgm_tracks[track] = _load_bgm_file(track)
		if _bgm_tracks[track] == null:
			_bgm_tracks[track] = _render_title_bgm() if track == "title" \
					else _render_game_bgm()
	if _bgm_tween:
		_bgm_tween.kill()
	var stream: AudioStream = _bgm_tracks[track]
	var level := BGM_FILE_DB if stream is AudioStreamOggVorbis else 0.0
	_bgm_player.stream = stream
	_bgm_player.volume_db = level - 18.0
	_bgm_player.play()
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", level, BGM_FADE)


func stop_bgm() -> void:
	_bank_wait = 0
	if _mix != null:
		_mix.stop()
	_native_music = false
	set_process(false)
	_bgm_name = ""
	_bgm_player.stop()


# --- 소리 되살리기 (광고·앱 전환 뒤) -----------------------------------------------
## 2026-12-16: 아이폰에서 보상형 광고를 본 뒤 가끔 소리가 완전히 꺼졌다. 광고 SDK 가 iOS 오디오 세션을
## 건드려 Godot 출력이 멈추는 것 — 출력 장치 재시작은 admob_ads.gd(광고 동안 앱 멈춤 켜기)가 맡고,
## 여기서는 게임 쪽 상태(버스 음소거·볼륨·BGM)를 설정값대로 다시 맞춘다. docs/systems/sound.md 6절.

const RECOVER_DELAY := 0.3  # 앱이 돌아오고 오디오 세션이 다시 켜질 틈(초)

var _recover_pending := false


## 광고가 끝났을 때(mobile_platform.show_rewarded)와 모바일에서 앱이 다시 앞으로 왔을 때 부른다.
func recover() -> void:
	if _recover_pending or not is_inside_tree():
		return
	_recover_pending = true
	await get_tree().create_timer(RECOVER_DELAY, true, false, true).timeout
	_recover_pending = false
	var master := AudioServer.get_bus_index("Master")
	if master >= 0:
		AudioServer.set_bus_mute(master, false)  # 게임은 Master 를 음소거하지 않는다 — 꺼져 있으면 바깥 탓
	var bgm := AudioServer.get_bus_index("BGM")
	if bgm >= 0:
		AudioServer.set_bus_mute(bgm, false)
	apply_volumes()
	if _bank_wait > 0 or _native_music or _bgm_name == "" or _bgm_player.stream == null:
		return
	# 이미 정상으로 재생 중이면 BGM 은 건드리지 않는다 (2026-12-17 코드리뷰) — 예전에는 복귀할 때마다
	# play(at) 로 다시 틀어 소리가 한 번 끊기고, 페이드 인 중이면 바로 최대 볼륨이 됐다.
	# 버스 음소거·볼륨(위)만 되돌리고, 멈췄거나 일시정지된 채일 때만 다시 튼다.
	if bgm_needs_restart(_bgm_player.playing, _bgm_player.stream_paused) == "":
		return
	if _bgm_player.stream_paused:
		_bgm_player.stream_paused = false
		if _bgm_player.playing:
			return
	if _bgm_tween:
		_bgm_tween.kill()
	_bgm_player.volume_db = BGM_FILE_DB if _bgm_player.stream is AudioStreamOggVorbis else 0.0
	_bgm_player.play()


## 복귀할 때 BGM 을 어떻게 할까 — "" = 그대로(재생 중), "unpause" = 일시정지 풀기, "play" = 처음부터 다시.
static func bgm_needs_restart(playing: bool, paused: bool) -> String:
	if paused:
		return "unpause"
	return "" if playing else "play"


func _notification(what: int) -> void:
	if not OS.has_feature("mobile"):
		return
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		recover()


# --- Sound files ---------------------------------------------------------------


## 파일로 구운 효과음이 있으면 합성음을 갈아 끼운다.
func _load_sound_files() -> void:
	for sound_name in SFX_FILES:
		var path: String = SFX_DIR + sound_name + ".ogg"
		if ResourceLoader.exists(path):
			var s := load(path) as AudioStream
			if s:
				_sounds[sound_name] = s


func _load_bgm_file(track: String) -> AudioStream:
	var path := BGM_DIR + track + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var s := load(path) as AudioStreamOggVorbis
	if s:
		s.loop = true
	return s


## 지금 쓰는 소리가 파일인지(테스트 확인용).
func is_file_sound(sound: String) -> bool:
	return _sounds.get(sound) is AudioStreamOggVorbis


# --- Volume settings ----------------------------------------------------------


## v is linear 0..1. persist=false while a slider drags; save on release.
func set_volume(kind: String, v: float, persist := true) -> void:
	v = clampf(v, 0.0, 1.0)
	match kind:
		"master": GameState.vol_master = v
		"bgm": GameState.vol_bgm = v
		"sfx": GameState.vol_sfx = v
		"voice": GameState.vol_voice = v
	_apply_bus(kind, v)
	if persist:
		GameState.save_game()


func get_volume(kind: String) -> float:
	match kind:
		"master": return GameState.vol_master
		"bgm": return GameState.vol_bgm
		"sfx": return GameState.vol_sfx
		"voice": return voice_volume()
	return 1.0


## 목소리 실제 음량 — 아직 안 만졌으면(-1) 기본값으로 켠다. 한국어 UI 는 한국어, 그 밖은 영어 목소리 (voice.md 2절).
func voice_volume() -> float:
	if GameState.vol_voice >= 0.0:
		return GameState.vol_voice
	return VOICE_DEFAULT


const VOICE_DEFAULT := 0.8


func apply_volumes() -> void:
	_apply_bus("master", GameState.vol_master)
	_apply_bus("bgm", GameState.vol_bgm)
	_apply_bus("sfx", GameState.vol_sfx)
	_apply_bus("voice", voice_volume())


func _apply_bus(kind: String, v: float) -> void:
	if _mix != null:
		_mix.volume(kind,v)
	var bus: String = {"master": "Master", "bgm": "BGM", "voice": "Voice"}.get(kind, "SFX")
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(v) if v > 0.001 else -80.0)


# --- Synthesis core -----------------------------------------------------------


func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * RATE))
	return b


## Mixes one voice into buf: frequency sweeps f0→f1 over dur seconds starting
## at t0, with a fast attack and a (1-t)^curve decay envelope.
func _add_tone(buf: PackedFloat32Array, t0: float, dur: float, f0: float,
		f1: float, amp: float, wave: int, curve := 1.0) -> void:
	var n0 := int(t0 * RATE)
	var n := int(dur * RATE)
	var attack := maxi(1, int(0.004 * RATE))
	var phase := 0.0
	for i in n:
		var idx := n0 + i
		if idx >= buf.size():
			break
		var t := float(i) / n
		phase += lerpf(f0, f1, t) / RATE
		var s: float
		match wave:
			SQUARE:
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			TRIANGLE:
				s = 4.0 * absf(fmod(phase, 1.0) - 0.5) - 1.0
			SAW:
				s = 2.0 * fmod(phase, 1.0) - 1.0
			NOISE:
				s = randf() * 2.0 - 1.0
			_:
				s = sin(phase * TAU)
		var env := minf(float(i) / attack, 1.0) * pow(1.0 - t, curve)
		buf[idx] += s * amp * env


func _wav(buf: PackedFloat32Array, looped := false) -> AudioStreamWAV:
	var loop_len := buf.size()
	if looped:
		# Loop end flush with the last sample made the Android mixer read past
		# the buffer at the wrap point (SIGSEGV on the AudioTrack thread). Tail
		# the loop with a copy of its head so the resampler's look-ahead stays
		# in bounds and still hears the right samples.
		buf = buf.duplicate()
		buf.append_array(buf.slice(0, LOOP_TAIL))
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = loop_len
	return wav


## Note run: each freq (0 = rest) starts every `step` s and rings step*ring.
func _jingle(notes: Array, step: float, wave: int, amp: float,
		ring := 2.0) -> AudioStreamWAV:
	var buf := _buf(step * (notes.size() + ring))
	for i in notes.size():
		var f: float = notes[i]
		if f > 0.0:
			_add_tone(buf, i * step, step * ring, f, f, amp, wave)
	return _wav(buf)


func _midi(m: int) -> float:
	return 440.0 * pow(2.0, (m - 69) / 12.0)


# --- SFX definitions ----------------------------------------------------------


func _build_sounds() -> void:
	var b: PackedFloat32Array
	# Jump: short rising chirp. Wall jump: same, a fifth higher.
	# Puff (balloon float flap): lower, softer, breathy.
	b = _buf(0.14)
	_add_tone(b, 0.0, 0.14, 320.0, 640.0, 0.28, SQUARE)
	_sounds["jump"] = _wav(b)
	b = _buf(0.14)
	_add_tone(b, 0.0, 0.14, 480.0, 960.0, 0.26, SQUARE)
	_sounds["walljump"] = _wav(b)
	b = _buf(0.14)
	_add_tone(b, 0.0, 0.14, 240.0, 380.0, 0.16, SQUARE)
	_add_tone(b, 0.0, 0.1, 0.0, 0.0, 0.08, NOISE, 2.0)
	_sounds["puff"] = _wav(b)
	# Dash: noise whoosh with a falling sweep under it.
	b = _buf(0.16)
	_add_tone(b, 0.0, 0.16, 0.0, 0.0, 0.2, NOISE, 2.0)
	_add_tone(b, 0.0, 0.14, 900.0, 250.0, 0.1, SAW)
	_sounds["dash"] = _wav(b)
	# Hard landing thud.
	b = _buf(0.1)
	_add_tone(b, 0.0, 0.1, 130.0, 55.0, 0.5, SINE)
	_add_tone(b, 0.0, 0.04, 0.0, 0.0, 0.15, NOISE)
	_sounds["land"] = _wav(b)
	# Piece lock: soft wooden tock.
	b = _buf(0.09)
	_add_tone(b, 0.0, 0.09, 240.0, 150.0, 0.35, TRIANGLE)
	_add_tone(b, 0.0, 0.03, 0.0, 0.0, 0.18, NOISE)
	_sounds["lock"] = _wav(b)
	# 회전: 짧고 마른 클릭.
	b = _buf(0.06)
	_add_tone(b, 0.0, 0.05, 900.0, 1500.0, 0.14, SQUARE, 2.0)
	_sounds["rotate"] = _wav(b)
	# 하드드롭: 아래로 빨려 드는 휘파람 + 바람 소리.
	b = _buf(0.16)
	_add_tone(b, 0.0, 0.14, 1200.0, 260.0, 0.16, SAW, 1.6)
	_add_tone(b, 0.0, 0.16, 0.0, 0.0, 0.12, NOISE, 2.5)
	_sounds["harddrop"] = _wav(b)
	# 착지 충격: 배를 치는 저음 + 짧은 파열음. 낙하 거리에 따라 음정·음량이 붙는다.
	b = _buf(0.22)
	_add_tone(b, 0.0, 0.22, 155.0, 42.0, 0.55, SINE, 1.4)
	_add_tone(b, 0.0, 0.09, 90.0, 40.0, 0.28, TRIANGLE, 1.2)
	_add_tone(b, 0.0, 0.05, 0.0, 0.0, 0.22, NOISE, 2.0)
	_sounds["impact"] = _wav(b)
	# 콤보: 위로 튀는 두 음 — 콤보 수만큼 피치가 올라간다.
	_sounds["combo"] = _jingle([784.0, 1046.5], 0.05, SQUARE, 0.18, 2.0)
	# Dash shove impact.
	b = _buf(0.14)
	_add_tone(b, 0.0, 0.14, 170.0, 80.0, 0.45, SQUARE)
	_add_tone(b, 0.0, 0.07, 0.0, 0.0, 0.22, NOISE)
	_sounds["shove"] = _wav(b)
	# First hit cracks, second destroys.
	b = _buf(0.06)
	_add_tone(b, 0.0, 0.06, 0.0, 0.0, 0.4, NOISE, 2.0)
	_sounds["crack"] = _wav(b)
	b = _buf(0.2)
	_add_tone(b, 0.0, 0.2, 0.0, 0.0, 0.45, NOISE, 2.5)
	_add_tone(b, 0.0, 0.1, 420.0, 160.0, 0.18, SQUARE)
	_sounds["break"] = _wav(b)
	# Line clear: C-major sweep (pitch-scaled up for multi-line clears).
	_sounds["clear"] = _jingle([523.25, 659.25, 783.99, 1046.5], 0.06, SQUARE, 0.2)
	# Coin ("+N G").
	b = _buf(0.22)
	_add_tone(b, 0.0, 0.06, 987.77, 987.77, 0.2, SQUARE)
	_add_tone(b, 0.06, 0.16, 1318.5, 1318.5, 0.2, SQUARE)
	_sounds["gold"] = _wav(b)
	# Escape fanfare.
	_sounds["escape"] = _jingle([523.25, 659.25, 783.99, 1046.5, 0.0, 1318.5],
			0.09, SQUARE, 0.18, 3.0)
	# Arcade level-clear shutter: slatted steel rolling down the well.
	b = _buf(0.55)
	_add_tone(b, 0.0, 0.55, 0.0, 0.0, 0.22, NOISE, 1.6)
	_add_tone(b, 0.0, 0.5, 280.0, 90.0, 0.16, SQUARE)
	_add_tone(b, 0.42, 0.13, 150.0, 70.0, 0.3, SINE)  # the clunk at the bottom
	_sounds["shutter"] = _wav(b)
	# Death: sad two-voice slide down.
	b = _buf(0.7)
	_add_tone(b, 0.0, 0.6, 392.0, 98.0, 0.28, SQUARE, 0.8)
	_add_tone(b, 0.08, 0.6, 196.0, 49.0, 0.18, TRIANGLE, 0.8)
	_sounds["death"] = _wav(b)
	# New record fanfare.
	_sounds["record"] = _jingle([880.0, 1108.7, 1318.5, 1760.0], 0.1, TRIANGLE,
			0.22, 3.5)
	# 골드러시 발동: 위로 치솟는 팡파르 + 금이 쏟아지는 잔향.
	b = _buf(0.6)
	_add_tone(b, 0.0, 0.09, 659.25, 659.25, 0.2, SQUARE)
	_add_tone(b, 0.08, 0.09, 830.61, 830.61, 0.2, SQUARE)
	_add_tone(b, 0.16, 0.09, 987.77, 987.77, 0.2, SQUARE)
	_add_tone(b, 0.24, 0.3, 1318.5, 1318.5, 0.22, TRIANGLE, 2.5)
	_add_tone(b, 0.24, 0.36, 1760.0, 1760.0, 0.12, SQUARE, 3.0)
	_add_tone(b, 0.0, 0.5, 0.0, 0.0, 0.07, NOISE, 2.0)
	_sounds["fever"] = _wav(b)
	# Milestone ding (every 10 floors).
	b = _buf(0.45)
	_add_tone(b, 0.0, 0.35, 659.25, 659.25, 0.2, TRIANGLE)
	_add_tone(b, 0.08, 0.37, 987.77, 987.77, 0.16, TRIANGLE)
	_sounds["milestone"] = _wav(b)
	# UI click / cat purchase / not-enough-money buzz / pause blip.
	b = _buf(0.05)
	_add_tone(b, 0.0, 0.05, 750.0, 600.0, 0.22, SINE)
	_sounds["click"] = _wav(b)
	_sounds["buy"] = _jingle([987.77, 1318.5, 1760.0], 0.07, SQUARE, 0.2, 2.5)
	b = _buf(0.24)
	_add_tone(b, 0.0, 0.1, 185.0, 175.0, 0.26, SQUARE)
	_add_tone(b, 0.12, 0.12, 165.0, 155.0, 0.26, SQUARE)
	_sounds["error"] = _wav(b)
	b = _buf(0.12)
	_add_tone(b, 0.0, 0.12, 620.0, 420.0, 0.2, TRIANGLE)
	_sounds["pause"] = _wav(b)
	# 뽑기: 손잡이 걸림(드르륵 탁) · 캡슐 열림(뽁) · 냥이 등장(반짝).
	b = _buf(0.22)
	for i in 4:
		_add_tone(b, i * 0.035, 0.03, 0.0, 0.0, 0.16, NOISE, 2.0)
		_add_tone(b, i * 0.035, 0.03, 340.0 + i * 50.0, 260.0, 0.16, SQUARE, 1.5)
	_add_tone(b, 0.15, 0.07, 190.0, 90.0, 0.4, SINE)
	_sounds["crank"] = _wav(b)
	b = _buf(0.14)
	_add_tone(b, 0.0, 0.10, 300.0, 1150.0, 0.3, SINE, 0.8)
	_add_tone(b, 0.0, 0.04, 0.0, 0.0, 0.14, NOISE, 2.0)
	_sounds["capsule"] = _wav(b)
	_sounds["reveal"] = _jingle([1046.5, 1318.5, 1568.0, 2093.0], 0.055, TRIANGLE, 0.2, 4.0)


# --- BGM ----------------------------------------------------------------------


## In-game loop: 128 BPM, 8 bars of Am–F–C–G chiptune with a walking bass,
## triangle lead, kick and off-beat hats.
func _render_game_bgm() -> AudioStreamWAV:
	var step := 60.0 / 128.0 / 2.0  # 8th note
	var melody := [
		69, 72, 76, 72, 69, 0, 64, 67, 69, 72, 76, 79, 76, 72, 69, 0,
		65, 69, 72, 69, 65, 0, 60, 64, 65, 69, 72, 76, 72, 69, 65, 0,
		64, 67, 72, 67, 64, 0, 67, 72, 76, 74, 72, 67, 69, 72, 74, 76,
		62, 67, 71, 67, 74, 71, 67, 0, 71, 69, 67, 64, 69, 0, 0, 0,
	]
	var roots := [45, 45, 41, 41, 48, 48, 43, 43]  # A2 A2 F2 F2 C3 C3 G2 G2
	var buf := _buf(step * melody.size())
	for i in melody.size():
		var t0 := i * step
		if melody[i] > 0:
			var f := _midi(melody[i])
			_add_tone(buf, t0, step * 1.9, f, f, 0.13, TRIANGLE, 0.6)
		var root: int = roots[(i / 8) % roots.size()]
		var bass := _midi(root + (12 if i % 2 == 1 else 0))
		_add_tone(buf, t0, step * 0.9, bass, bass, 0.11, SQUARE, 0.5)
		if i % 4 == 0:
			_add_tone(buf, t0, 0.08, 110.0, 45.0, 0.28, SINE)
		elif i % 2 == 0:
			_add_tone(buf, t0, 0.03, 0.0, 0.0, 0.05, NOISE, 2.0)
	return _wav(buf, true)


## Title loop: 84 BPM, gentle Am–F–C–G arpeggio over a sine pad — the calm
## before the pit.
func _render_title_bgm() -> AudioStreamWAV:
	var step := 60.0 / 84.0 / 2.0
	var chords := [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
	var arp := [0, 1, 2, 1, 0, 1, 2, 1]
	var buf := _buf(step * 8 * chords.size())
	for c in chords.size():
		var t0 := c * 8 * step
		var ch: Array = chords[c]
		var pad := _midi(ch[0] - 12)
		_add_tone(buf, t0, 8 * step, pad, pad, 0.09, SINE, 0.3)
		for i in 8:
			var m: int = ch[arp[i]] + 12 + (12 if i >= 4 else 0)
			var f := _midi(m)
			_add_tone(buf, t0 + i * step, step * 1.6, f, f, 0.08, TRIANGLE, 0.5)
	return _wav(buf, true)
