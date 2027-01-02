extends Node
var fails := 0
func check(ok: bool, name_: String):
	print("PASS " if ok else "FAIL ",name_)
	if not ok: fails += 1

func _ready():
	await get_tree().process_frame
	Engine.set_meta("coop_setup",preload("res://mobile/coop/solo_rules.gd").setup())
	var game = load("res://mobile/coop/coop_main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var b = game.board
	var f = b.treats
	setup_board(b,f)
	var c := Vector2i(4,b.rows-4)
	b.me.position = Vector2(288,c.y*64-25)
	b.me.on_floor = true
	f.tick(b,0.35)
	check(f.stones.size()==4 and f.stones[c]>=0.35,"contact")
	b.me.on_floor=false
	f.tick(b,0.44)
	check(b.grid.has(c),"still solid at .79")
	f.tick(b,0.01)
	check(not b.grid.has(c) and f.stones.size()==3 and f.stones[c+Vector2i.RIGHT]<0,"single collapse at .8 after leaving")
	b.break_cell_in_rect(b._cell_rect(c+Vector2i.RIGHT).grow(-10))
	check(not b.grid.has(c+Vector2i.RIGHT) and f.stones.size()==2,"head bump")
	setup_board(b,f)
	f.stones.clear()
	b.me.on_floor=true
	b.best_height=46
	f.tick(b,0.01)
	check(f.stones.is_empty(),"too early")
	b.best_height=47
	f.tick(b,0.25)
	check(f.stones.size()==4,"first natural bridge")
	f.stones.clear()
	b.best_height=70
	f.tick(b,0.3)
	check(f.stones.is_empty(),"zone end")
	print("TEST COMPLETE ",fails)
	game.queue_free()
	await get_tree().process_frame
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit(fails)



func setup_board(b,f):
	b.piece_type = ""
	b.await_spawn = false
	b.ore.clear()
	b.cracked.clear()
	b.solo_t = 10000.0
	b.loose.clear()
	f.stones.clear()
	f.fish.clear()
	f.ice.clear()
	b.grid.clear()
	b.climb_height = 56
	b.best_height = 56
	if b.ascent_view != null:
		b.ascent_view.rise = 56
	EventBus.height_changed.emit(56)
	var y: int = b.rows-4
	for x in 10:
		for j in range(2 if x>=3 and x<=6 else 0,4):
			b.grid[Vector2i(x,y+j)] = "S" if x<7 else "L"
	for x in range(3,7):
		var c := Vector2i(x,y)
		b.grid[c] = "I"
		f.stones[c] = -1.0
	b.me.respawn(Vector2(96,y*64-25))
	b.weapon_cd = 0
