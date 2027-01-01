extends Node2D
## 타이틀 화면 (피그마 UI 2026-09) — 스플래시(로고 + Press to play) → 메뉴
## (무대 냥이 · 플레이 · CTA 4장) → 모드 선택 · 캐릭터 · 상점 · 랭킹 · 설정.
## 그림 에셋은 UiKit.tex()로 읽고, 나머지는 _draw()로 직접 그린다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const UiMotion := preload("res://core/scripts/ui_motion.gd")

const CREAM := UiKit.CREAM
const GOLD_COL := UiKit.GOLD_DEEP  # 흰 패널 위에서도 읽히는 진한 금색
const INK := UiKit.INK
const TEXT := UiKit.TEXT

const SETTINGS_PANEL := preload("res://core/scripts/settings_panel.gd")
const USER_HUD := preload("res://core/scripts/user_hud.gd")
const CAT_CUSTOMIZER := preload("res://core/scripts/cat_customizer.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const MODE_DEMO := preload("res://core/scripts/mode_demo.gd")
const TitleLogo := preload("res://core/scripts/title_logo.gd")
const GachaMachine := preload("res://core/scripts/gacha_machine.gd")
const GachaShow := preload("res://core/scripts/gacha_show.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
## [개발용 · 출시 빌드에서 제거] 업적·리더보드를 눈으로 확인하는 임시 패널.
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const DRAG_SCROLL := preload("res://core/scripts/drag_scroll.gd")
const DEV_PANEL := preload("res://core/scripts/dev_panel.gd")
const CHARGE_POPUP := preload("res://core/scripts/charge_popup.gd")
const GACHA_ODDS := preload("res://core/scripts/gacha_odds.gd")
const BmUi := preload("res://core/scripts/bm_ui.gd")
const RunSuspend := preload("res://core/scripts/run_suspend.gd")
const TILE_SIZE := Vector2(195.0, 190.0)  # 캐릭터 격자 타일 (피그마 cat list 195×190)
const TILE_GAP := 20.0
const KEY_ROWS: Array[String] = ["ABCDEFG", "HIJKLMN", "OPQRSTU", "VWXYZ"]  # 보유 키캡 팝업 (가로)
## 세로(모바일) 보유 키캡은 진짜 키보드 배열 — 줄마다 반 칸씩 밀린다 (2026-12-03 원더).
const KEY_ROWS_KB: Array[String] = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const KB_GAP := 8.0
const KEY_GAP := 12.0
## 페이지 공통 — 좌우 여백 · 헤더(유저 HUD 줄) 높이 · 뒤로가기 버튼 크기.
const PAGE_MARGIN := 52.0
const PAGE_HEAD_H := 188.0  # 본문이 시작하는 y (헤더 40~158 + 간격 30)
const PAGE_HUD_DROP := 118.0  # 세로 화면은 헤더를 HUD 아래로 (예전 규칙 유지)
const BACK_BTN := Vector2(241.0, 71.0)  # 피그마 btn_normal 241×78 (얼굴 71 + 두께 7)
const BACK_BTN_V := Vector2(241.0, 84.0)  # 세로 화면 — 손가락으로 누르기 좋게
const POPUP_SCALE_V := 1.45  # 세로 화면 팝업을 통째로 키우는 상한
const POPUP_SCALE_L := 1.2  # PC 가로 로비 팝업을 키우는 상한
## 캐릭터 페이지: 탭 두 장 + 흰 본문 카드, 본문은 왼쪽(상세)·오른쪽(격자/꾸미기).
const CHAR_TAB_H := 60.0
const CHAR_TAB_GAP := 8.0
const CHAR_BODY_W := 1822.0  # 피그마 본문 폭 (왼쪽 상세 910 + 오른쪽 격자 912)
const CHAR_LEFT_W := 910.0
const CHAR_RIGHT_PAD := 20.0  # 오른쪽 격자 칸 안쪽 여백
const CHAR_SIDE_W := 660.0  # 탭 0 가로: 왼쪽 큰 미리보기 칸 폭 (나머지는 전체 격자)
const CHAR_SIDE_PAD := 30.0
const CHAR_HEAD_H := 52.0  # 격자 위 "전체 캐릭터 n / m" 줄
const CHAR_PAD := 40.0  # 왼쪽 상세 칸 안쪽 여백 (피그마 p-40)
const CHAR_MINE_H_V := 690.0  # 세로 화면 나만의 냥이 프리뷰 + 슬롯 줄 높이
const CHAR_GRID_COLS := 5  # 가로 격자 열 수
const CHAR_GRID_COLS_V := 3  # 세로 격자 최소 열 수 (2026-12-13 2차 시안 3열, 예전 4)
const CHAR_SCROLL_W := 20.0
const CHAR_SLOT_GAP := 16.0
## 세로 화면 상세 — 큰 미리보기 판 한 변 · 단계 줄 높이.
const CHAR_PLATE_V := 500.0
const CHAR_STAGE_H_V := 170.0
const CHAR_STAGE_H := 118.0
const SEAT_BTN_H := 115.0
## 상점 (피그마 `상점`) — 열(카드) 셋. 열 하나를 피그마 크기(603×830) 그대로 짓고
## 화면에 맞춰 통째로 scale한다 — 세로 화면은 탭으로 한 장씩 크게 보여 준다.
const SHOP_COL := Vector2(603.0, 830.0)
const SHOP_COL_GAP := 20.0
const SHOP_TOP := 188.0  # 카드 윗변 (HUD 40~158 + 30)
const SHOP_PAD := 30.0
const SHOP_AREA_H := 559.0  # 기계 판(+선택 열은 걸어 둔 냥이 줄)이 차지하는 높이
const SHOP_STEP_Y := 619.0  # 개수 스테퍼 윗변
const SHOP_DRAW_Y := 709.0  # 뽑기 버튼 윗변 (얼굴 84 + 두께 7)
const SHOP_PICK_PANEL_H := 375.2  # 선택 열의 기계 판 높이 (아래는 냥이 줄)
const SHOP_TAB_H := 84.0  # 세로 화면의 열 탭
## 기계 판 안 기계 그림 자리 (판 좌표, 피그마 값). 통 속 캡슐은 gacha_machine.gd 가 그린다.
const GACHA_MACHINE_RECT := [Rect2(136.5, 64.0, 270.0, 431.0), Rect2(136.0, 31.0, 270.0, 442.0),
		Rect2(136.5, 62.0, 270.0, 435.0), Rect2(136.5, 62.0, 270.0, 435.0)]  # 4번째 = 장비 뽑기(보라 기계)
## 뽑기 결과 연출 타이밍 (초) — 닫힌 캡슐이 하나씩 떨어져 트레이에 앉고(STEP 간격, FALL),
## 다 앉으면 HOLD 뒤에 OPEN_STEP 간격으로 차례로 열린다(OPEN).
const CAPSULE_STEP := 0.07
const CAPSULE_FALL := 0.34
const CAPSULE_HOLD := 0.3
const CAPSULE_OPEN_STEP := 0.15
const CAPSULE_OPEN := 0.3
const CAPSULE_LUCKY_HOLD := 0.7  # 등급이 오르는 캡슐은 맨 뒤에, 이만큼 뜸을 들이고 열린다
const CAPSULE_TAIL := 1.1  # 다 열린 뒤 여운 (해금 팝업이 뜨기까지)
const CAPSULE_WAVE := 0.28  # 다 앉으면 캡슐들이 차례로 한 번 들썩인다 (여는 신호)
## 여러 장 뽑기의 마지막 캡슐 (2026-12-07): 나머지가 다 열리면 트레이가 어두워지고 마지막 한 알이
## 가운데로 떠올라 커진 뒤, 한 장 뽑기처럼 세 번 덜컹 + 이음매 빛 → 열리고 → 제자리로 돌아간다.
const FIN_BEAT := 0.35  # 앞 캡슐이 다 열린 뒤 쉬는 박자
const FIN_LIFT := 0.4  # 떠올라 커지기
const FIN_SHAKE := 0.9  # 세 번 덜컹
const FIN_HOLD := 1.0  # 열린 냥이를 크게 보여 주기
const FIN_BACK := 0.35  # 제자리로 돌아가기
const FIN_SCALE := 1.6
## 선택뽑기 캐릭터 팝업 (피그마 93:5148) — 팝업 크기 · 격자 카드 높이 · 고른 냥이 카드 높이.
const PICK_POP := Vector2(1000.0, 850.0)
const PICK_CHIP_H := 188.0
const PICK_ROW_H := 170.0
## 결과 트레이 (피그마 `팝업_뽑기결과` keyboard-chassis-top, 1120×689) 안의 캡슐 배치.
const RESULT_TRAY := Vector2(1120.0, 689.0)
const RESULT_CAP := Vector2(200.0, 203.0)  # 닫힌 캡슐 한 알
const RESULT_PITCH := Vector2(210.0, 284.75)  # 한 줄 5알 (간격 10) · 줄 간격
const RESULT_LID_UP := 65.0  # 열리면 뚜껑이 올라가는 거리
const RESULT_BOWL_DOWN := 15.0  # 열리면 아래통·냥이가 내려가는 거리
const RESULT_CAT_W := 150.0  # 열린 캡슐 위에 올라서는 냥이 몸통 폭 (캡슐 200 기준, 예전 72)
const RESULT_CAT_ROOM := 40.0  # 윗줄 냥이 머리가 트레이 밖으로 잘리지 않게 캡슐 줄을 내리는 여유
## 모바일: 캡슐 아래 `모은 수/필요 수` 글자와 업그레이드 게이지 자리 (2026-12-14) — 줄 간격·트레이 높이에 더한다.
const RESULT_GAUGE_ROOM := 84.0
## 캡슐 색 10가지 (피그마 순서) — [아래통 그림, 통 안쪽 테 색].
const RESULT_CAP_COLORS := [["red", "fb1e2c"], ["orange", "fd831c"], ["blue", "1cb5fc"],
		["navy", "4c5aca"], ["purple", "a445f4"], ["green", "51db69"], ["yellow", "fdd020"],
		["mint", "a9fad2"], ["pink", "fd699e"], ["cream", "fcefc9"]]

@onready var endless_btn: Button = $UI/EndlessBtn
@onready var classic_btn: Button = $UI/ClassicBtn
@onready var endless_desc: Label = $UI/EndlessDesc
@onready var classic_desc: Label = $UI/ClassicDesc

# 레이아웃은 뷰포트 크기 기준으로 계산 — 모바일(세로 1080×1920)도 같은 코드를 쓴다.
var vw := 1920.0
var vh := 1080.0
var sa := Vector2.ZERO  # 위·아래 안전 여백 (노치·홈 인디케이터, 세로 화면만)
var max_tiles_per_row := 99  # 모바일 타이틀이 줄바꿈을 위해 줄인다
var main_scene := "res://core/scenes/main.tscn"  # 플랫폼 타이틀이 교체 가능

var _splash := true  # 로고 + Press to play (아무 키로 메뉴로)
## 흐르는 배경(피그마 프로토타입)을 그리는 페이지 배경들 — 매 프레임 다시 그린다.
var _flow_bgs: Array[Control] = []
var _menu_nodes: Array[Control] = []  # 스플래시 동안 숨기는 메뉴 노드들
var _tiles := {}  # cat id -> Button
var _user_hud: CanvasLayer  # 상단 고정 유저 HUD (Lv 카드 + 재화 알약)
var _toast: Label
var _toast_tween: Tween
var _customizer: Control
var _settings: Control
var _gacha: Control  # 상점 페이지
var _gacha_cols: Array[Dictionary] = []
var _gacha_hover := -1  # 마우스가 올라간 뽑기 열 (피그마 UI kit Component 24 호버) — 없으면 -1
var _gacha_machines: Array[Control] = []
var _gacha_rigs: Array = []  # 열마다 기계 한 대 (GachaMachine — 통 속 캡슐·손잡이)
var _gacha_show: Control  # 뽑기 진행 연출 (GachaShow)
var _pick_seen := 0  # 결과 트레이에서 열린 픽업 캡슐 수 (소리 한 번씩)
var _open_rank: Array[int] = []  # 결과 트레이에서 캡슐이 열리는 차례 (등급 상승이 맨 뒤)
var _open_seen := 0  # 여는 소리를 낸 캡슐 수
var _open_times: Array[float] = []  # 캡슐마다 열리기 시작하는 시각 (_plan_open_order 가 미리 셈)
var _fin_seen := 0  # 마지막 캡슐 연출에서 낸 소리 (1 떠오름 · 2~4 덜컹)
var _fall_seen := 0
var _pull_toast: Array = []  # 연출이 끝난 뒤에 띄울 한 줄 [문구, 색]
var _gacha_n: Array[int] = [1, 1, 1, 1]  # 열마다 뽑을 개수 [랜덤, 선택, 캔, 장비]
var _gacha_tab := 0  # 세로 화면에서 펼친 열
var _gacha_week: Control  # 선택 열의 이번 주·다음 주 픽업 판
var _gacha_tabs: Array[Button] = []
var _gacha_tray: Control
var _gacha_pick_ui: Control
var _gacha_result: Control
var _gacha_chips := {}
var _gacha_count: Label
var _gacha_can_ui: Control
var _gacha_can_chips := {}
var _last_pull: Array = []
var _pull_t := 0.0
var _pull_anim := false
var _spin_t := 0.0
var _unlock_pop: Control
var _unlock_queue: Array[Dictionary] = []
var _unlock_at := 0
var _unlock_face: Control
var _unlock_cat: Control  # 실루엣 → 제 색 (modulate)
var _unlock_t := 0.0
var _unlock_btn: Button
var _unlock_go: Button  # 캐릭터 선택으로
var _modes: Control  # PLAY로 여는 모드 선택 페이지
var _mode_cards: Array[Control] = []
var _overlays: Array[Control] = []  # _make_overlay()가 만든 팝업 — 떠 있으면 유저 HUD를 감춘다(PC). 세로 로비는 어둡게 남긴다(_popup_hides_hud)
var _mode_demos: Array = []  # 카드마다 스스로 플레이하는 미리보기 (mode_demo.gd)
var _mode_sel := 0  # 커서가 올라간(선택 상태) 모드 카드
var _chars: Control  # 캐릭터 페이지
var _seat_btn: Button  # 메뉴의 "캐릭터 변경하기" (= 좌석 몫으로 캐릭터 페이지)
var _play_btn: Button
var _stage_cat: Control  # 무대 냥이 (플레이 버튼 위에 앞발이 걸친다)
var _pick_seat := false
var _char_tab := 0  # 0 일반 냥이 / 1 나만의 냥이
var _char_tabs: Array[Button] = []
var _char_view := "cream"
var _char_body: Control  # 흰 본문 카드
var _char_left: Control  # 상세 (탭 0) / 나만의 냥이 프리뷰 (탭 1)
var _char_grid_card: Control  # 오른쪽 격자 (탭 0)
var _char_scroll: ScrollContainer
var _char_grid: GridContainer
var _char_slots: HBoxContainer  # 탭 1 아래 커스텀 슬롯 줄
var _char_star: Button  # 대표 캐릭터 설정/해제
var _char_pick_btn: Button  # 탭 1 "캐릭터 선택"
var _char_prog: Control  # "모은 냥이 n / 필요 수" 게이지 — 다음 단계까지
var _char_stage_btns: Array[Button] = []  # 1~4단계 미리보기
var _char_stage := 1  # 크게 보고 있는 단계 (1~4)
var _char_stage_for := ""  # _char_stage 를 정한 냥이 (냥이가 바뀌면 다시 정한다)
var _customizer_on := false
var _feature_ask: Control
var _feature_face: Control
var _nick_pop: Control
var _nick_edit: LineEdit
var _nick_hint: Label
var _nick_save: Button
var _stage := Rect2()  # 메뉴 무대 — 이번 판에 나갈 냥이가 서는 자리
var _cat_anchor := Vector2(690.0, 500.0)
var _cat_size := 260.0
var _ranks: Control
var _rank_tabs := {}
var _rank_scopes := {}
var _rank_mode := "classic"
var _rank_weekly := true
var _rank_list: VBoxContainer
var _rank_status: Label
var _rank_sub: Label
var _rank_frame: Control
var _rank_bubble: Control
## 누적 랭킹에서 내 줄 왼쪽에 붙는 별 "나의 랭킹" (피그마 랭킹 117:1326).
var _rank_star: Control
var _rank_scroll: ScrollContainer
var _rank_my_row: Control
var _dev: Control
var _charge: Control  # 충전 팝업 (모바일 BM)
var _odds: Control  # 뽑기 확률 팝업
var _free_btn: Button  # 캐릭터(랜덤) 열 무료 뽑기 10장 (광고, VIP는 광고 없이)
var _free_gear_btn: Button  # 장비 열 무료 뽑기 1장 (광고, VIP는 광고 없이) — 2026-12-13
var _replay_viewer: Control


## 로비(세로)는 UI 를 1.2배로 크게 — 2026-12-09 원더 "글자가 작다" (docs/systems/mobile_layout.md 1절)
func _enter_tree() -> void:
	ScreenFit.use_zoom(self, ScreenFit.UI_ZOOM)


func _ready() -> void:
	UiMotion.watch_presses(self)
	preload("res://core/scripts/boot.gd").dev_platform = ""
	vw = get_viewport_rect().size.x
	vh = get_viewport_rect().size.y
	# PC 가로 로비: 왼쪽 탭 레일 자리만큼 UI 층을 밀고 화면을 그만큼 좁게 본다 (docs/systems/play_pc.md 10절)
	vw -= ScreenFit.ui_left
	$UI.offset.x = ScreenFit.ui_left
	sa = ScreenFit.safe(self)
	var drag := DRAG_SCROLL.new()
	drag.name = "DragScroll"
	add_child(drag)
	UiKit.apply_theme($UI)
	Achv.check()
	Account.sync()
	$UI/TitleLabel.visible = false
	$UI/SubtitleLabel.visible = false
	classic_btn.pressed.connect(func() -> void: _on_mode_picked(GameState.MODE_CLASSIC))
	endless_btn.pressed.connect(func() -> void: _on_mode_picked(GameState.MODE_ENDLESS))
	_refresh_classic_desc()
	_compute_layout()
	_fix_seat_cats()
	_build_user_hud()
	_build_character_page()
	_build_toast()
	_build_settings()
	_build_mode_select()
	_build_menu()
	_build_seat_stage()
	_build_gacha()
	_build_ranks()
	_build_nick_pop()
	_build_dev_panel()
	_build_bm()
	UiKit.apply_theme($UI)
	_replay_viewer.theme = null
	# 페이지가 바뀌면 상단 HUD 모양도 바뀐다 (피그마: 메뉴=알약 끝까지 / 페이지=뒤로가기
	# 왼쪽에서 끝 / 설정=알약 없음 / 모드 선택=HUD 없음).
	for page: Control in [_modes, _chars, _gacha, _settings]:
		page.visibility_changed.connect(_sync_hud)
	_customizer.changed.connect(func() -> void:
		_refresh_tiles()
		_refresh_currency()
		if _chars and _chars.visible:
			_refresh_char_page())
	Ranks.board_loaded.connect(func(_ok: bool) -> void:
		if _ranks and _ranks.visible:
			_refresh_rank_list())
	Ranks.weekly_reward.connect(func(g: int, c: int) -> void:
		Sfx.play("record")
		if g > 0:
			_show_toast(tr("MENU_WEEKLY_PRIZE").format({"gold": g, "cans": c})
					if c > 0 else tr("MENU_WEEKLY_PRIZE_GOLD").format({"gold": g}),
					GOLD_COL)
		elif c > 0:
			_show_toast(tr("MENU_WEEKLY_PRIZE_CAN").format({"cans": c}),
					UiKit.CAN_DEEP)
		_refresh_currency())
	_set_splash(true)
	Sfx.play_bgm("title")


## 스테이지 모드 설명줄에 최고 기록을 얹는다.
func _refresh_classic_desc() -> void:
	if GameState.classic_best > 0:
		classic_desc.text = \
				tr("MODE_CLASSIC_DESC_BEST").format({"best": GameState.classic_best})


func _start(mode: int) -> void:
	Sfx.play("click")
	# 저장해 둔 판이 있으면 먼저 묻는다 — 이어하기 / 새로 시작 (docs/systems/run_suspend.md)
	if RunSuspend.has(mode):
		_open_resume_pop(mode)
		return
	_start_new(mode)


## 새 판 — 하루 플레이 횟수를 한 판 쓰고 연다. 남은 저장(있으면)은 버린다.
## Sky Race 로딩 전환으로 판 씬을 연다 — 꾹꾹이가 화면을 덮고, 다 불러올 때까지 발이 아래→위로
## 찍혔다 사라지기를 되풀이하며(로딩 문구 유지), 다 불러오면 새 씬 위에서 위로 걷힌다.
## docs/systems/sky_race_title.md 4절. path 를 비우면 main_scene.
func _load_game(path := "") -> void:
	if has_node("GameLoading"):
		return
	var loading := preload("res://core/scripts/sky_race.gd").new()
	loading.name = "GameLoading"
	loading.loading_path = main_scene if path.is_empty() else path
	add_child(loading)


func _start_new(mode: int) -> void:
	if has_node("GameLoading"):
		return
	# 하루 플레이 횟수 (docs/systems/play_limit.md) — 다 썼으면 시작하지 않고 충전 창을 연다.
	if not Bm.use_play(mode):
		_open_plays_pop(mode)
		return
	RunSuspend.discard(mode)
	GameState.mode = mode
	_load_game()


## 이어하기 — 저장을 읽는 순간 지운다(되돌려 다시 하기 금지). 하루 플레이 횟수는 쓰지 않는다
## (시작할 때 이미 썼다). 못 읽으면(앱 업데이트로 판이 달라졌다 등) 새 판으로.
func _resume_run(mode: int) -> void:
	var data := RunSuspend.take(mode)
	if data.is_empty():
		_start_new(mode)
		return
	Engine.set_meta("resume_run", data)
	GameState.mode = mode
	_load_game()


# --- 하던 판 이어하기 팝업 (docs/systems/run_suspend.md) ----------------------------
var _resume_pop: Control
var _resume_mode := GameState.MODE_CLASSIC


func _open_resume_pop(mode: int) -> void:
	_resume_mode = mode
	if _resume_pop == null:
		_build_resume_pop()
	(_resume_pop.get_meta("head") as Label).text = tr("MENU_RESUME_TITLE")
	_raise(_resume_pop)
	_resume_pop.visible = true


func _build_resume_pop() -> void:
	_resume_pop = _make_overlay("", func() -> void: _resume_pop.visible = false,
			Vector2(800.0, 440.0), true)
	var body: Control = _resume_pop.get_meta("body")
	var msg := Label.new()
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 크기보다 먼저 — 나중에 켜면 글자 한 줄 폭으로 커진 채 남는다 (2026-12-17)
	msg.text = tr("MENU_RESUME_BODY")
	msg.size = Vector2(body.size.x, 130.0)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.label(msg, 28, TEXT)
	body.add_child(msg)
	var bw := (body.size.x - 24.0) / 2.0
	var fresh := Button.new()
	fresh.name = "ResumeNew"
	fresh.text = tr("MENU_RESUME_NEW")
	fresh.position = Vector2(0.0, 170.0)
	fresh.size = Vector2(bw, 96.0)
	UiKit.btn_card(fresh, UiKit.GRAY_DEEP, 32)
	fresh.pressed.connect(func() -> void:
		Sfx.play("click")
		_resume_pop.visible = false
		_start_new(_resume_mode))
	body.add_child(fresh)
	var go := Button.new()
	go.name = "ResumeGo"
	go.text = tr("MENU_RESUME_GO")
	go.position = Vector2(bw + 24.0, 170.0)
	go.size = Vector2(bw, 96.0)
	UiKit.btn_primary(go, 34)
	go.pressed.connect(func() -> void:
		Sfx.play("click")
		_resume_pop.visible = false
		_resume_run(_resume_mode))
	body.add_child(go)


# --- 하루 플레이 횟수 다 씀 팝업 (docs/systems/play_limit.md) -------------------------
var _plays_pop: Control
var _plays_mode := GameState.MODE_CLASSIC
var _plays_msg: Label
var _plays_ad: Button
var _plays_vip: Button
var _plays_buy: Button  # 행동력 창 — 캔으로 사기 (2026-12-14)
var _plays_why: Label  # 행동력 창 — 회색 광고 버튼의 이유 한 줄
var _plays_tick: Timer  # 행동력 창 — 다음 1개까지 남은 시간을 1초마다


## 행동력 창 (위 바 행동력 알약을 눌렀을 때 · 행동력이 모자랄 때) — docs/systems/energy.md.
func open_energy_pop() -> void:
	_open_plays_pop(Bm.PLAY_MULTI)


func _open_plays_pop(mode: int) -> void:
	_plays_mode = mode
	if _plays_pop == null:
		_build_plays_pop()
	_refresh_plays_pop()
	_raise(_plays_pop)
	_plays_pop.visible = true


func _build_plays_pop() -> void:
	_plays_pop = _make_overlay("", func() -> void: _plays_pop.visible = false,
			Vector2(800.0, 590.0), true)  # 12-25 5차 74: 470 → 590 (글자·버튼이 붙고 버튼이 낮았다)
	var body: Control = _plays_pop.get_meta("body")
	_plays_msg = Label.new()
	_plays_msg.position = Vector2(0.0, 0.0)
	_plays_msg.size = Vector2(body.size.x, 150.0)
	_plays_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plays_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plays_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiKit.label(_plays_msg, 26, TEXT)
	body.add_child(_plays_msg)
	_plays_ad = BmUi.ad_button(28)
	_plays_ad.size = Vector2(520.0, 100.0)  # 화면 120 px (로비 1.2배)
	_plays_ad.position = Vector2((body.size.x - 520.0) / 2.0, 170.0)
	_plays_ad.pressed.connect(_on_plays_ad)
	body.add_child(_plays_ad)
	# 회색 [충전하기] 아래 한 줄 이유 — 광고가 아직 준비되지 않았다 (12-25 5차 74)
	_plays_why = Label.new()
	_plays_why.position = Vector2(0.0, 282.0)
	_plays_why.size = Vector2(body.size.x, 40.0)
	_plays_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_plays_why, 20, UiKit.MUTED)
	body.add_child(_plays_why)
	_plays_vip = Button.new()
	_plays_vip.size = Vector2(520.0, 100.0)
	_plays_vip.position = Vector2((body.size.x - 520.0) / 2.0, 340.0)
	UiKit.btn_cta(_plays_vip, 28)
	_plays_vip.pressed.connect(func() -> void:
		Sfx.play("click")
		_plays_pop.visible = false
		_on_plus("cans"))  # 상점 (VIP 카드는 캔 절에 있다)
	body.add_child(_plays_vip)
	_plays_buy = BmUi.ad_button(28)
	_plays_buy.size = Vector2(520.0, 100.0)
	_plays_buy.position = Vector2((body.size.x - 520.0) / 2.0, 340.0)
	_plays_buy.pressed.connect(_on_energy_buy)
	body.add_child(_plays_buy)
	_plays_tick = Timer.new()
	_plays_tick.wait_time = 1.0
	_plays_tick.timeout.connect(func() -> void:
		if _plays_pop.visible:
			_refresh_plays_pop())
	_plays_pop.add_child(_plays_tick)
	_plays_tick.start()
	Bm.changed.connect(func() -> void:
		if _plays_pop != null and _plays_pop.visible:
			_refresh_plays_pop())


## mm:ss (한 시간이 넘으면 h:mm:ss).
static func _clock(sec: int) -> String:
	sec = maxi(sec, 0)
	if sec >= 3600:
		return "%d:%02d:%02d" % [sec / 3600, (sec / 60) % 60, sec % 60]
	return "%d:%02d" % [sec / 60, sec % 60]


## 행동력 창 내용: 지금 n/10 · 다음 1개까지 · 광고(VIP 는 바로) +10 · 캔 3개로 +10.
func _refresh_energy_pop() -> void:
	(_plays_pop.get_meta("head") as Label).text = tr("ENERGY_TITLE")
	var e := Bm.energy()
	var lines: Array[String] = []
	if e < Bm.ENERGY_COST:
		lines.append(tr("ENERGY_OUT"))
	lines.append(tr("ENERGY_NOW").format({"n": e, "max": Bm.ENERGY_MAX}))
	var nxt := Bm.energy_next_sec()
	lines.append(tr("ENERGY_NEXT").format({"t": _clock(nxt), "min": Bm.energy_regen_sec() / 60})
			if nxt > 0 else tr("ENERGY_FULL"))
	_plays_msg.text = "\n".join(lines)
	if Bm.vip_on():
		BmUi.set_ad_button(_plays_ad, tr("ENERGY_VIP_BTN"), "energy", "+%d" % Bm.ENERGY_REFILL,
				BmUi.WAIT if Bm.busy else BmUi.READY, false)
	elif Bm.play_ad_offered(Bm.PLAY_MULTI):
		var can := Bm.ad_ready(Bm.MORE_PLAYS) and not Bm.busy
		BmUi.set_ad_button(_plays_ad, tr("ENERGY_AD_BTN"), "energy", "+%d" % Bm.ENERGY_REFILL,
				BmUi.READY if can else BmUi.WAIT)
	else:
		BmUi.set_ad_button(_plays_ad, tr("ENERGY_AD_BTN"), "energy", "+%d" % Bm.ENERGY_REFILL,
				BmUi.DONE, false)
	_plays_ad.visible = Bm.vip_on() or Bm.ads_on()
	# 회색일 때 이유 한 줄 — 광고가 아직 안 불러와졌거나(다른 광고가 도는 중 포함) 오늘 광고 충전을 다 썼다
	var why := ""
	if _plays_ad.visible and not Bm.vip_on():
		if Bm.play_ad_offered(Bm.PLAY_MULTI):
			if not (Bm.ad_ready(Bm.MORE_PLAYS) and not Bm.busy):
				why = tr("BM_AD_WAIT")
		elif Bm.plays_on() and Bm.PLAY_ADS_PER_DAY > 0 and Bm.play_ads_left(Bm.PLAY_MULTI) <= 0:
			why = tr("PLAYS_AD_DONE")
	_plays_why.text = why
	BmUi.set_ad_button(_plays_buy, tr("ENERGY_BUY_BTN").format({"n": Bm.ENERGY_BUY_CANS}), "energy",
			"+%d" % Bm.ENERGY_REFILL, BmUi.READY if GameState.cans >= Bm.ENERGY_BUY_CANS else BmUi.WAIT, false)
	UiKit.btn_price(_plays_buy, 28)  # 캔을 내는 값 버튼 = 노랑 (12-25 5차 74, docs/art/ui_buttons.md)
	_plays_buy.visible = true
	_plays_vip.visible = false


func _refresh_plays_pop() -> void:
	if Bm.energy_mode(_plays_mode):
		_refresh_energy_pop()
		return
	if _plays_buy != null:
		_plays_buy.visible = false
	if _plays_why != null:
		_plays_why.text = ""
	_plays_ad.visible = true
	var m := tr(Bm.play_mode_key(_plays_mode))
	(_plays_pop.get_meta("head") as Label).text = tr("PLAYS_OUT_TITLE")
	var n := Bm.play_ads_left(_plays_mode)
	if Bm.play_ad_offered(_plays_mode):
		var key := "PLAYS_OUT_AD_ANY" if Bm.PLAY_ADS_PER_DAY <= 0 else "PLAYS_OUT_AD"  # 충전 상한이 없으면 남은 횟수를 안 쓴다
		_plays_msg.text = tr(key).format({"mode": m, "n": Bm.plays_free(_plays_mode),
				"add": Bm.PLAYS_PER_AD, "left": n})
		var can := Bm.ad_ready(Bm.MORE_PLAYS) and not Bm.busy
		BmUi.set_ad_button(_plays_ad, tr("PLAYS_MORE_BTN").format({"add": Bm.PLAYS_PER_AD}), "", "",
				BmUi.READY if can else BmUi.WAIT)
	else:
		_plays_msg.text = tr("PLAYS_OUT_DONE").format({"mode": m})
		BmUi.set_ad_button(_plays_ad, tr("PLAYS_AD_DONE"), "", "", BmUi.DONE, false)
	_plays_vip.text = tr("PLAYS_VIP_BTN")
	_plays_vip.visible = Bm.iap_on()


## 행동력 캔으로 사기.
func _on_energy_buy() -> void:
	Sfx.play("click")
	if not Bm.buy_energy():
		_show_toast(tr("ENERGY_NO_CANS").format({"n": Bm.ENERGY_BUY_CANS}), Color(1.0, 0.55, 0.5))
		return
	Sfx.play("record")
	_plays_pop.visible = false
	_show_toast(tr("ENERGY_ADDED").format({"n": Bm.ENERGY_REFILL}), UiKit.YELLOW)


func _on_plays_ad() -> void:
	Sfx.play("click")
	var mode := _plays_mode
	if Bm.energy_mode(mode):
		if Bm.vip_on():
			Bm.vip_refill_energy()
		elif not await Bm.claim_more_plays(mode):
			if is_inside_tree():
				_show_toast(Bm.fail_text(true), Color(1.0, 0.55, 0.5))
			return
		if not is_inside_tree():
			return
		Sfx.play("record")
		_plays_pop.visible = false
		_show_toast(tr("ENERGY_ADDED").format({"n": Bm.ENERGY_REFILL}), UiKit.YELLOW)
		return
	if not await Bm.claim_more_plays(mode):
		if is_inside_tree():
			_show_toast(Bm.fail_text(true), Color(1.0, 0.55, 0.5))
		return
	if not is_inside_tree():
		return
	Sfx.play("record")
	_plays_pop.visible = false
	_show_toast(tr("PLAYS_ADDED").format({"add": Bm.PLAYS_PER_AD,
			"mode": tr(Bm.play_mode_key(mode))}),
			UiKit.YELLOW)
	queue_redraw()


func _build_settings() -> void:
	_settings = SETTINGS_PANEL.new()
	$UI.add_child(_settings)
	# 스플래시 상태에서 곧장 설정을 열어도(캡처·테스트) HUD가 같이 뜨게.
	_settings.visibility_changed.connect(func() -> void:
		if _settings.visible and _splash:
			_set_splash(false))


# --- 스플래시 ---------------------------------------------------------------------


## 로고 화면 ↔ 메뉴. 스플래시 동안은 메뉴·HUD를 감추고 로고만 그린다.
var _sky_race: Node2D

func _set_splash(on: bool) -> void:
	if on and not is_instance_valid(_sky_race):
		_sky_race = preload("res://core/scripts/sky_race.gd").new()
		add_child(_sky_race)
	elif not on and is_instance_valid(_sky_race) and _sky_race.transition < 0:
		_sky_race.queue_free()
	_splash = on
	for n: Control in _menu_nodes:
		if is_instance_valid(n):
			n.visible = not on
	_sync_hud()
	queue_redraw()


func _dismiss_splash() -> void:
	if not _splash:
		return
	Sfx.play("click")
	_sky_race.dismiss(_set_splash.bind(false))


# --- 메인 메뉴 (무대 냥이 + 플레이 + CTA 4장) --------------------------------------


## 화면 비율(가로/세로)에 따라 무대·메뉴 자리를 정한다.
func _compute_layout() -> void:
	if vh > vw:  # 모바일 세로
		# 냥이는 유저 HUD와 플레이 버튼 사이를 채우고, 앞발이 버튼 윗변에 걸친다(가로와 같게).
		var top := sa.x + 200.0
		var bottom := _play_rect().position.y
		_stage = Rect2(0.0, top, vw, bottom - top)
		_cat_size = minf(vw * 0.46, (bottom - top) * 0.56)
		_cat_anchor = Vector2(vw / 2.0, bottom - _cat_size * 0.52)
	else:
		# 피그마 "선택"(116:4800): 냥이 그림 304×346이 플레이 버튼 위 가운데
		# (x 537~841, y 324~670) — 앞발이 버튼 윗변에 살짝 걸친다.
		var k := vh / 1080.0
		_cat_anchor = Vector2(vw / 2.0 - 271.0 * k, 530.0 * k)
		_cat_size = 264.0 * k
		_stage = Rect2(vw / 2.0 - 423.0 * k, 324.0 * k, 304.0 * k, 346.0 * k)


## 플레이 버튼 자리.
func _play_rect() -> Rect2:
	if vh > vw:
		# 메뉴 묶음(플레이 + CTA)을 화면 아래쪽에 — 길쭉한 폰에서 엄지가 닿는 자리.
		var w := minf(vw - 120.0, 820.0)
		var n := 4 + extra_menu_cards().size()
		var group := 160.0 + n * _cta_pitch()
		var low := vh - sa.y - 150.0 - group
		return Rect2((vw - w) / 2.0, lerpf(vh * 0.55, low, 0.6) if low > vh * 0.55 else low,
				w, 140.0)
	# 피그마: 가운데 정렬된 줄(플레이 750 + 간격 100 + CTA 443) — 플레이 얼굴 750×157, y 654.
	var k := vh / 1080.0
	return Rect2(vw / 2.0 - 646.5 * k, 654.0 * k, 750.0 * k, 157.0 * k)


## CTA 열의 좌상단·폭.
func _cta_rect() -> Rect2:
	if vh > vw:
		var pr := _play_rect()
		return Rect2(pr.position.x, pr.position.y + 160.0, pr.size.x, vh * 0.4)
	# CTA 열: x = 줄 왼쪽 + 750 + 100, y 332. 버튼 얼굴 443×105(+두께 10), 간격 12.
	var k := vh / 1080.0
	return Rect2(vw / 2.0 + 203.5 * k, 332.0 * k, 443.0 * k, (115.0 * 4.0 + 12.0 * 3.0) * k)


## CTA 한 장의 얼굴 높이와 줄 간격(얼굴 + 두께 + 12).
func _cta_face_h() -> float:
	return (105.0 if vw >= vh else 88.0) * (vh / 1080.0 if vw >= vh else 1.0)


func _cta_pitch() -> float:
	return _cta_face_h() + UiKit.BEVEL + 12.0


## 플랫폼 타이틀이 메뉴 CTA를 더 붙일 자리 (`[라벨, 베벨색, 누르면 할 일]`).
## 예컨대 모바일은 여기에 `업적`을 넣는다 (core → steam/mobile 참조 금지 규칙의 통로).
func extra_menu_cards() -> Array:
	return []


func _build_menu() -> void:
	var pr := _play_rect()
	_play_btn = Button.new()
	_play_btn.text = tr("MENU_PLAY")
	_play_btn.position = pr.position
	_play_btn.size = pr.size
	# 피그마 80px ExtraBold — 기본 폰트는 글자 몸이 커서 72로 같은 높이가 된다.
	UiKit.btn_play(_play_btn, int(pr.size.y * 80.0 / 157.0))  # 피그마 80 / 157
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
	var area := _cta_rect()
	var h := _cta_face_h()
	# 첫 장은 좌석 몫의 "캐릭터 변경하기" — _build_seat_stage()가 만든다.
	var cards := [
		# 모바일은 캡슐 뽑기와 상점([+])이 따로다. PC는 예전 이름 그대로.
		[tr("MENU_BTN_GACHA" if vh > vw else "MENU_BTN_SHOP"), func() -> void: _open_gacha()],
		[tr("MENU_BTN_RANKS"), func() -> void: _open_ranks()],
		[tr("MENU_BTN_SETTINGS"), func() -> void: _settings.open()],
	]
	for extra: Array in extra_menu_cards():
		cards.append([extra[0], extra[2]])
	for i in cards.size():
		var entry: Array = cards[i]
		var b := Button.new()
		b.text = str(entry[0])
		b.position = area.position + Vector2(0.0, (i + 1) * _cta_pitch())
		b.size = Vector2(area.size.x, h)
		# 피그마 50px ExtraBold ≈ 기본 폰트 45 (글자 높이 42px).
		UiKit.btn_cta(b, int(h * 50.0 / 105.0))  # 피그마 50 / 얼굴 105
		var act: Callable = entry[1]
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			act.call())
		$UI.add_child(b)
		_menu_nodes.append(b)


