extends "res://core/scripts/bm_popup.gd"
## 충전 팝업 — 유저 HUD 재화 알약의 [+]가 연다 (모바일 전용, docs/systems/bm.md).
## 탭 0 캔: 하루 캔 · VIP · 스타터 팩 · 캔 팩 5종 / 탭 1 골드: 캔 → 골드 교환.
## 판정·지급은 전부 `Bm`. 여기는 그리고 누르는 것만 맡는다.

const BmUi := preload("res://core/scripts/bm_ui.gd")

const TAB_CANS := 0
const TAB_GOLD := 1
const TAB_H := 64.0
const GAP := 14.0

var _tab := TAB_CANS
var _msg := ""
var _msg_bad := false


func _ready() -> void:
	super()
	_set_title(tr("BM_CHARGE_TITLE"))
	var wallet := Control.new()
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.position = Vector2(40.0, 34.0)
	wallet.size = Vector2(_card.size.x * 0.32, 52.0)
	wallet.draw.connect(func() -> void: _draw_wallet(wallet))
	_card.add_child(wallet)
	set_meta("wallet", wallet)
	GameState.wallet_changed.connect(wallet.queue_redraw)  # 광고·교환 직후 잔액도 바로
	Bm.changed.connect(func() -> void:
		if visible:
			_rebuild())


func _card_size() -> Vector2:
	return Vector2(900.0, 1370.0) if _up else Vector2(1320.0, 930.0)


func open(tab := TAB_CANS) -> void:
	_tab = tab
	_msg = ""
	_rebuild()
	_show()


func _say(s: String, bad := false) -> void:
	_msg = s
	_msg_bad = bad
	Sfx.play("error" if bad else "record")
	_rebuild()


func _rebuild() -> void:
	(get_meta("wallet") as Control).queue_redraw()
	_clear_body()
	var w := _body.size.x
	for i in 2:
		var b := Button.new()
		b.text = tr(["BM_TAB_CANS", "BM_TAB_GOLD"][i])
		b.size = Vector2((w - GAP) / 2.0, TAB_H)
		b.position = Vector2(i * ((w - GAP) / 2.0 + GAP), 0.0)
		b.focus_mode = Control.FOCUS_NONE
		UiKit.btn_tab(b, i == _tab, UiKit.YELLOW, 28, 16, false)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_tab = i
			_msg = ""
			_rebuild())
		_body.add_child(b)
	var y := TAB_H + 20.0
	if _tab == TAB_CANS:
		_build_cans(y)
	else:
		_build_gold(y)
	if _msg != "":
		var l := _text_label(Rect2(0.0, _body.size.y - 44.0, w, 44.0), _msg, 24,
				UiKit.RED_DEEP if _msg_bad else UiKit.GREEN_INK, true, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## 카드 왼쪽 위 — 지금 가진 골드·캔 (팝업이 뜨면 유저 HUD는 숨는다).
func _draw_wallet(ci: Control) -> void:
	var x := 0.0
	UiKit.coin_icon(ci, Vector2(18.0, 26.0), 36.0)
	x = 44.0 + UiKit.text(ci, UiKit.commas(GameState.gold), Vector2(42.0, 36.0), 26,
			UiKit.TEXT, true, 0, 130.0)
	UiKit.can_icon(ci, Vector2(x + 30.0, 26.0), 34.0)
	UiKit.text(ci, UiKit.commas(GameState.cans), Vector2(x + 54.0, 36.0), 26, UiKit.TEXT, true,
			0, ci.size.x - x - 54.0)


# --- 캔 탭 ----------------------------------------------------------------------


func _build_cans(y: float) -> void:
	var w := _body.size.x
	y = _build_daily(y)
	if not Bm.iap_on():
		return
	var starter := Bm.on_sale(Bm.STARTER)
	var card_h := 150.0 if _up else 176.0
	if _up or not starter:
		_build_offer(Rect2(0.0, y, w, card_h), Bm.VIP)
		y += card_h + GAP
		if starter:
			_build_offer(Rect2(0.0, y, w, card_h), Bm.STARTER)
			y += card_h + GAP
	else:
		var hw := (w - GAP) / 2.0
		_build_offer(Rect2(0.0, y, hw, card_h), Bm.VIP)
		_build_offer(Rect2(hw + GAP, y, hw, card_h), Bm.STARTER)
		y += card_h + GAP
	# 캔 팩 — 가로는 한 줄 다섯, 세로는 세 장 + 두 장.
	var rows := [[0, 1, 2], [3, 4]] if _up else [[0, 1, 2, 3, 4]]
	var ph := 262.0
	for row: Array in rows:
		y = _build_pack_row(y, w, row, ph)
	_text_label(Rect2(0.0, y, w, _body.size.y - 46.0 - y), tr("BM_REFUND"), 17, UiKit.MUTED)


## 하루 캔 한 줄.
func _build_daily(y: float) -> float:
	if not (Bm.ads_on() or Bm.vip_on()):
		return y
	var w := _body.size.x
	var h := 92.0
	_plate(Rect2(0.0, y, w, h), func(ci: Control) -> void:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 16)
		UiKit.can_icon(ci, Vector2(56.0, h / 2.0), 60.0)
		var room := w - 330.0 - 120.0
		UiKit.text(ci, tr("BM_DAILY_CAN").format({"n": Bm.daily_cans()}), Vector2(104.0, 42.0), 26, UiKit.TEXT, true, 0, room)
		UiKit.text(ci, tr("BM_TODAY").format({"n": Bm.ad_used(Bm.DAILY_CAN),
				"max": Bm.ad_cap(Bm.DAILY_CAN)}), Vector2(104.0, 72.0), 18, UiKit.MUTED,
				false, 0, room))
	var b := BmUi.ad_button(24)
	b.size = Vector2(300.0, 60.0)
	b.position = Vector2(w - 316.0, y + 12.0)
	if Bm.ad_left(Bm.DAILY_CAN) <= 0:
		BmUi.set_ad_button(b, tr("BM_GOT_TODAY"), "", "", BmUi.DONE)
	else:
		BmUi.set_ad_button(b, tr("BM_GET_CAN"), "can", "+%d" % Bm.daily_cans(),
				BmUi.READY if Bm.ad_ready(Bm.DAILY_CAN) else BmUi.WAIT, not Bm.vip_on())
	b.pressed.connect(_on_daily)
	_body.add_child(b)
	return y + h + GAP


