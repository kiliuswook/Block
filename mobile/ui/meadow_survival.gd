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
enum { GUIDE, MATCH, TIER, SEASON }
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
	if page != GUIDE and Mail.stamp != stamp:
		stamp = Mail.stamp
		if pending != _has_mail():
			_build()

func _has_mail() -> bool:
	return Mail.shown() and Mail.unclaimed().any(func(m): return m.get("kind","")=="tier" or (m.get("kind","")=="rank" and m.get("mode","") in ["battle","coop","multi"]))

func _switch(next: int) -> void:
	var previous := page
	page = next
	demo = -1
	if page != GUIDE:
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

func _build(previous := -1) -> void:
	illustrations.clear()
	var guide := page == GUIDE
	var whole := guide or previous==GUIDE
	var old := []
	if previous>=0 and previous!=page and not _body.is_empty() and not M.Motion._skip():
		old = _body if whole else [scene,_table_view]
	_clear_switch(old)
	_body = []
	_sheet(_ko("4인 냥이 서바이벌","4 Cat Survival") if guide else _ko("서바이벌 보상","Survival rewards"),716)
	var first := panel.get_child_count()
	scene = _plate(Rect2(18,66,318,135 if guide else 130),_intro if guide else _hero)
	scene.clip_contents = true
	if guide:
		_rules()
	else:
		_rewards()
	_key(Rect2(18,636,155,55),"",_switch.bind(last_tab if guide else GUIDE),CYAN,19,16,func(b,y):
		if guide:
			_atlas(b,M.GIFT,Rect2(30,y-10,20,20))
		_txt(b,_ko("보상 보기","Rewards") if guide else _ko("게임 설명","How to play"),50 if guide else 5,y,83 if guide else 145,19,INK,true))
	_action_key(Rect2(181,636,155,55),_ko("확인","OK"),close)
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
		[_ko("용암보다 빠르게 올라가세요","Outrun the lava"),_ko("네 고양이가 한 공간에서 같은 블록을","Four cats climb the same blocks."),_ko("딛고 올라가요. 쓰러지면 바로 탈락해요.","Fall and you're out.")],
		[_ko("방해 막대를 피하세요","Dodge the bar"),_ko("빈틈이나 블록 아래로 피하거나 스킬로","Find a gap, hide under blocks or"),_ko("부수세요. 시간이 갈수록 틈이 줄어요.","break it. Gaps get smaller.")],
		[_ko("오래 버틸수록 높은 순위!","Survive to rank higher!"),_ko("먼저 탈락할수록 순위가 낮아요.","Early exits rank lower."),_ko("남은 고양이는 최고 층수로 순위를 정해요.","Survivors rank by peak floor.")]]
	for i in 3:
		var b := _hit(Rect2(18,212+80*i,318,80),_play.bind(i))
		b.accessibility_name = rows[i][0]
		b.draw.connect(_rule.bind(b,i,rows[i]))
		var tile := _plate(Rect2(21,221+80*i,62,62),func(c): art.paint(i,c))
		tile.clip_contents = true
		illustrations.append(tile)
	_plate(Rect2(18,451,318,170),_trophies)
	_key(Rect2(166,454,170,36),"",_cycle,ICE,14,14,func(b,y):
		var other: String = [_ko("같은 점수","Equal"),_ko("상대 +200","Rivals +200"),_ko("상대 -%d","Rivals -%d")%mini(score,200),"AI"][example]
		_txt(b,tr(Rules.tier_key(score))+" · "+str(other)+_ko(" 예시  ›","  ›"),6,y,158,14,INK,true))

func _cycle() -> void:
	example = (example+1)%4
	_build()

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
	_atlas(c,M.CUP,Rect2(0,1,25,24))
	_txt(c,_ko("순위별 트로피","Trophies"),31,13,116,18)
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
		_cat_art(c,cat,Rect2(21,6,84,76))
		return
	var h := 70.0 + 0.65*sin(elapsed*2.5)
	var sz := card_region.size*minf(86.0/card_region.size.x,h/card_region.size.y)
	c.draw_texture_rect_region(card_art,Rect2(Vector2(63-sz.x/2,81-sz.y),sz),card_region)

