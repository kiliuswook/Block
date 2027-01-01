extends Control
## 멀티 결과창 (대전·협동 공통) — 딤 + 흰 카드: 메달 + 내 순위(큰 글자) · 네 명의 순위 줄(얼굴 · 닉네임 · AI · 층수,
## 내 줄만 크게) · 보상 칸 2×2 (트로피 · 이번 기간 카드 / 골드 · 경험치 — 같은 모양, 오른쪽 위 증감 알약 + 게이지) ·
## [로비로] [다시 …]. 2026-12-19 개선안 A (docs/systems/result_fx.md 1절).
## 협동(2026-12-10)은 open() 의 opts.coop — 순위는 팀 안 순위, 둘째 줄이 팀 기록 층수(신기록이면 금색).
##
## 등장 연출 (2026-12-10, docs/systems/result_fx.md) — 카드가 튀어나온 뒤 차례로:
## 순위 도장 쾅(+ 카드 흔들림, 1등은 별 꽃가루) → 순위 줄이 4등부터 1등까지 하나씩 → 내 줄 테 반짝임 →
## 트로피 칸 · 숫자 올라감 · 증감 도장(등급이 바뀌면 그림 튀김 + 반짝이) → 냥이 카드 칸 · `+n` →
## 골드·경험치 숫자 올라감 + 코인 튀김 → 버튼. 화면을 누르면 연출을 건너뛰고 끝 모습으로 간다.
## 시각은 아래 FX_* 상수(초). class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const HELD_UI := 0.85  # 결과 줄 얼굴(62 px) 옆 장비 — 몸 크기 대비, 이름 글자 앞에서 멈춘다
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")

signal lobby_pressed()
signal again_pressed()

const CARD_W := 900.0
## 2026-12-19 결과 팝업 개선(원더 "개선 적용해줘", 시안 A): 내 줄만 높게(ME_H) · 보상은 같은 모양 칸 2×2
## (트로피 · 이번 기간 카드 / 골드 · 경험치) · 버튼은 보상 칸 바로 아래 — 예전 버튼 위 빈 자리를 없앴다.
## 2026-12-19 UI/UX 2차 3단계(원더 "캐주얼 게임 치고는 정보량이 너무 많다"): 순위 도장 바로 아래 얻은 것 셋
## [트로피 · 골드 · 경험치]을 크게 한 줄, 그 아래 순위 네 줄. 이번 기간 카드 칸은 뺐다(보상 팝업이 보여 준다).
const GAIN_TOP := 272.0
const GAIN_H := 190.0
const ROW_TOP := GAIN_TOP + GAIN_H + 44.0
const NOTE_H := 44.0  # 싱글 골드 안내 줄 (5차 76)
const ROW_H := 104.0
const ME_H := 136.0
const ROW_GAP := 10.0
const GRID_PAD := 44.0  # 순위 줄 ↔ 보상 칸 (가운데 가는 선)
const CELL_H := 210.0
const CELL_GAP := 24.0  # 칸 사이 — 오른쪽 위 증감 알약이 위 칸 아래 두께에 닿지 않게
const BTN_GAP := 40.0
const BTN_H := 130.0
const BTN_PAD := 44.0
const CARD_H := ROW_TOP + ME_H + ROW_H * 3.0 + ROW_GAP * 2.0 + BTN_GAP + BTN_H + BTN_PAD
## 싱글 무한모드: 내 줄 하나 + 기록 줄 하나 (2026-12-25 UI/UX 2차 — 서바이벌과 같은 결과창 틀)
const SOLO_CARD_H := ROW_TOP + ME_H + ROW_GAP + ROW_H + BTN_GAP + BTN_H + BTN_PAD

## 연출 시각 (초, 결과창이 열린 때부터).
const FX_CARD := 0.28  # 카드 튀어나옴
const FX_RANK := 0.25  # 순위 도장 시작 (0.3초 뒤 쾅)
const FX_SUB := 0.62
# 2026-12-25 UI/UX 3차: 위에서 아래로 — 도장 → 칸 숫자(트로피·카드·골드) → 순위 줄(내 줄) → 버튼.
# 예전엔 순위 줄이 먼저 서고 칸이 그 뒤에 올라 눈이 위아래로 오갔다. 버튼은 나온 뒤 BTN_LIVE 초부터 눌린다(잘못 누름 방지).
const FX_TROPHY := 0.8  # 트로피 칸 (싱글은 버틴 시간 칸)
const FX_COUNT := 0.85  # 트로피 숫자가 올라가는 시간
const FX_CARDS := 2.1  # 냥이 카드 칸
const FX_PAY := 2.45  # 골드·경험치 줄
const FX_PAY_COUNT := 0.6
const FX_ROWS := 2.75  # 첫 줄(꼴찌) 등장 — 내 줄은 마지막에 선다
const FX_ROW_STEP := 0.14
const FX_BTNS := 3.55
const FX_END := 3.85
const BTN_LIVE := 0.5  # 실제 초
## 2026-12-25 UI/UX 4차 48: 위 FX_* 는 순서·간격의 '연출 시각'이고 실제로는 PACE 배 빨리 흐른다 —
## 도장 → 칸 숫자 → 보상 오름 → 순위 줄 → 버튼이 1.2 초(FX_END / PACE) 안에 다 선다. 화면 누름 = 끝 모습.
const PACE := FX_END / 1.2
const CONFETTI := 34
const CONFETTI_COLS := [Color("ffd84a"), Color("ff7a8a"), Color("5cc4ea"), Color("a8e63a"), Color("c79bff"),
		Color("ffffff")]


## 협동이 넘기는 순위 줄 (대전은 board_feed.gd 를 그대로 넘긴다 — 같은 이름의 값만 읽는다).
class Row extends RefCounted:
	var id := ""
	var nick := ""
	var cat := ""
	var is_ai := false
	var is_me := false
	var alive := false
	var rank := 0
	var floors := 0
	var gear := ""  # 든 장비 Weapons.gear_code (2026-12-14) — 대전 줄(board_feed)에는 없다 → 맨손


var rows: Array = []  # Feed(또는 Row) 순위 순
var my_rank := 4
var before := 1000
var delta := 0
var cards := {}  # battle_reward.award_match() 결과 (빈 사전 = 카드 칸 숨김 아님, 0장으로 보인다)
var pay := {}  # battle_reward.pay_match() 결과 — 골드·경험치 줄
var coop := false  # 협동 결과 (opts.coop)
var team_floors := 0  # 협동: 팀 기록 층
var new_record := false  # 협동: 팀 기록이 내 최고 기록 · 싱글: 내 최고 층 갱신
var solo := false  # 싱글 무한모드 결과 (opts.solo) — 순위 대신 오른 층, 트로피 칸 대신 버틴 시간
var solo_best := 0
var solo_time := 0
var solo_note := ""  # 오늘 싱글 골드를 다 받았다 등 한 줄
var speed := 1.0  # 연출 속도 — 캡처 시험은 0 으로 멈춰 두고 _t 를 정한다
var _t := 0.0
var _btn_t := -1.0
var _fired := {}  # 한 번만 내는 효과음
var _quiet := false  # 건너뛰기 중 — 효과음을 내지 않고 지난 것으로 친다
var _show_focus := false
var _lobby: Button
var _again: Button
var _skins := {}
var _auto := 0.0  # 남은 초 — 0 이 되면 [다시] 를 저절로 누른다 (대기룸 판, 2026-12-13 coop.md 6.6절)
var _again_word := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_lobby = Button.new()
	_lobby.text = tr("BATTLE_TO_LOBBY")
	UiKit.btn_normal(_lobby, 40)
	_lobby.pressed.connect(func() -> void:
		Sfx.play("click")
		_auto = 0.0
		_exit_result(false))
	add_child(_lobby)
	_again = Button.new()
	_again.text = tr("BATTLE_AGAIN")
	UiKit.btn_primary(_again, 40)
	_again.pressed.connect(func() -> void:
		Sfx.play("click")
		_auto = 0.0
		_exit_result(not _unlock))
	add_child(_again)
	_hold = Button.new()
	_hold.name = "PauseReturn"
	_hold.hide()
	_hold.pressed.connect(func() -> void:
		Sfx.play("click")
		_paused_auto = not _paused_auto)
	add_child(_hold)


## opts (협동): {"coop": true, "floors": 팀 기록 층, "record": 신기록인가, "again": [다시] 버튼 번역 키}.
func open(standings: Array, rank: int, trophy_before: int, trophy_delta: int,
		card_info: Dictionary = {}, pay_info: Dictionary = {}, opts: Dictionary = {}) -> void:
	cards = card_info
	pay = pay_info
	rows = standings
	my_rank = rank
	before = trophy_before
	delta = trophy_delta
	coop = bool(opts.get("coop", false))
	_early = opts.get("early",false)
	_forfeit = opts.get("forfeit",false)
	_mid = str(opts.get("match",""))
	_room = _mid!="" and Settlement.available()
	_receipt = {}
	_paused_auto = false
	_leaving = false
	_unlock = coop and cards.get("grade_up",false)
	_skins.clear()
	_t = 0.0
	_promotion_at = PROMOTION_START
	_record_at = RECORD_START
	_sync_result()
	team_floors = int(opts.get("floors", 0))
	new_record = bool(opts.get("record", false))
	solo = bool(opts.get("solo", false))
	solo_best = int(opts.get("best", 0))
	solo_time = int(opts.get("time", 0))
	solo_note = str(opts.get("note", ""))
	_again_word = tr(str(opts.get("again", "BATTLE_AGAIN")))
	_again.text = _again_word
	_auto = float(opts.get("auto_again", 0.0))
	if _unlock: _auto = 0
	_hold.hide()
	_show_focus = coop and not solo and not Finish.M.Motion._skip()
	_fired.clear()
	_btn_t = -1.0
	_quiet = false
	visible = true
	_layout()