# --- 모드 선택 페이지 --------------------------------------------------------------


## 하늘 배경 위에 큰 카드 두 장 — 스테이지 모드 · 무한의 계단. 카드 위쪽은 모드
## 미리보기(우물 판), 아래는 그 모드 이름 버튼. 씬의 버튼 둘을 그 자리로 옮겨 쓴다.
func _build_mode_select() -> void:
	_modes = _make_page(func() -> void: _modes.visible = false)
	_modes.visible = false
	# 피그마 "모드 선택"(83:1508): 카드 620×940 두 장(간격 30)이 화면 가운데 — 안쪽 여백
	# 40, 위는 미리보기 판(모서리 30), 아래는 큰 모드 버튼(얼굴 105 + 두께 10).
	# 커서가 올라간 카드가 "선택"(흰 판 · 남색 미리보기 · 초록 버튼), 나머지는
	# "비선택"(연하늘 판 · 회색 미리보기 · 회색 버튼)이다. 모드 설명 줄은 디자인에 없다.
	var portrait := vh > vw
	var k := vh / 1080.0
	var card := Vector2(620.0, 940.0) * k
	var gap := 30.0 * k
	# 세로: 고른 카드는 블록 판(테가 카드 바깥으로 나간다, UiKit.card_rim) — 테가 뒤로가기·옆 카드·화면 끝에
	# 닿지 않게 그만큼 띄운다 (2026-12-05 UI 전체 점검).
	var rim := UiKit.card_rim()
	var top0 := PAGE_HEAD_H + _page_drop() + rim[1]
	if portrait:
		gap = 30.0 + rim[1] + rim[3]
		# 카드 높이를 화면에 맞추고 폭도 같이 키운다 (긴 폰·태블릿에서 좁은 기둥이 되지 않게).
		card.y = (vh - sa.y - top0 - 50.0 - rim[3] - gap) / 2.0
		card.x = minf(vw - 100.0 - rim[0] - rim[2], maxf(680.0, card.y * 0.95))
		k = minf(card.x / 620.0, 1.3)
	var entries := [
		[classic_btn, classic_desc, "MODE_CLASSIC", GameState.MODE_CLASSIC],
		[endless_btn, endless_desc, "MODE_ENDLESS", GameState.MODE_ENDLESS],
	]
	_mode_cards.clear()
	for i in entries.size():
		var e: Array = entries[i]
		var at := Vector2((vw - card.x * 2.0 - gap) / 2.0 + i * (card.x + gap),
				8.0 * k + (vh - 8.0 * k - card.y) / 2.0)
		if portrait:
			at = Vector2((vw - card.x) / 2.0, top0 + i * (card.y + gap))
		var c := Control.new()
		c.position = at
		c.size = card
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		var idx := i
		var mode: int = e[3]
		c.draw.connect(func() -> void: _draw_mode_card(c, mode, idx == _mode_sel))
		c.mouse_entered.connect(func() -> void: _select_mode_card(idx))
		_modes.add_child(c)
		_mode_cards.append(c)
		# 미리보기 판 = 둥근 판을 그리는 마스크 + 그 안에서 도는 데모 플레이.
		var pv := _mode_preview_rect(card)
		var mask := Control.new()
		mask.position = pv.position
		mask.size = pv.size
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		mask.draw.connect(func() -> void:
			UiKit.round_rect(mask, Rect2(Vector2.ZERO, mask.size),
					UiKit.well_color() if idx == _mode_sel else Color("5a5a5a"), int(30.0 * card.x / 620.0)))
		c.add_child(mask)
		var demo: Control = MODE_DEMO.new()
		demo.mode = mode
		demo.skin = GameState.cat_skin(GameState.selected_cat)
		demo.size = pv.size
		mask.add_child(demo)
		_mode_demos.append(demo)
		var btn: Button = e[0]
		btn.text = tr(str(e[2]))
		_reparent(btn, c)
		var pad := 40.0 * k
		btn.size = Vector2(card.x - pad * 2.0, 105.0 * k)
		btn.position = Vector2(pad, card.y - pad - 10.0 * k - btn.size.y)
		btn.mouse_entered.connect(func() -> void: _select_mode_card(idx))
		btn.focus_entered.connect(func() -> void: _select_mode_card(idx))
		var desc: Label = e[1]
		_reparent(desc, c)
		desc.visible = false
	_select_mode_card(0)


## 모드 카드 하나를 "선택" 상태로 — 버튼 색도 같이 바꾼다.
func _select_mode_card(idx: int) -> void:
	_mode_sel = idx
	var btns := [classic_btn, endless_btn]
	for i in btns.size():
		var on := i == idx
		UiKit.btn_big(btns[i], UiKit.GREEN if on else Color("bfbfbf"),
				UiKit.GREEN_DEEP if on else Color("787878"),
				int(50.0 * (vh / 1080.0 if vw >= vh else 1.0)))
	for c: Control in _mode_cards:
		c.queue_redraw()
		for m in c.get_children():
			if m is Control and m.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED:
				(m as Control).queue_redraw()
	for i in _mode_demos.size():
		_mode_demos[i].on = i == idx


## 모드 카드 — 판만 그린다. 미리보기 판은 자식 마스크 + 데모(`mode_demo.gd`)가 맡는다.
func _draw_mode_card(ci: Control, _mode: int, on := true) -> void:
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size),
			UiKit.WHITE if on else Color("c6eeff"), int(20.0 * ci.size.x / 620.0))


## 카드 안 미리보기 판 자리 — 안쪽 여백 40, 아래는 모드 버튼(105 + 두께 10)과 간격 30.
func _mode_preview_rect(card: Vector2) -> Rect2:
	var k := card.x / 620.0
	var pad := 40.0 * k
	return Rect2(pad, pad, card.x - pad * 2.0, card.y - pad * 2.0 - 30.0 * k - 115.0 * k)


## 페이지 껍데기 — 하늘 배경 + 우상단 뒤로가기 (유저 HUD는 제 층에 따로 뜬다).
func _make_page(on_back: Callable) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	$UI.add_child(root)
	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.draw.connect(func() -> void: UiKit.paint_backdrop(bg, Vector2(vw, vh), 0, true))
	root.add_child(bg)
	_flow_bgs.append(bg)
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	UiKit.grow_hit(back, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	back.size = BACK_BTN_V if vh > vw else BACK_BTN
	# 피그마 헤더 줄: x 51.5 + 1817 - 241, y 40 + (118 - 78) / 2 = 60.
	back.position = Vector2(vw - BACK_BTN.x - PAGE_MARGIN, 60.0 + _page_drop())
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		on_back.call())
	root.add_child(back)
	root.set_meta("back", back)
	return root


## 오버레이를 항상 메뉴 위로 올린다 (형제 순서 = 그리는 순서).
func _raise(c: Control) -> void:
	if c != null and c.get_parent() != null:
		c.get_parent().move_child(c, -1)


func _open_modes() -> void:
	if _splash:
		_set_splash(false)
	_raise(_modes)
	_refresh_classic_desc()
	# 데모는 좌석 냥이로 — 캐릭터 페이지에서 바꿨을 수 있다. 열 때마다 새 판부터.
	for d in _mode_demos:
		d.skin = GameState.cat_skin(GameState.selected_cat)
		d.call("_reset")
	_modes.visible = true
	for c in _modes.get_children():
		if c is Control:
			(c as Control).queue_redraw()


## 모드를 고르면 곧장 시작한다 — 캐릭터는 타이틀에서 이미 정해 뒀다.
func _on_mode_picked(mode: int) -> void:
	if _modes:
		_modes.visible = false
	_start(mode)


# --- 타이틀 무대 = 참가 좌석 -------------------------------------------------------
## 메뉴 가운데에 이번 판에 나갈 냥이가 서고, CTA 첫 장 "캐릭터 변경하기"가
## 그 자리 몫으로 캐릭터 페이지를 연다.


func _seat_cat_size(plate: Rect2) -> float:
	return minf(_cat_size, minf(plate.size.x * 0.62, plate.size.y * 0.7))


func _build_seat_stage() -> void:
	_seat_btn = Button.new()
	_seat_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		_open_chars(true))
	$UI.add_child(_seat_btn)
	_menu_nodes.append(_seat_btn)
	_refresh_seats()


## "캐릭터 변경하기" = CTA 열 첫 장.
func _refresh_seats() -> void:
	var area := _cta_rect()
	var h := _cta_face_h()
	_seat_btn.text = tr("MENU_BTN_CHARS")
	_seat_btn.size = Vector2(area.size.x, h)
	_seat_btn.position = area.position
	UiKit.btn_cta(_seat_btn, int(h * 50.0 / 105.0))
	if is_instance_valid(_stage_cat):
		_stage_cat.queue_redraw()
	queue_redraw()


## 저장된 자리 냥이가 잠겨 있으면 해금된 냥이로 바꿔 둔다.
func _fix_seat_cats() -> void:
	GameState.select_cat(_first_unlocked(GameState.selected_cat))


## 어두운 딤 + 흰 카드 + 제목을 갖춘 공용 팝업 껍데기.
## "body" 메타에 내용물을 붙일 빈 Control, "head"에 제목 Label, "card"에 카드.
## with_close = 우상단 ✕ (피그마: 선택 뽑기 캐릭터 팝업만 ✕가 있다).
const CLOSE_HIT_PAD := UiKit.CLOSE_PAD  # 팝업 ✕ 누르는 칸 여유 (그림 밖, 사방)


func _make_overlay(title_text: String, on_close: Callable,
		size: Vector2 = Vector2.ZERO, with_close := false,
		dim: Color = UiKit.DIM) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	$UI.add_child(root)
	_overlays.append(root)
	var dim_btn := Button.new()
	dim_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 딤·✕ 로 닫을 때 닫힘 연출(0.12초) 뒤에 on_close — 2026-12-25 UI/UX 2차 (docs/art/ui_motion.md).
	# 다른 코드가 visible = false 로 바로 닫는 길은 그대로(기다리는 코드가 많다).
	var user_close := func() -> void:
		if root.has_meta("dialog_close"):
			root.get_meta("dialog_close").call()
			return
		if root.has_meta("closing"):
			return
		var cd: Variant = root.get_meta("card", null)
		if not (cd is Control) or not vh > vw:
			on_close.call()
			return
		root.set_meta("closing", true)
		UiMotion.pop_out(root, cd as Control, func() -> void:
			root.remove_meta("closing")
			on_close.call())
	root.set_meta("user_close", user_close)
	root.visibility_changed.connect(func() -> void: root.remove_meta("closing"))  # 다른 길로 닫혀 연출이 끊겨도 다음 닫기가 먹게
	var dim_sb := StyleBoxFlat.new()
	dim_sb.bg_color = dim
	for st in ["normal", "hover", "pressed", "focus"]:
		dim_btn.add_theme_stylebox_override(st, dim_sb)
	dim_btn.pressed.connect(user_close)
	root.add_child(dim_btn)
	dim_btn.offset_left = -ScreenFit.ui_left  # PC 가로 로비: 왼쪽 레일까지 딤으로 덮는다
	var pw: float = size.x if size.x > 0.0 else minf(vw - 80.0, 900.0)
	var ph: float = size.y if size.y > 0.0 else minf(vh - 140.0, 760.0)
	var card := Panel.new()
	card.position = ((Vector2(vw, vh) - Vector2(pw, ph)) / 2.0).floor()
	card.size = Vector2(pw, ph)
	card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 20))
	if vh > vw:
		# 팝업은 PC 크기로 짓고 통째로 키운다 — 폰에서 글자·버튼이 너무 작아지지 않게.
		# 블록 판 테(card_rim — 카드 바깥으로 나간다)까지 넣어 화면 옆 끝에 20 px 남게 (2026-12-05 2차)
		var rim := UiKit.card_rim()
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2.ONE * clampf(minf((vw - 40.0) / (pw + rim[0] + rim[2]),
				(vh - sa.x - sa.y - 120.0) / (ph + rim[1] + rim[3])), 0.5, POPUP_SCALE_V)
	elif ScreenFit.ui_left > 0.0:
		# PC 가로 로비(docs/systems/play_pc.md 10절): 팝업이 화면에 비해 작다 — 높이에 맞춰 조금 키운다
		var rim2 := UiKit.card_rim()
		card.pivot_offset = card.size / 2.0
		card.scale = Vector2.ONE * clampf(minf((vw - 80.0) / (pw + rim2[0] + rim2[2]),
				(vh - 100.0) / (ph + rim2[1] + rim2[3])), 0.5, POPUP_SCALE_L)
	root.add_child(card)
	var head := Label.new()  # 피그마 팝업 제목: 50 · #2e1d00
	head.text = title_text
	head.position = Vector2(0.0, 28.0)
	head.size = Vector2(pw, 64.0)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(head, 50, UiKit.BROWN, true)
	if vh > vw:  # 세로: 긴 번역 제목이 카드·✕ 밖으로 나가지 않게 칸에 가두고 TextFit 이 줄인다 (2026-12-17 언어 전수 점검)
		var inset := UiKit.CLOSE_PX + 30.0 + 16.0 if with_close else 40.0  # ✕ 와 16 띄운다
		head.position.x = inset
		head.size.x = pw - inset * 2.0
		head.clip_text = true
		# 팝업 제목은 화면에서 늘 한 크기(56 px) — 카드 배율과 상관없이 (2026-12-25 UI/UX, UiKit.popup_title_size)
		head.add_theme_font_size_override("font_size", UiKit.popup_title_size(50, card.scale.y))
	card.add_child(head)
	root.set_meta("head", head)
	if with_close:
		var close := Button.new()
		# 글자 ✕는 웹(OS 폰트 없음)에서 깨진다 — 그림 버튼을 쓴다.
		# ✕ 는 모든 팝업이 같은 자리·크기(UiKit.CLOSE_PX, 카드 오른쪽 30 · 위 18), 누르는 칸은 사방 CLOSE_HIT_PAD 더
		# (2026-12-25 UI/UX — 그림 64 는 화면 69 px 로 작았고 자리가 bm_popup 과 10 px 달랐다)
		var hp := CLOSE_HIT_PAD
		var cx := UiKit.CLOSE_PX
		close.size = Vector2(cx, cx + 5.0) + Vector2(hp, hp) * 2.0
		close.position = Vector2(pw - cx - 30.0, UiKit.CLOSE_TOP) - Vector2(hp, hp)
		for st in ["normal", "hover", "pressed", "focus"]:
			close.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		close.draw.connect(func() -> void: UiKit.draw_tex(close, "ic_close_btn.svg",
				Rect2(hp, hp + (5.0 if close.is_pressed() else 0.0), cx, cx)))
		close.pressed.connect(user_close)
		card.add_child(close)
	var body := Control.new()
	body.position = Vector2(40.0, 110.0)
	body.size = Vector2(pw - 80.0, ph - 150.0)
	card.add_child(body)
	root.set_meta("body", body)
	root.set_meta("card", card)
	UiMotion.auto_pop(root, card, dim_btn)  # 열림 연출 — 여는 곳이 여럿이라 visible 이 켜질 때 저절로 (docs/art/ui_motion.md)
	return root


func _reparent(node: Node, to: Node) -> void:
	if node.get_parent() == to:
		return
	node.get_parent().remove_child(node)
	to.add_child(node)


func _settings_open() -> bool:
	return _settings != null and _settings.visible


func _unhandled_input(event: InputEvent) -> void:
	if _splash:
		var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
				or (event is InputEventMouseButton and event.pressed) \
				or (event is InputEventScreenTouch and event.pressed) \
				or (event is InputEventJoypadButton and event.pressed)
		if pressed:
			_dismiss_splash()
			get_viewport().set_input_as_handled()
		return
	var esc: bool = event is InputEventKey and event.pressed \
			and event.physical_keycode == KEY_ESCAPE
	if _dev and _dev.visible:
		if esc:
			_dev.close()
		return
	if _settings_open():
		if esc:
			_settings.close()
		return
	if _nick_pop and _nick_pop.visible:
		if esc:
			_nick_pop.visible = false
		return
	if _gacha_show and _gacha_show.visible:
		if esc:
			_gacha_show.skip()
		elif event.is_action_pressed("ui_accept"):
			_gacha_show.tap()
		return
	if _unlock_pop and _unlock_pop.visible:
		if esc:
			_next_unlock()
		return
	if _gacha_result and _gacha_result.visible:
		if esc:
			_close_gacha_result()
		return
	if _gacha_can_ui and _gacha_can_ui.visible:
		if esc:
			_close_gacha_can()
		return
	if _gacha_pick_ui and _gacha_pick_ui.visible:
		if esc:
			_close_gacha_pick()
		return
	if _gacha and _gacha.visible:
		if esc:
			_close_gacha()
		return
	if _replay_viewer and _replay_viewer.visible:
		if esc:
			_replay_viewer.playing_back = false
			_replay_viewer.visible = false
		return
	if _ranks and _ranks.visible:
		if esc:
			_ranks.visible = false
		return
	if _feature_ask and _feature_ask.visible:
		if esc:
			_feature_ask.visible = false
		return
	if _chars and _chars.visible:
		if esc:
			_close_chars()
		return
	if _modes and _modes.visible and esc:
		_modes.visible = false
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_KP_1:
				_on_mode_picked(GameState.MODE_CLASSIC)
			KEY_2, KEY_KP_2:
				_on_mode_picked(GameState.MODE_ENDLESS)


# --- 상점 (캡슐 뽑기) ---------------------------------------------------------


