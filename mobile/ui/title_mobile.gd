extends "res://core/scripts/title.gd"
## 모바일 타이틀 — core 타이틀을 상속, 세로 화면(1080×1920) 레이아웃.
## 세로 화면은 **로비**다 (docs/systems/lobby.md, 2026-12-03): 위 고정 바(프로필 · 재화 · 설정 톱니) +
## 아래 탭 바(상점 · 캐릭터 · 플레이 · 뽑기) + 가운데 네 페이지를 좌우로 넘긴다.
## 가로(태블릿 웹)는 예전 core 메뉴 그대로.


const BootScript := preload("res://core/scripts/boot.gd")
## 업적 화면은 모바일에만 있다 — 스팀은 오버레이가 그 일을 한다.
const ACHV_PANEL := preload("res://mobile/ui/achievements_panel.gd")
const SHOP_PAGE := preload("res://mobile/ui/shop_page.gd")
const LOBBY_PAGER := preload("res://mobile/ui/lobby_pager.gd")
const LOBBY_TABS := preload("res://mobile/ui/lobby_tabs.gd")

var _achv: Control
var _shop: Control  # 상점 (로비 첫 탭 · 재화 [+])

# --- 로비 -------------------------------------------------------------------------
const TAB_SHOP := 0
const TAB_CHARS := 1
const TAB_PLAY := 2  # 처음 · 판을 마치고 돌아올 때 늘 여기
const TAB_GACHA := 3
const TAB_KINDS: Array[String] = ["shop", "chars", "play", "gacha"]
const TOP_H := 176.0  # 위 고정 바 높이 (안전 여백 아래) — Lv 카드(40~158) + 18
const LOBBY_DROP := 2.0  # 페이지 본문이 위 바 바로 아래(PAGE_HEAD_H + 이 값)에서 시작
const BAR_BLUE := Color("2f86bd")
const BAR_BLUE_DEEP := Color("256f9f")
const PLAY_H := 140.0
const REC_H := 120.0  # 최고 기록 카드
const REC_GAP := 30.0  # 플레이 ↔ 기록 카드
const PLAY_BOTTOM := 36.0  # 기록 카드 ↔ 탭 바
const PILL_GAP := 24.0  # 위 바 ↔ 업적 알약
const GEAR_SIZE := 96.0
const HUD_MARGIN_R := 24.0  # user_hud 와 같은 오른쪽 여백

var _lobby := false  # 세로 화면 = 로비
var _pager: Control  # LobbyPager
var _tabs: Control  # LobbyTabs
var _topbar: Control
var _records: Control
var _quit_pop: Control
var _gear_btn: Button
var _achv_btn: Button
var _core_drop := false  # 모드 선택 페이지는 예전 헤더 자리를 그대로 쓴다
var _tab_at := -1.0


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
	if _lobby:
		_build_lobby()
	else:
		$UI.add_child(_shop)
	# 터치 전용 화면에는 키보드 번호가 의미 없다 — "1. " 접두사 제거.
	for b: Button in [classic_btn, endless_btn]:
		var dot := b.text.find(".")
		if dot > 0:
			b.text = b.text.substr(dot + 1).strip_edges()
	_restore()


func _exit_tree() -> void:
	if _lobby:
		get_tree().set_quit_on_go_back(true)


# --- 화면 크기 변경 (폴드 펼침 · 웹 창 · 회전) ------------------------------------
## 타이틀 화면들은 열 때 뷰포트 크기로 한 번 짓는다. 크기가 바뀌면 씬을 새로 열고
## 보던 탭·페이지로 돌아온다. 팝업·입력·뽑기 연출 중에는 끝날 때까지 미룬다.

const RESIZE_HOLD := 0.35  # 크기가 멈춘 뒤 이만큼 기다린다
static var _resume := {}
var _resize_wait := 0.0


func _process(delta: float) -> void:
	super(delta)
	if _lobby:
		_tick_lobby()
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
	elif _achv.visible:
		page = "achv"
	elif _modes.visible:
		page = "modes"
	elif not _lobby:
		if _shop.visible:
			page = "shop"
		elif _gacha.visible:
			page = "gacha"
		elif _chars.visible:
			page = "chars"
	_resume = {"page": page, "seat": _pick_seat, "cat": _char_view, "gacha": _gacha_tab,
			"tab": _pager.page if _pager != null else TAB_PLAY}
	get_tree().reload_current_scene()


