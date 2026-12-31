extends "res://core/scripts/title.gd"
## 모바일 타이틀 — core 타이틀을 상속, 세로 화면(1080×1920) 레이아웃.
## 세로 화면은 **로비**다 (docs/systems/lobby.md, 2026-12-03): 위 고정 바(프로필 · 재화 · 설정 톱니) +
## 아래 탭 바(상점 · 대전 · 협동 · 캐릭터 · 아이템, 2026-12-09) + 가운데 다섯 페이지를 좌우로 넘긴다.
## 가로(태블릿 웹)는 예전 core 메뉴 그대로.


const BootScript := preload("res://core/scripts/boot.gd")
const TextFit := preload("res://core/scripts/text_fit.gd")  # 세로 글자 자동 맞춤 (docs/art/ui_spacing.md 6절)
## 업적 화면은 모바일에만 있다 — 스팀은 오버레이가 그 일을 한다.
const MEADOW_ACHV := preload("res://mobile/ui/meadow_achievements.gd")
const ACHV_PANEL := preload("res://mobile/ui/achievements_panel.gd")
const WEAPON_PANEL := preload("res://mobile/ui/weapon_panel.gd")  # 냥이 무기 (docs/systems/weapons.md)
const UPGRADE_SHOW := preload("res://mobile/ui/upgrade_show.gd")
const RANK_BOARD := preload("res://mobile/ui/rank_board.gd")
const PROFILE_POPUP := preload("res://mobile/ui/profile_popup.gd")
const SHOP_PAGE := preload("res://mobile/ui/shop_page.gd")
const LOBBY_PAGER := preload("res://mobile/ui/lobby_pager.gd")
const LOBBY_TABS := preload("res://mobile/ui/lobby_tabs.gd")
const LOBBY_RAIL := preload("res://mobile/ui/lobby_rail.gd")
const SOLO_RANK := preload("res://mobile/ui/solo_rank_view.gd")
const SoloRecord := preload("res://mobile/coop/solo_record.gd")
const MODE_INFO := preload("res://mobile/ui/multi_mode_info.gd")
const COOP_SCENE := "res://mobile/coop/coop_main.tscn"

var _achv: Control
var _wpn: Control  # 무기 화면
var _wpn_btn: Button
var _wpn_face: Control
var _rank_board: Control  # 세로 랭킹 팝업 본문 (rank_board.gd)
var _profile: Control  # 프로필 팝업 (profile_popup.gd) — 위 바 프로필 카드 · 랭킹 줄 (docs/systems/profile.md)
var _shop: Control  # 상점 (로비 첫 탭 · 재화 [+])

# --- 로비 -------------------------------------------------------------------------
## 2026-12-09 원더 "하단 메뉴는 상점, 대전, 협동, 캐릭터, 아이템으로" — 예전 플레이 탭(무대 냥이 + 카드)과
## 뽑기 탭은 없앴다. 냥이 뽑기는 캐릭터 탭의 갈래, 무기 관리·장착·뽑기는 아이템 탭이다 (docs/systems/lobby.md).
## 아래 탭 (2026-12-09 원더: 상점 · 대전 · 협동 · 캐릭터 · 아이템 → 수정 "대전과 협동은 하나의 탭에서" →
## 2차 "멀티 플레이에 대전/협동을 탭으로 나누지 말고 하나로 합쳐줘").
const TAB_SHOP := 0
## 멀티 — 갈래 줄 없이 한 화면(mobile/ui/multi_lobby.gd): 트로피 카드 · 이번 주 대전 냥이 · 모드 카드 [대전 | 협동]
## (설명·보상은 아이콘 → 팝업) · [순위] = 멀티 순위 하나(대전·협동 트로피, battle_rank_view.gd).
const TAB_BATTLE := 2
const TAB_COOP := TAB_BATTLE  # 협동도 멀티 탭
const TAB_CHARS := 3
const TAB_ITEMS := 4  # 장비 관리 (mobile/ui/weapon_panel.gd)
const TAB_HOME := TAB_BATTLE  # 처음 · 뒤로가기가 돌아오는 탭 · 그 탭에서 뒤로 = 종료 확인
const TAB_PLAY := TAB_HOME  # 예전 이름
## 뽑기 — 캐릭터·장비 뽑기를 한 탭에 모았다 (2026-12-12 원더 "하단메뉴에 '뽑기' 탭을 추가하고 캐릭터, 장비 뽑기를
## 합쳐줘"). 화면 안 열 탭 한 줄 [캐릭터 뽑기 | 장비 뽑기] = _gacha_modes() (선택 뽑기는 2026-12-13 원더 지시로 뺐다).
const TAB_GACHA := 1
const TAB_KINDS: Array[String] = ["shop", "gacha", "battle", "chars", "items"]
## 위 바 ↔ 탭 페이지 첫 줄(카드 테 · 뽑기 열 탭) — docs/art/ui_spacing.md 2절 (업적 알약 PILL_GAP 과 같다).
const PAGE_AIR := 24.0
const MeadowUI := preload("res://core/scripts/meadow_ui.gd")
const MEADOW_LOBBY := preload("res://mobile/ui/meadow_lobby.gd")
const MULTI_LOBBY := preload("res://mobile/ui/multi_lobby.gd")
const BATTLE_INFO := preload("res://mobile/battle/battle_reward_info.gd")
const BATTLE_RANK := preload("res://mobile/battle/battle_rank_view.gd")
const MAIL_BOX := preload("res://mobile/mail/mail_box.gd")
const MAIL_POPUP := preload("res://mobile/ui/mail_popup.gd")
const ATTEND_POPUP := preload("res://mobile/ui/attend_popup.gd")
const UPDATE_POPUP := preload("res://mobile/ui/update_popup.gd")  # 스토어 새 버전 (docs/systems/app_update.md)
const MATCHING := preload("res://mobile/battle/matching_overlay.gd")
const BATTLE_SERVER := preload("res://mobile/battle/battle_server.gd")
const BATTLE_REWARD := preload("res://mobile/battle/battle_reward.gd")
const BATTLE_RULES := preload("res://mobile/battle/battle_rules.gd")
const BATTLE_STORE := preload("res://mobile/battle/trophy_store.gd")
const INTRO_VIDEO := preload("res://mobile/ui/intro_video.gd")
const CRAZY_GAMES := preload("res://platform/crazy_games.gd")  # docs/systems/crazygames.md
const DevRun := preload("res://platform/dev_run.gd")
const TOP_H := 176.0  # 위 고정 바 높이 (안전 여백 아래) — Lv 카드(40~158) + 18
const TOP_ROW2_AIR := 16.0  # 아랫줄 재화 알약 아랫변 ↔ 위 바 아랫변 (2026-12-10)
const LOBBY_DROP := 2.0  # 페이지 본문이 위 바 바로 아래(PAGE_HEAD_H + 이 값)에서 시작
const BAR_BLUE := Color("2f86bd")
const BAR_BLUE_DEEP := Color("256f9f")
const MODE_H := 220.0  # 플레이 탭 카드 얼굴 높이 — 낮은 화면에서는 MODE_H_MIN 까지 준다
const MODE_H_MIN := 180.0
const MODE_GAP := 44.0  # 플레이 탭 카드 사이 (위아래)
## 예전 플레이 탭 카드 수 — 2026-12-09 탭 개편으로 카드는 없어졌고, 숨긴 무대 냥이 자리 계산(_compute_layout)만 쓴다.
const PLAY_CARDS := 2
const PLAY_BOTTOM := 36.0  # 모드 버튼 ↔ 탭 바
const TILE_RATIO := 1.3  # 캐릭터 카드 세로 / 가로
const PILL_GAP := 24.0  # 위 바 ↔ 업적 알약
const GEAR_SIZE := 96.0
const TOP_BTN_GAP := 12.0  # 위 바 오른쪽 [우편][설정] 사이 (2026-12-14 원더 "우편, 설정이 우측상단에")
const ENERGY_GAP := 14.0  # 프로필 얼굴 ↔ 행동력 알약 (2026-12-14 원더 "행동력은 프로필 바로 옆에")
const GEAR_PAD := 12.0  # 블록 스킨 톱니 둘레 여백 (면 안쪽)
const HUD_MARGIN_R := 24.0  # user_hud 와 같은 오른쪽 여백

var _lobby := false  # 세로 화면 = 로비
var _pager: Control  # LobbyPager
var _tabs: Control  # LobbyTabs
var _battle: Control  # 멀티 탭 (multi_lobby.gd — 대전·협동 한 화면)
var _matching: Control  # 매칭 대기 화면 — [대전 시작]을 처음 누를 때 짓는다
var _topbar: Control
var _mode_faces: Array[Control] = []
var _gacha_building := false
var _quit_pop: Control
var _gear_btn: Button
var _achv_btn: Button
var _mail_btn: Button  # 플레이 탭 위 줄 우편 버튼 (2026-12-14, docs/systems/mail.md)
var _mail_pop: Control
var _preferences: Control

func _show_preferences() -> void:
	if not _battle is MEADOW_LOBBY:
		_settings.open()
		return
	if _preferences == null:
		_preferences = preload("res://mobile/ui/meadow_settings.gd").new()
		$UI.add_child(_preferences)
		_overlays.append(_preferences)
	$UI.move_child(_preferences,-1)
	_preferences.open(_mail_btn)

var _attend_pop: Control  # 출석체크 팝업 (2026-12-14, docs/systems/attendance.md)
var _mail_poll := 0.0
var _mail_seen := -1
var _mail_count := 0
var _mail_bounce: Tween
var _energy_btn: Button  # 위 줄 행동력 알약 (2026-12-14, docs/systems/energy.md) — Lv 카드와 톱니 사이
const ENERGY_PILL := Vector2(236.0, 96.0)  # 두 줄(숫자 · 충전 시간)이 글자 단계 크기로 들어가게 [우편][설정]과 같은 96 (2026-12-22)
const ACHV_TOP := Vector2(200.0, 96.0)  # 위 바 업적 알약 — 행동력 알약 · [우편][설정]과 같은 높이 (2026-12-22)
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
	if not ScreenFit.landscape:
		TextFit.install(get_tree())  # 긴 번역이 버튼·칸 밖으로 나가지 않게 (세로만, 2026-12-17)
	super()
	BootScript.dev_platform = "mobile"  # 타이틀 복귀 시에도 모바일 유지
	# 뽑기 영상은 2026-12-07 원더 지시로 뺐다 — 일반 뽑기도 코드 연출(docs/systems/gacha.md 2.2)
	get_viewport().size_changed.connect(func() -> void: _resize_wait = RESIZE_HOLD)
	_achv = MEADOW_ACHV.new() if _lobby and not _rail() else ACHV_PANEL.new()
	if _achv is MEADOW_ACHV:
		_achv.closed.connect(_achievement_notice)
		_achv.display_requested.connect(func(id: String):
			_profile.open_display(id))
	$UI.add_child(_achv)
	if not _lobby:  # 로비에서는 아이템 탭이 짓는다 (_build_lobby)
		_wpn = WEAPON_PANEL.new()
		_wire_wpn()
		$UI.add_child(_wpn)
	if _wpn_btn != null and _wpn != null:  # 알약은 super()(_build_menu)에서 먼저 섰다 — 닫히면 장착 그림을 다시 그린다
		_wpn.closed.connect(func() -> void: _wpn_face.queue_redraw())
	_shop = SHOP_PAGE.new()
	if _lobby:
		_build_lobby()
		_push_on_lobby()
	else:
		$UI.add_child(_shop)
	# 터치 전용 화면에는 키보드 번호가 의미 없다 — "1. " 접두사 제거.
	for b: Button in [classic_btn, endless_btn]:
		var dot := b.text.find(".")
		if dot > 0:
			b.text = b.text.substr(dot + 1).strip_edges()
	_restore()
	# Prepare the play page's real glyphs and textures under the opaque web boot cover.
	# Keep splash, input routing, account requests and all popup triggers unchanged.
	if _splash and _lobby and _battle is MEADOW_LOBBY and OS.has_feature("web") and JavaScriptBridge.eval("window.catBoot?.warming?.() === true",true):
		_warm_play = true
		_pager.visible = true
		RenderingServer.frame_post_draw.connect(_finish_play_warmup, CONNECT_ONE_SHOT)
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
	if is_instance_valid(_new_cat_panel) and _new_cat_panel.is_visible_in_tree():
		_new_cat_panel.queue_redraw()
	if _lobby:
		_tick_lobby()
		_tick_tab_actor(delta)
		_tick_mail(delta)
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
	elif _wpn_open():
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
			"tab": _pager.page if _pager != null else TAB_HOME}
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
## 2026-12-24 원더 "회사 로고 이후에 인트로 영상은 제외해주고 바로 게임 타이틀로": 꺼 둔다 —
## 원더휠 로고 다음 곧바로 Sky Race 타이틀. 영상 파일은 빌드에서도 뺐다(tools/build_excludes.py INTRO).
## 다시 켜려면 INTRO_ENABLED 를 true 로 하고 그 제외 줄도 지운다. tests/ 는 `-- --intro` 로 여전히 틀 수 있다.
## docs/systems/intro.md 0절
const INTRO_ENABLED := false

func _intro_on() -> bool:
	if not INTRO_ENABLED and not ("--intro" in OS.get_cmdline_user_args()):
		return false
	return _video_on("--intro")