## 상점 페이지 (피그마 `상점`) — 흰 카드 둘이 나란히: 일반(골드) · 선택(골드).
## 고급(캔) 열은 2026-12-03에 뺐다 — GACHA_CAN 코드는 남아 있지만 열을 짓지 않는다.
## 카드 하나 = 기계 판(기계 그림 + 캡슐 묶음) · (선택) 이번 주·다음 주 픽업 냥이 ·
## 개수 스테퍼 · 초록 뽑기 버튼(값 알약). 세로 화면은 탭으로 한 장씩 크게.
func _build_gacha() -> void:
	_gacha = _make_page(func() -> void: _close_gacha())
	if vh > vw:  # 세로 — 상점과 헷갈리지 않게 화면 이름을 적는다
		var head := Label.new()
		head.text = tr("GACHA_TITLE")
		head.position = Vector2(PAGE_MARGIN, 60.0 + _page_drop())
		head.size = Vector2(vw - BACK_BTN.x - PAGE_MARGIN * 2.0 - 30.0, BACK_BTN_V.y)
		head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.clip_text = true
		UiKit.label(head, UiKit.fit_size(UiKit.font_bold(), head.text, head.size.x, 54),
				UiKit.BROWN, true)
		_gacha.add_child(head)
	var modes := _gacha_modes()
	var cols := modes.size()
	var top := SHOP_TOP + _page_drop()
	if vh > vw:
		var tab_w := (vw - PAGE_MARGIN * 2.0 - 16.0 * (cols - 1)) / cols
		top = PAGE_HEAD_H + _page_drop()
		for i in cols:
			var tab := Button.new()
			tab.text = _gacha_tab_name(modes[i])
			tab.position = Vector2(PAGE_MARGIN + i * (tab_w + 16.0), top)
			tab.size = Vector2(tab_w, SHOP_TAB_H)
			tab.pressed.connect(func() -> void:
				Sfx.play("click")
				_set_gacha_tab(i))
			_gacha.add_child(tab)
			UiKit.grow_hit(tab, 120.0, 12.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
			_gacha_tabs.append(tab)
		# 2026-12-05: 블록 판의 귀·노란 테(위 34 · 아래 25, 열 배율만큼 커진다)가 탭과 아래 탭 바에
		# 닿지 않게 그만큼 더 띄운다.
		var rim := UiKit.card_rim()
		var room := vh - sa.y - top - SHOP_TAB_H - 40.0 - 40.0
		var s := minf((vw - PAGE_MARGIN * 2.0 - (rim[0] + rim[2]) * 1.6) / SHOP_COL.x,
				(room - (rim[1] + rim[3]) * 1.6) / SHOP_COL.y)
		top += SHOP_TAB_H + 50.0 + rim[1] * s
		room = vh - sa.y - top - 40.0 - rim[3] * s
		# 길쭉한 폰은 높이가 남는다 — 탭과 카드를 같이 내려 뽑기 버튼이 엄지 가까이 온다.
		var drop := minf(maxf(0.0, room - SHOP_COL.y * s) * 0.45, 80.0)  # 위로 최대 80 (ui_spacing.md 3절 3)
		top += drop
		for tab in _gacha_tabs:
			tab.position.y += drop
		for i in cols:
			_build_gacha_col(_gacha, modes[i], Vector2((vw - SHOP_COL.x * s) / 2.0, top), s)
		_set_gacha_tab(_gacha_tab)
	else:
		var row_w := SHOP_COL.x * cols + SHOP_COL_GAP * (cols - 1)
		# sa.y: PC용 Google Play Games 가로 로비는 아래 탭 바만큼 비운다(스팀·웹 가로는 0)
		var rim_b := UiKit.card_rim()[3] if sa.y > 0.0 else 0.0
		var s := minf(1.0, minf((vw - 72.0) / row_w, (vh - sa.y - top - 40.0 - rim_b) / SHOP_COL.y))
		var x0 := (vw - row_w * s) / 2.0
		for i in cols:
			_build_gacha_col(_gacha, modes[i],
					Vector2(x0 + i * (SHOP_COL.x + SHOP_COL_GAP) * s, top), s)
	_build_gacha_result()
	_build_unlock_pop()
	_build_gacha_show()
	_refresh_gacha()


## 뽑기 화면에 서는 열(GACHA_*)의 순서 — 모바일 로비는 장비 뽑기를 더한다 (title_mobile.gd, 2026-12-12).
func _gacha_modes() -> Array[int]:
	return [GameState.GACHA_RANDOM, GameState.GACHA_PICK]


func _gacha_tab_name(mode: int) -> String:
	return tr(["SHOP_GACHA_RANDOM", "SHOP_GACHA_PICK", "SHOP_GACHA_CAN", "WPN_GACHA"][mode])


## 세로 화면 — 탭을 누르면 그 열 카드만 보인다 (i = _gacha_modes() 의 자리).
func _set_gacha_tab(i: int) -> void:
	var modes := _gacha_modes()
	i = clampi(i, 0, modes.size() - 1)
	if i != _gacha_tab:
		_gacha_rigs[modes[i]].kick(0.45)
	_gacha_tab = i
	for j in _gacha_tabs.size():
		var t := _gacha_tabs[j]
		UiKit.btn_tab(t, j == i, UiKit.YELLOW,
				UiKit.fit_size(UiKit.font_bold(), t.text, t.size.x - 24.0, 28), 16, false)
	for c: Dictionary in _gacha_cols:
		(c.col as Control).visible = _gacha_tabs.is_empty() or int(c.mode) == modes[i]


## 열(카드) 하나 — 피그마 크기(SHOP_COL)로 짓고 `s`배로 줄이거나 키운다.
## mode(GACHA_*)가 그 열의 풀·값·재화를 정한다.
func _build_gacha_col(parent: Control, mode: int, at: Vector2, s: float) -> void:
	var idx := mode
	var col := Control.new()
	col.position = at
	col.size = SHOP_COL
	col.scale = Vector2(s, s)
	col.draw.connect(func() -> void:
		if UiKit.jelly_on() and vh > vw and UiKit.rimmed():
			# 세로 블록 스킨: 테를 열 바깥에 그린다 — 배치(_build_gacha)가 card_rim 만큼 자리를 비워 두고,
			# 안에 그리면 뽑기 버튼 아래 두께가 테를 덮었다 (2026-12-05 UI 전체 점검)
			col.draw_style_box(UiKit.skin_card(), Rect2(Vector2.ZERO, col.size))
		elif UiKit.jelly_on():
			UiKit.draw_jelly(col, "glass_panel", Rect2(Vector2.ZERO, col.size), false, 44.0)
		else:
			UiKit.round_rect(col, Rect2(Vector2.ZERO, col.size), UiKit.WHITE, 24))
	parent.add_child(col)
	var area := Rect2(SHOP_PAD, SHOP_PAD, SHOP_COL.x - SHOP_PAD * 2.0, SHOP_AREA_H)
	# 기계 판 — 판 밖으로 나가는 기계(선택 열)는 판 아래 변에서 잘린다.
	var panel := Control.new()
	panel.position = area.position
	panel.size = Vector2(area.size.x,
			SHOP_PICK_PANEL_H if mode == GameState.GACHA_PICK else area.size.y)
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(func() -> void: _draw_gacha_panel(panel, mode))
	col.add_child(panel)
	var mach_r: Rect2 = GACHA_MACHINE_RECT[mode]
	var machine := Control.new()
	machine.position = mach_r.position
	machine.size = mach_r.size
	machine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	machine.draw.connect(func() -> void: _draw_machine(machine, mode))
	panel.add_child(machine)
	# 열 번호(mode) 자리에 넣는다 — 장비 열(3)은 캔 열(2) 없이 지어지므로 append 로는 자리가 어긋난다.
	if _gacha_machines.size() <= mode:
		_gacha_machines.resize(mode + 1)
		_gacha_rigs.resize(mode + 1)
	_gacha_machines[mode] = machine
	_gacha_rigs[mode] = GachaMachine.new(mode)
	if mode == GameState.GACHA_CAN:
		# 피그마 고급 열에는 고르기 줄이 없다 — 기계 판을 누르면 유니크 냥이를 고른다.
		var pick_b := Button.new()
		pick_b.flat = true
		pick_b.focus_mode = Control.FOCUS_NONE
		pick_b.position = panel.position
		pick_b.size = panel.size
		for st in ["normal", "hover", "pressed", "focus"]:
			pick_b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		pick_b.pressed.connect(func() -> void:
			Sfx.play("click")
			_open_gacha_can())
		col.add_child(pick_b)
	if mode == GameState.GACHA_PICK:
		# 이번 주 픽업 냥이 + 다음 주 냥이 (기계 판 아래 자리, 플레이어가 고르지 않는다).
		var week := Control.new()
		week.position = Vector2(area.position.x + 17.0, area.position.y + SHOP_PICK_PANEL_H + 10.0)
		week.size = Vector2(508.0, area.size.y - SHOP_PICK_PANEL_H - 10.0)
		_gacha_week = week
		week.mouse_filter = Control.MOUSE_FILTER_IGNORE
		week.draw.connect(func() -> void: _draw_gacha_week(week))
		col.add_child(week)
		# 남은 기간 게이지·분 단위 글자가 흐르도록 30초마다 다시 그린다.
		var tick := Timer.new()
		tick.wait_time = 30.0
		tick.autostart = true
		tick.timeout.connect(week.queue_redraw)
		week.add_child(tick)
	# 개수 스테퍼 (피그마 btn_combo) — [최소|◀  n  ▶|최대]가 한 줄로 이어 붙는다.
	var side := 100.0
	var qty := 211.0
	var arrow := 61.0
	var face_h := 53.0  # + 두께 7 = 60
	var sx := (SHOP_COL.x - (side * 2.0 + qty + 16.0)) / 2.0
	var steps: Array[Button] = []
	var min_b := _gacha_step_btn(tr("SHOP_GACHA_MIN"), Rect2(sx, SHOP_STEP_Y, side, face_h),
			[16, 0, 0, 16])
	min_b.pressed.connect(func() -> void: _set_gacha_count(idx, 1))
	col.add_child(min_b)
	steps.append(min_b)
	var qx := sx + side + 8.0
	var qty_bg := Control.new()
	qty_bg.position = Vector2(qx, SHOP_STEP_Y)
	qty_bg.size = Vector2(qty, face_h + 7.0)
	qty_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty_bg.draw.connect(func() -> void:
		if UiKit.jelly_on():
			UiKit.draw_jelly(qty_bg, "field_cream", Rect2(arrow - 6.0, 0.0, qty - arrow * 2.0 + 12.0,
					qty_bg.size.y), false, 22.0)
		else:
			UiKit.round_rect(qty_bg, Rect2(Vector2.ZERO, qty_bg.size), Color("f4f2eb"), 16))
	col.add_child(qty_bg)
	var dec := _gacha_step_btn("", Rect2(qx, SHOP_STEP_Y, arrow, face_h), [16, 0, 0, 16],
			"ic_step_l.svg")
	dec.pressed.connect(func() -> void: _set_gacha_count(idx, _gacha_n[idx] - 1))
	col.add_child(dec)
	steps.append(dec)
	var count := Label.new()
	count.position = Vector2(qx + arrow, SHOP_STEP_Y)
	count.size = Vector2(qty - arrow * 2.0, face_h + 7.0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiKit.label(count, 26, INK)  # 칸 높이 60 안 — 글자 배율 뒤 31 (2026-12-11)
	col.add_child(count)
	var inc := _gacha_step_btn("", Rect2(qx + qty - arrow, SHOP_STEP_Y, arrow, face_h),
			[0, 16, 16, 0], "ic_step_r.svg")
	inc.pressed.connect(func() -> void: _set_gacha_count(idx, _gacha_n[idx] + 1))
	col.add_child(inc)
	steps.append(inc)
	var max_b := _gacha_step_btn(tr("SHOP_GACHA_MAX"),
			Rect2(qx + qty + 8.0, SHOP_STEP_Y, side, face_h), [0, 16, 16, 0])
	max_b.pressed.connect(func() -> void:
		_set_gacha_count(idx, _gacha_max_draws(mode)))
	col.add_child(max_b)
	steps.append(max_b)
	# 뽑기 버튼 (피그마 btn_option) — 글자와 값 알약은 얼굴 Control이 직접 그린다.
	var draw_b := Button.new()
	draw_b.position = Vector2(SHOP_PAD, SHOP_DRAW_Y)
	if UiKit.jelly_on() and UiKit.skin_opt("studs"):
		draw_b.position.y += 30.0  # 블록 스킨: 돌기가 스테퍼 아래 두께에 박히지 않게 (2026-12-04, 12-05 12 → 30)
	draw_b.size = Vector2(SHOP_COL.x - SHOP_PAD * 2.0, 84.0)
	_style_draw_btn(draw_b, false)
	draw_b.text = ""
	draw_b.pressed.connect(func() -> void: _on_gacha(idx))
	col.add_child(draw_b)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void: _draw_gacha_draw_btn(face, mode))
	draw_b.add_child(face)
	# 확률 보기 — 기계 판 왼쪽 위. 일반 뽑기는 "포함 냥이"(그림 격자, 2026-12-07).
	var odds_b := Button.new()
	var cats_list := mode == GameState.GACHA_RANDOM or mode == GameState.GACHA_GEAR
	odds_b.text = tr("ODDS_BTN_GEARS" if mode == GameState.GACHA_GEAR
			else ("ODDS_BTN_CATS" if cats_list else "ODDS_BTN"))
	odds_b.position = area.position + Vector2(14.0, 14.0)
	odds_b.size = Vector2(140.0 if cats_list else 104.0, 48.0)
	odds_b.focus_mode = Control.FOCUS_NONE
	UiKit.grow_hit(odds_b)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	UiKit.style_button(odds_b, UiKit.WHITE, Color("888888"), Color.BLACK, 20, 14, true, 3, 5)
	odds_b.pressed.connect(func() -> void:
		Sfx.play("click")
		_odds.open(mode))
	col.add_child(odds_b)
	if mode == GameState.GACHA_RANDOM or mode == GameState.GACHA_GEAR:
		# 매일 무료 뽑기 (2026-12-13 원더): 캐릭터 10장 · 장비 1장, 광고 보고(VIP는 광고 없이) 하루 한 번.
		var place := Bm.FREE_GEAR if mode == GameState.GACHA_GEAR else Bm.FREE_GACHA
		var fb := BmUi.ad_button(22)
		fb.size = Vector2(330.0, 48.0)
		fb.position = Vector2((SHOP_COL.x - 330.0) / 2.0, area.end.y - 48.0 - 12.0)
		fb.pressed.connect(func() -> void: _on_free_gacha(place))
		col.add_child(fb)
		UiKit.grow_hit(fb)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
		if mode == GameState.GACHA_GEAR:
			_free_gear_btn = fb
		else:
			_free_btn = fb
		# 광고가 불러와지면(준비 중 → 누를 수 있음) 버튼이 바뀌도록 1초마다 다시 칠한다.
		var tick := Timer.new()
		tick.wait_time = 1.0
		tick.autostart = true
		tick.timeout.connect(func() -> void:
			if fb.is_visible_in_tree():
				_refresh_free_btn())
		col.add_child(tick)
	var bulk: Array = []
	if vh > vw and mode != GameState.GACHA_CAN:
		bulk = _build_gacha_bulk(col, mode, steps, qty_bg, count, draw_b)
		_lay_gacha_mock(col, mode, panel, odds_b)
	_gacha_cols.append({"mode": mode, "col": col, "count": count, "face": face,
			"panel": panel, "machine": machine, "draw": draw_b, "steps": steps, "bulk": bulk})


## 세로 화면 (2026-12-13 원더 "UI·아트 개선안 모두 적용", docs/systems/gacha.md 2절):
## 개수 스테퍼 자리 = `나오는 냥이(장비)` 얼굴 줄, 뽑기 버튼 하나 = [1회][n회] 두 버튼(n = 남은 자리, 최대 10).
## 두 버튼은 _gacha_n 을 그 수로 맞춘 뒤 같은 _on_gacha 를 부른다 — 값·지급 규칙은 그대로다.
func _build_gacha_bulk(col: Control, mode: int, steps: Array, qty_bg: Control, count: Label,
		draw_b: Button) -> Array:
	for b: Button in steps:
		b.visible = false
	qty_bg.visible = false
	count.visible = false
	draw_b.visible = false
	var strip := Control.new()
	strip.position = Vector2(SHOP_PAD, SHOP_STEP_Y - 6.0)
	strip.size = Vector2(SHOP_COL.x - SHOP_PAD * 2.0, 72.0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(func() -> void: _draw_gacha_strip(strip, mode))
	strip.set_meta("gacha_strip", true)
	col.add_child(strip)
	var out: Array = []
	var gap := 16.0
	var w := (SHOP_COL.x - SHOP_PAD * 2.0 - gap) / 2.0
	for i in 2:
		var b := Button.new()
		b.position = Vector2(SHOP_PAD + i * (w + gap), draw_b.position.y)
		b.size = Vector2(w, draw_b.size.y)
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("gacha_bulk", i)
		_style_draw_btn(b, false)
		if i == 1:
			UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, INK, 26, 16, true, 3, 7)
		var big := i == 1
		b.pressed.connect(func() -> void:
			var n := _gacha_bulk_n(mode) if big else 1
			_gacha_n[mode] = n
			_on_gacha(mode))
		var face := Control.new()
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func() -> void: _draw_gacha_bulk_face(face, mode, big))
		b.add_child(face)
		col.add_child(b)
		out.append(b)
	return out


## 2026-12-13 2차 (원더 "시안이랑 맞게"): 세로 열 짜임 = 위 `캐릭터 뽑기` 제목 + 오른쪽 `확률 보기` → `나오는 냥이`
## 칸 줄 → 기계 판(0.82배로 줄여 가운데, 무료 뽑기는 판 왼쪽 위) → 아래 큰 [1회][n회] 두 버튼.
const MOCK_STRIP_Y := 92.0
const MOCK_STRIP_H := 112.0
const MOCK_BTN_H := 132.0
const MOCK_K := 0.8


func _lay_gacha_mock(col: Control, mode: int, panel: Control, odds_b: Button) -> void:
	var head := Control.new()
	head.position = Vector2(SHOP_PAD, SHOP_PAD)
	head.size = Vector2(SHOP_COL.x - SHOP_PAD * 2.0 - 170.0, 56.0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.draw.connect(func() -> void:
		UiKit.text(head, _gacha_tab_name(mode), Vector2(4.0, 40.0), 32, UiKit.TEXT, true, 0, head.size.x))
	col.add_child(head)
	odds_b.text = tr("ODDS_BTN_SEE")
	odds_b.size = Vector2(150.0, 52.0)
	odds_b.position = Vector2(SHOP_COL.x - SHOP_PAD - 150.0, SHOP_PAD + 2.0)
	# 칸 줄 (_build_gacha_bulk 가 지은 strip 을 위로)
	for c in col.get_children():
		if c.has_meta("gacha_strip"):
			c.position = Vector2(SHOP_PAD, MOCK_STRIP_Y)
			c.size = Vector2(SHOP_COL.x - SHOP_PAD * 2.0, MOCK_STRIP_H)
	# 기계 판 · 픽업 칸 — 칸 줄 아래부터 버튼 위까지에 MOCK_K 배로
	var y0 := MOCK_STRIP_Y + MOCK_STRIP_H + 12.0
	var cx := SHOP_COL.x / 2.0
	var area_y := SHOP_PAD
	var movers: Array[Control] = [panel]
	if mode == GameState.GACHA_PICK and _gacha_week != null:
		movers.append(_gacha_week)
	for n in movers:
		n.scale = Vector2(MOCK_K, MOCK_K)
		n.position = Vector2(cx + (n.position.x - cx) * MOCK_K, y0 + (n.position.y - area_y) * MOCK_K)
	var fb: Button = _free_gear_btn if mode == GameState.GACHA_GEAR else \
			(_free_btn if mode == GameState.GACHA_RANDOM else null)
	if fb != null:
		fb.size = Vector2(250.0, 48.0)
		fb.position = panel.position + Vector2(10.0, 10.0)
	# 큰 두 버튼
	var by := SHOP_COL.y - SHOP_PAD - MOCK_BTN_H
	var gap := 18.0
	var w := (SHOP_COL.x - SHOP_PAD * 2.0 - gap) / 2.0
	var i := 0
	for c in col.get_children():
		if c.has_meta("gacha_bulk"):
			c.position = Vector2(SHOP_PAD + i * (w + gap), by)
			c.size = Vector2(w, MOCK_BTN_H)
			i += 1


## 여러 장 버튼의 장수 — 남은 자리(최대 10).
func _gacha_bulk_n(mode: int) -> int:
	return _gacha_cap(mode)


## [1회 ● 30] / [10회 ● 250] — 위에 `n회`, 아래 값 알약. 여러 장이 낱장보다 싸면 오른쪽 위 `할인` 띠.
func _draw_gacha_bulk_face(ci: Control, mode: int, big: bool) -> void:
	var w := ci.size.x
	if _gacha_sold_out(mode):
		UiKit.text(ci, tr("SHOP_GACHA_SOLD_OUT"), Vector2(w / 2.0, ci.size.y / 2.0 + 9.0), 24, UiKit.WHITE, true, 1,
				w - 20.0)
		return
	var n := _gacha_bulk_n(mode) if big else 1
	if big and n <= 1:
		UiKit.text(ci, tr("GACHA_LAST_ONE"), Vector2(w / 2.0, ci.size.y / 2.0 + 9.0), 22, INK, true, 1, w - 20.0)
		return
	var cans_mode := GameState.gacha_uses_cans(mode)
	var price := _gacha_price(n, mode)
	var purse: int = GameState.cans if cans_mode else GameState.gold
	var label := tr("GACHA_N_TIMES").format({"n": n})
	var price_s := UiKit.commas(price)
	var h := ci.size.y
	if h >= 110.0:  # 시안 큰 버튼: 위 `n회` 크게, 아래 재화 그림 + 값
		UiKit.text(ci, label, Vector2(w / 2.0, h * 0.44), 36, INK, true, 1, w - 20.0)
		var pw := UiKit.text_width(price_s, 24, true)
		var px := (w - (34.0 + 6.0 + pw)) / 2.0
		var ic := Vector2(px + 17.0, h * 0.68)
		if cans_mode:
			UiKit.can_icon(ci, ic, 34.0)
		else:
			UiKit.coin_icon(ci, ic, 34.0)
		UiKit.text(ci, price_s, Vector2(px + 40.0, h * 0.68 + 9.0), 24,
				INK if purse >= price else UiKit.RED_DEEP, true)
	else:
		var pill_w := 8.0 + 30.0 + 6.0 + UiKit.text_width(price_s, 22, true) + 12.0
		var lw := UiKit.text_width(label, 24, true)
		var x := (w - (lw + 8.0 + pill_w)) / 2.0
		var cy := ci.size.y / 2.0
		UiKit.text(ci, label, Vector2(x, cy + 9.0), 24, INK, true)
		var pill := Rect2(x + lw + 8.0, cy - 19.0, pill_w, 38.0)
		UiKit.round_rect(ci, pill, Color(0, 0, 0, 0.6), 19)
		var ic2 := pill.position + Vector2(8.0 + 15.0, 19.0)
		if cans_mode:
			UiKit.can_icon(ci, ic2, 30.0)
		else:
			UiKit.coin_icon(ci, ic2, 30.0)
		UiKit.text(ci, price_s, pill.position + Vector2(8.0 + 30.0 + 6.0, 27.0), 22,
				UiKit.WHITE if purse >= price else Color("ffb3b3"), true)
	if big and price < _gacha_price(1, mode) * n:
		var off := roundi(100.0 - 100.0 * price / float(_gacha_price(1, mode) * n))
		var tag := tr("GACHA_SALE").format({"n": off})
		var fs := 16
		var tw := UiKit.text_width(tag, fs, true) + 20.0
		# 글자 단계(2026-12-19)로 알약이 커지면 위로만 키운다 — 글자가 버튼 테를 밟지 않게 알약은 버튼 윗변에 얹는다(세로)
		var ph := maxf(30.0, UiKit.fs(fs) * 1.3)
		# pill() 은 커진 만큼 위아래로 반씩 늘리므로 그 반을 되돌려 알약 윗변을 -ph+6 에 둔다
		var py := -18.0 if UiKit.text_k == 1.0 else -ph + 6.0 + (ph - 30.0) * 0.5
		UiKit.pill(ci, tag, Vector2(w - tw - 6.0, py), 30.0, fs, UiKit.WHITE, UiKit.RED, true, 10.0, 3)


## 얼굴 줄 — `나오는 냥이` 글자 + 그 뽑기에서 나올 수 있는 냥이(장비) 얼굴, 넘치면 `+n`.
func _draw_gacha_strip(ci: Control, mode: int) -> void:
	var ids: Array = []
	var gear := mode == GameState.GACHA_GEAR
	if gear:
		ids = GameState.weapon_pool()
	else:
		ids = GameState.gacha_pool(mode)
	# 시안(2026-12-13 2차): 위 한 줄 `이 뽑기에서 나오는 냥이`, 아래 회색 칸 줄
	var week := not gear and mode == GameState.GACHA_RANDOM and GameState.weekly_gacha_on()
	var head := tr("GACHA_STRIP_GEARS" if gear else ("GACHA_STRIP_WEEK" if week else "GACHA_STRIP_CATS"))
	var left_w := 0.0
	if week:  # 주간 냥이 (2026-12-13 원더): 오른쪽에 바뀌기까지 남은 시간
		var sec := GameState.pickup_left_sec()
		var left_s := tr("GACHA_WEEK_LEFT" if sec >= 86400 else "GACHA_WEEK_LEFT_H").format(
				{"d": sec / 86400, "h": maxi((sec % 86400) / 3600, 1 if sec < 3600 else 0)})
		left_w = UiKit.text_width(left_s, 18, true) + 12.0
		UiKit.text(ci, left_s, Vector2(ci.size.x - 4.0, 24.0), 18, UiKit.MUTED, true, 2)
	UiKit.text(ci, head, Vector2(4.0, 24.0), 20, UiKit.MUTED, true, 0, ci.size.x - left_w)
	var d := ci.size.y - 40.0
	var step := d + 8.0
	var room := int((ci.size.x + 8.0) / step)
	var show := mini(ids.size(), room)
	if ids.size() > room:
		show = room - 1
	for i in show:
		var r := Rect2(i * step, 36.0, d, d)
		UiKit.round_rect(ci, Rect2(r.position + Vector2(0.0, 4.0), r.size), Color("a9a39c"), 12)
		UiKit.round_rect(ci, r, Color("d9d4ce"), 12)
		UiKit.round_rect(ci, r.grow(-5.0), UiKit.WHITE, 9)
		var id: String = ids[i]
		if gear:
			UiKit.draw_tex(ci, str(Weapons.ICON[id]), r.grow(-9.0))
		else:
			var k := d / 1.9
			Player.paint_cat(ci, Vector2(r.get_center().x, r.position.y + d * 0.62), k, 0.0, true, false,
					GameState.cat_skin(id))
	if ids.size() > show:
		var r := Rect2(show * step, 36.0, d, d)
		UiKit.round_rect(ci, r, Color("d9d4ce"), 12)
		UiKit.text(ci, "+%d" % (ids.size() - show), Vector2(r.get_center().x, r.get_center().y + 8.0), 22,
				UiKit.TEXT, true, 1, d)


## 스테퍼 조각 하나 — 흰 얼굴 + 잉크 테 3 + 회색 두께 7. corners = [tl, tr, br, bl].
func _gacha_step_btn(label: String, r: Rect2, corners: Array, icon := "") -> Button:
	var b := Button.new()
	b.text = label
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	UiKit.style_button(b, UiKit.WHITE, Color("888888") if icon == "" else Color("898989"),
			Color.BLACK, 24, 16, true, 3, 7)
	UiKit.btn_corners(b, corners[0], corners[1], corners[2], corners[3])
	if UiKit.jelly_on():  # 시안 B: 최소 = 초록, ◀▶ = 파랑, 최대 = 빨강 젤리 (따로 떨어진 알약)
		var face: Color = Color("5ab8ff") if icon != "" else (UiKit.GREEN if corners[0] > 0 else UiKit.RED)
		UiKit.style_button(b, face, face.darkened(0.3), Color.BLACK, 24, 16, true, 3, 7)
	if icon != "":
		var ic := Control.new()
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.draw.connect(func() -> void:
			UiKit.draw_tex(ic, icon, Rect2((ic.size - Vector2(30.0, 30.0)) / 2.0,
					Vector2(30.0, 30.0)),
					Color(1, 1, 1, 0.35) if b.disabled else Color.WHITE))
		b.add_child(ic)
	return b


## 뽑기 버튼은 셋 다 초록 + 잉크 테 3 + 진초록 두께 7 (피그마 btn_option). 품절이면 회색.
func _style_draw_btn(b: Button, sold_out: bool) -> void:
	if sold_out:
		UiKit.style_button(b, Color("9a9a9a"), Color("6d6a74"), UiKit.WHITE, 26, 16, true, 3, 7)
	else:
		UiKit.style_button(b, UiKit.GREEN, UiKit.GREEN_DEEP, INK, 26, 16, true, 3, 7)


## 기계 판 — 회색(고급 열은 연보라) 둥근 판. 기계 그림은 자식 Control이 그린다.
func _draw_gacha_panel(ci: Control, mode: int) -> void:
	var can_col := mode == GameState.GACHA_CAN
	# 세로(터치)는 올릴 마우스가 없다 — 펼친 열은 늘 빛살 판이다.
	if mode == _gacha_hover or not _gacha_tabs.is_empty():
		_draw_gacha_panel_hover(ci, mode)
	else:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size),
				UiKit.LAVENDER if can_col else Color("f0f0f0"), 20)
	# 바닥 그림자 — 기계가 판 위에 떠 보이지 않게.
	var mach: Rect2 = GACHA_MACHINE_RECT[mode]
	if mach.end.y < ci.size.y:
		GachaShow.oval(ci, Vector2(mach.get_center().x, mach.end.y - 5.0),
				Vector2(mach.size.x * 0.56, 17.0), Color(UiKit.INK, 0.13))


## 피그마 UI kit "Component 24" 호버 판 (일반_호버 · 선택뽑기_호버 · 고급_호버):
## 열마다 연한 바탕색 + 기계 뒤에서 퍼지는 밝은 햇살 + 아래쪽 은은한 빛.
const GACHA_HOVER_BG := [Color("d0f5ff"), Color("ffd8d8"), Color("cbc4ff")]
const GACHA_HOVER_RAYS := 16


func _draw_gacha_panel_hover(ci: Control, mode: int) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	UiKit.round_rect(ci, r, GACHA_HOVER_BG[clampi(mode, 0, 2)], 20)
	var clip := _round_rect_poly(r, 20.0)
	var c := Vector2(r.size.x * 0.5, r.size.y * 0.55)
	var reach := r.size.length()
	var step := TAU / float(GACHA_HOVER_RAYS)
	var ray_col := Color(1, 1, 1, 0.32)
	for i in GACHA_HOVER_RAYS:
		if i % 2 == 1:
			continue
		var a0 := step * float(i)
		var tri := PackedVector2Array([c, c + Vector2.from_angle(a0) * reach,
				c + Vector2.from_angle(a0 + step) * reach])
		for poly: PackedVector2Array in Geometry2D.intersect_polygons(tri, clip):
			ci.draw_colored_polygon(poly, ray_col)
	# 아래 가운데가 가장 밝다.
	var glow := Vector2(r.size.x * 0.5, r.size.y * 0.8)
	for k in 5:
		var rad := r.size.x * (0.42 - 0.07 * float(k))
		var disc := PackedVector2Array()
		for j in 32:
			disc.append(glow + Vector2.from_angle(TAU * float(j) / 32.0) * rad)
		for poly: PackedVector2Array in Geometry2D.intersect_polygons(disc, clip):
			ci.draw_colored_polygon(poly, Color(1, 1, 1, 0.07))


## 둥근 사각형을 다각형으로 (햇살을 판 모서리에 맞춰 자를 때 쓴다).
static func _round_rect_poly(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), 0.5],
			[r.position + Vector2(rad, rad), 1.0], [Vector2(r.end.x - rad, r.position.y + rad), 1.5]]
	for cn: Array in corners:
		for j in 7:
			var a := PI * (float(cn[1]) + 0.5 * float(j) / 6.0)
			pts.append((cn[0] as Vector2) + Vector2.from_angle(a) * rad)
	return pts


## 마우스가 올라간 뽑기 열을 찾아 판을 다시 그린다. 팝업(선택·결과)이 떠 있으면 호버 없음.
func _update_gacha_hover() -> void:
	var h := -1
	var blocked := (_gacha_show != null and _gacha_show.visible) \
			or (_gacha_result != null and _gacha_result.visible) \
			or (_gacha_pick_ui != null and _gacha_pick_ui.is_visible_in_tree()) \
			or (_gacha_can_ui != null and _gacha_can_ui.is_visible_in_tree())
	if not blocked:
		for c: Dictionary in _gacha_cols:
			var col: Control = c.col
			if col.is_visible_in_tree() \
					and Rect2(Vector2.ZERO, col.size).has_point(col.get_local_mouse_position()):
				h = int(c.mode)
				break
	if h == _gacha_hover:
		return
	_gacha_hover = h
	if h >= 0 and _gacha_tabs.is_empty():
		_gacha_rigs[h].kick(0.45)
	for c: Dictionary in _gacha_cols:
		(c.panel as Control).queue_redraw()