func _on_daily() -> void:
	Sfx.play("click")
	var n: int = await Bm.claim_daily_can()
	if n > 0:
		_say(tr("BM_GOT_CANS").format({"n": n}))
	else:
		_say(Bm.fail_text(true), true)


## VIP · 스타터 카드 — 왼쪽 이름과 내용, 오른쪽 가격 버튼.
func _build_offer(r: Rect2, sku: String) -> void:
	var vip := sku == Bm.VIP
	if vip:
		sku = Bm.vip_sku()  # 첫 결제는 반값 상품
	var p: Dictionary = Bm.PRODUCTS[sku]
	var btn_w := 200.0
	_plate(r, func(ci: Control) -> void:
		UiKit.round_rect_outline(ci, Rect2(Vector2.ZERO, ci.size),
				UiKit.LAVENDER if vip else UiKit.TRAY, 16, 3,
				Color("b9b1f5") if vip else UiKit.YELLOW_DEEP)
		var tw := UiKit.text(ci, tr(str(p.name)), Vector2(24.0, 46.0), 32, UiKit.BROWN, true, 0,
				(r.size.x - btn_w - 60.0) * 0.62)
		if not vip or Bm.vip_active() or sku == Bm.VIP_FIRST:
			var s := tr("BM_DAYS_LEFT").format({"n": Bm.starter_days_left()})
			if vip:
				s = _vip_left_text() if Bm.vip_active() else tr("BM_VIP_FIRST")
			UiKit.pill(ci, s, Vector2(24.0 + tw + 14.0, 18.0), 34.0, UiKit.fit_size(
					UiKit.font_bold(), s, r.size.x - btn_w - tw - 96.0, 18), UiKit.WHITE, UiKit.RED))
	var tx := r.position + Vector2(24.0, 60.0)
	var desc := _vip_desc() if vip else tr(
			"BM_STARTER_DESC").format({"cans": int(p.cans), "gold": UiKit.commas(int(p.gold))})
	_text_label(Rect2(tx, Vector2(r.size.x - btn_w - 64.0, r.size.y - 72.0)), desc, 20, UiKit.TEXT)
	var at := Rect2(r.end - Vector2(btn_w + 20.0, r.size.y / 2.0 + 33.0), Vector2(btn_w, 62.0))
	if vip and Bm.vip_active():
		var b := _buy_button(at, "")
		b.text = tr("BM_VIP_ON")
		b.disabled = true
	else:
		_buy_button(at, sku)


