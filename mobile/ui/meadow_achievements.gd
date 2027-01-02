extends "res://mobile/ui/meadow_buttons.gd"
## Portrait lobby achievements. Progress, ownership and grants belong to Achv.
signal closed
signal display_requested(id: String)

const SEEN := "user://achievement_reveals.cfg"
const ICONS := {"PLAY":M.CUP,"GACHA":M.CAPSULE,"GRADE":M.TIER,"LEVEL":M.MEDAL,"FEATURE_CAT":M.CAT}
enum { LIST, DETAIL, REWARDS }
var energy_target: Control
var can_target: Control
var page := LIST
var near := false
var scroll_y := 0
var sc: ScrollContainer
var bar: Control
var meters: Array[Control] = []
var fill := 0.0
var timer := 0.0
var art: Control
var reveal := false
var history := ConfigFile.new()
var claiming := false
var flights: Array = []
var wallet: Control
var saved_cans := 0
var saved_energy := 0
const LINK_TIME := 0.85
var _earned := {}
var _effects: Array[Control] = []
var _effect_end := 0.0

func _ready() -> void:
	super()
	history.load(SEEN)
	panel.item_rect_changed.connect(_refresh_reward_sizes)
	Achv.changed.connect(_changed)

func _refresh_reward_sizes() -> void:
	if visible and page == LIST:
		for cell in meters:
			if is_instance_valid(cell):
				cell.queue_redraw()

func _changed() -> void:
	if visible and page == LIST and not claiming:
		_refresh.call_deferred()

func _refresh() -> void:
	if visible and page == LIST and not claiming:
		_list(false)

func open() -> void:
	Achv.check()
	near = false
	scroll_y = 0
	show()
	_list(true)

func _dismiss() -> void:
	hide()
	_reset()
	closed.emit()

func close() -> void:
	if not visible or claiming:
		return
	Sfx.play("click")
	if page == REWARDS:
		_list(false,false,_earned)
	elif page != LIST:
		_list(false)
	else:
		dialog.dismiss(_dismiss)

func _reset(fade := false) -> void:
	_earned = {}
	_finish_effects()
	_clear_list_panel(sc if fade else null)
	art = null
	sc = null
	meters.clear()
	flights.clear()
	if is_instance_valid(wallet):
		wallet.hide()
		wallet.queue_free()
	wallet = null
	timer = 0.0
	fill = 0.0

func _process(dt: float) -> void:
	if not visible:
		return
	timer += dt
	if timer >= _effect_end and not _effects.is_empty():
		_finish_effects()
	for node in _effects:
		node.queue_redraw()
	if fill < 1.0:
		fill = smoothstep(0,0.68,timer)
		for c in meters:
			c.queue_redraw()
	if is_instance_valid(art):
		art.queue_redraw()
	if is_instance_valid(wallet) and timer < 3:
		wallet.queue_redraw()

func _lock(c: Control,p: Vector2) -> void:
	c.draw_arc(p-Vector2(0,1),3,PI,TAU,12,INK,1.5,true)
	_box(c,Rect2(p-Vector2(5,1),Vector2(10,7)),Color("cfebff"),2,1)
	c.draw_line(p+Vector2(0,1),p+Vector2(0,4),INK,1.4)

func _finish_effects() -> void:
	for node in _effects:
		node.queue_redraw()
	_effects.clear()
	_effect_end = 0.0

func _shine(c: Control,center: Vector2,phase: float,radius: float,count: int) -> void:
	if phase <= 0 or phase >= 1:
		return
	var size := 5.5*sin(PI*phase)
	var spread := radius*(1.0-0.35*pow(1.0-phase,3))
	for i in count:
		var v := Vector2.RIGHT.rotated(TAU*i/count+0.25)
		_star(c,center+v*spread*Vector2(1.08,1),size)

func _rim(c: Control,color: Color) -> void:
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(15)
	edge.set_border_width_all(2)
	edge.border_color = color
	c.draw_style_box(edge,Rect2(Vector2.ZERO,c.size).grow(-1))

