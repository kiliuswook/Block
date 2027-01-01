extends RefCounted
## Cat-Tris UI 키트 — 피그마 디자인(2026-09, 캣트리스 UI kit)의 팔레트·스타일·
## 드로잉 헬퍼를 한 곳에 모은다. 배경은 하늘색 + 발바닥/별 패턴, 카드는 흰 둥근
## 판(외곽선 없음), 버튼은 두꺼운 잉크 외곽선(#2c1b17, 5px) + 아래 두께감(베벨).
##
## class_name 없이 preload로 쓴다 (플랫폼 코드에서도 동일하게 참조 가능):
##     const UiKit := preload("res://core/scripts/ui_kit.gd")
##     UiKit.btn_primary(b, 34)
##
## 그림 에셋은 `shared/assets/ui/`(피그마에서 뽑은 원본)이고 `tex("coin.png")`로
## 읽는다 — 화면마다 아이콘을 다시 그리지 말고 여기 것을 쓸 것.

# --- 팔레트 (피그마 UI kit) --------------------------------------------------------

const SKY := Color("95dfff")  # 배경 하늘색
const SKY_PAW := Color("6fcbf5")  # 배경 패턴(발바닥·별) 색 — 30% 알파로 깐다
const SKY_DEEP := Color("95dfff")  # (예전 그라데이션용 — 이제 단색)
const CARD_SKY := Color("d6f3ff")  # 유저 HUD 카드 · 재화 알약 · 인게임 힌트 카드
const INK := Color("2c1b17")  # 모든 외곽선 (짙은 갈색)
const TEXT := Color("2d2d2d")  # 기본 글자
const BROWN := Color("2e1d00")  # 팝업 제목 (뽑기 결과 · 랭킹 · 레벨업)
const WHITE := Color("ffffff")
const CREAM := Color("fff3d0")  # 인게임 배너(마일스톤) 글자

const GREEN := Color("a8e63a")  # 주 버튼 (플레이 · 저장 · 확인)
const GREEN_DEEP := Color("6ea60b")
const GREEN_INK := Color("2a6800")  # 주 버튼 흰 글자의 그림자 (피그마 값)
const PRIMARY_OUTLINE := Color("122b00")  # 그 그림자가 렌더에서 보이는 테 색
const BTN_TEXT := Color("000000")  # 피그마 버튼 글자 (btn_normal · 초록 확인 버튼)
const NORMAL_DEEP := Color("888888")  # 피그마 btn_normal 두께 (일반_그림자)
const BLUE_DEEP := Color("1f83ae")  # 흰 CTA 버튼(캐릭터 변경하기 등)의 아래 두께
const GRAY_DEEP := Color("8a8a8a")  # 흰 보조 버튼의 아래 두께
const GAUGE := Color("1362ff")  # 경험치 바
const YELLOW := Color("ffe040")  # 탭 활성 · 선택 타일 · 랭킹 프레임
const YELLOW_DEEP := Color("dfb302")
const RED_TAB := Color("ff5355")  # 나만의 냥이 탭
const GRAY_TAB := Color("bcbcbc")  # 비활성 탭
const PANEL := Color("f1f1f1")  # 카드 안 회색 판 (키캡 도감 · 기계 판 · 결과 통계)
const PANEL_LINE := Color("dadada")
const NAVY := Color("1e2b45")  # 우물 · NEXT 판 · 모드 카드 미리보기
const LABEL := Color("b4b4b4")  # 계기판 소제목 (LEVEL · SCORE …)
const LAVENDER := Color("eae8ff")  # 캔 뽑기 열의 기계 판
const TRAY := Color("fff3be")  # 뽑기 결과 트레이 · 결과 보상 칩
const RANK_BLUE := Color("6ad4ff")  # 누적 랭킹 프레임
const RANK_BLUE_TAB := Color("42859f")
const PEACH := Color("ffe6c6")  # 나만의 냥이 프리뷰 판

# 예전 이름들 — 기존 호출부(보드·터치 버튼·커스터마이저)가 그대로 쓴다.
const ORANGE := Color("f7861d")
const ORANGE_DEEP := Color("d1660a")
const GOLD := Color("f5b400")
const GOLD_DEEP := Color("b8860b")
## 밝은 바탕 위 금색 글자 — GOLD_DEEP(대비 3:1)은 테·두께용, 글자는 이 색(4.5:1↑) (12-25 UI/UX 4차 62)
const GOLD_TEXT := Color("8a6400")
## 밝은 바탕 위 초록·빨강 글자 (같은 까닭 — GREEN_DEEP 2.7:1 · RED 2.8:1)
const GREEN_TEXT := Color("3d7300")
const RED_TEXT := Color("c0392b")
const CYAN := Color("5cc4ea")
const CYAN_DEEP := Color("2f9cc4")
const PURPLE := Color("9b5de5")
const PURPLE_DEEP := Color("7038c0")
const RED := Color("ff5355")
const RED_DEEP := Color("c53a24")
const PINK := Color("f9a9a0")
## 통조림 캔 — 주간 랭킹 보상으로만 들어오는 두 번째 재화 (은빛 + 붉은 라벨).
const CAN := Color("cfd8e3")
const CAN_DEEP := Color("8794a6")
const CAN_LABEL := Color("e05a49")

## 보조 텍스트 (흰 패널 위). 모바일 세로는 ScreenFit 이 DESC_INK(#6B5544)로 바꾼다 — 회색 글자 금지(2026-12-19).
static var MUTED := Color(0.17, 0.16, 0.2, 0.55)
static var SOFT := Color(0.17, 0.16, 0.2, 0.35)  # 더 흐린 보조 텍스트

const BORDER := 5  # 버튼 외곽선 두께 (피그마 5px)
const RADIUS := 20  # 기본 모서리 반경
const BEVEL := 10  # 버튼 아래 두께감

const DIM := Color("292929", 0.86)  # 팝업 뒤 어두운 딤 (피그마 #292929)
const DIM_SOFT := Color("676767", 0.8)  # 랭킹 팝업 딤

const ASSET_DIR := "res://shared/assets/ui/"

# 로고 블록 글자용 팔레트 (예전 코드 로고 — 지금 로고는 logo.png 그림이다)
const LOGO_COLORS := [CYAN, GOLD, RED, WHITE, GOLD, ORANGE, GOLD_DEEP, CYAN]

# 3×5 블록 폰트 — 블록 글자용. 각 행의 '#'이 블록 한 칸.
const GLYPHS := {
	"A": ["_#_", "#_#", "###", "#_#", "#_#"],
	"C": ["###", "#__", "#__", "#__", "###"],
	"E": ["###", "#__", "##_", "#__", "###"],
	"I": ["###", "_#_", "_#_", "_#_", "###"],
	"M": ["#_#", "###", "###", "#_#", "#_#"],
	"O": ["###", "#_#", "#_#", "#_#", "###"],
	"P": ["##_", "#_#", "##_", "#__", "#__"],
	"R": ["##_", "#_#", "##_", "#_#", "#_#"],
	"S": ["###", "#__", "###", "__#", "###"],
	"T": ["###", "_#_", "_#_", "_#_", "_#_"],
	"-": ["___", "___", "###", "___", "___"],
	" ": ["___", "___", "___", "___", "___"],
}

static var _tex_cache: Dictionary = {}

## 모바일 세로 글자 배율 — 2026-12-11 원더 "텍스트 크기를 지금보다 20% 키워줘".
## `ScreenFit.use_zoom()` 이 세로 판이면 TEXT_ZOOM, 가로(PC) 판이면 1.0 으로 둔다.
## 글자 크기는 모두 `fs()` 를 거친다(label · text · 버튼 · text_width · fit_size).
## 자세한 값은 docs/systems/mobile_layout.md 1절.
const TEXT_ZOOM := 1.2
static var text_k := 1.0


## 글자 5단계 (2026-12-19 원더 "글자가 너무 작고 메인 버튼 사이즈도 너무 작다" — UI/UX 검토 2차,
## docs/art/ui_spacing.md 7절). 값은 **화면에 그려지는 크기**(1080 폭 화면 px)다:
## 설명 최소 36 · 본문 42 · 카드 제목·숫자 56 · 화면 제목 72 · 결과 등수 96.
## 모바일 세로에서 `tiers_on` 이면 fs() 가 모든 글자를 가장 가까운 단계로 맞추고(36 아래는 36으로 올린다),
## 108 넘는 연출 숫자·로고는 그대로 둔다. 인게임 판·계기판은 배치를 지키려고 끈다(`tiers_on` false — main.gd),
## 인게임 위 팝업(결과·일시정지)은 `tier_scope()` 로 잠깐 켠다.
const TIER_DESC := 36
const TIER_BODY := 42
const TIER_TITLE := 56
const TIER_HEAD := 72
const TIER_RANK := 96
const TIERS := [TIER_DESC, TIER_BODY, TIER_TITLE, TIER_HEAD, TIER_RANK]
const TIER_FREE := 108  # 이보다 큰 글자(로고·큰 연출 숫자)는 단계에 맞추지 않는다
static var tiers_on := false
static var _tier_force := 0
static var _tier_hold := 0
## 뷰포트 px → 화면 px 배율(로비 1.2 · 인게임 1.0) — ScreenFit.use_zoom() 이 넣는다.
static var view_k := 1.0
## 판을 통째로 줄여 그리는 화면(상점 본문 ×_k 등)이 짓는 동안만 넣는 배율 — 줄어든 뒤에도 글자가 5단계에 서게 (2026-12-25 UI/UX).
## 짓는 함수 앞뒤로 parent_k = k / 1.0 을 넣는다. 그리기 시점(_draw)에는 1.0 이다.
static var parent_k := 1.0
## 설명 글 색 — 회색 글자 금지(#6B5544 이상 진하게). 모바일 세로에서 MUTED·SOFT 가 이 색이 된다(ScreenFit).
const DESC_INK := Color("6b5544")


## 디자인 글자 크기 → 실제로 그릴 크기 (모바일 세로 ×1.2, 단계가 켜져 있으면 5단계로 맞춤).
static func fs(size: int) -> int:
	if text_k == 1.0:
		return size
	var px := size * text_k
	if not _tiers_active():
		return int(round(px))
	var vk := view_k * parent_k
	# 올림 — 반올림이면 부모 배율에 따라 화면 35.x px 로 단계(36) 아래가 됐다 (2026-12-25 UI/UX 2차)
	return int(ceil(tier_px(px * vk) / vk - 0.02))


## 그리는 자리(ci)의 쉬는 배율 — 부모 Control 들의 scale 을 곱한다. 열림 연출(UiMotion)의 잠깐 배율·누름 몸짓은 빼고
## 연출이 끝난 뒤의 값을 쓴다 (그 사이에 그린 글자가 작게 굳지 않게). 2026-12-25 UI/UX 2차.
static func rest_k(ci: CanvasItem) -> float:
	var k := 1.0
	var n: Node = ci
	while n != null and not (n is CanvasLayer) and not (n is Viewport):
		if n is Control:
			var c := n as Control
			if c.has_meta("ui_motion_base"):
				k *= (c.get_meta("ui_motion_base") as Vector2).y
			elif not c.has_meta("squish_tw"):
				k *= c.scale.y
		elif n is Node2D:
			k *= (n as Node2D).scale.y
		n = n.get_parent()
	return k


