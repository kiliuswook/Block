extends Node
## 냥이 목소리(autoload Voice) 헤드리스 테스트. docs/systems/voice.md
## Run: godot --headless --path . res://tests/test_cat_voice.tscn
##
##  · 목소리가 있는 냥이 20종은 줄 10개가 다 있고, 한 줄은 6초(판 안 줄 출발·쓰러짐은 4초)를 넘지 않는다.
##  · 출시 전 냥이(LATER_CHARS)는 목소리 폴더가 없거나, 있어도 모바일 빌드 필터가 뺀다.
##  · 기본 음량: 안 만졌으면 한국어 UI 만 켜짐, 다른 언어는 꺼짐. 0 이면 내지 않는다.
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
	# 1. 음원
	var voiced := 0
	for cat: Dictionary in GameState.CATS:
		var ch := str(cat.get("char", ""))
		if not DirAccess.dir_exists_absolute(Voice.DIR + ch):
			continue
		voiced += 1
		_check(Voice.has_voice(str(cat.id)), "목소리 있음: " + str(cat.id))
		for kind: String in Voice.LINES:
			var n: int = Voice.LINES[kind]
			for i in range(1, n + 1):
				var p: String = Voice.DIR + ch + "/" + (kind if n == 1 else kind + "_" + str(i)) + ".ogg"
				var st: AudioStream = load(p) if ResourceLoader.exists(p) else null
				_check(st != null, "파일: " + p)
				if st != null:
					var cap := Voice.MATCH_GAP if kind in ["go", "down"] else 6.0  # 판 안 줄은 간격보다 짧게
					_check(st.get_length() <= cap, "길이 %s %.1fs" % [p, st.get_length()])
	_check(voiced == 20, "목소리 냥이 수 %d (20)" % voiced)
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	for ch: String in CustomCat.LATER_CHARS:
		if DirAccess.dir_exists_absolute(Voice.DIR + ch):
			_check(presets.contains("shared/assets/audio/voice/*/" + ch + "/*"), "출시 전 냥이 목소리 빌드 제외: " + ch)
	_check(presets.contains("shared/assets/audio/voice/*/char15/*"), "빌드 필터에 목소리 규칙이 있다")
	_check(not Voice.has_voice("mycat"), "나만의 캐릭터는 목소리 없음")
	# 2. 기본 음량
	GameState.vol_voice = -1.0
	TranslationServer.set_locale("en")
	_check(Sfx.voice_volume() == 0.0, "영어 UI 기본 = 꺼짐")
	_check(Voice.say("cream", "hello") == "", "꺼져 있으면 내지 않는다")
	TranslationServer.set_locale("ko")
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
