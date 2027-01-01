extends "res://mobile/ui/meadow_buttons.gd"
## Isolated practice floor. No match setup, scoring, wallet or network calls.
signal done
const Layout := preload("res://mobile/ui/play_layout.gd")
const Art := preload("res://mobile/coop/play_art.gd")
const Pad := preload("res://core/scripts/touch_pad.gd")
const World := preload("res://mobile/coop/worlds/ascent.gd")

class PracticeFloor extends "res://mobile/coop/coop_board.gd":
	func _process(dt: float) -> void:
		_age_fx(dt)

	func _draw() -> void:
		for i in COLS:
			_draw_bedrock(Vector2i(i,rows))
		for cell: Vector2i in grid:
			_draw_block(Vector2(cell)*CELL,Board.COLORS[grid[cell]],grid[cell])

class PracticeCat extends Player:
	var axis := 0.0
	var jump := false
	var tap := false
	func _axis() -> float:
		return axis
	func _pressed(action: String) -> bool:
		return action=="jump" and jump
	func _just(action: String) -> bool:
		return action=="jump" and tap
	func _physics_process(dt: float) -> void:
		super(dt)
		tap = false

var floor_node := PracticeFloor.new()
var actor := PracticeCat.new()
var sky := World.new()
var deck := Control.new()
var pads := []
var values := []
var selected := 2
var skill := false
var playing := false
var grab := Vector2.ZERO
var dragging := -1
var saved := false
var _finished := false
var _place_age := 1.0
var _blocked := false
var _check: Control
var fingers := {}
var k := 1.0
var bottom := Vector2.ZERO
var top := 0.0
var alert := 0.0
var caption: Control
var minus: Button
var plus: Button
var info := ""
var time := 0.0


func _ready() -> void:
	super()
	show()
	values = Layout.read(GameState.touch_layout)
	skill = GameState.equipped_weapon()!=""
	# Use the same shader and tiles but keep the entire simulation local.
	add_child(sky)
	sky.show_behind_parent = false
	sky.sync_height()
	actor.name = "Player"
	actor.visual_width = EscapeBoard.CELL*Player.SqueezeMotion.WIDTH_CELLS
	floor_node.add_child(actor)
	floor_node.no_spin = true
	floor_node.no_dash = true
	floor_node.air_moves = true
	floor_node.simple = true
	floor_node.lava_y = 99999
	floor_node.solo = true
	for coord in [Vector2i(2,19),Vector2i(2,18),Vector2i(2,17),Vector2i(1,18)]:
		floor_node.grid[coord] = "T"
	add_child(floor_node)
	actor.respawn(Vector2(320,20*64-25))
	actor.on_floor = true
	deck.mouse_filter = MOUSE_FILTER_IGNORE
	deck.draw.connect(_hud)
	add_child(deck)
	for i in 3:
		var pad = Pad.new() if i==0 else TouchButton.new()
		pad.name = Layout.KEYS[i]
		pad.play_painter = Art.paint
		if i==1:
			var weapon := GameState.equipped_weapon()
			pad.art = "wpn_%s.png"%(weapon if weapon!="" else "claw")
		add_child(pad)
		pad.set_process_input(false)
		pads.append(pad)
	move_child(dialog,-1)
	_build()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("321e30"))

func _fit() -> void:
	if pads.size()!=3: return
	var safe := ScreenFit.safe(self)
	k = minf(size.x/390.0,(size.y-safe.x-safe.y)/690.0)
	top = safe.x+64*k
	bottom = Vector2(size.x/2,size.y-safe.y)
	panel.scale = Vector2.ONE*k
	panel.position = Vector2(bottom.x-177*k,top+16*k)
	sky.size = size
	deck.position = Vector2(bottom.x-195*k,top-64*k)
	deck.scale = Vector2.ONE*k
	deck.size = size/k
	_position()

func _position() -> void:
	var base := bottom.y-Layout.height(values)*k
	var cell := minf((base-top)/18.0,(size.x-2*EscapeBoard.FRAME_OUT)/10)
	floor_node.scale = Vector2.ONE*cell/64
	floor_node.position = Vector2(bottom.x-cell*5,base-cell*22)
	sky.paint.set_shader_parameter("band",Vector2(top/size.y,base/size.y))
	sky.paint.set_shader_parameter("margin",(size.x-10*cell)/(2*size.x))
	for i in 3:
		var r := Layout.rect(values,i,bottom,k)
		pads[i].position = r.position
		pads[i].size = r.size
		pads[i].visible = i!=1 or skill
		pads[i].queue_redraw()
	deck.queue_redraw()
	if is_instance_valid(caption):
		caption.queue_redraw()
		minus.disabled = values[selected][2]<=0.7
		plus.disabled = values[selected][2]>=1.4

