extends "res://core/scripts/title.gd"
## 모바일 타이틀 — core 타이틀을 상속, 세로 화면(1080×1920) 레이아웃.
## 세로 화면은 **로비**다 (docs/systems/lobby.md, 2026-12-03): 위 고정 바(프로필 · 재화 · 설정 톱니) +
## 아래 탭 바(상점 · 캐릭터 · 플레이 · 대전 · 뽑기) + 가운데 다섯 페이지를 좌우로 넘긴다.
## 가로(태블릿 웹)는 예전 core 메뉴 그대로.


const BootScript := preload("res://core/scripts/boot.gd")
## 업적 화면은 모바일에만 있다 — 스팀은 오버레이가 그 일을 한다.
const ACHV_PANEL := preload("res://mobile/ui/achievements_panel.gd")
const WEAPON_PANEL := preload("res://mobile/ui/weapon_panel.gd")  # 냥이 무기 (docs/systems/weapons.md)
const RANK_BOARD := preload("res://mobile/ui/rank_board.gd")
const PROFILE_POPUP := preload("res://mobile/ui/profile_popup.gd")
const SHOP_PAGE := preload("res://mobile/ui/shop_page.gd")
const LOBBY_PAGER := preload("res://mobile/ui/lobby_pager.gd")
const LOBBY_TABS := preload("res://mobile/ui/lobby_tabs.gd")
const LOBBY_RAIL := preload("res://mobile/ui/lobby_rail.gd")

var _achv: Control
var _wpn: Control  # 무기 화면
var _wpn_btn: Button
var _wpn_face: Control
var _rank_board: Control  # 세로 랭킹 팝업 본문 (rank_board.gd)
var _profile: Control  # 프로필 팝업 (profile_popup.gd) — 위 바 프로필 카드 · 랭킹 줄 (docs/systems/profile.md)
var _profile_back := false  # 프로필의 '이름 바꾸기'로 닉네임 창을 열었다 — 닫히면 프로필로 돌아온다
var _shop: Control  # 상점 (로비 첫 탭 · 재화 [+])

# --- 로비 -------------------------------------------------------------------------
const TAB_SHOP := 0
const TAB_CHARS := 1
const TAB_PLAY := 2  # 처음 · 판을 마치고 돌아올 때 늘 여기
const TAB_BATTLE := 3  # 대전 — 트로피·등급 + [대전 시작] (mobile/battle/battle_lobby.gd)
const TAB_GACHA := 4
const TAB_KINDS: Array[String] = ["shop", "chars", "play", "battle", "gacha"]
const BATTLE_LOBBY := preload("res://mobile/battle/battle_lobby.gd")
const BATTLE_INFO := preload("res://mobile/battle/battle_reward_info.gd")
const BATTLE_RANK := preload("res://mobile/battle/battle_rank_view.gd")
const MATCHING := preload("res://mobile/battle/matching_overlay.gd")
const BATTLE_SERVER := preload("res://mobile/battle/battle_server.gd")
const BATTLE_REWARD := preload("res://mobile/battle/battle_reward.gd")
const BATTLE_RULES := preload("res://mobile/battle/battle_rules.gd")
const INTRO_VIDEO := preload("res://mobile/ui/intro_video.gd")
const DevRun := preload("res://platform/dev_run.gd")
const TOP_H := 176.0  # 위 고정 바 높이 (안전 여백 아래) — Lv 카드(40~158) + 18
const LOBBY_DROP := 2.0  # 페이지 본문이 위 바 바로 아래(PAGE_HEAD_H + 이 값)에서 시작
const BAR_BLUE := Color("2f86bd")
const BAR_BLUE_DEEP := Color("256f9f")
const MODE_H := 220.0  # 모드 카드 (스테이지 · 무한의 계단) 얼굴 높이 — 낮은 화면에서는 MODE_H_MIN 까지 준다
const MODE_H_MIN := 180.0
const MODE_GAP := 44.0  # 모드 묶음(카드 + 랭킹 바) 사이 (위아래)
## 랭킹 바 — 모드 카드 바로 아래 따로 선 버튼 (2026-12-06 원더: 카드 안 `랭킹 보기`가 누르기 힘들다).
## 카드와 겹치지 않는 제 자리라 판 시작과 랭킹 열기가 서로 잘못 눌리지 않는다.
const RANK_BAR_H := 100.0
const RANK_BAR_GAP := 14.0  # 카드 두께 아래 ↔ 랭킹 바 윗변
const RANK_BAR_BEVEL := 6
const RANK_BAR_INSET := 18.0  # 카드보다 양옆을 조금 들여 "카드에 딸린 바"로 읽히게
const RANK_REFRESH_SEC := 60.0  # 플레이 탭에 들어설 때 랭킹을 다시 받는 최소 간격
const PLAY_BOTTOM := 36.0  # 모드 버튼 ↔ 탭 바
const MODE_ORANGE := Color("ffa52e")  # 무한의 계단 버튼
const MODE_ORANGE_DEEP := Color("d1740a")
const TILE_RATIO := 1.3  # 캐릭터 카드 세로 / 가로
const PILL_GAP := 24.0  # 위 바 ↔ 업적 알약
const GEAR_SIZE := 96.0
const GEAR_PAD := 12.0  # 블록 스킨 톱니 둘레 여백 (면 안쪽)
const HUD_MARGIN_R := 24.0  # user_hud 와 같은 오른쪽 여백

var _lobby := false  # 세로 화면 = 로비
var _pager: Control  # LobbyPager
var _tabs: Control  # LobbyTabs
var _battle: Control  # 대전 탭 (battle_lobby.gd)
var _matching: Control  # 매칭 대기 화면 — [대전 시작]을 처음 누를 때 짓는다
var _topbar: Control
var _endless_btn: Button  # 무한의 계단 바로 시작 (_play_btn = 스테이지 모드)
var _mode_faces: Array[Control] = []
var _rank_btns: Array[Button] = []  # 모드 카드 아래 랭킹 바 (모드마다 하나)
var _rank_fetch_at := -1000.0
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
	# PC 가로 로비: 아래 탭 바 대신 왼쪽 레일 — UI 층을 레일 폭만큼 민다 (docs/systems/play_pc.md 10절)
	ScreenFit.ui_left = LOBBY_RAIL.W if ScreenFit.landscape else 0.0
	super()
	BootScript.dev_platform = "mobile"  # 타이틀 복귀 시에도 모바일 유지
	# 뽑기 영상은 2026-12-07 원더 지시로 뺐다 — 일반 뽑기도 코드 연출(docs/systems/gacha.md 2.2)
	get_viewport().size_changed.connect(func() -> void: _resize_wait = RESIZE_HOLD)
	_achv = ACHV_PANEL.new()
	$UI.add_child(_achv)
	_wpn = WEAPON_PANEL.new()
	$UI.add_child(_wpn)
	if _wpn_btn != null:  # 알약은 super()(_build_menu)에서 먼저 섰다 — 닫히면 장착 그림을 다시 그린다
		_wpn.closed.connect(func() -> void: _wpn_face.queue_redraw())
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
	# 판을 다시 하려다 하루 횟수가 없어 돌아왔으면 그 모드의 충전 창 (docs/systems/play_limit.md)
	if Bm.out_mode >= 0:
		var om := Bm.out_mode
		Bm.out_mode = -1
		_open_plays_pop.call_deferred(om)
	Bm.changed.connect(func() -> void:
		for f in _mode_faces:
			if is_instance_valid(f):
				f.queue_redraw())
	# 계정: 웹 로그인(리디렉트)에서 돌아왔으면 설정을 다시 열어 결과를 보이고,
	# 서버 기록으로 갈아 끼웠으면 타이틀을 새로 연다. docs/systems/account.md
	Cloud.save_pulled.connect(func() -> void:
		_cloud_reloading = true
		get_tree().reload_current_scene.call_deferred())
	Cloud.account_changed.connect(_open_account_return)
	_open_account_return()


var _cloud_reloading := false  # 서버 기록을 받아 새 타이틀을 여는 중 — 이 타이틀은 손대지 않는다


func _open_account_return() -> void:
	if Cloud.web_returned and _settings != null and not _cloud_reloading:
		Cloud.web_returned = false
		_settings.open()


func _exit_tree() -> void:
	ScreenFit.ui_left = 0.0  # 인게임·다른 화면은 레일 없이 화면 전체
	if _lobby:
		get_tree().set_quit_on_go_back(true)


# --- 화면 크기 변경 (폴드 펼침 · 웹 창 · 회전) ------------------------------------
## 타이틀 화면들은 열 때 뷰포트 크기로 한 번 짓는다. 크기가 바뀌면 씬을 새로 열고
## 보던 탭·페이지로 돌아온다. 팝업·입력·뽑기 연출 중에는 끝날 때까지 미룬다.

