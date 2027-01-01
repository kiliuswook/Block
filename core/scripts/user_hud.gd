extends CanvasLayer
## 상단 고정 유저 HUD (피그마 `상단` 컴포넌트) — 왼쪽 **Lv 카드** + 오른쪽 **재화 알약 둘**.
##
## Lv 카드(390×118, 하늘색 #d6f3ff): 아바타 원 · 이름 + ⚙ 버튼 · Lv.N · n / need XP ·
## 파란 경험치 바. 재화 알약(높이 78): 코인 그림 + 골드 + [+], 캔 그림 + 캔 + [+].
## 타이틀과 인게임이 **같은 스크립트, 같은 자리**를 쓴다 — 인게임은 디자인대로
## Lv 카드만 띄우고(`show_wallet=false`), 결과창이 뜰 때 지갑을 같이 띄운다
## (코인이 날아갈 과녁이 필요하다).
##
## 자기 CanvasLayer(LAYER)를 들고 다니므로 오버레이·설정 페이지 위에 그대로 뜬다.
## (class_name 없이 preload로 참조)
##
##     const UserHud := preload("res://core/scripts/user_hud.gd")
##     _hud = UserHud.new()
##     add_child(_hud)
##     # 골드·캔·경험치가 바뀌면 GameState.wallet_changed 로 스스로 다시 그린다.
##     # refresh()는 이름·캐릭터처럼 재화 밖의 것이 바뀐 뒤에만 부르면 된다.

signal gear_pressed  # ⚙ — 닉네임 변경 팝업
signal plus_pressed(kind: String)  # 재화 알약의 [+] ("gold" / "cans") — 상점으로

const UiKit := preload("res://core/scripts/ui_kit.gd")
const UiMotion := preload("res://core/scripts/ui_motion.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")

const CARD := Vector2(390.0, 118.0)  # Lv 카드
const MARGIN := Vector2(52.0, 40.0)  # 화면 가장자리에서
const MARGIN_TIGHT := 28.0  # 세로 화면에서 지갑과 한 줄에 서려고 카드를 당길 때 왼쪽 여백 (2026-12-09)
const CARD_MIN_W := 300.0  # 그때 Lv 카드 최소 폭
const PILL_H := 88.0  # 블록 스킨 알약 — 안쪽 여백(PILL_PAD)을 두고도 아이콘·[+]가 작아지지 않게 78 → 88 (2026-12-06)
## 블록 스킨 알약 면 안쪽 여백 [가로, 세로] — 아이콘·[+]·흰 숫자 칸이 테·아래 두께에 붙어 보였다 (2026-12-06 원더).
const PILL_PAD := Vector2(10.0, 5.0)
const PILL_PAD_TOP := 10.0  # 위만 더 (2026-12-06 원더 "위쪽 여백 더") — 아이콘·[+]·숫자 칸이 면 아래쪽으로 내려앉는다
const PILL_GAP := 8.0
## 재화 알약 [+] — 2026-12-10 원더 "재화의 + 버튼 제거해서 공간확보": 꺼 둔다(누르던 자리 = 상점은 아래 탭으로 간다).
## 켜면 예전처럼 알약 오른쪽 끝에 [+] 가 서고 plus_pressed 를 보낸다.
const SHOW_PLUS := false
const LAYER := 5  # UI(1)·터치(2)·팝업(3)보다 위

## 세로 화면 인게임처럼 좌상단이 이미 쓰이는 화면은 오른쪽으로 붙인다.
var align_right := false
## 재화 알약을 띄울 것인가 (인게임은 결과창이 뜰 때까지 숨긴다).
var show_wallet := true:
	set(v):
		show_wallet = v
		_layout()
## 피그마 헤더 줄(`상단` 1817폭): 전체 화면 페이지는 오른쪽 끝에 `뒤로가기`(241)가 서고
## 알약은 그 왼쪽 20px에서 끝난다. 타이틀 메뉴는 알약이 오른쪽 끝까지 간다.
## "menu" | "page" | "lv_only"(설정 — 알약 없음)
var header := "menu":
	set(v):
		if header == v:
			return
		header = v
		_layout()
## 세로 타이틀 메뉴: 오른쪽 끝에 설정 톱니가 서서, 재화 알약은 이만큼 왼쪽에서 끝난다.
var _row2 := false  # 지갑이 Lv 카드 아랫줄로 내려갔다
## 세로 로비: 아랫줄 지갑의 윗변(뷰포트 y). 0 이하면 Lv 카드 아래. title_mobile 이 톱니 바로 아래로 준다 —
## 지갑은 Lv 카드 오른쪽에 서므로 카드 아랫변까지 내려갈 필요가 없다(위 바가 그만큼 덜 길어진다).
var row2_top := 0.0


## 세로 로비: 아랫줄로 내려간 지갑 알약의 아랫변(뷰포트 y). 한 줄이면 0 — 위 바가 이만큼 내려와 알약을 품는다
## (2026-12-10 원더 "상단 재화 ui 위치 조절": 바 밖으로 삐져나와 상점 카드·업적 알약 줄과 겹쳤다).
func row2_bottom() -> float:
	if not _row2 or not _wallet.visible:
		return 0.0
	return _wallet.position.y + PILL_H


## 세로 로비 위 바: 골드·캔 알약을 작게 위아래로 쌓아 Lv 카드 높이 안에 넣는다 — 오른쪽 위에 [우편][설정]
## 두 버튼 자리(reserve_right)를 내기 위해 (2026-12-14 원더 "우편, 설정이 우측상단에 … 재화 UX 영역때문에 공간이
## 안나오고 있어"). header "menu" 일 때만 — 페이지(뒤로가기)·인게임은 예전 한 줄 알약 그대로.
## 큰 알약 숫자 글자 — 로비 위 바에서 금액이 길면 NUM_PX_MIN 까지 줄인다 (2026-12-25)
const NUM_PX := 28
const NUM_PX_MIN := 25  # 화면 36 px (글자 1.2 × 로비 1.2)
var _num_px := NUM_PX
## 글자를 NUM_PX_MIN 까지 줄여도 한 줄에 안 들어가면 큰 수를 줄여 쓴다(10.0만 · 100.5K, UiKit.short_num) —
## 재화 알약은 어느 화면에서도 둘째 줄로 내려가지 않는다 (12-25 UI/UX 5차 69: 골드 100,599 · 캔 10,229 일 때
## 알약이 둘째 줄로 내려와 설정의 [쿠폰 입력]·상점 탭을 덮었다)
var _abbr := 0  # 0 = 그대로 · 1 = 큰 쪽 하나만 줄여 쓰기 · 2 = 둘 다 · 3 = 둘 다 소수점 없이
var stack_wallet := false:
	set(v):
		stack_wallet = v
		_layout()
## 세로 로비 위 바 프로필: 닉네임·경험치 숫자 없이 큰 동그란 얼굴 + 둘레 경험치 원 게이지 + 아래 레벨 배지
## (2026-12-14 원더 "프로필에 정보를 조금 줄이는게 좋겠어 — 닉네임 표시 제거 · 아이콘을 크게 표시하고, 레벨 표시 ·
## 아이콘 주변 테두리를 둥근 게이지로 경험치 정보 제공(수치는 필요 없음)"). 누르면 프로필 팝업(닉네임 바꾸기는 그 안 연필).
var compact_card := false:
	set(v):
		compact_card = v
		_layout()
const MeadowUI := preload("res://core/scripts/meadow_ui.gd")
const RING_W := 12.0  # 경험치 원 게이지 굵기
var _compact := false
const PILL_S_H := 54.0  # 쌓은 알약 하나 높이 (둘 + 틈 = 116 ≈ Lv 카드 118)
const PILL_S_GAP := 8.0
const PILL_S_FONT := 26
var _stacked := false


