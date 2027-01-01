extends RefCounted
## Portrait equipment art. Coordinates are relative to the cat's feet at height 76.8.
const Weapons = preload("res://core/scripts/weapons.gd")
const SETUP = {
	"claw": {"idle": 65, "use": 100, "angle": -90, "x": -43, "y": 5, "ux": -31, "uy": 21, "ax": 28, "ay": 84, "dx": 28, "dy": 30, "base": -0.26, "gx": 61, "gy": 81},
	"yarn": {"idle": 65, "use": 100, "angle": -90, "x": -44, "y": 5, "ux": -32, "uy": 20, "ax": 29, "ay": 83, "dx": 28, "dy": 30, "base": -0.25, "gx": 60, "gy": 82},
	"paw": {"idle": 65, "use": 100, "angle": 60, "x": -42, "y": 13, "ux": -42, "uy": -15, "ax": 37, "ay": 101, "dx": 30, "dy": 36, "base": -0.2, "gx": 96, "gy": 148},
	"hook": {"idle": 65, "use": 100, "angle": 11, "x": -42, "y": 9, "ux": -49, "uy": -8, "ax": 38, "ay": 78, "dx": 29, "dy": 38, "base": -0.18, "gx": 96, "gy": 69},
	"drill": {"idle": 65, "use": 100, "angle": 0, "x": -45, "y": 9, "ux": -55, "uy": -2, "ax": 25, "ay": 84, "dx": 28, "dy": 34, "base": -0.23, "gx": 50, "gy": 80},
	"nade": {"idle": 65, "use": 100, "angle": 31, "x": -40, "y": 9, "ux": -48, "uy": -5, "ax": 52, "ay": 120, "dx": 30, "dy": 29, "base": 0.03, "gx": 91, "gy": 121},
	"spring": {"idle": 65, "use": 100, "angle": 0, "x": -45, "y": 3, "ux": -48, "uy": 3, "ax": 46, "ay": 143, "dx": 30, "dy": 20, "base": 0.14, "gx": 96, "gy": 146},
	"gust": {"idle": 65, "use": 100, "angle": -90, "x": -48, "y": 7, "ux": -40, "uy": 26, "ax": 21, "ay": 74, "dx": 30, "dy": 34, "base": -0.24, "gx": 65, "gy": 82},
	"bomb": {"idle": 65, "use": 100, "angle": 0, "x": -42, "y": 8, "ux": -48, "uy": 5, "ax": 46, "ay": 120, "dx": 30, "dy": 28, "base": 0.02, "gx": 96, "gy": 136},
}

# Art-space offsets at rest. Keep the authored firing path and equipment size.
const REST_SHIFT := {
	"claw":Vector2(33,1), "yarn":Vector2(34,1), "paw":Vector2(36,2),
	"hook":Vector2(36,1), "drill":Vector2(32,2), "nade":Vector2(34,2),
	"spring":Vector2(38,1), "gust":Vector2(34,1), "bomb":Vector2(32,2)
}
# Only the in-game portrait cats opt in. Keep the fitting-room pose independent.
var gameplay_pose := false
var shot_face := 1.0
var polish := true
var age := 100.0
var hold := 0.32
var extra_angle := 0.0
var active_id := ""
var phase := 0.0

func start(id: String, level: int, side: int, face: float, shot: Array) -> void:
	active_id = id
	shot_face = face
	age = 0.0
	hold = 0.32
	extra_angle = 0.0
	match id:
		"claw":
			hold = 0.23 + 0.18 * (level - 1)
		"drill":
			hold = (level + 1) * 0.09
			extra_angle = PI * 0.5 if side == 0 else (PI if side * face < 0 else 0.0)
		"gust":
			if side != 0:
				extra_angle = signf(side * face) * PI * 0.5
		"hook":
			if shot.size() >= 3 and int(shot[0]) == 3:
				var ray: Vector2 = shot[2] - shot[1]
				extra_angle = atan2(ray.x * face, -ray.y) - deg_to_rad(11.0)

func step(delta: float) -> void:
	age += delta
	phase = fmod(phase + delta, 1000.0)

