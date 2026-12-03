extends "res://core/scripts/charge_popup.gd"
## 모바일 상점 — 재화 알약의 [+]로 여는 전체 화면 페이지 (docs/systems/shop.md).
## 매일 무료 · 추천(VIP, 스타터) · 캔 팩 · 골드 교환을 한 화면에 세로로 늘어놓고 스크롤한다.
## 카드를 그리고 사는 코드는 충전 팝업의 것을 그대로 쓴다. 캡슐 뽑기는 여기 없다.
## 결제·광고가 없는 빌드에서는 그 상품을 숨기고 안내 한 장과 골드 교환만 남긴다.

const DESIGN_W := 820.0  # 카드들을 짓는 폭 — 화면 폭에 맞춰 통째로 키운다
const HEAD_DROP := 118.0  # 유저 HUD 아래에서 헤더가 시작한다 (다른 페이지와 같다)
const HEAD_H := 188.0
const PAD := 32.0
const SEC_H := 58.0
const SCALE_LIMIT := 1.5

var _bg: Control
var _scroll: ScrollContainer
var _hold: Control  # 스크롤 안 — 키운 본문의 크기를 잡는다
var _k := 1.0
var _gold_y := 0.0  # 골드 교환 절이 시작하는 자리 (본문 좌표)
var _toast: Label
var _toast_tw: Tween
## 로비 탭 안에 담길 때(docs/systems/lobby.md): 본문 카드의 위·아래 y. 제목·뒤로가기는 없다
## (탭 이름이 제목이고, 페이지는 닫히지 않는다). 음수 = 예전처럼 전체 화면 페이지.
var lobby_top := -1.0
var lobby_bottom := -1.0


func _ready() -> void:  # 팝업 껍데기를 쓰지 않으므로 super()를 부르지 않는다
	visible = false
	_up = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := get_viewport_rect().size
	var sa := ScreenFit.safe(self)
	var drop := HEAD_DROP + sa.x
	_bg = Control.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.draw.connect(func() -> void: UiKit.paint_backdrop(_bg, vp, 0, true))
	add_child(_bg)
	var head := Label.new()
	head.text = tr("SHOP_TITLE")
	head.position = Vector2(52.0, 60.0 + drop)
	head.size = Vector2(vp.x - 241.0 - 52.0 * 2.0 - 30.0, 84.0)
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.clip_text = true
	UiKit.label(head, UiKit.fit_size(UiKit.font_bold(), head.text, head.size.x, 54),
			UiKit.BROWN, true)
	add_child(head)
	var in_lobby := lobby_top >= 0.0
	head.visible = not in_lobby
	var card_top := HEAD_H + drop
	if in_lobby:
		card_top = lobby_top
	if Bm.web_mock():
		# 웹 체험: 모의 광고·결제라 돈이 나가지 않는다는 것을 늘 보이게 한다.
		var note := Label.new()
		note.text = tr("BM_WEB_MOCK_NOTE")
		note.position = Vector2(52.0, 146.0 + drop)
		if in_lobby:
			note.position.y = lobby_top
			card_top += 44.0
		note.size = Vector2(vp.x - 104.0, 36.0)
		note.clip_text = true
		UiKit.label(note, UiKit.fit_size(UiKit.font_bold(), note.text, note.size.x, 24),
				UiKit.RED_DEEP, true)
		add_child(note)
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(vp.x - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(close)
	add_child(back)
	back.visible = not in_lobby
	var card_bottom := vp.y - sa.y - 40.0
	if in_lobby:
		card_bottom = lobby_bottom - 24.0
	var card := Rect2(20.0, card_top, vp.x - 40.0, card_bottom - card_top)
	_card = Panel.new()
	_card.position = card.position
	_card.size = card.size
	_card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 20))
	add_child(_card)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(PAD, PAD)
	_scroll.size = card.size - Vector2(PAD, PAD * 2.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(_scroll)
	var room := card.size.x - PAD * 2.0
	_k = minf(room / DESIGN_W, SCALE_LIMIT)
	_hold = Control.new()
	_hold.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_hold)
	_body = Control.new()
	_body.position = Vector2((room - DESIGN_W * _k) / 2.0, 0.0)
	_body.size = Vector2(DESIGN_W, 100.0)
	_body.scale = Vector2(_k, _k)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_hold.add_child(_body)
	_toast = Label.new()
	_toast.size = Vector2(card.size.x - 120.0, 84.0)
	_toast.position = Vector2(card.position.x + 60.0, card.end.y - 130.0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.clip_text = true
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	add_child(_toast)
	Bm.changed.connect(func() -> void:
		if visible:
			_rebuild())


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_bg.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if lobby_top >= 0.0:
		return  # 로비 탭 — Esc·뒤로는 로비가 받는다 (페이지를 닫지 않는다)
	super(event)


## tab = TAB_CANS(맨 위) / TAB_GOLD(골드 교환 절까지 내려서 연다).
func open(tab := TAB_CANS) -> void:
	_toast.visible = false
	_rebuild()
	_show()
	await get_tree().process_frame  # 스크롤 범위는 다음 프레임에 잡힌다
	if tab == TAB_GOLD and _scroll.get_v_scroll_bar().max_value > _scroll.size.y:
		_scroll.scroll_vertical = int(_gold_y * _k)
	else:
		_scroll.scroll_vertical = 0


func _say(s: String, bad := false) -> void:
	Sfx.play("error" if bad else "record")
	_rebuild()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.RED_DEEP if bad else Color("3f6b00")
	sb.set_corner_radius_all(42)
	_toast.add_theme_stylebox_override("normal", sb)
	_toast.text = s
	UiKit.label(_toast, UiKit.fit_size(UiKit.font_bold(), s, _toast.size.x - 60.0, 34),
			UiKit.WHITE, true)
	_toast.modulate.a = 1.0
	_toast.visible = true
	if _toast_tw != null:
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.6)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tw.tween_callback(_toast.hide)


