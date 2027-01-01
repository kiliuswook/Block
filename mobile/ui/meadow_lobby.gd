extends "res://mobile/ui/multi_lobby.gd"
## Portrait play tab. Keep the existing lobby signals, rank service and account data.
const MeadowUI := preload("res://core/scripts/meadow_ui.gd")
const SKY := preload("res://mobile/ui/meadow_sky.svg")
const ISLAND := preload("res://mobile/ui/meadow_island.svg")
const Breeze := preload("res://mobile/ui/meadow_breeze.gd")
const NAVY := Color("071043")
var breeze := Breeze.new()
var island_at: Vector2
var island_scale: float
var panel_y: float
var unit: float


var _solo_best := 0
const FinishSolo := preload("res://mobile/ui/meadow_finish.gd")

func _ready() -> void:
	if Engine.has_meta("solo_record_return"):
		_solo_best = int(Engine.get_meta("solo_record_return"))
		Engine.remove_meta("solo_record_return")
		_record_toast.call_deferred()
	if Engine.has_meta("survival_return"):
		Engine.remove_meta("survival_return")
		_returning = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_actor()
	add_child(breeze)
	character_btn = _action("ChangeCharacter", "MENU_SEAT_CHANGE", func(): character_pressed.emit())
	solo_btn = _action("SoloStart", "MEADOW_SOLO", func(): solo_pressed.emit())
	start_btn = _action("CoopStart", "MEADOW_MATCH", func(): coop_pressed.emit())
	start_btns = [start_btn]
	solo_rank_btn = _action("SoloRank", "MULTI_RANK_BTN", func(): solo_rank_pressed.emit())
	rank_btn = _action("MultiRank", "MULTI_RANK_BTN", func(): rank_pressed.emit())
	reward_btn = _action("MultiReward", "CHAR_REWARD", func(): reward_pressed.emit("multi"))
	reward_btns = [reward_btn]
	info_btns = [_action("coopInfo", "?", func(): info_pressed.emit("coop"))]
	Bm.changed.connect(_energy_changed)
	resized.connect(_place)
	_place()