## 연출을 끝 모습으로 (화면 누름 · 시험).
func skip() -> void:
	_show_focus = false
	if _t >= FX_END:
		queue_redraw()
		return
	_t = FX_END
	_quiet = true
	_cues()
	_quiet = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed)
	if pressed and visible and (_t < FX_END or (_portrait() and _celebration_pending())):
		skip()
		accept_event()


func card_h() -> float:
	return SOLO_CARD_H + _note_h() if solo else CARD_H


## 싱글 결과의 골드 안내 한 줄 자리 — 얻은 것 칸과 순위 줄 사이에 따로 둔다 (12-25 5차 76: 칸 사이에 끼어 붙었다).
func _note_h() -> float:
	return NOTE_H if solo and solo_note != "" else 0.0


func card() -> Rect2:
	var s := minf(1.0, minf((size.x - 60.0) / CARD_W, (size.y - 120.0) / card_h()))
	var w := CARD_W * s
	var h := card_h() * s
	return Rect2((size.x - w) / 2.0, (size.y - h) / 2.0, w, h)


func _scale() -> float:
	return card().size.x / CARD_W


func _layout() -> void:
	if _portrait():
		_place_finish()
		return
	_hold.hide()
	var c := card()
	var s := _scale()
	var bw := (CARD_W - 120.0) / 2.0 * s
	var bh := BTN_H * s
	var y := c.end.y - BTN_PAD * s - bh
	_lobby.position = Vector2(c.position.x + 40.0 * s, y)
	_lobby.size = Vector2(bw, bh)
	_again.position = Vector2(c.end.x - 40.0 * s - bw, y)
	_again.size = Vector2(bw, bh)
	# 버튼은 연출 끝에 튀어나온다 (그 전엔 누를 수 없다 — 화면 누름은 건너뛰기)
	var k := _back(_k(FX_BTNS, 0.3))
	if _t >= FX_BTNS and _btn_t < 0.0:
		_btn_t = _t  # 버튼이 처음 보인 때 (건너뛰기로 한 번에 보여도 거기서부터 BTN_LIVE 초)
	for b: Button in [_lobby, _again]:
		_fit_btn(b)
		b.visible = _t >= FX_BTNS
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if (_btn_t < 0.0 or _t < _btn_t + BTN_LIVE * PACE) else Control.MOUSE_FILTER_STOP  # 회색으로 바꾸지 않고 누름만 막는다
		b.pivot_offset = b.size / 2.0
		b.scale = Vector2.ONE * maxf(k, 0.01)


func _process(delta_t: float) -> void:
	if visible:
		_sync_result()
		_t += delta_t * speed * PACE
		_cues()
		if _auto > 0.0 and not _paused_auto and _t >= FX_BTNS and speed > 0.0:
			_auto -= delta_t
			if not _portrait():
				_again.text = "%s (%d)" % [_again_word, maxi(int(ceil(_auto)), 0)]
				_fit_btn(_again)
			if _auto <= 0.0:
				_auto = 0.0
				_exit_result(true)
		queue_redraw()


# --- 연출 시각 도우미 ------------------------------------------------------------


## at 부터 dur 동안 0 → 1.
func _k(at: float, dur: float) -> float:
	return clampf((_t - at) / dur, 0.0, 1.0)


## 살짝 넘쳤다 돌아오는 튀김 (0 → 1).
static func _back(k: float) -> float:
	if k <= 0.0:
		return 0.0
	if k >= 1.0:
		return 1.0
	var c1 := 1.9
	return 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)


static func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## 카드 좌표계(base)에서 pivot 을 가운데로 sc 배 — 끝나면 _base() 로 돌린다.
func _push(base: Transform2D, pivot: Vector2, sc: float, off := Vector2.ZERO) -> void:
	_pushed = base * Transform2D(0.0, Vector2(sc, sc), 0.0, pivot + off) * Transform2D(0.0, Vector2.ONE, 0.0, -pivot)
	draw_set_transform_matrix(_pushed)


var _pushed := Transform2D.IDENTITY  # 마지막 _push 변환 — 줄 안에서 잠깐 다른 변환을 쓰고 돌아올 때


## 한 번만 내는 효과음들 — 시각이 지나면 낸다(건너뛰기 중엔 소리 없이 지난 것으로).
func _cues() -> void:
	_cue("rank", FX_RANK + 0.3, "record" if (my_rank == 1 and not solo) or (solo and new_record) else "impact")
	for j in rows.size():
		_cue("row%d" % j, FX_ROWS + j * FX_ROW_STEP, "click", 0.9 + 0.1 * j)
	_cue("trophy", FX_TROPHY, "reveal")
	if not solo:
		_cue("delta", FX_TROPHY + 0.25 + FX_COUNT, "milestone" if delta > 0 else "puff")
	if not solo and _tier_changed():
		_cue("tier", FX_TROPHY + 0.35 + FX_COUNT, "record")
	# 이번 기간 카드 칸은 뺐다 (2026-12-19) — 캡슐 소리도 없음. 합류·단계 소리는 남긴다
	if bool(cards.get("grade_up", false)):
		_cue("grade", FX_CARDS + 0.2, "record")
	_cue("pay", FX_PAY + 0.1, "gold")
	_cue("pay_end", FX_PAY + 0.1 + FX_PAY_COUNT, "coin")
	# 냥이 목소리 (voice.md 3절) — 1등·트로피 등급 오름·팀 신기록이면 승리, 아니면 아쉬움 / 새 냥이 합류면 획득
	_voice("cheer", FX_SUB, "win" if (my_rank == 1 and not solo) or new_record or (delta > 0 and _tier_changed()) else "lose",
			GameState.selected_cat)
	if bool(cards.get("fresh", false)):
		_voice("fresh", FX_CARDS + 0.2, "get", str(cards.get("cat", "")))


## 목소리 한 줄 — 건너뛰기(skip)로 지나가도 낸다 (Voice 가 우선순위로 하나만 남긴다).
func _voice(id: String, at: float, kind: String, cat_id: String) -> void:
	if _t < at or _fired.has(id):
		return
	_fired[id] = true
	Voice.say(cat_id, kind)


func _cue(id: String, at: float, snd: String, pitch := 1.0) -> void:
	if _t < at or _fired.has(id):
		return
	_fired[id] = true
	if not _quiet:
		Sfx.play(snd, pitch)


func _tier_changed() -> bool:
	return Rules.tier_index(maxi(before + delta, 0)) != Rules.tier_index(before)


# --- 그리기 -----------------------------------------------------------------------


func _draw() -> void:
	if not visible:
		return
	if size != Vector2.ZERO:
		_layout()
	if _portrait():
		_draw_finish()
		return
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.DIM)
	var c := card()
	var s := _scale()
	# 카드 튀어나옴 + 순위 도장이 찍힐 때 살짝 흔들림
	var pop := lerpf(0.82, 1.0, _back(_k(0.0, FX_CARD)))
	var shake := Vector2.ZERO
	var sk := _k(FX_RANK + 0.3, 0.22)
	if sk > 0.0 and sk < 1.0:
		var amp := (1.0 - sk) * (16.0 if my_rank == 1 else 10.0)
		shake = Vector2(sin(sk * 47.0) * amp, cos(sk * 39.0) * amp * 0.6)
	var base := Transform2D(0.0, Vector2(s, s) * pop, 0.0,
			c.position + c.size * (1.0 - pop) / 2.0 + shake * s)
	draw_set_transform_matrix(base)
	UiKit.round_rect(self, Rect2(0.0, 0.0, CARD_W, card_h()), UiKit.WHITE, 44)
	if my_rank == 1 and (not solo or new_record):
		_draw_confetti()  # 순위 줄·칸 뒤로 떨어진다 (글자를 덮지 않게)
		draw_set_transform_matrix(base)
	_draw_title(base)
	# 순위 줄 — 꼴찌부터 1등까지 하나씩 튀어나온다. 내 줄만 높다(ME_H, 2026-12-19 개선안)
	var y := ROW_TOP + _note_h()
	var n := rows.size()
	for i in n:
		var h := ME_H if bool(rows[i].is_me) else ROW_H
		var r := Rect2(40.0, y, CARD_W - 80.0, h)
		y += h + ROW_GAP
		var k := _k(FX_ROWS + (n - 1 - i) * FX_ROW_STEP, 0.26)
		if k <= 0.0:
			continue
		_push(base, r.get_center(), lerpf(0.55, 1.0, _back(k)))
		_draw_row(rows[i], r, i)
	draw_set_transform_matrix(base)
	if solo:
		var rr := Rect2(40.0, y, CARD_W - 80.0, ROW_H)
		var rk := _k(FX_ROWS + FX_ROW_STEP, 0.26)
		if rk > 0.0:
			_push(base, rr.get_center(), lerpf(0.55, 1.0, _back(rk)))
			_draw_solo_best(rr)
			draw_set_transform_matrix(base)
	# 얻은 것 셋 — 트로피 · 골드 · 경험치 (같은 모양 칸 + 큰 +n). 가는 선으로 순위 줄과 나눈다
	if solo and solo_note != "" and _t >= FX_PAY:
		# 오늘 싱글 골드를 다 받았다 = 골드 칸 바로 아래 한 줄 (12-25 UI/UX 4차 66 — 전에는 아래 최고 기록 줄 안에 있었다)
		var gx := 40.0 + (CARD_W - 80.0 - CELL_GAP * 2.0) / 3.0 * 1.5 + CELL_GAP
		UiKit.text(self, solo_note, Vector2(gx, ROW_TOP + 8.0), 24, UiKit.DESC_INK, true, 1, CARD_W - 80.0)
	else:
		draw_line(Vector2(120.0, ROW_TOP - 22.0), Vector2(CARD_W - 120.0, ROW_TOP - 22.0), UiKit.PANEL_LINE, 3.0)
	var cw := (CARD_W - 80.0 - CELL_GAP * 2.0) / 3.0
	var ats := [FX_TROPHY, FX_PAY, FX_PAY + 0.08]
	for j in 3:
		if _t < ats[j]:
			continue
		var bx := Rect2(40.0 + (cw + CELL_GAP) * j, GAIN_TOP, cw, GAIN_H)
		_push(base, bx.get_center(), lerpf(0.6, 1.0, _back(_k(ats[j], 0.3))))
		_cell(bx)
		match j:
			0:
				if solo:
					_draw_solo_time(bx)
				else:
					_draw_trophy(base, bx)
			1: _draw_gold(base, bx)
			2: _draw_xp(base, bx)
		draw_set_transform_matrix(base)
	draw_set_transform(Vector2.ZERO)