## 화면 위 카드(대기룸 등)가 떠서 로비가 딤 아래 있을 때 — HUD 를 숨기지 않고 같은 딤 아래 있는 것처럼 어둡게 그리고
## 누르지 못하게 한다 (2026-12-15 원더 "대기룸 화면에서 왼쪽위에 프로필 UI가 사라지고 있어 … 사라지지 않도록").
## HUD 는 제 층(LAYER)이라 딤 위에 떠서, 그냥 두면 어두운 위 바 위에 밝게 튀고 누르면 아래 화면이 열린다.
var _dim_tw: Tween
var dimmed := false:
	set(v):
		if dimmed == v:
			return
		dimmed = v
		var a := UiKit.DIM.a
		var tint := Color(1.0 - a + UiKit.DIM.r * a, 1.0 - a + UiKit.DIM.g * a, 1.0 - a + UiKit.DIM.b * a)
		# 2026-12-25 UI/UX 2차: 딤이 떠오르는 시간(열림 0.20 · 닫힘 0.12초)에 맞춰 같이 어두워진다 — 예전엔 한 프레임에 바뀌었다
		if _dim_tw != null and _dim_tw.is_valid():
			_dim_tw.kill()
		var anim := is_inside_tree() and not UiMotion._skip()
		if anim:
			_dim_tw = create_tween().set_parallel(true)
		for c in get_children():
			if c is CanvasItem and not c.has_meta("fly"):  # 날아가는 보상은 흐리지 않는다 (12-25 4차 46: 출석 캔이 어둡게 날았다)
				# 재화는 흐리지 않는다 — 사고·뽑고·올리는 팝업에서 남은 골드·캔을 늘 보게 (2026-12-19 UI/UX 2차 2단계).
				# 누르는 것은 막는다(아래 _block_input).
				var keep := c == _wallet and UiKit.text_k != 1.0
				var to := tint if v and not keep else Color.WHITE
				if anim:
					_dim_tw.tween_property(c, "modulate", to, UiMotion.DIM_IN if v else UiMotion.POP_OUT)
				else:
					(c as CanvasItem).modulate = to
		_block_input(self, dimmed or locked)


## 밝게 보이되 누르지 못하게 — 설정 화면처럼 전체 화면 페이지 위에 같은 위 바만 보여 줄 때
## (2026-12-19 원더 "설정 화면에서 뒷배경 버튼은 눌리지 않게 해줘").
var locked := false:
	set(v):
		if locked == v:
			return
		locked = v
		_block_input(self, dimmed or locked)


func _block_input(n: Node, on: bool) -> void:
	for c in n.get_children():
		if c is Control:
			var ctl := c as Control
			if on:
				if not ctl.has_meta("dim_mf"):
					ctl.set_meta("dim_mf", ctl.mouse_filter)
				ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			elif ctl.has_meta("dim_mf"):
				ctl.mouse_filter = int(ctl.get_meta("dim_mf"))
				ctl.remove_meta("dim_mf")
		_block_input(c, on)


var reserve_right := 0.0:
	set(v):
		reserve_right = v
		_layout()
const BACK_W := 241.0  # 피그마 뒤로가기 폭
const HEADER_GAP := 20.0

## `place()`로 옮겨 둔 자리 — `_layout()`이 다시 돌아도 좌상단으로 되돌아가지 않게 기억한다.
var _placed := Vector2.INF

var _card: Control
var _wallet: Control
var _gear: Button
var _card_hit: Button  # 세로 화면 — Lv 카드 전체가 ⚙ 몫을 한다 (38px 버튼은 손가락에 너무 작다)
var _wallet_keys: Array[Button] = []
var _plus_gold: Button
var _plus_can: Button

## --- 연출용 표시값 (결과 화면의 보상 연출이 쓴다) ---------------------------
## 보상은 판이 끝난 그 순간 이미 세이브에 들어가 있다. 그런데 카드가 곧바로
## 새 값을 보여 주면 "골드가 날아와 더해졌다"는 연출이 성립하지 않으므로,
## 연출이 끝날 때까지 **표시값만** 옛 값에 붙들어 둔다 (-1 = 실제 값 그대로).
var _gold_shown := -1
var _cans_shown := -1  # 보상 받기 연출 중 캔 표시값 (-1 = 실제 값)
var _can_rect := Rect2()  # 캔 숫자 자리 (알약 로컬) — 캔이 날아올 과녁
const CELEB_COINS := 6  # 보상 받기에 날리는 코인·캔 수 상한
const REWARD_STEP := 0.046
const REWARD_TRAVEL := 0.88
const REWARD_PULSE := 0.31
var _reward_layer: Control
var _reward_tween: Tween
var _reward_time := 0.0
var _reward_pulse := Vector2.ZERO
const CELEB_STEP := 0.07
const CELEB_FLY := 0.45
var _xp_shown := -1
var result_target := Callable()

# The solo result paints the profile and wallet. Keep this layer for flying coins.
func set_result_target(target: Callable) -> void:
	result_target = target
	_card.visible = not target.is_valid()
	_layout()

var _gain_text := ""  # 골드 위에 잠깐 뜨는 "+49 G"
var _gain_a := 0.0
var _gain_rise := 0.0
var _gold_rect := Rect2()  # 마지막으로 골드를 그린 자리 (코인이 날아올 과녁, 알약 로컬)


func _ready() -> void:
	layer = LAYER
	_card = Control.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE  # 클릭은 아래 화면으로 통과
	_card.draw.connect(func() -> void: _in_tiers(_draw_card))
	add_child(_card)
	_gear = Button.new()
	_gear.size = Vector2(38.0, 38.0)
	UiKit.grow_hit(_gear, 120.0, 44.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.pressed.connect(func() -> void:
		Sfx.play("click")
		gear_pressed.emit())
	_style_round(_gear)
	var gear_face := Control.new()
	gear_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	gear_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gear_face.draw.connect(func() -> void:
		var vp := get_viewport().get_visible_rect().size
		if vp.y > vp.x:
			# 세로 화면: 이 버튼은 닉네임 바꾸기라 연필 — 오른쪽 위 설정 톱니와 헷갈리지 않게.
			_draw_pencil(gear_face, Vector2(19.0, 19.0))
		else:
			UiKit.draw_tex(gear_face, "gear.svg", Rect2(6.0, 6.0, 26.0, 26.0)))
	_gear.add_child(gear_face)
	_card.add_child(_gear)
	_card_hit = Button.new()
	UiMotion.bind_press(_card_hit,_card)
	_card_hit.flat = true
	_card_hit.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		_card_hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_card_hit.pressed.connect(func() -> void:
		Sfx.play("click")
		gear_pressed.emit())
	_card.add_child(_card_hit)
	_wallet = Control.new()
	_wallet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallet.draw.connect(func() -> void: _in_tiers(_draw_wallet))
	add_child(_wallet)
	_plus_gold = _make_plus("gold")
	_plus_can = _make_plus("cans")
	for i in 2:
		var key := Button.new()
		key.focus_mode = Control.FOCUS_NONE
		key.accessibility_name = tr("SHOP_CAT_GOLD" if i==0 else "SHOP_CAT_CANS")
		for style in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			key.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		_wallet.add_child(key)
		_wallet_keys.append(key)
		MeadowUI.bind_press(key,_wallet)
		key.pressed.connect(_open_currency.bind("gold" if i==0 else "cans"))
	_layout()
	# 골드·캔·경험치가 바뀌면 어느 경로든(업적·대전·뽑기·상점·광고·결제) 바로 다시 그린다.
	# 결과 화면 연출 중이면 hold()로 붙든 표시값이 그대로 쓰인다.
	GameState.wallet_changed.connect(refresh)


## 연필 (닉네임 바꾸기) — 45° 기울어진 몸통 + 뾰족한 심.
static func _draw_pencil(ci: CanvasItem, c: Vector2) -> void:
	if UiKit.art_icon(ci, "art_pencil.png", c, 34.0):
		return
	var d := Vector2(1.0, -1.0).normalized()  # 심 → 꼭지 방향
	var n := d.orthogonal()
	var tip := c - d * 11.0
	var a := tip + d * 6.0
	var b := c + d * 11.0
	var body := PackedVector2Array([a + n * 4.0, b + n * 4.0, b - n * 4.0, a - n * 4.0])
	ci.draw_colored_polygon(PackedVector2Array([tip, a + n * 4.0, a - n * 4.0]), UiKit.INK)
	ci.draw_colored_polygon(body, Color("f7b733"))
	ci.draw_polyline(PackedVector2Array([a + n * 4.0, b + n * 4.0, b - n * 4.0, a - n * 4.0,
			a + n * 4.0]), UiKit.INK, 2.0, true)
	ci.draw_line(b - d * 3.0 + n * 4.0, b - d * 3.0 - n * 4.0, UiKit.INK, 2.0, true)


## [+] 버튼 — 흰 사각(잉크 외곽선 3) + 회색 두께.
func _open_currency(kind: String) -> void:
	if not meadow_profile or locked or dimmed: return
	Sfx.play("click")
	plus_pressed.emit(kind)

func _make_plus(kind: String) -> Button:
	var b := Button.new()
	b.size = Vector2(56.0, 56.0)
	b.focus_mode = Control.FOCUS_NONE
	# 피그마 btn_icon: 흰 얼굴 56 + 잉크 테 3 + 회색 두께 2, 가운데 굵은 십자.
	UiKit.style_button(b, UiKit.WHITE, Color("898989"), UiKit.TEXT, 34, 16, true, 3, 2)
	var jelly := UiKit.jelly_on()
	if jelly:  # 시안 B: 분홍 젤리 동그라미 + 흰 십자 / 시안 D: 흰 동그라미 + 진한 십자
		UiKit.jelly_circle_button(b, UiKit.skin_opt("plus_circle"))
	var cross := Control.new()
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(func() -> void:
		var c := cross.size / 2.0
		var k := cross.size.x / 56.0
		if _block():  # 블록 동그라미는 아래 두께가 있어 면 가운데가 조금 위다
			c.y -= cross.size.y * 0.06
		var col: Color = UiKit.skin_opt("plus_ink") if jelly else UiKit.INK
		cross.draw_rect(Rect2(c - Vector2(12.0, 3.0) * k, Vector2(24.0, 6.0) * k), col)
		cross.draw_rect(Rect2(c - Vector2(3.0, 12.0) * k, Vector2(6.0, 24.0) * k), col))
	b.add_child(cross)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		plus_pressed.emit(kind))
	_wallet.add_child(b)
	return b


