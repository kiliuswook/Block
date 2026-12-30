extends SubViewportContainer
## Standalone practice. Never start a match or attach its HUD / reward listeners.
class PracticeCat extends Player:
	var direction := 0
	var leap := false
	func _axis() -> float:
		return direction if direction else super._axis()
	func _just(action: String) -> bool:
		if action == "jump" and leap:
			return true
		return super._just(action)
	func _physics_process(dt: float) -> void:
		super(dt)
		leap = false

class PracticeBoard extends EscapeBoard:
	# Only practice waives recovery. Keep aim, valid targets and hook chains.
	func weapon_fire(side := 0) -> bool:
		var fired := super.weapon_fire(side)
		weapon_cd = 0.0
		return fired

	func _weapon_step(delta: float) -> void:
		super._weapon_step(delta)
		weapon_cd = 0.0  # An expired hook chain can also start a cooldown.

	func _add_score(_n: int) -> void:
		pass
	func _bank_ore(_c: Vector2i, _value: int) -> void:
		pass
	func _kill_player() -> void:
		playing = false
		player.die()
	func _process(dt: float) -> void:
		if not playing:
			return
		_update_shake(dt)
		_age_fx(dt)
		if hitstop > 0:
			hitstop -= dt
		else:
			run_time += dt
			_step_loose(dt)
			_plant_step(dt)
			_weapon_step(dt)
		queue_redraw()

var vp := SubViewport.new()
var board: PracticeBoard
var cat: PracticeCat
var retry := 0.0
var variant := false
var failed := 0.0

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.gui_disable_input = true
	vp.transparent_bg = true
	add_child(vp)

func stop() -> void:
	if board:
		vp.remove_child(board)
		board.queue_free()
		board = null
		cat = null
	hide()

func begin(id: String, lv: int) -> void:
	stop()
	show()
	retry = 0
	failed = 0
	board = PracticeBoard.new()
	cat = PracticeCat.new()
	cat.visual_width = EscapeBoard.CELL * Player.SqueezeMotion.WIDTH_CELLS
	cat.name = "Player"
	board.add_child(cat)
	vp.add_child(board)
	var b := board
	b.mode = b.Mode.CLASSIC
	b.simple = true
	b.no_float = true
	b.no_dash = true
	b.air_moves = true
	b.kind_hits = true
	b.no_spin = GameState.no_spin_rules
	b.weapons = true
	b.weapon_id = id
	b.held_weapon = id
	b.weapon_lv = lv
	b.weapon_cd = 0
	b.piece_type = ""
	b.await_spawn = true
	b.spawn_wait = 1e6
	b.set_process_unhandled_key_input(false)
	var fl := b.rows - 5
	for y in range(fl,b.rows):
		for x in range(9):
			if variant and x in [1,2,6] and y == fl:
				continue
			b.grid[Vector2i(x,y)] = "T" if (x+y)%2 else "L"
	match id:
		"claw","yarn":
			for y in range(fl-7,fl-3):
				for x in range(9):
					b.grid[Vector2i(x,y)] = "Z" if (x+y)%2 else "O"
		"hook":
			for x in range(6,10):
				b.grid[Vector2i(x,fl-4)] = "I"
		"gust":
			b.loose.append({"t":"O","r":0,"p":Vector2i(3,fl-9),"s":b.PieceState.FALLING,"ft":0.0,"lt":0.0,"o":-1,"f0":fl-9})
		"nade","paw","bomb","drill":
			var left := 6 if id=="nade" else (5 if id=="paw" else 4)
			for x in range(left,9):
				for y in range(fl-(2+x%3 if variant else 3),fl):
					b.grid[Vector2i(x,y)] = "J" if (x+y)%2 else "S"
	if variant:
		for x in range(3):
			b.grid[Vector2i(x,fl-4)] = "I"
	b.player.respawn(Vector2(3.5*b.CELL,(fl-0.5)*b.CELL-6))
	cat.facing = 1
	b.playing = true
	b.queue_redraw()

func fire() -> void:
	if board and not board.weapon_fire(int(signf(cat._axis()))) and board.weapon_ready():
		failed = 1.2

func _process(dt: float) -> void:
	if not board:
		return
	failed = maxf(0,failed-dt)
	if not board.playing:
		retry += dt
		if retry > 1:
			begin(board.weapon_id,board.weapon_lv)
		return
	var k := vp.size.x/float(board.COLS*board.CELL)
	board.scale = Vector2.ONE*k
	var rest := (board.rows-5)*board.CELL*k-vp.size.y*0.70
	var top := clampf(rest,cat.position.y*k-vp.size.y*0.87,cat.position.y*k-vp.size.y*0.19)
	board.base_pos = Vector2(0,-top)
	if board.shake_amt < 0.01:
		board.position = board.base_pos