## 그려 쓰는 글자(_draw)의 크기 — fs() 와 같은데, 그 자리가 통째로 줄어 그려지면(상점 본문·팝업 카드 배율)
## 그 배율까지 넣어 화면에서 5단계(36 px~)에 서게 한다. 짓는 동안(parent_k ≠ 1) 은 fs() 그대로.
## 2026-12-25 UI/UX 2차: Label 만 단계에 맞고 그려 쓰는 글자는 32·28 px 로 남아 있었다.
static func fs_at(ci: CanvasItem, size: int) -> int:
	if ci == null or parent_k != 1.0 or not _tiers_active():
		return fs(size)
	var k := rest_k(ci)
	if absf(k - 1.0) < 0.01 or k <= 0.0:
		return fs(size)
	parent_k = k
	var out := fs(size)
	parent_k = 1.0
	return out


## 팝업 ✕ (2026-12-25 UI/UX 점검: 화면에서 그림 ≥ 96 px · 누르는 칸 ≥ 120 px, 모든 팝업 같은 자리)
const CLOSE_PX := 88.0
const CLOSE_PAD := 16.0
const CLOSE_TOP := 18.0  # 카드 위에서 — 그림 끝(106)이 본문(위 110)에 닿지 않게
## 팝업 주 버튼(확인·취소·받기 …) 화면 높이 하한 — lift_small 이 올린다 (2026-12-25 UI/UX 점검 결정)
const MAIN_BTN_PX := 120.0
## 팝업 주 버튼 글자 화면 크기 — 5단계의 본문(42) 하나 (12-25 UI/UX 4차 63)
const MAIN_BTN_FONT_PX := 42.0


## 팝업 제목 글자 크기 — 세로 화면은 화면에서 늘 POPUP_TITLE_PX(56, 5단계 '제목') 가 되게 카드 배율 k 로 나눈 값
## (2026-12-25 UI/UX: 팝업마다 35~86 px 로 제각각이었다). 가로(PC)는 design 그대로 fs().
const POPUP_TITLE_PX := 56
static func popup_title_size(design: int, card_k: float) -> int:
	if not _tiers_active() or card_k <= 0.0:
		return fs(design)
	return int(round(POPUP_TITLE_PX / (card_k * view_k)))


## 팝업이 열릴 때 부른다 — 카드를 통째로 줄여 그려서 화면에서 36 px(5단계 최소) 아래가 된 Label·Button 글자를
## 36 px 로 올린다 (2026-12-25 UI/UX 점검: 팝업 카드 배율 0.85~0.95 가 단계 글자를 30~34 px 로 깎았다).
## 칸이 좁으면 TextFit 이 다시 줄인다(하한 0.85) — 그런 칸은 화면마다 넓힌다. meta `tier_free` 는 건너뛴다.
## 팝업 주 버튼(넓은 글자 버튼 — 확인·취소·받기·모두 받기 …)이 화면에서 MAIN_BTN_PX 보다 낮으면 아래 끝을 두고 위로 키운다.
## 목록(ScrollContainer) 안 버튼·토글(탭)·글자 없는 버튼(그려 쓰는 버튼은 meta `main_btn` 을 단다)·meta `no_lift` 는
## 건드리지 않는다 (2026-12-25 UI/UX 점검 결정).
static func _lift_main_btn(b: Button, root: Node) -> void:
	if (b.text.strip_edges() == "" and not b.has_meta("main_btn")) or b.toggle_mode or b.has_meta("no_lift") \
			or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		return
	var p := b.get_parent()
	while p != null and p != root:
		if p is ScrollContainer:
			return
		p = p.get_parent()
	var k := b.get_global_transform_with_canvas().get_scale().y * view_k
	if k <= 0.0 or b.size.x * k < 280.0:
		return
	# 팝업 주 버튼 글자는 화면 MAIN_BTN_FONT_PX 하나로 (12-25 UI/UX 4차 63: 팝업마다 36~48 px 로 달랐다).
	# 긴 번역은 TextFit 이 줄인다(tf_base 를 같이 바꾼다).
	if b.text.strip_edges() != "":
		var want := int(ceil(MAIN_BTN_FONT_PX / k - 0.01))
		b.add_theme_font_size_override("font_size", want)
		if b.has_meta("tf_base"):
			b.set_meta("tf_base", want)
			b.remove_meta("tf_set")
	if b.size.y * k >= MAIN_BTN_PX - 0.5:
		return
	var need := ceilf(MAIN_BTN_PX / k)
	if b.get_parent() is Container:
		b.custom_minimum_size.y = need
		return
	b.position.y -= need - b.size.y
	b.size.y = need


## 빈 상태(목록이 비었다·불러오는 중·실패) 글 위에 있는 그림 하나를 얹는다 — 글 칸 옆(같은 부모)에 두고 글과 같이 보이고 숨는다
## (Label 의 clip_text 가 자식까지 잘라 자식으로는 못 둔다). 그림은 이미 있는 것만 쓴다(기본 ghost_cat.png).
## 3차 43번(12-25): 쓰러진 유령 냥이는 판에서 쓰러졌을 때 그림이라 목록 빈 상태는 화면에 맞는 차분한 그림을 넘긴다(우편 art_mail · 순위 art_trophy · 프로필 art_medal).
## 2026-12-25 UI/UX 27번 "글 한 줄만 있던 빈 상태". 글 칸은 부모에 붙인 뒤 부른다.
static func empty_art(label: Control, tex_name := "ghost_cat.png", d := 150.0, air := 14.0) -> Control:
	var art := Control.new()
	art.name = "EmptyArt"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = Vector2(d, d)
	art.draw.connect(func() -> void: draw_tex(art, tex_name, Rect2(Vector2.ZERO, art.size)))
	var parent := label.get_parent()
	if parent == null:
		return art
	parent.add_child(art)
	var place := func() -> void:  # 가운데 맞춤 글이면 첫 줄 바로 위 (글 줄 수가 바뀌면 따라간다)
		if not is_instance_valid(art):
			return
		var top := 0.0
		if label is Label and (label as Label).vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
			var lb := label as Label
			var th := float(lb.get_visible_line_count() * lb.get_line_height())
			top = maxf(0.0, (lb.size.y - th) / 2.0)
		art.position = label.position + Vector2((label.size.x - d) / 2.0, top - d - air)
		art.visible = label.visible and (label as Label).text != "" if label is Label else label.visible
	label.draw.connect(place)
	label.visibility_changed.connect(place)
	place.call()
	return art


## 작은 버튼(목록 [받기]·탭·칩·? 아이콘)의 누르는 칸만 화면 min_px 까지 넓힌다 — 그림은 그대로 (core/scripts/hit_pad.gd).
## 이미 다른 스크립트가 붙은 버튼은 건드리지 않는다. 옆 버튼과 겹치지 않게 한쪽 pad_max 까지만.
static func grow_hit(b: Button, min_px := 120.0, pad_max := 28.0) -> void:
	if b == null:
		return
	if b.get_script() == null:
		b.set_script(load("res://core/scripts/hit_pad.gd"))
	if b.get_script() != null and b.has_method("hit_pad"):
		b.set("hit_min_px", min_px)
		b.set("hit_pad_max", pad_max)


static func lift_small(root: Node) -> void:
	if not _tiers_active() or root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Button:
			_lift_main_btn(n as Button, root)
		if not (n is Label or n is Button) or n.has_meta("tier_free"):
			continue
		var c := n as Control
		var txt: String = (c as Label).text if c is Label else (c as Button).text
		if txt.strip_edges() == "":
			continue
		var k := c.get_global_transform_with_canvas().get_scale().y * view_k
		if k <= 0.0:
			continue
		var cur := c.get_theme_font_size("font_size")
		var base := cur
		if c.has_meta("tf_set") and int(c.get_meta("tf_set")) == cur:
			base = int(c.get_meta("tf_base"))
		if base * k >= TIERS[0] - 0.5:
			continue
		var want := int(ceil(TIERS[0] / k - 0.01))
		c.add_theme_font_size_override("font_size", want)
		if c.has_meta("tf_base"):
			c.set_meta("tf_base", want)
			c.remove_meta("tf_set")


## 화면 px 글자 크기 → 5단계 중 가장 가까운 값 (36 아래는 36, TIER_FREE 넘으면 그대로).
static func tier_px(screen_px: float) -> float:
	if screen_px > TIER_FREE:
		return screen_px
	var best: float = TIERS[0]
	for t: int in TIERS:
		if absf(screen_px - t) < absf(screen_px - best):
			best = t
	return best


## 단계 크기를 코드 크기로 (fs() 를 거치면 정확히 그 단계가 된다) — 새 화면 코드는 숫자 대신 이것을 쓴다.
static func tier(screen_px: int) -> int:
	if text_k == 1.0:
		return screen_px
	return int(round(screen_px / (text_k * view_k * parent_k)))


## 글자를 칸에 맞춰 줄일 때의 하한 (원래 크기의 배수) — TextFit.MIN_K 와 같다.
const SHRINK_MIN := 0.85


static func _tiers_active() -> bool:
	return text_k != 1.0 and _tier_hold == 0 and (tiers_on or _tier_force > 0)


## 단계를 잠깐 끈다: 칸 높이가 정해진 작은 글자(빨간 알림 점 숫자·막대 안 n/m)만 — tier_hold(true) … tier_hold(false).
static func tier_hold(on: bool) -> void:
	_tier_hold = maxi(0, _tier_hold + (1 if on else -1))


## 인게임 위 팝업(결과·일시정지·부활)이 그리는 동안만 글자 단계를 켠다: tier_scope(true) … tier_scope(false).
static func tier_scope(on: bool) -> void:
	_tier_force = maxi(0, _tier_force + (1 if on else -1))
static var _bold: Font
static var _heavy: Font
static var _extra: Font
static var _black: Font


# --- 에셋 ---------------------------------------------------------------------


## 피그마에서 뽑은 UI 그림 (shared/assets/ui/<name>). 없으면 null.
static func tex(name: String) -> Texture2D:
	# 그림 UI(모바일)면 지금 스킨 폴더에 같은 이름이 있을 때 그것을 쓴다 (토이 스킨의 아이콘·블록 등).
	var key := name
	if _tex_skin_on():
		key = skin() + "/" + name
	if _tex_cache.has(key):
		return _tex_cache[key]
	var t: Texture2D = null
	if key != name and ResourceLoader.exists(skin_dir() + name):
		t = load(skin_dir() + name)
	elif name in ["sky_prize.png","shop_can_1.png","shop_gold_1.png","shop_gold_2.png"]:
		# Resting artwork shared by the store, wallet, mail and collection views.
		t = load(ASSET_DIR + "reward_parts/" + name)
	elif ResourceLoader.exists(ASSET_DIR + name):
		t = load(ASSET_DIR + name)
		# Trim the small ink spur above the fan, once per cached base icon.
		if t != null and name in ["wpn_gust.png", "wpn_gust_2.png"] and t.get_size() == Vector2(192,192):
			var img := t.get_image()
			var radius := 53.0 if name == "wpn_gust.png" else 54.0
			for x in range(47, 60):
				var edge := 81.0 - sqrt(radius * radius - pow(x + 0.5 - 65.0, 2))
				for y in range(23, 33):
					var color := img.get_pixel(x,y)
					color.a = minf(color.a, clampf(y+1.0-edge,0.0,1.0))
					img.set_pixel(x,y,color)
			t = ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


