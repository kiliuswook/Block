extends "res://core/scripts/title.gd"
## 모바일 타이틀 — core 타이틀을 상속, 세로 화면(1080×1920) 레이아웃.
## 로고·메뉴·오버레이 배치는 core가 화면 비율로 알아서 계산한다.


const BootScript := preload("res://core/scripts/boot.gd")
## 업적 화면은 모바일에만 있다 — 스팀은 오버레이가 그 일을 한다.
const ACHV_PANEL := preload("res://mobile/ui/achievements_panel.gd")
const SHOP_PAGE := preload("res://mobile/ui/shop_page.gd")

var _achv: Control
var _shop: Control  # 상점 (재화 [+])

# --- 세로 메인 메뉴 (2026-12-03 원더: 버튼 UX 개선) ----------------------------------
# 가운데는 플레이 + 그림 카드 둘(캡슐 뽑기 · 상점)만. 캐릭터 변경은 무대 냥이를 누르고,
# 설정은 오른쪽 위 톱니, 업적은 프로필 카드 아래 트로피 알약. 랭킹 버튼은 뺐다.
const MENU_CARD_H := 280.0  # 그림 카드 얼굴 높이 (+ 두께 10)
const MENU_CARD_GAP := 28.0
const MENU_PLAY_H := 140.0
const MENU_GROUP_GAP := 34.0  # 플레이 ↔ 카드 줄
const MENU_BOTTOM := 110.0  # 카드 줄 아래 여백 (홈 인디케이터 위)
const GEAR_SIZE := 96.0
const HUD_MARGIN_R := 24.0  # user_hud 와 같은 오른쪽 여백
var _gear_btn: Button
var _achv_btn: Button
var _menu_cards: Array[Button] = []


func _ready() -> void:
	# F6로 이 씬을 직접 실행해도 세로 창이 되도록 (boot을 거치면 이미 세로 상태)
	if not OS.has_feature("mobile") \
			and get_window().content_scale_size.x > get_window().content_scale_size.y:
		BootScript.apply_mobile_dev_window(get_window())
	max_tiles_per_row = 5  # 캐릭터 타일을 5+4 두 줄로
	main_scene = "res://mobile/ui/main_mobile.tscn"
	super()
	BootScript.dev_platform = "mobile"  # 타이틀 복귀 시에도 모바일 유지
	get_viewport().size_changed.connect(func() -> void: _resize_wait = RESIZE_HOLD)
	_achv = ACHV_PANEL.new()
	$UI.add_child(_achv)
	_shop = SHOP_PAGE.new()
	$UI.add_child(_shop)
	# 터치 전용 화면에는 키보드 번호가 의미 없다 — "1. " 접두사 제거.
	for b: Button in [classic_btn, endless_btn]:
		var dot := b.text.find(".")
		if dot > 0:
			b.text = b.text.substr(dot + 1).strip_edges()
	_restore()


# --- 화면 크기 변경 (폴드 펼침 · 웹 창 · 회전) ------------------------------------
## 타이틀 화면들은 열 때 뷰포트 크기로 한 번 짓는다. 크기가 바뀌면 씬을 새로 열고
## 보던 페이지로 돌아온다. 팝업·입력·뽑기 연출 중에는 끝날 때까지 미룬다.

const RESIZE_HOLD := 0.35  # 크기가 멈춘 뒤 이만큼 기다린다
static var _resume := {}
var _resize_wait := 0.0


func _process(delta: float) -> void:
	super(delta)
	if _resize_wait <= 0.0:
		return
	_resize_wait -= delta
	if _resize_wait > 0.0:
		return
	var vp := get_viewport_rect().size
	if absf(vp.x - vw) < 8.0 and absf(vp.y - vh) < 8.0:
		return
	if _busy() or get_tree().current_scene != self:
		_resize_wait = 0.5
		return
	var page := "menu"
	if _splash:
		page = "splash"
	elif _settings.visible:
		page = "settings"
	elif _shop.visible:
		page = "shop"
	elif _achv.visible:
		page = "achv"
	elif _gacha.visible:
		page = "gacha"
	elif _chars.visible:
		page = "chars"
	elif _modes.visible:
		page = "modes"
	_resume = {"page": page, "seat": _pick_seat, "cat": _char_view, "gacha": _gacha_tab}
	get_tree().reload_current_scene()


