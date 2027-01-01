extends Node2D
## Sky Race. The course and effects use a 400 x 800 reference canvas.
const Data := preload("res://core/scripts/sky_data.gd")
const Motion := preload("res://core/scripts/sky_cat.gd")
const Kit := preload("res://core/scripts/ui_kit.gd")
const LogoArt := preload("res://core/scripts/sky_logo.gd")
const Paw := preload("res://shared/sky_race/paw.svg")
const CLOUD_B1 := preload("res://shared/sky_race/cloud_b1.svg")
const GLASS := [
	preload("res://shared/sky_race/glass_far.webp"),
	preload("res://shared/sky_race/glass_near.webp"),
	preload("res://shared/sky_race/glass_press.webp"),
	preload("res://shared/sky_race/glass_print.webp")
]
var _glass_bg: GradientTexture2D
var _idle_web := false
## 시안 A 젤리 블록 그림 — 한 칸에 한 장(128 기준 테 26·옆면·윗면·반짝 두 줄이 그려져 있다).
const TILES := {
	"I": preload("res://shared/sky_race/block_I.png"),
	"J": preload("res://shared/sky_race/block_J.png"),
	"L": preload("res://shared/sky_race/block_L.png"),
	"O": preload("res://shared/sky_race/block_O.png"),
	"S": preload("res://shared/sky_race/block_S.png"),
	"T": preload("res://shared/sky_race/block_T.png"),
	"Z": preload("res://shared/sky_race/block_Z.png"),
}
const Course := Data.COURSE
const T := Data.TITLE
const CELL := 400.0/12.0
const BEAT := 0.82
const IDS := [2,1,3,6]
var t := 0.0
var phase := 0.0
var glass_active := false
var _glass_started := 0
var transition := -1.0
var loading_path := ""
var load_time := 0.0
var hold_time := 0.0
var min_hold := 0.0
## Retained for older capture scripts. All covers now use glass.
var cover := -1
var _leaving := false
var paused := false
var _actors: Array[Runner] = []
var _sprites: Array[Sprite2D] = []
var _overlay: Node2D
var _wipe: Node2D
var _sky: GradientTexture2D
var _shade: GradientTexture2D
var _print_layer: CanvasLayer
var _callback: Callable
var base := Transform2D.IDENTITY
## 언어별 시안 A 로고와 흐린 그림자 (sky_logo.gd).
var _logo_locale := ""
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
		glass_active = OS.has_feature("web") and JavaScriptBridge.eval("window.catBoot?.press?.('game') === true",true)
		ResourceLoader.load_threaded_request(loading_path)
		return
	_sky = gradient([Color(T.sky[0]),Color(T.sky[1]),Color(T.sky[2]),Color(T.sky[3])])
	_shade = gradient([Color("02183900"),Color("031a51cc"),Color("031542")])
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
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.catBoot?.title()",true)

