extends "res://mobile/ui/meadow_popup.gd"
## Common button sizes on the 390-wide reference canvas.
const FULL := 318
const HALF := 155
const FOOT := 55
const WHITE := Color("fcfeff")
const WARN := Color("ff8d79")
const GHOST := Color("fff3ed")
const DANGER := Color("ab3829")

# Separate sort/filter buttons change state immediately. Only the list fades.
const LIST_FADE := 0.14
var _list_tween: Tween
var _outgoing: ScrollContainer

# Joined tabs have a separate moving face so their input rectangles never move.
var _switch_motion: Tween
var _tab_face: Control

func _joined_tabs(labels: Array,selected: int,rect: Rect2,pitch: int,choose: Callable,disabled := -1) -> void:
	_tab_face = Control.new()
	_tab_face.position = rect.position+Vector2(selected*pitch,0)
	_tab_face.size = rect.size
	_tab_face.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(_tab_face)
	var face := _tab_face
	for i in labels.size():
		var b := _hit(Rect2(rect.position+Vector2(i*pitch,0),rect.size),choose.bind(i),face if i==selected else null)
		b.disabled = i==disabled
		b.accessibility_name = labels[i]
		if i==selected:
			face.draw.connect(func():
				var dy := 2.7*M.press_depth(b)
				var line := M.action_line(b.size.y)*M.stroke_scale(b)
				var inner := Rect2(0,dy,b.size.x,b.size.y-dy)
				_box(face,inner,INK,16)
				inner = inner.grow(-line)
				_box(face,inner,Color("ffa916"),roundi(16-line))
				inner.size.y -= 5-dy
				_box(face,inner,SUN,roundi(16-line))
				face.draw_arc(Vector2(16,16+dy),10,PI,1.5*PI,12,Color("ffffffbb"),2,true))
		b.draw.connect(func():
			var y := (b.size.y-5)*0.5+2.7*M.press_depth(b) if i==selected else floorf(b.size.y*0.5-0.5)+2*M.press_depth(b)
			var inset := 4 if i==selected else 3
			_txt(b,labels[i],inset,y,b.size.x-inset*2,18,MUTED if b.disabled else INK,true))

func _clear_switch(keep: Array) -> void:
	if _switch_motion:
		_switch_motion.custom_step(1.0)
		_switch_motion = null
	_tab_face = null
	for child in panel.get_children():
		if child in keep:
			child.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
			child.process_mode = PROCESS_MODE_DISABLED
		else:
			child.hide()
			child.queue_free()

func _switch_content(old: Array,current: Array,travel: float,duration: float,fade_header := false) -> void:
	if old.is_empty():
		return
	# Place the retired content above the new sheet and below the new controls.
	for item in old:
		panel.move_child(item,current[0].get_index()-1)
	var face := _tab_face
	var target := face.position.x if face else 0.0
	var offset := Vector2.RIGHT*signf(travel) if travel!=0 else Vector2.DOWN
	var origins := {}
	for node in old+current:
		origins[node] = node.position
	var step := func(time: float):
		var u := time/duration
		if face:
			face.position.x = target-travel*(1.0-smoothstep(0.0,0.155,time))
		for node in old:
			if fade_header and node==old[0]:
				node.modulate.a = 1.0-smoothstep(0.0,0.52,u)
				continue
			node.modulate.a = 1.0-smoothstep(0.0,0.42,u)
			node.position = origins[node]-offset*9.0*smoothstep(0.0,0.42,u)
		for node in current:
			if fade_header and node==current[0]:
				node.modulate.a = smoothstep(0.16,0.69,u)
				continue
			node.modulate.a = smoothstep(0.25,0.81,u)
			if node is ScrollContainer:
				node.get_child(0).mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED if u<0.55 else MOUSE_BEHAVIOR_INHERITED
			if not node is Button and node!=face:
				node.position = origins[node]+offset*12.0*pow(1.0-clampf((u-0.25)/0.75,0,1),3)
	step.call(0.0)
	_switch_motion = create_tween()
	_switch_motion.tween_method(step,0.0,duration,duration)
	_switch_motion.tween_callback(func():
		for item in old:
			item.hide()
			item.queue_free()
		_switch_motion = null)

func _clear_list_panel(previous: ScrollContainer = null) -> void:
	if _list_tween:
		_list_tween.kill()
		_list_tween = null
	_outgoing = null
	for child in panel.get_children():
		if child == previous and not M.Motion._skip():
			_outgoing = previous
			previous.modulate.a = 1.0
			previous.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
			previous.process_mode = PROCESS_MODE_DISABLED
		else:
			child.hide()
			child.queue_free()

