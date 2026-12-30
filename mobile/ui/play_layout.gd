extends RefCounted
## Logical 390-wide portrait positions. Centre Y is measured from the safe bottom.
const KEYS := ["MovePad","SkillButton","JumpButton"]
const SIZES := [Vector2(172,80),Vector2(72,72),Vector2(100,86)]
const DEFAULTS := [[99.0,52.0,1.0],[230.5,52.0,1.0],[326.0,52.0,1.0]]
const MARK := "portrait_v2"

static func read(data: Dictionary) -> Array:
	var a := DEFAULTS.duplicate(true)
	for i in 3:
		if data.has(KEYS[i]):
			var v: Array = data[KEYS[i]]
			a[i] = [float(v[0])*390.0,float(v[1])*390.0/1080.0,float(v[2])]
	fit(a)
	return a if valid(a) else DEFAULTS.duplicate(true)

static func encode(a: Array) -> Dictionary:
	if a == DEFAULTS:
		return {}
	var out := {MARK:true}
	for i in 3:
		out[KEYS[i]] = [a[i][0]/390.0,a[i][1]*1080.0/390.0,a[i][2]]
	return out

static func height(a: Array) -> float:
	var h := 104.0
	for i in 3:
		h = maxf(h,SIZES[i].y*a[i][2]+6)
	return h

static func fit(a: Array) -> void:
	var h := height(a)
	for i in 3:
		var half: Vector2 = SIZES[i]*a[i][2]*0.5+Vector2(3,3)
		a[i][0] = clampf(a[i][0],half.x,390-half.x)
		a[i][1] = clampf(a[i][1],half.y,h-half.y)

static func rect(a: Array,i: int,bottom: Vector2,u: float) -> Rect2:
	var sz: Vector2 = SIZES[i]*a[i][2]*u
	return Rect2(bottom+Vector2(a[i][0]-195,-a[i][1])*u-sz*0.5,sz)

static func valid(a: Array) -> bool:
	for i in 3:
		for j in i:
			if rect(a,i,Vector2.ZERO,1).grow(2.99).intersects(rect(a,j,Vector2.ZERO,1)):
				return false
	return true
