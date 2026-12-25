extends "res://core/scripts/charge_popup.gd"
## 모바일 상점 — 재화 알약의 [+]로 여는 전체 화면 페이지 (docs/systems/shop.md).
## 출석체크 카드 · 추천(VIP, 스타터) · 캔 팩 · 골드 교환을 한 화면에 세로로 늘어놓고 스크롤한다.
## 카드를 그리고 사는 코드는 충전 팝업의 것을 그대로 쓴다. 캡슐 뽑기는 여기 없다.
## 결제·광고가 없는 빌드에서는 그 상품을 숨기고 안내 한 장과 골드 교환만 남긴다.

## 출석체크 카드를 누르면 — 로비가 출석 팝업을 연다 (2026-12-14, docs/systems/attendance.md).
signal attend_pressed

const PIP_AIR := 14.0  # 패키지 카드 '진행 n/3' 글자와 칸 사이 (5차 75: 12 이상)
const DESIGN_W := 820.0  # 카드들을 짓는 폭 — 화면 폭에 맞춰 통째로 키운다
const HEAD_DROP := 118.0  # 유저 HUD 아래에서 헤더가 시작한다 (다른 페이지와 같다)
const HEAD_H := 188.0
const PAD := 32.0
const SEC_H := 72.0  # 2026-12-25 UI/UX 2차: 58 이면 단계(42 px)로 오른 절 제목이 칸을 넘어 clip_text 로 통째로 사라졌다
const SCALE_LIMIT := 1.5
## VIP 대표 카드 — 상점에서 가장 강조하는 상품이라 맨 위에 크게 선다 (2026-12-03 원더).
const VIP_H := 560.0
const VIP_FACE := Color("7448f0")
const VIP_FACE_LIGHT := Color("9a6bff")
const VIP_DEEP := Color("4425a8")
const VIP_GOLD := Color("ffd84a")
## 패키지 큰 카드 (docs/systems/package.md 6절) — VIP 처럼 한 줄에 한 장, 장비 → 캐릭터 (2026-12-15 원더).
const PKG_BIG_H := 638.0  # 12-25 3차: 626 → 638 — 값 버튼을 VIP 와 같은 84 높이 · 같은 안쪽 여백으로
#  # 2026-12-25 560 → 626: 3단계 표 줄 78 → 100 (두 줄 글자가 붙고 덤 줄이 작았다, UI/UX 15번)
const Packages := preload("res://core/scripts/packages.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

var _bg: Control
var _scroll: ScrollContainer
var _hold: Control  # 스크롤 안 — 키운 본문의 크기를 잡는다
var _k := 1.0
var _gold_y := 0.0  # 골드 교환 절이 시작하는 자리 (본문 좌표)
var _toast: Label
var _toast_tw: Tween
var _vip_plate: Control  # VIP 대표 카드 (반짝이를 매 프레임 다시 그린다)
## PC 가로(docs/systems/play_pc.md 10절): VIP 대표 카드가 왼쪽 열에 따로 서고 나머지 상품이 오른쪽 열에
## 쌓인다 — 한 줄을 가운데 두면 양옆이 텅 빈다. null = 한 열(세로 화면).
var _side: Control
const SIDE_GAP := 56.0
## 로비 탭 안에 담길 때(docs/systems/lobby.md): 본문 카드의 위·아래 y. 제목·뒤로가기는 없다
## (탭 이름이 제목이고, 페이지는 닫히지 않는다). 음수 = 예전처럼 전체 화면 페이지.
var lobby_top := -1.0
var lobby_bottom := -1.0
## 2026-12-13 2차 (원더 "시안이랑 맞게"): 세로 로비 상점 위 분류 탭 [추천|캔|골드|패키지] — 누르면 그 절로 굴린다.
const CAT_KEYS := ["SHOP_CAT_PICK", "SHOP_CAT_CANS", "SHOP_CAT_GOLD", "SHOP_CAT_PKG"]
const CAT_H := 76.0
const VIP_COMPACT_H := 560.0  # 2026-12-19 UI/UX 2차 3단계: 캔 합계 한 줄 + 혜택 셋 (ⓘ 로 설명 펼침 +VIP_MORE_H)
const VIP_MORE_H := 190.0
const VIP_INFO := 72.0  # ⓘ 버튼
## 2026-12-20 원더 "VIP 출석체크 보상이 다르다는 점 강조": 혜택 상자 아래 보라 띠 (달력 · 출석 보상 n배 · 캔 1 → 10)
const VIP_ATTEND_H := 96.0
const ROW_H := 150.0  # 줄 카드(출석 · 스타터) 한 줄 내용 높이 (3차 상점 카드 3종)
const ROW_BTN_W := 212.0
var _vip_more := false
## 12-18: 첫 결제 할인 알약을 값 버튼 바로 위로 옮기며 640 → 664 (원더 "VIP 첫결제 50% 할인을 구매버튼 바로 위로")
var _cat_btns: Array[Button] = []
var _cat_on := 0
var _sec_y := {}  # 분류 탭 index → 절이 시작하는 본문 y


func _ready() -> void:  # 팝업 껍데기를 쓰지 않으므로 super()를 부르지 않는다
	visible = false
	_up = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := ScreenFit.ui_size(self)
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
	UiKit.grow_hit(back, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(vp.x - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(close)
	add_child(back)
	back.visible = not in_lobby
	if in_lobby and vp.y > vp.x:  # 분류 탭 줄 (카드 위)
		var cw := (vp.x - 104.0 - 12.0 * 3.0) / 4.0
		for i in CAT_KEYS.size():
			var cb := Button.new()
			cb.name = "ShopCat%d" % i
			cb.text = tr(CAT_KEYS[i])
			cb.focus_mode = Control.FOCUS_NONE
			cb.position = Vector2(52.0 + i * (cw + 12.0), card_top)
			cb.size = Vector2(cw, CAT_H - 8.0)
			cb.pressed.connect(_jump.bind(i))
			add_child(cb)
			UiKit.grow_hit(cb, 120.0, 16.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
			_cat_btns.append(cb)
		_style_cats()
		card_top += CAT_H + 14.0
	var card_bottom := vp.y - sa.y - 40.0
	if in_lobby:
		card_bottom = lobby_bottom - 10.0
	# 바깥 판(블록 테·귀)이 화면 끝·위 바·탭에 잘리지 않게 테 두께만큼 안으로 (2026-12-05 2차).
	var rim := UiKit.card_rim()
	var card := Rect2(20.0 + rim[0], card_top + rim[1], vp.x - 40.0 - rim[0] - rim[2],
			card_bottom - card_top - rim[1] - rim[3])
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
	var two := vp.x > vp.y and Bm.iap_on()  # PC 가로: 두 열 (왼쪽 VIP · 오른쪽 나머지)
	var total := DESIGN_W * 2.0 + SIDE_GAP if two else DESIGN_W
	if vp.x > vp.y:
		_k = minf(room / total, 1.1)
	_hold = Control.new()
	_hold.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_hold)
	if two:
		# 왼쪽 열(출석 · VIP)은 스크롤 밖 카드에 붙여 늘 보인다 (2026-12-16 Play PC — 스크롤에 실려 있어
		# 캔·골드 절로 넘기면 왼쪽이 통째로 비었다)
		_side = Control.new()
		_side.position = Vector2(PAD + (room - total * _k) / 2.0, PAD)
		_side.size = Vector2(DESIGN_W, VIP_H + 8.0)
		_side.scale = Vector2(_k, _k)
		_side.mouse_filter = Control.MOUSE_FILTER_PASS
		_card.add_child(_side)
	_body = Control.new()
	_body.position = Vector2((room - total * _k) / 2.0 + (total - DESIGN_W) * _k, 0.0)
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
		if is_instance_valid(_vip_plate):
			_vip_plate.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if lobby_top >= 0.0:
		return  # 로비 탭 — Esc·뒤로는 로비가 받는다 (페이지를 닫지 않는다)
	super(event)


func _style_cats() -> void:
	for i in _cat_btns.size():
		UiKit.btn_tab(_cat_btns[i], i == _cat_on, UiKit.YELLOW, 26)


## 분류 탭 → 그 절로 굴린다.
func _jump(i: int) -> void:
	Sfx.play("click")
	_cat_on = i
	_style_cats()
	_scroll.scroll_vertical = int(float(_sec_y.get(i, 0.0)) * _k)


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
	# 본문은 _k 배로 줄여 그린다 — 짓는 동안 그 배율을 알려 글자가 줄어든 뒤에도 36 px 단계 이상 (2026-12-25 UI/UX)
	UiKit.parent_k = _body.scale.x if _body != null and _body.scale.x > 0.0 else 1.0
	_rebuild_body()
	UiKit.parent_k = 1.0


func _rebuild_body() -> void:
	_clear_body()
	var y := 0.0
	var w := _body.size.x
	var lobby := not _cat_btns.is_empty()  # 세로 로비 상점
	# 2026-12-15 원더 "상점탭의 가장위에 출석체크 정보, VIP, 장비패키지, 캐릭터 패키지.. 순서로":
	# 출석체크 → VIP → 장비 패키지 → 캐릭터 패키지 → 캔 → 스타터 → 골드.
	_sec_y[0] = 0.0
	if Bm.attend_on() and _side == null:  # 2026-12-14 원더: 매일 무료(매일 캔 광고)를 없애고 출석체크로
		y = (_build_attend(_section(y, "SHOP_SEC_ATTEND")) if lobby else _build_attend_old(_section(y, "SHOP_SEC_ATTEND")))
	if _side != null:  # PC 가로: 출석 → VIP 는 왼쪽 열 (같은 짓기 함수를 왼쪽 판에 대고 부른다)
		for c in _side.get_children():
			_side.remove_child(c)
			c.queue_free()
		var main := _body
		_body = _side
		var sy := 0.0
		if Bm.attend_on():
			sy = _build_attend_old(_section(sy, "SHOP_SEC_ATTEND"))
		_build_vip_hero(Rect2(0.0, sy + 4.0, w, VIP_H))
		sy += 4.0 + VIP_H + 8.0
		_body = main
		_side.size.y = sy
		var ks := minf(_k, (_card.size.y - PAD * 2.0) / sy)  # 카드 높이에 다 들어가게
		_side.scale = Vector2(ks, ks)
	elif Bm.iap_on() and lobby:  # 세로 로비(시안 2026-12-13 2차): 혜택 목록 VIP 카드
		_build_vip_compact(Rect2(0.0, y + 4.0, w, _vip_compact_h()))
		y += 4.0 + _vip_compact_h() + GAP + 4.0
	elif Bm.iap_on():  # VIP 대표 카드 — 절 제목 없이 큰 카드 한 장
		_build_vip_hero(Rect2(0.0, y + 4.0, w, VIP_H))
		y += 4.0 + VIP_H + GAP + 4.0
	if Bm.iap_on():  # 이번 기간 패키지 — VIP 바로 아래, 장비 → 캐릭터 (VIP 처럼 큰 카드)
		_sec_y[3] = y
		y = _build_packages(y)
	if not Bm.attend_on() and (Bm.ads_on() or Bm.vip_on()):
		y = _build_daily(_section(y, "SHOP_SEC_FREE"))
	if Bm.iap_on():
		_sec_y[1] = y
		y = _section(y + 6.0, "SHOP_SEC_CANS")
		if lobby and Bm.PACKS.any(func(k: String) -> bool: return Bm.is_first_buy(k)):
			# 첫 구매 2배는 카드마다 띠를 달지 않고 절 제목 오른쪽에 한 번 (2026-12-19 UI/UX 2차 3단계 — 띠는 화면당 둘까지)
			var ft := tr("BM_FIRST_2X")
			var ffs := UiKit.fit_size(UiKit.font_bold(), ft, w * 0.5, 24)
			var fw := UiKit.text_width(ft, ffs, true) + 36.0
			var ty := y - SEC_H + (SEC_H - 10.0 - 42.0) / 2.0
			_plate(Rect2(w - 4.0 - fw, ty, fw, 42.0), func(ci: Control) -> void:
				UiKit.pill(ci, ft, Vector2.ZERO, 42.0, ffs, UiKit.WHITE, UiKit.RED, true, 18.0, 3))
		if lobby:  # 시안: 캔 두 줄 격자
			for row: Array in [[0, 1], [2, 3], [4]]:
				y = _build_pack_row2(y, w, row, 360.0)
		else:
			for row: Array in [[0, 1, 2], [3, 4]]:
				y = _build_pack_row(y, w, row, 390.0)  # 큰 카드 = 상품 그림 (charge_popup._draw_pack_big)
		if Bm.on_sale(Bm.STARTER):
			y = _section(y + 6.0, "SHOP_SEC_PICK")
			if lobby:  # 세로 로비: 출석과 같은 줄 카드 (3차)
				y = _build_starter(y)
			else:
				# 2026-12-25 UI/UX: 150 → 190 — 내용 두 줄이 36 px 에서 들어가게 (칸에 맞춰 27 px 로 줄었다)
				_build_offer(Rect2(0.0, y, w, 190.0), Bm.STARTER)
				y += 190.0 + GAP
	else:
		_sec_y[1] = y
		y = _build_soon(_section(y, "SHOP_SEC_CANS"))
	_gold_y = y + 6.0
	_sec_y[2] = _gold_y
	y = _section(_gold_y, "SHOP_SEC_GOLD")
	y = _build_gold(y)
	if Bm.iap_on():
		# 36 px 다섯 줄 (2026-12-19 글자 단계 · 2026-12-25 132 → 236, 세 줄 칸에 맞춰 28 px 로 줄었다)
		_text_label(Rect2(0.0, y, w, 236.0), tr("BM_REFUND"), 17, UiKit.MUTED)
		y += 250.0
	_hold.custom_minimum_size = Vector2(0.0, y * _k)


## 출석체크 카드 — 줄 카드(①, 스타터 팩과 같은 틀): 달력 그림 · 연속 n일째 · 오늘 주사위 남았는지 · [열기](초록 = 시작·긍정).
func _build_attend(y: float) -> float:
	var sub := tr("ATTEND_SHOP_DICE") if Bm.dice_left() else tr("ATTEND_SHOP_DONE")
	var b := _row_card(y, ROW_H, "art_attend.png", tr("ATTEND_STREAK").format({"n": Bm.attend_streak()}), "", sub)
	b.text = tr("ATTEND_OPEN")
	UiKit.btn_primary(b, 28)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		attend_pressed.emit())
	return y + ROW_H + GAP


## 스타터 팩 — 줄 카드(①): 선물 그림 · 이름 + 남은 날 · 내용 두 줄 · 노란 값 버튼.
func _build_starter(y: float) -> float:
	var p: Dictionary = Bm.PRODUCTS[Bm.STARTER]
	var desc := tr("BM_STARTER_DESC").format({"cans": int(p.cans), "gold": UiKit.commas(int(p.gold))})
	var h := ROW_H + 40.0  # 내용이 두 줄
	var b := _row_card(y, h, "gift.png", tr(str(p.name)), tr("BM_DAYS_LEFT").format({"n": Bm.starter_days_left()}), desc)
	var price: String = Bm.price_text(Bm.STARTER)
	b.text = price if price != "" else "-"
	b.disabled = price == "" or Bm.busy
	if Bm.showcase():
		b.modulate.a = 0.75
	UiKit.btn_price(b, 28)
	b.disabled = price == "" or Bm.busy
	b.pressed.connect(_on_buy.bind(Bm.STARTER))
	return y + h + GAP


## 줄 카드 한 장 (상점 카드 3종의 ①, 2026-12-25 UI/UX 3차): 크림 판 + 노란 테 · 왼쪽 그림 · 제목(+ 빨간 알약) ·
## 설명 · 오른쪽 가운데 버튼(212 × 84, 색은 부르는 쪽이). 버튼을 돌려준다.
func _row_card(y: float, h: float, art: String, title: String, tag: String, sub: String) -> Button:
	var w := _body.size.x
	var pad := 18.0
	var d := ROW_H - pad * 2.0
	var x := pad + d + 18.0
	var room := w - x - ROW_BTN_W - pad - 18.0
	_plate(Rect2(0.0, y, w, h), func(ci: Control) -> void:
		UiKit.round_rect_outline(ci, Rect2(Vector2.ZERO, ci.size), UiKit.TRAY, 16, 3, UiKit.YELLOW_DEEP)
		UiKit.draw_tex(ci, art, Rect2(pad, (h - d) / 2.0, d, d))
		var tw := UiKit.text(ci, title, Vector2(x, pad + 36.0), 28, UiKit.BROWN, true, 0, room * (0.62 if tag != "" else 1.0))
		if tag != "":  # 알약은 버튼 앞에서 멈춘다 — 긴 언어(프 · 이)는 글자를 줄인다
			var pfs := UiKit.fit_size(UiKit.font_bold(), tag, room - tw - 14.0 - 28.0, 18, 13)
			UiKit.pill(ci, tag, Vector2(x + tw + 14.0, pad + 4.0), 36.0, pfs, UiKit.WHITE, UiKit.RED, true, 14.0, 3))
	var sl := _text_label(Rect2(x, y + pad + 48.0, room, h - pad * 2.0 - 48.0), sub, 21, UiKit.DESC_INK)
	sl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var b := Button.new()
	b.size = Vector2(ROW_BTN_W, 84.0)
	b.position = Vector2(w - ROW_BTN_W - pad, y + (h - 84.0) / 2.0)
	b.focus_mode = Control.FOCUS_NONE
	_body.add_child(b)
	UiKit.grow_hit(b)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	return b


## (가로·옛 줄) 출석체크 카드 — 달력 그림 · 연속 n일째 · 오늘 주사위 남았는지 · [열기]. 누르면 출석 팝업.
func _build_attend_old(y: float) -> float:
	var w := _body.size.x
	var h := 132.0
	var pad := 18.0
	_plate(Rect2(0.0, y, w, h), func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 16)
		var d := h - pad * 2.0
		UiKit.draw_tex(ci, "art_attend.png", Rect2(pad, pad, d, d))
		var x := pad + d + 18.0
		var room := w - x - 250.0
		UiKit.text(ci, tr("ATTEND_STREAK").format({"n": Bm.attend_streak()}), Vector2(x, pad + 36.0), 28,
				UiKit.TEXT, true, 0, room)
		var sub := tr("ATTEND_SHOP_DICE") if Bm.dice_left() else tr("ATTEND_SHOP_DONE")
		UiKit.text(ci, sub, Vector2(x, h - pad - 8.0), 20, UiKit.MUTED, true, 0, room))
	var b := Button.new()
	b.text = tr("ATTEND_OPEN")
	b.size = Vector2(212.0, 84.0)
	UiKit.grow_hit(b)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	b.position = Vector2(w - 212.0 - pad, y + (h - 84.0) / 2.0)
	b.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(b, 28)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		attend_pressed.emit())
	_body.add_child(b)
	return y + h + GAP


