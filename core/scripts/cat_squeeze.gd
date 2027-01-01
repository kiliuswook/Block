extends RefCounted
## Portrait play only. All distances are measured from the feet, in hundredths
## of a cell. This is a visual sample, never a collision or movement query.
const Sprite := preload("res://core/scripts/cat_sprite.gd")
const FACE_DROP := {
	"char01": 47, "char03": 42, "char04": 33, "char05": 31, "char07": 31, "char08": 35,
	"char09": 45, "char10": 32, "char11": 33, "char12": 31, "char15": 31, "char16": 31
}
const MOUTH_BOTTOM := {
	"char01": 167, "char02": 165, "char03": 171, "char04": 174, "char05": 189, "char06": 167,
	"char07": 173, "char08": 181, "char09": 175, "char10": 177, "char11": 177, "char12": 168,
	"char13": 170, "char14": 182, "char15": 181, "char16": 176
}
const FOOT := Vector2(125, 285)
const CROWNS := { "char05": Vector2(26, 43), "char07": Vector2(23, 54),
	"char08": Vector2(15, 46), "char12": Vector2(27, 48),
	"char15": Vector2(30, 44), "char16": Vector2(29, 39) }
# v2 silhouette contact curves sampled every tenth of a cell, left / right.
const CONTACT := {
	"char05": [[0, 0, 0, 6, 18, 31, 57, 79, 92, 100], [0, 0, 0, 12, 52, 84, 95, 99, 99, 100]],
	"char07": [[0, 0, 0, 19, 60, 87, 94, 96, 99, 100], [0, 0, 0, 18, 58, 86, 93, 96, 99, 100]],
	"char08": [[0, 12, 33, 50, 61, 78, 92, 98, 99, 100], [0, 11, 32, 49, 60, 79, 93, 99, 99, 100]],
	"char09": [[0, 0, 24, 63, 90, 99, 99, 99, 99, 100], [0, 0, 22, 62, 89, 99, 100, 100, 100, 100]],
	"char12": [[0, 0, 4, 20, 42, 62, 85, 91, 99, 100], [0, 0, 4, 20, 43, 63, 85, 93, 99, 100]],
	"char15": [[0, 0, 5, 26, 55, 78, 90, 97, 99, 100], [0, 0, 3, 20, 48, 74, 89, 96, 99, 100]],
	"char16": [[0, 1, 10, 29, 52, 78, 91, 97, 98, 100], [0, 0, 7, 27, 57, 80, 92, 97, 98, 100]]
}
# The 120% sprite extends past the 50 px collision box. A cat touching
# a wall can overlap its edge by 8.55% of its visible width without entering.
const WIDTH_CELLS := 1.2 * 194.0 / 247.0
const EAR_START := 0.10
const BODY_START := 0.20
const REAR_START := 0.43
const FULL := 0.70
var depth := 0.0
var side := 1
var weight := 0.0
var clearance := 100.0
var rebound := 0.0
var _release := 0.0
var recover_style := 0
var _recovery := 0.0
var _held := false
const ImpactEyes := preload("res://core/scripts/impact_eyes.gd")
var look_lift := 0.0
var brace := Vector2.ZERO
var elastic_height := 0.0
var landing_blend := 0.0


static func landing_layer(key: String, height: float, size: float) -> Transform2D:
	if key.begins_with("Cat_Body"):
		return Transform2D(0,Vector2(1.0-height*0.37,1.0+height),0,Vector2.ZERO)
	if key.begins_with("Cat_Feet"):
		return Transform2D.IDENTITY
	var above := 95.0 if height < 0 else 141.0
	if key == "Prop_Head":
		above = 211.0
	elif key.begins_with("Cat_Tail") or key == "Cat_Prop_Belly":
		above = 58.0
	return Transform2D(0,Vector2(0,-height*above*size/194.0))

var paw_pose: Array[Vector3] = []
var wall_paws := [Vector2.ZERO, Vector2.ZERO]
var run_lift := 0.0
var tail_lag := 0.0
var wince := 0.0
var _blink := 0.0
var _nearest := INF
var _dx := 0.0
var _gap := 0.0
var _impact := false
var press_style := 0
var press_source := -2
var press_offset := 0.0
var _pressure := 0.0
var _press_target := 0.0


# The final falling interval is the only time the logical gap is still one
# cell but the next step would enter the player. Exclude supported ceilings.
func _sample_pressure(board: Variant, feet: Vector2, cells: Array, source: int, elapsed: float) -> void:
	var cover := 0.0
	for c: Vector2i in cells:
		var gap := feet.y-c.y-1.0
		if absf(gap-1.0) < 0.04:
			cover = maxf(cover,1.0-absf(feet.x-c.x-0.5))
	if cover <= 0.24:
		return
	if source >= 0:
		if board._loose_blocked(source,Vector2i.DOWN):
			return
	elif board._piece_collides(board.piece_rot,board.piece_pos+Vector2i.DOWN,false):
		return
	var interval: float = board._fall_interval()
	if board._drop_held():
		interval /= EscapeBoard.SOFT_DROP_FACTOR
	var phase := clampf(elapsed/maxf(interval,0.001),0.0,1.0)
	var value := smoothstep(0.08,1.0,phase)*smoothstep(0.24,0.65,cover)
	if value > _press_target:
		_press_target = value
		press_source = source


