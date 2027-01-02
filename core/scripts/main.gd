extends Node2D
## Entry point: wires the board to the UI, handles restart, pause and
## returning to the title screen. The board mode comes from GameState.mode.

const CREAM := Color(0.956863, 0.890196, 0.784314)
const GOLD := Color(1.0, 0.85, 0.35)

const UiKit := preload("res://core/scripts/ui_kit.gd")
const TOUCH_GESTURE := preload("res://core/scripts/touch_gesture.gd")
const TouchLayout := preload("res://core/scripts/touch_layout.gd")
const SETTINGS_PANEL := preload("res://core/scripts/settings_panel.gd")
const GOAL_METER := preload("res://core/scripts/goal_meter.gd")
const TextFit := preload("res://core/scripts/text_fit.gd")  # 세로 글자 자동 맞춤 (docs/art/ui_spacing.md 6절)
const FEVER_METER := preload("res://core/scripts/fever_meter.gd")
const USER_HUD := preload("res://core/scripts/user_hud.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const PIECE_FLYER := preload("res://core/scripts/piece_flyer.gd")
const TURN_WIPE := preload("res://core/scripts/turn_wipe.gd")
const REVIVE_PROMPT := preload("res://core/scripts/revive_prompt.gd")
const REPLAY_DRIVER := preload("res://core/scripts/replay_driver.gd")
const REPLAY_BAR := preload("res://core/scripts/replay_bar.gd")
const RunSuspend := preload("res://core/scripts/run_suspend.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
## 계기판 카드(타이틀과 같은 흰 카드): 열의 폭과 카드가 그 둘레에 두는 여백.
const HUD_COL_W := 305.0
const HUD_CARD_PAD := Vector2(25.0, 24.0)
const HUD_NEXT_H := 195.0  # NEXT 남색 판 높이 (피그마)
const KeyBinds := preload("res://core/scripts/key_binds.gd")
## 오른쪽 계기판 열의 자리. 모드마다 켜지는 줄이 달라서 씬에 박힌 y를 그대로 쓰면
## 서로 겹친다 — 가로 화면 계기판의 y는 `_layout_stat_column()` 한 곳에서만 정한다.
const HUD_COL_X := 1254.0
const HUD_COL_TOP := 62.0
const HUD_ROW_GAP := 30.0  # 줄과 줄 사이 (사이에 구분선이 간다)
const HUD_CAPTION_GAP := 6.0  # 제목 ↔ 숫자
const HUD_CAPTION_H := 22.0
# 세로 화면 오른쪽 열 — 우물(≈234~846) 오른쪽 여백에 서는 좁은 카드.
const HUD_P_COL_X := 884.0
const HUD_P_COL_W := 158.0
const HUD_P_COL_TOP := 40.0
const HUD_P_ROW_GAP := 22.0
# 세로 화면 왼쪽 열(NEXT · 피버 게이지) — 카드 오른쪽 끝이 우물 왼쪽 벽(≈234)
# 앞에서 멈추도록 x 30~196에 맞춘다 (main_mobile.tscn의 NEXT offset과 같은 값).
const HUD_P_LEFT_X := 30.0
const HUD_P_LEFT_W := 166.0
# 세로 화면 씬(main_mobile.tscn) 좌표가 그려진 기준 크기. 모바일은 stretch aspect가
# expand라 태블릿(더 넓다)·긴 폰(더 길다)에서는 뷰포트가 이보다 커진다 — `_layout_portrait()`.
const PORTRAIT_DESIGN := Vector2(1080.0, 1920.0)
# 세로 화면에서 터치 덱이 차지하는 아래 몫(덱 윗선 = 화면 아래 - 이 값).
const PORTRAIT_DECK_H := 520.0

# 세로 side 배치: 우물 틀 윗변(큰 숫자 카드 아래) · strip 배치: 위 한 줄의 자리와 높이.
const HUD_P_SIDE_TOP := 186.0
const HUD_P_STRIP_Y := 14.0
const HUD_P_STRIP_H := 248.0  # 2026-12-05: 블록 테(위 귀 34 · 아래 25)를 카드 안에 그리며 196 → 232, 테 아래 틈으로 248
## 세로 계기판 카드는 테를 안에 그린다 — 글자가 위 테(귀 34)에 붙지 않게 카드 안 위쪽을 이만큼 더 비운다
## (2026-12-05 2차, "NEXT" 가 테에 닿아 보였다). 카드 자리는 그대로 두고 내용을 내렸다.
const HUD_P_AIR := 22.0
## 아래 테(glass_panel 아래 입술 ≈ 25)도 카드 안에 그려서 카드 여백 24 로는 글자 아랫선이 테에 닿았다
## (2026-12-05 UI 전체 점검: "30층"·LEVEL "5"). 세로 카드 아래 여백에 더한다.
const HUD_P_AIR_B := 10.0
const HUD_P_MAX_SCALE := 1.4  # 세로 우물 배율 상한 (칸 64px 기준)
const HUD_P_CAPTION_H := 26.0  # 세로 소제목은 20px (14px은 폰에서 5pt쯤이다)

## 세로 화면이 설계 폭보다 넓을 때 오른쪽 열이 밀려난 거리 (`_layout_portrait()`).
var _p_dx := 0.0
var _p_strip := false  # 길쭉한 폰 — 계기판을 위 한 줄로
var _p_scale := 1.0  # 세로 우물 배율 (두 모드 공통)
var _safe := Vector2.ZERO  # 위·아래 안전 여백
var _deck_h := PORTRAIT_DECK_H
var _laid_vp := Vector2.ZERO
var _backdrop: Control
var _gesture: Control  # 조작 1~4안의 터치 판 (세로 + 설정에서 골랐을 때만)
var _skill_btn: Control  # 무기 스킬 버튼 (docs/systems/weapons.md) — 덱에 코드로 붙인다
var _skill_cool_seen := -1.0
## Play PC 가로에서 무기 버튼을 둘 자리(화면 좌표). 비어 있으면 가로에서는 숨긴다 — 서바이벌 판(coop_main.gd)만
## 넣는다. 마우스로 눌러도, 키(skill = C)로 써도 된다 (docs/systems/play_pc.md 11절).
var skill_land := Rect2()
var _touch_applied := -1  # 지금 덱에 깔린 조작 방식 (GameState.TOUCH_*)
var _skip_btn: Button
var _big_fs := 0  # 세로 큰 숫자의 기본 글자 크기 (0 = 가로 화면)
var _floor_pop: Label  # 큰 층수 옆에 떠 있는 "+N" (한 번에 하나)

@onready var board: EscapeBoard = $Board
@onready var score_title: Label = $UI/ScoreTitle
@onready var score_label: Label = $UI/ScoreLabel
@onready var level_title: Label = $UI/LevelTitle
@onready var level_label: Label = $UI/LevelLabel
@onready var height_title: Label = $UI/HeightTitle
@onready var height_label: Label = $UI/HeightLabel
@onready var best_title: Label = $UI/BestTitle
@onready var best_label: Label = $UI/BestLabel
@onready var record_label: Label = $UI/RecordLabel
@onready var flash_rect: ColorRect = $UI/FlashRect
@onready var milestone_label: Label = $UI/MilestoneLabel
@onready var lines_title: Label = $UI/LinesTitle
@onready var lines_label: Label = $UI/LinesLabel
@onready var goal_label: Label = $UI/GoalLabel
@onready var pause_label: Label = $UI/PauseLabel
@onready var death_popup: Control = $PopupLayer/DeathPopup
@onready var help_label: Label = $UI/HelpLabel

var height := 0
var record_broken := false
var height_tween: Tween
var record_tween: Tween
var goal_meter: Control  # classic: the LINES goal drawn as a rack of tiles
var fever_meter: Control  # endless: the fever-time gauge
# Gold already paid out this run.
var gold_awarded := 0
var xp_awarded := 0  # 이 판이 이미 지급한 계정 경험치 (중복 지급 방지)
var settings_panel: Control  # doubles as the pause menu (volume sliders)
var revive_prompt: Control  # 부활 창 (결과창보다 먼저, 판마다 한 번)
var _revive_pending := false  # 부활 창이 떠 있다 — 정산은 아직
var user_hud: CanvasLayer  # 타이틀과 같은 자리·같은 카드의 유저 정보 HUD
var piece_flyer: Control  # NEXT 카드 → 우물로 넘어오는 블록 조각 연출
var turn_wipe: Control  # 턴 규칙: 차례가 바뀔 때 화면 전체 전환 연출 (turn_wipe.gd)
var _flyer_armed := false  # 판을 열 때의 첫 블록은 예고된 적이 없다
## 계기판 뒤에 깔리는 흰 카드(들)를 그리는 레이어와, 카드가 감쌀 노드 묶음.
var hud_cards: Control
var hud_groups: Array = []
var hud_dividers: Array[float] = []  # 계기판 줄 사이 구분선 y (가로 화면)
var key_hint: Control  # 좌하단 조작 안내 카드 (실제 키 바인딩으로 그린다)
## 리플레이 보기 (docs/systems/replay.md): 랭킹에서 연 기록을 이 씬 그대로 다시 튼다.
## 판은 꼭두각시(board.puppet)라 스스로 움직이지 않고, 조작 버튼 대신 재생 조작 바가 선다.
var replaying := false
var _replay: Dictionary = {}  # {"data", "header"} — Replays.take_pending()
var replay_driver: Node
var replay_bar: Control
## 판 이어하기 (docs/systems/run_suspend.md): 타이틀에서 `이어하기`로 연 판의 저장(Engine 메타
## "resume_run") — 판을 연 뒤 덮는다. `_bg_saved` = 앱이 뒤로 가며 적어 둔 저장이 있다(돌아오면 지운다).
var _resume: Dictionary = {}
var _bg_saved := false


## 인게임은 1080×1920 판 그대로 — 우물이 좁아지지 않게 (docs/systems/mobile_layout.md 1절)
func _enter_tree() -> void:
	ScreenFit.use_zoom(self, ScreenFit.GAME_ZOOM)


func _make_settings_panel() -> Control:
	return SETTINGS_PANEL.new()


func _ready() -> void:
	preload("res://core/scripts/ui_motion.gd").watch_presses(self)
	if Replays.has_pending():
		_replay = Replays.take_pending()
		replaying = true
	if Engine.has_meta("resume_run"):
		var rr: Variant = Engine.get_meta("resume_run")
		Engine.remove_meta("resume_run")
		if rr is Dictionary and not replaying \
				and int((rr as Dictionary).get("mode", -1)) == GameState.mode:
			_resume = rr
	_build_backdrop()
	$UI/NextPreview.set("board", board)  # 회전·내리기 없는 판: NEXT 를 나올 방향 그대로 그린다
	EventBus.score_changed.connect(func(v: int) -> void:
		score_label.text = str(v)
		_fit_value(score_label))
	EventBus.level_changed.connect(func(v: int) -> void: level_label.text = str(v))
	EventBus.lines_changed.connect(func(v: int) -> void: lines_label.text = str(v))
	EventBus.height_changed.connect(_on_height_changed)
	EventBus.ore_collected.connect(_on_ore_collected)
	EventBus.next_piece_changed.connect(_on_next_piece)
	EventBus.game_started.connect(_on_game_started)
	EventBus.game_over.connect(_on_game_over)
	death_popup.restart_pressed.connect(_restart)
	death_popup.title_pressed.connect(_to_title)
	var endless := GameState.mode == GameState.MODE_ENDLESS
	var classic := GameState.mode == GameState.MODE_CLASSIC
	level_title.visible = not endless and not classic
	level_label.visible = not endless and not classic
	score_title.visible = true
	score_label.visible = true
	lines_title.visible = true
	lines_label.visible = true
	height_title.visible = true
	height_label.visible = true
	best_title.visible = true
	best_label.visible = true
	if classic:
		# Arcade cabinet HUD: LEVEL is the board you're on, TOP is the high score,
		# and LINES is a rack of tiles rather than a number.
		height_title.text = "LEVEL"
		best_title.text = "TOP SCORE"
		lines_title.text = "LINES"
		# 설명 문구는 두지 않는다 — 아케이드 계기판만 남긴다.
		goal_label.visible = false
		_build_goal_meter()
		# 시험용 "다음 레벨" 버튼 — 리플레이에는 없고, 출시(릴리스) 빌드에도 없다
		# (2026-12-08 원더 "빼줘"). 디버그 빌드에서만 보인다.
		if not replaying and OS.is_debug_build():
			_build_skip_level_button()
		EventBus.classic_level_started.connect(_on_classic_level_started)
		EventBus.classic_level_progress.connect(_on_classic_level_progress)
		EventBus.classic_level_cleared.connect(_on_classic_level_cleared)
	if endless:
		# 설명 문구는 두지 않는다 — 계기판만 남긴다 (스테이지 모드와 같은 규칙).
		goal_label.visible = false
		# 피버타임은 모바일 규칙 판(세로·Play PC)에서 뺐다 (2026-12-07 원더) — 게이지 카드도 없다.
		if not _phone_rules():
			_build_fever_meter()
			EventBus.fever_changed.connect(_on_fever)
	height_label.pivot_offset = height_label.size / 2.0
	milestone_label.pivot_offset = milestone_label.size / 2.0
	if get_viewport_rect().size.y > get_viewport_rect().size.x:
		# Portrait: the endless camera keeps the pit behind the help-line slot,
		# and the touch buttons explain themselves — drop the text everywhere.
		help_label.visible = false
	_build_user_hud()
	piece_flyer = PIECE_FLYER.new()
	$PopupLayer.add_child(piece_flyer)
	$PopupLayer.move_child(piece_flyer, 0)  # 결과 팝업·설정 아래에 깔린다
	turn_wipe = TURN_WIPE.new()
	$PopupLayer.add_child(turn_wipe)
	$PopupLayer.move_child(turn_wipe, 0)  # 결과 팝업·설정 아래에 깔린다
	revive_prompt = REVIVE_PROMPT.new()
	revive_prompt.accepted.connect(_on_revive_yes)
	revive_prompt.declined.connect(_on_revive_no)
	$PopupLayer.add_child(revive_prompt)
	settings_panel = _make_settings_panel()
	settings_panel.closed.connect(_on_settings_closed)
	settings_panel.quit_requested.connect(_to_title)
	settings_panel.suspend_requested.connect(_suspend_to_title)
	settings_panel.give_up_requested.connect(_give_up)
	settings_panel.touch_scheme_changed.connect(_on_touch_scheme)
	$PopupLayer.add_child(settings_panel)
	Sfx.play_bgm("game")
	# 턴·간편 규칙은 모바일 세로에서만 (PC 가로 규칙은 그대로) — 판 도중에는 바꾸지 않는다.
	# PC용 Google Play Games 가로(ScreenFit.landscape)는 휴대폰과 대전·랭킹을 같이 쓰므로
	# 규칙도 휴대폰과 같다 — 화면만 가로다 (docs/systems/play_pc.md).
	var rules_now := _rules_now()
	for k: String in rules_now:
		board.set(k, rules_now[k])
	if not _resume.is_empty():
		# 이어하기: 그 판을 시작한 규칙 그대로 (판 도중 바꾼 규칙은 다음 새 판부터)
		RunSuspend.apply_rules(board, _resume)
	if replaying:
		# 리플레이는 기록한 판의 규칙으로 그린다 (턴·간편 규칙에 따라 판 모양이 다르다).
		var rules: Dictionary = (_replay.data as Dictionary).get("rules", {})
		board.simple = bool(rules.get("simple", board.simple))
		board.turn = bool(rules.get("turn", board.turn))
		board.aim = bool(rules.get("aim", false)) and board.turn
		board.no_float = bool(rules.get("no_float", board.no_float))
		board.no_fever = bool(rules.get("no_fever", board.no_fever))
		board.clear_floors = bool(rules.get("clear_floors", board.clear_floors))
		board.bombs = bool(rules.get("bombs", false))  # 예전 기록에는 폭탄이 없다
		board.no_spin = bool(rules.get("no_spin", false))  # 예전 기록은 회전이 있던 판
		board.weapons = false  # 리플레이는 기록된 그림(wfx)만 다시 튼다 — 스킬 버튼 없음
		board.held_weapon = str(rules.get("weapon", ""))  # 냥이가 든 무기 그림은 그대로 보인다
	if get_viewport_rect().size.y > get_viewport_rect().size.x:
		TextFit.install(get_tree())  # 긴 번역이 버튼 밖으로 나가지 않게 (세로만, 2026-12-17)
	_layout_portrait()  # 세로는 우물 배율까지 여기서 정한다 — 판을 열기 전에
	_laid_vp = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_viewport_resized)
	if replaying:
		_on_game_started()
		board.start_replay(_replay.data)
	else:
		board.start_game()
		if not _resume.is_empty():
			_apply_resume()
	if not endless:  # endless is camera-driven; fixed pits get scaled to fit
		_fit_board()
	# 자리 → 톤앤매너 → 카드 순서. 모드별로 켜진 줄이 다 정해진 뒤라야 열을 쌓을 수
	# 있고, 열을 쌓은 뒤라야 계기판을 감싸는 카드의 자리를 알 수 있다.
	_layout_stat_column()
	_tone_hud()
	_layout_portrait()  # 폰트가 정해진 뒤 숫자 폭을 다시 잰다
	if ScreenFit.landscape:
		_layout_touch_land()
	_build_hud_cards()
	if replaying:
		_start_replay()


## 지금 설정(GameState)대로 정한 판 규칙. 턴·간편 규칙은 모바일 세로에서만 (PC 가로 규칙은 그대로).
## PC용 Google Play Games 가로(ScreenFit.landscape)는 휴대폰과 대전·랭킹을 같이 쓰므로
## 규칙도 휴대폰과 같다 — 화면만 가로다 (docs/systems/play_pc.md).
func _rules_now() -> Dictionary:
	var vp0 := get_viewport_rect().size
	var phone := vp0.y > vp0.x or ScreenFit.landscape
	# 냥이 조준(RULES_AIM)은 턴 규칙 위에 선다 — 블록 차례에도 냥이를 움직인다 (docs/systems/aim_rules.md).
	var aim := GameState.rules == GameState.RULES_AIM and phone
	return {
		"simple": GameState.simple_rules and phone,
		"aim": aim,
		"turn": (GameState.rules == GameState.RULES_TURN or aim) and phone,
		"no_float": phone,  # 모바일은 풍선 점프 없음 (규칙과 상관없이)
		"kind_hits": phone,  # 모바일: 사망 판정 봐주기 — 살짝 걸친 깔림·폭탄은 산다 (2026-12-10, docs/systems/kind_hits.md)
		"air_moves": phone,  # 모바일: 벽 붙기·반대편 벽 점프·이단 점프 (2026-12-09, docs/systems/air_moves.md)
		"no_dash": phone,  # 모바일: 좌우 대시 없음 — 블록 옆으로 보내기는 장비 '냥냥 장풍' (2026-12-17 원더, docs/systems/weapons.md 2.5절)
		"pin_landed": phone,  # 모바일: 앉은 블록은 아래가 부서져도 내려오지 않는다 (2026-12-10, docs/systems/pin_landed.md)
		"no_fever": phone,  # 모바일 무한: 피버타임 없음 (2026-12-07)
		"clear_floors": phone,  # 모바일 무한: 줄을 지우면 지운 만큼 층이 오른다
		"no_spin": GameState.no_spin_rules and phone,  # 회전·내리기 없음, 블록은 무작위 회전으로 나온다 (2026-12-09, docs/systems/no_spin.md)
		"bombs": phone,  # 모바일 무한: 폭탄 방해 요소 (2026-12-08, 무한 고유 — docs/systems/endless_bomb.md)
		"weapons": phone,  # 냥이 무기 스킬 (2026-12-09, 스테이지·무한·대전 공통, docs/systems/weapons.md)
	}


## 일시정지에서 규칙을 바꿨다 — 지금 판의 규칙과 설정이 다르다 (다음 판을 열 때 씬을 새로 연다).
func _rules_changed() -> bool:
	var now := _rules_now()
	for k: String in now:
		if board.get(k) != now[k]:
			return true
	return false


# --- 판 이어하기 (docs/systems/run_suspend.md) ----------------------------------


## 이 판을 저장해 두고 나갈 수 있는가 — 모바일 세로의 스테이지·무한, 살아서 하는 중인 판만.
## 대전(battle_main.gd)은 덮어써서 늘 거짓이다 (나가기 = 포기).
func _can_suspend() -> bool:
	var vp := get_viewport_rect().size
	return not replaying and vp.y > vp.x and not ScreenFit.landscape and board.playing \
			and board.player != null and board.player.alive and not _revive_pending \
			and (GameState.mode == GameState.MODE_CLASSIC or GameState.mode == GameState.MODE_ENDLESS)


func _suspend_save() -> bool:
	if not _can_suspend():
		return false
	var extra := {"height": height, "record_broken": record_broken}
	return RunSuspend.write(RunSuspend.capture(board, extra))


## 일시정지 > `타이틀로 나가기`: 판을 저장하고 타이틀로. 정산은 하지 않는다 (판은 끝나지 않았다).
func _suspend_to_title() -> void:
	if not _suspend_save():
		_to_title()
		return
	GameState.save_game()  # 판 중에 주운 골드 블록 몫
	preload("res://core/scripts/scene_fade.gd").go(get_tree(), "res://core/scenes/boot.tscn")  # 세로만 짧은 페이드 (12-25 UI/UX 3차)


## 일시정지 > `포기하기`: 판을 여기서 끝내고 결과(기록·골드·경험치)를 정산한다. 부활은 묻지 않는다.
func _give_up() -> void:
	if not board.playing:
		return
	RunSuspend.discard(GameState.mode)
	board.playing = false
	board.is_paused = false
	settings_panel.visible = false  # close() 를 거치면 판이 다시 풀린다
	Sfx.play("death")
	_finish_run(0.4, tr("POP_GAVE_UP_TITLE"))


## 막 연 판에 저장한 판을 덮고, 계기판을 그 판의 값으로 맞춘 뒤 일시정지 메뉴를 띄운다
## (손을 올릴 틈 — `계속하기`로 이어서 한다).
func _apply_resume() -> void:
	RunSuspend.apply(board, _resume)
	var m: Dictionary = _resume.get("main", {})
	record_broken = bool(m.get("record_broken", false))
	_flyer_armed = false
	EventBus.next_piece_changed.emit(board.next_type)
	EventBus.lines_changed.emit(int(board.total_lines))
	EventBus.level_changed.emit(int(board.level))
	if GameState.mode == GameState.MODE_CLASSIC:
		var q := Board.classic_quota(board.level)
		EventBus.classic_level_started.emit(board.level, q, board.level_garbage)
		EventBus.classic_level_progress.emit(mini(board.level_lines, q), q)
	else:
		height = int(m.get("height", 0))
		EventBus.height_changed.emit(height)
		if record_broken:
			best_label.text = tr("HUD_FLOOR").format({"n": height})
	_resume = {}
	_open_pause()


func _on_game_started() -> void:
	height = 0
	record_broken = false
	gold_awarded = 0
	xp_awarded = 0
	if _gesture != null and _gesture.visible:
		_count_touch_game()
	record_label.visible = false
	if record_tween:
		record_tween.kill()
	if GameState.mode == GameState.MODE_CLASSIC:
		best_label.text = tr("HUD_POINTS").format({"n": GameState.classic_best})
	else:
		best_label.text = tr("HUD_FLOOR").format({"n": _best_floor()})
	_fit_value(best_label)
	_hide_result_hud()
	best_label.modulate = Color.WHITE
	height_label.modulate = Color.WHITE
	height_label.scale = Vector2.ONE


## 계기판 BEST·기록 갱신 기준 층수. 협동 모드는 자기 기록(CoopRules.best())으로 바꾼다.
func _best_floor() -> int:
	return GameState.best_height


func _on_height_changed(v: int) -> void:
	if GameState.mode == GameState.MODE_CLASSIC:
		return  # classic owns the big-number slot for the LEVEL counter
	var prev := height
	height = v
	height_label.text = tr("HUD_FLOOR").format({"n": v})
	_fit_big()
	if v <= prev:
		return
	_punch_height_label()
	_spawn_floor_popup(v - prev)
	if v > _best_floor() and not record_broken and not replaying:
		record_broken = true
		_show_new_record()
	if record_broken:
		best_label.text = tr("HUD_FLOOR").format({"n": v})
	var tier := floori(v / 10.0)
	if tier > floori(prev / 10.0):
		_show_milestone(tier * 10)


## Quick punch-scale + warm flash on the big height number.
func _punch_height_label() -> void:
	if height_tween:
		height_tween.kill()
	height_label.scale = Vector2(1.35, 1.35)
	height_label.modulate = Color(1.6, 1.5, 1.2)
	height_tween = create_tween()
	height_tween.set_parallel(true)
	height_tween.tween_property(height_label, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	height_tween.tween_property(height_label, "modulate", Color.WHITE, 0.4)


## A small "+N" that floats up from the height counter and fades out.
func _spawn_floor_popup(delta_floors: int) -> void:
	var pop := Label.new()
	pop.text = "+%d" % delta_floors
	# 한 번에 하나만 — 피버처럼 층이 연달아 오를 때 여러 개가 겹쳐 글자가 뭉개졌다.
	if is_instance_valid(_floor_pop):
		_floor_pop.queue_free()
	_floor_pop = pop
	pop.add_theme_font_size_override("font_size", 30)
	# 흰 계기판 카드 위로 떠오르는 숫자 — 외곽선 없이 따뜻한 강조색으로.
	pop.add_theme_color_override("font_color", UiKit.ORANGE)
	# 큰 숫자 바로 옆에 붙인다 — 라벨 상자는 넉넉해서, 상자 끝에 붙이면 카드 밖으로 나간다.
	var num_w := height_label.get_theme_font("font").get_string_size(height_label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1,
			height_label.get_theme_font_size("font_size")).x
	# 숫자가 가운데 정렬(세로 화면)이면 글자가 시작하는 자리부터 잰다.
	var x0 := 0.0
	if height_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x0 = (height_label.size.x - num_w) / 2.0
	pop.position = height_label.position + Vector2(x0 + num_w + 12.0,
			(height_label.size.y - 38.0) / 2.0 + 10.0)
	# 숫자가 길면(130층) "+n" 이 카드 오른쪽 테 밖으로 나갔다 (2026-12-05) — 라벨 상자 안으로 당기고,
	# 그러면 숫자와 겹치니 숫자 오른쪽 위로 올린다.
	# 라벨 상자는 카드 테 안쪽 면보다 넓을 수 있어(세로 위 띠 배치) 테 두께만큼 더 띄운다.
	var pw := pop.get_theme_font("font").get_string_size(pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var right := height_label.position.x + height_label.size.x - 30.0
	if pop.position.x + pw > right:
		pop.position.x = right - pw
		pop.position.y = height_label.position.y + (height_label.size.y - 38.0) / 2.0 - 26.0
		# 위로 올린 자리가 `HEIGHT` 제목 글자와 겹치면 제목 줄 오른쪽 빈 자리로 옮긴다
		if height_title.visible:
			var tf := height_title.get_theme_font("font")
			var tfs := height_title.get_theme_font_size("font_size")
			var tw := tf.get_string_size(height_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
			var tx := height_title.position.x
			if height_title.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
				tx += (height_title.size.x - tw) / 2.0
			var t_rect := Rect2(tx, height_title.position.y, tw, height_title.size.y)
			if t_rect.intersects(Rect2(pop.position, Vector2(pw, 38.0))):
				# 제목 줄 오른쪽 빈 자리에 조금 작게 (세로 위 띠 배치 — 숫자 위·아래 모두 차 있다)
				pop.add_theme_font_size_override("font_size", 24)
				pw = pop.get_theme_font("font").get_string_size(pop.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				pop.position = Vector2(maxf(right - pw, t_rect.end.x + 6.0),
						t_rect.get_center().y - 16.0)
	height_label.get_parent().add_child(pop)
	# Replacing a floor label also cancels its pending completion.
	var tw := pop.create_tween()
	tw.set_parallel(true)
	# 조금만 떠오른다 — 90px씩 올라가면 위쪽 NEXT 판·제목을 덮는다.
	tw.tween_property(pop, "position:y", pop.position.y - 20.0, 0.7) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)


## Full-screen banner every 10 floors: slams in, holds, fades.
func _milestone_text(floors: int) -> String:
	return tr("HUD_MILESTONE_BIG" if floors % 50 == 0 else "HUD_MILESTONE").format({"n": floors})


func _show_milestone(floors: int) -> void:
	milestone_label.text = _milestone_text(floors)
	if _big_fs > 0:  # 세로는 폭이 좁다 — 긴 번역이 화면 밖으로 나가지 않게
		milestone_label.add_theme_font_size_override("font_size", UiKit.fit_size(
				milestone_label.get_theme_font("font"), milestone_label.text,
				get_viewport_rect().size.x - 60.0, 100, 40))
	Sfx.play("milestone")
	_pop_milestone()
	_screen_flash(0.22 if floors % 50 == 0 else 0.14)


var _milestone_tween: Tween


## Slam-in/hold/fade animation for whatever text milestone_label holds.
func _pop_milestone() -> void:
	if _milestone_tween:
		_milestone_tween.kill()
	milestone_label.visible = true
	milestone_label.modulate = Color(1, 1, 1, 0)
	# Keep long localized records inside the arena during the initial pop.
	var width := milestone_label.get_theme_font("font").get_string_size(milestone_label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, milestone_label.get_theme_font_size("font_size")).x
	var available := maxf(1.0, get_viewport_rect().size.x - 12.0)
	milestone_label.pivot_offset = milestone_label.size * 0.5
	milestone_label.scale = Vector2.ONE * clampf(available / (width + 40.0), 1.0, 2.2)
	var tw := create_tween()
	_milestone_tween = tw
	tw.set_parallel(true)
	tw.tween_property(milestone_label, "scale", Vector2.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(milestone_label, "modulate:a", 1.0, 0.12)
	tw.chain().tween_interval(0.7)
	tw.chain().tween_property(milestone_label, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void: milestone_label.visible = false)


func _screen_flash(strength: float) -> void:
	flash_rect.visible = true
	flash_rect.color.a = strength
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: flash_rect.visible = false)


## First time the run passes the all-time best: gold pulse until game over.
func _show_new_record() -> void:
	Sfx.play("record")
	record_label.visible = true
	best_label.modulate = Color(1.2, 1.1, 0.9)  # 이미 금색 글자다 — 살짝 밝히기만
	record_label.scale = Vector2(1.8, 1.8)
	record_label.pivot_offset = record_label.size / 2.0
	var intro := create_tween()
	intro.tween_property(record_label, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	record_tween = create_tween()
	record_tween.set_loops()
	record_tween.tween_property(record_label, "modulate:a", 0.45, 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	record_tween.tween_property(record_label, "modulate:a", 1.0, 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_screen_flash(0.18)


## 쓰러졌다 — 부활할 수 있으면(판마다 한 번, 광고·VIP가 될 때) 부활 창이 먼저 뜬다.
## 정산은 부활을 안 하거나 못 할 때, 그리고 부활한 뒤 다시 쓰러졌을 때 한다.
func _on_game_over() -> void:
	if board.can_revive() and Bm.revive_ready():
		_revive_pending = true
		var tw := create_tween()
		tw.tween_interval(0.7)
		tw.tween_callback(func() -> void:
			if _revive_pending and not board.playing:
				revive_prompt.open())
		return
	_finish_run()


func _on_revive_yes() -> void:
	if not _revive_pending:
		return
	var ok: bool = await Bm.claim_revive()
	if not _revive_pending:
		return  # 광고를 보는 사이 다시 시작·나가기를 눌렀다
	_revive_pending = false
	revive_prompt.close()
	if ok and board.revive():
		GameState.revives += 1  # 업적용 — 판이 끝날 때 저장된다
		_screen_flash(0.3)
	else:
		_finish_run()  # 광고를 끝까지 못 봤다 — 결과로


func _on_revive_no() -> void:
	if not _revive_pending:
		return
	_revive_pending = false
	revive_prompt.close()
	_finish_run(0.15)


## 부활 창이 떠 있는 채로 다시 시작·나가기 — 아직 안 한 정산(기록·골드·경험치)을 조용히 끝낸다.
func _settle_if_pending() -> void:
	if not _revive_pending:
		return
	_revive_pending = false
	revive_prompt.close()
	_finish_run(-1.0)


## 판 정산과 결과창. wait = 결과창이 뜨기까지(초), 음수면 정산만 하고 결과창은 안 띄운다.
func _finish_run(wait := 0.9, title_text := "") -> void:
	RunSuspend.discard(GameState.mode)  # 판이 끝났다 — 이어할 판은 없다
	var was_record := false
	var stats := ""
	var stat_cols: Array = []
	var endless := GameState.mode == GameState.MODE_ENDLESS
	var classic := GameState.mode == GameState.MODE_CLASSIC
	if endless:
		# 시즌 기록을 먼저 — record_height 가 바로 올리는 제출이 이번 시즌 값을 읽는다.
		var season_up := GameState.record_season("endless", height) and Ranks.seasonal()
		var weekly_up := GameState.record_weekly("endless", height)
		was_record = GameState.record_height(height)
		stats = tr("HUD_STATS_ENDLESS").format(
				{"height": height, "best": GameState.best_height})
		stat_cols = [["HEIGHT", tr("HUD_FLOOR").format({"n": height})],
				["BEST", tr("HUD_FLOOR").format({"n": GameState.best_height})],
				["SCORE", UiKit.commas(GameState.score)]]
		if was_record or season_up:  # 모바일은 시즌 최고 판이 시즌 랭킹 ▶ 리플레이다
			Replays.save_replay("endless", board.rec_export())
		if weekly_up:  # 주간 최고 판은 주간 랭킹 ▶ 리플레이다
			Replays.save_weekly("endless", board.rec_export())
		if (weekly_up or season_up) and not was_record:  # record_height already submits
			Ranks.submit("endless", GameState.best_height)
	elif classic:
		var season_up := GameState.record_season("classic", GameState.score) and Ranks.seasonal()
		var weekly_up := GameState.record_weekly("classic", GameState.score)
		was_record = GameState.record_classic(GameState.score)
		stats = "SCORE %d	  LEVEL %d	  LINES %d" \
				% [GameState.score, board.level, board.total_lines]
		stat_cols = [["SCORE", UiKit.commas(GameState.score)], ["LEVEL", str(board.level)],
				["LINES", str(board.total_lines)]]
		if was_record or season_up:
			Replays.save_replay("classic", board.rec_export())
		if weekly_up:
			Replays.save_weekly("classic", board.rec_export())
		if (weekly_up or season_up) and not was_record:
			Ranks.submit("classic", GameState.classic_best)
	else:
		stats = "STAGE %d	  SCORE %d" % [board.level, GameState.score]
	# 보상은 지금 바로 세이브에 들어가지만, HUD 표시는 결과창의 연출이 맡는다 —
	# 골드가 날아가고 경험치 게이지가 찬 뒤에야 상단 카드가 새 값을 보여 준다.
	var gold_before := GameState.gold
	var xp_before := GameState.xp
	var got_gold := _award_run_rewards()
	var got_xp := _award_run_xp(was_record)
	GameState.save_game()  # 판 중에 미뤄 둔 골드 블록 몫까지 여기서 확정된다
	var earned: String = got_gold.get("line", "")
	var xp_line: String = got_xp.get("line", "")
	# 골드 단계가 세는 것은 **이 판이 번 골드**뿐이다 — 레벨업 보상 골드는
	# 경험치 단계에서 그 레벨에 닿는 순간 따로 얹힌다 (두 번 세지 않게).
	var reward := {
		"gold": int(got_gold.get("gold", 0)), "gold_from": gold_before,
		"xp": int(got_xp.get("xp", 0)), "xp_from": xp_before,
		# 광고 보상(골드 2배·레벨업 2배)이 쓰는 값 — docs/systems/bm.md
		"base": int(got_gold.get("base", 0)), "vip2x": bool(got_gold.get("vip2x", false)),
		"lv2x": bool(got_xp.get("lv2x", false)),
	}
	if user_hud:
		user_hud.hold(gold_before, xp_before)
	# 업적: 누적 층수·줄 수를 보태고, 갱신된 세이브 값으로 판정한다.
	if endless:
		GameState.height_total += maxi(height, 0)
	GameState.lines_total += maxi(int(board.total_lines), 0)
	GameState.save_game()
	Achv.check()
	if wait < 0.0:
		if user_hud:
			user_hud.release()
		return
	# Let the death sink in for a beat before the popup slides up.
	var tw := create_tween()
	tw.tween_interval(wait)
	tw.tween_callback(func() -> void:
		if not board.playing:
			if user_hud:
				_reveal_user_hud()  # 세로 화면은 여기서 처음 뜬다
			death_popup.open(stats, was_record, earned, title_text, xp_line, reward, stat_cols))


## 결과창과 함께 유저 HUD를 띄운다. 세로 화면은 좌상단이 ⏸ 버튼 자리이고 카드
## 폭(520)이 위쪽 큰 숫자 카드(x 340~740)까지 덮으므로, 큰 숫자 카드를 접고
## 그 자리(위 가운데)에 HUD를 앉힌다 — 판은 이미 끝나 층수는 결과창이 보여 준다.
func _reveal_user_hud() -> void:
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		height_title.visible = false
		height_label.visible = false
		for g: Dictionary in hud_groups:
			if (g["nodes"] as Array).has(height_label):
				g.erase("rect")  # 큰 숫자 카드를 접는다 (보이는 노드가 없으면 안 그린다)
		if is_instance_valid(hud_cards):
			hud_cards.queue_redraw()
		user_hud.compact_card = true  # 로비와 같은 큰 얼굴 카드 (12-25 UI/UX 4차 59)
		user_hud.place(Vector2((vp.x - user_hud.rect().size.x) / 2.0,
				USER_HUD.MARGIN.y + _safe.x))
	user_hud.show_wallet = true  # 코인이 날아갈 지갑 알약
	user_hud.visible = true


## 다시 도전 — 세로 화면은 결과창 때 띄운 유저 HUD를 내리고 큰 숫자 카드를 되돌린다
## (남겨 두면 ⏸ 버튼과 계기판을 덮은 채로 다음 판이 시작됐다).
func _hide_result_hud() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x or user_hud == null or not user_hud.visible:
		return
	user_hud.visible = false
	user_hud.show_wallet = false
	height_title.visible = true
	height_label.visible = true
	if is_instance_valid(hud_cards):
		_rebuild_hud_groups()
		hud_cards.queue_redraw()


## NEXT 카드에 예고돼 있던 블록이 방금 우물로 들어왔다: 카드에서 조각 하나가
## 떨어져 나와 우물 위 그 자리로 날아간다. 신호가 오는 시점에는 새 블록의
## 자리(piece_pos)가 아직 안 정해져 있어서 한 프레임 미룬다.
func _on_next_piece(_next: String) -> void:
	if piece_flyer == null or not is_instance_valid(board):
		return
	var moved: String = board.piece_type
	if moved == "" or not _flyer_armed:
		_flyer_armed = true  # 판을 열 때의 첫 블록은 예고된 적이 없다
		return
	_launch_handoff.call_deferred(moved)


## 위 신호의 실제 연출 — NEXT 카드 한가운데에서 그 블록이 선 자리까지.
func _launch_handoff(type: String) -> void:
	if piece_flyer == null or not is_instance_valid(board) or not board.playing:
		return
	var card: Control = $UI/NextPreview
	if not card.visible:
		return
	piece_flyer.launch(type, card.get_global_rect().get_center(),
			board.get_global_transform_with_canvas() * board.piece_center(),
			board.piece_rot if board.no_spin else 0)


## 골드 블록이 터졌다: 그 자리에서 코인 한 닢이 좌상단 지갑으로 빨려 들어가고
## 숫자가 오른다. 지갑은 이미 board._bank_ore()가 채워 뒀으니 여기는 연출만 맡는다.
## 세로 인게임은 플레이 중 HUD를 숨겨 두므로(터치 메뉴 자리) 보드 쪽 연출만 남는다.
func _on_ore_collected(amount: int, at: Vector2) -> void:
	if not is_instance_valid(user_hud) or not user_hud.visible:
		return
	var from: Vector2 = board.get_global_transform_with_canvas() * at
	user_hud.fly_coin(from, 0.0, 0.42, func() -> void:
		if is_instance_valid(user_hud):
			user_hud.pop_gain(amount)
			user_hud.refresh())


## 유저 정보 HUD — 타이틀과 같은 스크립트·같은 자리(좌상단).
## 세로 화면(모바일 인게임)은 좌상단이 터치 메뉴 버튼 자리라 **플레이 중에는 숨겨 두고**
## 판이 끝나 결과창이 뜰 때만 띄운다 (그때는 화면이 딤 처리돼 자리가 비고, 보상
## 연출의 코인이 날아갈 과녁이 필요하다). 가로 화면은 처음부터 늘 떠 있다.
func _build_user_hud() -> void:
	var vp := get_viewport_rect().size
	user_hud = USER_HUD.new()
	user_hud.visible = vp.x >= vp.y
	user_hud.show_wallet = false  # 디자인: 인게임은 Lv 카드만 — 지갑은 결과창 때 뜬다
	add_child(user_hud)
	death_popup.hud = user_hud  # 결과 화면의 보상 연출이 이 카드로 골드를 날린다


# --- 톤앤매너 (타이틀과 같은 UI 키트) -----------------------------------------


## 우물 바깥은 "구덩이 밖의 낮" — 타이틀과 같은 하늘색 배경 + 발바닥 무늬를 깐다.
## 우물 안(어두운 구덩이)은 escape_board가 계속 자기 배경을 그리므로 그대로다.
func _build_backdrop() -> void:
	var sky := CanvasLayer.new()
	sky.layer = -1  # 보드(기본 캔버스)보다 뒤
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop = c
	c.size = get_viewport_rect().size
	c.draw.connect(func() -> void: UiKit.paint_backdrop(c, c.size, 41, false, "bg_game"))
	sky.add_child(c)
	add_child(sky)


## 계기판 글자를 타이틀 톤으로 — 흰 카드 위 잉크 글자다. 어두운 우물 위에 뜨는
## 배너(마일스톤/탈출/일시정지)만 잉크 외곽선을 두른 크림색으로 남긴다.
func _tone_hud() -> void:
	for l: Label in [$UI/NextTitle, score_title, level_title, lines_title,
			height_title, best_title]:
		l.add_theme_color_override("font_color", Color("888888"))  # 피그마 소제목 14 #888
		l.add_theme_font_size_override("font_size",
				20 if get_viewport_rect().size.y > get_viewport_rect().size.x else 14)
		l.add_theme_font_override("font", UiKit.font_bold())
	($UI/NextTitle as Label).add_theme_color_override("font_color", UiKit.INK)
	($UI/NextTitle as Label).add_theme_font_size_override("font_size", 18)
	for l: Label in [score_label, level_label, lines_label, height_label, best_label]:
		_ink_label(l, UiKit.TEXT)
		l.add_theme_font_override("font", UiKit.font_bold())
	score_label.add_theme_font_override("font", UiKit.font_extra())  # 피그마 SCORE 50 ExtraBold
	# TOP SCORE는 금색 (트로피 아이콘은 카드가 그린다).
	_ink_label(best_label, UiKit.GOLD)
	_ink_label(record_label, UiKit.GOLD_DEEP)
	_ink_label(goal_label, UiKit.MUTED)
	_ink_label(help_label, Color(UiKit.INK, 0.72))
	help_label.add_theme_font_size_override("font_size", 19)
	for l: Label in [milestone_label, pause_label]:
		l.add_theme_color_override("font_outline_color", UiKit.INK)
	milestone_label.add_theme_color_override("font_color", UiKit.CREAM)
	pause_label.add_theme_color_override("font_color", UiKit.CREAM)
	flash_rect.color = Color(UiKit.CREAM, flash_rect.color.a)


## 흰 카드 위에 얹는 글자: 어두운 배경용 외곽선을 걷고 잉크 계열 색으로.
func _ink_label(l: Label, col: Color) -> void:
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))


## 오른쪽 계기판 열: 보이는 줄만 위에서부터 차곡차곡 쌓는다. 모드마다 켜지는 줄이
## 다른데(무한=층 · 스테이지=LEVEL) 씬의 y를 그대로 쓰면 서로
## 겹치므로, 순서·글자 크기·간격을 여기서 한 번에 정해 두 모드를 같은 모양으로 만든다.
## 순서: NEXT → 큰 숫자 슬롯 → BEST/TOP → SCORE → (LEVEL) → LINES(+타일 랙) → 기록.
## 세로 화면(모바일)은 계기판이 세 곳으로 흩어져 있어 왼쪽 NEXT·위 큰 숫자는
## 씬(main_mobile.tscn)의 offset이 정하고, 오른쪽 기록 열만 `_layout_stat_column_portrait()`가
## 같은 규칙으로 쌓는다.
func _layout_stat_column() -> void:
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		_layout_portrait()
		return
	var y := HUD_COL_TOP
	hud_dividers.clear()
	# NEXT는 제목 + 남색 판이라 따로 쌓는다.
	var next_title: Label = $UI/NextTitle
	var next_prev: Control = $UI/NextPreview
	next_title.position = Vector2(HUD_COL_X, y)
	next_title.size = Vector2(HUD_COL_W, 28.0)
	y += 28.0 + 8.0
	next_prev.position = Vector2(HUD_COL_X, y)
	next_prev.size = Vector2(HUD_COL_W, HUD_NEXT_H)
	y += next_prev.size.y + HUD_ROW_GAP
	for row: Array in [[height_title, height_label, 44],
			[best_title, best_label, 30],
			[score_title, score_label, 50],
			[level_title, level_label, 48],
			[lines_title, lines_label, 30]]:
		var cap: Label = row[0]
		var val: Label = row[1]
		if not val.visible:
			continue
		var fs: int = row[2]
		val.add_theme_font_size_override("font_size", fs)
		cap.position = Vector2(HUD_COL_X, y)
		cap.size = Vector2(HUD_COL_W, HUD_CAPTION_H)
		y += HUD_CAPTION_H + HUD_CAPTION_GAP
		val.position = Vector2(HUD_COL_X, y)
		val.size = Vector2(HUD_COL_W, ceilf(fs * 1.25))
		if val == best_label:
			# 트로피 아이콘 자리(카드가 그린다)만큼 오른쪽으로.
			val.position.x += 40.0
			val.size.x -= 40.0
		val.pivot_offset = val.size / 2.0
		y += val.size.y + HUD_ROW_GAP
		hud_dividers.append(y - HUD_ROW_GAP / 2.0)
		if val == height_label and fever_meter != null:
			# 골드러시 게이지는 큰 층수 바로 아래 — 이 판의 리듬을 읽는 줄이다.
			fever_meter.position = Vector2(HUD_COL_X, y - HUD_ROW_GAP + 8.0)
			fever_meter.size = Vector2(HUD_COL_W - 40.0, 50.0)
			y = fever_meter.position.y + fever_meter.size.y + HUD_ROW_GAP
			hud_dividers[-1] = y - HUD_ROW_GAP / 2.0
		if val == lines_label and goal_meter != null:
			# 타일 랙은 LINES 숫자에 딸린 줄이라 바로 아래 붙인다.
			goal_meter.position = Vector2(HUD_COL_X, y - HUD_ROW_GAP + 10.0)
			goal_meter.size = Vector2(HUD_COL_W - 40.0, 106.0)
			goal_meter.per_row = 5
			y = goal_meter.position.y + goal_meter.size.y + HUD_ROW_GAP
			hud_dividers[-1] = y - HUD_ROW_GAP / 2.0
	# 기록 갱신 줄은 판 도중에 켜진다 — 자리는 지금 잡아 둔다(카드가 자라지 않게).
	record_label.position = Vector2(HUD_COL_X, y)
	record_label.size = Vector2(HUD_COL_W, 36.0)
	y += 36.0 + HUD_ROW_GAP
	if goal_label.visible:
		goal_label.position = Vector2(HUD_COL_X, y)
		goal_label.size = Vector2(HUD_COL_W, 150.0)
		goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## 세로 화면의 오른쪽 열: NEXT와 큰 숫자는 씬(main_mobile.tscn)이 자리를 정하지만,
## 오른쪽 기록 열은 가로와 같은 이유로(모드마다 켜지는 줄이 달라) 보이는 줄만
## 위에서부터 쌓는다. 순서: BEST/TOP → 기록 갱신 슬롯 → SCORE → (LEVEL) → LINES(+타일 랙).
## 예전엔 씬 좌표가 BEST와 SCORE 사이를 200px 넘게 비워 둬 카드가 길쭉하게 늘어졌다.
func _layout_stat_column_portrait() -> void:
	var y := HUD_P_COL_TOP + HUD_P_AIR + _safe.x
	for row: Array in [[best_title, best_label, 44],
			[score_title, score_label, 40],
			[level_title, level_label, 40],
			[lines_title, lines_label, 36]]:
		var cap: Label = row[0]
		var val: Label = row[1]
		if not val.visible:
			continue
		var fs: int = row[2]
		val.add_theme_font_size_override("font_size", fs)
		val.clip_text = true
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		val.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		cap.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		cap.position = Vector2(HUD_P_COL_X + _p_dx, y)
		cap.size = Vector2(HUD_P_COL_W, HUD_P_CAPTION_H)
		y += HUD_P_CAPTION_H + HUD_CAPTION_GAP
		val.position = Vector2(HUD_P_COL_X + _p_dx, y)
		val.size = Vector2(HUD_P_COL_W, ceilf(fs * 1.25))
		val.pivot_offset = val.size / 2.0
		y += val.size.y + HUD_P_ROW_GAP
		if val == best_label:
			# 기록 갱신 줄(★ NEW RECORD!)은 판 도중에 켜진다 — 카드 폭(여백 포함)에
			# 맞춰 자리를 미리 비워 둔다(켜질 때 카드가 자라지 않게).
			# 글자 폭이 카드보다 넓은 번역이 와도 카드를 화면 밖으로 밀지 않게 잘라 낸다
			# (Label은 clip_text가 아니면 글자 폭을 최소 크기로 강제한다).
			record_label.clip_text = true
			record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# 열 폭 안에 둔다 — 카드는 묶음 ± 여백으로 그려져서, 이 줄이 여백까지 나가면
			# 카드가 그만큼 더 넓어져 우물 오른쪽 벽과 화면 오른쪽 끝을 덮는다.
			record_label.add_theme_font_size_override("font_size", 16)
			record_label.position = Vector2(HUD_P_COL_X + _p_dx, y - HUD_P_ROW_GAP + 2.0)
			record_label.size = Vector2(HUD_P_COL_W, 30.0)
			y = record_label.position.y + record_label.size.y + HUD_P_ROW_GAP
		if val == lines_label and goal_meter != null:
			goal_meter.position = Vector2(HUD_P_COL_X + _p_dx, y - HUD_P_ROW_GAP + 6.0)
			goal_meter.size = Vector2(HUD_P_COL_W, 72.0)
			y = goal_meter.position.y + goal_meter.size.y + HUD_P_ROW_GAP


## 계기판 묶음마다 흰 카드를 한 장씩 깐다 (타이틀의 카드와 같은 스타일박스).
## 가로 화면은 오른쪽 열 하나가 통째로 한 장이고, 세로 화면은 계기판이 세 곳으로
## 흩어져 있어(왼쪽 NEXT · 위 큰 숫자 · 오른쪽 기록) 세 장으로 나눠 깐다.
func _build_hud_cards() -> void:
	var vp := get_viewport_rect().size
	hud_groups = []
	if vp.y > vp.x:
		_rebuild_hud_groups()
	else:
		var col: Array = [$UI/NextTitle, $UI/NextPreview, score_title, score_label,
				level_title, level_label, lines_title, lines_label, height_title,
				height_label, best_title, best_label, goal_label, goal_meter,
				fever_meter]
		# 기록 갱신 줄은 판 도중에 켜진다 — 그때 카드가 자라지 않게 미리 넣어 둔다.
		# 피그마: 계기판 카드는 위아래 40 여백으로 화면 높이를 다 채운다 (1228,40 · 360×1000).
		hud_groups.append({"nodes": col, "w": HUD_COL_W, "always": [record_label],
				"full": true})
	if vp.y > vp.x and help_label.visible and help_label.text != "":
		hud_groups.append({"nodes": [help_label], "w": 0.0, "pill": true})
	if vp.x >= vp.y:
		help_label.visible = false
		_build_key_hint()
	hud_cards = Control.new()
	hud_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_cards.draw.connect(_draw_hud_cards)
	$UI.add_child(hud_cards)
	$UI.move_child(hud_cards, 0)  # 계기판 뒤로


## 세로 화면 계기판은 자리마다 성격이 달라 카드도 세 장이다.
## (좌표는 `_layout_portrait()`가 정한다 — 여기선 묶기만 한다.)
func _rebuild_hud_groups() -> void:
	hud_groups = []
	if _p_strip:
		for r: Rect2 in _strip_rects():
			hud_groups.append({"nodes": [], "rect": r})
		return
	# 왼쪽 열 — NEXT와 (무한) 피버 게이지를 한 장에 담는다. 따로 두 장이면 카드
	# 사이가 붙어 어색했고, 예전 좌표는 카드 오른쪽 끝이 우물 왼쪽 벽을 덮었다.
	var left: Array = [$UI/NextTitle, $UI/NextPreview]
	if fever_meter != null:
		left.append(fever_meter)
	hud_groups.append({"nodes": left, "w": 0.0})
	# 큰 숫자 카드는 자리를 못 박는다 — Label은 글자 크기만큼 상자가 자라 카드가 우물을 덮었다.
	hud_groups.append({"nodes": [height_title, height_label], "w": 0.0,
			"rect": Rect2(get_viewport_rect().size.x / 2.0 - 205.0, _safe.x + 12.0, 410.0, 168.0)})
	# 오른쪽 열 — 우물 바깥(x ≥ 862)에 서므로 카드가 판을 가리지 않는다.
	# 자리는 `_layout_stat_column_portrait()`가 쌓았고, 기록 갱신 줄은 그 안에
	# 슬롯을 비워 뒀다(`always`로 카드에 미리 넣어 켜질 때 카드가 자라지 않게).
	var right: Array = [best_title, best_label, score_title, score_label,
			level_title, level_label, lines_title, lines_label]
	if goal_meter != null:
		right.append(goal_meter)
	hud_groups.append({"nodes": right, "w": 0.0, "always": [record_label]})


## 좌하단 조작 안내 카드 (피그마) — 실제 키 바인딩(KeyBinds)을 키캡 칩으로 그린다.
## 두 열: [이동 · 회전 · 점프] / [빠른 낙하 · 대시 · 일시정지].
func _build_key_hint() -> void:
	key_hint = Control.new()
	key_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_hint.position = Vector2(48.0, get_viewport_rect().size.y - 152.0 - 62.0)
	key_hint.size = Vector2(552.0, 152.0)
	key_hint.draw.connect(_draw_key_hint)
	$UI.add_child(key_hint)


func _draw_key_hint() -> void:
	var ci := key_hint
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), Color(UiKit.CARD_SKY, 0.85), 16)
	var rows := [
		[[_key("move_left", 0), _key("move_right", 0)], tr("HUD_KEYS_MOVE")],
		[[_key("rotate_ccw", 0), _key("rotate_cw", 0)], tr("HUD_KEYS_ROTATE")],
		[[_key("jump", 0), _key("jump", 1)], tr("TOUCH_JUMP")],
		[[_key("soft_drop", 0)], tr("TOUCH_PLACE")],
		[[_key("dash", 0)], tr("SET_ACT_DASH")],
		[[_key("skill", 0)], tr("TOUCH_SKILL")],
		[[_key("pause", 0)], tr("SET_ACT_PAUSE")],
	] if board.simple or board.turn else [
		[[_key("move_left", 0), _key("move_right", 0)], tr("HUD_KEYS_MOVE")],
		[[_key("rotate_ccw", 0), _key("rotate_cw", 0)], tr("HUD_KEYS_ROTATE")],
		[[_key("jump", 0), _key("jump", 1)], tr("SET_ACT_JUMP")],
		[[_key("soft_drop", 0)], tr("SET_ACT_SOFT_DROP")],
		[[_key("dash", 0)], tr("SET_ACT_DASH")],
		[[_key("pause", 0)], tr("SET_ACT_PAUSE")],
	]
	if board.no_spin:
		# 회전·내리기 없는 판 (Play PC 가로): 안내에서 그 줄을 뺀다
		var gone := [tr("HUD_KEYS_ROTATE"), tr("TOUCH_PLACE"), tr("SET_ACT_SOFT_DROP")]
		rows = rows.filter(func(r: Array) -> bool: return not str(r[1]) in gone)
	if board.no_dash:  # 대시 없는 판 (2026-12-17 원더 "좌우 대쉬기능을 제거")
		rows = rows.filter(func(r: Array) -> bool: return str(r[1]) != tr("SET_ACT_DASH"))
	if not board.weapons or board.weapon_id == "" or replaying:  # 무기 없는 판(싱글 등)은 무기 줄을 뺀다 (2026-12-16 Play PC 가로)
		rows = rows.filter(func(r: Array) -> bool: return str(r[1]) != tr("TOUCH_SKILL"))
	for i in rows.size():
		var col := i / 3
		var row := i % 3
		var x := 18.0 + col * 270.0
		var y := 18.0 + row * 42.0
		var keys: Array = rows[i][0]
		for k in keys.size():
			var name := str(keys[k])
			if name == "":
				continue
			var kw := maxf(30.0, UiKit.text_width(name, 13, true) + 14.0)
			# 피그마 키캡: 연회색 얼굴 · 잉크 테 2 · 아래 두께 3(#9e9e9e) · 모서리 6.
			UiKit.round_rect(ci, Rect2(x, y + 3.0, kw, 27.0), Color("9e9e9e"), 6)
			UiKit.round_rect_outline(ci, Rect2(x, y, kw, 27.0), Color("e6e6e6"), 6, 2,
					UiKit.INK)
			UiKit.text(ci, name, Vector2(x + kw / 2.0, y + 19.0), 13, UiKit.INK, true, 1)
			x += kw + 4.0
			if k < keys.size() - 1 and str(keys[k + 1]) != "":
				UiKit.text(ci, "/", Vector2(x + 2.0, y + 20.0), 13, UiKit.TEXT)
				x += 12.0
		UiKit.text(ci, str(rows[i][1]), Vector2(x + 8.0, y + 21.0), 15, UiKit.TEXT, true, 0,
				250.0 - (x - col * 270.0))


## 금 트로피 — 컵 + 손잡이 + 받침 (피그마 TOP SCORE 아이콘).
func _draw_trophy(ci: CanvasItem, c: Vector2, r: float) -> void:
	if UiKit.art_icon(ci, "art_trophy.png", c, r * 2.6):  # 그림 트로피 (힉스필드, 2026-12-06)
		return
	var gold := UiKit.GOLD
	var deep := UiKit.GOLD_DEEP
	# 손잡이 (컵 뒤).
	ci.draw_arc(c + Vector2(-r * 0.7, -r * 0.35), r * 0.45, PI * 0.5, PI * 1.5, 12, deep, 4.0)
	ci.draw_arc(c + Vector2(r * 0.7, -r * 0.35), r * 0.45, -PI * 0.5, PI * 0.5, 12, deep, 4.0)
	# 컵 — 위가 넓고 아래로 오므라든다.
	ci.draw_colored_polygon(PackedVector2Array([
			c + Vector2(-r * 0.8, -r), c + Vector2(r * 0.8, -r),
			c + Vector2(r * 0.5, r * 0.25), c + Vector2(-r * 0.5, r * 0.25)]), gold)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r), Vector2(r * 1.6, r * 0.28)), Color(1, 1, 1, 0.35))
	# 기둥 + 받침.
	ci.draw_rect(Rect2(c + Vector2(-r * 0.16, r * 0.25), Vector2(r * 0.32, r * 0.4)), deep)
	UiKit.round_rect(ci, Rect2(c + Vector2(-r * 0.6, r * 0.65), Vector2(r * 1.2, r * 0.32)), deep,
			3)