## 지금 씬을 새로 열면 안 되는 순간인가 (팝업 · 글 입력 · 뽑기 연출 · 리플레이).
func _busy() -> bool:
	for o: Control in _overlays:
		if is_instance_valid(o) and o.visible:
			return true
	return _pull_anim or (_gacha_show != null and _gacha_show.visible) \
			or (_replay_viewer != null and _replay_viewer.visible) \
			or (_dev != null and _dev.visible) \
			or get_viewport().gui_get_focus_owner() is LineEdit


func _restore() -> void:
	var r := _resume
	_resume = {}
	if r.is_empty() or str(r.page) == "splash":
		return
	_set_splash(false)
	match str(r.page):
		"settings":
			_settings.open()
		"achv":
			_open_achv()
		"shop":
			_shop.open()
		"gacha":
			_open_gacha()
			_set_gacha_tab(int(r.gacha))
		"chars":
			_open_chars(bool(r.seat))
			_char_view = str(r.cat)
			_refresh_char_page()
		"modes":
			_open_modes()


## 모바일 메뉴에만 `업적` 카드를 하나 더 붙인다 (core의 훅). 세로 메뉴는 _build_menu()가
## 따로 짓고(그림 카드), 이 목록은 가로(태블릿 웹) 메뉴만 쓴다.
func extra_menu_cards() -> Array:
	# 상점 = 광고 보기·VIP·캔 (캡슐 뽑기와 다른 곳, docs/systems/shop.md)
	return [[tr("MENU_BTN_STORE"), UiKit.CYAN_DEEP, func() -> void: _shop.open()],
			[tr("MENU_ACHV"), UiKit.CYAN_DEEP, func() -> void: _open_achv()]]


## 재화 [+] — 상점. 골드 쪽이면 골드 교환 절까지 내려서 연다. 뽑기·캐릭터 화면 위에도 열리고
## 뒤로가기는 보던 화면으로 돌아간다.
func _on_plus(kind: String) -> void:
	_shop.open(_shop.TAB_GOLD if kind == "gold" else _shop.TAB_CANS)


func extra_page_open() -> bool:
	return _shop != null and _shop.visible


func _open_achv() -> void:
	$UI.move_child(_achv, -1)  # 메뉴 위로
	_achv.open()


# --- 세로 메인 메뉴 ----------------------------------------------------------------


func _portrait() -> bool:
	return vh > vw


## 플레이 버튼 자리 — 아래쪽 엄지 자리에 플레이 + 카드 줄을 묶는다.
func _play_rect() -> Rect2:
	if not _portrait():
		return super()
	var w := minf(vw - 120.0, 820.0)
	var group := MENU_PLAY_H + MENU_GROUP_GAP + MENU_CARD_H + UiKit.BEVEL
	var y := maxf(vh * 0.5, vh - sa.y - MENU_BOTTOM - group)
	return Rect2((vw - w) / 2.0, y, w, MENU_PLAY_H)


## 무대 냥이 — 메뉴가 가벼워진 만큼 조금 더 크게, 앞발은 그대로 플레이 버튼 윗변에.
func _compute_layout() -> void:
	super()
	if not _portrait():
		return
	var top := sa.x + 200.0
	var bottom := _play_rect().position.y
	_cat_size = minf(minf(vw * 0.56, 640.0), (bottom - top) * 0.6)
	_cat_anchor = Vector2(vw / 2.0, bottom - _cat_size * 0.52)
	_stage = Rect2(0.0, top, vw, bottom - top)


## 무대 냥이를 누르는 자리 — 냥이보다 넉넉하게, 플레이 버튼과는 겹치지 않게.
func _cat_hit_rect() -> Rect2:
	var half := _cat_size * 0.7
	var top := maxf(_cat_anchor.y - _cat_size * 0.85, _hud_bottom())
	var bottom := _play_rect().position.y - 6.0
	var r := Rect2(_cat_anchor.x - half, top, half * 2.0, bottom - top)
	return r.merge(_hint_rect()).intersection(Rect2(0.0, _hud_bottom(), vw, bottom - _hud_bottom()))


## 위 줄(프로필 카드 · 업적 알약 · 재화 · 톱니)이 끝나는 y.
func _hud_bottom() -> float:
	return sa.x + 40.0 + 118.0 + 16.0 + 72.0 + 16.0


