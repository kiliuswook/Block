extends Node2D
## Local, board-space feedback only. No timers or random draws in simulation.
const INK = Color("152145")
const SUN = Color("ffda42")
const ICE = Color("8bfff0")
var board
var events: Dictionary = {}
var grounded := false
var last_feet := Vector2.ZERO
var seen := false
var pressed := false
var direction := 1.0

func _ready() -> void:
	board = get_parent()
	z_index = 4
	board.cat_down.connect(_down)
	board.cat_up.connect(_up)

func _emit(kind: String, at: Vector2, duration: float) -> void:
	events[kind] = {"at":at, "age":0.0, "duration":duration}
	queue_redraw()

func _down(seat: int) -> void:
	if not is_instance_valid(board.me) or board.me.seat != seat: return
	seen = false
	pressed = false
	events.clear()
	queue_redraw()
	var why: String = board.down_why.get(seat,"")
	if why == "wipe": return
	var at: Vector2 = board.me.position
	if why == "spike":
		var nearest := 96.0
		var cell := Vector2i((at / board.CELL).floor())
		for x in range(-1,2):
			for y in range(-1,2):
				var c := cell + Vector2i(x,y)
				if board.grid.get(c,"") != board.SPIKE_CELL: continue
				var center: Vector2 = board._cell_rect(c).get_center()
				if center.distance_to(board.me.position) < nearest:
					at = center
					nearest = center.distance_to(board.me.position)
	elif why == "lava":
		at.y = clampf(board.lava_y,at.y,at.y+32)
	_emit("hit",at,0.45)

func _up(seat: int) -> void:
	if board.solo and is_instance_valid(board.me) and board.me.seat == seat:
		_emit("revive",board.me.position+Vector2(0,22),0.85)

func resume() -> void:
	if is_instance_valid(board.me) and board.me.alive and board.playing:
		_emit("resume",board.me.position,0.43)

func _process(dt: float) -> void:
	if not is_instance_valid(board.me) or (board.playing and board.is_paused): return
	if not events.is_empty():
		for key in events.keys():
			var e: Dictionary = events[key]
			e.age += dt
			if e.age >= e.duration: events.erase(key)
		queue_redraw()
	var cat = board.me
	if not cat.alive or not board.playing:
		seen = false
		return
	var feet := Vector2(cat.position.x,cat.rect().end.y)
	if seen and grounded != cat.on_floor:
		if cat.on_floor:
			_emit("land",feet,0.32)
		elif cat.velocity.y < -100:
			var gap: float = board.lava_y-last_feet.y
			_emit("risk" if gap >= 0 and gap < board.CELL*0.6 else "jump",last_feet,0.32)
	var sq = cat.get("_squeeze")
	var tight: bool = sq != null and sq.weight > 0.02 and sq.rebound <= 0.0
	if tight and not pressed:
		_emit("press",feet,0.19)
		Sfx.play_local("jelly_press")
	if absf(cat.velocity.x)>1: direction = signf(cat.velocity.x)
	if pressed and not tight and sq != null and sq.rebound > 0:
		events.erase("press")
		_emit("escape",feet,0.28)
		Sfx.play_local("jelly_escape")
		GameState.haptic(0.3, 0.018, 18)
		events.escape.side = direction
	pressed = tight
	seen = true
	grounded = cat.on_floor
	last_feet = feet

func _spot(p: Vector2,r: float,col: Color,a: float) -> void:
	draw_circle(p,r,Color(INK,a),true,-1,true)
	draw_circle(p,r*.76,Color(col,a),true,-1,true)
	draw_circle(p-Vector2.ONE*r*.24,r*.23,Color(Color.WHITE,a),true,-1,true)

func _dash(p: Vector2,q: Vector2,col: Color,a: float,width := 3.0) -> void:
	draw_line(p,q,Color(INK,a),width+3,true)
	draw_line(p,q,Color(col,a),width,true)

func _ripple(at: Vector2,t: float,col: Color,ratio: float) -> void:
	var r := 25.+48.*(1.-(1.-t)*(1.-t))
	draw_set_transform(at,0.,Vector2(1,ratio))
	draw_arc(Vector2.ZERO,r,0,TAU,48,Color(col,1.-t),5.*(1.-t)+.2,true)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not is_instance_valid(board.me): return
	var pos: Vector2 = board.me.position
	for key in events:
		var e: Dictionary = events[key]
		var at: Vector2 = e.at
		var t: float = e.age/e.duration
		var k := t*(2.-t)
		match key:
			"jump","land":
				_ripple(at,t,Color("fff6d8"),.16)
				for side in [-1,1]:
					var q := at+Vector2(side*(18.+k*39.),-sin(t*PI)*12.-3.)
					_dash(q,q+Vector2(side*12,-3),Color("fff6d8"),1.-t)
			"risk":
				for side in [-1,1]:
					for j in 3:
						var v := Vector2(side*(18.+k*(18.+j*12.)),-5.-(16.+j*6.)*sin(t*PI)*1.3)
						_spot(at+v,(10.-j*2.)*(1.-t)+.25,SUN,1.-t*t)
				for i in 4:
					_spot(at+Vector2((i-1.5)*20,10-46*sin(t*PI+i*.08)),5*(1.-t)+.1,SUN,1.-t)
			"press":
				for side in [-1,1]:
					var q := pos+Vector2(side*(31.+4*t),-8.)
					_dash(q,q+Vector2(side*11,-8.),Color.WHITE,1.)
					_dash(q+Vector2(0,9),q+Vector2(side*13,12),SUN,1.)
			"escape":
				for j in 3:
					_spot(pos+Vector2(-e.side*(28+j*14*t),14-j*6-16*t),7*(1.-t)+2,Color("fff6de"),1.-t)
			"hit":
				for i in 5:
					var v := Vector2.UP.rotated((i-2)*.69)
					var q := at+v*(35+26*k)
					_dash(q,q+v*15,Color("ffb493"),1.-t,5.)
			"revive": _ripple(at,t,ICE,.24)
			"resume": _ripple(pos+Vector2(0,26),t,ICE,.2)
