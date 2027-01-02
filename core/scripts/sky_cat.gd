extends RefCounted
## One visual timeline per actor. No changes to velocity, contacts or input.
const D := preload("res://core/scripts/sky_data.gd")
const Sprite := preload("res://core/scripts/cat_sprite.gd")
const Eyes := preload("res://core/scripts/sky_eyes.gd")
const CFG := D.MOTION
const PIVOT := Vector2(125, 280)
const ImpactEyes := preload("res://core/scripts/impact_eyes.gd")
var look_lift := 0.0
var tail_lag := 0.0
var brace := Vector2.ZERO
# Optional left/right paw offsets in art coordinates and radians.
var paw_pose: Array[Vector3] = []
var run_lift := 0.0
var ice_feet := false
var elastic_height := 0.0
var landing_blend := 0.0
var relief_blink := 0.0
var wince := 0.0
var eyes := Eyes.new(CFG)
var face: Dictionary = {}
var time := 0.0
var land := 99.0
var power := 0.0
var step := 0.0
var ear_stretch := 0.0
var ear_flick := Vector2.ZERO
var turn := 99.0
var impact := 99.0
var direction := 1
var lean := 0.0
var speed_y := 0.0
var grounded := true
var fast := false
var dash := 0.0
var history: Array[Vector4] = []
var run_history: Array[float] = []
var offsets := Vector4.ZERO
var action := 0

func reset(y: float) -> void:
	eyes.reset(y)
	history.clear()
	run_history.clear()
	face.clear()
	land = 99
	turn = 99
	impact = 99
	lean = 0
	step = 0
	dash = 0
	speed_y = 0
	fast = false
	grounded = true
	offsets = Vector4.ZERO
	action = 0

func sample(delta: float, feet: float, cell: float, floor_now: bool, dropping: bool,
		vy: float, dx: float, dash_left: float, facing: int, hit: bool) -> void:
	var ticks := delta * 60
	time += ticks
	land += ticks
	turn += ticks
	impact += ticks
	if hit:
		impact = 0
		eyes.reset(feet)
	if floor_now and not grounded and vy > 300:
		land = 0
		power = minf(1,vy/1050)
	if absf(dx) > 0.01 and signi(direction) != signf(dx) and absf(lean) > 0.01:
		turn = 0
	direction = signi(int(signf(dx))) if absf(dx) > 0.01 else facing
	lean = lerpf(lean, clampf(dx/5.5,-1,1), 1.0-pow(0.67,ticks))
	step += absf(dx)*0.072
	grounded = floor_now
	dash = dash_left*60
	speed_y = 0 if grounded else vy
	face = eyes.step(delta,feet,cell,floor_now,dropping and impact>=9,vy,0)
	fast = eyes.diving
	action = 7 if impact<10 else (6 if dash>0 else (5 if land<10 else (4 if fast else 3)))
	if grounded and land>=10 and impact>=10 and dash<=0:
		action = 2 if turn<7 else (1 if absf(dx)>0.01 else 0)
	var v := motion(signf(dx)) if impact>=9 else Vector4.ZERO
	history.push_front(v)
	if history.size()>5:
		history.pop_back()
	run_history.push_front(signf(dx) if grounded and dash<=0 and impact>=9 else 0.0)
	if run_history.size()>3:
		run_history.pop_back()
	offsets = Vector4.ZERO
	for i in history.size():
		var fw := maxf(0,3-i)/6
		var pw := (5.0-i)/15
		offsets += history[i]*Vector4(fw,fw,pw,pw)
		if i<3 and grounded and dash<=0 and impact>=9:
			offsets.x += run_history[i]*fw*float(CFG.offset[0])
			offsets.z += run_history[i]*fw*float(CFG.offset[1])
	if grounded:
		offsets.w = minf(0,offsets.w)

func motion(x: float) -> Vector4:
	if grounded and dash<=0:
		return Vector4.ZERO
	var row: Array = CFG.pose[2 if dash>0 else (1 if fast else 0)]
	var y := clampf(speed_y/(820.0 if speed_y<0 else 850.0),-1,1)
	if fast:
		y = clampf((speed_y-360)/(235.0 if speed_y<360 else 720.0),-1,1)
	var reach := 0.78+0.22*absf(y)
	if dash>0:
		x = direction
		y = cos((14-dash)*PI/13)
		reach = 1
	return Vector4(x*row[2 if x<0 else 3]*reach,y*row[0 if y<0 else 1],
		x*row[6 if x<0 else 7]*reach,y*row[4 if y<0 else 5]-(10 if dash>0 else 0))*minf(1,dash/3 if dash>0 else 1)