## "눌러서 바꾸기" 말풍선 자리 (통통 튀기 전).
func _hint_rect() -> Rect2:
	var tw := UiKit.text_width(tr("MENU_TAP_CHANGE"), 30, true)
	var pw := 22.0 + 34.0 + 10.0 + tw + 24.0
	var ph := 62.0
	var x := clampf(_cat_anchor.x + _cat_size * 0.18, 20.0, vw - 20.0 - pw)
	var y := maxf(_cat_anchor.y - _cat_size * 0.62 - ph, _hud_bottom())
	return Rect2(x, y, pw, ph)


func _build_menu() -> void:
	if not _portrait():
		super()
		return
	var pr := _play_rect()
	_play_btn = Button.new()
	_play_btn.text = tr("MENU_PLAY")
	_play_btn.position = pr.position
	_play_btn.size = pr.size
	UiKit.btn_play(_play_btn, int(pr.size.y * 80.0 / 157.0))
	_play_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_modes())
	$UI.add_child(_play_btn)
	_menu_nodes.append(_play_btn)
	_stage_cat = Control.new()
	_stage_cat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_cat.draw.connect(_draw_seats)
	$UI.add_child(_stage_cat)
	_menu_nodes.append(_stage_cat)
	# 그림 카드 둘 — 플레이 바로 아래 2열.
	var cw := (pr.size.x - MENU_CARD_GAP) / 2.0
	var cy := pr.end.y + UiKit.BEVEL + MENU_GROUP_GAP
	var defs := [
		["gacha", "MENU_BTN_GACHA", func() -> void: _open_gacha()],
		["shop", "MENU_BTN_STORE", func() -> void: _shop.open()],
	]
	_menu_cards.clear()
	for i in defs.size():
		var d: Array = defs[i]
		var b := Button.new()
		b.name = "MenuCard_" + str(d[0])
		b.position = Vector2(pr.position.x + i * (cw + MENU_CARD_GAP), cy)
		b.size = Vector2(cw, MENU_CARD_H)
		b.focus_mode = Control.FOCUS_NONE
		UiKit.style_button(b, UiKit.WHITE, UiKit.BLUE_DEEP, UiKit.TEXT, 40, 28, true, 5, 10)
		b.set_meta("kind", d[0])
		b.set_meta("label", d[1])
		var art := Control.new()
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind: String = d[0]
		art.draw.connect(func() -> void: _draw_menu_card(art, b, kind))
		b.add_child(art)
		b.button_down.connect(art.queue_redraw)
		b.button_up.connect(art.queue_redraw)
		var act: Callable = d[2]
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			act.call())
		$UI.add_child(b)
		_menu_nodes.append(b)
		_menu_cards.append(b)
	_build_corner_buttons()
	Bm.changed.connect(_refresh_menu_badges)


## 오른쪽 위 설정 톱니 + 프로필 카드 아래 업적 알약. 메뉴에만 있다(페이지가 열리면 그 아래에
## 가려지고, 페이지 오른쪽 위에는 뒤로가기가 선다).
func _build_corner_buttons() -> void:
	var top := 40.0 + sa.x  # user_hud 의 Lv 카드 윗변
	_gear_btn = Button.new()
	_gear_btn.name = "SettingsGear"
	_gear_btn.size = Vector2(GEAR_SIZE, GEAR_SIZE)
	_gear_btn.position = Vector2(vw - HUD_MARGIN_R - GEAR_SIZE, top + (118.0 - GEAR_SIZE) / 2.0 - 3.0)
	_gear_btn.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_gear_btn, UiKit.WHITE, UiKit.GRAY_DEEP, UiKit.TEXT, 30, 26, true, 4, 6)
	var gear := Control.new()
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.draw.connect(func() -> void:
		var dy := 4.0 if _gear_btn.is_pressed() else 0.0
		UiKit.draw_tex(gear, "gear.svg", Rect2(18.0, 18.0 + dy, GEAR_SIZE - 36.0, GEAR_SIZE - 36.0)))
	_gear_btn.add_child(gear)
	_gear_btn.button_down.connect(gear.queue_redraw)
	_gear_btn.button_up.connect(gear.queue_redraw)
	_gear_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_settings.open())
	$UI.add_child(_gear_btn)
	_menu_nodes.append(_gear_btn)
	if _user_hud != null:
		_user_hud.reserve_right = GEAR_SIZE + 14.0  # 재화 알약이 톱니 왼쪽에서 끝나게
	_achv_btn = Button.new()
	_achv_btn.name = "AchvPill"
	_achv_btn.size = Vector2(220.0, 72.0)
	_achv_btn.position = Vector2(52.0, top + 118.0 + 16.0)
	_achv_btn.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_achv_btn, UiKit.WHITE, UiKit.BLUE_DEEP, UiKit.TEXT, 30, 36, true, 4, 6)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var dy := 4.0 if _achv_btn.is_pressed() else 0.0
		UiKit.draw_tex(face, "medal1.png", Rect2(14.0, 8.0 + dy, 56.0, 56.0))
		var got := 0
		for d: Dictionary in Achv.DEFS:
			if Achv.has(str(d.id)):
				got += 1
		UiKit.text(face, "%d / %d" % [got, Achv.DEFS.size()], Vector2(80.0, 47.0 + dy), 30,
				UiKit.TEXT, true, 0, _achv_btn.size.x - 94.0))
	_achv_btn.add_child(face)
	_achv_btn.button_down.connect(face.queue_redraw)
	_achv_btn.button_up.connect(face.queue_redraw)
	_achv_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_achv())
	$UI.add_child(_achv_btn)
	_menu_nodes.append(_achv_btn)


