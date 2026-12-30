extends "res://mobile/ui/meadow_buttons.gd"

signal profile_pressed(entry: Dictionary)
const Solo := preload("res://mobile/coop/solo_record.gd")
const Server := preload("res://mobile/battle/battle_server.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Breeze := preload("res://mobile/ui/meadow_breeze.gd")
const HISTORY := "user://rank_visit.cfg"
const TOP := 10
const NEAR := 10
const STEP := 51
const LIST_H := 304
const AZURE := Color("0768b8")
const PODIUM := [Color("fff5c6"),Color("e5effb"),Color("ffebd9")]

var multi := false
var nearby := false
var rewards := false
var request := 0
var rows: Array = []
var me := {}
var rank := 0
var total := 0
var minimum := 0
var rise := 0
var gap := 0
var offsets := [0,-1]
var sc: ScrollContainer
var bar: Control
var hero: Control
var skin := {}
var elapsed := 0.0
var mine: Control
var pulse := 0.0
var meta: Control
var bounds := {}

func open(survival: bool) -> void:
	multi = survival
	nearby = false
	rewards = false
	offsets = [0,-1]
	skin = GameState.cat_skin(GameState.selected_cat)
	elapsed = 0
	get_parent().move_child(self,-1)
	show()
	_reload()

func _reload() -> void:
	request += 1
	var token := request
	_message("loading")
	var data: Dictionary
	if multi:
		data = await Server.rank_board(TOP,NEAR)
	else:
		data = await Solo.board(TOP,NEAR)
	if token!=request or not visible:
		return
	if not (data.get("rows") is Array):
		var guest := OS.has_feature("web") and GameState.games_played==0 and not Cloud.authed() and Cloud.uid.is_empty()
		_message("guest" if guest else "fail")
		return
	rows = data.rows.filter(func(e): return e is Dictionary and int(e.get("rank",0))>0)
	me = data.me if data.get("me") is Dictionary else {}
	rank = int(me.get("rank",0))
	total = int(data.get("total",rows.size()))
	minimum = int(data.get("min_games",Reward.RANK_MIN_GAMES))
	gap = -1
	if not multi and rank>1:
		for e: Dictionary in rows:
			if int(e.rank)==rank-1:
				gap = maxi(0,int(e.get("floors",0))-int(me.get("floors",0)))
	_track(int(data.get("week",Ranks.week_id())))
	_board()

func _track(period: int) -> void:
	rise = 0
	if rank<=0:
		return
	var cfg := ConfigFile.new()
	cfg.load(HISTORY)
	var section := ("survival/" if multi else "solo/")+Ranks.my_id()
	var epoch := period if multi else 0
	if int(cfg.get_value(section,"season",-1))==epoch:
		rise = maxi(0,int(cfg.get_value(section,"rank",rank))-rank)
	cfg.set_value(section,"season",epoch)
	cfg.set_value(section,"rank",rank)
	cfg.save(HISTORY)

func close() -> void:
	if not visible:
		return
	Sfx.play("click")
	if rewards:
		rewards = false
		_board()
		return
	request += 1
	hide()
	_clear()

func _clear() -> void:
	sc = null
	bar = null
	hero = null
	mine = null
	meta = null
	for child in panel.get_children():
		child.hide()
		child.queue_free()

func _title() -> String:
	return tr("BATTLE_RANK_TITLE" if multi else "SOLO_RANK_TITLE")

func _process(dt: float) -> void:
	if not visible:
		return
	var before := elapsed
	elapsed += dt
	if is_instance_valid(hero):
		hero.queue_redraw()
	if is_instance_valid(mine) and pulse>0:
		pulse = maxf(0,pulse-dt)
		mine.queue_redraw()
	if multi and is_instance_valid(meta) and int(before)!=int(elapsed):
		meta.queue_redraw()

func _scene(big: bool) -> void:
	hero = _plate(Rect2(18,66,318,167 if big else 132),func(c): _paint_scene(c,big))
	hero.clip_contents = true
	var breeze := Breeze.new()
	breeze.position = Vector2(159,100) if big else Vector2(63,81)
	breeze.scale = Vector2.ONE*(0.37 if big else 0.285)
	hero.add_child(breeze)

func _paint_scene(c: Control,big: bool) -> void:
	var wave := sin(elapsed*TAU/8.0)
	_sky(c,SKY.get_height()*(0.03+0.022*wave))
	var x := 159 if big else 63
	var y := 100 if big else 81
	var w := 158 if big else 119
	c.draw_texture_rect(ISLE,Rect2(x-w*0.5,y-8,w,w*0.5),false)
	_star(c,Vector2(x-0.45*w,44+wave*2),7)
	_star(c,Vector2(x+0.38*w,25-wave*2),6)
	var s := (69 if big else 53)+sin(elapsed*2.8)*0.95
	_idle_cat(c,Vector2(x,y-s*0.5),s,skin,elapsed)

func _message(state: String) -> void:
	_clear()
	_sheet(_title(),452)
	_scene(true)
	var heading := tr("RANK_LOADING")
	var line1 := ""
	var line2 := ""
	match state:
		"guest":
			heading = _ko("아직 플레이 기록이 없어요","No games yet")
			line1 = _ko("한 판을 시작하면 순위표가 열려요.","Start a game to unlock the leaderboard.")
			line2 = _ko("시즌 순위 등록은 서버 기록 %d판부터예요.","Qualify with %d online games.")%Reward.RANK_MIN_GAMES if multi else _ko("최고 층수가 내 기록으로 남아요.","Your highest floor is saved.")
			_footer(_ko("플레이 탭으로","Back to Play"),close)
		"fail":
			heading = _ko("순위를 불러오지 못했어요","Could not load rankings")
			line1 = _ko("인터넷 연결을 확인한 뒤","Check your connection")
			line2 = _ko("다시 시도해 주세요.","and try again.")
			_action_key(Rect2(18,372,155,55),_ko("닫기","Close"),close,WHITE)
			_action_key(Rect2(181,372,155,55),_ko("다시 시도","Retry"),_reload)
		_:
			_footer(_ko("닫기","Close"),close,WHITE)
	_plate(Rect2(18,245,318,110),func(c):
		_txt(c,heading,4,18,310,22,INK,true)
		_txt(c,line1,4,54,310,17,MUTED,true)
		_txt(c,line2,4,79,310,17,MUTED,true))

func _board() -> void:
	_clear()
	_sheet(_title(),716)
	_scene(false)
	_plate(Rect2(141,76,185,112),_summary)
	meta = _plate(Rect2(18,198,318,37),_rule)
	_plate(Rect2(18,235,318,46),func(c): _box(c,Rect2(0,0,318,46),Color("d7edff"),19))
	for i in 2:
		var label := _ko("상위 10명","Top 10") if i==0 else _ko("내 주변","Around me")
		var r := Rect2(21+157*i,238,155,40)
		if nearby==(i==1):
			_key(r,label,_select.bind(i),SUN,18,16)
		else:
			var off := i==1 and rank<=0
			var btn := _hit(r,_select.bind(i))
			btn.disabled = off
			btn.accessibility_name = label
			btn.draw.connect(func(): _txt(btn,label,3,21 if btn.button_pressed else 19,149,18,MUTED if off else INK,true))
	_plate(Rect2(18,281,318,32),_columns)
	_list()
	if multi:
		var reward_btn := _key(Rect2(18,636,155,55),"",_prizes,CYAN,19,16,func(b,y):
			_picture(b,"gift.png",Rect2(31,y-11,22,22))
			_txt(b,_ko("순위 보상","Rewards"),56,y,76,19,INK,true))
		reward_btn.accessibility_name = _ko("순위 보상","Rewards")
		_action_key(Rect2(181,636,155,55),tr("UI_OK"),close)
	else:
		_footer(tr("UI_OK"),close)

func _summary(c: Control) -> void:
	_box(c,Rect2(0,0,185,112),Color.WHITE,15)
	_box(c,Rect2(9,76,167,27),ICE,10)
	var score := int(me.get("trophy" if multi else "floors",0))
	if rank<=0:
		var games := int(me.get("games",0))
		_txt(c,_ko("순위 등록 전","Not ranked"),6,23,173,18,INK,true)
		var progress := _ko("%d / %d판","%d / %d games")%[games,minimum] if multi else _ko("내 최고 기록","Personal best")
		_txt(c,progress,6,53,173,22,INK,true)
		var hint := _ko("기록을 기다리고 있어요","Awaiting score")
		if multi and games<minimum:
			hint = _ko("%d판 더 완료하면 등록","%d more to qualify")%(minimum-games)
		elif not multi:
			hint = tr("HUD_FLOOR").format({"n":UiKit.commas(Solo.best())}) if Solo.best()>0 else _ko("한 판을 완료해 보세요","Finish a run")
		_txt(c,hint,11,90,163,15,AZURE,true)
		return
	var gained := rise>0
	_box(c,Rect2(13,13,47 if gained else 33,24),SUN,12,2)
	if gained:
		c.draw_colored_polygon(PackedVector2Array([Vector2(19,28),Vector2(24,20),Vector2(29,28)]),INK)
		_txt(c,str(rise),30,25,26,15,INK,true)
	else:
		_txt(c,tr("RANK_ME"),16,25,27,15,INK,true)
	var x := 60 if gained else 48
	_txt(c,tr("RANK_POSITION").format({"rank":UiKit.commas(rank)}),x,25,117-x,28,INK,true)
	_txt(c,"/ "+_ko("%s명","%s")%UiKit.commas(total),119,26,61,15,MUTED)
	if multi:
		_picture(c,Rules.tier_image(Rules.tier_index(score)),Rect2(29,43,23,23))
		_txt(c,tr(Rules.tier_key(score))+" · "+UiKit.commas(score),56,55,111,18)
		var cans := int(Reward.rank_prize(rank)[1])
		if cans>0:
			_txt(c,_ko("예상 순위 보상","Est. reward"),12,90,89,15,INK,true)
			_picture(c,"can.png",Rect2(101,79,22,21))
			_txt(c,_ko("%d개","×%d")%cans,126,90,48,15)
		else:
			_txt(c,_ko("%d위까지 순위 보상","Rewards for top %d")%Reward.RANK_TOP,10,90,165,15,AZURE,true)
	else:
		var best := maxi(score,Solo.best())
		_txt(c,_ko("최고 기록   ","Best   ")+tr("HUD_FLOOR").format({"n":UiKit.commas(best)}),8,55,169,18,INK,true)
		var diff := _ko("최고 순위예요!","Top of the board!")
		if best>score:
			diff = _ko("순위 반영 대기 중","Update pending")
		elif rank>1:
			diff = _ko("%d위와 %s층 차이","Gap to #%d · %s floors")%[rank-1,UiKit.commas(gap)] if gap>=0 else _ko("현재 순위","Current rank")
		_txt(c,diff,11,90,163,15,AZURE,true)

func _rule(c: Control) -> void:
	if multi:
		_txt(c,tr("RANK_RESET_SHORT").format({"time":Ranks.week_remaining_text()}),17,19,155,15,AZURE,true)
		_txt(c,_ko("· 서버 기록 %d판 이상","· %d online games")%minimum,172,19,128,15,MUTED,true)
	else:
		_txt(c,_ko("가장 높이 오른 층수를 기준으로 순위를 정해요.",tr("SOLO_RANK_RULE")),0,19,318,15,MUTED,true)


func _columns(c: Control) -> void:
	_txt(c,tr("RANK_COL_RANK"),0,16,47,15,MUTED,true)
	if multi:
		_txt(c,tr("RANK_COL_TIER"),47,16,37,15,MUTED,true)
	_txt(c,tr("RANK_COL_NAME"),90 if multi else 53,16,118,15,MUTED)
	_txt(c,tr("RANK_COL_TROPHY" if multi else "RANK_COL_FLOORS"),239,16,68,15,MUTED,true)

func _select(index: int) -> void:
	if not visible or rewards or (index==1 and rank==0):
		return
	Sfx.play("click")
	var same := nearby==(index==1)
	offsets[int(nearby)] = sc.scroll_vertical
	nearby = index==1
	if same:
		offsets[index] = -1 if nearby else 0
	_board()

func _list() -> void:
	sc = ScrollContainer.new()
	sc.position = Vector2(18,313)
	sc.size = Vector2(318,LIST_H)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 5
	panel.add_child(sc)
	var list := Control.new()
	list.mouse_filter = MOUSE_FILTER_PASS
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(list)
	var n := 0
	var focus := 0
	for entry: Dictionary in rows:
		var pos := int(entry.rank)
		if pos<1 or (absi(pos-rank)>NEAR if nearby else pos>TOP):
			continue
		var own := rank==pos
		var b := _hit(Rect2(0,n*STEP,318,46),_visit.bind(entry))
		b.reparent(list,false)
		b.mouse_filter = MOUSE_FILTER_PASS
		b.accessibility_name = str(pos)+" "+str(entry.get("name",""))
		b.draw.connect(_row.bind(b,entry,n))
		if own:
			focus = maxi(0,(n-2)*STEP)
			mine = b
			pulse = 1.1
		n += 1
	list.custom_minimum_size = Vector2(318,maxi(0,n*STEP-5))
	if n==0:
		_plate(Rect2(18,400,318,100),func(c):
			_txt(c,_ko("아직 등록된 순위가 없어요.","No rankings yet"),0,35,318,19,INK,true)
			_txt(c,_ko("첫 기록에 도전해 보세요!","Set the first record!"),0,66,318,16,MUTED,true))
	bar = _plate(Rect2(341,313,4,LIST_H),_rail)
	sc.get_v_scroll_bar().value_changed.connect(func(_v):
		if is_instance_valid(bar):
			bar.queue_redraw())
	var offset := int(offsets[int(nearby)])
	sc.set_deferred("scroll_vertical",focus if offset<0 else offset)

func _rail(c: Control) -> void:
	if not is_instance_valid(sc):
		return
	var sb := sc.get_v_scroll_bar()
	if sb.max_value<=sb.page:
		return
	_box(c,Rect2(0,0,4,LIST_H),ICE,2)
	_box(c,Rect2(0,LIST_H*sb.value/sb.max_value,4,LIST_H*sb.page/sb.max_value),Color("86bde9"),2)

func _row(c: Button,e: Dictionary,index: int) -> void:
	var pos := int(e.rank)
	var own := rank==pos
	var bg := Color("eef6ff") if index%2==0 else Color("e6f2ff")
	if pos<=3:
		bg = PODIUM[pos-1]
	if own:
		bg = Color("fff2aa").lerp(SUN,0.45*sin(PI*pulse/1.1))
		_box(c,Rect2(0,0,318,46),Color("e7a000"),13)
	if c.button_pressed:
		bg = bg.darkened(0.09)
	_box(c,Rect2(2,2,314,42) if own else Rect2(0,0,318,46),bg,11 if own else 13)
	if pos<=3:
		_picture(c,"medal%d.png"%pos,Rect2(5,6,37,34))
	else:
		_txt(c,UiKit.commas(pos),2,23,43,19,INK,true)
	var value := int(e.get("trophy" if multi else "floors",0))
	if multi:
		_picture(c,Rules.tier_image(Rules.tier_index(value)),Rect2(51,9,28,28))
	var x := 84 if multi else 47
	var id := GameState.selected_cat if own else str(e.get("cat",""))
	_portrait(c,id if GameState.has_cat(id) else "cream",Vector2(x+17,23))
	var nick := GameState.display_name() if own else str(e.get("name",""))
	var width := (110 if multi else 137)-(26 if own else 0)
	_txt(c,nick if nick!="" else "???",x+40,23,width,17)
	if own:
		var tag := x+44+mini(width,ceili(profile_font.get_string_size(nick,HORIZONTAL_ALIGNMENT_LEFT,-1,51).x/3))
		_box(c,Rect2(tag,13,21,20),INK,10)
		_txt(c,tr("RANK_ME"),tag+1,23,19,12,Color.WHITE,true)
	var score := UiKit.commas(value) if multi else tr("HUD_FLOOR").format({"n":UiKit.commas(value)})
	var sw := minf(60 if multi else 72,ceil(profile_font.get_string_size(score,HORIZONTAL_ALIGNMENT_LEFT,-1,57).x/3)+1)
	_txt(c,score,298-sw,23,sw,19)
	c.draw_polyline(PackedVector2Array([Vector2(306,19),Vector2(310,23),Vector2(306,27)]),MUTED,2,true)

# Artwork padding differs by cat. Measure each base sprite only once.
func _portrait(c: Control,id: String,center: Vector2) -> void:
	var tex := CatSprite.tier_texture(str(GameState.get_cat(id).get("char","char01")),0)
	if not tex:
		return
	var filtered := _filtered(tex)
	if not bounds.has(tex):
		var im := filtered.get_image()
		var region := Rect2(Vector2.ZERO,tex.get_size())
		if im!=null and not im.is_compressed():
			var used := im.get_used_rect()
			if used.has_area():
				region = Rect2(used)
		bounds[tex] = region
	var rect: Rect2 = bounds[tex]
	var size_px := rect.size*minf(31.0/rect.size.x,35.0/rect.size.y)
	c.draw_texture_rect_region(filtered,Rect2(center-size_px/2,size_px),rect)

func _visit(e: Dictionary) -> void:
	if not visible or rewards:
		return
	Sfx.play("click")
	var entry := e.duplicate()
	if int(e.rank)==rank:
		entry.id = Ranks.my_id()
	profile_pressed.emit(entry)

func _prizes() -> void:
	if not visible or rewards:
		return
	Sfx.play("click")
	offsets[int(nearby)] = sc.scroll_vertical
	rewards = true
	_clear()
	_sheet(_ko("시즌 순위 보상","Season rewards"),512)
	_plate(Rect2(18,76,318,340),_prize_table)
	_footer(tr("UI_OK"),close)

func _prize_table(c: Control) -> void:
	var cans := int(Reward.rank_prize(rank)[1])
	var hint := _ko("서버 기록 %d판부터 순위 보상 대상이에요.","Play %d online games to qualify.")%minimum
	if rank>0:
		hint = _ko("현재 %d위 · 예상 보상 캔 %d개","Rank %d · Est. %d cans")%[rank,cans]
	_box(c,Rect2(0,0,318,40),Color("e7f5ff"),12)
	_txt(c,hint,6,20,306,16,INK,true)
	var first := 1
	var y := 51
	for row in Reward.RANK_PRIZES:
		var last := int(row[0])
		var band := str(first) if first==last else "%d ~ %d"%[first,last]
		var current := rank>=first and rank<=last
		_box(c,Rect2(0,y,318,42),Color("fff2a2") if current else ICE,12)
		_txt(c,_ko("%s위","#%s")%band,25,y+21,160,17)
		_picture(c,"can.png",Rect2(229,y+10,23,22))
		_txt(c,_ko("%d개","×%d")%int(row[2]),258,y+21,50,17)
		first = last+1
		y += 50
	_txt(c,_ko("시즌 마감 시 최종 순위로 결정돼요.","Based on final season rank."),0,321,318,15,MUTED,true)