## 액션의 n번째 키 이름 (없으면 빈 문자열).
func _key(act: String, slot: int) -> String:
	var row := {"act": act, "slot": slot}
	var code := KeyBinds.code_of(GameState.keybinds, row)
	if code <= 0 and InputMap.has_action(act):
		# 재설정 목록(KeyBinds.SINGLE)에 없는 액션(무기 skill 등)은 입력 맵의 키를 그대로 읽는다
		var keys := InputMap.action_get_events(act).filter(func(e: InputEvent) -> bool:
			return e is InputEventKey)
		if slot < keys.size():
			var k := keys[slot] as InputEventKey
			code = k.physical_keycode if k.physical_keycode != 0 else k.keycode
	if code <= 0:
		return ""
	return KeyBinds.key_name(code)


func _draw_hud_cards() -> void:
	var box := UiKit.card_box(UiKit.WHITE, 24)
	# 세로 화면: 블록 판의 테를 카드 자리 안에 그린다 (2026-12-05). 테를 바깥으로 내밀면 화면 끝에
	# 붙은 NEXT·기록 카드의 테가 화면 밖으로 잘리고, 큰 숫자 카드 아래 테가 우물 틀을 덮었다.
	# 카드 자리에 이미 HUD_CARD_PAD 만큼 여백이 있어 글자는 크림 면에 남는다.
	if get_viewport_rect().size.y > get_viewport_rect().size.x and box.get("outset") != null:
		box.outset = PackedFloat32Array()
	for g: Dictionary in hud_groups:
		var r: Rect2 = g["rect"] if g.has("rect") else _group_rect(g)
		if g.get("full", false) and r.size.x > 0.0:
			var vh := get_viewport_rect().size.y
			r = Rect2(r.position.x, 40.0, r.size.x, vh - 80.0)
		if r.size.x > 0.0:
			hud_cards.draw_style_box(box, r)
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		return
	# 가로 화면: 줄 사이 구분선 + TOP SCORE 트로피.
	for dy: float in hud_dividers:
		if dy > record_label.position.y - 4.0:
			continue
		hud_cards.draw_line(Vector2(HUD_COL_X, dy), Vector2(HUD_COL_X + HUD_COL_W, dy),
				Color("e6e6e6"), 2.0)
	if best_label.visible:
		_draw_trophy(hud_cards, Vector2(HUD_COL_X + 16.0, best_label.position.y + 22.0), 15.0)