## 절 제목 한 줄 — 다음 내용이 시작하는 y.
func _section(y: float, key: String) -> float:
	var l := _text_label(Rect2(4.0, y, _body.size.x - 8.0, SEC_H - 10.0), tr(key), 28,
			UiKit.BROWN, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = false  # 한 줄 제목 — _fit_lines 로 줄어든 뒤 단계로 다시 올라 칸을 넘으면 통째로 사라졌다 (2026-12-25)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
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


# --- VIP 대표 카드 -----------------------------------------------------------------


## 보라 바탕 + 잉크 테 + 아래 두께, 왼쪽 위 왕관 · 금색 `VIP` · 오른쪽 위 `추천 상품` 리본 ·
## 바로 받는 캔 알약 · 혜택 설명 · 카드 폭을 다 쓰는 노란 가격 버튼 (산 뒤에는 `이용 중`).
func _build_vip_hero(r: Rect2) -> void:
	var sku := Bm.vip_sku()
	var first := sku == Bm.VIP_FIRST and not Bm.vip_active()
	var p: Dictionary = Bm.PRODUCTS[sku]
	var w := r.size.x
	var face_h := r.size.y - 10.0
	_plate(r, func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(0.0, 10.0, w, face_h), VIP_DEEP, 30)
		UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, face_h), VIP_FACE, 30, 5)
		# 위쪽 밝은 띠 + 반짝이
		UiKit.round_rect(ci, Rect2(5.0, 5.0, w - 10.0, 150.0), Color(VIP_FACE_LIGHT, 0.55), 25)
		var t := Time.get_ticks_msec() / 1000.0
		var spots := [Vector2(0.44, 0.13), Vector2(0.57, 0.36), Vector2(0.9, 0.5),
				Vector2(0.36, 0.42), Vector2(0.73, 0.1), Vector2(0.06, 0.52)]
		for i in spots.size():
			var a := 0.35 + 0.35 * sin(t * 2.2 + i * 1.7)
			_spark(ci, Vector2(spots[i].x * w, spots[i].y * face_h), 9.0 + (i % 3) * 4.0,
					Color(1, 1, 1, a))
		_crown(ci, Vector2(86.0, 82.0), 112.0)
		# VIP
		var f := UiKit.font_black()
		var nfs := UiKit.fs(UiKit.fit_size(f, tr(str(p.name)), w - 160.0 - 250.0, 92))  # 긴 번역
		var at := Vector2(160.0, 118.0)
		ci.draw_string_outline(f, at + Vector2(0.0, 5.0), tr(str(p.name)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 14, UiKit.INK)
		ci.draw_string_outline(f, at, tr(str(p.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, 14,
				UiKit.INK)
		ci.draw_string(f, at, tr(str(p.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, VIP_GOLD)
		# 오른쪽 위 리본 + 가성비 배수
		var tag := tr("SHOP_SEC_PICK")
		if Bm.vip_active():
			tag = _vip_left_text()
		elif first:
			tag = tr("BM_VIP_FIRST")
		var fs := UiKit.fit_size(UiKit.font_bold(), tag, 300.0, 24)
		var tw := UiKit.text_width(tag, fs, true) + 36.0
		UiKit.pill(ci, tag, Vector2(w - 24.0 - tw, 22.0), 46.0, fs, UiKit.WHITE, UiKit.RED, true,
				18.0, 3)
		var ratio := tr("BM_VIP_RATIO").format({"x": Bm.vip_ratio_text(sku)})
		var rfs := UiKit.fs(UiKit.fit_size(UiKit.font_black(), ratio, 300.0, 44))
		var rw := f.get_string_size(ratio, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x + 44.0
		var chip := Rect2(w - 24.0 - rw, 78.0, rw, 68.0)
		UiKit.round_rect(ci, Rect2(chip.position + Vector2(0.0, 6.0), chip.size), UiKit.INK, 34)
		UiKit.round_rect_outline(ci, chip, VIP_GOLD, 34, 4)
		ci.draw_string(f, Vector2(chip.position.x + 22.0, chip.position.y + 34.0 + rfs * 0.36),
				ratio, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, UiKit.RED)
		# 값 판 — 왼쪽 받는 캔 합계, 오른쪽 캔 상품으로 샀을 때 값
		var box := Rect2(24.0, 162.0, w - 48.0, 168.0)
		UiKit.round_rect(ci, box, VIP_DEEP, 24)
		var hw := box.size.x / 2.0
		ci.draw_rect(Rect2(box.position.x + hw - 1.5, box.position.y + 22.0, 3.0, box.size.y - 44.0),
				Color(1, 1, 1, 0.25))
		var total := tr("BM_VIP_TOTAL").format({"n": Bm.vip_total_cans()})
		var tfs := UiKit.fs(UiKit.fit_size(f, total, hw - 110.0, 50))
		var tw2 := f.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		var tx := box.position.x + (hw - tw2 - 66.0) / 2.0
		UiKit.can_icon(ci, Vector2(tx + 28.0, box.position.y + 64.0), 62.0)
		ci.draw_string(f, Vector2(tx + 66.0, box.position.y + 82.0), total,
				HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, UiKit.WHITE)
		UiKit.center_text(ci, tr("BM_VIP_TOTAL_SUB").format({"n": int(p.cans),
				"m": Bm.VIP_DAILY_CANS, "d": Bm.VIP_DAYS + 1}), box.position.y + 134.0, hw - 32.0,
				24, Color(1, 1, 1, 0.8), box.position.x + 16.0, true)
		var worth := tr("BM_VIP_WORTH").format({"p": "₩" + UiKit.commas(Bm.vip_worth_krw())})
		var wfs := UiKit.fs(UiKit.fit_size(f, worth, hw - 40.0, 50))
		var ww := f.get_string_size(worth, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs).x
		ci.draw_string(f, Vector2(box.position.x + hw + (hw - ww) / 2.0, box.position.y + 82.0),
				worth, HORIZONTAL_ALIGNMENT_LEFT, -1, wfs, VIP_GOLD)
		UiKit.center_text(ci, tr("BM_VIP_WORTH_SUB").format({"p": Bm.price_text(sku)}),
				box.position.y + 134.0, hw - 32.0, 24, Color(1, 1, 1, 0.8),
				box.position.x + hw + 16.0, true))
	var hero: Control = _body.get_child(_body.get_child_count() - 1)
	_vip_plate = hero
	_text_label(Rect2(r.position + Vector2(30.0, 338.0), Vector2(w - 60.0, 100.0)),
			_vip_desc(), 24, UiKit.WHITE, true)
	var at := Rect2(r.position + Vector2(26.0, face_h - 26.0 - 8.0 - 72.0), Vector2(w - 52.0, 72.0))
	var b: Button
	if Bm.vip_active():
		b = _buy_button(at, "")
		b.text = tr("BM_VIP_ON")
		b.disabled = true
	else:
		b = _buy_button(at, sku)
	var was_off := b.disabled
	UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, UiKit.BTN_TEXT, 38, 22, true, 4, 8)
	b.add_theme_font_override("font", UiKit.font_extra())
	b.disabled = was_off
	if first and b.text != "-":
		_add_old_price(b, Bm.price_text(Bm.VIP))


## 두 칸 줄 — 칸이 하나뿐이면 왼쪽 반만 쓴다 (시안: 캔 2열 격자).
func _build_pack_row2(y: float, w: float, row: Array, ph: float) -> float:
	var rh := UiKit.card_row_h(ph)
	var cells := UiKit.card_cells(Rect2(0.0, y, w, rh), 2, _cell_gap())
	for i in row.size():
		_build_pack(cells[i], Bm.PACKS[row[i]])
	return y + rh + _cell_gap()


## 세로 로비 VIP 카드 — 2026-12-19 UI/UX 2차 3단계(원더 "캐주얼 게임 치고는 정보량이 너무 많다"):
## 위 줄 = 그림 · `VIP` · `30일 이용권 · 자동 결제 없음` · ⓘ(자세히 펼침) → 큰 `캔 최대 360개` → 혜택 셋(그림 + 한 줄)
## → (펼치면 설명 글) → 첫 결제 할인 알약 → 큰 노란 값 버튼. 가성비 칩·보라 값 띠는 뺐다.
## 예전(12-13 3차, 원더 "설명을 좀더 자세히")의 혜택 2×2·캔 계산 줄은 ⓘ 를 누르면 펼쳐지는 설명 글이 대신한다.
func _vip_compact_h() -> float:
	return VIP_COMPACT_H + (VIP_MORE_H if _vip_more else 0.0) + (VIP_ATTEND_H + 12.0 if Bm.attend_on() else 0.0)


func _build_vip_compact(r: Rect2) -> void:
	var sku := Bm.vip_sku()
	var first := sku == Bm.VIP_FIRST and not Bm.vip_active()
	var p: Dictionary = Bm.PRODUCTS[sku]
	var w := r.size.x
	var h := r.size.y - 8.0
	var art := UiKit.tex("shop_can_4.png")
	_plate(r, func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(0.0, 8.0, w, h), Color("e7a873"), 24)
		UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), Color("ffe3cc"), 24, 4, UiKit.WHITE)
		# 위 줄
		if art != null:
			ci.draw_texture_rect(art, Rect2(14.0, 10.0, 130.0, 130.0), false)
		var x := 158.0
		var tag := _vip_left_text() if Bm.vip_active() else ""
		var tag_w := 0.0
		if tag != "":  # 이용 중 남은 날 — ⓘ 왼쪽
			var fs := UiKit.fit_size(UiKit.font_bold(), tag, 200.0, 20)
			tag_w = UiKit.text_width(tag, fs, true) + 30.0
			# ⓘ 누르는 칸(120)이 버튼(72)보다 24 씩 넓다 — 알약은 그 밖에 둔다 (12-25 3차, 프 · 이 남은 날)
			UiKit.pill(ci, tag, Vector2(w - 24.0 - VIP_INFO - 30.0 - tag_w, 30.0), 38.0, fs, UiKit.WHITE, UiKit.RED,
					true, 15.0, 3)
		UiKit.text(ci, tr(str(p.name)), Vector2(x, 72.0), 56, Color("7a2bd9"), true, 0,
				w - x - VIP_INFO - 56.0 - tag_w)
		# ⓘ 누르는 칸 아래까지 오지 않게 (긴 언어 6곳이 밟았다, 12-25 3차 13개 언어 점검)
		var term := tr("SHOP_VIP_TERM").format({"d": Bm.VIP_DAYS})
		var term_w := w - x - VIP_INFO - 40.0
		UiKit.text(ci, term, Vector2(x, 116.0), UiKit.fit_size(UiKit.font_bold(), term, term_w, 24, 18),
				UiKit.DESC_INK, true, 0, term_w)
		# 큰 한 줄: 캔 최대 n개
		var box := Rect2(16.0, 152.0, w - 32.0, 226.0 + (VIP_MORE_H if _vip_more else 0.0))
		UiKit.round_rect(ci, box, Color(1, 1, 1, 0.82), 18)
		var cy := box.position.y + 52.0
		var big := tr("BM_VIP_TOTAL").format({"n": Bm.vip_total_cans()})
		var bw := minf(UiKit.text_width(big, 44, true), box.size.x - 120.0)
		var bx := box.get_center().x - (bw + 64.0) / 2.0
		UiKit.can_icon(ci, Vector2(bx + 26.0, cy - 4.0), 56.0)
		UiKit.text(ci, big, Vector2(bx + 64.0, cy + 14.0), 44, UiKit.TEXT, true, 0, box.size.x - 120.0)
		# 혜택 셋 (그림 위 · 한 줄 아래). 프로필 테두리는 ⓘ 설명에
		var items := [["coin", "SHOP_VIP_B_GOLD"], ["art_energy.png", "SHOP_VIP_B_PLAYS"],
				["art_check.png", "SHOP_VIP_B_LV"]]
		var cw := (box.size.x - 16.0) / 3.0
		for i in items.size():
			var c := Vector2(box.position.x + 8.0 + cw * (i + 0.5), box.position.y + 136.0)
			if items[i][0] == "coin":
				UiKit.coin_icon(ci, c, 52.0)
			else:
				UiKit.draw_tex(ci, str(items[i][0]), Rect2(c - Vector2(27.0, 27.0), Vector2(54.0, 54.0)))
			UiKit.text(ci, tr(str(items[i][1])), c + Vector2(0.0, 72.0), 24, UiKit.TEXT, true, 1, cw - 12.0)
		# VIP 출석 보상 띠 (2026-12-20 원더) — 상자 바로 아래, 보라 바탕에 금색 제목
		if Bm.attend_on():
			var ab := Rect2(16.0, box.end.y + 12.0, w - 32.0, VIP_ATTEND_H)
			UiKit.round_rect(ci, ab, Color("7a2bd9"), 18)
			var ad := VIP_ATTEND_H - 16.0
			UiKit.draw_tex(ci, "art_attend.png", Rect2(ab.position + Vector2(12.0, 8.0), Vector2(ad, ad)))
			var ax := ab.position.x + 12.0 + ad + 14.0
			var aroom := ab.end.x - ax - 18.0
			UiKit.text(ci, tr("SHOP_VIP_ATTEND").format({"x": Bm.vip_attend_x()}), Vector2(ax, ab.position.y + 42.0),
					28, VIP_GOLD, true, 0, aroom)
			UiKit.text(ci, tr("VIP_ATTEND_SUB").format({"a": Bm.ATTEND_CANS, "b": Bm.VIP_DAILY_CANS}),
					Vector2(ax, ab.end.y - 16.0), 21, UiKit.WHITE, true, 0, aroom)
		# 첫 결제 할인 — 값 버튼 바로 위 가운데 (2026-12-18 원더 "VIP 첫결제 50% 할인을 구매버튼 바로 위로 이동")
		if first:
			var ft := tr("BM_VIP_FIRST")
			var ffs := UiKit.fit_size(UiKit.font_bold(), ft, w - 120.0, 24)
			var fw := UiKit.text_width(ft, ffs, true) + 36.0
			UiKit.pill(ci, ft, Vector2((w - fw) / 2.0, h - 24.0 - 84.0 - 8.0 - 8.0 - 42.0), 42.0, ffs, UiKit.WHITE,
					UiKit.RED, true, 18.0, 3))
	_vip_plate = _body.get_child(_body.get_child_count() - 1)
	if _vip_more:  # ⓘ 로 펼친 설명 글 (혜택 넷 · 캔 계산)
		var txt := tr("BM_VIP_DESC").format({"d": Bm.VIP_DAYS}) + "\n" + tr("BM_VIP_TOTAL_SUB").format(
				{"n": int(p.cans), "m": Bm.VIP_DAILY_CANS, "d": Bm.VIP_DAYS + 1})
		_text_label(Rect2(r.position + Vector2(40.0, 152.0 + 226.0), Vector2(w - 80.0, VIP_MORE_H - 12.0)), txt, 22,
				UiKit.DESC_INK)
	var info := Button.new()
	info.position = r.position + Vector2(w - 24.0 - VIP_INFO, 24.0)
	info.size = Vector2(VIP_INFO, VIP_INFO)
	info.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(info, 20)
	info.draw.connect(func() -> void:
		var d := VIP_INFO * 0.72
		var dy := 4.0 if info.is_pressed() else 0.0
		UiKit.draw_tex(info, "art_info.png", Rect2((info.size - Vector2(d, d)) / 2.0 + Vector2(0.0, dy - 4.0),
				Vector2(d, d))))
	info.pressed.connect(func() -> void:
		Sfx.play("click")
		_vip_more = not _vip_more
		_rebuild())
	_body.add_child(info)
	UiKit.grow_hit(info, 120.0, 22.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	var at := Rect2(r.position + Vector2(24.0, h - 24.0 - 84.0 - 8.0), Vector2(w - 48.0, 84.0))
	var b: Button
	if Bm.vip_active():
		b = _buy_button(at, "")
		b.text = tr("BM_VIP_ON")
		b.disabled = true
	else:
		b = _buy_button(at, sku)
	var was_off := b.disabled
	UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, UiKit.BTN_TEXT, 36, 22, true, 4, 8)
	b.add_theme_font_override("font", UiKit.font_extra())
	b.disabled = was_off
	if first and b.text != "-":
		_add_old_price(b, Bm.price_text(Bm.VIP))


## 첫 결제 할인 — 가격 버튼 왼쪽에 원래 값을 줄 그어 보여 준다.
func _add_old_price(b: Button, old: String) -> void:
	if old == "":
		return
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var pw := UiKit.text_width(b.text, 38, true)
		var ow := UiKit.text_width(old, 26, true)
		var x := face.size.x / 2.0 - pw / 2.0 - 22.0 - ow
		var y := face.size.y / 2.0 + 6.0
		var col := Color(UiKit.BTN_TEXT, 0.6)
		UiKit.text(face, old, Vector2(x, y), 26, col, true)
		face.draw_line(Vector2(x - 4.0, y - 10.0), Vector2(x + ow + 4.0, y - 10.0), UiKit.RED, 4.0))
	b.add_child(face)