func _action(id: String, key: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = tr("LOBBY_SURVIVAL_4") + " ?" if key == "?" else tr(key).replace("🐾", "").strip_edges()
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(func():
		Sfx.play("click")
		action.call())
	MeadowUI.bind_press(b,b)
	b.draw.connect(_face.bind(b, key))
	add_child(b)
	return b

func _energy_changed() -> void:
	solo_btn.queue_redraw()
	start_btn.queue_redraw()

func _position_button(b: Button, x: float, y: float, w: float, h: float) -> void:
	b.position = Vector2(view.x * x / 852.0, y)
	b.size = Vector2(view.x * w / 852.0, h)
	b.queue_redraw()

func _place() -> void:
	if not is_instance_valid(start_btn):
		return
	var room := bottom - top
	unit = minf(view.x / 852.0, room / 1280.0)
	panel_y = bottom - 791.0 * unit
	var button_h := 187.0 * unit
	var mid := view.x / 2.0
	island_scale = minf(view.x / 852.0, (panel_y - top - 154*unit) / 475.0)
	island_at = Vector2(mid, top + (panel_y - 135*unit - top) * 0.5 + 57*island_scale - 5*unit)
	# Keep the feet on the island. The mode controls and their labels share panel_y.
	var cat_scale := island_scale*1.25
	island_scale *= 1.08
	island_at.y += 25*unit
	panel_y += 27*unit
	_actor_picture.position = island_at + (Vector2(0,ACTOR_WIDTH*0.01) - FOOT)*cat_scale
	_actor_picture.scale = Vector2.ONE*cat_scale
	breeze.position = island_at
	breeze.scale = Vector2.ONE * island_scale
	_position_button(character_btn, 261, panel_y-127*unit, 330, 94*unit)
	_position_button(solo_rank_btn, 633, panel_y+6*unit, 190, 96*unit)
	_position_button(solo_btn, 28, panel_y+111*unit, 795, button_h)
	_position_button(info_btns[0], 515, panel_y+348*unit, 95, 96*unit)
	_position_button(reward_btn, 438, panel_y+450*unit, 190, 96*unit)
	_position_button(rank_btn, 633, panel_y+450*unit, 190, 96*unit)
	_position_button(start_btn, 28, panel_y+553*unit, 795, button_h)
	queue_redraw()

func _label(ci: CanvasItem, text: String, r: Rect2, px: float, color := NAVY, centered := true) -> void:
	MeadowUI.label(ci, text, r, px * unit, color, centered)


func _box(ci: CanvasItem, r: Rect2, color: Color, rad: float, line := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = NAVY
	sb.set_border_width_all(roundi(line * unit))
	sb.set_corner_radius_all(roundi(rad * unit))
	ci.draw_style_box(sb, r)

func _face(b: Button, key: String) -> void:
	var large := b == start_btn or b == solo_btn
	var depth := MeadowUI.press_depth(b)
	var r := Rect2(Vector2.ZERO, b.size)
	var text := tr(key).replace("🐾","").strip_edges()
	if large:
		var dy := 5.0 * depth * unit * 852.0 / 390.0
		r.position.y += dy
		r.size.y -= dy
		_box(b, r, Color("00b1e5") if b == solo_btn else Color("ffa900"), 58, 8)
		var face := r.grow(-8*unit)
		face.size.y -= 17*unit-dy
		_box(b, face, Color("47eaff") if b == solo_btn else Color("ffe028"), 51)
		var glint := face.position + Vector2(52,52)*unit
		b.draw_arc(glint,39*unit,PI,1.48*PI,20,Color.WHITE,11*unit,true)
		for a in [PI,1.48*PI]:
			b.draw_circle(glint+Vector2.from_angle(a)*39*unit,5.5*unit,Color.WHITE,true,-1,true)
		var label := face.grow(-15*unit)
		label.position.y -= 4*unit
		if Bm.plays_on():
			var cost := Rect2(face.end.x-211*unit, face.get_center().y-48*unit, 183*unit, 96*unit)
			_box(b, cost, Color.WHITE, 37, 6)
			MeadowUI.icon(b, MeadowUI.BOLT, Rect2(cost.position+Vector2(20,15)*unit,Vector2.ONE*66*unit))
			var low := Bm.energy() < Bm.ENERGY_COST
			_label(b, "×%d" % Bm.ENERGY_COST, Rect2(cost.position+Vector2(81*unit,-3*unit), Vector2(84,96)*unit), 56, Color("d73048") if low else NAVY)
			label.position.x += 58*unit
			label.size.x = cost.position.x - label.position.x - 10*unit
		_label(b, text, label, 91 if b == solo_btn else 82)
		return
	if key == "?":
		var side := 71*unit
		r = Rect2((b.size-Vector2.ONE*side)*0.5+Vector2(0,10*unit),Vector2.ONE*side)
	else:
		r = r.grow(-7*unit)
	var rad := 34 if key=="?" else 38
	var dy := 2.7 * depth * unit * 852.0 / 390.0
	r = r.grow_individual(0,-dy,0,0)
	_box(b,r,Color("b3cfed"),rad,5)
	r = r.grow(-5*unit)
	r.size.y -= 10*unit-dy
	_box(b,r,Color.WHITE,rad-5)
	if key == "?":
		_label(b, text, r, 47)
		return
	var d := r.size.y * 0.72
	var icon := Rect2(r.position.x+15*unit, r.get_center().y-d/2, d, d)
	var id := MeadowUI.SWAP if b == character_btn else (MeadowUI.GIFT if b == reward_btn else MeadowUI.CUP)
	MeadowUI.icon(b, id, icon)
	_label(b,text,Rect2(icon.end.x+3*unit,r.position.y-3*unit,r.end.x-icon.end.x-17*unit,r.size.y),42)

func _draw() -> void:
	var w := view.x
	var u := unit
	draw_rect(Rect2(Vector2.ZERO,view),Color("e7f8ff"))
	draw_texture_rect(SKY,Rect2(0,0,w,character_btn.position.y),false)
	draw_texture_rect(ISLAND,Rect2(island_at-Vector2(210,15)*island_scale,Vector2(420,210)*island_scale),false)

	var x := w*0.05
	_label(self,tr("SOLO_TITLE"),Rect2(x,panel_y+4*u,w*0.65,91*u),67,NAVY,false)
	draw_line(Vector2(x,panel_y+321*u),Vector2(w-x,panel_y+321*u),Color("83d4ff"),5*u)
	_label(self,tr("LOBBY_SURVIVAL_4"),Rect2(x,panel_y+361*u,w*0.54,92*u),65,NAVY,false)
	var mid := panel_y+499*u
	if Rules.tier_index(Store.trophy()) == 0:
		MeadowUI.icon(self,MeadowUI.TIER,Rect2(x-3*u,mid-35*u,70*u,70*u))
	else:
		_medal(Vector2(x+33*u,mid),32*u,Rules.tier_index(Store.trophy()))
	var line := tr(Rules.tier_key(Store.trophy()))+" "+UiKit.commas(Store.trophy())
	var rank := int(my_rank_me.get("rank",0))
	if my_rank_state == "ok":
		var tail := tr("RANK_POSITION").format({"rank":UiKit.commas(rank)}) if rank>0 else tr("MULTI_RANK_NEED_SHORT").format({"n":int(my_rank_me.get("games",0)),"min":my_rank_min})
		line += " · "+tail
	_label(self,line,Rect2(x+76*u,mid-42*u,reward_btn.position.x-x-86*u,80*u),44,NAVY,false)

	if _glow>0.0:
		var frame := StyleBoxFlat.new()
		frame.draw_center = false
		frame.set_corner_radius_all(roundi(42*u))
		frame.set_border_width_all(maxi(1,roundi(7*u)))
		frame.border_color = Color(Color("086aff"),_glow)
		draw_style_box(frame,Rect2(x-14*u,mid-49*u,reward_btn.position.x-x+9*u,98*u))
		var c := Vector2(view.x/2,character_btn.position.y-49*u)
		_box(self,Rect2(c-Vector2(281,38)*u,Vector2(562,76)*u),Color(Color.WHITE,_glow),44,0)
		_label(self,line,Rect2(c-Vector2(270,38)*u,Vector2(540,76)*u),36,Color(NAVY,_glow),true)

var _returning := false
var _glow := 0.0
func set_my_rank(me: Dictionary,min_games := Reward.RANK_MIN_GAMES) -> void:
	super(me,min_games)
	if _returning and is_inside_tree() and not me.is_empty():
		_returning = false
		_glow = 1.0
		var tw := create_tween()
		tw.tween_interval(1.45)
		tw.tween_method(func(a: float) -> void:
			_glow = a
			queue_redraw(),1.0,0.0,0.4)

func _record_toast() -> void:
	if not is_inside_tree(): return
	var toast := Control.new()
	toast.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.draw.connect(func() -> void:
		var u := view.x/390.0
		var p := FinishSolo.new(toast,Vector2(view.x/2-102*u,top-6*u),u)
		p.panel(204,37,17)
		p.icon("art_crown.png",24,16,21)
		var line := ("싱글 최고 %d층 · 신기록!" if FinishSolo.ko() else "New best · %d F")%_solo_best
		p.text(line,40,16,152,16)
		p.finish())
	add_child(toast)
	toast.modulate.a = 0
	var tw := toast.create_tween()
	tw.tween_property(toast,"modulate:a",1.0,0.16)
	tw.tween_interval(1.55)
	tw.tween_property(toast,"modulate:a",0.0,0.3)
	tw.tween_callback(toast.queue_free)


const Pet := preload("res://mobile/ui/meadow_pet.gd")
const FOOT := Vector2(216,390)
const ACTOR_WIDTH := 193.0
var _pet := Pet.new()
var _actor_view := SubViewport.new()
var _actor := Control.new()
var _actor_picture := Sprite2D.new()
var _age := Pet.DURATION
var _take := 0
var _cached_id := ""
var _skin := {}
var _redraw_age := 0.0

func _setup_actor() -> void:
	_actor_view.size = Vector2i(432,432)
	_actor_view.transparent_bg = true
	_actor_view.disable_3d = true
	_actor_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_actor_view)
	_actor_view.add_child(_actor)
	_actor.draw.connect(_paint_actor)
	_actor_picture.texture = _actor_view.get_texture()
	_actor_picture.centered = false
	_actor_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://core/scripts/play_rim.gdshader")
	mat.set_shader_parameter("radius",ACTOR_WIDTH*1.7/60.0)
	_actor_picture.material = mat
	add_child(_actor_picture)
	_refresh_actor()

func _refresh_actor() -> void:
	_cached_id = GameState.selected_cat
	_skin = GameState.cat_skin(_cached_id)
	_actor.queue_redraw()
	_actor_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func tick_actor(delta: float, entered: bool, reduced: bool) -> void:
	if entered or GameState.selected_cat != _cached_id:
		_age = Pet.DURATION if reduced else 0.0
		_take += 1
		_refresh_actor()
	elif not reduced:
		_age += delta
		_redraw_age += delta
		if _redraw_age >= 1.0/30:
			_redraw_age = fmod(_redraw_age,1.0/30)
			_actor.queue_redraw()
			_actor_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _paint_actor() -> void:
	if _cached_id in Pet.PET_IDS and _pet.motion.reviewed_skin(_skin):
		_pet.paint(_actor,_cached_id,_skin,_age,ACTOR_WIDTH,FOOT,_age,_take)
	else:
		Player.paint_cat(_actor,FOOT-Vector2(0,ACTOR_WIDTH/2),ACTOR_WIDTH,0.0,true,false,_skin)