## 영상 연출을 켜나 — 세로 화면만. tests/ 실행은 `on_flag` 를 줘야 켜지고, `--no-video` 는 늘 끈다.
func _video_on(on_flag: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--no-video" in args or vw >= vh or CRAZY_GAMES.on():  # CrazyGames 빌드는 인트로 영상을 빼고 낸다
		return false
	return on_flag in args or not DevRun.offline()


func _play_intro() -> void:
	var iv: CanvasLayer = INTRO_VIDEO.new()
	add_child(iv)
	iv.start()  # 못 열면 스스로 사라진다 — 타이틀이 바로 보인다


static func set_return_tab(i: int) -> void:
	return_tab = i


## 판을 마치고 열 로비 탭을 이름으로 ("battle" · "coop" — 둘 다 멀티 탭).
static func set_return_kind(kind: String) -> void:
	match kind:
		"battle", "coop":
			return_tab = TAB_BATTLE
		_:
			return_tab = TAB_KINDS.find(kind)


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
				_lobby_goto(return_tab, false)  # 대전·협동을 마치고 오면 멀티 탭
				_battle_rewards.call_deferred()
				if Engine.has_meta("battle_rematch"):  # 네트워크 대전 [다시 대전] — 곧바로 다시 찾는다
					Engine.remove_meta("battle_rematch")
					_open_matching.call_deferred()
				elif Engine.has_meta("coop_rematch"):  # 협동 [다시 도전] — 동료를 곧바로 다시 찾는다 (2026-12-10)
					Engine.remove_meta("coop_rematch")
					_resume_survival_room.call_deferred()
				if Bm.out_mode >= 0:  # 다시 하려는데 오늘 판이 없다 — 그 모드의 충전 창 (play_limit.md)
					_open_plays_pop.call_deferred(Bm.out_mode)
					Bm.out_mode = -1
		return_tab = -1
		return
	if str(r.page) == "splash":
		return
	_set_splash(false)
	if _lobby:
		_lobby_goto(int(r.get("tab", TAB_HOME)), false)
		_set_gacha_tab(int(r.gacha))
		if GameState.is_unlocked(str(r.cat)):
			_char_view = str(r.cat)
			_refresh_char_page()
	match str(r.page):
		"settings":
			_show_preferences()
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
	if _store != null:
		_store.change(2 if kind=="gold" else 1)
		return
	_shop.open(tab)


func extra_page_open() -> bool:
	return not _lobby and _shop != null and _shop.visible


func _open_wpn() -> void:
	$UI.move_child(_wpn, -1)  # 메뉴 위로
	_wpn.open()


var _pending_badge := 0
var _animate_notice := false
var _notice_tween: Tween

func _achievement_notice() -> void:
	var count := Achv.claimable_count()
	if count > _pending_badge:
		_animate_notice = true
	_pending_badge = count
	if count == 0:
		_animate_notice = false
	if not _animate_notice or not _achv_btn.is_visible_in_tree() or (_achv != null and _achv.visible):
		return
	_animate_notice = false
	if _notice_tween:
		_notice_tween.kill()
	_achv_btn.pivot_offset = _achv_btn.size/2
	_notice_tween = _achv_btn.create_tween()
	_notice_tween.tween_property(_achv_btn,"scale",Vector2.ONE*1.09,0.14)
	_notice_tween.tween_property(_achv_btn,"scale",Vector2.ONE,0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _open_achv() -> void:
	$UI.move_child(_achv, -1)  # 메뉴 위로
	if _achv is MEADOW_ACHV:
		_achv.energy_target = _energy_btn
		_achv.can_target = _achv_btn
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
	var t := sa.x + TOP_H
	if _user_hud != null and _user_hud.row2_bottom() > 0.0:
		t = maxf(t, _user_hud.row2_bottom() + TOP_ROW2_AIR)  # 아랫줄 코인·캔 알약까지 바 안에
	return t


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
		# 뽑기 열 탭은 위 바 아래 PAGE_AIR 에서 시작한다 (캐릭터 본문 자리는 _char_body_rect)
		return _lobby_top() + (PAGE_AIR - PAGE_HEAD_H if _gacha_building else LOBBY_DROP - TOP_H)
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
		if _wide() or GameState.MYCAT_HIDDEN:  # 위 바 바로 아래부터 (탭 줄을 그리지 않는다)
			var up := r.position.y - (_lobby_top() + PAGE_AIR + rim[1])
			r.position.y -= up
			r.size.y += up
	return r


## 뽑기 페이지 — 탭 바 위까지만 쓰고, 화면 이름(탭 이름이 대신한다)은 뺀다.
func _build_gacha() -> void:
	if not _lobby:
		super()
		return
	sa.y += _bar_cut()
	_gacha_building = true
	super()
	_gacha_building = false
	sa.y -= _bar_cut()
	for c in _gacha.get_children():
		if c is Label and (c as Label).text == tr("GACHA_TITLE"):
			(c as Label).visible = false


## 로비 뽑기 탭의 열 — 캐릭터(골드, 주간 냥이) · 장비(캔) (2026-12-13 원더 "캐릭터 선택뽑기 제거",
## "장비 뽑기는 통조림으로만"). 예전 세로 아닌 메뉴는 core 그대로.
func _gacha_modes() -> Array[int]:
	var m := super()
	if _lobby:
		m.erase(GameState.GACHA_PICK)
		m.append(GameState.GACHA_GEAR)
	return m


func _gacha_tab_name(mode: int) -> String:
	if _lobby and mode == GameState.GACHA_RANDOM:
		return tr("LOBBY_SUB_CHAR_GACHA")
	return super(mode)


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
	return clampf((room - MODE_GAP * (PLAY_CARDS - 1)) / PLAY_CARDS - _slot_extra(), MODE_H_MIN, MODE_H)


## 카드 하나에서 얼굴 말고 더 드는 높이 — 카드 두께.
func _slot_extra() -> float:
	return UiKit.BEVEL


## 카드 하나 (얼굴 + 두께) 높이.
func _slot_h() -> float:
	return _mode_h() + _slot_extra()


## 플레이 탭 카드 자리 — 탭 바 바로 위, 폭을 다 쓴다 (PLAY_CARDS 장).
func _play_rect() -> Rect2:
	if not _portrait():
		return super()
	var w := minf(vw - 80.0, 920.0)
	var h := _slot_h() * PLAY_CARDS + MODE_GAP * (PLAY_CARDS - 1)
	if _wide():  # 가로: 화면 오른쪽 절반 가운데 (왼쪽 절반은 무대 냥이)
		w = minf(vw * 0.5 - 60.0, 920.0)
		var top := _lobby_top() + 30.0
		var y2 := top + maxf(0.0, (_lobby_bottom() - PLAY_BOTTOM - top - h) / 2.0)
		return Rect2(vw * 0.5 + (vw * 0.5 - w) / 2.0 - 20.0, y2, w, h)
	var y := _lobby_bottom() - PLAY_BOTTOM - h
	return Rect2((vw - w) / 2.0, y, w, h)


## 플레이 탭 카드 i (0 냥이 협동 · 1 냥이 대전) 자리.
func _mode_rect(i: int) -> Rect2:
	var r := _play_rect()
	var h := _mode_h()
	return Rect2(r.position.x, r.position.y + i * (_slot_h() + MODE_GAP), r.size.x, h)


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


# --- 플레이 페이지 (무대 냥이 · [냥이 대전] 카드) -----------------------------------


func _build_menu() -> void:
	if not _portrait():
		super()
		return
	# 2026-12-09 원더 "하단 메뉴는 상점, 대전, 협동, 캐릭터, 아이템" — 플레이 탭(무대 냥이 + 모드 카드)을 뺐다.
	# 무대 냥이·좌석 버튼은 core 가 여기저기서 부르므로 지우지 않고 숨긴 그릇에 둔다 (_build_lobby).
	_mode_faces.clear()
	_stage_cat = Control.new()
	_stage_cat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_cat.draw.connect(_draw_seats)
	$UI.add_child(_stage_cat)
	_menu_nodes.append(_stage_cat)
	_build_corner_buttons()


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
	_profile.nickname_updated.connect(func() -> void:
		_refresh_currency()
		if _ranks.visible:
			_refresh_rank_list())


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


## 톱니 자리를 HUD 를 지을 때 바로 비워 둔다 — 재화 알약이 아랫줄로 가는지가 정해져야 위 바 높이(_lobby_top)가
## 캐릭터 페이지를 짓기 전에 맞는다 (2026-12-10).
func _build_user_hud() -> void:
	super()
	# 2026-12-13 UI 개선 시안(원더 "시안이랑 맞게"): 세로 로비도 톱니를 위 줄 오른쪽 끝으로 — 12-10 의
	# '아래 탭 바 오른쪽 끝'을 되돌렸다 (탭 바는 다섯 칸 균등)
	_user_hud.reserve_right = _top_reserve()
	if not _rail():
		# 2026-12-14 원더 "우편, 설정이 우측상단에 있으면 좋을것 같은데. 재화 UX 영역때문에 공간이 안나오고 있어":
		# 위 바 = [프로필 얼굴][행동력][골드/캔 작게 위아래][우편][설정] (행동력은 원더 "프로필 바로 옆에", 같은 날 2차).
		_user_hud.stack_wallet = false  # 2026-12-14 3차: 탭마다 행동력 또는 재화 하나만 서서 자리가 넉넉하다 — 큰 알약 한 줄
		_user_hud.compact_card = true  # 2026-12-14 원더: 닉네임 빼고 큰 얼굴 + 경험치 원 게이지 + 레벨 배지


## 위 바 오른쪽 [우편][설정] 자리 — 재화 알약은 그 왼쪽에서 끝난다.
func _top_reserve() -> float:
	return GEAR_SIZE + 14.0 + ((GEAR_SIZE + TOP_BTN_GAP) if MAIL_BOX.shown() else 0.0)


## 위 바 톱니(설정) + 대전 탭 왼쪽 위 업적 알약.
func _build_corner_buttons() -> void:
	var top := 40.0 + sa.x  # user_hud 의 Lv 카드 윗변
	_gear_btn = Button.new()
	_gear_btn.name = "SettingsGear"
	_gear_btn.size = Vector2(GEAR_SIZE, GEAR_SIZE)
	_gear_btn.position = Vector2(vw - HUD_MARGIN_R - GEAR_SIZE, top + (118.0 - GEAR_SIZE) / 2.0 - 3.0)
	_gear_btn.focus_mode = Control.FOCUS_NONE
	# 2026-12-14: 흰 빈칸으로 보이던 톱니(흰 면에 밝게 띄운 gear.svg)를 우편 버튼과 같은 노란 블록 + 그림 톱니(art_gear)로
	_style_top_btn(_gear_btn)
	var gear := Control.new()
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear.draw.connect(func() -> void:
		if _meadow_hud:
			MeadowUI.icon(gear,MeadowUI.GEAR,Rect2(23,17 + (4 if _gear_btn.button_pressed else 0),62,62))
		else:
			UiKit.draw_tex(gear, "art_gear.png", _top_btn_icon(_gear_btn).grow(6.0)))  # 그림 여백이 커서 조금 키운다
	_gear_btn.add_child(gear)
	gear.pivot_offset = Vector2(54,48)
	_gear_btn.button_down.connect(func() -> void:
		gear.queue_redraw()
		if not _meadow_hud or TabMotion._skip():
			return
		var prev: Tween = gear.get_meta("turn") if gear.has_meta("turn") else null
		if prev and prev.is_valid():
			prev.kill()
		var turn := gear.create_tween().set_trans(Tween.TRANS_SINE)
		gear.set_meta("turn",turn)
		turn.tween_property(gear,"rotation",0.34,0.22).set_ease(Tween.EASE_OUT)
		turn.tween_property(gear,"rotation",0.0,0.22).set_ease(Tween.EASE_IN))
	_gear_btn.button_up.connect(gear.queue_redraw)
	_gear_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_show_preferences())
	$UI.add_child(_gear_btn)
	_menu_nodes.append(_gear_btn)
	if _user_hud != null and _rail():
		_user_hud.reserve_right = _top_reserve()  # 재화 알약이 [우편][톱니] 왼쪽에서 끝나게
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
		var ih := _achv_btn.size.y - 16.0  # 72 높이 = 56 (위 바에 설 때는 88 — 2026-12-22)
		var cy := (_achv_btn.size.y - 6.0) / 2.0 + dy  # 아래 두께 6 을 뺀 면 가운데
		if _meadow_hud:
			MeadowUI.icon(face,MeadowUI.MEDAL,Rect2(19,15+dy,67,67))
			MeadowUI.label(face,"%d/%d" % [Achv.done_count(),Achv.total()],Rect2(89,dy-1,126,95),46)
		else:
			UiKit.draw_tex(face, "art_medal.png" if not _rail() else "medal1.png", Rect2(12.0, cy - ih / 2.0, ih, ih))
			UiKit.text(face, "%d / %d" % [Achv.done_count(), Achv.total()],
				Vector2(18.0 + ih, cy + UiKit.fs(28) * 0.36), 28, UiKit.TEXT, true, 0, _achv_btn.size.x - ih - 38.0)
		if Achv.claimable_count() > 0:  # 받을 보상이 있다 — 알림 점
			var dot := Vector2(_achv_btn.size.x - 8.0, 6.0 + dy)
			face.draw_circle(dot, 15.0, UiKit.INK)
			face.draw_circle(dot, 11.0, UiKit.RED))
	Achv.changed.connect(face.queue_redraw)
	_pending_badge = Achv.claimable_count()
	Achv.changed.connect(_achievement_notice)
	_achv_btn.visibility_changed.connect(_achievement_notice)
	_animate_notice = _pending_badge > 0
	_achievement_notice.call_deferred()
	_achv_btn.add_child(face)
	_achv_btn.button_down.connect(face.queue_redraw)
	_achv_btn.button_up.connect(face.queue_redraw)
	_achv_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_achv())
	$UI.add_child(_achv_btn)
	_menu_nodes.append(_achv_btn)


## 위 바 오른쪽 [우편][설정] 버튼 모양 — 노란 블록 (글자 없음, 가운데 그림).
func _style_top_btn(b: Button) -> void:
	UiKit.style_button(b, UiKit.YELLOW if UiKit.jelly_on() else UiKit.WHITE, UiKit.BLUE_DEEP,
			UiKit.TEXT, 30, 36, true, 4, 6)


## 위 바 버튼 안 그림 자리 — 면(테·아래 두께 뺀 곳) 가운데, 누르면 4 내려앉는다.
func _top_btn_icon(b: Button) -> Rect2:
	var dy := 4.0 if b.is_pressed() else 0.0
	var f := Rect2(Vector2.ZERO, b.size)
	if UiKit.jelly_on() and UiKit.rimmed():
		f = UiKit.skin_face("btn_yellow", f)
	var d := minf(f.size.x, f.size.y) - GEAR_PAD
	return Rect2(f.get_center() - Vector2(d, d) / 2.0 + Vector2(0.0, dy), Vector2(d, d))