func _fade_list(current: ScrollContainer) -> void:
	if not is_instance_valid(_outgoing):
		return
	panel.move_child(_outgoing,current.get_index()-1)
	current.modulate.a = 0.0
	# Let the scroll container absorb taps until the new row actions are visible.
	var content := current.get_child(0) as Control
	content.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_list_tween = create_tween()
	_list_tween.tween_method(func(t: float):
		var k := smoothstep(0.0,1.0,t)
		_outgoing.modulate.a = 1.0-k
		current.modulate.a = k
		if k >= 0.5:
			content.mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
	,0.0,1.0,LIST_FADE)
	_list_tween.tween_callback(func():
		_outgoing.queue_free()
		_outgoing = null
		_list_tween = null)

func _key(r: Rect2,label: String,fn: Callable,col := WHITE,px := 17,rad := 13,art := Callable()) -> Button:
	var b := _hit(r,fn)
	b.draw.connect(func():
		var y := M.press_depth(b)*(5.0 if r.size.y>=FOOT else 2.7)
		var zoom := float(b.get_meta("selection_zoom",1.0))
		if zoom!=1.0:
			b.draw_set_transform(r.size*0.5*(1.0-zoom),0,Vector2.ONE*zoom)
		var depth := 0.0 if b.disabled else (6 if r.size.y>=FOOT else 5)-y
		var rim := Color("b3cfed")
		if col==SUN: rim = Color("ffa916")
		if col==CYAN: rim = Color("08b6dc")
		if col==WARN: rim = Color("da4a39")
		if col==GHOST: rim = Color("ffcbb9")
		var line := M.action_line(r.size.y)*M.stroke_scale(b)
		var h := r.size.y-y
		var w := r.size.x
		var edge := DANGER if col==GHOST else INK
		_box(b,Rect2(0,y,w,h),Color("aabed5") if b.disabled else edge,rad)
		var inner := Rect2(line,y+line,w-2*line,h-2*line)
		_box(b,inner,rim,roundi(rad-line))
		inner.size.y -= depth
		_box(b,inner,Color("dfe9f3") if b.disabled else col,roundi(rad-line))
		if not b.disabled:
			var sr := minf(rad-5,10)
			b.draw_arc(Vector2(6+sr,6+sr+y),sr,PI,1.5*PI,12,Color("ffffffbb"),2,true)
		var cy := inner.get_center().y
		if label!="":
			_txt(b,label,4,cy,w-8,px,Color("697f9b") if b.disabled else edge,true,zoom)
		if art.is_valid():
			art.call(b,cy))
	return b

func _sheet(title: String,h: int) -> void:
	panel.size = Vector2(354,h)
	_fit()
	_plate(Rect2(Vector2.ZERO,panel.size),func(c):
		_box(c,Rect2(0,3,354,h),INK,28)
		_box(c,Rect2(0,0,354,h),Color("b9e5ff"),28,3)
		_box(c,Rect2(3,3,348,h-13),Color.WHITE,25)
		_txt(c,title,50,34,254,26,INK,true))
	var x := _key(Rect2(300,15,38,39),"",close,WHITE,18,19,func(b,y):
		for i in [-1,1]:
			var d := Vector2(5,5*i)
			b.draw_line(Vector2(19,y)-d,Vector2(19,y)+d,INK,2.0*M.stroke_scale(b),true))
	x.toggle_mode = true
	# Expand the touch target without enlarging the painted disc.
	var hit := _hit(Rect2(295,10,48,49),close)
	hit.button_down.connect(func(): x.button_down.emit())
	hit.button_up.connect(func(): x.button_up.emit())

func _footer(label: String,fn: Callable,col := SUN) -> Button:
	return _key(Rect2(18,panel.size.y-80,FULL,FOOT),label,fn,col,21,16)

func _pair(label: String,fn: Callable,col := SUN) -> Button:
	_key(Rect2(18,panel.size.y-80,HALF,FOOT),tr("UI_CANCEL"),close,WHITE,19,16)
	return _key(Rect2(181,panel.size.y-80,HALF,FOOT),label,fn,col,19,16)

func _gamepad(c: Control,p: Vector2) -> void:
	_box(c,Rect2(p-Vector2(12,8),Vector2(24,17)),Color("bb9aff"),7,2)
	c.draw_line(p-Vector2(8,0),p-Vector2(1,0),INK,2)
	c.draw_line(p-Vector2(4.5,3.5),p-Vector2(4.5,-3.5),INK,2)
	for d in [Vector2(4,1),Vector2(7,-2)]:
		c.draw_circle(p+d,1.4,INK)

func _action_key(r: Rect2,label: String,fn: Callable,col := SUN) -> Button:
	return _key(r,label,fn,col,21 if r.size.x==FULL else 19,16)
