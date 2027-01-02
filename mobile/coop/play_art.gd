extends RefCounted
## Portrait play B. Drawing only; TouchPad and TouchButton still dispatch inputs.
const Kit := preload("res://core/scripts/ui_kit.gd")
const TILES := preload("res://core/scripts/sky_race.gd").TILES
const Ink := Color("102545")


# Offline web comparison. The controls and their touch regions never move.
const DEFAULT_BUTTON := 2
const MIN_PRESS_TIME := 0.075
static var button_mode := DEFAULT_BUTTON
const DEFAULT_LANDING := 2
static var landing_mode := DEFAULT_LANDING
const DEFAULT_JUMP := 2
static var jump_mode := DEFAULT_JUMP
const DEFAULT_RUN := 2
static var run_mode := DEFAULT_RUN
const DEFAULT_IDLE := 4
static var idle_mode := DEFAULT_IDLE
static var fall_mode := 0
const DEFAULT_FLICK := 2
static var flick_mode := DEFAULT_FLICK
const DEFAULT_CHARGE := 5
static var charge_mode := DEFAULT_CHARGE
const DEFAULT_HEIGHT := 4
static var height_mode := DEFAULT_HEIGHT
static var height_replay := 0

static func _pulse(t: float, duration: float) -> float:
	return sin(PI * clampf(t / duration, 0.0, 1.0))

# Visual hold only. Never extend the action or light the previous direction on reversal.
static func _show_press(node: Control, dir: int, down: bool) -> bool:
	if down or button_mode != DEFAULT_BUTTON:
		return down
	if dir != 0 and node.call("_lit", -dir):
		return false
	var age := float(node.get("_t_kick")[dir]) if dir else float(node.get("_t_press"))
	return age + 0.000001 < MIN_PRESS_TIME


static func _animate(node: Control, c: Vector2, dir: int, down: bool) -> float:
	if button_mode == 0:
		return 0.0
	var p := float(node.get("_t_kick")[dir]) if dir else float(node.get("_t_press"))
	var r := float(node.get("_t_up")[dir]) if dir else float(node.get("_t_release"))
	var hold := 1.0 if down else 0.0
	var sx := 1.0
	var sy := 1.0
	var shift := 0.0
	match button_mode:
		1:
			var k := 0.035 * hold + 0.045 * _pulse(p, 0.09) - 0.045 * _pulse(r - 0.04, 0.15)
			sx -= k
			sy -= k
		2:
			var release_age := minf(r, p - MIN_PRESS_TIME)
			var push := 0.099 * (0.55 * hold + _pulse(p, 0.129)) - 0.066 * _pulse(release_age, 0.15)
			if dir != 0 and node.call("_lit", -dir):
				push = 0.0
			sx += push * 0.26
			sy -= push
			shift = push * 30.0
		3:
			var kick := _pulse(p, 0.17)
			shift = 8.0 * kick + 3.0 * hold - 3.0 * _pulse(r - 0.1, 0.13)
			sx += 0.07 * _pulse(r - 0.05, 0.15) - 0.055 * hold
			sy = sx
	var scale := Vector2(sx, sy)
	node.draw_set_transform(c * (Vector2.ONE - scale), 0, scale)
	return shift

static func _charge_flash(node: Control, c: Vector2, r: float, age: float) -> void:
	if age >= 0.4:
		return
	var t := age / 0.4
	var fade := 1.0 - t * t
	if charge_mode == 1:
		node.draw_arc(c, r * (0.88 + t * 0.22), 0, TAU, 64, Color(0.32, 0.82, 1.0, fade), r * 0.105, true)
		node.draw_arc(c, r * (0.87 + t * 0.22), 0, TAU, 64, Color(1, 1, 1, fade), r * 0.045, true)
	elif charge_mode in [3,4]:
		for j in 3:
			var phase := clampf((age - 0.045 * j) / 0.30, 0.0, 1.0)
			var radius := r * (0.27 - 0.045 * j) * sin(PI * phase)
			if radius < 0.2:
				continue
			var at := c + Vector2.from_angle(-0.88 + j * 2.1) * r * (0.68 + 0.32 * phase)
			for k in 4:
				var axis := Vector2.from_angle(k * PI * 0.5 + phase * 0.48)
				var wing := axis.orthogonal() * radius * 0.32
				node.draw_colored_polygon(PackedVector2Array([at+axis*radius, at+wing, at-wing]), Color("ffd039"))
			node.draw_circle(at, radius * 0.22, Color.WHITE, true, -1, true)