## 위 줄 행동력 알약: [번개 냥이] `7/10` + 아래 작은 `+1 12:34`(가득이면 `가득`). 누르면 행동력 창.
## 자리: 톱니 왼쪽 16 · 위 줄 Lv 카드 높이 가운데. 세로 로비만(가로 레일은 위 줄에 지갑이 있다).
func _build_energy_pill() -> void:
	if _rail() or not Bm.plays_on():
		return
	_energy_btn = Button.new()
	_energy_btn.name = "EnergyPill"
	_energy_btn.size = ENERGY_PILL
	var card: Rect2 = _user_hud.rect()
	_energy_btn.position = Vector2(card.end.x + ENERGY_GAP, card.get_center().y - ENERGY_PILL.y / 2.0 - 3.0)
	_energy_btn.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(_energy_btn, UiKit.WHITE, UiKit.BLUE_DEEP, UiKit.TEXT, 30, 36, true, 4, 6)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var dy := 4.0 if _energy_btn.is_pressed() else 0.0
		var f := Rect2(Vector2.ZERO, _energy_btn.size)
		if UiKit.jelly_on() and UiKit.rimmed():
			f = UiKit.skin_face(UiKit.skin_opt("pill_gold"), f)
		if _meadow_hud:
			var next := Bm.energy_next_sec()
			MeadowUI.icon(face,MeadowUI.BOLT,Rect2(18,14+dy,67,67))
			var qty := "%d/%d" % [Bm.energy(),Bm.ENERGY_MAX]
			MeadowUI.label(face,qty,Rect2(86,dy-1,122,95 if next<=0 else 65),46 if next<=0 else 41,UiKit.RED if Bm.energy()<Bm.ENERGY_COST else MeadowUI.NAVY)
			if next > 0:
				MeadowUI.label(face,"+1 "+_clock(next),Rect2(81,53+dy,137,38),29)
			return
		var d := minf(f.size.y + 4.0, 72.0)
		UiKit.draw_tex(face, "art_energy.png", Rect2(f.position.x + 4.0, f.get_center().y - d / 2.0 + dy, d, d))
		var x := f.position.x + 10.0 + d
		var room := f.end.x - 10.0 - x
		var e := Bm.energy()
		# 두 줄을 그려지는 글자 크기(UiKit.fs — 2026-12-19 글자 단계로 아래 줄이 18 → 36 화면 px)로 쌓는다.
		# 예전엔 줄 자리를 박아 두어 `7/10` 과 `가득` 이 겹쳤다 (2026-12-22 플레이 탭 UI/UX).
		var a := UiKit.fs(30) * 0.72  # 글자 윗변 ~ 기준선 (숫자·한글 높이)
		var b := UiKit.fs(18) * 0.72
		var top_y := (_energy_btn.size.y - 6.0 - a - 6.0 - b) / 2.0 + dy  # 아래 두께 6 을 뺀 면 가운데
		UiKit.text(face, "%d/%d" % [e, Bm.ENERGY_MAX], Vector2(x, top_y + a), 30,
				UiKit.RED if e < Bm.ENERGY_COST else UiKit.TEXT, true, 0, room)
		var nxt := Bm.energy_next_sec()
		var sub := tr("ENERGY_PILL_FULL") if nxt <= 0 else "+1 " + _clock(nxt)
		UiKit.text(face, sub, Vector2(x, top_y + a + 6.0 + b), 18, UiKit.DESC_INK, true, 0, room))
	_energy_btn.add_child(face)
	_energy_btn.button_down.connect(face.queue_redraw)
	_energy_btn.button_up.connect(face.queue_redraw)
	Bm.changed.connect(face.queue_redraw)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(face.queue_redraw)
	_energy_btn.add_child(t)
	_energy_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		open_energy_pop())
	_topbar.add_child(_energy_btn)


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
	_pager.setup(TAB_KINDS.size(), Vector2(vw, vh), TAB_HOME)
	_pager.swipe_rect = Rect2(0.0, _lobby_top(), vw, _lobby_bottom() - _lobby_top())
	_pager.blocked = _covering_page
	_pager.page_changed.connect(_on_lobby_page)
	# 0 상점
	_shop.attend_pressed.connect(_open_attend)
	_shop.lobby_top = _lobby_top() + 14.0
	_shop.lobby_bottom = _page_bottom()
	_pager.slots[TAB_SHOP].add_child(_shop)
	_shop.open()
	# 1 멀티 — 대전·협동 한 화면 (2026-12-09 원더 "탭으로 나누지 말고 하나로 합쳐줘"): 트로피 카드 · 이번 주 대전
	# 냥이 · 모드 카드 두 장(설명·보상 아이콘 → 팝업) · [순위] = 멀티 순위 하나. 위 줄 왼쪽 = 업적 알약.
	var play_slot: Control = _pager.slots[TAB_BATTLE]
	var meadow := vh > vw and not MULTI_LOBBY.BATTLE_ON and not CRAZY_GAMES.on()
	_battle = MEADOW_LOBBY.new() if meadow else MULTI_LOBBY.new()
	_battle.name = "MultiLobby"
	_battle.view = Vector2(vw, vh)
	_battle.top = _play_top()
	_battle.bottom = _page_bottom()
	play_slot.add_child(_battle)
	_battle.battle_pressed.connect(_open_matching)
	_battle.coop_pressed.connect(_start_coop)
	_battle.solo_pressed.connect(_start_solo)
	_battle.character_pressed.connect(func() -> void: _lobby_goto(TAB_CHARS))
	_battle.friend_pressed.connect(func() -> void: _open_friend(""))
	if CRAZY_GAMES.on() and not CrazyGames.invite_requested.is_connected(_on_cg_invite):
		CrazyGames.invite_requested.connect(_on_cg_invite)
	# 설명 팝업(모드마다 내용) · 보상 팝업(대전·협동 같은 보상 — battle_reward_info 하나) — 다른 BM 팝업과 같은 층
	if meadow:
		var guide := preload("res://mobile/ui/meadow_survival.gd").new()
		guide.name = "SurvivalGuide"
		$UI.add_child(guide)
		_overlays.append(guide)
		_battle.info_pressed.connect(func(_mode: String): guide.open(false))
		_battle.reward_pressed.connect(func(_mode: String): guide.open(true))
		guide.mail_pressed.connect(func():
			if _mail_pop != null:
				guide.hide()
				_mail_pop.hidden.connect(guide.resume,CONNECT_ONE_SHOT)
				_open_mail())
	else:
		var mode_info := MODE_INFO.new()
		mode_info.name = "MultiModeInfo"
		$UI.add_child(mode_info)
		_overlays.append(mode_info)
		_battle.info_pressed.connect(mode_info.open)
		var info := BATTLE_INFO.new()
		info.name = "BattleRewardInfo"
		$UI.add_child(info)
		_overlays.append(info)
		_battle.reward_pressed.connect(func(_mode: String) -> void: info.open())
	# 멀티 순위 팝업 — 대전·협동 트로피 하나, 상위권 + 내 위아래만. 줄을 누르면 프로필 팝업 위로.
	if meadow:
		var board := preload("res://mobile/ui/meadow_rank.gd").new()
		board.name = "MeadowRank"
		$UI.add_child(board)
		_overlays.append(board)
		_battle.rank_pressed.connect(board.open.bind(true))
		_battle.solo_rank_pressed.connect(board.open.bind(false))
		board.profile_pressed.connect(func(entry: Dictionary) -> void:
			if _profile != null:
				_profile.open_user(entry))
	else:
		var rank_view := BATTLE_RANK.new()
		rank_view.name = "BattleRankView"
		$UI.add_child(rank_view)
		_overlays.append(rank_view)
		_battle.rank_pressed.connect(rank_view.open)
		rank_view.profile_pressed.connect(func(entry: Dictionary) -> void:
			if _profile != null:
				_profile.open_user(entry))
		# 싱글 무한모드 최고 층수 순위 (solo_endless.md 2절)
		var solo_rank := SOLO_RANK.new()
		solo_rank.name = "SoloRankView"
		$UI.add_child(solo_rank)
		_overlays.append(solo_rank)
		_battle.solo_rank_pressed.connect(solo_rank.open)
		solo_rank.profile_pressed.connect(func(entry: Dictionary) -> void:
			if _profile != null:
				_profile.open_user(entry))
	SoloRecord.submit()  # 지난 판에 못 올린 기록
	if not meadow:
		_flow_bgs.append(_battle)
	_reparent(_achv_btn, play_slot)
	_achv_btn.position = Vector2(52.0, _lobby_top() + PILL_GAP + 14.0)
	_battle.achv = _achv_btn  # 시안 배치(세로 서바이벌 한 장)면 위 줄 [트로피][업적][순위] 가운데로 (2026-12-13)
	_build_mail(play_slot)
	_build_attend()
	_battle.refresh()
	if _dev != null:  # [개발용] DEV 버튼 — 멀티 페이지 위 줄 가운데
		for n: Control in _menu_nodes:
			if n is Button and (n as Button).text == "DEV":
				_reparent(n, _pager.slots[TAB_BATTLE])
				n.position = Vector2((vw - n.size.x) / 2.0, _lobby_top() + PILL_GAP + 14.0)
	# 무대 냥이·좌석 버튼 — 플레이 탭이 없어져 숨긴 그릇에 둔다 (core 가 부르는 곳이 남아 있다)
	var hold := Control.new()
	hold.name = "RetiredStage"
	hold.visible = false
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(hold)
	for n: Control in [_stage_cat, _seat_btn]:
		if n != null:
			_reparent(n, hold)
	play_slot.move_child(_achv_btn, -1)
	if _mail_btn != null:
		play_slot.move_child(_mail_btn, -1)
	# 3 캐릭터 · 1 뽑기 — core 가 지은 페이지를 옮겨 담는다.
	var chars_slot: Control = _pager.slots[TAB_CHARS]
	_reparent(_chars, chars_slot)
	(_chars.get_meta("back") as Control).visible = false
	_pick_seat = true
	_char_view = _first_unlocked(GameState.selected_cat)
	_refresh_char_page()
	_chars.visible = true
	if meadow and GameState.MYCAT_HIDDEN:
		_chars.hide()
		_book = CAT_BOOK.new()
		chars_slot.add_child(_book)
		_book.setup(self,Vector2(vw,vh),sa.x,_lobby_bottom())
	if GameState.MYCAT_HIDDEN:  # 탭이 하나뿐이면 탭 줄을 보이지 않는다 (2026-12-03)
		for t in _char_tabs:
			t.visible = false
	_soft_scrollbar(_char_scroll)
	_reparent(_gacha, _pager.slots[TAB_GACHA])
	_gacha.visible = true
	_odds.random_name = "LOBBY_SUB_CHAR_GACHA"  # 열 탭 이름과 같게
	(_gacha.get_meta("back") as Control).visible = false
	_refresh_gacha()
	# 4 장비 — 무기 화면을 탭 안에 짓는다 (docs/systems/weapons.md 7절)
	var items_slot: Control = _pager.slots[TAB_ITEMS]
	_wpn = WEAPON_PANEL.new()
	_wpn.name = "ItemsPage"
	_wpn.content_top = _lobby_top() + PAGE_AIR
	_wpn.content_bottom = _page_bottom()
	_wire_wpn()
	items_slot.add_child(_wpn)
	if meadow:
		_wpn.use_meadow(_lobby_bottom())
		_wpn.book.wallet_host = self
		_gacha.hide()
		_draw_book = preload("res://mobile/ui/meadow_draw.gd").new()
		_pager.slots[TAB_GACHA].add_child(_draw_book)
		_draw_book.setup(self,Vector2(vw,vh),sa,_lobby_bottom())
		wallet_install()
		_shop.hide()
		_store = preload("res://mobile/ui/meadow_shop.gd").new()
		_pager.slots[TAB_SHOP].add_child(_store)
		_store.setup(self,Vector2(vw,vh),sa,_lobby_bottom())
	# 위 고정 바 (HUD 카드 · 재화는 user_hud 층이 그 위에 그린다) + 톱니
	_topbar = Control.new()
	_topbar.name = "TopBar"
	_topbar.size = Vector2(vw, _lobby_top())
	_topbar.mouse_filter = Control.MOUSE_FILTER_STOP
	_topbar.draw.connect(_draw_topbar)
	$UI.add_child(_topbar)
	$UI.move_child(_topbar, _pager.get_index() + 1)
	_reparent(_gear_btn, _topbar)  # 가로 레일·세로 로비 모두 위 줄 오른쪽 끝 (2026-12-13)
	_style_top_btn(_gear_btn)  # 톱니는 스킨이 서기 전(_ready)에 지어져 흰 면이 됐다 — 여기서 다시 입힌다
	if _mail_btn != null:  # 우편은 톱니 바로 왼쪽 (2026-12-14 원더 — 플레이 탭 위 줄에서 옮김)
		_reparent(_mail_btn, _topbar)
		_mail_btn.size = Vector2(GEAR_SIZE, GEAR_SIZE)
		_mail_btn.position = _gear_btn.position - Vector2(TOP_BTN_GAP + GEAR_SIZE, 0.0)
	_build_energy_pill()
	# 업적 알약도 위 바로 (2026-12-22 원더 "플레이탭 ui/ux 개선해줘"): 혼자 한 줄을 차지하던 알약을 [우편] 왼쪽에 세우고
	# 그 줄 높이를 카드에 돌려준다. 플레이 탭에서만 보인다(_sync_hud — 다른 탭은 그 자리에 골드·캔). docs/systems/lobby.md 10-0절.
	if not _rail() and not MULTI_LOBBY.BATTLE_ON:
		_reparent(_achv_btn, _topbar)
		_achv_btn.size = ACHV_TOP
		var right: Control = _mail_btn if _mail_btn != null else _gear_btn
		_achv_btn.position = Vector2(right.position.x - TOP_BTN_GAP - ACHV_TOP.x,
				right.position.y + (GEAR_SIZE - ACHV_TOP.y) / 2.0)
		_battle.achv = null
		_battle.refresh()
	# 아래 탭 바
	_tabs = LOBBY_RAIL.new() if _rail() else LOBBY_TABS.new()
	if meadow:
		_tabs.meadow_index = TAB_BATTLE
	_tabs.name = "TabBar"
	_tabs.kinds = TAB_KINDS
	_tabs.labels.assign([tr("MENU_BTN_STORE"), tr("LOBBY_TAB_GACHA"), tr("LOBBY_TAB_MULTI"),
			tr("LOBBY_TAB_CHARS"), tr("LOBBY_TAB_ITEMS")])
	_tabs.badge = tab_badge
	_tabs.draw_icon = _draw_tab_icon
	_tabs.bottom_inset = sa.y
	_tabs.at = TAB_HOME
	$UI.add_child(_tabs)
	$UI.move_child(_tabs, _topbar.get_index() + 1)
	if _rail():  # 왼쪽 세로 레일 — UI 층이 레일 폭만큼 밀려 있어 x 는 음수
		_tabs.position = Vector2(-LOBBY_RAIL.W, 0.0)
		_tabs.size = Vector2(LOBBY_RAIL.W, vh)
	else:
		_tabs.position = Vector2(0.0, _lobby_bottom())
		_tabs.size = Vector2(vw, LOBBY_TABS.BAR_H + sa.y)
		# (2026-12-10 원더 결정 '톱니 = 아래 탭 바 오른쪽 끝'은 12-13 시안 적용으로 위 줄 오른쪽으로 옮겼다)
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