## Leaving mid-load (app quit, title freed): finish the threaded load first so the loader is
## not torn down halfway through parsing the scene (that printed "Parse Error" at exit).
func _exit_tree() -> void:
	if glass_active and not loading_path.is_empty():
		JavaScriptBridge.eval("window.catBoot?.releaseGame?.()",true)
	if not loading_path.is_empty() and not _leaving \
			and ResourceLoader.load_threaded_get_status(loading_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(loading_path)

func dismiss(callback: Callable) -> void:
	if transition>=0:
		return
	_idle_web = false
	if OS.has_feature("web") and JavaScriptBridge.eval("window.catBoot?.press() === true",true):
		glass_active = true
		_glass_started = Time.get_ticks_msec()
		for actor in _actors:
			actor.get_parent().render_target_update_mode = SubViewport.UPDATE_DISABLED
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
			# Release only after the new scene has rendered under the cover.
			if glass_active and transition >= 0.76:
				JavaScriptBridge.eval("window.catBoot?.releaseGame?.()",true)
				glass_active = false
				queue_free()
				return
			transition += delta
			if transition>=1.0:
				queue_free()
				return
		elif transition<0.5:
			var entry := minf(delta,(0.5-transition)/float(T.pawIn))
			transition = minf(0.5,transition+entry*float(T.pawIn))
			if transition>0.49999999:
				transition = 0.5
				hold_time += delta-entry
		else:
			hold_time += delta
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
	if glass_active:
		transition = (Time.get_ticks_msec() - _glass_started) * 0.001
		if transition >= 0.30 and _callback.is_valid():
			visible = false
			_callback.call()
			_callback = Callable()
		if transition >= 1.34:
			JavaScriptBridge.eval("window.catBoot?.finish()",true)
			queue_free()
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

static func smooth(x: float) -> float:
	x = clampf(x,0,1)
	return x*x*(3-2*x)

static func column(x: float) -> float:
	var center := 1.0+2.5*roundf((x-1)/2.5)
	var gap := maxf(0.018,1-(30+1.7+0.65)/CELL)
	return clampf((center+clampf(x-center,-gap,gap))*CELL,32.3,367.7)

func set_time(seconds: float) -> void:
	if seconds >= 30.0 and t < 30.0 and OS.has_feature("web"):
		_idle_web = JavaScriptBridge.eval("window.catBoot?.press?.('idle') === true",true)
	if seconds < 30.0:
		_idle_web = false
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
			var alpha := (0.12+0.065*posmod(n,3))*float(T.pawAlpha)*smooth(u*6)*smooth((1-u)*7)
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
		var color := Color(T.cloudFront) if i else Color(T.cloudBack)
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
			block(n,clampf(f/0.196,0,1),(f-0.196)*BEAT)
			n += 1
		block(n,clampf((f-(0.205 if duo else 0.0))/(0.2 if duo else 0.37),0,1),(f-(0.405 if duo else 0.37))*BEAT)
		n += 1
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Web place(i,u,age): 처음 깔린 블록(age 10)과 착지 0.61초 뒤는 그대로 그리고,
## 떨어지는 중·막 앉은 블록은 candyPiece(시안 A 낙하 효과)로 그린다.
func block(index: int, progress: float, age := 10.0) -> void:
	if progress<=0:
		return
	if age<0.61:
		candy(index,progress,age)
		return
	var piece: Array = Course.list[index]
	var low := INF
	for tile: Array in piece[1]:
		low = minf(low,tile[1])
	var dy := (1-progress*progress)*maxf(115,origin-low*CELL-250)
	# Web place(i,u): globalAlpha = ease(u*3) — a piece fades in as it starts to fall.
	var ink := Color(1,1,1,smooth(progress*3))
	var tex: Texture2D = TILES[piece[0]]
	for tile: Array in piece[1]:
		var y: float = origin-tile[1]*CELL-dy
		if y>880 or y< -60:
			continue
		draw_set_transform_matrix(base)
		draw_texture_rect(tex,Rect2(tile[0]*CELL-0.28,y-0.28,CELL+0.56,CELL+0.56),false,ink)

## Web candyPiece (206 fall, 일곱 효과 모두 100%): 낙하 u^2.4 · 늘어남 2% · 닿기 전 그림자 21% ·
## 착지 눌림 4%/82ms · 40ms 뒤 한 칸의 3% 반동/140ms · 파편 2~4개/290ms · 반짝임 36%/230ms.
## 변형은 블록 바닥 가운데를 붙잡고 건다. age = 착지 뒤 초(떨어지는 중이면 음수).
func candy(index: int, u: float, age: float) -> void:
	var piece: Array = Course.list[index]
	var cells: Array = piece[1]
	var left := INF
	var right := -INF
	var low := INF
	for tile: Array in cells:
		left = minf(left,tile[0])
		right = maxf(right,tile[0]+1)
		low = minf(low,tile[1])
	var bottom := origin-(low-1)*CELL
	var mid := (left+right)/2*CELL
	var dist := maxf(115,origin-low*CELL-250)
	var off := (1-pow(u,2.4))*dist
	var stretch := 0.02*pow(u,1.5)*(1-smooth((u-0.84)/0.16))
	var press := 0.04*sin(PI*clampf(age/0.082,0,1))
	var hop := 0.0 if age<0.04 else 0.03*CELL*sin(PI*clampf((age-0.04)/0.14,0,1))
	var glint := clampf(age/0.23,0,1)
	var fade := smooth(u*3)
	var contact: Array = []
	for tile: Array in cells:
		if tile[1]==low:
			contact.append(tile)
	if age<0 and off<2*CELL:
		var shade := Color(Color("0a134e"),fade*0.21*clampf(1-off/(2*CELL),0,1))
		var box := StyleBoxFlat.new()
		box.bg_color = shade
		box.set_corner_radius_all(2)
		draw_set_transform_matrix(base)
		for tile: Array in contact:
			draw_style_box(box,Rect2((tile[0]+0.06)*CELL,bottom-2,CELL*0.88,4))
	var bend := base*Transform2D(0,Vector2(1+press*0.18,1+stretch-press),0,Vector2(mid,bottom-off-hop))*Transform2D(0,Vector2(-mid,-bottom))
	var tex: Texture2D = TILES[piece[0]]
	for tile: Array in cells:
		var x: float = tile[0]*CELL
		var y: float = origin-tile[1]*CELL
		if y-off>=880:
			continue
		draw_set_transform_matrix(bend)
		draw_texture_rect(tex,Rect2(x-0.28,y-0.28,CELL+0.56,CELL+0.56),false,Color(1,1,1,fade))
		if glint>0 and glint<1:
			shine(Rect2(x,y,CELL,CELL),glint,fade*0.36*sin(PI*glint))
	var f := clampf(age/0.29,0,1)
	if f>0 and f<1:
		var count := 2+index%3
		var alpha := 1-smooth((f-0.48)/0.52)
		for j in count:
			var side := 1 if j%2 else -1
			var cx: float = (contact[j%contact.size()][0]+0.5)*CELL
			var r := CELL*(0.049+0.013*(j%3))
			var at := Vector2(cx+side*CELL*(0.37+f*(0.5+j*0.078)),bottom-CELL*(0.06+(0.47+(j%3)*0.14)*4*f*(1-f)))
			draw_set_transform_matrix(base*Transform2D(side*(f*3.5+index),at))
			var gem := PackedVector2Array([Vector2(0,-1.55*r),Vector2(r,0),Vector2(0,1.55*r),Vector2(-r,0)])
			draw_colored_polygon(gem,Color(Color("fff5b6") if j%2 else Color.WHITE,alpha))
			gem.append(gem[0])
			draw_polyline(gem,Color(Color("36468062"),Color("36468062").a*alpha),0.7,true)

## Web candyPiece glint: 칸 안 둥근 사각형(.08 여백, .84 x .79, 모서리 .14)에 갇힌 비스듬한 흰 띠
## (투명 → 흰색(.48) → 투명, 폭 .38칸 · 기울기 .14칸)가 왼쪽에서 오른쪽으로 지나간다.
func shine(cell: Rect2, g: float, alpha: float) -> void:
	if alpha<=0:
		return
	var s := cell.size.x
	var box := Rect2(cell.position+Vector2(0.08,0.08)*s,Vector2(0.84,0.79)*s)
	var r := 0.14*s
	var clip := PackedVector2Array()
	for k in 4:
		var c: Vector2 = [box.position+Vector2(box.size.x-r,r),box.end-Vector2(r,r),box.position+Vector2(r,box.size.y-r),box.position+Vector2(r,r)][k]
		for step in 5:
			var a := -PI/2+k*PI/2+step*PI/8
			clip.append(c+Vector2(cos(a),sin(a))*r)
	var start := Vector2(cell.position.x+s*(1.65*g-0.46),cell.position.y)
	var axis := Vector2(0.38*s,0.14*s)
	var stops := [[-INF,0.0],[0.0,0.0],[0.48,1.0],[1.0,0.0],[INF,0.0]]
	for i in 4:
		var lo: float = stops[i][0]
		var hi: float = stops[i+1][0]
		if stops[i][1]==0.0 and stops[i+1][1]==0.0:
			continue
		var part := clip
		part = cut(part,start,axis,lo,true)
		part = cut(part,start,axis,hi,false)
		if part.size()<3:
			continue
		var ink := PackedColorArray()
		for p in part:
			var t := (p-start).dot(axis)/axis.length_squared()
			var w := lerpf(stops[i][1],stops[i+1][1],clampf((t-lo)/(hi-lo),0,1))
			ink.append(Color(1,1,1,alpha*w))
		# 두 반평면으로 자른 둥근 사각형은 볼록하다. 모서리를 스치는 가는 조각은
		# 화면 좌표로 자동 삼각분할하면 면적 계산에서 정밀도를 잃으므로
		# 첫 꼭짓점 기준의 상대 좌표로 삼각형을 직접 연결한다.
		var indices := PackedInt32Array()
		for j in range(1,part.size()-1):
			if (part[j]-part[0]).cross(part[j+1]-part[0]) <= 0.0:
				continue
			indices.append(0)
			indices.append(j)
			indices.append(j+1)
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,part,ink)

