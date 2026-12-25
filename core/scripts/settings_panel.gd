extends Control
## 설정 화면 (피그마 "셋팅" / "셋팅_컨트롤러" / "셋팅_키보드") — 전체 화면 페이지.
##
## 하늘 배경 + 우상단 뒤로가기(지갑·레벨은 그 위에 뜨는 상단 고정 유저 HUD가 맡는다)
## + 흰 카드 하나. 카드 안은 세 페이지가 갈아 끼워진다:
##   기본 (해상도 / 언어 / 음량 3종 / 진동 / 컨트롤러 · 키보드 진입 / 게임 초기화)
##   컨트롤러 (아이콘 + 제목 + 액션별 패드 버튼 칩 + 기본값으로 재설정)
##   키보드 (아이콘 + 제목 + 액션별 키 칩 + 기본값으로 재설정)
##
## 인게임 일시정지(`open(false)`): 가로(PC)는 피그마 "일시정지"대로 **딤 + 제목 + [타이틀로][이어하기]**.
## 세로(모바일, 2026-12-07)는 흰 카드 한 장에 배경 음악·효과음·진동·조작 방식(규칙 줄은 12-09 뺌) + [계속하기] +
## [타이틀로 나가기(판 저장 — 이어하기)][포기하기(결과 정산)] — docs/systems/run_suspend.md.

signal closed
signal touch_scheme_changed  # 조작 방식을 바꿨다 (GameState.touch_scheme)
signal quit_requested  # 일시정지 메뉴의 `타이틀로` (가로) — 판을 버리고 나간다
signal suspend_requested  # 세로 일시정지의 `타이틀로 나가기` — 판을 저장하고 나간다 (이어하기)
signal give_up_requested  # 세로 일시정지의 `포기하기` (확인 뒤) — 판을 끝내고 결과를 정산한다

const UiKit := preload("res://core/scripts/ui_kit.gd")
const KeyBinds := preload("res://core/scripts/key_binds.gd")

const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const TOUCH_EDITOR := preload("res://core/scripts/touch_layout_editor.gd")
const COUPON_POPUP := preload("res://core/scripts/coupon_popup.gd")

const PAGE_MAIN := 0
const PAGE_PAD := 1
const PAGE_KEYS := 2

const VOL_ROWS := [["SET_VOL_MASTER", "master"], ["SET_VOL_BGM", "bgm"],
		["SET_VOL_SFX", "sfx"], ["SET_VOL_VOICE", "voice"]]  # 냥이 목소리 (docs/systems/voice.md)
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const VIBRATION_MAX := 3

const CARD_W := 880.0  # 기본 페이지 카드
const CARD_PAD := 40.0
const LABEL_W := 200.0  # 줄 왼쪽 라벨 (가로 · 세로 최소 폭)
const CTRL_GAP := 40.0  # 라벨 칸 ↔ 컨트롤
## 세로 줄 라벨 (2026-12-15 원더 "설정에 텍스트가 짤리고 있어"): 모든 줄을 같은 크기로 쓰고,
## 라벨 칸 폭은 지금 언어의 가장 긴 라벨에 맞춘다(카드 안쪽 폭의 LABEL_MAX_K 까지).
## 그래도 넘는 번역은 그 줄만 글자를 줄인다(LABEL_MIN_FS 까지). docs/art/ui_spacing.md 2절.
const LABEL_FS_TALL := 34
const LABEL_MIN_FS := 24
const LABEL_MAX_K := 0.42
const ICON_PAD := "      "  # 줄 앞 그림 아이콘 자리
var _label_w := LABEL_W
var _ctrl_x := LABEL_W + CTRL_GAP  # 컨트롤이 시작하는 x (카드 안쪽 기준)
const ROW_H := 102.0  # 2026-12-25 98 → 102: 줄 간격이 화면 120 px 이 돼 칸마다 누르는 칸 120 px (grow_hit 18)
const BIND_CARD_W := 1300.0  # 컨트롤러·키보드 카드
const CHIP_W := 350.0
const CHIP_H := 70.0
const BIND_ROW := 98.0

var vw := 1920.0
var vh := 1080.0
var _safe := Vector2.ZERO  # 위·아래 안전 여백 (세로 화면)
var _card_rect := Rect2()  # 지금 페이지의 흰 카드 자리

var _on_title := true
var _page := PAGE_MAIN
var _pages: Array[Control] = []

var _back_btn: Button
var _msg: Label

var _sliders := {}  # kind -> HSlider
var _res_row: Control
var _lang_row: Control
var _res_label: Button
var _lang_label: Button
var _vib_label: Button
var _touch_row: Control  # 조작 방식 — 세로(모바일)만
var _touch_label: Button
var _rules_row: Control  # 규칙: 간편 / 기존 — 세로(모바일)만
var _rules_label: Button
var _res_idx := 0
var _lang_idx := 0
var _res_applied := 0
var _lang_applied := 0
var _res_opts: Array[Vector2i] = []
var _apply_btn: Button
var _main_rows: Array[Dictionary] = []  # {"node": Control, "h": float}
var _links_row: Control  # 컨트롤러 · 키보드 줄 — 세로(모바일)에는 없다
var _links: Array[Button] = []  # 컨트롤러 · 키보드 진입 버튼
var _reset_btn: Button
var _main_card_h := 0.0

## 계정 (구글 · 애플 로그인) — 세로(모바일)만. docs/systems/account.md
var _acct_head: Control  # 세로 '계정' 묶음 제목 — 계정 줄이 숨으면 같이 숨는다
var _acct_row: Control  # 라벨 + 지금 상태 ("게스트" / "구글 · 메일")
var _acct_state: Label
var _acct_btns: Control  # 상태에 따라 [구글로 계속하기][Apple로 계속하기] 또는 [로그아웃][계정 삭제]
var _acct_hint: Label
var _acct_busy := false
var _ask_layer: Control  # 확인 팝업 (계정 전환 · 로그아웃 · 계정 삭제)
var _coupon_btn: Button  # 오른쪽 위 [쿠폰 입력] — 세로(모바일) 타이틀만, 뒤로 버튼과 같은 줄 (docs/systems/coupon.md)
var _coupon_pop: Control  # 쿠폰 입력 팝업 — 처음 열 때 짓는다

## 일시정지 오버레이 — 딤 위에 제목 + [타이틀로][이어하기].
var _pause: Control
var _pause_title: Label
var _pause_resume: Button
var _pause_quit: Button
var _pause_touch: Button  # 가로 PC 에선 안 보인다 (세로는 _pause_card 의 줄이 맡는다)
## 세로 일시정지 카드 (2026-12-07): 설정 줄 + [계속하기] + [타이틀로 나가기][포기하기].
var _pause_card: Panel
var _pause_sliders := {}  # kind -> HSlider (카드 몫 — 타이틀 설정의 _sliders 와 따로)
var _p_vib: Button
var _p_touch: Button
var _p_rules: Button
var _p_note: Label
var _p_continue: Button
var _p_exit: Button
var _p_give_up: Button
var _p_close: Button  # 일시정지 카드 오른쪽 위 ✕ = 계속하기 (2026-12-19)
var _p_btn_y := 0.0  # 일시정지 카드에서 버튼 줄이 시작하는 y
var _p_card_h := 0.0
## 이 판을 저장해 두고 나갈 수 있는가 (main.gd 가 열기 전에 정한다 — 대전은 거짓: 포기만 있다).
var can_suspend := false

# 재설정 칩: 버튼 -> {"kind": "key"/"pad", "row": 행, "group": 충돌 검사 대상 행들}
var _chips := {}
var _cap_btn: Button = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vp := ScreenFit.ui_size(self)
	vw = vp.x
	vh = vp.y
	_safe = ScreenFit.safe(self)
	# 오프셋까지 맞춰 화면 전체를 덮는다 — 앵커만 걸면 CanvasLayer 아래에서 크기가 0으로
	# 남아, 빈 곳을 누른 입력이 뒤의 타이틀 메뉴 버튼으로 샜다.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = vp
	_build_header()
	for p: Control in [_build_main_page(), _build_pad_page(), _build_keys_page()]:
		_pages.append(p)
		add_child(p)
	_msg = Label.new()
	_msg.position = Vector2(0.0, vh - 46.0 - _safe.y)
	_msg.size = Vector2(vw, 32.0)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_msg, 20, UiKit.MUTED)
	add_child(_msg)
	_build_pause()
	_sync_values()
	_show_page(PAGE_MAIN)


## 타이틀 설정 화면은 배경이 흐른다(피그마 프로토타입) — 보이는 동안 매 프레임 다시 그린다.
func _process(_delta: float) -> void:
	if _on_title and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if not _on_title:
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.DIM)
		return
	UiKit.paint_backdrop(self, Vector2(vw, vh), 0, true)
	UiKit.round_rect(self, _card_rect, UiKit.WHITE, 24)
	if _page == PAGE_MAIN:
		return
	# 하위 페이지: 아이콘 + 제목.
	var icon := "controller.png" if _page == PAGE_PAD else "keyboard.png"
	var cx := _card_rect.get_center().x
	UiKit.draw_tex(self, icon, Rect2(cx - 50.0, _card_rect.position.y + 30.0, 100.0, 70.0))
	UiKit.text(self, tr("SET_CONTROLLER" if _page == PAGE_PAD else "SET_KEYBOARD"),
			Vector2(cx, _card_rect.position.y + 150.0), 40, UiKit.BROWN, true, 1)


func _page_drop() -> float:
	return 118.0 + _safe.x if vh > vw else 0.0


# --- 헤더 ---------------------------------------------------------------------