func _hero(c: Control) -> void:
	_sky(c,10*sin(elapsed))
	c.draw_texture_rect(ISLE,Rect2(7,73,112,56),false)
	_star(c,Vector2(109,30),6)
	if page == SEASON:
		_atlas(c,M.CUP,Rect2(23,8,80,80))
	else:
		_card_portrait(c)
	_box(c,Rect2(125,10,183,110),Color.WHITE,15)
	_box(c,Rect2(141,85,151,27),ICE,11)
	var heading := _ko("이번 시즌 보상 카드","Season card")
	var value := tr(str(GameState.get_cat(cat).name))
	var hint := _ko("한 판 보상　%d / %d장","Match cards %d / %d")%[Reward.week_cards(),Reward.WEEK_CAP]
	var icon := ""
	if page == TIER:
		heading = _ko("현재 등급","Current tier")
		value = tr(Rules.tier_key(score))+" · "+UiKit.commas(score)
		icon = Rules.tier_image(tier)
		hint = _ko("최고 등급 달성","Highest tier")
		if tier+1<Rules.TIERS.size():
			var next: Array = Rules.TIERS[tier+1]
			hint = _ko("%s까지 %d점","%s in %d pts")%[tr(next[0]),int(next[1])-score]
	elif page == SEASON:
		icon = "can.png"
		heading = _ko("시즌 순위 보상","Season prizes")
		value = _ko("최대 %d개","Up to %d")%Reward.rank_prize(1)[1]
		hint = _ko("최종 %d위까지","Top %d")%Reward.RANK_TOP
		if rank>0:
			heading = _ko("현재 시즌 순위","Season rank")
			value = _ko("예상 %d개","Est. %d")%Reward.rank_prize(rank)[1]
			hint = _ko("현재 %d위 / %d명","#%d / %d")%[rank,total]
	_tag(c,Rect2(148,19,137,28),heading)
	if icon!="":
		_picture(c,icon,Rect2(143,50,30,30))
		_txt(c,value,175,65,124,21,INK,true)
	else:
		_txt(c,value,130,65,173,24,INK,true)
	_txt(c,hint,145,99,143,15,BLUE,true)

func _rewards() -> void:
	stamp = Mail.stamp
	pending = _has_mail()
	_plate(Rect2(18,209,318,47),func(c): _box(c,Rect2(0,0,318,47),Color("d8eeff"),18))
	var labels := [_ko("한 판","Match"),_ko("등급","Tier"),_ko("시즌 순위","Season")]
	_joined_tabs(labels,page-1,Rect2(21,212,102,41),105,func(i): _switch(i+1))
	_table_view = _plate(Rect2(18,267,318,355),_table)
	if pending:
		_key(Rect2(226,580,110,40),_ko("우편함 ›","Inbox ›"),_mail,CYAN,16,13)

func _mail() -> void:
	if _has_mail():
		mail_pressed.emit()