func race(t: float, idx: int, elapsed: float, dir: int, peak: float) -> void:
	var span := 0.82*0.56
	var u := elapsed/span+1
	grounded = u<0 or u>=1
	fast = not grounded and u>=peak
	land = floorf(elapsed*60) if elapsed>=0 else 99.0
	power = 0.88
	action = (5 if land<13 else 0) if grounded else (4 if fast else 3)
	time = floorf(t*60)+(idx*31 if grounded else 0)
	direction = dir if dir!=0 else 1
	lean = 0 if grounded else dir*0.44*sin(PI*u)
	offsets = Vector4.ZERO
	for i in 5:
		var v := u-i/(60*span)
		if v<0 or v>=1:
			continue
		fast = v>=peak
		grounded = false
		speed_y = 1100*(v-peak)/(1-peak) if fast else -840*(1-v/peak)
		var sample_offset := motion(dir)
		var fw := maxf(0,3-i)/6
		var pw := (5.0-i)/15
		offsets += sample_offset*Vector4(fw,fw,pw,pw)
	grounded = u<0 or u>=1
	fast = not grounded and u>=peak
	speed_y = 0 if grounded else (1100*(u-peak)/(1-peak) if fast else -840*(1-u/peak))
	if grounded:
		offsets.w = minf(0,offsets.w)

static func around(p: Vector2, shift: Vector2, angle: float, scale := Vector2.ONE) -> Transform2D:
	var tr := Transform2D(angle,scale,0,Vector2.ZERO)
	tr.origin = p+shift-tr.basis_xform(p)
	return tr

