extends "res://mobile/ui/meadow_popup.gd"
## Common button sizes on the 390-wide reference canvas.
const FULL := 318
const HALF := 155
const FOOT := 55
const WHITE := Color("fcfeff")
const WARN := Color("ff8d79")
const GHOST := Color("fff3ed")
const DANGER := Color("ab3829")

func _key(r: Rect2,label: String,fn: Callable,col := WHITE,px := 17,rad := 13,art := Callable()) -> Button:
	var b := _hit(r,fn)
	b.draw.connect(func():
		var down := b.button_pressed and not b.disabled
		var depth := 0 if down or b.disabled else (6 if r.size.y>=FOOT else 5)
		var y := 3 if down else 0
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
		_box(b,inner,Color("dfe9f3") if b.disabled else (col.darkened(0.06) if down else col),roundi(rad-line))
		if not b.disabled and not down:
			var sr := minf(rad-5,10)
			b.draw_arc(Vector2(6+sr,6+sr),sr,PI,1.5*PI,12,Color("ffffffbb"),2,true)
		var cy := inner.get_center().y
		if label!="":
			_txt(b,label,4,cy,w-8,px,Color("697f9b") if b.disabled else edge,true)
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
	hit.button_down.connect(func(): x.set_pressed_no_signal(true);x.queue_redraw())
	hit.button_up.connect(func(): x.set_pressed_no_signal(false);x.queue_redraw())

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