## 선택 열의 픽업 냥이 판 — 위: 왼쪽 큰 노란 카드 = 이번 주(냥이 · 이름 · 확률 · 키캡 진행),
## 오른쪽 회색 카드 = 다음 주 냥이. 아래: 이번 주 남은 기간 게이지(꽉 참 = 막 바뀜, 빔 = 곧 바뀜)
## + "3일 4시간 12분 남음". 남은 초는 GameState.pickup_left_sec().
func _draw_gacha_week(ci: Control) -> void:
	var gauge_h := 40.0
	var h := ci.size.y - gauge_h - 10.0
	var gap := 12.0
	var now_w := (ci.size.x - gap) * 0.64
	var now_r := Rect2(0.0, 0.0, now_w, h)
	var next_r := Rect2(now_w + gap, 0.0, ci.size.x - now_w - gap, h)
	var now_id := GameState.pickup_cat()
	var next_id := GameState.pickup_cat(1)
	UiKit.round_rect(ci, now_r, Color("ffcd03"), 16)
	UiKit.round_rect(ci, next_r, Color("eeeeee"), 16)
	if now_id != "":
		var side := h - 16.0
		var cat_r := Rect2(now_r.position + Vector2(8.0, 8.0), Vector2(side, side))
		var fit := _fit_cat(cat_r)
		Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false, GameState.cat_skin(now_id))
		var tx := cat_r.end.x + 8.0
		var tw := now_r.end.x - tx - 10.0
		UiKit.text(ci, tr("SHOP_PICKUP_NOW"), Vector2(tx, 28.0), 18, Color("4e3f00"), true, 0, tw)
		UiKit.text(ci, tr(str(GameState.get_cat(now_id).name)), Vector2(tx, 62.0), 28, INK,
				true, 0, tw)
		var done: bool = not GameState.can_pick_gacha(now_id)
		var line := tr("SHOP_PICKUP_DONE") if done else "%s · %s" % [
				tr("SHOP_PICKUP_RATE").format(
				{"p": int(round(GameState.PICKUP_RATE * 100.0))}),
				_copies_text(now_id)]
		UiKit.text(ci, line, Vector2(tx, 96.0), 18, Color("4e3f00"), true, 0, tw)
	UiKit.text(ci, tr("SHOP_PICKUP_NEXT"), Vector2(next_r.get_center().x, 24.0), 17,
			Color("555555"), true, 1, next_r.size.x - 16.0)
	if next_id != "":
		var cat_r2 := Rect2(next_r.position.x + (next_r.size.x - 60.0) / 2.0, 30.0, 60.0, 56.0)
		var fit2 := _fit_cat(cat_r2)
		Player.paint_cat(ci, fit2[1], fit2[0], 0.0, true, false, GameState.cat_skin(next_id))
		UiKit.text(ci, tr(str(GameState.get_cat(next_id).name)),
				Vector2(next_r.get_center().x, h - 10.0), 18, INK, true, 1, next_r.size.x - 16.0)
	# 남은 기간 게이지
	var left := GameState.pickup_left_sec()
	var frac := clampf(float(left) / float(preload("res://core/scripts/service_plan.gd").length(Ranks.week_id())), 0.0, 1.0)
	var g := Rect2(0.0, h + 10.0, ci.size.x, gauge_h)
	UiKit.round_rect(ci, g, Color("ece6d6"), int(gauge_h / 2.0))
	var inner := g.grow(-4.0)
	if frac > 0.0:
		var fw := maxf(inner.size.y, inner.size.x * frac)
		UiKit.round_rect(ci, Rect2(inner.position, Vector2(fw, inner.size.y)),
				Color("ff8a6a") if frac < 1.0 / 7.0 else Color("ffcd03"), int(inner.size.y / 2.0))
	# 하루 눈금 6줄 — 칸 하나 = 하루.
	for i in range(1, 7):
		var x := inner.position.x + inner.size.x * i / 7.0
		ci.draw_line(Vector2(x, inner.position.y + 6.0), Vector2(x, inner.end.y - 6.0),
				Color(INK, 0.18), 2.0)
	var d := left / 86400
	var hr := (left % 86400) / 3600
	var m := (left % 3600) / 60
	UiKit.text(ci, tr("SHOP_PICKUP_LEFT").format({"d": d, "h": hr, "m": m}),
			Vector2(g.get_center().x, g.get_center().y + 7.0), 19, INK, true, 1,
			g.size.x - 20.0)


## 뽑기 버튼 얼굴 — "일반 뽑기" + 반투명 검은 값 알약(코인/캔 + 값). 재화가 모자라면 값이 붉다.
func _draw_gacha_draw_btn(ci: Control, mode: int) -> void:
	var cans_mode := GameState.gacha_uses_cans(mode)  # 선택 뽑기는 캔으로 산다
	var n: int = _gacha_n[mode]
	var price: int = _gacha_price(n, mode)
	var w := ci.size.x
	var cy := ci.size.y / 2.0
	if _gacha_sold_out(mode):
		UiKit.text(ci, tr("SHOP_GACHA_SOLD_OUT"), Vector2(w / 2.0, cy + 9.0), 26,
				UiKit.WHITE, true, 1, w - 40.0)
		return
	var label := _gacha_tab_name(mode)
	var purse: int = GameState.cans if cans_mode else GameState.gold
	var ok := purse >= price
	var price_s := UiKit.commas(price)
	var icon_w := 38.0 if cans_mode else 32.0
	var pill_w := 8.0 + icon_w + 8.0 + UiKit.text_width(price_s, 24, true) + 12.0
	var lfs := UiKit.fs(26)  # 피그마 7 Bold
	var lw := UiKit.font_heavy().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x
	var x := (w - (lw + 8.0 + pill_w)) / 2.0
	ci.draw_string(UiKit.font_heavy(), Vector2(x, cy + 9.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1,
			lfs, INK)
	var pill := Rect2(x + lw + 8.0, cy - 20.0, pill_w, 40.0)
	UiKit.round_rect(ci, pill, Color(0, 0, 0, 0.6), 20)
	var ic := pill.position + Vector2(8.0 + icon_w / 2.0, 20.0)
	if cans_mode:
		UiKit.can_icon(ci, ic, 32.0)
	else:
		UiKit.coin_icon(ci, ic, 32.0)
	UiKit.text(ci, price_s, pill.position + Vector2(8.0 + icon_w + 8.0, 29.0), 24,
			UiKit.WHITE if ok else Color("ffb3b3"), true)


func _set_gacha_count(idx: int, n: int) -> void:
	n = clampi(n, 1, _gacha_cap(idx))
	if n == _gacha_n[idx]:
		Sfx.play("error")
		return
	_gacha_n[idx] = n
	Sfx.play("click")
	_refresh_gacha()


# --- 선택 뽑기 냥이 고르기 ------------------------------------------------------


## 뽑기에 걸 냥이를 고르는 팝업 (피그마 `선택뽑기 캐릭터` 93:5148, 1000×850):
## 제목 + 우상단 ✕ · 노란 판(설명 한 줄 + 한 줄 5칸 냥이 카드 격자, 오른쪽 흰 스크롤 바) ·
## "선택한 냥이 n / 5" 알약 · 고른 냥이 카드 줄 · [초기화][저장]. 캔 열은 같은 틀에 유니크 냥이만, 1칸.
func _build_gacha_pick_ui(can_mode: bool) -> void:
	var close_fn := func() -> void:
		if can_mode:
			_close_gacha_can()
		else:
			_close_gacha_pick()
	var ui := _make_overlay(
			tr("SHOP_GACHA_CAN_TITLE") if can_mode else tr("SHOP_GACHA_PICK_TITLE"),
			close_fn, Vector2(minf(vw - 80.0, PICK_POP.x),
			# 세로 화면은 남는 높이만큼 키워 격자를 더 많이 보여 준다 (아래 줄·버튼 자리는 그대로).
			minf(vh - 100.0, PICK_POP.y) if vw >= vh else minf(vh - 360.0, 1400.0)))
	if can_mode:
		_gacha_can_ui = ui
	else:
		_gacha_pick_ui = ui
	var card: Control = ui.get_meta("card")
	var pw := card.size.x
	var ph := card.size.y
	var inner := pw - 80.0
	# ✕ (피그마 btn-primary 68×68 + 회색 두께 5) — 머리 줄 오른쪽 끝.
	var close := Button.new()
	close.position = Vector2(pw - 40.0 - 68.0, 40.0)
	close.size = Vector2(68.0, 68.0)
	close.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		close.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var close_face := Control.new()
	close_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	close_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_face.draw.connect(func() -> void:
		var down := 3.0 if close.button_pressed else 0.0
		UiKit.round_rect(close_face, Rect2(0.0, 5.0, 68.0, 68.0), Color("898989"), 20)
		UiKit.draw_tex(close_face, "ic_close_btn.svg", Rect2(0.0, down, 68.0, 68.0)))
	close.add_child(close_face)
	close.button_down.connect(func() -> void: close_face.queue_redraw())
	close.button_up.connect(func() -> void: close_face.queue_redraw())
	close.pressed.connect(func() -> void:
		Sfx.play("click")
		close_fn.call())
	card.add_child(close)
	# 아래에서부터: 버튼 줄(78) · 20 · 고른 냥이 줄(170) · 8 · 알약(40) · 20 · 노란 판.
	var btn_y := ph - 40.0 - 78.0
	var row_y := btn_y - 20.0 - PICK_ROW_H
	var pill_y := row_y - 8.0 - 40.0
	var board_y := 40.0 + 73.0 + 20.0
	var board := Rect2(40.0, board_y, inner, pill_y - 20.0 - board_y)
	var board_c := Control.new()
	board_c.position = board.position
	board_c.size = board.size
	board_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_c.draw.connect(func() -> void:
		UiKit.round_rect(board_c, Rect2(Vector2.ZERO, board_c.size), UiKit.TRAY, 10)
		UiKit.text(board_c, tr("SHOP_GACHA_CAN_DESC") if can_mode
				else tr("SHOP_GACHA_PICK_DESC").format({"n": GameState.GACHA_PICK_SIZE}),
				Vector2(board_c.size.x / 2.0, 20.0 + 22.0), 22, Color.BLACK, false, 1,
				board_c.size.x - 40.0))
	card.add_child(board_c)
	# 격자 + 오른쪽 흰 스크롤 바 (판 안쪽 여백: 왼 20 · 오른 10 · 위아래 20, 설명 줄 아래 20).
	var scroll := ScrollContainer.new()
	scroll.position = board.position + Vector2(20.0, 20.0 + 27.0 + 20.0)
	scroll.size = Vector2(board.size.x - 30.0, board.size.y - 20.0 - 27.0 - 20.0 - 20.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO  # 다 들어가면 바를 숨긴다
	_style_pick_scrollbar(scroll.get_v_scroll_bar())
	card.add_child(scroll)
	var grid := Control.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var cats: Array = []
	for cat in GameState.design_cats():
		if not can_mode:  # 캔(고급) 열은 걸 냥이가 없다 — 유니크 냥이 제거 (2026-12-03)
			cats.append(cat)
	var grid_w := scroll.size.x - 18.0 - 20.0
	var cols := 5
	var chip := Vector2((grid_w - 16.0 * (cols - 1)) / cols, PICK_CHIP_H)
	var rows := int(ceilf(cats.size() / float(cols)))
	grid.custom_minimum_size = Vector2(grid_w, rows * (chip.y + 20.0) - 20.0)
	for i in cats.size():
		var cat: Dictionary = cats[i]
		var b := Button.new()
		b.position = Vector2((i % cols) * (chip.x + 16.0), (i / cols) * (chip.y + 20.0))
		b.size = chip
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var face := Control.new()
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func() -> void: _draw_gacha_chip(face, cat, can_mode))
		b.add_child(face)
		b.pressed.connect(func() -> void:
			if can_mode:
				_set_gacha_can(str(cat.id))
			else:
				_toggle_gacha_pick(str(cat.id)))
		grid.add_child(b)
		if can_mode:
			_gacha_can_chips[str(cat.id)] = b
		else:
			_gacha_chips[str(cat.id)] = b
	# 아래: "선택한 냥이 n / 5" 알약 + 고른 냥이 카드 줄.
	var picked := Control.new()
	picked.position = Vector2(40.0, pill_y)
	picked.size = Vector2(inner, row_y + PICK_ROW_H - pill_y)
	picked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picked.draw.connect(func() -> void: _draw_gacha_picked_row(picked, can_mode))
	card.add_child(picked)
	if not can_mode:
		_gacha_count = Label.new()
		_gacha_count.visible = false  # 숫자는 picked 판이 직접 그린다
		card.add_child(_gacha_count)
	# [초기화](흰 + 진회색 두께) [저장](초록) — 250×78, 간격 14.
	var reset := Button.new()
	reset.text = tr("CC_RESET")
	reset.size = Vector2(250.0, 71.0)
	reset.position = Vector2(pw / 2.0 - 250.0 - 7.0, btn_y)
	UiKit.style_button(reset, UiKit.WHITE, Color("6f6f6f"), Color.BLACK, 30, 16, true, 3, 7)
	reset.pressed.connect(func() -> void:
		Sfx.play("click")
		if can_mode:
			GameState.gacha_can_pick = ""
		else:
			GameState.gacha_pick = []
		GameState.save_game()
		_refresh_gacha())
	card.add_child(reset)
	var done := Button.new()
	done.text = tr("CC_SAVE")
	done.size = Vector2(250.0, 71.0)
	done.position = Vector2(pw / 2.0 + 7.0, btn_y)
	UiKit.btn_primary(done, 30)
	done.pressed.connect(func() -> void:
		Sfx.play("click")
		close_fn.call())
	card.add_child(done)
	ui.set_meta("picked", picked)


## 격자 옆 스크롤 바 (피그마 scroll): 흰 알약 트랙 18폭 + 회색 손잡이(검은 테 1).
func _style_pick_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 18.0
	var track := StyleBoxFlat.new()
	track.bg_color = UiKit.WHITE
	track.set_corner_radius_all(99)
	track.content_margin_left = 3.0
	track.content_margin_right = 3.0
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color("828282") if st == "grabber" else Color("6f6f6f")
		g.set_corner_radius_all(99)
		g.set_border_width_all(1)
		g.border_color = Color.BLACK
		bar.add_theme_stylebox_override(st, g)


## 팝업 아래 — "선택한 냥이 n / 5" 알약(숫자만 Black) + 고른 냥이 카드(흰 + 갈색 테 3).
func _draw_gacha_picked_row(ci: Control, can_mode: bool) -> void:
	var w := ci.size.x
	var ids: Array = [GameState.gacha_can_pick] if can_mode else GameState.gacha_pick
	var slots: int = 1 if can_mode else GameState.GACHA_PICK_SIZE
	var picked := 0
	for id: Variant in ids:
		if str(id) != "":
			picked += 1
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, 40.0), Color(1, 1, 1, 0.8), 20)
	var parts := tr("SHOP_GACHA_PICK_COUNT").split("{n}")
	var left := parts[0]
	var right := (parts[1] if parts.size() > 1 else "").format({"max": slots})
	var num := str(picked)
	var fb := UiKit.font_bold()
	var fk := UiKit.font_black()
	var cfs := UiKit.fs(20)
	var lw := fb.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var nw := fk.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var rw := fb.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var x := (w - lw - nw - rw) / 2.0
	var cy0 := 20.0 + cfs * 0.36
	ci.draw_string(fb, Vector2(x, cy0), left, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color.BLACK)
	ci.draw_string(fk, Vector2(x + lw, cy0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs,
			Color.BLACK)
	ci.draw_string(fb, Vector2(x + lw + nw, cy0), right, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs,
			Color.BLACK)
	var gap := 10.0
	var cw := (w - gap * (GameState.GACHA_PICK_SIZE - 1)) / GameState.GACHA_PICK_SIZE
	var x0 := (w - (cw * slots + gap * (slots - 1))) / 2.0
	for i in slots:
		var r := Rect2(x0 + i * (cw + gap), 48.0, cw, PICK_ROW_H)
		var id := str(ids[i]) if i < ids.size() else ""
		if id == "":
			UiKit.round_rect_outline(ci, r, Color(1, 1, 1, 0.6), 10, 3, Color("d6d6d6"))
			UiKit.text(ci, "?", r.get_center() + Vector2(0.0, 12.0), 34, Color(TEXT, 0.3),
					true, 1)
			continue
		UiKit.round_rect_outline(ci, r, UiKit.WHITE, 10, 3, Color("4e3f00"))
		_draw_pick_card_body(ci, r, id, true, false)


## 냥이 카드 속 — 위 32줄(고른 냥이면 오른쪽 ✓) · 냥이 66×80 · 이름 16 · 키캡 알약
## (아이콘 + n/26) · (bar면) 등급 막대 4칸. 피그마 `cat list` 컴포넌트.
func _draw_pick_card_body(ci: Control, r: Rect2, id: String, chosen: bool,
		bar: bool, on_yellow := false) -> void:
	if chosen:
		UiKit.draw_tex(ci, "ic_check.svg", Rect2(r.end.x - 6.0 - 26.0, r.position.y + 6.0,
				26.0, 26.0))
	var cx := r.get_center().x
	var cat_r := Rect2(cx - 33.0, r.position.y + 32.0, 66.0, 80.0)
	var body := cat_r.size.x * 0.86
	Player.paint_cat(ci, Vector2(cx, cat_r.end.y - body * CAT_DOWN), body, 0.0, true, false,
			GameState.cat_skin(id))
	var y := cat_r.end.y + 4.0
	UiKit.text(ci, tr(str(GameState.get_cat(id).name)), Vector2(cx, y + 16.0), 16,
			Color("272727"), true, 1, r.size.x - 20.0)
	y += 19.0 + 4.0
	var done: bool = not GameState.can_pick_gacha(id)
	var prog := tr("SHOP_GACHA_CHIP_DONE") if done else _copies_text(id)
	var tw := UiKit.text_width(prog, 12, true)
	var pill := Rect2(cx - (tw + 12.0) / 2.0, y, tw + 12.0, 20.0)
	UiKit.round_rect_outline(ci, pill, UiKit.WHITE, 4, 1, Color("d6d6d6"))
	UiKit.text(ci, prog, pill.position + Vector2(6.0, 15.0), 12, Color("272727"), true)
	if bar:
		# _draw_grade_pips는 x 14부터 그린다 — 피그마 막대는 카드 안쪽 10부터라 4만큼 당긴다.
		ci.draw_set_transform(Vector2(r.position.x - 4.0, 0.0))
		_draw_grade_pips(ci, id, y + 20.0 + 6.0, r.size.x + 8.0, on_yellow)
		ci.draw_set_transform(Vector2.ZERO)


func _open_gacha_pick() -> void:
	if _gacha_pick_ui == null:  # 상점에서 고르기 창을 뺐다 (2026-12-03)
		return
	_raise(_gacha_pick_ui)
	_refresh_gacha()
	_gacha_pick_ui.visible = true


func _close_gacha_pick() -> void:
	if _gacha_pick_ui == null:  # 상점에서 고르기 창을 뺐다 (2026-12-03)
		return
	_gacha_pick_ui.visible = false
	_refresh_gacha()


func _open_gacha_can() -> void:
	if _gacha_can_ui == null:  # 상점에서 고르기 창을 뺐다 (2026-12-03)
		return
	_raise(_gacha_can_ui)
	_refresh_gacha()
	_gacha_can_ui.visible = true


func _close_gacha_can() -> void:
	if _gacha_can_ui == null:  # 상점에서 고르기 창을 뺐다 (2026-12-03)
		return
	_gacha_can_ui.visible = false
	_refresh_gacha()


## 캔 뽑기에 걸 유니크 냥이 1종 — 같은 냥이를 다시 누르면 내려놓는다.
func _set_gacha_can(id: String) -> void:
	if not GameState.can_pick_gacha(id):
		Sfx.play("error")
		_show_toast(tr("SHOP_GACHA_DONE_CAT").format(
				{"name": tr(str(GameState.get_cat(id).name))}), UiKit.MUTED)
		return
	if GameState.gacha_can_pick == id:
		GameState.gacha_can_pick = ""
		Sfx.play("click")
	else:
		GameState.gacha_can_pick = id
		Sfx.play("buy")
	GameState.save_game()
	_refresh_gacha()


## 뽑기 냥이 카드 (피그마 `cat list`) — 연회색(고르면 노랑 #ffcd03, 다 모은 냥이는 회색) 판.
func _draw_gacha_chip(ci: Control, cat: Dictionary, can_mode := false) -> void:
	var id := str(cat.id)
	var chosen := (id == GameState.gacha_can_pick) if can_mode \
			else (id in GameState.gacha_pick)
	var done: bool = not GameState.can_pick_gacha(id)
	var bg := Color("e1e1e1") if done else (Color("ffcd03") if chosen else Color("f9f9f9"))
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), bg, 10)
	_draw_pick_card_body(ci, Rect2(Vector2.ZERO, ci.size), id, chosen, true, chosen)

func _toggle_gacha_pick(id: String) -> void:
	var pick: Array = GameState.gacha_pick.duplicate()
	if not GameState.can_pick_gacha(id):
		Sfx.play("error")
		_show_toast(tr("SHOP_GACHA_DONE_CAT").format(
				{"name": tr(str(GameState.get_cat(id).name))}), UiKit.MUTED)
		return
	if id in pick:
		pick.erase(id)
		Sfx.play("click")
	elif pick.size() >= GameState.GACHA_PICK_SIZE:
		Sfx.play("error")
		_show_toast(tr("SHOP_GACHA_FULL").format(
				{"max": GameState.GACHA_PICK_SIZE}), Color(1.0, 0.55, 0.5))
		return
	else:
		pick.append(id)
		Sfx.play("buy")
	GameState.gacha_pick = pick
	GameState.save_game()
	_refresh_gacha()


## 캡슐 뽑기 (mode = GACHA_RANDOM/PICK/CAN, 개수는 그 열의 스테퍼 값).
func _on_gacha(mode: int) -> void:
	if mode == GameState.GACHA_GEAR:
		_on_gear_gacha()
		return
	if mode == GameState.GACHA_CAN and GameState.gacha_can_pick == "":
		# 고급 열에는 고르기 버튼이 없다(피그마) — 바로 유니크 냥이 고르기를 연다.
		Sfx.play("error")
		_show_toast(tr("SHOP_GACHA_CAN_NEED"), Color(1.0, 0.55, 0.5))
		_open_gacha_can()
		return
	if GameState.gacha_capacity(mode) <= 0:
		Sfx.play("error")
		_show_toast(tr("SHOP_GACHA_SOLD_OUT"), Color(1.0, 0.55, 0.5))
		return
	var pull := GameState.draw_cats(_gacha_n[mode], mode)
	if pull.is_empty():
		Sfx.play("error")
		_show_toast(tr("SHOP_NO_CANS" if GameState.gacha_uses_cans(mode)
				else "SHOP_NO_GOLD"), Color(1.0, 0.55, 0.5))
		return
	_play_pull(pull, mode)


## 매일 무료 뽑기 — 캐릭터 열 10장(FREE_GACHA) · 장비 열 1장(FREE_GEAR). 광고를 끝까지 보면(VIP는 바로),
## 연출은 유료 뽑기와 같다. 광고를 못 보면 한 줄 알림.
func _on_free_gacha(place: String = Bm.FREE_GACHA) -> void:
	Sfx.play("click")
	var pull: Array = await Bm.claim_free_gacha(place)
	if not is_inside_tree():
		return
	_refresh_free_btn()
	if pull.is_empty():
		Sfx.play("error")
		_show_toast(Bm.fail_text(true), Color(1.0, 0.55, 0.5))
		return
	if place == Bm.FREE_GEAR:
		_play_pull(_gear_pull(pull), GameState.GACHA_GEAR)
	else:
		_play_pull(pull, GameState.GACHA_RANDOM)


## 이미 저장된 뽑기 결과를 연출로 보여 준다.
func _play_pull(pull: Array, mode: int) -> void:
	# 선택 뽑기에서 이번 주 픽업 냥이가 나온 캡슐 — 결과 연출을 더 세게 한다.
	var pick := GameState.pickup_cat(0) if mode == GameState.GACHA_PICK else ""
	for hit: Dictionary in pull:
		hit["pickup"] = pick != "" and str(hit.cat) == pick
	_last_pull = pull
	_plan_open_order()
	_pull_t = 0.0
	_pull_anim = false
	_unlock_queue.clear()
	_unlock_at = 0
	var announced := false
	for hit: Dictionary in pull:
		if hit.has("gear"):
			if not announced:
				_pull_toast = _gear_toast(hit if hit.grade_up else pull[-1], pull)
				announced = true
			continue
		if not hit.grade_up:
			continue
		var id := str(hit.cat)
		var grade := GameState.cat_grade(id)
		_unlock_queue.append({"cat": id, "grade": grade})
		if announced:
			continue
		var cat_name := tr(str(GameState.get_cat(id).name))
		_pull_toast = [tr("CHAR_RECRUITED").format({"name": cat_name}) if grade == 1
				else tr("CHAR_STAGE_UP").format({"name": cat_name, "grade": grade}), CREAM]
		announced = true
	if not announced:
		var last: Dictionary = pull[-1]
		var cat_name := tr(str(GameState.get_cat(str(last.cat)).name))
		_pull_toast = [tr("SHOP_GACHA_GOT").format(
				{"name": cat_name, "prog": _copies_text(str(last.cat))}), GOLD_COL]
	_refresh_gacha()
	_refresh_currency()
	_refresh_tiles()
	if mode == GameState.GACHA_GEAR:
		_on_gear_pulled()
	# 재화·냥이는 이미 저장됐다 — 여기부터는 보여 주기만 한다 (언제 건너뛰어도 안전).
	var m: Control = _gacha_machines[mode]
	var to := _gacha_show.get_global_transform().affine_inverse() * m.get_global_transform()
	_raise(_gacha_show)
	_gacha_show.play(pull, mode, Rect2(to * Vector2.ZERO, m.size * to.get_scale()))


## 뽑기 진행 연출 — 한 장은 연출 안에서 냥이까지 만나고 끝, 여러 장은 결과 트레이로 잇는다.
func _build_gacha_show() -> void:
	_gacha_show = GachaShow.new()
	$UI.add_child(_gacha_show)
	_overlays.append(_gacha_show)
	_gacha_show.finished.connect(_on_gacha_show_done)


func _on_gacha_show_done() -> void:
	if _last_pull.size() > 1:
		_pull_anim = true
		_open_gacha_result()
		return
	_end_pull()


## 연출이 다 끝났다 — 등급이 올랐으면 해금 팝업, 아니면 한 줄 알림.
func _end_pull() -> void:
	_pull_anim = false
	if _unlock_queue.is_empty() and not _pull_toast.is_empty():
		_show_toast(str(_pull_toast[0]), _pull_toast[1])
	_pull_toast = []
	_flush_unlocks()


## 등급이 오르거나 이번 주 픽업 냥이가 든 캡슐 — 맨 뒤에서 뜸을 들이고 열린다.
func _special(hit: Dictionary) -> bool:
	return bool(hit.grade_up) or bool(hit.get("pickup", false))


## 결과 트레이에서 열리는 차례 — 자리 순서대로, 등급이 오르거나 픽업인 캡슐은 맨 뒤에.
func _plan_open_order() -> void:
	var order: Array[int] = []
	for lucky in [false, true]:
		for i in _last_pull.size():
			if _special(_last_pull[i]) == lucky:
				order.append(i)
	_open_rank.resize(_last_pull.size())
	for r in order.size():
		_open_rank[order[r]] = r
	_open_seen = 0
	_fall_seen = 0
	_pick_seen = 0
	_fin_seen = 0
	# 여는 시각 — 전부 앉은 뒤 HOLD, 그다음 차례로. 등급이 오르는 캡슐은 맨 뒤에서 하나씩 뜸을 들이고,
	# 여러 장이면 마지막 한 알은 앞 캡슐이 다 열린 뒤 따로 크게 연다 (FIN_*).
	var n := _last_pull.size()
	var plain := _last_pull.filter(func(h: Dictionary) -> bool: return not _special(h)).size()
	_open_times.resize(n)
	# 등급이 오르는 캡슐이 많으면(첫 뽑기 등) 뜸을 줄인다 — 마지막 한 알은 어차피 크게 연다.
	var lucky_hold := CAPSULE_LUCKY_HOLD if n - plain <= 2 else CAPSULE_LUCKY_HOLD * 0.5
	var prev_end := 0.0
	for i in n:
		var rank: int = _open_rank[i]
		var at := (n - 1) * CAPSULE_STEP + CAPSULE_FALL + CAPSULE_HOLD + rank * CAPSULE_OPEN_STEP
		_open_times[i] = at + maxi(0, rank - plain + 1) * lucky_hold
		if rank != n - 1:
			prev_end = maxf(prev_end, _open_times[i] + CAPSULE_OPEN)
	if n > 1:
		_open_times[order[n - 1]] = prev_end + FIN_BEAT + FIN_LIFT + FIN_SHAKE


# --- 뽑기 기계 그리기 ----------------------------------------------------------


## 기계 그림 + 통 속에서 움직이는 캡슐 + 유리 반사광 + 손잡이 (gacha_machine.gd).
func _draw_machine(ci: Control, mode: int) -> void:
	_gacha_rigs[mode].draw(ci, Rect2(Vector2.ZERO, ci.size))


## 그 열의 뽑기에 들어가는 냥이들의 캡슐 색 (풀이 비면 기본 팔레트).
func _gacha_pool_colors(mode: int) -> Array:
	var out: Array = []
	for id: String in GameState.gacha_pool(mode):
		out.append(GameState.get_cat(id).ear)
	if out.is_empty():
		out = [UiKit.GOLD, UiKit.PINK, UiKit.CYAN, UiKit.PURPLE]
	return out


## 스프라이트 냥이는 몸통 폭 s를 기준으로 중심에서 위로 CAT_UP·아래로 CAT_DOWN,
## 좌우로 CAT_SIDE만큼 그려진다 — 머리 소품이 시트 캔버스 위쪽을 다 쓴다.
const CAT_UP := 0.95
const CAT_DOWN := 0.57
const CAT_SIDE := 0.8


## rect 안에 냥이가 통째로 들어가는 [몸통 폭, 중심].
func _fit_cat(rect: Rect2) -> Array:
	var s := minf(rect.size.y / (CAT_UP + CAT_DOWN), rect.size.x / (CAT_SIDE * 2.0))
	var at := Vector2(rect.position.x + rect.size.x / 2.0,
			rect.position.y + (rect.size.y - s * (CAT_UP + CAT_DOWN)) / 2.0
			+ s * CAT_UP)
	return [s, at]


func _round_box(ci: CanvasItem, r: Rect2, col: Color, radius: int) -> void:
	UiKit.round_rect_outline(ci, r, col, radius, 4)


## 시트 얼굴 컷을 rect 폭에 맞춰 그린다. 그림이 없으면 false.
func _paint_face(ci: CanvasItem, rect: Rect2, char_id: String) -> bool:
	if char_id == "":
		return false
	var t: Texture2D = CatSprite.face_texture(char_id)
	if t == null:
		return false
	var src: Rect2 = CatSprite.face_rect(char_id)
	var h := rect.size.x * src.size.y / src.size.x
	ci.draw_texture_rect_region(t, Rect2(rect.position + Vector2(0.0, rect.size.y - h),
			Vector2(rect.size.x, h)), src)
	return true


