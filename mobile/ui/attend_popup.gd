extends "res://core/scripts/bm_popup.gd"
## 출석체크 팝업 (2026-12-14 원더, docs/systems/attendance.md) — 하루 첫 접속에 로비가 띄우고(title_mobile
## `_maybe_attend()`), 상점 `출석체크` 카드로도 다시 연다. 열면 바로 출석(Bm.attend_check) — 오늘 칸에 체크가 찍힌다.
## 위 띠(달력 그림 · 연속 n일째) · 7일 칸(4 + 3, 7일째는 두 칸 폭 선물) · 보너스 주사위 판(광고 → 굴림 → 캔 3~10)
## · 아래 [확인]. 간격은 docs/art/ui_spacing.md (안쪽 여백 PAD, 칸 사이 GAP). class_name 없음 — preload.

## 받은 뒤 지갑·알림 점을 맞추라고 로비에 알린다.
signal rewarded
## VIP 띠의 [VIP 보기] — 로비가 상점 탭(VIP 카드)으로 간다.
signal vip_pressed

const HEAD_H := 120.0  # 위 띠
const GRID_Y := 140.0
const GAP := 16.0  # 칸 사이
const SLOT_H := 210.0
const PAD := 18.0  # 칸·판 안쪽 여백
## VIP 출석 보상 띠 (2026-12-20 원더 "VIP 출석체크 보상이 다르다는 점 강조") — 7일 칸과 주사위 판 사이
const VIP_Y := 600.0
const VIP_H := 176.0  # 2026-12-25 UI/UX 2차: 96 → 176 — 위·아래 줄을 줄이지 않고 두 줄까지(화면 26·31 px 였다)
const VIP_HEAD := 70.0  # VIP 띠 위 줄(제목 한 줄, 띠 폭 다 씀) 높이 — 그 아래 왼쪽 설명 · 오른쪽 [VIP 보기]
const VIP_FACE := Color("7a2bd9")
const VIP_GOLD := Color("ffd84a")
const VIP_BTN_W := 264.0  # 2026-12-25 UI/UX 196 → 236 (글자가 칸에 맞춰 29 px 로 줄었다)
const DICE_Y := 800.0  # 주사위 판 위 (VIP 띠가 들어오며 608 → 720, 12-25 띠 +80 → 800)
const DICE_H := 540.0
const DICE_D := 200.0  # 주사위 그림 크기 (12-25 5차 73: 236 → 200 — 아래 '캔 +n개' 가 [오늘 주사위 끝] 버튼에 가렸다)
const BTN_H := 92.0
## art_dice.png 의 빈 앞면 (그림 크기에 대한 비율) — 눈 숫자를 여기 쓴다.
const FACE_C := Vector2(0.41, 0.586)
const FACE_K := 0.56
const ROLL_TIME := 1.4  # 굴러가는 시간
const POP_TIME := 0.35  # 멈춘 뒤 튀는 시간
const STAMP_DELAY := 0.25
const STAMP_TIME := 0.35
const DONE_BG := Color("e6f6d2")
const TODAY_BG := Color("fff6c4")
const HEAD_BG := Color("fff8d6")
const BONUS_BG := Color("ffe9f0")
const FUTURE_BG := Color("fffaf0")  # 흰색(WHITE)은 블록 스킨 카드로 그려져 테가 튀어나온다

var _band: Control
var _grid: Control
## 방금 받은 캔 수와 날아갈 출발점 (2026-12-25 UI/UX 2차, ui_motion.md REWARD) — rewarded 를 받는 쪽이 읽어
## 위 바 캔 알약으로 날린다.
var got_cans := 0
var got_from := Vector2.ZERO
var _dice_box: Control
var _dice_btn: Button
var _vip_band: Control
var _vip_btn: Button
var _ok: Button
var _stamp_t := -1.0  # 오늘 칸 체크 찍기 연출 (−1 = 없음)
var _roll_t := -1.0  # 주사위 굴림 연출 (−1 = 없음)
var _roll_n := 0  # 이번에 나온 눈
var _shown := 0  # 지금 앞면에 보이는 눈 (0 = ?)
var _flip_at := 0.0
var _got := 0  # 오늘 굴려 받은 캔 (이 팝업이 열려 있는 동안)


