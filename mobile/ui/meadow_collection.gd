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
var dialog := UI.Dialog.new()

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


# The preview collapses independently of selection and modal state.
var compact := false
const FOLD_TIME := 0.235
var fold_amount := 0.0
var fold_card: Control
var fold_draw: Callable

func folding() -> bool:
	return fold_amount>0 and fold_amount<1

func fold_pose(node: Control,center: Vector2,base_scale: float) -> void:
	var k := fold_amount
	node.scale = Vector2.ONE*base_scale*(1-0.58*k)
	node.position = Vector2(86-40*k,71-39*k)-center*node.scale
	node.modulate.a = 1-smoothstep(0.56,0.73,k)
	node.visible = k<0.74

func paint_small_icon(_canvas: Control) -> void:
	pass

var fold_motion: Tween
var list_bottom := 0.0
var detail_key: Button
var expand_key: Button
var preview_key: Button
var _last_scroll := 0
var _shelf_layout: Callable

# Filter B. The real grid remains laid out and interactive throughout the transition.
const FILTER_TIME := 0.22
var filter_motion: Tween
var filter_x := 0.0
var filter_swell := 0.0
var filter_origin := 0
var filter_progress := 1.0
var filter_layer: Control
var filter_grid: GridContainer

func finish_filter(target: int) -> void:
	if filter_motion: filter_motion.kill()
	filter_x = target
	filter_swell = 0
	if is_instance_valid(filter_layer):
		filter_layer.hide()
		filter_layer.queue_free()
		filter_layer = null
		filter_grid.modulate.a = 1

func begin_filter(previous: int,target: int,list: ScrollContainer,items: GridContainer,buttons: Dictionary,paint: Callable,bar: Control) -> void:
	var start := filter_x
	finish_filter(target)
	if previous==target or UI.Motion._skip() or not is_visible_in_tree(): return
	filter_x = start
	filter_origin = previous
	filter_progress = 0.0
	filter_grid = items
	filter_layer = Control.new()
	filter_layer.mouse_filter = MOUSE_FILTER_IGNORE
	filter_layer.clip_contents = true
	add_child(filter_layer)
	move_child(filter_layer,list.get_index()+1)
	filter_layer.position = list.position
	filter_layer.size = list.size
	filter_rows(items,buttons,paint,true)
	items.modulate.a = 0
	filter_motion = create_tween()
	filter_motion.tween_method(func(t: float):
		var k := smoothstep(0,0.155,t)
		filter_progress = k
		filter_x = lerpf(start,float(target),k)
		filter_swell = sin(PI*k)
		bar.queue_redraw()
		if list.scroll_vertical!=0:
			finish_filter(target)
			return
		filter_layer.position = list.position
		filter_layer.size = list.size
		for tile in filter_layer.get_children():
			var base: Vector2 = tile.get_meta("base")
			var u := clampf((t-(0.03 if base.y>60 else 0.0))/0.19,0,1)
			if tile.get_meta("leaving"):
				var q := minf(1,u/0.28)
				tile.position.y = base.y-5*q
				tile.self_modulate.a = 1-smoothstep(0,1,q)
			else:
				var q := maxf(0,(u-0.28)/0.72)
				tile.position.y = base.y+10*pow(1-q,3)
				tile.self_modulate.a = smoothstep(0,1,q*1.8)
		,0.0,FILTER_TIME,FILTER_TIME)
	filter_motion.tween_callback(func():
		filter_motion = null
		finish_filter(target)
		bar.queue_redraw())

func filter_rows(items: GridContainer,buttons: Dictionary,paint: Callable,leaving: bool) -> void:
	if not is_instance_valid(filter_layer): return
	var index := 0
	for item in items.get_children():
		if not item.visible: continue
		var gap := Vector2(items.get_theme_constant("h_separation"),items.get_theme_constant("v_separation"))
		var pitch: Vector2 = item.custom_minimum_size+gap
		var pos := Vector2(index%items.columns,floorf(float(index)/items.columns))*pitch
		if leaving: pos = item.position+items.position
		index += 1
		if pos.y+pitch.y<=0 or pos.y>filter_layer.size.y+pitch.y: continue
		var tile := Control.new()
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.position = pos
		tile.size = item.custom_minimum_size
		tile.set_meta("base",pos)
		tile.set_meta("leaving",leaving)
		if item.has_meta("unlock"): tile.set_meta("unlock",item.get_meta("unlock"))
		tile.self_modulate.a = 1 if leaving else 0
		tile.draw.connect(paint.bind(tile,buttons.find_key(item)))
		filter_layer.add_child(tile)