# --- 당첨 트레이 --------------------------------------------------------------


## 뽑기 결과 팝업 (피그마 "뽑기결과"): 제목 + 한 줄 + 노란 트레이에 캡슐들 + 확인.
func _build_gacha_result() -> void:
	_gacha_result = _make_overlay(tr("SHOP_GACHA_RESULT"),
			func() -> void: _close_gacha_result(),
			Vector2(minf(vw - 120.0, 1200.0), minf(vh - 90.0, 992.0)))
	var body: Control = _gacha_result.get_meta("body")
	var sub := Label.new()
	sub.text = tr("SHOP_GACHA_RESULT_SUB")
	sub.position = Vector2(0.0, -2.0)
	sub.size = Vector2(body.size.x, 30.0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(sub, 22, Color.BLACK)
	body.add_child(sub)
	_gacha_result.set_meta("sub", sub)
	# 피그마: 트레이는 부제 아래 55 · 확인 버튼(250×78)은 트레이 아래 30 · 카드 아래 여백 30.
	var btn_y := body.size.y - 78.0 + 10.0
	_gacha_tray = Control.new()
	_gacha_tray.position = Vector2(0.0, 55.0)
	_gacha_tray.size = Vector2(body.size.x, btn_y - 30.0 - 55.0)
	_gacha_tray.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and _pull_anim:
			_close_gacha_result())
	_gacha_tray.clip_contents = true
	_gacha_tray.draw.connect(func() -> void: _draw_gacha_tray(_gacha_tray))
	body.add_child(_gacha_tray)
	var ok := Button.new()
	ok.text = tr("UI_CONFIRM")
	ok.size = Vector2(250.0, 71.0)
	ok.position = Vector2((body.size.x - 250.0) / 2.0, btn_y)
	UiKit.btn_primary(ok, 30)
	ok.pressed.connect(func() -> void:
		Sfx.play("click")
		_close_gacha_result())
	body.add_child(ok)


func _open_gacha_result() -> void:
	_raise(_gacha_result)
	_gacha_result.visible = true
	(_gacha_result.get_meta("sub") as Label).text = tr("SHOP_GACHA_RESULT_SUB")
	_gacha_tray.queue_redraw()


## 아직 열리는 중이면 한 번에 다 열고(건너뛰기), 다 열렸으면 닫는다.
func _close_gacha_result() -> void:
	if _pull_anim and _pull_t < _gacha_opened_at():
		var fi := _finale_i()
		if fi >= 0 and _pull_t < _finale_at():
			# 앞 캡슐들은 한 번에 열고, 마지막 캡슐 연출은 보여 준다.
			_pull_t = _finale_at()
			_open_seen = _last_pull.size() - 1
		else:
			_pull_t = _gacha_opened_at()
			_open_seen = _last_pull.size()
			_fin_seen = 4
		_fall_seen = _last_pull.size()
		Sfx.play("capsule")
		return
	_gacha_result.visible = false
	_end_pull()


## 결과 연출 전체 길이 (초).
func _gacha_pull_len() -> float:
	return _gacha_opened_at() + CAPSULE_TAIL


## 마지막 캡슐까지 다 열린 시각 (마지막 캡슐 연출이 제자리로 돌아간 때).
func _gacha_opened_at() -> float:
	var last := 0.0
	for i in _last_pull.size():
		last = maxf(last, _gacha_open_at(i))
	if _finale_i() >= 0:
		return last + FIN_HOLD + FIN_BACK
	return last + CAPSULE_OPEN


## i번째 캡슐이 열리기 시작하는 시각 (_plan_open_order 가 셈).
func _gacha_open_at(i: int) -> float:
	return _open_times[i] if i < _open_times.size() else 0.0


## 여러 장 뽑기에서 맨 마지막에 열리는 캡슐 (한 장이면 -1).
func _finale_i() -> int:
	var n := _last_pull.size()
	if n < 2:
		return -1
	return _open_rank.find(n - 1)


## 마지막 캡슐이 떠오르기 시작하는 시각.
func _finale_at() -> float:
	var fi := _finale_i()
	return _gacha_open_at(fi) - FIN_SHAKE - FIN_LIFT if fi >= 0 else INF


## 마지막 캡슐이 가운데로 떠올라 커진 정도 (0 제자리 ~ 1 가운데).
func _finale_k() -> float:
	var fi := _finale_i()
	if fi < 0:
		return 0.0
	var up := (_pull_t - _finale_at()) / FIN_LIFT
	if up <= 0.0:
		return 0.0
	var back := (_pull_t - _gacha_open_at(fi) - FIN_HOLD) / FIN_BACK
	if back > 0.0:
		return 1.0 - smoothstep(0.0, 1.0, minf(back, 1.0))
	return _ease_out_back(minf(up, 1.0))


## 캡슐이 앉고 열리는 소리 (열릴수록 음이 오른다).
func _tick_pull_sound() -> void:
	var down := 0
	var opened := 0
	var lucky := false
	for i in _last_pull.size():
		if _pull_t >= i * CAPSULE_STEP + CAPSULE_FALL * 0.8:
			down += 1
		if _pull_t >= _gacha_open_at(i):
			opened += 1
			lucky = lucky or _special(_last_pull[i])
	if down > _fall_seen:
		_fall_seen = down
		Sfx.play("lock", 0.95 + 0.03 * down, -4.0)
	# 마지막 캡슐 — 떠오름 · 세 번 덜컹 (한 장 뽑기의 SHAKE 와 같은 소리).
	var fi := _finale_i()
	if fi >= 0:
		var st := _pull_t - _finale_at()
		var cue := 0
		if st >= 0.0:
			cue = 1
		if st >= FIN_LIFT:
			cue = 2 + mini(2, int((st - FIN_LIFT) / (FIN_SHAKE / 3.0)))
		if st >= FIN_LIFT + FIN_SHAKE:
			cue = 4
		while _fin_seen < cue:
			_fin_seen += 1
			if _fin_seen == 1:
				Sfx.play("puff", 1.2)
			else:
				Sfx.play("crank", 1.0 + 0.2 * (_fin_seen - 1))
				GameState.haptic(0.1 * (_fin_seen - 1), 0.05)
	if opened > _open_seen:
		_open_seen = opened
		Sfx.play("capsule", 0.9 + 0.06 * opened)
		if fi >= 0 and opened == _last_pull.size():
			Sfx.play("reveal")
			GameState.haptic(0.5, 0.2)
		if lucky:
			Sfx.play("record")
			GameState.haptic(0.5, 0.2)
		if _pickup_opened() > _pick_seen:
			_pick_seen = _pickup_opened()
			Sfx.play("milestone")
			Sfx.play("fever")
			GameState.haptic(0.9, 0.35)
	if opened == _last_pull.size() and _pull_t >= _gacha_opened_at():
		(_gacha_result.get_meta("sub") as Label).text = ""


## 뽑기 결과 트레이 (피그마 `뽑기결과` 두 장: 닫힌 캡슐 → 열린 캡슐). 닫힌 캡슐이 위에서
## 하나씩 떨어져 앉고, 다 앉으면 차례로 뚜껑이 올라가고 아래통이 내려가며 냥이가 드러난다.
## 좌표는 피그마 트레이(1120×689) 기준 — 트레이가 작으면 통째로 줄인다.
func _draw_gacha_tray(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, h), UiKit.TRAY, 28)
	if _last_pull.is_empty():
		UiKit.text(ci, tr("SHOP_GACHA_EMPTY"), Vector2(w / 2.0, h / 2.0 + 8.0), 19,
				UiKit.MUTED, false, 1)
		return
	var tray := _result_tray()
	var gauge := _result_gauge_room()
	var pitch_y := RESULT_PITCH.y + gauge
	var k := minf(w / tray.x, h / tray.y)
	var origin := (ci.size - tray * k) / 2.0
	var xf := Transform2D(0.0, Vector2(k, k), 0.0, origin)
	ci.draw_set_transform_matrix(xf)
	var n := _last_pull.size()
	var cols := mini(n, 5)
	var rows := int(ceilf(n / float(cols)))
	var rows_h := RESULT_CAP.y + gauge + (rows - 1) * pitch_y
	var top := (tray.y - rows_h) / 2.0 + RESULT_CAT_ROOM / 2.0
	var opened: Array = []
	var fi := _finale_i()
	var fk := _finale_k()
	var fin_base := Vector2.ZERO
	var land_all := (n - 1) * CAPSULE_STEP + CAPSULE_FALL
	for i in n:
		var t := _pull_t - i * CAPSULE_STEP
		if t <= 0.0:
			continue
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		var row_w := RESULT_CAP.x + (in_row - 1) * RESULT_PITCH.x
		var col := i % cols
		var base := Vector2((tray.x - row_w) / 2.0 + col * RESULT_PITCH.x,
				top + row * pitch_y)
		# 떨어지기: 트레이 위 밖에서 제자리로 (끝에 살짝 눌렸다 편다).
		var fall := minf(t / CAPSULE_FALL, 1.0)
		base.y -= (1.0 - (1.0 - pow(1.0 - fall, 3.0))) * (base.y + RESULT_CAP.y + 40.0)
		var squash := 0.0 if fall < 1.0 else maxf(0.0, 1.0 - (t - CAPSULE_FALL) / 0.14)
		# 다 앉으면 왼쪽부터 차례로 한 번 들썩인다 — 이제 열린다는 신호.
		var wt := (_pull_t - land_all - 0.06 * i) / CAPSULE_WAVE
		if wt > 0.0 and wt < 1.0:
			base.y -= sin(wt * PI) * 16.0
		if i == fi and fk > 0.0:
			fin_base = base  # 마지막 캡슐은 어둠막 위에 따로 그린다
			continue
		var ot := clampf((_pull_t - _gacha_open_at(i)) / CAPSULE_OPEN, 0.0, 1.0)
		var open_amt := _ease_out_back(ot)
		_draw_result_capsule(ci, base, i, _last_pull[i], open_amt, squash, ot, xf)
		if ot > 0.0:
			opened.append([base, i, open_amt])
	# 열린 냥이는 캡슐 밖으로 크게 튀어나온다 — 옆 캡슐 뚜껑에 가리지 않게 맨 위에 따로 그린다.
	for o: Array in opened:
		_draw_result_cat(ci, o[0], o[1], _last_pull[o[1]], o[2])
	if gauge > 0.0:
		for o: Array in opened:
			_draw_result_gauge(ci, o[0], o[1], o[2])
	# 픽업 캡슐이 열리는 순간 트레이가 한 번 번쩍인다.
	for i in n:
		if bool(_last_pull[i].get("pickup", false)):
			var ft := _pull_t - _gacha_open_at(i)
			if ft > 0.0 and ft < 0.45:
				ci.draw_rect(Rect2(Vector2.ZERO, tray), Color(1.0, 0.98, 0.85, 0.75 * (1.0 - ft / 0.45)))
	if fi >= 0 and fk > 0.0:
		_draw_finale(ci, fin_base, fi, fk, xf)
	ci.draw_set_transform(Vector2.ZERO)


## 마지막 캡슐 — 트레이가 어두워지고 한 알이 가운데로 떠올라 커진 뒤 세 번 덜컹, 이음매로 빛이 새다
## 열린다. 냥이를 크게 보여 준 뒤 제자리로 돌아가고 어둠막이 걷힌다.
func _draw_finale(ci: CanvasItem, base: Vector2, i: int, fk: float, xf: Transform2D) -> void:
	var hit: Dictionary = _last_pull[i]
	var special := _special(hit)
	var tt := _pull_t - _gacha_open_at(i)  # 열린 뒤 흐른 시간 (열기 전은 음수)
	var st := _pull_t - _finale_at() - FIN_LIFT  # 덜컹이 시작된 뒤 흐른 시간
	var g := clampf(st / FIN_SHAKE, 0.0, 1.0)  # 덜컹 진행 (빛이 점점 세진다)
	var kc := clampf(fk, 0.0, 1.0)
	# 어둠막·번쩍임은 트레이 전체(둥근 판)에 — 그림 좌표(RESULT_TRAY)보다 판이 크다.
	var ks := xf.get_scale().x
	var whole := Rect2(xf.affine_inverse() * Vector2.ZERO, (ci as Control).size / ks)
	UiKit.round_rect(ci, whole, Color(UiKit.INK, 0.6 * kc), int(28.0 / ks))
	var sc := base + Vector2(100.0, 105.0)
	var tray := _result_tray()
	var center := sc.lerp(Vector2(tray.x / 2.0, tray.y * 0.55), fk)
	var rot := 0.0
	var s := lerpf(1.0, FIN_SCALE, fk)
	if st > 0.0 and tt < 0.0:
		var u := fmod(st, FIN_SHAKE / 3.0) / (FIN_SHAKE / 3.0)
		var nth := mini(3, int(st / (FIN_SHAKE / 3.0)) + 1)
		rot = sin(u * 18.0) * 0.16 * exp(-u * 3.0) * (0.6 + 0.4 * nth)
		s *= 1.0 + 0.05 * g
	# 뒤 빛살 — 덜컹일수록 넓고 밝게, 등급이 오르거나 픽업이면 금빛.
	var ray_col := Color(1.0, 0.8, 0.2, 0.8) if special else Color(1.0, 0.98, 0.8, 0.55)
	var lit := g if tt < 0.0 else 1.0
	GachaShow.rays(ci, center, (260.0 + 260.0 * lit) * kc, -_pull_t * 1.4, 12,
			Color(ray_col, ray_col.a * kc * (0.45 + 0.55 * lit)))
	for k in 3:
		GachaShow.oval(ci, center, Vector2.ONE * (230.0 - 50.0 * k) * kc * (0.8 + 0.4 * lit),
				Color(1, 1, 1, 0.07 * kc * (0.5 + lit)))
	var xf2 := xf * Transform2D(rot, Vector2(s, s), 0.0, center) * Transform2D(0.0, -sc)
	ci.draw_set_transform_matrix(xf2)
	var ot := clampf(tt / CAPSULE_OPEN, 0.0, 1.0)
	var open_amt := _ease_out_back(ot)
	_draw_result_capsule(ci, base, i, hit, open_amt, 0.0, ot, xf2)
	if tt < 0.0 and st > 0.0:
		# 이음매에서 새는 빛 (한 장 뽑기 SHAKE 와 같은 그림).
		ci.draw_set_transform_matrix(xf2)
		ci.draw_line(Vector2(base.x + 6.0, base.y + 110.0), Vector2(base.x + 194.0, base.y + 110.0),
				Color(1.0, 0.98, 0.75, g), 4.0 + 12.0 * g, true)
	if ot > 0.0:
		# 열리는 순간 종이 조각이 트레이 가득 — 냥이 얼굴을 가리지 않게 냥이보다 먼저 그린다.
		ci.draw_set_transform_matrix(xf)
		GachaShow.ring(ci, center, tt / 0.55, 300.0)
		GachaShow.burst(ci, center, tt / 1.3, 34 if special else 22, 420.0 if special else 330.0,
				i + 71, false, xf)
		if special:
			GachaShow.burst(ci, center, (tt - 0.35) / 1.3, 24, 380.0, i + 91, false, xf)
		ci.draw_set_transform_matrix(xf2)
		_draw_result_cat(ci, base, i, hit, open_amt)
		ci.draw_set_transform_matrix(xf)
		if tt < 0.35:  # 크게 번쩍
			UiKit.round_rect(ci, whole, Color(1, 1, 1, 0.85 * (1.0 - tt / 0.35)), int(28.0 / ks))
	ci.draw_set_transform_matrix(xf)


## 캡슐 한 알 (피그마 Group 22~31): 통 안쪽 테(색 타원) → 냥이 → 투명 뚜껑 → 색 아래통.
## open 0 = 닫힘(뚜껑 유리 너머로 냥이가 비친다), 1 = 뚜껑이 올라가고 아래통이 내려간 모습.
func _draw_result_capsule(ci: CanvasItem, base: Vector2, i: int, hit: Dictionary,
		open_amt: float, squash: float, ot: float, xf: Transform2D) -> void:
	var tt := _pull_t - _gacha_open_at(i)  # 열리기 시작한 뒤 흐른 시간 (열기 전은 음수)
	var mid := base + Vector2(100.0, 105.0)
	var pickup := bool(hit.get("pickup", false))
	if pickup and squash < 1.0 and _pull_t > i * CAPSULE_STEP + CAPSULE_FALL:
		# 픽업 캡슐 — 무지개빛이 돌고 열린 뒤에도 계속 빛난다.
		for k in 3:
			GachaShow.rays(ci, mid, 190.0 - k * 30.0, _pull_t * (1.6 + k * 0.5) * (1.0 if k % 2 == 0 else -1.0),
					12, Color.from_hsv(fposmod(_pull_t * 0.5 + k * 0.33, 1.0), 0.55, 1.0, 0.7))
		if tt < 0.0 and tt > -CAPSULE_LUCKY_HOLD:
			base.x += sin(tt * 70.0) * 9.0 * (1.0 + tt / CAPSULE_LUCKY_HOLD)
	elif bool(hit.grade_up) and squash < 1.0 and _pull_t > i * CAPSULE_STEP + CAPSULE_FALL:
		# 등급이 오르는 캡슐 — 뒤에서 금빛이 새고, 열리기 직전엔 덜컹거린다.
		GachaShow.rays(ci, mid, 150.0, _pull_t * 1.3, 10, Color(1.0, 0.76, 0.1, 0.75))
		if tt < 0.0 and tt > -CAPSULE_LUCKY_HOLD:
			base.x += sin(tt * 55.0) * 6.0 * (1.0 + tt / CAPSULE_LUCKY_HOLD)
	var cc: Array = RESULT_CAP_COLORS[i % RESULT_CAP_COLORS.size()]
	var lid_y := base.y - RESULT_LID_UP * open_amt
	var bowl_y := base.y + RESULT_BOWL_DOWN * open_amt
	# 착지 눌림 — 가운데 아래를 기준으로 납작하게.
	var sq := Vector2(1.0 + 0.06 * squash, 1.0 - 0.06 * squash)
	var pivot := base + Vector2(RESULT_CAP.x / 2.0, RESULT_CAP.y)
	var sub := func(r: Rect2) -> Rect2:
		var p := pivot + (r.position - pivot) * sq
		return Rect2(p, r.size * sq)
	var rim_h := lerpf(30.11, 33.0, open_amt)
	var rim: Rect2 = sub.call(Rect2(base.x + 5.0, bowl_y + lerpf(105.39, 97.12, open_amt),
			lerpf(194.05, 192.0, open_amt), rim_h))
	if squash <= 0.0:  # 눌린 순간엔 테만 옆으로 삐져나온다
		_fill_ellipse(ci, rim, Color(str(cc[1])))
	var cat_r: Rect2 = sub.call(Rect2(base.x + 58.55, bowl_y + 49.26, 83.64, 100.37))
	# 열리기 전에는 누가 들었는지 보이지 않는다 — 열린 냥이는 _draw_result_cat 이 크게 그린다.
	if ot <= 0.0:
		ci.draw_string(UiKit.font_extra(), Vector2(cat_r.get_center().x - 60.0,
				base.y + 98.0), "?", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 56,
				Color(UiKit.INK, 0.5))
	var lid_r: Rect2 = sub.call(Rect2(base.x, lid_y, 200.0, 132.23))
	var lid_rot := 0.0
	if tt > 0.0:
		lid_rot = sin(tt * 16.0) * 0.16 * exp(-tt * 5.0)
	ci.draw_set_transform_matrix(xf * Transform2D(lid_rot, lid_r.get_center()))
	UiKit.draw_tex(ci, "capsule_lid.png", Rect2(-lid_r.size / 2.0, lid_r.size))
	ci.draw_set_transform_matrix(xf)
	UiKit.draw_tex(ci, "capsule_bot_%s.png" % str(cc[0]),
			sub.call(Rect2(base.x, bowl_y + 107.23, 200.0, 95.66)))
	if ot <= 0.0:
		return
	# 열리는 순간 흰 링 + 종이 조각이 터진다.
	GachaShow.ring(ci, mid, tt / 0.4, 140.0)
	GachaShow.burst(ci, mid, tt / 0.9, 30 if pickup else (18 if bool(hit.grade_up) else 9),
			260.0 if pickup else (190.0 if bool(hit.grade_up) else 125.0), i + 1, false, xf)
	if pickup:
		GachaShow.ring(ci, mid, (tt - 0.15) / 0.5, 230.0)
		GachaShow.burst(ci, mid, (tt - 0.3) / 1.1, 24, 220.0, i + 31, false, xf)


## 열린 캡슐의 냥이 — 아래통 위에 크게 올라서고, 키캡 글자는 아래통에 찍힌다.
## 픽업 냥이는 조금 더 크고, 아래통에 `픽업!` 알약이 붙는다.
func _draw_result_cat(ci: CanvasItem, base: Vector2, i: int, hit: Dictionary, open_amt: float) -> void:
	var tt := _pull_t - _gacha_open_at(i)
	var pickup := bool(hit.get("pickup", false))
	var bowl_y := base.y + RESULT_BOWL_DOWN * open_amt
	var cx := base.x + RESULT_CAP.x / 2.0
	var feet := bowl_y + 116.0
	var body := RESULT_CAT_W * (1.12 if pickup else 1.0)
	# 열리면 작게 튀어나와 크게 부풀며 폴짝 뛰었다가 아래통 위에 앉는다.
	var grow := _ease_out_back(clampf(tt / 0.32, 0.0, 1.0))
	var hop := sin(clampf(tt / (0.6 if pickup else 0.45), 0.0, 1.0) * PI) * (90.0 if pickup else 48.0)
	var d := body * lerpf(0.45, 1.0, grow)
	if hit.has("gear"):  # 장비 — 단계 그림을 아래통 위에 세운다 (냥이와 같은 크기)
		var tex := Weapons.icon_tex(str(hit.gear), int(hit.lv))
		var side := d * 1.45
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(cx - side / 2.0, feet - side - hop + side * 0.08,
					side, side), false)
		return
	Player.paint_cat(ci, Vector2(cx, feet - d * CAT_DOWN - hop), d, 0.0, true, tt < 0.6,
			GameState.cat_skin(str(hit.cat)))
	if not pickup:
		return
	var u := clampf((tt - 0.35) / 0.3, 0.0, 1.0)
	if u <= 0.0:
		return
	var s := _ease_out_back(u) * (1.0 + 0.06 * sin(_pull_t * 8.0))
	var txt := tr("SHOP_PICKUP_HIT")
	var fs := UiKit.fs(30)
	var tw := UiKit.font_extra().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 36.0
	# 알약은 아래통 위에 붙인다 — 머리 위에 띄우면 윗줄은 트레이 밖으로 잘리고 아랫줄은 윗줄 캡슐을 가린다.
	var mid_y := bowl_y + 107.23 + 52.0
	var pill := Rect2(cx - tw * s / 2.0, mid_y - 23.0 * s, tw * s, 46.0 * s)
	if s > 0.2:
		UiKit.round_rect_outline(ci, pill, Color("ffcd03"), 23.0 * s, 4, UiKit.INK)
		ci.draw_string(UiKit.font_extra(), Vector2(pill.position.x, pill.get_center().y + 11.0 * s), txt,
				HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, int(fs * s), UiKit.INK)


## 캡슐 아래 게이지 자리 — 모바일만 (PC 판은 그대로).
func _result_gauge_room() -> float:
	return RESULT_GAUGE_ROOM if GameState.mobile_rules() else 0.0


## 결과 그림 좌표의 트레이 크기 — 게이지 자리만큼 두 줄 몫 높인다.
func _result_tray() -> Vector2:
	return RESULT_TRAY + Vector2(0.0, 2.0 * _result_gauge_room())


## 열린 캡슐 아래 `모은 수/필요 수` + 업그레이드 게이지 (캐릭터 카드와 같은 회색 판·초록 막대).
## 한 번에 같은 냥이·장비가 여러 장 나오면 앞 캡슐은 그때까지 모은 수를 보여 차례로 찬다.
## 업그레이드할 만큼 모였으면 막대를 꽉 채우고 글자를 초록으로, 만렙은 금색 MAX.
func _draw_result_gauge(ci: CanvasItem, base: Vector2, i: int, open_amt: float) -> void:
	var hit: Dictionary = _last_pull[i]
	var gear := hit.has("gear")
	var id := str(hit.gear) if gear else str(hit.cat)
	var have := 0
	var need := 0
	var maxed := false
	if gear:
		maxed = GameState.weapon_level(id) >= Weapons.LV_MAX
		var p := GameState.weapon_progress(id)
		have = int(p[0])
		need = int(p[1])
	else:
		maxed = GameState.cat_grade(id) >= GameState.GRADE_MAX
		have = GameState.copies_have_raw(id)
		need = GameState.copies_need(id)
	if not maxed:  # 뒤 캡슐에서 같은 것이 더 나왔으면 그만큼 빼서 이 캡슐을 열 때의 수로
		for j in range(i + 1, _last_pull.size()):
			var o: Dictionary = _last_pull[j]
			if (str(o.get("gear", "")) == id) if gear else (str(o.get("cat", "")) == id and not o.has("gear")):
				have -= 1
		have = maxi(0, have)
	var a := clampf(open_amt, 0.0, 1.0)
	var ready := not maxed and need > 0 and have >= need
	var y := base.y + RESULT_CAP.y + RESULT_BOWL_DOWN + 12.0
	var plate := Rect2(base.x + 6.0, y, RESULT_CAP.x - 12.0, RESULT_GAUGE_ROOM - 20.0)
	UiKit.round_rect(ci, plate, Color(UiKit.WHITE, 0.92 * a), 18)
	var txt := "MAX" if maxed else "%d/%d" % [have, need]
	var col := Color("e0a100") if maxed else (Color("3e9a12") if ready else Color("4b5561"))
	# UiKit.text 를 안 쓴다 — 트레이는 축소 변환 안에 그려서, 겹침 점검이 변환 전 좌표로 오판한다 (픽업 알약과 같게).
	ci.draw_string(UiKit.font_bold(), Vector2(plate.position.x, plate.position.y + 34.0), txt,
			HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, UiKit.fs(30), Color(col, a))
	var bar := Rect2(plate.position.x + 14.0, plate.end.y - 22.0, plate.size.x - 28.0, 12.0)
	UiKit.round_rect(ci, bar, Color(Color("e7ecf1"), a), 6)
	var ratio := 1.0 if maxed else clampf(float(have) / maxf(float(need), 1.0), 0.0, 1.0)
	if ratio > 0.0:
		var fill := bar
		fill.size.x = maxf(bar.size.y, bar.size.x * ratio)
		UiKit.round_rect(ci, fill, Color(Color("ffb800") if maxed else Color("8ed62f"), a), 6)


## 지금까지 열린 픽업 캡슐 수.
func _pickup_opened() -> int:
	var c := 0
	for i in _last_pull.size():
		if bool(_last_pull[i].get("pickup", false)) and _pull_t >= _gacha_open_at(i):
			c += 1
	return c