func reset() -> void:
	press_source = -2
	press_offset = 0.0
	_pressure = 0.0
	weight = 0
	depth = 0
	_held = false
	_release = 0
	_recovery = 0.0
	_blink = 0
	_impact = false
	rebound = 0

# Block bottom must be just above the physics box. Ignore walls and floors.
func _consider(feet: Vector2, x: float, y: float) -> void:
	var gap := (feet.y - y - 1.0) * 100.0
	if gap < 70 or gap >= 126:
		return
	var dx := (x + 0.5 - feet.x) * 100.0
	var dist := absf(dx)
	if dist < _nearest:
		_nearest = dist
		_dx = dx
		_gap = gap


func sample(board: Variant, feet_px: Vector2, dt: float) -> void:
	var feet: Vector2 = feet_px / board.CELL
	_nearest = INF
	_press_target = 0.0
	press_source = -2
	press_offset = 0.0
	var col := floori(feet.x)
	var row := floori(feet.y)
	for y in range(row - 3, row):
		for x in range(col - 1, col + 2):
			if board.grid.has(Vector2i(x, y)) and not board.grid.has(Vector2i(x, y + 1)):
				_consider(feet, x, y)
	if board.piece_type != "" and board.piece_state != EscapeBoard.PieceState.TRACKING:
		var active: Array = board._cells(board.piece_type, board.piece_rot, board.piece_pos)
		if press_style and board.piece_state == EscapeBoard.PieceState.FALLING:
			_sample_pressure(board,feet,active,-1,board.fall_timer)
		for c: Vector2i in active:
			_consider(feet, c.x, c.y)
	for index in board.loose.size():
		var e: Dictionary = board.loose[index]
		var cells: Array = board._loose_cells(e)
		if press_style and e.s == EscapeBoard.PieceState.FALLING:
			_sample_pressure(board,feet,cells,index,e.ft)
		for c: Vector2i in cells:
			_consider(feet, c.x, c.y)
	if not board.bar.is_empty() and board.bar.s == board.JAM_FALL_S:
		for x: int in board.jam_cells():
			_consider(feet, x, board.bar.y)
	_advance(dt)
	var target := _press_target * compression()
	_pressure = move_toward(_pressure,target,dt*12.0) if press_style else 0.0
	press_offset = _pressure * [0.0,10.0,14.5,18.0][press_style] if press_source != -2 else 0.0


# Convert horizontal coverage to the original animation timeline so the
# accessories and face follow the same poses as the approved motion.
func _entry_depth(coverage: float) -> float:
	if coverage < BODY_START:
		return remap(coverage, EAR_START, BODY_START, 116, 150)
	if coverage < REAR_START:
		return remap(coverage, BODY_START, REAR_START, 150, 193)
	return remap(coverage, REAR_START, FULL, 193, 237)


func _advance(dt: float) -> void:
	_blink = maxf(0, _blink - dt)
	var coverage := clampf(0.5 + (50.0 - _nearest) / (100.0 * WIDTH_CELLS), 0, 1)
	# Enter only past the outer margin. On exit wait for the whole silhouette.
	if coverage > EAR_START or (_held and coverage > 0):
		var target := 1.0 - smoothstep(100, 126, _gap)
		if weight == 0 and target > 0:
			_impact = _nearest <= 50
			_blink = 0.16
		if not _held:
			side = 1 if _dx >= 0 else -1
		_held = _held or coverage >= FULL or _impact
		depth = 270.0 if _held else _entry_depth(coverage)
		clearance = _gap
		_release = 0
		_recovery = 0.0
		rebound = 0
		# Horizontal entry is already eased by the travel of each part.
		weight = move_toward(weight, target, dt * 14) if _impact else target
	elif weight > 0 or _release > 0:
		var style := recover_style if depth > 190 else 0
		var duration: float = [0.18,0.23,0.28,0.32][style]
		if _release <= 0:
			_held = false
			_release = duration
		_release = maxf(0, _release - dt)
		if style == 0:
			weight = minf(weight, smoothstep(0.045, 0.18, _release))
			rebound = sin(PI * _release / 0.18) if depth > 190 else 0.0
		else:
			_recovery = clampf(1.0-_release/duration,0.0,1.0)
			weight = minf(weight,1.0-smoothstep(0.0,0.88 if style == 1 else 0.53,_recovery))
			rebound = sin(PI*_recovery)*0.25
		if _release == 0:
			reset()


func compression() -> float:
	return weight * smoothstep(150, 192, depth)


func ears() -> Vector2:
	var front := smoothstep(116, 153, depth)
	var rear := smoothstep(193, 237, depth)
	return weight * (Vector2(rear, front) if side > 0 else Vector2(front, rear))


func _hat_amount(id: String) -> float:
	if CONTACT.has(id):
		var curve: Array = CONTACT[id][int(side > 0)]
		# Tall crowns have to clear the edge before the torso has settled.
		var crown_depth := depth + 24 * smoothstep(116, 151, depth) * (1 - smoothstep(166, 228, depth))
		var u := clampf((crown_depth - 138) / 10, 0, 9)
		var j := mini(8, floori(u))
		return weight * lerpf(curve[j], curve[j+1], u-j) * 0.01
	if id == "char11":
		return weight * (smoothstep(182, 216, depth) if side > 0 else smoothstep(116, 153, depth))
	if id == "char10":
		var start := 134.0 if side > 0 else 153.0
		return weight * smoothstep(start, start + 23, depth)
	return weight * smoothstep(130, 184, depth)