static func paint(node: Control) -> void:
	var size := node.size
	match node.name:
		&"Deck":
			node.draw_rect(Rect2(Vector2.ZERO, size), Color("e5effc"))
			node.draw_rect(Rect2(0, 0, size.x, 4), Color("375577"))
		&"MovePad":
			for dir in [-1, 1]:
				var pos := Vector2.ZERO if dir == -1 else Vector2(size.x * 90 / 172, 0)
				var key := Rect2(pos, Vector2(size.x * 82 / 172, size.y))
				_key(node, key, dir, node.call("_lit", dir))
		&"JumpButton":
			_key(node, Rect2(Vector2.ZERO, size), 0, node.get("touch_index") != -1)
		&"MenuButton":
			pause_mark(node,size*0.5,minf(size.x,size.y)*0.46,true,node.get("touch_index")!=-1)
		&"SkillButton":
			_skill(node)


# 144 B1. All dimensions are relative to the current touch radius.
static var _timer_face: GradientTexture2D

static func _timer(node: Control, c: Vector2, r: float, left: float, fraction: float) -> void:
	if _timer_face == null:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color("344474"), Color("151e48")])
		_timer_face = GradientTexture2D.new()
		_timer_face.gradient = ramp
		_timer_face.width = 192
		_timer_face.height = 192
		_timer_face.fill_from = Vector2(0.5, 0.0)
		_timer_face.fill_to = Vector2(0.5, 1.0)
	var u := r / 54.55
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for j in 64:
		var dir := Vector2.from_angle(TAU * j / 64.0)
		pts.append(c + dir * (43.8 * u))
		uv.append(Vector2(0.5,0.5) + dir * 0.5)
	node.draw_colored_polygon(pts, Color.WHITE, uv, _timer_face)
	var seconds := ceili(left)
	var urgent := seconds <= 3
	var gold := Color("ffe044")
	var start := -PI * 0.5
	var end := start + TAU * clampf(1.0 - fraction, 0.0, 1.0)
	var ring := 46.2 * u
	node.draw_arc(c,ring,0,TAU,80,Color("413073"),8.6*u,true)
	if end > start + 0.0001:
		var tint := gold if urgent else Color("68f1dc")
		node.draw_arc(c,ring,start,end,80,tint,5.7*u,true)
		node.draw_circle(c + Vector2.UP * ring, 2.85*u, tint, true, -1, true)
	node.draw_circle(c + Vector2.from_angle(end)*ring,3.3*u,Color.WHITE,true,-1,true)
	node.draw_arc(c,39.8*u,3.98,5.4,24,Color("ffffff2d"),2.1*u,true)
	var pulse := _pulse(seconds-left,0.19) * (0.09 if urgent else 0.045)
	var font := Kit.font_extra()
	var fs := maxi(1,roundi((41 if seconds >= 10 else 48) * u * (1.0+pulse)))
	var txt := str(seconds)
	var width := font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	var pos := c + Vector2(-width*0.5,(font.get_ascent(fs)-font.get_descent(fs))*0.5)
	node.draw_string(font,pos+Vector2(0,2.5*u),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("0c1435"))
	node.draw_string(font,pos,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,gold if urgent else Color.WHITE)

static func _ready_stars(node: Control, center: Vector2, r: float, age: float) -> void:
	for i in 2:
		var f := clampf((age - 0.02 - 0.04*i)/0.24,0.0,1.0)
		var radius := r * (0.263 - 0.035*i) * sin(PI*f)
		if radius < 0.2:
			continue
		var at := center + Vector2.from_angle(-0.88 + i*PI) * r * (0.67 + 0.34*f)
		var star := PackedVector2Array()
		for k in 8:
			var dir := Vector2.from_angle(k*PI/4.0 + f*0.48)
			star.append(at + dir * radius * (1.0 if k%2 == 0 else 0.24))
		node.draw_colored_polygon(star,Color("ffce30"))
		star.append(star[0])
		node.draw_polyline(star,Color("362267"),0.03025*r,true)
		node.draw_circle(at,0.22*radius,Color.WHITE,true,-1,true)