const RESIZE_HOLD := 0.35  # 크기가 멈춘 뒤 이만큼 기다린다
static var _resume := {}
var _resize_wait := 0.0
## 스플래시(로고 · Press to play)는 앱을 켜고 처음 타이틀에서만 — 판을 마치고 돌아오면
## 곧바로 로비 플레이 탭 (2026-12-03 원더 "게임이 종료되면 메인 화면으로"). docs/systems/lobby.md
static var _splash_seen := false
## 판을 마치고 돌아올 때 열 로비 탭 (-1 = 플레이 탭). 대전 판의 [로비로]가 정한다.
static var return_tab := -1


func _process(delta: float) -> void:
	super(delta)
	if _lobby:
		_tick_lobby()
	if _resize_wait <= 0.0:
		return
	_resize_wait -= delta
	if _resize_wait > 0.0:
		return
	var vp := ScreenFit.ui_size(self)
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
	elif _wpn.visible:
		page = "wpn"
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


## 앱을 켜고 처음 여는 타이틀이면 인트로 영상 (세로 화면만 — Play PC 가로 로비는 그대로).
## tests/ 캡처·시험 실행은 끈다(`-- --intro` 로 켠다). docs/systems/intro.md
func _intro_on() -> bool:
	return _video_on("--intro")


## 영상 연출을 켜나 — 세로 화면만. tests/ 실행은 `on_flag` 를 줘야 켜지고, `--no-video` 는 늘 끈다.
func _video_on(on_flag: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--no-video" in args or vw >= vh:
		return false
	return on_flag in args or not DevRun.offline()


func _play_intro() -> void:
	var iv: CanvasLayer = INTRO_VIDEO.new()
	add_child(iv)
	iv.start()  # 못 열면 스스로 사라진다 — 타이틀이 바로 보인다


static func set_return_tab(i: int) -> void:
	return_tab = i


func _restore() -> void:
	var r := _resume
	_resume = {}
	var seen := _splash_seen
	_splash_seen = true
	if r.is_empty() and not seen and _intro_on():
		_play_intro()
	if r.is_empty():
		if seen and _lobby:
			_set_splash(false)  # 판 뒤 복귀 — 스플래시 없이 플레이 탭 (클릭 소리 없음)
			if return_tab >= 0:
				_lobby_goto(return_tab, false)  # 대전을 마치고 오면 대전 탭
				_battle_rewards.call_deferred()
				if Engine.has_meta("battle_rematch"):  # 네트워크 대전 [다시 대전] — 곧바로 다시 찾는다
					Engine.remove_meta("battle_rematch")
					_open_matching.call_deferred()
		return_tab = -1
		return
	if str(r.page) == "splash":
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
		"wpn":
			_open_wpn()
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
		"ranks":  # 리플레이를 보고 돌아왔다 — 보던 랭킹판 그대로
			_rank_mode = str(r.get("rank_mode", _rank_mode))
			_rank_weekly = bool(r.get("weekly", _rank_weekly))
			_open_ranks()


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


func _open_wpn() -> void:
	$UI.move_child(_wpn, -1)  # 메뉴 위로
	_wpn.open()


func _open_achv() -> void:
	$UI.move_child(_achv, -1)  # 메뉴 위로
	_achv.open()


## PC용 Google Play Games 가로 로비인가 (docs/systems/play_pc.md).
func _wide() -> bool:
	return _lobby and vw > vh


## 탭이 아래 바가 아니라 왼쪽 레일에 있나 (PC 가로 로비, docs/systems/play_pc.md 10절).
func _rail() -> bool:
	return ScreenFit.ui_left > 0.0


## 로비 배치인가 — 세로 화면, 또는 PC용 Google Play Games 가로 화면(docs/systems/play_pc.md).
func _portrait() -> bool:
	return vh > vw or ScreenFit.landscape


# --- 로비 자리 ----------------------------------------------------------------------


## 위 고정 바가 끝나는 y (페이지 본문은 이 아래).
func _lobby_top() -> float:
	return sa.x + TOP_H


## 아래 탭 바가 시작하는 y.
func _lobby_bottom() -> float:
	if _rail():
		return vh - RAIL_FOOT
	return vh - sa.y - LOBBY_TABS.BAR_H


## 탭 페이지 본문이 끝나는 y — 솟은 지금 탭(판 + 돌기)에 덮이지 않게 탭 바보다 RISE 만큼 위.
func _page_bottom() -> float:
	if _rail():
		return _lobby_bottom()
	return _lobby_bottom() - LOBBY_TABS.RISE


## 레일 로비에서 본문 아래 여백 (아래 탭 바가 없다).
const RAIL_FOOT := 36.0


## 아래 탭 바가 차지하는 높이 (레일 로비는 0).
func _bar_cut() -> float:
	return 0.0 if _rail() else LOBBY_TABS.BAR_H + LOBBY_TABS.RISE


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
		r.size.y -= _bar_cut()
		# 본문 판은 skin_card(테가 rect 바깥, title.gd) — 테가 화면 옆 끝·위 바·탭에 닿지 않게 그만큼 안으로
		var rim := UiKit.card_rim()
		var side := 12.0 + rim[0]
		if r.position.x < side:
			r.size.x -= (side - r.position.x) * 2.0
			r.position.x = side
		r.position.y += rim[1]
		r.size.y -= rim[1] + rim[3]
		if _wide():  # 가로: 위 바 바로 아래부터 (탭 줄 자리가 없다) — 판이 낮아 미리보기가 눌리지 않게
			var up := r.position.y - (_lobby_top() + rim[1] + 10.0)
			r.position.y -= up
			r.size.y += up
	return r


## 뽑기 페이지 — 탭 바 위까지만 쓰고, 화면 이름(탭 이름이 대신한다)은 뺀다.
func _build_gacha() -> void:
	if not _lobby:
		super()
		return
	sa.y += _bar_cut()
	super()
	sa.y -= _bar_cut()
	for c in _gacha.get_children():
		if c is Label and (c as Label).text == tr("GACHA_TITLE"):
			(c as Label).visible = false


func _build_toast() -> void:
	super()
	if _lobby and not _rail():
		_toast.position.y -= LOBBY_TABS.BAR_H


## 모드 카드 얼굴 높이 — 화면이 낮으면 냥이 자리(최소 300)를 남기고 줄인다.
func _mode_h() -> float:
	if _wide():  # 가로: 냥이는 왼쪽에 서므로 위아래를 카드 둘이 다 쓴다
		var r2 := _lobby_bottom() - PLAY_BOTTOM - _lobby_top() - 60.0
		return clampf((r2 - MODE_GAP) / 2.0 - _slot_extra(), MODE_H_MIN, MODE_H)
	var room := _lobby_bottom() - PLAY_BOTTOM - _hud_bottom() - 300.0
	return clampf((room - MODE_GAP) / 2.0 - _slot_extra(), MODE_H_MIN, MODE_H)


## 모드 묶음 하나에서 카드 얼굴 말고 더 드는 높이 — 카드 두께 + 틈 + 랭킹 바(+ 두께).
func _slot_extra() -> float:
	return UiKit.BEVEL + RANK_BAR_GAP + RANK_BAR_H + RANK_BAR_BEVEL


## 모드 묶음 하나 (카드 + 랭킹 바) 높이.
func _slot_h() -> float:
	return _mode_h() + _slot_extra()


## 모드 카드 두 장 자리 — 탭 바 바로 위에 [스테이지 모드] 아래 [무한의 계단], 폭을 다 쓴다
## (2026-12-04 원더: 모드 버튼을 더 강조 · 모드마다 내 랭킹과 랭킹 보기).
func _play_rect() -> Rect2:
	if not _portrait():
		return super()
	var w := minf(vw - 80.0, 920.0)
	var h := _slot_h() * 2.0 + MODE_GAP
	if _wide():  # 가로: 화면 오른쪽 절반 가운데 (왼쪽 절반은 무대 냥이)
		w = minf(vw * 0.5 - 60.0, 920.0)
		var top := _lobby_top() + 30.0
		var y2 := top + maxf(0.0, (_lobby_bottom() - PLAY_BOTTOM - top - h) / 2.0)
		return Rect2(vw * 0.5 + (vw * 0.5 - w) / 2.0 - 20.0, y2, w, h)
	var y := _lobby_bottom() - PLAY_BOTTOM - h
	return Rect2((vw - w) / 2.0, y, w, h)


## 모드 카드 i (0 스테이지 · 1 무한의 계단) 자리.
func _mode_rect(i: int) -> Rect2:
	var r := _play_rect()
	var h := _mode_h()
	return Rect2(r.position.x, r.position.y + i * (_slot_h() + MODE_GAP), r.size.x, h)


## 모드 i 의 랭킹 바 자리 — 카드 두께 바로 아래, 양옆을 조금 들인다.
func _rank_rect(i: int) -> Rect2:
	var m := _mode_rect(i)
	return Rect2(m.position.x + RANK_BAR_INSET, m.end.y + UiKit.BEVEL + RANK_BAR_GAP,
			m.size.x - RANK_BAR_INSET * 2.0, RANK_BAR_H)


## 무대 냥이 — 업적 알약과 모드 버튼 사이, 가운데보다 조금 아래에 선다 (2026-12-03 작게).
func _compute_layout() -> void:
	_lobby = vh > vw or ScreenFit.landscape
	super()
	if not _lobby:
		return
	if _wide():  # 가로: 왼쪽 절반이 무대, 냥이를 크게
		var ltop := _hud_bottom()
		var lbot := _lobby_bottom() - PLAY_BOTTOM
		_cat_size = minf(420.0, (lbot - ltop) * 0.72)
		_cat_anchor = Vector2(vw * 0.25, lbot - 40.0 - _cat_size * 0.52)
		_stage = Rect2(0.0, ltop, vw * 0.5, lbot - ltop)
		return
	var top := _hud_bottom()
	var bottom := _play_rect().position.y
	# 대표 캐릭터는 작게 — 이 화면의 주인공은 모드 카드다 (2026-12-04 원더 "너무 강조되고 있어").
	_cat_size = minf(minf(vw * 0.27, 300.0), (bottom - top) * 0.62)
	var feet := bottom - clampf((bottom - top - _cat_size) * 0.42, 30.0, 320.0)
	_cat_anchor = Vector2(vw / 2.0, feet - _cat_size * 0.52)
	_stage = Rect2(0.0, top, vw, bottom - top)


## 무대 냥이를 누르는 자리 — 냥이보다 조금 넉넉하게, 모드 버튼과는 겹치지 않게.
func _cat_hit_rect() -> Rect2:
	var half := _cat_size * 0.62
	var top := maxf(_cat_anchor.y - _cat_size * 0.8, _hud_bottom())
	var bottom := minf(_cat_anchor.y + _cat_size * 0.62, _play_rect().position.y - 6.0)
	if _wide():
		bottom = _cat_anchor.y + _cat_size * 0.62
	return Rect2(_cat_anchor.x - half, top, half * 2.0, bottom - top)


## 플레이 페이지 위 줄(업적 알약)이 끝나는 y.
func _hud_bottom() -> float:
	return _lobby_top() + PILL_GAP + 72.0 + 12.0


# --- 플레이 페이지 (무대 냥이 · 모드 버튼 두 장) -----------------------------------


func _build_menu() -> void:
	if not _portrait():
		super()
		return
	# 모드 선택 화면을 거치지 않는다 — 버튼 두 장이 곧 그 모드 시작 (2026-12-03).
	_mode_faces.clear()
	_rank_btns.clear()
	if not Ranks.board_loaded.is_connected(_on_rank_loaded):
		Ranks.board_loaded.connect(_on_rank_loaded)
	_play_btn = _make_mode_btn(GameState.MODE_CLASSIC, 0)
	_endless_btn = _make_mode_btn(GameState.MODE_ENDLESS, 1)
	_fetch_ranks.call_deferred()
	_stage_cat = Control.new()
	_stage_cat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_cat.draw.connect(_draw_seats)
	$UI.add_child(_stage_cat)
	_menu_nodes.append(_stage_cat)
	_build_corner_buttons()


## 모드 버튼 — 모드 이름 + 그 모드 최고 기록. 누르면 바로 시작한다.
func _make_mode_btn(mode: int, i: int) -> Button:
	var r := _mode_rect(i)
	var b := Button.new()
	b.name = "ModeStage" if i == 0 else "ModeEndless"
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	if i == 0:
		UiKit.style_button(b, UiKit.GREEN, UiKit.GREEN_DEEP, UiKit.WHITE, 40, 30, true, 5, 10)
	else:
		UiKit.style_button(b, MODE_ORANGE, MODE_ORANGE_DEEP, UiKit.WHITE, 40, 30, true, 5, 10)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void: _draw_mode_face(face, b, i))
	b.add_child(face)
	b.button_down.connect(face.queue_redraw)
	b.button_up.connect(face.queue_redraw)
	b.pressed.connect(func() -> void: _start(mode))
	$UI.add_child(b)
	_menu_nodes.append(b)
	_mode_faces.append(face)
	_make_rank_bar(i)
	return b