func _fill_ellipse(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var pts := PackedVector2Array()
	var c := r.get_center()
	for j in 32:
		var ang := TAU * j / 32.0
		pts.append(c + Vector2(cos(ang) * r.size.x / 2.0, sin(ang) * r.size.y / 2.0))
	ci.draw_colored_polygon(pts, col)


func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


# --- 해금 안내 팝업 -------------------------------------------------------------
## 키캡 A~Z를 한 바퀴 채우면 등급이 오르고 무언가가 열린다 — 1등급은 캐릭터 합류,
## 2~4등급은 파츠 단계. 피그마 "아이템 해금": 제목 · 한 줄 · 그림 · [확인][캐릭터 선택으로].
func _build_unlock_pop() -> void:
	_unlock_pop = _make_overlay(tr("CHAR_UNLOCK_TITLE"),
			func() -> void: _next_unlock(),
			Vector2(minf(vw - 100.0, 800.0), minf(vh - 140.0, 700.0)))  # 2026-12-25 UI/UX: 620 → 700 (부제·냥이·안내가 제목과 겹쳤다)
	var body: Control = _unlock_pop.get_meta("body")
	_unlock_face = Control.new()
	_unlock_face.position = Vector2(0.0, -10.0)
	_unlock_face.size = Vector2(body.size.x, body.size.y - 70.0)
	_unlock_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_face.draw.connect(func() -> void: _draw_unlock(_unlock_face))
	body.add_child(_unlock_face)
	_unlock_cat = Control.new()
	_unlock_cat.position = _unlock_face.position
	_unlock_cat.size = _unlock_face.size
	_unlock_cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_cat.draw.connect(func() -> void: _draw_unlock_cat(_unlock_cat))
	body.add_child(_unlock_cat)
	_unlock_btn = Button.new()
	_unlock_btn.size = Vector2(250.0, 68.0)
	_unlock_btn.position = Vector2(body.size.x / 2.0 - 250.0 - 10.0, body.size.y - 74.0)
	UiKit.btn_card(_unlock_btn, UiKit.GRAY_DEEP, 26)
	_unlock_btn.pressed.connect(func() -> void: _next_unlock())
	body.add_child(_unlock_btn)
	_unlock_go = Button.new()
	_unlock_go.text = tr("CHAR_UNLOCK_GO")
	_unlock_go.size = Vector2(250.0, 68.0)
	_unlock_go.position = Vector2(body.size.x / 2.0 + 10.0, body.size.y - 74.0)
	UiKit.btn_primary(_unlock_go, 24)
	_unlock_go.pressed.connect(func() -> void:
		Sfx.play("click")
		var id := ""
		if _unlock_at < _unlock_queue.size():
			id = str(_unlock_queue[_unlock_at].cat)
		_unlock_queue.clear()
		_unlock_at = 0
		_unlock_pop.visible = false
		_close_gacha()
		_open_chars(true)
		if id != "":
			_char_view = id
			_refresh_char_page())
	body.add_child(_unlock_go)


func _flush_unlocks() -> void:
	if _unlock_pop == null or _unlock_pop.visible:
		return
	if _unlock_at >= _unlock_queue.size():
		return
	_open_unlock()


func _open_unlock() -> void:
	var item: Dictionary = _unlock_queue[_unlock_at]
	var head: Label = _unlock_pop.get_meta("head")
	head.text = tr("CHAR_UNLOCK_TITLE") if int(item.grade) <= 1 \
			else tr("CHAR_UNLOCK_PARTS_TITLE")
	var left := _unlock_queue.size() - _unlock_at - 1
	_unlock_btn.text = tr("CHAR_UNLOCK_NEXT").format({"n": left}) if left > 0 \
			else tr("UI_CONFIRM")
	Sfx.play("record")
	if int(item.grade) <= 1:
		Voice.say(str(item.cat), "get")  # 새 냥이 합류 창 (voice.md 3절)
	_raise(_unlock_pop)
	_unlock_pop.visible = true
	_unlock_t = 0.0
	_unlock_face.queue_redraw()
	_unlock_cat.queue_redraw()


func _next_unlock() -> void:
	_unlock_at += 1
	if _unlock_at < _unlock_queue.size():
		_open_unlock()
		return
	_unlock_queue.clear()
	_unlock_at = 0
	_unlock_pop.visible = false
	_refresh_gacha()
	queue_redraw()


## 팝업 본문 — 한 줄 안내 + 해금된 모습(캐릭터 한 컷 / 파츠는 이전 → 지금 두 컷).
func _draw_unlock(ci: Control) -> void:
	if _unlock_at >= _unlock_queue.size():
		return
	var item: Dictionary = _unlock_queue[_unlock_at]
	var id := str(item.cat)
	var grade := int(item.grade)
	var cat := GameState.get_cat(id)
	var w := ci.size.x
	var nm := tr(str(cat.name))
	var head_line := tr("CHAR_RECRUITED").format({"name": nm}) if grade <= 1 \
			else tr("CHAR_STAGE_UP").format({"name": nm, "grade": grade})
	# 제목(50) 아랫단과 겹치지 않게 닉네임 팝업의 부제와 같은 높이에 둔다.
	# 2026-12-25 UI/UX: 글자 단계(36 px)로 커진 부제가 제목·냥이와 겹쳐 아래로 (UNLOCK_CY)
	UiKit.text(ci, head_line, Vector2(w / 2.0, 56.0), 20, TEXT, false, 1, w - 20.0)
	var tier := clampi(grade - 1, 0, GameState.CustomCat.TIER_MAX)
	var cy := UNLOCK_CY
	var hero := _unlock_hero(w, grade)
	# 냥이 뒤 금빛 빛살 + 정체가 드러나는 순간의 종이 조각.
	GachaShow.rays(ci, hero, 200.0, _unlock_t * 0.6, 12, Color(1.0, 0.80, 0.2, 0.6))
	GachaShow.ring(ci, hero, (_unlock_t - 0.45) / 0.5, 190.0)
	GachaShow.burst(ci, hero, (_unlock_t - 0.45) / 1.3, 24, 220.0, 5)
	if grade <= 1:
		if vh > vw:  # 두 줄까지 (2026-12-25 2차)
			UiKit.text_wrap(ci, tr("CHAR_UNLOCK_HINT"), Vector2(w / 2.0, cy + 160.0), 17,
					UiKit.DESC_INK, false, w - 40.0, 2, 1)
		else:
			UiKit.text(ci, tr("CHAR_UNLOCK_HINT"), Vector2(w / 2.0, cy + 175.0), 17,
					UiKit.MUTED, false, 1, w - 40.0)
		return
	Player.paint_cat(ci, Vector2(w * 0.3, cy), 150.0, 0.0, true, false,
			GameState.cat_skin(id, tier - 1))
	var mid := Vector2(w * 0.5, cy)
	ci.draw_colored_polygon(PackedVector2Array([
			mid + Vector2(-14.0, -18.0), mid + Vector2(12.0, 0.0),
			mid + Vector2(-14.0, 18.0)]), Color(TEXT, 0.45))
	var gains: Array[String] = GameState.CustomCat.tier_gain_names(
			str(cat.get("char", "")), tier - 1)
	var line := tr("CHAR_REWARD_PARTS").format({"n": tier})
	if not gains.is_empty():
		var names: Array[String] = []
		for key in gains:
			names.append(tr(key))
		line = tr("CHAR_UNLOCK_PARTS_GAIN").format({"parts": " · ".join(names)})
	UiKit.text(ci, line, Vector2(w / 2.0, cy + (122.0 if vh > vw else 140.0)), 20, TEXT, true, 1, w - 20.0)
	# 2026-12-25 UI/UX 2차: 한 줄에 맞춰 화면 26 px 로 줄던 안내 — 세로는 두 줄까지 줄바꿈 (가로는 예전대로)
	# 12-25 UI/UX 5차 79: 세로(모바일)는 '나만의 캐릭터 꾸미기 재료' 안내를 뺀다 — 모바일에 숨긴 기능을 광고했다
	# (파츠가 열리는 동작은 그대로 — 가로(PC 보류)는 예전대로)
	if vh > vw:
		pass
	else:
		UiKit.text(ci, tr("CHAR_UNLOCK_PARTS_HINT"), Vector2(w / 2.0, cy + 185.0), 17,
				UiKit.MUTED, false, 1, w - 40.0)


const UNLOCK_CY := 235.0  # 해금 팝업 냥이 가운데 y (본문 그림 판 좌표, 2026-12-25 200 → 235)


## 새로 얻은 모습이 서는 자리 (합류 = 가운데, 파츠 = 화살표 오른쪽).
func _unlock_hero(w: float, grade: int) -> Vector2:
	return Vector2(w * (0.5 if grade <= 1 else 0.7), UNLOCK_CY)


## 새 모습 — 어두운 실루엣으로 떴다가 0.45초 뒤 하얗게 번쩍이며 제 색을 찾는다.
func _draw_unlock_cat(ci: Control) -> void:
	if _unlock_at >= _unlock_queue.size():
		return
	var item: Dictionary = _unlock_queue[_unlock_at]
	var grade := int(item.grade)
	var u := _unlock_t - 0.45
	if u < 0.0:
		ci.modulate = Color(0.13, 0.09, 0.08)
	else:
		var lum := lerpf(14.0, 1.0, clampf(u / 0.35, 0.0, 1.0))
		ci.modulate = Color(lum, lum, lum)
	var s := 172.0 if grade <= 1 else 150.0  # 2026-12-25 190 → 172 (베개 냥이 귀가 부제에 닿았다)
	var pop := _ease_out_back(clampf(_unlock_t / 0.25, 0.0, 1.0))
	var hop := sin(clampf(u / 0.4, 0.0, 1.0) * PI) * 26.0
	if pop <= 0.02:
		return
	Player.paint_cat(ci, _unlock_hero(ci.size.x, grade) - Vector2(0.0, hop), s * pop, 0.0,
			true, u > 0.0 and u < 0.7, GameState.cat_skin(str(item.cat),
			clampi(grade - 1, 0, GameState.CustomCat.TIER_MAX)))


func _process(delta: float) -> void:
	_sync_hud()
	_tick_flow()
	if _unlock_pop != null and _unlock_pop.visible:
		_unlock_t += delta
		_unlock_face.queue_redraw()
		_unlock_cat.queue_redraw()
	if _gacha == null or not (_gacha.is_visible_in_tree()
			or _pull_anim or (_gacha_show != null and _gacha_show.visible)):
		return
	_update_gacha_hover()
	for i in _gacha_rigs.size():
		if _gacha_rigs[i] != null and _gacha_rigs[i].step(delta):
			_gacha_machines[i].queue_redraw()
	# 연출 중에 _pull_t 를 앞당기면(캡처·테스트) 연출을 건너뛰고 결과 트레이로 간다.
	if _gacha_show.visible:
		if _pull_t <= 0.0:
			return
		_gacha_show.finish()
	if not _pull_anim:
		return
	_pull_t += delta
	_gacha_tray.queue_redraw()
	_tick_pull_sound()
	if _pull_t > _gacha_pull_len():
		_end_pull()


func _gacha_sold_out(mode: int) -> bool:
	if mode == GameState.GACHA_GEAR:
		return GameState.weapon_capacity() <= 0
	return GameState.gacha_capacity(mode) <= 0


func _gacha_cap(mode: int) -> int:
	if mode == GameState.GACHA_GEAR:
		return clampi(GameState.weapon_capacity(), 1, Weapons.GACHA_BULK)
	return clampi(GameState.gacha_capacity(mode), 1,
			GameState.GACHA_MAX)


## n장 값 — 장비 뽑기는 Weapons.price (캔 1 / 10장 9, 2026-12-13).
func _gacha_price(n: int, mode: int) -> int:
	if mode == GameState.GACHA_GEAR:
		return Weapons.price(clampi(n, 1, Weapons.GACHA_BULK))
	return GameState.gacha_price(n, mode)


## "최대" — 지금 지갑으로 살 수 있는 장수 (남은 자리를 넘지 않는다). 장비는 캔.
func _gacha_max_draws(mode: int) -> int:
	if mode != GameState.GACHA_GEAR:
		return GameState.gacha_max_draws(mode)
	for n in range(_gacha_cap(mode), 1, -1):
		if Weapons.price(n) <= GameState.cans:
			return n
	return 1


# --- 장비 뽑기 (2026-12-11 원더 "장비 뽑기도 캐릭터와 동일한 뽑기 UI/UX") -----------
## 냥이 뽑기 열과 같은 카드(_build_gacha_col)가 뽑기 탭의 한 열로 선다(_gacha_modes, 2026-12-12) — 보라 기계 ·
## 포함 장비 · 개수 스테퍼 · 초록 뽑기 버튼 · 기계 연출(GachaShow) · 결과 트레이까지 냥이 뽑기와 같다.
## 캡슐에서 냥이 대신 장비 그림이 나온다.


func _on_gear_gacha() -> void:
	if GameState.weapon_capacity() <= 0:
		Sfx.play("error")
		_show_toast(tr("WPN_ALL_MAX"), Color(1.0, 0.55, 0.5))
		return
	var got := GameState.draw_weapons(_gacha_n[GameState.GACHA_GEAR])
	if got.is_empty():
		Sfx.play("error")
		_show_toast(tr("SHOP_NO_CANS"), Color(1.0, 0.55, 0.5))  # 2026-12-13: 장비 뽑기는 캔으로만
		return
	_play_pull(_gear_pull(got), GameState.GACHA_GEAR)


## draw_weapons 결과를 냥이 뽑기 결과와 같은 꼴로 — 처음 얻음·단계 오름이 grade_up(금빛·맨 뒤에서 열림)이다.
func _gear_pull(got: Array) -> Array:
	var pull: Array = []
	for g: Dictionary in got:
		pull.append({"cat": "", "gear": str(g.id), "lv": int(g.lv), "fresh": bool(g.fresh),
				"grade_up": bool(g.fresh) or bool(g.lv_up)})
	return pull


## 연출이 끝난 뒤 한 줄 — 단계가 오른 장비가 있으면 그것, 아니면 마지막 장비의 모은 수.
func _gear_toast(hit: Dictionary, _pull: Array) -> Array:
	var id := str(hit.gear)
	var nm := tr(str(Weapons.NAME_KEY[id]))
	if bool(hit.grade_up):
		var line := tr("GEAR_GOT_NEW").format({"name": nm}) if int(hit.lv) <= 1 \
				else tr("CHAR_STAGE_UP").format({"name": nm, "grade": int(hit.lv)})
		return [line, CREAM]
	var pr := GameState.weapon_progress(id)
	var prog := tr("WPN_MAX") if int(pr[1]) <= 0 else "%d/%d" % [pr[0], pr[1]]
	return [tr("SHOP_GEAR_GOT").format({"name": nm, "prog": prog}), GOLD_COL]


## 장비를 뽑았다 — 모바일 장비 화면이 새 단계를 다시 그린다 (title_mobile.gd 가 덮어쓴다).
func _on_gear_pulled() -> void:
	pass


func _refresh_gacha() -> void:
	GameState.prune_gacha_pick()
	_refresh_free_btn()
	if _gacha_week:
		_gacha_week.queue_redraw()
	for c: Dictionary in _gacha_cols:
		var mode: int = c.mode
		_gacha_n[mode] = clampi(_gacha_n[mode], 1, _gacha_cap(mode))
		(c.count as Label).text = str(_gacha_n[mode])
		var sold_out := _gacha_sold_out(mode)
		var draw_b: Button = c.draw
		draw_b.disabled = sold_out
		_style_draw_btn(draw_b, sold_out)
		for b: Button in c.get("bulk", []):
			b.disabled = sold_out
			_style_draw_btn(b, sold_out)
			if not sold_out and int(b.get_meta("gacha_bulk", 0)) == 1:  # 시안: 여러 장은 노란 버튼
				UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, INK, 26, 16, true, 3, 7)
			(b.get_child(0) as Control).queue_redraw()
		for b: Button in c.steps:
			b.disabled = sold_out
			if b.get_child_count() > 0:
				(b.get_child(0) as Control).queue_redraw()
		(c.face as Control).queue_redraw()
		(c.panel as Control).queue_redraw()
		(c.machine as Control).queue_redraw()
		for ch in (c.panel.get_parent() as Control).get_children():
			if ch is Control:
				(ch as Control).queue_redraw()
	for ui: Control in [_gacha_pick_ui, _gacha_can_ui]:
		if ui != null and ui.has_meta("picked"):
			(ui.get_meta("picked") as Control).queue_redraw()
	for id: String in _gacha_chips:
		_style_gacha_chip(_gacha_chips[id])
	for id: String in _gacha_can_chips:
		_style_gacha_chip(_gacha_can_chips[id])


func _refresh_free_btn() -> void:
	for pair: Array in [[_free_btn, Bm.FREE_GACHA, GameState.GACHA_RANDOM],
			[_free_gear_btn, Bm.FREE_GEAR, GameState.GACHA_GEAR]]:
		var b: Button = pair[0]
		if b == null:
			continue
		var place: String = pair[1]
		b.visible = Bm.free_gacha_on() and (Bm.ads_on() or Bm.vip_on()) and not _gacha_sold_out(int(pair[2]))
		var n := maxi(Bm.free_gacha_n(place), 1)
		var label := tr("BM_FREE_GACHA").format({"n": n})
		if Bm.free_gacha_left(place) <= 0:
			BmUi.set_ad_button(b, tr("BM_FREE_DONE"), "", "", BmUi.DONE)
		elif Bm.vip_on():  # VIP: 광고 없이 바로
			BmUi.set_ad_button(b, label, "", "", BmUi.WAIT if Bm.busy else BmUi.READY, false)
		else:
			BmUi.set_ad_button(b, label, "", "", BmUi.READY if Bm.ad_ready(place) else BmUi.WAIT)


func _style_gacha_chip(b: Button) -> void:
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	(b.get_child(0) as Control).queue_redraw()


func _open_gacha() -> void:
	if _splash:
		_set_splash(false)
	_raise(_gacha)
	_refresh_gacha()
	_gacha.visible = true


func _close_gacha() -> void:
	_gacha.visible = false
	if _gacha_pick_ui:
		_gacha_pick_ui.visible = false
	_gacha_result.visible = false
	_gacha_show.visible = false
	_unlock_pop.visible = false
	_unlock_queue.clear()
	_pull_anim = false
	queue_redraw()


## 배경은 draw 가 그리는 버튼 — 기본 스타일을 비운다.
func _clear_button(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())


## 다음 단계까지의 진행 글자 — "3/5", 만렙이면 "MAX".
func _copies_text(id: String) -> String:
	if GameState.cat_grade(id) >= GameState.GRADE_MAX:
		return "MAX"
	return "%d/%d" % [GameState.copies_have(id), GameState.copies_need(id)]


# --- [개발용 · 출시 빌드에서 제거] 업적/리더보드 확인 패널 -----------------------


func _build_dev_panel() -> void:
	if not DEV_PANEL.ENABLED:
		return
	if OS.get_name() in ["Android", "iOS"] and not OS.is_debug_build():
		return  # 스토어 출시 빌드에는 치트 패널을 넣지 않는다
	_dev = DEV_PANEL.new()
	$UI.add_child(_dev)
	var b := Button.new()
	b.text = "DEV"
	b.size = Vector2(120.0, 44.0)
	b.position = Vector2(24.0, vh - 60.0 - sa.y)
	UiKit.btn_card(b, UiKit.PURPLE_DEEP, 17)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		_dev.open())
	$UI.add_child(b)
	_menu_nodes.append(b)


# --- 랭킹 (피그마 "랭킹" 팝업) --------------------------------------------------------


## 제목 · [주간랭킹 | 누적랭킹] 탭 · 색 프레임 안에 [스테이지 모드 | 무한의 계단] +
## 흰 목록(메달 1~3위 · 이름 · STAGE n · 점수) · 왼쪽 "내 랭킹" 말풍선 · 닫기.
func _build_ranks() -> void:
	_ranks = _make_overlay(tr("RANK_TITLE"), func() -> void: _ranks.visible = false,
			Vector2(minf(vw - 60.0, 1000.0), minf(vh - 100.0, 874.0) if vw >= vh
			else minf(vh - sa.x - sa.y - 240.0, 1300.0)), false, UiKit.DIM_SOFT)
	var body: Control = _ranks.get_meta("body")
	var bw := body.size.x
	var bh := body.size.y
	# 범위 탭 둘.
	var tab_w := (bw - 8.0) / 2.0
	for entry: Array in [[true, tr("RANK_WEEKLY"), 0.0], [false, tr(Ranks.long_key()), tab_w + 8.0]]:
		var sb_btn := Button.new()
		sb_btn.text = str(entry[1])
		sb_btn.position = Vector2(float(entry[2]), 0.0)
		sb_btn.size = Vector2(tab_w, 60.0)
		sb_btn.set_meta("no_lift", true)  # 탭 — 팝업 주 버튼 키우기(UiKit._lift_main_btn)에서 뺀다
		sb_btn.pressed.connect(func() -> void:
			Sfx.play("click")
			_rank_weekly = entry[0]
			_refresh_rank_list()
			Ranks.view(_rank_mode, _rank_weekly))
		body.add_child(sb_btn)
		_rank_scopes[entry[0]] = sb_btn
	# 색 프레임 — 탭 아래 붙어서 목록을 감싼다.
	_rank_frame = Control.new()
	_rank_frame.position = Vector2(0.0, 57.0)
	_rank_frame.size = Vector2(bw, bh - 57.0 - 86.0)
	_rank_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rank_frame.draw.connect(func() -> void:
		var f := _rank_frame
		var col := UiKit.YELLOW if _rank_weekly else UiKit.RANK_BLUE
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.corner_radius_bottom_left = 16
		sb.corner_radius_bottom_right = 16
		f.draw_style_box(sb, Rect2(Vector2.ZERO, f.size))
		UiKit.round_rect(f, Rect2(19.0, 84.0, f.size.x - 38.0, f.size.y - 100.0),
				UiKit.WHITE, 16))
	body.add_child(_rank_frame)
	var mode_w := (bw - 38.0 - 8.0) / 2.0
	for entry: Array in [["classic", tr("MODE_CLASSIC"), 0.0],
			["endless", tr("MODE_ENDLESS"), mode_w + 8.0]]:
		var b := Button.new()
		b.text = str(entry[1])
		b.position = Vector2(19.0 + float(entry[2]), 16.0)
		b.size = Vector2(mode_w, 60.0)
		b.set_meta("no_lift", true)  # 탭 — 팝업 주 버튼 키우기에서 뺀다
		b.pressed.connect(_on_rank_tab.bind(str(entry[0])))
		_rank_frame.add_child(b)
		_rank_tabs[entry[0]] = b
		# 켜진 버튼은 글자 왼쪽에 ➜ (피그마 arrow-forward-thick, 꾸미기 목록과 같은 모양).
		var key := str(entry[0])
		var arrow := Control.new()
		arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.draw.connect(func() -> void:
			if key != _rank_mode:
				return
			var tw := UiKit.text_width(b.text, 22, true)
			var c := Vector2((b.size.x - tw) / 2.0 - 12.0 - 11.0, b.size.y / 2.0)
			arrow.draw_colored_polygon(PackedVector2Array([c + Vector2(-11.0, -3.0),
					c + Vector2(0.0, -3.0), c + Vector2(0.0, -10.0), c + Vector2(11.0, 0.0),
					c + Vector2(0.0, 10.0), c + Vector2(0.0, 3.0), c + Vector2(-11.0, 3.0)]),
					TEXT))
		b.add_child(arrow)
	_rank_sub = Label.new()
	_rank_sub.position = Vector2(19.0, 88.0)
	_rank_sub.size = Vector2(bw - 38.0, 22.0)
	_rank_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_rank_sub, 14 if vw >= vh else 20, UiKit.MUTED)
	_rank_frame.add_child(_rank_sub)
	_rank_status = Label.new()
	_rank_status.position = Vector2(19.0, 108.0 if vw >= vh else 114.0)
	_rank_status.size = Vector2(bw - 38.0, 22.0)
	_rank_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_rank_status, 14 if vw >= vh else 20, UiKit.MUTED)
	_rank_frame.add_child(_rank_status)
	var scroll := ScrollContainer.new()
	var list_y := 132.0 if vw >= vh else 152.0
	scroll.position = Vector2(50.0, list_y)
	scroll.size = Vector2(bw - 100.0, _rank_frame.size.y - list_y - 20.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rank_frame.add_child(scroll)
	_rank_scroll = scroll
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _place_rank_star())
	_rank_list = VBoxContainer.new()
	_rank_list.add_theme_constant_override("separation", 10)
	_rank_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rank_list)
	# 내 랭킹 말풍선 — 프레임 왼쪽 바깥.
	_rank_bubble = Control.new()
	_rank_bubble.position = Vector2(-62.0, bh * 0.66)
	_rank_bubble.size = Vector2(124.0, 96.0)
	if vh > vw:
		# 세로 화면은 카드 왼쪽에 말풍선이 걸칠 여백이 없다 — 닫기 버튼 줄 왼쪽에 한 줄로 둔다.
		_rank_bubble.position = Vector2(0.0, bh - 74.0)
		_rank_bubble.size = Vector2((bw - 250.0) / 2.0 - 16.0, 68.0)
	_rank_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rank_bubble.draw.connect(_draw_rank_bubble)
	body.add_child(_rank_bubble)
	_rank_star = Control.new()
	_rank_star.size = Vector2(84.0, 84.0)
	_rank_star.visible = false
	_rank_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rank_star.draw.connect(_draw_rank_star)
	_rank_frame.add_child(_rank_star)
	var close := Button.new()
	close.text = tr("SET_CLOSE")
	close.size = Vector2(250.0, 68.0)
	close.position = Vector2((bw - 250.0) / 2.0, bh - 74.0)
	UiKit.btn_card(close, UiKit.GRAY_DEEP, 26)
	close.pressed.connect(func() -> void: _ranks.visible = false)
	body.add_child(close)
	_replay_viewer = preload("res://core/scripts/replay_viewer.gd").new()
	$UI.add_child(_replay_viewer)


## 왼쪽 말풍선: "내 랭킹" + 순위 (없으면 -).
func _draw_rank_bubble(ci: Control = null) -> void:
	ci = _rank_bubble
	var mine := Ranks.my_rank(_rank_mode, _rank_weekly)
	if vh > vw:
		var lw := UiKit.text(ci, tr("RANK_MINE"), Vector2(4.0, 43.0), 22, UiKit.MUTED)
		UiKit.text(ci, str(mine) if mine > 0 else "-", Vector2(4.0 + lw + 14.0, 46.0), 32,
				TEXT, true)
		return
	var r := Rect2(0.0, 0.0, ci.size.x, 74.0)
	UiKit.round_rect_outline(ci, r, UiKit.WHITE, 18, 3, TEXT)
	# 꼬리는 둥근 모서리(18)를 피해 아랫변 안쪽에서 나온다.
	var tip := PackedVector2Array([Vector2(r.size.x * 0.52, r.end.y - 3.0),
			Vector2(r.size.x * 0.80, r.end.y + 22.0), Vector2(r.size.x * 0.78, r.end.y - 3.0)])
	ci.draw_colored_polygon(tip, UiKit.WHITE)
	ci.draw_polyline(PackedVector2Array([tip[0], tip[1], tip[2]]), TEXT, 3.0)
	UiKit.text(ci, tr("RANK_MINE"), Vector2(r.size.x / 2.0, 26.0), 16, TEXT, false, 1)
	var rank := Ranks.my_rank(_rank_mode, _rank_weekly)
	UiKit.text(ci, str(rank) if rank > 0 else "-", Vector2(r.size.x / 2.0, 58.0), 28,
			TEXT, true, 1)


## 누적 랭킹 내 줄 옆 별 — 노란 별 + "나의 / 랭킹" 두 줄 (피그마 117:1326).
func _draw_rank_star() -> void:
	var ci := _rank_star
	var c := ci.size / 2.0
	var pts := PackedVector2Array()
	for i in 10:
		var rad := 40.0 if i % 2 == 0 else 20.0
		pts.append(c + Vector2.from_angle(-PI / 2.0 + PI * float(i) / 5.0) * rad)
	ci.draw_colored_polygon(pts, Color("ffdf2b"))
	pts.append(pts[0])
	ci.draw_polyline(pts, UiKit.INK, 3.0, true)
	var words := tr("RANK_MY_STAR").split(" ", false, 1)
	var y0 := c.y + (2.0 if words.size() > 1 else 7.0)
	for i in words.size():
		UiKit.text(ci, words[i], Vector2(c.x, y0 + 14.0 * float(i)), 13, UiKit.INK, true, 1)


## 별을 내 줄 왼쪽(프레임 왼쪽 테에 걸치게)에 둔다. 줄이 목록 밖으로 스크롤되면 숨긴다.
func _place_rank_star() -> void:
	if _rank_star == null:
		return
	if _rank_weekly or _rank_my_row == null or not is_instance_valid(_rank_my_row) \
			or not _rank_my_row.is_inside_tree():
		_rank_star.visible = false
		return
	var inv := _rank_frame.get_global_transform().affine_inverse()
	var mid: Vector2 = inv * _rank_my_row.get_global_transform() \
			* Vector2(0.0, _rank_my_row.size.y / 2.0)
	var top := _rank_scroll.position.y
	var bottom := top + _rank_scroll.size.y
	_rank_star.visible = mid.y > top + 10.0 and mid.y < bottom - 10.0
	_rank_star.position = Vector2(18.0, mid.y) - _rank_star.size / 2.0


func _open_ranks() -> void:
	if _splash:
		_set_splash(false)
	_raise(_ranks)
	_ranks.visible = true
	_refresh_rank_list()
	Ranks.view(_rank_mode, _rank_weekly)


func _on_rank_tab(mode_key: String) -> void:
	Sfx.play("click")
	_rank_mode = mode_key
	_refresh_rank_list()
	Ranks.view(_rank_mode, _rank_weekly)


func _refresh_rank_list() -> void:
	for tab_key: String in _rank_tabs:
		_style_rank_mode(_rank_tabs[tab_key], tab_key == _rank_mode)
	for scope_key: bool in _rank_scopes:
		UiKit.btn_tab(_rank_scopes[scope_key], scope_key == _rank_weekly,
				UiKit.YELLOW if scope_key else UiKit.RANK_BLUE, 24)
	_rank_frame.queue_redraw()
	_rank_bubble.queue_redraw()
	# 누적 랭킹은 말풍선 대신 내 줄 옆 별로 표시한다 (피그마 117:1326).
	_rank_bubble.visible = _rank_weekly
	_rank_my_row = null
	_rank_star.visible = false
	for tab_key: String in _rank_tabs:
		for ch in (_rank_tabs[tab_key] as Control).get_children():
			if ch is Control:
				(ch as Control).queue_redraw()
	_rank_sub.visible = _rank_weekly
	if _rank_weekly:
		_rank_sub.text = tr("RANK_RESET_IN").format(
				{"time": Ranks.week_remaining_text()})
	for child in _rank_list.get_children():
		child.queue_free()
	var mine := Ranks.my_id()
	var local_v := Ranks.board_value(_rank_mode, _rank_weekly)  # 시즌(모바일) / 누적(스팀)
	var list := Ranks.entries(_rank_mode, _rank_weekly)
	if Ranks.online() and Ranks.busy and list.is_empty():
		_rank_status.text = tr("RANK_LOADING")
		return
	var rank := Ranks.my_rank(_rank_mode, _rank_weekly)
	var scope_txt := tr("RANK_SCOPE_WEEK") if _rank_weekly else tr("RANK_SCOPE_MINE")
	if not Ranks.online():
		_rank_status.text = tr("RANK_MY_RANK_MOCK").format({"scope": scope_txt,
				"rank": rank, "value": Ranks.value_text(_rank_mode, local_v)}) if rank > 0 \
				else tr("RANK_NONE_MOCK")
	else:
		_rank_status.text = tr("RANK_MY_RANK").format({"scope": scope_txt, "rank": rank,
				"value": Ranks.value_text(_rank_mode, local_v)}) \
				if rank > 0 else (tr("RANK_NONE") if local_v <= 0
				else tr("RANK_SUBMITTING"))
	if list.is_empty():
		_rank_list.add_child(_rank_row(0, tr("RANK_BE_FIRST"), -1, false))
	for i in mini(list.size(), 50):
		var e: Dictionary = list[i]
		var row := _rank_row(i + 1, str(e.get("name", "???")),
				int(e.get("v", 0)), str(e.get("id")) == mine,
				{} if _rank_weekly else e)
		_rank_list.add_child(row)
		if str(e.get("id")) == mine:
			_rank_my_row = row
			row.item_rect_changed.connect(_place_rank_star)
	_place_rank_star.call_deferred()


## 모드 버튼 — 켜진 쪽은 진노랑 + ↪ 표시, 꺼진 쪽은 흰색.
func _style_rank_mode(b: Button, active: bool) -> void:
	if active:
		UiKit.style_button(b, Color("ffcd03"), Color("ffcd03"), TEXT, 22, 14, true, 3)
	else:
		UiKit.style_button(b, UiKit.WHITE, UiKit.WHITE, TEXT, 22, 14, true, 3)
	b.add_theme_constant_override("outline_size", 0)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sb.shadow_size = 0
		sb.content_margin_bottom = 0.0
		b.add_theme_stylebox_override(st, sb)