func _hud() -> void:
	var base := bottom.y-Layout.height(values)*k
	var anchor := -deck.position/k
	var y := (base-deck.position.y)/k
	deck.draw_rect(Rect2(anchor.x,y,deck.size.x,deck.size.y+anchor.y-y),Color("e5effc"))
	deck.draw_line(Vector2(anchor.x,y),Vector2(anchor.x+deck.size.x,y),Color("375577"),1)
	deck.draw_rect(Rect2(anchor,Vector2(deck.size.x,top/k)),Color("f4f7ff"))
	_txt(deck,_ko("조작 연습","Practice"),12,32,101,21,INK,true)
	_txt(deck,_ko("기록과 행동력에 영향이 없어요","No score or energy cost"),115,32,236,16,MUTED,true)
	if playing:
		_box(deck,Rect2(16,80,178,42),Color("091445eb"),14)
		_txt(deck,info,20,101,170,16,WHITE,true)
	else:
		var r := Rect2((pads[selected].position-Vector2(bottom.x-195*k,top-64*k))/k,pads[selected].size/k)
		var edge := Color("ff4834") if alert>0 else Color("00adcf")
		if dragging!=-1 and not M.Motion._skip():
			_box(deck,r.grow(7),edge,24 if selected!=1 else 44)
		_box(deck,r.grow(5),edge,22 if selected!=1 else 42)
		_box(deck,r.grow(2),WHITE,19 if selected!=1 else 39)
		if alert>0:
			var warning := Rect2(28,r.position.y-72,334,40)
			_box(deck,warning,GOLD,14,2)
			if _place_age<0.36:
				_box(deck,warning.grow(2),Color("ff493b",sin(PI*_place_age/0.36)),16)
				_box(deck,warning.grow(-2),GOLD,12)
			_txt(deck,info,34,r.position.y-52,322,15,DANGER,true)
	deck.draw_set_transform(Vector2.ZERO)

func _build() -> void:
	_clear_feedback()
	for child in panel.get_children(): child.queue_free()
	caption = null
	if playing:
		_key(Rect2(191,0,165,44),_ko("편집으로 돌아가기","Back to editing"),close,WHITE,16)
		_position()
		return
	_sheet(tr("TL_TITLE"),228)
	_plate(Rect2(17,57,320,24),func(c):
		_txt(c,_ko("아래 버튼을 끌어 옮기고 크기를 조절하세요.","Drag to move. Select to resize."),0,11,320,15,MUTED,true))
	caption = _plate(Rect2(17,87,320,61),func(c):
		_box(c,Rect2(0,0,320,61),ICE,15)
		_gamepad(c,Vector2(26,31))
		var label: String = [_ko("좌우 이동",tr("TL_MOVE")),tr("TOUCH_SKILL"),tr("TOUCH_JUMP")][selected]
		_txt(c,label,48,31,90,18)
		_txt(c,"%d%%"%roundi(values[selected][2]*100),182,31,63,19,INK,true))
	minus = _key(Rect2(150,96,45,43),"−",_scale_by.bind(-0.1),CYAN,23)
	plus = _key(Rect2(264,96,45,43),"+",_scale_by.bind(0.1),CYAN,23)
	_key(Rect2(17,160,101,46),tr("TL_RESET"),_restore)
	_key(Rect2(126,160,101,46),tr("TL_CANCEL"),close)
	_key(Rect2(235,160,101,46),tr("TL_SAVE"),_save,SUN)
	var y := minf(346,(bottom.y-top)/k-336)
	_key(Rect2(18,y,137,44),"",_toggle,SUN if skill else WHITE,16,13,func(c,cy):
		_picture(c,"wpn_claw.png",Rect2(14,cy-11,22,22))
		_txt(c,_ko("스킬 숨기기","Hide skill") if skill else _ko("스킬 표시","Show skill"),39,cy,90,15,INK,true))
	_key(Rect2(163,y,137,44),"",_test,CYAN,16,13,func(c,cy):
		_gamepad(c,Vector2(22,cy))
		_txt(c,_ko("배치 미리보기","Try controls"),38,cy,94,16,INK,true))
	_position()

func _test() -> void:
	alert = 0
	playing = true
	dragging = -1
	floor_node.playing = true
	info = _ko("이동과 점프를 해보세요","Try moving and jumping")
	_build()

func _toggle() -> void:
	skill = not skill
	selected = 1 if skill else 2
	_build()

func _clear_feedback() -> void:
	_place_age = 1.0
	if is_instance_valid(_check):
		_check.hide()
		_check.queue_free()
		_check = null

