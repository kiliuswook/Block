extends Node
## 인트로 애니매틱 녹화·점검. 저장 격리(APPDATA 임시 폴더)로 돌린다.
## godot --path . --write-movie out.avi --fixed-fps 30 res://tests/intro_show_movie.tscn -- [--portrait] [--frames=dir]
## --frames: 프레임을 jpg 로 직접 남긴다(세로는 --write-movie 가 가로 크기로 찍는다).

const Intro := preload("res://core/scripts/intro_show.gd")

var _args := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	if _args.has("portrait"):
		var w := get_window()
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = Vector2i(1080, 1920)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(720, 1280)
	await get_tree().process_frame
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	add_child(layer)
	var show: Control = Intro.new()
	layer.add_child(show)
	var gold := GameState.gold
	show.play()
	var n := 0
	var worst := 0.0
	while show.playing:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		if _args.has("frames") and show.playing:
			n += 1
			get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_args.frames, n], 0.92)
	print("intro frames=%d size=%s restored=%s" % [n, show.size, GameState.gold == gold])
	get_tree().quit()