static func _tex_skin_on() -> bool:
	return jelly_on()


## 그림을 rect 안에 비율을 지키며 가운데 맞춰 그린다.
static func draw_tex(ci: CanvasItem, name: String, rect: Rect2,
		modulate := Color.WHITE) -> void:
	var t := tex(name)
	if t == null:
		return
	var ts := t.get_size()
	var s := minf(rect.size.x / ts.x, rect.size.y / ts.y)
	var size := ts * s
	ci.draw_texture_rect(t, Rect2(rect.position + (rect.size - size) / 2.0, size),
			false, modulate)
	_audit_pic(ci, Rect2(rect.position + (rect.size - size) / 2.0, size), name)


## 그림을 폭 w에 맞춰 (center 기준) 그린다. 그린 높이를 돌려준다.
static func draw_tex_w(ci: CanvasItem, name: String, center: Vector2, w: float,
		modulate := Color.WHITE) -> float:
	var t := tex(name)
	if t == null:
		return 0.0
	var ts := t.get_size()
	var h := w * ts.y / ts.x
	ci.draw_texture_rect(t, Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h)),
			false, modulate)
	_audit_pic(ci, Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h)), name)
	return h


# --- 젤리 스킨 (B안 '말랑 젤리', 2026-12-04 — 모바일 세로만) ----------------------
#
# 버튼·흰 카드·탭·로비 위/아래 바를 코드 도형 대신 그림(`shared/assets/ui/jelly/`)으로 그린다.
# 그림 다듬기는 `tools/jelly_ui.py`, 9칸 여백은 아래 JELLY_MARGINS(그 스크립트가 찍는 값).
# PC(가로·스팀)는 예전 그대로 — jelly_on() 이 거짓이면 모든 함수가 예전 StyleBoxFlat 을 낸다.
# 문서: docs/art/ui_jelly.md

const JellyBox := preload("res://core/scripts/jelly_box.gd")
## 그림 스킨: "toy" = E안 말랑 3D 토이(2026-12-07~ 지금 쓰는 것), "block" = D안 장난감 블록(보관),
## "jelly" = B안 말랑 젤리(보관). 스킨들은 같은 이름의 그림을 각자 폴더(`shared/assets/ui/<스킨>/`)에 둔다 —
## 그리는 코드는 하나다. 바꾸기: SKIN_DEFAULT, 또는 실행 인자 `--skin=block`.
## 문서 docs/art/ui_toy.md · ui_block.md · ui_jelly.md
const SKIN_DEFAULT := "block"  # 2026-12-07 원더: 토이(E안) → 다시 블록. 토이는 --skin=toy 로 보관
## 블록 버튼 윗변 돌기를 그릴까 (2026-12-07 원더: "버튼 위 블록 모양 홈 제거" → 끔). 버튼 사이 틈은 그대로 둔다.
const STUD_BUMPS := false
static var _skin := ""


static func skin() -> String:
	if _skin == "":
		_skin = SKIN_DEFAULT
		for a: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
			if a.begins_with("--skin="):
				_skin = a.trim_prefix("--skin=")
		if not SKINS.has(_skin):
			_skin = SKIN_DEFAULT
	return _skin


static func set_skin(name: String) -> void:
	_skin = name if SKINS.has(name) else SKIN_DEFAULT


## 우물 바닥색 — NEXT 판·모드 카드 미리보기·대전 미니 판이 같이 쓴다 (토이 스킨은 밝은 파랑, 그 밖엔 NAVY).
static func well_color() -> Color:
	if jelly_on():
		var w: Dictionary = skin_opt("well")
		if w.has("top"):
			return w["top"]
	return NAVY


## 테가 두껍고 안쪽 면이 따로 있는 스킨(블록·토이) — 카드 테를 rect 바깥으로 내밀고, 글자는 안쪽 면에만.
static func rimmed() -> bool:
	return skin() == "block" or skin() == "toy"


## 지금 스킨의 안쪽 면 표 (BLOCK_FACE / TOY_FACE).
static func face_table() -> Dictionary:
	return TOY_FACE if skin() == "toy" else BLOCK_FACE


static func skin_dir() -> String:
	return "res://shared/assets/ui/%s/" % skin()


## 스킨마다 다른 값 (바 밑 색·탭 타일 등). 없는 키는 젤리 값을 쓴다.
static func skin_opt(key: String) -> Variant:
	var o: Dictionary = SKINS[skin()]
	return o[key] if o.has(key) else SKINS["jelly"][key]


const SKINS := {
	"jelly": {
		"margins": JELLY_MARGINS,
		"topbar": true, "topbar_fill": Color("aceeef"),
		"tab_fill": Color("bbcbfa"), "deck_fill": Color("bbcbfa", 0.55),
		"tab_tiles": ["tile_pink", "tile_peach", "tile_green", "tile_blue", "tile_pink"],
		"tab_active": "tile_yellow", "tab_off": "btn_blue", "tab_off_mod": Color(1.45, 1.35, 1.2),
		"tab_off_text": Color("3d6fa8"), "card_tiles": ["tile_pink", "tile_blue"], "studs": false,
		"tab_text_on_tile": Color("2d2d2d"),
		"hud_card": "tile_blue", "pill_gold": "btn_white", "pill_can": "btn_white",
		"plus_circle": "circle_pink", "plus_ink": Color.WHITE, "gear": "circle_blue",
		"block_hi": true, "pad_ink": Color("2c1b17"), "well": {},
	},
	"block": {
		"margins": BLOCK_MARGINS,
		"topbar": false, "tab_fill": Color("7fc4f5"), "deck_fill": Color("7fc4f5", 0.6),
		"tab_tiles": ["btn_blue", "btn_blue", "btn_blue", "btn_blue", "btn_blue"],
		"tab_active": "btn_yellow", "tab_off": "btn_white", "tab_off_mod": Color.WHITE,
		"tab_off_text": Color("2d2d2d"), "card_tiles": ["tile_pink", "tile_blue"], "studs": true,
		"tab_text_on_tile": Color.WHITE,
		"hud_card": "btn_yellow", "pill_gold": "btn_blue", "pill_can": "btn_red",
		"plus_circle": "circle_white", "plus_ink": Color("2c1b17"), "gear": "btn_green",
	},
	# E안 말랑 3D 토이 (2026-12-07): 잉크 외곽선 없는 부드러운 비닐 장난감 — 라벤더 탭 · 노란 테 크림 카드.
	"toy": {
		"margins": TOY_MARGINS,
		"topbar": false, "tab_fill": Color("fbe8ef", 0.0), "deck_fill": Color("8ec3ee"),
		"tab_tiles": ["btn_lilac", "btn_lilac", "btn_lilac", "btn_lilac", "btn_lilac"],
		"tab_active": "btn_yellow", "tab_off": "btn_white", "tab_off_mod": Color.WHITE,
		"tab_off_text": Color("5b4636"), "card_tiles": ["tile_pink", "tile_blue"], "studs": false,
		"tab_text_on_tile": Color("4a3d6e"),
		"hud_card": "btn_yellow", "pill_gold": "btn_blue", "pill_can": "btn_red",
		"plus_circle": "circle_white", "plus_ink": Color("3d7fd8"), "gear": "btn_green",
		"block_hi": false, "pad_ink": Color("3f7fd0"),
		# 우물 (escape_board): 위·아래 바닥색, 안쪽 여백 띠, 바깥 테, 칸 줄
		"well": {"top": Color("5d93cf"), "bot": Color("4b7fbe"), "pad": Color("a8d4f6"),
				"rim": Color("86bdec"), "grid": Color(1, 1, 1, 0.10)},
	},
}
## 블록 스킨 그림 여백 + 돌기 색 (tools/block_ui.py 가 찍는 값). 돌기가 붙는 그림만 5번째 칸에 색.
const BLOCK_MARGINS := {
	"btn_green": [46, 46, 46, 51, "#82dc35"],
	"btn_yellow": [46, 46, 46, 51, "#ffe90f"],
	"btn_pink": [46, 46, 46, 51, "#ff9109"],
	"btn_blue": [46, 46, 46, 51, "#0187ff"],
	"btn_white": [46, 46, 46, 51, "#ffffff"],
	"btn_gray": [46, 46, 46, 51, "#bbbabb"],
	"btn_red": [46, 46, 46, 51, "#ff2326"],
	"field_cream": [46, 46, 46, 51],
	"glass_panel": [61, 97, 61, 61],
	"tile_pink": [44, 44, 44, 48],
	"tile_blue": [44, 44, 44, 48],
	"tile_green": [44, 44, 44, 48],
	"tile_peach": [44, 44, 44, 48],
	"tile_yellow": [44, 60, 44, 48],
	"tile_gray": [44, 44, 44, 48],
	"circle_white": [90, 96, 90, 96],
	"circle_blue": [90, 96, 90, 96],
	"circle_pink": [88, 96, 88, 96],
	"tabbar_glass": [43, 40, 43, 40],
	"bar_track": [24, 20, 24, 20],
	"bar_fill": [24, 20, 24, 20],
}
## 토이 스킨 그림 여백 (tools/toy_ui.py 가 찍는 값 — shared/assets/ui/toy/toy_margins.txt).
const TOY_MARGINS := {
	"btn_green": [64, 54, 64, 59],
	"btn_yellow": [64, 54, 64, 59],
	"btn_pink": [64, 54, 64, 59],
	"btn_blue": [64, 54, 64, 59],
	"btn_white": [64, 54, 64, 59],
	"btn_gray": [64, 54, 64, 59],
	"btn_red": [64, 54, 64, 59],
	"btn_lilac": [64, 54, 64, 59],
	"field_cream": [64, 54, 64, 59],
	"glass_panel": [53, 77, 53, 51],
	"tile_pink": [52, 52, 52, 56],
	"tile_blue": [52, 52, 52, 56],
	"tile_green": [52, 52, 52, 56],
	"tile_peach": [52, 52, 52, 56],
	"tile_yellow": [34, 34, 34, 35],
	"tile_gray": [52, 52, 52, 56],
	"circle_white": [93, 96, 93, 96],
	"circle_blue": [93, 96, 93, 96],
	"circle_pink": [92, 96, 92, 96],
	"tabbar_glass": [48, 42, 48, 42],
	"bar_track": [24, 20, 24, 20],
	"bar_fill": [24, 20, 24, 20],
}
## 토이 스킨 그림의 안쪽 면 [왼, 위, 오, 아래] 텍스처 px (tools/toy_ui.py 가 잰 값).
const TOY_FACE := {
	"btn": [14, 10, 14, 20],
	"glass_panel": [39, 63, 39, 37],
	"tile": [16, 14, 16, 26],
	"tile_yellow": [20, 20, 20, 21],
	"circle": [24, 20, 24, 34],
	"tabbar_glass": [16, 12, 16, 18],
}
## 블록 스킨 그림의 "안쪽 면" — 외곽선·옆 테·아래 두께(입술)를 뺀, 글자·아이콘이 앉아도 되는 자리.
## [왼, 위, 오, 아래] 텍스처 px (그림 가운데 줄·열의 밝기로 잰 값, 2026-12-04). skin_face() 가 화면 px 로 바꾼다.
const BLOCK_FACE := {
	"btn": [12, 8, 12, 25],  # btn_* · field_cream (높이 128): 면 y 6~103, 아래 입술 103~123 + 외곽선
	"tile": [10, 8, 10, 24],  # 흰 타일 (높이 200): 면 y 6~177
	"tile_yellow": [22, 33, 22, 27],  # 노란 테 타일: 테 안쪽 크림
	"circle": [10, 8, 10, 30],  # 동그라미 (높이 192): 면 y 7~162
	"glass_panel": [42, 69, 42, 50],  # 노란 테 판: 크림 안쪽 (위는 귀 포함)
	"tabbar_glass": [14, 12, 14, 20],
}
## 이름: [왼, 위, 오, 아래] (텍스처 px — jelly_margins.txt)
const JELLY_MARGINS := {
	"btn_green": [64, 54, 64, 54], "btn_yellow": [64, 54, 64, 54], "btn_pink": [64, 54, 64, 54],
	"btn_blue": [64, 54, 64, 54], "btn_white": [64, 54, 64, 54], "btn_gray": [64, 54, 64, 54],
	"btn_red": [64, 54, 64, 54], "panel": [61, 61, 61, 61], "circle": [92, 96, 92, 96],
	"tabbar": [48, 43, 48, 43], "topbar": [48, 43, 48, 43],
	# 2차 (시안 B 그대로): 유리 판·카드 타일·동그라미·게이지·숫자 칸
	"glass_panel": [61, 61, 61, 61], "tile_pink": [48, 48, 48, 48], "tile_blue": [48, 48, 48, 48],
	"tile_yellow": [48, 48, 48, 48], "tile_gray": [48, 48, 48, 48], "tile_green": [48, 48, 48, 48],
	"tile_peach": [48, 48, 48, 48], "topbar_glass": [48, 43, 48, 43],
	"tabbar_glass": [48, 43, 48, 43], "bar_track": [24, 20, 24, 20], "bar_fill": [24, 20, 24, 20],
	"field_cream": [46, 46, 46, 46], "circle_blue": [92, 96, 92, 96],
	"circle_white": [93, 96, 93, 96], "circle_pink": [93, 96, 93, 96],
}