# Canvas coordinates follow the original parts sheet. Only the top band bends.
# Identical control points for the fill, pattern and outline keep them aligned.
func _body(ci: CanvasItem, tex: Texture2D, at: Vector2, color: Color, fold: Vector2) -> void:
	var size := tex.get_size()
	var end := at + size
	var seam := minf(end.y, 87)
	if at.y >= seam or fold == Vector2.ZERO:
		ci.draw_texture(tex, at, color)
		return
	if end.y > seam:
		var src := Rect2(0, seam-at.y, size.x, end.y-seam)
		ci.draw_texture_rect_region(tex, Rect2(at+src.position, src.size), src, color)
	var x := at.x
	var colors := PackedColorArray([color])
	for cut: float in [77.0, 112.0, 138.0, 173.0, end.x]:
		var right := minf(cut, end.x)
		if right <= x:
			continue
		var a := (fold.x if x < 125 else fold.y) * smoothstep(13, 48, absf(x-125))
		var b := (fold.x if right < 125 else fold.y) * smoothstep(13, 48, absf(right-125))
		# Fold the tip farther while the body is still upright. Ease back
		# to the approved fold as the torso takes over the compression.
		var h := (seam-at.y) * lerpf(0.72, 19.0 / 87.0, compression())
		var pts := PackedVector2Array([Vector2(x, at.y+a*h), Vector2(right, at.y+b*h),
			Vector2(right, seam), Vector2(x, seam)])
		var u := (x-at.x)/size.x
		var v := (right-at.x)/size.x
		var bottom := (seam-at.y)/size.y
		ci.draw_polygon(pts, colors, PackedVector2Array([Vector2(u, 0), Vector2(v, 0),
			Vector2(v, bottom), Vector2(u, bottom)]), tex)
		x = right


func _hat(ci: CanvasItem, tex: Texture2D, at: Vector2, color: Color, id: String, f: float, extra: float) -> void:
	var rest := 0.0 if Art235.has(id) else (24.0 if id == "char11" else (18.0 if id == "char09" else 0.0))
	var drop := maxf(23, 82-at.y)
	at.y += lerpf(rest, drop, f) + extra
	var h := float(tex.get_height())
	var w := float(tex.get_width())
	if id == "char09" and h > 74:
		var crown := 57 - 18*f
		var stem := 17 - 16*f
		ci.draw_texture_rect_region(tex, Rect2(at, Vector2(w, crown)), Rect2(0, 0, w, 57), color)
		ci.draw_texture_rect_region(tex, Rect2(at+Vector2(0, crown), Vector2(w, stem)), Rect2(0, 57, w, 17), color)
		ci.draw_texture_rect_region(tex, Rect2(at+Vector2(0, crown+stem), Vector2(w, (h-74)*(1-0.21*f))), Rect2(0, 74, w, h-74), color)
		return
	var spec: Vector2 = CROWNS.get(id, Vector2.ZERO)
	if id in ["char04", "char10", "char11", "hidden_a01", "hidden_a02", "hidden_a03", "hidden_d01"]:
		spec.y = h * 0.10
	elif id.begins_with("hidden_c"):
		spec = Vector2(maxf(0, h-55), h*0.07)
	var cap := h-spec.x
	var shortened := maxf(1, cap-spec.y*f)
	ci.draw_texture_rect_region(tex, Rect2(at, Vector2(w, shortened)), Rect2(0, 0, w, cap), color)
	if spec.x > 0:
		ci.draw_texture_rect_region(tex, Rect2(at+Vector2(0, shortened), Vector2(w, spec.x)), Rect2(0, cap, w, spec.x), color)


const Art235 = preload("res://core/scripts/pieces235.gd")
var apply_clearance := true
# Local pixels at full compression: face lift, hat lift, belly top and bottom travel.
const CLEARANCE := {
 "char07": [
  8,
  0,
  22,
  2
 ],
 "char09": [
  12,
  6,
  26,
  -2
 ],
 "char11": [
  12,
  0,
  26,
  5
 ],
 "char12": [
  10,
  6,
  23,
  3
 ],
 "char17": [
  3,
  3,
  5,
  2
 ],
 "char18": [
  3,
  0,
  18,
  12
 ],
 "char21": [
  3,
  0,
  18,
  13
 ],
 "char23": [
  0,
  0,
  null,
  null
 ],
 "char30": [
  0,
  23,
  null,
  null
 ],
 "char38": [
  4,
  0,
  13,
  4
 ],
 "char39": [
  6,
  0,
  14,
  0
 ],
 "char40": [
  7,
  0,
  19,
  2
 ],
 "char46": [
  2,
  0,
  13,
  4
 ],
 "char47": [
  12,
  8,
  21,
  4
 ]
}

func reviewed_skin(skin: Dictionary) -> bool:
	return (Art235.has(skin.get("sprite","")) or Reviewed.DATA.has(skin.get("sprite",""))) and skin.get("mix",{}).is_empty() and skin.get("tints",{}).is_empty()


