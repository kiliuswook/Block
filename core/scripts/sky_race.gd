extends Node2D
## Sky Race. The course and effects use a 400 x 800 reference canvas.
const Data := preload("res://core/scripts/sky_data.gd")
const Motion := preload("res://core/scripts/sky_cat.gd")
const Kit := preload("res://core/scripts/ui_kit.gd")
const LogoArt := preload("res://core/scripts/sky_logo.gd")
const Paw := preload("res://shared/sky_race/paw.svg")
const Print := preload("res://shared/sky_race/print.svg")
const Course := Data.COURSE
const T := Data.TITLE
const CELL := 400.0/12.0
const BEAT := 0.82
const IDS := [2,1,3,6]
var t := 0.0
var phase := 0.0
var transition := -1.0
var loading_path := ""
var load_time := 0.0
## Loading loop (web scene 'load'): seconds held after the cover closed, and the knead
## phase (advance29). min_hold keeps the loop up for tests and captures only.
var hold_time := 0.0
var paw_phase := 1.04
var min_hold := 0.0
## -1 = sky_data.TITLE.cover 그대로, 0 = 끔, 1 = 켬 (확인 캡처에서 ON/OFF 비교용).
var cover := -1
var _leaving := false
var paused := false
var _actors: Array[Runner] = []
var _sprites: Array[Sprite2D] = []
var _overlay: Node2D
var _wipe: Node2D
var _sky: GradientTexture2D
var _shade: GradientTexture2D
var _blocks := {}
var _print_layer: CanvasLayer
var _callback: Callable
var base := Transform2D.IDENTITY
## E-09 로고와 흐린 그림자 — 201 title.logoWidth·chosen 으로 만든다(sky_logo.gd).
var _logo: Texture2D
var _logo_shadow: Texture2D
var width := 400.0
var origin := 0.0
var tick := 0.0

class Runner extends Node2D:
	var pose := Motion.new()
	var id: int
	var squash := 0.0
	func _draw() -> void:
		pose.paint(self,Transform2D(0,Vector2(1/(1+0.15*squash),1),0,Vector2(185,315)),194,id,0,{})

func gradient(colors: Array) -> GradientTexture2D:
	var tex := GradientTexture2D.new()
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray(colors)
	var stops := PackedFloat32Array()
	for i in colors.size():
		stops.append(float(i)/(colors.size()-1))
	tex.gradient.offsets = stops
	tex.width = 2
	tex.height = 800
	tex.fill_to = Vector2.DOWN
	return tex

func _ready() -> void:
	if not loading_path.is_empty():
		transition = 0
		_print_layer = CanvasLayer.new()
		_print_layer.layer = 100
		add_child(_print_layer)
		_wipe = Node2D.new()
		_print_layer.add_child(_wipe)
		_wipe.draw.connect(draw_transition)
		ResourceLoader.load_threaded_request(loading_path)
		return
	_sky = gradient([Color(T.sky[0]),Color(T.sky[1]),Color(T.sky[2]),Color(T.sky[3])])
	_shade = gradient([Color("02183900"),Color("031a51cc"),Color("031542")])
	for k: String in Data.INK:
		var color := Color(Data.INK[k])
		var styles: Array = []
		for pair in [[Color("080f41"),26],[color.darkened(0.34),20],[color,20],[Color("ffffff8c"),5]]:
			var box := StyleBoxFlat.new()
			box.bg_color = pair[0]
			box.set_corner_radius_all(pair[1])
			styles.append(box)
		_blocks[k] = styles
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shared/sky_race/outline.gdshader")
	for id: int in IDS:
		var vp := SubViewport.new()
		vp.size = Vector2i(370,370)
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var actor := Runner.new()
		actor.id = id
		vp.add_child(actor)
		_actors.append(actor)
		var picture := Sprite2D.new()
		picture.texture = vp.get_texture()
		picture.material = mat
		picture.offset = Vector2(0,-130)
		add_child(picture)
		_sprites.append(picture)
	_overlay = Node2D.new()
	add_child(_overlay)
	_overlay.draw.connect(foreground)
	_print_layer = CanvasLayer.new()
	_print_layer.layer = 100
	add_child(_print_layer)
	_wipe = Node2D.new()
	_print_layer.add_child(_wipe)
	_wipe.draw.connect(draw_transition)
	set_time(0)