## 로비 배경 그림(무지개 빛 하늘 + 발바닥)을 화면을 덮게 그린다. 그림이 없으면 거짓.
## part 를 주면(화면 좌표) 화면 전체에 깔았을 때 그 칸에 해당하는 조각만 (0,0)부터 그린다.
static func jelly_backdrop(ci: CanvasItem, size: Vector2, part := Rect2(), bg := "bg_lobby") -> bool:
	var t := tex_path(skin_dir() + bg + ".jpg")
	if t == null and bg != "bg_lobby":  # 인게임 배경(bg_game)이 없는 스킨은 로비 배경
		t = tex_path(skin_dir() + "bg_lobby.jpg")
	if t == null:
		return false
	var ts := t.get_size()
	var s := maxf(size.x / ts.x, size.y / ts.y)
	var d := ts * s
	var o := (size - d) / 2.0
	if part.has_area():
		var src := Rect2((part.position - o) / s, part.size / s)
		ci.draw_texture_rect_region(t, Rect2(Vector2.ZERO, part.size), src)
		return true
	ci.draw_texture_rect(t, Rect2(o, d), false)
	return true


## 젤리 동그라미(circle_blue/white/pink)를 중심·반지름으로.
static func draw_jelly_circle(ci: CanvasItem, name: String, c: Vector2, r: float,
		mod := Color.WHITE) -> void:
	var t := tex_path(skin_dir() + name + ".png")
	if t == null:
		ci.draw_circle(c, r, WHITE)
		return
	var k := 2.0 * r / t.get_size().y
	var d := t.get_size() * k
	ci.draw_texture_rect(t, Rect2(c - d / 2.0, d), false, mod)