## 랭킹 바 — 카드 아래 따로 선 버튼. 바 어디를 눌러도 그 모드의 주간 랭킹 팝업이 열린다.
## 왼쪽 `주간 랭킹` + 내 순위, 오른쪽 `랭킹 보기` + 꺾쇠.
func _make_rank_bar(i: int) -> void:
	var r := _rank_rect(i)
	var rb := Button.new()
	rb.name = "RankBar" + ("Stage" if i == 0 else "Endless")
	rb.focus_mode = Control.FOCUS_NONE
	rb.position = r.position
	rb.size = r.size
	if i == 0:
		UiKit.style_button(rb, UiKit.GREEN_DEEP, Color("4a7406"), UiKit.WHITE, 30, 26, true, 5,
				RANK_BAR_BEVEL)
	else:
		UiKit.style_button(rb, MODE_ORANGE_DEEP, Color("8f4c04"), UiKit.WHITE, 30, 26, true, 5,
				RANK_BAR_BEVEL)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void: _draw_rank_bar(face, rb, i))
	rb.add_child(face)
	rb.button_down.connect(face.queue_redraw)
	rb.button_up.connect(face.queue_redraw)
	rb.pressed.connect(func() -> void:
		Sfx.play("click")
		_rank_mode = "classic" if i == 0 else "endless"
		_rank_weekly = true
		_open_ranks())
	$UI.add_child(rb)
	_menu_nodes.append(rb)
	_mode_faces.append(face)
	_rank_btns.append(rb)


func _draw_rank_bar(ci: Control, b: Button, i: int) -> void:
	var dy := 4.0 if b.is_pressed() else 0.0
	var w := ci.size.x
	var by := ci.size.y / 2.0 + 13.0 + dy
	var key := "classic" if i == 0 else "endless"
	var rank := Ranks.my_rank(key, true)
	var label := tr("RANK_WEEKLY")
	var lx := 30.0
	var lw := minf(UiKit.text_width(label, 30, true), 240.0)
	UiKit.text(ci, label, Vector2(lx, by - 1.0), 30, Color(1, 1, 1, 0.9), true, 0, 240.0)
	var rtxt := tr("RANK_POSITION").format({"rank": rank}) if rank > 0 else "-"
	UiKit.text(ci, rtxt, Vector2(lx + lw + 18.0, by + 2.0), 42, UiKit.YELLOW, true, 0,
			w * 0.42 - lw - 18.0)
	# 오른쪽: `랭킹 보기` + 꺾쇠 (글리프 대신 도형)
	var cx := w - 34.0
	var cy := ci.size.y / 2.0 + dy
	var c := 11.0
	ci.draw_polyline(PackedVector2Array([Vector2(cx - c, cy - c * 1.4), Vector2(cx + 2.0, cy),
			Vector2(cx - c, cy + c * 1.4)]), UiKit.WHITE, 7.0, true)
	UiKit.text(ci, tr("MENU_BTN_RANKS"), Vector2(cx - c - 18.0, by), 32, UiKit.WHITE, true, 2,
			w * 0.42)


## [개발용] DEV 버튼·패널 — 모바일에서는 짓지 않는다 (2026-12-06 원더 "Dev 개발용 버튼 제거").
## 개발 중에 필요하면 실행 인자 `-- --dev` 로만 켠다. PC·가로 타이틀은 그대로.
func _build_dev_panel() -> void:
	if "--dev" in OS.get_cmdline_user_args():
		super()