## 왕관 — 금색 몸 + 잉크 테 + 보석 셋.
func _crown(ci: CanvasItem, c: Vector2, s: float) -> void:
	if UiKit.art_icon(ci, "art_crown.png", c, s * 1.15):  # 그림 왕관 (힉스필드, 2026-12-06)
		return
	var h := s * 0.5
	var pts := PackedVector2Array([c + Vector2(-h, h * 0.62), c + Vector2(-h * 1.04, -h * 0.5),
			c + Vector2(-h * 0.48, h * 0.02), c + Vector2(0.0, -h * 0.86),
			c + Vector2(h * 0.48, h * 0.02), c + Vector2(h * 1.04, -h * 0.5),
			c + Vector2(h, h * 0.62)])
	var shadow := PackedVector2Array()
	for q in pts:
		shadow.append(q + Vector2(0.0, 6.0))
	ci.draw_colored_polygon(shadow, UiKit.INK)
	ci.draw_colored_polygon(pts, VIP_GOLD)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), UiKit.INK, 5.0, true)
	var band := Rect2(c + Vector2(-h, h * 0.34), Vector2(h * 2.0, h * 0.3))
	ci.draw_rect(band, Color("f5a800"))
	ci.draw_rect(band, UiKit.INK, false, 5.0)
	for i in 3:
		var tip: Vector2 = [pts[1], pts[3], pts[5]][i]
		ci.draw_circle(tip, s * 0.085, UiKit.INK)
		ci.draw_circle(tip, s * 0.05, [UiKit.RED, UiKit.CYAN, UiKit.RED][i])


