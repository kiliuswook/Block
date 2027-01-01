extends "res://mobile/ui/meadow_buttons.gd"

signal mail_pressed
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Coop := preload("res://mobile/coop/coop_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Server := preload("res://mobile/battle/battle_server.gd")
const Mail := preload("res://mobile/mail/mail_box.gd")
const BLUE := Color("0768ae")
const BLOCKS := [Color("6ee8fe"),SUN,Color("ff8ca1"),Color("a59eff"),Color("66ebaa")]
enum { GUIDE, MATCH, TIER, SEASON, SCORE }
var expanded := false
var page := GUIDE
var last_tab := MATCH
var example := 0
var elapsed := 0.0
var art := preload("res://mobile/ui/rule_art.gd").new()
var illustrations: Array[Control] = []
var demo := -1
var age := 0.0
var scene: Control
var cat := ""
var skin := {}
var card_art: Texture2D
var card_region := Rect2()
var score := 0
var tier := 0
var stamp := -1
var pending := false
var request := 0
var state := ""
var rank := 0
var total := 0
var games := 0
var minimum := Reward.RANK_MIN_GAMES
var _body: Array = []
var _table_view: Control

func open(rewards: bool) -> void:
	request += 1
	state = ""
	minimum = Reward.RANK_MIN_GAMES
	rank = 0
	games = 0
	expanded = false
	example = 0
	last_tab = MATCH
	page = MATCH if rewards else GUIDE
	resume()

func resume() -> void:
	get_parent().move_child(self,-1)
	show()
	_switch(page)

func close() -> void:
	request += 1
	dialog.dismiss(hide)
	Sfx.play("click")

func _process(dt: float) -> void:
	if not visible:
		return
	elapsed += dt
	if demo >= 0:
		age += dt
		if age > 3.2:
			demo = -1
	scene.queue_redraw()
	if page == GUIDE:
		art.advance(dt)
		for tile in illustrations:
			tile.queue_redraw()
	if page in [MATCH,TIER,SEASON] and Mail.stamp != stamp:
		stamp = Mail.stamp
		if pending != _has_mail():
			_build()

func _has_mail() -> bool:
	return Mail.shown() and Mail.unclaimed().any(func(m): return m.get("kind","")=="tier" or (m.get("kind","")=="rank" and m.get("mode","") in ["battle","coop","multi"]))

func _switch(next: int) -> void:
	var previous := page
	page = next
	demo = -1
	if page in [MATCH,TIER,SEASON]:
		last_tab = page
	score = Store.trophy()
	tier = Rules.tier_index(score)
	skin = GameState.cat_skin(GameState.selected_cat)
	var reward_id := GameState.battle_cat()
	if reward_id != cat or card_art == null:
		cat = reward_id
		_load_card_art()
	_build(previous)
	if page == SEASON and state in ["","fail"]:
		_load_rank()

func _load_rank() -> void:
	state = "loading"
	var token := request
	var data := await Server.rank_board(10,10)
	if token != request:
		return
	if data.get("rows") is Array:
		var me: Dictionary = data.me if data.get("me") is Dictionary else {}
		rank = int(me.get("rank",0))
		total = int(data.get("total",data.rows.size()))
		minimum = int(data.get("min_games",Reward.RANK_MIN_GAMES))
		games = int(me.get("games",0))
		state = "ok"
	else:
		state = "guest" if GameState.games_played == 0 and not Cloud.authed() else "fail"
	if visible and page == SEASON:
		# A quick response may arrive while the tab is still sliding.
		scene.queue_redraw()
		_table_view.queue_redraw()

func _build(previous := -1,previous_example := -1) -> void:
	illustrations.clear()
	var guide := page == GUIDE
	var whole := guide or previous==GUIDE or page==SCORE or previous==SCORE
	var h := 592
	var title := _ko("4인 냥이 서바이벌","4 Cat Survival")
	if page==SCORE:
		title = _ko("트로피 계산","Trophy examples")
		h = 452
	elif not guide:
		stamp = Mail.stamp
		pending = _has_mail()
		title = _ko("서바이벌 보상","Survival rewards")
		h += (78 if page==MATCH and expanded else 0)+(47 if pending else 0)
	var old := []
	if previous_example>=0 and not M.Motion._skip():
		old = [_table_view]
	elif previous>=0 and previous!=page and not _body.is_empty() and not M.Motion._skip():
		if not whole:
			old = [scene,_table_view]
		elif panel.size.y==h:
			old = _body
	_clear_switch(old)
	_body = []
	_sheet(title,h)
	var first := panel.get_child_count()
	if page==SCORE:
		_score_page()
		_switch_content(old,[_table_view],(example-previous_example)*79,0.24)
		return
	if guide:
		scene = _plate(Rect2(18,64,318,135),_intro)
		scene.clip_contents = true
		_rules()
	else:
		_rewards()
	var link := _key(Rect2(18,h-80,155,55),"",_switch.bind(last_tab if guide else GUIDE),CYAN,19,16,func(b,y):
		if guide:
			_atlas(b,M.GIFT,Rect2(30,y-10,20,20))
		_txt(b,_ko("보상 보기","Rewards") if guide else _ko("게임 설명","How to play"),50 if guide else 5,y,83 if guide else 145,19,INK,true))
	link.accessibility_name = _ko("보상 보기","Rewards") if guide else _ko("게임 설명","How to play")
	_action_key(Rect2(181,h-80,155,55),_ko("확인","OK"),close)
	_body = panel.get_children().slice(first)
	_switch_content(old,_body if whole else [scene,_table_view],0 if whole else (page-previous)*105,0.24,not whole)

func _tag(c: Control,r: Rect2,s: String) -> void:
	_box(c,r,SUN,16,2)
	_txt(c,s,r.position.x+6,r.get_center().y,r.size.x-12,16,INK,true)

func _block(c: Control,x: float,y: float,col: Color) -> void:
	_box(c,Rect2(x,y,34,34),col,7,2)
	_box(c,Rect2(x+5,y+5,8,4),Color("ffffff96"),2)

func _intro(c: Control) -> void:
	_sky(c,10*sin(elapsed))
	_star(c,Vector2(25,32),8)
	_star(c,Vector2(297,48),6)
	if demo >= 0:
		_preview(c)
		return
	_tag(c,Rect2(51,10,216,32),_ko("마지막까지 살아남으면 승리!","Be the last cat standing!"))
	for i in 10:
		_block(c,34*i-11,116 if i in [0,1,9] else (107 if i<5 else 111),BLOCKS[i>>1])
	for i in 4:
		var s := [36,40,37,38][i] as int
		var foot := [116,107,111,111][i] as int
		var size_px := s+sin(elapsed*2.8+i)*0.9
		_idle_cat(c,Vector2([26,110,191,267][i],foot-size_px/2),size_px,{"sprite":["char03","char01","char02","char06"][i],"tier":0},elapsed+i*0.76)

func _play(i: int) -> void:
	demo = i
	age = 0
	Sfx.play("click")

# Illustrate the rule without spawning gameplay objects or awarding progress.
func _preview(c: Control) -> void:
	var t := clampf(age/2.8,0,1)
	var label := ""
	if demo == 0:
		label = _ko("점프로 용암을 피해요","Jump above the lava")
		for i in 4:
			_block(c,50+i*62,118-i*14,BLOCKS[i])
		var y := 135-46*t
		art.lava(c,y,318,135,1.22)
		_idle_cat(c,Vector2(67+186*t,104-42*t-15*absf(sin(t*PI*3))),26,skin,elapsed,0.5)
	elif demo == 1:
		var skill := t>=0.5
		label = _ko("스킬로 막대를 부숴요","Break the bar with a skill") if skill else _ko("빈틈으로 이동해요","Move into the gap")
		var f := (t-0.5 if skill else t)*2
		var x := 159.0 if skill else lerpf(65,159,smoothstep(0,0.55,f))
		_idle_cat(c,Vector2(x,108),36,skin,elapsed)
		for i in 11:
			if not skill and i in [4,5,6]:
				continue
			var split := maxf(0,f-0.42) if skill and i in [4,5,6] else 0.0
			if split < 0.28:
				art.jam(c,Vector2(5+i*28+(i-5)*180*split,12+124*f-260*split),28)
		if skill:
			_star(c,Vector2(159,92-minf(f,0.42)*65),8+20*maxf(0,1-absf(f-0.42)*9))
	else:
		label = _ko("마지막까지 남으면 1위!","Last survivor wins!")
		for i in 4:
			var fall := clampf(t*4-i,0,1) if i<3 else 0.0
			var x := 48+i*74
			_idle_cat(c,Vector2(x,99+90*fall),36,{"sprite":"char0%d"%(i+1),"tier":0},elapsed+i)
			if fall>0.6 or (i==3 and t>0.75):
				_tag(c,Rect2(x-22,45,44,25),_place(4-i))
	_tag(c,Rect2(51,6,216,30),label)

func _place(n: int) -> String:
	return tr("RANK_POSITION").format({"rank":n})

func _rules() -> void:
	var rows := [
		[_ko("용암보다 빠르게 올라가요","Outrun the lava"),_ko("네 냥이가 같은 블록을 딛고 올라가요.","Four cats climb the same blocks."),_ko("쓰러지면 바로 탈락해요.","Fall and you're out.")],
		[_ko("막대는 피하거나 부숴요","Dodge the bar"),_ko("틈이나 블록 아래로 피하세요.","Find a gap, hide under blocks or"),_ko("틈이 좁아지면 스킬로 막대를 부숴요.","break it. Gaps get smaller.")],
		[_ko("오래 버틸수록 높은 순위!","Survive to rank higher!"),_ko("먼저 탈락하면 순위가 낮아요.","Early exits rank lower."),_ko("살아남은 냥이는 최고 층수로 겨뤄요.","Survivors rank by peak floor.")]]
	for i in 3:
		var b := _hit(Rect2(18,205+80*i,318,80),_play.bind(i))
		b.accessibility_name = rows[i][0]
		b.draw.connect(_rule.bind(b,i,rows[i]))
		var tile := _plate(Rect2(21,214+80*i,62,62),func(c): art.paint(i,c))
		tile.clip_contents = true
		illustrations.append(tile)
	var more := _key(Rect2(18,453,318,46),"",_switch.bind(SCORE),ICE,17,14,func(b,y):
		_atlas(b,M.CUP,Rect2(12,y-12,24,24))
		_txt(b,_ko("순위별 트로피","Trophies"),43,y,153,18)
		_txt(b,_ko("예시 보기 ›","Examples ›"),196,y,115,16,BLUE,true))
	more.accessibility_name = _ko("트로피 예시 보기","Trophy examples")

func _score_page() -> void:
	scene = _plate(Rect2(18,65,318,72),func(c):
		_box(c,Rect2(0,0,318,72),ICE,15)
		_picture(c,Rules.tier_image(tier),Rect2(16,10,52,52))
		_txt(c,tr(Rules.tier_key(score))+" · "+UiKit.commas(score),76,23,232,21,INK,true)
		_txt(c,_ko("상대와의 점수 차이를 선택하세요","Select the rivals’ score offset"),70,49,242,15,BLUE,true))
	var labels := [_ko("동점","Equal"),"+200","-%d"%mini(score,200) if score>0 else "0","AI"]
	_plate(Rect2(18,148,318,47),func(c): _box(c,Rect2(0,0,318,47),ICE,18))
	_joined_tabs(labels,example,Rect2(21,151,75,41),79,_choose_example)
	_table_view = _plate(Rect2(18,196,318,162),_trophies)
	_footer(_ko("게임 설명으로","Back to rules"),_switch.bind(GUIDE))

func _choose_example(i: int) -> void:
	if i==example:
		return
	var previous := example
	example = i
	_build(SCORE,previous)

func _rule(c: Button,i: int,lines: Array) -> void:
	if i:
		c.draw_line(Vector2.ZERO,Vector2(318,0),Color("d9edff"),2)
	_txt(c,lines[0],72,18,218,18)
	_txt(c,lines[1],72,41,246,15,MUTED)
	_txt(c,lines[2],72,61,246,15,MUTED)
	var y := 17+2.7*M.press_depth(c)
	c.draw_circle(Vector2(305,20),10,BLUE)
	c.draw_circle(Vector2(305,y),10,CYAN)
	c.draw_circle(Vector2(305,y),10,INK,false,1.5,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(303,y-5),Vector2(310,y),Vector2(303,y+5)]),INK)