func _placed() -> void:
	deck.queue_redraw()
	if _blocked: return
	_clear_feedback()
	if M.Motion._skip() or playing: return
	var r: Rect2 = pads[selected].get_rect()
	var at := (r.position-panel.position)/k+Vector2(r.size.x/k-8,5)
	_check = _flash_check(at,0.36)

func _restore() -> void:
	values = Layout.DEFAULTS.duplicate(true)
	alert = 0
	_blocked = false
	_position()
	_placed()

func _save() -> void:
	if _finished or playing: return
	_finished = true
	GameState.touch_layout = Layout.encode(values)
	GameState.save_game()
	saved = true
	done.emit()

func _gui_input(_event: InputEvent) -> void:
	pass

func close() -> void:
	if _finished: return
	if playing:
		playing = false
		floor_node.playing = false
		_release_all()
		actor.respawn(Vector2(320,20*64-25))
		actor.on_floor = true
		_build()
	else:
		_finished = true
		done.emit()

func _scale_by(delta: float) -> void:
	var a := values.duplicate(true)
	a[selected][2] = clampf(snappedf(a[selected][2]+delta,0.1),0.7,1.4)
	_try(a)
	_placed()

func _try(a: Array) -> void:
	Layout.fit(a)
	if is_instance_valid(_check): _clear_feedback()
	_blocked = not Layout.valid(a)
	if not _blocked:
		values = a
		alert = 0
	else:
		if alert<=0 and not M.Motion._skip(): _place_age = 0
		alert = 1.1
		info = tr("TL_OVERLAP")
		if not skill and selected!=1 and not Layout.rect(a,0,Vector2.ZERO,1).grow(3).intersects(Layout.rect(a,2,Vector2.ZERO,1)):
			skill = true
			info = _ko("스킬과 겹쳐요. 버튼을 옮기거나 줄여 주세요.","Skill overlaps. Move or resize a button.")
			_build()
	_position()

func _process(dt: float) -> void:
	time += dt
	sky.paint.set_shader_parameter("elapsed",time)
	if _place_age<0.36:
		_place_age += dt
		deck.queue_redraw()
	if alert>0:
		alert -= dt
		if alert<=0: deck.queue_redraw()

func _release_all() -> void:
	fingers.clear()
	dragging = -1
	deck.queue_redraw()
	actor.axis = 0
	actor.jump = false
	actor.tap = false
	if pads.size()==3:
		pads[0].forced_dir = 0
		for i in [1,2]:
			pads[i].touch_index = -1
			pads[i].queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(actor):
		_release_all()

func _input(e: InputEvent) -> void:
	if not visible or pads.size()!=3: return
	var idx := -2
	var press := false
	var release := false
	if e is InputEventScreenTouch:
		idx = e.index
		press = e.pressed
		release = not press
	elif e is InputEventScreenDrag:
		idx = e.index
	elif e is InputEventMouse and e.device!=InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouseButton:
			if e.button_index!=MOUSE_BUTTON_LEFT: return
			press = e.pressed
			release = not press
	else: return
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse()*e.position
	if playing:
		_practice(idx,p,press,release)
	elif press and dragging==-1:
		for i in 3:
			if pads[i].visible and pads[i].get_rect().has_point(p):
				_clear_feedback()
				_blocked = false
				selected = i
				dragging = idx
				grab = p-pads[i].get_rect().get_center()
				alert = 0
				_position()
				break
	elif idx==dragging:
		if release:
			dragging = -1
			_placed()
		else:
			var pos := (p-grab-bottom)/k
			var a := values.duplicate(true)
			a[selected][0] = pos.x+195
			a[selected][1] = -pos.y
			_try(a)

func _practice(idx: int,p: Vector2,press: bool,release: bool) -> void:
	if press:
		for i in 3:
			if pads[i].visible and pads[i].get_rect().has_point(p):
				fingers[idx] = i
				if i==2:
					actor.tap = true
					info = tr("TOUCH_JUMP")
				elif i==1:
					info = _ko("스킬 버튼 입력","Skill input")
					Sfx.play("click")
				break
	if not fingers.has(idx): return
	var key: int = fingers[idx]
	if release: fingers.erase(idx)
	if key==0:
		actor.axis = 0 if release else (-1 if p.x<pads[0].get_rect().get_center().x else 1)
		pads[0].forced_dir = int(actor.axis)
		if not release: info = _ko("왼쪽 이동","Move left") if actor.axis<0 else _ko("오른쪽 이동","Move right")
	else:
		pads[key].touch_index = -1 if release else idx
		actor.jump = fingers.values().has(2)
	pads[key].queue_redraw()
	deck.queue_redraw()