## 멀티 탭 화면의 윗변 — 위 바 아래 (갈래 줄이 없다. 업적 알약 · [순위] 줄이 화면 안 맨 위).
func _play_top() -> float:
	return _lobby_top() + PILL_GAP


func _refresh_play_sub() -> void:
	_battle_rewards()
	_battle.refresh()
	_pull_battle_trophy()  # 트로피는 대전·협동이 함께 — 서버 값으로
	_achv_btn.queue_redraw()


## 장비를 뽑았다 — 장비 관리 화면(단계·장착)을 다시 그린다.
func _on_gear_pulled() -> void:
	if _wpn != null:
		_wpn.refresh()
	if _tabs != null:
		_tabs.queue_redraw()


## 업그레이드 연출 (2026-12-12 원더) — 냥이·장비가 같은 화면(upgrade_show.gd)을 쓴다. 정보 팝업 위에 뜨고,
## 닫히면 이미 새 단계로 바뀐 팝업이 보인다.
func _play_upgrade(kind: String, id: String, lv: int) -> void:
	if _upg_show == null:
		_upg_show = UPGRADE_SHOW.new()
		_upg_show.name = "UpgradeShow"
		$UI.add_child(_upg_show)
		_overlays.append(_upg_show)
	_raise(_upg_show)
	_upg_show.play(kind, id, lv)


## 장비 화면 잇기 (2026-12-11): 정보 팝업은 타이틀 팝업 틀(_make_overlay — 딤·✕·유저 HUD 숨김)로 짓고,
## 업그레이드하면 연출을 띄우고 탭 알림 점을 갱신한다.
func _wire_wpn() -> void:
	_wpn.overlay_maker = _make_overlay
	_wpn.gacha_wanted.connect(func() -> void:
		_open_gacha()
		_set_gacha_tab(_gacha_modes().find(GameState.GACHA_GEAR)))
	_wpn.notice.connect(_upg_toast)
	GameState.wallet_changed.connect(_on_wallet_upg)
	_wpn.upgraded.connect(func(id: String, lv: int) -> void:
		_play_upgrade("gear", id, lv)
		if _tabs != null:
			_tabs.queue_redraw())


## 골드가 바뀌면 업그레이드 가능 여부(카드 + 골드)가 바뀐다 — 탭 알림 점·열린 팝업의 골드 값 색을 다시 그린다.
func _on_wallet_upg() -> void:
	if _tabs != null:
		_tabs.queue_redraw()
	if _char_pop != null and _char_pop.visible:
		_refresh_char_page()
	if _wpn != null and _wpn.pop_open():
		_wpn.refresh()


## 업그레이드 팝업 위 한 줄 알림 (골드 부족) — 토스트를 팝업 위로 올려 띄운다.
func _upg_toast(text: String) -> void:
	_raise(_toast)
	_show_toast(text, Color(1.0, 0.55, 0.5))


## 아이템 탭 말고 예전처럼 덮는 무기 화면이 떠 있나 (가로 태블릿 메뉴).
func _wpn_open() -> bool:
	return _wpn != null and _wpn.visible and _wpn.content_top < 0.0


## [같이 오르기 시작] — 동료 찾기(실매칭, 10초 안에 안 차면 빈자리는 AI — 2026-12-10 원더 "협동모드도 멀티플레이로
## 매칭") → 협동 판(mobile/coop/coop_main.gd). 판이 끝나면 멀티 탭으로 돌아온다.
func _start_coop() -> void:
	Sfx.play("click")
	# 하루 플레이 횟수 (2026-12-13 원더, docs/systems/play_limit.md) — 남은 판이 없으면 대기룸 대신 충전 창.
	# 판은 대기룸에서 판이 잡힐 때 쓴다(matching_overlay._on_matched) — 방에서 그냥 나가면 쓰지 않는다.
	if not Bm.play_ok(Bm.PLAY_MULTI):
		_open_plays_pop(Bm.PLAY_MULTI)
		return
	if Engine.has_meta("coop_setup"):
		Engine.remove_meta("coop_setup")
	set_return_kind("coop")
	_open_matching(true)


## [싱글 무한모드] — 매칭 없이 바로 혼자 하는 판 (docs/systems/solo_endless.md). 끝나면 멀티 탭.
## 하루 3판(2026-12-13 원더, play_limit.md) — 시작할 때 한 판을 쓰고, 없으면 충전 창.
func _start_solo() -> void:
	if has_node("GameLoading"):
		return  # 로딩 전환 중 — 두 번 눌러 판을 두 개 쓰지 않게
	if not Bm.use_play(Bm.PLAY_SINGLE):
		_open_plays_pop(Bm.PLAY_SINGLE)
		return
	set_return_kind("coop")
	Engine.set_meta("coop_setup", (load("res://mobile/coop/solo_rules.gd") as GDScript).call("setup"))
	_load_game(COOP_SCENE)  # Sky Race 로딩 전환 (sky_race_title.md 4절)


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
		if _wpn_open():
			_wpn.close()
		if _modes != null and _modes.visible:
			_modes.visible = false
	_pager.goto(i, animate)


## 탭에 들어설 때 그 페이지를 새로 그린다 (넘기기를 시작하는 순간 — 미끄러지는 동안 이미 맞다).
func _on_lobby_page(i: int) -> void:
	_settled_tab = -1
	wallet_page(i)
	if _store!=null and i!=TAB_SHOP:
		_store.from_energy = false
	match i:
		TAB_SHOP:
			if _store != null:
				_store.change(0)
			else:
				_shop.open()
		TAB_BATTLE:
			_refresh_play_sub()
		TAB_CHARS:
			if _book != null:
				_book.enter()
			_char_view = _first_unlocked(GameState.selected_cat)
			_refresh_char_page()
		TAB_GACHA:
			_refresh_gacha()
		TAB_ITEMS:
			_wpn.refresh()
	_tabs.queue_redraw()


## 로비 위를 다른 화면이 덮고 있나 — 그동안 넘기기·탭 바를 멈춘다.
func _covering_page() -> bool:
	if _splash or _settings_open() or (_achv != null and _achv.visible) \
			or _wpn_open() or (_wpn != null and _wpn.result_open()) \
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
var _warm_play := false
func _finish_play_warmup() -> void:
	_warm_play = false
	if _splash and is_instance_valid(_pager):
		_pager.visible = false
	JavaScriptBridge.eval("window.catBoot?.warmed?.()",true)

var _settled_tab := -1
const TabMotion := preload("res://core/scripts/ui_motion.gd")

func _tick_tab_actor(delta: float) -> void:
	if _pager == null or not _battle is MEADOW_LOBBY or _splash or _pager.moving():
		return
	var page: int = _pager.page
	if absf(_pager.position_pages()-page)>0.01 or _covering_page():
		return
	var entered := _settled_tab != page
	_settled_tab = page
	if page == TAB_BATTLE:
		_battle.tick_actor(delta,entered,TabMotion._skip())
	elif entered and not TabMotion._skip():
		if page == TAB_CHARS and _book != null:
			_book.pet()
		elif page == TAB_GACHA and _draw_book != null:
			_draw_book.jostle()

func _tick_lobby() -> void:
	if _pager == null:
		return
	var full := _splash or _settings_open() or (_achv.visible and not _achv is MEADOW_ACHV) or _wpn_open() or _modes.visible
	_pager.visible = _warm_play or not full or (_modes.visible and not _splash)
	_topbar.visible = not full or (_settings_open() and not _splash and not _achv.visible and not _wpn_open())
	if _topbar.visible and _settings_open() and _topbar.get_index() < _settings.get_index():
		$UI.move_child(_topbar, _settings.get_index())  # 설정 화면 위에 같은 위 바
	# 설정 화면의 확인 창·쿠폰 창이 떠 있으면 위 바 우편·설정은 딤 아래처럼 어둡게, 누를 수 없게 (재화는 밝게 — user_hud)
	var pop_on: bool = _settings_open() and _settings.has_method("popup_open") and _settings.popup_open()
	# 설정 화면 자체에서도 위 바(우편·설정·프로필·재화)는 보이기만 하고 누를 수 없다 — 2026-12-19 원더
	# "설정 화면에서 뒷배경 버튼은 눌리지 않게 해줘". 설정은 아래 '뒤로가기'로만 닫는다.
	var set_on: bool = _settings_open() and not _splash
	for b: Button in [_gear_btn, _mail_btn]:
		if b == null:
			continue
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if pop_on or set_on else Control.MOUSE_FILTER_STOP
		var a := UiKit.DIM.a
		b.modulate = Color(1.0 - a + UiKit.DIM.r * a, 1.0 - a + UiKit.DIM.g * a, 1.0 - a + UiKit.DIM.b * a) \
				if pop_on else Color.WHITE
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


## 세로 로비에서 팝업이 HUD 를 감추는 것은 화면 전체를 쓰는 연출(뽑기·업그레이드 연출)과 화상 키보드 때문에
## 화면 위쪽에 서는 첫 닉네임 창뿐이다. 나머지는 HUD 를 어둡게 남긴다 (2026-12-17, docs/systems/lobby.md 2.1절).
func _popup_hides_hud(o: Control) -> bool:
	if vh <= vw or not _lobby:
		return true
	if o == _preferences and _preferences != null:
		return _preferences.in_practice()
	return o == _gacha_show or o == _upg_show or o == _first_nick


## 떠 있는 팝업 카드(_make_overlay() 의 "card" · bm_popup 의 _card)를 위 바 아래 ~ 화면 아래 사이에 맞춘다
## (테 포함 — ui_spacing.md 2절). 가운데 둔 카드가 위 바(프로필·재화)를 덮으면 남겨 둔 HUD 와 겹친다.
## 배율은 팝업이 처음 정한 값(fit_s0)을 넘지 않는다. HUD 를 남기는 팝업이 떠 있으면 참.
func _fit_pop_cards() -> bool:
	var any := false
	for o: Control in _overlays:
		if not is_instance_valid(o) or not o.visible or _popup_hides_hud(o):
			continue
		any = true
		var card: Control = o.get_meta("card") if o.has_meta("card") else o.get("_card") as Control
		if card == null:
			continue
		if not card.has_meta("fit_s0"):
			card.set_meta("fit_s0", card.scale.x)
		if vh>vw and not card.has_meta("lobby_keys"):
			_lobby_card(card,o)
		var rim := UiKit.card_rim()
		var top := _lobby_top() + POP_TOP_AIR
		var bottom := vh - sa.y - POP_TOP_AIR
		var full := card.size + Vector2(rim[0] + rim[2], rim[1] + rim[3])
		var s := clampf(minf(float(card.get_meta("fit_s0")),
				minf((vw - 40.0) / full.x, (bottom - top) / full.y)), 0.3, POPUP_SCALE_V)
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2.ONE * s
		# 테 포함 그림이 [top, bottom] 가운데 오게 — pivot 이 가운데라 position 은 축소 전 왼쪽 위
		var mid := top + ((bottom - top) - full.y * s) / 2.0 + (rim[1] + card.size.y / 2.0) * s
		card.position = Vector2((vw - card.size.x) / 2.0, mid - card.size.y / 2.0).floor()
	return any


# Play-only panels. Restore the standard skin when swiping to another page.
const CAT_BOOK := preload("res://mobile/ui/meadow_cats.gd")
var _book: CAT_BOOK
var _store
var _draw_book
var _meadow_hud := false
var _top_rects := {}

func _set_meadow_hud(active: bool) -> void:
	if active == _meadow_hud:
		return
	_meadow_hud = active
	_user_hud.meadow_profile = active
	for b: Button in [_gear_btn, _mail_btn, _achv_btn, _energy_btn]:
		if b == null:
			continue
		if not active:
			if _top_rects.has(b):
				var old: Rect2 = _top_rects[b]
				b.position = old.position
				b.size = old.size
				_top_rects.erase(b)
			UiKit.style_button(b, UiKit.WHITE if b == _energy_btn or not UiKit.jelly_on() else UiKit.YELLOW,
					UiKit.BLUE_DEEP, UiKit.TEXT, 30, 36, true, 4, 6)
		else:
			_top_rects[b] = b.get_rect()
			var x := 0.0
			var width := 108.0
			if b == _gear_btn:
				x = vw-129
			elif b == _mail_btn:
				x = vw-251
			elif b == _achv_btn:
				x = vw-498
				width = 237
			else:
				x = 170
				width = 230
			b.position = Vector2(x,sa.x+53)
			b.size = Vector2(width,96)
			for state in ["normal","hover","pressed","hover_pressed","disabled"]:
				var box := StyleBoxFlat.new()
				box.bg_color = Color.WHITE if b == _energy_btn else Color("ffdf23")
				box.border_color = Color("071043")
				box.set_border_width_all(7)
				box.set_corner_radius_all(32)
				box.shadow_color = Color("071043")
				box.shadow_size = 1
				box.shadow_offset.y = 1 if state.contains("pressed") else 6
				if state.contains("pressed"):
					box.bg_color = box.bg_color.darkened(0.09)
				b.add_theme_stylebox_override(state,box)
		for child in b.get_children():
			if child is Control:
				child.queue_redraw()