# Movement in authored art units. Keep directional tools on their firing axis.
func _accent(id: String, force: float, settle: float, state: float, aim: float) -> Vector2:
	match id:
		"claw": return Vector2(0, 3 * force)
		"yarn": return Vector2(0, 6 * force)
		"paw": return Vector2(10, -4) * force
		"hook": return Vector2.UP.rotated(deg_to_rad(11.0) + extra_angle) * (6 * force)
		"drill": return Vector2(6 * force, sin(age * 90.0) * 0.8 * state).rotated(aim)
		"nade": return Vector2(6, -8) * force
		"spring": return Vector2(0, 5 * (force - settle * state))
		"gust": return Vector2.DOWN.rotated(aim) * (5 * force)
		"bomb": return Vector2(0, -4 * force + 8 * smoothstep(0.1, 0.31, age) * state)
	return Vector2.ZERO


# Sprite pixel sockets, in the same 192-unit space as SETUP.
const PORT := {"claw": Vector2(174,80), "yarn": Vector2(172,80),
	"paw": Vector2(96,84), "hook": Vector2(96,22), "drill": Vector2(178,80),
	"nade": Vector2(96,98), "gust": Vector2(176,80)}

# Gameplay silhouette at full extension, in the same 76.8-unit space as SETUP.
# x/y are grip pivots. The third component controls use size only.
const EXTENSION := {
	"claw": Vector3(35,-9,60), "yarn": Vector3(34,-10,59),
	"paw": Vector3(27,-36,62), "hook": Vector3(22,-24,61),
	"drill": Vector3(25,-25,61), "nade": Vector3(24,-22,54),
	"gust": Vector3(32,-9,60), "bomb": Vector3(24,-20,54)
}

func pose_transform(id: String, face: float, height: float, feet: float, drop: float, fallback: float, origin := Vector2.ZERO) -> Transform2D:
	var cfg: Dictionary = SETUP[id]
	var state := fallback
	var aim := 0.0
	var active := active_id == id and age < hold + (0.23 if gameplay_pose else 0.27)
	var kick := 0.0
	var settle := 0.0
	if active:
		aim = extra_angle
		if gameplay_pose:
			state = smoothstep(0.0, 0.039 if id in ["claw","yarn","gust","drill"] else 0.063, age) * (1.0 - smoothstep(hold, hold + 0.23, age))
			# Preserve the shot's facing even if movement reverses during the strike.
			face = shot_face
			# Mirror side tools instead of turning the handle upside down.
			if id == "drill" and is_equal_approx(aim, PI):
				face = -face
				aim = 0.0
			elif id == "gust" and aim < 0.0:
				face = -face
				aim = -aim
			if age > 0.03 and age < 0.13:
				kick = sin(PI * (age - 0.03) / 0.10)
			if age > 0.09 and age < 0.28:
				settle = sin(PI * (age - 0.09) / 0.19)
		else:
			state = smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(hold, hold + 0.27, age))
	var size := height * 0.009 * (lerpf(48.0 if gameplay_pose else cfg.idle, cfg.use, state) + 6.0 * kick)
	var offset := Vector2(cfg.dx, -cfg.dy) + Vector2(cfg.x, cfg.y).lerp(Vector2(cfg.ux, cfg.uy), state)
	offset.y *= 1.0 - 0.26 * drop
	if polish:
		var shift: Vector2 = REST_SHIFT[id]
		shift += Vector2(2.5,-5.0)*clampf(drop,0,1)
		offset += shift*(1.0-state)
	var twist := 0.0
	if gameplay_pose:
		offset += Vector2(2, 5) * (1.0 - state)
		if active:
			var force := (kick - 0.42 * settle) * state
			# Recenter the drill bit on the effect line, and swing the blower
			# about the cat, not its handle. Never move the gameplay ray.
			if id == "drill":
				if aim != 0.0:
					offset.x = lerpf(offset.x, 0.0, state)
				else:
					offset.y = lerpf(offset.y, -25.0, state)
			elif id == "gust" and aim != 0.0:
				offset += (Vector2(-10, 17).rotated(aim) - Vector2(-10, 17)) * state
			if EXTENSION.has(id) and state>0.0:
				var reach: Vector3 = EXTENSION[id]
				if id=="drill" and aim!=0.0:
					reach=Vector3(0,-16,60)
				elif id=="gust" and aim!=0.0:
					reach=Vector3(26,-26,59)
				elif id=="hook":
					# Keep the handle near the paw as the tip tracks the target.
					var delta := Vector2(58,60).rotated(deg_to_rad(11.0)+aim)
					reach.x = 33.0-delta.x*0.19+15.0*smoothstep(0.0,0.65,-aim-deg_to_rad(11.0))
					reach.y = -17.0-delta.y*0.19
				var rest := Vector2(cfg.dx+cfg.x,cfg.y-cfg.dy)
				rest.y *= 1.0-0.26*drop
				if polish:
					rest+=REST_SHIFT[id]+Vector2(2.5,-5.0)*clampf(drop,0,1)
				rest+=Vector2(2,5)
				var target := Vector2(reach.x,reach.y)
				if not (id=="drill" and aim==0.0):
					target.y += clampf(drop,0,1)*1.0
				if id=="bomb":target.x+=clampf(drop,0,1)
				if id=="paw":
					target.x += (5.7-3.5*kick)*clampf(drop,0,1)
				offset=rest.lerp(target,state)
				size=height*0.009*(lerpf(48.0,reach.z,state)+3.0*kick*state)
				force*=0.68
			offset += _accent(id, force, settle, state, aim)
			if id=="bomb":offset.y-=5.0*smoothstep(0.1,0.31,age)*state
			match id:
				"paw": twist = 0.15 * force
				"nade": twist = 0.24 * force
				"bomb": twist = 0.12 * force
	var pivot := origin + Vector2(offset.x * face, offset.y) * (height / 76.8) + Vector2(0, feet)
	var rot := lerp_angle(cfg.base, deg_to_rad(cfg.angle) + aim, state) + twist
	var scale_factor := size / 192.0
	return Transform2D(rot * face, Vector2(face, 1.0) * scale_factor, 0, pivot)