func _style_round(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.WHITE
	sb.set_corner_radius_all(99)
	sb.set_border_width_all(3)
	sb.border_color = Color("d1d1d1")
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _layout() -> void:
	if not is_instance_valid(_card) or not is_inside_tree():
		return  # 씬을 떠나는 중 (지갑 신호는 autoload 가 보낸다 — 2026-12-10 협동 판 끝에서 오류가 찍혔다)
	var vp := ScreenFit.ui_size(self)
	offset.x = ScreenFit.ui_left  # PC 가로 로비: 왼쪽 레일만큼 (타이틀 UI 층과 같이)
	# 세로 배치 규칙 — PC용 Google Play Games 가로 로비(ScreenFit.landscape)도 같은 규칙을 쓴다
	var port := vp.y > vp.x or ScreenFit.landscape
	var top := MARGIN.y + ScreenFit.safe(self).x
	var w := minf(CARD.x, vp.x - MARGIN.x * 2.0)
	_card.size = Vector2(w, CARD.y)
	_card.position = Vector2(
			vp.x - w - MARGIN.x if align_right else MARGIN.x, top)
	_card_hit.visible = port and _placed == Vector2.INF
	_card_hit.size = _card.size
	if _placed != Vector2.INF:
		_card.position = _placed
	_gear.position = Vector2(w - 16.0 - 38.0, 16.0)  # 이름 오른쪽 끝 자리 — 그릴 때 이름 옆으로 옮긴다
	# 지갑 알약 둘 — 오른쪽 가장자리에서 왼쪽으로.
	_wallet.visible = show_wallet and header != "lv_only" and not result_target.is_valid()
	_num_px = NUM_PX
	_abbr = 0
	var pw := _pill_w(_gold_text()) + PILL_GAP + _pill_w(_cans_text())
	_wallet.size = Vector2(pw, PILL_H)
	var right := vp.x - MARGIN.x
	if header == "page":
		right -= BACK_W + HEADER_GAP
	_wallet.position = Vector2(right - pw, top + (CARD.y - PILL_H) / 2.0)
	# 인게임 결과 위 HUD(_placed)도 로비와 같은 큰 얼굴 카드 (12-25 UI/UX 4차 59: 390 폭 카드의 `Lv.1`·`/ 120 XP` 가
	# 화면 24 px 였고, 글자를 36 px 단계로 올리면 카드에 안 들어갔다) — main.gd 가 세로 결과 화면에서 compact_card 를 켠다.
	_compact = port and compact_card and not align_right
	if _compact:
		w = CARD.y
		_card.size = Vector2(w, CARD.y)
		_card.position.x = MARGIN.x if _placed == Vector2.INF else _placed.x
		if meadow_profile:
			_card.position = Vector2(19.0,top-27.0)
			_card.size = Vector2(143.0,163.0)
		_card_hit.size = _card.size
	_gear.visible = not _compact
	_stacked = port and stack_wallet and header == "menu" and _placed == Vector2.INF and not align_right
	if _stacked:
		var sw := _pill_s_w()
		var sh := PILL_S_H * 2.0 + PILL_S_GAP
		_wallet.size = Vector2(sw, sh)
		_wallet.position = Vector2(vp.x - 24.0 - reserve_right - sw, top + (CARD.y - sh) / 2.0)
		_row2 = false
		if not _compact:  # 큰 얼굴(_compact)은 폭이 정해져 있다
			var room := _wallet.position.x - 12.0 - MARGIN.x
			if room < w:  # 왼쪽 여백 52 로 안 들어가면 28 까지 당긴다
				_card.position.x = MARGIN_TIGHT
				room = _wallet.position.x - 12.0 - MARGIN_TIGHT
			w = maxf(CARD_MIN_W, minf(w, room))
			_card.size.x = w
			_card_hit.size = _card.size
			_gear.position = Vector2(w - 16.0 - 38.0, 16.0)
	elif port:
		# 세로 화면도 들어가면 Lv 카드와 같은 줄 오른쪽에 둔다(메뉴·페이지에서 자리가 안 바뀐다).
		# 금액이 길어 카드와 부딪치면 아랫줄로 내려간다.
		_wallet.position.x = vp.x - 24.0 - pw
		if header == "menu" and _placed == Vector2.INF:
			_wallet.position.x -= reserve_right
		# 2026-12-09 로비를 1.2배로 키우며(ScreenFit.UI_ZOOM) 화면 폭이 900이 됐다 — 한 줄에 안 들어가면
		# 알약을 아랫줄로 내리기 전에 Lv 카드를 왼쪽 여백 28 · 폭 최소 CARD_MIN_W 까지 줄여 본다.
		if _placed == Vector2.INF and not align_right and _wallet.visible and not _compact 				and _wallet.position.x < MARGIN.x + w + 12.0:
			var fit_w := _wallet.position.x - 12.0 - MARGIN_TIGHT
			if fit_w >= CARD_MIN_W:
				w = minf(w, fit_w)
				_card.size.x = w
				_card.position.x = MARGIN_TIGHT
				_card_hit.size = _card.size
				_gear.position = Vector2(w - 16.0 - 38.0, 16.0)
		# 얼굴 원(_compact)은 테가 둥글어 알약과 8 px 만 띄워도 닿지 않는다 — 12 를 고집하면 골드·캔이 둘 다
		# 다섯 자리일 때 4 px 모자라 알약이 아랫줄(팝업 윗테 위)로 내려갔다 (12-25 UI/UX 4차 50)
		var gap := 8.0 if _compact else 12.0
		var one_row := _wallet.position.x >= _card.position.x + w + gap
		# 2026-12-25 UI/UX: 로비 위 바는 금액이 길어져도(캔 10,013 등) 아랫줄로 내려가지 않는다 —
		# 숫자 글자를 NUM_PX_MIN 까지 줄이고, 그래도 안 되면 큰 수를 줄여 쓴다 (5차 69 — 모든 탭·페이지·팝업)
		var fit_row := _placed == Vector2.INF and not align_right and (header == "menu" or header == "page")
		var res_r := reserve_right if header == "menu" else 0.0
		for pass_i in 4:
			if one_row or not fit_row:
				break
			if pass_i > 0:
				_abbr = pass_i
				_num_px = NUM_PX
			while true:
				pw = _pill_w(_gold_text()) + PILL_GAP + _pill_w(_cans_text())
				_wallet.size.x = pw
				_wallet.position.x = vp.x - 24.0 - pw - res_r
				one_row = _wallet.position.x >= _card.position.x + w + gap
				if one_row or _num_px <= NUM_PX_MIN:
					break
				_num_px -= 1
		_row2 = not one_row and header == "menu" and _placed == Vector2.INF
		if not one_row:
			_wallet.position = Vector2(vp.x - MARGIN.x + 28.0 - pw, top + CARD.y + 10.0)
			if header == "menu" and reserve_right > 0.0:
				_wallet.position.y += 6.0  # 톱니 두께 아래로
			if header == "menu" and row2_top > 0.0 and _wallet.position.x >= _card.position.x + w + 12.0:
				_wallet.position.y = row2_top
		if header == "page" and not one_row:
			# 같은 줄 오른쪽 끝에 `뒤로가기`가 선다 — 그 왼쪽에서 멈춘다(덮으면 못 누른다).
			_wallet.position.x = maxf(8.0, vp.x - MARGIN.x - BACK_W - 12.0 - pw)
		if _placed != Vector2.INF:
			# 인게임 결과 화면: 옮긴 Lv 카드 바로 아래 가운데 — 양옆 계기판 카드를 덮지 않는다.
			_wallet.position = Vector2(_card.position.x + (w - pw) / 2.0,
					_card.position.y + CARD.y + 10.0)
	if meadow_profile:
		var first := MeadowUI.top_pill(0,vp.x,top-MARGIN.y)
		var second := MeadowUI.top_pill(1,vp.x,top-MARGIN.y)
		_wallet.position = first.position
		_wallet.size = second.end-first.position
		for i in 2:
			var pill := first if i==0 else second
			_wallet_keys[i].position = pill.position-first.position
			_wallet_keys[i].size = pill.size
		_row2 = false
		_stacked = false
	var gw := _pill_w(_gold_text())
	var ps := _plus_rect(Rect2(0.0, 0.0, gw, PILL_H))
	_plus_gold.size = ps.size
	_plus_gold.position = ps.position
	_plus_can.size = ps.size
	_plus_can.position = ps.position + Vector2(pw - gw, 0.0)
	for key in _wallet_keys: key.visible = meadow_profile
	_plus_gold.visible = SHOW_PLUS and not meadow_profile
	_plus_can.visible = SHOW_PLUS and not meadow_profile
	_card.queue_redraw()
	_wallet.queue_redraw()


## 블록 스킨인가 (알약 안쪽 면 맞춤을 쓴다).
static func _block() -> bool:
	return UiKit.jelly_on() and UiKit.rimmed()


## 알약 안쪽 면 — 블록 스킨이면 테·아래 두께를 뺀 면, 아니면 알약 전체.
func _pill_face(r: Rect2, icon := "coin.png") -> Rect2:
	if not _block():
		return r
	return UiKit.skin_face(UiKit.skin_opt("pill_gold" if icon == "coin.png" else "pill_can"), r)


## 알약 안 [+] 자리. 블록 스킨은 면 높이에 맞춘 동그라미를 면 오른쪽 끝 안쪽에 둔다(2026-12-04).
func _plus_rect(r: Rect2) -> Rect2:
	if not _block():
		return Rect2(r.end.x - 7.0 - 56.0, (r.size.y - 56.0) / 2.0, 56.0, 56.0)
	var f := _pill_face(r).grow_individual(-PILL_PAD.x, -PILL_PAD_TOP, -PILL_PAD.x, -PILL_PAD.y)
	var d := f.size.y
	return Rect2(f.end.x - d, f.position.y, d, d * 1.055)


## 알약 안 아이콘 자리.
func _icon_rect(r: Rect2, icon: String) -> Rect2:
	if not _block():
		return Rect2(r.position + Vector2(7.0, (r.size.y - 60.0) / 2.0), Vector2(60.0, 60.0))
	var f := _pill_face(r, icon).grow_individual(-PILL_PAD.x, -PILL_PAD_TOP, -PILL_PAD.x, -PILL_PAD.y)
	var d := f.size.y
	return Rect2(f.position.x, f.get_center().y - d / 2.0, d, d)


## 알약 하나의 폭: 7 + 아이콘 60 + 8 + 숫자 + 8 + [+] 56 + 7 (블록 스킨은 양옆 여백만큼 더).
func _pill_w(num: String) -> float:
	var w := 7.0 + 60.0 + 8.0 + UiKit.text_width(num, _num_px, true) + 8.0 + (56.0 if SHOW_PLUS else 6.0) + 7.0
	return w + (PILL_PAD.x * 2.0 + 8.0 if _block() else 0.0)


func _gold_text() -> String:
	var big := gold_shown() >= (GameState.cans if _cans_shown < 0 else _cans_shown)
	return UiKit.short_num(gold_shown(), _abbr < 3) if _abbr >= 2 or (_abbr == 1 and big) else UiKit.commas(gold_shown())


func _cans_text() -> String:
	var n := GameState.cans if _cans_shown < 0 else _cans_shown
	return UiKit.short_num(n, _abbr < 3) if _abbr >= 2 or (_abbr == 1 and n > gold_shown()) else UiKit.commas(n)


## 보상 받기 연출 (2026-12-25 UI/UX 2차, docs/art/ui_motion.md REWARD) — 우편·업적·출석에서 받은 골드·캔이
## from(화면 좌표)에서 위 바 재화 알약으로 날아가고, 닿을 때마다 숫자가 올라간다. 값은 이미 지갑에 들어가 있고
## 표시만 받기 전 값에서 출발한다. 재화 알약이 안 보이는 화면이면 숫자만 바로 맞춘다.
## 보상을 받은 그 프레임에 부른다 — 재화 알약이 최종 값을 먼저 보였다가 이전 값으로 되돌아가는 깜박임을 막는다
## (2026-12-25 UI/UX 3차, r2 문제 34). 숫자는 이전 값에 붙들리고 celebrate() 의 아이콘이 닿을 때 오른다.
func pre_hold(d_gold: int, d_cans: int) -> void:
	if is_instance_valid(_reward_layer):
		finish_reward()
	if d_gold > 0:
		_gold_shown = GameState.gold - d_gold
	if d_cans > 0:
		_cans_shown = GameState.cans - d_cans
	refresh()


## 보상 아이콘을 from(화면 좌표)에서 재화 알약으로 날린다. 마지막 아이콘이 닿고 숫자가 다 오르는 데 걸리는 초를 돌려준다
## (부르는 쪽이 그때까지 알약을 보인다 — title_mobile._celebrate). 모든 보상 받기(우편·출석·업적·쿠폰)가 이 함수 하나를 쓴다.
func celebrate(from: Vector2, d_gold: int, d_cans: int) -> float:
	if is_instance_valid(_reward_layer):
		finish_reward()
	if (d_gold <= 0 and d_cans <= 0) or not is_instance_valid(_wallet) or not _wallet.visible \
			or UiMotion._skip():
		_gold_shown = -1
		_cans_shown = -1
		refresh()
		return 0.0
	var g0 := GameState.gold - maxi(0, d_gold)
	var c0 := GameState.cans - maxi(0, d_cans)
	_gold_shown = g0 if d_gold > 0 else -1
	_cans_shown = c0 if d_cans > 0 else -1
	refresh()
	if meadow_profile:
		return _meadow_reward(from, Vector2i(d_gold, d_cans))
	var dur := 0.0
	var kinds: Array = []
	if d_gold > 0:
		kinds.append(["gold", d_gold, g0])
	if d_cans > 0:
		kinds.append(["cans", d_cans, c0])
	var k := 0
	for kd: Array in kinds:
		var n := clampi(int(kd[1]), 1, CELEB_COINS)
		for i in n:
			var last := i == n - 1
			var kind: String = kd[0]
			var amt: int = kd[1]
			var base: int = kd[2]
			var part := func() -> void:
				var v := base + int(round(float(amt) * float(i + 1) / float(n)))
				if kind == "gold":
					_gold_shown = -1 if last else v
				else:
					_cans_shown = -1 if last else v
				refresh()
				if i == 0:
					Sfx.play("coin")
				if last and kind == "gold":
					pop_gain(amt)
			var jitter := Vector2(randf_range(-26.0, 26.0), randf_range(-16.0, 16.0))
			_fly(from + jitter, k * 0.05 + i * CELEB_STEP, CELEB_FLY, part, kind == "cans")
			dur = maxf(dur, k * 0.05 + i * CELEB_STEP + CELEB_FLY + 0.15)  # + 알약 통통 0.15
		k += 1
	return dur


# Keep the credited balance independent of the short display hold.
func finish_reward() -> void:
	if is_instance_valid(_reward_layer):
		_reward_tween.kill()
		_reward_layer.hide()
		_reward_layer.queue_free()
		_reward_layer = null
		_reward_pulse = Vector2.ZERO
	_gold_shown = -1
	_cans_shown = -1
	refresh()


func _meadow_reward(origin: Vector2, amounts: Vector2i) -> float:
	_reward_layer = Control.new()
	_reward_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_reward_layer.set_meta("fly", true)
	_reward_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_reward_layer)
	_reward_layer.draw.connect(_draw_reward.bind(origin, amounts))
	var count := mini(CELEB_COINS, maxi(amounts.x, amounts.y))
	var duration := 0.02 + REWARD_TRAVEL + (count-1)*REWARD_STEP + REWARD_PULSE
	_reward_time = 0.0
	_reward_tween = create_tween()
	_reward_tween.tween_method(_advance_reward.bind(amounts),0.0,duration,duration)
	_reward_tween.tween_callback(finish_reward)
	return duration