func _sync_hud() -> void:
	super()
	# 대기룸(매칭 대기 카드)이 떠 있어도 프로필은 숨기지 않는다 — 위 바처럼 딤 아래 어둡게, 누를 수 없게
	# (2026-12-15 원더 "대기룸 화면에서 왼쪽위에 프로필 UI가 사라지고 있어"). 카드는 위 바 아래에서 시작해 겹치지 않는다.
	# 팝업(캐릭터·장비 정보, 우편, 출석, 랭킹 …)도 같다 — 2026-12-17 원더 "상세보기 팝업을 띄웠을 때 상단메뉴(프로필, 재화)
	# UI가 사라지고 있어 … 상단 UI가 특정상황에 사라지는 현상 체크해서 수정해줘". 팝업 카드는 위 바 아래로 내린다(_fit_pop_cards).
	if _user_hud != null:
		_user_hud.locked = (_settings_open() and not _splash) or (_achv != null and _achv.visible)  # 설정 화면은 위 바를 보이기만 (2026-12-19 원더)
		var pop := _fit_pop_cards()
		if _lobby and is_instance_valid(_topbar):
			_user_hud.place_profile_under_modal(_topbar, pop and _user_hud.visible and _topbar.visible and _meadow_hud)
		_user_hud.dimmed = pop or (_achv is MEADOW_ACHV and _achv.visible) or (_matching != null and _matching.visible) \
				or (_settings_open() and _settings.has_method("popup_open") and _settings.popup_open())
	if not _lobby or _user_hud == null or not _user_hud.visible:
		return
	# 설정 화면도 로비와 같은 위 바(프로필 · 재화 · 우편 · 설정) — 2026-12-19 UI/UX 2차 2단계 "재화 위치 일관성"
	if _settings_open() and _user_hud.header == "lv_only":
		_user_hud.header = "menu"
	if _user_hud.header != "lv_only":
		_user_hud.header = "page" if (_achv != null and _achv.visible and not _achv is MEADOW_ACHV) or _wpn_open() else "menu"
	# 2026-12-14 원더 "행동력과 재화가 필요한 페이지에서만 노출되도록 해줘. 플레이 페이지에서는 재화는 사라지고, 그 외에는
	# 행동력을 가리고": 플레이 탭(위 바 메뉴)은 [얼굴][행동력], 나머지 탭·페이지는 [얼굴][골드][캔]. 바뀔 때만 다시 놓는다.
	if not _rail() and _pager != null:
		var on_play: bool = _pager.page == TAB_BATTLE and _user_hud.header == "menu" and not _settings_open()
		var on_book: bool = (_pager.page == TAB_SHOP or _pager.page == TAB_GACHA or _pager.page == TAB_ITEMS or (_book != null and _pager.page == TAB_CHARS)) and _user_hud.header == "menu" and not _settings_open()
		_set_meadow_hud((on_play or on_book) and _battle is MEADOW_LOBBY)
		if _store != null and _store.layer.visible:
			on_play = false
		if _user_hud.show_wallet == on_play:
			_user_hud.show_wallet = not on_play
		if _energy_btn != null and _energy_btn.visible != on_play:
			_energy_btn.visible = on_play
		if _achv_btn != null and _achv_btn.get_parent() == _topbar and _achv_btn.visible != on_play:
			_achv_btn.visible = on_play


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


func _on_gacha_show_done() -> void:
	if _draw_book == null:
		super()
		return
	_pull_anim = false
	_unlock_queue.clear()
	_pull_toast.clear()
	_draw_book.show_results(_last_pull)


func _close_gacha_result() -> void:
	if _draw_book == null:
		super()
	else:
		_draw_book.back()


func _open_gacha() -> void:
	if not _lobby:
		super()
		return
	_refresh_gacha()
	_lobby_goto(TAB_GACHA)


func _close_gacha() -> void:
	super()
	if _lobby:
		_gacha.visible = _draw_book == null  # 탭은 남는다 — 팝업·연출만 닫힌다


# --- 뒤로가기 (Esc · 안드로이드 뒤로) --------------------------------------------------


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _lobby and is_inside_tree():
		_on_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED and _lobby and is_inside_tree():
		_maybe_attend.call_deferred()  # 켜 둔 채 자정을 넘겨 돌아왔다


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
	# 새 주 한 등급 내리기 안내 (battle.md 4.2절) — 서버 우편함이 있으면 서버가 우편으로 알린다.
	var drop := BATTLE_REWARD.take_drop()
	if not drop.is_empty() and not MAIL_BOX.available():
		var to := int(drop.get("to", 0))
		_show_toast(tr("BATTLE_WEEK_DROP").format({"tier": tr(BATTLE_RULES.tier_key(to)), "n": to}), GOLD_COL)
	if BATTLE_REWARD.to_mail:
		MAIL_BOX.sync_tier()  # 지난주 등급 카드가 우편으로 생겼으면 바로 빨간 점에
	if not MAIL_BOX.available():  # 우편함이 있으면 주간 최종 랭킹 보상은 우편으로 온다 (mail.md 3절)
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
	# 못 올린 서바이벌 결과·끝을 못 본 판(앱이 꺼짐)부터 정산·서버에 올린다 (2026-12-11, coop.md 6.5절)
	await preload("res://mobile/coop/coop_ledger.gd").flush()
	await BATTLE_SERVER.pull_trophy()
	if is_instance_valid(_battle):
		_battle.refresh()


## [대전 시작] — 매칭 대기 화면 (실매칭, 못 하면 빈자리를 AI 로 채우는 연출 뒤 대전 판).
func _open_matching(coop := false) -> void:
	if _matching == null:
		_matching = MATCHING.new()
		_matching.name = "Matching"
		$UI.add_child(_matching)
		if vh>vw:
			_matching.style_lobby_keys(_lobby_style)
	$UI.move_child(_matching, -1)
	_matching.coop = coop
	_matching.open()


## 친구 방 (CrazyGames 판, 2026-12-21 — coop.md 6.9절): code 가 비면 새 비공개 방, 있으면 그 코드로 들어간다.
func _open_friend(code: String) -> void:
	if _matching == null:
		_matching = MATCHING.new()
		_matching.name = "Matching"
		$UI.add_child(_matching)
		if vh>vw:
			_matching.style_lobby_keys(_lobby_style)
	if _matching.visible:
		_matching.close()
	$UI.move_child(_matching, -1)
	if Engine.has_meta("coop_setup"):
		Engine.remove_meta("coop_setup")
	set_return_kind("coop")
	_lobby_goto(TAB_BATTLE, false)
	_matching.open_friend(code)


## 게임 중에 CrazyGames 친구 목록·초대 알림에서 [참가] (addJoinRoomListener) — 로비면 곧장 그 방으로.
func _on_cg_invite(code: String) -> void:
	if not is_inside_tree() or _splash or (_first_nick != null and _first_nick.visible):
		CrazyGames.set_meta("pending_room", code)
		return
	_open_friend(code)


## 앱을 켜자마자: 초대 링크로 들어왔으면 그 방, Instant Multiplayer(파티의 첫 사람)면 새 비공개 방으로 곧장.
## 출석 창보다 먼저 — 참이면 이번에는 출석 창을 띄우지 않는다(로비에 돌아오면 다시 묻는다).
func _cg_room_entry() -> bool:
	if not CRAZY_GAMES.on():
		return false
	var code := CrazyGames.take_invite()
	if code == "" and CrazyGames.has_meta("pending_room"):
		code = str(CrazyGames.get_meta("pending_room"))
		CrazyGames.remove_meta("pending_room")
	if code != "":
		_open_friend(code)
		return true
	if CrazyGames.take_instant():
		_open_friend("")
		return true
	return false


func _lobby_back() -> void:
	if wallet_pending() and not _covering_page():
		wallet_back()
		return
	if _matching != null and _matching.visible:
		_matching.close()
	elif _pager.page != TAB_HOME:
		_lobby_goto(TAB_HOME)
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
	UiKit.btn_primary(yes, 36)  # 빨강은 계정 초기화에만 (2026-12-19 UI/UX 2차 2단계)
	yes.pressed.connect(func() -> void: get_tree().quit())
	body.add_child(yes)
	if vh>vw:
		_lobby_pair(no,yes,body)
	else:
		UiKit.pair_row(no, yes, no.position, body.size.x, 100.0, 30.0, 36, false)


func _unhandled_input(event: InputEvent) -> void:
	if not _lobby or _splash:
		super(event)
		return
	var esc: bool = event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE
	if _wallet_visible():
		if esc:
			wallet_dialog.close()
			get_viewport().set_input_as_handled()
		return
	if _energy_view!=null and _energy_view.visible:
		if esc:
			_energy_view.close()
			get_viewport().set_input_as_handled()
		return
	if _plays_pop!=null and _plays_pop.visible:
		if esc:
			_plays_pop.hide()
			get_viewport().set_input_as_handled()
		return
	if _store != null and _store.layer.visible:
		if esc:
			_store.dismiss()
		return
	if _upg_show != null and _upg_show.visible:  # 업그레이드 연출이 맨 위
		if esc or event.is_action_pressed("ui_accept"):
			_upg_show.tap()
		return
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
	if _wpn_open() or (_wpn != null and (_wpn.result_open() or _wpn.pop_open())):
		if esc:
			_wpn.close()
		return
	for n: Control in [_quit_pop, _ranks, _feature_ask, _modes]:
		if n != null and n.visible:
			if esc:
				n.visible = false
			return
	if _char_pop != null and _char_pop.visible:  # 냥이 정보 팝업 (대표 설정 확인 창이 그 위에 뜬다)
		if esc:
			_close_char_pop()
		return
	for o: Control in _overlays:  # 충전·확률 팝업은 스스로 닫힌다
		if is_instance_valid(o) and o.visible:
			return
	if esc:
		get_viewport().set_input_as_handled()
		_lobby_back()


## 무료 뽑기 버튼이 바뀌면(받았다·날이 바뀌었다 등) 뽑기 탭의 알림 점도 다시 그린다.
func _refresh_free_btn() -> void:
	super()
	if _tabs != null:
		_tabs.queue_redraw()


# --- 탭 그림 · 알림 점 --------------------------------------------------------------


## 알림 점 — 뽑기: 오늘 무료 뽑기가 남았다 / 상점: 오늘 무료 캔을 아직 안 받았다.
func tab_badge(kind: String) -> bool:
	match kind:
		"battle":  # 받지 않은 우편이 있다 (2026-12-14)
			return MAIL_BOX.count() > 0
		"gacha":  # 오늘 무료 뽑기(캐릭터 10장 · 장비 1장)가 남았다
			return Bm.free_gacha_ready(Bm.FREE_GACHA) or Bm.free_gacha_ready(Bm.FREE_GEAR)
		"chars":  # 업그레이드할 수 있는 냥이가 있다 (2026-12-11)
			return GameState.upgradable_cats() > 0
		"shop":
			if _store != null:
				return _store.notify_pack
			return Bm.dice_left() if Bm.attend_on() else Bm.offered(Bm.DAILY_CAN)
		"items":  # 업그레이드할 수 있는 장비가 있다 (2026-12-11)
			return GameState.upgradable_weapons() > 0
	return false


func _draw_tab_icon(ci: CanvasItem, kind: String, r: Rect2) -> void:
	# 탭 아이콘 넷은 힉스필드로 만든 그림 (shared/assets/ui/tab_<kind>.png, 256 정사각 투명) —
	# 냥이 그림체(납작한 색 · 검은 굵은 선 · 네모 몸)에 맞춘 2차 그림이다 (2026-12-04).
	# 생성 기록은 docs/systems/lobby.md 9절. 그림이 없으면 예전 조합 그림으로.
	var t := UiKit.tex("tab_%s.png" % kind)
	if t == null:  # 새 탭 그림이 아직 없으면 가까운 그림으로
		t = UiKit.tex({"coop": "coop_team.png", "items": "wpn_claw.png"}.get(kind, "tab_%s.png" % kind))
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


## 뽑기 기계 (기계 + 통 속 캡슐 + 유리 반사광) — 기계 그림 600×792.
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
		ci.draw_texture_rect(caps, Rect2(at, ts * s), false)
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
	if _coll():
		return  # 머리줄은 목록 안 구역 머리(_draw_sec_head)가 맡는다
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
	# 목록이 두 구역인 화면은 정보 팝업이 떠 있을 때만 고른 카드 테를 두른다 (닫으면 목록이 깨끗하게)
	var viewing := id == _char_view and (not _coll() or (_char_pop != null and _char_pop.visible))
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
	# 카드에는 `대전`·`패키지` 알약을 달지 않는다 (2026-12-15 원더) — 얻는 곳은 정보 창 안내 글로 본다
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
	var prog := "MAX" if maxed else "%d/%d" % [GameState.copies_have_raw(id), need]
	var gy := card.end.y - 13.0 * k - 22.0 * k
	WEAPON_PANEL.draw_count_bar(ci, Rect2(15.0 * k, gy, ts.x - 30.0 * k, 22.0 * k), float(ring) / need if unlocked else 0.0,
			prog, int(16.0 * k))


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
	# 카드에는 `대전`·`패키지` 알약을 달지 않는다 (2026-12-15 원더) — 얻는 곳은 정보 창 안내 글로 본다
	# 판 왼쪽 위 `Lv n` 알약은 뺐다 (2026-12-15 원더 "이미 별로 등급을 표시중이야") — 단계는 이름 아래 별 넷이 보여 준다
	if chosen:
		UiKit.check_badge(ci, corner, 15.0 * k, Color("272727"))
		var tag := tr("CHAR_FEATURE_TAG")  # 대표 리본
		var tfs := int(17.0 * k)
		var tw := UiKit.text_width(tag, tfs, true) + 20.0 * k
		UiKit.pill(ci, tag, Vector2((ts.x - tw) / 2.0, plate.end.y - 30.0 * k), 30.0 * k, tfs, UiKit.WHITE,
				UiKit.ORANGE_DEEP, true, 9.0 * k)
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
	var prog := "MAX" if maxed else "%d/%d" % [GameState.copies_have_raw(id), need]
	# 막대가 칸 폭을 다 쓰고 수는 막대 한가운데 (2026-12-15 원더 — 옆 숫자 자리가 "50/50" 폭이라 99/100 이 잘렸다)
	var gy := card.end.y - 20.0 * k - 28.0 * k
	var gauge := Rect2(16.0 * k, gy, ts.x - 32.0 * k, 28.0 * k)
	var ready := GameState.can_upgrade_cat(id)
	var ratio := float(ring) / need if unlocked else 0.0
	if ready:
		# 업그레이드할 수 있다 — 꽉 찬 막대 + 왼쪽 끝 업그레이드 그림 (2026-12-11, 누르면 정보 팝업에서 올린다)
		gauge.position.x += 22.0 * k
		gauge.size.x -= 22.0 * k
		ratio = 1.0
	WEAPON_PANEL.draw_count_bar(ci, gauge, ratio, prog, int(15.0 * k))
	if ready and not UiKit.art_icon(ci, "art_upgrade.png", Vector2(gauge.position.x, gauge.get_center().y), 40.0 * k):
		ci.draw_circle(Vector2(gauge.position.x, gauge.get_center().y), 14.0 * k, UiKit.GREEN_DEEP)


func _draw_star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if col.s > 0.3 and UiKit.art_icon(ci, "star_big.png", c, r * 2.3):  # 채운 별은 별 그림, 빈 별(회색)은 도형
		return
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.5))
	ci.draw_colored_polygon(pts, col)