## 지금 씬을 새로 열면 안 되는 순간인가 (팝업 · 글 입력 · 뽑기 연출 · 리플레이).
func _busy() -> bool:
	for o: Control in _overlays:
		if is_instance_valid(o) and o.visible:
			return true
	return _pull_anim or (_gacha_show != null and _gacha_show.visible) \
			or (_replay_viewer != null and _replay_viewer.visible) \
			or (_dev != null and _dev.visible) \
			or (_pager != null and _pager.moving()) \
			or get_viewport().gui_get_focus_owner() is LineEdit


func _restore() -> void:
	var r := _resume
	_resume = {}
	if r.is_empty() or str(r.page) == "splash":
		return
	_set_splash(false)
	if _lobby:
		_lobby_goto(int(r.get("tab", TAB_PLAY)), false)
		_set_gacha_tab(int(r.gacha))
		if GameState.is_unlocked(str(r.cat)):
			_char_view = str(r.cat)
			_refresh_char_page()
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


## 모바일 메뉴에만 `업적` 카드를 하나 더 붙인다 (core의 훅). 세로는 로비라 이 목록은
## 가로(태블릿 웹) 메뉴만 쓴다.
func extra_menu_cards() -> Array:
	# 상점 = 광고 보기·VIP·캔 (캡슐 뽑기와 다른 곳, docs/systems/shop.md)
	return [[tr("MENU_BTN_STORE"), UiKit.CYAN_DEEP, func() -> void: _shop.open()],
			[tr("MENU_ACHV"), UiKit.CYAN_DEEP, func() -> void: _open_achv()]]


## 재화 [+] — 상점. 골드 쪽이면 골드 교환 절까지 내려서 연다. 로비에서는 상점 탭으로 간다.
func _on_plus(kind: String) -> void:
	var tab: int = _shop.TAB_GOLD if kind == "gold" else _shop.TAB_CANS
	if _lobby:
		if _covering_page():
			return
		_lobby_goto(TAB_SHOP)
	_shop.open(tab)


func extra_page_open() -> bool:
	return not _lobby and _shop != null and _shop.visible


func _open_achv() -> void:
	$UI.move_child(_achv, -1)  # 메뉴 위로
	_achv.open()


func _portrait() -> bool:
	return vh > vw


# --- 로비 자리 ----------------------------------------------------------------------


## 위 고정 바가 끝나는 y (페이지 본문은 이 아래).
func _lobby_top() -> float:
	return sa.x + TOP_H


## 아래 탭 바가 시작하는 y.
func _lobby_bottom() -> float:
	return vh - sa.y - LOBBY_TABS.BAR_H


func _page_drop() -> float:
	if _lobby and not _core_drop:
		return sa.x + LOBBY_DROP
	return super()


func _build_mode_select() -> void:
	_core_drop = true
	super()
	_core_drop = false


## 캐릭터 본문 — 탭 바 위에서 끝난다.
func _char_body_rect() -> Rect2:
	var r := super()
	if _lobby:
		r.size.y -= LOBBY_TABS.BAR_H
	return r


## 뽑기 페이지 — 탭 바 위까지만 쓰고, 화면 이름(탭 이름이 대신한다)은 뺀다.
func _build_gacha() -> void:
	if not _lobby:
		super()
		return
	sa.y += LOBBY_TABS.BAR_H
	super()
	sa.y -= LOBBY_TABS.BAR_H
	for c in _gacha.get_children():
		if c is Label and (c as Label).text == tr("GACHA_TITLE"):
			(c as Label).visible = false


func _build_toast() -> void:
	super()
	if _lobby:
		_toast.position.y -= LOBBY_TABS.BAR_H


## 플레이 버튼 자리 — 탭 바 위에 [플레이] → 최고 기록 카드 순서로 쌓는다.
func _play_rect() -> Rect2:
	if not _portrait():
		return super()
	var w := minf(vw - 120.0, 820.0)
	var y := _lobby_bottom() - PLAY_BOTTOM - REC_H - REC_GAP - UiKit.BEVEL - PLAY_H
	return Rect2((vw - w) / 2.0, y, w, PLAY_H)


