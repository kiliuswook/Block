extends "res://mobile/ui/meadow_buttons.gd"

signal claimed(results: Array)
const MailBox := preload("res://mobile/mail/mail_box.gd")
const Wpn := preload("res://core/scripts/weapons.gd")
const ALERT := Color("be400e")
enum { LIST, DETAIL, RESULT, ERROR }
var page := LIST
var tab := 0
var seen := -1
var busy := false
var _scroll: ScrollContainer
var offset_y := 0
var wallet: Control
var elapsed := 0.0
var amounts := {}
var origins := {}
var missing := 0

func open_with(list: Array) -> void:
	MailBox.set_local(list)
	open()

func open() -> void:
	if busy:
		return
	tab = 0
	offset_y = 0
	show()
	_reload()

func _reload() -> void:
	MailBox.refresh()
	_list()

func close() -> void:
	if busy:
		return
	if page == LIST:
		hide()
	else:
		_list()

func _process(dt: float) -> void:
	if not visible or busy:
		return
	if page == LIST and seen != MailBox.stamp:
		_list()
	if page == RESULT and elapsed < 2:
		elapsed += dt
		wallet.queue_redraw()

func _reset(next: int) -> void:
	page = next
	seen = MailBox.stamp
	for c in panel.get_children():
		c.queue_free()
	if is_instance_valid(wallet):
		wallet.queue_free()
	wallet = null

func _area(y: int,h: int,total: int) -> Control:
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(18,y)
	_scroll.size = Vector2(318,h)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 5
	panel.add_child(_scroll)
	var content := Control.new()
	content.mouse_filter = MOUSE_FILTER_PASS
	content.custom_minimum_size = Vector2(318,total)
	_scroll.add_child(content)
	return content

func _gift(m: Dictionary) -> bool:
	return not MailBox.preview(m.get("attach",{})).is_empty()

func _urgent(m: Dictionary) -> bool:
	return not MailBox.is_claimed(m) and int(m.get("left",999999)) <= 86400

func _change(i: int) -> void:
	tab = i
	offset_y = 0
	_list()

func _list() -> void:
	_reset(LIST)
	if MailBox.state != "ok" or MailBox.mails.is_empty():
		_status()
		return
	_sheet(tr("MAIL_TITLE"),713)
	var ids := []
	var notices := 0
	var counts := [MailBox.mails.size(),0,0]
	var rows := []
	var soon := []
	for m: Dictionary in MailBox.ordered():
		var group := 1 if _gift(m) else 2
		counts[group] += 1
		if not MailBox.is_claimed(m):
			if group == 1:
				ids.append(str(m.id))
			else:
				notices += 1
		if tab == 0 or group == tab:
			if _urgent(m):
				soon.append(m)
			else:
				rows.append(m)
	soon.sort_custom(func(a,b): return a.left < b.left)
	rows = soon + rows
	_plate(Rect2(18,65,318,87),_summary.bind(ids.size(),notices))
	_key(Rect2(16,15,38,39),"",_reload,WHITE,18,19,func(b,y):
		b.draw_arc(Vector2(19,y),9,0.7,5.95,27,INK,2,true)
		b.draw_polyline(PackedVector2Array([Vector2(28,y-9),Vector2(28,y-1),Vector2(21,y-1)]),INK,2,true))
	var labels := [_ko("전체","All"),_ko("보상","Gifts"),_ko("안내","News")]
	for i in 3:
		var chip := _hit(Rect2(18+i*76,154,70,44),_change.bind(i))
		chip.draw.connect(func():
			var dy := 2.7*M.press_depth(chip)
			_box(chip,Rect2(0,5+dy,70,37-dy),Color("ffa916") if tab==i else Color("bdd7ef"),16,2)
			_box(chip,Rect2(2,7+dy,66,28),SUN if tab==i else ICE,14)
			_txt(chip,"%s %d"%[labels[i],counts[i]],5,22+dy,60,15,INK if tab==i else MUTED,true))
	var list := _area(202,394,maxi(0,rows.size()*80-6))
	_scroll.get_v_scroll_bar().value_changed.connect(func(v): offset_y = int(v))
	_scroll.set_deferred("scroll_vertical",offset_y)
	if rows.is_empty():
		_plate(Rect2(18,350,318,40),func(c): _txt(c,tr("MAIL_EMPTY"),0,20,318,17,MUTED,true))
	for i in rows.size():
		var m: Dictionary = rows[i]
		var cell := _plate(Rect2(0,i*80,318,74),_row.bind(m))
		cell.reparent(list,false)
		var quick := _gift(m) and not MailBox.is_claimed(m)
		var read := _hit(Rect2(0,0,232 if quick else 318,74),_detail.bind(m))
		read.reparent(cell,false)
		read.mouse_filter = MOUSE_FILTER_PASS
		if quick:
			var take := _hit(Rect2(232,23,86,51),_claim.bind([str(m.id)]))
			take.reparent(cell,false)
			take.mouse_filter = MOUSE_FILTER_PASS
	_plate(Rect2(18,599,318,32),func(c):
		_txt(c,_ko("받은 우편도 보관 기간이 지나면 사라져요.",tr("MAIL_EXPIRE_NOTE")),0,15,318,14,MUTED,true))
	var r := Rect2(18,633,318,55)
	if ids.is_empty():
		_action_key(r,_ko("닫기","Close"),close,WHITE)
	else:
		var btn := _action_key(r,"",_claim.bind(ids))
		btn.draw.connect(func():
			_picture(btn,"gift.png",Rect2(59,11,28,28))
			_txt(btn,_ko("보상 모두 받기 · %d통","Claim rewards · %d")%ids.size(),91,25,171,21,INK,true))