# --- 캐릭터 탭: 보유 / 못 만난 냥이 목록 + 정보 팝업 (세로 로비, 2026-12-11 원더) -----------
## 원더 2026-12-11 "선택된 캐릭터 정보가 상단의 반 이상을 차지 · 목록이 답답 · 보유와 못 뽑은 캐릭터를
## 다른 영역에 · 업그레이드는 유저가 직접 · 클래시로얄 참고" — 화면 구성만 참고했다(그림·디자인은 우리 것).
##   위: 대표 캐릭터 한 줄(REP_H) — 누르면 그 냥이 정보 팝업
##   아래: 한 스크롤 목록 = [보유 냥이 n / m] 카드 격자 → [아직 못 만난 냥이 k] 회색 카드 격자
##   카드를 누르면 정보 팝업(core 의 상세 칸 _char_left 를 팝업 안으로 옮겨 쓴다): 큰 그림 · 이름 · 소개 ·
##   1~4단계 · 모은 냥이 게이지 · [대표 캐릭터 설정] [업그레이드]
## 문서: docs/systems/character_select.md, 간격: docs/art/ui_spacing.md.
const REP_H := 188.0  # 대표 캐릭터 줄 (타일 그림 rect)
const REP_AIR := 26.0  # 대표 줄 아래 ↔ 목록 (ui_spacing AIR)
const SEC_H := 76.0  # 구역 머리줄
const SEC_GAP := 30.0  # 못 만난 냥이 구역 위 더 띄우기
const POP_TOP_AIR := 20.0  # 위 바 ↔ 팝업 카드 테, 카드 테 ↔ 화면 아래 (ui_spacing.md 2절)
const POP_W := 800.0  # 정보 팝업 (팝업은 PC 크기로 짓고 통째로 키운다 — _make_overlay)
const POP_H := 950.0
const POP_PLATE := 330.0  # 팝업 큰 그림 한 변
const POP_AIR := 34.0  # 블록 버튼 입술 ↔ 위 내용 (ui_spacing 26 이상)
const POP_BTN_H := 100.0
const POP_KEYS_H := 96.0
var _char_rep: Button  # 대표 캐릭터 줄
var _char_pop: Control  # 냥이 정보 팝업
var _char_upg: Button  # 업그레이드
var _upg_show: Control  # 업그레이드 연출 (냥이·장비 공용, 처음 쓸 때 짓는다)
var _char_locked_grid: GridContainer  # 못 만난 냥이 격자
var _char_heads: Array[Control] = []  # [보유 머리, 못 만난 머리]


## 목록 두 구역 + 팝업 배치를 쓰나 — 세로 로비만 (PC용 Google Play Games 가로는 예전 그대로).
func _coll() -> bool:
	return _lobby and vh > vw


func _build_character_page() -> void:
	super()
	if _coll():
		_build_char_collection()


func _build_char_collection() -> void:
	var card := _char_grid_card
	var side := CHAR_RIGHT_PAD + 16.0  # core 세로 스크롤 왼쪽 끝과 맞춘다
	_char_rep = Button.new()
	_char_rep.name = "CharRep"
	_clear_button(_char_rep)
	_char_rep.position = Vector2(side, CHAR_RIGHT_PAD + 6.0)
	_char_rep.size = Vector2(card.size.x - side * 2.0, REP_H)
	_char_rep.draw.connect(func() -> void: _draw_char_rep(_char_rep))
	_char_rep.pressed.connect(func() -> void:
		Sfx.play("click")
		_char_view = GameState.selected_cat
		_open_char_pop())
	card.add_child(_char_rep)
	var top := _char_rep.position.y + REP_H + REP_AIR
	_char_scroll.position.y = top
	_char_scroll.size.y = card.size.y - top - CHAR_RIGHT_PAD
	# 목록: 머리줄 · 보유 격자 · 머리줄 · 못 만난 격자 (한 스크롤)
	var list := VBoxContainer.new()
	list.name = "CharList"
	list.add_theme_constant_override("separation", 0)
	_char_scroll.remove_child(_char_grid)
	_char_scroll.add_child(list)
	_char_heads.clear()
	for locked: bool in [false, true]:
		var h := Control.new()
		h.custom_minimum_size = Vector2(0.0, SEC_H + (SEC_GAP if locked else 0.0))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.draw.connect(func() -> void: _draw_sec_head(h, locked))
		_char_heads.append(h)
		list.add_child(h)
		if not locked:
			list.add_child(_char_grid)
	_char_locked_grid = GridContainer.new()
	_char_locked_grid.name = "LockedGrid"
	_char_locked_grid.columns = _char_grid.columns
	_char_locked_grid.add_theme_constant_override("h_separation", int(TILE_GAP))
	_char_locked_grid.add_theme_constant_override("v_separation", int(TILE_GAP))
	list.add_child(_char_locked_grid)
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(0.0, 28.0)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(foot)
	# 정보 팝업 — core 의 상세 칸(큰 그림·단계·대표 설정·게이지)을 그대로 옮겨 담는다.
	_char_pop = _make_overlay(tr("CHAR_INFO_TITLE"), _close_char_pop, Vector2(POP_W, POP_H), true)
	_char_pop.name = "CharInfoPop"
	var body: Control = _char_pop.get_meta("body")
	_char_left.get_parent().remove_child(_char_left)
	body.add_child(_char_left)
	_char_left.position = Vector2.ZERO
	var lay := _char_detail_layout()
	_char_upg = Button.new()
	_char_upg.name = "CharUpgrade"
	_char_upg.position = (lay.upg as Rect2).position
	_char_upg.size = (lay.upg as Rect2).size
	_char_upg.pressed.connect(_do_char_upgrade)
	_char_upg.draw.connect(func() -> void:  # 윗줄 업그레이드 그림 + 글자, 아랫줄 골드 값 (장비 팝업과 같은 그림)
		var id := _char_view
		WEAPON_PANEL.draw_upgrade_btn(_char_upg, tr("CHAR_UPGRADE_MAX")
				if GameState.cat_grade(id) >= GameState.GRADE_MAX else tr("CHAR_UPGRADE"),
				GameState.cat_upgrade_gold(id), GameState.can_upgrade_cat(id)))
	_char_left.add_child(_char_upg)
	_build_char_tiles()
	_layout_char_body()


## 팝업 안 상세 칸 크기 / 목록 카드 = 본문 전체.
func _char_left_rect(tab := -1) -> Rect2:
	if _coll() and (_char_tab if tab < 0 else tab) == 0:
		return Rect2(Vector2.ZERO, Vector2(POP_W - 80.0, POP_H - 150.0))
	return super(tab)


func _char_grid_rect(tab := -1) -> Rect2:
	if _coll() and (_char_tab if tab < 0 else tab) == 0:
		return Rect2(Vector2.ZERO, _char_body_rect().size)
	return super(tab)


## 팝업 배치: 위 큰 그림 | 이름·소개 → 1~4단계 → 모은 냥이 게이지 → [대표 캐릭터 설정][업그레이드].
func _char_detail_layout() -> Dictionary:
	if not _coll():
		return super()
	var size := _char_left_rect(0).size
	var n: int = GameState.GRADE_MAX
	var gap := 14.0
	var plate := Rect2(0.0, 0.0, POP_PLATE, POP_PLATE)
	var info := Rect2(POP_PLATE + 28.0, 0.0, size.x - POP_PLATE - 28.0, POP_PLATE)
	var sw := (size.x - gap * (n - 1)) / n
	var stages: Array[Rect2] = []
	for i in n:
		stages.append(Rect2(i * (sw + gap), plate.end.y + 22.0, sw, CHAR_STAGE_H_V))
	var keys := Rect2(0.0, plate.end.y + 22.0 + CHAR_STAGE_H_V + POP_AIR, size.x, POP_KEYS_H)
	var by := keys.end.y + POP_AIR
	var bw := (size.x - 20.0) / 2.0
	return {"plate": plate, "stages": stages, "info": info, "keys": keys,
			"star": Rect2(0.0, by, bw, POP_BTN_H), "upg": Rect2(bw + 20.0, by, bw, POP_BTN_H)}


## 타일을 두 구역으로 나눠 담는다 — 가진 냥이는 위 격자, 못 만난 냥이는 아래 격자 (냥이 순서 그대로).
func _build_char_tiles() -> void:
	if _char_locked_grid != null:
		for c in _char_locked_grid.get_children():
			_char_locked_grid.remove_child(c)
			c.queue_free()
	super()
	_sort_char_tiles()


## 합류한 냥이를 아래 구역에서 위 구역으로 (뽑기·대전·패키지로 새로 만났을 때). 바뀐 것이 없으면 그대로.
func _sort_char_tiles() -> void:
	if _char_locked_grid == null:
		return
	var wrong := false
	for id: String in _tiles:
		var b: Control = _tiles[id]
		if GameState.is_custom_cat(id):
			continue
		var want: Control = _char_grid if GameState.is_unlocked(id) else _char_locked_grid
		if b.get_parent() != want:
			wrong = true
			break
	if wrong:
		for id: String in _tiles:
			if GameState.is_custom_cat(id):
				continue
			var b: Control = _tiles[id]
			b.get_parent().remove_child(b)
			(_char_grid if GameState.is_unlocked(id) else _char_locked_grid).add_child(b)
	_char_heads[1].visible = _char_locked_grid.get_child_count() > 0
	for h in _char_heads:
		h.queue_redraw()


func _refresh_char_page() -> void:
	super()
	if _book != null:
		_book.refresh()
	if _chars == null or not _coll() or _char_upg == null:
		return
	_sort_char_tiles()
	var id := _char_view
	var unlocked := GameState.is_unlocked(id)
	var ready := GameState.can_upgrade_cat(id)
	_char_upg.visible = unlocked
	_char_upg.disabled = not GameState.cat_cards_ready(id)  # 골드만 모자라면 눌려서 `골드 부족` 알림
	_char_upg.text = ""  # 글자·골드 값은 WEAPON_PANEL.draw_upgrade_btn 이 그린다 (만렙 `최대 단계` 도)
	_char_upg.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ready:
		UiKit.btn_primary(_char_upg, 32)
	else:
		UiKit.btn_normal(_char_upg, 30)
	# 대표 버튼은 core 가 노랑으로 칠한다 — 글자만 크게
	UiKit.btn_yellow(_char_star, 30)
	_char_upg.queue_redraw()
	_char_rep.queue_redraw()
	for h in _char_heads:
		h.queue_redraw()


func _refresh_tiles() -> void:
	super()
	if _char_rep != null:
		_char_rep.queue_redraw()
	for h in _char_heads:
		h.queue_redraw()


## 카드 누르기 = 그 냥이 정보 팝업 (세로 로비). 예전처럼 보기만 하고 플레이 캐릭터는 바꾸지 않는다.
func _on_tile_pressed(cat: Dictionary) -> void:
	super(cat)
	if _coll():
		_open_char_pop()


func _open_char_pop() -> void:
	if _char_pop == null:
		return
	_char_stage_for = ""  # 지금 단계 그림부터 보인다
	_raise(_char_pop)
	_char_pop.visible = true
	_refresh_char_page()
	_sync_hud()
	if GameState.is_unlocked(_char_view):
		Voice.say(_char_view, "hello")  # 정보 창을 열면 그 냥이가 인사 (voice.md 3절)


func _close_char_pop() -> void:
	if _char_pop == null:
		return
	_char_pop.visible = false
	_refresh_tiles()
	_sync_hud()


## [업그레이드] — 다음 단계 몫을 다 모았을 때만 눌린다. 모은 냥이 + 골드(GameState.UPGRADE_GOLD), GameState.upgrade_cat.
## 골드가 모자라면 `골드가 부족하다냥!` (뽑기와 같은 알림).
func _do_char_upgrade() -> void:
	var id := _char_view
	if not GameState.upgrade_cat(id):
		Sfx.play("error")
		if GameState.cat_cards_ready(id):
			_upg_toast(tr("SHOP_NO_GOLD"))
		return
	var g := GameState.cat_grade(id)
	_char_stage = g
	Achv.check()
	_play_upgrade("cat", id, g)
	_refresh_currency()
	_refresh_char_page()
	_refresh_tiles()
	if _tabs != null:
		_tabs.queue_redraw()


## 대표 캐릭터 줄: 노란 타일 위 냥이 · `대표 캐릭터` · 이름 · 단계 별 · 모은 냥이 막대. 업그레이드할 수 있으면
## 오른쪽에 업그레이드 그림.
func _draw_char_rep(ci: Button) -> void:
	var id := GameState.selected_cat
	var cat := GameState.get_cat(id)
	var r := Rect2(Vector2(0.0, 4.0 if ci.is_pressed() else 0.0), ci.size)
	var f := r.grow(-14.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "tile_yellow", r, false, 34.0)
		if UiKit.rimmed():
			f = UiKit.skin_face("tile_yellow", r, false, 34.0).grow(-6.0)
	else:
		UiKit.round_rect_outline(ci, r, Color("fff8d6"), 24, 5, Color("ffb800"))
	var cs := f.size.y
	var fit := _fit_cat(Rect2(f.position.x + 6.0, f.position.y, cs, cs))
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false, GameState.cat_skin(id))
	var x := f.position.x + cs + 26.0
	var ready := GameState.can_upgrade_cat(id)
	var btn_w := 200.0  # 시안(2026-12-13 2차): 오른쪽 `업그레이드` 버튼 (누르면 정보 팝업에서 올린다)
	var right := f.end.x - btn_w - 16.0
	var tw := right - x
	# 세 줄: `대표 캐릭터` · 이름 + 단계 별 · 막대 (안쪽 면 위·아래 여백 안에서)
	var y := f.position.y + 28.0
	UiKit.text(ci, tr("CHAR_FEATURE_TAG"), Vector2(x, y), 24, Color("8a6a12"), true, 0, tw)
	y += 52.0
	var sr := 13.0
	var stars_w := GameState.GRADE_MAX * (sr * 2.0 + 8.0)
	var nw := UiKit.text(ci, tr(str(cat.name)), Vector2(x, y), 42, UiKit.BROWN, true, 0, tw - stars_w - 16.0)
	var grade := GameState.cat_grade(id)
	for i in GameState.GRADE_MAX:
		_draw_star(ci, Vector2(x + nw + 16.0 + sr + i * (sr * 2.0 + 8.0), y - 15.0), sr,
				Color("ffb800") if i < grade else Color(1, 1, 1, 0.8))
	var maxed := grade >= GameState.GRADE_MAX
	var need := GameState.copies_need(id)
	var prog := tr("CHAR_COPIES_MAX") if maxed else "%d / %d" % [GameState.copies_have_raw(id), need]
	var pfs := 24
	var pw := UiKit.text_width(prog, pfs, true)
	var bar := Rect2(x, f.end.y - 24.0, maxf(40.0, tw - pw - 14.0), 22.0)
	UiKit.progress_bar(ci, bar, 1.0 if maxed else float(GameState.copies_have(id)) / maxf(1.0, need),
			UiKit.GREEN)
	UiKit.text(ci, prog, Vector2(bar.end.x + 12.0, bar.end.y - 2.0), pfs,
			UiKit.GREEN_DEEP if ready else UiKit.TEXT, true)
	var maxed2 := grade >= GameState.GRADE_MAX
	var br := Rect2(f.end.x - btn_w - 4.0, f.get_center().y - 36.0, btn_w, 64.0)
	var face := UiKit.GREEN if ready else (Color("c9ced6") if maxed2 else UiKit.YELLOW)
	var deep := UiKit.GREEN_DEEP if ready else (Color("9aa1ab") if maxed2 else UiKit.YELLOW_DEEP)
	UiKit.round_rect(ci, Rect2(br.position + Vector2(0.0, 7.0), br.size), deep, 18)
	UiKit.round_rect_outline(ci, br, face, 18, 3, UiKit.INK)
	UiKit.text(ci, tr("CHAR_UPGRADE_MAX") if maxed2 else tr("CHAR_UPGRADE"), Vector2(br.get_center().x,
			br.get_center().y + 10.0), 26, UiKit.INK, true, 1, btn_w - 20.0)