## 묶음이 차지하는 자리 + 여백. 열은 폭을 고정해(`w`) 짧은 숫자 하나 때문에
## 카드가 홀쭉해지거나, 넓은 라벨 하나 때문에 늘어나지 않게 한다.
func _group_rect(g: Dictionary) -> Rect2:
	var left := INF
	var top := INF
	var right := -INF
	var bottom := -INF
	var always: Array = g.get("always", [])
	for n: Control in (g["nodes"] as Array) + always:
		if n == null or not is_instance_valid(n):
			continue
		if not n.visible and not always.has(n):
			continue
		left = minf(left, n.position.x)
		top = minf(top, n.position.y)
		right = maxf(right, n.position.x + n.size.x)
		bottom = maxf(bottom, n.position.y + n.size.y)
	if left == INF:
		return Rect2()
	var w: float = g.get("w", 0.0)
	if w > 0.0:
		right = left + w
	var pad: Vector2 = HUD_CARD_PAD
	var pad_top := pad.y
	var pad_bottom := pad.y
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		pad_top += HUD_P_AIR
		pad_bottom += HUD_P_AIR_B
	if g.get("pill", false):
		# 한 줄 안내는 글자 폭만큼만 감싼다 — 라벨 상자(화면 폭)를 다 덮지 않게.
		var l: Label = g["nodes"][0]
		var tw := ThemeDB.fallback_font.get_string_size(tr(l.text),
				HORIZONTAL_ALIGNMENT_LEFT, -1,
				l.get_theme_font_size("font_size")).x
		var cx := left + (right - left) / 2.0
		left = cx - tw / 2.0
		right = cx + tw / 2.0
		pad = Vector2(26.0, 8.0)
		pad_top = pad.y
		pad_bottom = pad.y
	return Rect2(left - pad.x, top - pad_top,
			right - left + pad.x * 2.0, bottom - top + pad_bottom + pad_top)


