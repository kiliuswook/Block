extends "res://mobile/ui/meadow_buttons.gd"
const Plan := preload("res://core/scripts/service_plan.gd")
const SEEN := "user://profile_trophies.cfg"
signal nickname_updated

var mine := false
var data := {}
var state := "ok"
var _req := 0
var slot := -1
var editing := false
var field: LineEdit
var save: Button
var fresh: Array = []
var seen := ConfigFile.new()
var hero: Control
var age := 0.0
const Pet := preload("res://mobile/ui/meadow_pet.gd")
var portrait := Pet.new()
var touched := -Pet.DURATION
var reaction_count := 0
var pending_pet := false
var skin := {}
var landing := -1
var board: ScrollContainer
var scroll_y := 0
var show_rise := false

func _ready() -> void:
	super()
	seen.load(SEEN)

func open_display(id: String) -> void:
	open_mine()
	var shown := Achv.shown()
	if id not in shown and Achv.trophy_has(id):
		_choose(maxi(0,shown.find("")))

func close() -> void:
	if not visible:
		return
	Sfx.play("click")
	if editing or slot >= 0:
		_home()
		return
	_req += 1
	dialog.dismiss(hide)

func _home() -> void:
	editing = false
	slot = -1
	_build()

func open_mine() -> void:
	mine = true
	data = _my_data([])
	var known: Array = seen.get_value("seen",GameState.player_id,[])
	fresh = Achv.trophy_owned().filter(func(id): return not known.has(id))
	await _open(Ranks.my_id())

func open_user(entry: Dictionary) -> void:
	var id := str(entry.get("id",""))
	if id == Ranks.my_id():
		await open_mine()
		return
	mine = false
	fresh.clear()
	data = {"id":id,"name":str(entry.get("name","")),"cat":str(entry.get("cat","")),
			"level":0,"shown":[],"trophies":[],"weeks":[]}
	await _open(id)

func _open(id: String) -> void:
	age = 0
	touched = -Pet.DURATION
	reaction_count = 0
	pending_pet = false
	portrait = Pet.new()
	slot = -1
	scroll_y = 0
	editing = false
	get_parent().move_child(self,-1)
	show()
	await _load(id)

func _load(id: String) -> void:
	_req += 1
	var req := _req
	if Ranks.backend() != Ranks.Backend.SERVER or id.begins_with("bot-"):
		state = "offline" if mine else "ok"
		if not mine:
			data = mock_profile(data)
		_build()
		return
	# Web visitors don't get a server account before their first match.
	if mine and OS.has_feature("web") and Cloud.uid.is_empty() and GameState.games_played == 0:
		state = "ok"
		_build()
		return
	show_rise = false
	state = "loading"
	_build()
	var got := {}
	if await Cloud.ensure_auth():
		if req != _req or not visible:
			return
		# A local player_id captured before auth is not a server UUID.
		got = await Cloud.fetch_profile(Cloud.uid if mine else id)
	if req != _req or not visible:
		return
	state = "ok" if got.get("weeks") is Array else "fail"
	if state == "ok":
		show_rise = true
		var weeks: Array = []
		for row in got.weeks:
			if row is Dictionary and int(row.get("rank",0)) > 0:
				weeks.append(row)
		weeks.sort_custom(func(a,b): return int(a.get("week",0)) > int(b.get("week",0)))
		if mine:
			data = _my_data(weeks)
		else:
			data.weeks = weeks
			for key in ["name","cat","level","shown","trophies"]:
				if typeof(got.get(key)) == typeof(data[key]) or (key == "level" and got.get(key) is float):
					if str(got[key]) != "":
						data[key] = got[key]
	if not editing and slot < 0:
		_build.call_deferred()

func _build() -> void:
	if not visible:
		return
	hero = null
	board = null
	for child in panel.get_children():
		child.queue_free()
	var picking := slot >= 0
	var rows: int = data.weeks.size()
	var h := 289 if editing else (630 if picking else (719 if rows > 2 else 652))
	var title := tr("PROFILE_MY" if mine else "PROFILE_TITLE")
	if picking:
		title = _ko("트로피 선택","Choose Trophy")
	if editing:
		title = tr("NICK_TITLE")
	_sheet(title,h)
	if picking:
		_picker()
	elif editing:
		_rename()
	else:
		_main(h)