## Leaving mid-load (app quit, title freed): finish the threaded load first so the loader is
## not torn down halfway through parsing the scene (that printed "Parse Error" at exit).
func _exit_tree() -> void:
	if not loading_path.is_empty() and not _leaving \
			and ResourceLoader.load_threaded_get_status(loading_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(loading_path)

func dismiss(callback: Callable) -> void:
	if transition>=0:
		return
	_callback = callback
	transition = 0

func _input(event: InputEvent) -> void:
	if transition>=0 and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if paused:
		return
	if not loading_path.is_empty():
		var screen := get_viewport_rect().size
		var k := minf(screen.x/400,screen.y/800)
		width = screen.x/k
		base = Transform2D(0,Vector2.ONE*k,0,(screen-Vector2(400,800)*k)/2)
		load_time += delta
		if _leaving:
			# Web menuIn after a load: the cover lifts off the new scene, feet leave upward.
			transition += delta
			paw_phase = advance(paw_phase,delta)
			if transition>=1.0:
				queue_free()
				return
		elif transition<0.5:
			var entry := minf(delta,(0.5-transition)/float(T.pawIn))
			transition = minf(0.5,transition+entry*float(T.pawIn))
			if transition>0.49999999:
				transition = 0.5
				hold_time += delta-entry
				paw_phase = advance(paw_phase,delta-entry)
		else:
			hold_time += delta
			paw_phase = advance(paw_phase,delta)
		if transition>=0.5 and not _leaving and hold_time>=min_hold:
			var status := ResourceLoader.load_threaded_get_status(loading_path)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				var scene: PackedScene = ResourceLoader.load_threaded_get(loading_path)
				# Keep the cover alive above the next scene, then let it lift away.
				reparent(get_tree().root)
				_leaving = true
				if get_tree().change_scene_to_packed(scene) != OK:
					queue_free()
			elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				push_error("Unable to load " + loading_path)
				queue_free()
		_wipe.queue_redraw()
		return
	if transition>=0:
		transition += delta
		if transition>=0.5 and _callback.is_valid():
			visible = false
			_callback.call()
			_callback = Callable()
		if transition>=1.0:
			queue_free()
			return
		_wipe.queue_redraw()
	if visible:
		phase += delta*T.speed
		set_time(fmod(t+delta,31))

## Web advance29: arrive (1.08 s at pawIn) → release (0.78 s at pawOut) → gap (pawGap).
static func advance(pos: float, dt: float) -> float:
	var pin := float(T.pawIn)
	var pout := float(T.pawOut)
	var gap := float(T.pawGap)
	var start_out := 1.08/pin
	var start_gap := start_out+0.78/pout
	var old := pos/pin if pos<1.08 else (start_out+(pos-1.08)/pout if pos<1.86 else start_gap+minf(pos-1.86,gap))
	var now := fposmod(old+dt,start_gap+gap)
	return now*pin if now<start_out else (1.08+(now-start_out)*pout if now<start_gap else 1.86+(now-start_gap))

static func smooth(x: float) -> float:
	x = clampf(x,0,1)
	return x*x*(3-2*x)

static func column(x: float) -> float:
	var center := 1.0+2.5*roundf((x-1)/2.5)
	var gap := maxf(0.018,1-(30+1.7+0.65)/CELL)
	return clampf((center+clampf(x-center,-gap,gap))*CELL,32.3,367.7)

func set_time(seconds: float) -> void:
	t = seconds
	var screen := get_viewport_rect().size
	var k := minf(screen.x/400,screen.y/800)
	width = screen.x/k
	base = Transform2D(0,Vector2.ONE*k,0,(screen-Vector2(400,800)*k)/2)
	tick = (0.0 if t>30.5 else t)/BEAT
	var follow := -INF
	for point: Array in Course.start:
		follow = maxf(follow,point[1]*CELL)
	var last := [-1,-1,-1,-1]
	for i in Course.moves.size():
		var move: Array = Course.moves[i]
		follow += maxf(0,move[4]*CELL-follow)*smooth((tick-i-0.06)/1.02)
		if tick>=i:
			last[move[0]] = i
	origin = 531+follow
	for j in 4:
		var point: Array = Course.start[j]
		var x := column(point[0])
		var y: float = -point[1]*CELL
		var land := -1.0
		var dir := 0
		var peak := 0.5
		if last[j]>=0:
			var move: Array = Course.moves[last[j]]
			var f: float = tick-last[j]
			var v := clampf((f-0.43)/0.56,0,1)
			var height := float(move[4]-move[2])
			x = lerpf(column(move[1]),column(move[3]),smooth((v-0.39)/0.61))
			y = -(move[2]+height*(1-pow(1-clampf(v/0.53,0,1),2)))*CELL-sin(PI*v)*49
			dir = int(signf(move[3]-move[1]))
			land = (f-0.99)*BEAT
			var lo := 0.5
			var hi := 0.53
			for n in 12:
				peak = (lo+hi)/2
				if 49*PI*cos(PI*peak)+height*CELL*2*(1-peak/0.53)/0.53>0:
					lo = peak
				else:
					hi = peak
		_actors[j].pose.race(tick*BEAT,IDS[j],land,dir,peak)
		_actors[j].squash = clampf(1-_actors[j].pose.land/8,0,1)
		_actors[j].queue_redraw()
		_sprites[j].transform = base*Transform2D(0,Vector2.ONE*60/210,0,Vector2(x,origin+y-1.7))
	queue_redraw()
	_overlay.queue_redraw()

func _draw() -> void:
	if not loading_path.is_empty():
		return
	draw_set_transform_matrix(base)
	var left := 200-width/2

	draw_rect(Rect2(left,-600,width,600),Color(T.sky[0]))
	draw_texture_rect(_sky,Rect2(left,0,width,660),false)
	draw_rect(Rect2(left,660,width,740),Color(T.sky[3]))
	for i in range(floori(left/51),ceili((400-left)/51)):
		for j in 9:
			var n := i*11+j
			var u := fposmod(phase*(0.14+0.035*posmod(i,3)+0.013*posmod(n,4))+j/9.0+i*0.31,1)
			var w := 10+posmod(n*17,19)
			var alpha := (0.12+0.065*posmod(n,3))*smooth(u*6)*smooth((1-u)*7)
			var p := Vector2(23+i*51+sin(n*35+u*12)*7,710-820*u)
			draw_set_transform_matrix(base*Transform2D(sin(n+u*9)*0.34,p))
			draw_texture_rect(Paw,Rect2(-Vector2.ONE*w/2,Vector2.ONE*w),false,Color(Color.WHITE,alpha))
			draw_circle(Vector2(w*0.5,18),2,Color(Color.WHITE,alpha))
	draw_set_transform_matrix(base)
	var total := 0.0
	var climbed := 0.0
	for j in Course.moves.size():
		var move: Array = Course.moves[j]
		var h := float(move[4]-move[2])
		var a := maxf(0.43,j-1.35)
		climbed += h*smooth((tick-a)/(minf(Course.moves.size(),j+2.85)-a))
		total += h
	for i in 2:
		var color := Color("ecfbff") if i else Color("b8eaff")
		for j in range(floori(left/106)-1,ceili((400-left)/106)+2):
			var y := lerpf(T.cloudStart,T.cloudEnd,climbed/total)+40*i+(2-absi(posmod(j,5)-2))*43
			var p := Vector2(j*106-8,y)
			for part in [[0,0,55],[49,8,31],[80,24,26],[-49,15,40]]:
				draw_circle(p+Vector2(part[0],part[1])*1.15,part[2]*1.15,color,true,-1,true)
			draw_rect(Rect2(p+Vector2(-92,27),Vector2(207,600)),color)
	var n: int = Course.base
	for i in n:
		block(i,1)
	for i in mini(floori(tick)+1,Course.moves.size()):
		var f := tick-i
		var duo: bool = Course.list[n].size()>2 and bool(Course.list[n][2])
		if duo:
			block(n,clampf(f/0.196,0,1))
			n += 1
		block(n,clampf((f-(0.205 if duo else 0.0))/(0.2 if duo else 0.37),0,1))
		n += 1
	draw_set_transform_matrix(Transform2D.IDENTITY)

func block(index: int, progress: float) -> void:
	if progress<=0:
		return
	var piece: Array = Course.list[index]
	var low := INF
	for tile: Array in piece[1]:
		low = minf(low,tile[1])
	var dy := (1-progress*progress)*maxf(115,origin-low*CELL-250)
	# Web place(i,u): globalAlpha = ease(u*3) — a piece fades in as it starts to fall.
	var fade := smooth(progress*3)
	var styles: Array = _blocks[piece[0]]
	var keep: Array[Color] = []
	for box: StyleBoxFlat in styles:
		keep.append(box.bg_color)
		box.bg_color.a *= fade
	for tile: Array in piece[1]:
		var y: float = origin-tile[1]*CELL-dy
		if y>880 or y< -60:
			continue
		var factor := (CELL+0.56)/128
		var x: float = tile[0]*CELL
		draw_set_transform_matrix(base*Transform2D(0,Vector2.ONE*factor,0,Vector2(x-0.28,y-0.28)))
		draw_style_box(styles[0],Rect2(0,0,128,128))
		draw_style_box(styles[1],Rect2(7,7,114,114))
		draw_style_box(styles[2],Rect2(7,7,114,100))
		draw_style_box(styles[3],Rect2(19,15,79,10))
	for k in styles.size():
		(styles[k] as StyleBoxFlat).bg_color = keep[k]

func foreground() -> void:
	var g := _overlay
	g.draw_set_transform_matrix(base)
	for j in 4:
		var f := _actors[j].pose.land/(60*0.17)
		if f>=1.4:
			continue
		var foot := base.affine_inverse()*_sprites[j].position
		for side in [-1,1]:
			for i in 3:
				g.draw_circle(foot+Vector2(side*(10+f*(9+i*4)),3-f*(5+4*i)+0.21*f*f),(4-i)*(1-f*0.47),Color(1,1,1,0.85*(1-f/1.4)))
	# Web order (title_view draw()): cover ON + 교차 꾹꾹이 → logo, then the wipe over it;
	# otherwise wipe first and the logo stays in front. The wipe is drawn exactly once.
	var wiping := t>=30 and t<31
	var front := covers() and wiping
	if front:
		logo(g)
	if wiping:
		wipe(g,t-30)
		g.draw_set_transform_matrix(base)
	if not front:
		logo(g)
	g.draw_set_transform_matrix(base)
	g.draw_texture_rect(_shade,Rect2(200-width/2,697,width,98),false)
	g.draw_rect(Rect2(200-width/2,795,width,300),Color("031542"))
	var brightness := (T.tapLow+(T.tapHigh-T.tapLow)*(1+cos(t*6*PI/5.9))/2)/100
	var label := tr("MENU_PRESS_TO_PLAY")
	var font := Kit.font_black()
	var font_size := int(T.tapSize)
	while font_size>12 and font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>374:
		font_size -= 1
	g.draw_set_transform_matrix(base*Transform2D(0,Vector2.ONE/3,0,Vector2(10,T.tapY+font_size*0.36)))
	g.draw_string(font,Vector2.ZERO,label,HORIZONTAL_ALIGNMENT_CENTER,1140,font_size*3,Color(1,1,1,brightness))

## title.cover (201_Cattris_ON.json) only applies to 교차 꾹꾹이 (mode 0).
func covers() -> bool:
	var on := bool(T.cover) if cover<0 else cover==1
	return on and int(T.mode)==0

## E-09 logo + its shadow, with the 동반 상승 lift (motion 1).
func logo(g: Node2D) -> void:
	var y := -5*(smooth((t-2.94)/0.5)-smooth((t-3.44)/0.48))
	g.draw_set_transform_matrix(base)
	if _logo==null:
		_logo = LogoArt.texture(float(T.logoWidth),LogoArt.rim_of(T))
		_logo_shadow = LogoArt.shadow(_logo)
	var at := Rect2(34,8+y,332,332)
	g.draw_texture_rect(_logo_shadow,LogoArt.shadow_rect(Rect2(at.position+Vector2(0,4),at.size)),false)
	g.draw_texture_rect(_logo,at,false)

func draw_transition() -> void:
	if transition>=0:
		wipe(_wipe,transition)

## Web title_view wipe(v): 0→0.5 covers the screen from below, 0.5→1 lifts away.
## While a scene loads (holding), the six round feet knead in a loop (knead28) over
## rising bubbles (bubbles28) and the loading label stays on screen.
func wipe(g: Node2D, v: float) -> void:
	var top := 840-940*smooth(v/0.49)
	var bottom := 915-1140*smooth((v-0.51)/0.49)
	fill_wave(g,top,bottom)
	var holding := not loading_path.is_empty() and hold_time>0 and v>=0.5
	if holding:
		var exit := clampf((v-0.5)*2,0,1)
		var sec := hold_time+0.5*exit
		var blend := smooth(sec/0.22)*(1-smooth(exit/0.78))
		if sec<0.22:
			foam(g,0.5,false,1-smooth(sec/0.22))
		bubbles(g,sec,false,blend)
		knead(g,paw_phase,exit)
		if sec<0.22:
			foam(g,0.5,true,1-smooth(sec/0.22))
		bubbles(g,sec,true,blend)
	else:
		foam(g,v,false)
		for j in 6:
			var a := clampf((v-0.056*j)/0.168,0,1)
			var exit := smooth((v-0.51-0.045*(5-j))/0.25)
			if a<=0 or exit>=1:
				continue
			var side := 1 if j%2 else -1
			var p := Vector2(200+side*(83+15*sin(j)),720-122*j+190*(1-smooth(a))-1050*exit)
			round_foot(g,p,94*smooth(a/0.83),side*0.08,sin(PI*clampf((a-0.47)/0.53,0,1)),1.0)
		foam(g,v,true)
	if not loading_path.is_empty():
		loading_label(g,v)
	g.draw_set_transform_matrix(base)

## The cover body: two arcs (quadratic, control 65 above) filled with the web's
## three-stop gradient #00bdff → #1362f6 → #143abe between the two edges.
func fill_wave(g: Node2D, top: float, bottom: float) -> void:
	g.draw_set_transform_matrix(base)
	var rows := 10
	var cols := 32
	for c in cols:
		for r in rows:
			var pts := PackedVector2Array()
			var ink := PackedColorArray()
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u := float(c+corner.x)/cols
				var w := float(r+corner.y)/rows
				var arc := 130*u*(1-u)
				var y := lerpf(top-arc,bottom-arc,w)
				pts.append(Vector2(200+width*(u-0.5),y))
				ink.append(wave_color(y,top,bottom))
			g.draw_polygon(pts,ink)

static func wave_color(y: float, top: float, bottom: float) -> Color:
	var k := clampf((y-top)/(bottom-top),0,1) if absf(bottom-top)>0.001 else 0.0
	if k<0.5:
		return Color("00bdff").lerp(Color("1362f6"),k*2)
	return Color("1362f6").lerp(Color("143abe"),k*2-1)

## Web roundFoot (foot 4 · 원형 젤리): cream disc with a dark rim and the paw print,
## mirrored on the right side of the screen.
func round_foot(g: Node2D, p: Vector2, radius: float, rot: float, press: float, alpha: float) -> void:
	if radius<0.05 or alpha<=0:
		return
	var squash := Vector2(1+0.105*press,1-0.105*press)*radius/94
	g.draw_set_transform_matrix(base*Transform2D(rot,squash,0,p))
	# Web roundFoot: fill to .95r-line/2, then a stroke centred there (each op at the same alpha,
	# so a fading foot stays see-through instead of a black disc showing grey through the white).
	var line := 13.0*332/627  # web rim
	g.draw_circle(Vector2.ZERO,89.3-line/2,Color(Color("fffdf9"),alpha),true,-1,true)
	g.draw_arc(Vector2.ZERO,89.3-line/2,0,TAU,96,Color(Color("080808"),alpha),line,true)
	if p.x>200:
		g.draw_set_transform_matrix(base*Transform2D(rot,squash,0,p)*Transform2D(0,Vector2(-1,1),0,Vector2.ZERO))
	g.draw_texture_rect(Print,Rect2(-55.46,-57.34,110.92,112.05),false,Color(1,1,1,alpha))

## Web knead28: feet arrive from the bottom up, press, fade and leave upward on exit.
func knead(g: Node2D, cycle: float, exit: float) -> void:
	for j in 6:
		var age := cycle-0.15*j
		var release := cycle-1.08-0.11*j
		if age<=0 or release>=0.23:
			continue
		var arrive := smooth(age/0.17)
		var press := smooth((age-0.07)/0.07)*(1-smooth((age-0.14)/0.13))
		var fade := smooth(release/0.23)
		var leave := smooth(exit/0.96)
		var side := 1 if j%2 else -1
		var p := Vector2(200+side*(83+15*sin(j)-6*press),720-122*j+78*(1-arrive)+13*press-76*fade-1110*leave)
		var radius := 94*arrive*(1+0.07*press)*(1-0.63*fade)
		if radius<0.05 or p.y< -130:
			continue
		round_foot(g,p,radius,side*(0.08-0.05*press),press,arrive*(1-fade))

## Web bubbles28: paw-print bubbles rising while the scene loads.
func bubbles(g: Node2D, sec: float, front: bool, opacity: float) -> void:
	if opacity<=0:
		return
	var count := 22 if front else 104
	for i in count:
		var n := i+(157 if front else 0)
		var u := fposmod(sec/(1.22+0.013*posmod(n*31,79))+n*0.61803399,1)
		var y := 850-905*(0.76*u+0.24*u*u)
		var x := 200+(8+fposmod(n*83.13,384)-200)*width/400+12*sin(10*u+n)
		var size := 8.0+posmod(n*19,23)
		var ink := Color(1,1,1,opacity*(0.43 if front else 0.72)*smooth(u*9)*smooth((1-u)*9))
		g.draw_set_transform_matrix(base*Transform2D(0.44*sin(u*6+n),Vector2(x,y)))
		if n%4:
			g.draw_texture_rect(Paw,Rect2(-Vector2.ONE*size/2,Vector2.ONE*size),false,ink)
		else:
			g.draw_arc(Vector2.ZERO,size*0.24,0,TAU,25,ink,1.3,true)
		g.draw_circle(Vector2(4,size*0.74),1.8,ink)

## Web overlay20 load label: dark pill, "로딩 중" and three bouncing dots, the whole time.
func loading_label(g: Node2D, v: float) -> void:
	var font := Kit.font_extra()
	var label := tr("SKY_LOADING")
	var w := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,51).x/3
	var box_w := maxf(128,w+69)
	var left := 200-box_w/2
	g.draw_set_transform_matrix(base)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("0c2358f5")
	box.set_corner_radius_all(23)
	g.draw_style_box(box,Rect2(left,377,box_w,46))
	g.draw_set_transform_matrix(base*Transform2D(0,Vector2.ONE/3,0,Vector2(left+20,406)))
	g.draw_string(font,Vector2.ZERO,label,HORIZONTAL_ALIGNMENT_LEFT,-1,51,Color.WHITE)
	g.draw_set_transform_matrix(base)
	var clock := minf(v,0.5)
	for j in 3:
		var beat := 0.5+0.5*cos((hold_time+clock)*TAU/0.96-j*1.35)
		g.draw_circle(Vector2(left+w+29+9*j,403-3*beat),2.25,Color(1,1,1,0.45+0.55*beat),true,-1,true)