func _trophies(c: Control) -> void:
	_txt(c,_ko("순위별 트로피","Trophies"),0,22,318,18,INK,true)
	var rival := maxi(0,score+int([0,200,-200,0][example]))
	for i in 4:
		var x := 81*i
		var d := Coop.trophy_delta(score,i+1,[] if example==3 else [[rival,false],[rival,false],[rival,false]])
		_box(c,Rect2(x,45,75,65),GOLD if i==0 else ICE,12)
		_txt(c,_place(i+1),x,63,75,16,INK,true)
		_txt(c,("%+d"%d) if d else "0",x,87,75,24,Color("007e64") if d>=0 else Color("e02a49"),true)
	_txt(c,_ko("강한 상대일수록 더 얻고 덜 잃어요.","Stronger opponents improve the outcome."),0,132,318,15,MUTED,true)
	_txt(c,_ko("AI 상대는 트로피 계산에 절반만 반영돼요.","AI opponents count half."),0,152,318,15,MUTED,true)

# Use the actual uncustomized reward card, independent of the equipped cat.
# Fit visible pixels once. The padding and aspect ratio vary between seasons.
func _load_card_art() -> void:
	var sprite := str(GameState.get_cat(cat).get("char",""))
	var tex := CatSprite.tier_texture(sprite,0)
	card_art = null
	if tex == null:
		return
	card_art = _filtered(tex)
	card_region = Rect2(Vector2.ZERO,tex.get_size())
	var image := tex.get_image()
	if image != null and not image.is_compressed():
		var bounds := image.get_used_rect()
		if bounds.has_area():
			card_region = Rect2(bounds)

