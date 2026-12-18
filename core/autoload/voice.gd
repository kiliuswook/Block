extends Node
## 냥이 목소리 (autoload `Voice`) — 내 냥이가 나에게 말을 거는 순간에만 짧게 낸다. docs/systems/voice.md
##
## 음원: res://shared/assets/audio/voice/<ko|en|ja|zh>/<charNN>/<줄>.ogg (인사는 hello_1~3).
## 목소리 언어는 설정에서 고르고(GameState.voice_lang), 자동이면 한국어 UI → ko, 일본어 → ja, 중국어(간체·번체) → zh, 그 밖 → en.
## 파일이 없는 냥이·줄은 조용히 넘어간다
## (나만의 캐릭터 · 음원이 빌드에 없을 때 — 2026-12-18 부터 목소리 음원 전체를 tools/build_excludes.py 가 모든 빌드에서 뺀다).
## 버스 "Voice" 는 Sfx 가 만들고 음량도 Sfx 가 맞춘다(Sfx.voice_volume — 안 만졌으면 켬).

const ROOT := "res://shared/assets/audio/voice/"
## 기능 스위치 (2026-12-18 원더 "냥이 목소리를 포함한 모든 음성작업은 빌드에 포함되지 않도록") —
## 거짓이면 어떤 줄도 내지 않고(say·greet_lobby 는 "" 를 돌려준다) 설정·일시정지의 목소리 줄도 숨는다.
## 음원(shared/assets/audio/voice/)은 모든 내보내기 설정에서 빠져 빌드에 없다 — 파일을 찾지도 않는다.
## 다시 켤 때: 이 값을 true 로, export_presets.cfg 는 tools/build_excludes.py 의 VOICE_IN_BUILD 를 True 로 바꿔
## 다시 생성한다 (docs/systems/voice.md 0절). 시험용으로만 켜려면 실행 인자 `--cat-voice-on`.
const ENABLED := false


static func enabled() -> bool:
	return ENABLED or OS.get_cmdline_user_args().has("--cat-voice-on")


const LANGS := ["ko", "en", "ja", "zh"]


## 목소리 언어 (voice.md 2절) — 설정에서 고른 언어, 자동("")이면 화면 언어를 따른다.
func lang() -> String:
	if GameState.voice_lang in LANGS:
		return GameState.voice_lang
	return auto_lang()


## 자동일 때의 목소리 언어 — 한국어 · 일본어 · 중국어(간체·번체) UI 는 그 말로, 그 밖의 모든 UI 는 영어.
static func auto_lang() -> String:
	var loc := TranslationServer.get_locale()
	if loc.begins_with("ko"):
		return "ko"
	if loc.begins_with("ja"):
		return "ja"
	if loc.begins_with("zh"):
		return "zh"
	return "en"


func dir() -> String:
	return ROOT + lang() + "/"
## 줄 종류 → 파일 수
const LINES := {"hello": 3, "get": 1, "pick": 1, "up": 1, "go": 1, "down": 1, "win": 1, "lose": 1, "skill": 2}
## 우선 — 말하는 중에 새 줄이 오면 더 높은 것만 끊고 들어간다(같거나 낮으면 새 줄을 버린다).
const PRIO := {"hello": 1, "pick": 2, "go": 2, "skill": 2, "win": 2, "lose": 2, "down": 3, "get": 3, "up": 3}
## 판 안 간격(MATCH_GAP)을 보지 않는 줄 — 장비 기합은 누를 때마다(쿨타임 10초) 내고, 쓰러짐은 기합 직후라도 낸다.
## 대신 낸 뒤엔 간격을 다시 센다(그 4초 동안 출발 같은 다른 판 안 줄은 쉰다).
const GAP_FREE := {"skill": true, "down": true}
const MATCH_GAP := 4.0  # 판 안 줄 사이 최소 간격(초)
const DUCK_DB := -6.0  # 말하는 동안 배경음악을 낮춘다
const DUCK_IN := 0.15
const DUCK_OUT := 0.4
var day_file := "user://voice.cfg"  # 하루 첫 로비 인사(인사1) 날짜 (시험은 따로 쓴다)

