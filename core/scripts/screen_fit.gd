extends RefCounted
## 모바일 화면 맞춤 — 노치·펀치홀·홈 인디케이터의 안전 여백과 화면비 한계.
## (class_name 없이 preload로 참조. 모두 정적 함수)
##
## 가로 화면(PC·스팀)에서는 여백이 늘 0이라 배치가 달라지지 않는다.
##     const ScreenFit := preload("res://core/scripts/screen_fit.gd")
##     var sa := ScreenFit.safe(self)  # x = 위 여백, y = 아래 여백 (뷰포트 px)

## 이보다 넓은(정사각형에 가깝거나 누운) 화면에서는 세로 배치가 무너진다 —
## `WIDE_BASE` 비율의 세로 판을 가운데 두고 양옆을 비운다.
const MAX_RATIO := 0.9  # 폭 / 높이
## 세로 판의 뷰포트 크기. 2026-12-09 원더 "모바일 글자가 작다 — 더 크고 시원시원하게":
## 1080×1920 으로 짓던 화면을 900×1600 뷰포트에 지어 같은 폰에서 모든 UI(글자·버튼·카드)가
## `UI_ZOOM` 배 크게 보인다. 배치는 지금처럼 뷰포트 크기(vw·vh)로 계산한다 — docs/systems/mobile_layout.md 1절.
## 로비·타이틀(팝업 포함)만 키운다 — 인게임은 우물이 좁아지지 않게 `GAME_ZOOM`(1080×1920 그대로).
## 씬이 트리에 들어올 때(`_enter_tree`) `use_zoom()` 으로 바꾸므로 그 씬의 `_ready` 는 바뀐 크기를 본다.
const UI_ZOOM := 1.2
const GAME_ZOOM := 1.0
const DESIGN := Vector2i(1080, 1920)
const DESIGN_WIDE := Vector2i(1440, 1920)
const BASE := Vector2i(900, 1600)  # = DESIGN / UI_ZOOM (로비)
const WIDE_BASE := Vector2i(1200, 1600)
## 지금 쓰는 배율 — fit_window() 가 창 크기가 바뀔 때 이 값으로 다시 맞춘다.
static var zoom := UI_ZOOM
## 안전 여백이 화면 높이의 이 비율을 넘으면 잘못된 값으로 보고 자른다.
const MAX_INSET := 0.08

## 테스트용 — 0 이상이면 기기 값 대신 쓴다 (뷰포트 px, 위·아래).
static var debug_safe := Vector2(-1.0, -1.0)

## PC용 Google Play Games 가로 화면 (docs/systems/play_pc.md). 참이면 모바일 빌드도
## 1920×1080 가로 판으로 그린다 — `Platform` 이 PC 를 알아채거나 `--play-pc` 인자로 켠다.
const LAND_BASE := Vector2i(1920, 1080)
## 2026-12-16 원더: PC용 플레이 게임즈도 휴대폰과 같은 세로 화면으로. 참으로 바꾸면 가로 판(9~11절)이 다시 켜진다.
const PLAY_PC_LANDSCAPE := false
static var landscape := false
## PC 가로 로비의 왼쪽 탭 레일 폭 (docs/systems/play_pc.md 10절). 타이틀(로비)만 켠다 — 그동안
## 타이틀 UI 층은 이만큼 오른쪽으로 밀려 있고, 화면 크기를 재는 페이지는 `ui_size()` 로 그만큼 좁게 본다.
static var ui_left := 0.0


## 화면(UI 층) 크기 — 왼쪽 레일 자리를 뺀다. 레일이 없으면 뷰포트 크기 그대로.
static func ui_size(node: Node) -> Vector2:
	var vp := node.get_viewport().get_visible_rect().size
	return Vector2(vp.x - ui_left, vp.y)


static func portrait(vp: Vector2) -> bool:
	return vp.y > vp.x


