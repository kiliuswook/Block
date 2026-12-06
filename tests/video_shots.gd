extends Node
## 인트로·뽑기 영상 연결 캡처 (모바일 세로). 저장 격리(APPDATA 임시 폴더) 필수 — 실제로 뽑는다.
## godot --path . res://tests/video_shots.tscn -- --intro --gacha-video --case=intro|introskip|one|oneskip|ten
## → .tmp_shots/video/<case>_<n>.png. 영상이 안 열리면 "NO VIDEO" 를 찍고 끝낸다.

const OUT := "res://.tmp_shots/video/"

var _args := {}
var _t: Node
var _case := ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_case = str(_args.get("case", "intro"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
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
	seed(5)
	_t = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_t)
	match _case:
		"intro":
			for at: float in [1.5, 9.0, 21.0, 28.0, 30.2, 30.6, 31.0, 31.6]:
				await _until(at)
				await _shot("%04.1f" % at)
		"introskip":
			await _until(4.0)
			await _shot("a_before")
			_tap()
			await _until(4.12)
			await _shot("b_fading")
			await _until(4.6)
			await _shot("c_title")
			_tap()  # 스플래시를 넘겨 로비가 뜨는지
			await _until(5.4)
			await _shot("d_lobby")
		_:
			var iv := _intro_layer()
			if iv != null:
				iv.queue_free()
			_t._set_splash(false)
			_t._lobby_goto(_t.TAB_GACHA, false)
			await _until(0.8)
			var n := 10 if _case == "ten" else 1
			_t._gacha_n[0] = n
			_t._on_gacha(0)
			var t0 := _now()
			if _t._gacha_show.phase != _t._gacha_show.VIDEO:
				print("NO VIDEO (phase %d)" % _t._gacha_show.phase)
			if _case == "oneskip":
				await _until(t0 + 1.6)
				await _shot("a_video")
				_tap()
				await _until(t0 + 1.75)
				await _shot("b_white")
				await _until(t0 + 2.6)
				await _shot("c_open")
			else:
				for at: float in [0.3, 1.3, 2.4, 3.6, 4.85, 5.12, 5.5, 6.8]:
					await _until(t0 + at)
					await _shot("%04.2f" % at)
	print("DONE ", _case)
	get_tree().quit()


func _intro_layer() -> Node:
	for c in _t.get_children():
		if c is CanvasLayer and c.has_signal("done"):
			return c
	return null


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0 - _start


var _start := Time.get_ticks_msec() / 1000.0


func _until(at: float) -> void:
	while _now() < at:
		await get_tree().process_frame


func _tap() -> void:
	var vp := get_viewport()
	var c := vp.get_visible_rect().size * 0.5
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = c
		ev.global_position = c
		vp.push_input(ev, true)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + "%s_%s.png" % [_case, tag])
	print("shot ", _case, " ", tag, " intro=", _intro_layer() != null,
			" gacha_phase=", _t._gacha_show.phase if _t._gacha_show.visible else -1)
