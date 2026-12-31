extends RefCounted
## Only the meadow lobby opts into this atlas and typeface.
const ICONS := preload("res://shared/assets/ui/meadow_icons.svg")
const FONT := preload("res://shared/assets/fonts/meadow_font.tres")
const NAVY := Color("091445")
enum { BOLT, MEDAL, MAIL, GEAR, CUP, GIFT, TIER, SWAP, SHOP, CAPSULE, CAT, GUN, LAVA, JAM, GHOST }

const Fit := preload("res://core/scripts/screen_fit.gd")

# Keep the 390-wide stroke weight when an arena or dialog is fitted again.
# Cap compensation on unusually short screens to protect the inner artwork.
static func stroke_scale(c: Control) -> float:
	var unit := Fit.ui_size(c).x / 390.0
	return clampf(unit / maxf(0.01,c.get_global_transform().x.length()),1.0,1.4)

static func action_line(height: float) -> float:
	# Collection and dialog actions occupy the same 53–56 unit band.
	return 3.0 if height >= 53.0 else 2.0

static func icon(ci: CanvasItem, id: int, rect: Rect2) -> void:
	var origin := Vector2(id % 4, floori(id / 4.0)) * 200.0
	ci.draw_texture_rect_region(ICONS, rect, Rect2(origin,Vector2(200,200)))

static func label(ci: CanvasItem, text: String, r: Rect2, px: float, color := NAVY, centered := true, font: Font = FONT) -> void:
	var fs := maxi(1,roundi(px))
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if width > r.size.x:
		fs = maxi(1,floori(fs*r.size.x/width))
	var base := r.get_center().y + (font.get_ascent(fs)-font.get_descent(fs))*0.5
	ci.draw_string(font,Vector2(r.position.x,base),text,HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT,r.size.x,fs,color)

# Button B. Animate only the painted face, leaving input bounds unchanged.
const Motion := preload("res://core/scripts/ui_motion.gd")

static func bind_press(b: Button, painter: Control) -> void:
	b.set_meta("no_squish",true)
	b.button_down.connect(_press.bind(b,painter,true))
	b.button_up.connect(_press.bind(b,painter,false))
	b.mouse_exited.connect(_cancel_press.bind(b,painter))
	b.visibility_changed.connect(_clear_hidden.bind(b,painter))

static func _clear_hidden(b: Button, painter: Control) -> void:
	if not b.is_visible_in_tree() and (b.has_meta("face_tween") or b.has_meta("face_down")):
		_stop_press(b)
		_set_depth(0.0,b,painter)

static func _cancel_press(b: Button, painter: Control) -> void:
	if b.has_meta("face_down"):
		_press(b,painter,false,true)

static func _stop_press(b: Button) -> void:
	if b.has_meta("face_tween"):
		var old: Tween = b.get_meta("face_tween")
		old.kill()
		b.remove_meta("face_tween")
	b.remove_meta("face_down")

static func _set_depth(value: float,b: Button,painter: Control) -> void:
	b.set_meta("face_depth",value)
	b.queue_redraw()
	if painter!=b and is_instance_valid(painter):
		painter.queue_redraw()

static func press_depth(b: Button) -> float:
	return 0.0 if b.disabled else float(b.get_meta("face_depth",0.0))

static func _press(b: Button,painter: Control,down: bool,cancel := false) -> void:
	if not down and not b.has_meta("face_down"):
		return
	_stop_press(b)
	if down:
		b.set_meta("face_down",true)
	if Motion._skip() or not b.is_visible_in_tree() or b.disabled:
		_set_depth(1.0 if down and not b.disabled and b.is_visible_in_tree() else 0.0,b,painter)
		return
	var tw := b.create_tween()
	b.set_meta("face_tween",tw)
	var paint := _set_depth.bind(b,painter)
	var depth := press_depth(b)
	if down:
		tw.tween_method(paint,depth,1.0,0.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif cancel:
		tw.tween_method(paint,depth,0.0,0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		# A very short tap can release before the first draw.
		depth = maxf(depth,0.55)
		paint.call(depth)
		tw.tween_method(paint,depth,-0.25,0.093).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(paint,-0.25,0.0,0.067).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(b.remove_meta.bind("face_tween"))