func paint(ci: CanvasItem, skin: Dictionary, width: float, pivot: Vector2, idle: Transform2D, step: float, facing := 1) -> bool:
	var id := str(skin.get("sprite", ""))
	var mix: Dictionary = skin.get("mix", {})
	var tier := int(skin.get("tier", 3))
	if reviewed_skin(skin):
		_review(ci, id, tier, width, pivot, idle, step)
		return true
	var hat := str(mix.get("Prop_Head", ""))
	var spiral: bool = mix.get("Cat_Eyes_Color", "") == "hidden_b02"
	if mix.is_empty():
		if weight == 0 and rebound == 0 and id not in ["char09", "char11"]:
			return false
		if not Sprite.is_layered(id):
			return false
		var head := Sprite.find_layer(id, "Prop_Head")
		if not head.is_empty() and tier in head.tiers:
			hat = id
	if weight == 0 and rebound == 0 and hat not in ["char09", "char11"] and not (spiral and hat == "hidden_b02"):
		return false
	if spiral and hat == "hidden_b02":
		hat = ""
	var layers := Sprite.layers_of(id) if mix.is_empty() else Sprite.mixed_layers(mix)
	var tints: Dictionary = skin.get("tints", {})
	var k := width / 194.0
	var q := compression()
	var f := _hat_amount(hat) if hat != "" else 0.0
	var fold := ears()
	if hat == "char11":
		fold.x = f
	var extra := maxf(0, 100-clearance)*q
	var amount := maxf(q, maxf(fold.x, fold.y))
	var settle := weight * smoothstep(116, 166, depth)
	var tf := idle.interpolate_with(Transform2D.IDENTITY, maxf(settle, rebound)) * Transform2D(0, Vector2(k, k), 0, pivot)
	var sy := (120 - (21.5 if _impact else 19.0)*q - extra + (4.0 if _impact else 2.5)*rebound) / 120
	var body := tf * Transform2D(0, Vector2(1, sy), 0, -FOOT*Vector2(1, sy))
	var fixed := tf * Transform2D(0, -FOOT)
	var face_drop := 30.0*q
	if hat != "":
		var dy := float(FACE_DROP.get(hat, 39))
		face_drop = dy * (q if hat == "char11" else maxf(q*0.78, f))
	face_drop += extra * 1.3
	var drawn := false
	var mouth_src := str(mix.get("Cat_Mouse", id))
	var mouth_base := float(MOUTH_BOTTOM.get(mouth_src, 175))
	var prop_xf:=fixed
	var mix_closed:=smoothstep(0,0.055,minf(_blink,0.16-_blink))>=0.5
	var mixed_eyes_drawn:=false
	var mouth_end := mouth_base + face_drop
	var tuck := weight * smoothstep(116, 202, depth)
	for l: Dictionary in layers:
		if mix.is_empty() and tier not in l.tiers:
			continue
		var n := str(l.n)
		if n == "Prop_Head" and hat == "":
			continue
		var src := str(mix.get(n, id))
		var tex: Texture2D
		if Art235.has(src):
			var selected := Art235.piece(src,l,tier if mix.is_empty() else 3,tints)
			if selected.is_empty(): continue
			l = selected
			tex = l.texture
		else:
			tex = Sprite._load(Sprite.DIR+"parts/%s/%s.png" % [src, n])
		if not tex:
			continue
		drawn = true
		# Approved.piece has already resolved dye masks and matching face colours.
		var color: Color = l.tint if Art235.has(src) or not l.recolor else tints.get(n, l.tint)
		if color.a <= 0:
			color = Color.WHITE
		var at: Vector2 = l.at
		ci.draw_set_transform_matrix(fixed)
		if n == "Prop_Head":
			_hat(ci, tex, at, color, hat, f, extra*247/120)
		elif n == "Prop_Back":
			# Keep the umbrella and other back props rigid behind the ears.
			at.y += maxf(0, 82-at.y+extra*247/120) * maxf(q, f)
			ci.draw_texture(tex, at, color)
			prop_xf.origin+=fixed.basis_xform(at-l.at)
		elif n.begins_with("Cat_Tail") and Art235.guarded(src,tier if mix.is_empty() else 3) and (mix.is_empty() or mix.get("Prop_Back")==src) and tex is AtlasTexture:
			ci.draw_set_transform_matrix(body)
			ci.draw_texture(Art235.mask(src,tex,at,prop_xf.affine_inverse()*body),at,color)
		elif n in ["Cat_Prop_Belly", "Cat_Prop_Chest"]:
			# Tuck tall items beside the muzzle, keeping their original size.
			var bottom := FOOT.y - tex.get_height()
			var target_y := minf(bottom, maxf(at.y, mouth_end+4))
			var overlap := smoothstep(0, 16, mouth_base+34-bottom)
			if n == "Cat_Prop_Belly":
				var hand := FOOT.x - (115 if facing >= 0 else -115)
				at.x = lerpf(at.x, hand-tex.get_width()*0.5, overlap * tuck)
			at.y = lerpf(at.y, target_y, amount)
			ci.draw_texture(tex, at, color)
		elif n.begins_with("Cat_Feet"):
			var size := tex.get_size()
			var mid := clampf(125-at.x, 0, size.x)
			for j in 2:
				var region := Rect2(0, 0, mid, size.y) if j==0 else Rect2(mid, 0, size.x-mid, size.y)
				var lift := maxf(0, step*(1 if j==0 else -1))*8*amount
				ci.draw_texture_rect_region(tex, Rect2(at+region.position-Vector2(0, lift), region.size), region, color)
		elif n.begins_with("Cat_Body"):
			ci.draw_set_transform_matrix(body)
			_body(ci, tex, at, color, fold)
		elif int(l.layer) >= 50 and int(l.layer) < 85:
			at.y += face_drop
			if mix_closed and n.begins_with("Cat_Eyes") and src.begins_with("char"):
				if not mixed_eyes_drawn:
					ImpactEyes.paint(ci,src.trim_prefix("char").to_int(),Vector2(0,face_drop),1.0,false,true)
					mixed_eyes_drawn=true
				continue
			if n == "Deco_Forehead" and hat == "char09":
				at.y += 10*f
			if n.begins_with("Cat_Eyes") and _blink > 0:
				var lid := 1.0 - 0.91*smoothstep(0, 0.055, minf(_blink, 0.16-_blink))
				ci.draw_set_transform_matrix(fixed*Transform2D(0, Vector2(1, lid), 0, Vector2(0, (141+face_drop)*(1-lid))))
			ci.draw_texture(tex, at, color)
		else:
			ci.draw_set_transform_matrix(body)
			ci.draw_texture(tex, at, color)
	ci.draw_set_transform_matrix(idle)
	return drawn


