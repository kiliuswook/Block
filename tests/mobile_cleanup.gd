extends RefCounted

# Accelerated scenes can exit before the audio thread processes the last stop.
static func finish(tree: SceneTree, code: int) -> void:
	await tree.process_frame
	Sfx.stop_bgm()
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	var until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < until:
		await tree.process_frame
	tree.quit(code)
