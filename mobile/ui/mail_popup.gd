extends "res://core/scripts/bm_popup.gd"
## 우편함 팝업 (2026-12-14, docs/systems/mail.md 4절) — 로비 플레이 탭 위 줄의 우편 버튼이 연다.
## 위 안내 띠 · 우편 목록(제목 · 보낸 이 · 남은 기간 · 한 줄 내용 · 첨부 칸 · [받기]) · 아래 [모두 받기].
## 받으면 목록 위에 "받은 보상" 판이 뜬다(누르면 닫힘). 서버에 닿지 못하면 안내 + [다시 시도].
## 목록·받기·지급은 mobile/mail/mail_box.gd. class_name 없음 — preload.

const MailBox := preload("res://mobile/mail/mail_box.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const Wpn := preload("res://core/scripts/weapons.gd")

## 받은 냥이 카드로 단계가 오를 수 있다 — title_mobile 이 해금 팝업·지갑 갱신을 맡는다.
signal claimed(results: Array)

const INFO_H := 60.0
const LIST_Y := 76.0
const ROW_H := 184.0  # 2026-12-19 UI/UX 2차 3단계: 제목 · 첨부(없으면 한 줄 내용) 두 줄 (예전 236)
const ROW_GAP := 14.0
const PAD := 20.0  # 줄 안쪽 여백 (docs/art/ui_spacing.md 2절)
const ICON_BOX := 96.0
const BTN := Vector2(150.0, 84.0)  # 줄의 [받기]
const GOLD_INK := Color("7d5a0a")  # 노란 띠 위 금색 글자 — 대비 4.5:1 (2026-12-25 2차, GOLD_DEEP 은 3:1)
const CELL := Vector2(204.0, 66.0)  # 첨부 한 칸 — 2026-12-25 UI/UX 2차: 118 → 170 → 204 (×1,000 이 칸에 맞춰 화면 18 · 28 px 로 줄었다)
const FOOT_H := 104.0  # 아래 [모두 받기]
const FOOT_AIR := 18.0
const INFO_BG := Color("fff8d6")
const ROW_BG := Color("fffaf0")
const RANK_BG := Color("fff3bf")
const GOT_BG := Color("eeeeee")

var _info: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _empty: Label
var _retry: Button
var _all: Button
var _got: Control  # 받은 보상 판
var _got_items: Array = []
var _seen := -1
var _claiming := false


func _card_size() -> Vector2:
	return Vector2(900.0, 1400.0)


func _ready() -> void:
	super()
	_set_title(tr("MAIL_TITLE"))
	var w := _body.size.x
	var h := _body.size.y
	_info = _plate(Rect2(0.0, 0.0, w, INFO_H), _draw_info)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0.0, LIST_Y)
	_scroll.size = Vector2(w, h - FOOT_H - FOOT_AIR - LIST_Y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(ROW_GAP))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_empty = _text_label(Rect2(30.0, LIST_Y + 260.0, w - 60.0, 200.0), "", 30, UiKit.MUTED, true, true)
	UiKit.empty_art(_empty, "art_mail.png")  # 빈 상태 그림 (27번) — 쓰러진 유령 대신 편지 그림 (3차 43번)
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_retry = Button.new()
	_retry.text = tr("MAIL_RETRY")
	_retry.size = Vector2(300.0, 92.0)
	_retry.position = Vector2((w - 300.0) / 2.0, LIST_Y + 500.0)
	_retry.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(_retry, 36)  # 다시 시도 = 초록 (12-25 4차 64 — 시작·긍정)
	_retry.pressed.connect(func() -> void:
		Sfx.play("click")
		_load())
	_body.add_child(_retry)
	_all = Button.new()
	_all.text = tr("MAIL_CLAIM_ALL")
	_all.size = Vector2(w, FOOT_H - 10.0)
	_all.position = Vector2(0.0, h - FOOT_H)
	_all.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(_all, 36)
	_all.pressed.connect(func() -> void: _claim(_claimable_ids()))
	_body.add_child(_all)
	_got = Control.new()
	_got.position = Vector2(0.0, LIST_Y)
	_got.size = Vector2(w, h - LIST_Y)
	_got.visible = false
	_got.mouse_filter = Control.MOUSE_FILTER_STOP
	_got.draw.connect(_draw_got)
	_got.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			_got.visible = false)
	# 받은 보상 판이 떠 있는 동안 아래 줄 버튼은 숨긴다 (판 칸이 흐린 버튼 위에 겹쳐 보이지 않게, 2026-12-19)
	_got.visibility_changed.connect(func() -> void:
		_scroll.visible = not _got.visible  # 12-25 5차 78: 판 뒤 목록을 아예 숨겨 흰 판으로 가릴 필요가 없다
		for row in _list.get_children():
			for c in row.get_children():
				if c is Button:
					c.visible = not _got.visible)
	_body.add_child(_got)


