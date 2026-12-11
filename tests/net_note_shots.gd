extends Node
## 네트워크 문제 안내 캡처 (2026-12-11, docs/systems/coop.md 6.5절) — 창이 필요하다.
##   godot --path . res://tests/net_note_shots.tscn -- --mobile
## → .tmp_shots/coop/m_net_lag.png (팀 줄 '연결 확인 중' + 우물 위 '연결이 불안정해요' + 알림 띠)
##   .tmp_shots/coop/m_net_out.png (판에서 빠짐 알림) · m_match_offline.png (매칭 대기: 서버 연결 실패 안내)

const MATCHING := preload("res://mobile/battle/matching_overlay.gd")


func _ready() -> void:
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	Sfx.live_mute = true
	await get_tree().process_frame
	var main: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	for i in 300:
		await get_tree().process_frame
	var coop: Control = main.coop
	coop.lag = [2]
	coop.net_note = tr("COOP_NET_SLOW")
	coop.toast(tr("COOP_NET_LEFT").format({"name": "peer3"}))
	for i in 20:
		await get_tree().process_frame
	_shot("m_net_lag")
	coop.lag = []
	coop.net_note = ""
	main._on_net_out()
	for i in 20:
		await get_tree().process_frame
	_shot("m_net_out")
	main.queue_free()
	await get_tree().process_frame
	var ov: Control = MATCHING.new()
	ov.go_scene = false
	ov.coop = true
	add_child(ov)
	ov.size = get_viewport().get_visible_rect().size
	ov.open()
	ov.mm.cancel()
	ov.visible = true
	ov.mm.fell_back = true
	ov.slots[0] = {"nick": "me", "cat": "cream", "trophy": 1000, "me": true}
	for i in 10:
		await get_tree().process_frame
	_shot("m_match_offline")
	get_tree().quit()


func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp_shots/coop"))
	get_viewport().get_texture().get_image().save_png("res://.tmp_shots/coop/%s.png" % name)
	print("shot ", name)