## 볼록 다각형을 gradient 축의 한 값 t 로 자른다 (keep_above: t 이상만 남김).
static func cut(poly: PackedVector2Array, start: Vector2, axis: Vector2, t: float, keep_above: bool) -> PackedVector2Array:
	if is_inf(t):
		return poly
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i+1)%n]
		var ta := (a-start).dot(axis)/axis.length_squared()-t
		var tb := (b-start).dot(axis)/axis.length_squared()-t
		if not keep_above:
			ta = -ta
			tb = -tb
		if ta>=0:
			out.append(a)
		if (ta>=0)!=(tb>=0):
			out.append(a.lerp(b,ta/(ta-tb)))
	return out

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
	g.draw_set_transform_matrix(base)
	g.draw_texture_rect(_shade,Rect2(200-width/2,628,width,167),false)
	g.draw_rect(Rect2(200-width/2,795,width,300),Color("031542"))
	var brightness := (T.tapLow+(T.tapHigh-T.tapLow)*(1+cos(t*6*PI/5.9))/2)/100
	var label := tr("MENU_PRESS_TO_PLAY")
	var font := Kit.font_black()
	var font_size := int(T.tapSize)
	while font_size>12 and font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>374:
		font_size -= 1
	g.draw_set_transform_matrix(base*Transform2D(0,Vector2.ONE/3,0,Vector2(10,T.tapY+font_size*0.36)))
	g.draw_string(font,Vector2.ZERO,label,HORIZONTAL_ALIGNMENT_CENTER,1140,font_size*3,Color(1,1,1,brightness))
	logo(g)
	if t >= 30.0 and transition < 0.0 and not _idle_web:
		wipe(g, t-30.0)
	g.draw_set_transform_matrix(base)

