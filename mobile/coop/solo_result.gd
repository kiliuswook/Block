extends "res://mobile/coop/solo_card.gd"
## 정산은 DeathPopup에서 진행하고, 지급된 값과 연출 중인 경험치만 읽는다.
const ResultFx := preload("res://core/scripts/result_fx.gd")
var show_record_fx := false
var popup: Control
var floors: int
var best: int
var seconds: int
var record: bool
var coins: int
var xp: int
var vip: bool
var cost: bool
var pose := F.CatPose.new()

func _ready() -> void:
	super()
	popup = get_parent()
	# Keep the wallet target registered while the level card covers the result.
	popup._lvup.visibility_changed.connect(func() -> void:
		modulate.a = 0.0 if popup._lvup.visible else 1.0)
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
	show_record_fx = fresh and not F.M.Motion._skip()
	coins = pay.gold
	xp = pay.xp
	vip = Bm.vip_on() and (coins>0 or xp>0)
	cost = Bm.plays_on() and Bm.energy_mode(Bm.PLAY_SINGLE)
	right_key.accessibility_name = tr("POP_RETRY")
	present((475 if floors>0 else 430)+F.HEADER)
	if popup.hud != null:
		popup.hud.set_result_target(_gold_target)
		if not visibility_changed.is_connected(_release_header):
			visibility_changed.connect(_release_header)
	right_key.queue_redraw()

func _release_header() -> void:
	if not is_visible_in_tree() and is_instance_valid(popup.hud):
		popup.hud.set_result_target(Callable())

func _gold_target() -> Vector2:
	return get_global_transform()*(origin+F.GOLD_AT*unit)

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
	return get_global_transform()*(origin+Vector2(95,313+F.HEADER)*unit)

func _draw_retry() -> void:
	var p := F.new(right_key,Vector2(0,2 if right_key.is_pressed() else -1)*unit,unit)
	p.text(tr("POP_RETRY"),10,27,80 if cost else 134,19)
	if cost:
		p.box(95,13,49,28,10,Color.WHITE,2)
		p.icon("art_energy.png",107,27,18)
		p.text("×%d"%Bm.ENERGY_COST,117,27,22,16)
	p.finish()

func _draw() -> void:
	var p := F.new(self,origin,unit)
	p.panel(354,card_h)
	var total := int(popup._xp_val)
	p.result_header(total,popup.hud.gold_shown() if popup.hud!=null else GameState.gold)
	p.banner(168)
	p.icon("art_sparkle.png",143,43,15)
	p.icon("art_sparkle.png",315,83,18)
	var ko := F.ko()
	var hop := sin(PI*clampf(elapsed/0.48,0.0,1.0))
	p.result_island(pose,92,108,131,7*hop)
	p.text("이번 기록" if ko else tr("SOLO_STAT_FLOOR"),156,48,150,20,Color.WHITE)
	var floor_s := tr("HUD_FLOOR").format({"n":floors})
	p.text(floor_s,158,95 if record else 110,146,55+roundi(5*hop),F.Sun,0,4)
	var t := elapsed-0.245 if show_record_fx else -1.0
	if record:
		var base := p.xf
		var center := Vector2(232.5,154)
		var zoom := 1.0+0.10*ResultFx.pulse(t/0.31)
		p.xf = base.translated_local(center*(1.0-zoom)).scaled_local(Vector2.ONE*zoom)
		p.reset()
		p.box(189,139,87,30,11,F.Sun,2)
		p.icon("art_crown.png",206,154,20)
		p.text("신기록" if ko else "Best!",220,154,48,17)
		ResultFx.glint(self,Rect2(191,141,83,26),t/0.32)
		p.xf = base
		p.reset()
	p.box(18,196,318,48,14,F.Ice)
	p.box(176,208,1,24,0,Color("bfd8f6"))
	p.text(tr("SOLO_STAT_BEST"),26,220,73,16,F.Muted)
	p.text(tr("HUD_FLOOR").format({"n":best}),102,220,65,21+roundi(2*ResultFx.pulse((t-0.185)/0.495)))
	if t>0 and t<0.68:
		var u := (t-0.185)/0.495
		ResultFx.trail(self,Vector2(192,166),Vector2(136,202),7,(t-0.08)/0.255)
		p.box(20,198,152,45,13,Color.TRANSPARENT,3,Color("00c2d4",ResultFx.pulse(u)))
		ResultFx.burst(self,Vector2(134,220),Vector2(34,24),u)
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
		p.xp_bar(total,367)
	p.finish()
	if elapsed>(0.925 if show_record_fx else 0.55) and popup._phase=="done": set_process(false)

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

const Celebration := preload("res://mobile/ui/level_celebration.gd")

func layout_level_card(face: Control, ok: Button, bonus: Button) -> void:
	var bounds: Vector2 = face.get_parent().size
	var h := 476 if bonus.visible else 410
	var u := minf(bounds.x / 390.0, bounds.y / (h + 32.0))
	face.size = Vector2(354, h) * 2
	face.pivot_offset = face.size / 2
	face.position = (bounds - face.size) / 2
	face.scale = Vector2.ONE * u / 2
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for b in [ok, bonus]:
		b.size = Vector2(636, 108)
		b.position = Vector2(36, (h - 78 - (66 if b == bonus else 0)) * 2)
		b.set("hit_pad_max", 8.0)
		# BmUi refreshes ad styles when its availability changes.
		if b == bonus:
			b.set_meta("fs", 32)
			b.remove_meta("finish_unit")
		F.key(b, b == ok, 2.0)
	bonus.get_theme_stylebox("disabled").bg_color = F.Ice
	ok.add_theme_font_size_override("font_size", F.UI.fit_size(F.font(), ok.text, 580, 38, 20))
	face.queue_redraw()

func draw_level_card(face: Control, time: float, amount: int, start: int, total: int) -> void:
	var p := F.new(face, Vector2.ZERO, 2)
	p.panel(354, roundi(face.size.y / 2))
	p.box(9, 9, 336, 274, 20, F.Ink)
	p.xp_bar(total, 307)
	p.xf = p.xf.translated_local(Vector2(0, 8))
	p.reset()
	Celebration.draw_level(p, time, amount, Account.level_at(start), Account.level_at(total))
	p.finish()
