extends RefCounted
## Keep a separate transition per tab. Repaints and tab swipes are not new events.
const Motion := preload("res://core/scripts/ui_motion.gd")
const Kit := preload("res://core/scripts/ui_kit.gd")
var counts := {}
var effects := {}

func paint(host: Control, kind: String, count: int, pos: Vector2, outer: float, inner: float) -> void:
	var old := int(counts.get(kind,count))
	counts[kind] = count
	if old!=count and (count==0 or count>old):
		if effects.has(kind):
			effects[kind].tween.kill()
			effects.erase(kind)
		if not Motion._skip():
			var tw := host.create_tween()
			effects[kind] = {"tween":tw,"u":0.0,"repeat":old>0 and count>0}
			tw.tween_method(func(value: float):
				effects[kind].u = value
				host.queue_redraw(),0.0,1.0,0.35)
			tw.tween_callback(func():
				effects.erase(kind)
				host.queue_redraw())
	var k := 1.0 if count>0 else 0.0
	if effects.has(kind):
		var u := float(effects[kind].u)
		var ease := 1.0-pow(1.0-u,3)
		var fade := 1.0-smoothstep(0.0,1.0,u)
		var ring := Color("ff6755",fade)
		if count==0:
			k = fade
			ring = Color("7edbff",fade)
		elif effects[kind].repeat:
			k = 1.0+0.38*sin(PI*u)
		else:
			k = 1.0-pow(maxf(0,1.0-u*1.7),3)+0.25*sin(PI*u)
		host.draw_circle(pos,outer*(1.6+1.8*ease),ring,false,outer*0.4,true)
	if k>0:
		host.draw_circle(pos,outer*k,Kit.WHITE,true,-1,true)
		host.draw_circle(pos,inner*k,Kit.RED,true,-1,true)
