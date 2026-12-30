extends "res://mobile/coop/solo_card.gd"
## 정산은 DeathPopup에서 진행하고, 지급된 값과 연출 중인 경험치만 읽는다.
var popup: Control
var floors: int
var best: int
var seconds: int
var record: bool
var coins: int
var xp: int
var vip: bool
var cost: bool

func _ready() -> void:
	super()
	popup = get_parent()
	left_key.text = tr("BATTLE_TO_LOBBY")
	left_key.pressed.connect(_exit.bind(false))
	right_key.pressed.connect(_exit.bind(true))
	right_key.draw.connect(_draw_retry)
	hide()

func show_stats(height: int, highest: int, sec: int, fresh: bool, pay: Dictionary) -> void:
	floors = height
	best = highest
	seconds = sec
	record = fresh
	coins = pay.gold
	xp = pay.xp
	vip = Bm.vip_on() and (coins>0 or xp>0)
	cost = Bm.plays_on() and Bm.energy_mode(Bm.PLAY_SINGLE)
	right_key.accessibility_name = tr("POP_RETRY")
	var top := 0.0
	if popup.hud != null and size.y>size.x:
		top = maxf(popup.hud.rect().end.y,popup.hud.row2_bottom())+size.x*0.02
	present(475 if floors>0 else 430,top)
	right_key.queue_redraw()

func _exit(retry: bool) -> void:
	if leaving or not is_visible_in_tree() or popup._lvup.visible: return
	leaving = true
	Sfx.play("click")
	popup._finish_all()
	# GUI 입력 전파를 끝낸 뒤 씬을 교체한다.
	if retry:
		popup.call_deferred("emit_signal","restart_pressed")
	else:
		popup.call_deferred("emit_signal","title_pressed")

func coin_origin() -> Vector2:
	return get_global_transform()*(origin+Vector2(95,313)*unit)

func _draw_retry() -> void:
	var p := F.new(right_key,Vector2(0,2 if right_key.is_pressed() else -1)*unit,unit)
	p.text(tr("POP_RETRY"),10,27,80 if cost else 134,19)
	if cost:
		p.box(95,13,49,28,10,Color.WHITE,2)
		p.icon("art_energy.png",107,27,18)
		p.text("×%d"%Bm.ENERGY_COST,117,27,22,16)
	p.finish()

func _draw() -> void:
	var p := _paper()
	var ko := F.ko()
	var hop := sin(PI*clampf(elapsed/0.48,0.0,1.0))
	draw_texture_rect(F.Island,Rect2(28,116,123,61.5),false)
	p.cat(Vector2(89,104-7*hop),78,GameState.cat_skin(GameState.selected_cat))
	p.text("이번 기록" if ko else tr("SOLO_STAT_FLOOR"),156,48,150,20,Color.WHITE)
	var floor_s := tr("HUD_FLOOR").format({"n":floors})
	p.text(floor_s,158,95 if record else 110,146,55+roundi(5*hop),F.Sun,0,4)
	if record:
		p.box(189,139,87,30,11,F.Sun,2)
		p.icon("art_crown.png",206,154,20)
		p.text("신기록" if ko else "Best!",220,154,48,17)
	p.box(18,196,318,48,14,F.Ice)
	p.box(176,208,1,24,0,Color("bfd8f6"))
	p.text(tr("SOLO_STAT_BEST"),26,220,73,16,F.Muted)
	p.text(tr("HUD_FLOOR").format({"n":best}),102,220,65,21)
	p.text("생존 시간" if ko else tr("SOLO_STAT_TIME"),186,220,72,16,F.Muted)
	p.text("%d:%02d"%[seconds/60,seconds%60],261,220,68,21)
	if floors<=0:
		p.box(18,258,318,75,14,F.Ice,1,Color("bfd8f6"))
		p.text("첫 목표는 1층!" if ko else "First goal: 1F",26,281,302,21,F.Blue)
		p.text("1층부터 코인과 경험치를 받을 수 있어요" if ko else "Earn coins and XP from floor 1.",26,309,302,16,F.Muted)
	else:
		p.text(("획득 보상" if ko else "Rewards")+(" · VIP ×2" if vip else ""),18,263,170,19,F.Ink,-1)
		if popup._phase in ["gold","xp"]:
			p.text("눌러서 건너뛰기" if ko else "Tap to skip",188,264,148,14,F.Muted,1)
		_reward(p,18,coins,true)
		_reward(p,180,xp,false)
		var total := int(popup._xp_val)
		var need := Account.xp_to_next_at(total)
		var line := "%d / %d XP"%[Account.xp_in_level_at(total),need] if need>0 else tr("MENU_LEVEL_MAX")
		p.text("Lv. %d"%Account.level_at(total),18,367,49,16,F.Ink,-1)
		p.box(73,361,160,13,7,F.Ice,2)
		var fill := 156*Account.progress_at(total)
		if fill>0: p.box(75,363,maxf(3,fill),9,4,Color("21be75"))
		p.text(line,236,367,100,16,F.Ink,1)
	p.finish()
	if elapsed>0.55 and popup._phase=="done": set_process(false)

func _reward(p: F,x: float,value: int,gold: bool) -> void:
	p.box(x,285,156,60,14,Color("dceaff"))
	p.box(x,282,156,60,14,F.Ice,1,Color("a8c9ec"))
	if gold:
		p.icon("coin.png",x+28,312,25)
	else:
		p.box(x+15,299,26,26,13,F.Blue,1)
		p.text("XP",x+16,312,24,12,Color.WHITE)
	var name_s := ("코인" if gold else "경험치") if F.ko() else ("Coins" if gold else "XP")
	p.text(name_s,x+43,312,49,16)
	if value>0:
		p.text("+%d"%value,x+94,312,54,24,Color("ae5200") if gold else F.Blue)
	else:
		p.text("오늘 한도" if F.ko() else "Daily cap",x+91,312,60,14,F.Muted)