## VIP 혜택 한 줄 — 기간 · 바로 캔 · 매일 캔(광고 없이 10).
func _vip_desc() -> String:
	return tr("BM_VIP_DESC").format({"d": Bm.VIP_DAYS, "n": int(Bm.PRODUCTS[Bm.VIP].cans),
			"m": Bm.VIP_DAILY_CANS})


## VIP 남은 기간 — "12일 남음", 마지막 날은 "오늘까지".
func _vip_left_text() -> String:
	var n := Bm.vip_days_left()
	return tr("BM_VIP_LAST") if n <= 0 else tr("BM_DAYS_LEFT").format({"n": n})


## 캔 팩 한 줄 — 블록 판의 테·귀까지 칸 안에 넣어 서로·절 제목·스크롤 끝에 닿지 않게 (UiKit.card_cells).
## 다음 줄이 시작하는 y.
func _build_pack_row(y: float, w: float, row: Array, ph: float) -> float:
	var rh := UiKit.card_row_h(ph)
	var cells := UiKit.card_cells(Rect2(0.0, y, w, rh), row.size(), _cell_gap())
	for i in row.size():
		_build_pack(cells[i], Bm.PACKS[row[i]])
	return y + rh + _cell_gap()


## 캔 팩 한 장.
func _build_pack(r: Rect2, sku: String) -> void:
	var p: Dictionary = Bm.PRODUCTS[sku]
	UiKit.mark_card(_plate(r, func(ci: Control) -> void:
		var w := ci.size.x
		UiKit.round_rect_outline(ci, Rect2(Vector2.ZERO, ci.size), UiKit.WHITE, 16, 3,
				UiKit.PANEL_LINE)
		var art := _pack_art(sku)
		if art != null and ci.size.y >= 320.0:  # 큰 카드(상점 페이지): 상품 크기가 보이는 그림 (2026-12-13)
			_draw_pack_big(ci, sku, art)
			return
		UiKit.text(ci, tr(str(p.name)), Vector2(w / 2.0, 36.0), 22, UiKit.TEXT, true, 1, w - 24.0)
		# 캔 그림 + 개수를 한 줄로.
		var num := UiKit.commas(Bm.pack_cans(sku))
		var nw := UiKit.text_width(num, 42, true)
		var x := (w - 70.0 - nw) / 2.0
		UiKit.can_icon(ci, Vector2(x + 26.0, 82.0), 60.0)
		UiKit.text(ci, num, Vector2(x + 70.0, 98.0), 42, UiKit.TEXT, true)
		var first := Bm.is_first_buy(sku)
		var parts := "%d x 2" % int(p.cans) if first else str(int(p.cans))
		if int(p.bonus) > 0:
			parts += " + %d" % int(p.bonus)
		UiKit.text(ci, parts, Vector2(w / 2.0, 138.0), 18, UiKit.MUTED, false, 1, w - 24.0)
		if first:
			var s := tr("BM_FIRST_2X")
			var fs := UiKit.fit_size(UiKit.font_bold(), s, w - 60.0, 17)
			var pw := UiKit.text_width(s, fs, true) + 28.0
			UiKit.pill(ci, s, Vector2((w - pw) / 2.0, 148.0), 30.0, fs, UiKit.WHITE, UiKit.RED)))
	if UiKit.text_k != 1.0:  # 세로: 격자 카드 버튼은 캔 · 골드 카드가 같은 자리 · 크기 (3차 상점 카드 3종)
		_buy_button(Rect2(r.position.x + GRID_BTN_X, r.end.y - GRID_BTN_B, r.size.x - GRID_BTN_X * 2.0, GRID_BTN_H), sku)
	else:
		_buy_button(Rect2(r.position.x + 18.0, r.end.y - 72.0, r.size.x - 36.0, 54.0), sku)


