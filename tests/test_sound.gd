extends Node
## 사운드 파일(효과음·배경음악)이 게임에 제대로 물렸는지 보는 헤드리스 테스트.
## Run: godot --headless --path . res://tests/test_sound.tscn
##
##  · Sfx.SFX_FILES 의 효과음이 전부 OGG 파일로 읽힌다 (합성음으로 떨어지지 않는다).
##  · 코드에서 부르는 효과음 이름은 전부 있다 (피버 코인 비의 "coin" 포함).
##  · 배경음악 title·game 은 OGG 이고 loop 가 켜져 있으며 1분 넘게 돈다.
##  · Sfx.recover() — 광고 뒤처럼 Master 가 꺼지고 볼륨이 틀어지고 BGM 이 멈춘 상태를 설정값대로 되돌린다.

var failures := 0


func _ready() -> void:
	for n in Sfx.SFX_FILES:
		_check(Sfx.is_file_sound(n), "효과음 파일: " + n)
	for n in ["click", "record", "error", "gold", "coin", "impact", "lock", "clear", "combo"]:
		_check(Sfx._sounds.has(n), "부르는 소리가 있다: " + n)
	for t in ["title", "game"]:
		var s := Sfx._load_bgm_file(t)
		_check(s is AudioStreamOggVorbis, "배경음악 파일: " + t)
		if s:
			_check(s.loop, "배경음악 반복: " + t)
			_check(s.get_length() > 60.0, "배경음악 길이 %s %.1fs" % [t, s.get_length()])
	Sfx.play_bgm("game")
	_check(Sfx._bgm_player.playing, "배경음악이 재생된다")
	# 광고 뒤 소리 꺼짐 복구 (sound.md 6절)
	var master := AudioServer.get_bus_index("Master")
	var bgm := AudioServer.get_bus_index("BGM")
	AudioServer.set_bus_mute(master, true)
	AudioServer.set_bus_volume_db(bgm, -80.0)
	Sfx._bgm_player.stop()
	Sfx.recover()
	await get_tree().create_timer(Sfx.RECOVER_DELAY + 0.2).timeout
	_check(not AudioServer.is_bus_mute(master), "복구: Master 음소거 풀림")
	var want := linear_to_db(GameState.vol_bgm) if GameState.vol_bgm > 0.001 else -80.0
	_check(is_equal_approx(AudioServer.get_bus_volume_db(bgm), want), "복구: BGM 볼륨 설정값")
	_check(Sfx._bgm_player.playing, "복구: 배경음악 다시 재생")
	# 이미 재생 중이면 BGM 은 그대로 (2026-12-17 코드리뷰): 다시 틀거나 볼륨을 최대로 올리지 않는다
	_check(Sfx.bgm_needs_restart(true, false) == "", "재생 중이면 그대로")
	_check(Sfx.bgm_needs_restart(false, true) == "unpause", "일시정지면 풀기")
	_check(Sfx.bgm_needs_restart(false, false) == "play", "멈췄으면 다시 틀기")
	await get_tree().create_timer(0.5).timeout
	Sfx._bgm_player.volume_db = -30.0  # 페이드 중인 척
	var pos := Sfx._bgm_player.get_playback_position()
	Sfx.recover()
	await get_tree().create_timer(Sfx.RECOVER_DELAY + 0.2).timeout
	_check(is_equal_approx(Sfx._bgm_player.volume_db, -30.0), "재생 중 복구: BGM 볼륨을 건드리지 않음")
	_check(Sfx._bgm_player.get_playback_position() >= pos, "재생 중 복구: 처음으로 돌아가지 않음")
	# Let the audio thread release the active Ogg playback before quitting.
	Sfx.stop_bgm()
	await get_tree().create_timer(0.15).timeout
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL  ", what)