const Reviewed := preload("res://core/scripts/reviewed/parts.gd")
var _atlas: Texture2D
static var art_bank:={}
static func accessory(tag:String)->Texture2D:
	if not art_bank.has(tag):
		var img:=Image.new()
		var err:=img.load_svg_from_string(Art235.VECTORS[tag],4.0)
		assert(err==OK)
		img.resize(img.get_width()/2,img.get_height()/2,Image.INTERPOLATE_LANCZOS)
		img.fix_alpha_edges()
		img.generate_mipmaps()
		art_bank[tag]=ImageTexture.create_from_image(img)
	return art_bank[tag]

var _actor := ""
var _has_hat := false
var _tier := -1
var _parts: Array = []
var _sky_layers: Array = []


func _select_parts(id: String, tier: int) -> void:
	if _actor == id and _tier == tier:
		return
	_actor = id
	_tier = tier
	if Art235.has(id):
		_atlas = Art235.atlas(id)
		_parts = Art235.rows(id,tier).duplicate()
		_sky_layers.clear()
		_has_hat = _parts.any(func(p): return p.key=="Prop_Head")
		return
	_atlas = load("res://core/scripts/reviewed/%s.png" % id)
	_parts.clear()
	_sky_layers.clear()
	_has_hat = false
	for p: Dictionary in Reviewed.DATA[id]:
		var key: String = p.key
		var layer := Sprite.find_layer(id, key)
		if not layer.is_empty():
			if tier not in layer.tiers:
				continue
		elif key.begins_with("Cat_Tail") and tier < 3:
			continue
		elif key == "Prop_Head" and tier < 1:
			continue
		elif key == "Cat_Prop_Belly" and tier < 2:
			continue
		_has_hat = _has_hat or key == "Prop_Head"
		_parts.append(p)


# Let the existing Sky Race pose animate the same cropped art outside tunnels.
func sky_layers(id: String, tier: int) -> Array:
	_select_parts(id, tier)
	if _sky_layers.is_empty():
		for part: Dictionary in _parts:
			var l := Sprite.find_layer(id, part.key).duplicate()
			if l.is_empty():
				continue
			var tile: Dictionary = part.tiles[0]
			var tex := AtlasTexture.new()
			tex.atlas = _atlas
			tex.region = Rect2(tile.u,tile.v,tile.w,tile.h)
			l.at = Vector2(tile.x,tile.y)
			l.tint = Color.WHITE
			l.texture = tex
			_sky_layers.append(l)
	return _sky_layers


# The review sheet uses normalized horizontal coverage for manual timing.
func _coverage() -> float:
	if depth < 150:
		return remap(depth, 116, 150, EAR_START, BODY_START)
	if depth < 193:
		return remap(depth, 150, 193, BODY_START, REAR_START)
	return clampf(remap(depth, 193, 237, REAR_START, FULL), 0, 1)


func _tile(ci: CanvasItem, tile: Dictionary, shift: Vector2, anchor: float, sy: float, half := 0, rim := 0.0, seam := 0.0) -> void:
	var src := Rect2(tile.u, tile.v, tile.w, tile.h)
	var x := float(tile.x)
	if half != 0:
		var mid := clampf(125 - x, 0, src.size.x)
		if half < 0:
			src.size.x = mid
		else:
			x += mid
			src.position.x += mid
			src.size.x -= mid
	if src.size.x <= 0:
		return
	var at := Vector2(x, anchor + (tile.y - anchor) * sy) + shift
	if rim > 0 and sy < 1:
		var split := seam - float(tile.y)
		var top := split * sy - rim * (1.0 - sy)
		if top > 0 and split < src.size.y:
			at.y = tile.y + shift.y
			ci.draw_texture_rect_region(_atlas, Rect2(at, Vector2(src.size.x, top)), Rect2(src.position, Vector2(src.size.x, split)))
			src.position.y += split
			src.size.y -= split
			at.y += top
			sy = 1
	ci.draw_texture_rect_region(_atlas, Rect2(at, src.size * Vector2(1, sy)), src)


var ear_stretch := 0.0
var ear_flick := Vector2.ZERO

