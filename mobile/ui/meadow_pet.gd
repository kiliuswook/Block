extends RefCounted
## One renderer per surface. A signature holds the torso still, then returns to the gameplay idle.
const Coop := preload("res://mobile/coop/coop_cat.gd")
const DURATION := 1.24
var motion := PetMotion.new()

func wave(t: float) -> float:
	var n := sin(PI*clampf(t,0,1))
	return n*n

# Shared touch roster.
const PET_IDS := [
	"black","cheese","sleepy","gray","pirate",
	"space","ninja","painter","prince","cow",
	"detective","mushroom","rockstar","mummy","gardener",
	"onsen","knight","cinema_clerk","acorn_fairy","astronomer",
	"cream","baker","wizard","robot","vampire"]

class PetMotion extends "res://core/scripts/cat_squeeze.gd":
	var tail_wing := 0.0
	var hat_turn := 0.0
	var gaze := Vector2.ZERO
	var wing := 0.0
	var pixel_heart := false
	var happy := false
	var special := {}
	var props := {}
	const EYE_CENTER := Vector2(87,141)
	const GLASS_CENTER := Vector2(103,215)
	var lens := 0.0
	var bell := 0.0
	func prop(key: String,pivot: Vector2,angle: float,offset := Vector2.ZERO) -> void:
		if absf(angle)<0.0001 and offset.is_zero_approx(): return
		var tf := Transform2D(angle,Vector2.ZERO)
		tf.origin = pivot-tf.basis_xform(pivot)+offset
		props[key] = tf
	func _head_pose() -> Transform2D:
		return props.get("Prop_Head",Transform2D.IDENTITY)
	func _select_parts(id: String, tier: int) -> void:
		if id == _actor and tier == _tier:
			return
		super(id,tier)
		special.clear()
		for part: Dictionary in _parts:
			var tile: Dictionary = part.tiles[0]
			special[Vector2i(tile.u,tile.v)] = part.key

	func _tile(ci: CanvasItem,tile: Dictionary,shift: Vector2,anchor: float,sy: float,half := 0,rim := 0.0,seam := 0.0) -> void:
		var key: String = special.get(Vector2i(tile.u,tile.v),"")
		if bell!=0 and key=="Cat_Prop_Chest":
			# Preserve the collar and swing just the pendant below its ring.
			var h := 0
			for cut in [212,218,224,231,239,250]:
				var y := float(tile.y)+h
				var w := float(tile.w)
				var top := bell*maxf(0,y-212)
				var bottom := bell*maxf(0,cut-212)
				var pts := PackedVector2Array([Vector2(tile.x+top,y),Vector2(tile.x+top+w,y),Vector2(tile.x+bottom+w,cut),Vector2(tile.x+bottom,cut)])
				var uv := PackedVector2Array()
				for q in [Vector2(0,h),Vector2(w,h),Vector2(w,cut-tile.y),Vector2(0,cut-tile.y)]:
					uv.append((q+Vector2(tile.u,tile.v))/_atlas.get_size())
				ci.draw_colored_polygon(pts,Color.WHITE,uv,_atlas)
				h = cut-int(tile.y)
			return
		if happy and key.begins_with("Cat_Eyes"):
			if key=="Cat_Eyes_Color":
				for x in [87,163]:
					if _actor=="char13":
						ci.draw_arc(Vector2(x,138),15,0.31,PI-0.31,18,Color("251937"),5,true)
					else:
						ci.draw_arc(Vector2(x,146),10,PI+0.15,TAU-0.15,16,Color("191327"),5.5,true)
			return
		if pixel_heart and key=="Cat_Eyes_Color":
			for x in [89,161]:
				var pattern := ["0110110","1111111","1111111","0111110","0011100","0001000"]
				for y in 6:
					for j in 7:
						if pattern[y][j]=="1":
							ci.draw_rect(Rect2(x-14+j*4,135+y*4,4.2,4.2),Color("27ffe4"))
			return
		if key=="Prop_Head" and absf(hat_turn)>0.0001:
			prop(key,Vector2(125,tile.y+tile.h-12),hat_turn)
		if props.has(key):
			# Pivot around the attachment, keeping the outline and fill together.
			var xf: Transform2D = props[key]
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var offset := corner*Vector2(tile.w,tile.h)
				pts.append(xf*(Vector2(tile.x,tile.y)+offset))
				uv.append((Vector2(tile.u,tile.v)+offset)/_atlas.get_size())
			ci.draw_colored_polygon(pts,Color.WHITE,uv,_atlas)
			if lens>0 and key=="Cat_Prop_Belly":
				# The glass reveals the unmoving eye. Only its magnification changes.
				var glass := xf*GLASS_CENTER
				var aperture := PackedVector2Array()
				for j in 40:
					aperture.append(glass+Vector2.from_angle(TAU*j/40.0)*23.4)
				var mag := 1.0+0.38*smoothstep(0.74,1.0,lens)
				for eye: Dictionary in _parts:
					if not str(eye.key).begins_with("Cat_Eyes"): continue
					var part: Dictionary = eye.tiles[0]
					var size := Vector2(23 if eye.key=="Cat_Eyes_Color" else 17,part.h)*mag
					var at := EYE_CENTER+(Vector2(part.x,part.y)-EYE_CENTER)*mag
					var box := PackedVector2Array([at,at+Vector2(size.x,0),at+size,at+Vector2(0,size.y)])
					for clipped in Geometry2D.intersect_polygons(box,aperture):
						if clipped.size()<3: continue
						var coords := PackedVector2Array()
						for point:Vector2 in clipped:
							coords.append(((point-at)/mag+Vector2(part.u,part.v))/_atlas.get_size())
						ci.draw_colored_polygon(clipped,Color.WHITE,coords,_atlas)
			return
		if (key=="Prop_Head" and wing!=0) or (key.begins_with("Cat_Tail") and tail_wing!=0):
			flap(ci,tile,key=="Prop_Head")
			return
		var offset := gaze if key.begins_with("Cat_Eyes") else Vector2.ZERO
		super(ci,tile,shift+offset,anchor,sy,half,rim,seam)

	func flap(ci: CanvasItem,tile: Dictionary,hat: bool) -> void:
		# Keep the ruby and the tail root stationary. Rotate only the outer wing tips.
		var center := Vector2(126,72) if hat else Vector2(255,187)
		var vertices := PackedVector2Array()
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		for j in 13:
			for i in 17:
				var delta := Vector2(tile.w*i/16.0,tile.h*j/12.0)
				var point := Vector2(tile.x,tile.y)+delta
				var x := point.x-center.x
				var mask := smoothstep(10,35,absf(x))
				if not hat:
					mask *= 1.0-smoothstep(192,211,point.y)
				var hinge := center+Vector2(signf(x)*11,0)
				var angle := (wing if hat else tail_wing)*mask*signf(x)
				vertices.append(hinge+(point-hinge).rotated(angle))
				uv.append((Vector2(tile.u,tile.v)+delta)/_atlas.get_size())
				if i and j:
					var k := vertices.size()-1
					indices.append_array(PackedInt32Array([k-18,k-17,k,k-18,k,k-1]))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(),indices,vertices,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),_atlas.get_rid())