func _advance_reward(t: float, amounts: Vector2i) -> void:
	var previous := _reward_time
	_reward_time = t
	_reward_layer.queue_redraw()
	for i in 2:
		var count := mini(amounts[i], CELEB_COINS)
		if count <= 0:
			continue
		var elapsed := t-0.02-REWARD_TRAVEL
		var landed := clampi(1+floori(elapsed/REWARD_STEP),0,count)
		if landed == 0:
			continue
		var left := amounts[i]-roundi(float(amounts[i])*landed/count)
		var value := (GameState.gold if i==0 else GameState.cans)-left
		if i==0:
			_gold_shown = value if landed<count else -1
		else:
			_cans_shown = value if landed<count else -1
		if landed==count:
			if previous < 0.02+REWARD_TRAVEL+(count-1)*REWARD_STEP:
				Sfx.play("coin")
			_reward_pulse[i] = sin(PI*clampf((elapsed-(count-1)*REWARD_STEP)/REWARD_PULSE,0,1))
		_wallet.queue_redraw()


func _glint(c: Control, at: Vector2, radius: float, tint: Color) -> void:
	if radius<0.1:
		return
	var points := PackedVector2Array()
	for j in 8:
		points.append(Vector2.RIGHT.rotated(j*PI/4)*(1 if j%2==0 else 0.34))
	# Triangulate in local space so subpixel particles retain their shape near the HUD.
	c.draw_set_transform(at,0,Vector2.ONE*radius)
	c.draw_colored_polygon(points,tint)
	c.draw_set_transform(Vector2.ZERO)