## 보상 칸 맨 위 y (순위 줄 아래). 줄 수가 모자라도 네 줄 자리를 잡는다 — 카드 높이가 고정이라.
func _grid_top() -> float:
	return GAIN_TOP


## 내 순위 도장 (메달 + 크게 내려와 쾅) + 둘째 줄 (신기록이면 금색 알약).
func _draw_title(base: Transform2D) -> void:
	var title := tr("BATTLE_RANK").format({"n": my_rank})
	if solo:  # 싱글 — 순위 대신 오른 층수, 메달 없음
		title = tr("HUD_FLOOR").format({"n": team_floors})
	var col: Color = [UiKit.GOLD, UiKit.GOLD, Color("9aa7b8"), Color("c98a55"), UiKit.MUTED][clampi(my_rank, 0, 4)]
	var k := _k(FX_RANK, 0.3)
	if k > 0.0:
		var pivot := Vector2(CARD_W / 2.0, 120.0)
		var sc := lerpf(2.6, 1.0, k * k)  # 커다랗게 시작해 빨라지며 내려앉는다
		var land := _k(FX_RANK + 0.3, 0.18)  # 쾅 — 찌그러졌다 돌아옴
		if land > 0.0 and land < 1.0:
			sc *= 1.0 + sin(land * PI) * 0.12
		_push(base, pivot, sc)
		var medal := not solo and my_rank >= 1 and my_rank <= 3 and UiKit.tex("medal%d.png" % my_rank) != null
		var tw := UiKit.text_width(title, 130, true)
		var off := 62.0 if medal else 0.0  # 메달 몫만큼 글자를 오른쪽으로
		UiKit.center_text_outlined(self, title, 170.0, CARD_W - 80.0, 130, col, 40.0 + off, 14, UiKit.font_black())
		if medal:
			var mc := Vector2(CARD_W / 2.0 + off - tw / 2.0 - 78.0, 124.0)
			UiKit.draw_tex(self, "medal%d.png" % my_rank, Rect2(mc - Vector2(62.0, 62.0), Vector2(124.0, 124.0)))
		draw_set_transform_matrix(base)
		if my_rank == 1 and not solo:
			_burst(Vector2(CARD_W / 2.0, 110.0), FX_RANK + 0.3, 10, 300.0, 58.0, 0.7)
			_crown(base, Vector2(CARD_W / 2.0 + off + tw / 2.0 + 10.0, 66.0))
		elif solo and new_record:
			_burst(Vector2(CARD_W / 2.0, 110.0), FX_RANK + 0.3, 10, 300.0, 58.0, 0.7)
	var sk := _k(FX_SUB, 0.22)
	if sk <= 0.0:
		return
	_push(base, Vector2(CARD_W / 2.0, 225.0), lerpf(0.4, 1.0, _back(sk)))
	var sub := tr("BATTLE_RESULT_SUB_%d" % clampi(my_rank, 1, 4))
	if solo:
		sub = tr("SOLO_RESULT_TITLE")
		if new_record:
			sub = tr("POP_NEW_RECORD")
			var fs := UiKit.fit_size(UiKit.font_bold(), sub, CARD_W - 200.0, 30, 18)
			var ww := UiKit.text_width(sub, fs, true) + 56.0
			UiKit.pill(self, sub, Vector2((CARD_W - ww) / 2.0, 200.0), 58.0, fs, Color("4e3f00"),
					Color("ffcd03"), true, 28.0, 4)
			draw_set_transform_matrix(base)
			return
	elif coop:
		# 협동 — 팀 기록 층수. 신기록이면 금색 리본 알약 (2026-12-19 개선안)
		sub = tr("COOP_STAT_TEAM") + " " + tr("HUD_FLOOR").format({"n": team_floors})
		if new_record:
			# 판 최고 층(누가 올랐든 팀에서 가장 높은 층)이 이 기기에서 친 협동 판들의 판 최고보다 높을 때다 —
			# 내 냥이 기록이 아니라 '팀 신기록'이라고 밝힌다 (12-25 UI/UX 4차 58, CoopRules.note_best)
			sub += "  " + tr("COOP_TEAM_RECORD")
			var size := UiKit.fit_size(UiKit.font_bold(), sub, CARD_W - 200.0, 30, 18)
			var w := UiKit.text_width(sub, size, true) + 56.0
			UiKit.pill(self, sub, Vector2((CARD_W - w) / 2.0, 200.0), 58.0, size, Color("4e3f00"),
					Color("ffcd03"), true, 28.0, 4)
			draw_set_transform_matrix(base)
			return
	UiKit.center_text(self, sub, 236.0, CARD_W - 80.0, 34, UiKit.MUTED, 40.0, true)
	draw_set_transform_matrix(base)


## 1등 왕관 — 순위 글자 오른쪽 위에 비스듬히 얹힌다.
func _crown(base: Transform2D, at: Vector2) -> void:
	var k := _k(FX_RANK + 0.42, 0.3)
	if k <= 0.0 or UiKit.tex("art_crown.png") == null:
		return
	draw_set_transform_matrix(base * Transform2D(0.35, Vector2.ONE * lerpf(0.2, 1.0, _back(k)), 0.0, at))
	UiKit.draw_tex(self, "art_crown.png", Rect2(-48.0, -48.0, 96.0, 96.0))
	draw_set_transform_matrix(base)


## 순위 줄. 내 줄 = 높은 노란 판 + 진한 테 + 초록 `나` 알약, 탈락한 남의 줄 = 흐리게 (2026-12-19 개선안).
func _draw_row(f: RefCounted, r: Rect2, i: int) -> void:
	var mine: bool = f.is_me
	var rk: int = f.rank if f.rank > 0 else i + 1
	var out: bool = not f.alive and rk > 1
	UiKit.round_rect(self, r, Color("fff1b8") if mine else UiKit.PANEL, 24)
	if mine:
		# 줄이 다 나온 뒤 내 줄 테가 두 번 반짝이고, 그다음엔 숨 쉬듯 은은하게
		var after := FX_ROWS + rows.size() * FX_ROW_STEP + 0.1
		var glow := 0.0
		if _t >= after:
			var g := _t - after
			glow = absf(sin(g * PI * 2.5)) if g < 0.8 else 0.25 + 0.25 * sin(g * 3.0)
		var w := 6 + int(round(glow * 4.0))
		UiKit.round_rect_outline(self, r, Color(0, 0, 0, 0), 24, w, UiKit.YELLOW_DEEP.lerp(UiKit.YELLOW, glow))
	var cy := r.get_center().y
	var rank_col: Color = [Color("d49b00"), Color("8a98ab"), Color("b8743f"), UiKit.MUTED][clampi(rk, 1, 4) - 1]
	if not solo:  # 싱글은 순위가 없다
		UiKit.text(self, str(rk), Vector2(r.position.x + 46.0, cy + (24.0 if mine else 20.0)),
				66 if mine else 54, rank_col, true, 1)
	var fr := 60.0 if mine else 46.0
	var fc := Vector2(r.position.x + (30.0 if solo else 92.0) + fr, cy)  # 싱글은 순위 숫자 자리를 비우지 않는다
	draw_circle(fc, fr + 4.0, UiKit.INK)
	draw_circle(fc, fr, Color("959595"))
	var cat_sz := fr * 1.15
	Player.paint_cat(self, fc + Vector2(0.0, fr * 0.15), cat_sz, 0.0, f.alive or rk == 1, false, _skin(f))
	# 든 장비 (2026-12-14 원더 "다른 유저의 장비 아이템도 모습에 보이도록") — 판 위 냥이와 같은 자세, 이름 앞까지만
	var g: Array = Weapons.parse_gear(f.get("gear"))
	if g[0] != "":
		Player.paint_held(self, fc + Vector2(0.0, fr * 0.15), cat_sz * 0.5, g[0], g[1], 1.0, 0.0, _pushed, HELD_UI)
		draw_set_transform_matrix(_pushed)
	var nx := fc.x + fr + 22.0
	var right := r.end.x - 24.0
	# 오른쪽 끝: 층수 (내 줄은 크게)
	var fl := tr("HUD_FLOOR").format({"n": f.floors})
	var fw := UiKit.text(self, fl, Vector2(right, cy + (14.0 if mine else 11.0)), 40 if mine else 32,
			UiKit.ORANGE_DEEP, true, 2)  # 무한의 계단 우물 — 층수 (2026-12-09)
	right -= fw + 18.0
	if out:
		# 3차 42번(12-25): 22 → 26 (탈락 알약 글자가 작았다)
		right -= UiKit.pill(self, tr("BATTLE_OUT"), Vector2(right - UiKit.text_width(tr("BATTLE_OUT"), 26, true) - 28.0,
				cy - 21.0), 42.0, 26, Color("6f6a60"), Color("e6e1d6"), true, 14.0) + 14.0
	# 이름 + 알약 (나 · AI)
	var tag := tr("BATTLE_ME") if mine else ""  # AI 알약은 뺐다 (2026-12-19 UI/UX 2차 3단계)
	var tag_w := (UiKit.text_width(tag, 24, true) + 32.0) if tag != "" else 0.0
	var nw := UiKit.text(self, f.nick, Vector2(nx, cy + (14.0 if mine else 11.0)), 40 if mine else 32,
			UiKit.TEXT, true, 0, maxf(right - nx - tag_w - 12.0, 60.0))
	if tag != "":
		UiKit.pill(self, tag, Vector2(nx + nw + 12.0, cy - 20.0), 40.0, 24, UiKit.WHITE,
				Color("3fae2a") if mine else UiKit.PURPLE, true, 16.0, 3 if mine else 0)
	if out and not mine:
		# 탈락한 남의 줄 — 판 색 반투명으로 덮어 흐리게
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(UiKit.PANEL, 0.45)
		sb.set_corner_radius_all(24)
		draw_style_box(sb, r)


