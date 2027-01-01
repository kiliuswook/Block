extends Control
## The reference canvas uses 390-wide portrait coordinates. Text is drawn at 3x.
const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const M := preload("res://core/scripts/meadow_ui.gd")
const SKY := preload("res://mobile/ui/meadow_sky.svg")
const ISLE := preload("res://mobile/ui/meadow_island.svg")
const INK := M.NAVY
const MUTED := Color("445c80")
const ICE := Color("edf7ff")
const SUN := Color("ffe22a")
const GOLD := Color("fff2b5")
const CYAN := Color("46e5ff")
# Match the reference's light stroke without changing the shared lobby resource.
var profile_font: FontVariation = M.FONT.duplicate()
var heading_font: FontVariation = M.FONT.duplicate()
var icons := {}
var panel := Control.new()
var dialog := M.Dialog.new()

func _ready() -> void:
	heading_font.variation_embolden = 0.14
	profile_font.variation_embolden = 0.24
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dialog.mount(self,panel)
	resized.connect(_fit)

func _fit() -> void:
	if panel.size.y <= 0:
		return
	var vp := ScreenFit.ui_size(self)
	var safe := ScreenFit.safe(self)
	var unit := vp.x / 390.0
	var top := safe.x + (66 * unit if vp.y > vp.x else 0.0)
	var h := vp.y - top - safe.y
	var k := minf(unit,(h - 18 * minf(unit,3.0)) / panel.size.y)
	panel.scale = Vector2.ONE * k
	panel.position = Vector2(vp.x * 0.5,top + h * 0.5) - panel.size * k * 0.5

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("061238a8"))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		close.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		close.call_deferred()
	get_viewport().set_input_as_handled()

func close() -> void:
	dialog.dismiss(hide)

func _ko(k: String, en: String) -> String:
	return k if TranslationServer.get_locale().begins_with("ko") else en

