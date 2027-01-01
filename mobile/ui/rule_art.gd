extends RefCounted
## Artwork for the three survival rules, in the reference's 62 px coordinates.
const SHEET := preload("res://mobile/ui/rule_art.svg")
const TIDE := preload("res://mobile/coop/worlds/jelly_tide.svg")
const ROCK := Color("532331")
const CONFETTI := [Color("ff9661"),Color("ffb729"),Color("6886ff"),Color("ff7894")]
const POINTS := [Vector2(9,10),Vector2(53,26),Vector2(8,28),Vector2(52,9)]
var faces := preload("res://mobile/coop/hazard_faces.gd").new()
var time := 0.0

func advance(dt: float) -> void:
	time += dt
	faces.tick(dt)

func _layer(c: Control,index: int,dy := 0.0) -> void:
	var origin := Vector2(index%3,floori(index/3.0))*256+Vector2(4,4)
	c.draw_texture_rect_region(SHEET,Rect2(0,dy,62,62),Rect2(origin,Vector2(248,248)))

func paint(index: int,c: Control) -> void:
	_layer(c,index)
	match index:
		0:
			lava(c,36+3*cos(2*time),62,62,1.08)
			for v: Vector3 in [Vector3(17,22,2.6),Vector3(44,14,2),Vector3(38,28,1.4)]:
				_bubble(c,Vector2(v.x,v.y+1.4*cos(time*3+v.x)),v.z)
			_layer(c,3,1.4*cos(2*time))
			# Water reaches the bottom corners of the clipped tile.
			for side in [-1,1]:
				var center := Vector2(31+17*side,48)
				var mask := PackedVector2Array([center+Vector2(15*side,15)])
				for i in 13:
					var angle := i*PI/24
					mask.append(center+Vector2(side*cos(angle),sin(angle))*14)
				c.draw_colored_polygon(mask,Color.WHITE)
		1:
			jam(c,Vector2(9,9+1.5*sin(time*2)),44)
		2:
			for i in POINTS.size():
				var p: Vector2 = POINTS[i]
				c.draw_set_transform(p+Vector2(0,sin(time*3+p.x)),p.x+0.7)
				c.draw_line(Vector2(0,-2),Vector2(0,2),CONFETTI[i],2.6,true)
			c.draw_set_transform(Vector2.ZERO)
			_layer(c,4,0.8*sin(time*2))

func jam(c: Control,p: Vector2,width: float) -> void:
	# The guide has no players, so keep its idle eye movement.
	var phase := floorf(p.x / width) * 0.12
	var gaze := Vector2(0.6 * sin(faces.clock * TAU / 1.85 + phase), 1)
	faces.paint(c,Rect2(p,Vector2.ONE*width),true,gaze)

func _bubble(c: Control,p: Vector2,r: float) -> void:
	c.draw_circle(p,r+0.72,ROCK,true,-1,true)
	c.draw_circle(p,r,Color("ff9228"),true,-1,true)
	c.draw_circle(p-Vector2(0.5,0.8),r*0.42,Color("fff4ac"),true,-1,true)

func lava(c: Control,y: float,w: int,h: int,k: float) -> void:
	var rear := PackedVector2Array()
	var front := PackedVector2Array()
	for x in range(-2,w+5,3):
		var base := y+k*0.72*cos(x*0.34/k-time*2.5)
		var phase := x*0.18/k+time*2
		rear.append(Vector2(x,base+k*(1.5*sin(phase+2)-4)))
		front.append(Vector2(x,base+k*1.5*sin(phase)))
	var back := rear.duplicate()
	back.append_array(PackedVector2Array([Vector2(w+5,h+10),Vector2(-2,h+10)]))
	c.draw_colored_polygon(back,Color("f56b28"))
	c.draw_polyline(rear,ROCK,1.3*k,true)
	var body := front.duplicate()
	body.append_array(PackedVector2Array([Vector2(w+5,h+10),Vector2(-2,h+10)]))
	var colors := PackedColorArray()
	colors.resize(body.size())
	colors.fill(Color("ff9d32"))
	colors[-1] = Color("c72a30")
	colors[-2] = colors[-1]
	c.draw_polygon(body,colors)
	c.draw_polyline(front,ROCK,1.7*k,true)
	c.draw_polyline(Transform2D(0,Vector2(0,2*k))*front,Color("ffdd75"),2.6*k,true)
	for i in ceili(w/(33*k)):
		var x := (i+0.48)*33*k
		var dy := y+k*(9+3*sin(1+i*38)+cos(time+i))
		c.draw_texture_rect_region(TIDE,Rect2(x-14*k,dy-5*k,28*k,13*k),Rect2(66,109,148,67))
		var f := fposmod(i*0.39+time*0.54,1)
		_bubble(c,Vector2(x+7*k,y-k*17*f),k*(2+i%3)*minf(1,(1-f)*6))