## 랭킹 한 줄 — 1~3위는 메달 그림, 그 밖은 번호 원. 이름 · STAGE n · 점수.
func _rank_row(rank: int, name_text: String, v: int, mine: bool,
		entry: Dictionary = {}) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(0.0, 80.0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mode_key := _rank_mode
	row.draw.connect(func() -> void:
		var w := row.size.x
		var bg := Color("fff9ef")
		if rank == 1:
			bg = Color("fff860")
		elif rank == 2:
			bg = Color("e8e8e8")
		elif rank == 3:
			bg = Color("f3c988")
		UiKit.round_rect_outline(row, Rect2(0.0, 0.0, w, 80.0), bg, 16, 3,
				UiKit.GOLD_DEEP if mine else TEXT)
		# 오른쪽 절반은 살짝 더 진한 띠 (피그마 사선 느낌).
		row.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.55, 3.0),
				Vector2(w - 12.0, 3.0), Vector2(w - 12.0, 77.0), Vector2(w * 0.45, 77.0)]),
				Color(0, 0, 0, 0.05))
		if rank >= 1 and rank <= 3:
			UiKit.draw_tex(row, "medal%d.png" % rank, Rect2(6.0, -12.0, 108.0, 100.0))
		elif rank > 0:
			row.draw_circle(Vector2(56.0, 40.0), 27.0, UiKit.WHITE)
			row.draw_arc(Vector2(56.0, 40.0), 27.0, 0.0, TAU, 40, Color(TEXT, 0.15), 2.0)
			UiKit.text(row, str(rank), Vector2(56.0, 50.0), 24 if rank < 1000 else 18,
					TEXT, false, 1)
		var nm := name_text + (tr("RANK_ME_MARK") if mine and rank > 0 else "")
		UiKit.text(row, nm, Vector2(127.0, 51.0), 24, TEXT, true, 0, w * 0.38)
		if v >= 0:
			var vt := Ranks.value_text(mode_key, v)
			var vw_ := UiKit.text(row, vt, Vector2(w - 28.0, 52.0), 28, TEXT, true, 2)
			if mode_key == "classic" and not entry.is_empty():
				var st := int(entry.get("stage", 0))
				if st > 0:
					var sw := UiKit.text(row, str(st), Vector2(w - 28.0 - vw_ - 18.0, 52.0),
							28, TEXT, false, 2)
					UiKit.text(row, tr("RANK_STAGE"), Vector2(w - 28.0 - vw_ - 18.0 - sw - 8.0,
							50.0), 20, Color(TEXT, 0.6), false, 2))
	if not entry.is_empty() and Ranks.has_replay_for(_rank_mode, entry):
		var play := Button.new()
		play.text = "▶"
		play.size = Vector2(56.0, 44.0)
		UiKit.btn_card(play, UiKit.BLUE_DEEP, 16)
		# 줄 폭은 VBox가 나중에 정한다 — 그때 값 왼쪽에 붙인다.
		row.resized.connect(func() -> void:
			play.position = Vector2(row.size.x * 0.5 - 28.0, 18.0))
		play.pressed.connect(func() -> void:
			Sfx.play("click")
			var rep: Dictionary = await Ranks.replay_for(mode_key, entry)
			if rep.is_empty():
				_show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5))
				return
			Achv.unlock(Achv.REPLAY_WATCH)
			_replay_viewer.open(rep, "%s  ·  %s" % [name_text,
					Ranks.value_text(mode_key, v)]))
		row.add_child(play)
	return row


# --- 닉네임 변경 팝업 (피그마 "닉네임 변경") ------------------------------------------


func _build_nick_pop() -> void:
	_nick_pop = _make_overlay(tr("NICK_TITLE"), func() -> void: _nick_pop.visible = false,
			Vector2(800.0, 420.0))  # 피그마 800×373 → 2026-12-25 420 (버튼 화면 120 px)
	var body: Control = _nick_pop.get_meta("body")
	var rule := Label.new()
	rule.text = tr("NICK_RULE")
	rule.position = Vector2(0.0, -14.0)
	rule.size = Vector2(body.size.x, 30.0)
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(rule, 20, TEXT)
	body.add_child(rule)
	_nick_edit = LineEdit.new()
	_nick_edit.position = Vector2(0.0, 45.0)
	_nick_edit.size = Vector2(body.size.x, 70.0)
	for st: String in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()  # 피그마 입력칸: 흰 바탕 · 테 2 #d6d6d6 · 모서리 10
		sb.bg_color = UiKit.WHITE
		sb.set_border_width_all(2)
		sb.border_color = Color("d6d6d6") if st != "focus" else Color("a8a8a8")
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 20.0
		sb.content_margin_right = 20.0
		_nick_edit.add_theme_stylebox_override(st, sb)
	_nick_edit.add_theme_color_override("font_color", UiKit.BTN_TEXT)
	_nick_edit.add_theme_color_override("font_placeholder_color", Color("b5b5b5"))
	_nick_edit.add_theme_color_override("caret_color", UiKit.BTN_TEXT)
	_nick_edit.max_length = 12
	_nick_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick_edit.placeholder_text = tr("NICK_PLACEHOLDER")
	_nick_edit.add_theme_font_size_override("font_size", UiKit.fs(22))
	body.add_child(_nick_edit)
	_nick_hint = Label.new()
	_nick_hint.position = Vector2(0.0, 45.0)
	_nick_hint.size = Vector2(body.size.x, 70.0)
	_nick_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nick_hint.visible = false
	UiKit.label(_nick_hint, 18, UiKit.MUTED)
	body.add_child(_nick_hint)
	var cancel := Button.new()
	cancel.text = tr("UI_CANCEL")
	cancel.size = Vector2(250.0, 71.0)
	cancel.position = Vector2(body.size.x / 2.0 - 250.0 - 10.0, 145.0)
	UiKit.btn_normal(cancel, 30)
	cancel.pressed.connect(func() -> void:
		Sfx.play("click")
		_nick_pop.visible = false)
	body.add_child(cancel)
	_nick_save = Button.new()
	_nick_save.text = tr("NICK_CHANGE")
	_nick_save.size = Vector2(250.0, 71.0)
	_nick_save.position = Vector2(body.size.x / 2.0 + 10.0, 145.0)
	UiKit.btn_primary(_nick_save, 30)
	_nick_save.pressed.connect(func() -> void:
		Sfx.play("click")
		GameState.set_nickname(_nick_edit.text)
		_nick_edit.text = GameState.display_name()
		_show_toast(tr("RANK_RENAMED").format({"name": GameState.display_name()}), CREAM)
		_refresh_currency()
		_nick_pop.visible = false
		if _ranks.visible:
			_refresh_rank_list())
	body.add_child(_nick_save)
	# 2026-12-25 UI/UX: 세로는 본문 폭 · 높이 100(화면 120 px) · 입력 칸과 띄움, 창 373 → 420
	UiKit.pair_row(cancel, _nick_save, Vector2(0.0, 150.0), body.size.x, 100.0, 24.0, 30, false)  # 세로: 부정 왼쪽 · 긍정 오른쪽, 같은 폭 (2026-12-19 · 12-25)


## ⚙ — 스팀 페르소나가 있으면 그 이름을 잠근 채 안내만 보여 준다.
func _open_nick_pop() -> void:
	var account := Platform.user_name().strip_edges()
	_nick_edit.text = GameState.display_name()
	_nick_edit.visible = account == ""
	_nick_save.visible = account == ""
	_nick_hint.visible = account != ""
	_nick_hint.text = tr("RANK_NAME_ACCOUNT")
	_raise(_nick_pop)
	_nick_pop.visible = true
	if account == "":
		_nick_edit.grab_focus()


# --- 캐릭터 페이지 (피그마 "캐릭터 선택") ------------------------------------------------


## 캐릭터 페이지 (피그마 "캐릭터 선택" 74:5728 · 나만의 냥이 119:2921).
## 헤더 줄(유저 HUD · 뒤로가기) 아래 탭 두 장(887×60, 간격 8, 좌우 20 들여) + 흰 본문
## 1822×792. 본문 왼쪽 910 = 상세(탭 0) / 나만의 냥이 프리뷰(탭 1), 오른쪽 = 격자 / 꾸미기.
## 자리 배정은 메뉴의 "캐릭터 변경하기"로 열었을 때만(_pick_seat).
func _build_character_page() -> void:
	_chars = _make_page(func() -> void: _close_chars())
	var head := Label.new()  # 예전 API 호환 (테스트가 head 메타를 읽는다)
	head.text = tr("CHAR_SELECT")
	head.visible = false
	_chars.add_child(head)
	_chars.set_meta("head", head)
	var body_r := _char_body_rect()
	var tab_y := body_r.position.y - CHAR_TAB_H
	var tab_w := (body_r.size.x - 40.0 - CHAR_TAB_GAP) / 2.0
	# 나만의 냥이를 잠시 숨기면(GameState.MYCAT_HIDDEN) "나만의 냥이" 탭을 짓지 않는다.
	for i in (1 if GameState.MYCAT_HIDDEN else 2):
		var t := Button.new()
		t.text = tr("CHAR_TAB_NORMAL") if i == 0 else tr("CHAR_TAB_MINE")
		t.position = Vector2(body_r.position.x + 20.0 + i * (tab_w + CHAR_TAB_GAP), tab_y)
		t.size = Vector2(tab_w, CHAR_TAB_H)
		t.pressed.connect(func() -> void:
			Sfx.play("click")
			_set_char_tab(i))
		_chars.add_child(t)
		_char_tabs.append(t)
	_char_body = Control.new()
	_char_body.position = body_r.position
	_char_body.size = body_r.size
	_char_body.draw.connect(func() -> void:
		if UiKit.jelly_on() and vh > vw and UiKit.rimmed():
			# 세로 블록 스킨: 다른 판과 같은 skin_card — 테를 본문 바깥에 둬 본문 rect 가 곧 크림 면이다
			# (2026-12-05 2차: 테를 안에 그려 큰 그림·격자가 위·왼쪽 테에 붙고 좌우 여백이 달랐다)
			_char_body.draw_style_box(UiKit.skin_card(), Rect2(Vector2.ZERO, _char_body.size))
		elif UiKit.jelly_on():
			UiKit.draw_jelly(_char_body, "glass_panel", Rect2(Vector2.ZERO, _char_body.size), false, 44.0)
		else:
			UiKit.round_rect(_char_body, Rect2(Vector2.ZERO, _char_body.size), UiKit.WHITE, 20)
		# 왼쪽·오른쪽 칸 사이 구분선 (가로 화면).
		if vw >= vh:
			var x := _char_left_rect().size.x
			_char_body.draw_line(Vector2(x, 20.0), Vector2(x, _char_body.size.y - 20.0),
					Color("e6e6e6"), 2.0))
	_chars.add_child(_char_body)
	var left_rect := _char_left_rect()
	var grid_rect := _char_grid_rect()
	_char_left = Control.new()
	_char_left.position = left_rect.position
	_char_left.size = left_rect.size
	_char_left.draw.connect(func() -> void: _draw_char_detail(_char_left))
	_char_body.add_child(_char_left)
	# 대표 캐릭터 설정/해제 — 노란 btn (두께 7은 얼굴 아래로 나온다).
	var lay := _char_detail_layout()
	_char_star = Button.new()
	_char_star.size = (lay.star as Rect2).size
	_char_star.position = (lay.star as Rect2).position
	_char_star.clip_text = true
	_char_star.pressed.connect(func() -> void:
		Sfx.play("click")
		if GameState.selected_cat != _char_view:
			_open_feature_ask())
	_char_left.add_child(_char_star)
	# 모은 냥이 게이지 — 다음 단계까지 몇 마리 남았는지 (누르는 곳이 아니다).
	_char_prog = Control.new()
	_char_prog.size = (lay.keys as Rect2).size
	_char_prog.position = (lay.keys as Rect2).position
	_char_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_char_prog.draw.connect(func() -> void: _draw_char_prog(_char_prog))
	_char_left.add_child(_char_prog)
	# 1~4단계 — 누르면 위 큰 미리보기가 그 단계 모습이 된다.
	for i in GameState.GRADE_MAX:
		var sr: Rect2 = lay.stages[i]
		var sb := Button.new()
		sb.position = sr.position
		sb.size = sr.size
		_clear_button(sb)
		sb.pressed.connect(func() -> void:
			Sfx.play("click")
			_char_stage = i + 1
			_char_left.queue_redraw()
			for o in _char_stage_btns:
				o.queue_redraw())
		sb.draw.connect(func() -> void: _draw_stage_btn(sb, i + 1))
		_char_left.add_child(sb)
		_char_stage_btns.append(sb)
	# 탭 1의 "캐릭터 선택" (피그마 btn 205×56: 얼굴 53 + 얇은 두께 3).
	_char_pick_btn = Button.new()
	_char_pick_btn.text = tr("CHAR_MINE_PICK")
	_char_pick_btn.size = Vector2(205.0, 53.0 if vw >= vh else 72.0)
	_char_pick_btn.position = Vector2(left_rect.size.x - 40.0 - 205.0, 40.0)
	UiKit.style_button(_char_pick_btn, UiKit.WHITE, Color("e9e9e9"), UiKit.BTN_TEXT, 24, 11,
			true, 3, 3)
	_char_pick_btn.pressed.connect(func() -> void:
		if GameState.is_unlocked(_char_view):
			_assign_pick(_char_view)
		else:
			Sfx.play("error"))
	_char_left.add_child(_char_pick_btn)
	# 꾸미기 패널 — 탭 1의 오른쪽 자리.
	_customizer = CAT_CUSTOMIZER.new()
	_char_body.add_child(_customizer)
	_customizer.saved.connect(func() -> void:
		_show_toast(tr("CC_SAVED"), GOLD_COL))
	_char_grid_card = Control.new()
	_char_grid_card.position = grid_rect.position
	_char_grid_card.size = grid_rect.size
	_char_grid_card.draw.connect(func() -> void:
		_draw_char_grid_card(_char_grid_card))
	_char_body.add_child(_char_grid_card)
	_char_scroll = ScrollContainer.new()
	_char_scroll.position = Vector2(CHAR_RIGHT_PAD, CHAR_RIGHT_PAD + CHAR_HEAD_H)
	_char_scroll.size = grid_rect.size - Vector2(CHAR_RIGHT_PAD, CHAR_RIGHT_PAD) * 2.0 			- Vector2(0.0, CHAR_HEAD_H)
	if vh > vw:  # 세로: 격자 좌우 여백을 같게 — 스크롤 바(32 자리)를 오른쪽 여백 안에 둔다 (2026-12-05 2차)
		var side := CHAR_RIGHT_PAD + 16.0
		_char_scroll.position.x = side
		_char_scroll.size.x = grid_rect.size.x - side * 2.0 + 26.0
	_char_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scroll(_char_scroll)
	_char_grid_card.add_child(_char_scroll)
	_char_grid = GridContainer.new()
	_char_grid.columns = _char_grid_cols()
	_char_grid.add_theme_constant_override("h_separation", int(TILE_GAP))
	_char_grid.add_theme_constant_override("v_separation", int(TILE_GAP))
	_char_scroll.add_child(_char_grid)
	# 커스텀 슬롯 줄 — 탭 1 왼쪽 아래 (피그마: 간격 16, 좌우 20 + 칸 여백 20).
	_char_slots = HBoxContainer.new()
	_char_slots.add_theme_constant_override("separation", 16)
	_char_slots.position = Vector2(40.0, left_rect.size.y - 20.0 - _char_slot_size().y)
	_char_slots.size = Vector2(left_rect.size.x - 80.0, _char_slot_size().y)
	_char_left.add_child(_char_slots)
	_build_char_tiles()
	_layout_char_body()
	_build_feature_ask()


## 피그마 scroll 컴포넌트: 흰 트랙(모서리 999, 안쪽 3) + 회색 손잡이(#828282, 폭 12, 검은 테 1).
func _style_scroll(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("f1f1f1")
	track.set_corner_radius_all(99)
	track.content_margin_left = 3.0
	track.content_margin_right = 3.0
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("828282")
	grab.set_corner_radius_all(99)
	grab.set_border_width_all(1)
	grab.border_color = Color.BLACK
	grab.content_margin_left = 6.0
	grab.content_margin_right = 6.0
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab)
	bar.add_theme_stylebox_override("grabber_pressed", grab)
	bar.custom_minimum_size.x = 18.0


# --- 페이지 자리 계산 (가로·세로 화면을 한 코드로) ------------------------------------


func _page_drop() -> float:
	return PAGE_HUD_DROP + sa.x if vh > vw else 0.0


## 흰 본문 자리 (탭 아래) — 피그마 1822×792, 화면 가운데.
## 세로: 단계 버튼 줄 아래 ↔ `전체 캐릭터` 머리줄 사이 (2026-12-05 24 → 46, 버튼 입술이 머리줄에 닿았다).
const CHAR_STAGE_FOOT_V := 46.0
func _char_body_rect() -> Rect2:
	var top := PAGE_HEAD_H + _page_drop() + CHAR_TAB_H
	var w := minf(CHAR_BODY_W, vw - 40.0)
	return Rect2(Vector2((vw - w) / 2.0, top), Vector2(w, vh - sa.y - top - 40.0))


## 본문 안 왼쪽(가로) / 위(세로) 칸 — 본문 로컬 좌표. tab 을 비우면 지금 탭.
func _char_left_rect(tab := -1) -> Rect2:
	if tab < 0:
		tab = _char_tab
	var b := _char_body_rect()
	if vh > vw:
		# 상세 칸 몫 0.52 → 0.6 (2026-12-09 로비 1.2배 — 화면 높이가 1600이 되며 이름·소개 칸이 버튼에 깔렸다)
		var h := CHAR_MINE_H_V if tab == 1 else minf(b.size.y * 0.6,
				CHAR_PAD + CHAR_PLATE_V + 16.0 + CHAR_STAGE_H_V + CHAR_STAGE_FOOT_V)
		return Rect2(Vector2.ZERO, Vector2(b.size.x, minf(h, b.size.y * 0.67)))
	var w := CHAR_LEFT_W * b.size.x / CHAR_BODY_W if tab == 1 else CHAR_SIDE_W
	return Rect2(Vector2.ZERO, Vector2(w, b.size.y))


func _char_grid_rect(tab := -1) -> Rect2:
	var b := _char_body_rect()
	var l := _char_left_rect(tab)
	if vh > vw:
		return Rect2(Vector2(0.0, l.size.y), Vector2(b.size.x, b.size.y - l.size.y))
	return Rect2(Vector2(l.size.x, 0.0), Vector2(b.size.x - l.size.x, b.size.y))


## 탭 0 상세 칸의 자리들 — plate(큰 미리보기) · stages[4] · info(이름·소개) · star · keys.
func _char_detail_layout() -> Dictionary:
	var size := _char_left_rect(0).size
	var n: int = GameState.GRADE_MAX
	var gap := 10.0
	var stages: Array[Rect2] = []
	# PC용 Google Play Games 가로 로비는 탭 바 때문에 판이 낮다 — 세로처럼 미리보기 옆에 이름을 두되
	# 단계 칸·버튼을 낮춘다 (docs/systems/play_pc.md)
	if ScreenFit.landscape and vw > vh:
		var inner2 := size.x - CHAR_PAD * 2.0
		var st_h := 118.0
		var bh := 62.0
		var ph2 := size.y - CHAR_PAD - 14.0 - st_h - 24.0
		var plate2 := Rect2(CHAR_PAD, CHAR_PAD, minf(ph2, inner2 * 0.48), ph2)
		var ix2 := plate2.end.x + 26.0
		var iw2 := size.x - CHAR_PAD - ix2
		var keys2 := Rect2(ix2, plate2.end.y - bh, iw2, bh)
		var star2 := Rect2(ix2, keys2.position.y - 12.0 - bh, iw2, bh)
		var sw2 := (inner2 - gap * (n - 1)) / n
		for i in n:
			stages.append(Rect2(CHAR_PAD + i * (sw2 + gap), plate2.end.y + 14.0, sw2, st_h))
		return {"plate": plate2, "stages": stages,
				"info": Rect2(ix2, CHAR_PAD, iw2, star2.position.y - 10.0 - CHAR_PAD),
				"star": star2, "keys": keys2}
	if vh > vw:
		var inner := size.x - CHAR_PAD * 2.0
		var ph := size.y - CHAR_PAD - 16.0 - CHAR_STAGE_H_V - CHAR_STAGE_FOOT_V
		var pw := minf(ph, inner * 0.54)
		var plate := Rect2(CHAR_PAD, CHAR_PAD, pw, ph)
		var ix := plate.end.x + 30.0
		var iw := size.x - CHAR_PAD - ix
		var sw := (inner - gap * (n - 1)) / n
		for i in n:
			stages.append(Rect2(CHAR_PAD + i * (sw + gap), plate.end.y + 16.0, sw,
					CHAR_STAGE_H_V))
		return {"plate": plate, "stages": stages,
				"info": Rect2(ix, CHAR_PAD, iw, ph - 250.0),
				"star": Rect2(ix, plate.end.y - 197.0, iw, 80.0),
				"keys": Rect2(ix, plate.end.y - 87.0, iw, 80.0)}
	var p := CHAR_SIDE_PAD
	var w := size.x - p * 2.0
	var btn_y := size.y - p - 7.0 - 64.0
	var info := Rect2(p, btn_y - 150.0, w, 140.0)
	var sy := info.position.y - CHAR_STAGE_H
	var cw := (w - gap * (n - 1)) / n
	for i in n:
		stages.append(Rect2(p + i * (cw + gap), sy, cw, CHAR_STAGE_H))
	var bw := (w - 16.0) / 2.0
	return {"plate": Rect2(p, p, w, sy - 12.0 - p), "stages": stages, "info": info,
			"star": Rect2(p, btn_y, bw, 64.0), "keys": Rect2(p + bw + 16.0, btn_y, bw, 64.0)}


func _char_grid_cols() -> int:
	if vh > vw:
		# 태블릿·폴드는 폭에 맞춰 칸을 더 늘어놓는다 (한 칸 210px 이상).
		var inner := _char_grid_rect(0).size.x - CHAR_RIGHT_PAD * 2.0 - 32.0
		return clampi(int((inner + TILE_GAP) / (260.0 + TILE_GAP)), CHAR_GRID_COLS_V, 8)
	return maxi(1, mini(CHAR_GRID_COLS, max_tiles_per_row))


## 격자 칸 크기 — 피그마 195×190 (세로 화면은 폭에 맞춰 줄인다).
func _char_tile_size() -> Vector2:
	var cols := _char_grid_cols()
	var inner := _char_grid_rect(0).size.x - CHAR_RIGHT_PAD * 2.0 - 32.0
	var w := (inner - TILE_GAP * (cols - 1)) / cols
	return Vector2(floorf(w), floorf(TILE_SIZE.y * w / TILE_SIZE.x))  # 폭을 꽉 채운다


## 탭 1의 커스텀 슬롯 타일.
func _char_slot_size() -> Vector2:
	return TILE_SIZE


## 타일 다시 깔기 — 디자인 냥이는 격자(탭 0), 커스텀 슬롯은 탭 1의 줄.
func _build_char_tiles() -> void:
	for box: Control in [_char_grid, _char_slots]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_tiles.clear()
	var tile := _char_tile_size()
	var slot := _char_slot_size()
	for cat: Dictionary in GameState.all_cats():
		if GameState.is_custom_cat(str(cat.id)):
			var b := _make_tile(cat, slot)
			_char_slots.add_child(b)
			_tiles[cat.id] = b
		else:
			var b := _make_tile(cat, tile)
			_char_grid.add_child(b)
			_tiles[cat.id] = b
	if GameState.can_add_custom_slot():
		_char_slots.add_child(_make_add_tile(slot))


## "+" 타일 — 나만의 캐릭터를 담을 빈 슬롯을 하나 더 연다.
func _make_add_tile(tile := TILE_SIZE) -> Button:
	var b := Button.new()
	b.custom_minimum_size = tile
	b.size = tile
	b.text = "+"
	UiKit.style_button(b, Color("e0e0e0"), Color("e0e0e0"), Color(TEXT, 0.45), 54, 16, true, 0)
	b.add_theme_constant_override("outline_size", 0)
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		sb.shadow_size = 0
		sb.content_margin_bottom = 0.0
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func() -> void:
		var id := GameState.add_custom_slot()
		if id == "":
			Sfx.play("error")
			_show_toast(tr("CHAR_SLOT_FULL"), UiKit.MUTED)
			return
		Sfx.play("buy")
		_show_toast(tr("CHAR_SLOT_NEW").format(
				{"n": GameState.custom_slots}), UiKit.PURPLE_DEEP)
		_char_view = id
		_build_char_tiles()
		_refresh_char_page())
	return b


## 캐릭터 페이지는 두 가지로 열린다:
##   seat false — 둘러보기 (도감·성장·꾸미기. 자리는 안 건드린다)
##   seat true — 메뉴의 "캐릭터 변경하기" (좌석에 앉힐 냥이를 고른다)
func _open_chars(seat := false) -> void:
	if _splash:
		_set_splash(false)
	_pick_seat = seat
	_char_view = _first_unlocked(GameState.selected_cat)
	_refresh_chars_head()
	_raise(_chars)
	_refresh_char_page()
	_chars.visible = true


func _refresh_chars_head() -> void:
	var head: Label = _chars.get_meta("head")
	head.text = tr("CHAR_SELECT")


func _close_chars() -> void:
	_chars.visible = false
	_pick_seat = false
	_refresh_seats()


func _first_unlocked(id: String) -> String:
	if GameState.is_unlocked(id):
		return id
	for cat in GameState.all_cats():
		if GameState.is_unlocked(cat.id):
			return str(cat.id)
	return "cream"


## 탭 전환 — 탭 1로 가면 첫 커스텀 슬롯을, 탭 0으로 가면 좌석 냥이(또는 첫 냥이)를 펼친다.
func _set_char_tab(i: int) -> void:
	if GameState.MYCAT_HIDDEN:
		i = 0
	if i == 1:
		if not GameState.is_custom_cat(_char_view):
			_char_view = GameState.custom_slot_id(1)
	elif GameState.is_custom_cat(_char_view):
		_char_view = _first_unlocked(GameState.selected_cat)
		if GameState.is_custom_cat(_char_view):
			_char_view = "cream"
	_refresh_char_page()


## 탭에 따라 어느 카드가 보이는지 — 탭 1은 오른쪽이 꾸미기 패널.
func _layout_char_body() -> void:
	var custom := GameState.is_custom_cat(_char_view)
	_char_tab = 1 if custom else 0
	_customizer.visible = custom
	_char_grid_card.visible = not custom
	_char_slots.visible = custom
	_char_pick_btn.visible = custom
	# 탭마다 상세 칸 크기가 다르다 — 일반 냥이는 격자가, 나만의 냥이는 꾸미기가 넓다.
	_char_left.size = _char_left_rect().size
	_char_pick_btn.position.x = _char_left.size.x - 40.0 - _char_pick_btn.size.x
	_char_slots.position.y = _char_left.size.y - 20.0 - _char_slot_size().y
	_char_slots.size.x = _char_left.size.x - 80.0
	_char_prog.visible = not custom
	for sb in _char_stage_btns:
		sb.visible = not custom
	if custom:
		var g := _char_grid_rect()
		_customizer.set_area(Rect2(g.position + Vector2(CHAR_RIGHT_PAD, CHAR_RIGHT_PAD),
				g.size - Vector2(CHAR_RIGHT_PAD, CHAR_RIGHT_PAD) * 2.0))
	for i in _char_tabs.size():
		UiKit.btn_tab(_char_tabs[i], i == _char_tab,
				UiKit.YELLOW if i == 0 else UiKit.RED_TAB, 30)


func _refresh_char_page() -> void:
	if _chars == null:
		return
	_layout_char_body()
	var unlocked := GameState.is_unlocked(_char_view)
	var custom := GameState.is_custom_cat(_char_view)
	_char_star.visible = unlocked and not custom
	# 버튼은 **명시적으로** 대표로 찍어 둔 냥이에게만 "해제"다 (featured_cat()은
	# 비어 있으면 좌석 냥이를 돌려주므로 그걸로 판단하면 해제가 안 먹는다).
	var featured := GameState.selected_cat == _char_view
	if _char_stage_for != _char_view:
		_char_stage_for = _char_view
		_char_stage = maxi(1, GameState.cat_grade(_char_view))
	# 잠긴 냥이는 대표 버튼이 없으니 가로 화면에서 게이지가 그 자리까지 쓴다.
	var lay := _char_detail_layout()
	var kr: Rect2 = lay.keys
	if not unlocked and vw >= vh:
		kr = (lay.star as Rect2).merge(kr)
	_char_prog.position = kr.position
	_char_prog.size = kr.size
	_char_prog.queue_redraw()
	for sb in _char_stage_btns:
		sb.queue_redraw()
	# 지금 대표(= 플레이 캐릭터)면 누를 것이 없다 — `★ 대표 캐릭터`로 알리기만 한다.
	_char_star.text = tr("CHAR_FEATURE_ON") if featured else tr("CHAR_FEATURE_SET_BTN")
	UiKit.btn_yellow(_char_star, 28 if vh > vw else 24)
	_char_star.disabled = featured
	_customizer_on = custom
	if _customizer_on:
		_customizer.open(_char_view)
	_refresh_tiles()
	_char_body.queue_redraw()
	_char_left.queue_redraw()
	_char_grid_card.queue_redraw()


## 타일에서 고른 냥이를 좌석에 앉힌다 (즉시 저장).
func _assign_pick(cat_id: String) -> void:
	Sfx.play("buy")
	GameState.select_cat(cat_id)
	_refresh_currency()
	_refresh_char_page()
	_refresh_seats()


func _make_tile(cat: Dictionary, tile := TILE_SIZE) -> Button:
	var b := Button.new()
	b.custom_minimum_size = tile
	b.size = tile
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: _on_tile_pressed(cat))
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void: _draw_tile(face, cat))
	b.add_child(face)
	_style_tile(b, cat)
	return b


## 타일 배경은 face가 그린다 — 버튼 스타일은 비운다.
func _style_tile(b: Button, _cat: Dictionary) -> void:
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())


