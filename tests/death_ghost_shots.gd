extends Node
## 쓰러짐 유령 연출 확인·캡처 (docs/systems/cat_motion.md 7절) — 싱글 무한·서바이벌(4마리)·대전 판에서 냥이를 쓰러뜨린다.
## 실행: godot --path . res://tests/death_ghost_shots.tscn -- --mobile → .tmp_shots/death_ghost/<판>_<ms>.png

const SoloRules := preload("res://mobile/coop/solo_rules.gd")
const DeathGhost := preload("res://core/scripts/death_ghost.gd")
const OUT := "res://.tmp_shots/death_ghost"

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	await _run("solo", SoloRules.setup())
	await _run("coop", {})
	await _run("battle", {}, "res://mobile/battle/battle_main.tscn")
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED %d" % _fails)
	get_tree().quit(_fails)


func _run(nm: String, setup: Dictionary, scene := "res://mobile/coop/coop_main.tscn") -> void:
	if setup.is_empty():
		Engine.remove_meta("coop_setup")
	else:
		Engine.set_meta("coop_setup", setup)
	var inst: Node = (load(scene) as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	for i in 900:
		await get_tree().process_frame
		if b.playing and not b.is_paused and b.run_time > 3.0:
			break
	_check(b.playing, nm + ": 판이 돈다")
	var me: Player = b.player if nm == "battle" else b.me
	var at: Vector2 = me.position
	if nm == "battle":
		b._kill_player()
	else:
		me.set("invuln", 0.0)
		b.hazard_kill(me, "bolt")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not me.alive and _ghosts(b).size() == 1, nm + ": 쓰러지면 유령 하나")
	if _ghosts(b).size() == 1:
		_check(_ghosts(b)[0].position.distance_to(at) < 60.0, nm + ": 쓰러진 자리에서")
	var t0 := Time.get_ticks_msec()
	for ms: int in [60, 300, 600, 850, 1150]:
		while Time.get_ticks_msec() - t0 < ms:
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%04d.png" % [OUT, nm, ms])
	while Time.get_ticks_msec() - t0 < 1700:
		await get_tree().process_frame
	_check(_ghosts(b).is_empty(), nm + ": 1.4초 뒤 사라진다")
	if nm == "solo":
		_check(b.solo_revive(), nm + ": 되살아난다")
		await get_tree().process_frame
		await get_tree().process_frame
		_check(me.alive and _ghosts(b).is_empty(), nm + ": 되살아나면 유령 없음")
	inst.queue_free()
	await get_tree().process_frame


func _ghosts(b: Node) -> Array:
	return b.get_children().filter(func(n: Node) -> bool:
		return n.get_script() == DeathGhost and not n.is_queued_for_deletion())