## 세로 랭킹 팝업 — 연 모드의 순위만 보여 준다 (모드 전환 없음). 본문은 rank_board.gd.
func _build_ranks() -> void:
	if not _portrait():
		super()
		return
	var ph := clampf((vh - sa.x - sa.y - 260.0) / POPUP_SCALE_V, 760.0, 1200.0)
	_ranks = _make_overlay(tr("RANK_TITLE"), func() -> void: _ranks.visible = false,
			Vector2(716.0, ph), false, UiKit.DIM_SOFT)
	var body: Control = _ranks.get_meta("body")
	_rank_board = RANK_BOARD.new()
	body.add_child(_rank_board)
	_rank_board.build(body.size)
	_rank_board.close_pressed.connect(func() -> void:
		Sfx.play("click")
		_ranks.visible = false)
	_rank_board.scope_changed.connect(func(weekly: bool) -> void:
		_rank_weekly = weekly
		_refresh_rank_list()
		Ranks.view(_rank_mode, _rank_weekly))
	_rank_board.profile_pressed.connect(func(entry: Dictionary) -> void:
		if _profile != null:
			_profile.open_user(entry))
	_rank_board.replay_pressed.connect(func(entry: Dictionary, name_text: String, v: int) -> void:
		var mode_key := _rank_mode
		var rep: Dictionary = await Ranks.replay_for(mode_key, entry, _rank_weekly)
		if rep.is_empty():
			_show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5))
			return
		Achv.unlock(Achv.REPLAY_WATCH)
		# 실제 인게임 화면으로 다시 튼다 (docs/systems/replay.md) — 나오면 이 랭킹판으로 돌아온다.
		var head := "%s  ·  %s" % [name_text, Ranks.value_text(mode_key, v)]
		_resume = {"page": "ranks", "rank_mode": mode_key, "weekly": _rank_weekly,
				"tab": _pager.page if _pager != null else TAB_PLAY, "gacha": _gacha_tab,
				"cat": _char_view, "seat": _pick_seat}
		if not Replays.open_in_game(get_tree(), rep, head, main_scene):
			_resume = {}
			_show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5)))
	_replay_viewer = preload("res://core/scripts/replay_viewer.gd").new()
	$UI.add_child(_replay_viewer)


## 프로필 팝업 (2026-12-08). 로비에서는 위 바 프로필 카드가 닉네임 창 대신 내 프로필을 연다 —
## 닉네임은 프로필 안 '이름 바꾸기'로 바꾼다. 가로(core) 메뉴는 예전 그대로 닉네임 창.
func _build_profile() -> void:
	_profile = PROFILE_POPUP.new()
	$UI.add_child(_profile)
	_overlays.append(_profile)
	_user_hud.gear_pressed.disconnect(_open_nick_pop)
	_user_hud.gear_pressed.connect(open_profile)
	_profile.rename_pressed.connect(func() -> void:
		_profile_back = true
		_profile.visible = false
		_open_nick_pop())
	_nick_pop.visibility_changed.connect(func() -> void:
		if not _nick_pop.visible and _profile_back:
			_profile_back = false
			open_profile())


func open_profile() -> void:
	_profile.open_mine()


func _refresh_rank_list() -> void:
	if _rank_board == null:
		super()
		return
	var head: Label = _ranks.get_meta("head")
	head.text = tr("RANK_TITLE_MODE").format(
			{"mode": tr("MODE_CLASSIC" if _rank_mode == "classic" else "MODE_ENDLESS")})
	head.clip_text = true
	_rank_board.show_board(_rank_mode, _rank_weekly)


## 모드 카드의 내 랭킹이 낡지 않게 랭킹을 다시 받는다 (로비를 지을 때 · 플레이 탭에 들어설 때, 1분에 한 번).
func _fetch_ranks() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if Ranks.online() and now - _rank_fetch_at > RANK_REFRESH_SEC:
		_rank_fetch_at = now
		Ranks.refresh()


## 랭킹을 받아 오면 카드의 내 랭킹을 다시 그린다.
func _on_rank_loaded(_ok: bool) -> void:
	for f in _mode_faces:
		if is_instance_valid(f):
			f.queue_redraw()


## 모드 카드 얼굴 — 왼쪽 큰 모드 이름 + 최고 기록, 오른쪽 ▶ 동그라미 (랭킹은 아래 따로 선 랭킹 바).
func _draw_mode_face(ci: Control, b: Button, i: int) -> void:
	var dy := 6.0 if b.is_pressed() else 0.0
	var w := ci.size.x
	var h := ci.size.y
	var top_h := h - 8.0  # 블록 입술 몫을 조금 빼고 가운데
	var s := tr("MODE_CLASSIC") if i == 0 else tr("MODE_ENDLESS")
	var edge := UiKit.PRIMARY_OUTLINE if i == 0 else Color("5a2a00")
	var f := UiKit.font_extra()
	# ▶ 동그라미 (오른쪽)
	var pr := minf(top_h * 0.36, 62.0)
	var pc := Vector2(w - 40.0 - pr, top_h / 2.0 + 8.0 + dy)
	if UiKit.art_icon(ci, "art_play.png", pc, pr * 2.3):  # 그림 ▶ 단추 (힉스필드, 2026-12-06)
		pass
	elif UiKit.jelly_on():
		UiKit.draw_jelly_circle(ci, "circle_white", pc + Vector2(0.0, 3.0), pr + 6.0)
	else:
		ci.draw_circle(pc + Vector2(0.0, 6.0), pr, edge)
		ci.draw_circle(pc, pr, UiKit.WHITE)
	var t := pr * 0.42
	if UiKit.tex("art_play.png") == null or not UiKit.jelly_on():
		ci.draw_colored_polygon(PackedVector2Array([pc + Vector2(-t * 0.7, -t), pc + Vector2(t * 1.1, 0.0),
				pc + Vector2(-t * 0.7, t)]), UiKit.GREEN_DEEP if i == 0 else MODE_ORANGE_DEEP)
	# 모드 이름 (왼쪽, 크게)
	var room := w - 40.0 - pr * 2.0 - 40.0 - 24.0
	var fs := UiKit.fit_size(f, s, room, 68)
	var mid := top_h / 2.0 + 8.0 + dy
	var at := Vector2(40.0, mid - 6.0)
	ci.draw_string_outline(f, at + Vector2(0.0, 4.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, edge)
	ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, edge)
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.WHITE)
	# 최고 기록 — 메달 + 점수(스테이지) / 층(무한). 기록이 없으면 "-".
	var v: int = GameState.classic_best if i == 0 else GameState.best_height
	var val := "-"
	if v > 0:
		val = tr("HUD_POINTS" if i == 0 else "HUD_FLOOR").format({"n": v})
	UiKit.draw_tex(ci, "medal1.png" if i == 0 else "medal2.png", Rect2(40.0, mid + 12.0, 50.0, 50.0))
	UiKit.text(ci, val, Vector2(98.0, mid + 51.0), 40, UiKit.WHITE, true, 0, room - 52.0)
	_draw_plays_tag(ci, i, dy)


## 카드 오른쪽 위 모서리에 걸친 오늘 남은 판 알약 (docs/systems/play_limit.md) — VIP는 `VIP 무제한`.
func _draw_plays_tag(ci: Control, i: int, dy: float) -> void:
	var mode := GameState.MODE_CLASSIC if i == 0 else GameState.MODE_ENDLESS
	# 저장해 둔 판이 있다 — 왼쪽 위 모서리에 노란 `이어하기` 알약 (docs/systems/run_suspend.md)
	if RunSuspend.has(mode):
		var rt := tr("MENU_RESUME_TAG")
		var rw := UiKit.text_width(rt, 26, true)
		var rr := Rect2(30.0, -20.0 + dy, rw + 36.0, 42.0)
		UiKit.round_rect(ci, Rect2(rr.position + Vector2(0.0, 4.0), rr.size), Color(0, 0, 0, 0.25), 21)
		UiKit.round_rect(ci, rr, UiKit.YELLOW, 21)
		UiKit.text(ci, rt, Vector2(rr.position.x + 18.0, rr.position.y + 31.0), 26, UiKit.TEXT, true)
	if not Bm.plays_on():
		return
	var txt: String
	var col := UiKit.TEXT
	if Bm.plays_unlimited(mode):
		txt = tr("PLAYS_TAG_VIP")
	else:
		var left := Bm.plays_left(mode)
		txt = tr("PLAYS_TAG").format({"n": left, "cap": Bm.plays_cap(mode)})
		if left <= 0:
			col = Color("d23c2c")
	var fs := 26
	var tw := UiKit.text_width(txt, fs, true)
	var r := Rect2(ci.size.x - 30.0 - tw - 36.0, -20.0 + dy, tw + 36.0, 42.0)
	UiKit.round_rect(ci, Rect2(r.position + Vector2(0.0, 4.0), r.size), Color(0, 0, 0, 0.25), 21)
	UiKit.round_rect(ci, r, UiKit.WHITE, 21)
	UiKit.text(ci, txt, Vector2(r.position.x + 18.0, r.position.y + 31.0), fs, col, true)