## 보상 칸 바탕 — 흰 칸 + 잉크 테 + 아래 두께. 젤리 스킨 카드(테가 rect 밖으로 나간다)를 쓰지 않고
## 납작한 도형으로 그린다 — 칸 넷이 붙어 있어 젤리 테가 서로 겹쳤다.
func _cell(box: Rect2) -> void:
	_flat(Rect2(box.position + Vector2(0.0, 8.0), box.size), Color("d8d2c4"), 28)
	_flat(box, UiKit.WHITE, 28, 4)


func _flat(r: Rect2, col: Color, radius: int, border := 0, border_col := UiKit.INK) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_col
	draw_style_box(sb, r)


## 칸 오른쪽 위 증감 알약 — at 부터 도장처럼 쾅 (크게 시작해 내려앉는다).
func _badge(box: Rect2, s: String, col: Color, at: float) -> void:
	var dk := _k(at, 0.25)
	if dk <= 0.0:
		return
	var w := UiKit.text_width(s, 32, true) + 36.0
	var p := Vector2(box.end.x - w + 12.0, box.position.y - 22.0)
	var c := p + Vector2(w, 52.0) / 2.0
	draw_set_transform_matrix(_pushed * Transform2D(0.0, Vector2.ONE * lerpf(2.2, 1.0, dk * dk), 0.0, c)
			* Transform2D(0.0, Vector2.ONE, 0.0, -c))
	UiKit.pill(self, s, p, 52.0, 32, UiKit.WHITE, col, true, 18.0, 4)
	draw_set_transform_matrix(_pushed)


## 칸 아래 게이지 + 그 아래 작은 글자.
func _gauge(box: Rect2, ratio: float, col: Color, caption: String) -> void:
	var r := Rect2(box.position.x + 26.0, box.position.y + 132.0, box.size.x - 52.0, 20.0)
	_flat(r, Color("ece6d8"), 10)
	if ratio > 0.0:
		_flat(Rect2(r.position, Vector2(maxf(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y), r.size.y)), col, 10)
	_flat(r, Color(0, 0, 0, 0), 10, 3)
	if caption != "":
		UiKit.text(self, caption, Vector2(box.end.x - 26.0, box.position.y + 186.0), 22, UiKit.MUTED, true, 2,
				box.size.x - 52.0)


## 얻은 것 칸 공통: 위 가운데 그림 · 그 아래 큰 `+n` (올라감) · 맨 아래 한 줄 (지금 값).
func _gain(box: Rect2, big: String, col: Color, caption: String, cap_col: Color) -> void:
	UiKit.text(self, big, Vector2(box.get_center().x, box.position.y + 138.0), 60, col, true, 1, box.size.x - 24.0)
	UiKit.text(self, caption, Vector2(box.get_center().x, box.position.y + 178.0), 30, cap_col, true, 1,  # 3차 42번: 26 → 30
			box.size.x - 24.0)


## 트로피 칸: 등급 그림 · `+9` · `평민 1,189` (등급이 바뀌면 그림이 튀고 이름이 바뀐다).
func _draw_trophy(_base: Transform2D, box: Rect2) -> void:
	var count_at := FX_TROPHY + 0.25
	var k := _smooth(_k(count_at, FX_COUNT))
	var now := before + int(round(delta * k))
	var after := maxi(before + delta, 0)
	var changed := _tier_changed()
	var tier_at := count_at + FX_COUNT + 0.1
	var shown_tier := Rules.tier_index(after) if (not changed or _t >= tier_at) else Rules.tier_index(before)
	var ic := Vector2(box.get_center().x, box.position.y + 40.0)
	var bump := 1.0
	if changed and _t >= tier_at:
		bump = lerpf(1.6, 1.0, _back(_k(tier_at, 0.35)))
		_burst(ic, tier_at, 8, 150.0, 40.0, 0.6)
	draw_set_transform_matrix(_pushed * Transform2D(0.0, Vector2(bump, bump), 0.0, ic))
	_trophy_icon(Vector2.ZERO, 28.0, shown_tier)
	draw_set_transform_matrix(_pushed)
	var d := int(round(delta * k))
	var tier_pts := after if (not changed or _t >= tier_at) else before
	var cap := tr(Rules.tier_key(tier_pts)) + " " + UiKit.commas(now)
	if changed and _t >= tier_at:
		cap = tr("BATTLE_TIER_CHANGED").format({"tier": tr(Rules.tier_key(after))})
	_gain(box, ("+%d" % d) if delta >= 0 else str(d), UiKit.GREEN_DEEP if delta >= 0 else UiKit.RED, cap,
			Rules.tier_color(tier_pts).darkened(0.35))


## 싱글: 기록 줄 — `최고 기록  n층` (+ 오늘 골드를 다 받았으면 한 줄 안내).
func _draw_solo_best(r: Rect2) -> void:
	UiKit.round_rect(self, r, UiKit.PANEL, 24)
	var cy := r.get_center().y
	UiKit.draw_tex(self, "art_trophy.png", Rect2(r.position.x + 30.0, cy - 30.0, 60.0, 60.0))
	var x := r.position.x + 110.0
	var right := r.end.x - 24.0
	var best := tr("HUD_FLOOR").format({"n": maxi(solo_best, team_floors)})
	var bw := UiKit.text(self, best, Vector2(right, cy + 14.0), 40, UiKit.ORANGE_DEEP, true, 2)
	var cap := tr("SOLO_STAT_BEST")
	UiKit.text(self, cap, Vector2(x, cy + 11.0), 32, UiKit.TEXT, true, 0, right - bw - 18.0 - x)  # 골드 안내는 골드 칸 아래로 (4차 66)


## 싱글: 첫 칸 = 버틴 시간 (트로피가 없는 판). 그림은 계단이 되는 블록 (시계 그림은 없다).
func _draw_solo_time(box: Rect2) -> void:
	var k := _smooth(_k(FX_TROPHY + 0.1, FX_COUNT))
	var sec := int(round(solo_time * k))
	UiKit.draw_tex(self, "art_block.png", Rect2(box.get_center().x - 28.0, box.position.y + 12.0, 56.0, 56.0), UiKit.ORANGE)  # 흰 블록 그림을 주황 장난감 블록으로
	_gain(box, "%d:%02d" % [sec / 60, sec % 60], UiKit.TEXT, tr("SOLO_STAT_TIME"), UiKit.DESC_INK)


## 골드 칸: 코인 · `+40` · 지갑 (VIP 면 `VIP ×2` 알약이 그림 옆).
func _draw_gold(_base: Transform2D, box: Rect2) -> void:
	var k := _smooth(_k(FX_PAY + 0.1, FX_PAY_COUNT))
	var g := int(pay.get("gold", 0)) + int(pay.get("level_gold", 0))
	var coin_c := Vector2(box.get_center().x, box.position.y + 40.0)
	var cb := 1.0 + 0.25 * sin(clampf((_t - FX_PAY - 0.1) / FX_PAY_COUNT, 0.0, 1.0) * PI * 3.0) * (1.0 - k)
	draw_set_transform_matrix(_pushed * Transform2D(0.0, Vector2(cb, cb), 0.0, coin_c))
	UiKit.draw_tex(self, "coin.png", Rect2(-28.0, -28.0, 56.0, 56.0))
	draw_set_transform_matrix(_pushed)
	if bool(pay.get("vip", false)):  # VIP 골드·경험치 2배 (2026-12-10 원더)
		UiKit.pill(self, "×2", Vector2(coin_c.x + 40.0, box.position.y + 26.0), 38.0, 22, UiKit.WHITE, UiKit.PURPLE,
				true, 12.0)
	_gain(box, "+%s" % UiKit.commas(int(round(g * k))), UiKit.GOLD_DEEP,
			tr("POP_REWARD_GOLD"), UiKit.DESC_INK)  # 지갑 숫자는 위 바가 보여 준다
	if g > 0:
		_coins(coin_c, FX_PAY + 0.1)