func _card_size() -> Vector2:
	return Vector2(900.0, 1612.0 - _vip_gap() - _dice_gap())  # 12-20 VIP 띠 +112, 12-25 +80


## VIP 를 살 수 없는 판(CrazyGames 웹 빌드 등 — 결제 꺼짐)에서는 VIP 띠를 통째로 빼고 그만큼 줄인다.
func _vip_gap() -> float:
	return 0.0 if Bm.iap_on() or Bm.vip_on() else DICE_Y - 608.0


## 보너스 주사위는 광고 보상이라 광고가 꺼진 판(CrazyGames 기본 출시)에서는 판째 뺀다 — `오늘 굴림` 으로 남겨 두면 굴린 적 없는데 끝난 것처럼 보였다.
func _dice_gap() -> float:
	return 0.0 if Bm.ads_on() or Bm.vip_on() else DICE_H + (DICE_Y - VIP_Y - VIP_H)


func _ready() -> void:
	super()
	_fit_rim()
	_set_title(tr("ATTEND_TITLE"))
	# 확인 하나로 닫는 창 — ✕ 를 겹쳐 두지 않는다. 바깥을 눌러도 닫힌다 (2026-12-19 UI/UX 2차 2단계)
	_close_btn.visible = false
	var w := _body.size.x
	_band = _plate(Rect2(0.0, 0.0, w, HEAD_H), _draw_head)
	_grid = _plate(Rect2(0.0, GRID_Y, w, SLOT_H * 2.0 + GAP), _draw_grid)
	_vip_band = _plate(Rect2(0.0, VIP_Y, w, VIP_H), _draw_vip_band)
	_vip_btn = Button.new()
	_vip_btn.text = tr("ATTEND_VIP_GO")
	_vip_btn.size = Vector2(VIP_BTN_W, VIP_H - VIP_HEAD - PAD)  # 위 줄(제목) 아래 오른쪽 (2026-12-25 2차)
	_vip_btn.set_meta("no_lift", true)  # 띠 안 작은 버튼 — 주 버튼 키우기(UiKit._lift_main_btn)에서 뺀다
	UiKit.grow_hit(_vip_btn, 120.0, 36.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	_vip_btn.position = Vector2(w - PAD - VIP_BTN_W, VIP_Y + VIP_HEAD)
	_vip_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(_vip_btn, 26)  # 버튼 색 규칙 (12-25 UI/UX 4차 64): VIP 보러 가기 = 흰색
	_vip_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		close()
		vip_pressed.emit())
	_body.add_child(_vip_btn)
	_vip_band.visible = _vip_gap() == 0.0
	var dice_y := DICE_Y - _vip_gap()
	_dice_box = _plate(Rect2(0.0, dice_y, w, DICE_H), _draw_dice_box)
	_dice_btn = BmUi.ad_button(30)
	_dice_btn.size = Vector2(560.0, BTN_H)
	_dice_btn.position = Vector2((w - 560.0) / 2.0, dice_y + DICE_H - PAD - BTN_H)
	_dice_btn.pressed.connect(_on_dice)
	_dice_btn.set_meta("main_btn", true)  # 글자를 그려 쓰는 주 버튼 — 화면 120 px 까지 키운다 (UiKit._lift_main_btn)
	_dice_box.visible = _dice_gap() == 0.0
	_dice_btn.visible = _dice_box.visible
	_body.add_child(_dice_btn)
	_ok = Button.new()
	_ok.text = tr("ATTEND_OK")
	_ok.size = Vector2(w, BTN_H)
	_ok.position = Vector2(0.0, _body.size.y - BTN_H)
	_ok.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(_ok, 34)
	_ok.pressed.connect(close)
	_body.add_child(_ok)
	Bm.changed.connect(func() -> void:
		if visible:
			_refresh())


const BmUi := preload("res://core/scripts/bm_ui.gd")