## 연다 — 지금 들고 있는 목록을 바로 보이고 서버에서 새로 받는다.
func open() -> void:
	_got.visible = false
	_rebuild()
	_show()
	_opened_ms = Time.get_ticks_msec()
	preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children())  # 줄 차례 등장 (12-25 2차)
	_load()


## 받은 목록으로 바로 연다 (시험·캡처).
func open_with(list: Array) -> void:
	MailBox.set_local(list)
	_got.visible = false
	_rebuild()
	_show()
	preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children())  # 줄 차례 등장 — 시험·캡처도 같게 (12-25 3차)


var _opened_ms := 0


func _load() -> void:
	await MailBox.refresh()
	if is_inside_tree():
		_rebuild()
		# 서버 목록이 열림 연출 중에 오면 새 줄도 차례로 (예전엔 다시 지은 줄이 한 번에 떠 차례 등장이 안 보였다, r2 문제 37)
		if Time.get_ticks_msec() - _opened_ms < 600:
			preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children(), 0.0)


func _process(_d: float) -> void:
	if visible and _seen != MailBox.stamp and not _claiming:
		_rebuild()


func _claimable_ids() -> Array:
	var ids: Array = []
	for m: Dictionary in MailBox.unclaimed():
		ids.append(str(m.get("id", "")))
	return ids


func _rebuild() -> void:
	_seen = MailBox.stamp
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_info.queue_redraw()
	var st := MailBox.state
	var list := MailBox.ordered() if st == "ok" else []
	_empty.visible = list.is_empty()
	_retry.visible = st == "fail"
	match st:
		"loading", "idle":
			_empty.text = tr("MAIL_LOADING")
		"fail":
			_empty.text = tr("MAIL_FAIL")
		_:
			_empty.text = tr("MAIL_EMPTY")
	_all.disabled = MailBox.count() == 0 or _claiming
	_all.modulate = Color(1, 1, 1, 0.45) if _all.disabled else Color.WHITE
	for m: Dictionary in list:
		_list.add_child(_make_row(m))


## 위 안내 띠: 안 받은 우편 수 · 기간이 지나면 사라진다는 안내.
func _draw_info(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, INFO_H), INFO_BG, 16)
	var left := tr("MAIL_COUNT").format({"n": MailBox.count()}) if MailBox.state == "ok" else tr("MAIL_TITLE")
	var lw := UiKit.text(ci, left, Vector2(18.0, INFO_H / 2.0 + 9.0), 23, UiKit.TEXT, true, 0, w * 0.4)
	UiKit.text(ci, tr("MAIL_EXPIRE_NOTE"), Vector2(w - 18.0, INFO_H / 2.0 + 8.0), 19, GOLD_INK, true, 2,
			w - lw - 60.0)