## Pays out gold for the whole run so far (minus what this run already paid).
## 돌려주는 것: {"gold": 이번에 준 골드, "daily": 오늘 첫 판 2배였나, "line": 표시 줄}
func _award_run_rewards() -> Dictionary:
	var run_gold := 0
	if GameState.mode == GameState.MODE_ENDLESS:
		run_gold = height * 3
	elif GameState.mode == GameState.MODE_CLASSIC:
		# Arcade scores swing bigger (1200 x level tetrises + shutter bonuses),
		# so gold divides harder.
		run_gold = GameState.score / 40
	else:
		run_gold = GameState.score / 20
	var earn_gold := maxi(run_gold - gold_awarded, 0)
	gold_awarded = maxi(run_gold, gold_awarded)
	if earn_gold <= 0:
		return {"gold": 0, "daily": false, "line": ""}
	# First rewarded run of the day pays double gold.
	var base := earn_gold
	var daily := GameState.claim_daily_bonus()
	if daily:
		earn_gold *= 2
	GameState.add_currency(earn_gold)
	var vip_gold: int = Bm.vip_gold2x(base)  # VIP는 광고 없이 정산 때 자동
	earn_gold += vip_gold
	var line := tr("HUD_EARNED").format({"gold": earn_gold})
	if daily:
		line = tr("HUD_DAILY_DOUBLE") + line
	return {"gold": earn_gold, "daily": daily, "line": line, "base": base,
			"vip2x": vip_gold > 0}