func _box(c: Control,r: Rect2,col: Color,rad := 14,line := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing_size = 0.38
	sb.bg_color = col
	sb.set_corner_radius_all(rad)
	sb.set_border_width_all(line)
	sb.border_color = INK
	c.draw_style_box(sb,r)

func _txt(c: Control,s: String,x: float,y: float,w: float,px := 16,col := INK,center := false,zoom := 1.0) -> void:
	c.draw_set_transform(Vector2(x+w/2,y)*(1.0-zoom),0,Vector2.ONE*(zoom/3))
	M.label(c,s,Rect2(x*3,(y-14)*3,w*3,84),px*3,col,center,heading_font if px >= 24 else profile_font)
	c.draw_set_transform(Vector2.ZERO)

func _plate(r: Rect2,fn: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.position = r.position
	c.size = r.size
	c.draw.connect(fn.bind(c))
	panel.add_child(c)
	return c

func _hit(r: Rect2,fn: Callable,painter: Control=null) -> Button:
	var b := Button.new()
	M.bind_press(b,painter if painter!=null else b)
	b.focus_mode = FOCUS_NONE
	b.position = r.position
	b.size = r.size
	for st in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	# Never detach the pressed control during Godot's dispatch.
	b.pressed.connect(fn,CONNECT_DEFERRED)
	panel.add_child(b)
	return b

func _button(r: Rect2,s: String,fn: Callable,col := SUN) -> Button:
	var b := _hit(r,fn)
	b.draw.connect(func():
		var fill := Color("dce8f7") if b.disabled else col
		var shadow := Color("afc5de") if b.disabled else (Color("00accd") if col == CYAN else Color("ffa400"))
		var dy := M.press_depth(b)*4
		var area := Rect2(Vector2(0,dy),r.size-Vector2(0,dy))
		_box(b,area,shadow,16,3)
		_box(b,Rect2(3,3+dy,r.size.x-6,r.size.y-11),fill,13)
		b.draw_arc(Vector2(19,19+dy),10,PI,PI*1.5,14,Color.WHITE,3,true)
		_txt(b,s,9,r.size.y/2-2+dy,r.size.x-18,21,MUTED if b.disabled else INK,true))
	return b

# A temporary mark never takes focus or changes a button's hit area.
func _flash_check(at: Vector2, duration := 0.39) -> Control:
	if M.Motion._skip(): return null
	var mark := _plate(Rect2(at-Vector2(12,12),Vector2(24,24)),func(c):
		c.draw_circle(Vector2(12,12),12,Color("00ac82"),true,-1,true)
		c.draw_polyline(PackedVector2Array([Vector2(6,12),Vector2(11,17),Vector2(19,7)]),Color.WHITE,3,true))
	mark.modulate.a = 0
	mark.z_index = 1
	var tw := mark.create_tween()
	tw.tween_method(func(u: float): mark.modulate.a = sin(PI*u),0.0,1.0,duration)
	tw.tween_callback(mark.queue_free)
	return mark

func _meter(c: Control,r: Rect2,p: float,border := 1) -> void:
	_box(c,r,Color("d6ebff"),7,border)
	var inner := r.grow(-border)
	inner.size.x *= clampf(p,0,1)
	if inner.size.x >= 1:
		_box(c,inner,Color("34dfbd"),5)

func _star(c: Control,p: Vector2,r: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.RIGHT.rotated(i*PI/4)*(r if i%2==0 else r*0.38))
	c.draw_colored_polygon(points,SUN)
	points.append(points[0])
	c.draw_polyline(points,INK,1.2,true)

func _frame(title: String,h: int) -> void:
	panel.size = Vector2(354,h)
	_fit()
	_plate(Rect2(Vector2.ZERO,panel.size),func(c):
		_box(c,Rect2(0,0,354,h),Color("b9e5ff"),28,3)
		_box(c,Rect2(3,3,348,h-13),Color.WHITE,25)
		_txt(c,title,50,35,254,26,INK,true))
	var x := _hit(Rect2(295,11,48,48),close)
	x.draw.connect(func():
		var center := Vector2(24,24+2.7*M.press_depth(x))
		x.draw_circle(center,17,INK,false,1.5,true)
		for i in [-1,1]:
			var d := Vector2(5,i*5)
			x.draw_line(center-d,center+d,INK,1.4,true))

func _sky(c: Control,drift := 0.0) -> void:
	var sz := c.size
	var w := SKY.get_width()
	c.draw_texture_rect_region(SKY,Rect2(Vector2.ZERO,sz),Rect2(0,SKY.get_height()*(0.35 if sz.y<160 else 0.18)+drift,w,w*sz.y/sz.x))
	for pt in [Vector2.ZERO,Vector2(sz.x,0),sz,Vector2(0,sz.y)]:
		var side := Vector2(1 if pt.x==0 else -1,1 if pt.y==0 else -1)
		var mask := PackedVector2Array([pt])
		for i in 17:
			mask.append(pt+side*(Vector2.ONE-Vector2.RIGHT.rotated(i*PI/32))*18)
		c.draw_colored_polygon(mask,Color.WHITE)


# Use local mipmaps for the small icons. Keep the original textures for other tabs.
func _filtered(tex: Texture2D) -> Texture2D:
	if not icons.has(tex):
		icons[tex] = tex
		var im := tex.get_image()
		if im != null and not im.has_mipmaps() and not im.is_compressed():
			if im.generate_mipmaps() == OK:
				icons[tex] = ImageTexture.create_from_image(im)
	return icons[tex]

func _atlas(c: Control,index: int,r: Rect2) -> void:
	var origin := Vector2(index%4,floori(index/4.0))*200
	c.draw_texture_rect_region(_filtered(M.ICONS),r,Rect2(origin,Vector2(200,200)))

func _picture(c: Control,path: String,r: Rect2) -> void:
	var tex := UiKit.tex(path)
	if not tex:
		return
	var sz := tex.get_size()
	var target := sz*minf(r.size.x/sz.x,r.size.y/sz.y)
	c.draw_texture_rect(_filtered(tex),Rect2(r.get_center()-target/2,target),false)

func _cat_art(c: Control,id: String,r: Rect2) -> void:
	var tex := CatSprite.tier_texture(str(GameState.get_cat(id).get("char","char01")),0)
	if tex:
		var sz := tex.get_size()
		var scaled := sz*minf(r.size.x/sz.x,r.size.y/sz.y)
		c.draw_texture_rect(_filtered(tex),Rect2(r.get_center()-scaled/2,scaled),false)

# Lobby portraits share the layered eye animation, custom colors and idle pose.
func _idle_cat(c: Control,center: Vector2,s: float,skin: Dictionary,age: float,jump := 0.0) -> void:
	var id := str(skin.get("sprite",""))
	var mix: Dictionary = skin.get("mix",{})
	var lid := 1.0-0.93*clampf(1.8-absf(fmod(age,3.7)-2.6)*20,0,1)
	var wave := 0.6-jump if jump > 0 else -1.0
	if (CatSprite.is_layered(id) or not mix.is_empty()) and (lid < 1 or jump > 0):
		var tf := CatSprite._place(center,s)
		var layers := CatSprite.layers_of(id) if mix.is_empty() else CatSprite.mixed_layers(mix)
		for layer: Dictionary in layers:
			if mix.is_empty() and not skin.tier in layer.tiers:
				continue
			var tex := CatSprite._load(CatSprite.DIR+"parts/%s/%s.png" % [mix.get(layer.n,id),layer.n])
			if tex == null:
				continue
			var color: Color = layer.tint
			if layer.recolor:
				color = skin.get("tints",{}).get(layer.n,color)
			if str(layer.n).begins_with("Cat_Eyes"):
				c.draw_set_transform(Vector2(0,(tf.origin.y+141*tf.y.y)*(1-lid)),0,Vector2(1,lid))
			CatSprite._draw_layer(c,tex,layer,tf,color if color.a > 0 else Color.WHITE,wave)
			c.draw_set_transform(Vector2.ZERO)
	else:
		Player.paint_cat(c,center,s,0,true,jump>0,skin)