## 무대 냥이 — 업적 알약과 플레이 버튼 사이를 채우고, 앞발은 플레이 버튼 윗변에.
func _compute_layout() -> void:
	_lobby = vh > vw
	super()
	if not _lobby:
		return
	var top := _hud_bottom()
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


## 플레이 페이지 위 줄(업적 알약)이 끝나는 y.
func _hud_bottom() -> float:
	return _lobby_top() + PILL_GAP + 72.0 + 12.0


## "눌러서 바꾸기" 말풍선 자리 (통통 튀기 전).
func _hint_rect() -> Rect2:
	var tw := UiKit.text_width(tr("MENU_TAP_CHANGE"), 30, true)
	var pw := 22.0 + 34.0 + 10.0 + tw + 24.0
	var ph := 62.0
	var x := clampf(_cat_anchor.x + _cat_size * 0.18, 20.0, vw - 20.0 - pw)
	var y := maxf(_cat_anchor.y - _cat_size * 0.62 - ph, _hud_bottom())
	return Rect2(x, y, pw, ph)


# --- 플레이 페이지 (무대 냥이 · 플레이 · 최고 기록) ---------------------------------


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
	_records = Control.new()
	_records.name = "BestRecords"
	_records.position = Vector2(pr.position.x, pr.end.y + UiKit.BEVEL + REC_GAP)
	_records.size = Vector2(pr.size.x, REC_H)
	_records.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_records.draw.connect(_draw_records)
	$UI.add_child(_records)
	_menu_nodes.append(_records)
	_build_corner_buttons()


## 최고 기록 카드 — 스테이지 모드 점수 | 무한의 계단 층.
func _draw_records() -> void:
	var ci := _records
	var w := ci.size.x
	var h := ci.size.y
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h - 6.0), Color(UiKit.INK, 0.18), 26)
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, h - 6.0), Color(1, 1, 1, 0.92), 26)
	ci.draw_rect(Rect2(w / 2.0 - 1.0, 22.0, 2.0, h - 50.0), UiKit.PANEL_LINE)
	var cols := [
		["MODE_CLASSIC", GameState.classic_best, "HUD_POINTS", "medal1.png"],
		["MODE_ENDLESS", GameState.best_height, "HUD_FLOOR", "medal2.png"],
	]
	for i in cols.size():
		var c: Array = cols[i]
		var cx := w * (0.25 + 0.5 * i)
		var v := int(c[1])
		var val := tr(str(c[2])).format({"n": v}) if v > 0 else "-"
		UiKit.text(ci, tr(str(c[0])), Vector2(cx, 44.0), 26, UiKit.MUTED, true, 1, w / 2.0 - 40.0)
		UiKit.text(ci, val, Vector2(cx, 94.0), 42, UiKit.TEXT, true, 1, w / 2.0 - 40.0)


## 위 바 오른쪽 설정 톱니 + 플레이 페이지 왼쪽 위 업적 알약.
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
	_achv_btn.position = Vector2(52.0, _lobby_top() + PILL_GAP)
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


# --- 로비 짓기 ----------------------------------------------------------------------