func _table(c: Control) -> void:
	_box(c,Rect2(0,0,318,59),ICE,14)
	var cards := tr(str(GameState.get_cat(cat).name))+_ko(" 카드"," cards")
	var head := ""
	var sub := ""
	var note := _ko("격주 월요일 0시 정산 (한국 시간)","Alternate Mondays 00:00 KST")
	var mail := Reward.to_mail if page==TIER else Ranks.mail_claims
	var extra := _ko("우편함 수령","Inbox") if mail else _ko("플레이 탭 수령","Play tab")
	var foot := ""
	if page==MATCH:
		var left := maxi(0,Reward.WEEK_CAP-Reward.week_cards())
		head = _ko("판을 마치면 바로 받아요","Awarded after each match")
		if left<Reward.WEEK_CAP:
			head = (_ko("이번 시즌 한 판 보상 %d장 남음","%d match cards left")%left) if left else _ko("시즌 카드 한도 달성 · 골드와 경험치는 계속!","Card cap reached · gold and XP continue")
		sub = _ko("카드 1장 = 고양이 1마리 · 시즌 최대 %d장","1 card = 1 cat · %d match cards per season")%Reward.WEEK_CAP
		_headers(c,[_ko("순위","Rank"),cards,_ko("기본 골드","Gold"),_ko("경험치","XP")],[27,102,191,275],[54,93,81,85])
		for i in 4:
			var y := _stripe(c,i,false)
			_txt(c,_place(i+1),0,y,55,17,INK,true)
			_txt(c,_ko("%d장","%d")%Reward.PLACE_CARDS[i],55,y,95,17,BLUE,true)
			_picture(c,"coin.png",Rect2(167,y-10,20,20))
			_txt(c,str(Reward.PLACE_GOLD[i]),190,y,42,17)
			_txt(c,str(Reward.PLACE_XP[i]),232,y,86,17,INK,true)
		note = _ko("최고 층수 1층당 골드 %d개 추가 · 최대 %d개","%d gold per floor · up to %d")%[Reward.FLOOR_GOLD,Reward.FLOOR_GOLD_MAX]
		foot = _ko("VIP는 골드와 경험치 2배 · 중도 포기 시 미지급","VIP doubles gold & XP · no rewards if you quit")
	elif page==TIER:
		var count := Reward.week_games()
		var need := Reward.TIER_MIN_GAMES
		head = _ko("이번 시즌 완료한 경기　%d / %d판","Matches completed　%d / %d")%[count,need]
		if count>0:
			head = ("%d / %d  ·  "%[count,need])+(_ko("%d판 더 완료하면 등급 보상","%d more to qualify")%(need-count) if count<need else _ko("등급 보상 조건 충족","Qualified"))
		_meter(c,Rect2(21,36,276,12),float(count)/need,2)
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
		head = _ko("서버에 기록된 경기 %d판 이상","At least %d recorded matches")%minimum
		if state=="ok":
			head = _ko("서버 기록 %d판 · ","%d games · ")%games+(_ko("참가 조건 충족","Qualified") if games>=minimum or rank>0 else _ko("%d판 더 완료하세요","%d more required")%(minimum-games))
		elif state=="fail":
			head = _ko("기록 조회 실패 · 시즌 순위 탭으로 재시도","Offline · tap Season to retry")
		elif state=="loading":
			head = _ko("시즌 기록 확인 중…","Loading season…")
		sub = _ko("시즌 마감 시 %d위 안에 들면 캔을 받아요.","Finish in the top %d to earn cans.")%Reward.RANK_TOP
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
	_txt(c,head,6,19,306,17,INK,true)
	if sub!="":
		_txt(c,sub,6,41,306,15,MUTED,true)
	if pending:
		_txt(c,_ko("시즌 정산 보상이 도착했어요","Season rewards in inbox"),0,341,202,15,BLUE,true)
		if page!=MATCH:
			_txt(c,note,0,321,202,14,MUTED,true)
		else:
			_txt(c,note,0,300,318,14,MUTED,true)
			_txt(c,foot,0,320,202,14,MUTED,true)
	else:
		var y := 302 if page==MATCH else 322
		_txt(c,note if page==MATCH else note+" · "+extra,0,y,318,15,MUTED,true)
		_txt(c,foot,0,y+20,318,15,MUTED,true)

func _headers(c: Control,labels: Array,centers: Array,widths: Array) -> void:
	for i in labels.size():
		_txt(c,labels[i],centers[i]-widths[i]*0.5,78,widths[i],15,MUTED,true)

func _stripe(c: Control,i: int,active: bool) -> int:
	var h := 44 if page==MATCH else (38 if pending else 39)
	var y := 93+i*(h+5)
	var r := Rect2(0,y,318,h)
	_box(c,r,Color("f0ac15") if active else (ICE if i%2 else Color("e4f1ff")),11)
	if active:
		_box(c,r.grow(-2),GOLD,9)
	return y+(h>>1)

func _now(c: Control,x: int,y: int) -> void:
	_box(c,Rect2(x,y-10,36,20),INK,10)
	_txt(c,_ko("현재","You"),x,y,36,12,Color.WHITE,true)