## 이 판의 계정 경험치를 지급한다 — 골드와 달리 소비할 수 없는 축이라
## 성적이 나빠도 참가비만큼은 들어온다. 오른 레벨이 있으면 그 줄까지 붙여 준다.
## 돌려주는 것: {"xp": 이번에 준 경험치, "levels": [오른 레벨...], "line": 표시 줄}
func _award_run_xp(record: bool) -> Dictionary:
	var run_xp := Account.run_xp(GameState.mode, GameState.score, height,
			board.level if is_instance_valid(board) else 0, record)
	var earn_xp := maxi(run_xp - xp_awarded, 0)
	xp_awarded = maxi(run_xp, xp_awarded)
	if earn_xp <= 0:
		return {"xp": 0, "levels": [], "line": ""}
	var got := Account.add_xp(earn_xp)
	var vip_gold: int = Bm.vip_levelup2x(int(got.get("gold", 0)))
	var line := tr("HUD_XP_EARNED").format({"xp": earn_xp})
	var levels: Array = got.get("levels", [])
	if not levels.is_empty():
		# 축하 효과음은 결과창의 게이지가 그 레벨에 닿는 순간에 울린다.
		line += "\n" + tr("HUD_LEVEL_UP").format(
				{"level": int(levels[-1]), "gold": int(got.get("gold", 0)) + vip_gold})
	return {"xp": earn_xp, "levels": levels, "line": line, "lv2x": vip_gold > 0}