## 위 바 오른쪽 설정 톱니 + 플레이 페이지 왼쪽 위 업적 알약.
func _build_corner_buttons() -> void:
	var top := 40.0 + sa.x  # user_hud 의 Lv 카드 윗변
	_gear_btn = Button.new()
	_gear_btn.name = "SettingsGear"
	_gear_btn.size = Vector2(GEAR_SIZE, GEAR_SIZE)
	_gear_btn.position = Vector2(vw - HUD_MARGIN_R - GEAR_SIZE, top + (118.0 - GEAR_SIZE) / 2.0 - 3.0)
	_gear_btn.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_gear_btn, UiKit.WHITE, UiKit.GRAY_DEEP, UiKit.TEXT, 30, 26, true, 4, 6)
	if UiKit.jelly_on():  # 시안 B: 파란 젤리 동그라미 + 흰 톱니
		UiKit.jelly_circle_button(_gear_btn, UiKit.skin_opt("gear"))
	var gear := Control.new()
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.draw.connect(func() -> void:
		var dy := 4.0 if _gear_btn.is_pressed() else 0.0
		var ir := Rect2(18.0, 18.0 + dy, GEAR_SIZE - 36.0, GEAR_SIZE - 36.0)
		if UiKit.jelly_on() and UiKit.rimmed():
			# 블록: 톱니를 면(아래 두께 제외) 가운데에 여백을 두고 앉힌다 (2026-12-06 원더: 상하좌우 여백 넉넉히)
			var f := UiKit.skin_face(UiKit.skin_opt("gear"), Rect2(Vector2.ZERO, _gear_btn.size))
			var d := minf(f.size.x, f.size.y) - GEAR_PAD * 2.0
			ir = Rect2(f.get_center() - Vector2(d, d) / 2.0 + Vector2(0.0, dy), Vector2(d, d))
		UiKit.draw_tex(gear, "gear.svg", ir,
				Color(2.4, 2.4, 2.4) if UiKit.jelly_on() else Color.WHITE))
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
	UiKit.style_button(_achv_btn, UiKit.YELLOW if UiKit.jelly_on() else UiKit.WHITE, UiKit.BLUE_DEEP,
			UiKit.TEXT, 30, 36, true, 4, 6)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var dy := 4.0 if _achv_btn.is_pressed() else 0.0
		UiKit.draw_tex(face, "medal1.png", Rect2(14.0, 8.0 + dy, 56.0, 56.0))
		UiKit.text(face, "%d / %d" % [Achv.done_count(), Achv.total()], Vector2(80.0, 47.0 + dy), 30,
				UiKit.TEXT, true, 0, _achv_btn.size.x - 94.0)
		if Achv.claimable_count() > 0:  # 받을 보상이 있다 — 알림 점
			var dot := Vector2(_achv_btn.size.x - 8.0, 6.0 + dy)
			face.draw_circle(dot, 15.0, UiKit.INK)
			face.draw_circle(dot, 11.0, UiKit.RED))
	Achv.changed.connect(face.queue_redraw)
	_achv_btn.add_child(face)
	_achv_btn.button_down.connect(face.queue_redraw)
	_achv_btn.button_up.connect(face.queue_redraw)
	_achv_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_achv())
	$UI.add_child(_achv_btn)
	_menu_nodes.append(_achv_btn)
	# 무기 알약 (2026-12-09) — 업적 알약 오른쪽. 장착한 무기 그림 + `무기`.
	_wpn_btn = Button.new()
	_wpn_btn.name = "WeaponPill"
	_wpn_btn.size = Vector2(200.0, 72.0)
	_wpn_btn.position = Vector2(52.0 + 220.0 + 16.0, _lobby_top() + PILL_GAP)
	_wpn_btn.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_wpn_btn, UiKit.YELLOW if UiKit.jelly_on() else UiKit.WHITE, UiKit.BLUE_DEEP,
			UiKit.TEXT, 30, 36, true, 4, 6)
	var wface := Control.new()
	wface.set_anchors_preset(Control.PRESET_FULL_RECT)
	wface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wface.draw.connect(func() -> void:
		var dy := 4.0 if _wpn_btn.is_pressed() else 0.0
		var wid := GameState.equipped_weapon()
		UiKit.draw_tex(wface, "wpn_%s.png" % (wid if wid != "" else "claw"), Rect2(12.0, 6.0 + dy, 60.0, 60.0),
				Color.WHITE if wid != "" else Color(1, 1, 1, 0.45))
		UiKit.text(wface, tr("WPN_TITLE"), Vector2(80.0, 47.0 + dy), 30, UiKit.TEXT, true, 0, _wpn_btn.size.x - 94.0))
	_wpn_btn.add_child(wface)
	_wpn_face = wface
	_wpn_btn.button_down.connect(wface.queue_redraw)
	_wpn_btn.button_up.connect(wface.queue_redraw)
	_wpn_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_wpn())
	$UI.add_child(_wpn_btn)
	_menu_nodes.append(_wpn_btn)


# --- 로비 짓기 ----------------------------------------------------------------------


## core가 지은 페이지들을 로비 슬롯에 옮겨 담는다. 로비·바는 캐릭터 페이지가 있던 층에
## 끼워 넣어 설정·모드 선택·팝업·토스트가 그 위에 뜨게 한다.
func _build_lobby() -> void:
	get_tree().set_quit_on_go_back(false)  # 안드로이드 뒤로가기는 로비가 받는다
	_build_profile()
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
	_shop.lobby_bottom = _page_bottom()
	_pager.slots[TAB_SHOP].add_child(_shop)
	_shop.open()
	# 1 캐릭터 — 늘 펼쳐 둔 채로, 타일을 누르면 바로 데리고 나갈 냥이가 된다.
	_reparent(_chars, _pager.slots[TAB_CHARS])
	(_chars.get_meta("back") as Control).visible = false
	_pick_seat = true
	_char_view = _first_unlocked(GameState.selected_cat)
	_refresh_char_page()
	_chars.visible = true
	if GameState.MYCAT_HIDDEN:  # 탭이 하나뿐이면 탭 줄을 보이지 않는다 (2026-12-03)
		for t in _char_tabs:
			t.visible = false
	_soft_scrollbar(_char_scroll)
	# 2 플레이
	var play: Control = _pager.slots[TAB_PLAY]
	var bg := Control.new()
	bg.name = "Backdrop"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(func() -> void: UiKit.paint_backdrop(bg, Vector2(vw, vh), 0, true))
	play.add_child(bg)
	_flow_bgs.append(bg)
	for n: Control in [_stage_cat, _seat_btn, _play_btn, _endless_btn, _achv_btn, _wpn_btn]:
		_reparent(n, play)
	for n: Control in _rank_btns:
		_reparent(n, play)
	if _dev != null:  # [개발용] DEV 버튼 — 플레이 페이지 오른쪽 위
		for n: Control in _menu_nodes:
			if n is Button and (n as Button).text == "DEV":
				_reparent(n, play)
				n.position = Vector2(vw - 24.0 - n.size.x, _lobby_top() + PILL_GAP + 14.0)
	# 3 대전 — 준비중 안내 (누를 것 없음)
	_battle = BATTLE_LOBBY.new()
	_battle.name = "BattleLobby"
	_battle.view = Vector2(vw, vh)
	_battle.top = _lobby_top()
	_battle.bottom = _page_bottom()
	_pager.slots[TAB_BATTLE].add_child(_battle)
	_battle.start_pressed.connect(_open_matching)
	# 보상 정보 팝업 (2026-12-07) — 다른 BM 팝업과 같은 층·같은 HUD 숨김 규칙
	var info := BATTLE_INFO.new()
	info.name = "BattleRewardInfo"
	$UI.add_child(info)
	_overlays.append(info)
	_battle.info_pressed.connect(info.open)
	# 대전 순위 팝업 (2026-12-08) — 상위권 + 내 위아래만. 줄을 누르면 프로필 팝업 위로.
	var rank_view := BATTLE_RANK.new()
	rank_view.name = "BattleRankView"
	$UI.add_child(rank_view)
	_overlays.append(rank_view)
	_battle.rank_pressed.connect(rank_view.open)
	rank_view.profile_pressed.connect(func(entry: Dictionary) -> void:
		if _profile != null:
			_profile.open_user(entry))
	_flow_bgs.append(_battle)
	# 4 뽑기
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
	_tabs = LOBBY_RAIL.new() if _rail() else LOBBY_TABS.new()
	_tabs.name = "TabBar"
	_tabs.kinds = TAB_KINDS
	_tabs.labels.assign([tr("MENU_BTN_STORE"), tr("LOBBY_TAB_CHARS"), tr("MENU_PLAY"),
			tr("LOBBY_TAB_BATTLE"), tr("LOBBY_TAB_GACHA")])
	_tabs.badge = tab_badge
	_tabs.draw_icon = _draw_tab_icon
	_tabs.bottom_inset = sa.y
	_tabs.at = TAB_PLAY
	$UI.add_child(_tabs)
	$UI.move_child(_tabs, _topbar.get_index() + 1)
	if _rail():  # 왼쪽 세로 레일 — UI 층이 레일 폭만큼 밀려 있어 x 는 음수
		_tabs.position = Vector2(-LOBBY_RAIL.W, 0.0)
		_tabs.size = Vector2(LOBBY_RAIL.W, vh)
	else:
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
	if UiKit.jelly_on() and not UiKit.skin_opt("topbar"):
		return  # 블록 스킨(시안 D): 바 없이 배경 위에 블록 알약들만 선다
	if UiKit.jelly_on():  # 젤리 스킨: 민트 유리 바 (위·양 끝은 화면 밖, 아래만 둥글게)
		_topbar.draw_rect(Rect2(0.0, 0.0, w, h - 50.0), UiKit.skin_opt("topbar_fill"))
		UiKit.draw_jelly(_topbar, "topbar_glass", Rect2(-70.0, -80.0, w + 140.0, h + 80.0), false, 80.0)
		return
	_topbar.draw_rect(Rect2(0.0, 0.0, w, h), BAR_BLUE)
	_topbar.draw_rect(Rect2(0.0, h - 16.0, w, 16.0), BAR_BLUE_DEEP)
	_topbar.draw_rect(Rect2(0.0, h - 5.0, w, 5.0), UiKit.INK)