## 캔 팩 그림 — 작은 것부터 한 줌 · 묶음 · 상자 · 트럭 · 금고 (shared/assets/ui/shop_can_1~5.png, 힉스필드 2026-12-13).
func _pack_art(sku: String) -> Texture2D:
	var i := Bm.PACKS.find(sku)
	return UiKit.tex("shop_can_%d.png" % (i + 1)) if i >= 0 else null


## 큰 캔 팩 카드 속: 그림 · 개수 · 구성 · 왼쪽 위 첫 구매 띠 / 값이 큰 두 장은 오른쪽 위 인기·가장 이득 띠.
func _draw_pack_big(ci: Control, sku: String, art: Texture2D) -> void:
	# 시안(2026-12-13 2차): 그림 → 이름 → 개수(작게) → 아래 값 버튼
	var p: Dictionary = Bm.PRODUCTS[sku]
	var w := ci.size.x
	var d := minf(w - 40.0, 160.0)
	ci.draw_texture_rect(art, Rect2((w - d) / 2.0, 14.0, d, d), false)
	UiKit.text(ci, tr(str(p.name)), Vector2(w / 2.0, d + 50.0), 26, UiKit.TEXT, true, 1, w - 24.0)
	var first := Bm.is_first_buy(sku)
	var amt := tr("SHOP_CANS_N").format({"n": UiKit.commas(Bm.pack_cans(sku))})
	UiKit.text(ci, amt, Vector2(w / 2.0, d + 84.0), 20, UiKit.MUTED, true, 1, w - 24.0)
	var tag := ""
	var col := UiKit.RED
	if sku == Bm.PACKS[Bm.PACKS.size() - 1]:  # 시안: 인기·가장 이득이 먼저, 나머지 팩은 첫 구매 2배
		tag = tr("SHOP_TAG_BEST")
		col = UiKit.PURPLE_DEEP
	elif sku == Bm.PACKS[2]:
		tag = tr("SHOP_TAG_HOT")
		col = UiKit.ORANGE_DEEP
	elif first and UiKit.text_k == 1.0:  # 모바일 세로는 절 제목 옆 한 번 (shop_page, 2026-12-19 띠는 화면당 둘까지)
		tag = tr("BM_FIRST_2X")
	if tag != "":
		var fs := UiKit.fit_size(UiKit.font_bold(), tag, w - 60.0, 18)
		UiKit.pill(ci, tag, Vector2(10.0, 8.0), 34.0, fs, UiKit.WHITE, col, true, 12.0, 3)


## 격자 카드(캔 · 골드)의 값 버튼 — 카드 안 좌우 여백 · 아래에서 · 높이 (세로)
const GRID_BTN_X := 18.0
const GRID_BTN_B := 86.0
const GRID_BTN_H := 66.0


