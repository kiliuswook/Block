extends Node
## 뽑기 연출 녹화·점검. 저장 격리(APPDATA 임시 폴더) 필수 — 실제로 뽑는다.
## intro* 는 그날 첫 뽑기의 5초 시작 연출을, 나머지는 짧은 연출을 날짜와 상관없이 튼다.
## godot --path . --write-movie out.avi --fixed-fps 30 res://tests/gacha_show_movie.tscn -- --case=one|ten|lucky|luckyten|can|shop|intro|introten|introlucky|introcan [--portrait] [--frames=dir]

var _args := {}
var _shot := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	seed(5)
	var portrait := _args.has("portrait")
	if portrait:
		var w := get_window()
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = Vector2i(1080, 1920)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(720, 1280)
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.gold = 9999
	GameState.cans = 99
	GameState.keycaps = {}
	var kind := str(_args.get("case", "one"))
	if kind.contains("lucky"):
		GameState.keycaps = _almost()
	var t: Node = (load("res://mobile/ui/title_mobile.tscn" if portrait
			else "res://core/scenes/title.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(t)
	t._open_gacha()
	await _wait(0.8)
	if kind == "shop":
		for m in 3:
			if portrait:
				t._set_gacha_tab(m)
			else:
				t._gacha_rigs[m].kick(0.45)
			await _wait(1.2)
	else:
		var mode := 0
		t._gacha_show.force_intro = 1 if kind.begins_with("intro") else 0
		if kind.ends_with("can"):
			mode = GameState.GACHA_CAN
			GameState.gacha_can_pick = "wizard"
			if portrait:
				t._set_gacha_tab(2)
		t._gacha_n[mode] = 10 if kind.ends_with("ten") else 1
		seed(5)
		t._on_gacha(mode)
		if kind == "lucky":  # 해금 팝업까지 이어서
			await _wait(8.6)
			t._gacha_show.tap()
			await _wait(3.4)
			get_tree().quit()
			return
		await _wait({"intro": 9.6, "introten": 11.0, "introlucky": 14.0, "introcan": 9.6,
				"one": 6.6, "ten": 8.0, "lucky": 11.0, "luckyten": 12.5, "can": 6.6}[kind])
	get_tree().quit()


func _almost() -> Dictionary:
	var out := {}
	for id: String in ["space", "baker", "cow"]:
		var d := {}
		for i in 25:
			d[char(65 + i)] = 1
		out[id] = d
	# 나머지는 만렙 근처로 보내 랜덤 풀에서 빼낸다 — 세 마리 중에서만 나온다.
	for cat: Dictionary in GameState.keycap_cats():
		if out.has(str(cat.id)):
			continue
		var d := {}
		for i in 26:
			d[char(65 + i)] = 4
		out[str(cat.id)] = d
	return out


func _wait(s: float) -> void:
	if _args.has("perf"):  # 실시간으로 돌리며 프레임 시간을 잰다
		var until := Time.get_ticks_msec() + int(s * 1000.0)
		var n := 0
		var worst := 0.0
		var last := Time.get_ticks_usec()
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			n += 1
		print("perf: avg %.2f ms, worst %.1f ms" % [s * 1000.0 / n, worst])
		return
	var n := int(s * 30.0)
	for i in n:
		await get_tree().process_frame
		if _args.has("frames"):  # 세로는 --write-movie 가 가로 크기로 찍어 장면을 직접 남긴다
			_shot += 1
			get_viewport().get_texture().get_image().save_jpg(
					"%s/f%04d.jpg" % [_args.frames, _shot], 0.92)