func _link_text(links: Dictionary,complete: bool) -> String:
	if links.size()==1:
		var row: Dictionary = links.values()[0]
		var key := str(row.chain.id)
		if complete:
			return _ko("✓ %s 모두 완료","✓ %s complete")%tr("ACHV_%s_NAME"%key)
		var goal := UiKit.commas(row.goal)
		if key=="PLAY":
			goal += _ko("판"," games")
		elif key in ["GACHA","CATS","GOLD","GRADE","LEVEL"]:
			var units := {"GACHA":"개","CATS":"종","GOLD":"골드","GRADE":"단계","LEVEL":"레벨"}
			goal += _ko(units[key],"")
		return _ko("%d단계 · 목표 %s","Tier %d · Goal %s")%[Achv.next_tier(row.chain)+1,goal]
	if complete:
		return _ko("✓ 업적 %d종 완료","✓ %d goals complete")%links.size()
	return _ko("업적 %d종 갱신","%d goals updated")%links.size()

func _link_heading(c: Control,text: String,complete: bool) -> void:
	var alpha := 1.0-smoothstep(0.62,LINK_TIME,timer) if c in _effects else 0.0
	if alpha < 1.0:
		_txt(c,_ko("업적 목록","Goals"),0,27,187,21,Color(INK,1.0-alpha))
	if alpha <= 0:
		return
	var y := 11.0+5.0*pow(1.0-minf(timer/0.15,1.0),3)
	_box(c,Rect2(0,y,192,31),Color(SUN if complete else Color("abf7f4"),alpha),15)
	_txt(c,text,5,y+16,182,16,Color(INK,alpha),true)