func paint_filters(c: Control,y: float,keys: Array[Button],target: int,counts: Array,margin: int) -> void:
	var names := [word("전체","All"),word("보유","Owned"),word("미보유","Locked")]
	var selected := target
	if filter_motion and filter_progress<0.5: selected = filter_origin
	var active := filter_cap(c,y,keys[target])
	for i in 3:
		var text := "%s %d"%[names[i],counts[i]]
		keys[i].accessibility_name = text
		if i==selected: continue
		var alpha := smoothstep(0.78,1.0,absf(i-filter_x))
		if alpha>0:
			label(c,text,Rect2(18+118*i,y+3,118,39).grow(-margin),16,Color(MUTED,alpha))
	label(c,keys[selected].accessibility_name,active.grow(-margin),16,INK)

func filter_cap(c: Control,y: float,key: Button) -> Rect2:
	var r := Rect2(18+118*filter_x,y+3,118,39)
	r = r.grow_individual(4.72*filter_swell,-filter_swell,4.72*filter_swell,-filter_swell)
	return cap(c,r,YELLOW,19,UI.press_depth(key))

func bind_shelf(parent: Control, list: ScrollContainer, bottom: float, show_info: Callable, layout_fn: Callable) -> void:
	fold_card = Control.new()
	fold_card.mouse_filter = MOUSE_FILTER_IGNORE
	fold_card.draw.connect(func():
		if fold_draw.is_valid(): fold_draw.call())
	parent.add_child(fold_card)
	list_bottom = bottom
	_shelf_layout = layout_fn
	detail_key = button(parent,Rect2(),show_info,word("자세히 보기","Details"))
	expand_key = button(parent,Rect2(),unfold,word("미리보기 펼치기","Expand preview"))
	preview_key = button(parent,Rect2(),unfold,expand_key.accessibility_name)
	list.get_v_scroll_bar().value_changed.connect(_scroll_shelf)
	_set_fold(0.0)

func _scroll_shelf(value: float) -> void:
	var previous := _last_scroll
	_last_scroll = roundi(value)
	if not compact and value > 8 and value > previous and is_visible_in_tree():
		_fold_to(true)
	elif compact and value<=0 and previous>0:
		unfold()

func unfold() -> void:
	_fold_to(false)

func _fold_to(small: bool) -> void:
	if compact == small: return
	compact = small
	if fold_motion: fold_motion.kill()
	var target := 1.0 if small else 0.0
	var distance := absf(target-fold_amount)
	if UI.Motion._skip() or distance<0.001:
		_set_fold(target)
		return
	var start := fold_amount
	fold_motion = create_tween()
	fold_motion.tween_method(func(t: float): _set_fold(lerpf(start,target,smoothstep(0,1,t))),
		0.0,1.0,FOLD_TIME*sqrt(distance))

func _set_fold(amount: float) -> void:
	fold_amount = clampf(amount,0,1)
	fold_card.visible = folding()
	if not folding(): fold_draw = Callable()
	_shelf_layout.call()
	queue_redraw()

func shelf_layout(origin: float, expanded: float, list: ScrollContainer, keys: Array[Button]) -> float:
	var y := roundf(lerpf(expanded,75.0,fold_amount))+origin
	for i in 3:
		keys[i].position.y = y
	list.position.y = inset + y - origin + 84 + 57
	list.size.y = maxf(72,list_bottom-list.position.y)
	var small := fold_amount>=0.72
	detail_key.visible = small or fold_amount<0.2
	expand_key.visible = small
	preview_key.visible = small
	expand_key.position = Vector2(327,origin+6)
	expand_key.size = Vector2(48,54)
	preview_key.position = Vector2(15,origin+4)
	preview_key.size = Vector2(63,57)
	detail_key.position = Vector2(212,origin+9) if small else Vector2(180,origin+85)
	detail_key.size = Vector2(113,48) if small else Vector2(184,46)
	return y

# Comparison B uses the same progress in both directions, including interrupted taps.
const COMPARE_TIME := 0.235
var compare_mix := 0.0
var compare_motion: Tween

func reset_comparison(paired: bool) -> void:
	if compare_motion: compare_motion.kill()
	compare_motion = null
	compare_mix = float(paired)