func _clouds(c: Control) -> void:
	for side in 2:
		var x := 318*side
		var y := c.size.y
		var poly := PackedVector2Array([Vector2(x,y-24)])
		for i in 17:
			poly.append(Vector2(x+(1-2*side)*(18-18*cos(i*PI/32)),y-18+18*sin(i*PI/32)))
		poly.append(Vector2(x+(1-2*side)*33,y))
		for i in 17:
			poly.append(Vector2(x+(1-2*side)*33*cos(i*PI/32),y-24*sin(i*PI/32)))
		c.draw_colored_polygon(poly,Color("bdecff"))

func _mascot(c: Control,p: Vector2,k: float) -> void:
	_cat_art(c,GameState.selected_cat,Rect2(p,Vector2(74,74)*k))
	_picture(c,"sky_letter.png",Rect2(p+Vector2(40,30)*k,Vector2(46,44)*k))

func _summary(c: Control,n: int,news: int) -> void:
	_sky(c)
	_clouds(c)
	_mascot(c,Vector2(14,12),1)
	_star(c,Vector2(14,38),7)
	_star(c,Vector2(94,16),7)
	_box(c,Rect2(112,12,195,64),Color("f4fbff"),14)
	var text := _ko("받을 보상 우편 %d통","%d rewards available")%n if n else _ko("보상을 모두 받았어요","All rewards claimed")
	_txt(c,text,124,32,172,19)
	_txt(c,_ko("읽지 않은 안내 %d통","Unread notices · %d")%news,124,56,172,14,MUTED)

func _art(c: Control,m: Dictionary,r: Rect2) -> void:
	if m.get("kind","") in ["rank","tier"]:
		_atlas(c,M.CUP,r)
	elif m.get("sender","")==MailBox.COUPON_SENDER:
		_picture(c,"art_medal.png",r)
	elif not _gift(m):
		_atlas(c,M.MAIL,r)
	else:
		_picture(c,"art_mail.png" if MailBox.is_claimed(m) else "gift.png",r)

func _short(s: String,w: float,px: int) -> String:
	var t := s.replace("\n"," ").left(64)
	while t.length() and profile_font.get_string_size(t+("…" if t.length()<s.length() else ""),HORIZONTAL_ALIGNMENT_LEFT,-1,px*3).x > w*3:
		t = t.left(-1)
	return t+("…" if t.length()<s.length() else "")