func _build_header() -> void:
	_back_btn = Button.new()
	_back_btn.text = tr("SET_BACK_FULL")
	UiKit.grow_hit(_back_btn, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	_back_btn.size = Vector2(241.0, 71.0)  # 피그마 btn_normal 241×78 (얼굴 71 + 두께 7)
	_back_btn.position = Vector2(vw - 241.0 - 52.0, 60.0 + _page_drop())
	if vh > vw:
		_back_btn.size.y = 84.0  # 손가락 자리 (title.gd의 BACK_BTN_V와 같은 값)
	UiKit.btn_normal(_back_btn, 30)
	_back_btn.pressed.connect(_on_back)
	add_child(_back_btn)
	if _tall():  # 세로 (2026-12-13): 왼쪽 위 [← 설정] — 카드 테가 오른쪽 버튼을 밟던 자리를 비운다
		_back_btn.text = tr("SET_TITLE")
		_back_btn.size = Vector2(_head_btn_w(tr("SET_TITLE"), 66.0), 84.0)
		_back_btn.position = Vector2(52.0, 60.0 + _page_drop())
		_back_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiKit.pad_label(_back_btn, 22.0 + 52.0 - 8.0)  # 그림 자리 (빈칸 대신 — 2026-12-17 언어 전수 점검)
		var ic := Control.new()
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(func() -> void:
			var d := 52.0
			var dy := 4.0 if _back_btn.is_pressed() else 0.0
			UiKit.draw_tex(ic, "art_back.png", Rect2(Vector2(22.0, (_back_btn.size.y - d) / 2.0 - 4.0 + dy),
					Vector2(d, d))))
		_back_btn.add_child(ic)
		# 쿠폰 입력 (2026-12-14) — 오른쪽 위, 뒤로 버튼과 같은 줄·같은 크기. 카드 안에 줄을 더하면 화면 밖으로 넘친다.
		_coupon_btn = Button.new()
		_coupon_btn.text = tr("SET_COUPON")
		UiKit.grow_hit(_coupon_btn, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
		_coupon_btn.size = Vector2(_head_btn_w(tr("SET_COUPON"), 68.0), _back_btn.size.y)
		_coupon_btn.position = Vector2(vw - 52.0 - _coupon_btn.size.x, _back_btn.position.y)
		_coupon_btn.focus_mode = Control.FOCUS_NONE
		UiKit.btn_normal(_coupon_btn, 30)
		UiKit.pad_label(_coupon_btn, 20.0 + 56.0 - 8.0)  # 선물 그림 자리
		_coupon_btn.pressed.connect(_open_coupon)
		add_child(_coupon_btn)
		var gi := Control.new()
		gi.set_anchors_preset(Control.PRESET_FULL_RECT)
		gi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gi.draw.connect(func() -> void:
			var d := 56.0
			var dy := 4.0 if _coupon_btn.is_pressed() else 0.0
			UiKit.draw_tex(gi, "gift.png", Rect2(Vector2(20.0, (_coupon_btn.size.y - d) / 2.0 - 4.0 + dy),
					Vector2(d, d))))
		_coupon_btn.add_child(gi)


## 세로 위 줄 [← 설정]·[쿠폰 입력] 버튼 폭: 보통 250, 긴 번역(Einstellungen·Code einlösen…)은 반 화면까지 넓힌다.
## 그래도 넘치면 TextFit 이 글자를 줄인다 (2026-12-17 언어 전수 점검, docs/art/ui_spacing.md 6절).
func _head_btn_w(label: String, icon_px: float) -> float:
	var need := icon_px + UiKit.text_width(label, 30, true) + 40.0
	return clampf(ceilf(need), 250.0, floorf((vw - 52.0 * 2.0 - 24.0) / 2.0))


## 세로 화면 판 (2026-12-13 개선안: 뒤로 왼쪽 위 · 줄 아이콘 · 진동 칸 버튼 · 작은 초기화 글자).
func _tall() -> bool:
	return vh > vw


# --- 기본 페이지 ---------------------------------------------------------------


var _version_lbl: Label  # 카드 맨 아래 게임 버전 (세로만)


## 설정 화면 맨 아래 글자: "v1.0.4" — project.godot `application/config/version` (스토어 버전 이름과 같다).
static func version_text() -> String:
	return "v" + str(ProjectSettings.get_setting("application/config/version", ""))


func _build_main_page() -> Control:
	var page := Control.new()
	var cw := minf(CARD_W, vw - 80.0)
	var inner := cw - CARD_PAD * 2.0
	page.size = Vector2(cw, 0.0)
	var label_keys := ["SET_LANGUAGE", "SET_VOL_MASTER", "SET_VOL_BGM", "SET_VOL_SFX", "SET_VOL_VOICE",
			"SET_VOICE_VOL", "SET_VOICE_LANG", "SET_VIBRATION", "SET_VOICE_CHAT", "SET_NOTIFY", _touch_label_key(), "SET_ACCOUNT"]
	if not Voice.enabled():  # 2026-12-18 냥이 목소리 끔 — 숨는 줄의 라벨이 라벨 칸 폭을 넓히지 않게
		for k in ["SET_VOL_VOICE", "SET_VOICE_VOL", "SET_VOICE_LANG"]:
			label_keys.erase(k)
	if not GameState.voice_feature():
		label_keys.erase("SET_VOICE_CHAT")
	_fit_label_column(inner, label_keys)
	var ctrl_w := inner - _ctrl_x
	_res_row = _build_dropdown(page, "SET_RESOLUTION", ctrl_w,
			func() -> void: _open_res_list())
	_res_label = _res_row.get_meta("value")
	_lang_row = _build_dropdown(page, "SET_LANGUAGE", ctrl_w,
			func() -> void: _open_lang_list())
	_lang_label = _lang_row.get_meta("value")
	var vol_nodes: Array = []
	for r: Array in VOL_ROWS:
		if r[1] == "voice":
			# 냥이 목소리 (2026-12-18): [켜기|끄기] 줄 → 목소리 음량 → 목소리 언어 (docs/systems/voice.md 2절)
			_cat_voice_row = _build_dropdown(page, "SET_VOL_VOICE", ctrl_w, func() -> void:
				_set_cat_voice(not GameState.voice_on))
			_cat_voice_label = _cat_voice_row.get_meta("value")
			if _tall():
				_build_cat_voice_segments(_cat_voice_row, ctrl_w)
			vol_nodes.append(_cat_voice_row)
			_voice_vol_row = _build_slider(page, "SET_VOICE_VOL", "voice", ctrl_w)
			vol_nodes.append(_voice_vol_row)
			_voice_lang_row = _build_dropdown(page, "SET_VOICE_LANG", ctrl_w, func() -> void: _open_voice_lang_list())
			_voice_lang_label = _voice_lang_row.get_meta("value")
			vol_nodes.append(_voice_lang_row)
			if not Voice.enabled():  # 2026-12-18 원더: 목소리 빌드 제외 — 세 줄을 숨기면 _layout_main 이 간격 없이 당긴다
				for n: Control in [_cat_voice_row, _voice_vol_row, _voice_lang_row]:
					n.visible = false
			continue
		vol_nodes.append(_build_slider(page, str(r[0]), str(r[1]), ctrl_w))
	var vib := _build_dropdown(page, "SET_VIBRATION", ctrl_w,
			func() -> void: _open_vib_list())
	_vib_label = vib.get_meta("value")
	if _tall():
		_build_vib_segments(vib, ctrl_w)
	# 음성 채팅 [켜기|끄기] (2026-12-14, 모바일 세로만 — 서바이벌 판, docs/systems/voice_chat.md)
	_voice_row = _build_dropdown(page, "SET_VOICE_CHAT", ctrl_w, func() -> void: pass)
	if _tall() and GameState.voice_feature():  # 2026-12-15 음성 대화 막음 — GameState.VOICE_FEATURE
		_build_voice_segments(_voice_row, ctrl_w)
	else:
		_voice_row.visible = false
	# 휴대폰 알림 [켜기|끄기] (2026-12-15, 모바일 세로 · 알림 플러그인이 든 앱만 — docs/systems/push.md)
	_notify_row = _build_dropdown(page, "SET_NOTIFY", ctrl_w, func() -> void: pass)
	if _tall() and Platform.notify_supported():
		_build_notify_segments(_notify_row, ctrl_w)
	else:
		_notify_row.visible = false
	_touch_row = _build_touch_row(page, ctrl_w)
	_touch_label = _touch_row.get_meta("value")
	_rules_row = _build_dropdown(page, "SET_RULES", ctrl_w, func() -> void: _open_rules_list())
	_rules_label = _rules_row.get_meta("value")
	# 적용 — 해상도·언어는 고르는 즉시가 아니라 여기서 반영한다.
	_apply_btn = Button.new()
	_apply_btn.text = tr("SET_APPLY")
	_apply_btn.position = Vector2(CARD_PAD + _ctrl_x, 0.0)
	_apply_btn.size = Vector2(ctrl_w, 56.0)
	UiKit.btn_primary(_apply_btn, 24)
	_apply_btn.pressed.connect(_on_apply)
	page.add_child(_apply_btn)
	_main_rows.append({"node": _apply_btn, "h": 82.0})
	# 컨트롤러 · 키보드 — 한 줄에 둘.
	var links := Control.new()
	links.position = Vector2(CARD_PAD, 0.0)
	links.size = Vector2(inner, 70.0)
	page.add_child(links)
	_links_row = links
	_main_rows.append({"node": links, "h": 100.0, "col2": true})
	var lw := (inner - 30.0) / 2.0
	for i in 2:
		var b := Button.new()
		b.text = tr("SET_CONTROLLER" if i == 0 else "SET_KEYBOARD")
		b.position = Vector2(i * (lw + 30.0), 0.0)
		b.size = Vector2(lw, 70.0)
		UiKit.btn_normal(b, 30)
		var to_page := PAGE_PAD if i == 0 else PAGE_KEYS
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_show_page(to_page))
		links.add_child(b)
		_links.append(b)
	_build_account_rows(page, inner, ctrl_w)
	# 점선 구분 + 게임 초기화 (타이틀 전용).
	var divider := Control.new()
	divider.position = Vector2(CARD_PAD, 0.0)
	divider.size = Vector2(inner, 2.0)
	divider.draw.connect(func() -> void:
		var x := 0.0
		while x < inner:
			divider.draw_line(Vector2(x, 1.0), Vector2(minf(x + 8.0, inner), 1.0),
					Color(UiKit.TEXT, 0.6), 2.0)
			x += 14.0)
	page.add_child(divider)
	_main_rows.append({"node": divider, "h": 42.0})
	_reset_btn = Button.new()
	_reset_btn.position = Vector2(CARD_PAD, 0.0)
	_reset_btn.size = Vector2(inner, 70.0)
	UiKit.btn_danger(_reset_btn, 30)
	_reset_btn.pressed.connect(_on_reset_pressed)
	UiKit.grow_hit(_reset_btn, 120.0, 28.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	page.add_child(_reset_btn)
	if _tall():  # 세로: 맨 아래 작은 빨간 글자 (지우기는 눈에 덜 띄게, 두 번 눌러 확정은 그대로)
		_reset_btn.flat = true
		_reset_btn.size.y = 56.0
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			_reset_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_reset_btn.add_theme_font_size_override("font_size", UiKit.fs(22))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			_reset_btn.add_theme_color_override(c, UiKit.RED_DEEP)
	_main_rows.append({"node": _reset_btn, "h": 64.0 if _tall() else 80.0, "studs": not _tall()})
	if _tall():  # 2026-12-21 원더 "설정화면 하단에 게임 버전 표시" — 카드 맨 아래 작은 회색 글자 (모바일 세로만)
		_version_lbl = Label.new()
		_version_lbl.text = version_text()
		_version_lbl.position = Vector2(CARD_PAD, 0.0)
		_version_lbl.size = Vector2(inner, 36.0)
		_version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_version_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_version_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiKit.label(_version_lbl, 18, UiKit.MUTED)
		page.add_child(_version_lbl)
		_main_rows.append({"node": _version_lbl, "h": 44.0})
	if _tall():
		_order_tall(page, inner, vol_nodes, vib, divider)
	_layout_main()
	return page


## 세로 (2026-12-13 2차 시안): 묶음 제목을 달고 소리 → 게임 → 계정 순서로 쌓는다. 줄 자체는 그대로다.
func _order_tall(page: Control, inner: float, vol_nodes: Array, vib: Control, divider: Control) -> void:
	var by := {}
	for r: Dictionary in _main_rows:
		by[r.node] = r
	var out: Array[Dictionary] = []
	var used := {}
	var take := func(n: Control) -> void:
		if n != null and by.has(n) and not used.has(n):
			out.append(by[n])
			used[n] = true
	var head := func(key: String) -> void:
		var h := Control.new()
		h.position = Vector2(CARD_PAD, 0.0)
		h.size = Vector2(inner, 56.0)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.draw.connect(func() -> void:
			UiKit.text(h, tr(key), Vector2(0.0, 38.0), 26, UiKit.BROWN, true, 0, inner)
			h.draw_line(Vector2(0.0, 52.0), Vector2(inner, 52.0), Color(UiKit.INK, 0.12), 2.0))
		page.add_child(h)
		out.append({"node": h, "h": 70.0})
	head.call("SET_SEC_SOUND")
	for n in vol_nodes:
		take.call(n)
	take.call(vib)
	take.call(_voice_row)
	head.call("SET_SEC_GAME")
	for n in [_lang_row, _apply_btn, _res_row, _touch_row, _rules_row, _notify_row, _links_row]:
		take.call(n)
	var acct_at := out.size()
	head.call("SET_SEC_ACCOUNT")
	_acct_head = out[acct_at].node
	var before := out.size()
	for r: Dictionary in _main_rows:
		if r.node != divider and r.node != _reset_btn and r.node != _version_lbl:
			take.call(r.node)
	if out.size() == before:  # 계정 줄이 없으면 제목도 뺀다
		var h: Control = out[acct_at].node
		h.queue_free()
		out.remove_at(acct_at)
		_acct_head = null
	take.call(divider)
	take.call(_reset_btn)
	take.call(_version_lbl)
	_main_rows = out


## 진동 [끔|약|중|강] 네 칸 (세로) — 목록 대신 한 번에 누른다. 값 버튼은 숨겨 두고 글자만 계속 맞춘다.
var _vib_segs: Array[Button] = []


func _build_vib_segments(row: Control, ctrl_w: float) -> void:
	(row.get_meta("value") as Button).visible = false
	var gap := 8.0
	# 세로: 칸 넷이 좁아 긴 번역(Schwach·Moyenne·Средняя…)이 잘렸다 — 이 줄만 라벨 바로 뒤에서 시작해
	# 라벨 칸의 남는 폭을 칸에 준다 (2026-12-17 언어 전수 점검, docs/art/ui_spacing.md 6절)
	var x0 := _ctrl_x
	if _tall():
		var lab := UiKit.text_width(ICON_PAD + tr("SET_VIBRATION"), LABEL_FS_TALL) + 6.0 + 28.0
		x0 = clampf(lab, LABEL_W, _ctrl_x)
	var keys := ["SET_VIBRATION_OFF", "SET_VIB_LOW", "SET_VIB_MID", "SET_VIB_HIGH"]
	var total := ctrl_w + _ctrl_x - x0 - gap * VIBRATION_MAX
	# 칸 폭은 글자 길이에 맞춰 나눈다 (Aus · Schwach 처럼 길이가 크게 다른 언어) — 짧은 칸도 이 폭 아래로는 줄이지 않는다
	var tws: Array[float] = []
	var sum := 0.0
	for k: String in keys:
		var tw := maxf(UiKit.text_width(tr(k), 26), total / 4.0 * 0.6)
		tws.append(tw)
		sum += tw
	var x := x0
	for i in VIBRATION_MAX + 1:
		var w := total * tws[i] / sum
		var b := Button.new()
		b.text = tr(keys[i])
		b.position = Vector2(x, 0.0)
		x += w + gap
		b.size = Vector2(w, 66.0)
		b.focus_mode = Control.FOCUS_NONE
		UiKit.grow_hit(b, 120.0, 18.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
		var lv := i
		b.pressed.connect(func() -> void:
			GameState.vibration = lv
			GameState.save_game()
			GameState.rumble(0.6, 0.6, 0.25)
			Sfx.play("click")
			_refresh())
		row.add_child(b)
		_vib_segs.append(b)


## 음성 채팅 [켜기|끄기] 두 칸 (세로) — 진동 칸과 같은 모양.
var _voice_row: Control
var _voice_segs: Array[Button] = []


func _build_voice_segments(row: Control, ctrl_w: float) -> void:
	(row.get_meta("value") as Button).visible = false
	var gap := 8.0
	var w := (ctrl_w - gap) / 2.0
	for i in 2:
		var b := Button.new()
		b.text = tr("SET_VOICE_ON" if i == 0 else "SET_VOICE_OFF")
		b.position = Vector2(_ctrl_x + i * (w + gap), 0.0)
		b.size = Vector2(w, 66.0)
		b.focus_mode = Control.FOCUS_NONE
		var on := i == 0
		b.pressed.connect(func() -> void:
			GameState.voice_chat = on
			GameState.save_game()
			Sfx.play("click")
			_refresh())
		row.add_child(b)
		_voice_segs.append(b)


## 휴대폰 알림 [켜기|끄기] 두 칸 — 음성 채팅 칸과 같은 모양. 끄면 행동력 예약을 지우고 서버에도 '끔'을 올린다.
var _notify_row: Control
var _notify_segs: Array[Button] = []


func _build_notify_segments(row: Control, ctrl_w: float) -> void:
	(row.get_meta("value") as Button).visible = false
	var gap := 8.0
	var w := (ctrl_w - gap) / 2.0
	for i in 2:
		var b := Button.new()
		b.text = tr("SET_VOICE_ON" if i == 0 else "SET_VOICE_OFF")
		b.position = Vector2(_ctrl_x + i * (w + gap), 0.0)
		b.size = Vector2(w, 66.0)
		b.focus_mode = Control.FOCUS_NONE
		var on := i == 0
		b.pressed.connect(func() -> void:
			Platform.notify_set_enabled(on)
			Sfx.play("click")
			_refresh())
		row.add_child(b)
		_notify_segs.append(b)


## 냥이 목소리 [켜기|끄기] · 목소리 언어 (2026-12-18 원더 "설정에 보이스 언어 선택, 보이스 켜기끄기도 넣어줘").
## 끄면 목소리 음량 · 언어 줄을 흐리게 하고 만지지 못하게 한다(값은 그대로 남는다).
const VOICE_LANG_CODES := ["", "ko", "en", "ja", "zh"]  # "" = 자동 (화면 언어를 따라감)
const VOICE_LANG_NAMES := {"ko": "한국어", "en": "English", "ja": "日本語", "zh": "中文"}
var _cat_voice_row: Control
var _cat_voice_label: Button
var _cat_voice_segs: Array[Button] = []
var _voice_vol_row: Control
var _voice_lang_row: Control
var _voice_lang_label: Button


func _build_cat_voice_segments(row: Control, ctrl_w: float) -> void:
	(row.get_meta("value") as Button).visible = false
	var gap := 8.0
	var w := (ctrl_w - gap) / 2.0
	for i in 2:
		var b := Button.new()
		b.text = tr("SET_VOICE_ON" if i == 0 else "SET_VOICE_OFF")
		b.position = Vector2(_ctrl_x + i * (w + gap), 0.0)
		b.size = Vector2(w, 66.0)
		b.focus_mode = Control.FOCUS_NONE
		var on := i == 0
		b.pressed.connect(func() -> void: _set_cat_voice(on))
		row.add_child(b)
		_cat_voice_segs.append(b)


func _set_cat_voice(on: bool) -> void:
	GameState.voice_on = on
	GameState.save_game()
	if not on:
		Voice.stop()
	Sfx.play("click")
	_refresh()


## 목소리 언어 이름 — 자동이면 "자동 · 지금 나오는 언어".
func voice_lang_name(code: String) -> String:
	if code == "":
		return "%s · %s" % [tr("SET_VOICE_LANG_AUTO"), VOICE_LANG_NAMES[Voice.auto_lang()]]
	return VOICE_LANG_NAMES.get(code, code)


func _open_voice_lang_list() -> void:
	if not GameState.voice_on:
		return
	var names: Array = []
	for c: String in VOICE_LANG_CODES:
		names.append(voice_lang_name(c))
	_open_list(_voice_lang_label, names, maxi(0, VOICE_LANG_CODES.find(GameState.voice_lang)), func(i: int) -> void:
		set_voice_lang(VOICE_LANG_CODES[i]))


## 목소리 언어를 바꾸고 그 언어로 지금 냥이가 한 마디 한다(들어 보게).
func set_voice_lang(code: String) -> void:
	GameState.voice_lang = code
	GameState.save_game()
	_refresh()
	Voice.stop()
	Voice.say(GameState.selected_cat, "hello")


func _style_cat_voice() -> void:
	for i in _cat_voice_segs.size():
		UiKit.btn_tab(_cat_voice_segs[i], (i == 0) == GameState.voice_on, UiKit.YELLOW, 26, 14, false)
	if _cat_voice_label != null:
		_cat_voice_label.text = tr("SET_VOICE_ON" if GameState.voice_on else "SET_VOICE_OFF")
	if _voice_lang_label != null:
		_voice_lang_label.text = voice_lang_name(GameState.voice_lang)
	for row: Control in [_voice_vol_row, _voice_lang_row]:
		if row == null:
			continue
		row.modulate.a = 1.0 if GameState.voice_on else 0.4
	if _sliders.has("voice"):
		(_sliders["voice"] as HSlider).editable = GameState.voice_on
	if _voice_lang_label != null:
		_voice_lang_label.disabled = not GameState.voice_on


func _style_vib_segments() -> void:
	_style_cat_voice()
	for i in _notify_segs.size():
		UiKit.btn_tab(_notify_segs[i], (i == 0) == GameState.push_on, UiKit.YELLOW, 26, 14, false)
	for i in _voice_segs.size():
		UiKit.btn_tab(_voice_segs[i], (i == 0) == GameState.voice_chat, UiKit.YELLOW, 26, 14, false)
	for i in _vib_segs.size():
		UiKit.btn_tab(_vib_segs[i], i == GameState.vibration, UiKit.YELLOW, 26, 14, false)


## 보이는 줄만 위에서부터 쌓고, 카드 높이를 그만큼으로 잡아 화면 가운데에 세운다.
func _layout_main() -> void:
	var page := _pages[PAGE_MAIN] if not _pages.is_empty() else null
	var y := CARD_PAD
	# 블록 스킨: 버튼 윗변 돌기가 윗줄 글자·점선에 박히지 않게 버튼 줄 앞에 틈을 더 둔다 (2026-12-04)
	var stud_gap := 16.0 if UiKit.jelly_on() and UiKit.skin_opt("studs") else 0.0
	# 플레이 PC 가로: 한 열이면 화면 아래로 넘쳐서 두 열로 편다 — 왼쪽 = 언어·음량·규칙,
	# 오른쪽 = 컨트롤러·키보드·계정·초기화 (docs/systems/play_pc.md)
	var two := ScreenFit.landscape and vw > vh
	var col_x := 0.0
	var y_max := 0.0
	for r: Dictionary in _main_rows:
		var node: Control = r.node
		if two and r.get("col2", false) and col_x == 0.0:
			y_max = y
			col_x = CARD_W
			y = CARD_PAD
		if two:
			node.position.x = fmod(node.position.x, CARD_W) + col_x
		if not node.visible:
			continue
		if r.get("studs", false):
			y += stud_gap
		node.position.y = y
		y += float(r.h)
	_main_card_h = maxf(y, y_max) + CARD_PAD - 20.0
	var cw := minf(CARD_W, vw - 80.0)
	if two:
		cw = CARD_W * 2.0
	var top := maxf(PAGE_TOP + _page_drop(), (vh - _main_card_h) / 2.0)
	if _tall() and _back_btn != null and _on_title:  # 왼쪽 위 뒤로 버튼 아래에서 시작 (카드 테 + 틈)
		top = maxf(top, _back_btn.position.y + _back_btn.size.y + UiKit.card_rim()[1] + 28.0)
	_card_rect = Rect2((vw - cw) / 2.0, top, cw, _main_card_h)
	if page != null:
		page.position = _card_rect.position
	queue_redraw()


const PAGE_TOP := 186.0


## 라벨 + 회색 알약 버튼(값 ▼) 한 줄 — 누르면 다음 값으로.
func _build_dropdown(page: Control, label_key: String, ctrl_w: float,
		on_next: Callable, track := true) -> Control:
	var row := Control.new()
	row.position = Vector2(CARD_PAD, 0.0)
	row.size = Vector2(page.size.x - CARD_PAD * 2.0, 66.0)
	page.add_child(row)
	if track:  # 타이틀 설정 페이지의 줄 (_layout_main 이 쌓는다) — 일시정지 카드는 따로
		_main_rows.append({"node": row, "h": ROW_H})
	row.add_child(_row_label(label_key))
	var value := Button.new()
	value.position = Vector2(_ctrl_x, 0.0)
	value.size = Vector2(ctrl_w, 66.0)
	UiKit.grow_hit(value, 120.0, 18.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	value.alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.clip_text = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ededed")
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 20.0
	sb.content_margin_right = 60.0
	for st in ["normal", "hover", "pressed"]:
		value.add_theme_stylebox_override(st, sb)
	value.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	value.add_theme_font_size_override("font_size", UiKit.fs(36))
	value.add_theme_font_override("font", UiKit.font_bold())
	value.add_theme_color_override("font_color", UiKit.TEXT)
	value.add_theme_color_override("font_hover_color", UiKit.TEXT)
	value.add_theme_color_override("font_pressed_color", UiKit.TEXT)
	var arrow := Control.new()
	arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.draw.connect(func() -> void:
		var c := Vector2(ctrl_w - 30.0, 33.0)
		arrow.draw_colored_polygon(PackedVector2Array([c + Vector2(-9.0, -5.0),
				c + Vector2(9.0, -5.0), c + Vector2(0.0, 7.0)]), UiKit.TEXT))
	value.add_child(arrow)
	value.pressed.connect(on_next)
	row.add_child(value)
	row.set_meta("value", value)
	return row


## 라벨 + 초록 슬라이더 한 줄.
func _build_slider(page: Control, label_key: String, kind: String,
		ctrl_w: float, track := true) -> Control:
	var row := Control.new()
	row.position = Vector2(CARD_PAD, 0.0)
	row.size = Vector2(page.size.x - CARD_PAD * 2.0, 66.0)
	page.add_child(row)
	if track:
		_main_rows.append({"node": row, "h": ROW_H})
	row.add_child(_row_label(label_key))
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.position = Vector2(_ctrl_x, 11.0)
	s.size = Vector2(ctrl_w, 44.0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("ededed")
	bg.set_corner_radius_all(13)
	bg.content_margin_top = 13.0  # 피그마 트랙 두께 26
	bg.content_margin_bottom = 13.0
	s.add_theme_stylebox_override("slider", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.GREEN
	fill.set_corner_radius_all(13)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob_texture()
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", knob)
	s.add_theme_icon_override("grabber_disabled", knob)
	s.value_changed.connect(func(v: float) -> void:
		Sfx.set_volume(kind, v, false))
	s.drag_ended.connect(func(changed: bool) -> void:
		if changed:
			GameState.save_game()
			Sfx.play("click"))
	row.add_child(s)
	if track:
		_sliders[kind] = s
	else:
		_pause_sliders[kind] = s
	return row


## 슬라이더 손잡이 — 흰 원 + 잉크 테두리 + ‖ 표시 (피그마).
static var _knob: Texture2D


static func _knob_texture() -> Texture2D:
	if _knob != null:
		return _knob
	var d := 44
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d / 2.0, d / 2.0)
	for y in d:
		for x in d:
			var p := Vector2(x + 0.5, y + 0.5)
			var dist := p.distance_to(c)
			var col := Color(0, 0, 0, 0)
			if dist <= d / 2.0 - 0.5:
				col = Color("2c1b17") if dist > d / 2.0 - 3.5 else Color.WHITE
				# 가운데 세로 두 줄.
				if absf(p.y - c.y) < 6.0 and (absf(p.x - c.x - 3.5) < 1.2
						or absf(p.x - c.x + 3.5) < 1.2):
					col = Color("2c1b17")
			img.set_pixel(x, y, col)
	_knob = ImageTexture.create_from_image(img)
	return _knob


func _row_label(label_key: String) -> Label:
	var l := Label.new()
	l.text = tr(label_key)
	l.size = Vector2(_label_w, 66.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	UiKit.label(l, 40, UiKit.TEXT)  # 피그마 설정 라벨 40
	if not _tall():
		return l
	var icon: String = ROW_ICONS.get(label_key, "")
	var has_icon := icon != "" and UiKit.tex(icon) != null
	if has_icon:  # 세로: 줄 앞 그림 아이콘 (2026-12-13)
		l.text = ICON_PAD + l.text
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(-6.0, 9.0)
		ic.size = Vector2(48.0, 48.0)
		ic.draw.connect(func() -> void: UiKit.draw_tex(ic, icon, Rect2(Vector2.ZERO, ic.size)))
		l.add_child(ic)
	UiKit.label(l, _label_fs(l.text), UiKit.TEXT)
	return l


## 세로 라벨 글자 크기 — 라벨 칸에 다 들어가는 가장 큰 크기 (LABEL_FS_TALL ~ LABEL_MIN_FS).
func _label_fs(text: String) -> int:
	var size := LABEL_FS_TALL
	while size > LABEL_MIN_FS and UiKit.text_width(text, size) > _label_w:
		size -= 1
	return size


## 세로 라벨 칸 폭을 지금 언어의 가장 긴 라벨에 맞춘다 (가로는 예전 값 그대로).
func _fit_label_column(inner: float, keys: Array) -> void:
	_label_w = LABEL_W
	if _tall():
		var widest := 0.0
		for k: String in keys:
			var t := tr(k)
			if ROW_ICONS.has(k):
				t = ICON_PAD + t
			widest = maxf(widest, UiKit.text_width(t, LABEL_FS_TALL))
		_label_w = clampf(ceilf(widest) + 6.0, LABEL_W, floorf(inner * LABEL_MAX_K))
	_ctrl_x = _label_w + CTRL_GAP


const ROW_ICONS := {"SET_VOL_MASTER": "art_sound.png", "SET_VOL_BGM": "art_music.png",
		"SET_VOL_SFX": "art_sound.png", "SET_VOL_VOICE": "art_mic.png", "SET_VOICE_VOL": "art_sound.png",
		"SET_VOICE_LANG": "art_mic.png", "SET_VIBRATION": "art_vibe.png", "SET_VOICE_CHAT": "art_mic.png"}


# --- 컨트롤러 · 키보드 페이지 ---------------------------------------------------------


func _bind_card_rect() -> Rect2:
	var cw := minf(BIND_CARD_W, vw - 80.0)
	var top := PAGE_TOP + _page_drop()
	return Rect2((vw - cw) / 2.0, top, cw, vh - top - 44.0 - _safe.y)


func _build_pad_page() -> Control:
	var page := Control.new()
	var card := _bind_card_rect()
	page.position = card.position
	page.size = card.size
	_build_bind_rows(page, KeyBinds.PAD, "pad")
	return page


func _build_keys_page() -> Control:
	var page := Control.new()
	var card := _bind_card_rect()
	page.position = card.position
	page.size = card.size
	_build_bind_rows(page, KeyBinds.SINGLE, "single")
	return page


## 액션 줄들(칩 + 라벨)을 스크롤 안에 쌓고, 카드 아래에 "기본값으로 재설정".
func _build_bind_rows(page: Control, rows: Array, group: String) -> void:
	var top := 190.0
	var reset_h := 70.0
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(CARD_PAD, top)
	scroll.size = Vector2(page.size.x - CARD_PAD * 2.0,
			page.size.y - top - reset_h - CARD_PAD - 20.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := Control.new()
	list.custom_minimum_size = Vector2(scroll.size.x - 20.0, rows.size() * BIND_ROW)
	scroll.add_child(list)
	var y := 0.0
	for row: Dictionary in rows:
		_build_bind_row(list, y, str(row.label), group, row, rows)
		y += BIND_ROW
	var reset := Button.new()
	reset.text = tr("SET_RESET_BINDS")
	reset.position = Vector2(CARD_PAD, page.size.y - CARD_PAD - reset_h)
	reset.size = Vector2(page.size.x - CARD_PAD * 2.0, reset_h)
	UiKit.btn_normal(reset, 30)
	if group == "pad":
		reset.pressed.connect(_reset_pad_binds)
	else:
		reset.pressed.connect(func() -> void: _reset_key_binds(rows))
	page.add_child(reset)


## 칩(왼쪽) + 라벨(오른쪽) 한 줄. 칩을 누르면 입력 대기 상태로 들어간다.
func _build_bind_row(parent: Control, y: float, label_key: String, group: String,
		row: Dictionary, siblings: Array) -> void:
	var chip := Button.new()
	chip.position = Vector2(0.0, y)
	chip.size = Vector2(CHIP_W, CHIP_H)
	parent.add_child(chip)
	var l := Label.new()
	l.text = tr(label_key)
	l.position = Vector2(CHIP_W + 30.0, y)
	l.size = Vector2(parent.custom_minimum_size.x - CHIP_W - 30.0, CHIP_H)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	UiKit.label(l, 40, UiKit.TEXT)  # 피그마 40
	parent.add_child(l)
	if bool(row.get("fixed", false)):
		# 이동은 고정 — 피그마처럼 보통 칩으로 보이되 눌리지 않는다.
		chip.text = "LS / D-PAD"
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.focus_mode = Control.FOCUS_NONE
		UiKit.btn_normal(chip, 30)
		return
	UiKit.btn_normal(chip, 30)
	chip.pressed.connect(func() -> void: _begin_capture(chip))
	_chips[chip] = {"kind": "pad" if group == "pad" else "key", "row": row,
			"group": siblings}


# --- 일시정지 (피그마 "일시정지") ----------------------------------------------------------


func _build_pause() -> void:
	_pause = Control.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	add_child(_pause)
	_pause_title = Label.new()
	_pause_title.text = tr("SET_PAUSE_TITLE")
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_pause_title, 60 if vh > vw else 44, UiKit.WHITE, true)
	_pause.add_child(_pause_title)
	_pause_quit = Button.new()
	_pause_quit.text = tr("BATTLE_TO_LOBBY" if vh > vw else "SET_TO_TITLE")  # 모바일: 로비로 (2026-12-25 2차)
	UiKit.btn_card(_pause_quit, UiKit.GRAY_DEEP, 34 if vh > vw else 26)
	_pause_quit.pressed.connect(func() -> void:
		Sfx.play("click")
		quit_requested.emit())
	_pause.add_child(_pause_quit)
	_pause_resume = Button.new()
	_pause_resume.text = tr("SET_RESUME")
	UiKit.btn_primary(_pause_resume, 34 if vh > vw else 26)
	_pause_resume.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	_pause.add_child(_pause_resume)
	_pause_touch = Button.new()
	_pause_touch.clip_text = true
	UiKit.btn_card(_pause_touch, UiKit.GRAY_DEEP, 30)
	_pause_touch.pressed.connect(_open_touch_list)
	_pause.add_child(_pause_touch)
	_build_pause_card()
	_layout_pause()


## 세로 일시정지 카드 — 타이틀 설정과 같은 줄(라벨 + 회색 값 칸 / 초록 슬라이더)과 같은 버튼 키트.
func _build_pause_card() -> void:
	_pause_card = Panel.new()
	_pause_card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 24))
	_pause.add_child(_pause_card)
	var cw := minf(CARD_W, vw - 80.0)
	_pause_card.size = Vector2(cw, 0.0)
	var inner := cw - CARD_PAD * 2.0
	var label_keys := ["SET_VOL_BGM", "SET_VOL_SFX", "SET_VOL_VOICE", "SET_VIBRATION", _touch_label_key()]
	if not Voice.enabled():
		label_keys.erase("SET_VOL_VOICE")
	_fit_label_column(inner, label_keys)
	var ctrl_w := inner - _ctrl_x
	var y := CARD_PAD
	var t := Label.new()
	t.text = tr("SET_PAUSE_TITLE")
	t.position = Vector2(0.0, y)
	t.size = Vector2(cw, 70.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(t, 52, UiKit.BROWN, true)
	_pause_card.add_child(t)
	y += 100.0
	var rows: Array[Control] = []
	rows.append(_build_slider(_pause_card, "SET_VOL_BGM", "bgm", ctrl_w, false))
	rows.append(_build_slider(_pause_card, "SET_VOL_SFX", "sfx", ctrl_w, false))
	var voice_row := _build_slider(_pause_card, "SET_VOL_VOICE", "voice", ctrl_w, false)
	if Voice.enabled():
		rows.append(voice_row)
	else:  # 2026-12-18 냥이 목소리 끔 — 줄을 숨기고 자리를 남기지 않는다
		voice_row.visible = false
	var vib := _build_dropdown(_pause_card, "SET_VIBRATION", ctrl_w,
			func() -> void: _open_vib_list(_p_vib), false)
	_p_vib = vib.get_meta("value")
	rows.append(vib)
	var touch := _build_touch_row(_pause_card, ctrl_w, false)
	_p_touch = touch.get_meta("value")
	if preload("res://platform/crazy_games.gd").desktop():
		touch.visible = false  # CrazyGames PC 는 터치 버튼이 없다 — 줄을 숨기고 자리를 남기지 않는다
	else:
		rows.append(touch)
	var rules := _build_dropdown(_pause_card, "SET_RULES", ctrl_w,
			func() -> void: _open_rules_list(_p_rules), false)
	_p_rules = rules.get_meta("value")
	# 규칙 줄은 2026-12-09 원더 지시로 뺐다 — 모바일 규칙은 냥이 조준(RULES_AIM) 하나로 고정.
	# (값을 갱신하는 코드가 있어 노드는 만들되 숨긴다)
	rules.visible = false
	for r: Control in rows:
		r.position.y = y
		y += ROW_H
	_p_note = Label.new()
	_p_note.visible = false
	_pause_card.add_child(_p_note)
	var studs := 22.0 if UiKit.jelly_on() and UiKit.skin_opt("studs") else 0.0
	y += studs
	# 2026-12-19 UI/UX 2차 2단계(원더 "긍정/부정 버튼 위치 일관성"): 맨 아래 한 줄 [포기하기 | 계속하기] —
	# 왼쪽 부정(흰) · 오른쪽 긍정(초록) 같은 폭(2026-12-25), 그 위에 저장하고 나가기(흰, 이어하기 되는 판만),
	# 카드 오른쪽 위 ✕ = 계속하기. 자리는 _layout_pause() 가 판 종류(can_suspend)에 맞춰 정한다.
	_p_btn_y = y
	_p_close = Button.new()
	# ✕ 는 팝업과 같은 자리·크기(UiKit.CLOSE_PX, 오른쪽 30 · 위 CLOSE_TOP 18) + 누르는 칸 사방 CLOSE_PAD (2026-12-25 UI/UX)
	var cx := UiKit.CLOSE_PX
	var hp := UiKit.CLOSE_PAD
	_p_close.size = Vector2(cx, cx + 5.0) + Vector2(hp, hp) * 2.0
	_p_close.position = Vector2(cw - cx - 30.0, UiKit.CLOSE_TOP) - Vector2(hp, hp)
	for st in ["normal", "hover", "pressed", "focus"]:
		_p_close.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_p_close.draw.connect(func() -> void: UiKit.draw_tex(_p_close, "ic_close_btn.svg",
			Rect2(hp, hp + (5.0 if _p_close.is_pressed() else 0.0), cx, cx)))
	_p_close.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	_pause_card.add_child(_p_close)
	_p_exit = Button.new()
	_p_exit.text = tr("SET_EXIT_LOBBY" if vh > vw else "SET_EXIT_SAVE")  # 모바일: 로비로 나가기
	_p_exit.size = Vector2(inner, 110.0)
	UiKit.btn_card(_p_exit, UiKit.GRAY_DEEP, P_BTN_FS)
	_p_exit.pressed.connect(func() -> void:
		Sfx.play("click")
		suspend_requested.emit())
	_pause_card.add_child(_p_exit)
	_p_give_up = Button.new()
	_p_give_up.text = tr("SET_GIVE_UP")
	UiKit.btn_card(_p_give_up, UiKit.GRAY_DEEP, P_BTN_FS)
	_p_give_up.pressed.connect(_ask_give_up)
	_pause_card.add_child(_p_give_up)
	_p_continue = Button.new()
	_p_continue.text = tr("SET_CONTINUE")
	UiKit.btn_primary(_p_continue, P_BTN_FS)
	_p_continue.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	_pause_card.add_child(_p_continue)
	_place_pause_buttons()


## 일시정지 카드 아래 버튼 셋의 글자 — 한 크기 (12-25 UI/UX 4차 63: 34·38·42 로 화면 41~50 px 였다 → 화면 42 px)
const P_BTN_FS := 35


## 일시정지 카드 아래 버튼 자리 — 저장하고 나가기(있을 때) 한 줄 → [포기하기 | 계속하기] 한 줄.
func _place_pause_buttons() -> void:
	var cw := _pause_card.size.x
	var inner := cw - CARD_PAD * 2.0
	var studs := 22.0 if UiKit.jelly_on() and UiKit.skin_opt("studs") else 0.0
	var y := _p_btn_y
	_p_exit.visible = can_suspend
	if can_suspend:
		_p_exit.position = Vector2(CARD_PAD, y)
		_p_exit.size = Vector2(inner, 110.0)
		y += 110.0 + 26.0 + studs
	var gap := 24.0
	var nw := roundf((inner - gap) * UiKit.PAIR_NO_K)
	_p_give_up.position = Vector2(CARD_PAD, y)
	_p_give_up.size = Vector2(nw, 150.0)
	_p_continue.position = Vector2(CARD_PAD + nw + gap, y)
	_p_continue.size = Vector2(inner - nw - gap, 150.0)
	y += 150.0 + CARD_PAD
	_p_card_h = y
	_pause_card.size.y = y


## 포기하기는 판을 끝낸다 — 한 번 묻는다.
var give_up_body := "SET_GIVE_UP_ASK_BODY"  # 정산이 없는 판(싱글 무한모드)은 다른 안내 문구
func _ask_give_up() -> void:
	Sfx.play("click")
	_close_list()
	# 빨간 버튼은 계정 초기화·삭제에만 (2026-12-19 UI/UX 2차 2단계)
	_ask(tr("SET_GIVE_UP_ASK_TITLE"), tr(give_up_body), tr("SET_GIVE_UP"), false,
			func() -> void: give_up_requested.emit())


## 일시정지 줄 — 세로 화면은 엄지로 누르기 좋게 버튼을 키운다.
func _layout_pause() -> void:
	# 세로(모바일): 설정 카드 한 장. 가로(PC)는 예전 두 버튼 그대로.
	var portrait := vh > vw
	_pause_title.visible = not portrait
	_pause_quit.visible = not portrait
	_pause_resume.visible = not portrait
	_pause_card.visible = portrait
	if portrait:
		_place_pause_buttons()
		var cw := _pause_card.size.x
		var sc := minf(1.0, (vh - _safe.x - _safe.y - 80.0) / maxf(_p_card_h, 1.0))
		_pause_card.pivot_offset = Vector2(cw, _p_card_h) / 2.0
		_pause_card.scale = Vector2.ONE * sc
		_pause_card.position = Vector2((vw - cw) / 2.0,
				_safe.x + (vh - _safe.x - _safe.y - _p_card_h) / 2.0)
	var b := Vector2(380.0, 104.0) if vh > vw else Vector2(250.0, 68.0)
	var th := 80.0 if vh > vw else 60.0
	# 세로: 제목과 버튼 돌기 사이를 띄운다 (2026-12-05 — 돌기가 제목 글자에 닿았다)
	_pause_title.position = Vector2(0.0, vh / 2.0 - (70.0 if vh > vw else 30.0) - th)
	_pause_title.size = Vector2(vw, th)
	_pause_quit.size = b
	_pause_quit.position = Vector2(vw / 2.0 - b.x - 10.0, vh / 2.0 - 10.0)
	_pause_resume.size = b
	_pause_resume.position = Vector2(vw / 2.0 + 10.0, vh / 2.0 - 10.0)
	_pause_touch.visible = false  # 세로는 카드 줄이 맡는다 (가로에는 원래 없다)
	_pause_touch.size = Vector2(b.x * 2.0 + 20.0, 92.0)
	# 블록 스킨: 아래 버튼 돌기가 윗줄 버튼 아래 두께에 박히지 않게 틈을 더 둔다 (2026-12-04)
	var gap := 14.0 + (22.0 if UiKit.jelly_on() and UiKit.skin_opt("studs") else 0.0)
	if vh > vw:
		gap += 18.0  # 2026-12-05: 여유 있게
	_pause_touch.position = Vector2(vw / 2.0 - b.x - 10.0, vh / 2.0 + b.y + gap)


## 판 도중 화면 크기가 바뀌었다 — 인게임에서는 일시정지 줄만 쓴다.
func relayout() -> void:
	var vp := ScreenFit.ui_size(self)
	vw = vp.x
	vh = vp.y
	size = vp
	_layout_pause()
	queue_redraw()


# --- 페이지 전환 ---------------------------------------------------------------


func _show_page(page: int) -> void:
	_cancel_capture()
	_page = page
	for i in _pages.size():
		_pages[i].visible = _on_title and i == page
	_pause.visible = not _on_title
	_back_btn.visible = _on_title
	_msg.text = ""
	if page == PAGE_MAIN:
		_layout_main()
	else:
		_card_rect = _bind_card_rect()
	queue_redraw()
	_refresh()


func _on_back() -> void:
	Sfx.play("click")
	if _page == PAGE_MAIN:
		close()
	else:
		_show_page(PAGE_MAIN)


# --- 값 조작 -------------------------------------------------------------------


## 창 해상도를 고를 수 있는 환경인가 (= 해상도 줄을 띄울 것인가).
func _desktop() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile") and vw >= vh 			and not ScreenFit.landscape


func _res_options() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var scr := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	for r: Vector2i in RESOLUTIONS:
		if r.x <= scr.x and r.y <= scr.y:
			out.append(r)
	if out.is_empty():
		out.append(RESOLUTIONS[0])
	return out


# --- 드롭다운 목록 ---------------------------------------------------------------
## 값 칸을 누르면 그 아래로 목록이 펼쳐지고, 한 줄을 눌러 고른다(바깥 · ESC = 닫기).
## 해상도·언어는 고르는 즉시가 아니라 "적용"에서 반영한다 — 진동은 바로 들어간다.

const LIST_ROW_H := 100.0  # 2026-12-25 62 → 100: 펼친 목록 한 줄이 화면 120 px (UI/UX 점검)
const LIST_MAX_ROWS := 7

var _list: Control  # 펼친 목록 (바깥 누름 받이 + 판) — 닫히면 null


func _open_lang_list() -> void:
	var names: Array = []
	for code in I18n.codes():
		names.append(I18n.native_name(code))
	_open_list(_lang_label, names, _lang_idx, func(i: int) -> void:
		_lang_idx = i
		_refresh())


func _open_res_list() -> void:
	var names: Array = []
	for r in _res_opts:
		names.append("%d X %d" % [r.x, r.y])
	_open_list(_res_label, names, _res_idx, func(i: int) -> void:
		_res_idx = i
		_refresh())


func _open_vib_list(anchor: Button = null) -> void:
	var names: Array = [tr("SET_VIBRATION_OFF")]
	for i in range(1, VIBRATION_MAX + 1):
		names.append(str(i))
	_open_list(anchor if anchor != null else _vib_label, names, GameState.vibration, func(i: int) -> void:
		GameState.vibration = i
		GameState.save_game()
		GameState.rumble(0.6, 0.6, 0.25)
		_refresh())


const TOUCH_KEYS := ["BUTTONS", "GESTURE", "PAD", "COLUMN", "HALVES"]  # GameState.TOUCH_* 순서
const SCHEME_ROW := 132.0


func _touch_name(i: int) -> String:
	return tr("SET_TOUCH_" + str(TOUCH_KEYS[i]))


## 조작 줄 — 2026-12-08부터 조작 방식 고르기 대신 기본 버튼 배치 편집 (GameState.TOUCH_PICKER).
func _touch_key() -> String:
	return "SET_TOUCH_MODE" if GameState.TOUCH_PICKER else "SET_TOUCH_LAYOUT"


## 라벨 칸 폭을 잴 때 넣을 키 — 편집 버튼 줄은 라벨이 없어 넣지 않는다 ("" 는 폭 0).
func _touch_label_key() -> String:
	return _touch_key() if GameState.TOUCH_PICKER else ""


func _touch_value() -> String:
	if GameState.TOUCH_PICKER:
		return _touch_name(GameState.touch_scheme)
	return tr("SET_TOUCH_EDIT")


## 조작 줄 만들기 — 고르기가 켜져 있으면 예전 목록 줄, 아니면(지금) 배치 방식이 하나뿐이라
## 목록(▼) 대신 줄 폭 전체를 쓰는 `버튼 위치·크기 수정` 버튼 하나 (2026-12-17 원더).
## 값 버튼은 meta "value" 에 둬서 _refresh 가 글자를 맞추는 길은 그대로 쓴다.
func _build_touch_row(page: Control, ctrl_w: float, track := true) -> Control:
	if GameState.TOUCH_PICKER:
		return _build_dropdown(page, _touch_key(), ctrl_w, func() -> void: _on_touch_row(), track)
	var row := Control.new()
	row.position = Vector2(CARD_PAD, 0.0)
	row.size = Vector2(page.size.x - CARD_PAD * 2.0, 66.0)
	page.add_child(row)
	if track:
		_main_rows.append({"node": row, "h": ROW_H})
	var b := Button.new()
	b.text = tr("SET_TOUCH_EDIT")
	b.position = Vector2.ZERO
	b.size = row.size
	UiKit.grow_hit(b, 120.0, 18.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	b.clip_text = true
	UiKit.btn_normal(b, 30)
	b.pressed.connect(func() -> void: _on_touch_row())
	row.add_child(b)
	row.set_meta("value", b)
	return row


func _on_touch_row() -> void:
	if GameState.TOUCH_PICKER:
		_open_touch_list()
	else:
		_open_touch_editor()


## 조작 버튼 배치 화면 (touch_layout_editor.gd) — 저장하면 하던 판에 바로 적용된다
## (`touch_scheme_changed` → main.gd 가 덱을 다시 깐다).
func _open_touch_editor() -> void:
	_close_list()
	Sfx.play("click")
	var ed: Control = TOUCH_EDITOR.new()
	ed.done.connect(func(changed: bool) -> void:
		_refresh()
		if changed:
			touch_scheme_changed.emit())
	add_child(ed)


## 조작 방식 고르기 — 이름 + 한 줄 설명 다섯 줄짜리 판. 고르는 즉시 저장되고, 일시정지에서
## 고르면 하던 판에 바로 적용된다(`touch_scheme_changed`).
func _open_touch_list() -> void:
	_close_list()
	Sfx.play("click")
	_list = Control.new()
	_list.set_anchors_preset(Control.PRESET_FULL_RECT)
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.set_meta("catcher", true)  # 바깥 받이 — 뒤 줄은 눌리지 않는다(측정 도구가 본다)
	_list.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed:
			_close_list())
	_list.draw.connect(func() -> void:
		_list.draw_rect(Rect2(Vector2.ZERO, Vector2(vw, vh)), UiKit.DIM))
	add_child(_list)
	var w := minf(920.0, vw - 60.0)
	var h := 150.0 + SCHEME_ROW * TOUCH_KEYS.size() + 20.0
	var panel := Panel.new()
	panel.position = Vector2((vw - w) / 2.0, (vh - h) / 2.0)
	panel.size = Vector2(w, h)
	panel.add_theme_stylebox_override("panel", UiKit.card_box())
	_list.add_child(panel)
	var title := Label.new()
	title.text = tr("SET_TOUCH_MODE")
	title.position = Vector2(0.0, 40.0)
	title.size = Vector2(w, 70.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(title, 48, UiKit.BROWN, true)
	panel.add_child(title)
	for i in TOUCH_KEYS.size():
		var b := Button.new()
		b.position = Vector2(30.0, 140.0 + i * SCHEME_ROW)
		b.size = Vector2(w - 60.0, SCHEME_ROW - 14.0)
		var on := i == GameState.touch_scheme
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(18)
			sb.bg_color = Color("ffe58a") if on else (Color("ededed") if st == "normal" \
					else Color("e0e0e0"))
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var idx := i
		var key := str(TOUCH_KEYS[i])
		b.draw.connect(func() -> void:
			UiKit.text(b, _touch_name(idx), Vector2(28.0, 52.0), 36, UiKit.TEXT, true, 0,
					b.size.x - 56.0)
			UiKit.text(b, tr("SET_TOUCH_%s_DESC" % key), Vector2(28.0, 95.0), 26,
					Color(UiKit.TEXT, 0.7), false, 0, b.size.x - 56.0))
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_close_list()
			_pick_touch(idx))
		panel.add_child(b)


## GameState.RULES_* 순서 (턴 · 간편 · 기존 · 냥이 조준)
const RULE_NAMES := ["SET_RULES_TURN", "SET_RULES_SIMPLE", "SET_RULES_CLASSIC", "SET_RULES_AIM"]


## 규칙: 턴(블록 차례 → 냥이 차례) / 간편(머리 위 1초 뒤 낙하) / 기존. 다음 판부터 적용된다.
func _open_rules_list(anchor: Button = null) -> void:
	var names: Array = []
	for k: String in RULE_NAMES:
		names.append(tr(k))
	_open_list(anchor if anchor != null else _rules_label, names, GameState.rules, func(i: int) -> void:
		GameState.rules = i
		GameState.save_game()
		_refresh())


func _pick_touch(i: int) -> void:
	if i != GameState.touch_scheme:
		GameState.touch_scheme = i
		GameState.save_game()
		touch_scheme_changed.emit()
	_refresh()


func _open_list(anchor: Button, labels: Array, cur: int, on_pick: Callable) -> void:
	_close_list()
	if labels.is_empty():
		return
	Sfx.play("click")
	_list = Control.new()
	_list.set_anchors_preset(Control.PRESET_FULL_RECT)
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.set_meta("catcher", true)  # 바깥 받이 — 뒤 줄은 눌리지 않는다(측정 도구가 본다)
	_list.gui_input.connect(func(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed:
			_close_list()
		elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			_close_list())
	add_child(_list)
	var portrait := vh > vw
	if portrait:  # 세로: 목록 뒤를 옅게 덮어 지금은 목록만 눌린다는 것을 보인다 (2026-12-25 UI/UX 2차)
		_list.draw.connect(func() -> void:
			_list.draw_rect(Rect2(Vector2.ZERO, _list.size), Color(0.09, 0.13, 0.18, 0.28)))
	var at := anchor.get_global_rect()
	at.position -= global_position
	var rows := mini(labels.size(), LIST_MAX_ROWS)
	var pad := 8.0
	# 세로는 흰 카드 안에서만 펼친다 — 위로 펼치면 머리 줄([쿠폰 입력])까지 덮었다 (2026-12-25 2차)
	var top_lim := _card_rect.position.y + 12.0 if portrait and _card_rect.size.y > 0.0 else 20.0
	var bot_lim := _card_rect.end.y - 12.0 if portrait and _card_rect.size.y > 0.0 else vh - 20.0
	var below := bot_lim - (at.end.y + 6.0)
	var above := (at.position.y - 6.0) - top_lim
	var room := maxf(below, above)
	while rows > 3 and rows * LIST_ROW_H + pad * 2.0 > room:
		rows -= 1
	var h := rows * LIST_ROW_H + pad * 2.0 + (4.0 if portrait else 0.0)  # 세로 아래 두께 10 이 여백 8 을 넘는 만큼
	var y := at.end.y + 6.0
	if y + h > bot_lim:
		y = maxf(top_lim, at.position.y - 6.0 - h)  # 아래가 모자라면 위로 펼친다
	var panel := Panel.new()
	panel.position = Vector2(at.position.x, y)
	panel.size = Vector2(at.size.x, h)
	var sb := StyleBoxFlat.new()
	# 세로: 팝업 카드 면과 같은 크림 + 노란 테 (12-25 UI/UX 3차 26번 — 흰 기본 드롭다운처럼 보였다)
	sb.bg_color = Color("fff8e4") if portrait else UiKit.WHITE
	sb.set_corner_radius_all(22 if portrait else 16)
	sb.set_border_width_all(5 if portrait else 4)
	sb.border_color = UiKit.INK
	if portrait:  # 다른 카드처럼 아래 두께 (블록 카드 톤) — 테는 팝업 판의 노란 테 색
		sb.border_color = UiKit.YELLOW_DEEP
		sb.border_width_bottom = 10
		sb.shadow_color = Color(0, 0, 0, 0.18)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", sb)
	_list.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(pad, pad)
	scroll.size = Vector2(at.size.x - pad * 2.0, rows * LIST_ROW_H)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.custom_minimum_size = Vector2(scroll.size.x - (14.0 if labels.size() > rows else 0.0), 0.0)
	scroll.add_child(box)
	for i in labels.size():
		var b := Button.new()
		b.text = str(labels[i])
		b.custom_minimum_size = Vector2(0.0, LIST_ROW_H)
		b.clip_text = true
		var on := i == cur
		for st in ["normal", "hover", "pressed"]:
			var isb := StyleBoxFlat.new()
			isb.set_corner_radius_all(10)
			isb.bg_color = Color("ffe58a") if on else (Color("ededed") if st != "normal" 					else Color(1, 1, 1, 0))
			b.add_theme_stylebox_override(st, isb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", UiKit.fs(30))
		b.add_theme_font_override("font", UiKit.font_bold())
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, UiKit.TEXT)
		var idx := i
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_close_list()
			on_pick.call(idx))
		if on and portrait:  # 지금 고른 줄에 체크 (2026-12-25 2차)
			b.draw.connect(func() -> void:
				UiKit.check_badge(b, Vector2(b.size.x - 34.0, b.size.y / 2.0), 14.0, UiKit.INK))
		box.add_child(b)
	# 지금 값이 보이게 스크롤.
	scroll.set_deferred("scroll_vertical", int(maxf(0.0, (cur - rows / 2) * LIST_ROW_H)))


func _close_list() -> void:
	if _list != null and is_instance_valid(_list):
		_list.queue_free()
	_list = null


func _has_pending() -> bool:
	return _res_idx != _res_applied or _lang_idx != _lang_applied


func _sync_values() -> void:
	_res_opts = _res_options()
	var cur := DisplayServer.window_get_size()
	if GameState.resolution != "":
		var parts := GameState.resolution.split("x")
		if parts.size() == 2:
			cur = Vector2i(int(parts[0]), int(parts[1]))
	_res_idx = maxi(0, _res_opts.find(cur))
	_res_applied = _res_idx
	_lang_idx = maxi(0, Array(I18n.codes()).find(TranslationServer.get_locale()))
	_lang_applied = _lang_idx


func _on_apply() -> void:
	if not _has_pending():
		return
	Sfx.play("click")
	var lang_changed := _lang_idx != _lang_applied
	if _res_idx != _res_applied:
		var r := _res_opts[_res_idx]
		GameState.resolution = "%dx%d" % [r.x, r.y]
		GameState.apply_resolution()
		_res_applied = _res_idx
	if lang_changed:
		I18n.apply(I18n.codes()[_lang_idx])
		_lang_applied = _lang_idx
	GameState.save_game()
	if lang_changed:
		get_tree().reload_current_scene()
		return
	_refresh()


func _refresh() -> void:
	if not _res_opts.is_empty():
		var r := _res_opts[_res_idx]
		_res_label.text = "%d X %d" % [r.x, r.y]
	_lang_label.text = I18n.native_name(I18n.codes()[_lang_idx])
	_apply_btn.visible = _on_title and _has_pending()
	_style_vib_segments()
	_vib_label.text = tr("SET_VIBRATION_OFF") if GameState.vibration == 0 \
			else str(GameState.vibration)
	_touch_label.text = _touch_value()
	_rules_label.text = tr(RULE_NAMES[GameState.rules])
	_pause_touch.text = tr("SET_TOUCH_NOW").format({"name": _touch_name(GameState.touch_scheme)})
	for kind: String in _sliders:
		_sliders[kind].set_value_no_signal(Sfx.get_volume(kind))
	for kind: String in _pause_sliders:
		_pause_sliders[kind].set_value_no_signal(Sfx.get_volume(kind))
	_p_vib.text = _vib_label.text
	_p_touch.text = _touch_label.text
	_p_rules.text = _rules_label.text
	_refresh_chips()
	if _page == PAGE_MAIN and _on_title:
		_layout_main()


func _refresh_chips() -> void:
	for chip: Button in _chips:
		if chip == _cap_btn:
			continue
		var info: Dictionary = _chips[chip]
		var row: Dictionary = info.row
		if info.kind == "pad":
			chip.text = KeyBinds.pad_name(KeyBinds.pad_of(GameState.padbinds,
					str(row.act)))
		else:
			chip.text = KeyBinds.key_name(KeyBinds.code_of(GameState.keybinds, row))


# --- 재설정 (입력 대기) ---------------------------------------------------------


func _begin_capture(chip: Button) -> void:
	_cancel_capture()
	Sfx.play("click")
	_cap_btn = chip
	var kind: String = _chips[chip].kind
	chip.text = tr("SET_PRESS_BUTTON") if kind == "pad" else tr("SET_PRESS_KEY")
	UiKit.style_button(chip, UiKit.WHITE, UiKit.GRAY_DEEP, Color(UiKit.TEXT, 0.45), 20, 16)
	chip.add_theme_constant_override("outline_size", 0)
	_msg.text = tr("SET_BIND_HINT")


func _cancel_capture() -> void:
	if _cap_btn == null:
		return
	UiKit.btn_normal(_cap_btn, 30)
	_cap_btn = null
	_msg.text = ""
	_refresh_chips()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _list != null and event is InputEventKey:
		var lk := event as InputEventKey
		if lk.pressed and not lk.echo and lk.physical_keycode == KEY_ESCAPE:
			_close_list()
			get_viewport().set_input_as_handled()
		return
	if _cap_btn != null:
		_capture_input(event)
		return
	if _page == PAGE_MAIN or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
		_show_page(PAGE_MAIN)
		get_viewport().set_input_as_handled()


func _capture_input(event: InputEvent) -> void:
	var info: Dictionary = _chips[_cap_btn]
	if event is InputEventKey:
		var ev := event as InputEventKey
		if not ev.pressed or ev.echo:
			return
		get_viewport().set_input_as_handled()
		if info.kind == "pad":
			if ev.physical_keycode == KEY_ESCAPE:
				_cancel_capture()
			return
		if ev.physical_keycode == KEY_ESCAPE:
			_cancel_capture()
			return
		if ev.physical_keycode in KeyBinds.RESERVED:
			_reject()
			return
		_assign_key(info, ev.physical_keycode)
	elif event is InputEventJoypadButton and info.kind == "pad":
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		get_viewport().set_input_as_handled()
		_assign_pad(info, {"t": "b", "i": jb.button_index, "d": 1})
	elif event is InputEventJoypadMotion and info.kind == "pad":
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) < 0.7:
			return
		get_viewport().set_input_as_handled()
		_assign_pad(info, {"t": "a", "i": jm.axis,
				"d": 1 if jm.axis_value > 0.0 else -1})


func _assign_key(info: Dictionary, code: int) -> void:
	var row: Dictionary = info.row
	for other: Dictionary in info.group:
		if other == row:
			continue
		if KeyBinds.code_of(GameState.keybinds, other) == code:
			_reject()
			return
	GameState.keybinds[KeyBinds.slot_key(row)] = code
	KeyBinds.apply_all(GameState.keybinds, GameState.padbinds)
	GameState.save_game()
	Sfx.play("click")
	_cancel_capture()


func _assign_pad(info: Dictionary, bind: Dictionary) -> void:
	var act := str(info.row.act)
	for other: Dictionary in info.group:
		var oa := str(other.get("act", ""))
		if oa == "" or oa == act:
			continue
		var ob := KeyBinds.pad_of(GameState.padbinds, oa)
		if ob.get("t") == bind.t and int(ob.get("i", -1)) == int(bind.i):
			_reject()
			return
	GameState.padbinds[act] = bind
	KeyBinds.apply_all(GameState.keybinds, GameState.padbinds)
	GameState.save_game()
	Sfx.play("click")
	GameState.rumble(0.4, 0.4, 0.15)
	_cancel_capture()


func _reject() -> void:
	Sfx.play("error")
	_cancel_capture()
	_msg.text = tr("SET_BIND_TAKEN")


func _reset_key_binds(rows: Array) -> void:
	for row: Dictionary in rows:
		GameState.keybinds.erase(KeyBinds.slot_key(row))
	KeyBinds.apply_all(GameState.keybinds, GameState.padbinds)
	GameState.save_game()
	Sfx.play("click")
	_cancel_capture()
	_refresh_chips()


func _reset_pad_binds() -> void:
	GameState.padbinds.clear()
	KeyBinds.apply_all(GameState.keybinds, GameState.padbinds)
	GameState.save_game()
	Sfx.play("click")
	_cancel_capture()
	_refresh_chips()


# --- 열기 / 닫기 ---------------------------------------------------------------


## on_title: 타이틀에서 연 설정인가 (false = 인게임 일시정지 — 딤 + 두 버튼만).
func open(on_title := true) -> void:
	_on_title = on_title
	_sync_values()
	if not on_title:
		_layout_pause()  # can_suspend 에 따라 아래 줄 버튼이 달라진다
	_res_row.visible = on_title and _desktop()
	_lang_row.visible = on_title
	_touch_row.visible = on_title and vh > vw and not preload("res://platform/crazy_games.gd").desktop()  # CrazyGames PC 는 터치 버튼이 없다
	# 플레이 PC 가로도 휴대폰과 같은 규칙을 쓴다 (규칙 · 계정 줄을 띄운다)
	var phone_rules := vh > vw or ScreenFit.landscape
	# 규칙 고르기는 2026-12-09 원더 지시로 뺐다 — 휴대폰 규칙은 냥이 조준 하나 (GameState.rules)
	_rules_row.visible = false
	# 세로(모바일)에는 컨트롤러·키보드가 없다 — 줄째로 숨는다. (구매 복원 버튼은 2026-12-03 제거)
	for b: Button in _links:
		b.visible = vh <= vw
	_links_row.visible = vh <= vw
	_layout_links()
	_reset_btn.text = tr("SET_RESET")
	_reset_btn.disabled = false
	_reset_armed = false
	var acct := on_title and phone_rules and not Platform.sign_in_providers().is_empty()
	_acct_row.visible = acct
	_acct_btns.visible = acct
	_acct_hint.visible = acct
	if _acct_head != null:  # 2026-12-15 로그인 버튼을 숨긴 빌드는 '계정' 묶음 제목도 숨긴다
		_acct_head.visible = acct
	if _coupon_btn != null:
		_coupon_btn.visible = on_title and COUPON_POPUP.shown()
	move_to_front()
	visible = true
	if on_title and vh > vw and not preload("res://core/scripts/ui_motion.gd")._skip():
		# 세로 설정 화면 들어옴 (2026-12-25 UI/UX 2차, ui_motion.md PAGE) — 탭 전환과 같은 0.15 초 떠오름
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.15) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_show_page(PAGE_MAIN)
	if acct:
		_refresh_account()
		_show_account_notice(Cloud.take_notice())
		if Cloud.pending_conflict != "":
			_ask_switch()


## 컨트롤러 · 키보드를 한 줄에 고르게 편다.
func _layout_links() -> void:
	var row: Array[Button] = []
	for b: Button in _links:
		if b.visible:
			row.append(b)
	var w: float = (_links[0].get_parent() as Control).size.x
	if row.is_empty():
		return
	var bw := (w - 30.0 * (row.size() - 1)) / row.size()
	for i in row.size():
		row[i].position = Vector2(i * (bw + 30.0), 0.0)
		row[i].size = Vector2(bw, 70.0)


var _reset_armed := false


## 두 번 눌러 확정: 기록·재화·해금·랭킹·리플레이를 지우고 타이틀을 새로 연다.
func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = tr("SET_RESET_CONFIRM")
		Sfx.play("error")
		return
	_reset_btn.disabled = true
	_reset_btn.text = tr("SET_RESETTING")
	await Ranks.wipe_mine()
	GameState.reset_all()
	Replays.clear_all()
	Sfx.play("click")
	get_tree().reload_current_scene()


# --- 계정 (구글 · 애플) — docs/systems/account.md ------------------------------------


func _build_account_rows(page: Control, inner: float, ctrl_w: float) -> void:
	_acct_row = Control.new()
	_acct_row.position = Vector2(CARD_PAD, 0.0)
	_acct_row.size = Vector2(inner, 66.0)
	page.add_child(_acct_row)
	_main_rows.append({"node": _acct_row, "h": 84.0})
	_acct_row.add_child(_row_label("SET_ACCOUNT"))
	_acct_state = Label.new()
	_acct_state.position = Vector2(_ctrl_x, 0.0)
	_acct_state.size = Vector2(ctrl_w, 66.0)
	_acct_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_acct_state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiKit.label(_acct_state, 30, UiKit.TEXT, true)
	_acct_row.add_child(_acct_state)
	_acct_btns = Control.new()
	_acct_btns.position = Vector2(CARD_PAD, 0.0)
	_acct_btns.size = Vector2(inner, 76.0)
	page.add_child(_acct_btns)
	_main_rows.append({"node": _acct_btns, "h": 96.0, "studs": true})
	_acct_hint = Label.new()
	_acct_hint.position = Vector2(CARD_PAD, 0.0)
	_acct_hint.size = Vector2(inner, 72.0)
	_acct_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.label(_acct_hint, 24, UiKit.MUTED)
	page.add_child(_acct_hint)
	_main_rows.append({"node": _acct_hint, "h": 104.0})
	Cloud.account_changed.connect(func() -> void:
		if visible and _acct_row.visible and not _acct_busy:
			_refresh_account()
			_show_account_notice(Cloud.take_notice())
			if Cloud.pending_conflict != "" and _ask_layer == null:
				_ask_switch())


## 지금 계정 상태대로 글자와 버튼을 다시 짓는다.
func _refresh_account() -> void:
	for c: Node in _acct_btns.get_children():
		c.queue_free()
	var row: Array[Button] = []
	if Cloud.linked():
		var who := tr("SET_ACCOUNT_" + Cloud.provider.to_upper())
		_acct_state.text = who if Cloud.email == "" else "%s · %s" % [who, Cloud.email]
		_acct_hint.text = tr("SET_ACCOUNT_HINT_LINKED")
		var out := Button.new()
		out.text = tr("SET_ACCOUNT_SIGN_OUT")
		UiKit.btn_normal(out, 28)
		out.pressed.connect(_ask_sign_out)
		row.append(out)
		var del := Button.new()
		del.text = tr("SET_ACCOUNT_DELETE")
		UiKit.btn_normal(del, 28, UiKit.WHITE)
		del.add_theme_color_override("font_color", Color("d32f2f"))
		del.pressed.connect(_ask_delete)
		row.append(del)
	else:
		_acct_state.text = tr("SET_ACCOUNT_GUEST")
		_acct_hint.text = tr("SET_ACCOUNT_HINT_GUEST")
		for p: String in Platform.sign_in_providers():
			var b := Button.new()
			b.text = tr("SET_ACCOUNT_WITH_" + p.to_upper())
			if p == "apple":  # 애플 지침: 검정 바탕 + 흰 글자
				UiKit.style_button(b, Color("111111"), Color("000000"), UiKit.WHITE, 28, 16, true, 3, 7)
			else:
				UiKit.btn_normal(b, 28)
			b.pressed.connect(_on_link.bind(p))
			row.append(b)
	var bw := (_acct_btns.size.x - 24.0 * (row.size() - 1)) / maxf(row.size(), 1)
	for i in row.size():
		row[i].position = Vector2(i * (bw + 24.0), 0.0)
		row[i].size = Vector2(bw, 70.0)
		row[i].disabled = _acct_busy
		_acct_btns.add_child(row[i])


func _open_coupon() -> void:
	Sfx.play("click")
	if _coupon_pop == null:
		_coupon_pop = COUPON_POPUP.new()
		add_child(_coupon_pop)
	_coupon_pop.open()


func _set_acct_busy(on: bool) -> void:
	_acct_busy = on
	for c: Node in _acct_btns.get_children():
		if c is Button:
			(c as Button).disabled = on


func _on_link(p: String) -> void:
	if _acct_busy:
		return
	Sfx.play("click")
	_set_acct_busy(true)
	_msg.text = tr("SET_ACCOUNT_WORKING")
	var r := await Cloud.link_account(p)
	_set_acct_busy(false)
	if r == "redirect":
		return  # 웹: 페이지를 떠난다
	_show_account_notice(r)
	_refresh_account()
	if r == "conflict":
		_ask_switch()


## 계정 결과를 아래 안내 줄에 한 번 띄운다.
func _show_account_notice(r: String) -> void:
	var keys := {"linked": "SET_ACCOUNT_LINKED", "switched": "SET_ACCOUNT_SWITCHED",
		"off": "SET_ACCOUNT_OFF", "unsupported": "SET_ACCOUNT_UNSUPPORTED",
		"error": "SET_ACCOUNT_ERROR", "cancel": "", "conflict": ""}
	if r == "" or not keys.has(r):
		return
	_msg.text = tr(str(keys[r])) if str(keys[r]) != "" else ""
	if r == "error" or r == "off" or r == "unsupported":
		Sfx.play("error")


## 고른 계정에 이미 다른 기록이 있다 — 그 기록을 불러올지 묻는다.
func _ask_switch() -> void:
	_ask(tr("SET_ACCOUNT_SWITCH_TITLE"), tr("SET_ACCOUNT_SWITCH_BODY"),
			tr("SET_ACCOUNT_SWITCH_YES"), false, func() -> void:
		_set_acct_busy(true)
		_msg.text = tr("SET_ACCOUNT_WORKING")
		var r := await Cloud.confirm_switch()
		_set_acct_busy(false)
		if r == "redirect":
			return
		if r == "switched":
			return  # 타이틀이 서버 기록으로 새로 열리며 설정을 다시 띄운다 (Cloud._after_switch)
		_show_account_notice(r)
		_refresh_account(),
		func() -> void: Cloud.cancel_switch())


func _ask_sign_out() -> void:
	Sfx.play("click")
	_ask(tr("SET_ACCOUNT_SIGN_OUT"), tr("SET_ACCOUNT_SIGN_OUT_BODY"),
			tr("SET_ACCOUNT_SIGN_OUT"), false, func() -> void:
		_set_acct_busy(true)
		await Cloud.sign_out()
		_wipe_device())


func _ask_delete() -> void:
	Sfx.play("click")
	_ask(tr("SET_ACCOUNT_DELETE"), tr("SET_ACCOUNT_DELETE_BODY"),
			tr("SET_ACCOUNT_DELETE_YES"), true, func() -> void:
		_set_acct_busy(true)
		_msg.text = tr("SET_ACCOUNT_WORKING")
		if await Cloud.delete_account():
			_wipe_device()
			return
		_set_acct_busy(false)
		_show_account_notice("error"))


## 로그아웃·계정 삭제 뒤: 이 기기 기록을 지우고 처음 상태의 게스트로 다시 연다
## (계정 기록은 서버에 남아 있어 다시 로그인하면 돌아온다 — 삭제는 서버도 지운 뒤다).
func _wipe_device() -> void:
	GameState.reset_all()
	Replays.clear_all()
	_reload_title()


func _reload_title() -> void:
	GameState.save_game()
	get_tree().reload_current_scene()


## 딤 + 흰 카드(제목 · 본문 · [취소][확인]) 확인 팝업.
func _ask(title: String, body: String, yes_text: String, danger: bool,
		on_yes: Callable, on_no := Callable()) -> void:
	if _ask_layer != null:
		_ask_layer.queue_free()
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	_ask_layer = layer
	var dim := ColorRect.new()
	dim.color = Color(0.16, 0.16, 0.16, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cw := minf(820.0, vw - 80.0)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 32))
	layer.add_child(card)
	var t := Label.new()
	t.text = title
	t.position = Vector2(40.0, 40.0)
	t.size = Vector2(cw - 80.0, 60.0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(t, 44, UiKit.BROWN, true)
	t.clip_text = _tall()  # 세로: 긴 번역 제목은 칸에 가두고 TextFit 이 줄인다 (2026-12-17 언어 전수 점검)
	card.add_child(t)
	var b := Label.new()
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 크기보다 먼저 — 나중에 켜면 글자 한 줄 폭으로 커진 채 남는다 (2026-12-17)
	b.text = body
	b.position = Vector2(40.0, 120.0)
	b.size = Vector2(cw - 80.0, 0.0)
	UiKit.label(b, 30, UiKit.TEXT)
	card.add_child(b)
	var body_h := maxf(b.get_minimum_size().y, 60.0)
	var by := 120.0 + body_h + 40.0
	var bw := (cw - 80.0 - 24.0) / 2.0
	var no := Button.new()
	no.text = tr("UI_CANCEL")
	no.position = Vector2(40.0, by)
	no.size = Vector2(bw, 84.0)
	UiKit.btn_normal(no, 32)
	card.add_child(no)
	var yes := Button.new()
	yes.text = yes_text
	yes.position = Vector2(40.0 + bw + 24.0, by)
	yes.size = Vector2(bw, 84.0)
	if danger:
		UiKit.btn_danger(yes, 32)
	else:
		UiKit.btn_primary(yes, 32)
	card.add_child(yes)
	# 세로: 왼쪽 부정 · 오른쪽 긍정 같은 폭 (2026-12-19 · 2026-12-25 같은 폭, 높이 84 → 104 = 화면 120 px)
	UiKit.pair_row(no, yes, Vector2(40.0, by), cw - 80.0, 104.0, 24.0, 32, false)
	var ch := by + no.size.y + 48.0
	card.size = Vector2(cw, ch)
	card.position = Vector2((vw - cw) / 2.0, (vh - ch) / 2.0)
	var close_it := func() -> void:
		if _ask_layer == layer:
			_ask_layer = null
		layer.queue_free()
	no.pressed.connect(func() -> void:
		Sfx.play("click")
		close_it.call()
		if on_no.is_valid():
			on_no.call())
	yes.pressed.connect(func() -> void:
		Sfx.play("click")
		close_it.call()
		on_yes.call())


## 설정 화면 위에 확인 창·쿠폰 창이 떠 있나 — 로비가 위 바(우편·설정)를 막는 데 쓴다 (2026-12-19).
func popup_open() -> bool:
	return (_ask_layer != null and is_instance_valid(_ask_layer) and _ask_layer.visible) \
			or (_coupon_pop != null and is_instance_valid(_coupon_pop) and _coupon_pop.visible)


var _closing := false


func close() -> void:
	if not visible or _closing:
		return
	# 세로 설정 화면 나감 (2026-12-25 UI/UX 3차, r2 문제 38) — 들어올 때의 떠오름과 짝으로 0.12 초 흐려진 뒤 닫는다.
	# 탭 내용 떠오름(closed 신호)은 다 흐려진 뒤에 시작한다. 가로(PC)·일시정지는 예전처럼 바로 닫는다.
	if _on_title and vh > vw and not preload("res://core/scripts/ui_motion.gd")._skip():
		_closing = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await tw.finished
		_closing = false
		modulate.a = 1.0
		if not visible:
			return
	_cancel_capture()
	_close_list()
	if _coupon_pop != null:
		_coupon_pop.visible = false
	_res_idx = _res_applied
	_lang_idx = _lang_applied
	visible = false
	GameState.save_game()
	closed.emit()