static func _skill(node: Control) -> void:
	var r := minf(node.size.x,node.size.y)*0.5
	var c := node.size*0.5
	var down := _show_press(node, 0, node.get("touch_index") != -1)
	var shift := _animate(node,c,0,down)
	node.draw_circle(c,r,Color("34265c"),true,-1,true)
	node.draw_circle(c,r*0.94,Color("7042ad"),true,-1,true)
	c.y += r * (0.03 if down else -0.06)
	node.draw_circle(c,r*0.90,Color("b692fb"),true,-1,true)
	var left := float(node.get("cool_left"))
	if left > 0.0:
		_timer(node,c,r,left,float(node.get("cool")))
	else:
		node.draw_circle(c,r*0.81,Color("e4d6ff"),true,-1,true)
		var age := float(node.get("_t_ready"))
		var zoom := 1.0
		if charge_mode == DEFAULT_CHARGE and age < 0.30:
			var f := age / 0.30
			zoom = 1.0 - 0.85*pow(1.0-f,2)*cos(PI*1.75*f)
			shift += 3.0*65.0/54.55*_pulse(age,0.20)
		elif charge_mode != DEFAULT_CHARGE and not down:
			# Preserve the earlier charge comparison tool.
			if charge_mode in [2,4] and age < 0.4:
				var pop := _pulse(age,0.22) - 0.28*_pulse(age-0.22,0.16)
				zoom += 0.16*pop
				shift += 0.12*65.0*pop
		var tex := Kit.tex(node.get("art"))
		if tex != null:
			var half := Vector2.ONE * r * 0.74 * zoom
			node.draw_texture_rect(tex,Rect2(c-half-Vector2(0,shift*r/65.0),half*2),false)
		if charge_mode == DEFAULT_CHARGE and age < 0.30:
			_ready_stars(node,node.size*0.5,r,age)
		elif charge_mode != DEFAULT_CHARGE and not down:
			_charge_flash(node,node.size*0.5,r,age)
	node.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if node.has_meta("fish_pop"):
		_fish_reward(node,r)

static func _fish_reward(node: Control,r: float) -> void:
	var t := float(node.get_meta("fish_pop"))
	var c := node.size*0.5
	var fade := 1.0-smoothstep(0.72,0.94,t)
	var pulse := sin(PI*clampf((t-0.18)/0.52,0,1))
	var glow := Color("63ffda",fade)
	var gold := Color("ffe445",fade)
	var edge := Color("0b173c",fade)
	var font := preload("res://shared/assets/fonts/Paperlogy-8ExtraBold.ttf")
	node.draw_arc(c,r*(1.01+0.065*pulse),0,TAU,44,edge,r*0.16,true)
	node.draw_arc(c,r*(1.01+0.065*pulse),0,TAU,44,gold if pulse>0.4 else glow,r*0.094,true)
	for i in 8:
		var d := Vector2.from_angle(i*PI/4+t*0.5)
		var point := c+d*r*(1.03+pulse*0.22)
		if pulse>0.05:
			node.draw_line(point,point+d*r*0.18*pulse,gold,r*0.065,true)
	var w := r*3.4
	var y := c.y-r*(1.70+0.14*pulse)
	var p := Vector2(c.x-w*0.5,y)
	var rc := Rect2(p.x,y-r*0.49,w,r*0.98)
	Kit.round_rect_outline(node,rc,edge,roundi(r*0.43),maxi(2,roundi(r*0.065)),glow)
	var ko := TranslationServer.get_locale().get_slice("_", 0) == "ko"
	var seconds := node.tr("COOP_SEC").format({"n": node.get_meta("fish_count", 1)})
	var text := ("장비 −" if ko else "−") + seconds
	if bool(node.get_meta("fish_ready")):
		text = "준비!" if ko else "OK!"
	node.draw_string(font,p+Vector2(0,r*0.23),text,HORIZONTAL_ALIGNMENT_CENTER,w,int(r*0.65),gold)




static func _key(node: Control, box: Rect2, dir: int, down: bool) -> void:
	down = _show_press(node, dir, down)
	var shift := _animate(node, box.get_center(), dir, down)
	var jump := dir == 0
	var u := minf(box.size.x, box.size.y) / 80.0
	var border := Color("819dc4") if not jump else Ink
	var radius := int(18 * u)
	var outline := maxi(2, int(2 * u))
	Kit.round_rect_outline(node, box, Color("c77815") if jump else Color("9eb5d2"), radius, outline, border)
	var face := box
	face.size.y -= 5 * u
	if down:
		face.position.y += 4 * u
	var fill := Color("ffd239") if jump else Color("fcfeff")
	Kit.round_rect_outline(node, face, fill.darkened(0.12) if down else fill, radius, outline, border)
	var c := face.get_center()
	var axis := Vector2.UP if jump else Vector2(dir, 0)
	c += axis * shift * u
	if shift > 4:
		for side: int in [-1, 1]:
			var a := axis.orthogonal() * 7 * side - axis * 15
			_stroke(node, c, a, a - axis * shift, u, 3)
	if jump:
		_stroke(node, c, Vector2(-16, 0), Vector2(0, -15), u)
		_stroke(node, c, Vector2(16, 0), Vector2(0, -15), u)
		_stroke(node, c, Vector2(0, -15), Vector2(0, 18), u)
		_stroke(node, c, Vector2(-10, -24), Vector2(10, -24), u, 4)
	else:
		for dy in [-15, 15]:
			_stroke(node, c, Vector2(-8 * dir, dy), Vector2(8 * dir, 0), u)
	node.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