## 탭 i 로 (animate = 미끄러져). 위를 덮은 페이지가 있으면 그것부터 닫혀 있어야 한다.
func _lobby_goto(i: int, animate := true) -> void:
	if _pager == null:
		return
	if _splash:
		_set_splash(false)
	if _rail():  # 레일은 설정·업적·모드 선택 위에서도 보인다 — 누르면 그 페이지를 닫고 간다
		if _settings_open():
			_settings.close()
		if _achv != null and _achv.visible:
			_achv.close()
		if _wpn != null and _wpn.visible:
			_wpn.close()
		if _modes != null and _modes.visible:
			_modes.visible = false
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
			_fetch_ranks()
			for f in _mode_faces:
				f.queue_redraw()
		TAB_BATTLE:
			_battle_rewards()
			_battle.refresh()
			_pull_battle_trophy()
		TAB_GACHA:
			_refresh_gacha()
	_tabs.queue_redraw()


## 로비 위를 다른 화면이 덮고 있나 — 그동안 넘기기·탭 바를 멈춘다.
func _covering_page() -> bool:
	if _splash or _settings_open() or (_achv != null and _achv.visible) \
			or (_wpn != null and _wpn.visible) \
			or (_matching != null and _matching.visible) \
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
	var full := _splash or _settings_open() or _achv.visible or _wpn.visible or _modes.visible
	_pager.visible = not full or (_modes.visible and not _splash)
	_topbar.visible = not full
	_tabs.visible = not full
	if _rail():  # 레일은 설정·업적·모드 선택 위에서도 남긴다 (스플래시만 숨김)
		_tabs.visible = not _splash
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
	if _user_hud != null and _matching != null and _matching.visible:
		_user_hud.visible = false  # 매칭 대기 카드와 겹친다 (다른 팝업과 같다)
		return
	if not _lobby or _user_hud == null or not _user_hud.visible:
		return
	if _user_hud.header != "lv_only":
		_user_hud.header = "page" if (_achv != null and _achv.visible) or (_wpn != null and _wpn.visible) else "menu"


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
## 대전 냥이 카드 — 주가 바뀌었으면 지난주를 정산하고(battle_reward.roll_week), 주 끝 등급 보상과
## 판 결과창에서 단계가 오른 냥이를 뽑기와 같은 해금 팝업(_unlock_queue)·한 줄 알림으로 보인다.
func _battle_rewards() -> void:
	BATTLE_REWARD.roll_week()
	_claim_battle_rank()
	var q: Array = Engine.get_meta("battle_unlocks", []) if Engine.has_meta("battle_unlocks") else []
	if Engine.has_meta("battle_unlocks"):
		Engine.remove_meta("battle_unlocks")
	var p := BATTLE_REWARD.take_pending()
	if not p.is_empty():
		var tier := tr(str(BATTLE_RULES.TIERS[int(p.get("tier", 0))][0]))
		var nm := tr(str(GameState.get_cat(str(p.cat)).name))
		if int(p.n) > 0:
			_show_toast(tr("BATTLE_WEEK_PRIZE").format({"tier": tier, "name": nm, "n": int(p.n)}), GOLD_COL)
		else:
			_show_toast(tr("BATTLE_WEEK_PRIZE_MAXED").format({"tier": tier, "name": nm}), GOLD_COL)
		if bool(p.get("grade_up", false)):
			q.append({"cat": str(p.cat), "grade": int(p.grade)})
	if q.is_empty():
		return
	for item: Dictionary in q:
		_unlock_queue.append(item)
	_flush_unlocks()
	if is_instance_valid(_battle):
		_battle.refresh()


## 대전 주간 최종 랭킹 보상(50위까지, 서버 정산) — 받을 게 있으면 카드·캔을 넣고 한 줄 알림 + 해금 팝업.
## 서버가 꺼져 있으면(오프라인·스팀) 아무것도 하지 않는다. 한 번에 하나만 묻는다.
var _rank_claiming := false


func _claim_battle_rank() -> void:
	if _rank_claiming or not Cloud.enabled():
		return
	_rank_claiming = true
	var rows: Array = await Cloud.claim_battle_rewards()
	_rank_claiming = false
	if rows.is_empty() or not is_inside_tree():
		return
	for got: Dictionary in BATTLE_REWARD.apply_rank_rewards(rows):
		var nm := tr(str(GameState.get_cat(str(got.cat)).name))
		_show_toast(tr("BATTLE_RANK_PRIZE").format({"rank": int(got.rank), "name": nm,
				"n": int(got.n), "cans": int(got.cans)}), GOLD_COL)
		if bool(got.get("grade_up", false)):
			_unlock_queue.append({"cat": str(got.cat), "grade": int(got.grade)})
	_flush_unlocks()
	if is_instance_valid(_battle):
		_battle.refresh()
	_refresh_currency()


## 서버 트로피를 받아 대전 탭 카드를 맞춘다 (서버 대전을 할 수 있을 때만 — 아니면 기기 값 그대로).
func _pull_battle_trophy() -> void:
	await BATTLE_SERVER.pull_trophy()
	if is_instance_valid(_battle):
		_battle.refresh()


## [대전 시작] — 매칭 대기 화면 (실매칭, 못 하면 빈자리를 AI 로 채우는 연출 뒤 대전 판).
func _open_matching() -> void:
	if _matching == null:
		_matching = MATCHING.new()
		_matching.name = "Matching"
		$UI.add_child(_matching)
	$UI.move_child(_matching, -1)
	_matching.open()


func _lobby_back() -> void:
	if _matching != null and _matching.visible:
		_matching.close()
	elif _pager.page != TAB_PLAY:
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
	if _wpn.visible:
		if esc:
			_wpn.close()
		return
	for n: Control in [_quit_pop, _ranks, _feature_ask, _modes]:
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


## 무료 뽑기 버튼이 바뀌면(30분 텀이 끝났다 등) 뽑기 탭의 알림 점도 다시 그린다.
func _refresh_free_btn() -> void:
	super()
	if _tabs != null:
		_tabs.queue_redraw()


# --- 탭 그림 · 알림 점 --------------------------------------------------------------


## 알림 점 — 뽑기: 오늘 무료 뽑기가 남았다 / 상점: 오늘 무료 캔을 아직 안 받았다.
func tab_badge(kind: String) -> bool:
	match kind:
		"gacha":
			return Bm.free_gacha_ready()  # 횟수가 남았고 30분 텀이 끝났다
		"shop":
			return Bm.offered(Bm.DAILY_CAN)
	return false


func _draw_tab_icon(ci: CanvasItem, kind: String, r: Rect2) -> void:
	# 탭 아이콘 넷은 힉스필드로 만든 그림 (shared/assets/ui/tab_<kind>.png, 256 정사각 투명) —
	# 냥이 그림체(납작한 색 · 검은 굵은 선 · 네모 몸)에 맞춘 2차 그림이다 (2026-12-04).
	# 생성 기록은 docs/systems/lobby.md 9절. 그림이 없으면 예전 조합 그림으로.
	var t := UiKit.tex("tab_%s.png" % kind)
	if t != null:
		# 그림이 칸을 꽉 채운다 — 키우면 아래 탭 이름을 덮는다.
		ci.draw_texture_rect(t, r, false)
		return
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
			ci.draw_circle(c, rad + 4.0, UiKit.INK)
			ci.draw_circle(c, rad, UiKit.GREEN)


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


## 캐릭터 변경 = 무대 냥이를 누른다 (세로, 안내 말풍선 없음). 가로 메뉴는 예전 CTA 첫 장 그대로.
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