func paint(c: Control,id: String,skin: Dictionary,dt: float,width: float,foot: Vector2,clock: float,reaction_count: int) -> void:
	if dt >= DURATION:
		var t := dt-DURATION
		var phase := fmod(t,2.6)/2.6
		var mix := smoothstep(0.0,0.21,phase)*(1-smoothstep(0.71,1.0,phase)) if fmod(t,10.4)>=7.8 else 0.0
		var dip := wave((phase-0.21)/0.22)
		var rise := lerpf(0.047*sin(TAU*phase),-0.085*dip+0.074*wave((phase-0.43)/0.28),mix)
		motion.ear_stretch = (wave((phase-0.39)/0.26)-0.78*dip-0.18*wave((phase-0.65)/0.12))*mix
		var flick := Coop._flick_pair(2,phase*2.6)
		motion.ear_flick = (Vector2(flick.y,flick.x) if int(t/10.4)%2 else flick)*mix
		motion._blink = maxf(0.0,0.16-fmod(t+1.6,4.15))
		motion.tail_lag = 0.055*sin(clock*2.8)
		var pose := Transform2D(Vector2(1-rise*0.45,0),Vector2(0,1+rise),Vector2.ZERO)
		pose.origin = foot-pose.basis_xform(foot)
		motion.paint(c,skin,width,foot,pose,0)
		c.draw_set_transform(Vector2.ZERO)
		return
	# Use the exact same body transform for the resting sample and every reaction frame.
	var m := motion
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var side := 1 if reaction_count%2 else -1
	m.ear_stretch = 0
	m.ear_flick = Vector2.ZERO
	m.tail_lag = 0.055*sin(clock*2.8)
	m._blink = 0
	var early := wave(dt/0.44)
	var reply := wave((dt-0.32)/0.49)
	var finish := wave((dt-0.72)/0.47)
	var hold := smoothstep(0.01,0.29,dt)*(1.0-smoothstep(0.68,1.10,dt))
	var glint := 0.0
	match id:
		"cream":
			var paw := smoothstep(0.06,0.34,dt)*(1.0-smoothstep(0.69,1.02,dt))
			var brush := wave((dt-0.33)/0.32)
			var lift := Vector3((-9+9*brush)*paw,(-49-10*brush)*paw,(-0.32+0.23*brush)*paw)
			if side>0:
				a = lift
			else:
				b = Vector3(-lift.x,lift.y,-lift.z)
			m._blink = 0.08*smoothstep(0.09,0.19,dt)*(1.0-smoothstep(0.73,0.84,dt))
			m.happy = m._blink>0.04
			m.ear_flick = Vector2(0.23*wave(dt/0.29),0.16*wave((dt-0.15)/0.34))
			if side<0: m.ear_flick = Vector2(m.ear_flick.y,m.ear_flick.x)
			m.tail_lag += 0.21*wave((dt-0.18)/0.89)
			m.hat_turn = 0.067*wave((dt-0.12)/0.34)*side
		"baker":
			var left := wave(dt/0.40)+0.82*wave((dt-0.54)/0.40)
			var right := wave((dt-0.26)/0.40)+0.65*wave((dt-0.79)/0.41)
			a = Vector3(8,-30,0.21)*left
			b = Vector3(-8,-30,-0.21)*right
			m.hat_turn = 0.063*(left-right)
			m.ear_flick = Vector2(0.11*right,0.11*left)
			m.tail_lag += 0.17*wave((dt-0.11)/0.61)-0.09*wave((dt-0.68)/0.54)
		"wizard":
			var cast := smoothstep(0.08,0.41,dt)*(1.0-smoothstep(0.62,1.02,dt))
			a = Vector3(20,-38,0.46)*cast
			b = Vector3(-9,-14,-0.21)*wave((dt-0.23)/0.77)
			m.gaze = Vector2(-5,4)*wave(dt/0.92)
			m.hat_turn = -0.065*wave((dt-0.16)/0.67)
			m.ear_flick = Vector2(0.18,0.09)*wave((dt-0.22)/0.48)
			m.tail_lag -= 0.23*wave((dt-0.11)/1.07)
			glint = wave((dt-0.27)/0.68)
		"robot":
			m.hat_turn = -0.145*wave(dt/0.25)+0.086*wave((dt-0.24)/0.24)-0.035*wave((dt-0.47)/0.20)
			m.pixel_heart = dt>0.23 and dt<0.92
			m._blink = 0.08*(wave((dt-0.09)/0.18)+wave((dt-0.89)/0.16))
			m.tail_lag += 0.18*wave((dt-0.17)/0.42)-0.11*wave((dt-0.58)/0.45)
			a = Vector3(7,-12,0.13)*wave((dt-0.19)/0.53)
			b = Vector3(-7,-12,-0.13)*wave((dt-0.22)/0.53)
			m.ear_flick = Vector2(0.13,0.13)*wave((dt-0.18)/0.24)
		"vampire":
			var beat := func(s: float) -> float:
				return -0.29*wave(s/0.32)+0.12*wave((s-0.28)/0.19)-0.20*wave((s-0.45)/0.32)
			m.wing = beat.call(dt-0.08)
			m.tail_wing = beat.call(dt-0.23)
			m.ear_flick = Vector2(0.23*wave(dt/0.36),0.21*wave((dt-0.11)/0.36))
			m.tail_lag += 0.20*wave((dt-0.12)/0.88)
			m.gaze = Vector2(4,-4)*wave((dt-0.03)/0.82)
			m._blink = 0.08*wave((dt-0.86)/0.22)
			b = Vector3(-7,-19,-0.20)*wave((dt-0.28)/0.68)
		"black":
			# Push the glasses up at the temple. Keep the badge in place.
			var adjust := wave((dt-0.16)/0.58)
			b = Vector3(9,-81,-0.24)*hold
			m.prop("Prop_Face",Vector2(125,142),-0.045*adjust,Vector2(0,-9*adjust))
			m.gaze = Vector2(3,-5)*adjust
			m.ear_flick.x = 0.27*reply
			m.tail_lag -= 0.14*finish
		"cheese":
			var l := wave(dt/0.29)+wave((dt-0.46)/0.29)
			var r := wave((dt-0.23)/0.29)+wave((dt-0.69)/0.29)
			a = Vector3(34,-8,0.21)*hold+Vector3(2,-20,0.1)*l
			b = Vector3(-34,-8,-0.21)*hold+Vector3(-2,-20,-0.1)*r
			m.gaze = Vector2(3*(r-l),5*hold)
			m.ear_flick = Vector2(l,r)*0.12
			m.tail_lag += 0.10*(r-l)
		"sleepy":
			var yawn := wave((dt-0.05)/1.1)
			a = Vector3(39,-47,0.40)*yawn
			b = Vector3(-7,-12,-0.1)*finish
			m.prop("Prop_Head",Vector2(125,90),0.038*yawn,Vector2(0,6*yawn))
			m.prop("Cat_Mouse",Vector2(125,160),0,Vector2(0,4*yawn))
			m.ear_flick = Vector2(0.23,0.19)*yawn
			m.tail_lag -= 0.18*yawn
		"gray":
			var read := wave((dt-0.06)/0.99)
			m.gaze = Vector2(5*(reply-early),5*read)
			m.prop("Cat_Prop_Belly",Vector2(125,268),0.076*(reply-early),Vector2(0,-14*read))
			m.prop("Prop_Face",Vector2(125,135),0,Vector2(0,4*read))
			a = Vector3(23,-17,0.14)*read
			b = Vector3(-25,-24,-0.18)*read
			m.ear_flick.y = 0.20*finish
		"pirate":
			var salute := smoothstep(0.02,0.31,dt)*(1-smoothstep(0.62,0.98,dt))
			a = Vector3(-17,-113,-0.62)*salute
			m.hat_turn = 0.042*reply
			m.ear_flick.y = 0.18*finish
			m.gaze = Vector2(2,-5)*salute
			m.tail_lag -= 0.26*wave(dt/0.8)
		"space":
			var orbit := wave((dt-0.12)/0.98)
			m.prop("Cat_Prop_Belly",Vector2(125,243),0.10*(reply-finish),Vector2(0,-14*orbit))
			m.hat_turn = 0.063*(early-reply)
			m.gaze = Vector2(5*(reply-early),-5*orbit)
			m.ear_flick = Vector2(early,reply)*0.21
			a = Vector3(-10,-29,-0.32)*orbit
			b = Vector3(10,-29,0.32)*orbit
			m.tail_lag += 0.20*finish
		"ninja":
			var guard := smoothstep(0.03,0.21,dt)*(1-smoothstep(0.67,1.02,dt))
			a = Vector3(42,-43,0.54)*guard
			b = Vector3(-42,-28,-0.52)*guard
			m.gaze = Vector2(6*(early-reply),0)
			m.ear_flick = Vector2(reply,early)*0.22
			m.tail_lag -= 0.23*guard
		"painter":
			var stroke := wave((dt-0.04)/0.86)
			m.prop("Cat_Prop_Belly",Vector2(120,247),-0.123*stroke+0.08*finish,Vector2(0,3*stroke))
			b = (Vector3(-19,-25,-0.36) if int(skin.tier)>=2 else Vector3(-19,-43,-0.42))*stroke+Vector3(9,-15,0.12)*finish
			m.gaze = Vector2(5,3)*stroke
			m.prop("Prop_Head",Vector2(79,91),-0.09*reply)
			m.ear_flick.y = 0.21*finish
			m.tail_lag += 0.17*reply
		"prince":
			var greet := wave((dt-0.06)/1.07)
			a = Vector3(-10,-47,-0.23)*hold
			a.z += 0.25*(early-reply)
			m.hat_turn = 0.074*greet-0.035*finish
			m._blink = 0.08*wave((dt-0.18)/0.35)
			m.happy = m._blink>0.035
			m.ear_flick = Vector2(0.11,0.14)*greet
			m.tail_lag += 0.23*greet
		"cow":
			var ring := 0.24*early-0.18*reply+0.09*finish
			m.bell = ring
			m.prop("Cat_Nose",Vector2.ZERO,0,Vector2(0,-3*(early+finish)))
			a = Vector3(34,-27,0.44)*early
			m.ear_flick = Vector2(reply,finish)*0.31
			m.tail_lag -= 0.27*reply
		"detective":
			var inspect := smoothstep(0,0.35,dt)*(1.0-smoothstep(0.72,1.1,dt))
			var travel := (PetMotion.EYE_CENTER-PetMotion.GLASS_CENTER)*inspect
			m.prop("Cat_Prop_Belly",PetMotion.GLASS_CENTER,0.14*inspect,travel)
			m.lens = inspect if inspect>0.48 else 0.0
			b = Vector3(-39,-49,-0.35)*inspect
			if int(skin.tier)<2:
				b = Vector3(-34,-48,-0.35)*inspect
				m.gaze = Vector2(-4,2)*inspect
			m.ear_flick.y = 0.23*reply
			m.hat_turn = -0.039*inspect
			m.tail_lag += 0.14*finish
		"mushroom":
			var cradle := wave((dt-0.03)/1.08)
			b = Vector3(-26,-32,-0.25)*cradle
			a = Vector3(8,-14,0.16)*reply
			m.gaze = Vector2(5,5)*cradle
			m.hat_turn = 0.05*(early-reply)
			m.ear_flick.x = 0.24*finish
			m.tail_lag -= 0.22*cradle
		"rockstar":
			var strum := wave(dt/0.37)+0.8*wave((dt-0.41)/0.34)+0.56*wave((dt-0.78)/0.32)
			a = Vector3(41,-12,0.29)*hold+Vector3(0,-32,-0.45)*strum
			b = Vector3(-6,-39,-0.24)*hold
			m.prop("Cat_Prop_Belly",Vector2(110,239),-0.081*strum)
			m.hat_turn = -0.115*strum
			m.ear_flick.y = 0.18*strum
			m.tail_lag += 0.14*strum
		"mummy":
			var peek := wave((dt-0.09)/0.82)
			a = Vector3(27,-61,0.43)*peek
			b = Vector3(-30,-53,-0.35)*wave((dt-0.23)/0.81)
			m.gaze = Vector2(4*(early-finish),4*peek)
			m.gaze.y += 2*reply
			m.ear_flick = Vector2(0.20*reply,0.25*finish)
			m.tail_lag += 0.22*finish
		"gardener":
			var bloom := wave((dt-0.17)/0.93)
			m.prop("Cat_Prop_Belly",Vector2(125,277),0.066*(early-finish),Vector2(0,-10*bloom))
			a = Vector3(21,-22,0.27)*bloom
			b = Vector3(-23,-20,-0.26)*bloom
			m.gaze = Vector2(0,5)*bloom
			m.ear_flick = Vector2(0.15,0.18)*reply
			m.tail_lag += 0.16*bloom
		"onsen":
			var soak := wave(dt/1.21)
			m.prop("Prop_Head",Vector2(125,74),0.061*soak)
			a = Vector3(25,-28,0.24)*soak
			b = Vector3(-25,-28,-0.24)*soak
			m.ear_flick = Vector2(0.23,0.22)*soak
			m.tail_lag -= 0.21*soak
		"knight":
			var block := smoothstep(0.02,0.23,dt)*(1.0-smoothstep(0.62,1.02,dt))
			m.prop("Cat_Prop_Belly",Vector2(125,228),0.057*reply,Vector2(0,-29*block))
			a = Vector3(20,-29,0.37)*block
			b = Vector3(-20,-29,-0.37)*block
			m.gaze = Vector2(0,-4)*block
			m.tail_lag -= 0.20*early
			m.ear_flick = Vector2(0.12,0.12)*finish
		"cinema_clerk":
			var pop := wave((dt-0.16)/0.39)+0.53*wave((dt-0.59)/0.38)
			m.prop("Cat_Prop_Belly",Vector2(125,265),0.06*(early-reply),Vector2(0,-9*pop))
			m.hat_turn = -0.092*pop
			a = Vector3(24,-19,0.20)*pop
			b = Vector3(-23,-19,-0.18)*pop
			m.ear_flick = Vector2(pop,reply)*0.17
			m.tail_lag -= 0.27*reply
		"acorn_fairy":
			var hug := wave((dt-0.06)/1.06)
			a = Vector3(29,-24,0.31)*hug
			b = Vector3(-30,-26,-0.29)*hug
			m.prop("Cat_Prop_Belly",Vector2(124,263),-0.08*hug,Vector2(0,-1.5*hug))
			m.hat_turn = 0.09*(early-reply)
			m.ear_flick = Vector2(early,finish)*0.20
			m.tail_lag -= 0.24*hug
			m.gaze = Vector2(0,4)*hug
		"astronomer":
			var aim := wave((dt-0.03)/1.13)
			m.prop("Cat_Prop_Belly",Vector2(127,272),-0.14*aim)
			m.gaze = Vector2(5,-6)*aim
			a = Vector3(21,-18,0.13)*aim
			b = Vector3(-18,-41,-0.42)*aim
			m.hat_turn = 0.06*reply
			m.ear_flick.y = 0.20*early
			m.tail_lag -= 0.27*aim
	m.paw_pose.assign([a,b])
	m.paint(c,skin,width,foot,Transform2D.IDENTITY,0)
	c.draw_set_transform(foot-Vector2(125,285)*width/194.0,0,Vector2.ONE*width/194.0)
	if glint>0.02:
		# The sparkle is local to the orb, or to the raised paw before the orb unlocks.
		var p := Vector2(138,220) if int(skin.tier)>=2 else Vector2(55+a.x,201+a.y)
		c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-15)*glint,p+Vector2(3,-3)*glint,p+Vector2(12,0)*glint,p+Vector2(3,3)*glint,p+Vector2(0,15)*glint,p+Vector2(-3,3)*glint,p+Vector2(-12,0)*glint,p+Vector2(-3,-3)*glint]),Color("fffbd3"))
	c.draw_set_transform(Vector2.ZERO)
	m.bell = 0
	m.lens = 0
	m.props.clear()
	m.paw_pose.clear()
	m.pixel_heart = false
	m.happy = false
	m.wing = 0
	m.tail_wing = 0
	m.hat_turn = 0
	m.gaze = Vector2.ZERO