var _player: AudioStreamPlayer
var _duck: AudioEffectAmplify
var _duck_tw: Tween
var _prio := 0
var _match_at := -1000.0
var _last := {}  # "charNN/kind" → 마지막으로 낸 번호 (같은 줄 연속 피하기)
var _greeted := false
var _streams := {}
## 시험용 기록 — [{cat, kind, path, match}]
var history: Array = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Voice"
	_player.finished.connect(_on_finished)
	add_child(_player)
	var bgm := AudioServer.get_bus_index("BGM")
	if bgm >= 0 and enabled():  # 목소리를 끈 빌드는 배경음악에 낮추기 효과를 달지 않는다
		_duck = AudioEffectAmplify.new()
		_duck.volume_db = 0.0
		AudioServer.add_bus_effect(bgm, _duck)


## 냥이 id → 목소리 폴더 이름(charNN). 목소리가 없으면 "".
func char_of(cat_id: String) -> String:
	if not enabled() or cat_id == "" or GameState.is_custom_cat(cat_id):
		return ""
	var ch := str(GameState.get_cat(cat_id).get("char", ""))
	if ch == "" or not ResourceLoader.exists(dir() + ch + "/hello_1.ogg"):
		return ""
	return ch


func has_voice(cat_id: String) -> bool:
	return char_of(cat_id) != ""


func is_speaking() -> bool:
	return _player.playing


## 냥이 한 줄. idx 0 = 무작위(인사는 방금 낸 줄을 빼고). in_match 면 판 안 간격(MATCH_GAP)을 지킨다.
## 낸 줄의 경로(못 내면 "")를 돌려준다.
func say(cat_id: String, kind: String, idx := 0, in_match := false) -> String:
	if not enabled() or Sfx.live_mute or not GameState.voice_on or Sfx.voice_volume() <= 0.001 or not LINES.has(kind):
		return ""  # 리플레이를 보는 중 · 설정에서 목소리 끔 · 음량 0
	var ch := char_of(cat_id)
	if ch == "":
		return ""
	var now := Time.get_ticks_msec() / 1000.0
	if in_match and now - _match_at < MATCH_GAP and not GAP_FREE.has(kind):
		return ""
	var p: int = PRIO.get(kind, 1)
	if _player.playing and p <= _prio:
		return ""
	var path := _path(ch, kind, idx)
	var st := _stream(path)
	if st == null:
		return ""
	_player.stream = st
	_player.play()
	_prio = p
	if in_match:
		_match_at = now
	_set_duck(DUCK_DB, DUCK_IN)
	history.append({"cat": cat_id, "kind": kind, "path": path, "match": in_match})
	return path


## 로비에 처음 들어올 때 대표 냥이 인사 — 앱을 켤 때 한 번. 그날 첫 인사는 인사1.
func greet_lobby() -> String:
	if _greeted or not enabled():
		return ""
	_greeted = true
	var cfg := ConfigFile.new()
	cfg.load(day_file)
	var today := Time.get_date_string_from_system()
	var first := str(cfg.get_value("voice", "day", "")) != today
	var got := say(GameState.selected_cat, "hello", 1 if first else 0)
	if got != "" and first:
		cfg.set_value("voice", "day", today)
		cfg.save(day_file)
	return got


## 시험용 — 앱을 새로 켠 것처럼.
func reset_for_test() -> void:
	_greeted = false
	_match_at = -1000.0
	_last.clear()
	history.clear()
	stop()


func stop() -> void:
	_player.stop()
	_on_finished()


func _path(ch: String, kind: String, idx: int) -> String:
	var n: int = LINES[kind]
	if n <= 1:
		return dir() + ch + "/" + kind + ".ogg"
	var key := ch + "/" + kind
	var pick := idx
	if pick < 1 or pick > n:
		var opts: Array = []
		for i in range(1, n + 1):
			if i != int(_last.get(key, 0)):
				opts.append(i)
		pick = int(opts[randi() % opts.size()])
	_last[key] = pick
	return dir() + ch + "/" + kind + "_" + str(pick) + ".ogg"


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		if not ResourceLoader.exists(path):
			return null
		_streams[path] = load(path)
	return _streams[path]


func _on_finished() -> void:
	_prio = 0
	_set_duck(0.0, DUCK_OUT)


func _set_duck(db: float, sec: float) -> void:
	if _duck == null:
		return
	if _duck_tw != null and _duck_tw.is_valid():
		_duck_tw.kill()
	_duck_tw = create_tween()
	_duck_tw.tween_property(_duck, "volume_db", db, sec)
