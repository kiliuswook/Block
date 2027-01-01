extends Node
## 모바일 가로 4인 오프라인 회귀. -- --mobile --play-pc-land
const Coop := preload("res://mobile/coop/coop_main.tscn")
const Rules := preload("res://mobile/coop/coop_rules.gd")

func _ready() -> void:
	Engine.set_meta("coop_setup", Rules.offline_setup(116))
	var game := Coop.instantiate()
	add_child(game)
	for i in 240:
		await get_tree().process_frame
	var board: Node = game.get_node("Board")
	var ok: bool = game._land() and board.rules_zoom == 0 and board.cats.size() == 4
	var local_count := 0
	for cat in board.cats:
		var outlined: bool = cat._rim_picture != null and cat._rim_picture.visible
		if cat.mine:
			local_count += 1
		ok = ok and cat._squeeze != null and cat.visual_width > 0 and cat.mine == outlined
		print("seat ", cat.seat, " width ", cat.visual_width, " local ", cat.mine, " outline ", outlined)
	ok = ok and local_count == 1
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://wide.png")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("Landscape motion ", "PASS" if ok else "FAIL")
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 0 if ok else 1)
