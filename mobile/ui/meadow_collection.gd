extends Control
## Portrait collection. Coordinates use the 390-wide reference canvas.
const UI := preload("res://core/scripts/meadow_ui.gd")
const Kit := preload("res://core/scripts/ui_kit.gd")
const Lobby := preload("res://mobile/ui/meadow_lobby.gd")
const INK := UI.NAVY
const YELLOW := Color("ffe229")
const BLUE := Color("43eaff")
const WHITE := Color.WHITE
const MUTED := Color("485b81")
var inset := 0.0
var ko := false
var inset_shadow := false

func word(kr: String, en: String) -> String:
	return kr if ko else en

func button(parent: Control,r: Rect2,action: Callable,title: String) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal","pressed","hover","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	b.pressed.connect(action)
	UI.bind_press(b,parent)
	parent.add_child(b)
	b.button_down.connect(parent.queue_redraw)
	b.button_up.connect(parent.queue_redraw)
	b.mouse_exited.connect(parent.queue_redraw)
	return b

func box(c: Control,r: Rect2,color: Color,radius: int,line := 0,shade := Color.TRANSPARENT) -> void:
	if inset_shadow and shade.a>0:
		box(c,r,INK,radius)
		var inner := r.grow(-line)
		box(c,inner,shade,radius-line)
		inner.size.y -= 5
		box(c,inner,color,radius-line)
		return
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(radius)
	sb.bg_color = color
	sb.anti_aliasing_size = 0.65
	if line > 0:
		sb.border_color = INK
		sb.set_border_width_all(line)
	if shade.a > 0:
		sb.bg_color = shade
		c.draw_style_box(sb,r)
		sb = sb.duplicate()
		sb.bg_color = color
		r.size.y -= 5
		sb.border_width_bottom = 0
		sb.corner_radius_bottom_left -= 2
		sb.corner_radius_bottom_right -= 2
	c.draw_style_box(sb,r)

# Some cards have a larger touch rect than the action painted on them.
func held(c: Control,r: Rect2) -> float:
	var pt := r.get_center()
	if c==self:
		pt.y += inset
	if c is Button:
		return UI.press_depth(c)
	for child in c.get_children():
		if child is Button and child.visible and child.get_rect().has_point(pt):
			var depth := UI.press_depth(child)
			if depth!=0: return depth
	return 0.0

func cap(c: Control,r: Rect2,color: Color,rad: int,depth: float) -> Rect2:
	var weight := UI.action_line(r.size.y)
	var line := weight * UI.stroke_scale(c)
	var idle := color in [Color("cedbea"),Color("bad1e6"),Color("d6e4ef")]
	var rim := Color("b3cfed")
	if color==YELLOW: rim = Color("ffa916")
	if color==BLUE: rim = Color("08b6dc")
	if color==Color("68efac"): rim = Color("27c889")
	var dy := 0.0 if idle else (5.0 if weight==3 else 2.7)*depth
	r = r.grow_individual(0,-dy,0,0)
	box(c,r,Color("aabed5") if idle else INK,rad)
	var inner := r.grow(-line)
	if not idle:
		box(c,inner,rim,roundi(rad-line))
		inner.size.y -= (6 if weight==3 else 5)-dy
	box(c,inner,color,roundi(rad-line))
	if not idle:
		c.draw_arc(r.position+Vector2(15,15),9,PI,PI*1.5,12,Color("ffffffbb"),2,true)
	return inner

func browse_arrow(c: Control,r: Rect2,right: bool,depth: float) -> void:
	var inner := cap(c,r,WHITE,roundi(r.size.x/2),depth)
	var k := UI.stroke_scale(c)
	var x := (1.0 if right else -1.0)*k
	var mid := inner.get_center()
	var points := PackedVector2Array([mid+Vector2(-2*x,-4*k),mid+Vector2(2*x,0),mid+Vector2(-2*x,4*k)])
	c.draw_polyline(points,INK,2.8*k,true)
	for p in points:
		c.draw_circle(p,1.4*k,INK,true,-1,true)

func face(c: Control,r: Rect2,s: String,color: Color,fs := 20) -> float:
	var inner := cap(c,r,color,16,held(c,r))
	if not s.is_empty():
		label(c,s,inner.grow_individual(-6,0,-6,0),fs,MUTED if color in [Color("cedbea"),Color("bad1e6"),Color("d6e4ef")] else INK)
	return inner.position.y-r.position.y-UI.action_line(r.size.y)*UI.stroke_scale(c)

func close_key(c: Control,fn: Callable) -> void:
	var b := button(c,Rect2(c.size.x-59,10,48,49),fn,word("닫기","Close"))
	b.draw.connect(func():
		var inner := cap(b,Rect2(5,5,38,39),WHITE,19,UI.press_depth(b))
		for i in [-1,1]:
			var v := Vector2(5,5*i)
			b.draw_line(inner.get_center()-v,inner.get_center()+v,INK,2.0*UI.stroke_scale(b),true))

# Render at the same backing resolution as the play tab before scaling to mobile.
func label(c: Control,text: String,r: Rect2,px: float,color := INK,centered := true) -> void:
	var origin := Vector2(0,inset) if c==self else Vector2.ZERO
	c.draw_set_transform(origin+r.position,0,Vector2.ONE*0.5)
	UI.label(c,text,Rect2(Vector2.ZERO,r.size*2),px*2,color,centered)
	c.draw_set_transform(origin)


func gold_guide() -> String:
	return word("골드 획득 방법","Get gold")

func low_gold(c: Control,r: Rect2,summary: String,cost: int) -> void:
	box(c,r,Color("e3f6ff"),16)
	var x := r.position.x+10
	var y := r.position.y+3
	label(c,summary,Rect2(x,y,151,24),16,INK,false)
	label(c,word("골드 %s개 부족","Need %s gold")%Kit.commas(cost-GameState.gold),Rect2(x+152,y,143,24),17,Color("b43232"))
	box(c,Rect2(x,y+25,298,11),Color("43e1bd"),6,2)
	label(c,word("업그레이드 비용","Upgrade cost"),Rect2(x,y+39,170,24),16,INK,false)
	Kit.draw_tex(c,"coin.png",Rect2(x+217,y+41,20,20))
	label(c,Kit.commas(cost),Rect2(x+237,y+39,60,24),17)