## 경험치 칸: XP 동그라미 · `+45` · `Lv.6` (레벨이 오르면 번개 그림 + 행동력 `+5` 를 Lv 옆에, 2026-12-14).
func _draw_xp(_base: Transform2D, box: Rect2) -> void:
	var k := _smooth(_k(FX_PAY + 0.1, FX_PAY_COUNT))
	var x := int(pay.get("xp", 0))
	var from := int(pay.get("xp_from", GameState.xp - x))
	var cur := from + int(round(x * k))
	var ic := Vector2(box.get_center().x, box.position.y + 40.0)
	draw_circle(ic, 30.0, UiKit.INK)
	draw_circle(ic, 26.0, UiKit.GAUGE)
	UiKit.text(self, "XP", ic + Vector2(0.0, 8.0), 20, UiKit.WHITE, true, 1)
	var lv := Account.level_at(cur)
	var lvs: Array = pay.get("levels", [])
	var up := not lvs.is_empty() and k >= 1.0
	_gain(box, "+%d" % int(round(x * k)), UiKit.BLUE_DEEP, "" if up else "Lv.%d" % lv, UiKit.DESC_INK)
	if up:  # `Lv.7 [번개] +5` — 그림 문자(이모지)는 안드로이드에 글꼴이 없어 그림으로 (CLAUDE.md)
		var a := "Lv.%d " % lv
		var e := "+%d" % (Bm.ENERGY_LEVELUP * lvs.size())
		var w := UiKit.text_width(a, 26, true) + 34.0 + UiKit.text_width(e, 26, true)
		var x0 := box.get_center().x - w / 2.0
		var y := box.position.y + 174.0
		x0 += UiKit.text(self, a, Vector2(x0, y), 26, UiKit.GREEN_DEEP, true)
		UiKit.draw_tex(self, "art_energy.png", Rect2(x0, y - 28.0, 34.0, 34.0))
		UiKit.text(self, e, Vector2(x0 + 34.0, y), 26, UiKit.GREEN_DEEP, true)


## 이번 기간 보상 카드 칸: 냥이 얼굴 · 이름 · 한 줄 안내 · 이번 기간 카드 게이지 · `+n` 알약.
func _draw_cards(_base: Transform2D, box: Rect2) -> void:
	var cat := str(cards.get("cat", GameState.battle_cat()))
	if cat == "":
		return
	var fc := Vector2(box.position.x + 68.0, box.position.y + 62.0)
	draw_circle(fc, 46.0, UiKit.INK)
	draw_circle(fc, 42.0, Color("fff6d6"))
	if not _skins.has("_card"):
		_skins["_card"] = GameState.cat_skin(cat)
	Player.paint_cat(self, fc + Vector2(0.0, 7.0), 50.0, 0.0, true, false, _skins["_card"])
	var n := int(cards.get("n", 0))
	var tx := box.position.x + 124.0
	var tw := box.end.x - 26.0 - tx
	UiKit.text(self, tr(str(GameState.get_cat(cat).name)), Vector2(tx, box.position.y + 66.0), 36, UiKit.TEXT,
			true, 0, tw)
	var note := ""
	var note_col := UiKit.MUTED
	var grade_up := bool(cards.get("grade_up", false))
	if grade_up:
		var g := int(cards.get("grade", 1))
		note = tr("BATTLE_CARDS_JOIN") if g <= 1 else tr("BATTLE_CARDS_STAGE").format({"grade": g})
		note_col = UiKit.GREEN_DEEP
	elif n == 0 and bool(cards.get("maxed", false)):
		note = tr("BATTLE_CARDS_MAXED")
	elif n == 0 and bool(cards.get("capped", false)):
		note = tr("BATTLE_CARDS_CAP")
	elif n == 0:
		note = tr("BATTLE_CARDS_NONE")
	elif GameState.cat_grade(cat) >= GameState.GRADE_MAX:
		note = tr("BATTLE_CAT_MAX")
	else:
		note = tr("BATTLE_CAT_PROG").format({"have": GameState.copies_have(cat),
				"need": GameState.copies_need(cat)})
	UiKit.text(self, note, Vector2(tx, box.position.y + 108.0), 24, note_col, true, 0, tw)
	var wk := int(cards.get("week_cards", Reward.week_cards()))
	_gauge(box, float(wk) / float(Reward.WEEK_CAP), UiKit.ORANGE,
			tr("BATTLE_CARDS_WEEK").format({"n": wk, "max": Reward.WEEK_CAP}))
	_badge(box, "+%d" % n, UiKit.ORANGE_DEEP if n > 0 else UiKit.MUTED, FX_CARDS + 0.15)
	if grade_up:
		_burst(fc, FX_CARDS + 0.2, 8, 130.0, 36.0, 0.6)
	elif n > 0:
		_burst(Vector2(box.end.x - 40.0, box.position.y + 4.0), FX_CARDS + 0.15, 6, 90.0, 26.0, 0.45)