func _process(dt: float) -> void:
	if not visible or not is_instance_valid(hero):
		return
	age += dt
	if pending_pet and age-touched >= Pet.DURATION:
		_start_pet()
	hero.queue_redraw()

func _pet() -> void:
	Sfx.play("click")
	if age-touched < Pet.DURATION:
		pending_pet = true
	else:
		_start_pet()

func _start_pet() -> void:
	pending_pet = false
	reaction_count += 1
	touched = age

func _cat(c: Control) -> void:
	var id := str(data.cat)
	var dt := age-touched
	var foot := Vector2(67,107)
	if id in Pet.PET_IDS and portrait.motion.reviewed_skin(skin):
		portrait.paint(c,id,skin,dt,63,foot,age,reaction_count)
		return
	# Customized parts and dyes stay on the player's own composite throughout the jump.
	var bounce := portrait.wave((dt-0.09)/0.48)
	var rise := 0.04*sin(age*2.6)-0.12*portrait.wave(dt/0.18)+0.08*bounce-0.10*portrait.wave((dt-0.48)/0.23)
	var pose := Transform2D(Vector2(1-rise*0.45,0),Vector2(0.11*sin(11*dt)*portrait.wave(dt/0.8),1+rise),Vector2.ZERO)
	pose.origin = foot-pose.basis_xform(foot)-Vector2(0,9*bounce)
	c.draw_set_transform_matrix(pose)
	preload("res://core/scripts/player.gd").paint_cat(c,foot-Vector2(0,31.5),63,0,true,false,skin)
	c.draw_set_transform(Vector2.ZERO)

func _draw_edit_pencil(c: Control) -> void:
	_box(c,Rect2(262,19,38,40),Color("ffa916"),12,2)
	_box(c,Rect2(264,21,34,31),SUN,10)
	c.draw_set_transform(Vector2(280.6,37.9),-PI*0.249)
	var tint := Color("82defe")
	var edge := Color("182450")
	var pts := PackedVector2Array()
	for i in 9:
		var theta := PI/2+i*PI/8
		pts.append(Vector2(-8.6,0)+Vector2(cos(theta),sin(theta))*2.1)
	pts.append(Vector2(-4.7,-4.5))
	for i in 13:
		var theta := -PI/2+i*PI/12
		pts.append(Vector2(6.9,0)+Vector2(cos(theta),sin(theta))*4.5)
	pts.append(Vector2(-4.7,4.5))
	c.draw_colored_polygon(pts,Color("ffe1b3"))
	c.draw_circle(Vector2(6.9,0),4.45,Color("ff8290"),true,-1,true)
	c.draw_rect(Rect2(5.6,-4.4,1.5,8.8),Color("ff8290"))
	c.draw_rect(Rect2(-4.8,-4.45,10.5,8.9),tint)
	c.draw_line(Vector2(-3,-2.1),Vector2(3.2,-2.1),Color.WHITE,1.6,true)
	c.draw_line(Vector2(-4.7,-4.3),Vector2(-4.7,4.3),edge,1.1,true)
	c.draw_line(Vector2(5.6,-4.3),Vector2(5.6,4.3),edge,1.1,true)
	c.draw_circle(Vector2(-9,0),1.95,edge,true,-1,true)
	pts.append(pts[0])
	c.draw_polyline(pts,edge,1.38,true)
	c.draw_set_transform(Vector2.ZERO)