## 네 갈래 반짝이.
func _spark(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if UiKit.art_icon(ci, "art_sparkle.png", c, r * 2.4, Color(1, 1, 1, col.a)):
		return
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(c + Vector2.from_angle(i * PI / 4.0) * (r if i % 2 == 0 else r * 0.28))
	ci.draw_colored_polygon(pts, col)


# --- 주간 패키지 (docs/systems/package.md) ----------------------------------------------


## 절 제목(오른쪽에 남은 기간) + 장비 패키지 · 캐릭터 패키지 큰 카드 (2026-12-15 원더 "VIP처럼 큰 UI로").
func _build_packages(y: float) -> float:
	var w := _body.size.x
	var top := _section(y, "SHOP_SEC_PKG")
	var left := GameState.pickup_left_sec()
	var t := tr("SHOP_PKG_LEFT").format({"d": left / 86400, "h": (left % 86400) / 3600})
	_plate(Rect2(w * 0.5, y, w * 0.5 - 4.0, SEC_H - 10.0), func(ci: Control) -> void:
		UiKit.text(ci, t, Vector2(ci.size.x, ci.size.y / 2.0 + 9.0), 24, UiKit.RED_DEEP, true, 2,
				ci.size.x))
	for kind in [Packages.KIND_GEAR, Packages.KIND_CAT]:
		_build_package_big(Rect2(0.0, top + 4.0, w, PKG_BIG_H), kind)
		top += 4.0 + PKG_BIG_H + GAP + 4.0
	return top


## 패키지 큰 카드 — 위 줄 = 그림 판(사면 될 단계의 모습) · 상품 이름 · 대상 이름 · 오른쪽 `구매 n/3` 칸 셋 →
## 3단계 표(회차 · 카드 장수 → 단계 + 덤 · 회차 값 · 구매 완료/지금 구매/다음 차례) → 지금 회차 값 버튼.
## '패키지 전용' 알약과 다음 기간 대상 표시는 2026-12-15 원더가 뺐다.
func _build_package_big(r: Rect2, kind: String) -> void:
	var id := GameState.package_item(kind)
	var sku := Packages.sku_of(kind, GameState.package_tier(kind))  # 지금 차례 회차 상품 (회차마다 값이 다르다)
	var p: Dictionary = Bm.PRODUCTS[sku]
	var cat := kind == Packages.KIND_CAT
	var g: Array = GameState.package_grade(kind, id)
	var to := GameState.package_next_grade(kind)
	var steps: Array = GameState.package_steps(kind)
	var reached := 0  # 끝난 회차 (산 것 + 이미 모은 카드로 닿은 것)
	for st: Dictionary in steps:
		if str(st.state) in ["done", "have"]:
			reached += 1
	var who := tr(str(GameState.get_cat(id).name)) if cat else tr(str(Weapons.NAME_KEY[id]))
	var face := Color("c9b8ff") if cat else Color("9fdcf7")
	var deep := Color("8b6fe0") if cat else Color("4fa6cf")
	var ink := Color("5a2a9e") if cat else Color("15587a")  # 글자 대비 4.5:1↑ (12-25 UI/UX 4차 62 — 7038c0·1d6f96 은 3.5~4.2)
	var w := r.size.x
	var h := r.size.y - 8.0
	_plate(r, func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(0.0, 8.0, w, h), deep, 24)
		UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), face, 24, 4, UiKit.WHITE)
		# 위 줄 — 그림 판
		var art := Rect2(16.0, 16.0, 168.0, 168.0)
		UiKit.round_rect(ci, art, Color(1, 1, 1, 0.85), 20)
		var show := to if to > 0 else maxi(int(g[0]), 1)
		if cat:
			var body := art.size.y / 1.9
			Player.paint_cat(ci, Vector2(art.get_center().x, art.end.y - body * 0.62), body, 0.0, true,
					false, GameState.cat_skin(id, show - 1))
		else:
			var tex := UiKit.tex(str(Weapons.ICON[id]))
			if tex != null:
				var s2 := art.size.y - 30.0
				ci.draw_texture_rect(tex, Rect2(art.get_center() - Vector2(s2, s2) / 2.0, Vector2(s2, s2)), false)
		var x := 204.0
		var room := w - x - 20.0
		# 오른쪽 위 진행 n/3 — 칸 셋 (산 회차 금색 · 이미 모은 카드로 닿은 회차 초록)
		var label := tr("PKG_PROGRESS").format({"n": reached, "m": Packages.BUY_MAX})
		# 12-25 5차 75: 글자 폭을 그리는 자리 배율로 재지 않아 '진행 0/3' 이 칸에 붙었다 — 칸을 오른쪽 끝에 먼저 두고
		# 글자는 그 왼쪽 PIP_AIR 에서 끝나게 오른쪽 맞춤으로 그린다
		var pip := 26.0
		var pgap := 8.0
		var pips_w := Packages.BUY_MAX * pip + (Packages.BUY_MAX - 1) * pgap
		var px := w - 22.0 - pips_w
		var lw := UiKit.text(ci, label, Vector2(px - PIP_AIR, 48.0), 20, ink, true, 2)
		var pw := lw + PIP_AIR + pips_w
		for i in Packages.BUY_MAX:
			var ps := str(steps[i].state)
			# 칸은 정수 px 에 맞추고 잉크 테를 둘러 또렷하게 (12-25 UI/UX 4차 60 — 흰 칸이 판 색에 번져 흐렸다)
			var pr := Rect2(roundf(px), 28.0, pip, pip)
			UiKit.round_rect(ci, pr, UiKit.GOLD if ps == "done" \
					else (UiKit.GREEN_DEEP if ps == "have" else UiKit.WHITE), 7)
			UiKit.round_rect_outline(ci, pr, Color(0, 0, 0, 0), 7, 3, Color(UiKit.INK, 0.55))
			px += pip + pgap
		UiKit.text(ci, tr(str(p.name)), Vector2(x, 78.0), 40, ink, true, 0, w - x - pw - 40.0)
		UiKit.text(ci, who, Vector2(x, 136.0), 34, UiKit.TEXT, true, 0, room)
		# 3단계 표
		var box := Rect2(16.0, 200.0, w - 32.0, 300.0)
		UiKit.round_rect(ci, box, Color(1, 1, 1, 0.9), 18)
		var rh := box.size.y / float(steps.size())
		# 회차 줄 글자 — 세 줄이 같은 크기 (12-25 UI/UX 4차 60: 줄마다 칸에 따로 맞춰 3차만 작았다).
		# 먼저 줄마다 문구·칸을 정하고, 가장 빡빡한 줄에 맞춘 크기 하나로 셋 다 그린다.
		PKG_STEP_COL = clampf(UiKit.text_width(tr("PKG_STEP").format({"n": Packages.BUY_MAX}), 24, true) + 36.0, 96.0, 150.0)
		var rows_txt: Array = []
		var cards_fs := 26
		var bonus_fs := 22
		for i in steps.size():
			var rt := _pkg_row_text(kind, steps[i], box)
			rows_txt.append(rt)
			if str(rt.state) != "have":
				cards_fs = mini(cards_fs, UiKit.fit_size(UiKit.font_bold(), str(rt.cards), float(rt.room), 26, 20))
				bonus_fs = mini(bonus_fs, UiKit.fit_size(UiKit.font_bold(), str(rt.bonus), float(rt.room), 22, 18))
		for i in steps.size():
			var st: Dictionary = steps[i]
			var state := str(st.state)
			var ry := box.position.y + rh * i
			var mid := ry + rh / 2.0
			if i > 0:
				ci.draw_line(Vector2(box.position.x + 16.0, ry), Vector2(box.end.x - 16.0, ry), Color(UiKit.INK, 0.1), 2.0)
			if state == "now":
				UiKit.round_rect(ci, Rect2(box.position.x + 6.0, ry + 6.0, box.size.x - 12.0, rh - 12.0),
						Color(UiKit.YELLOW, 0.45), 14)
			var dim := state == "done" or state == "have"
			var tc := Color(UiKit.TEXT, 0.45) if dim else UiKit.TEXT
			# 회차
			UiKit.text(ci, tr("PKG_STEP").format({"n": int(st.n)}), Vector2(box.position.x + 22.0, mid + 9.0), 24,
					ink if not dim else tc, true, 0, PKG_STEP_COL - 30.0)
			var rt: Dictionary = rows_txt[i]
			var bx := box.position.x + PKG_STEP_COL
			if state == "have":  # 살 필요 없는 회차 — 값·덤 없이 한 줄 (값 칸까지 쓴다)
				UiKit.text(ci, str(rt.cards), Vector2(bx, mid + 9.0), 24, tc, true, 0, 420.0 + 140.0 - PKG_STEP_COL)
			else:
				var bc := Color(UiKit.TEXT, 0.35) if dim else UiKit.DESC_INK
				UiKit.text(ci, str(rt.cards), Vector2(bx, mid - 6.0), cards_fs, tc, true, 0, float(rt.room))
				UiKit.text(ci, str(rt.bonus), Vector2(bx, mid + 30.0), bonus_fs, bc, true, 0, float(rt.room))
				# 값 — 지금·다음 회차는 상태 알약 없이 오른쪽 끝 (2026-12-19 UI/UX 2차 3단계: 지금 회차는 노란 줄로 보인다)
				var vx := box.end.x - 22.0 if state in ["now", "next"] else box.position.x + 560.0
				if state != "done":
					UiKit.text(ci, Bm.price_text(Packages.sku_of(kind, int(st.n))),
							Vector2(vx, mid + 10.0), 27, tc, true, 2, 170.0)
			if state in ["now", "next"]:
				continue
			# 상태 (완료 · 이미 모음만)
			var tag := {"done": "PKG_STEP_DONE", "now": "PKG_STEP_NOW", "next": "PKG_STEP_NEXT",
					"have": "PKG_STEP_HAVE"}[state] as String
			var tag_t := tr(tag)
			var tfs := UiKit.fit_size(UiKit.font_bold(), tag_t, 120.0, 19)
			var tw := UiKit.text_width(tag_t, tfs, true) + 24.0
			var bg := UiKit.GOLD_DEEP if state == "done" else (UiKit.GREEN_DEEP if state == "have"
					else (UiKit.RED if state == "now" else Color("b9c2cc")))
			UiKit.pill(ci, tag_t, Vector2(box.end.x - 16.0 - tw, mid - 18.0), 36.0, tfs, UiKit.WHITE, bg, true, 12.0)
		)
	var at := Rect2(r.position + Vector2(24.0, h - 24.0 - 84.0 - 8.0), Vector2(w - 48.0, 84.0))  # VIP 와 같은 자리 규칙 (3차 큰 카드 ②)
	var b: Button
	if to < 0:
		b = _buy_button(at, "")
		b.text = tr("PKG_DONE")
		b.disabled = true
	else:
		b = _buy_button(at, sku)
	var was_off := b.disabled
	UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, UiKit.BTN_TEXT, 34, 22, true, 4, 8)
	b.add_theme_font_override("font", UiKit.font_extra())
	b.disabled = was_off


