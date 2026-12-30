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
var polish := true
var age := 100.0
var hold := 0.32
var extra_angle := 0.0
var active_id := ""
var phase := 0.0

func start(id: String, level: int, side: int, face: float, shot: Array) -> void:
	active_id = id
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

func paint(ci: CanvasItem, id: String, lv: int, face: float, height: float, feet: float, drop: float, fallback: float, origin := Vector2.ZERO) -> void:
	var tex := Weapons.icon_tex(id, lv)
	if tex == null or not SETUP.has(id):
		return
	var cfg: Dictionary = SETUP[id]
	var state := fallback
	var aim := 0.0
	if active_id == id and age < hold + 0.27:
		state = smoothstep(0.0, 0.05, age) * (1.0 - smoothstep(hold, hold + 0.27, age))
		aim = extra_angle
	var size := height * 0.009 * lerpf(cfg.idle, cfg.use, state)
	var anchor := Vector2(cfg.ax, cfg.ay)
	var offset := Vector2(cfg.dx, -cfg.dy) + Vector2(cfg.x, cfg.y).lerp(Vector2(cfg.ux, cfg.uy), state)
	offset.y *= 1.0 - 0.26 * drop
	if polish:
		var shift: Vector2 = REST_SHIFT[id]
		shift += Vector2(2.5,-5.0)*clampf(drop,0,1)
		offset += shift*(1.0-state)
	var pivot := origin + Vector2(offset.x * face, offset.y) * (height / 76.8) + Vector2(0, feet)
	var rot := lerp_angle(cfg.base, deg_to_rad(cfg.angle) + aim, state)
	var scale_factor := size / 192.0
	ci.draw_set_transform_matrix(Transform2D(rot * face, Vector2(face, 1.0) * scale_factor, 0, pivot))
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