# The three body tiles share an art-space grid, keeping the ink and fill together.
static func draw_ears(ci: CanvasItem, atlas: Texture2D, src: Rect2, at: Vector2, amount: float, flick: Vector2) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var end := at + src.size
	var xs := PackedFloat32Array([at.x])
	var ys := PackedFloat32Array([at.y])
	for x: float in [44.0, 64.0, 83.0, 104.0, 146.0, 167.0, 186.0, 206.0]:
		if x > at.x and x < end.x:
			xs.append(x)
	for y: float in [44.0, 54.0, 64.0, 76.0, 88.0]:
		if y > at.y and y < end.y:
			ys.append(y)
	xs.append(end.x)
	ys.append(end.y)
	var w := xs.size()
	for y: float in ys:
		for x: float in xs:
			var point := Vector2(x,y)
			var a := amount * smoothstep(25,58,absf(x-125)) * (1.0-smoothstep(34,82,y))
			var posed := point + Vector2(-signf(x-125)*8,-10) * a
			if y < 76 and not flick.is_zero_approx():
				var side := signf(x - 125)
				var root := Vector2(125 + side * 62, 76)
				var angle := side * (flick.x if side < 0 else flick.y)
				var mask := smoothstep(20, 54, absf(x-125)) * (1.0 - smoothstep(46, 76, y))
				posed = posed.lerp(root + (posed - root).rotated(angle), mask)
			pts.append(posed)
			uv.append((src.position + point - at) / atlas.get_size())
			if x > at.x and y > at.y:
				var i := pts.size()-1
				indices.append_array(PackedInt32Array([i-w-1,i-w,i,i-w-1,i,i-1]))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(),indices,pts,PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())


# SVG headwear shares the same local pivot as atlas props.
func _head_pose() -> Transform2D:
	return Transform2D.IDENTITY