## 네모 버튼을 젤리 동그라미 그림 버튼으로 (톱니 등). 누르면 살짝 내려앉는다.
static func jelly_circle_button(b: Button, name: String) -> void:
	b.add_theme_stylebox_override("normal", jelly_box(name, true))
	b.add_theme_stylebox_override("hover", jelly_box(name, true, 40.0, 0.0, false, Color(1.06, 1.06, 1.06)))
	b.add_theme_stylebox_override("pressed", jelly_box(name, true, 40.0, 6.0, true))
	b.add_theme_stylebox_override("disabled", jelly_box(name, true, 40.0, 0.0, false, Color(0.8, 0.8, 0.8)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## 젤리 게이지: 홈(bar_track) + 차오른 몫(bar_fill, mod 로 색). ratio 0~1.
static func draw_jelly_bar(ci: CanvasItem, r: Rect2, ratio: float, mod := Color.WHITE) -> void:
	draw_jelly(ci, "bar_track", r, true)
	if ratio <= 0.0:
		return
	var f := r.grow(-maxf(2.0, r.size.y * 0.12))
	f.size.x = maxf(f.size.y, f.size.x * clampf(ratio, 0.0, 1.0))
	draw_jelly(ci, "bar_fill", f, true, 40.0, 0.0, mod)
## 진행 막대 하나 — 그림 UI 면 젤리 게이지 그림(bar_track/bar_fill, 채움은 col 로 물들임), 아니면 둥근 도형
## (2026-12-06 원더 "코드로 그린 것은 아트로"). ratio 0~1.
static func progress_bar(ci: CanvasItem, r: Rect2, ratio: float, col: Color, track := PANEL_LINE) -> void:
	if jelly_on():
		draw_jelly_bar(ci, r, ratio, col.lightened(0.15))
		return
	var rad := int(r.size.y / 2.0)
	round_rect(ci, r, track, rad)
	if ratio > 0.0:
		round_rect(ci, Rect2(r.position, Vector2(maxf(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y), r.size.y)),
				col, rad)
## 끄면(테스트·전후 비교 캡처) 모바일에서도 예전 도형으로 그린다.
static var jelly_enabled := true
static var _jelly_arg := -1
static var _nojelly_arg := -1


static func jelly_on() -> bool:
	if not jelly_enabled:
		return false
	if _nojelly_arg < 0:  # 전후 비교·원인 가르기용 (그림마다 불려서 한 번만 읽는다)
		_nojelly_arg = 1 if OS.get_cmdline_user_args().has("--no-jelly") else 0
	if _nojelly_arg == 1:
		return false
	if OS.has_feature("mobile"):
		return true
	if preload("res://core/scripts/boot.gd").dev_platform == "mobile":
		return true
	if _jelly_arg < 0:
		var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
		_jelly_arg = 1 if args.has("--mobile") else 0
	return _jelly_arg == 1


## 면 색에 가장 가까운 젤리 버튼 그림 이름.
static func jelly_for(face: Color) -> String:
	if face.s < 0.18:
		return "btn_white" if face.v > 0.88 else "btn_gray"
	var h := face.h * 360.0
	if h < 15.0 or h >= 340.0:
		return "btn_red" if face.s > 0.6 else "btn_pink"
	if h < 40.0:
		return "btn_pink"  # 주황(무한의 계단 카드 등) — 시안대로 딸기색
	if h < 66.0:
		return "btn_yellow"
	if h < 165.0:
		return "btn_green"
	if h < 265.0:
		return "btn_blue"
	return "btn_pink"


## 젤리 스타일박스. fit_height = 버튼(높이에 맞춤), 아니면 corner px 모서리 판.
static func jelly_box(name: String, fit_height := true, corner := 40.0, bevel := 0.0,
		sunk := false, mod := Color.WHITE) -> StyleBox:
	var sb = JellyBox.new()
	sb.tex = tex_path(skin_dir() + name + ".png")
	var m: Array = (skin_opt("margins") as Dictionary).get(name, [40, 40, 40, 40])
	sb.margins = PackedFloat32Array(m.slice(0, 4))
	if m.size() > 4 and fit_height and STUD_BUMPS:  # 블록 스킨: 윗변 돌기 (몸과 같은 색, jelly_box.gd 가 코드로 그린다)
		sb.studs = true
		sb.stud_mod = Color(m[4]) * mod
	sb.fit_height = fit_height
	sb.corner = corner
	sb.bottom_extra = bevel
	sb.shift = bevel * 0.5 if sunk else 0.0
	sb.modulate = mod.darkened(0.08) if sunk else mod
	sb.content_margin_top = bevel * 0.6 if sunk else 0.0
	sb.name = name
	var key := name  # 안쪽 면 (UI 겹침 점검 tests/ui_audit.gd 가 읽는다)
	if name.begins_with("btn_") or name == "field_cream":
		key = "btn"
	elif name.begins_with("circle_"):
		key = "circle"
	elif name.begins_with("tile_") and name != "tile_yellow":
		key = "tile"
	if face_table().has(key) and rimmed():
		sb.face_px = PackedFloat32Array(face_table()[key])
	return sb


## 그림 스킨 판을 rect 에 그렸을 때 글자·아이콘이 앉아도 되는 안쪽 면(화면 좌표).
## jelly_box()/draw_jelly() 와 같은 인자를 주면 같은 배율로 계산한다. 블록 스킨이 아니면 rect 그대로.
static func skin_face(name: String, rect: Rect2, fit_height := true, corner := 40.0, bevel := 0.0) -> Rect2:
	if not jelly_on() or not rimmed():
		return rect
	var key := name
	if name.begins_with("btn_") or name == "field_cream":
		key = "btn"
	elif name.begins_with("circle_"):
		key = "circle"
	elif name.begins_with("tile_") and name != "tile_yellow":
		key = "tile"
	var f: Array = face_table().get(key, [])
	var t := tex_path(skin_dir() + name + ".png")
	if f.is_empty() or t == null:
		return rect
	var m: Array = (skin_opt("margins") as Dictionary).get(name, [40, 40, 40, 40])
	var r := rect
	r.size.y += bevel
	var ts := t.get_size()
	var sc := minf(r.size.y / ts.y, 1.3) if fit_height else corner / maxf(float(m[0]), 1.0)
	sc = minf(sc, r.size.x / maxf(float(m[0]) + float(m[2]), 1.0))
	sc = minf(sc, r.size.y / maxf(float(m[1]) + float(m[3]), 1.0))
	return Rect2(r.position.x + f[0] * sc, r.position.y + f[1] * sc,
			r.size.x - (f[0] + f[2]) * sc, r.size.y - (f[1] + f[3]) * sc)


## _draw() 안에서 젤리 판 하나를 그린다.
static func draw_jelly(ci: CanvasItem, name: String, rect: Rect2, fit_height := true,
		corner := 40.0, bevel := 0.0, mod := Color.WHITE) -> void:
	ci.draw_style_box(jelly_box(name, fit_height, corner, bevel, false, mod), rect)


## 경로로 그림 읽기 (캐시).
static func tex_path(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = t
	return t


# --- 폰트 -----------------------------------------------------------------------


static func font() -> Font:
	return ThemeDB.fallback_font


## 굵은 글자 — 피그마 UI kit의 Paperlogy 6 SemiBold (버튼·제목·라벨 대부분).
static func font_bold() -> Font:
	if _bold == null:
		_bold = load("res://shared/assets/fonts/ui_font_bold.tres")
	return _bold


## 더 굵은 글자 — Paperlogy 7 Bold (피그마 값 알약·강조 숫자).
static func font_heavy() -> Font:
	if _heavy == null:
		_heavy = load("res://shared/assets/fonts/ui_font_heavy.tres")
	return _heavy


## 아주 굵은 글자 — Paperlogy 8 ExtraBold (메인 플레이 · CTA · 모드 버튼 · 큰 점수).
static func font_extra() -> Font:
	if _extra == null:
		_extra = load("res://shared/assets/fonts/ui_font_extra.tres")
	return _extra


## 가장 굵은 글자 — Paperlogy 9 Black (Press to play · 타이머).
static func font_black() -> Font:
	if _black == null:
		_black = load("res://shared/assets/fonts/ui_font_black.tres")
	return _black


## 글자 한 줄. align: 0 왼쪽 / 1 가운데 / 2 오른쪽 (`at`이 그 기준점).
## width > 0 이면 그 폭에 들어가도록 글자를 줄인다 (긴 번역 대응).
static func text(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color,
		bold := false, align := 0, width := 0.0) -> float:
	var f := font_bold() if bold else font()
	size = fs_at(ci, size)
	if width > 0.0:
		size = _fit_raw(f, s, width, size)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := at.x
	if align == 1:
		x -= w / 2.0
	elif align == 2:
		x -= w
	ci.draw_string(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	_audit_text(ci, s, f, Vector2(x, at.y), w, size, col)
	return w


## 한 줄 미리보기 글(우편 내용·이름 등): 글자를 줄이지 않고(단계 크기 그대로) 폭을 넘으면 끝을 "…" 로 자른다.
## 2026-12-25 UI/UX 2차 — 폭에 맞춰 줄이던 글이 화면 20~28 px 로 작아졌다. 쓴 폭을 돌려준다.
static func text_ellipsis(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color,
		bold := false, align := 0, width := 0.0) -> float:
	var f := font_bold() if bold else font()
	var px := fs_at(ci, size)
	var t := s
	if width > 0.0 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		var cut := t.length()
		while cut > 1 and f.get_string_size(t.left(cut).strip_edges() + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			cut -= 1
		t = t.left(cut).strip_edges() + "…"
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x - (w / 2.0 if align == 1 else (w if align == 2 else 0.0))
	ci.draw_string(f, Vector2(x, at.y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	_audit_text(ci, t, f, Vector2(x, at.y), w, px, col)
	return w


## 긴 글(번역이 긴 언어)을 width 안에 max_lines 줄까지 줄바꿈해 그린다. 줄이 넘치면 글자를 줄이고
## (원래의 0.7배까지), 그래도 넘치면 마지막 줄을 그대로 둔다. at.y = 첫 줄 기준선. 쓴 줄 수를 돌려준다.
static func text_wrap(ci: CanvasItem, s: String, at: Vector2, size: int, col: Color,
		bold := false, width := 0.0, max_lines := 2, align := 0) -> int:
	var lines := wrap_lines(s, size, bold, width, max_lines, ci)
	var px: int = lines[0]
	var f := font_bold() if bold else font()
	var lh := f.get_height(px)
	for i in range(1, lines.size()):
		var ln: String = lines[i]
		var lpx := _fit_raw(f, ln, width, px) if width > 0.0 else px  # 줄을 다 못 나눈 마지막 줄
		var w := f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx).x
		var x := at.x - (w / 2.0 if align == 1 else (w if align == 2 else 0.0))
		var base := Vector2(x, at.y + lh * (i - 1))
		ci.draw_string(f, base, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, lpx, col)
		_audit_text(ci, ln, f, base, w, lpx, col)
	return lines.size() - 1


## text_wrap 의 줄 나누기만: [글자 크기(px), 줄1, 줄2, ...]. size 는 fs() 전 값.
static func wrap_lines(s: String, size: int, bold := false, width := 0.0, max_lines := 2,
		ci: CanvasItem = null) -> Array:
	var f := font_bold() if bold else font()
	var px := fs_at(ci, size)
	var floor_px := maxi(8, int(round(px * 0.7)))  # 줄 수가 늘면 칸 밖으로 나간다 — 하한은 예전 그대로
	var lines: Array = []
	while true:
		lines = _break_lines(f, s, px, width)
		if lines.size() <= max_lines or px <= floor_px:
			break
		px -= 1
	if lines.size() > max_lines:
		var rest := " ".join(lines.slice(max_lines - 1))
		lines = lines.slice(0, max_lines - 1)
		lines.append(rest)
	return [px] + lines


static func _break_lines(f: Font, s: String, px: int, width: float) -> Array:
	if width <= 0.0:
		return [s]
	var ts := TextServerManager.get_primary_interface()
	var rid := ts.create_shaped_text()
	ts.shaped_text_add_string(rid, s, f.get_rids(), px, {}, TranslationServer.get_tool_locale())
	var br := ts.shaped_text_get_line_breaks(rid, width, 0,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	var out: Array = []
	for i in range(0, br.size(), 2):
		var ln := s.substr(br[i], br[i + 1] - br[i]).strip_edges()
		if ln != "":
			out.append(ln)
	ts.free_rid(rid)
	return out if not out.is_empty() else [s]


## UI 겹침 점검용: 그린 글자 자리를 JellyBox.audit 에 남긴다 (점검을 켰을 때만).
static func _audit_text(ci: CanvasItem, s: String, f: Font, base: Vector2, w: float, size: int,
		col := Color(0, 0, 0, 0)) -> void:
	if not JellyBox.audit_on or s.strip_edges() == "":
		return
	var asc := f.get_ascent(size) * 0.78  # 글자 윗선 (대문자·한글 높이쯤)
	# full = 아래로 내려가는 획까지 — 겹침 정밀 점검용 (12-25 UI/UX 5차 83: 아래가 가려진 글자를 못 잡았다)
	JellyBox.audit.append({"ci": ci.get_canvas_item(), "outer": Rect2(base.x, base.y - asc, w, asc),
			"full": Rect2(base.x, base.y - asc, w, asc + f.get_descent(size) * 0.9),
			"face": Rect2(), "kind": "text", "s": s, "node": ci, "px": size, "col": col})  # node·px = 실제 보이는 크기 측정 (ui_measure.drawn)


## UI 겹침 점검용: 그린 그림(아이콘) 자리 (12-25 UI/UX 5차 83 — 보상 그림이 카드 테를 밟는 것).
static func _audit_pic(ci: CanvasItem, r: Rect2, name: String) -> void:
	if not JellyBox.audit_on or r.size.x < 8.0:
		return
	# 그림의 투명 여백은 뺀다 — 보이는 픽셀이 차지한 칸만 (영웅 그림의 빈 위쪽이 제목을 덮는다고 잘못 잡았다)
	var t := tex(name) if name != "" else null
	if t != null:
		if not _pic_used.has(name):
			var img := t.get_image()
			_pic_used[name] = Rect2(img.get_used_rect()) if img != null else Rect2(Vector2.ZERO, t.get_size())
		var u: Rect2 = _pic_used[name]
		var k := r.size / t.get_size()
		r = Rect2(r.position + u.position * k, u.size * k)
	JellyBox.audit.append({"ci": ci.get_canvas_item(), "outer": r, "face": Rect2(), "kind": "pic", "name": name})


static var _pic_used := {}  # 그림 이름 → 보이는 픽셀 칸 (겹침 점검 전용)


static func text_width(s: String, size: int, bold := false) -> float:
	var f := font_bold() if bold else font()
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(size)).x


## Label을 디자인 톤으로 (크기 · 색 · 굵기).
static func label(l: Label, size: int, col: Color = TEXT, bold := false) -> void:
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", font_bold())


# --- 스타일박스 ---------------------------------------------------------------


## 흰 카드 — 디자인의 카드는 외곽선이 없다 (둥근 흰 판만).
static func card_box(bg: Color = WHITE, radius: int = 24, pad: float = 0.0) -> StyleBox:
	if jelly_on() and bg == WHITE:  # 젤리 스킨: 흰 카드 = 폭신한 판 그림
		var jb := skin_card(radius)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			jb.set_content_margin(side, pad)
		return jb
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


## 잉크 외곽선을 두른 둥근 판 (예전 카드 — 지금은 버튼·재화 알약 정도에만).
static func panel_box(bg: Color = WHITE, radius: int = 24, pad: float = 26.0,
		border: int = BORDER, border_col: Color = INK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_col
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.8
	sb.content_margin_bottom = pad * 0.8
	sb.shadow_size = 0
	return sb


## 버튼에 색 세트를 입힌다 (normal / hover / pressed / disabled / focus).
static func style_button(b: Button, face: Color, deep: Color, text_col: Color,
		font_size: int = 30, radius: int = RADIUS, bold := true,
		border: int = BORDER, bevel: int = BEVEL) -> void:
	# 번역이 길어져도 버튼이 밖으로 자라지 않게 한다 (/i18n 철칙 5).
	b.clip_text = true
	b.add_theme_font_size_override("font_size", fs(font_size))
	if bold:
		b.add_theme_font_override("font", font_bold())
	else:
		b.remove_theme_font_override("font")
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_color_override("font_focus_color", text_col)
	b.add_theme_color_override("font_disabled_color", Color(text_col, 0.4))
	b.add_theme_color_override("icon_normal_color", text_col)
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_constant_override("shadow_outline_size", 0)
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if jelly_on():
		var jn := jelly_for(face)
		b.add_theme_stylebox_override("normal", jelly_box(jn, true, 40.0, bevel))
		b.add_theme_stylebox_override("hover",
				jelly_box(jn, true, 40.0, bevel, false, Color(1.06, 1.06, 1.06)))
		b.add_theme_stylebox_override("pressed", jelly_box(jn, true, 40.0, bevel, true))
		b.add_theme_stylebox_override("disabled", jelly_box("btn_gray", true, 40.0, bevel))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		return
	b.add_theme_stylebox_override("normal",
			_bevel_box(face, deep, radius, false, border, bevel))
	b.add_theme_stylebox_override("hover",
			_bevel_box(face.lightened(0.08), deep, radius, false, border, bevel))
	b.add_theme_stylebox_override("pressed", _bevel_box(face.darkened(0.06), deep,
			radius, true, border, bevel))
	b.add_theme_stylebox_override("disabled",
			_bevel_box(face.lerp(Color(0.85, 0.85, 0.87), 0.6), deep.lightened(0.35),
			radius, false, border, bevel))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## 버튼 배경 — rect 전체가 얼굴이고, 두께(베벨)는 rect **아래 바깥**에 붙는다.
## 그래서 피그마의 버튼 높이(얼굴 + 두께)가 115면 Button.size.y는 105다.
## 글자는 얼굴 한가운데. 눌리면 두께가 접히고 글자가 살짝 내려앉는다.
static func _bevel_box(face: Color, deep: Color, radius: int, sunk: bool,
		border: int = BORDER, bevel: int = BEVEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = face
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = INK
	# 아래 그림자를 딱 붙여 그려서 "두께"로 보이게 한다 (번지지 않게 크기 = 오프셋).
	sb.shadow_color = deep
	sb.shadow_size = 0 if sunk or bevel <= 0 else 1
	sb.shadow_offset = Vector2(0.0, 0.0 if sunk else float(bevel))
	sb.content_margin_top = float(bevel) * 0.6 if sunk else 0.0
	sb.content_margin_bottom = 0.0
	sb.anti_aliasing = true
	return sb


## 버튼 모서리를 따로 깎는다 (style_button 뒤에 — 이어 붙은 버튼 묶음: 최소|◀ n ▶|최대).
static func btn_corners(b: Button, tl: int, tr: int, br: int, bl: int) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(st) as StyleBoxFlat
		if sb == null:
			continue
		sb.corner_radius_top_left = tl
		sb.corner_radius_top_right = tr
		sb.corner_radius_bottom_right = br
		sb.corner_radius_bottom_left = bl


## 초록 확인 버튼 (피그마 btn_normal 초록 — 저장 · 확인 · 다시 도전 · 이어하기 · 모드 카드).
## 테 3 · 두께 7(#6ea60b) · 모서리 16 · **진한 글자**. 흰 글자는 메인 `플레이`(btn_play)뿐이다.
static func btn_primary(b: Button, font_size: int = 30) -> void:
	style_button(b, GREEN, GREEN_DEEP, BTN_TEXT, font_size, 16, true, 3, 7)


## 메인 메뉴의 큰 `플레이` (피그마 Component 22): 테 5 · 두께 10 · 모서리 30,
## 흰 글자 + 짙은 초록 테(text-shadow).
static func btn_play(b: Button, font_size: int = 72) -> void:
	style_button(b, GREEN, GREEN_DEEP, WHITE, font_size, 30, true, 5, 10)
	b.add_theme_color_override("font_outline_color", PRIMARY_OUTLINE)
	# 피그마 렌더의 테는 글자 둘레 ~4px + 아래로 2~3px 더 두껍다 (text-shadow 1 2 1).
	b.add_theme_constant_override("outline_size", maxi(5, int(font_size * 0.2)))
	b.add_theme_color_override("font_shadow_color", PRIMARY_OUTLINE)
	b.add_theme_constant_override("shadow_offset_x", maxi(1, font_size / 40))
	b.add_theme_constant_override("shadow_offset_y", maxi(2, font_size / 22))
	b.add_theme_constant_override("shadow_outline_size", maxi(5, int(font_size * 0.2)))
	b.add_theme_font_override("font", font_extra())  # 피그마 8 ExtraBold


## 흰 CTA 버튼 — 아래 두께가 파랑 (캐릭터 변경하기 · 상점 가기 · 랭킹 보기 · 설정 하기).
## 피그마 btn_cta: 테 5 · 두께 10 · 모서리 20.
static func btn_cta(b: Button, font_size: int = 45) -> void:
	style_button(b, WHITE, BLUE_DEEP, TEXT, font_size, 20, true, 5, 10)
	b.add_theme_font_override("font", font_extra())  # 피그마 8 ExtraBold


## 큰 색 버튼 (피그마 btn_cta 색 변형 — 모드 카드의 초록/회색). 테 5 · 두께 10 · 진한 글자.
static func btn_big(b: Button, face: Color, deep: Color, font_size: int = 45) -> void:
	style_button(b, face, deep, TEXT, font_size, 20, true, 5, 10)
	b.add_theme_font_override("font", font_extra())  # 피그마 8 ExtraBold


## 흰 카드 버튼 — 아래 베벨만 강조색 (기본은 회색: 뒤로가기 · 닫기 · 취소).
static func btn_card(b: Button, _accent: Color = GRAY_DEEP, font_size: int = 30) -> void:
	btn_normal(b, font_size)


## 피그마 btn_normal: 흰 얼굴 · 테 3 · 두께 7(#888) · 모서리 16 · 검정 SemiBold.
## 뒤로가기(241×71) · 닫기/취소(250×71) · 설정 칩(350×71) 등 대부분의 보조 버튼.
static func btn_normal(b: Button, font_size: int = 30, face: Color = WHITE,
		deep: Color = NORMAL_DEEP) -> void:
	style_button(b, face, deep, BTN_TEXT, font_size, 16, true, 3, 7)


## 버튼 글자 자리를 왼쪽·오른쪽으로 비운다 — 스타일박스 안쪽 여백을 늘린다(상태마다 복사본).
## 왼쪽에 그림을 얹는 버튼은 글자 앞에 빈칸을 넣지 말고 이것으로 그림 자리를 비운다:
## 빈칸은 글자가 줄어들면 같이 좁아져 그림 밑으로 들어간다(2026-12-17 언어 전수 점검, docs/art/ui_spacing.md 6절).
## 스킨 스타일박스(jelly_box.gd)는 스크립트 변수라 duplicate() 가 옮기지 않아 손으로 옮긴다. 다시 부르면 처음 값에서 센다.
static func pad_label(b: Button, left: float, right: float = 0.0) -> void:
	if not b.has_meta("base_boxes"):
		var keep := {}
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			if b.has_theme_stylebox_override(st):
				keep[st] = b.get_theme_stylebox(st)
		b.set_meta("base_boxes", keep)
	var base: Dictionary = b.get_meta("base_boxes")
	for st: String in base:
		var src: StyleBox = base[st]
		var sb: StyleBox = src.duplicate()
		for prop: Dictionary in src.get_property_list():
			if int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				sb.set(str(prop.name), src.get(str(prop.name)))
		sb.content_margin_left = src.content_margin_left + left
		sb.content_margin_right = src.content_margin_right + right
		b.add_theme_stylebox_override(st, sb)


## 작은 보조 버튼 (닫기 · 뒤로 · 취소).
static func btn_ghost(b: Button, font_size: int = 22) -> void:
	btn_normal(b, font_size)


## 노란 강조 버튼 (대표 캐릭터 해제 · 원본냥이).
static func btn_yellow(b: Button, font_size: int = 24) -> void:
	# 피그마 btn(대표 캐릭터 해제 · 원본냥이): #ffcd03 · 테 3 · 두께 7 · 모서리 11.
	style_button(b, Color("ffcd03"), Color("c79a00"), BTN_TEXT, font_size, 11, true, 3, 7)


## 값 버튼 (2026-12-25 UI/UX 3차 버튼 색 규칙 — 값이 붙은 버튼은 ₩·캔·골드 모두 노랑, 통화는 ₩ 글자나 아이콘으로 가른다).
static func btn_price(b: Button, font_size: int = 26) -> void:
	style_button(b, YELLOW, YELLOW_DEEP, BTN_TEXT, font_size, 16, true, 3, 7)


## 빨간 위험 버튼 (게임 초기화).
static func btn_danger(b: Button, font_size: int = 30) -> void:
	# 피그마 게임초기화: #ff3838 · 두께 #740000 · 테 3 · 두께 7.
	style_button(b, Color("ff3838"), Color("740000"), WHITE, font_size, 16, true, 3, 7)


## 선택 상태를 가지는 칩. 켜지면 노랑, 꺼지면 흰색.
static func btn_chip(b: Button, active: bool, font_size: int = 20) -> void:
	if active:
		style_button(b, YELLOW, YELLOW_DEEP, TEXT, font_size, 14)
	else:
		style_button(b, WHITE, GRAY_DEEP, Color(TEXT, 0.75), font_size, 14)
	b.add_theme_constant_override("outline_size", 0)


## 페이지 위 큰 탭 (일반 냥이 / 나만의 냥이, 주간 / 누적). 베벨·외곽선 없이
## 색판 하나 — 켜진 탭은 `col`, 꺼진 탭은 회색.
static func btn_tab(b: Button, active: bool, col: Color = YELLOW, font_size: int = 30,
		radius: int = 16, top_only := true) -> void:
	b.clip_text = true
	b.add_theme_font_size_override("font_size", fs(font_size))
	b.add_theme_font_override("font", font_bold())
	# 피그마 탭: 켜진 노랑·연하늘(누적 랭킹) 탭은 검정 글자, 빨강 탭은 흰 글자, 꺼진 회색 탭은 흰 75%.
	var text_col := Color.BLACK if active and (col == YELLOW or col == RANK_BLUE) 			else (WHITE if active else Color(1, 1, 1, 0.75))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, text_col)
	if jelly_on():  # 젤리 스킨: 켜진 탭 = 그 색 젤리, 꺼진 탭 = 회색 젤리 (글자는 진하게)
		var jn: String = jelly_for(col) if active else skin_opt("tab_off")  # 젤리: 옅은 하늘, 블록: 흰 블록
		var tc: Color = WHITE if active and col == RED_TAB else (TEXT if active else skin_opt("tab_off_text"))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, tc)
		var mod: Color = Color.WHITE if active else skin_opt("tab_off_mod")  # 젤리: 꺼진 탭은 밝게 바래서
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, jelly_box(jn, true, 40.0, 0.0, false, mod))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_constant_override("outline_size", 0)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col if active else GRAY_TAB
	# 위·옆 테 3px — 탭 색보다 한참 진한 색 (노랑 #a06800 · 빨강 #7f0002 · 회색 #969696).
	sb.border_width_top = 3
	sb.border_width_left = 3
	sb.border_width_right = 3
	sb.border_width_bottom = 0 if top_only else 3
	var edge := Color("969696")
	if active:
		edge = Color("a06800") if col == YELLOW else (Color("7f0002") if col == RED_TAB
				else col.darkened(0.45))
	sb.border_color = edge
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = 0 if top_only else radius
	sb.corner_radius_bottom_right = 0 if top_only else radius
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_constant_override("outline_size", 0)


## 이 UI 아래 모든 기본 컨트롤(Label/Button/LineEdit)에 디자인 톤을 깐다.
static func apply_theme(root: Node) -> void:
	var t := Theme.new()
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_stylebox("normal", "Button", _bevel_box(WHITE, GRAY_DEEP, RADIUS, false))
	t.set_stylebox("hover", "Button",
			_bevel_box(WHITE.darkened(0.05), GRAY_DEEP, RADIUS, false))
	t.set_stylebox("pressed", "Button",
			_bevel_box(Color("efeff3"), GRAY_DEEP, RADIUS, true))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", TEXT)
	t.set_stylebox("normal", "LineEdit", panel_box(WHITE, 16, 14.0, 3, PANEL_LINE))
	t.set_stylebox("focus", "LineEdit", panel_box(WHITE, 16, 14.0, 3, GAUGE))
	if root is Control:
		(root as Control).theme = t
	elif root is CanvasLayer:
		for c in root.get_children():
			if c is Control:
				(c as Control).theme = t
	return


# --- 배경 ---------------------------------------------------------------------


## 하늘색 배경 + 발바닥/별 패턴 (피그마 paw-star-pattern: 발바닥 70px가 190 간격,
## 사이사이 별 20px, 줄마다 반 칸씩 엇갈리며 전체 30% 알파). `seed_off`는 예전
## 호출부 호환용이고 무늬는 늘 같다 — 화면이 바뀌어도 배경은 이어져 보여야 한다.
## `flow`면 피그마 프로토타입(main·선택)처럼 무늬가 2초에 한 칸(190px)씩 옆으로 흐른다:
## 맨 왼쪽에서 시작하는 발바닥 줄은 왼쪽으로, 반 칸 밀린 발바닥 줄과 별 줄은 오른쪽으로.
## 시간으로 위치를 정하므로 화면이 바뀌어도 흐름이 이어진다 — 호출부가 매 프레임 다시 그린다.
const BACKDROP_PITCH := 190.0
const BACKDROP_FLOW_SEC := 2.0


static func backdrop_shift() -> float:
	var t := float(Time.get_ticks_msec()) / 1000.0
	return fmod(t, BACKDROP_FLOW_SEC) / BACKDROP_FLOW_SEC * BACKDROP_PITCH


static func paint_backdrop(ci: CanvasItem, size: Vector2, _seed_off: int = 0,
		flow := false, bg := "bg_lobby") -> void:
	if jelly_on() and jelly_backdrop(ci, size, Rect2(), bg):
		return
	ci.draw_rect(Rect2(Vector2.ZERO, size), SKY)
	var shift := backdrop_shift() if flow else 0.0
	var paw_t := tex("paw.svg")
	var star_t := tex("star.svg")
	var mod := Color(1, 1, 1, 0.3)
	var pitch := BACKDROP_PITCH
	var row := 0
	var y := -10.0
	while y < size.y + 70.0:
		var off := 0.0 if row % 2 == 0 else 95.0
		var paw_dx := -shift if row % 2 == 0 else shift
		var x := -10.0 + off + paw_dx - (pitch if flow else 0.0)
		while x < size.x + 70.0:
			if paw_t != null:
				ci.draw_texture_rect(paw_t, Rect2(x, y, 70.0, 70.0), false, mod)
			else:
				paw(ci, Vector2(x + 35.0, y + 35.0), 26.0, Color(SKY_PAW, 0.3))
			x += pitch
		# 별 줄 — 발바닥 사이(80px 아래), 발바닥과 반 칸 엇갈려.
		var sx := (75.0 if row % 2 == 0 else -10.0) + shift - (pitch if flow else 0.0)
		while sx < size.x + 20.0:
			if star_t != null:
				ci.draw_texture_rect(star_t, Rect2(sx, y + 80.0, 20.0, 20.0), false, mod)
			sx += pitch
		y += 160.0
		row += 1


## 발바닥 도장 하나 (큰 발볼 + 발가락 4개) — 패턴 텍스처가 없을 때의 대체.
static func paw(ci: CanvasItem, at: Vector2, r: float, col: Color, rot := 0.0) -> void:
	ellipse(ci, at + Vector2(0.0, r * 0.30).rotated(rot),
			Vector2(r * 0.72, r * 0.58), col, rot)
	var toes := [Vector2(-0.72, -0.52), Vector2(-0.26, -0.86),
			Vector2(0.26, -0.86), Vector2(0.72, -0.52)]
	for t: Vector2 in toes:
		ellipse(ci, at + (t * r).rotated(rot), Vector2(r * 0.25, r * 0.31), col, rot)


static func ellipse(ci: CanvasItem, at: Vector2, radius: Vector2, col: Color,
		rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(at + Vector2(cos(a) * radius.x, sin(a) * radius.y).rotated(rot))
	ci.draw_colored_polygon(pts, col)


## 젤리 스킨: 손으로 그리던 큰 흰 카드(가로·세로 100px 이상)는 전부 유리 젤리 판으로 바꾼다.
## (상점 상품 카드·업적 카드·대전 안내 카드 등 — 화면마다 고치지 않아도 시안 B 판이 된다.)
static func _jelly_card(ci: CanvasItem, r: Rect2, col: Color, radius: int) -> bool:
	if col != WHITE or r.size.x < 100.0 or r.size.y < 100.0 or not jelly_on():
		return false
	ci.draw_style_box(skin_card(radius), r)
	return true


## 흰 카드 자리에 까는 그림 판(glass_panel). 블록 스킨이면 rect 가 곧 크림 안쪽 면이 되도록
## 노란 테·귀·아래 두께를 rect 바깥으로 내민다(2026-12-04 원더: "내용은 테두리 안쪽 흰 부분에만") —
## 그래서 카드 안에 글자를 앉히던 화면들을 하나하나 고치지 않아도 테를 밟지 않는다.
## 테가 바깥으로 21·위 34·아래 25 px 쯤 나가니 카드 둘레에 그만한 틈을 둘 것.
const SKIN_CARD_CORNER := 30.0
## 테 안쪽 숨 쉴 틈 [왼, 위, 오, 아래] 텍스처 px — 크림 면 끝에 글자가 바로 붙어 "NEXT"·제목이 테를
## 밟아 보였다(2026-12-05 2차). 배율 0.49 에서 화면 8 · 15 · 8 · 6 px. 테와 함께 rect 바깥으로 나가므로
## card_rim() 에도 들어 있다 — 카드 사이·화면 끝 간격은 card_rim() 만 보면 된다.
const CARD_AIR := [16, 30, 16, 12]
static func _card_outset() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in 4:
		out.append(float(face_table()["glass_panel"][i]) + float(CARD_AIR[i]))
	return out


static func skin_card(radius: int = 24) -> StyleBox:
	if rimmed():
		var jb = jelly_box("glass_panel", false, SKIN_CARD_CORNER)
		jb.outset = _card_outset()
		return jb
	return jelly_box("glass_panel", false, clampf(radius * 1.5, 30.0, 60.0))


## 블록 스킨 흰 카드(skin_card)가 rect 바깥으로 내미는 노란 테·귀·입술 두께 + 숨 쉴 틈(CARD_AIR)
## [왼, 위, 오, 아래] 화면 px — 지금 약 29 · 49 · 29 · 30 (2026-12-05 2차, 테만이면 21 · 34 · 21 · 25).
## 블록 스킨이 아니거나 그림 UI 가 꺼져 있으면 전부 0 — 카드를 나란히·화면 끝에 둘 때 이만큼 더 띄운다
## (2026-12-05 겹침 정리). 아주 작은 카드는 그림이 줄어 실제 테가 조금 더 얇다.
static func card_rim() -> PackedFloat32Array:
	if not rimmed() or not jelly_on():
		return PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var k := SKIN_CARD_CORNER / float((skin_opt("margins") as Dictionary)["glass_panel"][0])
	var out := PackedFloat32Array()
	for v in _card_outset():
		out.append(v * k)
	return out


## 고른(보고 있는) 카드 표시 — 칸 둘레를 블록처럼 두꺼운 테로 감싼다: 잉크 외곽선 · 색 띠 · 아래 두께
## (2026-12-05 2차 원더: 가는 파란 선이 어색했다). 테는 칸(size) 안에 그리고, 카드 그림은 그 안쪽으로
## 줄여 그리도록 변환을 걸어 둔다 — 카드를 다 그린 뒤 select_rim_end() 로 푼다. 캐릭터 카드 · 단계 카드 공용.
const SELECT_COL := Color("2f9bff")
const SELECT_DEEP := Color("1f6fc4")
static func select_rim_begin(ci: CanvasItem, size: Vector2, radius := 30.0, col := SELECT_COL,
		deep := SELECT_DEEP) -> void:
	var t := clampf(size.x * 0.045, 6.0, 11.0)  # 띠 굵기
	var b := t * 0.8  # 아래 두께
	var outer := Rect2(Vector2.ZERO, size)
	round_rect(ci, outer, deep.darkened(0.15) if skin() == "toy" and jelly_on() else INK, int(radius + t))  # 토이: 잉크 없이
	round_rect(ci, Rect2(outer.position + Vector2(3.0, 3.0), outer.size - Vector2(6.0, 6.0)), deep,
			int(radius + t - 3.0))
	round_rect(ci, Rect2(outer.position + Vector2(3.0, 3.0), outer.size - Vector2(6.0, 6.0 + b)), col,
			int(radius + t - 3.0))
	var inner := Rect2(Vector2(t, t), size - Vector2(t * 2.0, t * 2.0 + b))
	var k := minf(inner.size.x / size.x, inner.size.y / size.y)
	ci.draw_set_transform(inner.get_center() - size * k / 2.0, 0.0, Vector2(k, k))


static func select_rim_end(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO)


## 블록 판 카드끼리 테 바깥 사이 최소 틈 (2026-12-05 2차 — 상점 카드 귀가 옆 카드·절 제목을 덮었다).
const CARD_GAP := 14.0


## 블록 판 카드(흰 카드)를 한 줄에 n 장 놓을 자리 — 돌려주는 rect 는 크림 면(그릴 rect)이고, 테·귀·틈은
## area 안에 들어간다. area = 테까지 포함한 줄 자리(높이는 card_row_h(면 높이)). 블록 스킨이 아니면
## 테가 0 이라 예전처럼 area 를 gap 으로 나눈 칸이다. 상점·골드 교환처럼 카드를 나란히 둘 때 쓴다.
static func card_cells(area: Rect2, n: int, gap := CARD_GAP) -> Array[Rect2]:
	var rim := card_rim()
	var cw := (area.size.x - gap * (n - 1)) / n
	var out: Array[Rect2] = []
	for i in n:
		var cell := Rect2(area.position.x + i * (cw + gap), area.position.y, cw, area.size.y)
		out.append(cell.grow_individual(-rim[0], -rim[1], -rim[2], -rim[3]))
	return out


## 이 Control 이 블록 테(skin_card)를 두르는 카드라고 표시한다 — test_mobile_layout 이 같은 부모 안의
## 카드끼리 테까지 겹치지 않는지, 부모 폭 안에 있는지 본다(2026-12-05). 받은 Control 을 그대로 돌려준다.
const CARD_META := "ui_card"
static func mark_card(c: Control) -> Control:
	c.set_meta(CARD_META, true)
	return c


## 크림 면 높이가 face_h 인 카드 한 줄이 차지하는 높이 (테·귀 포함, 틈 제외).
static func card_row_h(face_h: float) -> float:
	var rim := card_rim()
	return face_h + rim[1] + rim[3]


## 둥근 상자 하나 (색만).
static func round_rect(ci: CanvasItem, r: Rect2, col: Color, radius: int) -> void:
	if _jelly_card(ci, r, col, radius):
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	ci.draw_style_box(sb, r)


## 둥근 상자 + 외곽선.
static func round_rect_outline(ci: CanvasItem, r: Rect2, col: Color, radius: int,
		border: int, border_col: Color = INK) -> void:
	if _jelly_card(ci, r, col, radius):
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_col
	ci.draw_style_box(sb, r)


## 알약(캡슐 모양 배지). 글자 폭에 맞춰 늘어난다. 그린 폭을 돌려준다.
## 두 버튼 한 줄 (2026-12-19 UI/UX 2차 2단계, docs/art/ui_spacing.md 8절): 왼쪽 = 부정(흰), 오른쪽 = 긍정(초록), 같은 폭(2026-12-25).
## 세로 화면(모바일)만 자리를 바꾸고 PC 가로는 그대로 둔다.
## no_style·yes_style 이 참이면 색도 같이 입힌다(부정 = btn_normal, 긍정 = btn_primary).
const PAIR_NO_K := 0.5  # 2026-12-25 UI/UX 점검 결정: 두 버튼 같은 폭 (예전 부정 38%)
static func pair_row(no: Button, yes: Button, at: Vector2, w: float, h: float, gap := 24.0,
		font := 32, style := true) -> void:
	if text_k == 1.0:
		return
	var nw := roundf((w - gap) * PAIR_NO_K)
	no.position = at
	no.size = Vector2(nw, h)
	yes.position = at + Vector2(nw + gap, 0.0)
	yes.size = Vector2(w - nw - gap, h)
	if style:
		btn_normal(no, font)
		btn_primary(yes, font)


static func pill(ci: CanvasItem, s: String, at: Vector2, h: float, size: int,
		fg: Color, bg: Color, bold := true, pad := 14.0, border := 0,
		border_col := INK) -> float:
	var eff := float(fs_at(ci, size))  # 그리는 자리 배율까지 (text() 와 같은 크기)
	var w := (font_bold() if bold else font()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(eff)).x + pad * 2.0
	# 글자 단계(2026-12-19)로 글자가 커지면 알약 키도 글자에 맞춰 키운다 — 가운데는 그대로
	if eff * 1.3 > h:
		at.y -= (eff * 1.3 - h) / 2.0
		h = eff * 1.3
	if border > 0:
		round_rect_outline(ci, Rect2(at, Vector2(w, h)), bg, int(h / 2.0), border,
				border_col)
	else:
		round_rect(ci, Rect2(at, Vector2(w, h)), bg, int(h / 2.0))
	text(ci, s, at + Vector2(pad, h * 0.5 + eff * 0.36), size, fg, bold)
	return w


## 체크 뱃지 (선택된 타일 우상단의 검은 동그라미 + 흰 체크).
static func check_badge(ci: CanvasItem, at: Vector2, r := 13.0,
		col: Color = TEXT) -> void:
	if art_icon(ci, "art_check.png", at, r * 2.3):
		return
	ci.draw_circle(at, r, col)
	ci.draw_polyline(PackedVector2Array([at + Vector2(-r * 0.45, 0.0),
			at + Vector2(-r * 0.12, r * 0.38), at + Vector2(r * 0.5, -r * 0.42)]),
			WHITE, maxf(2.0, r * 0.22))


## 그림 아이콘(shared/assets/ui/art_*.png, 힉스필드 2026-12-06)을 at 가운데에 한 변 d 로 그린다.
## 그림이 없거나 그림 UI 가 꺼져 있으면 거짓 — 부르는 쪽이 예전 도형을 그린다.
static func art_icon(ci: CanvasItem, name: String, at: Vector2, d: float, mod := Color.WHITE) -> bool:
	if not jelly_on():
		return false
	var t := tex(name)
	if t == null:
		return false
	ci.draw_texture_rect(t, Rect2(at - Vector2(d, d) / 2.0, Vector2(d, d)), false, mod)
	_audit_pic(ci, Rect2(at - Vector2(d, d) / 2.0, Vector2(d, d)), name)
	return true


## 자물쇠 (잠긴 타일).
static func lock_icon(ci: CanvasItem, at: Vector2, s: float, col: Color = Color("8f8f8f")) -> void:
	if art_icon(ci, "art_lock.png", at + Vector2(0.0, s * 0.1), s * 1.5):
		return
	round_rect(ci, Rect2(at + Vector2(-s * 0.5, -s * 0.05), Vector2(s, s * 0.8)), col,
			int(s * 0.14))
	ci.draw_arc(at + Vector2(0.0, -s * 0.12), s * 0.32, PI, TAU, 12, col, s * 0.16)


# --- 블록 글자 ----------------------------------------------------------------


## 그림 블록 한 칸 — 힉스필드로 만든 흰 장난감 블록(art_block.png)을 col 로 물들이고, 흰 윗빛 층
## (art_block_hi.png)은 물들이지 않고 얹는다 (2026-12-06 원더 "코드로 그린 것은 아트로").
## 그림 면이 흰색보다 조금 어두워(230) 그만큼 밝혀 물들인다. 그림 UI 가 아니면(PC) 거짓.
static func art_block(ci: CanvasItem, r: Rect2, col: Color) -> bool:
	if not jelly_on():
		return false
	var t := tex("art_block.png")
	if t == null:
		return false
	ci.draw_texture_rect(t, r, false, Color(col.r * 1.1, col.g * 1.1, col.b * 1.1, col.a))
	if not skin_opt("block_hi"):
		return true
	var hi := tex("art_block_hi.png")
	if hi != null:
		ci.draw_texture_rect(hi, r, false, Color(1, 1, 1, col.a))
	return true


## 둥근 모서리 블록 한 칸 (윗면 하이라이트 + 잉크 외곽선). 아트 규칙: 빛은 위에서.
static func block(ci: CanvasItem, rect: Rect2, col: Color, ink_w := 4.0) -> void:
	if art_block(ci, rect, col):
		return
	var r := minf(rect.size.x, rect.size.y) * 0.22
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(r))
	sb.set_border_width_all(int(ink_w))
	sb.border_color = INK
	ci.draw_style_box(sb, rect)
	# 윗면 하이라이트 — 항상 위에서 오는 빛.
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color(1, 1, 1, 0.45)
	hi.set_corner_radius_all(int(r * 0.7))
	var inset := ink_w + rect.size.x * 0.12
	ci.draw_style_box(hi, Rect2(rect.position + Vector2(inset, ink_w + rect.size.y * 0.1),
			Vector2(rect.size.x - inset * 2.0, rect.size.y * 0.2)))


## 블록 글자 한 줄을 그리고 그린 폭을 돌려준다. `at`은 좌상단.
static func block_text(ci: CanvasItem, at: Vector2, s: String, cell: float,
		gap: float = 0.0, colors: Array = LOGO_COLORS) -> float:
	var x := at.x
	var idx := 0
	for i in s.length():
		var g: Array = GLYPHS.get(s[i].to_upper(), GLYPHS[" "])
		var col: Color = colors[idx % colors.size()] if not colors.is_empty() else GOLD
		for row in g.size():
			var line: String = g[row]
			for c in line.length():
				if line[c] != "#":
					continue
				block(ci, Rect2(x + c * (cell + gap), at.y + row * (cell + gap),
						cell, cell), col, maxf(2.0, cell * 0.09))
		x += 3.0 * (cell + gap) + cell * 0.45
		idx += 1
	return x - at.x - cell * 0.45


## 블록 글자 한 줄의 폭 (block_text와 같은 계산).
static func block_text_width(s: String, cell: float, gap: float = 0.0) -> float:
	if s.is_empty():
		return 0.0
	return s.length() * (3.0 * (cell + gap) + cell * 0.45) - cell * 0.45


# --- 텍스트 -------------------------------------------------------------------


## 가운데 정렬 텍스트 (지정 폭 기준). 그린 폭을 돌려준다.
static func center_text(ci: CanvasItem, s: String, at_y: float, width: float,
		size: int, col: Color, x0: float = 0.0, bold := false) -> float:
	var f := font_bold() if bold else font()
	size = _fit_raw(f, s, width, fs_at(ci, size))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(f, Vector2(x0 + (width - w) / 2.0, at_y), s,
			HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	_audit_text(ci, s, f, Vector2(x0 + (width - w) / 2.0, at_y), w, size, col)
	return w


## 잉크 외곽선을 두른 가운데 정렬 텍스트 (밝은 배경 위 강조용).
static func center_text_outlined(ci: CanvasItem, s: String, at_y: float,
		width: float, size: int, col: Color, x0: float = 0.0,
		outline: int = 8, fnt: Font = null) -> void:
	var f := fnt if fnt != null else font_bold()
	size = _fit_raw(f, s, width, fs_at(ci, size))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(x0 + (width - w) / 2.0, at_y)
	ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			outline, INK)
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	_audit_text(ci, s, f, at, w, size, col)


## 주어진 폭에 들어가는 가장 큰 글자 크기 (최소 min_size까지 줄인다).
## _draw()로 직접 그리는 텍스트는 자동 축소가 없으므로, 번역이 길어질 수 있는
## 문구는 반드시 이걸 거쳐서 그린다. (/i18n 철칙 5)
## 돌려주는 값은 **디자인 크기**다 — 그 크기를 `fs()` 로 키워 그려도 폭에 들어간다.
## 그래서 결과를 `label()`·`text()`·버튼에 넘기거나, 직접 그릴 때는 `fs()` 를 씌운다.
static func fit_size(f: Font, s: String, width: float, size: int,
		min_size: int = 11) -> int:
	while size > min_size and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT,
			-1, fs(size)).x > width:
		size -= 1
	return size


## 이미 실제 크기인 글자를 폭에 맞춘다 (fs 를 다시 씌우지 않는다).
static func _fit_raw(f: Font, s: String, width: float, size: int, min_size: int = 11) -> int:
	# 그려 쓰는 글자는 칸을 넘치면 겹침 점검(--audit)에 안 잡힌다 — 0.85배 하한은 Label·Button(TextFit)에만 걸고
	# 여기서는 예전처럼 칸에 맞을 때까지 줄인다 (2026-12-19, 우편 첨부 "x1,000" 이 동전 그림을 덮었다)
	while size > min_size and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT,
			-1, size).x > width:
		size -= 1
	return size


## 1234567 → "1,234,567" (자릿수 구분은 언어와 무관한 숫자 표기로 통일).
static func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return ("-" if n < 0 else "") + out


## 큰 수를 줄여 쓴다 — 위 바 재화 알약이 한 줄에 안 들어갈 때만 (12-25 UI/UX 5차 69).
## 한국어 10.0만·1.2억, 일본어 10.0万·1.2億, 간체 10.0万·1.2亿, 번체 10.0萬·1.2億, 그 밖 100.5K·1.2M(·1.2B).
## 내림이라 가진 것보다 크게 보이지 않는다. 소수점은 언어 관례(독·불·러·스페인어 외 콤마 쓰는 말은 ,).
## 10,000 아래는 그대로 쉼표.
static func short_num(n: int, frac := true) -> String:
	var a := absi(n)
	if a < 10000:
		return commas(n)
	var loc := TranslationServer.get_locale()
	var lang := loc.get_slice("_", 0)
	var units: Array = []  # [[나눌 수, 붙일 글자]...] 큰 것부터
	match lang:
		"ko":
			units = [[100000000, "억"], [10000, "만"]]
		"ja":
			units = [[100000000, "億"], [10000, "万"]]
		"zh":
			units = [[100000000, "亿" if loc != "zh_TW" else "億"], [10000, "万" if loc != "zh_TW" else "萬"]]
		_:
			units = [[1000000000, "B"], [1000000, "M"], [1000, "K"]]
	var dec := "," if lang in ["de", "fr", "ru", "pt", "it", "tr", "pl"] else "."
	for u: Array in units:
		var d: int = u[0]
		if a >= d:
			var whole := a / d
			var tenth := (a % d) * 10 / d if frac else 0
			var t := str(whole) if whole >= 1000 or tenth == 0 else "%d%s%d" % [whole, dec, tenth]
			if whole >= 1000:
				t = commas(whole)
			return ("-" if n < 0 else "") + t + str(u[1])
	return commas(n)


## 통조림 캔 아이콘 — 피그마 캔 그림(can.png)을 `at` 중심, 높이 h로.
static func can_icon(ci: CanvasItem, at: Vector2, h: float, _outline := true) -> void:
	var t := tex("can.png")
	if t == null:
		ci.draw_rect(Rect2(at - Vector2(h * 0.39, h * 0.5), Vector2(h * 0.78, h)), CAN)
		return
	var ts := t.get_size()
	var w := h * ts.x / ts.y
	ci.draw_texture_rect(t, Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h)), false)
	_audit_pic(ci, Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h)), "can.png")


## 골드 코인 아이콘 (coin.png).
static func coin_icon(ci: CanvasItem, at: Vector2, h: float) -> void:
	var t := tex("coin.png")
	if t == null:
		ci.draw_circle(at, h / 2.0, GOLD)
		return
	var ts := t.get_size()
	var w := h * ts.x / ts.y
	ci.draw_texture_rect(t, Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h)), false)
	_audit_pic(ci, Rect2(at - Vector2(w, h) / 2.0, Vector2(w, h)), "coin.png")
