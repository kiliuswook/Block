extends RefCounted
## Only the meadow lobby opts into this atlas and typeface.
const ICONS := preload("res://shared/assets/ui/meadow_icons.svg")
const FONT := preload("res://shared/assets/fonts/meadow_font.tres")
const NAVY := Color("091445")
enum { BOLT, MEDAL, MAIL, GEAR, CUP, GIFT, TIER, SWAP, SHOP, CAPSULE, CAT, GUN, LAVA, JAM, GHOST }

const Fit := preload("res://core/scripts/screen_fit.gd")

# Shared by energy/gold and achievements/cans. Includes the top safe inset.
static func top_pill(slot: int,view_width: float,safe_top: float) -> Rect2:
	return Rect2(170 if slot==0 else view_width-498,safe_top+53,230 if slot==0 else 237,96)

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
	Motion.bind_press(b,painter)

static func press_depth(b: Button) -> float:
	return Motion.press_depth(b)

# Lobby popup B. An independent transform keeps safe-area fitting and hit
# testing in the same coordinate system, including cards with a non-unit scale.
class Dialog extends Control:
	const Motion := preload("res://core/scripts/ui_motion.gd")
	const ENTER := 0.22
	const EXIT := 0.14
	var layer: Control
	var card: Control
	var tween: Tween
	var closing := false

	func mount(root: Control, content: Control, user_close := Callable()) -> void:
		layer = root
		card = content
		mouse_filter = MOUSE_FILTER_IGNORE
		root.add_child(self)
		add_child(content)
		if user_close.is_valid():
			# The legacy shell still owns its dim button and sound.
			root.set_meta("dialog_close",user_close)
		root.visibility_changed.connect(_visibility)

	func _reset() -> void:
		if tween:
			tween.kill()
			tween = null
		closing = false
		mouse_behavior_recursive = MOUSE_BEHAVIOR_INHERITED
		scale = Vector2.ONE
		modulate.a = 1.0
		layer.self_modulate.a = 1.0
		layer.modulate.a = 1.0

	func _size_at(k: float) -> void:
		pivot_offset = card.position + card.size*card.scale*0.5
		scale = Vector2.ONE*k

	func _visibility() -> void:
		_reset()
		if not layer.is_visible_in_tree() or Motion._skip():
			return
		_size_at(0.94)
		modulate.a = 0
		layer.self_modulate.a = 0
		tween = create_tween()
		tween.tween_method(_size_at,0.94,1.01,ENTER*0.68).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(self,"modulate:a",1.0,ENTER*0.68).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(layer,"self_modulate:a",1.0,ENTER*0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_method(_size_at,1.01,1.0,ENTER*0.32).set_delay(ENTER*0.68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func dismiss(done: Callable) -> void:
		if closing or not layer.visible:
			return
		if Motion._skip() or not layer.is_visible_in_tree():
			done.call()
			return
		if tween:
			tween.kill()
		closing = true
		mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
		tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tween.tween_method(_size_at,scale.x,0.96,EXIT)
		tween.parallel().tween_property(layer,"modulate:a",0.0,EXIT)
		tween.tween_callback(done)
