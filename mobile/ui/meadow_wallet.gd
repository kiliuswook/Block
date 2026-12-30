extends "res://mobile/ui/meadow_buttons.gd"

signal travel(shop_page: int)
var cans := false
var cost := 0
var banner: Control

func _fit() -> void:
	super()
	if panel.size.y>0:
		var safe := ScreenFit.safe(self)
		panel.position.y = (ScreenFit.ui_size(self).y+safe.x-safe.y-panel.size.y*panel.scale.y)/2.0

func _ready() -> void:
	super()
	if OS.has_feature("web"):
		visibility_changed.connect(func():
			JavaScriptBridge.eval("document.documentElement.classList.toggle('play-paused',%s)"%("true" if is_visible_in_tree() else "false"),true))

func open(use_cans: bool, price: int) -> void:
	cans = use_cans
	cost = price
	for child in panel.get_children():
		child.hide()
		child.queue_free()
	show()
	move_to_front()
	Sfx.play("click")
	_sheet(_ko("캔 획득 방법","Get cans") if cans else _ko("골드 획득 방법","Get gold"),420)
	banner = _plate(Rect2(18,70,318,94),_summary)
	var rate := Bm.EXCHANGES[0]
	var shop := Bm.iap_on()
	var first := _ko("출석 보상","Daily rewards") if cans else _ko("게임 플레이","Play a game")
	var detail := _ko("오늘 받을 수 있는 보상을 확인해 보세요.","Check today's rewards.") if cans else _ko("게임을 마치고 골드를 모을 수 있어요.","Finish a game to earn gold.")
	var second := _ko("캔 상점","Can shop") if shop else _ko("상점","Shop")
	var sub := _ko("원하는 상품의 수량과 가격을 확인해요.","Check quantities and prices.") if shop else _ko("추천 탭에서 출석 보상을 확인해요.","See daily rewards in the shop.")
	if not cans:
		second = _ko("상점 · 골드 교환","Shop · Gold exchange")
		sub = _ko("캔 %d개로 골드 %d개 교환 · 보유 캔 %d개","%d cans for %d gold · Owned: %d")%[rate[0],rate[1],GameState.cans]
	_method(176,first,detail,0 if cans else -1)
	_method(255,second,sub,(1 if shop else 0) if cans else 2)
	_key(Rect2(18,340,155,55),_ko("돌아가기","Back"),close,WHITE,19,15)
	var go := _ko("플레이 탭 보기","Play tab")
	if cans:
		go = _ko("캔 상점 보기","Can shop") if shop else _ko("상점 보기","Shop")
	_key(Rect2(181,340,155,55),go,_go.bind((1 if shop else 0) if cans else -1),SUN,18,15)
	if not GameState.wallet_changed.is_connected(_update):
		GameState.wallet_changed.connect(_update)

func _update() -> void:
	if visible:
		if (GameState.cans if cans else GameState.gold)>=cost:
			close()
		else:
			banner.queue_redraw()

func _summary(c: Control) -> void:
	var have := GameState.cans if cans else GameState.gold
	_sky(c)
	_picture(c,"can.png" if cans else "coin.png",Rect2(14,19,56,56))
	_box(c,Rect2(83,12,222,70),Color.WHITE,16)
	var text := _ko("캔 %s개 부족","Need %s cans") if cans else _ko("골드 %s개 부족","Need %s gold")
	_txt(c,text%UiKit.commas(maxi(0,cost-have)),86,34,216,21,DANGER,true)
	_txt(c,_ko("필요 %s개    보유 %s개","Cost %s    Have %s")%[UiKit.commas(cost),UiKit.commas(have)],86,61,216,16,MUTED,true)

func _method(y: int,title: String,detail: String,dest: int) -> void:
	_key(Rect2(18,y,318,68),"",_go.bind(dest),ICE,17,15,func(c,cy):
		_txt(c,title,14,cy-11,268,18)
		_txt(c,detail,14,cy+12,268,15,MUTED)
		_txt(c,"〉",287,cy,24,19,MUTED,true)).accessibility_name = title

func _go(dest: int) -> void:
	if visible:
		close()
		travel.emit(dest)