## 우편 한 줄: [그림] 제목 / 보낸 이 · 남은 기간 / 한 줄 내용 / 첨부 칸 … [받기].
func _make_row(m: Dictionary) -> Control:
	var row := Control.new()
	var rw := _body.size.x - 12.0
	row.custom_minimum_size = Vector2(rw, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var rank := str(m.get("kind", "")) in ["rank", "tier"]  # 랭킹·등급 보상 = 노란 줄 + 트로피 그림
	var got := MailBox.is_claimed(m)  # 받은 우편 — 흐린 회색 줄 + [받음] (2026-12-15, 기간 끝까지 남는다)
	var a: Variant = m.get("attach", {})
	var items := MailBox.preview(a if a is Dictionary else {})
	if got:
		row.modulate = Color(1, 1, 1, 0.6)
	row.draw.connect(func() -> void:
		UiKit.round_rect_outline(row, Rect2(0.0, 0.0, rw, ROW_H), GOT_BG if got else (RANK_BG if rank else ROW_BG), 22, 3,
				Color(UiKit.INK, 0.25))
		var box := Rect2(PAD, PAD, ICON_BOX, ICON_BOX)
		UiKit.round_rect(row, box, UiKit.CARD_SKY, 20)
		if not UiKit.art_icon(row, "art_trophy.png" if rank else "art_mail.png", box.get_center(), ICON_BOX - 14.0):
			UiKit.draw_tex(row, "art_mail.png", box.grow(-7.0))
		var x := box.end.x + 18.0
		var room := rw - x - BTN.x - PAD - 16.0
		# 남은 기간 = 오른쪽 위 시계 알약 하나 (보낸 이 줄은 뺐다 — 2026-12-19 원더 "정보량이 너무 많다")
		var left := MailBox.left_text(int(m.get("left", 0)))
		var lw := UiKit.text_width(left, 20, true) + 28.0
		UiKit.pill(row, left, Vector2(rw - PAD - lw, PAD - 4.0), 36.0, 20, UiKit.DESC_INK, Color(UiKit.INK, 0.07), true,
				14.0)
		UiKit.text(row, MailBox.title_of(m), Vector2(x, PAD + 30.0), 30, UiKit.TEXT, true, 0, rw - x - lw - PAD - 14.0)
		if items.is_empty():  # 첨부가 없는 알림 — 내용 한 줄
			var body := MailBox.body_of(m).replace("\n", " ")
			if body != "":
				UiKit.text_ellipsis(row, body, Vector2(x, PAD + 84.0), 22, UiKit.DESC_INK, false, 0, room)  # 줄이지 않고 … (2026-12-25 2차)
		else:
			_draw_items(row, Vector2(x, ROW_H - PAD - CELL.y), items, room))
	var b := Button.new()
	b.text = tr("MAIL_CLAIM") if not items.is_empty() else tr("MAIL_OK")
	b.size = BTN
	b.position = Vector2(rw - PAD - BTN.x, ROW_H - PAD - BTN.y)
	UiKit.grow_hit(b, 120.0, PAD)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	b.focus_mode = Control.FOCUS_NONE
	b.visible = not (_got != null and _got.visible)  # 받은 보상 판 아래에서는 숨김
	if got:  # 받은 우편: 누를 수 없는 회색 [받음]
		b.text = tr("MAIL_CLAIMED")
		UiKit.btn_card(b, UiKit.MUTED, 28)
		b.disabled = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(b)
		return row
	if items.is_empty():
		UiKit.btn_primary(b, 28)  # 확인 = 초록# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	else:
		UiKit.btn_primary(b, 30)
	b.disabled = _claiming
	var id := str(m.get("id", ""))
	b.pressed.connect(func() -> void: _claim([id]))
	row.add_child(b)
	return row


## 첨부 칸들을 왼쪽부터 (CELL 크기, 넘치면 "+n").
func _draw_items(ci: CanvasItem, at: Vector2, items: Array, room: float) -> void:
	var fit := maxi(1, int((room + 10.0) / (CELL.x + 10.0)))
	var shown := mini(items.size(), mini(fit, MailBox.ATTACH_MAX))
	for i in shown:
		var r := Rect2(at + Vector2(i * (CELL.x + 10.0), 0.0), CELL)
		if i == shown - 1 and items.size() > shown:
			UiKit.round_rect(ci, r, Color(UiKit.INK, 0.08), 16)
			UiKit.text(ci, "+%d" % (items.size() - shown + 1), r.get_center() + Vector2(0.0, 9.0), 24, UiKit.MUTED,
					true, 1)
			break
		_draw_cell(ci, r, items[i], 26)


## 첨부 한 칸: 왼쪽 그림 + 오른쪽 ×n.
func _draw_cell(ci: CanvasItem, r: Rect2, it: Dictionary, fsz: int) -> void:
	UiKit.round_rect(ci, r, Color.WHITE, 16)
	var d := r.size.y - 10.0
	var c := Vector2(r.position.x + 6.0 + d / 2.0, r.get_center().y)
	match str(it.get("kind", "")):
		"gold":
			UiKit.coin_icon(ci, c, d * 0.86)
		"cans":
			UiKit.can_icon(ci, c, d * 0.92)
		"energy":
			UiKit.draw_tex(ci, "art_energy.png", Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)))
		"vip":  # VIP 이용 일수 — 왕관 그림 + "n일"
			UiKit.draw_tex(ci, "art_crown.png", Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)))
			UiKit.text(ci, tr("MAIL_VIP_DAYS").format({"n": int(it.get("n", 0))}),
					Vector2(r.end.x - 10.0, r.get_center().y + fsz * 0.38), fsz, GOLD_INK, true, 2,
					r.size.x - d - 22.0)
			return
		"cat":
			_face(ci, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), str(it.get("id", "")))
		"gear":
			var t := Wpn.icon_tex(str(it.get("id", "")), 1)
			if t != null:
				ci.draw_texture_rect(t, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
	UiKit.text(ci, "x" + UiKit.commas(int(it.get("n", 0))), Vector2(r.end.x - 10.0, r.get_center().y + fsz * 0.38),
			fsz, UiKit.TEXT, true, 2, r.size.x - d - 22.0)


func _face(ci: CanvasItem, r: Rect2, cat_id: String) -> void:
	UiKit.round_rect(ci, r, UiKit.CARD_SKY, 12)
	if cat_id == "" or not GameState.has_cat(cat_id):
		return
	var char_id := str(GameState.get_cat(cat_id).get("char", ""))
	var t := CatSprite.face_texture(char_id)
	if t != null:
		ci.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id))


