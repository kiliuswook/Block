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
	var c: Vector2i=f.cap
	check(b.best_height==22 and c.x==4,"demo")
	f.cap_tick(b,0.5)
	b.me.position=Vector2(288,c.y*64-75)
	b.me.velocity.y=300
	f.cap_move(b,b.me,c.y*64-58,0.016)
	check(f.cap_press==0,"warning is passive")
	f.cap_tick(b,0.36)
	b.me.velocity.y=-100
	f.cap_move(b,b.me,c.y*64-58,0.016)
	check(f.cap_press==0,"ignore rising")
	b.me.velocity.y=250
	b.me.air_jumps_left=0
	b.me.on_floor=false
	for i in 8:
		f.cap_move(b,b.me,c.y*64-58,1.0/60)
	check(f.cap.x<0 and b.me.velocity.y < -1000 and b.me.air_jumps_left==2 and b.grid.has(c),"bounce and retain floor")
	b.me.wall_dir=0
	for j in 3:
		b.me.velocity.y=-1
		b.me._air_move_jump()
		check(b.me.air_jumps_left==maxi(0,1-j) and (b.me.velocity.y< -10)==(j<2),"air jump "+str(j+1))
	setup_board(b,f)
	var pos := c+Vector2i(-1,-8)
	b.loose.append({"t":"O","r":0,"p":pos,"s":b.PieceState.FALLING,"ft":0.0,"lt":0.0,"o":-1,"f0":pos.y,"k":false})
	f.cap_tick(b,1.5)
	for i in 60:
		b._step_loose(0.1)
		f.cap_tick(b,0.1)
	check(f.cap.x<0 and not f.cap_jump and b.grid.has(c+Vector2i.UP),"falling O pops and locks")
	setup_board(b,f)
	b.break_cell_in_rect(b._cell_rect(c).grow(-8),true)
	f.cap_tick(b,0.02)
	check(f.cap.x<0 and not f.cap_jump,"remove support")
	setup_board(b,f)
	f.cap=Vector2i(-1,-1)
	f.cap_scan=0
	f.cap_next=17
	b.me.on_floor=true
	b.best_height=16
	f.find_cap(b)
	check(f.cap.x<0,"floor 16")
	b.best_height=17
	f.find_cap(b)
	check(f.cap.x>=0 and f.cap_next>=22 and f.cap_next<=24,"natural 17 floor spawn")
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
	b.climb_height = 22
	b.best_height = 22
	if b.ascent_view != null:
		b.ascent_view.rise = 22
	EventBus.height_changed.emit(22)
	var y: int = b.rows-3
	for x in 10:
		var top := y-2 if x<3 else (y-5 if x>=8 else y)
		for j in range(top,b.rows):
			if x==7 and j<y+2:
				continue
			b.grid[Vector2i(x,j)] = ["S","T","Z","L","L","I","J","O","T","S"][x]
	b.me.respawn(Vector2(2.5*64,(y-2)*64-25))
	b.weapon_cd = 0
	f.cap_burst = 1
	f.cap_jump = false
	f.plant(b,Vector2i(4,y))