## 카드가 길어 낮고 넓은 화면(태블릿)에서는 블록 테(card_rim — 카드 바깥으로 나간다)가 화면 위로 잘렸다.
## 테까지 넣어 화면에 들어가게 줄이고, 위 테가 더 두꺼운 만큼 아래로 내린다 (docs/art/ui_spacing.md 3절).
func _fit_rim() -> void:
	var rim := UiKit.card_rim()
	var vp := ScreenFit.ui_size(self)
	var sa := ScreenFit.safe(self)
	var sz := _card_size()
	var k := minf((vp.x - 40.0) / (sz.x + rim[0] + rim[2]), (vp.y - sa.x - sa.y - 40.0) / (sz.y + rim[1] + rim[3]))
	if k < _card.scale.x:
		_card.scale = Vector2.ONE * k
	_card.position.y += (rim[1] - rim[3]) / 2.0 * _card.scale.y


## 연다 — 오늘 처음이면 그 자리에서 출석한다(캔이 들어오고 오늘 칸에 체크가 찍힌다).
func open() -> void:
	_roll_t = -1.0
	_shown = 0
	_got = 0
	var r := Bm.attend_check()
	_stamp_t = 0.0 if not r.is_empty() else -1.0
	if not r.is_empty():
		Sfx.play("record")
		got_cans = int(r.get("cans", 0)) + (int(Bm.ATTEND_BONUS.get("cans", 0)) if bool(r.get("bonus", false)) else 0)
		got_from = _grid.get_global_rect().get_center()
		rewarded.emit()
	_refresh()
	_show()


func _refresh() -> void:
	_band.queue_redraw()
	_grid.queue_redraw()
	_dice_box.queue_redraw()
	_vip_band.queue_redraw()
	_vip_btn.visible = not Bm.vip_on() and Bm.iap_on()
	var amount := "%d~%d" % [Bm.DICE_MIN, Bm.dice_max()]
	if _roll_t >= 0.0:
		BmUi.set_ad_button(_dice_btn, tr("ATTEND_DICE_ROLLING"), "", "", BmUi.DONE, false)
	elif _got > 0 or (Bm.attend_done() and not Bm.offered(Bm.ATTEND_DICE)):
		BmUi.set_ad_button(_dice_btn, tr("ATTEND_DICE_DONE"), "", "", BmUi.DONE, false)
	elif not Bm.dice_left():
		BmUi.set_ad_button(_dice_btn, tr("ATTEND_DICE_BTN"), "can", amount, BmUi.DONE, false)
	else:
		BmUi.set_ad_button(_dice_btn, tr("ATTEND_DICE_BTN"), "can", amount,
				BmUi.READY if Bm.ad_ready(Bm.ATTEND_DICE) else BmUi.WAIT, not Bm.vip_on())


func _process(delta: float) -> void:
	if not visible:
		return
	if _stamp_t >= 0.0:
		_stamp_t += delta
		_grid.queue_redraw()
		if _stamp_t > STAMP_DELAY + STAMP_TIME:
			_stamp_t = -1.0
	if _roll_t >= 0.0:
		_roll_t += delta
		if _roll_t < ROLL_TIME:
			# 처음엔 빠르게, 멈출수록 느리게 눈이 바뀐다.
			if _roll_t >= _flip_at:
				var nxt := _shown
				while nxt == _shown:
					nxt = randi_range(Bm.DICE_MIN, Bm.dice_max())
				_shown = nxt
				Sfx.play("click")
				_flip_at = _roll_t + lerpf(0.05, 0.22, _roll_t / ROLL_TIME)
		elif _shown != _roll_n or _got == 0:
			_shown = _roll_n
			_got = _roll_n
			Sfx.play("record")
			got_cans = _roll_n
			got_from = _dice_box.get_global_rect().get_center()
			rewarded.emit()
			_refresh()
		if _roll_t > ROLL_TIME + POP_TIME:
			_roll_t = -1.0
			_refresh()
		_dice_box.queue_redraw()