func _row(c: Control,m: Dictionary) -> void:
	var done := MailBox.is_claimed(m)
	var urgent := _urgent(m)
	var items := MailBox.preview(m.get("attach",{}))
	_box(c,Rect2(0,0,318,74),GOLD if urgent else (Color("f2f5fa") if done else ICE),16,2 if urgent else 0)
	_art(c,m,Rect2(11,17,40,40))
	var ink := MUTED if done else INK
	_txt(c,_short(MailBox.title_of(m),167,17),61,23,167,17,ink)
	_txt(c,MailBox.left_text(int(m.get("left",0))),232,16,79,14,ALERT if urgent else MUTED,true)
	if items.is_empty():
		_txt(c,_short(MailBox.body_of(m),166,14),61,50,166,14,MUTED)
	else:
		var x := 61
		for i in mini(2,items.size()):
			_icon(c,items[i],Rect2(x,39,22,22))
			var n := _amount(items[i],false)
			var width := mini(46,10*n.length()+2)
			_txt(c,n,x+25,50,width,16,ink)
			x += width+32
		if items.size()>2:
			_txt(c,"+%d"%(items.size()-2),x,50,234-x,14)
	if done:
		_txt(c,"✓ "+(tr("MAIL_CLAIMED") if not items.is_empty() else _ko("읽음","Read")),232,48,79,15,MUTED,true)
	else:
		var gift := not items.is_empty()
		_box(c,Rect2(235,27,74,40),Color("ffa400" if gift else "00accd"),12,2)
		_box(c,Rect2(237,29,70,31),SUN if gift else CYAN,10)
		_txt(c,tr("MAIL_CLAIM") if gift else _ko("읽기","Read"),242,45,60,16,INK,true)

func _status() -> void:
	_sheet(tr("MAIL_TITLE"),442)
	var fail := MailBox.state == "fail"
	var guest := fail and Cloud.uid == "" and not Cloud.may_create(OS.has_feature("web"),GameState.games_played)
	var title := _ko("아직 도착한 우편이 없어요",tr("MAIL_EMPTY"))
	var desc := _ko("보상과 새 소식이 도착하면\n로비의 편지 아이콘에 숫자가 표시돼요.","Look for the badge on the mail icon.\nNew mail will appear here.")
	if guest:
		title = _ko("첫 게임을 시작하면 열려요","Start a game to unlock mail")
		desc = _ko("게임을 한 판 시작한 뒤\n이곳에서 보상과 소식을 확인하세요.","After starting your first game,\ncheck here for news and rewards.")
	elif fail:
		title = _ko("우편을 불러오지 못했어요","Unable to load mail")
		desc = _ko("인터넷 연결을 확인한 뒤\n다시 시도해 주세요.","Check your connection\nand try again.")
	elif MailBox.state != "ok":
		title = tr("MAIL_LOADING")
		desc = ""
	_plate(Rect2(18,65,318,181),func(c):
		_sky(c)
		_clouds(c)
		_mascot(c,Vector2(90,33),1.61)
		_star(c,Vector2(51,48),10)
		_star(c,Vector2(260,131),10)
		_txt(c,title,0,210,318,22,INK,true)
		var y := 244
		for line in desc.split("\n"):
			_txt(c,line,4,y,310,16,MUTED,true)
			y += 24)
	if fail and not guest:
		_action_key(Rect2(18,362,318,55),tr("MAIL_RETRY"),_reload)
	else:
		_action_key(Rect2(18,362,318,55),_ko("로비로 돌아가기","Return to lobby") if guest else tr("UI_OK"),close)

func _icon(c: Control,it: Dictionary,r: Rect2) -> void:
	match it.kind:
		"gold": _picture(c,"coin.png",r)
		"cans": _picture(c,"can.png",r)
		"energy": _atlas(c,M.BOLT,r)
		"vip": _picture(c,"art_crown.png",r)
		"cat": _cat_art(c,it.id,r)
		"gear":
			var tex := Wpn.icon_tex(it.id,1)
			if tex:
				c.draw_texture_rect(_filtered(tex),r,false)

func _caption(it: Dictionary) -> String:
	match it.kind:
		"gold": return _ko("골드","Gold")
		"cans": return _ko("캔","Cans")
		"energy": return _ko("행동력","Energy")
		"cat": return tr(GameState.get_cat(it.id).name)+_ko(" 카드"," card")
		"gear": return tr(Wpn.NAME_KEY[it.id])+_ko(" 카드"," card")
	return "VIP"

func _amount(it: Dictionary,unit: bool) -> String:
	if it.kind=="vip":
		return tr("MAIL_VIP_DAYS").format({"n":it.n})
	var s := UiKit.commas(it.n)
	if unit and it.kind in ["gear","cat"]:
		return s+_ko("장","")
	if unit and it.kind=="cans":
		return s+_ko("개","")
	return s

