extends Node
## 하루 플레이 횟수 화면 캡처 (docs/systems/play_limit.md) — 세로 로비 모드 카드 알약 + 다 씀 팝업.
## 실행(창 필요): godot --path . res://tests/play_limit_shots.tscn → .tmp_shots/play_limit/*.png

const OUT := "res://.tmp_shots/play_limit"


func _ready() -> void:
	GameState.save_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var impl: PlatformBase = load("res://mobile/mobile_platform.gd").new()
	impl.mock = true
	Platform.impl = impl
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(731, 1300)
	Bm.plays_force = 1
	Bm.debug_day = "2026-12-07"
	GameState.vip_until = ""
	GameState.play_counts = {"day": "2026-12-07", "classic": 1, "endless": 3}
	var t: Node = await _open()
	await _shot("lobby")
	t._start(GameState.MODE_ENDLESS)
	await _shot("out_ad")
	GameState.play_counts = {"day": "2026-12-07", "classic": 1, "endless": 12, "endless_ad": 3}
	t._refresh_plays_pop()
	await _shot("out_done")
	t.queue_free()
	GameState.vip_until = "2099-01-01"
	await _open()
	await _shot("lobby_vip")
	print("play_limit_shots done")
	get_tree().quit()


func _open() -> Node:
	for c in get_children():
		c.queue_free()
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate()
	add_child(t)
	for i in 30:
		await get_tree().process_frame
	if t.get("_splash"):
		t._set_splash(false)
	for i in 10:
		await get_tree().process_frame
	return t


func _shot(name: String) -> void:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "/" + name + ".png")
