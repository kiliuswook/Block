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
	b.piece_type = ""
	b.loose.clear()
	b.grid.clear()
	b.ore.clear()
	b.weapon_id = "claw"
	b.solo_t = 12
	b.lava_y = (b.rows+3)*64
	b.me.respawn(Vector2(40,(b.rows-1)*64-25))
	f.fish = [Vector2i(2,b.rows-1),Vector2i(4,b.rows-1)]
	f.left = 6.0
	for i in 5:
		b.grid[Vector2i(i,b.rows-1)] = "S"
	for i in 4:
		var cell := Vector2i(5+i,b.rows-3)
		b.grid[cell] = "I"
		f.ice[cell] = i
	var p := Vector2i(6,b.rows-3)
	check(f.ice.size()==4,"whole piece coated")
	b.weapon_cd = 6.0
	b.me.position = Vector2(160,(b.rows-1)*64-25)
	f.tick(b,0.01)
	check(b.weapon_cd==5 and f.fish.size()==1,"first fish")
	b.weapon_cd=0.4
	b.me.position.x=288
	f.tick(b,0.01)
	check(b.weapon_cd==0 and f.fish.size()==0,"ready")
	b.me.position=Vector2(352,p.y*64-25)
	b.me.on_floor=true
	b.me.velocity.x=330.0
	var dist=0.0
	for i in 90:
		b.me.velocity.x=f.slip(b,b.me,0.0,1.0/60,330.0)
		dist+=b.me.velocity.x/60
		b.me.position.x+=b.me.velocity.x/60
	print("Slide ",dist/64)
	check(dist>208 and dist<220,"ice distance")
	b.me.position=Vector2(32,(b.rows-1)*64-25)
	b.break_cell_in_rect(b._cell_rect(p),true)
	check(f.ice.size()==3 and b.grid.has(p) and not f.ice.has(p),"first bump")
	b.break_cell_in_rect(b._cell_rect(p),true)
	check(f.ice.size()==3 and not b.grid.has(p),"second bump")
	b.grid.clear()
	f.ice.clear()
	b.best_height=20
	b.solo_t=12
	b.next_type="O"
	b.next_rot=0
	b.next_spike=false
	f.try_next(b)
	check(f.upcoming.size()==4,"NEXT ice")
	b._spawn_piece()
	check(f.active.size()==4,"active ice")
	b._detach_piece()
	check(b.loose.size()==1 and b.loose[0].get("coat",[]).size()==4,"falling ice")
	b.loose.clear()
	f.used=0
	f.rest=0
	b.best_height=10
	b.weapon_cd=6
	b.piece_type=""
	for i in range(5): b.grid[Vector2i(i,b.rows-1)]="S"
	b.me.on_floor=true
	f.tick(b,0.01)
	check(f.fish.size()==2,"10 floor pair")
	f.fish.clear()
	f.rest=0
	b.best_height=30
	b.next_type="O"
	b.next_rot=0
	f.try_next(b)
	check(f.upcoming.is_empty(),"30 floor fish priority")
	b.weapon_cd=0
	f.try_next(b)
	check(f.upcoming.size()==4,"30 floor fallback")
	b.grid.clear()
	f.ice.clear()
	for x in range(10):
		b.grid[Vector2i(x,b.rows-2)]="J"
	for x in range(2):
		b.grid[Vector2i(x,b.rows-1)]="O"
		for y in [b.rows-2,b.rows-1]:
			f.ice[Vector2i(x,y)]=x
	b._clear_lines()
	check(f.ice.size()==2 and f.ice.has(Vector2i(1,b.rows-1)),"coating survives row clear")
	b.grid.clear()
	f.ice.clear()
	b.grid[Vector2i(5,b.rows-4)]="T"
	f.ice[Vector2i(5,b.rows-4)]=3
	b._settle_grid()
	check(f.ice.has(Vector2i(5,b.rows-4)), 'pinned ice')
	b.pin_landed=false
	b._settle_grid()
	check(f.ice.get(Vector2i(5,b.rows-1),-1)==3,"ice follows falling stack")
	b.me.position=Vector2(5.5*64,(b.rows-1)*64-25)
	b.me.on_floor=true
	b.me.velocity.x=330.0
	dist=0.0
	for i in range(20):
		b.me.velocity.x=f.slip(b,b.me,-330,1.0/60,330)
		if b.me.velocity.x<=0: break
		dist+=b.me.velocity.x/60
	check(dist<39 and dist>32,"reverse brake")
	print("TEST COMPLETE ",fails)
	game.queue_free()
	await get_tree().process_frame
	for player in Sfx.get_children():
		if player is AudioStreamPlayer:
			player.stop()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit(fails)