## core가 지은 페이지들을 로비 슬롯에 옮겨 담는다. 로비·바는 캐릭터 페이지가 있던 층에
## 끼워 넣어 설정·모드 선택·팝업·토스트가 그 위에 뜨게 한다.
func _build_lobby() -> void:
	get_tree().set_quit_on_go_back(false)  # 안드로이드 뒤로가기는 로비가 받는다
	var at := _chars.get_index()
	_pager = LOBBY_PAGER.new()
	_pager.name = "Lobby"
	$UI.add_child(_pager)
	$UI.move_child(_pager, at)
	_pager.setup(TAB_KINDS.size(), Vector2(vw, vh), TAB_PLAY)
	_pager.swipe_rect = Rect2(0.0, _lobby_top(), vw, _lobby_bottom() - _lobby_top())
	_pager.blocked = _covering_page
	_pager.page_changed.connect(_on_lobby_page)
	# 0 상점
	_shop.lobby_top = _lobby_top() + 14.0
	_shop.lobby_bottom = _lobby_bottom()
	_pager.slots[TAB_SHOP].add_child(_shop)
	_shop.open()
	# 1 캐릭터 — 늘 펼쳐 둔 채로, 타일을 누르면 바로 데리고 나갈 냥이가 된다.
	_reparent(_chars, _pager.slots[TAB_CHARS])
	(_chars.get_meta("back") as Control).visible = false
	_pick_seat = true
	_char_view = _first_unlocked(GameState.selected_cat)
	_refresh_char_page()
	_chars.visible = true
	# 2 플레이
	var play: Control = _pager.slots[TAB_PLAY]
	var bg := Control.new()
	bg.name = "Backdrop"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(func() -> void: UiKit.paint_backdrop(bg, Vector2(vw, vh), 0, true))
	play.add_child(bg)
	_flow_bgs.append(bg)
	for n: Control in [_stage_cat, _seat_btn, _play_btn, _records, _achv_btn]:
		_reparent(n, play)
	if _dev != null:  # [개발용] DEV 버튼 — 플레이 페이지 오른쪽 위
		for n: Control in _menu_nodes:
			if n is Button and (n as Button).text == "DEV":
				_reparent(n, play)
				n.position = Vector2(vw - 24.0 - n.size.x, _lobby_top() + PILL_GAP + 14.0)
	# 3 뽑기
	_reparent(_gacha, _pager.slots[TAB_GACHA])
	(_gacha.get_meta("back") as Control).visible = false
	_refresh_gacha()
	_gacha.visible = true
	# 위 고정 바 (HUD 카드 · 재화는 user_hud 층이 그 위에 그린다) + 톱니
	_topbar = Control.new()
	_topbar.name = "TopBar"
	_topbar.size = Vector2(vw, _lobby_top())
	_topbar.mouse_filter = Control.MOUSE_FILTER_STOP
	_topbar.draw.connect(_draw_topbar)
	$UI.add_child(_topbar)
	$UI.move_child(_topbar, _pager.get_index() + 1)
	_reparent(_gear_btn, _topbar)
	# 아래 탭 바
	_tabs = LOBBY_TABS.new()
	_tabs.name = "TabBar"
	_tabs.kinds = TAB_KINDS
	_tabs.labels.assign([tr("MENU_BTN_STORE"), tr("LOBBY_TAB_CHARS"), tr("MENU_PLAY"),
			tr("LOBBY_TAB_GACHA")])
	_tabs.badge = tab_badge
	_tabs.draw_icon = _draw_tab_icon
	_tabs.bottom_inset = sa.y
	_tabs.at = TAB_PLAY
	$UI.add_child(_tabs)
	$UI.move_child(_tabs, _topbar.get_index() + 1)
	_tabs.position = Vector2(0.0, _lobby_bottom())
	_tabs.size = Vector2(vw, LOBBY_TABS.BAR_H + sa.y)
	_tabs.tab_pressed.connect(func(i: int) -> void: _lobby_goto(i))
	Bm.changed.connect(_tabs.queue_redraw)
	for n: Control in [_pager, _topbar, _tabs]:
		n.visible = not _splash
		_menu_nodes.append(n)
	_build_quit_pop()
	$DragScroll.yield_horizontal = true


func _draw_topbar() -> void:
	var w := _topbar.size.x
	var h := _topbar.size.y
	_topbar.draw_rect(Rect2(0.0, 0.0, w, h), BAR_BLUE)
	_topbar.draw_rect(Rect2(0.0, h - 16.0, w, 16.0), BAR_BLUE_DEEP)
	_topbar.draw_rect(Rect2(0.0, h - 5.0, w, 5.0), UiKit.INK)


## 탭 i 로 (animate = 미끄러져). 위를 덮은 페이지가 있으면 그것부터 닫혀 있어야 한다.
func _lobby_goto(i: int, animate := true) -> void:
	if _pager == null:
		return
	if _splash:
		_set_splash(false)
	_pager.goto(i, animate)


