extends Node
## 장비 사용 장면(gear_clip.gd)이 기록을 제대로 다시 그리는지 — 장면마다 8칸을 찍어 띠 한 장으로.
## 결과: .tmp_shots/gear_clip/<id>_<단계>.png (예전 영상 그림 띠와 나란히 비교) + 그리기 시간.
## 실행: godot --path . res://tests/gear_clip_shots.tscn -- --bm-test [--only=drill] [--levels=1,4]

const GearClip := preload("res://core/scripts/gear_clip.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const OUT := "res://.tmp_shots/gear_clip/"
const SIZE := Vector2(272.0, 202.0)  # 장비 팝업 칸 크기
const SHOTS := 8

var _fail := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	get_window().size = Vector2i(600, 400)
	get_window().content_scale_size = Vector2i(600, 400)
	var only: Array[String] = []
	var levels: Array[int] = [1, 2, 3, 4]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			for x in a.substr(7).split(","):
				only.append(x)
		if a.begins_with("--levels="):
			levels.clear()
			for x in a.substr(9).split(","):
				levels.append(int(x))
	var c: SubViewportContainer = GearClip.new()
	c.size = SIZE
	add_child(c)
	for id in Weapons.IDS:
		if not only.is_empty() and not id in only:
			continue
		for lv in levels:
			c.stop()
			var ok: bool = c.play(id, lv)
			_check(ok, "%s Lv%d: clip found" % [id, lv])
			if not ok:
				continue
			var sheet := Image.create(int(SIZE.x) * 4, int(SIZE.y) * 2, false, Image.FORMAT_RGBA8)
			for k in SHOTS:
				await _secs(2.67 / SHOTS)
				var img := get_viewport().get_texture().get_image()
				var r := img.get_region(Rect2i(Vector2i.ZERO, Vector2i(SIZE)))
				r.convert(Image.FORMAT_RGBA8)
				sheet.blit_rect(r, Rect2i(Vector2i.ZERO, Vector2i(SIZE)), Vector2i((k % 4) * int(SIZE.x), (k / 4) * int(SIZE.y)))
			sheet.save_png(ProjectSettings.globalize_path(OUT + "%s_%d.png" % [id, lv]))
			print("  shot %s_%d" % [id, lv])
	# 처리 시간 (장면 켜고 / 끄고) — 팝업에 판 하나를 더 그리는 부담
	c.play("nade", 4)
	var on_ms := await _proc_ms()
	c.stop()
	var off_ms := await _proc_ms()
	print("  frame ms (vsync off): clip on %.3f, off %.3f" % [on_ms, off_ms])
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


## 수직 동기를 끄고 2초 동안 그린 프레임 수로 한 프레임 시간(ms)을 잰다.
func _proc_ms() -> float:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	var n := 0
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < 2000000:
		await get_tree().process_frame
		n += 1
	return (Time.get_ticks_usec() - t0) / 1000.0 / maxf(n, 1)


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_fail += 1
		print("  FAIL ", what)