## 구역 머리줄 — `보유 냥이` + 파란 알약 `n / m`, `아직 못 만난 냥이` + 회색 알약 `k`.
func _draw_sec_head(ci: Control, locked: bool) -> void:
	var cats := GameState.design_cats()
	var owned := 0
	for cat: Dictionary in cats:
		owned += 1 if GameState.is_unlocked(str(cat.id)) else 0
	var y := ci.size.y - 24.0
	var title := tr("CHAR_SEC_LOCKED") if locked else tr("CHAR_SEC_OWNED")
	var w := UiKit.text(ci, title, Vector2(4.0, y), 32, Color("6b7480") if locked else UiKit.BROWN, true)
	var pill := str(cats.size() - owned) if locked else "%d / %d" % [owned, cats.size()]
	UiKit.pill(ci, pill, Vector2(w + 18.0, y - 31.0), 40.0, 23, UiKit.WHITE,
			Color("9aa3ad") if locked else BAR_BLUE, true, 16.0)
	if locked:  # 구역 사이 가는 선 (간단한 것 — 도형)
		ci.draw_line(Vector2(4.0, 10.0), Vector2(ci.size.x - 4.0, 10.0), Color(UiKit.INK, 0.12), 2.0)


## 모은 냥이 게이지 (팝업): 윗줄 `모은 냥이 n / 필요` + 오른쪽 안내, 아랫줄 막대. 업그레이드를 미뤄
## 더 모았으면 n 이 필요 수보다 크다(예: 24 / 10) — 그때 안내는 `업그레이드할 수 있어요!`.
func _draw_char_prog(ci: Control) -> void:
	if not _coll():
		super(ci)
		return
	var id := _char_view
	var r := Rect2(Vector2.ZERO, ci.size)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "btn_white", r, false, 30.0)
		r = UiKit.skin_face("btn_white", r, false, 30.0)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.WHITE, 16, 3, UiKit.INK)
	var grade := GameState.cat_grade(id)
	var pad := 18.0
	var w := r.size.x - pad * 2.0
	if grade >= GameState.GRADE_MAX:
		UiKit.text(ci, tr("CHAR_COPIES_MAX"), r.get_center() + Vector2(0.0, 9.0), 26, UiKit.INK, true, 1, w)
		return
	var raw := GameState.copies_have_raw(id)
	var need := maxi(1, GameState.copies_need(id))
	var ready := GameState.can_upgrade_cat(id)
	var cards := GameState.cat_cards_ready(id)
	var hint := tr("CHAR_COPIES_NEXT").format({"left": need - raw, "grade": grade + 1})
	if ready:
		hint = tr("CHAR_UPGRADE_READY")
	elif cards:
		hint = tr("UPG_NEED_GOLD").format({"g": UiKit.commas(GameState.cat_upgrade_gold(id) - GameState.gold)})
	elif grade == 0:
		hint = tr("CHAR_COPIES_LOCKED")
		if GameState.is_battle_cat(id):
			hint = tr("CHAR_COPIES_BATTLE")
		elif GameState.is_package_cat(id):
			hint = tr("CHAR_COPIES_PKG")
	var by := r.position.y + 6.0 + 22.0
	var lw := UiKit.text(ci, tr("CHAR_COPIES_LABEL"), Vector2(r.position.x + pad, by), 26, UiKit.INK, true,
			0, w * 0.4)
	var cw := UiKit.text(ci, "%d / %d" % [raw, need], Vector2(r.position.x + pad + lw + 12.0, by), 26,
			UiKit.GREEN_DEEP if cards else UiKit.INK, true)
	UiKit.text(ci, hint, Vector2(r.end.x - pad, by), 21,
			UiKit.GREEN_DEEP if ready else (UiKit.RED_DEEP if cards else UiKit.MUTED), cards, 2, w - lw - cw - 30.0)
	var bh := minf(22.0, r.end.y - by - 12.0)
	UiKit.draw_jelly_bar(ci, Rect2(r.position.x + pad, r.end.y - 6.0 - bh, w, bh), minf(1.0, float(raw) / need))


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
	if not on and is_instance_valid(_sky_race) and _sky_race.glass_active:
		# Let the lobby draw under the cover. Open native and HTML dialogs only after release.
		await _sky_race.tree_exited
		if not is_inside_tree() or _splash:
			return
	if not on:
		Voice.greet_lobby()  # 대표 냥이 인사 — 앱을 켜고 로비에 처음 들어올 때 한 번 (voice.md 3절)
	if not on:
		_check_update.call_deferred()
	if not on and _need_first_nick():
		_open_first_nick.call_deferred()
	elif not on:
		_maybe_attend.call_deferred()


func _need_first_nick() -> bool:
	if _update_open():
		return false  # 업데이트 창을 닫으면 그때 묻는다 (_on_update_closed)
	if GameState.nick_custom or Platform.user_name().strip_edges() != "":
		return false
	if CRAZY_GAMES.user_name() != "":
		return false  # CrazyGames 에 로그인한 유저 — 그 이름을 쓴다 (crazy_games.gd _poll_social)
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
		_lobby_card(card,_first_nick)
		var head: Label = _first_nick.get_meta("head")
		head.add_theme_font_override("font", MeadowUI.FONT)
		head.add_theme_color_override("font_color",MeadowUI.NAVY)
		var strip := StyleBoxFlat.new()
		strip.bg_color = Color("fff1ca")
		strip.set_corner_radius_all(44)
		strip.expand_margin_left = 30
		strip.expand_margin_right = 30
		strip.expand_margin_top = 14
		strip.expand_margin_bottom = 4
		head.add_theme_stylebox_override("normal",strip)
	if vh > vw:
		# 글 칸을 누르면 화상 키보드가 아래 절반을 덮는다 — 카드를 위쪽에 둔다.
		var s := card.scale.y
		card.position.y = sa.x + 200.0 - ph / 2.0 * (1.0 - s)
	var rule := Label.new()
	rule.text = tr("FIRST_NICK_RULE")
	rule.position = Vector2(0.0, -6.0)
	rule.size = Vector2(body.size.x, 34.0)
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule.clip_text = true  # 긴 번역(영어 등)이 카드 밖으로 나갔다 — 칸 안에 두면 TextFit 이 글자를 줄여 맞춘다 (2026-12-21)
	UiKit.label(rule, 26, MeadowUI.NAVY)
	rule.add_theme_font_override("font",MeadowUI.FONT)
	body.add_child(rule)
	_first_nick_edit = LineEdit.new()
	_first_nick_edit.position = Vector2(0.0, 44.0)
	_first_nick_edit.size = Vector2(body.size.x, 76.0)
	for st: String in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("edf7ff")
		sb.set_border_width_all(3)
		sb.border_color = MeadowUI.NAVY if st != "focus" else Color("008aca")
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 20.0
		sb.content_margin_right = 20.0
		_first_nick_edit.add_theme_stylebox_override(st, sb)
	_first_nick_edit.add_theme_color_override("font_color", UiKit.BTN_TEXT)
	_first_nick_edit.add_theme_color_override("font_placeholder_color", Color("52698a"))
	_first_nick_edit.add_theme_color_override("caret_color", UiKit.BTN_TEXT)
	_first_nick_edit.add_theme_font_override("font", MeadowUI.FONT)
	_first_nick_edit.add_theme_font_size_override("font_size", UiKit.fs(30))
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
	# CrazyGames 판은 건너뛰기 없이 이름을 꼭 받는다 (2026-12-21 원더) — 확인 버튼 하나를 가운데로.
	if CRAZY_GAMES.on():
		skip.visible = false
		ok.position.x = body.size.x / 2.0 - ok.size.x / 2.0
	UiKit.btn_primary(ok, 34)
	ok.pressed.connect(_confirm_first_nick)
	body.add_child(ok)
	if vh>vw and not CRAZY_GAMES.on():
		_lobby_pair(skip,ok,body)


func _open_first_nick() -> void:
	if not _need_first_nick():
		return
	if OS.has_feature("web") and _lobby and _first_nick==null:
		var dialog := preload("res://mobile/ui/meadow_first_name.gd").new()
		$UI.add_child(dialog)
		if dialog.open(CRAZY_GAMES.on(),FIRST_NICK_MIN,FIRST_NICK_MAX):
			_first_nick = dialog
			_overlays.append(dialog)
			_sync_hud()
			dialog.finished.connect(func():
				_overlays.erase(dialog)
				_first_nick = null
				dialog.queue_free()
				_sync_hud()
				_refresh_currency()
				_maybe_attend.call_deferred(),CONNECT_ONE_SHOT)
			return
		dialog.queue_free()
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
	_maybe_attend.call_deferred()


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
	_maybe_attend.call_deferred()


## 휴대폰 알림 (2026-12-15, docs/systems/push.md) — 로비가 서면 알림 권한(첫 판 뒤 한 번)·푸시 토큰을 챙긴다.
func _push_on_lobby() -> void:
	var impl: Object = Platform.impl
	var push: Variant = impl.get("push") if impl != null else null
	if push is Node:
		(push as Node).call("on_lobby")


# --- 우편함 (2026-12-14, docs/systems/mail.md) ---------------------------------------------------


## 플레이 탭 위 줄 [업적][우편][순위]의 우편 버튼 + 우편함 팝업. 서버가 꺼져 있으면(스팀·오프라인) 만들지 않는다.
func _build_mail(slot: Control) -> void:
	if not MAIL_BOX.shown():
		return
	Ranks.mail_claims = true  # 주간 시상은 우편함이 받는다
	BATTLE_REWARD.to_mail = MAIL_BOX.available()  # 대전 냥이 주 끝 등급 카드도 우편으로 (시험 목록이면 그대로)
	if not Cloud.mail_arrived.is_connected(_on_mail_arrived):
		Cloud.mail_arrived.connect(_on_mail_arrived)  # 쿠폰 보상 우편 — 바로 빨간 점 (docs/systems/coupon.md)
	_mail_btn = Button.new()
	_mail_btn.name = "MailBtn"
	_mail_btn.size = Vector2(GEAR_SIZE, GEAR_SIZE)
	_mail_btn.focus_mode = Control.FOCUS_NONE
	_style_top_btn(_mail_btn)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		var dy := 4.0 if _mail_btn.is_pressed() else 0.0
		if _meadow_hud:
			MeadowUI.icon(face,MeadowUI.MAIL,Rect2(20,14+dy,68,68))
		else:
			UiKit.draw_tex(face, "art_mail.png", _top_btn_icon(_mail_btn))
		var n := MAIL_BOX.count()
		if n > 0:  # 안 받은 우편 수 — 빨간 점 (버튼 테를 밟지 않게 얼굴 안 오른쪽 위)
			var s := str(mini(n, 99))
			var rr := 14.0 if n < 10 else 17.0
			var c := Vector2(_mail_btn.size.x - rr - 10.0, rr + 8.0 + dy)
			face.draw_circle(c, rr + 3.0, UiKit.INK)
			face.draw_circle(c, rr, UiKit.RED)
			UiKit.tier_hold(true)  # 알림 점 숫자는 점 크기에 묶인다 (2026-12-19)
			UiKit.text(face, s, c + Vector2(0.0, 6.0), 16, UiKit.WHITE, true, 1)
			UiKit.tier_hold(false))
	_mail_btn.add_child(face)
	_mail_btn.button_down.connect(face.queue_redraw)
	_mail_btn.button_up.connect(face.queue_redraw)
	_mail_btn.pressed.connect(_open_mail)
	slot.add_child(_mail_btn)  # 위 바가 서면 그쪽으로 옮긴다 (_build_lobby)
	_mail_pop = MAIL_POPUP.new()
	_mail_pop.name = "MailPopup"
	$UI.add_child(_mail_pop)
	_overlays.append(_mail_pop)
	_mail_pop.claimed.connect(_on_mail_claimed)
	_mail_poll = 0.0  # 로비가 서면 바로 한 번 묻는다


func _open_mail() -> void:
	Sfx.play("click")
	if _mail_pop != null:
		_mail_pop.open()