func _draw_reward(origin: Vector2, amounts: Vector2i) -> void:
	var c := _reward_layer
	if not _wallet.visible:
		return
	var width := ScreenFit.ui_size(self).x
	var unit := minf(width/390.0,3.0)
	for i in 2:
		var count := mini(amounts[i], CELEB_COINS)
		if count <= 0:
			continue
		var target := _wallet.position + (_gold_rect if i==0 else _can_rect).get_center()
		var edge := 22.0*unit if i==0 else width-22.0*unit
		for j in count:
			var u := (_reward_time-0.02-j*REWARD_STEP)/REWARD_TRAVEL
			if u <= 0 or u >= 1:
				continue
			var angle := TAU*j/count + 0.32
			var start := origin + Vector2(46*cos(angle),32*sin(angle)-34)*unit*smoothstep(0,0.22,u)
			var k := clampf((u-0.18)/0.82,0,1)
			var z := k*k*(2-k)
			var p := start.bezier_interpolate(Vector2(edge,lerpf(start.y,target.y,0.25)),
				Vector2(5*unit if i==0 else width-5*unit,target.y+3*unit),target,z)
			var d := (35-12*z+4*sin(k*PI))*smoothstep(0,0.085,u)*unit
			_glint(c,p+Vector2(sin(k*15)*9,23)*unit,5*unit*sin(k*PI),Color("ffcd14"))
			_glint(c,p+Vector2(-8,34)*unit,3*unit*sin(k*PI),Color("ffde53"))
			c.draw_set_transform(p,0.28*sin(angle)*(1-z))
			UiKit.draw_tex(c,"coin.png" if i==0 else "can.png",Rect2(-Vector2.ONE*d/2,Vector2.ONE*d))
			c.draw_set_transform(Vector2.ZERO)
		var pulse := _reward_pulse[i]
		for j in 5:
			_glint(c,target+Vector2.RIGHT.rotated(j*TAU/5)*(18+6*pulse)*unit,7*unit*pulse,Color.WHITE)
		var progress := (_reward_time-0.02-REWARD_TRAVEL-(count-1)*REWARD_STEP+0.19)/0.5
		if progress>0 and progress<1:
			var alpha := sin(PI*progress)
			var r := Rect2(target+Vector2(-25,26-14*progress)*unit,Vector2(56,26)*unit)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(MeadowUI.NAVY,alpha)
			sb.set_corner_radius_all(roundi(12*unit))
			c.draw_style_box(sb,r)
			MeadowUI.label(c,"+"+UiKit.commas(amounts[i]),r.grow(-3*unit),18*unit,Color(Color.WHITE,alpha))


func _fly(from: Vector2, delay: float, dur: float, on_land: Callable, can: bool) -> void:
	var to := gold_target()
	if can:
		to = _wallet.position + _can_rect.get_center()
	var coin := Control.new()
	coin.set_meta("fly", true)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.position = from
	coin.modulate.a = 0.0
	coin.draw.connect(func() -> void:
		if can:
			UiKit.draw_tex(coin, "can.png", Rect2(-20.0, -20.0, 40.0, 40.0))
		else:
			_draw_coin(coin))
	add_child(coin)
	var lift := minf(from.distance_to(to) * 0.35, 220.0)
	var mid := (from + to) * 0.5 - Vector2(0.0, lift)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(coin, "modulate:a", 1.0, 0.06)
	tw.parallel().tween_method(func(t: float) -> void:
		coin.position = from.lerp(mid, t).lerp(mid.lerp(to, t), t), 0.0, 1.0, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		on_land.call()
		_bump_wallet())
	tw.tween_callback(coin.queue_free)


## 재화 알약을 서서히 보이거나 감춘다 (플레이 탭에서 보상을 받을 때만 잠깐 보이는 알약, 2026-12-25 UI/UX 3차).
func wallet_fade(to: float, dur: float, from := -1.0) -> Tween:
	if not is_instance_valid(_wallet):
		return null
	if from >= 0.0:
		_wallet.modulate.a = from
	var tw := create_tween()
	tw.tween_property(_wallet, "modulate:a", to, dur).set_trans(Tween.TRANS_SINE)
	return tw