func _list(animate: bool,fade := false,links := {}) -> void:
	_reset(fade)
	page = LIST
	var show_ready := animate and not M.Motion._skip()
	fill = 0.0 if animate else 1.0
	_sheet(tr("ACHV_TITLE"),716)
	var done := Achv.done_count()
	var total := Achv.total()
	var pending := Achv.claimable_count()
	meters.append(_plate(Rect2(18,65,318,26),func(c):
		_atlas(c,M.MEDAL,Rect2(0,1,25,25))
		_txt(c,_ko("달성 ","Done ")+"%d / %d"%[done,total],34,14,84,16)
		_meter(c,Rect2(120,8,198,12),fill*done/maxi(1,total),2)))
	var cups := Achv.trophies()
	var owned := Achv.trophy_owned()
	_plate(Rect2(18,104,318,114),func(c):
		_sky(c)
		_txt(c,tr("TROPHY_SHELF"),12,22,199,18)
		_box(c,Rect2(224,10,82,25),Color.WHITE,13)
		_txt(c,_ko("보유 ","Owned ")+"%d / %d"%[owned.size(),cups.size()],226,23,78,15,INK,true))
	for i in cups.size():
		var id := str(cups[i].id)
		var r := Rect2(28+i*61,146,54,60)
		var tile := _plate(r,_draw_cup.bind(id,owned.has(id)))
		var key := str(cups[i].chain)
		if owned.has(id) and links.has(key) and links[key].done:
			_effects.append(tile)
		var cup := _hit(r,_detail.bind(id))
		cup.draw.connect(func():
			tile.position.y = cup.position.y+2.7*M.press_depth(cup))
		if owned.has(id) and _new(id) and animate:
			tile.pivot_offset = tile.size/2
			var pop := tile.create_tween()
			pop.tween_property(tile,"scale",Vector2.ONE*1.14,0.28).set_delay(0.25)
			pop.tween_property(tile,"scale",Vector2.ONE,0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var complete := not links.is_empty() and links.values().all(func(row): return row.done)
	var message := _link_text(links,complete) if not links.is_empty() else ""
	var heading := _plate(Rect2(18,218,318,55),func(c): _link_heading(c,message,complete))
	if not links.is_empty():
		_effects.append(heading)
		_effect_end = LINK_TIME
	var sort_key := _hit(Rect2(235,222,106,46),_sort)
	sort_key.draw.connect(func():
		var dy := 2.7*M.press_depth(sort_key)
		_box(sort_key,Rect2(5,4+dy,96,40-dy),Color("b3cfed"),16,2)
		_box(sort_key,Rect2(7,6+dy,92,31),Color("bcf4ff") if near else WHITE,14)
		_txt(sort_key,_ko("달성 임박순","Closest") if near else _ko("기본 순서","Default"),9,23+dy,70,14,MUTED,true)
		for i in [-1,1]:
			var pt := Vector2(86+i*3,23+dy)
			sort_key.draw_line(pt-Vector2(0,5),pt+Vector2(0,5),INK,1.0,true)
			sort_key.draw_line(pt+Vector2(0,5*i),pt+Vector2(3*i,2*i),INK,1.0,true))
	var h := 351 if pending else 418
	sc = ScrollContainer.new()
	sc.position = Vector2(18,273)
	sc.size = Vector2(318,h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 5
	panel.add_child(sc)
	var list := Control.new()
	list.mouse_filter = MOUSE_FILTER_PASS
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(list)
	var rows := []
	for chain in Achv.chains():
		rows.append(_entry(chain))
	rows.sort_custom(func(a,b):
		if a.score == b.score:
			return a.order < b.order
		return a.score > b.score)
	var y := 0
	for row: Dictionary in rows:
		var rh := 102 if row.count else 96
		var cell := Control.new()
		cell.position.y = y
		cell.size = Vector2(318,rh)
		cell.mouse_filter = MOUSE_FILTER_PASS
		cell.draw.connect(_draw_row.bind(cell,row))
		list.add_child(cell)
		meters.append(cell)
		row.linked = links.has(row.chain.id)
		if row.linked or (show_ready and row.count and y < h):
			_effects.append(cell)
			if show_ready:
				_effect_end = 1.12
		if row.count:
			var b := _hit(Rect2(227,54,86,48),_claim.bind(row.chain))
			b.draw.connect(func():
				var dy := 2.7*M.press_depth(b)
				_box(b,Rect2(7,1+dy,74,40-dy),Color("ffb811"),12,2)
				_box(b,Rect2(9,3+dy,70,31),SUN,10)
				var action := tr("ACHV_CLAIM") if row.count==1 else _ko("%d개 받기","Claim %d")%row.count
				_txt(b,action,10,19+dy,67,16,INK,true))
			b.reparent(cell,false)
			b.mouse_filter = MOUSE_FILTER_PASS
		y += rh+8
	list.custom_minimum_size.y = y-8
	bar = _plate(Rect2(341,273,4,h),_rail_draw)
	var active := sc
	sc.get_v_scroll_bar().value_changed.connect(func(_v):
		if is_instance_valid(sc) and active == sc:
			scroll_y = sc.scroll_vertical
			bar.queue_redraw())
	sc.set_deferred("scroll_vertical",scroll_y)
	_fade_list(sc)
	if pending:
		var btn := _action_key(Rect2(18,636,318,55),"",_claim.bind({}))
		btn.draw.connect(func():
			var dy := 5*M.press_depth(btn)
			_picture(btn,"gift.png",Rect2(77,9+dy,32,32))
			_txt(btn,tr("ACHV_CLAIM_ALL")+" · "+_ko("%d개","%d")%pending,114,25+dy,145,21,INK,true))

func _rail_draw(c: Control) -> void:
	if not is_instance_valid(sc):
		return
	var sb := sc.get_v_scroll_bar()
	if sb.page >= sb.max_value:
		return
	var k := c.size.y/sb.max_value
	_box(c,Rect2(Vector2.ZERO,c.size),Color("deedff"),2)
	_box(c,Rect2(0,sb.value*k,4,sb.page*k),Color("83b2e2"),2)

func _sort() -> void:
	Sfx.play("click")
	near = not near
	scroll_y = 0
	_list(false,true)

func _entry(chain: Dictionary) -> Dictionary:
	var start := Achv.next_tier(chain)
	var n := Achv.tier_count(chain)
	var last := mini(start,n-1)
	var got := []
	for i in range(start,n):
		if not Achv.has(Achv.tier_id(chain,i)):
			break
		last = i
		got.append(chain.rewards[i])
	var done := start == n
	var goal := int(chain.goals[last])
	var current := goal if done or got.size() else mini(goal,Achv.value(chain.id))
	var score := 2.0 if got.size() else (-1.0 if done else (float(current)/goal if near else 0.0))
	var step := "%d~%d"%[start+1,last+1] if got.size()>1 else str(last+1)
	var rewards := _bundle(got if got.size() else [chain.rewards[last]])
	return {"chain":chain,"order":Achv.CHAINS.find(chain),"score":score,"done":done,
			"count":got.size(),"rewards":rewards,"goal":goal,"current":current,
			"step":tr("ACHV_TIER").format({"i":step,"m":n}) if n>1 else ""}

func _icon(c: Control,key: String,r: Rect2) -> void:
	match key:
		"energy":
			_atlas(c,M.BOLT,r)
		"cans":
			_picture(c,"can.png",r)
		_:
			_cat_art(c,key,r)

# 상단과 업적 목록의 확대율이 다르므로 같은 화면 높이로 환산한다.
func _bolt_side(cell: Control) -> float:
	if not is_instance_valid(energy_target):
		return 32.0
	var scale_y := cell.get_global_transform().get_scale().y
	if scale_y <= 0.0:
		return 32.0
	return minf(46.0,67.0*energy_target.get_global_transform().get_scale().y/scale_y)

func _draw_row(c: Control,row: Dictionary) -> void:
	var key := str(row.chain.id)
	var can := int(row.count)>0
	var cy := c.size.y/2.0
	_box(c,Rect2(Vector2.ZERO,c.size),GOLD if can else ICE,16,2 if can else 0)
	var icon := Rect2(7,cy-27,54,54)
	if ICONS.has(key):
		_atlas(c,ICONS[key],icon)
	elif key == "CATS":
		_cat_art(c,"cream",icon.grow(7))
	else:
		_picture(c,"coin.png" if key=="GOLD" else "art_play.png",icon)
	var label := tr("ACHV_%s_NAME"%key)
	var span := 154 if can else 163
	var tw := minf(profile_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,54).x/3,span-70 if row.step!="" else span)
	_txt(c,label,68,cy-27,tw+1,18)
	if row.step!="":
		var x := 73+tw
		_box(c,Rect2(x,cy-36,61,18),Color("ffde67") if can else Color("d6e9ff"),9)
		_txt(c,row.step,x+2,cy-27,57,12,Color("305485"),true)
	var text := tr("ACHV_%s_DESC"%key).format({"n":UiKit.commas(row.goal)})
	if TranslationServer.get_locale().begins_with("ko"):
		var desc := {"PLAY":"게임 %s판 플레이","GACHA":"캡슐 %s개 뽑기","GOLD":"골드 %s 모으기",
				"CATS":"고양이 %s종 모으기","GRADE":"고양이 한 마리 %s단계 달성","LEVEL":"계정 레벨 %s 달성"}
		if desc.has(key):
			text = desc[key]%UiKit.commas(row.goal)
		elif key=="FEATURE_CAT":
			text = "대표 캐릭터 설정하기"
		elif key=="REPLAY_WATCH":
			text = "랭킹에서 리플레이 보기"
	_txt(c,text,68,cy-2,span,15,MUTED)
	var num := UiKit.commas(row.current)+" / "+UiKit.commas(row.goal)
	var nw := minf(90,profile_font.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,39).x/3+2)
	var amount := fill
	if c in _effects:
		if row.linked:
			var alpha := 1.0-smoothstep(0.62,LINK_TIME,timer)
			_rim(c,Color("00b6c3",alpha))
			_shine(c,icon.get_center(),timer/0.49,25,5)
			if not row.done:
				amount = 1.0-pow(1.0-minf(timer/0.36,1.0),3)
		elif timer > 0.48:
			var u := (timer-0.48)/0.64
			_rim(c,Color("ffac13",sin(PI*u)))
			_shine(c,icon.get_center(),u,25,5)
	var row_y := cy+23
	_meter(c,Rect2(68,row_y-5,span-nw-6,10),amount*float(row.current)/int(row.goal))
	_txt(c,num,68+span-nw,row_y,nw,13,INK,true)
	var items: Array = row.rewards
	if row.done:
		_txt(c,tr("ACHV_COMPLETE"),244,cy,63,15,Color("007863"),true)
	elif not can:
		_box(c,Rect2(238,cy-39,72,78),WHITE,14)
		var rc := Rect2(251,cy-35,46,46)
		if items[0].key=="energy":
			var side := _bolt_side(c)
			rc=Rect2(rc.get_center()-Vector2.ONE*side/2,Vector2.ONE*side)
		_icon(c,items[0].key,rc if items[0].key in ["energy","cans"] else rc.grow(6))
		_txt(c,"×%d"%items[0].n,242,cy+24,64,17,INK,true)
	else:
		if items.size()>2:
			_picture(c,"gift.png",Rect2(254,8,26,26))
		elif items.size()==2:
			# 수량이 두 자리 이상이어도 옆 보상과 붙지 않도록 같은 열 아래에 놓는다.
			for i in items.size():
				var center := 248+i*44
				var side := minf(_bolt_side(c),34.0) if items[i].key=="energy" else 34.0
				_icon(c,items[i].key,Rect2(Vector2(center,19)-Vector2.ONE*side/2,Vector2.ONE*side))
				_txt(c,"×%d"%items[i].n,center-20,44,40,14,INK,true)
		else:
			var side := _bolt_side(c) if items[0].key=="energy" else 34.0
			_icon(c,items[0].key,Rect2(Vector2(257,27)-Vector2.ONE*side/2,Vector2.ONE*side))
			_txt(c,"×%d"%items[0].n,278,27,36,15,INK,true)

