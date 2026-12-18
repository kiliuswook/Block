extends Node
## 냥이 목소리(autoload Voice) 헤드리스 테스트. docs/systems/voice.md
## Run: godot --headless --path . res://tests/test_cat_voice.tscn            (기능 꺼짐 — 지금 기본)
##      godot --headless --path . res://tests/test_cat_voice.tscn -- --cat-voice-on   (기능 켜고 아래 전부)
##
##  · 2026-12-18 원더: 목소리 기능 끔(Voice.ENABLED=false) · 음원은 모든 빌드에서 뺀다. 꺼져 있으면
##    어떤 줄도 내지 않고, 모든 내보내기 설정이 shared/assets/audio/voice/* 를 빼며, 마이크 설정이 없는지 본다.
##  · 냥이 50종 × 한국어·영어·일본어·중국어, 줄 12개가 다 있고, 한 줄은 6초(판 안 줄 출발·쓰러짐은 4초)를 넘지 않는다.
##  · 출시 전 냥이(LATER_CHARS)는 목소리 폴더가 없거나, 있어도 모바일 빌드 필터가 뺀다.
##  · 기본 음량: 안 만졌으면 모든 UI 에서 켜짐. 목소리 언어 자동 = 한국어·일본어·중국어(간체·번체) UI 는 그 말,
##    그 밖은 영어. 설정에서 언어를 고르면 그 언어, 목소리를 끄면 내지 않는다(세이브에 남는다). 0 이면 내지 않는다.
##  · 판 안 줄은 4초 안에 다시 나지 않는다. 우선순위가 높은 줄만 끊고 들어간다.
##  · 장비 기합(skill_1·2)은 간격을 보지 않고 두 줄을 번갈아 낸다. 쓰러짐은 기합을 끊고, 기합은 출발을 끊지 않는다.
##  · 리플레이(Sfx.live_mute) · 나만의 캐릭터는 목소리가 없다. 말하는 동안 BGM 을 낮춘다.
##  · 인사는 같은 줄이 두 번 잇따라 나오지 않는다. 로비 인사는 앱을 켤 때 한 번, 그날 첫 인사는 인사1.

const CustomCat := preload("res://core/scripts/custom_cat.gd")

var failures := 0