## 주사위 — 광고(VIP 는 바로)를 보고 나서 눈을 정하고 굴리는 연출을 튼다. 캔은 Bm 이 이미 넣었다.
func _on_dice() -> void:
	if _roll_t >= 0.0 or Bm.busy:
		return
	Sfx.play("click")
	var n: int = await Bm.claim_dice()
	if not is_inside_tree():
		return
	if n <= 0:
		_toast(Bm.fail_text(true))
		_refresh()
		return
	_roll_n = n
	_roll_t = 0.0
	_flip_at = 0.0
	_refresh()


func _toast(s: String) -> void:
	_dice_box.set_meta("note", s)
	_dice_box.queue_redraw()


# --- 그리기 ----------------------------------------------------------------------


## 위 띠: 달력 그림 · `연속 출석 n일째` · 7일째 선물 안내.
func _draw_head(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, HEAD_H), HEAD_BG, 20)
	var d := HEAD_H - PAD
	UiKit.draw_tex(ci, "art_attend.png", Rect2(PAD, PAD / 2.0, d, d))
	var x := PAD + d + 18.0
	var room := w - x - PAD
	var day := Bm.attend_streak()
	UiKit.text(ci, tr("ATTEND_STREAK").format({"n": day}), Vector2(x, PAD + 34.0), 32, UiKit.BROWN, true, 0, room)
	var left := Bm.ATTEND_CYCLE - day
	var sub := tr("ATTEND_BONUS_TODAY") if left == 0 and Bm.attend_done() \
			else tr("ATTEND_BONUS_LEFT").format({"n": maxi(left, 1)})
	UiKit.text(ci, sub, Vector2(x, HEAD_H - PAD - 6.0), 21, UiKit.MUTED, true, 0, room)


func _slot_rect(i: int) -> Rect2:
	var w := _grid.size.x
	var sw := (w - GAP * 3.0) / 4.0
	if i < 4:
		return Rect2(i * (sw + GAP), 0.0, sw, SLOT_H)
	var y := SLOT_H + GAP
	if i == 6:
		return Rect2(2.0 * (sw + GAP), y, sw * 2.0 + GAP, SLOT_H)
	return Rect2((i - 4) * (sw + GAP), y, sw, SLOT_H)


## 7일 칸 — 지난 칸은 초록 + 체크, 오늘 칸은 노란 테, 7일째는 두 칸 폭 선물(덤).
func _draw_grid(ci: Control) -> void:
	var day := Bm.attend_streak()
	var done_today := Bm.attend_done()
	for i in Bm.ATTEND_CYCLE:
		var n := i + 1
		var r := _slot_rect(i)
		var past := n < day or (n == day and done_today)
		var today := n == day
		var bg := DONE_BG if past else (TODAY_BG if today else FUTURE_BG)
		if n == Bm.ATTEND_CYCLE and not past:
			bg = BONUS_BG
		UiKit.round_rect_outline(ci, r, bg, 20, 4 if today else 3,
				UiKit.YELLOW_DEEP if today else Color(UiKit.INK, 0.22))
		UiKit.text(ci, tr("ATTEND_DAY").format({"n": n}), Vector2(r.position.x + PAD, r.position.y + PAD + 24.0),
				24, UiKit.BROWN if today else UiKit.TEXT, true, 0, r.size.x - PAD * 2.0)
		if n == Bm.ATTEND_CYCLE:
			_draw_bonus_slot(ci, r)
		else:
			var c := Vector2(r.get_center().x, r.position.y + 112.0)
			UiKit.can_icon(ci, c, 82.0)
			UiKit.text(ci, "x%d" % Bm.attend_cans(), Vector2(r.get_center().x, r.end.y - PAD - 4.0), 26,
					Color("561c9e") if Bm.vip_on() else UiKit.TEXT, true, 1)  # VIP 는 보라 x10 — 글자는 진한 보라(대비 4.5:1↑, 4차 62)
		if past:
			_draw_check(ci, r, n == day and _stamp_t >= 0.0)


