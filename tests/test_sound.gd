extends Node
## 사운드 파일(효과음·배경음악)이 게임에 제대로 물렸는지 보는 헤드리스 테스트.
## Run: godot --headless --path . res://tests/test_sound.tscn
##
##  · Sfx.SFX_FILES 의 효과음이 전부 OGG 파일로 읽힌다 (합성음으로 떨어지지 않는다).
##  · 코드에서 부르는 효과음 이름은 전부 있다 (피버 코인 비의 "coin" 포함).
##  · 배경음악 title·game 은 OGG 이고 loop 가 켜져 있으며 1분 넘게 돈다.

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
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL  ", what)