func _ready() -> void:
	_check_build_settings()
	if not Voice.enabled():
		_check_switched_off()
		_finish()
		return
	var keep_locale := TranslationServer.get_locale()
	var keep_vol := GameState.vol_voice
	var keep_on := GameState.voice_on
	var keep_vlang := GameState.voice_lang
	GameState.voice_on = true
	GameState.voice_lang = ""
	Voice.day_file = "user://voice_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Voice.day_file))
	# 1. 음원 — 한국어·영어·일본어·중국어 네 벌, 냥이 50종 전부
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	for lg: String in Voice.LANGS:
		var voiced := 0
		for cat: Dictionary in GameState.CATS:
			var ch := str(cat.get("char", ""))
			if not DirAccess.dir_exists_absolute(Voice.ROOT + lg + "/" + ch):
				continue
			voiced += 1
			for kind: String in Voice.LINES:
				var n: int = Voice.LINES[kind]
				for i in range(1, n + 1):
					var p: String = Voice.ROOT + lg + "/" + ch + "/" + (kind if n == 1 else kind + "_" + str(i)) + ".ogg"
					var st: AudioStream = load(p) if ResourceLoader.exists(p) else null
					_check(st != null, "파일: " + p)
					if st != null:
						var cap := Voice.MATCH_GAP if kind in ["go", "down"] else 6.0  # 판 안 줄은 간격보다 짧게
						if kind == "skill":
							cap = 2.5  # 장비 기합은 짧게 (대부분 1.4초 안)
						_check(st.get_length() <= cap, "길이 %s %.1fs" % [p, st.get_length()])
			if ch in CustomCat.LATER_CHARS:
				_check(presets.contains("shared/assets/audio/voice/*/" + ch + "/*") or presets.contains("shared/assets/audio/voice/*\""),
						"출시 전 냥이 목소리 빌드 제외: " + ch)
		_check(voiced == 50, "%s 목소리 냥이 수 %d (50)" % [lg, voiced])
	_check(not Voice.has_voice("mycat"), "나만의 캐릭터는 목소리 없음")
	# 2. 기본 음량·언어 — 안 만졌으면 모든 UI 에서 켬, 자동 언어: ko·ja·zh 는 그 말, 그 밖은 en
	GameState.vol_voice = -1.0
	TranslationServer.set_locale("ja")
	_check(is_equal_approx(Sfx.voice_volume(), Sfx.VOICE_DEFAULT), "일본어 UI 기본 = 켜짐")
	_check(Voice.lang() == "ja", "일본어 UI 는 일본어 목소리")
	_check(Voice.say("cream", "go").begins_with(Voice.ROOT + "ja/"), "일본어 UI 는 일본어 파일")
	Voice.stop()
	for loc: String in ["zh_CN", "zh_TW"]:
		TranslationServer.set_locale(loc)
		_check(Voice.lang() == "zh", loc + " UI 는 중국어 목소리")
	_check(Voice.say("cream", "go").begins_with(Voice.ROOT + "zh/"), "중국어 UI 는 중국어 파일")
	Voice.stop()
	for loc: String in ["fr", "de", "ru", "es_MX", "pt_BR", "it", "tr", "pl"]:
		TranslationServer.set_locale(loc)
		_check(Voice.lang() == "en", loc + " UI 는 영어 목소리")
	# 2-1. 설정: 목소리 언어 고정 · 켜기/끄기 (세이브에 남는다)
	TranslationServer.set_locale("ko")
	for lg: String in Voice.LANGS:
		GameState.voice_lang = lg
		_check(Voice.lang() == lg, "목소리 언어 고정 " + lg)
		_check(Voice.say("cream", "go").begins_with(Voice.ROOT + lg + "/"), "고른 언어 파일 " + lg)
		Voice.stop()
	GameState.voice_lang = "ja"
	GameState.voice_on = false
	_check(Voice.say("cream", "hello") == "", "목소리 끔이면 내지 않는다")
	var sd: Dictionary = GameState.save_dict()
	_check(sd.get("voice_on") == false and sd.get("voice_lang") == "ja", "세이브에 켜기/끄기 · 언어가 들어간다")
	var tmp := "user://voice_test_save.json"
	GameState.write_save_text(tmp, JSON.stringify(sd))
	GameState.voice_on = true
	GameState.voice_lang = ""
	GameState.load_game(tmp)
	_check(GameState.voice_on == false and GameState.voice_lang == "ja", "세이브에서 켜기/끄기 · 언어를 읽는다")
	sd["voice_lang"] = "xx"
	sd.erase("voice_on")
	GameState.write_save_text(tmp, JSON.stringify(sd))
	GameState.load_game(tmp)
	_check(GameState.voice_on == true and GameState.voice_lang == "", "예전 세이브 · 이상한 값 = 켬 · 자동")
	for f in [tmp, tmp + ".bak", tmp + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	GameState.voice_on = true
	GameState.voice_lang = ""
	TranslationServer.set_locale("en")
	_check(Voice.say("cream", "go").begins_with(Voice.ROOT + "en/"), "영어 UI 는 영어 파일")
	Voice.stop()
	TranslationServer.set_locale("ko")
	_check(Voice.lang() == "ko", "한국어 UI 는 한국어 목소리")
	_check(Voice.say("cream", "go").begins_with(Voice.ROOT + "ko/"), "한국어 UI 는 한국어 파일")
	Voice.stop()
	_check(is_equal_approx(Sfx.voice_volume(), Sfx.VOICE_DEFAULT), "한국어 UI 기본 = 켜짐")
	GameState.vol_voice = 0.0
	_check(Voice.say("cream", "hello") == "", "음량 0 이면 내지 않는다")
	GameState.vol_voice = 0.7
	Sfx.apply_volumes()
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Voice"))), 0.7),
			"Voice 버스 음량 = 설정값")
	# 3. 판 안 간격
	Voice.reset_for_test()
	_check(Voice.say("cream", "go", 0, true) != "", "출발 한마디")
	Voice.stop()
	_check(Voice.say("cream", "go", 0, true) == "", "4초 안에는 판 안 줄을 내지 않는다")
	Voice._match_at -= Voice.MATCH_GAP + 0.1
	_check(Voice.say("cream", "go", 0, true) != "", "4초 뒤에는 낸다")
	# 3-1. 장비 기합 — 간격 무시, 두 줄 번갈아, 쓰러짐이 끊는다
	Voice.reset_for_test()
	var s1 := Voice.say("cream", "skill", 0, true)
	_check(s1 != "", "장비 기합")
	Voice.stop()
	var s2 := Voice.say("cream", "skill", 0, true)
	_check(s2 != "" and s2 != s1, "기합은 판 안 간격과 상관없이, 두 줄을 번갈아 (%s / %s)" % [s1.get_file(), s2.get_file()])
	_check(Voice.say("cream", "go", 0, true) == "", "기합 뒤 4초 안에 다른 판 안 줄은 내지 않는다")
	if Voice.is_speaking():
		_check(Voice.say("cream", "skill", 0, true) == "", "기합 중에 기합은 버린다")
		_check(Voice.say("cream", "down", 0, true) != "", "쓰러짐은 기합 직후라도 끊고 들어간다")
	Voice.stop()
	# 4. 우선순위 (헤드리스 오디오는 끝나지 않으니 말하는 중으로 남는다)
	Voice.reset_for_test()
	if Voice.say("cheese", "hello") != "" and Voice.is_speaking():
		_check(Voice.say("cheese", "hello") == "", "인사 중에 인사는 버린다")
		_check(Voice.say("cheese", "pick") != "", "인사 중에 대표 설정은 끊고 들어간다")
		_check(Voice.say("cheese", "win") == "", "같은 우선은 끊지 않는다")
		_check(Voice.say("cheese", "get") != "", "획득은 끊고 들어간다")
		await get_tree().create_timer(0.3).timeout
		_check(Voice._duck.volume_db < -5.0, "말하는 동안 BGM 낮춤 %.1f dB" % Voice._duck.volume_db)
		Voice.stop()
		await get_tree().create_timer(0.6).timeout
		_check(Voice._duck.volume_db > -0.5, "끝나면 BGM 되돌림 %.1f dB" % Voice._duck.volume_db)
	else:
		print("  (말하는 중 상태를 못 봐서 우선순위 시험은 건너뜀)")
	# 5. 리플레이
	Voice.reset_for_test()
	Sfx.live_mute = true
	_check(Voice.say("cream", "hello") == "", "리플레이 중에는 내지 않는다")
	Sfx.live_mute = false
	# 6. 인사 반복 없음
	Voice.reset_for_test()
	var last := ""
	var same := 0
	for i in 30:
		Voice.stop()
		var p := Voice.say("wizard", "hello")
		if p == last:
			same += 1
		last = p
	_check(same == 0, "인사가 잇따라 같지 않다")
	# 7. 로비 인사
	var keep_cat := GameState.selected_cat
	GameState.selected_cat = "cream"
	Voice.reset_for_test()
	var g := Voice.greet_lobby()
	_check(g.ends_with("hello_1.ogg"), "그날 첫 로비 인사 = 인사1 (%s)" % g)
	Voice.stop()
	_check(Voice.greet_lobby() == "", "로비 인사는 앱을 켤 때 한 번")
	Voice.reset_for_test()
	Voice.stop()
	var g2 := Voice.greet_lobby()
	_check(g2 != "", "다시 켜도 인사한다 (그날 두 번째부터는 무작위)")
	# 정리
	Voice.reset_for_test()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Voice.day_file))
	GameState.vol_voice = keep_vol
	GameState.voice_on = keep_on
	GameState.voice_lang = keep_vlang
	GameState.selected_cat = keep_cat
	TranslationServer.set_locale(keep_locale)
	Sfx.apply_volumes()
	_finish()


