extends Node
var fails := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		fails += 1

func _ready() -> void:
	await get_tree().process_frame
	for solo in [true,false]:
		for side in [-1,1]:
			await run_case(solo,side)
	print("ALL TESTS PASSED" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(int(fails > 0))

func run_case(solo: bool, side: int) -> void:
	var setup = preload("res://mobile/coop/solo_rules.gd").setup() if solo else preload("res://mobile/coop/coop_rules.gd").offline_setup(773)
	Engine.set_meta("coop_setup",setup)
	var game = load("res://mobile/coop/coop_main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var b = game.board
	var cat = b.me
	b.playing = true
	b.is_paused = false
	b.piece_type = ""
	b.loose.clear()
	b.grid.clear()
	cat.invuln = 0
	cat.shield = 0
	cat.ai = true
	cat._ax = side
	for y in range(2,9):
		b.grid[Vector2i(4+side,y)] = "I"
	cat.position = Vector2(288+7*side,320)
	cat.on_floor = false
	cat.wall_dir = side
	cat._air_move_jump()
	cat.wall_dir = 0
	cat._air_move_jump()
	check(cat.dj_ring > 0 and cat.last_wall_side == side, "kick and double jump")
	cat.velocity.y = 240
	cat._handle_input(1.0/60)
	check(cat.cling_side == side and cat.velocity.y > 0, "slide without extra hold")
	var snapshot = cat.net_state()
	if not solo:
		var other = b.cats[1] if b.cats[0] == cat else b.cats[0]
		other.net_apply(snapshot)
		check(other.cling_side == side and other.cling_t >= cat.CLING_HOLD, "remote slide")
	var left = cat.air_jumps_left
	cat._air_move_jump()
	check(cat.air_jumps_left <= left and cat.knockback_timer == 0, "no repeat kick")
	cat._ax = 0
	cat._handle_input(1.0/60)
	check(cat.cling_side == 0, "release")
	cat._ax = -side
	b.grid[Vector2i(4-side,5)] = "I"
	cat.position = Vector2(288-7*side,352)
	cat.velocity.y = 180
	cat._handle_input(1.0/60)
	check(cat.cling_side == -side and cat.velocity.y == 0, "fresh wall hold")
	for i in 40:
		cat._handle_input(1.0/60)
	check(cat.velocity.y == cat.CLING_SLIDE, "fresh hold expires")
	cat.ai = false
	b.grid.clear()
	for x in [3,5]:
		b.grid[Vector2i(x,6)] = "I"
	b.grid[Vector2i(4,7)] = "I"
	cat.position = Vector2(288+11*side,358)
	cat.velocity = Vector2(side*220,-400)
	check(not b.rect_hits_solid(cat.rect()), "clear before descent")
	b._resolve_overlap_cells([Vector2i(4,5)])
	check(cat.alive and cat.rect().position.y >= 384 and not b.rect_blocked_for_player(cat.rect()), "fit free slot")
	if cat.alive:
		cat.position = Vector2(288,358)
		b.grid[Vector2i(4,6)] = "I"
		b._resolve_overlap_cells([Vector2i(4,5)])
		check(not cat.alive, "sealed slot still crushes")
	game.queue_free()
	await get_tree().process_frame