## 등급 그림(A안 트로피 컵, 2026-12-05). 그림이 없으면 예전 코드 메달.
func _trophy_icon(c: Vector2, r: float, index: int) -> void:
	var tex := UiKit.tex(Rules.tier_image(index))
	if tex != null:
		var d := r * 2.3
		draw_texture_rect(tex, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
		return
	draw_circle(c, r, UiKit.INK)
	draw_circle(c, r - 5.0, Rules.TIERS[index][2])
	draw_circle(c, r - 16.0, Color(1, 1, 1, 0.35))
	UiKit.paw(self, c + Vector2(0.0, 4.0), r * 0.4, UiKit.INK)


# --- 입자 (그림: art_sparkle · star.svg · coin.png) ---------------------------------------


## 반짝이 터짐 — at 부터 dur 동안 n 개가 바깥으로 퍼지며 작아진다 (카드 좌표).
func _burst(c: Vector2, at: float, n: int, reach: float, d: float, dur: float) -> void:
	var k := (_t - at) / dur
	if k <= 0.0 or k >= 1.0:
		return
	var e := 1.0 - pow(1.0 - k, 3.0)
	for j in n:
		var a := TAU * j / n + 0.4 * sin(j * 1.7)
		var far := reach * (0.7 + 0.3 * fposmod(j * 0.618, 1.0))
		var p := c + Vector2(cos(a), sin(a)) * far * e
		var sz := d * (1.0 - k) * (0.7 + 0.3 * fposmod(j * 0.37, 1.0))
		UiKit.draw_tex(self, "art_sparkle.png", Rect2(p - Vector2(sz, sz) / 2.0, Vector2(sz, sz)),
				Color(1, 1, 1, 1.0 - k * k))


## 코인 튀김 — 코인 아이콘에서 위로 솟았다 떨어지며 사라진다.
func _coins(c: Vector2, at: float) -> void:
	for j in 7:
		var k := (_t - at - j * 0.05) / 0.7
		if k <= 0.0 or k >= 1.0:
			continue
		var vx := lerpf(-1.0, 1.0, fposmod(j * 0.618 + 0.2, 1.0)) * 160.0
		var p := c + Vector2(vx * k, -260.0 * k + 300.0 * k * k)
		var sz := 40.0 * (1.0 - 0.4 * k)
		UiKit.draw_tex(self, "coin.png", Rect2(p - Vector2(sz, sz) / 2.0, Vector2(sz, sz)),
				Color(1, 1, 1, 1.0 - k * k * k))


## 1등 꽃가루 — 별·반짝이 그림이 카드 위에서 흔들리며 떨어진다 (도장이 찍힌 뒤 한 번).
func _draw_confetti(xp_y := -1.0) -> void:
	var t0 := FX_RANK + 0.3
	var tex_names := ["star.svg", "art_sparkle.png"]
	for j in CONFETTI:
		var h := fposmod(j * 0.618034, 1.0)
		var h2 := fposmod(j * 0.414214 + 0.3, 1.0)
		var start := t0 + h2 * 0.9
		var life := 2.2 + h * 0.8
		var k := (_t - start) / life
		if k <= 0.0 or k >= 1.0:
			continue
		var x := 60.0 + h * (CARD_W - 120.0) + sin(_t * (2.0 + h2 * 2.0) + j) * 30.0
		var y := -40.0 + k * (card_h() * 0.75)
		var sz := 26.0 + 18.0 * h2
		var col: Color = CONFETTI_COLS[j % CONFETTI_COLS.size()]
		col.a = 1.0 - pow(k, 4.0)
		if xp_y>=0:
			var tf := _base_now()
			var distance := absf((tf*Vector2(x,y)).y-xp_y)/tf.get_scale().y
			col.a *= smoothstep(sz*0.65+21,sz*0.65+48,distance)
		var rot := _t * (2.0 + 3.0 * h) * (1.0 if j % 2 == 0 else -1.0)
		draw_set_transform_matrix(_base_now() * Transform2D(rot, Vector2.ONE, 0.0, Vector2(x, y)))
		UiKit.draw_tex(self, tex_names[j % 2], Rect2(-sz / 2.0, -sz / 2.0, sz, sz), col)
	draw_set_transform_matrix(_base_now())


## 지금 카드 좌표계 (꽃가루용 — 흔들림은 넣지 않는다).
func _base_now() -> Transform2D:
	var c := card()
	var s := _scale()
	var pop := lerpf(0.82, 1.0, _back(_k(0.0, FX_CARD)))
	return Transform2D(0.0, Vector2(s, s) * pop, 0.0, c.position + c.size * (1.0 - pop) / 2.0)


func _skin(f: RefCounted) -> Dictionary:
	if not _skins.has(f.id):
		_skins[f.id] = GameState.cat_skin(f.cat) if f.is_me else GameState.cat_skin(f.cat, 0)
	return _skins[f.id]


## 버튼 글자가 버튼보다 길면 줄인다 — `대기룸으로 (15)` 처럼 초가 붙으면 넘쳐 잘렸다
## (2026-12-16, Play PC 가로에서 발견 · 세로도 같은 규칙). 넘치지 않으면 기본 40 그대로.
func _fit_btn(b: Button) -> void:
	if b == null or b.size.x <= 0.0:
		return
	var n := UiKit.fit_size(UiKit.font_bold(), b.text, b.size.x - 40.0, 40, 20)
	b.add_theme_font_size_override("font_size", UiKit.fs(n))

func _exit_result(again: bool) -> void:
	if _leaving: return
	_leaving = true
	_auto = 0
	if again: call_deferred("emit_signal","again_pressed")
	else: call_deferred("emit_signal","lobby_pressed")

func _sync_result() -> void:
	if _room and _receipt.is_empty() and Settlement.last_match==_mid:
		_receipt = Settlement.receipt
		var now := _t / PACE
		_record_at = maxf(RECORD_START, now)
		_promotion_at = maxf(PROMOTION_START, now)
		# 정산 전에 레벨업이 이미 시작됐으면 승급을 뒤로 보내고 레벨업은 반복하지 않는다.
		if _has_level_reward() and now >= LEVEL_START:
			_promotion_at = maxf(now, LEVEL_START + LEVEL_DURATION + CELEBRATION_GAP)
		delta = int(_receipt.get("delta",int(_receipt.get("trophy",before))-before))
		before = int(_receipt.get("trophy",before+delta))-delta

const ResultFx := preload("res://core/scripts/result_fx.gd")
const PROMOTION_START := 0.72
const PROMOTION_DURATION := 1.98
const RECORD_START := 0.48
const RECORD_DURATION := 1.74
const LEVEL_START := 1.05
const LEVEL_DURATION := 2.20
const LEVEL_COINS := 18
const CELEBRATION_GAP := 0.12
var _record_at := RECORD_START
var _promotion_at := PROMOTION_START
const Finish := preload("res://mobile/ui/meadow_finish.gd")
const Settlement := preload("res://mobile/coop/coop_server.gd")
var _hold: Button
var _paused_auto := false
var _early := false
var _forfeit := false
var _room := false
var _unlock := false
var _mid := ""
var _receipt := {}
var _leaving := false

func _portrait() -> bool:
	return coop and size.y>size.x and size.x>0

func _has_bonus() -> bool:
	return int(cards.get("want",0))>0 or int(cards.get("n",0))>0

var _result_pose := Finish.CatPose.new()
const XP_SPACE := 30

func _reward_progress() -> float:
	return _smooth(_k(FX_PAY+0.1,FX_PAY_COUNT))

func _result_xp() -> int:
	var gain := int(pay.get("xp",0))
	return int(pay.get("xp_from",GameState.xp-gain))+roundi(gain*_reward_progress())

func _bounds() -> Rect2:
	var h := (670 if _has_bonus() else 624)+XP_SPACE+Finish.HEADER
	var u := minf(size.x/390.0,size.y/(h+36.0))
	var wh := Vector2(354,h)*u
	return Rect2((size-wh)/2,wh)

func _place_finish() -> void:
	var r := _bounds()
	var u := r.size.x/354
	var y := r.end.y-78*u
	var korean := Finish.ko()
	_lobby.text = "로비로" if korean else tr("BATTLE_TO_LOBBY")
	_again.text = ("해금 확인" if cards.get("fresh",false) else "성장 확인") if _unlock and korean else _again_word
	if _unlock and not korean: _again.text = tr("UI_CONFIRM")
	for b: Button in [_lobby,_again]:
		Finish.key(b,b==_again,u)
		# 가로 결과의 입력 대기 중 세로로 돌아와도 버튼을 누를 수 있게 한다.
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.size = Vector2(154,55)*u
		b.position = Vector2(r.position.x+(18 if b==_lobby else 182)*u,y)
		b.pivot_offset = b.size/2
		b.scale = Vector2.ONE*maxf(0.01,_back(_k(FX_BTNS,0.3)))
		b.visible = _t>=FX_BTNS
		if not korean:
			b.add_theme_font_size_override("font_size",UiKit.fit_size(Finish.font(),b.text,b.size.x-14*u,roundi(19*u),roundi(10*u)))
	_hold.visible = _auto>0 and _t>=FX_BTNS
	if _hold.visible:
		Finish.key(_hold,false,u,true)
		_hold.text = ("재개" if _paused_auto else "멈춤") if korean else ("Resume" if _paused_auto else "Pause")
		_hold.size = Vector2(64,38)*u
		_hold.position = Vector2(r.position.x+226*u,r.end.y-122*u)

# Accent times follow the reveal clock without delaying the buttons or replay.
func _focus_pulse(start: float,duration: float) -> float:
	if not _show_focus:
		return 0.0
	var time := _t/PACE-start
	return sin(PI*time/duration) if time>0 and time<duration else 0.0

func _draw_finish() -> void:
	var r := _bounds()
	var u := r.size.x/354
	var h := (670 if _has_bonus() else 624)+XP_SPACE+Finish.HEADER
	var k := 0.9+0.1*_back(_k(0,FX_CARD))
	draw_rect(Rect2(Vector2.ZERO,size),Color("06133ab8"))
	var p := Finish.new(self,r.get_center()-r.size*k/2,u*k)
	p.panel(354,h)
	h -= Finish.HEADER
	var xp_total := _result_xp()
	var level_time := _level_time()
	var level_gold := _level_gold_shown(level_time)
	var gold := int(pay.get("gold",0))
	var start := int(pay.get("gold_from",GameState.gold-gold-int(pay.get("level_gold",0))))
	p.result_header(xp_total,start+roundi(gold*_reward_progress())+level_gold)
	p.banner(112)
	var ko := Finish.ko()
	var land := _k(FX_RANK,0.4)
	var hop := sin(PI*land)*14
	p.result_island(_result_pose,76,84,90,hop)
	if my_rank==1:
		p.icon("art_crown.png",76,34-hop,32)
	p.icon("art_sparkle.png",305,44,22)
	p.icon("art_sparkle.png",133,68,14)
	var flash := _focus_pulse(0.11,0.36)
	if flash>0:
		for i in 6:
			var ray := Vector2.RIGHT.rotated(i*TAU/6+0.22)
			var pos := Vector2(133,60)+ray*Vector2(36,27)*(0.55+0.45*_k(0.11*PACE,0.36*PACE))
			p.icon("art_sparkle.png",pos.x,pos.y,12*flash)
	if land>0:
		var word := "%d위"%my_rank if ko else tr("BATTLE_RANK").format({"n":my_rank})
		p.text(word,143,54,154,maxi(1,roundi(48*_back(land))),Finish.Sun,0,4)
	var stat := "판 최고 %d층"%team_floors if ko else tr("COOP_STAT_TEAM")+" "+tr("HUD_FLOOR").format({"n":team_floors})
	var badge := _early or new_record
	p.box(139 if badge else 161,91,158 if badge else 114,29,11,Color.WHITE)
	p.text(stat,145 if badge else 164,105,90 if badge else 108,16)
	if badge:
		var t := _t/PACE-0.245 if _show_focus and not _early and not _forfeit else -1.0
		var zoom := 1.0+0.10*ResultFx.pulse(t/0.31)
		var badge_base := p.xf
		p.xf = badge_base.translated_local(Vector2(265.5,105.5)*(1.0-zoom)).scaled_local(Vector2.ONE*zoom)
		p.reset()
		p.box(239,95,53,21,9,Finish.Ice if _early else Finish.Sun)
		p.text(("진행 중" if _early else "신기록") if ko else ("Live" if _early else "Best"),240,105,51,13)
		ResultFx.glint(self,Rect2(241,97,49,17),t/0.32)
		p.xf = badge_base
		p.reset()
		var pulse := (t-0.185)/0.495
		if pulse>0 and pulse<1:
			p.box(139,91,158,29,11,Color.TRANSPARENT,3,Color("ffb510",ResultFx.pulse(pulse)))
			ResultFx.burst(self,Vector2(187,105),Vector2(57,30),pulse)
	if _forfeit:
		p.text("중도 포기 · 보상 제외" if ko else "Quit · No rewards",18,149,160,17,Color("bc3824"),-1)
	else:
		p.text("이번 판 보상" if ko else "Rewards",18,149,160,19,Finish.Ink,-1)
	p.text(("내 최고 %d층" if ko else "Personal best: %d")%int(pay.get("floors",0)),180,149,156,14,Finish.Muted,1)
	_loot(p, level_gold,xp_total)
	var dy := 46 if _has_bonus() else 0
	if dy>0:
		p.box(18,260,318,39,11,Color("fff6c9"))
		var id := str(cards.get("cat",""))
		if id!="":
			p.cat(Vector2(47,281),23,GameState.cat_skin(id))
			var card_name := tr(str(GameState.get_cat(id).name))
			if ko and not card_name.ends_with("냥이"): card_name += " 냥이"
			p.text(card_name+(" 카드" if ko else " card"),70,279,128,16,Finish.Ink,-1)
		var n := int(cards.get("n",0))
		p.text("+%d"%n if _t>=FX_CARDS else "···",196,279,36,17)
		var note := "이번 주 %d장"%int(cards.get("week_cards",0)) if ko else "Weekly"
		if cards.get("fresh",false): note = "새 냥이 해금" if ko else "Unlocked"
		elif _unlock: note = "단계 상승" if ko else "Upgrade"
		elif cards.get("maxed",false): note = "최고 단계" if ko else "Max"
		elif cards.get("capped",false): note = "주간 한도" if ko else "Weekly cap"
		p.box(236,267,90,25,10,Finish.Sun)
		p.text(note,239,279,84,14)
	p.xp_bar(xp_total,272+dy)
	dy += XP_SPACE
	p.text(("현재 순위" if _early else "최종 순위") if ko else "Standings",18,272+dy,118,19,Finish.Ink,-1)
	p.text(("생존자 순위는 잠정 기록" if _early else "개인 최고 층") if ko else ("Survivors provisional" if _early else "Best floor"),139,272+dy,197,14,Finish.Muted,1)
	var base := p.xf
	for i in rows.size():
		var f := _k(FX_ROWS+(rows.size()-1-i)*FX_ROW_STEP,0.26)
		if f<=0: continue
		var sc := 0.78+0.22*_back(f)
		p.xf = base.translated_local(Vector2(177,313.5+dy+i*50)).scaled_local(Vector2.ONE*sc)
		p.reset()
		_standing(p,rows[i])
	p.xf = base
	p.reset()
	if _t<FX_BTNS:
		p.text("화면을 누르면 한 번에 표시" if ko else "Tap to skip",18,h-55,318,16,Finish.Muted)
	elif _unlock:
		p.text("보상 확인 후 다음 경기를 선택해요" if ko else "Check rewards before playing again",18,h-103,318,15,Finish.Muted)
	elif _auto>0:
		var msg := ("자동 이동 멈춤" if ko else "Paused") if _paused_auto else ("대기룸으로 자동 이동" if ko else "Back to room")
		p.text(str(ceili(_auto))+("초" if ko else "s"),40,h-103,44,16,Finish.Blue)
		p.text(msg,85,h-103,136,15,Finish.Muted)
	var promotion := _promotion_alpha()
	if promotion>0: _draw_promotion(p,promotion)
	var record_time := _record_time()
	if record_time > 0 and record_time < RECORD_DURATION:
		_draw_record_ribbon(p, record_time)
	if level_time > 0 and level_time < LEVEL_DURATION:
		_draw_level_reward(p, level_time, level_gold)
	if my_rank==1 and _t<FX_END: _draw_confetti((base*Vector2(177,272+dy-XP_SPACE)).y)
	p.finish()

func _promotion_alpha() -> float:
	var t := _t/PACE-_promotion_at
	if not _show_focus or t<=0 or t>=PROMOTION_DURATION or _forfeit or _early or not _has_promotion():
		return 0.0
	return smoothstep(0,.24,t)*(1.0-smoothstep(PROMOTION_DURATION-.27,PROMOTION_DURATION,t))

func _promotion_ribbon(p: Finish,y: float,w: float,h: float,title: String,fs: int) -> void:
	var x := 177.0-w/2
	for side in [-1,1]:
		var pt := Vector2(177+side*w/2,y+6)
		var strip := PackedVector2Array()
		for v in [Vector2(-17,-10),Vector2(21,-14),Vector2(13,1),Vector2(23,15),Vector2(-16,12)]:
			strip.append(pt+v*Vector2(side,1))
		draw_colored_polygon(strip,Color("ff9c16"))
		strip.append(strip[0])
		draw_polyline(strip,Finish.Ink,3,true)
	p.box(x,y-h/2+4,w,h,12,Finish.Ink)
	p.box(x,y-h/2,w,h,12,Color("ffac00"),3)
	p.box(x+3,y-h/2+3,w-6,h-10,9,Finish.Sun)
	p.box(x+12,y-h/2+4,w-24,2,1,Color("ffffba"))
	p.text(title,x+8,y-2,w-16,fs)

func _promotion_rays(at: Vector2,rad: float,t: float,a: float) -> void:
	for i in 16:
		var j := t*.45+i*TAU/16
		var r := rad*(1.0 if i%2 else .78)
		draw_polygon(PackedVector2Array([at,at+Vector2.from_angle(j-.085)*r,at+Vector2.from_angle(j+.085)*r]),PackedColorArray([Color("fff594",a),Color("fff594",0),Color("fff594",0)]))

func _draw_promotion(p: Finish,vis: float) -> void:
	var t := _t/PACE-_promotion_at
	var ko := Finish.ko()
	var old := Rules.tier_image(Rules.tier_index(before))
	var new_icon := Rules.tier_image(Rules.tier_index(before+delta))
	var name0 := tr(Rules.tier_key(before))
	var name1 := tr(Rules.tier_key(before+delta))
	var base := p.xf
	p.box(3,3,348,328,23,Color("081442",vis*.83))
	var flash := ResultFx.pulse((t-.38)/.29)
	var center := Vector2(177,130)
	var idx := Rules.tier_index(before if t<.48 else before+delta)
	# 각 휘장의 투명 여백과 비대칭 장식을 고려한 중심 보정과 지름.
	const OFFSETS := [Vector2(0,.048),Vector2(.022,.033),Vector2(-.006,-.028),Vector2(0,.011),Vector2(0,-.014)]
	const SIZES := [107,95,90,93,110]
	var offset: Vector2 = OFFSETS[idx]
	var reveal := smoothstep(.40,.63,t)
	var boom := ResultFx.pulse((t-.48)/.36)
	var icon_size := lerpf(86.0,float(SIZES[idx]),reveal)+8*boom
	var zoom := maxf(.001,vis)
	p.xf=base.translated_local(center*(1-zoom)).scaled_local(Vector2.ONE*zoom)
	p.reset()
	_promotion_rays(center,184,t,.85)
	for i in 2:
		var r := 71.0+i*6.0+3*boom
		draw_arc(center,r,-PI/2+t*1.5,PI*1.5+t*1.5,80,Color("ffe471",.85-i*.44),2,true)
	draw_circle(center,66,Color("ffab1b"))
	draw_circle(center,62,Color("fff2aa"))
	draw_circle(center,57,Color("fff9df"))
	p.text("티어 승급!" if ko else "Tier up!",35,27,284,30,Finish.Sun,0,3)
	var text1 := name0 if t<.48 else name1
	_promotion_ribbon(p,212,193,44,text1,30)
	p.text(name0+"  →  "+name1+"    "+UiKit.commas(before+delta)+("점" if ko else " pts"),28,252,298,17,Color.WHITE)
	var flip := absf(1-2*smoothstep(.34,.62,t))
	var factor := maxf(.001,flip)
	p.xf=base.translated_local(center).scaled_local(Vector2(factor,1)*zoom)
	p.reset()
	p.icon(old if t<.48 else new_icon,offset.x*icon_size,offset.y*icon_size,icon_size)
	p.xf=base
	p.reset()
	if flash>0: draw_circle(center,77*flash,Color("fffacc",flash*.92))
	var ring := (t-.48)/.43
	if ring>0 and ring<1: draw_arc(center,60+77*ring,0,TAU,80,Color("fff589",1-ring),4,true)
	for i in 8:
		var v := t*4+i*TAU/8
		var at := Vector2(177+cos(i*TAU/8+.3)*(105+8*sin(v)),126+sin(i*TAU/8+.3)*69)
		if absf(at.x-177)>60:
			p.icon("art_sparkle.png",at.x,at.y,(12+6*sin(v))*vis)



func _has_level_reward() -> bool:
	return not pay.get("levels", []).is_empty() and int(pay.get("level_gold", 0)) > 0


func _has_promotion() -> bool:
	return (not _room or not _receipt.is_empty()) and delta > 0 and _tier_changed()


func _level_time() -> float:
	if not _show_focus or _forfeit or _early or not _has_level_reward():
		return -1.0
	var start := LEVEL_START
	if _has_promotion() and _promotion_at < LEVEL_START:
		start = _promotion_at + PROMOTION_DURATION + CELEBRATION_GAP
	return _t / PACE - start


func _record_time() -> float:
	if not _show_focus or _forfeit or _early or not new_record or _has_level_reward() or _has_promotion():
		return -1.0
	if _room and _receipt.is_empty():
		return -1.0
	return _t / PACE - _record_at


func _celebration_pending() -> bool:
	if not _show_focus or _forfeit or _early:
		return false
	return (_has_promotion() and _t / PACE < _promotion_at + PROMOTION_DURATION) \
			or (_has_level_reward() and _level_time() < LEVEL_DURATION) \
			or (_record_time() >= 0 and _record_time() < RECORD_DURATION)


func _draw_record_ribbon(p: Finish, t: float) -> void:
	var base := p.xf
	var a := smoothstep(0, .21, t) * (1.0 - smoothstep(RECORD_DURATION - .22, RECORD_DURATION, t))
	var hit := ResultFx.pulse((t - .12) / .36)
	var center := Vector2(218, 105).lerp(Vector2(177, 106), a)
	var z := .60 + .40 * a + .028 * hit
	p.xf = base.translated_local(center).scaled_local(Vector2.ONE * z).translated_local(-Vector2(177, 116))
	p.reset()
	_promotion_ribbon(p, 116, 264, 46, "", 21)
	ResultFx.glint(self, Rect2(50, 98, 254, 34), (t - .44) / .64)
	p.icon("art_crown.png", 79, 113 - 3 * hit, 35)
	p.text("신기록!" if Finish.ko() else "Best!", 100, 115, 90, 24)
	p.text(tr("HUD_FLOOR").format({"n":team_floors}), 193, 113, 101, 34)
	for d in [-1, 1]:
		p.icon("art_sparkle.png", 177 + d * 118, 94, 18 * a)
		p.icon("art_sparkle.png", 177 + d * 132, 129, 13 * a)
	p.xf = base
	p.reset()


# 궤적과 표시액에 같은 시계를 사용한다. 낮은 FPS에서 여러 개가 한꺼번에 닿아도 합계는 같다.
static func _coin_variation(i: int) -> float:
	return fmod((i / 2) * .618 + (.11 if i % 2 else 0.0), 1.0)


static func _coin_flight(i: int, t: float) -> float:
	return (t - .17 - .068 * (i / 2)) / (.86 + .2 * _coin_variation(i))


func _level_gold_shown(t: float) -> int:
	var bonus := int(pay.get("level_gold", 0))
	if bonus <= 0 or not _show_focus or _early or _forfeit or not _has_level_reward() or t >= LEVEL_DURATION:
		return bonus
	var landed := 0
	for i in LEVEL_COINS:
		if _coin_flight(i, t) >= 1.0:
			landed += 1
	return roundi(float(bonus) * landed / LEVEL_COINS)


func _draw_level_coins(p: Finish, t: float) -> float:
	var base := p.xf
	var impact := 0.0
	for i in LEVEL_COINS:
		var k := _coin_flight(i, t)
		if k <= 0 or k >= 1.14:
			continue
		var side := -1 if i % 2 == 0 else 1
		if k >= 1:
			var flash := ResultFx.pulse((k - 1) / .14)
			impact = maxf(impact, flash)
			p.icon("art_sparkle.png", 177 + side * 88, 193, 23 * flash)
			continue
		var v := _coin_variation(i)
		var arc := Vector2(52 + 22 * v, 100 + 41 * v)
		var pos := Vector2(177 + side * (45 + 43 * k + arc.x * sin(PI * k)), 142 + 56 * k - arc.y * sin(PI * k))
		var velocity := Vector2(side * (43 + arc.x * PI * cos(PI * k)), 56 - arc.y * PI * cos(PI * k))
		var a := smoothstep(0, .13, k) * (1.0 - .55 * smoothstep(.9, 1, k))
		var spin := .23 + .77 * absf(cos(k * TAU * (1 + v) + i / 2))
		var tail := pos - velocity.normalized() * a * (12 + 13 * v)
		draw_line(tail, pos, Color("ffd141", .66 * a), 3, true)
		if (i / 2) % 2 == 0:
			p.icon("art_sparkle.png", tail.x, tail.y, 10 * a)
		p.xf = base.translated_local(pos).rotated_local(side * (k * 2 + v)).scaled_local(Vector2(spin, 1))
		p.reset()
		p.icon("coin.png", 0, 0, (15 + 12 * v) * a)
		p.xf = base
		p.reset()
	return impact


func _draw_level_reward(p: Finish, t: float, amount: int) -> void:
	var base := p.xf
	var lv := int(pay.levels[-1])
	var a := smoothstep(0, .22, t) * (1.0 - smoothstep(LEVEL_DURATION - .26, LEVEL_DURATION, t))
	var c := Vector2(177, 127)
	var pop := sin(PI * smoothstep(.26, .66, t))
	p.box(3, 3, 348, 328, 23, Color("081442", a * .84))
	var stage := base.translated_local(c * (1 - a)).scaled_local(Vector2.ONE * a)
	p.xf = stage
	p.reset()
	_promotion_rays(c, 181, t, .86)
	var impact := _draw_level_coins(p, t)
	for i in 6:
		var side := -1 if i % 2 == 0 else 1
		var y := 70 + (i / 2) * 53 + 8 * sin(t * 5 + i)
		p.icon("art_sparkle.png", 177 + side * (87 + 16 * (i % 3)), y, 14 + 6 * sin(6 * t + i))
	p.text("레벨업!" if Finish.ko() else "Level up!", 27, 26, 300, 30, Finish.Sun, 0, 3)
	var zoom := .935 * (1 + .13 * pop + .07 * ResultFx.pulse((t - .12) / .27))
	var at := c + Vector2.DOWN * 35 * (1 - smoothstep(0, .38, t))
	var star := stage.translated_local(at).scaled_local(Vector2.ONE * zoom)
	p.xf = star
	p.reset()
	p.icon("star_big.png", 0, 0, 148)
	p.text("LEVEL", -43, -9, 86, 13, Color("774108"))
	var scale_n := (1.0 + .23 * pop) * maxf(.01, smoothstep(.06, .32, t))
	p.xf = star.translated_local(Vector2(0, 13)).scaled_local(Vector2.ONE * scale_n)
	p.text("%02d" % lv, -39, 0, 78, 33, Color("542602"))
	var show_bonus := smoothstep(.29, .54, t)
	if show_bonus > 0:
		var pos := Vector2(177, 219)
		var g := show_bonus * (1 + .07 * ResultFx.pulse((t - .40) / .3))
		p.xf = stage.translated_local(pos * (1 - g)).scaled_local(Vector2.ONE * g)
		p.reset()
		_promotion_ribbon(p, 219, 190, 43, "", 18)
		ResultFx.glint(self, Rect2(106, 201, 142, 31), (t - .55) / .49)
		p.icon("coin.png", 129, 218, 29 + 4 * impact)
		p.text(("+%d 골드" if Finish.ko() else "+%d Gold") % amount, 148, 217, 107, 21)
		p.text("Lv. %d  →  Lv. %d" % [int(pay.levels[0]) - 1, lv], 52, 258, 250, 17, Color.WHITE)
	p.xf = base
	p.reset()


func _standing(p: Finish,f: RefCounted) -> void:
	var ko := Finish.ko()
	if f.is_me: p.box(-159,-19,318,45,13,Color("ffcf32"))
	p.box(-159,-22,318,45,13,Color("fff5bc") if f.is_me else Finish.Ice,2 if f.is_me else 1,Finish.Ink if f.is_me else Color("cce3fa"))
	if f.is_me:
		var focus := _focus_pulse(1.02,0.41)
		if focus>0:
			p.box(-159,-22,318,45,13,Color.TRANSPARENT,3,Color("ffab0a",focus))
	if f.rank<=3 and f.rank>=1 and not _early:
		p.icon("medal%d.png"%f.rank,-137,0,29)
	else:
		p.text(str(f.rank)+("위" if ko else ""),-154,0,34,16)
	p.cat(Vector2(-96,2),24,_skin(f))
	p.text(str(f.nick),-70,0,107,16,Finish.Ink,-1)
	var g := Weapons.parse_gear(f.gear)
	if g[0]!="":
		var tex := Weapons.icon_tex(g[0],g[1])
		if tex: draw_texture_rect(tex,Rect2(40,-12,24,24),false)
	if f.is_ai or f.is_me:
		p.box(68,-10,28,21,10,Finish.Sun if f.is_me else Color("7852de"))
		p.text(tr("BATTLE_ME") if f.is_me else "AI",69,0,26,13,Finish.Ink if f.is_me else Color.WHITE)
	p.text(tr("HUD_FLOOR").format({"n":f.floors}),98,0,51,17,Finish.Ink,1)

func _loot(p: Finish, level_gold: int, xp_total: int) -> void:
	var ko := Finish.ko()
	var wait := _room and _receipt.is_empty()
	var vip := bool(pay.get("vip",false))
	var total := maxi(before+delta,0)
	var gold := int(pay.get("gold",0)) + level_gold
	var xp := int(pay.get("xp",0))
	var sub := ("순위 + 층 보상" if int(pay.get("floor_gold",0))>0 else "순위 보상") if ko else "Reward"
	if level_gold>0: sub = "레벨 보상 포함" if ko else "Incl. level up"
	var rating := tr(Rules.tier_key(total))+" "+UiKit.commas(total)
	if wait: rating = "서버 확인 중" if ko else "Syncing"
	var captions := [rating,sub,"Lv. "+str(Account.level_at(xp_total))]
	if _forfeit:
		captions[1] = "지급 제외" if ko else "Forfeited"
		captions[2] = captions[1]
	for j in 3:
		var x := 69+j*108
		p.box(x-51,171,102,85,14,Color("dceaff"))
		p.box(x-51,168,102,85,14,Finish.Ice,1,Color("a8c9ec"))
		var glow := _focus_pulse(0.34+j*0.105,0.28)
		if glow>0 and not _forfeit and not (j==0 and wait):
			p.box(x-51,168,102,85,14,Color.TRANSPARENT,2,Color("00bdd8",glow))
		var phase := _k(FX_TROPHY+0.25 if j==0 else FX_PAY+0.1,FX_COUNT if j==0 else FX_PAY_COUNT)
		var n := roundi(int([delta,gold,xp][j])*_smooth(phase))
		var word := str(n) if n<0 else "+%d"%n
		if j==0 and wait: word = "···"
		elif j==0 and delta==0 and phase>=1: word = "±0"
		var sz := 21+sin(PI*phase)*6
		if j==2:
			draw_circle(Vector2(x-22,187),sz/2,Finish.Blue)
			p.text("XP",x-33,187,22,12,Color.WHITE)
		else:
			p.icon(Rules.tier_image(Rules.tier_index(total)) if j==0 else "coin.png",x-22,187,sz)
		var title: String = ["평점","골드","경험치"][j] if ko else ["Rating","Gold","XP"][j]
		if vip and j>0: title += " ×2"
		p.text(title,x-8,187,55,15,Finish.Ink,-1)
		p.text(word,x-48,213,96,24,Color("d43a50") if n<0 else Finish.Blue)
		p.text(captions[j],x-48,238,96,13,Finish.Muted)

