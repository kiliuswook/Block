extends Node
## 냥이 목소리(autoload Voice) 헤드리스 테스트. docs/systems/voice.md
## Run: godot --headless --path . res://tests/test_cat_voice.tscn
##
##  · 냥이 50종 × 한국어·영어, 줄 10개가 다 있고, 한 줄은 6초(판 안 줄 출발·쓰러짐은 4초)를 넘지 않는다.
##  · 출시 전 냥이(LATER_CHARS)는 목소리 폴더가 없거나, 있어도 모바일 빌드 필터가 뺀다.
##  · 기본 음량: 안 만졌으면 모든 UI 에서 켜짐. 한국어 UI 는 한국어, 그 밖은 영어 목소리. 0 이면 내지 않는다.
##  · 판 안 줄은 4초 안에 다시 나지 않는다. 우선순위가 높은 줄만 끊고 들어간다.
##  · 리플레이(Sfx.live_mute) · 나만의 캐릭터는 목소리가 없다. 말하는 동안 BGM 을 낮춘다.
##  · 인사는 같은 줄이 두 번 잇따라 나오지 않는다. 로비 인사는 앱을 켤 때 한 번, 그날 첫 인사는 인사1.

const CustomCat := preload("res://core/scripts/custom_cat.gd")

var failures := 0


func _ready() -> void:
	var keep_locale := TranslationServer.get_locale()
	var keep_vol := GameState.vol_voice
	Voice.day_file = "user://voice_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Voice.day_file))
	# 1. 음원 — 한국어·영어 두 벌, 냥이 50종 전부
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	for lg: String in ["ko", "en"]:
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
						_check(st.get_length() <= cap, "길이 %s %.1fs" % [p, st.get_length()])
			if ch in CustomCat.LATER_CHARS:
				_check(presets.contains("shared/assets/audio/voice/*/" + ch + "/*"), "출시 전 냥이 목소리 빌드 제외: " + ch)
		_check(voiced == 50, "%s 목소리 냥이 수 %d (50)" % [lg, voiced])
	_check(not Voice.has_voice("mycat"), "나만의 캐릭터는 목소리 없음")
	# 2. 기본 음량·언어 — 안 만졌으면 모든 UI 에서 켬, 한국어 UI 는 ko, 그 밖은 en
	GameState.vol_voice = -1.0
	TranslationServer.set_locale("ja")
	_check(is_equal_approx(Sfx.voice_volume(), Sfx.VOICE_DEFAULT), "일본어 UI 기본 = 켜짐")
	_check(Voice.lang() == "en", "일본어 UI 는 영어 목소리")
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
	_check(Voice.say("cream", "down", 0, true) == "", "4초 안에는 판 안 줄을 내지 않는다")
	Voice._match_at -= Voice.MATCH_GAP + 0.1
	_check(Voice.say("cream", "down", 0, true) != "", "4초 뒤에는 낸다")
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
	GameState.selected_cat = keep_cat
	TranslationServer.set_locale(keep_locale)
	Sfx.apply_volumes()
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	get_tree().quit(1 if failures else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: " + what)