## 재화 알약이 한 번 통통 — 닿았다는 표시.
func _bump_wallet() -> void:
	if not is_instance_valid(_wallet):
		return
	_wallet.pivot_offset = _wallet.size / 2.0
	var tw := create_tween()
	tw.tween_property(_wallet, "scale", Vector2.ONE * 1.08, 0.05)
	tw.tween_property(_wallet, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 골드·경험치·이름·캐릭터가 바뀐 뒤 호출.
func refresh() -> void:
	_layout()


## 연출이 끝날 때까지 표시값을 붙들어 둔다. -1을 넣으면 실제 값으로 돌아간다.
func hold(gold: int, total_xp: int) -> void:
	_gold_shown = gold
	_xp_shown = total_xp
	refresh()


func set_gold_shown(v: int) -> void:
	_gold_shown = v
	refresh()


func set_xp_shown(v: int) -> void:
	_xp_shown = v
	refresh()


## 붙들어 둔 표시값을 놓고 실제 세이브 값으로 돌아간다.
func release() -> void:
	_gold_shown = -1
	_xp_shown = -1
	refresh()


## 골드가 몇으로 보이고 있는가 (연출 중이면 표시값).
func gold_shown() -> int:
	return GameState.gold if _gold_shown < 0 else _gold_shown


## 골드 글자 위로 "+49 G"가 잠깐 떠올랐다 사라진다.
func pop_gain(amount: int) -> void:
	if amount <= 0:
		return
	_gain_text = "+%s G" % UiKit.commas(amount)
	_gain_a = 1.0
	_gain_rise = 0.0
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		_gain_rise = t
		_gain_a = 1.0 if t < 0.55 else (1.0 - t) / 0.45
		if is_instance_valid(_wallet):
			_wallet.queue_redraw(), 0.0, 1.0, 1.1)


## 골드 글자의 화면 좌표 — 결과 화면에서 코인이 날아올 과녁.
func gold_target() -> Vector2:
	if result_target.is_valid(): return result_target.call()
	if not is_instance_valid(_wallet):
		return Vector2.ZERO
	if not _wallet.visible:
		return _card.position + _card.size / 2.0
	return _wallet.position + _gold_rect.get_center()


## 코인 한 닢을 `from`(화면 좌표)에서 골드 자리로 날린다.
## HUD와 같은 캔버스에 그리므로 결과창 위로 지나간다. 도착하면 `on_land` 호출.
func fly_coin(from: Vector2, delay: float, dur: float, on_land: Callable) -> void:
	var to := gold_target()
	var coin := Control.new()
	coin.set_meta("fly", true)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.position = from
	coin.modulate.a = 0.0
	coin.draw.connect(func() -> void: _draw_coin(coin))
	add_child(coin)
	# 위로 한 번 솟았다가 빨려 들어가는 호 — 직선으로 가면 밋밋하다.
	var lift := minf(from.distance_to(to) * 0.35, 220.0)
	var mid := (from + to) * 0.5 - Vector2(0.0, lift)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(coin, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_method(func(t: float) -> void:
		var a := from.lerp(mid, t)
		var b := mid.lerp(to, t)
		coin.position = a.lerp(b, t), 0.0, 1.0, dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(coin, "scale", Vector2(0.6, 0.6), dur) \
			.set_delay(dur * 0.6)
	tw.tween_callback(func() -> void:
		if on_land.is_valid():
			on_land.call())
	tw.tween_callback(coin.queue_free)


func _draw_coin(coin: Control) -> void:
	UiKit.coin_icon(coin, Vector2.ZERO, 40.0)


## 카드를 다른 자리로 옮긴다 (세로 인게임 결과 화면 — 좌상단은 ⏸ 버튼과 큰 숫자
## 카드가 있어 위 가운데로 보낸다). 코인 과녁(`gold_target()`)도 따라간다.
func place(pos: Vector2) -> void:
	_placed = pos
	_layout()


## 이 카드가 차지하는 자리 — 다른 UI가 겹치지 않게 피할 때 쓴다.
# 로비 모달에서는 프로필을 실제 딤 밑으로 내린다. 지갑과 보상 비행은 독립 레이어 유지.
func place_profile_under_modal(bar: Control, active: bool) -> void:
	if not is_instance_valid(_card):
		return
	var target: Node = bar if active else self
	if _card.get_parent() == target:
		return
	_card.reparent(target, false)
	_block_input(_card, active or locked)
	_card.modulate = Color.WHITE


func rect() -> Rect2:
	return Rect2() if not is_instance_valid(_card) \
			else Rect2(_card.position, _card.size)


## 화면에 보이는 내 이름 — 이름의 출처는 GameState 하나로 모았다
## (스팀 페르소나가 있으면 그게 nickname에 심겨 있다).
static func display_name() -> String:
	return GameState.display_name()


# --- Lv 카드 -----------------------------------------------------------------


func _draw_card() -> void:
	var ci := _card
	if _card_hit.has_meta("face_depth"):
		var travel := 4.0*UiMotion.press_depth(_card_hit)
		UiMotion.paint_button(ci,Vector2(1,1-travel/maxf(1,ci.size.y)),Vector2(0,travel*0.5))
	if _compact:
		_draw_card_compact()
		return
	var w: float = ci.size.x
	var h: float = ci.size.y
	if UiKit.jelly_on():
		var card: String = UiKit.skin_opt("hud_card")
		UiKit.draw_jelly(ci, card, Rect2(Vector2.ZERO, ci.size), card.begins_with("btn_"), 40.0)
	else:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.CARD_SKY, 20)
	# 아바타 — 회색 원 + 흰 테두리 4, 안에 대표 캐릭터 얼굴.
	var av := Rect2(16.0, 16.0, 80.0, 80.0)
	var right := w - 16.0
	var y_name := 42.0
	var y_lv := 76.0
	var bar_r := Rect2(0.0, h - 36.0, 0.0, 22.0)
	if _block():  # 블록: 노란 블록의 안쪽 면(테·아래 두께 제외)에만 앉힌다 (2026-12-04)
		var f := UiKit.skin_face(UiKit.skin_opt("hud_card"), Rect2(Vector2.ZERO, ci.size))
		var d := f.size.y - 10.0
		av = Rect2(f.position.x + 8.0, f.get_center().y - d / 2.0, d, d)
		right = f.end.x - 10.0
		y_name = f.position.y + 30.0
		y_lv = f.position.y + 55.0
		bar_r = Rect2(0.0, f.end.y - 24.0, 0.0, 18.0)
	_draw_avatar(ci, av)
	var x0 := av.end.x + 14.0
	var xp_total := GameState.xp if _xp_shown < 0 else _xp_shown
	# 윗줄: 이름 + ⚙ (이름 바로 오른쪽).
	var who := display_name()
	var name_size := UiKit.fit_size(UiKit.font_bold(), who, right - x0 - 46.0, 28)
	var nw := UiKit.text(ci, who, Vector2(x0, y_name), name_size, Color.BLACK, true)
	_gear.position = Vector2(minf(x0 + nw + 8.0, right - 38.0), y_name - 28.0)
	# 둘째 줄: Lv.N 왼쪽 / n / need XP 오른쪽.
	var lv := tr("MENU_LEVEL").format({"level": Account.level_at(xp_total)})
	UiKit.text(ci, lv, Vector2(x0, y_lv), 20, Color.BLACK, false, 0, 120.0)
	var need := Account.xp_to_next_at(xp_total)
	if need > 0:
		var cur := str(Account.xp_in_level_at(xp_total))
		var rest := " / %d XP" % need
		var rw := UiKit.text_width(rest, 20, false)
		UiKit.text(ci, rest, Vector2(right - rw, y_lv), 20, Color.BLACK)
		UiKit.text(ci, cur, Vector2(right - rw - 4.0, y_lv), 20, Color.BLACK, true, 2)
	else:
		UiKit.text(ci, tr("MENU_LEVEL_MAX"), Vector2(right, y_lv), 20, Color.BLACK,
				true, 2, right - x0 - 90.0)
	# 경험치 바 — 흰 홈에 파란 채움.
	var bar := Rect2(x0, h - 16.0 - 16.0, right - x0, 16.0)
	if UiKit.jelly_on():  # 젤리 홈 + 파랗게 물든 젤리 채움
		UiKit.draw_jelly_bar(ci, Rect2(x0, bar_r.position.y, right - x0, bar_r.size.y), Account.progress_at(xp_total),
				Color(0.45, 0.75, 1.6))
		return
	UiKit.round_rect(ci, bar, UiKit.WHITE, 8)
	var fill := bar
	fill.size.x = maxf(8.0, bar.size.x * Account.progress_at(xp_total))
	UiKit.round_rect(ci, fill, UiKit.GAUGE, 8)


## 큰 동그란 얼굴 + 둘레 경험치 원 게이지(12시부터 시계 방향) + 아래 `Lv.N` 노란 배지.
var meadow_profile := false:
	set(value):
		if meadow_profile != value:
			meadow_profile = value
			_layout()
			if is_instance_valid(_card):
				_card.queue_redraw()

# The root continues under the level badge. Keep the tip tangent to the ring.
static func draw_meadow_profile(ci: Control, xp: int, vip: bool, xf := Transform2D.IDENTITY) -> void:
	ci.draw_set_transform_matrix(xf)
	var c := Vector2(72,71)
	var ink := MeadowUI.NAVY
	var full := Account.xp_to_next_at(xp)<=0
	var ratio := 1.0 if full else clampf(Account.progress_at(xp),0,1)
	ci.draw_circle(c,62,ink,true,-1,true)
	ci.draw_circle(c,52,Color("bde9ff"),true,-1,true)
	var skin := GameState.cat_skin(GameState.featured_cat())
	var id := str(skin.get("sprite",""))
	if id!="" and skin.get("mix",{}).is_empty() and skin.get("tints",{}).is_empty():
		var tex := CatSprite.tier_texture(id,int(skin.get("tier",0)))
		if tex:
			var pts := PackedVector2Array()
			var uv := PackedVector2Array()
			var focus := CatSprite._pad(tex)+Vector2(125,133)
			for j in 80:
				var dir := Vector2.from_angle(TAU*j/80)
				pts.append(c+dir*51)
				uv.append((focus+dir*97)/tex.get_size())
			ci.draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,tex)
	else:
		Player.paint_cat(ci,c+Vector2(0,10),71,0,true,false,skin)
	ci.draw_set_transform_matrix(xf)
	var path := PackedVector2Array()
	for j in 101:
		path.append(c+Vector2.from_angle(deg_to_rad(125+252*j/100.0))*60)
	var end := path[-1]
	var control := end+Vector2.from_angle(deg_to_rad(107))*8
	for j in range(1,15):
		path.append(end.bezier_interpolate(control,Vector2(125,100),Vector2(121,105),j/14.0))
	_tail_line(ci,path,ink,24)
	_tail_line(ci,path,Color("c1d8f4"),15)
	ci.draw_set_transform_matrix(xf.translated_local(Vector2(0,-1.7)))
	_tail_line(ci,path,Color.WHITE,11)
	ci.draw_set_transform_matrix(xf)
	if ratio>0:
		var length := path_length(path)*ratio
		var filled := PackedVector2Array([path[0]])
		for j in range(1,path.size()):
			var segment := path[j-1].distance_to(path[j])
			if segment>=length:
				filled.append(path[j-1].lerp(path[j],length/segment))
				break
			filled.append(path[j])
			length -= segment
		_tail_line(ci,filled,Color("ffbd14") if full else Color("05c596"),15)
	var badge := Rect2(12,111,119,50)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(24)
	box.bg_color = Color.WHITE
	box.border_color = ink
	box.set_border_width_all(6)
	ci.draw_style_box(box,badge)
	var level := ci.tr("MENU_LEVEL").format({"level":Account.level_at(xp)})
	MeadowUI.label(ci,level,badge.grow(-6),36)
	if vip:
		UiKit.draw_tex(ci,"art_crown.png",Rect2(47,19,49,42))