func _draw_cup(c: Control,id: String,owned: bool) -> void:
	_box(c,Rect2(0,0,54,60),Color("b2d9ff"),14,2)
	_box(c,Rect2(2,2,50,52),GOLD if owned else Color("f6fbff"),12)
	_picture(c,Achv.trophy_tex(id),Rect2(2,0,50,54))
	if not owned:
		c.draw_circle(Vector2(47,51),10,ICE)
		c.draw_circle(Vector2(47,51),10,INK,false,1.6,true)
		_lock(c,Vector2(47,50))
	elif _new(id):
		_star(c,Vector2(46,8),9)
	if c in _effects:
		_rim(c,Color("f9910c",1.0-smoothstep(0.62,LINK_TIME,timer)))
		_shine(c,c.size/2,timer/LINK_TIME,31,7)

func _new(id: String) -> bool:
	return id not in history.get_value("viewed",GameState.player_id,[])

func _detail(id: String) -> void:
	Sfx.play("click")
	_reset()
	page = DETAIL
	var owned := Achv.trophy_has(id)
	reveal = owned and _new(id)
	if reveal:
		var seen: Array = history.get_value("viewed",GameState.player_id,[])
		seen.append(id)
		history.set_value("viewed",GameState.player_id,seen)
		history.save(SEEN)
	_sheet(_ko("업적 트로피","Achievement trophy"),563)
	art = _plate(Rect2(18,65,318,201),_draw_art.bind(id,owned))
	var key := id.trim_prefix("TR_")
	var goal := tr("TROPHY_%s_DESC"%key)
	if TranslationServer.get_locale().begins_with("ko"):
		goal = {"PLAY":"게임 {n}판 플레이","CATS":"고양이 {n}종 모으기","GRADE":"고양이 한 마리를 {n}단계까지 키우기"}.get(key,goal)
	var p := Achv.trophy_progress(id)
	var remaining := p.y-p.x
	var hint := _ko("대표 트로피로 전시할 수 있어요.",tr("TROPHY_GOT"))
	if not owned:
		var words := {"PLAY":"%d판 더 플레이하면 획득해요.","CATS":"%d종 더 모으면 획득해요.",
				"GRADE":"%d단계 더 키우면 획득해요.","LEVEL":"레벨을 %d 더 올리면 획득해요.","MASTER":"%d단계를 더 달성하면 획득해요."}
		hint = _ko(words.get(key,"%d 남음"),"%d to go")%remaining
	meters.append(_plate(Rect2(18,270,318,200),func(c):
		_txt(c,tr("TROPHY_%s_NAME"%key),0,25,318,23,INK,true)
		_txt(c,goal.format({"n":UiKit.commas(p.y)}),0,56,318,17,MUTED,true)
		_box(c,Rect2(0,80,318,91),ICE,15)
		_txt(c,_ko("획득 진행도","Progress"),12,102,165,16)
		_txt(c,"%s / %s"%[UiKit.commas(p.x),UiKit.commas(p.y)],204,102,101,16,INK,true)
		_meter(c,Rect2(12,120,294,12),fill*p.x/maxi(p.y,1),2)
		_txt(c,hint,12,151,294,15,MUTED)
		_txt(c,_ko("프로필에 트로피를 3개까지 전시할 수 있어요.",tr("TROPHY_SHELF_HINT")),0,195,318,14,MUTED,true)))
	if owned:
		_action_key(Rect2(18,483,318,55),_ko("프로필에서 보기" if id in Achv.shown() else "프로필에 전시하기","View in profile"),_display.bind(id))
	else:
		_action_key(Rect2(18,483,318,55),tr("UI_OK"),close)