func _buy_button(r: Rect2, sku: String) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	if UiKit.text_k != 1.0:  # 세로(모바일): 값 버튼 = 노랑 (2026-12-25 UI/UX 3차 버튼 색 규칙)
		UiKit.btn_price(b, 26)
	else:
		UiKit.btn_primary(b, 26)
	if sku != "":
		var price: String = Bm.price_text(sku)
		b.text = price if price != "" else "-"
		b.disabled = price == "" or Bm.busy
		if Bm.showcase():
			b.modulate.a = 0.75  # 웹은 보여 주기만 — 누르면 앱 안내
		b.pressed.connect(_on_buy.bind(sku))
	_body.add_child(b)
	UiKit.grow_hit(b, 120.0, 36.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	return b


func _on_buy(sku: String) -> void:
	Sfx.play("click")
	var before := GameState.cans
	if Bm.on_sale(sku) and not Bm.busy and not Bm.showcase():
		_say(tr("BM_BUYING"))  # 스토어 결제 창이 뜨기 전 · 돌아오는 동안 (12-25 UI/UX 4차 56)
	var ok: bool = await Bm.buy(sku)
	if not ok:
		_say(Bm.fail_text(false), true)
	elif sku == Bm.VIP or sku == Bm.VIP_FIRST:
		_say(tr("BM_VIP_THANKS"))
	elif sku == Bm.STARTER:
		_say(tr("BM_STARTER_GOT"))
	else:
		_say(tr("BM_GOT_CANS").format({"n": GameState.cans - before}))


# --- 골드 탭 ---------------------------------------------------------------------


## 골드 교환 카드 두 장 + 안내 한 줄. 끝나는 y 를 돌려준다.
func _build_gold(y: float) -> float:
	var w := _body.size.x
	var rh := UiKit.card_row_h(360.0)
	var cells := UiKit.card_cells(Rect2(0.0, y, w, rh), Bm.EXCHANGES.size(),
			_cell_gap())
	for i in Bm.EXCHANGES.size():
		var pair: Array = Bm.EXCHANGES[i]
		var r: Rect2 = cells[i]
		var cw := r.size.x
		UiKit.mark_card(_plate(r, func(ci: Control) -> void:
			UiKit.round_rect_outline(ci, Rect2(Vector2.ZERO, ci.size), UiKit.WHITE, 16, 3,
					UiKit.PANEL_LINE)
			var gt := UiKit.tex("shop_gold_%d.png" % (i + 1))  # 금화 더미 · 자루 (2026-12-13)
			if gt != null:
				ci.draw_texture_rect(gt, Rect2(cw / 2.0 - 80.0, 30.0, 160.0, 160.0), false)
			else:
				UiKit.coin_icon(ci, Vector2(cw / 2.0, 110.0), 120.0)
			UiKit.text(ci, UiKit.commas(int(pair[1])), Vector2(cw / 2.0, 236.0), 46, UiKit.TEXT,
					true, 1, cw - 30.0)))
		var b := Button.new()
		b.position = Vector2(r.position.x + (cw - 260.0) / 2.0, r.end.y - 92.0)
		b.size = Vector2(260.0, 64.0)
		if UiKit.text_k != 1.0:  # 세로: 캔 카드와 같은 버튼 자리 · 크기
			b.position = Vector2(r.position.x + GRID_BTN_X, r.end.y - GRID_BTN_B)
			b.size = Vector2(cw - GRID_BTN_X * 2.0, GRID_BTN_H)
		b.focus_mode = Control.FOCUS_NONE
		if UiKit.text_k != 1.0:  # 세로: 캔 값 버튼도 노랑 (3차 버튼 색 규칙)
			UiKit.btn_price(b, 28)
		else:
			UiKit.btn_primary(b, 28)
		UiKit.grow_hit(b, 120.0, 36.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
		var face := Control.new()
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func() -> void:
			var s := str(int(pair[0]))
			var tw := UiKit.text_width(s, 30, true)
			var x := (face.size.x - 50.0 - tw) / 2.0
			UiKit.can_icon(face, Vector2(x + 20.0, face.size.y / 2.0), 42.0)
			UiKit.text(face, s, Vector2(x + 50.0, face.size.y / 2.0 + 11.0), 30,
					UiKit.TEXT if GameState.cans >= int(pair[0]) else UiKit.RED_DEEP, true))
		b.add_child(face)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			var got: int = Bm.exchange(i)
			if got > 0:
				_say(tr("BM_GOT_GOLD").format({"n": UiKit.commas(got)}))
			else:
				_say(tr("SHOP_NO_CANS"), true))
		_body.add_child(b)
	_text_label(Rect2(0.0, y + rh + 12.0, w, 70.0), tr("BM_EXCHANGE_HINT"), 20, UiKit.MUTED, false, true)
	return y + rh + 12.0 + 70.0 + 10.0


## 한 줄에 나란한 카드 사이 틈(짓는 좌표). 화면에서 CARD_GAP 아래로 줄지 않게 하위 페이지가 배율을 반영한다.
func _cell_gap() -> float:
	return maxf(GAP, UiKit.CARD_GAP)