func logo(g: Node2D) -> void:
	var y := -5*(smooth((t-2.94)/0.5)-smooth((t-3.44)/0.48))
	g.draw_set_transform_matrix(base)
	var locale := TranslationServer.get_locale()
	if _logo == null or locale != _logo_locale:
		_logo_locale = locale
		_logo = LogoArt.texture()
		_logo_shadow = LogoArt.shadow(_logo)
	var at := Rect2(34,8+y,332,332)
	g.draw_texture_rect(_logo_shadow,LogoArt.shadow_rect(Rect2(at.position+Vector2(0,4),at.size)),false)
	g.draw_texture_rect(_logo,at,false)

func draw_transition() -> void:
	if transition >= 0 and not glass_active:
		wipe(_wipe, transition)

# Godot fallback uses the same three glass impressions as the web compositor.
func wipe(g: Node2D, v: float) -> void:
	if _glass_bg == null:
		_glass_bg = gradient([Color("31c5fa"),Color("127cef"),Color("1445c1")])
		_glass_bg.width = 256
		_glass_bg.height = 256
		_glass_bg.fill = GradientTexture2D.FILL_RADIAL
		_glass_bg.fill_from = Vector2(0.45,0.58)
		_glass_bg.fill_to = Vector2(1,1)
	var screen := get_viewport_rect().size
	var k := minf(screen.x/390, screen.y/844)
	var alpha := smoothstep(0.0,0.17,v)*(1.0-smoothstep(0.78,1.0,v))
	g.draw_set_transform_matrix(Transform2D.IDENTITY)
	g.draw_texture_rect(CLOUD_B1 if not loading_path.is_empty() else _glass_bg,Rect2(Vector2.ZERO,screen),false,Color(1,1,1,alpha))
	var at := [Vector2(124,548),Vector2(264,390),Vector2(131,225)]
	var sec := load_time if not loading_path.is_empty() else v*1.32
	for i in 3:
		var side := 1.0 if i==1 else -1.0
		var u := (sec-0.01-0.225*i)/0.535
		if u < 0: continue
		var p: Vector2 = screen*0.5+(at[i]-Vector2(195,422))*k
		var angle := deg_to_rad(13.0 if i==1 else (-14.0 if i==0 else -11.0))
		var rect := Rect2(-105,-105,210,210)
		g.draw_set_transform(p,angle,Vector2.ONE*k)
		g.draw_texture_rect(GLASS[3],rect,false,Color(1,1,1,alpha*0.8*smoothstep(0.645,0.925,u)))
		if u>=1: continue
		var reach := smoothstep(0.0,0.31,u)*(1.0-smoothstep(0.64,1.0,u))
		g.draw_set_transform(p+Vector2(43*side,61).rotated(angle)*k*(1-reach),angle,Vector2.ONE*k*lerpf(0.6,1,reach))
		var near := smoothstep(0.20,0.32,u)*(1.0-smoothstep(0.78,0.85,u))
		var press := smoothstep(0.31,0.45,u)*(1.0-smoothstep(0.64,0.79,u))
		for j in 3:
			var weight: float = [0.7*(1-near),near*(1-press),press][j]
			if weight>0: g.draw_texture_rect(GLASS[j],rect,false,Color(1,1,1,alpha*reach*weight))
	g.draw_set_transform_matrix(Transform2D.IDENTITY)
	if not loading_path.is_empty():
		g.draw_string(Kit.font_extra(),Vector2(0,screen.y*0.9),tr("SKY_LOADING"),HORIZONTAL_ALIGNMENT_CENTER,screen.x,maxi(12,int(17*k)),Color(1,1,1,alpha))