## 알림 점 — 캡슐 뽑기: 오늘 무료 뽑기가 남았다 / 상점: 오늘 무료 캔을 아직 안 받았다.
func menu_badge(kind: String) -> bool:
	match kind:
		"gacha":
			return Bm.offered(Bm.FREE_GACHA) \
					and GameState.gacha_capacity(GameState.GACHA_RANDOM) > 0
		"shop":
			return Bm.offered(Bm.DAILY_CAN)
	return false


func _refresh_menu_badges() -> void:
	for b: Button in _menu_cards:
		if is_instance_valid(b):
			(b.get_child(0) as Control).queue_redraw()
	if is_instance_valid(_achv_btn):
		(_achv_btn.get_child(0) as Control).queue_redraw()


## 그림 카드 한 장 — 위는 그림, 아래는 이름. 눌리면 두께만큼 내려앉는다.
func _draw_menu_card(ci: Control, b: Button, kind: String) -> void:
	var w := ci.size.x
	var h := ci.size.y
	var dy := 6.0 if b.is_pressed() else 0.0
	# 그림 판 — 카드마다 옅은 색 (뽑기 = 분홍, 상점 = 크림).
	var panel := Rect2(14.0, 14.0 + dy, w - 28.0, h - 86.0)
	UiKit.round_rect(ci, panel, Color("ffe1ee") if kind == "gacha" else Color("fff0c4"), 18)
	var art := panel.grow(-8.0)
	if kind == "gacha":
		_draw_gacha_art(ci, art)
	else:
		_draw_shop_art(ci, art)
	var label := tr(str(b.get_meta("label")))
	UiKit.text(ci, label, Vector2(w / 2.0, h - 22.0 + dy), 40, UiKit.TEXT, true, 1, w - 40.0)
	if menu_badge(kind):
		var c := Vector2(w - 14.0, 14.0)
		ci.draw_circle(c, 22.0, UiKit.WHITE)
		ci.draw_circle(c, 17.0, UiKit.RED)


## 뽑기 기계 (기계 + 통 속 캡슐 + 유리 반사광) — 기계 그림 540×862.
func _draw_gacha_art(ci: CanvasItem, r: Rect2) -> void:
	var t := UiKit.tex("machine_random.png")
	if t == null:
		return
	var ts := t.get_size()
	var s := minf(r.size.x / ts.x, r.size.y / ts.y)
	var at := r.position + (r.size - ts * s) / 2.0
	ci.draw_texture_rect(t, Rect2(at, ts * s), false)
	var caps := UiKit.tex("machine_random_caps.png")
	if caps != null:
		var cs := caps.get_size() * (430.0 / caps.get_size().x) * s
		var cc := at + Vector2(270.0, 372.0) * s
		ci.draw_texture_rect(caps, Rect2(cc - cs / 2.0, cs), false)
	var g := UiKit.tex("machine_random_glass.png")
	if g != null:
		ci.draw_texture_rect(g, Rect2(at, ts * s), false)