## 탭에 들어설 때 그 페이지를 새로 그린다 (넘기기를 시작하는 순간 — 미끄러지는 동안 이미 맞다).
func _on_lobby_page(i: int) -> void:
	match i:
		TAB_SHOP:
			_shop.open()
		TAB_CHARS:
			_char_view = _first_unlocked(GameState.selected_cat)
			_refresh_char_page()
		TAB_PLAY:
			_refresh_seats()
			_records.queue_redraw()
		TAB_GACHA:
			_refresh_gacha()
	_tabs.queue_redraw()


## 로비 위를 다른 화면이 덮고 있나 — 그동안 넘기기·탭 바를 멈춘다.
func _covering_page() -> bool:
	if _splash or _settings_open() or (_achv != null and _achv.visible) \
			or (_modes != null and _modes.visible) or (_dev != null and _dev.visible) \
			or (_replay_viewer != null and _replay_viewer.visible):
		return true
	for o: Control in _overlays:
		if is_instance_valid(o) and o.visible:
			return true
	return false


## 매 프레임 — 위·아래 바는 전체 화면 페이지(설정·업적·모드 선택)가 덮으면 숨기고,
## 탭 강조는 페이지 띠 위치를 따라간다.
func _tick_lobby() -> void:
	if _pager == null:
		return
	var full := _splash or _settings_open() or _achv.visible or _modes.visible
	_pager.visible = not full or (_modes.visible and not _splash)
	_topbar.visible = not full
	_tabs.visible = not full
	var at: float = _pager.position_pages()
	if absf(at - _tab_at) > 0.001:
		_tab_at = at
		_tabs.at = at
		_tabs.queue_redraw()


## 오프스크린 슬롯은 숨어 있으니 보이는 배경만 다시 그린다 (core) — 플레이 페이지의
## 무대 냥이는 배경이 덮어도 따로 다시 그린다.
func _tick_flow() -> void:
	super()
	if _lobby and is_instance_valid(_stage_cat) and _stage_cat.is_visible_in_tree():
		_stage_cat.queue_redraw()


func _sync_hud() -> void:
	super()
	if not _lobby or _user_hud == null or not _user_hud.visible:
		return
	if _user_hud.header != "lv_only":
		_user_hud.header = "page" if _achv != null and _achv.visible else "menu"


# --- 페이지 열기·닫기 (core 흐름을 탭 이동으로) --------------------------------------


func _open_chars(seat := false) -> void:
	if not _lobby:
		super(seat)
		return
	super(true)
	_lobby_goto(TAB_CHARS)


func _close_chars() -> void:
	if not _lobby:
		super()
		return
	_pick_seat = true  # 로비의 캐릭터 탭은 닫히지 않는다
	_refresh_seats()


func _open_gacha() -> void:
	if not _lobby:
		super()
		return
	_refresh_gacha()
	_lobby_goto(TAB_GACHA)


func _close_gacha() -> void:
	super()
	if _lobby:
		_gacha.visible = true  # 탭은 남는다 — 팝업·연출만 닫힌다


# --- 뒤로가기 (Esc · 안드로이드 뒤로) --------------------------------------------------


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _lobby and is_inside_tree():
		_on_back()


## 안드로이드 뒤로: 팝업·덮은 페이지가 있으면 Esc 와 같게 닫고, 아니면 로비 규칙.
func _on_back() -> void:
	if _splash or _covering_page():
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = true
		Input.parse_input_event(e)
		var up := e.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
		return
	_lobby_back()


## 플레이 탭이 아니면 플레이 탭으로, 플레이 탭이면 종료 확인 (웹은 끌 앱이 없어 그대로).
func _lobby_back() -> void:
	if _pager.page != TAB_PLAY:
		_lobby_goto(TAB_PLAY)
	elif not OS.has_feature("web"):
		_raise(_quit_pop)
		_quit_pop.visible = true


