extends Node
## 뽑기 시작 연출(그날 첫 뽑기 5초) 회귀. 저장 격리(APPDATA 임시 폴더) 필수.
## godot --headless --path . res://tests/test_gacha_intro.tscn

const Show := preload("res://core/scripts/gacha_show.gd")

var _fails := 0


func _ready() -> void:
	_daily()
	for sz: Vector2 in [Vector2(1920, 1080), Vector2(1080, 1920)]:
		for n in [1, 10]:
			for lucky in [false, true]:
				_seam(sz, n, lucky)
		_tap(sz)
	_skip()
	print("gacha intro: %s" % ("ALL TESTS PASSED" if _fails == 0 else "%d FAIL" % _fails))
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if _fails > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
	print("%s  %s" % ["ok  " if cond else "FAIL", what])


func _make(sz: Vector2, force := 1) -> Control:
	var s: Control = Show.new()
	add_child(s)
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = sz
	s.force_intro = force
	s.set_process(false)  # 시간은 테스트가 직접 흘린다
	return s


func _pull(n: int, lucky := false) -> Array:
	var out: Array = []
	for i in n:
		out.append({"cat": "cream", "fresh": false, "grade_up": lucky and i == n - 1})
	return out


func _daily() -> void:
	GameState.gacha_intro_day = ""
	var s := _make(Vector2(1920, 1080), -1)
	s.play(_pull(1), 0, Rect2(100, 100, 300, 480))
	_ok(s.phase == Show.INTRO, "그날 첫 뽑기는 시작 연출")
	s.finish()
	s.play(_pull(1), 0, Rect2(100, 100, 300, 480))
	_ok(s.phase == Show.IN, "두 번째부터는 짧은 연출")
	GameState.gacha_intro_day = ""
	GameState.load_game()
	_ok(GameState.gacha_intro_day == Time.get_date_string_from_system(), "재생 날짜가 저장된다")
	_ok(not GameState.claim_gacha_intro(), "다시 켜도 그날은 다시 안 튼다")
	GameState.gacha_intro_day = "2000-01-01"
	_ok(GameState.claim_gacha_intro(), "날이 바뀌면 다시 튼다")
	s.queue_free()


## 5초를 끝까지 틀고, 넘김 마지막 프레임과 DROP 첫 프레임의 구도를 맞대 본다.
func _seam(sz: Vector2, n: int, lucky: bool) -> void:
	var tag := "%dx%d %d장%s" % [sz.x, sz.y, n, " 등급업" if lucky else ""]
	var s := _make(sz)
	s.play(_pull(n, lucky), 0, Rect2(100, 100, 300, 480))
	var took := 0.0
	var m := Transform2D()
	var cat := Transform2D()
	var held := Transform2D()
	var gold := 0.0
	while s.phase == Show.INTRO and took < 8.0:
		m = s._machine_xf(s._machine_rect())
		cat = s._buddy_xf()
		gold = s._gold
		if s.t >= Show.G5 and held == Transform2D():
			held = m
		s._process(1.0 / 30.0)
		took += 1.0 / 30.0
	_ok(s.phase == Show.DROP, tag + " 끝나면 DROP")
	_ok(absf(took - Show.G6) < 0.05, tag + " 길이 %.2f초" % took)
	_ok(m.is_equal_approx(held), tag + " 넘김 0.4초 동안 기계가 멈춰 있다")
	_ok(m.is_equal_approx(s._machine_xf(s._machine_rect())), tag + " 기계 구도가 이어진다")
	_ok(cat.is_equal_approx(s._buddy_xf()), tag + " 냥이 자리가 이어진다")
	_ok(s._gold == gold and gold == (1.0 if lucky else 0.0), tag + " 금빛 예고가 이어진다")
	_ok(s._cranked == 3 and s._clunked == (1 if n == 1 else 2) and s.machine.dial == 0.0,
			tag + " 손잡이 세 번 · 덜컹 %d번" % s._clunked)
	s.queue_free()


## 어느 순간에 눌러도 넘김(G6) 구도를 거쳐 DROP 으로.
func _tap(sz: Vector2) -> void:
	for at: float in [0.3, 0.8, 1.3, 2.0, 3.0, 3.5, 4.1]:
		var s := _make(sz)
		s.play(_pull(1, true), 0, Rect2(100, 100, 300, 480))
		while s.t < at:
			s._process(1.0 / 30.0)
		s.tap()
		var good: bool = s.phase == Show.INTRO and s.t == Show.G5 and s.machine.dial == 0.0 \
				and s._gold == 1.0 and s.machine.picked >= 0
		s.tap()
		_ok(good and s.phase == Show.DROP, "%.1f초에 누르면 넘김, 한 번 더 누르면 DROP" % at)
		s.queue_free()


func _skip() -> void:
	for n in [1, 10]:
		var s := _make(Vector2(1920, 1080))
		var done := [false]
		s.finished.connect(func() -> void: done[0] = true)
		s.play(_pull(n), 0, Rect2(100, 100, 300, 480))
		s._process(1.0 / 30.0)
		s.skip()
		_ok(s.phase == Show.OPEN if n == 1 else done[0], "건너뛰기 %d장은 결과까지" % n)
		s.queue_free()