func _display(id: String) -> void:
	_dismiss()
	display_requested.emit(id)

func _draw_art(c: Control,id: String,owned: bool) -> void:
	_sky(c)
	var scale_in := 1.0
	if reveal:
		scale_in = 0.5+0.64*smoothstep(0,0.34,timer)-0.14*smoothstep(0.34,0.6,timer)
	var w := 136*scale_in
	_picture(c,Achv.trophy_tex(id),Rect2(Vector2(159,88+sin(timer*2.4)*3)-Vector2.ONE*w/2,Vector2.ONE*w))
	_sparkle(c)
	if reveal and timer<0.85:
		var t := smoothstep(0.0,0.85,timer)
		for i in 8:
			var d := Vector2.RIGHT.rotated(i*TAU/8)
			_star(c,Vector2(159,88)+d*(47+39*t),1+10*sin(PI*t))
		if timer<0.48:
			var pos := Vector2(159+76*t,96-122*t)
			c.draw_circle(pos,15,ICE)
			c.draw_circle(pos,15,INK,false,1.6,true)
			_lock(c,pos)
	_box(c,Rect2(119,162,80,30),SUN if owned else Color.WHITE,15,2)
	if not owned:
		_lock(c,Vector2(135,176))
	_txt(c,_ko("획득 완료" if owned else "미획득","Earned" if owned else "Locked"),121 if owned else 144,177,76 if owned else 51,15,INK,true)