## 무대 냥이 — 발밑에 옅은 그림자. 누르는 동안 살짝 눌린다 (누르면 캐릭터 탭).
func _draw_seats() -> void:
	if not _portrait() or _seat_btn == null:
		super()
		return
	var pressed := _seat_btn.is_pressed()
	var keep_size := _cat_size
	var keep_anchor := _cat_anchor
	UiKit.ellipse(_stage_cat, keep_anchor + Vector2(0.0, keep_size * 0.5),
			Vector2(keep_size * 0.46, keep_size * 0.07), Color(UiKit.INK, 0.14))
	if pressed:
		# 앞발 자리(아래)는 그대로 두고 조금 작아진다.
		_cat_size = keep_size * 0.94
		_cat_anchor = keep_anchor + Vector2(0.0, keep_size * 0.52 - _cat_size * 0.52)
	super()
	_cat_size = keep_size
	_cat_anchor = keep_anchor


# --- 캐릭터 탭: 전체 캐릭터 카드 (세로 로비만, docs/systems/character_select.md 6절) ---


## 카드는 가로보다 세로가 길다 — 위에 냥이 판, 아래에 이름 · 단계 별 · 키캡 게이지.
func _char_tile_size() -> Vector2:
	var t := super()
	if _lobby:
		t.y = floorf(t.x * TILE_RATIO)
	return t


## 가는 회색 손잡이만 있는 스크롤 바 (트랙·테두리 없음).
func _soft_scrollbar(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("c5ced8")
	grab.set_corner_radius_all(99)
	grab.content_margin_left = 4.0
	grab.content_margin_right = 4.0
	bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(st, grab)
	bar.custom_minimum_size.x = 10.0


func _draw_char_grid_card(ci: Control) -> void:
	if not _lobby:
		super(ci)
		return
	var cats := GameState.design_cats()
	var owned := 0
	for cat: Dictionary in cats:
		owned += 1 if GameState.is_unlocked(str(cat.id)) else 0
	var x := CHAR_RIGHT_PAD + 16.0  # 격자 왼쪽 끝과 맞춘다 (title.gd 세로 스크롤 자리)
	var y := CHAR_RIGHT_PAD + 32.0
	var w := UiKit.text(ci, tr("CHAR_ALL"), Vector2(x, y), 30, UiKit.BROWN, true)
	UiKit.pill(ci, tr("CHAR_ALL_OWNED").format({"n": owned, "m": cats.size()}),
			Vector2(x + w + 14.0, y - 29.0), 38.0, 22, UiKit.WHITE, BAR_BLUE, true, 16.0)


## 캐릭터 카드: 흰 카드 + 옅은 그림자, 위쪽은 그 냥이 색을 옅게 푼 판. 데리고 나갈 냥이는
## 노란 테 + 체크, 잠긴 냥이는 회색 판 + 자물쇠 칩. 아래에 이름 · 단계 별 4개 · 키캡 게이지.
func _draw_tile(ci: Control, cat: Dictionary) -> void:
	if not _lobby or GameState.is_custom_cat(str(cat.id)):
		super(ci, cat)
		return
	var ts := ci.size
	var k := ts.x / 227.0
	var id := str(cat.id)
	var unlocked: bool = GameState.is_unlocked(id)
	var viewing := id == _char_view
	var chosen := _is_chosen(id)
	var card := Rect2(0.0, 0.0, ts.x, ts.y - 5.0)
	if UiKit.jelly_on():
		if viewing:  # 보고 있는 냥이 — 칸 둘레 두꺼운 블록 테 (UiKit.select_rim_begin)
			UiKit.select_rim_begin(ci, ts, 34.0 * k)
		_draw_tile_jelly(ci, cat, card, k, unlocked, viewing, chosen)
		if viewing:
			UiKit.select_rim_end(ci)
		return
	UiKit.round_rect(ci, Rect2(0.0, 5.0, ts.x, ts.y - 5.0), Color(UiKit.INK, 0.1), 24)
	if chosen:
		UiKit.round_rect_outline(ci, card, Color("fff8d6"), 24, 5, Color("ffb800"))
	elif viewing:
		UiKit.round_rect_outline(ci, card, UiKit.WHITE, 24, 4, BAR_BLUE)
	else:
		UiKit.round_rect_outline(ci, card, UiKit.WHITE, 24, 2, Color("e1e7ee"))
	# 냥이 판
	var plate := Rect2(11.0, 11.0, ts.x - 22.0, ts.x * 0.74)
	var tint := Color("eceff3")
	if unlocked:
		tint = (cat.get("body", UiKit.WHITE) as Color).lerp(UiKit.WHITE, 0.72)
		tint = tint.lerp(Color("ffe9a8"), 0.25) if chosen else tint
	UiKit.round_rect(ci, plate, tint, 17)
	var fit := _fit_cat(plate.grow(-10.0 * k))
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false,
			GameState.cat_skin(id) if unlocked else GameState.cat_shadow_skin(id))
	var corner := Vector2(plate.end.x - 22.0 * k, plate.position.y + 22.0 * k)
	if GameState.is_battle_cat(id):  # 대전 보상 냥이 — 판 왼쪽 위 알약 (battle.md 10절)
		UiKit.pill(ci, tr("CHAR_BATTLE_PILL"), plate.position + Vector2(8.0, 8.0) * k, 30.0 * k,
				int(18.0 * k), UiKit.WHITE, UiKit.ORANGE_DEEP, true, 9.0 * k)
	if chosen:
		UiKit.check_badge(ci, corner, 15.0 * k, Color("272727"))
	elif not unlocked:
		ci.draw_circle(corner, 17.0 * k, Color(1, 1, 1, 0.9))
		UiKit.lock_icon(ci, corner + Vector2(0.0, -2.0 * k), 18.0 * k, Color("8b95a1"))
	# 이름
	var ink := UiKit.TEXT if unlocked else Color("9aa3ad")
	var name_y := plate.end.y + 34.0 * k
	UiKit.text(ci, tr(str(cat.name)), Vector2(ts.x / 2.0, name_y), int(25.0 * k), ink, true, 1,
			ts.x - 24.0)
	# 단계 별
	var top: int = GameState.GRADE_MAX
	var grade := GameState.cat_grade(id)
	var sr := 10.0 * k
	var step := sr * 2.0 + 5.0 * k
	var sx := ts.x / 2.0 - step * (top - 1) / 2.0
	for i in top:
		_draw_star(ci, Vector2(sx + i * step, name_y + 22.0 * k), sr,
				Color("ffb800") if i < grade else Color("dde3ea"))
	# 모은 냥이 게이지 + 모은 수/필요 수 (만렙은 꽉 찬 막대 + MAX)
	var maxed := grade >= top
	var need := 1 if maxed else GameState.copies_need(id)
	var ring := 1 if maxed else GameState.copies_have(id)
	var prog := "MAX" if maxed else "%d/%d" % [ring, need]
	var pfs := int(17.0 * k)
	var pw := UiKit.text_width("50/50", pfs, true)
	var gy := card.end.y - 15.0 * k - 12.0 * k
	var gauge := Rect2(15.0 * k, gy, ts.x - 30.0 * k - pw - 8.0 * k, 12.0 * k)
	UiKit.round_rect(ci, gauge, Color("e7ecf1"), 6)
	if ring > 0:
		var fill := gauge
		fill.size.x = maxf(gauge.size.y, gauge.size.x * ring / need)
		UiKit.round_rect(ci, fill, Color("8ed62f") if unlocked else Color("b9c2cc"), 6)
	UiKit.text(ci, prog, Vector2(ts.x - 15.0 * k, gy + 12.0 * k), pfs,
			Color("6b7480") if unlocked else Color("a3abb5"), true, 2)