func _hero(c: Control) -> void:
	c.draw_texture_rect_region(SKY,Rect2(0,0,318,155),Rect2(0,SKY.get_height()*0.25,SKY.get_width(),SKY.get_width()*155.0/318))
	c.draw_texture_rect(ISLE,Rect2(3,92,128,64),false)
	# Round the sky corners without clipping the animated cat.
	for corner in [Vector2(0,0),Vector2(318,0),Vector2(318,155),Vector2(0,155)]:
		var side := Vector2(1 if corner.x==0 else -1,1 if corner.y==0 else -1)
		var mask := PackedVector2Array([corner])
		for i in 17:
			mask.append(corner+side*(Vector2.ONE-Vector2.RIGHT.rotated(i*PI/32))*19)
		c.draw_colored_polygon(mask,Color.WHITE)
	_cat(c)
	for p in [Vector2(17,57),Vector2(114,29)]:
		_star(c,p,6+sin(age*4))
	_box(c,Rect2(131,12,178,131),Color("f6fbff"),18)
	var can_edit := mine and Platform.user_name().strip_edges() == ""
	_txt(c,str(data.name),141,38,110 if can_edit else 158,21)
	if can_edit:
		_draw_edit_pencil(c)
	var lv := int(data.level)
	if lv > 0:
		_txt(c,"Lv.%d"%lv,141,77,65,17)
	if not mine:
		_txt(c,tr("PROFILE_TROPHY_N").format({"n":data.trophies.size(),"m":Achv.trophies().size()}),141,108,158,15,MUTED)
		return
	var need := Account.xp_to_next()
	var xp := Account.xp_in_level()
	_txt(c,"MAX" if need == 0 else "%d / %d XP"%[xp,need],195,77,104,15,MUTED,true)
	_meter(c,Rect2(141,92,158,12),Account.progress()*smoothstep(0.0,0.75,age),2)
	var desc := _ko("최고 레벨","Max level") if need == 0 else _ko("다음 레벨까지 %d XP","%d XP to next level")%(need-xp)
	_txt(c,desc,141,119,158,14,MUTED)