## 상점 — 선물 상자 뒤, 앞에 캔과 코인.
func _draw_shop_art(ci: CanvasItem, r: Rect2) -> void:
	var c := r.get_center()
	var u := minf(r.size.y, r.size.x * 0.75)
	UiKit.draw_tex(ci, "gift.png", Rect2(c + Vector2(-u * 0.38, -u * 0.52), Vector2(u * 0.76, u * 0.7)))
	UiKit.draw_tex(ci, "can.png", Rect2(c + Vector2(-u * 0.8, -u * 0.04), Vector2(u * 0.64, u * 0.56)))
	UiKit.draw_tex(ci, "coin.png", Rect2(c + Vector2(u * 0.18, u * 0.0), Vector2(u * 0.58, u * 0.52)))


## 캐릭터 변경 = 무대 냥이를 누른다 (세로). 가로 메뉴는 예전 CTA 첫 장 그대로.
func _refresh_seats() -> void:
	if not _portrait():
		super()
		return
	var r := _cat_hit_rect()
	_seat_btn.text = ""
	_seat_btn.name = "SeatCat"
	_seat_btn.position = r.position
	_seat_btn.size = r.size
	_seat_btn.focus_mode = Control.FOCUS_NONE
	_seat_btn.flat = true
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		_seat_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	if not _seat_btn.button_down.is_connected(_redraw_stage):
		_seat_btn.button_down.connect(_redraw_stage)
		_seat_btn.button_up.connect(_redraw_stage)
	_redraw_stage()


func _redraw_stage() -> void:
	if is_instance_valid(_stage_cat):
		_stage_cat.queue_redraw()
	queue_redraw()


## 무대 냥이 + 세로 메뉴에서는 "눌러서 바꾸기" 말풍선. 누르는 동안 냥이가 살짝 눌린다.
func _draw_seats() -> void:
	if not _portrait() or _seat_btn == null:
		super()
		return
	var pressed := _seat_btn.is_pressed()
	var keep_size := _cat_size
	var keep_anchor := _cat_anchor
	if pressed:
		# 앞발 자리(아래)는 그대로 두고 조금 작아진다.
		_cat_size = keep_size * 0.94
		_cat_anchor = keep_anchor + Vector2(0.0, keep_size * 0.52 - _cat_size * 0.52)
	super()
	_cat_size = keep_size
	_cat_anchor = keep_anchor
	_draw_change_hint(_stage_cat, pressed)


func _draw_change_hint(ci: CanvasItem, pressed: bool) -> void:
	var s := tr("MENU_TAP_CHANGE")
	var fs := 30
	var icon := 34.0
	var bob := 0.0 if pressed else sin(Time.get_ticks_msec() / 380.0) * 5.0
	var r := _hint_rect()
	r.position.y += bob
	var x := r.position.x
	var y := r.position.y
	var ph := r.size.y
	# 꼬리 — 냥이 머리 쪽으로.
	var tail := PackedVector2Array([Vector2(x + 26.0, y + ph - 4.0),
			Vector2(x + 54.0, y + ph - 4.0), Vector2(x + 18.0, y + ph + 20.0)])
	ci.draw_colored_polygon(tail, UiKit.INK)
	var inner := PackedVector2Array([Vector2(x + 31.0, y + ph - 6.0),
			Vector2(x + 49.0, y + ph - 6.0), Vector2(x + 25.0, y + ph + 11.0)])
	UiKit.round_rect(ci, r.grow(4.0), UiKit.INK, 34)
	UiKit.round_rect(ci, r, UiKit.WHITE, 30)
	ci.draw_colored_polygon(inner, UiKit.WHITE)
	_draw_swap_icon(ci, Vector2(x + 22.0 + icon / 2.0, y + ph / 2.0), icon / 2.0)
	UiKit.text(ci, s, Vector2(x + 22.0 + icon + 10.0, y + ph / 2.0 + fs * 0.36), fs,
			UiKit.TEXT, true)


## 바꾸기 그림 — 서로 도는 화살표 두 개.
func _draw_swap_icon(ci: CanvasItem, c: Vector2, r: float) -> void:
	var col := UiKit.BLUE_DEEP
	ci.draw_arc(c, r * 0.78, deg_to_rad(200.0), deg_to_rad(340.0), 12, col, 5.0, true)
	ci.draw_arc(c, r * 0.78, deg_to_rad(20.0), deg_to_rad(160.0), 12, col, 5.0, true)
	for a: float in [340.0, 160.0]:
		var p := c + Vector2.from_angle(deg_to_rad(a)) * r * 0.78
		var d := Vector2.from_angle(deg_to_rad(a + 90.0))
		var n := d.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([p + d * 9.0, p - n * 8.0, p + n * 8.0]), col)