## 패키지는 무엇이 몇 단계가 됐는지 알려 준다. 나머지 상품은 충전 팝업과 같다.
func _on_buy(sku: String) -> void:
	var kind := Packages.kind_of(sku)
	if kind == "":
		super(sku)
		return
	Sfx.play("click")
	Bm.last_package = {}
	if Bm.on_sale(sku) and not Bm.busy and not Bm.showcase():
		_say(tr("BM_BUYING"))  # 결제하는 동안 (12-25 UI/UX 4차 56)
	var ok: bool = await Bm.buy(sku)
	if not ok:
		_say(Bm.fail_text(false), true)
		return
	var got: Dictionary = Bm.last_package
	if got.is_empty():
		_say(tr("BM_GOT_CANS").format({"n": int(Bm.PRODUCTS[sku].cans)}))
		return
	var id := str(got.id)
	if kind == Packages.KIND_CAT:
		_say(tr("PKG_GOT_CAT").format({"name": tr(str(GameState.get_cat(id).name)), "n": int(got.cards),
				"g": int(got.grade)}))
	else:
		var msg := tr("PKG_GOT_GEAR").format({"name": tr(str(Weapons.NAME_KEY[id])), "n": int(got.cards),
				"g": int(got.grade)})
		if int(got.get("refund", 0)) > 0:
			msg += " " + tr("PKG_GOT_REFUND").format({"n": int(got.refund) * GameState.PKG_REFUND_CANS})
		_say(msg)