## 젤리 스킨의 캐릭터 카드 (시안 B): 카드 자체가 젤리 타일이다 — 데리고 나갈 냥이 = 노랑,
## 잠긴 냥이 = 라벤더 회색, 나머지는 분홍·하늘을 번갈아. 냥이는 타일 위에 바로 앉고 게이지도 젤리.
func _draw_tile_jelly(ci: Control, cat: Dictionary, card: Rect2, k: float, unlocked: bool,
		viewing: bool, chosen: bool) -> void:
	var ts := ci.size
	var id := str(cat.id)
	var tile := "tile_gray"
	if chosen:
		tile = "tile_yellow"
	elif unlocked:
		tile = "tile_pink" if GameState.design_cats().find(cat) % 2 == 0 else "tile_blue"
	UiKit.draw_jelly(ci, tile, card, false, 34.0 * k)
	var plate := Rect2(14.0 * k, 12.0 * k, ts.x - 28.0 * k, ts.x * 0.72)
	var fit := _fit_cat(plate.grow(-6.0 * k))
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false,
			GameState.cat_skin(id) if unlocked else GameState.cat_shadow_skin(id))
	var corner := Vector2(plate.end.x - 16.0 * k, plate.position.y + 16.0 * k)
	if GameState.is_battle_cat(id):  # 대전 보상 냥이 — 판 왼쪽 위 알약 (battle.md 10절)
		UiKit.pill(ci, tr("CHAR_BATTLE_PILL"), plate.position + Vector2(8.0, 8.0) * k, 30.0 * k,
				int(18.0 * k), UiKit.WHITE, UiKit.ORANGE_DEEP, true, 9.0 * k)
	if chosen:
		UiKit.check_badge(ci, corner, 15.0 * k, Color("272727"))
	elif not unlocked:
		UiKit.lock_icon(ci, corner + Vector2(0.0, -2.0 * k), 18.0 * k, Color("8b95a1"))
	var ink := UiKit.TEXT if unlocked else Color("8c93a8")
	var name_y := plate.end.y + 30.0 * k
	UiKit.text(ci, tr(str(cat.name)), Vector2(ts.x / 2.0, name_y), int(25.0 * k), ink, true, 1,
			ts.x - 24.0)
	var top: int = GameState.GRADE_MAX
	var grade := GameState.cat_grade(id)
	var sr := 10.0 * k
	var step := sr * 2.0 + 5.0 * k
	var sx := ts.x / 2.0 - step * (top - 1) / 2.0
	for i in top:
		_draw_star(ci, Vector2(sx + i * step, name_y + 22.0 * k), sr,
				Color("ffb800") if i < grade else Color(1, 1, 1, 0.75))
	var maxed := grade >= top
	var need := 1 if maxed else GameState.copies_need(id)
	var ring := 1 if maxed else GameState.copies_have(id)
	var prog := "MAX" if maxed else "%d/%d" % [ring, need]
	var pfs := int(17.0 * k)
	var pw := UiKit.text_width("50/50", pfs, true)
	var gy := card.end.y - 20.0 * k - 16.0 * k
	var gauge := Rect2(16.0 * k, gy, ts.x - 32.0 * k - pw - 6.0 * k, 18.0 * k)
	UiKit.draw_jelly_bar(ci, gauge, float(ring) / need if unlocked else 0.0)
	UiKit.text(ci, prog, Vector2(ts.x - 15.0 * k, gy + 15.0 * k), pfs,
			Color("5b6472") if unlocked else Color("9aa1b5"), true, 2)


func _draw_star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if col.s > 0.3 and UiKit.art_icon(ci, "star_big.png", c, r * 2.3):  # 채운 별은 별 그림, 빈 별(회색)은 도형
		return
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.5))
	ci.draw_colored_polygon(pts, col)


# --- 첫 닉네임 (처음 시작한 유저) ------------------------------------------------------
## 아직 이름을 직접 정한 적이 없으면(`GameState.nick_custom` 거짓 — 자동 이름 `냥이-1234` 그대로)
## 스플래시를 넘기자마자 닉네임 입력 창을 띄운다. 닫기는 없고, `건너뛰기`면 자동 이름(냥이-XXXX)을 쓴다.
## 기존 유저도 자동 이름 그대로면 한 번 묻는다. 순서: 인트로 영상 → 스플래시 → 닉네임 → 로비.
## tests/ 시험 실행은 끈다(`-- --nick-ask` 로 켠다). docs/systems/first_nick.md
const FIRST_NICK_MIN := 2
const FIRST_NICK_MAX := 12  # GameState.set_nickname 과 같은 상한
var _first_nick: Control
var _first_nick_edit: LineEdit
var _first_nick_msg: Label


func _set_splash(on: bool) -> void:
	super(on)
	if not on and _need_first_nick():
		_open_first_nick.call_deferred()


func _need_first_nick() -> bool:
	if GameState.nick_custom or Platform.user_name().strip_edges() != "":
		return false
	if _first_nick != null and _first_nick.visible:
		return false
	var args := OS.get_cmdline_user_args()
	if "--no-nick-ask" in args:
		return false
	return "--nick-ask" in args or not DevRun.offline()


func _build_first_nick() -> void:
	var pw := 800.0
	var ph := 470.0
	_first_nick = _make_overlay(tr("FIRST_NICK_TITLE"), func() -> void: pass, Vector2(pw, ph))
	var body: Control = _first_nick.get_meta("body")
	var card: Control = _first_nick.get_meta("card")
	if vh > vw:
		# 글 칸을 누르면 화상 키보드가 아래 절반을 덮는다 — 카드를 위쪽에 둔다.
		var s := card.scale.y
		card.position.y = sa.x + 200.0 - ph / 2.0 * (1.0 - s)
	var rule := Label.new()
	rule.text = tr("FIRST_NICK_RULE")
	rule.position = Vector2(0.0, -10.0)
	rule.size = Vector2(body.size.x, 34.0)
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(rule, 22, UiKit.TEXT)
	body.add_child(rule)
	_first_nick_edit = LineEdit.new()
	_first_nick_edit.position = Vector2(0.0, 44.0)
	_first_nick_edit.size = Vector2(body.size.x, 76.0)
	for st: String in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiKit.WHITE
		sb.set_border_width_all(3)
		sb.border_color = Color("d6d6d6") if st != "focus" else UiKit.GREEN_DEEP
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 20.0
		sb.content_margin_right = 20.0
		_first_nick_edit.add_theme_stylebox_override(st, sb)
	_first_nick_edit.add_theme_color_override("font_color", UiKit.BTN_TEXT)
	_first_nick_edit.add_theme_color_override("font_placeholder_color", Color("b5b5b5"))
	_first_nick_edit.add_theme_color_override("caret_color", UiKit.BTN_TEXT)
	_first_nick_edit.add_theme_font_override("font", UiKit.font_bold())
	_first_nick_edit.add_theme_font_size_override("font_size", 30)
	_first_nick_edit.max_length = FIRST_NICK_MAX
	_first_nick_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_first_nick_edit.placeholder_text = tr("FIRST_NICK_PLACEHOLDER")
	_first_nick_edit.text_changed.connect(func(_t: String) -> void: _first_nick_msg.text = "")
	_first_nick_edit.text_submitted.connect(func(_t: String) -> void: _confirm_first_nick())
	body.add_child(_first_nick_edit)
	_first_nick_msg = Label.new()
	_first_nick_msg.position = Vector2(0.0, 130.0)
	_first_nick_msg.size = Vector2(body.size.x, 30.0)
	_first_nick_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_first_nick_msg, 20, UiKit.RED_TAB)
	body.add_child(_first_nick_msg)
	# 건너뛰기 = 자동 이름(냥이-XXXX) 그대로 쓴다 (2026-12-07 원더) — 다시 묻지 않는다.
	var skip := Button.new()
	skip.name = "FirstNickSkip"
	skip.text = tr("FIRST_NICK_SKIP")
	skip.size = Vector2(300.0, 80.0)
	skip.position = Vector2(body.size.x / 2.0 - skip.size.x - 12.0, 200.0)
	UiKit.btn_normal(skip, 32)
	skip.pressed.connect(_skip_first_nick)
	body.add_child(skip)
	var ok := Button.new()
	ok.text = tr("FIRST_NICK_OK")
	ok.size = Vector2(300.0, 80.0)
	ok.position = Vector2(body.size.x / 2.0 + 12.0, 200.0)
	UiKit.btn_primary(ok, 34)
	ok.pressed.connect(_confirm_first_nick)
	body.add_child(ok)


func _open_first_nick() -> void:
	if not _need_first_nick():
		return
	if _first_nick == null:
		_build_first_nick()
	_first_nick_edit.text = ""
	_first_nick_msg.text = ""
	_raise(_first_nick)
	_first_nick.visible = true
	_sync_hud()
	_first_nick_edit.grab_focus()


## 건너뛰기 — 지금의 자동 이름을 내 이름으로 정한 것으로 친다(nick_custom), 랭킹 이름은 그대로.
func _skip_first_nick() -> void:
	Sfx.play("click")
	_first_nick_edit.release_focus()
	GameState.set_nickname(GameState.display_name())
	_first_nick.visible = false
	_sync_hud()
	_refresh_currency()
	_show_toast(tr("FIRST_NICK_DONE").format({"name": GameState.display_name()}), CREAM)


func _confirm_first_nick() -> void:
	var n := _first_nick_edit.text.strip_edges()
	if n.length() < FIRST_NICK_MIN:
		Sfx.play("error")
		_first_nick_msg.text = tr("FIRST_NICK_SHORT").format({"n": FIRST_NICK_MIN})
		return
	Sfx.play("click")
	_first_nick_edit.release_focus()
	GameState.set_nickname(n)
	_first_nick.visible = false
	_sync_hud()
	_refresh_currency()
	_show_toast(tr("FIRST_NICK_DONE").format({"name": GameState.display_name()}), CREAM)