func _card_portrait(c: Control) -> void:
	if card_art == null:
		_cat_art(c,cat,Rect2(10,8,62,60))
		return
	var h := 57.0+0.65*sin(elapsed*2.5)
	var sz := card_region.size*minf(62.0/card_region.size.x,h/card_region.size.y)
	c.draw_texture_rect_region(card_art,Rect2(Vector2(41,38)-sz/2,sz),card_region)

func _hero(c: Control) -> void:
	_box(c,Rect2(0,0,318,77),ICE,15)
	var value := ""
	var hint := ""
	if page==MATCH:
		_card_portrait(c)
		value = tr(str(GameState.get_cat(cat).name))+_ko(" 카드"," cards")
		hint = _ko("이번 시즌 한 판 보상  %d / %d장","Match cards  %d / %d")%[Reward.week_cards(),Reward.WEEK_CAP]
		if Reward.week_cards()>=Reward.WEEK_CAP:
			hint = _ko("한도 달성 · 골드와 경험치는 계속!","Card cap reached · gold & XP continue")
	elif page==TIER:
		_picture(c,Rules.tier_image(tier),Rect2(13,10,56,56))
		value = tr(Rules.tier_key(score))+" · "+UiKit.commas(score)
		var count := Reward.week_games()
		var need := Reward.TIER_MIN_GAMES
		hint = _ko("이번 시즌 %d / %d판","Matches %d / %d")%[count,need]
		if count>=need:
			hint += _ko(" · 조건 충족"," · Qualified")
	else:
		_atlas(c,M.CUP,Rect2(13,10,56,56))
		value = _ko("시즌 상위 %d위까지","Top %d players")%Reward.RANK_TOP
		hint = _ko("서버 기록 %d판 이상","At least %d recorded matches")%minimum
		if state=="ok":
			hint = _ko("서버 기록 %d판 · ","%d games · ")%games+(_ko("조건 충족","Qualified") if games>=minimum or rank>0 else _ko("%d판 더 완료하세요","%d more required")%(minimum-games))
			if rank>0:
				value = _ko("현재 %d위 / %d명","#%d / %d")%[rank,total]
				hint = _ko("예상 보상  캔 %d개","Estimated cans  %d")%Reward.rank_prize(rank)[1]
		elif state=="fail":
			hint = _ko("조회 실패 · 시즌 순위 탭으로 재시도","Offline · tap Season to retry")
		elif state=="loading":
			hint = _ko("시즌 기록 확인 중…","Loading season…")
	_txt(c,value,77,25,232,21,INK,true)
	_txt(c,hint,75,52,235,16,BLUE,true)