func _sparkle(c: Control) -> void:
	_star(c,c.size*Vector2(0.18,0.4),9+sin(timer*4)*3)
	_star(c,c.size*Vector2(0.8,0.22),7+cos(timer*4)*2)
	_star(c,c.size*Vector2(0.77,0.76),8+sin(timer*5)*2)

func _bundle(got: Array) -> Array:
	var counts := {}
	for reward: Dictionary in got:
		if reward.has("cat"):
			var cat := str(reward.cat)
			counts[cat] = int(counts.get(cat,0))+int(reward.n)
		for key in ["cans","energy"]:
			if int(reward.get(key,0))>0:
				counts[key] = int(counts.get(key,0))+int(reward[key])
	var result := []
	# Match the two temporary wallet slots, even when cards share the reward page.
	for key in ["energy","cans"]:
		if counts.has(key):
			result.append({"key":key,"n":counts[key]})
	for key in counts:
		if key not in ["cans","energy"]:
			result.append({"key":key,"n":counts[key]})
	return result

func _claim(chain: Dictionary) -> void:
	if not visible or dialog.closing or claiming or page!=LIST:
		return
	claiming = true
	saved_cans = GameState.cans
	saved_energy = Bm.energy()
	# Compare actual grants, including tiers unlocked during claim_all().
	var before := {}
	if not M.Motion._skip():
		for item in Achv.chains():
			before[item.id] = Achv.next_tier(item)
	var got := []
	if chain.is_empty():
		got = Achv.claim_all()
	else:
		while Achv.claimable(chain):
			var reward := Achv.claim(chain,false)
			if reward.is_empty():
				break
			got.append(reward)
		if not got.is_empty():
			GameState.save_game()
			Achv.check()
			Achv.changed.emit()
	claiming = false
	if got.is_empty():
		return
	Sfx.play("click")
	scroll_y = 0
	_rewards(_bundle(got))
	for key in before:
		var item := Achv.chain(key)
		if Achv.next_tier(item)>before[key]:
			_earned[key] = _entry(item)

