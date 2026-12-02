extends "res://core/scripts/title.gd"
## 모바일 타이틀 — core 타이틀을 상속, 세로 화면(1080×1920) 레이아웃.
## 로고·메뉴·오버레이 배치는 core가 화면 비율로 알아서 계산한다.


const BootScript := preload("res://core/scripts/boot.gd")
## 업적 화면은 모바일에만 있다 — 스팀은 오버레이가 그 일을 한다.
const ACHV_PANEL := preload("res://mobile/ui/achievements_panel.gd")
const SHOP_PAGE := preload("res://mobile/ui/shop_page.gd")

var _achv: Control
var _shop: Control  # 상점 (재화 [+])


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


## 모바일 메뉴에만 `업적` 카드를 하나 더 붙인다 (core의 훅).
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