func foam(g: Node2D, v: float, front: bool, opacity := 1.0) -> void:
	var count := 44 if front else 160
	for i in count:
		var j := i+(256 if front else 0)
		var u := (v-0.002-posmod(j*29,89)/410.0)/(0.45+posmod(j*31,71)/285.0)
		if u<=0 or u>=1:
			continue
		var x := 200+(fposmod(j*81.37,396)-198)*width/400+14*sin(9*u+j*6.5)
		var y := 850-(980+60*sin(j))*(u*0.68+0.32*u*u)
		# Web: with cover OFF the front foam keeps clear of the logo.
		if front and not covers() and absf(x-200)<135 and y<335:
			continue
		var size := 8.0+posmod(j*23,28)
		var ink := Color(1,1,1,opacity*smooth(u*6)*smooth((1-u)*6)*(0.52 if front else 0.83))
		g.draw_set_transform_matrix(base*Transform2D(0.45*sin(j+u*7),Vector2(x,y)))
		if i%3==1:
			g.draw_arc(Vector2.ZERO,size*0.19,0,TAU,25,ink,1.5,true)
		else:
			g.draw_texture_rect(Paw,Rect2(-Vector2.ONE*size/2,Vector2.ONE*size),false,ink)
		g.draw_circle(Vector2(5,size*0.78),1.9,ink)