static func path_length(path: PackedVector2Array) -> float:
	var total := 0.0
	for j in range(1,path.size()): total += path[j-1].distance_to(path[j])
	return total

static func _tail_line(ci: Control,path: PackedVector2Array,col: Color,width: float) -> void:
	ci.draw_polyline(path,col,width,true)
	for p in [path[0],path[-1]]:
		ci.draw_circle(p,width*0.5,col,true,-1,true)


func _draw_card_compact() -> void:
	var ci := _card
	var xp_total := GameState.xp if _xp_shown < 0 else _xp_shown
	var c := ci.size / 2.0
	var r := ci.size.x / 2.0
	var vip: bool = Bm.vip_active()
	# VIP 금테는 얼굴 원 바깥에 따로 두르고(2026-12-20 원더 "VIP 프로필 테두리 어색해 개선"), 경험치 원은 보통과 같게
	if meadow_profile:
		draw_meadow_profile(ci,xp_total,vip)
		return
	if vip:
		_draw_vip_ring(ci, c, r)
	# 잉크 테 → 흰 홈 → 채움 (만렙이면 꽉 찬 금색)
	ci.draw_circle(c, r, UiKit.INK)
	ci.draw_circle(c, r - 3.0, UiKit.WHITE)
	var p := Account.progress_at(xp_total) if Account.xp_to_next_at(xp_total) > 0 else 1.0
	var mid := r - 3.0 - RING_W / 2.0
	if p > 0.0:
		var col := UiKit.GOLD_DEEP if p >= 1.0 else UiKit.GAUGE
		ci.draw_arc(c, mid, -PI / 2.0, -PI / 2.0 + TAU * clampf(p, 0.02, 1.0), 64, col, RING_W, true)
	var inner := r - 3.0 - RING_W
	ci.draw_circle(c, inner, UiKit.INK)
	ci.draw_circle(c, inner - 3.0, Color("959595"))
	var face := Rect2(c - Vector2(inner, inner), Vector2(inner, inner) * 2.0)
	_draw_avatar_face(ci, face, c)
	# 레벨 배지 — 아래 테에 걸친 노란 블록
	var lv := tr("MENU_LEVEL").format({"level": Account.level_at(xp_total)})
	var bw := maxf(76.0, UiKit.text_width(lv, 22, true) + 28.0)
	var badge := Rect2(c.x - bw / 2.0, ci.size.y - 30.0, bw, 38.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "btn_yellow", badge, true)
	else:
		UiKit.round_rect_outline(ci, badge, UiKit.YELLOW, 16, 3, UiKit.INK)
	UiKit.text(ci, lv, Vector2(c.x, badge.position.y + 26.0), 22, UiKit.TEXT, true, 1, bw - 12.0)
	if vip:
		_draw_vip_tag(ci, c, r)


## 아바타 — 회색 원 안에 대표 캐릭터(★)를 지금 단계 모습 그대로 통째로 세운다.
## (예전에는 1단계 그림에서 얼굴 네모만 오려 붙여서, 원 밖으로 잘린 면이 삐져나오고
##  머리띠·모자 같은 단계 파츠도 빠졌다.)
func _draw_avatar(ci: CanvasItem, badge: Rect2) -> void:
	var c := badge.get_center()
	var r := badge.size.x / 2.0
	var vip: bool = Bm.vip_active()  # 30일 이용 기간 동안만
	if vip:
		_draw_vip_ring(ci, c, r)
	else:
		ci.draw_circle(c, r, UiKit.WHITE)
	ci.draw_circle(c, r - 4.0, Color("959595"))
	_draw_avatar_face(ci, badge, c)
	if vip:
		_draw_vip_tag(ci, c, r)


## VIP 테두리 (2026-12-20 개편, 원더 "VIP 프로필 테두리도 좀 어색해 개선") — 얼굴 원(반지름 r) 바깥에
## 잉크 테 + 금 띠(아래 반은 진한 금 = 두께, 위 반에 흰 빛 한 줄). 예전: 노란 홈에 금 게이지라 경험치가 안 보였다.
const VIP_RING := 9.0  # 금 띠 굵기
const VIP_RING_GOLD := Color("ffd84a")
const VIP_RING_DEEP := Color("d89a12")
func _draw_vip_ring(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r + VIP_RING + 3.0, UiKit.INK)
	ci.draw_circle(c, r + VIP_RING, VIP_RING_GOLD)
	var mid := r + VIP_RING / 2.0
	ci.draw_arc(c, mid + 1.0, PI * 0.08, PI * 0.92, 32, VIP_RING_DEEP, VIP_RING * 0.6, true)
	ci.draw_arc(c, r + VIP_RING * 0.68, PI * 1.15, PI * 1.55, 24, Color(1, 1, 1, 0.85), 2.5, true)