## 7일째 칸: 왼쪽 선물 상자, 오른쪽 덤 두 줄(캔 · 행동력) + 출석 캔 한 줄.
func _draw_bonus_slot(ci: Control, r: Rect2) -> void:
	var gd := 118.0
	UiKit.draw_tex(ci, "gift.png", Rect2(r.position.x + PAD, r.position.y + 66.0, gd, gd))
	var x := r.position.x + PAD + gd + 22.0
	var room := r.end.x - x - PAD
	var y := r.position.y + 80.0
	UiKit.can_icon(ci, Vector2(x + 22.0, y), 44.0)
	UiKit.text(ci, "x%d" % int(Bm.ATTEND_BONUS.cans), Vector2(x + 52.0, y + 10.0), 26, UiKit.TEXT, true, 0,
			room - 52.0)
	y += 54.0
	UiKit.draw_tex(ci, "art_energy.png", Rect2(x, y - 22.0, 44.0, 44.0))
	UiKit.text(ci, "x%d" % int(Bm.ATTEND_BONUS.energy), Vector2(x + 52.0, y + 10.0), 26, UiKit.TEXT, true, 0,
			room - 52.0)
	UiKit.text(ci, tr("ATTEND_PLUS_DAILY").format({"n": Bm.attend_cans()}),
			Vector2(x, r.end.y - PAD - 4.0), 19, UiKit.DESC_INK, true, 0, room)


## VIP 띠: 보라 바탕 · 왕관 · `VIP는 출석 보상이 10배다냥!`(이용 중이면 `VIP라서 …`) · 캔 1 → 10 · 주사위 광고 없음.
## 오른쪽 = VIP 가 아니면 [VIP 보기] 버튼, 이용 중이면 금색 `x10` 알약.
func _draw_vip_band(ci: Control) -> void:
	var w := ci.size.x
	var on := Bm.vip_on()
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, VIP_H), VIP_FACE, 20)
	var d := minf(VIP_H - PAD, 120.0)  # 띠가 176 으로 커져도 왕관은 그대로 (12-25 2차)
	if not UiKit.art_icon(ci, "art_crown.png", Vector2(PAD + d / 2.0, VIP_H / 2.0), d):
		UiKit.draw_tex(ci, "art_attend.png", Rect2(PAD, PAD / 2.0, d, d))
	var x := PAD + d + 14.0
	var right := w - PAD
	var xs := "x%d" % Bm.vip_attend_x()
	var low_right := right  # 아래 줄(설명) 오른쪽 끝 — [VIP 보기] 버튼 앞
	if on:  # 이용 중: 금색 x10 알약은 위 줄 오른쪽
		var pw := UiKit.text_width(xs, 30, true) + 36.0
		right -= pw
		UiKit.pill(ci, xs, Vector2(right, (VIP_HEAD - 56.0) / 2.0 + PAD / 2.0), 56.0, 30, UiKit.INK, VIP_GOLD,
				true, 18.0, 3)
		right -= 14.0
	elif _vip_btn != null and _vip_btn.visible:
		low_right -= VIP_BTN_W + 14.0
	# 2026-12-25 UI/UX 2차: 제목은 띠 폭을 다 쓰는 한 줄, 설명은 그 아래 두 줄까지 — 버튼 옆 좁은 칸에 맞춰
	# 둘 다 화면 26·31 px 로 줄었다.
	var head := tr("ATTEND_VIP_ON" if on else "ATTEND_VIP_AD").format({"x": Bm.vip_attend_x()})
	UiKit.text(ci, head, Vector2(x, VIP_HEAD - 16.0), 28, VIP_GOLD, true, 0, right - x)
	var sub := tr("VIP_ATTEND_SUB").format({"a": Bm.ATTEND_CANS, "b": Bm.VIP_DAILY_CANS})
	var sl := UiKit.wrap_lines(sub, 21, true, low_right - x, 2, ci)
	var sh := UiKit.font_bold().get_height(int(sl[0]))
	var mid := VIP_HEAD + (VIP_H - VIP_HEAD - PAD / 2.0) / 2.0
	UiKit.text_wrap(ci, sub, Vector2(x, mid - sh * (sl.size() - 1) / 2.0 + sh * 0.74), 21, UiKit.WHITE, true,
			low_right - x, 2)