func _hero(m: Dictionary) -> void:
	var detail := not m.is_empty()
	var h := 125 if detail else 94
	_plate(Rect2(18,65,318,h),func(c):
		_sky(c)
		_clouds(c)
		_star(c,Vector2(37,38),8)
		_star(c,Vector2(275,25),8)
		_star(c,Vector2(252,h-33),10))
	if detail:
		var envelope := _plate(Rect2(134,65+(h-86)/2.0,86,86),func(c):
			_atlas(c,M.MAIL,Rect2(0,0,86,86))
			var tip := Vector2(43,44-41*(1-c.modulate.a))
			var flap := PackedVector2Array([Vector2(10,20),tip,Vector2(76,20)])
			if absf(tip.y-20)>0.1:
				c.draw_colored_polygon(flap,Color.WHITE)
			c.draw_polyline(flap,INK,3,true))
		var reveal := envelope.create_tween()
		reveal.tween_method(func(v: float):
			envelope.modulate.a = v
			envelope.queue_redraw(),1.0,0.0,0.29)
	var art := _plate(Rect2(134,65+(h-86)/2.0,86,86),func(c):
		if detail and (not _gift(m) or MailBox.is_claimed(m) or m.get("kind","") in ["rank","tier"] or m.get("sender","")==MailBox.COUPON_SENDER):
			_art(c,m,Rect2(0,0,86,86))
		else:
			_picture(c,"sky_prize.png",Rect2(4,4,78,78)))
	art.pivot_offset = Vector2(43,43)
	art.scale = Vector2.ZERO
	art.create_tween().tween_property(art,"scale",Vector2.ONE,0.38).set_delay(0.18 if detail else 0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _grid(host: Control,items: Array,y: int,rh: int,detail: bool) -> void:
	var w := 318 if items.size()==1 else 155
	for i in items.size():
		var item: Dictionary = items[i]
		var r := Rect2((i%2)*163,y+floori(i/2.0)*(rh+8),w,rh)
		var tile := _plate(r,func(c):
			_box(c,Rect2(0,0,w,rh),GOLD if detail else ICE,16)
			_icon(c,item,Rect2(w*0.5-22,10,44,44))
			_txt(c,_caption(item),6,rh-51,w-12,16,INK,true)
			_txt(c,_amount(item,true),6,rh-24,w-12,19,INK,true))
		tile.reparent(host,false)
		if not detail:
			if item.kind in ["gold","cans","energy"]:
				origins[item.kind] = r.get_center()+host.get_parent().position
			tile.pivot_offset = tile.size/2
			tile.scale = Vector2.ONE*0.01
			tile.create_tween().tween_property(tile,"scale",Vector2.ONE,0.36).set_delay(minf(i*0.07,0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _paragraph(s: String,px: int,w: int) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = w*3
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	p.set_line_spacing(23)
	p.add_string(s,profile_font,px*3)
	return p

func _detail(m: Dictionary) -> void:
	if busy:
		return
	_reset(DETAIL)
	var items := MailBox.preview(m.get("attach",{}))
	var gift := not items.is_empty()
	var done := MailBox.is_claimed(m)
	var title := _paragraph(MailBox.title_of(m),21,312)
	title.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := _paragraph(MailBox.body_of(m),17,280)
	var ty := maxi(27,ceili(title.get_size().y/3))
	var by := ty+51
	var bh := maxi(54,ceili(body.get_size().y/3)+30) if MailBox.body_of(m)!="" else 0
	var total := by+bh+(ceili(items.size()/2.0)*126+8 if gift else 0)
	var h := 302+mini(403,total)
	_sheet(_ko("우편 상세","Mail") if gift else _ko("안내 우편","Notice"),h)
	_hero(m)
	var content := _area(210,h-302,total)
	var bg := _plate(Rect2(0,0,318,total),func(c):
		_txt(c,MailBox.sender_of(m)+"    ·",61,ty+19,98,15,MUTED,true)
		_txt(c,MailBox.left_text(int(m.get("left",0))),154,ty+19,98,15,ALERT if _urgent(m) else MUTED,true)
		if bh:
			_box(c,Rect2(0,by,318,bh),ICE,16)
		c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE/3)
		title.draw(c.get_canvas_item(),Vector2(9,0),INK)
		if bh:
			body.draw(c.get_canvas_item(),Vector2(45,(by+14)*3),INK)
		c.draw_set_transform(Vector2.ZERO))
	bg.reparent(content,false)
	_grid(content,items,by+bh+16,118,true)
	var r := Rect2(18,h-80,318,55)
	if done:
		_action_key(r,_ko("목록으로","Back"),close,WHITE)
	else:
		_action_key(r,_ko("보상 받기","Claim reward") if gift else tr("MAIL_OK"),_claim.bind([str(m.id)]))

func _claim(ids: Array) -> void:
	if busy or ids.is_empty() or page not in [LIST,DETAIL]:
		return
	busy = true
	Sfx.play("click")
	var shield := _plate(Rect2(Vector2.ZERO,panel.size),func(c):
		_box(c,Rect2(0,0,354,c.size.y),Color("09144555"),28)
		_box(c,Rect2(65,c.size.y/2-25,224,50),Color.WHITE,16)
		_txt(c,_ko("처리 중…","Please wait…"),65,c.size.y/2,224,18,INK,true))
	shield.mouse_filter = MOUSE_FILTER_STOP
	var res: Variant = await MailBox.claim(ids)
	busy = false
	if not is_inside_tree():
		return
	if not res is Array or res.is_empty():
		_reset(ERROR)
		_sheet(tr("MAIL_TITLE"),286)
		_plate(Rect2(18,70,318,62),func(c):
			_box(c,Rect2(0,0,318,62),ICE,16)
			_txt(c,_ko("처리하지 못했어요. 목록을 다시 확인해 주세요.",tr("MAIL_CLAIM_FAIL")),8,31,302,16,INK,true))
		_action_key(Rect2(18,143,318,55),tr("MAIL_RETRY"),_reload)
		_action_key(Rect2(18,206,318,55),_ko("목록으로","Back"),close,WHITE)
		return
	missing = ids.size()-res.size()
	offset_y = 0
	show_got(res)
	claimed.emit(res)

func show_got(results: Array) -> void:
	var grouped := {}
	for row: Dictionary in results:
		for it: Dictionary in row.items:
			var key := str(it.kind)+":"+str(it.get("id",""))
			if not grouped.has(key):
				grouped[key] = it.duplicate()
			else:
				grouped[key].n += it.n
	if grouped.is_empty():
		_list()
		return
	_reset(RESULT)
	Sfx.play("record")
	var items := grouped.values()
	var total := ceili(items.size()/2.0)*136-8
	var h := 306+mini(total,400)
	_sheet(_ko("보상 획득","Rewards"),h)
	_hero({})
	origins.clear()
	amounts = {"gold":GameState.gold,"cans":GameState.cans,"energy":Bm.energy()}
	_grid(_area(175,h-306,total),items,0,128,false)
	var message := _ko("우편 %d통의 보상을 받았어요.","Rewards from %d messages")%results.size()
	if missing>0:
		message = _ko("%d통은 목록에서 다시 받아 주세요.","Retry %d remaining in the mailbox")%missing
	_plate(Rect2(18,h-121,318,32),func(c): _txt(c,message,0,16,318,15,ALERT if missing>0 else MUTED,true))
	_action_key(Rect2(18,h-80,318,55),tr("UI_OK"),close)
	elapsed = 0
	wallet = Control.new()
	wallet.mouse_filter = MOUSE_FILTER_IGNORE
	wallet.texture_filter = panel.texture_filter
	add_child(wallet)
	wallet.draw.connect(_fly.bind(grouped))

func _fly(grouped: Dictionary) -> void:
	var k := size.x/390.0
	var pos := Vector2(73,ScreenFit.safe(self).x/k+24)
	wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
	_box(wallet,Rect2(pos,Vector2(204,42)),INK,14)
	var i := 0
	for key: String in amounts:
		var it: Dictionary = grouped.get(key+":",{"kind":key,"n":0})
		var t := clampf((elapsed-0.45-i*0.12)/0.55,0,1)
		var dest := pos+Vector2(17,21)
		var width := 76 if i==0 else 57
		_box(wallet,Rect2(pos+Vector2(4,4),Vector2(width,34)),Color.WHITE,10)
		_icon(wallet,it,Rect2(dest-Vector2.ONE*11,Vector2.ONE*22))
		var amount := int(amounts[key])-roundi(it.n*(1-smoothstep(0.7,1,t)))
		wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k/3)
		M.label(wallet,UiKit.commas(amount),Rect2((pos+Vector2(28,4))*3,Vector2(width-26,34)*3),51,INK,true,profile_font)
		wallet.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*k)
		if origins.has(key) and t>0 and t<1:
			var start: Vector2 = (panel.position+panel.scale*origins[key])/k
			var at := start.lerp(dest,t*t)+Vector2(56 if i==1 else -56,-62)*sin(PI*t)
			var r := lerpf(22,11,t)
			_icon(wallet,it,Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2))
			_star(wallet,at+Vector2(18,16),6)
		pos.x += width+4
		i += 1
	wallet.draw_set_transform(Vector2.ZERO)