func _finish() -> void:
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: " + what)


## 빌드 설정 (2026-12-18) — 목소리를 끈 동안 모든 내보내기 설정이 음원을 빼고, 마이크 설정이 남지 않는다.
func _check_build_settings() -> void:
	var cfg := ConfigFile.new()
	_check(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg 읽기")
	var n := 0
	for sec in cfg.get_sections():
		if not sec.begins_with("preset.") or sec.ends_with(".options"):
			continue
		n += 1
		var name := str(cfg.get_value(sec, "name", ""))
		var ex := str(cfg.get_value(sec, "exclude_filter", ""))
		var parts := Array(ex.split(",")).map(func(t: String) -> String: return t.strip_edges())
		if not Voice.ENABLED:
			_check("shared/assets/audio/voice/*" in parts, "목소리 음원 빌드 제외: " + name)
		var opt := sec + ".options"
		if cfg.has_section_key(opt, "permissions/record_audio"):
			_check(cfg.get_value(opt, "permissions/record_audio") == false, "안드로이드 마이크 권한 없음: " + name)
		if cfg.has_section_key(opt, "privacy/microphone_usage_description"):
			_check(str(cfg.get_value(opt, "privacy/microphone_usage_description")) == "", "iOS 마이크 문구 없음: " + name)
	_check(n == 6, "내보내기 설정 6개 (%d)" % n)
	if not GameState.voice_feature():
		_check(not ProjectSettings.get_setting("audio/driver/enable_input", false), "음성 대화 꺼짐 = 마이크 입력 끔")


## 기능 꺼짐 — 어떤 줄도 내지 않고 오류 없이 넘어간다.
func _check_switched_off() -> void:
	var keep_on := GameState.voice_on
	var keep_vol := GameState.vol_voice
	GameState.voice_on = true
	GameState.vol_voice = 1.0
	Voice.reset_for_test()
	for kind: String in Voice.LINES:
		_check(Voice.say("cream", kind) == "", "꺼짐: " + kind + " 줄을 내지 않는다")
		_check(Voice.say("cream", kind, 0, true) == "", "꺼짐: 판 안 " + kind + " 줄을 내지 않는다")
	_check(Voice.greet_lobby() == "", "꺼짐: 로비 인사 없음")
	_check(not Voice.has_voice("cream") and not Voice.is_speaking(), "꺼짐: 목소리 없음 · 말하지 않음")
	_check(Voice.history.is_empty(), "꺼짐: 낸 줄 기록 없음")
	_check(Voice._duck == null, "꺼짐: 배경음악 낮추기 효과를 달지 않는다")
	GameState.voice_on = keep_on
	GameState.vol_voice = keep_vol
	Voice.reset_for_test()
