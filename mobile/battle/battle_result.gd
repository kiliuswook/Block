extends Control
## 멀티 결과창 (대전·협동 공통) — 딤 + 흰 카드: 내 순위(큰 글자) · 네 명의 순위 줄(얼굴 · 닉네임 · AI · 층수) ·
## 트로피 증감(전 → 후, 등급) · 대전 냥이 카드(얼굴 + `+n` · 이번 주 n/30) · 골드·경험치 · [로비로] [다시 …].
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
## 2026-12-05: 트로피 칸 ↔ 버튼 돌기 사이 70 px (예전엔 돌기가 칸에 닿았다).
## 같은 날 대전 냥이 카드 칸(CARDS_H)을 트로피 칸 아래에 더해 140 px 늘렸다.
const CARD_H := 1530.0  # 2026-12-10 골드·경험치 줄(PAY_H)만큼 늘림
const CARDS_H := 120.0
const PAY_H := 80.0  # 골드 · 경험치 줄 (battle_reward.pay_match)

## 연출 시각 (초, 결과창이 열린 때부터).
const FX_CARD := 0.28  # 카드 튀어나옴
const FX_RANK := 0.25  # 순위 도장 시작 (0.3초 뒤 쾅)
const FX_SUB := 0.62
const FX_ROWS := 0.8  # 첫 줄(꼴찌) 등장
const FX_ROW_STEP := 0.14
const FX_TROPHY := 1.55  # 트로피 칸
const FX_COUNT := 0.85  # 트로피 숫자가 올라가는 시간
const FX_CARDS := 2.85  # 냥이 카드 칸
const FX_PAY := 3.25  # 골드·경험치 줄
const FX_PAY_COUNT := 0.6
const FX_BTNS := 3.9
const FX_END := 4.2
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
var new_record := false  # 협동: 팀 기록이 내 최고 기록
var speed := 1.0  # 연출 속도 — 캡처 시험은 0 으로 멈춰 두고 _t 를 정한다
var _t := 0.0
var _fired := {}  # 한 번만 내는 효과음
var _quiet := false  # 건너뛰기 중 — 효과음을 내지 않고 지난 것으로 친다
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
		lobby_pressed.emit())
	add_child(_lobby)
	_again = Button.new()
	_again.text = tr("BATTLE_AGAIN")
	UiKit.btn_primary(_again, 40)
	_again.pressed.connect(func() -> void:
		Sfx.play("click")
		_auto = 0.0
		again_pressed.emit())
	add_child(_again)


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
	team_floors = int(opts.get("floors", 0))
	new_record = bool(opts.get("record", false))
	_again_word = tr(str(opts.get("again", "BATTLE_AGAIN")))
	_again.text = _again_word
	_auto = float(opts.get("auto_again", 0.0))
	_t = 0.0
	_fired.clear()
	_quiet = false
	visible = true
	_layout()


## 연출을 끝 모습으로 (화면 누름 · 시험).
func skip() -> void:
	if _t >= FX_END:
		return
	_t = FX_END
	_quiet = true
	_cues()
	_quiet = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed)
	if pressed and visible and _t < FX_END:
		skip()
		accept_event()


func card() -> Rect2:
	var s := minf(1.0, minf((size.x - 60.0) / CARD_W, (size.y - 120.0) / CARD_H))
	var w := CARD_W * s
	var h := CARD_H * s
	return Rect2((size.x - w) / 2.0, (size.y - h) / 2.0, w, h)


func _scale() -> float:
	return card().size.x / CARD_W


func _layout() -> void:
	var c := card()
	var s := _scale()
	var bw := (CARD_W - 120.0) / 2.0 * s
	var bh := 130.0 * s
	var y := c.end.y - 50.0 * s - bh
	_lobby.position = Vector2(c.position.x + 40.0 * s, y)
	_lobby.size = Vector2(bw, bh)
	_again.position = Vector2(c.end.x - 40.0 * s - bw, y)
	_again.size = Vector2(bw, bh)
	# 버튼은 연출 끝에 튀어나온다 (그 전엔 누를 수 없다 — 화면 누름은 건너뛰기)
	var k := _back(_k(FX_BTNS, 0.3))
	for b: Button in [_lobby, _again]:
		_fit_btn(b)
		b.visible = _t >= FX_BTNS
		b.pivot_offset = b.size / 2.0
		b.scale = Vector2.ONE * maxf(k, 0.01)