## 왕관 — 얼굴 위에 얹는다 (예전 작은 `VIP` 글자 알약은 글자가 알약 밖으로 넘쳤다).
func _draw_vip_tag(ci: CanvasItem, c: Vector2, r: float) -> void:
	var d := r * 0.8
	var at := Vector2(c.x, c.y - r - VIP_RING + d * 0.04)  # 금 띠에 걸터앉게
	if UiKit.art_icon(ci, "art_crown.png", at, d):
		return
	var tag := Rect2(c.x - 30.0, at.y - 14.0, 60.0, 28.0)
	UiKit.round_rect_outline(ci, tag, VIP_RING_GOLD, 14, 2, UiKit.INK)
	UiKit.text(ci, "VIP", Vector2(c.x, tag.position.y + 21.0), 16, UiKit.INK, true, 1, 48.0)


func _draw_avatar_face(ci: CanvasItem, badge: Rect2, c: Vector2) -> void:
	var cat_id := GameState.featured_cat()
	Player.paint_cat(ci, c + Vector2(0.0, badge.size.y * 0.06),
			badge.size.x * 0.5, 0.0, true, false, GameState.cat_skin(cat_id))


# --- 재화 알약 ------------------------------------------------------------------


func _meadow_wallet() -> void:
	for i in 2:
		var push := 5.0*MeadowUI.press_depth(_wallet_keys[i])
		var r := _wallet_keys[i].get_rect()
		r.position.y += push
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(32)
		sb.set_border_width_all(7)
		sb.border_color = Color("071043")
		sb.bg_color = Color.WHITE if i == 0 else Color("ffdf23")
		sb.shadow_color = sb.border_color
		sb.shadow_size = 1
		sb.shadow_offset.y = 6-push
		_wallet.draw_style_box(sb,r)
		var icon := Rect2(r.position.x+18+i,14+i+push,67,67)
		if i == 0:
			_gold_rect = icon
		else:
			_can_rect = icon
		UiKit.draw_tex(_wallet,"coin.png" if i==0 else "can.png",icon)
		MeadowUI.label(_wallet,_gold_text() if i==0 else _cans_text(),Rect2(r.position.x+86+3*i,push-1,122+4*i,95),46+9*_reward_pulse[i])

func _draw_wallet() -> void:
	if meadow_profile:
		_meadow_wallet()
		return
	var ci := _wallet
	if _stacked:
		_draw_wallet_stacked()
		return
	var gold := _gold_text()
	var gw := _pill_w(gold)
	_draw_pill(ci, Rect2(0.0, 0.0, gw, PILL_H), "coin.png", gold)
	_gold_rect = Rect2(_icon_rect(Rect2(0.0, 0.0, gw, PILL_H), "coin.png").end.x + 8.0, 20.0,
			UiKit.text_width(gold, _num_px, true), 38.0)
	var can := _cans_text()
	_draw_pill(ci, Rect2(gw + PILL_GAP, 0.0, _pill_w(can), PILL_H), "can.png", can)
	_can_rect = Rect2(gw + PILL_GAP, 0.0, _pill_w(can), PILL_H)
	if _gain_a > 0.0 and _gain_text != "":
		UiKit.text(ci, _gain_text, Vector2(_gold_rect.end.x, 12.0 - _gain_rise * 16.0),
				22, Color(UiKit.GOLD_DEEP, clampf(_gain_a, 0.0, 1.0)), true, 2)


## 쌓은 알약 폭 — 골드·캔 중 긴 숫자에 맞춰 둘이 같은 폭.
func _pill_s_w() -> float:
	var tw := maxf(UiKit.text_width(_gold_text(), PILL_S_FONT, true), UiKit.text_width(_cans_text(), PILL_S_FONT, true))
	return maxf(150.0, 10.0 + (PILL_S_H - 8.0) + 8.0 + tw + 18.0 + (PILL_PAD.x * 2.0 if _block() else 0.0))


## 세로 로비 위 바: 골드 위 · 캔 아래 작은 알약 두 개.
func _draw_wallet_stacked() -> void:
	var ci := _wallet
	var w := _wallet.size.x
	var gold := _gold_text()
	var gr := Rect2(0.0, 0.0, w, PILL_S_H)
	_draw_pill_s(ci, gr, "coin.png", gold)
	var gi := _icon_s_rect(gr, "coin.png")
	_gold_rect = Rect2(gi.end.x + 6.0, gr.position.y + 6.0, UiKit.text_width(gold, PILL_S_FONT, true), PILL_S_H - 12.0)
	_draw_pill_s(ci, Rect2(0.0, PILL_S_H + PILL_S_GAP, w, PILL_S_H), "can.png", _cans_text())
	_can_rect = Rect2(0.0, PILL_S_H + PILL_S_GAP, w, PILL_S_H)
	if _gain_a > 0.0 and _gain_text != "":
		UiKit.text(ci, _gain_text, Vector2(_gold_rect.end.x, 4.0 - _gain_rise * 16.0),
				22, Color(UiKit.GOLD_DEEP, clampf(_gain_a, 0.0, 1.0)), true, 2)


func _icon_s_rect(r: Rect2, icon: String) -> Rect2:
	var f := _pill_face(r, icon)
	var d := r.size.y + 2.0  # 그림은 알약 테 위로 살짝 넘쳐 크게 (위 바 큰 알약과 같은 느낌)
	return Rect2(r.position.x - 4.0, r.get_center().y - d / 2.0 - 2.0, d, d)


func _draw_pill_s(ci: CanvasItem, r: Rect2, icon: String, num: String) -> void:
	var f := _pill_face(r, icon)
	if UiKit.jelly_on():
		var pill: String = UiKit.skin_opt("pill_gold" if icon == "coin.png" else "pill_can")
		UiKit.draw_jelly(ci, pill, r, true)
		if pill != "btn_white":
			var ix := _icon_s_rect(r, icon).end.x - 4.0
			UiKit.round_rect(ci, Rect2(ix, f.position.y + 4.0, f.end.x - 5.0 - ix, f.size.y - 8.0), Color(1, 1, 1, 0.92), 10)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.CARD_SKY, 16, 3, UiKit.WHITE)
	var ir := _icon_s_rect(r, icon)
	UiKit.draw_tex(ci, icon, ir)
	UiKit.text(ci, num, Vector2(f.end.x - 14.0, f.get_center().y + 9.0), PILL_S_FONT, Color.BLACK, true, 2)


## 알약 하나 — 하늘색 판(흰 테두리 3) + 그림 60 + 숫자 (오른쪽 [+]는 버튼 노드).
func _draw_pill(ci: CanvasItem, r: Rect2, icon: String, num: String) -> void:
	if UiKit.jelly_on():
		var pill: String = UiKit.skin_opt("pill_gold" if icon == "coin.png" else "pill_can")
		UiKit.draw_jelly(ci, pill, r, true)
		if pill != "btn_white":  # 블록: 색 블록 면 안에 흰 숫자 칸 (시안 D) — 테·아래 두께는 밟지 않는다
			var f := _pill_face(r, icon)
			var ix := _icon_rect(r, icon).end.x - 6.0
			var inner := Rect2(ix, f.position.y + PILL_PAD_TOP - 2.0, f.end.x - PILL_PAD.x + 3.0 - ix,
					f.size.y - PILL_PAD_TOP - PILL_PAD.y + 4.0)
			UiKit.round_rect(ci, inner, Color(1, 1, 1, 0.92), 14)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.CARD_SKY, 20, 3, UiKit.WHITE)
	var ir := _icon_rect(r, icon)
	UiKit.draw_tex(ci, icon, ir)
	var ty := _pill_face(r, icon).get_center().y + 10.0 + (PILL_PAD_TOP - PILL_PAD.y) / 2.0
	UiKit.text(ci, num, Vector2(ir.end.x + 8.0, ty), _num_px, Color.BLACK, true)


## 1234567 → "1,234,567" (예전 호출부 호환).
static func _commas(n: int) -> String:
	return UiKit.commas(n)


## 글자 5단계(36 px~)를 켠 채로 그린다 — 인게임 결과 화면에 뜬 HUD 가 로비와 같은 글자 크기가 되게
## (12-25 UI/UX 4차 59: 판 위에서는 단계가 꺼져 있어 `Lv.1`·`/ 120 XP` 가 화면 24 px 였다). 로비는 이미 켜져 있어 같다.
func _in_tiers(f: Callable) -> void:
	UiKit.tier_scope(true)
	f.call()
	UiKit.tier_scope(false)
