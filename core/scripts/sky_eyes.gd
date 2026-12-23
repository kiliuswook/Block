extends RefCounted
## Visual state only. One instance per player. Y grows down. Call after collision resolution.
var cfg: Dictionary
var apex := 0.0
var airborne := false
var diving := false
var grow_frames := 0.0
var contact := 0.0
var cells := 0.0
var last_y := 0.0

func _init(motion: Dictionary) -> void:
	cfg = motion

func reset(feet_y: float) -> void:
	apex = feet_y
	last_y = feet_y
	cells = 0.0
	grow_frames = 0.0
	contact = 0.0
	airborne = false
	diving = false

func step(delta: float, feet_y: float, cell_size: float, grounded: bool, fast_fall: bool, impact_speed: float, cat_index: int) -> Dictionary:
	assert(cell_size > 0.0 and cat_index >= 0 and cat_index < 6)
	var eyes: Array = cfg["eyes"]
	var f := delta * 60.0
	if not grounded or airborne:
		if not airborne or feet_y < last_y - 0.00001:
			apex = minf(last_y, feet_y)
			diving = false
			grow_frames = 0.0
			contact = 0.0
		apex = minf(apex, feet_y)
		cells = (feet_y - apex) / cell_size
		if fast_fall and feet_y > last_y:
			diving = true
		if grounded:
			if diving and impact_speed > 300.0 and cells + 0.00000001 >= float(cfg["minFall"]) and float(eyes[2]) > 0:
				contact = 1.0
			grow_frames = 0.0
			diving = false
		elif diving and cells + 0.00000001 >= float(cfg["growFall"]):
			grow_frames += f
	elif contact > 0.0:
		contact += f
		if contact > float(eyes[2]) + float(eyes[3]):
			contact = 0.0
	airborne = not grounded
	last_y = feet_y
	var u := clampf(grow_frames / maxf(1.0, float(eyes[1])), 0.0, 1.0)
	var size := 1.0 + (float(eyes[0]) / 100.0 - 1.0) * (1.0 - pow(1.0-u, 3))
	var hold := float(eyes[2])
	var r := clampf((contact-hold)/maxf(1.0,float(eyes[3])),0.0,1.0)
	var line := 0.0
	var lid := 1.0
	if contact > 0.0:
		if contact <= hold:
			line = 1.0 if contact == 1.0 else 0.98
		elif r <= 0.5:
			var a := [0.98,0.82,0.52,0.28]
			var i := mini(2,floori(r*6.0))
			line = lerpf(float(a[i]),float(a[i+1]),r*6.0-i)
		else:
			lid = 0.24+1.26*(r-0.5) if r < 2.0/3.0 else (0.45+1.98*(r-2.0/3.0) if r < 5.0/6.0 else 0.78+1.32*(r-5.0/6.0))
	return {"fall_cells":cells,"eye_scale":size,"closed_y":line,"open_y":lid,"rim_px":float(cfg["rims"][cat_index]) if line > 0.0 else 0.0}
