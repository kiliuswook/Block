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