func _rewards() -> void:
	_plate(Rect2(18,64,318,47),func(c): _box(c,Rect2(0,0,318,47),Color("d8eeff"),18))
	var labels := [_ko("한 판","Match"),_ko("등급","Tier"),_ko("시즌 순위","Season")]
	_joined_tabs(labels,page-1,Rect2(21,67,102,41),105,func(i): _switch(i+1))
	scene = _plate(Rect2(18,121,318,77),_hero)
	_table_view = _plate(Rect2(18,202,318,294),_table)
	if page==MATCH:
		var label := _ko("카드 한도와 VIP 혜택","Card limit and VIP")
		_key(Rect2(18,452,318,44),label+(_ko("  접기 −","  −") if expanded else _ko("  자세히 +","  +")),_toggle_details,ICE,16)
		if expanded:
			_plate(Rect2(18,500,318,74),_details)
	if pending:
		_key(Rect2(18,panel.size.y-127,318,40),_ko("시즌 정산 보상 · 우편함 ›","Season rewards · Inbox ›"),_mail,CYAN,16,13)

func _toggle_details() -> void:
	expanded = not expanded
	_build()

func _details(c: Control) -> void:
	_txt(c,_ko("카드 1장 = 고양이 1마리 · 시즌 최대 %d장","1 card = 1 cat · %d match cards per season")%Reward.WEEK_CAP,0,14,318,15,MUTED,true)
	_txt(c,_ko("한도 이후에도 골드와 경험치는 받아요.","Gold and XP continue after the limit."),0,36,318,15,MUTED,true)
	_txt(c,_ko("VIP는 골드와 경험치 2배","VIP doubles gold and XP"),0,58,318,15,BLUE,true)