func _review(ci: CanvasItem, id: String, tier: int, width: float, pivot: Vector2, idle: Transform2D, step: float) -> void:
	_select_parts(id, tier)
	var k := width / 194.0
	var settle := weight * smoothstep(116, 166, depth)
	var tf := idle.interpolate_with(Transform2D.IDENTITY, maxf(settle, rebound))
	var elastic := weight == 0 and rebound == 0 and landing_blend > 0
	if elastic:
		tf = tf.interpolate_with(Transform2D.IDENTITY,landing_blend)
	var base := tf * Transform2D(0, Vector2(k,k), 0, pivot - FOOT*k)
	# Delay the ear tips while the body rises. Keep the contact point fixed.
	var spring := 0.0
	if _recovery > 0 and recover_style >= 2:
		var u := clampf((_recovery-0.22)/0.78,0.0,1.0)
		spring = sin(TAU*u) * (1.0-u) * (0.115 if recover_style == 2 else 0.205)
		var scale := Vector2(1.0-0.48*spring,1.0+spring)
		base = base * Transform2D(0,scale,0,FOOT-FOOT*scale)
	ci.draw_set_transform_matrix(base)
	var c := _coverage()
	var lead := weight * smoothstep(0.1, 0.32, c)
	var trail := weight * smoothstep(0.43, 0.76, c)
	var fold := Vector2(trail, lead) if side > 0 else Vector2(lead, trail)
	if _recovery > 0 and recover_style >= 2:
		fold = Vector2.ONE * (1.0-smoothstep(0.16,0.67,_recovery))
	var q := compression()
	var f := _hat_amount(id)
	if id == "char11" and side > 0:
		fold.x = f
	var envelope := ears()
	var amount := maxf(q, maxf(envelope.x, envelope.y))
	var tuck := weight * smoothstep(116, 202, depth)
	var face := maxf(q * 0.78, f) if id != "char11" and _has_hat else q
	var extra := maxf(0, 100-clearance)*q
	var stress := _pressure * q
	var load_amount: float = stress * [0.0,0.095,0.155,0.20][press_style]
	var strain := smoothstep(0.42,0.78,stress) if press_style >= 2 else 0.0
	var wince_drawn := false
	var blink_progress:=smoothstep(0,0.055,minf(_blink,0.16-_blink))
	var closed_pose:=maxf(wince,strain)
	if blink_progress>=0.5:closed_pose=1.0
	var back_xf:=base
	var tune:Array = CLEARANCE.get(id,[]) if apply_clearance else []
	var resting := base
	for p: Dictionary in _parts:
		var n: String = p.key
		if elastic:
			var xf := landing_layer(n,elastic_height,194.0)
			xf.origin += FOOT - xf.basis_xform(FOOT)
			base = resting * xf
			ci.draw_set_transform_matrix(base)
		var t := q
		match p.phase:
			"f": t = f
			"amount": t = amount
			"face": t = face
			"back": t = maxf(q, f)
		if not p.follow:
			t = weight * smoothstep(p.start, maxf(p.start + 0.1, p.end), c * 100)
		var dx := float(p.dx[int(side > 0)]) * (tuck if p.follow and n == "Cat_Prop_Belly" else t)
		var shift := Vector2(dx, p.dy*t)
		if p.phase == "face" or n in ["Prop_Face","Cat_Brow"]:
			var lift := minf(look_lift,7.0) if id == "char27" else look_lift
			shift.y -= lift * (1.0-amount)
		var sy := 1.0 - float(p.cut)*t/100.0
		var anchor := float(p.anchor)
		if n.begins_with("Cat_Body") or n.begins_with("Cat_Tail"):
			sy += ((4.0 if _impact else 2.5)*rebound - extra)/120.0
		elif n == "Prop_Head":
			shift.y += extra*247/120
		elif p.phase == "face":
			shift.y += extra*1.3
		if not tune.is_empty():
			if tier>=2 and p.phase=="face":
				shift.y-=float(tune[0])*t
			elif n=="Prop_Head" and id=="char23":
				sy=1.0-0.015*t
			elif n=="Prop_Head" and (tier>=2 or id=="char30"):
				shift.y-=float(tune[1])*t
			elif n=="Cat_Prop_Belly" and tune[2]!=null:
				var bounds:Dictionary=p.tiles[0]
				anchor=bounds.y
				shift.y=float(tune[2])*t
				sy=1.0-(float(tune[2])-float(tune[3]))*t/float(bounds.h)
		# Keep facial features rigid and allow rigid props to overlap the block.
		if Art235.guarded(id,tier):
			if n=="Prop_Back":
				back_xf=base*Transform2D(0,shift)
			elif n.begins_with("Cat_Tail"):
				var tail_xf:=base
				if load_amount>0:
					sy-=load_amount
					var wide:=1.0+load_amount*0.55
					tail_xf*=Transform2D(0,Vector2(wide,1),0,Vector2(125*(1-wide),0))
				elif tail_lag!=0:
					var pivot_tail:=Vector2(195,235)
					var turn_tail:=Transform2D(tail_lag,Vector2.ZERO)
					turn_tail.origin=pivot_tail-turn_tail.basis_xform(pivot_tail)
					tail_xf*=turn_tail
				tail_xf*=Transform2D(0,Vector2(1,sy),0,shift+Vector2(0,anchor*(1-sy)))
				var ta:Dictionary=p.tiles[0]
				var at_tail:=Vector2(ta.x,ta.y)
				ci.draw_set_transform_matrix(tail_xf)
				ci.draw_texture(Art235.mask(id,Art235.tile(id,p),at_tail,back_xf.affine_inverse()*tail_xf),at_tail)
				ci.draw_set_transform_matrix(base)
				continue
		if load_amount > 0:
			if n.begins_with("Cat_Body") or n.begins_with("Cat_Tail"):
				sy -= load_amount
				var wide := 1.0 + load_amount*0.55
				ci.draw_set_transform_matrix(base*Transform2D(0,Vector2(wide,1),0,Vector2(125*(1-wide),0)))
				_tile(ci,p.tiles[roundi(fold.x*4)] if p.tiles.size()>1 else p.tiles[0],shift,anchor,sy)
				ci.draw_set_transform_matrix(base)
				continue
			elif n.begins_with("Cat_Feet"):
				for h in [-1,1]:
					_tile(ci,p.tiles[0],shift+Vector2(h*load_amount*41,0),anchor,sy,h)
				continue
			elif n == "Prop_Head":
				shift.y += load_amount*(222.0 if id=="char35" else 135.0)
			elif p.phase == "face" or n == "Prop_Face":
				shift.y += load_amount*76
			elif n == "Cat_Prop_Belly":
				shift.y += load_amount*30
				if id=="char45":
					# Shear the exposed straw around its contact with the rim.
					var straw:Dictionary=p.tiles[0]
					var h:=29.0
					var at:=Vector2(straw.x,anchor+(straw.y-anchor)*sy)+shift
					var lean:=Transform2D(Vector2.RIGHT,Vector2(-load_amount*2.5,1),Vector2.ZERO)
					var root:=at+Vector2(0,h*sy)
					lean.origin=root-lean.basis_xform(root)
					ci.draw_set_transform_matrix(base*lean)
					ci.draw_texture_rect_region(_atlas,Rect2(at,Vector2(straw.w,h*sy)),Rect2(straw.u,straw.v,straw.w,h))
					ci.draw_set_transform_matrix(base)
					ci.draw_texture_rect_region(_atlas,Rect2(root,Vector2(straw.w,(straw.h-h)*sy)),Rect2(straw.u,straw.v+h,straw.w,straw.h-h))
					continue
			elif id=="char14" and n=="Cat_Prop_Chest":
				shift.y+=load_amount*60
		if tail_lag != 0 and n.begins_with("Cat_Tail"):
			var root := Vector2(195,235)
			var turn := Transform2D(tail_lag,Vector2.ZERO)
			turn.origin = root - turn.basis_xform(root)
			ci.draw_set_transform_matrix(base * turn)
			_tile(ci,p.tiles[0],shift,anchor,sy)
			ci.draw_set_transform_matrix(base)
			continue
		if closed_pose > 0 and n.begins_with("Cat_Eyes"):
			if not wince_drawn:
				var expression_shift:=shift
				var blink_amount:=closed_pose
				if not ImpactEyes.previous:
					if id=="char11" and tier>=2:expression_shift.y-=9*tuck
					if id=="char30" and _has_hat and blink_progress<0.5:
						expression_shift.y+=14*f
						blink_amount*=1.0-0.35*f
				ImpactEyes.paint(ci,id.trim_prefix("char").to_int(),expression_shift,blink_amount,false,maxf(wince,strain)<=0)
				wince_drawn = true
			continue
		if n.begins_with("Cat_Eyes") and _blink > 0:
			anchor = 145
			sy *= 1.0 - 0.91*smoothstep(0, 0.055, minf(_blink, 0.16-_blink))
		if (absf(ear_stretch) > 0.001 or not ear_flick.is_zero_approx()) and weight == 0 and rebound == 0 and n.begins_with("Cat_Body"):
			var tile: Dictionary = p.tiles[0]
			draw_ears(ci, _atlas, Rect2(tile.u,tile.v,tile.w,tile.h), Vector2(tile.x,tile.y), ear_stretch, ear_flick)
		elif p.tiles.size() > 1:
			var left := roundi(fold.x*4)
			var right := roundi(fold.y*4)
			if id=="char11" and tier>0 and weight>0:
				var hat_t:=weight*smoothstep(22,33,c*100)
				var trim:=clampf((36*hat_t-26*q-10*fold.x)*1.32,0,20)
				var a:Dictionary=p.tiles[left]
				var seam:=77.0
				var h:float=seam-a.y
				var w:float=125.0-a.x
				var y0:float=anchor+(a.y-anchor)*sy
				if trim<0.01:
					_tile(ci,a,shift,anchor,sy,-1)
					_tile(ci,p.tiles[right],shift,anchor,sy,1)
					continue
				ci.draw_texture_rect_region(_atlas,Rect2(Vector2(a.x,y0+trim)+shift,Vector2(w,h*sy-trim)),Rect2(a.u,a.v,w,h))
				ci.draw_texture_rect_region(_atlas,Rect2(Vector2(a.x,y0+h*sy)+shift,Vector2(w,(a.h-h)*sy)),Rect2(a.u,a.v+h,w,a.h-h))
				_tile(ci,p.tiles[right],shift,anchor,sy,1)
			elif left == right:
				_tile(ci, p.tiles[left], shift, anchor, sy)
			else:
				_tile(ci, p.tiles[left], shift, anchor, sy, -1)
				_tile(ci, p.tiles[right], shift, anchor, sy, 1)
		elif n.begins_with("Cat_Feet") and not paw_pose.is_empty():
			for h in [-1,1]:
				var paw := paw_pose[int(h > 0)]
				var center := Vector2(125+h*70,246)
				var turn := Transform2D(paw.z,Vector2.ZERO)
				turn.origin = center-turn.basis_xform(center)+Vector2(paw.x,paw.y)
				ci.draw_set_transform_matrix(base*turn)
				_tile(ci,p.tiles[0],shift+Vector2(h*brace.x,brace.y),anchor,sy,h)
			ci.draw_set_transform_matrix(base)
		elif n.begins_with("Cat_Feet") and not brace.is_zero_approx():
			for h in [-1,1]:
				_tile(ci,p.tiles[0],shift+Vector2(h*brace.x,brace.y),anchor,sy,h)
		elif n.begins_with("Cat_Feet") and step != 0:
			var lift_height := lerpf(run_lift, 8.0, weight) if run_lift > 0 else 8.0
			for h in [-1,1]:
				_tile(ci, p.tiles[0], shift - Vector2(0, lift_height*maxf(0,-h*step)) + wall_paws[int(h > 0)], anchor, sy, h)
		else:
			if id=="char11" and n=="Prop_Head":
				var tile:Dictionary=p.tiles[0]
				var at:=Vector2(tile.x,anchor+(tile.y-anchor)*sy)+shift
				ci.draw_set_transform_matrix(base*_head_pose())
				ci.draw_texture_rect(accessory("beret"),Rect2(at,Vector2(tile.w,tile.h*sy)),false)
				ci.draw_set_transform_matrix(base)
				continue
			if n=="Prop_Head":
				# Match the forehead line on entry and recovery, independent of hat contact.
				var lift:float=(10.83*q-(4.0 if _impact else 2.5)*rebound+extra)/100.0
				if id=="char19":
					shift.y=220*lift+9.0*t+load_amount*222
				elif id=="char15":
					sy=1.0-0.10*t
					shift.y=195*lift+7*t+load_amount*205
				elif id in ["char33","char47"]:
					var tag:String="goggles" if id=="char47" else "loft"
					var tex:=accessory(tag)
					var size:=tex.get_size()/2.0
					var foot:=105.0 if id=="char47" else 82.0
					var bottom:=anchor+(foot-anchor)*sy+shift.y
					size.y*=sy
					if id=="char33":ci.draw_set_transform_matrix(base*_head_pose())
					ci.draw_texture_rect(tex,Rect2(Vector2(125+shift.x-size.x*0.5,bottom-size.y),size),false)
					if id=="char33":ci.draw_set_transform_matrix(base)
					continue
			if n=="Prop_Head" and sy<1 and id in ["char09","char19","char17"]:
				# Compress the stalk, keeping the star / knob and band rigid.
				var a:Dictionary=p.tiles[0]
				var top_h:float={"char09":34.0,"char19":34.0,"char17":28.0}[id]
				var lower:float={"char09":56.0,"char19":42.0,"char17":36.0}[id]
				var mid:float=a.h-top_h-lower
				var loss:float=a.h*(1-sy)
				var start:=Vector2(a.x,anchor+(a.y-anchor)*sy)+shift
				var y0:=0.0
				var squeeze_mid:=minf(loss,mid*0.55)
				for height:float in [top_h,mid,lower]:
					var out_h:=height
					if y0==top_h:out_h-=squeeze_mid
					elif y0>top_h:out_h-=loss-squeeze_mid
					ci.draw_texture_rect_region(_atlas,Rect2(start,Vector2(a.w,out_h)),Rect2(a.u,a.v+y0,a.w,height))
					start.y+=out_h
					y0+=height
				continue
			_tile(ci, p.tiles[0], shift, anchor, sy, 0, p.rim, anchor+p.h-p.rim)
			if (wince>0 or strain>0 or ImpactEyes.blink_style==0) and closed_pose > 0 and id == "char02" and n == "Prop_Face":
				ImpactEyes.paint(ci,2,shift+Vector2(0,-7),closed_pose,true)
	ci.draw_set_transform_matrix(idle)