func _restart() -> void:
	if replaying:
		replay_driver.restart()
		return
	# 하루 플레이 횟수 (docs/systems/play_limit.md): 다 썼으면 타이틀로 — 타이틀이 충전 창을 연다.
	if not Bm.use_play(GameState.mode):
		Bm.out_mode = GameState.mode
		_to_title()
		return
	_settle_if_pending()
	RunSuspend.discard(GameState.mode)  # 새 판 — 남은 저장은 없다 (있으면 버린다)
	if _rules_changed():
		# 일시정지에서 바꾼 규칙은 다음 판부터 — 규칙에 따라 덱·계기판 배치가 달라 씬째 새로 연다.
		GameState.save_game()
		get_tree().reload_current_scene()
		return
	death_popup.close()
	pause_label.visible = false
	settings_panel.visible = false  # bypass close(): start_game resets pause
	_flyer_armed = false
	milestone_label.visible = false
	board.start_game()


func _to_title() -> void:
	if replaying:
		_exit_replay()
		return
	_settle_if_pending()
	RunSuspend.discard(GameState.mode)
	# 인게임에서 주운 골드 블록은 저장을 미뤄 뒀다 — 나가기 전에 한 번 쓴다.
	GameState.save_game()
	preload("res://core/scripts/scene_fade.gd").go(get_tree(), "res://core/scenes/boot.tscn")  # 세로만 짧은 페이드 (12-25 UI/UX 3차)


## 세로 화면(모바일) 배치 전부 — 계기판 자리 · 터치 덱 · 우물 배율을 뷰포트 크기와 안전 여백
## (노치·홈 인디케이터, `ScreenFit`)에서 한 번에 낸다. 씬(main_mobile.tscn)의 offset은 초기값일
## 뿐이라, 화면 크기가 바뀌면(폴드·웹) 이 함수를 다시 부르면 된다.
## 배치는 둘 중 **우물이 더 커지는 쪽**을 고른다:
##   side  — 왼쪽 NEXT · 위 큰 숫자 · 오른쪽 기록 (9:16 폰, 태블릿, 폴드)
##   strip — 계기판을 맨 위 한 줄로 몰고 우물이 화면 폭을 쓴다 (길쭉한 폰 9:18~9:22)
func _layout_portrait() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		return
	_safe = ScreenFit.safe(self)
	_deck_h = TouchLayout.deck_h() + _safe.y  # 회전 없는 판은 낮은 덱 (touch_layout.gd DECK_H_NO_SPIN)
	var frame := EscapeBoard.FRAME_OUT
	var pit_h := EscapeBoard.PIT_ROWS * EscapeBoard.CELL
	var pit_w := EscapeBoard.COLS * EscapeBoard.CELL
	var bottom := vp.y - _deck_h - frame - 2.0
	# 오른쪽 열은 화면 오른쪽 끝에서 왼쪽 열과 같은 여백을 둔다.
	_p_dx = vp.x - PORTRAIT_DESIGN.x
	var side_half := minf(vp.x / 2.0 - (HUD_P_LEFT_X + HUD_P_LEFT_W + HUD_CARD_PAD.x),
			HUD_P_COL_X + _p_dx - HUD_CARD_PAD.x - vp.x / 2.0) - 4.0 - frame
	var side := minf((bottom - _safe.x - HUD_P_SIDE_TOP - frame) / pit_h,
			side_half * 2.0 / pit_w)
	var strip := minf((bottom - _safe.x - HUD_P_STRIP_Y - HUD_P_STRIP_H - 12.0 - frame) / pit_h,
			(vp.x - 24.0 - frame * 2.0) / pit_w)
	_p_strip = strip > side * 1.03
	_p_scale = minf(strip if _p_strip else side, HUD_P_MAX_SCALE)
	board.portrait_deck = _deck_h
	# 무한의 블록이 기다릴 자리: 계기판 카드 바로 아래 (strip은 위 한 줄 카드 밑).
	board.portrait_top = _safe.x + (HUD_P_STRIP_Y + HUD_P_STRIP_H + 12.0 if _p_strip \
			else HUD_P_SIDE_TOP)
	board.portrait_zoom = _p_scale
	var touch := $TouchControls
	var deck := touch.get_node_or_null("Deck") as Control
	if deck != null:
		deck.position = Vector2(0.0, vp.y - _deck_h)
		deck.size = Vector2(vp.x, _deck_h)
		deck.queue_redraw()
	# 버튼은 덱 아래 끝(안전 여백 위)에서 잰다 — 값은 main_mobile.tscn의 설계 좌표.
	_layout_touch(vp.y - _safe.y - PORTRAIT_DESIGN.y)
	var menu := touch.get_node_or_null("MenuButton") as Control
	if menu != null:
		menu.position = Vector2(24.0, _safe.x + HUD_P_STRIP_Y) if _p_strip \
				else Vector2(36.0, _safe.x + 14.0)
	_place_skip_button()
	if _p_strip:
		_layout_strip()
	else:
		_layout_side()
	milestone_label.offset_bottom = -_deck_h - 120.0
	height_label.pivot_offset = height_label.size / 2.0
	_fit_value(score_label)
	_fit_value(best_label)


## 조작 방식마다 덱에 남는 패드·버튼의 설계 좌표 [x, y, 폭, 높이] (MovePad는 왼쪽, 나머지는
## 오른쪽에 붙는다). 여기 없는 것은 숨기고 입력도 끈다.
const TOUCH_LAYOUT := {
	GameState.TOUCH_BUTTONS: TouchLayout.DEFAULT,  # 유저가 옮겼으면 GameState.touch_layout 이 덮는다
	GameState.TOUCH_GESTURE: {},
	GameState.TOUCH_PAD: {"MovePad": [40, 1620, 480, 220], "RotateButton": [790, 1595, 250, 250],
			"DropButton": [560, 1645, 200, 200]},
	GameState.TOUCH_COLUMN: {},
	GameState.TOUCH_HALVES: {"DropButton": [748, 1416, 140, 140], "RotateButton": [908, 1416, 140, 140]},
}
const TOUCH_NODES := ["MovePad", "RotateButton", "DropButton", "JumpButton"]
## 턴 규칙: 덱이 차례에 맞는 버튼만 보여 준다 — 블록 차례 = ◀▶ + 회전, 냥이 차례 = ◀▶ + 점프.
## -1 = 아직 안 깔았다, 0 = 냥이 차례, 1 = 블록 차례.
var _turn_phase := -1
var _touch_dy := 0.0


func _process(_delta: float) -> void:
	_update_skill_button()
	if not board.turn_ui():
		return  # 차례가 없는 판(no_spin 포함) — 차례 연출·덱 바꾸기 없음
	var phase := 1 if board.block_turn() else 0
	if phase == _turn_phase:
		return
	# 차례가 바뀌는 순간 다음 차례 대상(블록·냥이)만 밝게 남기는 집중 연출 (turn_wipe.gd)
	# — 판의 첫 블록 차례, 피버·사망으로 멎는 때는 빼고.
	if _turn_phase != -1 and board.playing and not board.fever_on() and turn_wipe:
		var sc: float = board.get_global_transform_with_canvas().get_scale().x
		if board.no_spin:
			pass  # 블록은 조작하지 않는다 — 블록에 모으는 연출 없음 (나오자마자 떨어진다)
		elif phase == 0 and board.aim:
			pass  # 냥이 조준: 조작 대상(냥이)이 그대로라 냥이 차례로 넘어갈 때는 띄우지 않는다
		elif phase == 1:
			turn_wipe.play(func() -> Vector2:
				return board.get_global_transform_with_canvas() * board.piece_center(),
				board.CELL * 1.9 * sc)
		elif board.player:
			turn_wipe.play(func() -> Vector2:
				return board.get_global_transform_with_canvas() * board.player.position,
				board.CELL * 1.5 * sc)
	_turn_phase = phase
	_layout_touch(_touch_dy)


## 세로 덱의 조작을 지금 방식(GameState.touch_scheme)대로 깐다. 숨긴 컨트롤도 _input()은 계속
## 받으므로 반드시 같이 끈다 — 안 보이는 ◀▶ 패드가 반대 방향을 눌러 이동이 상쇄된 적이 있다.
func _layout_touch(dy: float) -> void:
	_touch_dy = dy
	if replaying:
		_hide_touch_for_replay()
		return
	if ScreenFit.landscape:
		_layout_touch_land()
		return
	if CRAZY.desktop():
		_layout_touch_pc()
		return
	if is_instance_valid(_pc_keys):
		_pc_keys.visible = false
	var touch := $TouchControls
	var deck := touch.get_node_or_null("Deck") as Control
	if deck == null:
		return
	var scheme := GameState.touch_scheme
	var rows: Dictionary = TOUCH_LAYOUT[scheme].duplicate()
	if scheme == GameState.TOUCH_BUTTONS and not GameState.touch_layout.is_empty():
		# 유저가 옮긴 자리 (설정 > 조작 버튼 배치) — 화면 좌표를 아래 배치식(+_p_dx, +dy)에 맞춰 되돌린다.
		var vp := get_viewport_rect().size
		for n: String in TouchLayout.NODES:
			var rc := TouchLayout.rect_of(n, vp, _safe, GameState.touch_layout)
			rows[n] = [rc.position.x - (0.0 if n == "MovePad" else _p_dx), rc.position.y - dy,
					rc.size.x, rc.size.y]
	var drop_slot: Array = rows.get("DropButton", [748, 1416, 140, 140])
	if board.simple:
		# 간편 규칙: 낙하 키가 없다. 회전은 어느 방식이든 버튼으로 남긴다.
		rows.erase("DropButton")
		if not rows.has("RotateButton"):
			rows["RotateButton"] = [908, 1416, 140, 140]
	# 냥이 조준의 블록 차례(aim_ph)는 조작이 냥이 몫이다 — 패드·손짓은 냥이, 점프도 있고,
	# 회전 버튼과 바로 내리기가 함께 선다(간편 규칙 배치 + 바로 내리기).
	var aim_ph: bool = board.aim and board.block_turn() and not board.no_spin
	var blk := board.turn_ui() and board.block_turn() and not aim_ph
	if board.turn:
		# 턴 규칙: 블록 차례엔 점프가 없고 회전이 엄지 자리(버튼 방식은 점프 자리)로,
		# 냥이 차례엔 회전이 없다. 사라지는 버튼은 눌려 있었어도 놓인다(TouchButton).
		# 낙하 버튼은 두 차례 모두 같은 자리 — 블록 차례 "바로 내리기"(누르면 놓기),
		# 냥이 차례 "빨리 내리기"(누르고 있는 동안 떨어지는 블록이 SOFT_DROP_FACTOR배).
		# 블록 차례에 꾹 누르면 놓은 뒤에도 손가락이 그대로라 빨리 내려간다.
		rows["DropButton"] = drop_slot
		if aim_ph:
			pass
		elif blk:
			if rows.has("JumpButton"):
				rows["RotateButton"] = rows["JumpButton"]
				rows.erase("JumpButton")
		else:
			rows.erase("RotateButton")
	var drop_btn := touch.get_node("DropButton")
	drop_btn.label = ("TOUCH_PLACE" if blk or aim_ph else "TOUCH_FAST_DROP") if board.turn else "TOUCH_DROP"
	drop_btn.queue_redraw()
	var mpad := touch.get_node("MovePad")
	# 가운데 차례 배지(블록·발바닥) — 차례가 없는 no_spin 판은 협동처럼 구분선만 (2026-12-10 원더)
	mpad.look = ("block" if blk else "cat") if board.turn_ui() else ""
	mpad.look_color = Board.COLORS.get(board.piece_type, UiKit.ORANGE) if blk else UiKit.ORANGE
	mpad.queue_redraw()
	if board.no_spin:
		# 회전·내리기 없음 (2026-12-09 원더) — 두 버튼을 덱에서 빼고 입력도 끈다. 블록 차례는 제한 시간으로만 끝난다.
		rows.erase("RotateButton")
		rows.erase("DropButton")
	var changed := scheme != _touch_applied
	if changed:
		for path: String in TOUCH_NODES:
			(touch.get_node(path) as Control).visible = false  # 눌린 채 바뀌면 놓는다
	for path: String in TOUCH_NODES:
		var c := touch.get_node(path) as Control
		var on := rows.has(path)
		if on:
			var r: Array = rows[path]
			c.position = Vector2(float(r[0]) + (0.0 if path == "MovePad" else _p_dx), float(r[1]) + dy)
			c.size = Vector2(float(r[2]), float(r[3]))
			c.queue_redraw()
		c.visible = on
		# 2안의 패드는 그리기만 한다 — 입력은 터치 판이 받는다.
		c.set_process_input(on and not (path == "MovePad" and scheme == GameState.TOUCH_PAD))
	_touch_applied = scheme
	_layout_skill()
	if scheme != GameState.TOUCH_BUTTONS and _gesture == null:
		_gesture = TOUCH_GESTURE.new()
		_gesture.name = "GesturePad"
		_gesture.gate = func() -> bool:
			return board.playing and not board.is_paused
		_gesture.cat_x = func() -> float:
			if board.block_turn() and not board.aim:
				return board.piece_center_col()  # 턴 규칙의 블록 차례: 손가락 칸으로 블록이 간다
			return board.player.position.x / EscapeBoard.CELL
		_gesture.calm = func(dir: int) -> void:
			board.player.last_tap[dir] = -1e9
		deck.add_sibling(_gesture)
	if _gesture == null:
		return
	_gesture.visible = scheme != GameState.TOUCH_BUTTONS
	_gesture.set_process_input(_gesture.visible)
	if not _gesture.visible:
		return
	touch.visible = true  # 데스크톱 모바일 흉내(`--mobile`)에서도 마우스로 해 본다
	_gesture.mode = scheme
	_gesture.simple = board.simple
	_gesture.turn = board.turn
	_gesture.block_phase = blk
	var pad := touch.get_node("MovePad") as Control
	_gesture.pad_view = pad if scheme == GameState.TOUCH_PAD else null
	if scheme == GameState.TOUCH_PAD:
		_gesture.position = pad.position
		_gesture.size = pad.size
		touch.move_child(_gesture, -1)  # 손짓 표시가 패드 위에
	else:
		_gesture.position = deck.position
		_gesture.size = deck.size - Vector2(0.0, _safe.y)
		touch.move_child(_gesture, deck.get_index() + 1)
	var over: Array[Control] = []
	for path: String in ["RotateButton", "DropButton"]:
		if rows.has(path):
			over.append(touch.get_node(path) as Control)
	if is_instance_valid(_skip_btn):
		over.append(_skip_btn)
	_gesture.blockers = over
	_gesture.queue_redraw()