## 격자 타일 (피그마 cat list 195×190, 모서리 10): 펼친 냥이 = 노랑 #ffcd03 + 체크,
## 보통 = #f9f9f9, 잠김 = #e0e0e0 + 회색 실루엣 + 흐린 글자. 위 26px 뱃지 줄 · 냥이 66×80 ·
## 이름 16 · 진행 알약(▦ n/26, 12) · 등급 바 4칸.
func _draw_tile(ci: Control, cat: Dictionary) -> void:
	var ts := ci.size
	var k := maxf(1.0, ts.x / TILE_SIZE.x) * (1.12 if vh > vw else 1.0)  # 세로는 글자를 더 키운다
	var id := str(cat.id)
	var unlocked: bool = GameState.is_unlocked(id)
	var viewing := _chars != null and _chars.visible and id == _char_view
	var custom := GameState.is_custom_cat(id)
	var bg := Color("f9f9f9")
	if viewing:
		bg = Color("ffcd03")
	elif not unlocked:
		bg = Color("e0e0e0")
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ts), bg, 10)
	if _is_chosen(id) and not viewing:
		UiKit.round_rect_outline(ci, Rect2(Vector2.ZERO, ts).grow(-1.0), Color(0, 0, 0, 0), 10,
				3, Color("dfb302"))
	if viewing:
		UiKit.check_badge(ci, Vector2(ts.x - 6.0 - 13.0, 6.0 + 13.0), 13.0, Color("272727"))
	elif not unlocked:
		UiKit.lock_icon(ci, Vector2(ts.x - 22.0, 22.0), 22.0)
	var ink := Color("272727") if unlocked else Color("9a9a9a")
	var ck := maxf(1.0, ts.x / TILE_SIZE.x)
	var cat_r := Rect2(ts.x / 2.0 - 40.0 * ck, (28.0 if vh > vw else 32.0) * ck, 80.0 * ck,
			80.0 * ck)
	if custom:
		cat_r.position.y = 40.0
	var fit := _fit_cat(cat_r)
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false,
			GameState.cat_skin(id) if unlocked else GameState.cat_shadow_skin(id))
	var name_y := cat_r.end.y + 4.0 + 16.0 * k
	UiKit.text(ci, tr(str(cat.name)), Vector2(ts.x / 2.0, name_y), int(16.0 * k), ink, true, 1,
			ts.x - 20.0)
	if custom:
		return
	# 진행 알약 — 테 #d6d6d6 · 모서리 4 · 모은 수/필요 수 (12).
	var prog := _copies_text(id)
	var pfs := int(12.0 * k * (1.15 if vh > vw else 1.0))
	var pw := UiKit.text_width(prog, pfs, true) + 12.0 * k
	var pill := Rect2(ts.x / 2.0 - pw / 2.0, name_y + 6.0, pw, 20.0 * k)
	UiKit.round_rect_outline(ci, pill, Color(1, 1, 1, 0.0) if viewing else Color(1, 1, 1, 0.0),
			4, 1, Color("d6d6d6") if not viewing else Color(0, 0, 0, 0.25))
	UiKit.text(ci, prog, Vector2(pill.get_center().x, pill.end.y - 5.0 * k), pfs,
			ink, true, 1)
	_draw_grade_pips(ci, id, pill.end.y + 6.0, ts.x, viewing)


## 캐릭터 상세의 "모은 냥이" 게이지 — 윗줄 왼쪽 이름표·오른쪽 n/필요 수, 가운데 막대,
## 아랫줄 "n마리 더 모으면 k단계". 만렙·잠김은 한 줄 안내만.
func _draw_char_prog(ci: Control) -> void:
	var id := _char_view
	var r := Rect2(Vector2.ZERO, ci.size)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "btn_white", r, false, 30.0)
		r = UiKit.skin_face("btn_white", r, false, 30.0)  # 블록: 글자·막대는 안쪽 면에만 (2026-12-04)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.WHITE, 16, 3, UiKit.INK)
	var grade := GameState.cat_grade(id)
	var big := 22 if vh > vw else 18
	var small := 17 if vh > vw else 15
	var pad := 16.0
	var blk := r.position != Vector2.ZERO  # 블록 스킨이라 안쪽 면으로 좁혔다
	var top := 8.0 if blk else 12.0
	var w := r.size.x - pad * 2.0
	if grade >= GameState.GRADE_MAX:
		UiKit.text(ci, tr("CHAR_COPIES_MAX"), r.get_center() + Vector2(0.0, big * 0.36),
				big, UiKit.INK, true, 1, w)
		return
	var have := GameState.copies_have(id)
	var need := GameState.copies_need(id)
	var hint := tr("CHAR_COPIES_LOCKED") if grade == 0 else tr("CHAR_COPIES_NEXT").format(
			{"left": need - have, "grade": grade + 1})
	if grade == 0 and GameState.is_battle_cat(id):
		hint = tr("CHAR_COPIES_BATTLE")  # 대전 보상 냥이 — 뽑기 안내 대신 (모바일만)
	elif grade == 0 and GameState.is_package_cat(id):
		hint = tr("CHAR_COPIES_PKG")  # 상점 주간 패키지 전용 냥이 (package.md)
	if blk and r.size.y < big * 3.2:
		# 블록 스킨: 안쪽 면이 세 줄엔 낮다 — 윗줄 "모은 냥이 3/10" + 오른쪽 안내, 아랫줄 막대 (2026-12-04)
		var by := r.position.y + 6.0 + big * 0.8
		var lw := UiKit.text(ci, tr("CHAR_COPIES_LABEL"), Vector2(r.position.x + pad, by), big,
				UiKit.INK, true, 0, w * 0.4)
		var cw := UiKit.text(ci, "%d / %d" % [have, need], Vector2(r.position.x + pad + lw + 10.0, by),
				big, UiKit.INK, true)
		var room := w - lw - cw - 24.0
		UiKit.text(ci, hint, Vector2(r.end.x - pad, by), small, UiKit.MUTED, false, 2, room)
		var bh := minf(18.0, r.end.y - by - 10.0)
		UiKit.draw_jelly_bar(ci, Rect2(r.position.x + pad, r.end.y - 5.0 - bh, w, bh),
				float(have) / need)
		return
	UiKit.text(ci, tr("CHAR_COPIES_LABEL"), r.position + Vector2(pad, top + big * 0.8), big, UiKit.INK, true,
			0, w * 0.62)
	UiKit.text(ci, "%d / %d" % [have, need], r.position + Vector2(r.size.x - pad, top + big * 0.8), big,
			UiKit.INK, true, 2)
	var bar := Rect2(r.position.x + pad, r.get_center().y - 3.0, w, 12.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly_bar(ci, Rect2(r.position.x + pad, r.get_center().y - (9.0 if blk else 8.0), w, 20.0 if blk else 22.0), float(have) / need)
	else:
		UiKit.round_rect(ci, bar, Color("e7ecf1"), 6)
	if have > 0 and not UiKit.jelly_on():
		var fill := bar
		fill.size.x = maxf(bar.size.y, bar.size.x * have / need)
		UiKit.round_rect(ci, fill, UiKit.GREEN, 6)
	UiKit.text(ci, hint, Vector2(r.get_center().x, r.end.y - (8.0 if blk else 10.0)), small, UiKit.MUTED, false, 1, w)


## 등급 바 — 4칸(높이 8, 간격 2, 양 끝 둥글게). 채운 칸 #272727, 빈 칸 #d2d2d2
## (노란 타일 위에서는 흰색).
func _draw_grade_pips(ci: Control, id: String, y: float,
		width: float = TILE_SIZE.x, on_yellow := false) -> void:
	var top: int = GameState.GRADE_MAX
	var grade := GameState.cat_grade(id)
	var pad := 14.0
	var gap := 2.0
	var w := (width - pad * 2.0 - gap * (top - 1)) / top
	for i in top:
		var r := Rect2(pad + i * (w + gap), y, w, 8.0)
		var col := Color("272727") if i < grade else (UiKit.WHITE if on_yellow else Color("d2d2d2"))
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		if i == 0:
			sb.corner_radius_top_left = 4
			sb.corner_radius_bottom_left = 4
		if i == top - 1:
			sb.corner_radius_top_right = 4
			sb.corner_radius_bottom_right = 4
		ci.draw_style_box(sb, r)


## 타일 누르기 = 그 냥이를 펼쳐 보기만 한다. 플레이 캐릭터는 `대표 캐릭터 설정`을 해야 바뀐다
## (2026-12-04 원더 — 예전에는 누르는 즉시 장착됐다).
func _on_tile_pressed(cat: Dictionary) -> void:
	_char_view = str(cat.id)
	Sfx.play("click")
	_refresh_char_page()


func _is_chosen(id: String) -> bool:
	return GameState.selected_cat == id


# --- 오른쪽 카드: 캐릭터 격자 ------------------------------------------------------


func _draw_char_grid_card(ci: Control) -> void:
	# 흰 본문 카드가 배경 — 머리줄(보유 수)만 그리고 격자는 타일이 각자 그린다.
	var cats := GameState.design_cats()
	var owned := 0
	for cat: Dictionary in cats:
		owned += 1 if GameState.is_unlocked(str(cat.id)) else 0
	var fs := 28 if vh > vw else 24
	var y := CHAR_RIGHT_PAD + 30.0
	var w := UiKit.text(ci, tr("CHAR_ALL"), Vector2(CHAR_RIGHT_PAD + 4.0, y), fs,
			Color("2e1d00"), true)
	UiKit.text(ci, tr("CHAR_ALL_OWNED").format({"n": owned, "m": cats.size()}),
			Vector2(CHAR_RIGHT_PAD + 4.0 + w + 16.0, y), fs - 2, Color("7d7d7d"))


# --- 왼쪽: 펼친 냥이 (큰 미리보기 · 단계 · 소개) / 나만의 냥이 -------------------------


## 상세 칸: 큰 미리보기 판(고른 단계 모습 + 단계 알약 + 그 단계에 붙는 파츠) → 단계 버튼 4개
## → 이름 · 상태 태그 · 소개. 대표 설정과 보유 키캡은 버튼 노드다.
func _draw_char_detail(ci: Control) -> void:
	var id := _char_view
	var cat := GameState.get_cat(id)
	if GameState.is_custom_cat(id):
		_draw_mine_detail(ci)
		return
	var unlocked := GameState.is_unlocked(id)
	var up := vh > vw
	var lay := _char_detail_layout()
	var plate: Rect2 = lay.plate
	var reached := GameState.cat_grade(id) >= _char_stage
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "tile_yellow" if reached else "tile_gray", plate, false, 48.0)
	else:
		UiKit.round_rect(ci, plate, Color("fff3c4") if reached else Color("e9eef4"), 24)
	var gains: Array[String] = []
	for k in GameState.CustomCat.tier_gain_names(str(cat.get("char", "")), _char_stage - 2):
		gains.append(tr(k))
	# 세로(모바일)는 단계 알약·미리보기 알약·파츠 문구가 없다 (2026-12-03 원더) — 판에는 냥이만,
	# 단계를 바꿔도 같은 크기로 선다. (예전에는 파츠 문구 줄 유무로 냥이 크기가 달라졌다.)
	var foot := 14.0 if up else (46.0 if not gains.is_empty() else 14.0)
	var head := 24.0 if up else 60.0
	var fit := _fit_cat(Rect2(plate.position.x, plate.position.y + head, plate.size.x,
			plate.size.y - head - foot))
	# 아직 못 연 단계도 제 색으로 — 모으면 어떤 모습이 되는지 미리 본다.
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false,
			GameState.cat_skin(id, _char_stage - 1))
	var pfs := 24 if up else 20
	var ph := 44.0 if up else 38.0
	if not up:
		UiKit.pill(ci, tr("CHAR_REWARD_STEP").format({"n": _char_stage}),
				plate.position + Vector2(16.0, 16.0), ph, pfs, Color("2e1d00"), UiKit.WHITE, true,
				16.0, 3, Color("97832a"))
	if not reached and not up:
		var t := tr("CHAR_STAGE_PREVIEW")
		var tw := UiKit.text_width(t, pfs, true) + 32.0
		UiKit.pill(ci, t, Vector2(plate.end.x - 16.0 - tw, plate.position.y + 16.0), ph, pfs,
				UiKit.WHITE, Color("6f7f92"), true, 16.0)
	if not gains.is_empty() and not up:
		UiKit.text(ci, tr("CHAR_UNLOCK_PARTS_GAIN").format({"parts": ", ".join(gains)}),
				Vector2(plate.get_center().x, plate.end.y - 16.0), pfs, Color("5c4a1e"), true, 1,
				plate.size.x - 32.0)
	# 이름 + 상태 태그, 소개.
	var info: Rect2 = lay.info
	var tag := ""
	if _is_chosen(id):
		tag = tr("CHAR_FEATURE_TAG")
	elif GameState.is_battle_cat(id):
		tag = tr("CHAR_BATTLE_TAG")  # 얻는 곳 = 대전 (모바일만, 잠김보다 먼저)
	elif GameState.is_package_cat(id):
		tag = tr("CHAR_PKG_TAG")  # 얻는 곳 = 상점 주간 패키지 (잠김보다 먼저)
	elif not unlocked:
		tag = tr("CHAR_REWARD_LOCKED")
	var nfs := 44 if up else 38
	var base := info.position.y + (48.0 if up else 50.0)
	var tag_fs := 22 if up else 18
	var tag_w := UiKit.text_width(tag, tag_fs, true) + 40.0 if tag != "" else 0.0
	var nw := UiKit.text(ci, tr(str(cat.name)), Vector2(info.position.x, base), nfs,
			Color("2e1d00"), true, 0, info.size.x - tag_w - 12.0)
	if tag != "":
		UiKit.pill(ci, tag, Vector2(info.position.x + nw + 12.0, base - 32.0), 38.0, tag_fs,
				Color("2e1d00"), Color("fff2c1"), true, 20.0, 3, Color("97832a"))
	var dfs := UiKit.fs(28 if up else 22)
	ci.draw_multiline_string(UiKit.font(), Vector2(info.position.x, base + dfs + 18.0),
			tr("%s_DESC" % str(cat.name)), HORIZONTAL_ALIGNMENT_LEFT, info.size.x, dfs,
			5 if up else 3, Color.BLACK if unlocked else Color(0, 0, 0, 0.5))


## 단계 버튼 하나: 그 단계 모습 + 단계 이름 + 상태. 보고 있는 단계는 노란 테,
## 아직 못 연 단계는 회색 실루엣 + 자물쇠.
func _draw_stage_btn(ci: Control, lvl: int) -> void:
	var grade := GameState.cat_grade(_char_view)
	var done := grade >= lvl
	var on := lvl == _char_stage
	var r := Rect2(Vector2.ZERO, ci.size)
	var tile := "tile_yellow" if on else ("tile_peach" if done else "tile_gray")
	# 세로 블록 스킨: 고른 단계는 캐릭터 카드와 같은 두꺼운 블록 테 (2026-12-05 2차, UiKit.select_rim_begin)
	var rim_sel := on and vh > vw and UiKit.jelly_on() and UiKit.rimmed()
	if rim_sel:
		tile = "tile_peach" if done else "tile_gray"
		UiKit.select_rim_begin(ci, r.size, 30.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, tile, r.grow(-2.0), false, 30.0)
	else:
		UiKit.round_rect_outline(ci, r.grow(-2.0), Color("fff3c4") if done else Color("e0e0e0"), 16,
				5 if on else 2, Color("ffb300") if on else Color("cfcfcf"))
	var up := vh > vw
	var fs := 24 if up else 18
	# 블록 스킨: 냥이·글자·자물쇠는 타일의 안쪽 면(테·아래 두께 제외)에만 (2026-12-04 원더)
	var block := UiKit.jelly_on() and UiKit.rimmed()
	var f := UiKit.skin_face(tile, r.grow(-2.0), false, 30.0) if block else r
	var art := Rect2(f.position.x + 6.0, f.position.y + 8.0, f.size.x - 12.0, f.size.y - fs - 24.0) \
			if block else Rect2(8.0, 22.0, r.size.x - 16.0, r.size.y - fs - 38.0)
	var fit := _fit_cat(art)
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false,
			GameState.cat_skin(_char_view, lvl - 1) if done
			else GameState.cat_shadow_skin(_char_view, lvl - 1))
	UiKit.text(ci, tr("CHAR_REWARD_STEP").format({"n": lvl}),
			Vector2(f.get_center().x, f.end.y - (8.0 if block else 12.0)), fs,
			Color("2e1d00") if done else Color("4f4f4f"), true, 1, f.size.x - 16.0)
	if not done:
		UiKit.lock_icon(ci, Vector2(f.end.x - 20.0, f.position.y + 20.0) if block
				else Vector2(r.end.x - 24.0, 24.0), 18.0 if block else 20.0)
	if rim_sel:
		UiKit.select_rim_end(ci)


## 탭 1 왼쪽 (피그마 119:3229, 안쪽 20): 연살구 판(#fff7ed, 모서리 10, 위 20 아래 50)
## 안에 톱니 장식 · 오른쪽 위 "캐릭터 선택" · 슬롯 이름(40) · 냥이 · 안내 두 줄(30 / 20),
## 그 아래 슬롯 타일 줄.
func _draw_mine_detail(ci: Control) -> void:
	var w := ci.size.x
	var slots_top := _char_slots.position.y
	var plate := Rect2(20.0, 20.0, w - 40.0, slots_top - 30.0 - 20.0)
	UiKit.round_rect(ci, plate, Color("fff7ed"), 10)
	for g: Array in [[Vector2(158.0, 215.0) if vw >= vh else Vector2(40.0, 130.0), 94.0], [Vector2(564.0, 130.0), 59.0],
			[Vector2(313.0, 53.0), 32.0]]:
		var at: Vector2 = plate.position + (g[0] as Vector2) + Vector2(g[1], g[1])
		_draw_gear(ci, at, g[1] as float, Color("ffe2bd"))
	var id := _char_view
	var cat := GameState.get_cat(id)
	var cx := plate.get_center().x
	var name_y := 123.0 if vw >= vh else 72.0
	UiKit.text(ci, tr(str(cat.name)), Vector2(cx, plate.position.y + name_y),
			40, Color("2e1d00"), true, 1, plate.size.x - 260.0)
	var skin: Dictionary = _customizer.preview_skin() if _customizer_on \
			else GameState.cat_skin(id)
	var art := 180.0 if vw >= vh else clampf(plate.size.y - 95.0 - 140.0, 140.0, 320.0)
	var fit := _fit_cat(Rect2(cx - art / 2.0, plate.position.y + (150.0 if vw >= vh else 95.0),
			art, art))
	Player.paint_cat(ci, fit[1], fit[0], 0.0, true, false, skin)
	UiKit.text(ci, tr("CHAR_MINE_TITLE"), Vector2(cx, plate.end.y - 50.0 - 36.0), 30,
			Color.BLACK, true, 1, plate.size.x - 40.0)
	UiKit.text(ci, tr("CHAR_MINE_SUB"), Vector2(cx, plate.end.y - 50.0),
			24 if vh > vw else 20, Color.BLACK,
			false, 1, plate.size.x - 40.0)


## 톱니 장식 하나 (피그마 나만의 냥이 판의 둥근 톱니) — 몸통 원 + 둥근 이 8개 + 가운데 구멍.
func _draw_gear(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var teeth := 8
	var tw := r * 0.46
	var th := r * 0.34
	for i in teeth:
		var a := TAU * i / teeth
		ci.draw_set_transform(at, a + PI / 2.0, Vector2.ONE)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(tw * 0.28))
		ci.draw_style_box(sb, Rect2(-tw / 2.0, -r, tw, th + r * 0.2))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(at, r * 0.76, col)
	ci.draw_circle(at, r * 0.3, Color("fff7ed"))


# --- 대표 캐릭터 확인 팝업 ---------------------------------------------------------


func _build_feature_ask() -> void:
	_feature_ask = _make_overlay(tr("CHAR_FEATURE_TITLE"),
			func() -> void: _feature_ask.visible = false, Vector2(800.0, 660.0))  # 2026-12-25 603 → 660: 안내 두 줄
	var body: Control = _feature_ask.get_meta("body")
	var ask := Label.new()
	ask.text = tr("CHAR_FEATURE_ASK")
	ask.position = Vector2(0.0, -20.0)
	ask.size = Vector2(body.size.x, 100.0)  # 2026-12-25 UI/UX: 한 줄 30 → 두 줄 84 (36 px 단계 글자가 한 줄에 맞춰 줄었다)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ask.clip_text = true
	ask.set_meta("tf_min", 0.6)  # 긴 번역은 TextFit 이 두 줄에 맞춰 줄인다 (2026-12-19 13개 언어 점검)
	UiKit.label(ask, 20, TEXT)
	body.add_child(ask)
	_feature_face = Control.new()
	_feature_face.position = Vector2(0.0, 70.0)
	_feature_face.size = Vector2(body.size.x, 300.0)
	_feature_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feature_face.draw.connect(func() -> void:
		Player.paint_cat(_feature_face, Vector2(_feature_face.size.x / 2.0, 200.0),
				200.0, 0.0, true, false, GameState.cat_skin(_char_view)))
	body.add_child(_feature_face)
	var cancel := Button.new()
	cancel.text = tr("UI_CANCEL")
	cancel.size = Vector2(250.0, 71.0)
	cancel.position = Vector2(body.size.x / 2.0 - 250.0 - 10.0, body.size.y - 71.0)
	UiKit.btn_normal(cancel, 30)
	cancel.pressed.connect(func() -> void:
		Sfx.play("click")
		_feature_ask.visible = false)
	body.add_child(cancel)
	var ok := Button.new()
	ok.text = tr("CC_SAVE")
	ok.size = Vector2(250.0, 71.0)
	ok.position = Vector2(body.size.x / 2.0 + 10.0, body.size.y - 71.0)
	UiKit.btn_primary(ok, 30)
	ok.pressed.connect(func() -> void:
		Sfx.play("record")
		GameState.set_feature_cat(_char_view)
		Voice.say(_char_view, "pick")  # 대표로 정하면 그 냥이가 한마디 (voice.md 3절)
		_show_toast(tr("CHAR_FEATURE_SET").format(
				{"name": tr(str(GameState.get_cat(_char_view).name))}), GOLD_COL)
		_feature_ask.visible = false
		_refresh_currency()
		_refresh_char_page()
		_refresh_seats()
		queue_redraw())
	body.add_child(ok)


func _open_feature_ask() -> void:
	_raise(_feature_ask)
	_feature_face.queue_redraw()
	_feature_ask.visible = true


func _refresh_tiles() -> void:
	for id: String in _tiles:
		(_tiles[id].get_child(0) as Control).queue_redraw()
	queue_redraw()


# --- Currency + toast ---------------------------------------------------------


## 모바일 BM — 충전 팝업·뽑기 확률 팝업 (docs/systems/bm.md).
func _build_bm() -> void:
	_charge = CHARGE_POPUP.new()
	_odds = GACHA_ODDS.new()
	for p: Control in [_charge, _odds]:
		$UI.add_child(p)
		_overlays.append(p)
	Bm.changed.connect(func() -> void:
		_refresh_currency()
		_refresh_free_btn())


## 상단 고정 유저 HUD — ⚙는 닉네임 팝업, [+]는 충전 팝업(결제·광고가 없으면 상점).
func _build_user_hud() -> void:
	_user_hud = USER_HUD.new()
	add_child(_user_hud)
	_user_hud.gear_pressed.connect(_open_nick_pop)
	_user_hud.plus_pressed.connect(_on_plus)


## 재화 [+] (kind = "gold" / "cans"). 모바일 타이틀은 상점 페이지를 연다.
func _on_plus(kind: String) -> void:
	if Bm.charge_on():
		_charge.open(_charge.TAB_GOLD if kind == "gold" else _charge.TAB_CANS)
	elif _gacha != null and not _gacha.visible:
		_open_gacha()


## 플랫폼 타이틀이 따로 얹은 전체 화면 페이지가 떠 있는가 (HUD를 페이지 모양으로).
func extra_page_open() -> bool:
	return false


## 이 팝업이 떠 있으면 HUD 를 감추나 — core(PC 가로)는 늘 감춘다. 모바일 세로 로비는 팝업을 위 바 아래에 두고
## HUD 를 딤 아래처럼 어둡게 남긴다(title_mobile.gd, 2026-12-17 원더 "상세보기 팝업을 띄웠을 때 상단 메뉴가 사라지고 있어").
func _popup_hides_hud(_o: Control) -> bool:
	return true


func _sync_hud() -> void:
	if _user_hud == null:
		return
	# 팝업은 화면 가운데 큰 카드라 위 줄의 HUD(제 층에 떠서 딤 위로 올라온다)와 겹친다.
	var popup := false
	for o: Control in _overlays:
		if is_instance_valid(o) and o.visible and _popup_hides_hud(o):
			popup = true
			break
	if _splash or (_modes and _modes.visible) or popup:
		_user_hud.visible = false
		return
	_user_hud.visible = true
	if _settings and _settings.visible:
		_user_hud.header = "lv_only"
	elif (_chars and _chars.visible) or (_gacha and _gacha.visible) or extra_page_open():
		_user_hud.header = "page"
	else:
		_user_hud.header = "menu"


func _refresh_currency() -> void:
	if _user_hud:
		_user_hud.refresh()


func _build_toast() -> void:
	_toast = Label.new()
	_toast.position = Vector2((vw - 1000.0) / 2.0, vh - 125.0 - sa.y)
	_toast.size = Vector2(1000.0, 40.0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", UiKit.fs(24))
	_toast.add_theme_font_override("font", UiKit.font_bold())
	_toast.add_theme_color_override("font_outline_color", INK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.visible = false
	$UI.add_child(_toast)


func _show_toast(text: String, col: Color) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", col)
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)


# --- Backdrop -----------------------------------------------------------------


## 흐르는 배경·무대 냥이 앞발(피그마 프로토타입)은 시간으로 그리므로 매 프레임 다시 그린다.
## 페이지가 화면을 덮고 있으면 그 페이지 배경만, 아니면 타이틀 바탕과 무대 냥이를.
func _tick_flow() -> void:
	var covered := false
	for bg: Control in _flow_bgs:
		if is_instance_valid(bg) and bg.is_visible_in_tree():
			bg.queue_redraw()
			covered = true
	if covered:
		return
	queue_redraw()
	if is_instance_valid(_stage_cat) and _stage_cat.is_visible_in_tree():
		_stage_cat.queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	UiKit.paint_backdrop(self, vp, 0, true)



## 스플래시 — 조각 로고(피그마 main 프로토타입, TitleLogo) 가운데 + "Press to play".
## 로고는 2초마다 조각들이 통통 튀고, Press to play 는 마우스를 올리면 30 → 40으로 커진다
## (피그마 UI kit "Press to play" 기본/hover 변형).
func _draw_logo() -> void:
	var sz: Vector2 = TitleLogo.Data.SIZE
	var w := minf(vw * 0.603, vw - 80.0)
	var h := w * sz.y / sz.x
	if h > vh * 0.66:
		h = vh * 0.66
		w = h * sz.x / sz.y
	if vh > vw:
		w = minf(vw * 0.8, vh * 0.5)  # 세로는 폭이 좁다 — 로고를 더 크게
		h = w * sz.y / sz.x
	var at := Vector2((vw - w) / 2.0, vh * 0.107 if vw >= vh else vh * 0.2)
	TitleLogo.paint(self, Rect2(at, Vector2(w, h)), Time.get_ticks_msec() / 1000.0)
	if preload("res://platform/crazy_games.gd").on():
		_draw_cg_subtitle(at.y + h, w)
	_draw_press_to_play()
	queue_redraw()  # 로고 애니메이션 · 깜빡임 · 호버


## CrazyGames 판 부제 — 포털에 올린 게임 이름 "Cat-Tris: Tetris Block Escape" 가 게임 안 제목과 같아야 해서
## 로고("Cat-Tris") 아래에 부제를 글자로 단다. 게임 이름이라 언어와 상관없이 영어 그대로 (2026-12-21, crazygames.md 7.1절).
const CG_SUBTITLE := "Tetris Block Escape"


func _draw_cg_subtitle(logo_bottom: float, logo_w: float) -> void:
	var f := UiKit.font_black()
	var isz := UiKit.fit_size(f, CG_SUBTITLE, logo_w, int(round(logo_w * 0.085)))
	var tw := f.get_string_size(CG_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x
	var pos := Vector2((vw - tw) / 2.0, logo_bottom + isz * 1.1)
	draw_string_outline(f, pos, CG_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, maxi(6, isz / 5), UiKit.INK)
	draw_string(f, pos, CG_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, UiKit.WHITE)


const PRESS_SIZE := 30.0       # 피그마 Press to play 기본: 9 Black 30, 자간 1.5
const PRESS_SIZE_HOVER := 40.0  # hover: 40, 자간 2
const PRESS_HOVER_TIME := 0.12  # 커지고 작아지는 데 걸리는 시간(초)
var _press_hover := 0.0  # 0 = 기본, 1 = 호버
var _press_ms := 0


## "Press to play" — 마우스가 글자 판(피그마 a 338×70) 위에 있으면 커진다. 호버 중엔 깜빡이지 않는다.
func _draw_press_to_play() -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _press_ms) / 1000.0, 0.0, 0.1) if _press_ms > 0 else 0.0
	_press_ms = now
	var base_y := vh * 0.897 if vw >= vh else vh * 0.86 - sa.y  # 글자 기준선
	var hit := Rect2(vw / 2.0 - 169.0, base_y - 52.0, 338.0, 70.0)
	var on := hit.has_point(get_local_mouse_position())
	_press_hover = move_toward(_press_hover, 1.0 if on else 0.0, dt / PRESS_HOVER_TIME)
	var e := ease(_press_hover, -2.0)
	var size := lerpf(PRESS_SIZE, PRESS_SIZE_HOVER, e) * (1.6 if vh > vw else 1.0)
	var gap := lerpf(1.5, 2.0, e)
	var pulse := lerpf(0.75 + 0.25 * sin(now / 400.0), 1.0, e)
	var f := UiKit.font_black()
	var s := tr("MENU_PRESS_TO_PLAY")
	var isz := int(round(size))
	isz = UiKit.fit_size(f, s, vw - 40.0, isz)
	var tw := 0.0
	for ch in s:
		tw += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x + gap
	tw -= gap
	# 커질 때 글자 가운데 높이가 그대로 있게 기준선을 내린다.
	var y := base_y + (size - PRESS_SIZE) * 0.35
	var outline := int(round(6.0 * size / PRESS_SIZE))
	for pass_i in 2:
		var x := (vw - tw) / 2.0
		for ch in s:
			if pass_i == 0:
				draw_string_outline(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, isz,
						outline, UiKit.INK)
			else:
				draw_string(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, isz,
						Color(1, 1, 1, pulse))
			x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x + gap


## 무대 — 이번 판에 나갈 냥이가 플레이 버튼 위에 선다.
func _draw_seats() -> void:
	var id := GameState.selected_cat
	# 피그마 "선택" 프로토타입: 무대 냥이가 앞발을 흔든다 (_tick_flow가 매 프레임 다시 그린다).
	var skin: Dictionary = GameState.cat_skin(id).duplicate()
	skin["wave"] = float(Time.get_ticks_msec()) / 1000.0
	Player.paint_cat(_stage_cat, _cat_anchor, _cat_size, 0.0, true, false, skin)