func _build_quit_pop() -> void:
	_quit_pop = _make_overlay(tr("LOBBY_QUIT_ASK"), func() -> void: _quit_pop.visible = false,
			Vector2(860.0, 380.0))
	_quit_pop.name = "QuitAsk"
	var body: Control = _quit_pop.get_meta("body")
	var bw := (body.size.x - 30.0) / 2.0
	var no := Button.new()
	no.text = tr("UI_CANCEL")
	no.position = Vector2(0.0, body.size.y - 110.0)
	no.size = Vector2(bw, 100.0)
	UiKit.btn_normal(no, 36)
	no.pressed.connect(func() -> void:
		Sfx.play("click")
		_quit_pop.visible = false)
	body.add_child(no)
	var yes := Button.new()
	yes.text = tr("MENU_QUIT")
	yes.position = Vector2(bw + 30.0, body.size.y - 110.0)
	yes.size = Vector2(bw, 100.0)
	UiKit.btn_danger(yes, 36)
	yes.pressed.connect(func() -> void: get_tree().quit())
	body.add_child(yes)


func _unhandled_input(event: InputEvent) -> void:
	if not _lobby or _splash:
		super(event)
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE
	# core가 뽑기 탭보다 먼저 보는 것들은 core에 맡긴다.
	for n: Control in [_dev, _settings, _nick_pop, _gacha_show, _unlock_pop, _gacha_result,
			_gacha_can_ui, _gacha_pick_ui]:
		if n != null and n.visible:
			super(event)
			return
	if _replay_viewer != null and _replay_viewer.visible:
		if esc:
			_replay_viewer.playing_back = false
			_replay_viewer.visible = false
		return
	if _achv.visible:
		if esc:
			_achv.close()
		return
	for n: Control in [_quit_pop, _keycap_dex, _ranks, _feature_ask, _modes]:
		if n != null and n.visible:
			if esc:
				n.visible = false
			return
	for o: Control in _overlays:  # 충전·확률 팝업은 스스로 닫힌다
		if is_instance_valid(o) and o.visible:
			return
	if esc:
		get_viewport().set_input_as_handled()
		_lobby_back()


# --- 탭 그림 · 알림 점 --------------------------------------------------------------


## 알림 점 — 뽑기: 오늘 무료 뽑기가 남았다 / 상점: 오늘 무료 캔을 아직 안 받았다.
func tab_badge(kind: String) -> bool:
	match kind:
		"gacha":
			return Bm.offered(Bm.FREE_GACHA) \
					and GameState.gacha_capacity(GameState.GACHA_RANDOM) > 0
		"shop":
			return Bm.offered(Bm.DAILY_CAN)
	return false


func _draw_tab_icon(ci: CanvasItem, kind: String, r: Rect2) -> void:
	match kind:
		"shop":
			_draw_shop_art(ci, r)
		"gacha":
			_draw_gacha_art(ci, r)
		"chars":
			var face := r.grow(-r.size.x * 0.06)
			if not _paint_face(ci, face, GameState.selected_cat):
				Player.paint_cat(ci, r.get_center(), r.size.x * 0.8, 0.0, true, false,
						GameState.cat_skin(GameState.selected_cat))
		"play":
			var c := r.get_center()
			var rad := r.size.x * 0.4
			ci.draw_circle(c + Vector2(0.0, 6.0), rad + 4.0, UiKit.INK)
			ci.draw_circle(c, rad + 4.0, UiKit.INK)
			ci.draw_circle(c, rad, UiKit.GREEN)
			ci.draw_circle(c + Vector2(0.0, -rad * 0.35), rad * 0.55, Color(1, 1, 1, 0.25))
			var t := rad * 0.5
			var tri := PackedVector2Array([c + Vector2(-t * 0.7, -t), c + Vector2(t * 1.1, 0.0),
					c + Vector2(-t * 0.7, t)])
			ci.draw_colored_polygon(tri, UiKit.WHITE)
			ci.draw_polyline(tri + PackedVector2Array([tri[0]]), UiKit.INK, 4.0, true)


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


# --- 무대 냥이 = 캐릭터 탭으로 -------------------------------------------------------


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
	if _tabs != null:
		_tabs.queue_redraw()  # 캐릭터 탭 그림 = 지금 데리고 나갈 냥이


func _redraw_stage() -> void:
	if is_instance_valid(_stage_cat):
		_stage_cat.queue_redraw()
	queue_redraw()


## 무대 냥이 + "눌러서 바꾸기" 말풍선. 누르는 동안 냥이가 살짝 눌린다.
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