# --- CrazyGames PC: 터치 버튼 숨김 (2026-12-21 원더, docs/systems/crazygames.md 2절) -------------
const CRAZY := preload("res://platform/crazy_games.gd")
var _pc_keys: Label


## PC 브라우저(키보드·마우스)에서는 이동 패드·점프·회전·내리기 버튼을 숨기고 입력도 끈다. 덱(바닥판)·⏸·
## 장비 스킬 버튼(쿨타임 표시, 클릭도 된다)은 남기고, 버튼이 빠진 덱에 키 안내 한 줄을 띄운다 — 우물 배치는 그대로.
func _layout_touch_pc() -> void:
	var touch := $TouchControls
	for path: String in TOUCH_NODES:
		var c := touch.get_node_or_null(path) as Control
		if c != null:
			c.visible = false
			c.set_process_input(false)
	if _gesture != null:
		_gesture.visible = false
		_gesture.set_process_input(false)
	var deck := touch.get_node_or_null("Deck") as Control
	if deck == null:
		return
	if not is_instance_valid(_pc_keys):
		_pc_keys = Label.new()
		_pc_keys.name = "PcKeys"
		_pc_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pc_keys.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pc_keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiKit.label(_pc_keys, 30, UiKit.WHITE, true)
		_pc_keys.add_theme_color_override("font_outline_color", UiKit.INK)
		_pc_keys.add_theme_constant_override("outline_size", 8)
		deck.add_sibling(_pc_keys)
	_pc_keys.text = tr("PC_KEYS_HINT")
	_pc_keys.visible = true
	var vp := get_viewport_rect().size
	var top := deck.position.y + 24.0
	var right := vp.x - 40.0
	if board.weapons and board.weapon_id != "":  # 스킬 버튼 왼쪽까지만
		right = TouchLayout.rect_of("SkillButton", vp, _safe, GameState.touch_layout).position.x - 28.0
	_pc_keys.position = Vector2(40.0, top)
	var w := maxf(right - 40.0, 200.0)
	# 줄바꿈 글자는 폭이 정해진 뒤에야 높이를 다시 잰다 — 폭 0 때 잰 큰 높이가 남지 않게 두 번 맞춘다.
	_pc_keys.size = Vector2(w, 0.0)
	_pc_keys.size = Vector2(w, maxf(deck.position.y + deck.size.y - 24.0 - top, _pc_keys.get_minimum_size().y))


## 터치 노트북: 데스크톱으로 봤어도 실제 손가락이 닿으면 버튼을 다시 깐다.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and CRAZY.desktop():
		CRAZY.touched = true
		_layout_touch(_touch_dy)


# --- 무기 스킬 버튼 (2026-12-09, docs/systems/weapons.md) ----------------------


## 스킬 버튼 — 무기를 들고 나온 판(모바일 세로)에서만 덱에 선다. 자리는 버튼 배치(TouchLayout "SkillButton").
func _layout_skill() -> void:
	var touch := $TouchControls
	if _skill_btn == null:
		_skill_btn = TouchButton.new()
		_skill_btn.name = "SkillButton"
		_skill_btn.action = "skill"
		_skill_btn.label = "TOUCH_SKILL"
		_skill_btn.icon = "skill"
		_skill_btn.accent = Color("b98cf0")
		_skill_btn.deep = Color("8a5cc8")
		touch.add_child(_skill_btn)
	var on: bool = board.weapons and board.weapon_id != "" and not replaying \
			and (not ScreenFit.landscape or skill_land.has_area())
	_skill_btn.visible = on
	_skill_btn.set_process_input(on)
	if not on:
		return
	var art := Weapons.icon(board.weapon_id, board.weapon_lv)  # 단계마다 모습이 다르다 (2026-12-10)
	if UiKit.tex(art) == null:
		art = str(Weapons.ICON.get(board.weapon_id, ""))
	_skill_btn.set("art", art)
	var rc := skill_land if ScreenFit.landscape else \
			TouchLayout.rect_of("SkillButton", get_viewport_rect().size, _safe, GameState.touch_layout)
	_skill_btn.position = rc.position
	_skill_btn.size = rc.size
	_skill_btn.queue_redraw()


## 쿨타임을 버튼에 그린다 — 다 차면 한 번 튄다.
func _update_skill_button() -> void:
	if _skill_btn == null or not _skill_btn.visible:
		return
	var left: float = board.weapon_cd
	if OS.has_feature("web") and left > 0 and ceilf(left)==ceilf(_skill_cool_seen) and absf(left-_skill_cool_seen)<0.05:
		return
	if is_equal_approx(left, _skill_cool_seen):
		return
	var was := _skill_cool_seen
	_skill_cool_seen = left
	_skill_btn.set("cool", board.weapon_cd_frac())
	_skill_btn.set("cool_left", left)
	if was > 0.0 and left <= 0.0:
		_skill_btn.call("ready_pop")
	_skill_btn.queue_redraw()


## PC용 Google Play Games 가로: 키보드·마우스로 하므로 터치 덱·패드·버튼을 모두 끄고 ⏸ 하나만
## 오른쪽 위에 남긴다 (docs/systems/play_pc.md). ⏸ 자리는 처음 한 번만 — 대전은 제 자리로 옮긴다.
var _land_touch_done := false
func _layout_touch_land() -> void:
	if replaying:
		_hide_touch_for_replay()
		return
	var touch := $TouchControls
	touch.visible = true
	for c: Node in touch.get_children():
		if c is Control and c.name != "MenuButton" and not (c == _skill_btn and skill_land.has_area()):
			(c as Control).visible = false
			c.set_process_input(false)
	var menu := touch.get_node_or_null("MenuButton") as Control
	if menu == null or _land_touch_done:
		return
	_land_touch_done = true
	menu.visible = true
	menu.size = Vector2(96.0, 96.0)
	menu.position = Vector2(get_viewport_rect().size.x - 24.0 - menu.size.x, 24.0)


## 일시정지 메뉴에서 조작 방식을 바꿨다 — 판은 그대로 두고 덱만 갈아 끼운다.
func _on_touch_scheme() -> void:
	_layout_portrait()
	if _gesture != null and _gesture.visible:
		_gesture.show_hint = true


func _count_touch_game() -> void:
	var key := str(GameState.touch_scheme)
	var n := int(GameState.touch_games.get(key, 0))
	_gesture.show_hint = n < GameState.GESTURE_HINT_GAMES
	GameState.touch_games[key] = n + 1


## side 배치의 왼쪽 NEXT · 위 큰 숫자 (오른쪽 열은 `_layout_stat_column_portrait()`).
func _layout_side() -> void:
	var vp := get_viewport_rect().size
	var top := _safe.x
	var next_title: Label = $UI/NextTitle
	var next_prev: Control = $UI/NextPreview
	next_title.position = Vector2(HUD_P_LEFT_X, top + 144.0 + HUD_P_AIR)
	next_title.size = Vector2(HUD_P_LEFT_W, 28.0)
	next_prev.position = Vector2(HUD_P_LEFT_X, top + 178.0 + HUD_P_AIR)
	next_prev.size = Vector2(HUD_P_LEFT_W, 108.0)
	if fever_meter != null:
		fever_meter.position = Vector2(HUD_P_LEFT_X, top + 298.0 + HUD_P_AIR)
		fever_meter.size = Vector2(HUD_P_LEFT_W, 50.0)
	height_title.position = Vector2(vp.x / 2.0 - 180.0, top + 52.0)
	height_title.size = Vector2(360.0, 26.0)
	height_label.add_theme_font_size_override("font_size", 72)
	_set_height_label(Rect2(vp.x / 2.0 - 180.0, top + 70.0, 360.0, 86.0))  # 아래 여백 +10 만큼 올림
	if goal_meter != null:
		goal_meter.per_row = 5
		goal_meter.centered = true
	_layout_stat_column_portrait()


## strip 배치: [⏸][NEXT][큰 숫자][기록 줄들] 한 줄. 카드 자리는 `_strip_rects()`.
func _layout_strip() -> void:
	var r := _strip_rects()
	var next_title: Label = $UI/NextTitle
	var next_prev: Control = $UI/NextPreview
	var nx: Rect2 = r[0]
	var air := 16.0  # 위 테 아래 틈 (HUD_P_STRIP_H 가 그만큼 커졌다)
	next_title.position = nx.position + Vector2(26.0, 30.0 + air)
	next_title.size = Vector2(nx.size.x - 52.0, 28.0)
	next_prev.position = nx.position + Vector2(26.0, 62.0 + air)
	next_prev.size = Vector2(nx.size.x - 52.0, nx.size.y - 92.0 - air)
	var big: Rect2 = r[1]
	var fever := fever_meter != null
	height_title.position = big.position + Vector2(0.0, 34.0 + air)
	height_title.size = Vector2(big.size.x, 26.0)
	height_label.add_theme_font_size_override("font_size", 68 if fever else 92)
	_set_height_label(Rect2(big.position + Vector2(0.0, 58.0 + air),
			Vector2(big.size.x, 84.0 if fever else big.size.y - 92.0 - air)))
	if fever:
		fever_meter.position = big.position + Vector2(30.0, big.size.y - 80.0)
		fever_meter.size = Vector2(big.size.x - 60.0, 50.0)
	var st: Rect2 = r[2]
	var pad := 28.0
	var y := st.position.y + 32.0 + air
	var row_h := 44.0
	for row: Array in [[best_title, best_label], [score_title, score_label],
			[level_title, level_label], [lines_title, lines_label]]:
		var cap: Label = row[0]
		var val: Label = row[1]
		if not val.visible:
			continue
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.position = Vector2(st.position.x + pad, y)
		cap.size = Vector2(128.0, row_h)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val.add_theme_font_size_override("font_size", 34)
		val.clip_text = true
		val.position = Vector2(st.position.x + pad + 128.0, y)
		val.size = Vector2(st.size.x - pad * 2.0 - 128.0, row_h)
		val.pivot_offset = val.size / 2.0
		y += row_h
	# 기록 갱신 줄은 판 도중에 켜진다 — 카드 맨 아랫줄을 비워 둔다.
	record_label.clip_text = true
	record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	record_label.add_theme_font_size_override("font_size", 18)
	record_label.size = Vector2(st.size.x - pad * 2.0, 26.0)
	record_label.position = Vector2(st.position.x + pad, st.end.y - 54.0)
	if goal_meter != null:
		# LINES 숫자 아래 한 줄짜리 타일 랙 (목표는 최대 10줄).
		goal_meter.per_row = 10
		goal_meter.centered = false
		goal_meter.position = Vector2(st.position.x + pad, y + 2.0)
		goal_meter.size = Vector2(st.size.x - pad * 2.0, 24.0)


## 큰 숫자 라벨을 칸 가운데에 — 글자 크기를 바꾼 프레임에는 이전 최소 크기가 남아 있어서
## (폴드를 펼 때) 한 번 더 늦게 맞춘다.
func _set_height_label(r: Rect2) -> void:
	height_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	height_label.clip_text = true
	_big_fs = height_label.get_theme_font_size("font_size")
	_fit_big()
	var put := func() -> void:
		if is_instance_valid(height_label):
			height_label.size = r.size
			height_label.position = r.get_center() - height_label.size / 2.0
			height_label.pivot_offset = height_label.size / 2.0
	put.call()
	put.call_deferred()