func paint(ci: CanvasItem, root: Transform2D, size: float, idx: int, tier: int, tints: Dictionary, reviewed: Array = []) -> void:
	var q := float(CFG.a[action][0])/100
	var walk := absf(lean) if grounded and dash<=0 else 0.0
	var up := clampf(-speed_y/820,0,1)
	var fall := clampf(speed_y/950,0,1)
	var idle := 1-walk if grounded and dash<=0 else 0.0
	var hit := clampf(1-impact/11,0,1)
	var spring := power*(1.0-landing_blend)*exp(-land/6)*cos((land-2)*0.56)
	var rise := 0.135*up+0.048*fall-0.22*spring+0.03*sin(time*PI/78)*idle-0.12*hit+0.038*walk*absf(sin(step))
	var tilt := -0.105*lean+0.16*hit*direction-0.11*direction*clampf(1-turn/6,0,1)
	if dash>0:
		rise -= 0.12
		tilt -= 0.14*direction
	var k := size/194
	var basis := Transform2D(Vector2(1-0.68*rise*q,0)*k,Vector2(tilt*q,1+rise*q)*k,Vector2.ZERO)
	var body := root*basis
	body.origin -= body.basis_xform(PIVOT if reviewed.is_empty() else Vector2(125,285))
	var look := Vector2(offsets.x,offsets.y+hit*6)*q - Vector2(0,look_lift)
	var blink := clampf(1-absf(fmod(time,156)-61)/4,0,1) if land>=8 else 0.0
	var lid := 1-0.91*clampf(q*maxf(idle*blink,hit),0,1)
	var close := float(face.get("closed_y",0))
	var grow := float(face.get("eye_scale",1))
	if eyes.contact>0:
		lid = face.open_y
	if relief_blink > 0:
		lid = minf(lid, 1.0 - 0.91 * relief_blink)
	var id := "char%02d" % idx
	var gap := Vector2(D.EYES[idx-1][0],D.EYES[idx-1][1])
	var feet: Array[Transform2D] = []
	for side: int in [-1,1]:
		var swing := walk*side*sin(step)
		var move := Vector2(offsets.z+side*(13*fall-6*up+spring*9)+walk*side*cos(step)*14,offsets.w)
		var lift := run_lift if run_lift > 0 else 32.0*q
		move = move*q - Vector2(0, maxf(0,swing)*lift)
		move += Vector2(side * brace.x, brace.y)*q
		var angle := swing*0.26+side*(0.32*fall-0.16*up)-(direction*0.33 if dash>0 else 0.0)
		var offset := Vector3.ZERO if paw_pose.is_empty() else paw_pose[int(side > 0)]
		if ice_feet and not paw_pose.is_empty():
			# Stand on the rig baseline independently of running, lean and bounce.
			var sole := root*Transform2D(Vector2.RIGHT*k,Vector2.DOWN*k,Vector2.ZERO)
			sole.origin += sole.basis_xform(Vector2(offset.x,0)-(PIVOT if reviewed.is_empty() else Vector2(125,285)))
			feet.append(sole)
			continue
		feet.append(body*around(Vector2(125+side*70,246),move+Vector2(offset.x,offset.y),angle*q+offset.z))
	var prop_xf:=body
	var closed_drawn := false
	var common_blink:=wince
	if lid<=0.545 and close<=0:common_blink=1.0
	# 파츠 자리·층·단계·색은 게임 원본 배치표(CatSprite.layers_of)를 그대로 쓴다 — 인계 201 의 parts 는 참고만.
	for layer: Dictionary in (Sprite.layers_of(id) if reviewed.is_empty() else reviewed):
		if not tier in (layer.tiers as Array):
			continue
		if elastic_height != 0.0:
			body = root*preload("res://core/scripts/cat_squeeze.gd").landing_layer(str(layer.n),elastic_height,size)*basis
			body.origin -= body.basis_xform(PIVOT if reviewed.is_empty() else Vector2(125,285))
		var z := int(layer.layer)
		var group := int(z/10.0) if z<85 else 9
		if group==4 and not str(layer.n).begins_with("Cat_Feet"):
			group = 3  # 앞발 위에 얹은 소품(char02 배지 층 45)은 몸을 따라간다
		elif group==6 and not str(layer.n).begins_with("Cat_Eyes"):
			group = 5
		if common_blink > 0 and str(layer.n).begins_with("Cat_Eyes"):
			if not closed_drawn:
				ci.draw_set_transform_matrix(body)
				ImpactEyes.paint(ci,idx,look,common_blink,false,wince<=0)
				closed_drawn = true
			continue
		if group==6 and close>0:
			if not closed_drawn:
				draw_closed(ci,body,look,gap,close,CFG.rims[idx-1])
				closed_drawn = true
			continue
		if Sprite.Approved.has(id) and (reviewed.is_empty() or (layer.recolor and tints.has(layer.n))):
			layer=Sprite.Approved.piece(id,layer,tier,tints)
			if layer.is_empty():continue
		var tex: Texture2D = layer.texture if layer.has("texture") else Sprite._load(Sprite.DIR+"parts/"+id+"/"+layer.n+".png")
		if not tex:
			continue
		var color: Color = layer.tint
		if bool(layer.recolor) and tints.has(layer.n):
			color = tints[layer.n]
		if color.a<=0.0:
			color = Color.WHITE
		var at: Vector2 = layer.at
		if group==4 or group==6:
			for j in 2:
				var start := maxf(0,125-at.x) if j==1 else 0.0
				var end := minf(tex.get_width(),125-at.x) if j==0 else float(tex.get_width())
				if end<=start:
					continue
				var tf := feet[j]
				if group==6:
					tf = body*around(Vector2(125+(2*j-1)*gap.x,gap.y),look,0,Vector2(grow,grow*lid))
				ci.draw_set_transform_matrix(tf)
				var region := Rect2(start,0,end-start,tex.get_height())
				ci.draw_texture_rect_region(tex,Rect2(at+region.position,region.size),region,color)
			continue
		var local := Transform2D.IDENTITY
		match group:
			1: local = around(Vector2(195,235),Vector2.ZERO,q*(0.21*sin(time*0.1)+0.27*up-0.24*fall)+tail_lag)
			5,7,8: local.origin = look
			9: local = around(Vector2(125,80),Vector2(0,-q*(up*6+spring*12+walk*absf(sin(step))*6)),q*(lean*0.065+spring*0.15+idle*0.025*sin(time*0.085)))
		if Sprite.Approved.guarded(id,tier):
			if layer.n=="Prop_Back":prop_xf=body*local
			elif str(layer.n).begins_with("Cat_Tail") and tex is AtlasTexture:
				tex=Sprite.Approved.mask(id,tex,at,prop_xf.affine_inverse()*body*local)
		ci.draw_set_transform_matrix(body*local)
		if (absf(ear_stretch) > 0.001 or not ear_flick.is_zero_approx()) and tex is AtlasTexture and str(layer.n).begins_with("Cat_Body"):
			preload("res://core/scripts/cat_squeeze.gd").draw_ears(ci,tex.atlas,tex.region,at,ear_stretch,ear_flick)
		else:
			ci.draw_texture(tex,at,color)
			if (wince>0 or ImpactEyes.blink_style==0) and common_blink > 0 and idx == 2 and layer.n == "Prop_Face":
				ImpactEyes.paint(ci,idx,Vector2(0,-7),common_blink,true)
	ci.draw_set_transform_matrix(root)

func draw_closed(ci: CanvasItem, body: Transform2D, look: Vector2, gap: Vector2, amount: float, rim: float) -> void:
	for side: int in [-1,1]:
		ci.draw_set_transform_matrix(body*Transform2D(0,Vector2(-side,amount),0,look+Vector2(125+side*gap.x,gap.y)))
		for outline in [true,false]:
			if outline and rim<=0:
				continue
			var ink := Color("fff9eb") if outline else Color("1c191a")
			var width := 5.3+(2*rim if outline else 0.0)
			for end: Vector2 in [Vector2(-9.8,-11.3),Vector2(-14,0.1),Vector2(-8.3,11)]:
				ci.draw_line(end,Vector2(10.7,1.3),ink,width,true)
				ci.draw_circle(end,width/2,ink)
			ci.draw_circle(Vector2(10.7,1.3),width/2,ink)
