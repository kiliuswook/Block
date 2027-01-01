extends ColorRect
## Presentation only. BEST is shared by the host and followers, including line bonuses.
const Route := preload("res://mobile/coop/worlds/ascent_route.gd")
const ART := {
	"deep": preload("res://mobile/coop/worlds/zone0.png"),
	"surface": preload("res://mobile/coop/worlds/zone1.png"),
	"canyon": preload("res://mobile/coop/worlds/zone2.png"),
	"sky": preload("res://mobile/coop/worlds/zone3.png"),
	"space": preload("res://mobile/coop/worlds/zone4.png"),
}
var fx := preload("res://mobile/coop/worlds/sky_fx.gd").new()
var rise := 0.0
var elapsed := 0.0
var _last_height := -1.0
var _last_band := Vector2.ZERO
var _last_margin := -1.0
var _last_fever := Color.TRANSPARENT
var _rest_y := INF
var _last_layout := Vector3.ZERO
var _polished := false
var paint := ShaderMaterial.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	paint.shader = preload("res://mobile/coop/worlds/ascent.gdshader")
	for key in ART:
		paint.set_shader_parameter(key, ART[key])
	paint.set_shader_parameter("blend_rows", Route.BLEND)
	material = paint
	add_child(fx)

func reset_height() -> void:
	_rest_y = INF
	rise = 0.0
	elapsed = 0.0
	fx.clear()
	paint.set_shader_parameter('touch_left', Vector4.ZERO)
	paint.set_shader_parameter('touch_right', Vector4.ZERO)

func follow(board: EscapeBoard, delta: float) -> void:
	var vp := board.get_viewport_rect().size
	visible = vp.y > vp.x and board.portrait_zoom > 0.0 and board.cam != null
	if not visible:
		return
	if board.playing and not board.is_paused:
		elapsed += delta
		# Ease over the recorded steps instead of bobbing on each jump.
		rise = move_toward(rise, board.best_height, delta * clampf((board.best_height - rise) * 5.0, 1.0, 12.0))
	if board.best_height == 0:
		rise = 0.0
	# Overscan removes one-frame gaps during camera shake. The shader uses screen UV.
	var extent := vp / maxf(board.cam.zoom.x, 0.05)
	size = extent * 2.0
	position = board.cam.position - extent
	# Follow short jumps without accumulating a permanent offset during a climb.
	var enabled: bool = board.get("solo") or board.get("cats").size() == 4
	if enabled != _polished:
		_polished = enabled
		paint.set_shader_parameter("polished", enabled)
		fx.polished = enabled
	var layout := Vector3(vp.x, vp.y, board.portrait_deck)
	var y := board.cam.position.y
	if _last_layout != layout or absf(y - _rest_y) > board.CELL * 6.0:
		_rest_y = y
		_last_layout = layout
	elif board.is_paused or not board.playing:
		_rest_y = y - fx.drift * 4300.0 / 0.8
	elif is_instance_valid(board.player) and board.player.on_floor:
		_rest_y = lerpf(_rest_y, y, 1.0 - exp(-delta * 7.0))
	else:
		_rest_y = clampf(_rest_y, y - 193.5, y + 193.5)
	var drift := clampf((y - _rest_y) / 4300.0, -0.045, 0.045) * 0.8 if enabled else 0.0
	if fx.drift != drift:
		fx.drift = drift
		paint.set_shader_parameter("drift", drift)
	sync_height()
	paint.set_shader_parameter("elapsed", elapsed)
	var band:=Vector2(board.portrait_top / vp.y, 1.0 - board.portrait_deck / vp.y)
	var margin:float=(vp.x - board.COLS * board.CELL * board.cam.zoom.x) / (2.0 * vp.x)
	if band!=_last_band:
		_last_band=band
		paint.set_shader_parameter("band",band)
	if margin!=_last_margin:
		_last_margin=margin
		paint.set_shader_parameter("margin",margin)
	var tint:=Color.TRANSPARENT
	if board.fever_time>0.:
		tint=Color.from_hsv(fposmod(board.fever_phase*.25,1.),.55,.46,.62*clampf(board.fever_time/.8,0.,1.))
	if _last_fever!=tint:
		_last_fever=tint
		paint.set_shader_parameter("fever_tint",tint)
	fx.tick(board, self, delta if board.playing and not board.is_paused else 0.)

func sync_height() -> void:
	if rise == _last_height:
		return
	_last_height=rise
	var i := Route.zone(rise)
	var local := fposmod(rise,Route.CYCLE)-float(Route.START[i])
	var segment := i + (Route.COUNT if rise>=Route.CYCLE else 0)
	paint.set_shader_parameter("section",Vector3(segment,local,Route.span(i)))
	paint.set_shader_parameter("offsets",Vector3(
		Route.offset(rise,posmod(i-1,Route.COUNT)),
		Route.offset(rise,i),
		Route.offset(rise,(i+1)%Route.COUNT)))