## 받기 — 서버가 한 번만 내준다. 받은 게 있으면 받은 보상 판을 띄운다.
func _claim(ids: Array) -> void:
	if _claiming or ids.is_empty():
		return
	Sfx.play("click")
	_claiming = true
	_rebuild()
	var res: Variant = await MailBox.claim(ids)
	_claiming = false
	if not is_inside_tree():
		return
	if res == null:
		MailBox.state = "ok"  # 목록은 그대로 두고 안내만
		_rebuild()
		_empty.visible = true
		_empty.text = tr("MAIL_CLAIM_FAIL")
		return
	_rebuild()
	show_got(res)
	claimed.emit(res)


## 받은 보상 판 — 같은 종류는 합쳐 보인다.
## 받은 보상 판 가운데 (캔버스 좌표) — 위 바로 날아갈 코인의 출발점.
func got_center() -> Vector2:
	return _got.get_global_transform_with_canvas() * (_got.size / 2.0)


func show_got(results: Array) -> void:
	var sum := {}
	var order: Array = []
	for r: Dictionary in results:
		for it: Dictionary in r.get("items", []):
			var key := str(it.get("kind", "")) + ":" + str(it.get("id", ""))
			if not sum.has(key):
				sum[key] = it.duplicate()
				sum[key]["n"] = 0
				order.append(key)
			sum[key]["n"] = int(sum[key]["n"]) + int(it.get("n", 0))
	_got_items = []
	for k: String in order:
		_got_items.append(sum[k])
	if _got_items.is_empty():
		return  # 글만 있는 우편 — 판 없이 목록에서 빠지기만
	Sfx.play("record")
	_got.visible = true
	_got.queue_redraw()


func _draw_got() -> void:
	var w := _got.size.x
	var h := _got.size.y
	# 12-25 5차 78: 크림 카드 안 큰 흰 판이 비어 보였다 — 뒤 목록은 숨기고(_scroll) 판은 칠하지 않는다, 내용은 세로 가운데
	var cols := 3
	var cw := 250.0
	var ch := 96.0
	var gap := 20.0
	var rows := ceili(_got_items.size() / float(cols))
	var grid_h := rows * ch + (rows - 1) * gap
	var top := maxf(200.0, h / 2.0 - (grid_h - 98.0) / 2.0)  # 반짝이(top-198)~'눌러서 닫기'(top+grid_h+100) 가 가운데
	UiKit.art_icon(_got, "art_sparkle.png", Vector2(w / 2.0, top - 150.0), 96.0)
	UiKit.text(_got, tr("MAIL_GOT"), Vector2(w / 2.0, top - 50.0), 40, UiKit.BROWN, true, 1)
	for i in _got_items.size():
		var row := i / cols
		var n_in := mini(cols, _got_items.size() - row * cols)
		var x0 := (w - (n_in * cw + (n_in - 1) * gap)) / 2.0
		var r := Rect2(x0 + (i % cols) * (cw + gap), top + row * (ch + gap), cw, ch)
		UiKit.round_rect_outline(_got, r, Color("fff8d6"), 20, 3, UiKit.GOLD_DEEP)
		_draw_cell(_got, r.grow(-6.0), _got_items[i], 28)
	UiKit.text(_got, tr("MAIL_TAP_CLOSE"), Vector2(w / 2.0, top + grid_h + 90.0), 22, UiKit.MUTED, true, 1)