func _main(h: int) -> void:
	var cat := str(data.cat)
	skin = GameState.cat_skin(cat) if GameState.has_cat(cat) else {}
	hero = _plate(Rect2(18,68,318,155),_hero)
	_hit(Rect2(18,68,130,155),_pet)
	if mine and Platform.user_name().strip_edges() == "":
		_hit(Rect2(274,82,50,50),_edit)
	var owned: int = data.trophies.size()
	var total := Achv.trophies().size()
	_plate(Rect2(18,235,318,210),func(c):
		_txt(c,tr("PROFILE_TROPHIES"),0,18,186,21)
		_box(c,Rect2(207,5,111,28),SUN,14,2)
		_atlas(c,M.CUP,Rect2(218,10,19,18))
		_txt(c,_ko("보유 ","Owned ")+"%d / %d"%[owned,total],239,19,70,15,INK,true)
		if mine:
			var hint := _ko("트로피 획득 조건 보기  〉","View trophy goals  >") if owned==0 else _ko("트로피를 눌러 교체하거나 해제하세요","Tap to replace or remove")
			_txt(c,hint,0,162,318,15,Color("0563aa"),true)
		_txt(c,tr("PROFILE_WEEKS"),0,202,206,21)
		var best := 0
		for row in data.weeks:
			if best==0 or int(row.rank)<best:
				best = int(row.rank)
		if best>0:
			_txt(c,_ko("최고 ","Best ")+tr("RANK_POSITION").format({"rank":best}),214,202,104,15,MUTED,true))
	var shown := _shown()
	for i in 3:
		var r := Rect2(18+i*109,280,100,99)
		var id := shown[i]
		var tile := _plate(r,func(c): _slot_face(c,id))
		if i == landing and not id.is_empty() and not M.Motion._skip():
			_sparkle(tile)
			tile.pivot_offset = r.size/2
			tile.scale = Vector2.ONE*0.6
			tile.position.y -= 24
			var tw := tile.create_tween().set_parallel()
			tw.tween_property(tile,"scale",Vector2.ONE,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(tile,"position",r.position,0.48).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		if mine:
			_hit(r,_choose.bind(i))
	landing = -1
	if mine:
		_hit(Rect2(18,380,318,34),_choose.bind(0))
		if not fresh.is_empty():
			_badge(Vector2(176,242))
	_history(h-543)
	_action_key(Rect2(18,h-80,318,55),tr("UI_OK"),close)

func _badge(at: Vector2) -> Control:
	var badge := _plate(Rect2(at,Vector2(41,20)),func(c):
		_box(c,Rect2(0,0,39,20),Color("ee3862"),10)
		_txt(c,"NEW",1,10,37,12,Color.WHITE,true)
		_star(c,Vector2(39,2),5))
	badge.pivot_offset = Vector2(20,10)
	var t := badge.create_tween().set_loops()
	t.tween_property(badge,"scale",Vector2.ONE*1.1,0.45)
	t.tween_property(badge,"scale",Vector2.ONE,0.45)
	return badge

func _cup_name(id: String) -> String:
	return tr("TROPHY_%s_NAME"%id.trim_prefix("TR_"))

const AWARDS := {
	"TR_PLAY": preload("res://mobile/ui/awards/play.svg"),
	"TR_CATS": preload("res://mobile/ui/awards/cats.svg"),
	"TR_GRADE": preload("res://mobile/ui/awards/grade.svg"),
	"TR_LEVEL": preload("res://mobile/ui/awards/level.svg"),
	"TR_MASTER": preload("res://mobile/ui/awards/master.svg")
}

static func _award(c: Control,id: String,r: Rect2,tint := Color.WHITE) -> void:
	if not AWARDS.has(id):
		UiKit.draw_tex(c,Achv.trophy_tex(id),r,tint)
		return
	var sz := Vector2(120,128)*minf(r.size.x/120,r.size.y/128)
	c.draw_texture_rect(AWARDS[id],Rect2(r.get_center()-sz/2,sz),false,tint)

func _sparkle(tile: Control) -> void:
	# Keep the burst bound to the registered slot. Rebuilding the sheet cancels it.
	var glints := Control.new()
	glints.mouse_filter = MOUSE_FILTER_IGNORE
	glints.size = tile.size
	tile.add_child(glints)
	glints.draw.connect(_draw_glints.bind(glints))
	var burst := glints.create_tween()
	burst.tween_interval(0.16)
	burst.tween_method(func(t: float):
		glints.set_meta("phase",t)
		glints.queue_redraw(),0.0,1.0,1.03)
	burst.tween_callback(glints.queue_free)

func _draw_glints(c: Control) -> void:
	var time := float(c.get_meta("phase",0.0))
	var spots := [Vector2(77,18),Vector2(22,40),Vector2(28,13),Vector2(78,50),Vector2(66,15)]
	for i in spots.size():
		var t := clampf((time-i*0.13)/0.47,0,1)
		var pulse := sin(PI*t)
		if pulse<=0.02: continue
		var dir := Vector2(1 if i in [0,3,4] else -1,-1)
		var point: Vector2 = spots[i]+dir*Vector2(6,8)*(t-0.5)
		var radius := (11.0 if i in [0,1,4] else 7.0)*pulse
		c.draw_circle(point,radius*1.45,Color(1,0.86,0.25,pulse*0.32),true,-1,true)
		_star(c,point,radius)
		c.draw_circle(point,0.3*radius,Color.WHITE,true,-1,true)

func _slot_face(c: Control,id: String) -> void:
	var empty := id.is_empty()
	_box(c,Rect2(0,0,100,99),Color("c7e7fc") if empty else Color("ffd676"),18,2)
	_box(c,Rect2(2,2,96,90),ICE if empty else GOLD,16)
	if not empty:
		_award(c,id,Rect2(22,8,56,56))
		_txt(c,_cup_name(id),5,77,90,15,INK,true)
	elif mine:
		c.draw_circle(Vector2(50,34),16,Color.WHITE)
		c.draw_circle(Vector2(50,34),16,INK,false,1.6,true)
		for d in [Vector2(7,0),Vector2(0,7)]:
			c.draw_line(Vector2(50,34)-d,Vector2(50,34)+d,INK,3,true)
		_txt(c,_ko("등록","Add"),5,68,90,15,INK,true)
	else:
		_txt(c,tr("PROFILE_SLOT_EMPTY"),5,48,90,15,MUTED,true)

func _remember() -> void:
	if is_instance_valid(board):
		scroll_y = board.scroll_vertical

func _choose(i: int) -> void:
	_remember()
	Sfx.play("click")
	slot = i
	_build()
	if not fresh.is_empty():
		seen.set_value("seen",GameState.player_id,Achv.trophy_owned())
		seen.save(SEEN)
		fresh = []

func _apply(id: String) -> void:
	if slot < 0 or not mine:
		return
	Sfx.play("click")
	Achv.set_shown(slot,id)
	data = _my_data(data.weeks)
	landing = slot if id!="" and Achv.shown()[slot]==id else -1
	_home()

func _picker() -> void:
	var cups := Achv.trophies()
	var shown := _shown()
	var cur := shown[slot]
	_plate(Rect2(18,68,318,38),func(c):
		_box(c,Rect2(0,0,88,31),SUN,15,2)
		_txt(c,_ko("대표 %d번 칸","Slot %d")%(slot+1),4,16,80,15,INK,true)
		_txt(c,_ko("보유 ","Owned ")+"%d / %d"%[Achv.trophy_owned().size(),cups.size()],230,16,88,16,INK,true))
	var sc := ScrollContainer.new()
	sc.position = Vector2(18,113)
	sc.size = Vector2(318,422)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var list := Control.new()
	list.mouse_filter = MOUSE_FILTER_PASS
	list.custom_minimum_size = Vector2(0,cups.size()*85-7)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(list)
	for i in cups.size():
		var id := str(cups[i].id)
		var has := Achv.trophy_has(id)
		var r := Rect2(18,113+85*i,318,78)
		var row := _plate(r,func(c): _cup_row(c,id,has,shown))
		row.reparent(list,false)
		row.position = Vector2(0,85*i)
		if has and cur!=id:
			var b := _hit(r,_apply.bind(id))
			b.reparent(list,false)
			b.position = row.position
		if fresh.has(id):
			row.set_meta("new",true)
			var badge := _badge(Vector2.ZERO)
			badge.reparent(list,false)
			badge.position = row.position+Vector2(198,7)
	_action_key(Rect2(18,550,318 if cur=="" else 155,55),tr("SET_BACK"),close,WHITE)
	if cur!="":
		_action_key(Rect2(181,550,155,55),_ko("해제","Remove"),_apply.bind(""))

func _cup_row(c: Control,id: String,has: bool,shown: Array) -> void:
	var p := Achv.trophy_progress(id)
	_box(c,Rect2(0,0,318,78),GOLD if has else ICE,16,2 if has else 0)
	_award(c,id,Rect2(10,12,52,54))
	_txt(c,_cup_name(id),72,22,120 if c.has_meta("new") else 174,17)
	_txt(c,tr("TROPHY_%s_DESC"%id.trim_prefix("TR_")).format({"n":UiKit.commas(p.y)}),72,45,174,14,MUTED)
	_meter(c,Rect2(72,57,174,8),float(p.x)/maxi(1,p.y))
	if has:
		var action := _ko("등록","Add")
		if id in shown:
			action = _ko("전시 중","Shown") if shown[slot]==id else _ko("옮기기","Move")
		_box(c,Rect2(255,19,52,40),SUN,12,2)
		_txt(c,action,257,39,48,14,INK,true)
	else:
		c.draw_arc(Vector2(281,26),4,PI,TAU,14,INK,2,true)
		_box(c,Rect2(274,26,14,11),ICE,3,2)
		c.draw_line(Vector2(281,30),Vector2(281,34),INK,2)
		_txt(c,"%d/%d"%[p.x,p.y],251,50,61,14,INK,true)

func _edit() -> void:
	_remember()
	editing = true
	Sfx.play("click")
	_build()

func _rename() -> void:
	field = LineEdit.new()
	field.max_length = 12
	field.text = GameState.display_name()
	field.position = Vector2(18,107)
	field.scale = Vector2.ONE / 3
	field.size = Vector2(954,168)
	var sb := StyleBoxFlat.new()
	sb.bg_color = ICE
	sb.border_color = INK
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(42)
	sb.content_margin_left = 42
	sb.content_margin_right = 42
	field.add_theme_stylebox_override("normal",sb)
	field.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	field.add_theme_font_override("font",profile_font)
	field.add_theme_font_size_override("font_size",63)
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("caret_color",INK)
	field.add_theme_color_override("selection_color",Color("83cffe"))
	field.add_theme_color_override("font_selected_color",INK)
	panel.add_child(field)
	var info := _plate(Rect2(18,70,318,125),func(c):
		var n := field.text.strip_edges().length()
		_txt(c,_ko("새 닉네임","New nickname"),0,18,318,17)
		var msg := tr("FIRST_NICK_SHORT").format({"n":2}) if n<2 else _ko("한글, 영문, 숫자 등 2~12자","2–12 characters")
		_txt(c,msg,0,110,241,15,Color("d83250") if n<2 else MUTED)
		_txt(c,"%d / 12"%[n],263,110,55,15,MUTED,true))
	_action_key(Rect2(18,209,155,55),tr("UI_CANCEL"),close,WHITE)
	save = _action_key(Rect2(181,209,155,55),tr("NICK_CHANGE"),_submit)
	save.disabled = true
	field.text_changed.connect(func(s: String):
		var n := s.strip_edges()
		save.disabled = n.length()<2 or n==GameState.display_name()
		info.queue_redraw())
	field.text_submitted.connect(func(_s): _submit.call_deferred())
	field.grab_focus()
	field.caret_column = field.text.length()

func _submit() -> void:
	if not editing or save.disabled:
		return
	Sfx.play("click")
	field.release_focus()
	GameState.set_nickname(field.text.strip_edges())
	data.name = GameState.display_name()
	nickname_updated.emit()
	_home()

func _history(h: int) -> void:
	_plate(Rect2(18,461,318,h-14),func(c):
		_box(c,Rect2(Vector2.ZERO,c.size),ICE,16)
		if not data.weeks.is_empty():
			return
		_atlas(c,M.CUP,Rect2(26,26,42,42))
		var msg := _ko("아직 랭킹 기록이 없어요.","No ranking records yet.")
		var sub := _ko("참여한 기간이 끝나면 표시돼요.","Records appear after the period ends.")
		if state=="loading":
			msg = tr("PROFILE_LOADING")
			sub = ""
		elif state=="offline":
			msg = _ko("오프라인 상태예요.","Offline")
			sub = _ko("연결 후 기록을 확인해 주세요.","Connect to view records.")
		elif state=="fail":
			msg = _ko("랭킹 기록을 불러오지 못했어요.","Couldn’t load rankings.") if mine else tr("PROFILE_FAIL")
			sub = ""
		_txt(c,msg,76,28,230,17,INK,true)
		_txt(c,sub,76,60,230,14,MUTED,true))
	if state=="fail":
		var retry := _hit(Rect2(131,504,112,43),_load.bind(str(data.id)))
		retry.draw.connect(func():
			_box(retry,Rect2(6,1,100,34),Color.WHITE,17,2)
			_txt(retry,_ko("다시 시도","Retry"),10,18,92,15,INK,true))
	if data.weeks.is_empty():
		return
	board = ScrollContainer.new()
	board.position = Vector2(18,461)
	board.size = Vector2(318,h-14)
	board.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(board)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",0)
	board.add_child(list)
	var previous := {}
	var rises := {}
	for i in range(data.weeks.size()-1,-1,-1):
		var e: Dictionary = data.weeks[i]
		var mode := str(e.get("mode",""))
		if previous.has(mode):
			rises[i] = maxi(0,int(previous[mode])-int(e.rank))
		previous[mode] = int(e.rank)
	for i in mini(40,data.weeks.size()):
		var row := Control.new()
		row.custom_minimum_size.y = 47 if data.weeks.size()==2 else 54
		row.mouse_filter = MOUSE_FILTER_PASS
		var e: Dictionary = data.weeks[i]
		var rise := int(rises.get(i,0))
		row.draw.connect(func(): _rank_row(row,e,rise))
		list.add_child(row)
		if show_rise and rise>0 and i<3:
			row.set_meta("shine",1.0)
			row.create_tween().tween_method(func(v: float):
				row.set_meta("shine",v)
				row.queue_redraw(),1.0,0.0,1.5)
	show_rise = false
	board.set_deferred("scroll_vertical",scroll_y)

func _date(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t+32400)
	return "%02d.%02d"%[d.month,d.day]

func _rank_row(c: Control,e: Dictionary,rise: int) -> void:
	var week := int(e.get("week",0))
	var mode := str(e.get("mode",""))
	var rank := int(e.rank)
	var right := c.size.x-7
	var y := c.size.y/2
	if float(c.get_meta("shine",0.0)) > 0:
		_box(c,Rect2(3,2,right,c.size.y-4),Color(0.34,1,0.8,0.52*float(c.get_meta("shine"))),12)
	c.draw_line(Vector2(10,c.size.y),Vector2(right,c.size.y),Color("c9def6"),1)
	if rank<=3:
		UiKit.draw_tex(c,"medal%d.png"%rank,Rect2(10,y-15,31,30))
	else:
		_atlas(c,M.CUP,Rect2(10,y-15,31,30))
	_txt(c,tr("MODE_CLASSIC" if mode=="classic" else "MODE_ENDLESS"),48,y-10,133,16)
	var score := Ranks.value_text(mode,int(e.get("value",0)))
	if mode == "classic":
		score = tr("HUD_POINTS").format({"n":UiKit.commas(int(e.get("value",0)))})
	var line := _date(Plan.start_unix(week))+" – "+_date(Plan.end_unix(week)-1)+" · "+score
	_txt(c,line,48,y+10,right-122,13,MUTED)
	if rise>0:
		var col := Color("008567")
		c.draw_colored_polygon(PackedVector2Array([Vector2(right-102,y-7),Vector2(right-96,y-15),Vector2(right-90,y-7)]),col)
		_txt(c,str(rise),right-87,y-10,30,14,col)
	_txt(c,tr("RANK_POSITION").format({"rank":rank}),right-56,y-10,56,17,INK,true)
	_txt(c,_ko("%d명 중","of %d")%int(e.get("players",0)),right-68,y+10,68,13,MUTED,true)



func _my_data(weeks: Array) -> Dictionary:
	return {"id": Ranks.my_id(), "name": GameState.display_name(), "cat": GameState.selected_cat,
			"level": Account.level(), "shown": Achv.shown(), "trophies": Achv.trophy_owned(),
			"weeks": weeks}



static func mock_profile(base: Dictionary) -> Dictionary:
	var d := base.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cattris-profile-" + str(base.get("id", "")))
	var owned: Array = []
	for t: Dictionary in Achv.trophies():
		if rng.randf() < 0.45:
			owned.append(str(t.id))
	var shown: Array = []
	for id: String in owned:
		if shown.size() < 3:
			shown.append(id)
	while shown.size() < 3:
		shown.append("")
	d["trophies"] = owned
	d["shown"] = shown
	d["level"] = rng.randi_range(8, 50)
	var weeks: Array = []
	var w := Ranks.prev_week_id()
	for i in 7:
		for mode_key: String in ["classic", "endless"]:
			if rng.randf() < 0.3:
				continue
			var players := rng.randi_range(80, 400)
			var rank := rng.randi_range(1, 60) if rng.randf() < 0.7 else rng.randi_range(1, players)
			var v := rng.randi_range(20000, 260000) if mode_key == "classic" else rng.randi_range(18, 140)
			weeks.append({"week": w - i, "mode": mode_key, "rank": rank, "value": v,
					"players": players})
	d["weeks"] = weeks
	return d



func _shown() -> Array[String]:
	var out: Array[String] = []
	var arr: Variant = data.get("shown", [])
	for i in 3:
		var id := ""
		if arr is Array and i < (arr as Array).size():
			id = str(arr[i])
		if Achv.trophy(id).is_empty():
			id = ""
		out.append(id)
	return out



static func week_label(week: int) -> String:
	var t := Ranks.WEEK_ANCHOR + week * Ranks.WEEK_LEN + 9 * 3600
	var d := Time.get_datetime_dict_from_unix_time(t)
	return TranslationServer.translate("PROFILE_WEEK").format({"m": d.month, "d": d.day})



static func draw_trophy_cell(ci: Control, id: String, has: bool, selected := false) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	if selected:
		UiKit.round_rect_outline(ci, r, UiKit.TRAY, 18, 5, UiKit.SELECT_COL)
	elif has:
		UiKit.round_rect_outline(ci, r, UiKit.TRAY, 18, 3, UiKit.YELLOW_DEEP)
	else:
		UiKit.round_rect(ci, r, UiKit.PANEL, 18)
	var s := r.size.x - 22.0
	var pic := Rect2((r.size.x - s) / 2.0, 8.0, s, s)
	_award(ci, id, pic, Color.WHITE if has else Color(0.0, 0.0, 0.0, 0.22))
	if not has:
		UiKit.lock_icon(ci, pic.get_center(), s * 0.28)
	var name_s := TranslationServer.translate("TROPHY_%s_NAME" % id.trim_prefix("TR_"))
	UiKit.text(ci, name_s, Vector2(r.size.x / 2.0, r.size.y - 18.0), 18,
			UiKit.TEXT if has else UiKit.MUTED, true, 1, r.size.x - 10.0)