func _rewards(items: Array) -> void:
	_reset()
	page = REWARDS
	var cols := mini(3,items.size())
	var rows := ceili(items.size()/3.0)
	var rh := 143 if rows==1 else (115 if rows==2 else 85)
	var h := 303+rows*(rh+9)
	_sheet(_ko("보상 획득","Rewards"),h)
	art = _plate(Rect2(18,65,318,100),func(c):
		_sky(c)
		_picture(c,"sky_prize.png",Rect2(119,10,80,80))
		if not M.Motion._skip():
			_shine(c,Vector2(159,50),(timer-0.30)/0.57,42,6)
		_sparkle(c))
	var width := (318.0-(cols-1)*9.0)/cols
	for i in items.size():
		var item: Dictionary = items[i]
		var r := Rect2(18+(i%cols)*(width+9),181+floori(i/3.0)*(rh+9),width,rh)
		var tile := _plate(r,_prize.bind(item))
		tile.pivot_offset = tile.size/2
		tile.scale = Vector2.ONE*0.01
		var tween := tile.create_tween()
		tween.tween_property(tile,"scale",Vector2.ONE,0.42).set_delay(i*0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if item.key in ["energy","cans"]:
			var dest := energy_target if item.key=="energy" else can_target
			if is_instance_valid(dest):
				flights.append({"key":item.key,"to":dest,"tile":tile,"start":0.60+i*0.16})
	var pending := Achv.claimable_count()
	var msg := _ko("보상을 모두 받았어요!",tr("ACHV_GOT_ALL")) if not pending else _ko("받을 보상이 %d개 더 있어요.","%d more rewards available")%pending
	_plate(Rect2(18,h-118,318,30),func(c): _txt(c,msg,0,14,318,15,MUTED,true))
	_action_key(Rect2(18,h-80,318,55),tr("UI_OK"),close)
	wallet = Control.new()
	wallet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wallet.mouse_filter = MOUSE_FILTER_IGNORE
	wallet.draw.connect(_fly)
	add_child(wallet)

func _prize_icon(size_px: Vector2) -> Rect2:
	var side := minf(size_px.y-58,60)
	return Rect2((size_px-Vector2(side,side+50))*0.5,Vector2.ONE*side)

func _prize(c: Control,item: Dictionary) -> void:
	var key := str(item.key)
	var w := c.size.x
	var h := c.size.y
	var caption := ""
	var unit := "%d"
	match key:
		"energy":
			caption = _ko("행동력","Energy")
		"cans":
			caption = _ko("캔","Cans")
			unit = _ko("%d개","%d")
		_:
			caption = tr(GameState.get_cat(key).name)+_ko(" 카드"," card")
			unit = _ko("%d장","%d")
	_box(c,Rect2(Vector2.ZERO,c.size),ICE,16)
	_icon(c,key,_prize_icon(c.size))
	_txt(c,caption,4,h-51,w-8,16,INK,true)
	_txt(c,unit%item.n,4,h-23,w-8,19,INK,true)

func _fly() -> void:
	for f: Dictionary in flights:
		var key := str(f.key)
		var b: Control = f.to
		if not is_instance_valid(b):
			continue
		var rect := b.get_global_rect()
		var k := rect.size.y/40.0
		var mid := (wallet.get_global_transform().affine_inverse()*rect.get_center())/k
		var dest := mid-Vector2(30,0)
		var t := clampf((timer-f.start)/0.55,0,1)
		var pulse := sin(PI*clampf((timer-f.start-0.55)/0.35,0,1))
		wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
		var bounds := Rect2(mid-Vector2(49,20),Vector2(98,40)).grow(pulse*2)
		_box(wallet,bounds,Color.WHITE if key=="energy" else SUN,13,3)
		_icon(wallet,key,Rect2(dest-Vector2(12,12),Vector2(24,24)))
		var label := str(saved_cans if t<1 else GameState.cans)
		if key=="energy":
			label = "%d/%d"%[saved_energy if t<1 else Bm.energy(),Bm.ENERGY_MAX]
		wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k/3)
		M.label(wallet,label,Rect2((mid-Vector2(16,18))*3,Vector2(177,108)),57,INK,true,profile_font)
		wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
		if t>0 and t<1:
			var tile: Control = f.tile
			var icon := _prize_icon(tile.size)
			var local := wallet.get_global_transform().affine_inverse()*tile.get_global_transform()
			var start := (local*icon.get_center())/k
			var bend := -22.0 if key=="energy" else 22.0
			var at := start.lerp(dest,smoothstep(0,1,t))+Vector2(bend,-24)*sin(PI*t)
			var r := lerpf(icon.size.x*local.get_scale().x*0.5/k,12.0,t)
			_icon(wallet,key,Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2))
			_star(wallet,at+Vector2(18,20),6)
		wallet.draw_set_transform(Vector2.ZERO)