func socket(id: String, xf: Transform2D) -> Vector2:
	var cfg: Dictionary = SETUP[id]
	return xf * (PORT[id] - Vector2(cfg.ax, cfg.ay))


func paint(ci: CanvasItem, id: String, lv: int, face: float, height: float, feet: float, drop: float, fallback: float, origin := Vector2.ZERO, parent := Transform2D.IDENTITY) -> void:
	var tex := Weapons.icon_tex(id, lv)
	if tex == null or not SETUP.has(id):
		return
	var cfg: Dictionary = SETUP[id]
	var anchor := Vector2(cfg.ax, cfg.ay)
	var xf := pose_transform(id, face, height, feet, drop, fallback, origin)
	if gameplay_pose and active_id == id and id in ["spring","nade"]:
		var release := 0.064 if id=="nade" else 0.0
		var amount := 1.0-smoothstep(release,release+0.038,age)+smoothstep(hold+0.15,hold+0.24,age)
		if amount <= 0.005:
			return
		xf.x *= amount
		xf.y *= amount
	ci.draw_set_transform_matrix(parent * xf)
	ci.draw_texture_rect(tex, Rect2(-anchor, Vector2.ONE * 192), false)
	if lv >= 3:
		var t := fmod(phase + 0.49 * Weapons.CODE[id], 5.1 if lv == 3 else 3.97)
		var pulse := maxf(0.0, 1.0 - absf(t - 0.20) / 0.20)
		if lv == 4:
			pulse = maxf(pulse, 1.0 - absf(t - 0.52) / 0.20)
		if pulse > 0.0:
			var at := Vector2(cfg.gx, cfg.gy) - anchor + Vector2(12 if t > 0.32 else -12, -12)
			var star := PackedVector2Array()
			for j in 8:
				star.append(at + Vector2.from_angle(j * PI / 4) * (24 if j % 2 == 0 else 6) * pulse)
			ci.draw_colored_polygon(star, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