func animate_comparison(paired: bool,paint: Callable) -> void:
	var start := compare_mix
	reset_comparison(paired)
	var target := compare_mix
	if UI.Motion._skip() or is_equal_approx(start,target):
		paint.call()
		return
	compare_mix = start
	paint.call()
	compare_motion = create_tween()
	compare_motion.tween_method(func(t: float):
		compare_mix = lerpf(start,target,smoothstep(0,1,t))
		paint.call(),0.0,1.0,COMPARE_TIME*sqrt(absf(target-start)))
	compare_motion.tween_callback(func(): compare_motion = null)

# C: retire the previous preview, then land the new one with two glints.
const SWAP_TIME := 0.32
var swap_t := 1.0
var swap_old := ""
var swap_tween: Tween
var swap_title := ""
var swap_sub := ""
var last_title := ""
var last_sub := ""

func swap_preview(previous: String, enabled := true) -> void:
	if swap_tween: swap_tween.kill()
	swap_old = previous
	swap_title = last_title
	swap_sub = last_sub
	if previous=="" or not enabled or UI.Motion._skip():
		swap_frame(1.0)
		return
	swap_frame(0.0)
	swap_tween = create_tween()
	swap_tween.tween_method(swap_frame,0.0,1.0,SWAP_TIME)

func swap_frame(t: float) -> void:
	swap_t = t
	queue_redraw()

func swap_in() -> float:
	return clampf((swap_t-0.2)/0.8,0,1)

func swap_out() -> float:
	return minf(1,swap_t/0.34)

func swap_stars(c: Control,center: Vector2,spread: float,ratio := 1.0) -> void:
	if swap_t<=0.42 or swap_t>=1: return
	var q := (swap_t-0.42)/0.58
	var r := 10*ratio*sin(PI*q)
	for side in [-1,1]:
		var at := center+Vector2(side*(spread+14*q),side*12-24*q)*ratio
		var points := PackedVector2Array()
		for i in 8:
			var v := Vector2.RIGHT.rotated(i*PI/4)
			points.append(at+v*Vector2(1,1.2)*r*(0.3 if i%2 else 1.0))
		c.draw_colored_polygon(points,YELLOW)
		points.append(points[0])
		c.draw_polyline(points,WHITE,minf(r,1.6),true)

func shelf_card(c: Control,y: float,title: String,sub: String,count: String,action: String,tint: Color) -> void:
	detail_key.accessibility_name = action
	if folding():
		var k := fold_amount
		var small := k>=0.47
		var q := smoothstep(0.47,0.92,k)
		var ratio := 0.88+0.12*q if small else 1-0.31*k
		var pivot := Vector2(195,33) if small else Vector2(272,71)
		var shift := Vector2(0,9*(1-q)) if small else Vector2(12,-40)*k
		fold_card.position = Vector2(0,y+(inset if c==self else 0))+pivot*(1-ratio)+shift
		fold_card.scale = Vector2.ONE*ratio
		fold_card.modulate.a = q if small else 1-smoothstep(0,0.5,k)
		fold_draw = draw_card.bind(fold_card,0,title,sub,count,action,tint,small)
		fold_card.queue_redraw()
		return
	draw_card(c,y,title,sub,count,action,tint,fold_amount==1)

func draw_card(c: Control,y: float,title: String,sub: String,count: String,action: String,tint: Color,small: bool) -> void:
	if small:
		box(c,Rect2(14,y,362,66),WHITE,16,2,Color("badcff"))
		label(c,title,Rect2(78,y+5,129,29),19,INK,false)
		label(c,sub,Rect2(78,y+33,130,23),14,MUTED,false)
		face(c,Rect2(212,y+9,113,48),action,tint,16)
		label(c,"▼",Rect2(328,y+8,45,46),16)
		if c==fold_card and fold_amount>=0.72: paint_small_icon(c)
		return
	box(c,Rect2(169,y+2,207,139),WHITE,18,2,Color("badcff"))
	box(c,Rect2(219,y+11,107,25),Color("e2f2ff"),13)
	label(c,count,Rect2(222,y+11,101,25),15,MUTED)
	last_title = title
	last_sub = sub
	var elapsed := swap_t*SWAP_TIME
	var outgoing := elapsed<0.055
	var alpha := 1.0-elapsed/0.055 if outgoing else minf(1,(elapsed-0.055)/0.075)
	label(c,swap_title if outgoing else title,Rect2(177,y+37,191,28),23,Color(INK,alpha))
	label(c,swap_sub if outgoing else sub,Rect2(176,y+63,193,21),15,Color(MUTED,alpha))
	face(c,Rect2(180,y+85,184,46),action+"  ›",tint,18)