## strip 카드 세 장의 자리 [NEXT, 큰 숫자, 기록]. 넓은 화면이면 같은 비율로 벌어진다.
func _strip_rects() -> Array:
	var vp := get_viewport_rect().size
	var y := _safe.x + HUD_P_STRIP_Y
	var x := 24.0 + 96.0 + 16.0
	var w := vp.x - 24.0 - x - 28.0
	var a := roundf(w * 0.23)
	var b := roundf(w * 0.33)
	return [Rect2(x, y, a, HUD_P_STRIP_H), Rect2(x + a + 14.0, y, b, HUD_P_STRIP_H),
			Rect2(x + a + b + 28.0, y, w - a - b, HUD_P_STRIP_H)]


## 세로 계기판의 긴 숫자를 칸 폭에 맞춰 줄인다 — Label은 글자 폭을 최소 크기로 강제해서
## 백만 점대 점수가 카드를 화면 밖까지 밀어냈다.
func _fit_value(l: Label) -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		return
	var base := 34 if _p_strip else (44 if l == best_label else 40)
	l.clip_text = true
	l.add_theme_font_size_override("font_size", UiKit.fit_size(l.get_theme_font("font"),
			l.text, l.size.x if _p_strip else HUD_P_COL_W, base, 14))


## 큰 숫자도 칸 폭을 넘으면 줄인다 ("1,234층"처럼 길어지거나 단위가 긴 번역).
func _fit_big() -> void:
	if _big_fs > 0:
		height_label.add_theme_font_size_override("font_size", UiKit.fit_size(
				height_label.get_theme_font("font"), height_label.text,
				height_label.size.x - 24.0, _big_fs, 24))


## 폴드를 펴고 접거나 웹 창 크기가 바뀌면 세로 배치를 다시 잡는다 (판은 그대로 이어진다).
func _on_viewport_resized() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x or _laid_vp.is_equal_approx(vp):
		return
	_laid_vp = vp
	_layout_portrait()
	board.refit()
	if GameState.mode != GameState.MODE_ENDLESS:
		_fit_board()
	_backdrop.size = vp
	_backdrop.queue_redraw()
	_rebuild_hud_groups()
	hud_cards.queue_redraw()
	if user_hud.visible:
		_reveal_user_hud()
	settings_panel.relayout()


## Every fixed-pit mode plays in the standard 20-row tetris well — taller
## than the scene layouts expect, so scale the board to fit between the top
## margin and (portrait) the touch zone, centered horizontally. Endless keeps
## its camera instead.
func _fit_board() -> void:
	var vp := get_viewport_rect().size
	var portrait := vp.y > vp.x
	# 가로: 피그마 우물 틀이 (640,40)~(1196,1040) — 틀(8)+안쪽 여백(10)을 빼고 보드를 앉힌다.
	var frame := EscapeBoard.FRAME_OUT
	# 세로의 배율은 `_layout_portrait()`가 이미 정했다 (틀까지 계기판 아래 ~ 덱 윗선 위).
	# 높이가 남으면 남는 몫은 위에 두고 우물은 덱 위에 붙인다(고양이·발판이 엄지 가까이 온다).
	var top := 40.0 + frame
	var bottom := vp.y - _deck_h - frame - 2.0 if portrait else vp.y - 40.0 - frame
	var s := _p_scale if portrait else minf(1.0, (bottom - top) / (board.rows * EscapeBoard.CELL))
	board.scale = Vector2(s, s)
	if portrait:
		top = bottom - board.rows * EscapeBoard.CELL * s
	var cx := vp.x / 2.0 if portrait else 918.0 * vp.x / 1920.0
	board.position = Vector2(cx - EscapeBoard.COLS * EscapeBoard.CELL * s / 2.0, top)
	# 흔들림은 이 자리를 기준으로 보드 노드를 민다 (무한은 카메라가 대신 흔들린다).
	board.base_pos = board.position
	if portrait:
		# The tall well runs through the portrait help-line slot — drop it,
		# the touch buttons are self-explanatory.
		help_label.visible = false


# --- Classic level (arcade B-type) ----------------------------------------------


## 골드러시 게이지. 가로 화면의 자리는 `_layout_stat_column()`이 큰 층수 바로
## 아래로 잡고, 세로 화면만 여기서 따로 배치한다(NEXT 카드 아래 왼쪽 여백).
## 모바일 규칙 판인가 — 세로 화면 또는 PC용 Google Play Games 가로 (판을 열 때 board 플래그와 같은 기준).
func _phone_rules() -> bool:
	var vp := get_viewport_rect().size
	return vp.y > vp.x or ScreenFit.landscape


func _build_fever_meter() -> void:
	fever_meter = FEVER_METER.new()
	$UI.add_child(fever_meter)
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		fever_meter.caption_size = 20  # 세로의 자리는 `_layout_portrait()`가 정한다


## 피버타임이 터진 순간에만 화면을 한 번 밝힌다 (게이지가 차는 동안은 조용히).
func _on_fever(_gauge: float, time_left: float) -> void:
	if time_left >= EscapeBoard.FEVER_TIME - 0.001:
		_screen_flash(0.28)


## LINES goal as a rack of tiles. 가로 화면의 자리·크기는 `_layout_stat_column()`이
## LINES 숫자 바로 아래로 잡고, 세로 화면만 여기서 따로 배치한다(좁은 오른쪽 열
## 대신 상단 가운데 한 줄).
func _build_goal_meter() -> void:
	var vp := get_viewport_rect().size
	goal_meter = GOAL_METER.new()
	$UI.add_child(goal_meter)
	if vp.y > vp.x:
		# Portrait: LEVEL rides top-center and the rack sits under LINES in the
		# right column (자리는 `_layout_stat_column_portrait()`가 쌓는다) — 5씩
		# 두 줄이면 좁은 열에서도 읽힌다 (한 줄 10칸은 위쪽 큰 숫자와 겹친다).
		goal_meter.per_row = 5
		goal_meter.centered = true


## Test affordance: clears the current level (shutter and all) so the later
## boards can be reached without playing through. Keyboard equivalent: N.
func _build_skip_level_button() -> void:
	var vp := get_viewport_rect().size
	var btn := Button.new()
	btn.text = tr("HUD_NEXT_LEVEL_TEST")
	btn.tooltip_text = tr("HUD_NEXT_LEVEL_TEST_TIP")
	btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_ghost(btn, 20)
	btn.modulate.a = 0.85
	if vp.x > vp.y:
		# 좌상단은 유저 HUD 카드 자리 — 그 아래로 내려 앉힌다.
		btn.position = Vector2(52.0, 176.0)
		btn.size = Vector2(240.0, 48.0)
	else:
		btn.size = Vector2(280.0, 64.0)
		btn.clip_text = true  # 번역이 길어도 판을 넘지 않게
	btn.pressed.connect(func() -> void:
		if board.classic_skip_level():
			Sfx.play("click"))
	_skip_btn = btn
	if vp.x > vp.y:
		$UI.add_child(btn)
	else:
		# 세로: 터치 덱 왼쪽 위 빈 자리 — 우물이 화면 폭을 쓰는 긴 폰에서도 판을 안 가린다.
		$TouchControls.add_child(btn)
		_place_skip_button()


func _place_skip_button() -> void:
	var vp := get_viewport_rect().size
	if is_instance_valid(_skip_btn) and vp.y > vp.x:
		_skip_btn.position = Vector2(40.0, vp.y - _deck_h + 28.0)


## A new board was dealt. No banner — the shutter lifting is the announcement;
## the HUD just rolls over to the new level.
func _on_classic_level_started(level: int, quota: int, _garbage: int) -> void:
	# 도달 LEVEL은 판이 끝나면 사라지는 값이라 여기서 최고치를 남긴다 (LV5/LV10 업적).
	if level > GameState.classic_level_best and not replaying:
		GameState.classic_level_best = level
		GameState.save_game()
		Achv.check()
	height_label.text = "%d" % level
	_fit_big()
	lines_label.text = "0 / %d" % quota
	goal_meter.set_goal(0, quota)
	if level > 1:
		_punch_height_label()


func _on_classic_level_progress(cleared: int, quota: int) -> void:
	lines_label.text = "%d / %d" % [cleared, quota]
	goal_meter.set_goal(cleared, quota)


## The shutter finished paying out: flash the well, nothing to read.
func _on_classic_level_cleared(_level: int, bonus: int) -> void:
	if bonus > 0:
		Sfx.play("record")
	_screen_flash(0.25)


func _unhandled_input(event: InputEvent) -> void:
	if replaying:
		if event.is_action_pressed("to_title") or event.is_action_pressed("ui_cancel"):
			_exit_replay()
		elif event.is_action_pressed("pause") or event.is_action_pressed("ui_accept"):
			replay_bar.toggle()
		elif event.is_action_pressed("restart"):
			replay_driver.restart()
		return
	# CrazyGames(PC 웹, 키보드): Esc(전체 화면 나가기에도 쓰는 키)·R 한 번에 판이 끝나거나 다시 시작되면 안 된다 —
	# Esc 는 판 중이면 일시정지(⏸ 와 같은 길, 대전은 그쪽 _unhandled_input 이 받는다), R 은 무시 (docs/systems/crazygames.md 7.3절)
	if preload("res://platform/crazy_games.gd").on() and (event.is_action_pressed("to_title") or event.is_action_pressed("restart")):
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("to_title") and board.playing and not board.is_paused:
			var p := InputEventAction.new()
			p.action = "pause"
			p.pressed = true
			Input.parse_input_event(p)
			var up := InputEventAction.new()
			up.action = "pause"
			Input.parse_input_event(up)
		return
	if event.is_action_pressed("to_title"):
		_to_title()
	elif event.is_action_pressed("restart"):
		_restart()
	elif event.is_action_pressed("pause") and board.playing:
		if board.is_paused:
			settings_panel.close()  # closed signal resumes the board
		else:
			_open_pause()


func _open_pause() -> void:
	board.is_paused = true
	Sfx.play("pause", 1.0, linear_to_db(0.9) if board._uses_jelly_fall() else 0.0)
	settings_panel.can_suspend = _can_suspend()
	settings_panel.open(false)


## The pause menu (settings panel) closed: resume play.
func _on_settings_closed() -> void:
	board.is_paused = false
	if board._uses_jelly_fall():
		Sfx.play("pause", 1.17, linear_to_db(0.9))
	else:
		Sfx.play("pause")


# --- 리플레이 보기 (docs/systems/replay.md) -------------------------------------


## 판을 열었다(board.start_replay) — 드라이버를 붙이고 조작 바를 세운다.
func _start_replay() -> void:
	if is_instance_valid(key_hint):
		key_hint.visible = false  # 가로: 조작 안내 자리를 재생 바가 쓴다
	replay_driver = REPLAY_DRIVER.new()
	replay_driver.name = "ReplayDriver"
	add_child(replay_driver)
	replay_driver.setup(board, _replay.data)
	var layer := CanvasLayer.new()
	layer.layer = 6  # 덱(TouchControls) 위, 팝업 아래
	add_child(layer)
	replay_bar = REPLAY_BAR.new()
	replay_bar.driver = replay_driver
	replay_bar.header = str(_replay.get("header", ""))
	replay_bar.exit_pressed.connect(_exit_replay)
	layer.add_child(replay_bar)
	_place_replay_bar()


## 세로: 덱 아래쪽(안전 여백 위)에 바를 앉힌다. 가로(Play PC): 왼쪽 아래 조작 안내 자리.
func _place_replay_bar() -> void:
	if not is_instance_valid(replay_bar):
		return
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		var h := minf(_deck_h - _safe.y, 380.0)
		replay_bar.place(Rect2(0.0, vp.y - _safe.y - h, vp.x, h))
	else:
		replay_bar.place(Rect2(28.0, vp.y - 380.0 - 20.0, 640.0, 380.0))


## 리플레이에는 조작이 없다 — 패드·버튼·손짓 판·⏸ 을 모두 숨기고 입력도 끈다. 덱(바닥판)은 남긴다.
func _hide_touch_for_replay() -> void:
	var touch := $TouchControls
	for c: Node in touch.get_children():
		if c is Control and c.name != "Deck":
			(c as Control).visible = false
			c.set_process_input(false)
	_place_replay_bar()


func _exit_replay() -> void:
	Replays.close_game(get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and replaying and is_inside_tree():
		_exit_replay()
	if not is_inside_tree() or board == null or replaying:
		return
	# 앱이 뒤로 간다(홈·전화·앱 전환 — 그대로 꺼질 수도 있다): 판을 적어 두고 멈춘다.
	# 돌아오면 적어 둔 것을 지운다 — 판은 아직 살아 있고, 저장은 한 판에 하나다.
	var web := OS.has_feature("web")
	var away := what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or (web and what == NOTIFICATION_APPLICATION_FOCUS_OUT)
	var back := what == NOTIFICATION_APPLICATION_RESUMED \
			or (web and what == NOTIFICATION_APPLICATION_FOCUS_IN)
	if away and _can_suspend():
		_bg_saved = _suspend_save()
		if _bg_saved:
			GameState.save_game()
			if not board.is_paused:
				_open_pause()
	elif back and _bg_saved:
		_bg_saved = false
		RunSuspend.discard(GameState.mode)