func _process(delta_t: float) -> void:
	if visible:
		_t += delta_t * speed
		_cues()
		if _auto > 0.0 and _t >= FX_BTNS and speed > 0.0:
			_auto -= delta_t
			_again.text = "%s (%d)" % [_again_word, maxi(int(ceil(_auto)), 0)]
			_fit_btn(_again)
			if _auto <= 0.0:
				_auto = 0.0
				again_pressed.emit()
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
	_cue("rank", FX_RANK + 0.3, "impact" if my_rank > 1 else "record")
	for j in rows.size():
		_cue("row%d" % j, FX_ROWS + j * FX_ROW_STEP, "click", 0.9 + 0.1 * j)
	_cue("trophy", FX_TROPHY, "reveal")
	_cue("delta", FX_TROPHY + 0.25 + FX_COUNT, "milestone" if delta > 0 else "puff")
	if _tier_changed():
		_cue("tier", FX_TROPHY + 0.35 + FX_COUNT, "record")
	_cue("cards", FX_CARDS, "capsule")
	if bool(cards.get("grade_up", false)):
		_cue("grade", FX_CARDS + 0.2, "record")
	_cue("pay", FX_PAY + 0.1, "gold")
	_cue("pay_end", FX_PAY + 0.1 + FX_PAY_COUNT, "coin")
	# 냥이 목소리 (voice.md 3절) — 1등·트로피 등급 오름·팀 신기록이면 승리, 아니면 아쉬움 / 새 냥이 합류면 획득
	_voice("cheer", FX_SUB, "win" if my_rank == 1 or new_record or (delta > 0 and _tier_changed()) else "lose",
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
	UiKit.round_rect(self, Rect2(0.0, 0.0, CARD_W, CARD_H), UiKit.WHITE, 44)
	if my_rank == 1:
		_draw_confetti()  # 순위 줄·칸 뒤로 떨어진다 (글자를 덮지 않게)
		draw_set_transform_matrix(base)
	_draw_title(base)
	# 순위 줄 — 꼴찌부터 1등까지 하나씩 튀어나온다
	var top := 280.0
	var rh := 118.0
	var n := rows.size()
	for i in n:
		var at := FX_ROWS + (n - 1 - i) * FX_ROW_STEP
		var k := _k(at, 0.26)
		if k <= 0.0:
			continue
		var r := Rect2(40.0, top + i * (rh + 12.0), CARD_W - 80.0, rh)
		_push(base, r.get_center(), lerpf(0.55, 1.0, _back(k)))
		_draw_row(rows[i], r, i)
	draw_set_transform_matrix(base)
	# 트로피
	var ty := top + 4 * (rh + 12.0) + 20.0
	var box := Rect2(40.0, ty, CARD_W - 80.0, 200.0)
	if _t >= FX_TROPHY:
		_push(base, box.get_center(), lerpf(0.6, 1.0, _back(_k(FX_TROPHY, 0.3))))
		_draw_trophy(base, box)
	var cbox := Rect2(40.0, box.end.y + 20.0, CARD_W - 80.0, CARDS_H)
	if _t >= FX_CARDS:
		_push(base, cbox.get_center(), lerpf(0.6, 1.0, _back(_k(FX_CARDS, 0.3))))
		_draw_cards(base, cbox)
	var pbox := Rect2(40.0, cbox.end.y + 16.0, CARD_W - 80.0, PAY_H)
	if _t >= FX_PAY:
		_push(base, pbox.get_center(), lerpf(0.6, 1.0, _back(_k(FX_PAY, 0.28))))
		_draw_pay(base, pbox)
	draw_set_transform(Vector2.ZERO)


## 내 순위 도장 (크게 내려와 쾅) + 둘째 줄.
func _draw_title(base: Transform2D) -> void:
	var title := tr("BATTLE_RANK").format({"n": my_rank})
	var col: Color = [UiKit.GOLD, UiKit.GOLD, Color("9aa7b8"), Color("c98a55"), UiKit.MUTED][clampi(my_rank, 0, 4)]
	var k := _k(FX_RANK, 0.3)
	if k > 0.0:
		var pivot := Vector2(CARD_W / 2.0, 120.0)
		var sc := lerpf(2.6, 1.0, k * k)  # 커다랗게 시작해 빨라지며 내려앉는다
		var land := _k(FX_RANK + 0.3, 0.18)  # 쾅 — 찌그러졌다 돌아옴
		if land > 0.0 and land < 1.0:
			sc *= 1.0 + sin(land * PI) * 0.12
		_push(base, pivot, sc)
		UiKit.center_text_outlined(self, title, 170.0, CARD_W - 80.0, 130, col, 40.0, 14, UiKit.font_black())
		draw_set_transform_matrix(base)
		if my_rank == 1:
			_burst(Vector2(CARD_W / 2.0, 110.0), FX_RANK + 0.3, 10, 300.0, 58.0, 0.7)
			_crown(base, Vector2(CARD_W / 2.0 - 175.0, 70.0))
	var sk := _k(FX_SUB, 0.22)
	if sk <= 0.0:
		return
	_push(base, Vector2(CARD_W / 2.0, 225.0), lerpf(0.4, 1.0, _back(sk)))
	var sub := tr("BATTLE_RESULT_SUB_%d" % clampi(my_rank, 1, 4))
	var sub_col := UiKit.MUTED
	if coop:
		# 협동 — 팀 기록 층수 (신기록이면 금색 + 신기록 문구)
		sub = tr("COOP_STAT_TEAM") + " " + tr("HUD_FLOOR").format({"n": team_floors})
		if new_record:
			sub += "  " + tr("POP_NEW_RECORD")
			sub_col = UiKit.GOLD_DEEP
	UiKit.center_text(self, sub, 236.0, CARD_W - 80.0, 34, sub_col, 40.0, true)
	draw_set_transform_matrix(base)


## 1등 왕관 — 도장 왼쪽 위에 비스듬히 얹힌다.
func _crown(base: Transform2D, at: Vector2) -> void:
	var k := _k(FX_RANK + 0.42, 0.3)
	if k <= 0.0 or UiKit.tex("art_crown.png") == null:
		return
	draw_set_transform_matrix(base * Transform2D(-0.35, Vector2.ONE * lerpf(0.2, 1.0, _back(k)), 0.0, at))
	UiKit.draw_tex(self, "art_crown.png", Rect2(-48.0, -48.0, 96.0, 96.0))
	draw_set_transform_matrix(base)


func _draw_row(f: RefCounted, r: Rect2, i: int) -> void:
	var mine: bool = f.is_me
	UiKit.round_rect(self, r, UiKit.TRAY if mine else UiKit.PANEL, 24)
	if mine:
		# 줄이 다 나온 뒤 내 줄 테가 두 번 반짝이고, 그다음엔 숨 쉬듯 은은하게
		var after := FX_ROWS + rows.size() * FX_ROW_STEP + 0.1
		var glow := 0.0
		if _t >= after:
			var g := _t - after
			glow = absf(sin(g * PI * 2.5)) if g < 0.8 else 0.25 + 0.25 * sin(g * 3.0)
		var w := 4 + int(round(glow * 5.0))
		UiKit.round_rect_outline(self, r, Color(0, 0, 0, 0), 24, w, UiKit.YELLOW_DEEP.lerp(UiKit.YELLOW, glow))
	var rk: int = f.rank if f.rank > 0 else i + 1
	UiKit.text(self, str(rk), Vector2(r.position.x + 52.0, r.get_center().y + 22.0), 60, UiKit.TEXT, true, 1)
	var fc := Vector2(r.position.x + 150.0, r.get_center().y)
	draw_circle(fc, 54.0, UiKit.INK)
	draw_circle(fc, 50.0, Color("959595"))
	Player.paint_cat(self, fc + Vector2(0.0, 8.0), 62.0, 0.0, f.alive or rk == 1, false, _skin(f))
	# 든 장비 (2026-12-14 원더 "다른 유저의 장비 아이템도 모습에 보이도록") — 판 위 냥이와 같은 자세, 이름 앞까지만
	var g: Array = Weapons.parse_gear(f.get("gear"))
	if g[0] != "":
		Player.paint_held(self, fc + Vector2(0.0, 8.0), 31.0, g[0], g[1], 1.0, 0.0, _pushed, HELD_UI)
		draw_set_transform_matrix(_pushed)
	var nx := fc.x + 72.0
	if f.is_ai:
		UiKit.pill(self, "AI", Vector2(r.end.x - 230.0, r.position.y + 18.0), 34.0, 22,
				UiKit.WHITE, UiKit.PURPLE, true, 10.0)
	UiKit.text(self, f.nick, Vector2(nx, r.position.y + 50.0), 36, UiKit.TEXT, true, 0,
			r.end.x - 250.0 - nx)
	UiKit.text(self, tr("HUD_FLOOR").format({"n": f.floors}), Vector2(nx, r.position.y + 96.0), 30,
			UiKit.ORANGE_DEEP, true)  # 무한의 계단 우물 — 층수 (2026-12-09)
	var why := tr("BATTLE_OUT") if not f.alive and rk > 1 else ""
	UiKit.text(self, why, Vector2(r.end.x - 24.0, r.position.y + 96.0), 26, UiKit.MUTED, true, 2)
	if mine:
		UiKit.text(self, tr("BATTLE_ME"), Vector2(r.end.x - 24.0, r.position.y + 54.0), 28,
				UiKit.YELLOW_DEEP, true, 2)


## 트로피 칸: 등급 그림 · 숫자(올라감) · 증감 도장 · 등급 이름(바뀌면 튀김 + 반짝이).
func _draw_trophy(base: Transform2D, box: Rect2) -> void:
	UiKit.round_rect_outline(self, box, UiKit.CARD_SKY, 28, 4, UiKit.BLUE_DEEP)
	var count_at := FX_TROPHY + 0.25
	var k := _smooth(_k(count_at, FX_COUNT))
	var now := before + int(round(delta * k))
	var after := maxi(before + delta, 0)
	var changed := _tier_changed()
	var tier_at := count_at + FX_COUNT + 0.1
	var shown_tier := Rules.tier_index(after) if (not changed or _t >= tier_at) else Rules.tier_index(before)
	var ic := Vector2(box.position.x + 90.0, box.get_center().y)
	var bump := 1.0
	if changed and _t >= tier_at:
		bump = lerpf(1.6, 1.0, _back(_k(tier_at, 0.35)))
	draw_set_transform_matrix(base * Transform2D(0.0, Vector2(bump, bump), 0.0, ic))
	_trophy_icon(Vector2.ZERO, 52.0, shown_tier)
	draw_set_transform_matrix(base * Transform2D(0.0, Vector2.ONE * lerpf(0.6, 1.0, _back(_k(FX_TROPHY, 0.3))),
			0.0, box.get_center()) * Transform2D(0.0, Vector2.ONE, 0.0, -box.get_center()))
	UiKit.text(self, UiKit.commas(now), Vector2(box.position.x + 170.0, box.position.y + 102.0), 66,
			UiKit.TEXT, true)
	# 증감 — 숫자가 다 오르면 도장처럼 쾅
	var dk := _k(count_at + FX_COUNT, 0.25)
	if dk > 0.0:
		var dtxt := ("+%d" % delta) if delta >= 0 else str(delta)
		var dc := Vector2(box.end.x - 90.0, box.position.y + 80.0)
		var keep := base * Transform2D(0.0, Vector2.ONE * lerpf(0.6, 1.0, _back(_k(FX_TROPHY, 0.3))),
				0.0, box.get_center()) * Transform2D(0.0, Vector2.ONE, 0.0, -box.get_center())
		draw_set_transform_matrix(keep * Transform2D(0.0, Vector2.ONE * lerpf(2.2, 1.0, dk * dk), 0.0, dc)
				* Transform2D(0.0, Vector2.ONE, 0.0, -dc))
		UiKit.text(self, dtxt, Vector2(box.end.x - 36.0, box.position.y + 100.0), 60,
				UiKit.GREEN_DEEP if delta >= 0 else UiKit.RED, true, 2)
		draw_set_transform_matrix(keep)
	var tier := tr(Rules.tier_key(after))
	if changed and _t >= tier_at:
		tier = tr("BATTLE_TIER_CHANGED").format({"tier": tier})
		_burst(ic, tier_at, 8, 150.0, 40.0, 0.6)
	elif changed:
		tier = tr(Rules.tier_key(before))
	var tier_pts := after if (not changed or _t >= tier_at) else before
	UiKit.text(self, tier, Vector2(box.position.x + 170.0, box.position.y + 160.0), 32,
			Rules.tier_color(tier_pts).darkened(0.35), true, 0, box.size.x - 220.0)


## 골드 · 경험치 줄: 왼쪽 코인 `+60` | 오른쪽 `경험치 +60` (레벨이 오르면 `Lv.9`). 숫자가 0 부터 올라간다.
func _draw_pay(base: Transform2D, box: Rect2) -> void:
	UiKit.round_rect(self, box, UiKit.PANEL, 22)
	var cy := box.get_center().y
	var k := _smooth(_k(FX_PAY + 0.1, FX_PAY_COUNT))
	var g := int(pay.get("gold", 0)) + int(pay.get("level_gold", 0))
	var coin_c := Vector2(box.position.x + 50.0, cy)
	var cb := 1.0 + 0.25 * sin(clampf((_t - FX_PAY - 0.1) / FX_PAY_COUNT, 0.0, 1.0) * PI * 3.0) \
			* (1.0 - k)
	draw_set_transform_matrix(base * Transform2D(0.0, Vector2(cb, cb), 0.0, coin_c))
	UiKit.draw_tex(self, "coin.png", Rect2(-26.0, -26.0, 52.0, 52.0))
	draw_set_transform_matrix(base * Transform2D(0.0, Vector2.ONE * lerpf(0.6, 1.0, _back(_k(FX_PAY, 0.28))),
			0.0, box.get_center()) * Transform2D(0.0, Vector2.ONE, 0.0, -box.get_center()))
	UiKit.text(self, tr("HUD_EARNED").format({"gold": UiKit.commas(int(round(g * k)))}),
			Vector2(box.position.x + 90.0, cy + 13.0), 34, UiKit.GOLD_DEEP, true)
	if bool(pay.get("vip", false)):  # VIP 골드·경험치 2배 (2026-12-10 원더) — 숫자 다음 보라 알약
		var gx := box.position.x + 90.0 + UiKit.text_width(tr("HUD_EARNED").format({"gold": UiKit.commas(g)}),
				34, true) + 14.0
		UiKit.pill(self, tr("BM_VIP") + " ×2", Vector2(gx, cy - 19.0), 38.0, 22, UiKit.WHITE, UiKit.PURPLE,
				true, 12.0)
	var xl := tr("HUD_XP_EARNED").format({"xp": int(round(int(pay.get("xp", 0)) * k))})
	var lv: Array = pay.get("levels", [])
	var xr := box.end.x - 28.0
	if not lv.is_empty() and k >= 1.0:
		xl += "   Lv.%d" % int(lv[-1])
		# 레벨업 행동력 (2026-12-14, Bm.ENERGY_LEVELUP × 오른 레벨) — 줄 오른쪽 끝에 번개 그림 + `+5`
		var en := "+%d" % (Bm.ENERGY_LEVELUP * lv.size())
		var ew := UiKit.text_width(en, 34, true)
		UiKit.text(self, en, Vector2(xr, cy + 13.0), 34, UiKit.GREEN_DEEP, true, 2)
		UiKit.draw_tex(self, "art_energy.png", Rect2(xr - ew - 50.0, cy - 23.0, 46.0, 46.0))
		xr -= ew + 50.0 + 14.0
	UiKit.text(self, xl, Vector2(xr, cy + 13.0), 34, UiKit.BLUE_DEEP, true, 2)
	draw_set_transform_matrix(base)
	if g > 0:
		_coins(coin_c, FX_PAY + 0.1)


## 대전 냥이 카드 칸: 냥이 얼굴 · 이름 · 한 줄 안내 | `+n` · `이번 주 카드 n/30`.
func _draw_cards(base: Transform2D, box: Rect2) -> void:
	var cat := str(cards.get("cat", GameState.battle_cat()))
	if cat == "":
		return
	var local := base * Transform2D(0.0, Vector2.ONE * lerpf(0.6, 1.0, _back(_k(FX_CARDS, 0.3))), 0.0,
			box.get_center()) * Transform2D(0.0, Vector2.ONE, 0.0, -box.get_center())
	UiKit.round_rect(self, box, Color("fff6d6"), 28)
	UiKit.round_rect_outline(self, box, Color(0, 0, 0, 0), 28, 4, UiKit.YELLOW_DEEP)
	var fc := Vector2(box.position.x + 70.0, box.get_center().y)
	draw_circle(fc, 54.0, UiKit.INK)
	draw_circle(fc, 50.0, UiKit.WHITE)
	if not _skins.has("_card"):
		_skins["_card"] = GameState.cat_skin(cat)
	Player.paint_cat(self, fc + Vector2(0.0, 8.0), 62.0, 0.0, true, false, _skins["_card"])
	var n := int(cards.get("n", 0))
	var x := fc.x + 72.0
	var name_w := box.end.x - 250.0 - x
	UiKit.text(self, tr("BATTLE_CAT_WEEK") + " · " + tr(str(GameState.get_cat(cat).name)),
			Vector2(x, box.position.y + 48.0), 28, UiKit.TEXT, true, 0, name_w)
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
	UiKit.text(self, note, Vector2(x, box.position.y + 92.0), 26, note_col, true, 0, name_w)
	# `+n` 은 칸이 나온 뒤 한 박자 늦게 튀어나온다
	var nk := _k(FX_CARDS + 0.15, 0.3)
	var nc := Vector2(box.end.x - 60.0, box.position.y + 42.0)
	draw_set_transform_matrix(local * Transform2D(0.0, Vector2.ONE * maxf(_back(nk), 0.01), 0.0, nc)
			* Transform2D(0.0, Vector2.ONE, 0.0, -nc))
	UiKit.text(self, "+%d" % n, Vector2(box.end.x - 28.0, box.position.y + 58.0), 54,
			UiKit.ORANGE_DEEP if n > 0 else UiKit.MUTED, true, 2)
	draw_set_transform_matrix(local)
	var wk := int(cards.get("week_cards", Reward.week_cards()))
	UiKit.text(self, tr("BATTLE_CARDS_WEEK").format({"n": wk, "max": Reward.WEEK_CAP}),
			Vector2(box.end.x - 28.0, box.position.y + 96.0), 22, UiKit.MUTED, true, 2, 230.0)
	draw_set_transform_matrix(base)
	if grade_up:
		_burst(fc, FX_CARDS + 0.2, 8, 130.0, 36.0, 0.6)
	elif n > 0:
		_burst(nc, FX_CARDS + 0.15, 6, 90.0, 26.0, 0.45)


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
func _draw_confetti() -> void:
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
		var y := -40.0 + k * (CARD_H * 0.75)
		var sz := 26.0 + 18.0 * h2
		var col: Color = CONFETTI_COLS[j % CONFETTI_COLS.size()]
		col.a = 1.0 - pow(k, 4.0)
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