## 위·아래 안전 여백 (뷰포트 px). 가로 화면이면 0.
static func safe(node: Node) -> Vector2:
	var vp := node.get_viewport().get_visible_rect().size
	if not portrait(vp):
		return Vector2.ZERO
	var out := Vector2.ZERO
	if debug_safe.x >= 0.0:
		out = debug_safe
	elif OS.has_feature("android") or OS.has_feature("ios"):
		var win := Vector2(DisplayServer.window_get_size())
		var area := DisplayServer.get_display_safe_area()
		if win.y > 0.0 and area.size.y > 0:
			var k := vp.y / win.y
			out = Vector2(area.position.y, win.y - area.end.y) * k
	return Vector2(clampf(out.x, 0.0, vp.y * MAX_INSET),
			clampf(out.y, 0.0, vp.y * MAX_INSET)).round()


## 모바일 창의 늘림 규칙: 세로로 긴 화면은 expand(화면을 꽉 채운다), 누웠거나
## 정사각형에 가까우면 세로 판을 가운데에 둔다(휴대폰 웹을 눕혔을 때 · 폴드 펼침).
static func fit_window(win: Window) -> void:
	var sz := Vector2(win.size)
	if sz.x <= 0.0 or sz.y <= 0.0:
		return
	if landscape:  # PC 가로: 1920×1080 판, 창 비율이 달라도 빈 띠 없이 늘린다
		if win.content_scale_size != LAND_BASE:
			win.content_scale_size = LAND_BASE
		if win.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND:
			win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		return
	var wide := sz.x / sz.y > MAX_RATIO
	var base := zoomed(DESIGN_WIDE if wide else DESIGN)
	var aspect := Window.CONTENT_SCALE_ASPECT_KEEP if wide \
			else Window.CONTENT_SCALE_ASPECT_EXPAND
	if win.content_scale_size != base:
		win.content_scale_size = base
	if win.content_scale_aspect != aspect:
		win.content_scale_aspect = aspect


static func zoomed(design: Vector2i) -> Vector2i:
	return Vector2i((Vector2(design) / zoom).round())


## 세로 창의 UI 배율을 바꾼다 (로비 `UI_ZOOM` / 인게임 `GAME_ZOOM`). 씬의 `_enter_tree` 에서 부른다 —
## 가로 판(PC·Play PC)이면 아무것도 안 한다. 시험 캡처처럼 창이 이미 세로 판이면 그 비율 갈래(넓은 판)를 지킨다.
static func use_zoom(node: Node, z: float) -> void:
	zoom = z
	# ui_kit 은 여기를 preload 하는 스크립트들과 얽혀 있어 실행 때 불러온다.
	var uk: GDScript = load("res://core/scripts/ui_kit.gd")
	uk.text_k = 1.0
	uk.tiers_on = false
	uk.view_k = 1.0
	uk.MUTED = Color(0.17, 0.16, 0.2, 0.55)
	uk.SOFT = Color(0.17, 0.16, 0.2, 0.35)
	if landscape:
		zoom = GAME_ZOOM  # 가로 판은 배율을 쓰지 않는다
		return
	var win := node.get_window()
	if win == null:
		return
	var cur := win.content_scale_size
	if cur.y <= cur.x:
		zoom = GAME_ZOOM
		return
	uk.text_k = uk.TEXT_ZOOM  # 모바일 세로: 글자 ×1.2 (2026-12-11)
	# 글자 5단계·회색 글자 금지 (2026-12-19 원더 UI/UX 검토 2차 — docs/art/ui_spacing.md 7절).
	# 로비(UI_ZOOM)는 모든 글자를 단계에 맞추고, 인게임(GAME_ZOOM)은 판·계기판 배치를 지키려고 끈다 —
	# 인게임 위 팝업(결과·일시정지)은 UiKit.tier_scope() 로 그리는 동안만 켠다.
	uk.view_k = z
	uk.tiers_on = z != GAME_ZOOM
	uk.MUTED = uk.DESC_INK
	uk.SOFT = uk.DESC_INK
	var wide := win.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP
	var base := zoomed(DESIGN_WIDE if wide else DESIGN)
	if cur != base:
		win.content_scale_size = base