## 우편 목록을 주기적으로 새로 받는다(POLL_SEC) — 버튼의 빨간 점·플레이 탭 알림 점이 따라간다.
func _tick_mail(delta: float) -> void:
	if _mail_btn == null:
		return
	if _mail_seen != MAIL_BOX.stamp:
		_mail_seen = MAIL_BOX.stamp
		var pending := MAIL_BOX.count()
		if pending > _mail_count:
			if _mail_bounce:
				_mail_bounce.kill()
			_mail_btn.pivot_offset = _mail_btn.size / 2
			_mail_bounce = _mail_btn.create_tween()
			_mail_bounce.tween_property(_mail_btn,"scale",Vector2.ONE*1.16,0.13)
			_mail_bounce.tween_property(_mail_btn,"scale",Vector2.ONE,0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_mail_count = pending
		for c in _mail_btn.get_children():
			(c as CanvasItem).queue_redraw()
		if _tabs != null:
			_tabs.queue_redraw()
	if not MAIL_BOX.available() or MAIL_BOX.local:
		return
	_mail_poll -= delta
	if _mail_poll <= 0.0:
		_mail_poll = MAIL_BOX.POLL_SEC
		MAIL_BOX.refresh()


## 서버가 우편을 새로 보냈다(쿠폰) — 기다리지 않고 목록을 다시 받는다.
func _on_mail_arrived() -> void:
	_mail_poll = MAIL_BOX.POLL_SEC
	MAIL_BOX.refresh()


## 우편을 받았다 — 지갑·화면을 맞추고 단계가 오른 냥이는 해금 팝업으로.
func _on_mail_claimed(results: Array) -> void:
	for r: Dictionary in results:
		for it: Dictionary in r.get("items", []):
			if str(it.get("kind", "")) == "cat" and bool(it.get("grade_up", false)):
				_unlock_queue.append({"cat": str(it.id), "grade": int(it.get("grade", 1))})
	_refresh_currency()
	if is_instance_valid(_battle):
		_battle.refresh()
	if _wpn != null:
		_wpn.refresh()
	if _tabs != null:
		_tabs.queue_redraw()
	if not _unlock_queue.is_empty():
		_flush_unlocks()


# --- 출석체크 (2026-12-14 원더, docs/systems/attendance.md) ------------------------------------


func _build_attend() -> void:
	if not Bm.attend_on():
		return
	_attend_pop = ATTEND_POPUP.new()
	_attend_pop.name = "AttendPopup"
	$UI.add_child(_attend_pop)
	_overlays.append(_attend_pop)
	_attend_pop.rewarded.connect(func() -> void:
		_refresh_currency()
		if _tabs != null:
			_tabs.queue_redraw())
	_attend_pop.vip_pressed.connect(func() -> void:  # VIP 띠의 [VIP 보기] → 상점 탭 맨 위(출석 · VIP 카드)
		if _lobby:
			_lobby_goto(TAB_SHOP)
		_shop.open())


## 플레이 탭 출석 버튼과 자동 출석이 같은 팝업을 사용한다.
func _open_attend() -> void:
	if _attend_pop == null:
		return
	if _store != null:
		_store.attend()
		return
	_attend_pop.open()


## 오늘 아직 출석하지 않았으면 팝업 — 스플래시를 넘긴 뒤(첫 닉네임 창이 있으면 그 뒤) · 판 뒤 로비 · 앱 복귀.
## tests/ 시험 실행은 끈다(`-- --attend-ask` 로 켠다).
func _maybe_attend() -> void:
	if not _splash and not (_first_nick != null and _first_nick.visible) and not _update_open() and _cg_room_entry():
		return
	if _attend_pop == null or (_store != null and _store.layer.visible) or _splash or Bm.attend_done() or _attend_pop.visible:
		return
	if _first_nick != null and _first_nick.visible:
		return
	if _update_open():
		return
	var args := OS.get_cmdline_user_args()
	if not ("--attend-ask" in args) and DevRun.offline():
		return
	_open_attend()


# --- 스토어 새 버전 알림·강제 (2026-12-18 원더, docs/systems/app_update.md) -----------------------
## 스플래시를 넘길 때(판 뒤 로비 포함) 한 번 서버·스토어를 본다. 강제 창은 로비를 통째로 막고,
## 알림 창은 앱을 켤 때 한 번 — 닫으면 첫 닉네임·출석 창이 이어서 뜬다.
var _update_pop: Control
var _update_checked := false


func _check_update() -> void:
	if not _lobby or _update_checked:
		return
	_update_checked = true
	if _update_pop == null:
		_update_pop = UPDATE_POPUP.new()
		_update_pop.name = "UpdatePopup"
		$UI.add_child(_update_pop)
		_overlays.append(_update_pop)
		_update_pop.finished.connect(_on_update_closed)
	var kind: String = await _update_pop.check()
	if kind != "" and is_inside_tree():
		_raise(_update_pop)
		_sync_hud()


func _update_open() -> bool:
	return _update_pop != null and _update_pop.visible


func _on_update_closed() -> void:
	_sync_hud()
	if _need_first_nick():
		_open_first_nick.call_deferred()
	else:
		_maybe_attend.call_deferred()

# Old rank, reward, help and energy cards are authored at different scales.
func _lobby_card(card: Control,overlay: Control) -> void:
	card.set_meta("lobby_keys",true)
	var k := card.size.x/354.0
	if overlay is BATTLE_RANK or overlay is BATTLE_INFO or overlay is MODE_INFO:
		var content: Control = overlay.get("_body")
		var shift := maxf(0,61*k-content.position.y)
		content.position.y += shift
		content.scale.y = (content.size.y-shift)/content.size.y
		var title_label: Label = overlay.get("_head")
		title_label.position.y = 34*k-title_label.size.y/2
		title_label.add_theme_color_override("font_color",MeadowUI.NAVY)
	if card is Panel:
		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = Color.WHITE
		panel_style.border_color = MeadowUI.NAVY
		panel_style.set_border_width_all(roundi(3*k))
		panel_style.set_corner_radius_all(roundi(27*k))
		card.add_theme_stylebox_override("panel",panel_style)
	for child in card.get_children():
		if not child is Button or child.position.x<card.size.x*0.7 or child.position.y>70 or child.size.x>80:
			continue
		var x := child as Button
		x.size = Vector2(48,49)*k
		x.position = Vector2(295,10)*k
		x.accessibility_name = "닫기" if TranslationServer.get_locale().begins_with("ko") else "Close"
		for node in x.get_children():
			if node is Control: node.hide()
		for conn in x.draw.get_connections():
			x.draw.disconnect(conn.callable)
		for st in ["normal","pressed","hover","focus","disabled","hover_pressed"]:
			x.add_theme_stylebox_override(st,StyleBoxEmpty.new())
		x.draw.connect(func():
			var down := x.button_pressed
			var p := Vector2(24,22 if not down else 26)*k
			x.draw_circle(Vector2(24,25)*k,19.5*k,MeadowUI.NAVY,true,-1,true)
			x.draw_circle(Vector2(24,25)*k,17.5*k,Color("b3cfed"),true,-1,true)
			x.draw_circle(p,16*k,Color.WHITE,true,-1,true)
			for i in [-1,1]:
				var d := Vector2(5,5*i)*k
				x.draw_line(p-d,p+d,MeadowUI.NAVY,1.8*k,true))
		x.move_to_front()

func _lobby_pair(left: Button,right: Button,body: Control) -> void:
	var k := (body.size.x+80)/354.0
	for b in [left,right]:
		b.size = Vector2(155,55)*k
		b.position = Vector2((18 if b==left else 181)*k-40,body.size.y+40-80*k)
		_lobby_style(b,b==right,k)

func _lobby_style(b: Button,primary: bool,k: float) -> void:
	for st in ["normal","hover","pressed","hover_pressed","disabled"]:
		var sb := StyleBoxFlat.new()
		var down: bool = st.contains("pressed")
		sb.bg_color = Color("ffe229") if primary else Color.WHITE
		if down: sb.bg_color = sb.bg_color.darkened(0.07)
		if st=="disabled": sb.bg_color = Color("dfe9f3")
		sb.border_color = Color("aabed5") if st=="disabled" else MeadowUI.NAVY
		sb.set_border_width_all(roundi(2.5*k))
		sb.set_corner_radius_all(roundi(14*k))
		sb.border_width_bottom += 0 if down or st=="disabled" else roundi(3*k)
		b.add_theme_stylebox_override(st,sb)
	for prop in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(prop,MeadowUI.NAVY)

var _energy_view: Control
var _energy_shop_origin := -1

func open_energy_pop() -> void:
	if not _show_energy(-1):
		super()

func _open_plays_pop(mode: int) -> void:
	if Bm.energy_mode(mode) and _show_energy(mode): return
	super(mode)

func _show_energy(mode: int) -> bool:
	if not _lobby or vh<=vw or not _battle is MEADOW_LOBBY or _energy_btn==null:
		return false
	if _energy_view==null:
		_energy_view = preload("res://mobile/ui/meadow_energy.gd").new()
		_energy_view.name = "EnergyRefill"
		$UI.add_child(_energy_view)
		_overlays.append(_energy_view)
		_energy_view.shop_requested.connect(_energy_shop)
		_energy_view.play_requested.connect(func(request: int):
			if request==Bm.PLAY_SINGLE: _start_solo()
			elif request==Bm.PLAY_MULTI: _start_coop())
	_energy_view.open(mode,_energy_btn,_store!=null and Bm.iap_on())
	return true

func _energy_shop() -> void:
	_energy_shop_origin = _energy_view.mode
	_store.from_energy = true
	_lobby_goto(TAB_SHOP,false)
	_store.change(1)

func _back_to_energy() -> void:
	if not _store.from_energy or _store.layer.visible: return
	_store.from_energy = false
	_lobby_goto(TAB_BATTLE,false)
	_show_energy(_energy_shop_origin)

func _refresh_energy_pop() -> void:
	super()
	if vh<=vw: return
	var body: Control = _plays_pop.get_meta("body")
	var k := (body.size.x+80)/354.0
	for b: Button in [_plays_ad,_plays_buy,_plays_vip]:
		b.size = Vector2(318,44)*k
		b.position = Vector2((body.size.x-b.size.x)*0.5,108 if b==_plays_ad else 219)
		_lobby_style(b,b==_plays_ad,k)

const FinishUI := preload("res://mobile/ui/meadow_finish.gd")
var _new_cat_panel: Control

func _resume_survival_room() -> void:
	if (_unlock_pop!=null and _unlock_pop.visible) or not _unlock_queue.is_empty() or Engine.has_meta("battle_unlocks"):
		return
	_open_matching(true)

func _open_unlock() -> void:
	super()
	if vh<=vw: return
	var fresh := int(_unlock_queue[_unlock_at].grade)<=1
	for child in _unlock_pop.get_children():
		if child is Panel: child.visible = not fresh
	if _new_cat_panel!=null: _new_cat_panel.visible = fresh
	if not fresh: return
	if _new_cat_panel==null:
		_new_cat_panel = Control.new()
		_unlock_pop.add_child(_new_cat_panel)
		_new_cat_panel.draw.connect(func() -> void:
			if _unlock_at>=_unlock_queue.size(): return
			var p := FinishUI.new(_new_cat_panel,Vector2.ZERO,_new_cat_panel.size.x/354)
			p.unlock(str(_unlock_queue[_unlock_at].cat),_unlock_t))
		var ok := Button.new()
		ok.pressed.connect(_next_unlock)
		_new_cat_panel.add_child(ok)
		var go := Button.new()
		go.pressed.connect(func() -> void: _unlock_go.pressed.emit())
		_new_cat_panel.add_child(go)
	var u := minf(vw/390.0,(vh-sa.x-sa.y)/430.0)
	_new_cat_panel.size = Vector2(354,397)*u
	_new_cat_panel.position = (Vector2(vw,vh)-_new_cat_panel.size)/2
	for i in 2:
		var b := _new_cat_panel.get_child(i) as Button
		FinishUI.key(b,i==1,u)
		b.text = _unlock_btn.text if i==0 else ("캐릭터 선택" if FinishUI.ko() else tr("CHAR_UNLOCK_GO"))
		b.size = Vector2(154,55)*u
		b.position = Vector2(18+164*i,319)*u

var wallet_dialog
var wallet_origin := {}
var wallet_chip: Button
const WALLET_RETURN := &"meadow_wallet_return"

func _wallet_visible() -> bool:
	return wallet_dialog!=null and wallet_dialog.visible

func wallet_help(kind: String,id: String,cans: bool,price: int) -> void:
	if _wallet_visible(): return
	if wallet_dialog==null:
		wallet_dialog = preload("res://mobile/ui/meadow_wallet.gd").new()
		$UI.add_child(wallet_dialog)
		_overlays.append(wallet_dialog)
		wallet_dialog.travel.connect(wallet_travel)
	wallet_origin = {"kind":kind,"id":id,"tab":_pager.page,"gear":_gacha_tab}
	wallet_dialog.open(cans,price)

func wallet_travel(dest: int) -> void:
	if wallet_origin.is_empty(): return
	var ctx := wallet_origin
	wallet_origin = {}
	match ctx.kind:
		"cat": _close_char_pop()
		"gear": _wpn.close_pop()
		"retry":
			ctx.hits = _draw_book.hits.duplicate(true)
			ctx.groups = _draw_book.groups.duplicate(true)
			ctx.ordered = _draw_book.ordered
			ctx.fresh = _draw_book.fresh
			_draw_book.back()
			_draw_book.back()
	_draw_book.clear_notice()
	ctx.target = TAB_SHOP if dest>=0 else TAB_BATTLE
	GameState.set_meta(WALLET_RETURN,ctx)
	_lobby_goto(ctx.target,false)
	if dest>=0:
		_store.change(dest)
		if dest==0 and Bm.attend_on(): _store.attend.call_deferred()
	_sync_hud()

func wallet_pending() -> bool:
	return GameState.has_meta(WALLET_RETURN)

func wallet_back() -> void:
	if wallet_pending() and not _covering_page():
		_lobby_goto(GameState.get_meta(WALLET_RETURN).tab,false)

func wallet_install() -> void:
	var text: String = _draw_book.word("〈 돌아가기","〈 Back")
	wallet_chip = _draw_book.button(_pager.slots[TAB_BATTLE],Rect2(),wallet_back,text)
	wallet_chip.scale = _draw_book.scale
	wallet_chip.position = Vector2(10,82+_draw_book.inset)*wallet_chip.scale
	wallet_chip.size = Vector2(109,44)
	wallet_chip.draw.connect(func(): _draw_book.face(wallet_chip,Rect2(0,0,109,44),text,Color.WHITE,16))
	wallet_chip.visible = wallet_pending()

func wallet_page(i: int) -> void:
	if wallet_chip==null: return
	wallet_chip.hide()
	_draw_book.clear_notice()
	if not wallet_pending(): return
	var ctx: Dictionary = GameState.get_meta(WALLET_RETURN)
	if i==ctx.target:
		wallet_chip.visible = i==TAB_BATTLE
		return
	GameState.remove_meta(WALLET_RETURN)
	if i==ctx.tab: wallet_restore.call_deferred(ctx)

func wallet_restore(ctx: Dictionary) -> void:
	if _pager.page!=ctx.tab: return
	_sync_hud()
	match ctx.kind:
		"cat": _book.open_cat(ctx.id)
		"gear": _wpn.book.open_item(ctx.id)
		"draw","retry":
			_set_gacha_tab(ctx.gear)
			_draw_book.refresh()
			if ctx.kind=="retry":
				_draw_book.hits = ctx.hits
				_draw_book.groups = ctx.groups
				_draw_book.fresh = ctx.fresh
				_draw_book.ordered = ctx.ordered
				_draw_book.age = 2.0
				_draw_book.layout(_draw_book.RESULT)