## 상점은 본문을 _k 배로 줄여 그리므로, 줄어든 뒤에도 화면에서 CARD_GAP 이상이 되게 짓는 틈을 늘린다
## (2026-12-10 — 예전엔 0.86배로 12 px 가 되어 간격 검사에 걸렸다).
func _cell_gap() -> float:
	return ceilf(maxf(GAP, UiKit.CARD_GAP) / minf(_k, 1.0))


## 패키지 회차 줄 왼쪽 칸(`1차`) 폭 — 예전 140 고정 → 그 언어의 `3차` 글자 폭 + 36 (96~150).
## 12-25 UI/UX 4차 60: 3차 줄 `카드 100장 → 4단계 · 캔 30개 환급` 이 화면 32 px 로 줄던 것을 36 px 에 세우려고
## 한국어처럼 짧은 회차 글자는 칸을 좁힌다 (`Покупка 3` 처럼 긴 언어는 넓은 칸 그대로).
var PKG_STEP_COL := 140.0


## 패키지 회차 줄 하나의 문구와 칸 — {state, cards, bonus, room}. 그리는 쪽이 세 줄을 같은 크기로 맞추려고 먼저 모은다.
func _pkg_row_text(kind: String, st: Dictionary, box: Rect2) -> Dictionary:
	var state := str(st.state)
	var cards := tr("PKG_CARDS_UP").format({"n": int(st.cards), "g": int(st.grade)})
	if state == "have":  # 뽑기 등으로 이미 그 단계 카드를 모았다 — 살 필요 없음
		return {"state": state, "cards": tr("PKG_STEP_OWNED").format({"g": int(st.grade)}), "bonus": "", "room": 0.0}
	# 회차 상품 — 값·덤이 회차마다 다르다 (2026-12-15 계단식)
	var sp: Dictionary = Bm.PRODUCTS[Packages.sku_of(kind, int(st.n))]
	var bonus_parts: Array[String] = []  # 덤 — 캔·골드 둘 다 있으면 `캔 5개 덤 · 골드 600 덤` (2026-12-15)
	if int(sp.cans) > 0:
		bonus_parts.append(tr("PKG_BONUS_CANS").format({"n": int(sp.cans)}))
	if int(sp.get("gold", 0)) > 0:
		bonus_parts.append(tr("PKG_BONUS_GOLD").format({"n": UiKit.commas(int(sp.gold))}))
	var bonus := " · ".join(bonus_parts)
	var vx0 := box.end.x - 22.0 if state in ["now", "next"] else box.position.x + 560.0
	# 값 칸 130 → 170 (2026-12-25 UI/UX 2차: ₩5,900 이 칸에 맞춰 화면 32 px 로 줄었다)
	var room := vx0 - 170.0 - 12.0 - (box.position.x + PKG_STEP_COL)  # 값 칸(오른쪽 맞춤 170) 앞까지
	if state == "done":  # 산 회차는 값을 빼고 `구매 완료` 알약 앞까지 쓴다 (2026-12-25 2차 — 덤 줄이 27 px 로 줄었다)
		var dt := tr("PKG_STEP_DONE")
		var dw := UiKit.text_width(dt, UiKit.fit_size(UiKit.font_bold(), dt, 120.0, 19), true) + 24.0
		room = box.end.x - 16.0 - dw - 16.0 - (box.position.x + PKG_STEP_COL)
	# 덤 줄은 자르지 않는다 (12-25 3차 40번): 장비 환급(최대를 넘는 카드 → 캔)은 덤 줄에 들어가면 덤 줄,
	# 안 들어가면 카드 줄 뒤로 (카드가 넘쳐 생기는 것이라 카드 줄과 같은 이야기다).
	if int(st.get("refund", 0)) > 0:
		var refund := tr("PKG_REFUND").format({"n": int(st.refund) * GameState.PKG_REFUND_CANS})
		if UiKit.text_width(bonus + " · " + refund, 22, true) > room:
			cards += " · " + refund
		else:
			bonus += " · " + refund
	return {"state": state, "cards": cards, "bonus": bonus, "room": room}
