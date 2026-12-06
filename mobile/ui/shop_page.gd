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
## VIP 대표 카드 — 상점에서 가장 강조하는 상품이라 맨 위에 크게 선다 (2026-12-03 원더).
const VIP_H := 560.0
const VIP_FACE := Color("7448f0")
const VIP_FACE_LIGHT := Color("9a6bff")
const VIP_DEEP := Color("4425a8")
const VIP_GOLD := Color("ffd84a")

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
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(vp.x - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(close)
	add_child(back)
	back.visible = not in_lobby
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
		_side = Control.new()
		_side.position = Vector2((room - total * _k) / 2.0, 0.0)
		_side.size = Vector2(DESIGN_W, VIP_H + 8.0)
		_side.scale = Vector2(_k, _k)
		_side.mouse_filter = Control.MOUSE_FILTER_PASS
		_hold.add_child(_side)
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
	if _side != null:  # PC 가로: VIP 는 왼쪽 열 (같은 짓기 함수를 왼쪽 판에 대고 부른다)
		for c in _side.get_children():
			_side.remove_child(c)
			c.queue_free()
		var main := _body
		_body = _side
		_build_vip_hero(Rect2(0.0, 4.0, w, VIP_H))
		_body = main
	elif Bm.iap_on():  # VIP 가 맨 위 대표 상품 — 절 제목 없이 큰 카드 한 장
		_build_vip_hero(Rect2(0.0, y + 4.0, w, VIP_H))
		y += 4.0 + VIP_H + GAP + 4.0
	if Bm.ads_on() or Bm.vip_on():
		y = _build_daily(_section(y, "SHOP_SEC_FREE"))
	if Bm.iap_on():
		if Bm.on_sale(Bm.STARTER):
			y = _section(y + 6.0, "SHOP_SEC_PICK")
			_build_offer(Rect2(0.0, y, w, 150.0), Bm.STARTER)
			y += 150.0 + GAP
		y = _section(y + 6.0, "SHOP_SEC_CANS")
		for row: Array in [[0, 1, 2], [3, 4]]:
			y = _build_pack_row(y, w, row, 262.0)
	else:
		y = _build_soon(_section(y, "SHOP_SEC_CANS"))
	_gold_y = y + 6.0
	y = _section(_gold_y, "SHOP_SEC_GOLD")
	y = _build_gold(y)
	if Bm.iap_on():
		_text_label(Rect2(0.0, y, w, 76.0), tr("BM_REFUND"), 17, UiKit.MUTED)
		y += 90.0
	if _side != null:
		y = maxf(y, VIP_H + 8.0)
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
		var nfs := UiKit.fit_size(f, tr(str(p.name)), w - 160.0 - 250.0, 92)  # 긴 번역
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
		var rfs := UiKit.fit_size(UiKit.font_black(), ratio, 300.0, 44)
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
		var tfs := UiKit.fit_size(f, total, hw - 110.0, 50)
		var tw2 := f.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		var tx := box.position.x + (hw - tw2 - 66.0) / 2.0
		UiKit.can_icon(ci, Vector2(tx + 28.0, box.position.y + 64.0), 62.0)
		ci.draw_string(f, Vector2(tx + 66.0, box.position.y + 82.0), total,
				HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, UiKit.WHITE)
		UiKit.center_text(ci, tr("BM_VIP_TOTAL_SUB").format({"n": int(p.cans),
				"m": Bm.VIP_DAILY_CANS, "d": Bm.VIP_DAYS + 1}), box.position.y + 134.0, hw - 32.0,
				24, Color(1, 1, 1, 0.8), box.position.x + 16.0, true)
		var worth := tr("BM_VIP_WORTH").format({"p": "₩" + UiKit.commas(Bm.vip_worth_krw())})
		var wfs := UiKit.fit_size(f, worth, hw - 40.0, 50)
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