func _rebuild() -> void:
	_clear_body()
	var y := 0.0
	var w := _body.size.x
	if Bm.ads_on() or Bm.vip_on():
		y = _build_daily(_section(y, "SHOP_SEC_FREE"))
	if Bm.iap_on():
		y = _section(y + 6.0, "SHOP_SEC_PICK")
		_build_offer(Rect2(0.0, y, w, 150.0), Bm.VIP)
		y += 150.0 + GAP
		if Bm.on_sale(Bm.STARTER):
			_build_offer(Rect2(0.0, y, w, 150.0), Bm.STARTER)
			y += 150.0 + GAP
		y = _section(y + 6.0, "SHOP_SEC_CANS")
		for row: Array in [[0, 1, 2], [3, 4]]:
			var pw := (w - GAP * (row.size() - 1)) / row.size()
			for i in row.size():
				_build_pack(Rect2(i * (pw + GAP), y, pw, 262.0), Bm.PACKS[row[i]])
			y += 262.0 + GAP
	else:
		y = _build_soon(_section(y, "SHOP_SEC_CANS"))
	_gold_y = y + 6.0
	y = _section(_gold_y, "SHOP_SEC_GOLD")
	_build_gold(y)
	y += 460.0
	if Bm.iap_on():
		_text_label(Rect2(0.0, y, w, 76.0), tr("BM_REFUND"), 17, UiKit.MUTED)
		y += 90.0
	_hold.custom_minimum_size = Vector2(0.0, y * _k)


## 절 제목 한 줄 — 다음 내용이 시작하는 y.
func _section(y: float, key: String) -> float:
	var l := _text_label(Rect2(4.0, y, _body.size.x - 8.0, SEC_H - 10.0), tr(key), 28,
			UiKit.BROWN, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return y + SEC_H


## 결제가 없는 빌드 — 캔을 어떻게 얻는지 알려 준다.
func _build_soon(y: float) -> float:
	var w := _body.size.x
	var h := 150.0
	_plate(Rect2(0.0, y, w, h), func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 16)
		UiKit.can_icon(ci, Vector2(76.0, h / 2.0), 84.0))
	_text_label(Rect2(146.0, y + 24.0, w - 170.0, 44.0), tr("SHOP_SOON"), 28, UiKit.TEXT, true)
	_text_label(Rect2(146.0, y + 72.0, w - 170.0, 66.0), tr("SHOP_SOON_DESC"), 22, UiKit.MUTED)
	return y + h + GAP