static func _stroke(node: Control, c: Vector2, a: Vector2, b: Vector2, u: float, w := 8.0) -> void:
	node.draw_line(c + a * u, c + b * u, Ink, w * u, true)
	for p: Vector2 in [a, b]:
		node.draw_circle(c + p * u, w * u * 0.5, Ink, true, -1, true)

# The current value is always drawn immediately, including rapid multi-floor gains.
static func height_style(previous: int, value: int) -> int:
	if height_mode != DEFAULT_HEIGHT:
		return height_mode
	if value <= 0:
		return 0
	return 3 if value % 10 == 0 or (previous >= 0 and floori(value / 10.0) > floori(previous / 10.0)) else 1

static func paint_height(node: Control, origin: Vector2, u: float, value: int, age: float, style := -1) -> void:
	if style < 0:
		style = height_style(value - 1, value)
	var ink := Color("111c50")
	Kit.round_rect(node, Rect2(origin + Vector2(152, 6) * u, Vector2(145, 52) * u), Color("dceaff"), roundi(13 * u))
	var center := origin + Vector2(224.5, 41) * u
	Kit.text(node, node.tr("SOLO_HUD_CURRENT"), origin + Vector2(224.5, 23) * u, roundi(13.0 * u), Color("28487b"), true, 1, 137 * u)
	var label := str(value)
	var pulse := _pulse(age, 0.38) if style != 0 and age < 0.38 else 0.0
	var pos := origin + Vector2(224.5, 51) * u
	var scale := 1.0
	if style == 1:
		scale += 0.15 * pulse
	elif style == 2:
		pos.y -= 3.5 * u * pulse
		ink = ink.lerp(Color("315de0"), pulse)
	elif style == 3:
		ink = ink.lerp(Color("a95400"), pulse)
	if scale != 1.0:
		node.draw_set_transform(center * (1.0 - scale), 0.0, Vector2.ONE * scale)
	var width := Kit.text(node, label, pos, roundi(25 * u), ink, true, 1, (132.0 if pulse == 0.0 else 96.0) * u)
	if scale != 1.0:
		node.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if pulse < 0.01:
		return
	for side: int in [-1,1]:
		var at := center + Vector2(side * (width * 0.5 + 11 * u), 0)
		if style == 2:
			at.y += (5 - age * 30) * u
			var blue := Color("4074e4")
			blue.a = pulse
			for sign_x: int in [-1,1]:
				node.draw_line(at + Vector2(0,-3)*u, at + Vector2(sign_x * 4,1)*u, blue, 2.4*u, true)
		elif style == 3:
			for j in 2:
				var point := at + Vector2(side * 6 * j, 8 * j - 4) * u
				var radius := (6.5 - j * 2.5) * u * pulse
				for k in 4:
					var axis := Vector2.from_angle(k * PI * 0.5 + age * side)
					var wing := axis.orthogonal() * radius * 0.3
					node.draw_colored_polygon(PackedVector2Array([point + axis * radius, point + wing, point - wing]), Color("ffb722"))

# The menu button and its status badge share the same glyph.
static func pause_mark(c: Control,p: Vector2,r: float,raised := false,down := false) -> void:
	var ink := Color("091445")
	var u := r/16.0
	var depth := (2.0 if raised else 0.6)*u
	var face := p+Vector2(0,depth if down else -depth*0.45)
	c.draw_circle(p+Vector2(0,depth),r,ink,true,-1,true)
	c.draw_circle(face,r,ink,true,-1,true)
	c.draw_circle(face,r-2*u,Color("ffa916"),true,-1,true)
	var lift := (0.0 if down else (1.6 if raised else 1.0))*u
	face.y -= lift
	c.draw_circle(face,r-2*u-lift,Color("ffd121" if down else "ffe22a"),true,-1,true)
	if raised and not down:
		c.draw_arc(face,10.8*u,3.6,4.4,12,Color.WHITE,1.6*u,true)
	for dx in [-4,4]:
		Kit.round_rect(c,Rect2(face+Vector2(dx-2,-6.5)*u,Vector2(4,13)*u),ink,roundi(1.6*u))