## 받은 칸의 체크 도장 — 오늘 칸은 열 때 크게 찍혔다 내려앉는다.
func _draw_check(ci: Control, r: Rect2, anim: bool) -> void:
	var d := 64.0
	var k := 1.0
	var a := 1.0
	if anim:
		var t := clampf((_stamp_t - STAMP_DELAY) / STAMP_TIME, 0.0, 1.0)
		k = lerpf(2.2, 1.0, ease(t, 0.4))
		a = t
		if t <= 0.0:
			return
	var c := Vector2(r.end.x - PAD - d / 2.0 + 6.0, r.position.y + PAD + d / 2.0 - 8.0)
	UiKit.draw_tex(ci, "art_check.png", Rect2(c - Vector2(d, d) * k / 2.0, Vector2(d, d) * k), Color(1, 1, 1, a))


## 주사위 판: 제목 · 안내 · 주사위(앞면에 눈) · 받은 캔.
func _draw_dice_box(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, DICE_H), UiKit.PANEL, 24)
	UiKit.text(ci, tr("ATTEND_DICE_TITLE"), Vector2(w / 2.0, PAD + 34.0), 32, UiKit.BROWN, true, 1, w - PAD * 2.0)
	var note := str(ci.get_meta("note", ""))
	var sub := note if note != "" else tr("ATTEND_DICE_DESC").format({"min": Bm.DICE_MIN, "max": Bm.dice_max()})
	UiKit.text(ci, sub, Vector2(w / 2.0, PAD + 76.0), 21, UiKit.RED if note != "" else UiKit.MUTED, true, 1,
			w - PAD * 2.0)
	ci.set_meta("note", "")
	var cy := PAD + 100.0 + DICE_D / 2.0 + 4.0
	var c := Vector2(w / 2.0, cy)
	var rot := 0.0
	var k := 1.0
	if _roll_t >= 0.0 and _roll_t < ROLL_TIME:
		var p := _roll_t / ROLL_TIME
		rot = sin(_roll_t * 28.0) * 0.35 * (1.0 - p)
		c.y -= absf(sin(_roll_t * 9.0)) * 40.0 * (1.0 - p)
	elif _roll_t >= ROLL_TIME:
		var q := clampf((_roll_t - ROLL_TIME) / POP_TIME, 0.0, 1.0)
		k = 1.0 + 0.22 * sin(q * PI)
	ci.draw_set_transform(c, rot, Vector2(k, k))
	var d := DICE_D
	UiKit.draw_tex(ci, "art_dice.png", Rect2(-d / 2.0, -d / 2.0, d, d))
	var fc := Vector2((FACE_C.x - 0.5) * d, (FACE_C.y - 0.5) * d)
	var face_w := d * FACE_K
	var done := _got == 0 and Bm.attend_done() and not Bm.offered(Bm.ATTEND_DICE) and _roll_t < 0.0
	if done:
		UiKit.draw_tex(ci, "art_check.png", Rect2(fc - Vector2(70.0, 70.0) / 2.0, Vector2(70.0, 70.0)))
	else:
		var s := "?" if _shown <= 0 else str(_shown)
		var f := UiKit.font_extra()
		var fsz := UiKit.fs(84 if s.length() < 2 else 70)
		var sw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var col := UiKit.INK if _shown > 0 else Color(UiKit.INK, 0.35)
		ci.draw_string(f, fc + Vector2(-sw / 2.0, fsz * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, face_w, fsz, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _got > 0 and (_roll_t < 0.0 or _roll_t >= ROLL_TIME):
		var y := cy + DICE_D / 2.0 + 44.0
		var t := tr("ATTEND_DICE_GOT").format({"n": _got})
		var tw := UiKit.text_width(t, 28, true)
		UiKit.can_icon(ci, Vector2(w / 2.0 - tw / 2.0 - 26.0, y - 10.0), 40.0)
		UiKit.text(ci, t, Vector2(w / 2.0 + 4.0, y), 28, UiKit.GOLD_TEXT, true, 1)