func _mail() -> void:
	if _has_mail():
		mail_pressed.emit()

func _table(c: Control) -> void:
	var cards := tr(str(GameState.get_cat(cat).name))+_ko(" 카드"," cards")
	var note := _ko("격주 월요일 0시 정산 (한국 시간)","Alternate Mondays 00:00 KST")
	var mail := Reward.to_mail if page==TIER else Ranks.mail_claims
	var extra := _ko("우편함 수령","Inbox") if mail else _ko("플레이 탭 수령","Play tab")
	var foot := ""
	if page==MATCH:
		_headers(c,[_ko("순위","Rank"),cards,_ko("기본 골드","Gold"),_ko("경험치","XP")],[27,102,191,275],[54,93,81,85])
		for i in 4:
			var y := _stripe(c,i,false)
			_txt(c,_place(i+1),0,y,55,17,INK,true)
			_txt(c,_ko("%d장","%d")%Reward.PLACE_CARDS[i],55,y,95,17,BLUE,true)
			_picture(c,"coin.png",Rect2(167,y-10,20,20))
			_txt(c,str(Reward.PLACE_GOLD[i]),190,y,42,17)
			_txt(c,str(Reward.PLACE_XP[i]),232,y,86,17,INK,true)
		note = _ko("최고 층수 1층당 골드 %d개 추가 · 최대 %d개","%d gold per floor · up to %d")%[Reward.FLOOR_GOLD,Reward.FLOOR_GOLD_MAX]
		foot = _ko("경기 종료 즉시 지급 · 중도 포기 시 미지급","Awarded at finish · no rewards if you quit")
	elif page==TIER:
		_headers(c,[_ko("등급","Tier"),_ko("트로피","Trophies"),cards],[46,151,265],[90,120,104])
		for i in Rules.TIERS.size():
			var y := _stripe(c,i,tier==i)
			_picture(c,Rules.tier_image(i),Rect2(10,y-12,24,24))
			_txt(c,tr(Rules.TIERS[i][0]),38,y,52,17)
			var span := UiKit.commas(int(Rules.TIERS[i][1]))
			span += " ~ "+UiKit.commas(int(Rules.TIERS[i+1][1])-1) if i+1<Rules.TIERS.size() else "+"
			_txt(c,span,91,y,121,15,MUTED,true)
			if tier==i:
				_now(c,218,y)
			_txt(c,_ko("%d장","%d")%Reward.TIER_CARDS[i],256 if tier==i else 212,y,58 if tier==i else 106,17,INK,true)
		foot = _ko("시즌 마감 등급 기준 · 한 판 보상과 별도","Final tier · separate from match cards")
	else:
		_headers(c,[_ko("최종 순위","Final rank"),_ko("캔 보상","Cans")],[80,239],[157,157])
		var start := 1
		for i in Reward.RANK_PRIZES.size():
			var prize: Array = Reward.RANK_PRIZES[i]
			var end := int(prize[0])
			var here := rank>=start and rank<=end
			var y := _stripe(c,i,here)
			if here:
				_now(c,10,y)
			elif i==0:
				_picture(c,"medal1.png",Rect2(40,y-12,24,24))
			_txt(c,("" if start==end else str(start)+" ~ ")+_place(end),50 if here or i==0 else 0,y,100 if here or i==0 else 160,17,INK,true)
			_picture(c,"can.png",Rect2(207,y-12,24,24))
			_txt(c,_ko("%d개","%d")%prize[2],236,y,70,17)
			start = end+1
		foot = _ko("등급 카드와 별도로 받아요.","Separate from tier rewards")
	var line := 212 if page==MATCH else 255
	_txt(c,note if page==MATCH else note+" · "+extra,0,line,318,15,MUTED,true)
	_txt(c,foot,0,line+21,318,15,MUTED,true)

func _headers(c: Control,labels: Array,centers: Array,widths: Array) -> void:
	for i in labels.size():
		_txt(c,labels[i],centers[i]-widths[i]*0.5,14,widths[i],15,MUTED,true)

func _stripe(c: Control,i: int,active: bool) -> int:
	var h := 38
	var y := 30+i*(h+4)
	var r := Rect2(0,y,318,h)
	_box(c,r,Color("f0ac15") if active else (ICE if i%2 else Color("e4f1ff")),11)
	if active:
		_box(c,r.grow(-2),GOLD,9)
	return y+(h>>1)

func _now(c: Control,x: int,y: int) -> void:
	_box(c,Rect2(x,y-10,36,20),INK,10)
	_txt(c,_ko("현재","You"),x,y,36,12,Color.WHITE,true)




