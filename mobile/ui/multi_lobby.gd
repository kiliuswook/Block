extends Control
## 로비 `플레이` 탭(2026-12-12 이름 바꿈, 그전 `멀티`) — 대전·협동을 한 화면에 (2026-12-09 원더 "멀티 플레이에 대전/협동을 탭으로 나누지 말고 하나로 합쳐줘.
## 각 모드의 설명과 보상정보는 아이콘버튼으로 빼서 팝업으로"). docs/systems/lobby.md 10절.
## 위에서부터: [순위](멀티 순위 하나 — 대전·협동 트로피) · 내 트로피 카드(대전·협동이 함께 쓰는 점수·등급) ·
## 이번 주 대전 냥이 카드(주간 보상 냥이) · 모드 카드 두 장 [냥이 대전 | 냥이 협동] — 카드마다 그림 · 이름 · 한 줄 ·
## 설명(ⓘ) 아이콘 버튼 · 시작 버튼 · 위 줄 [보상][순위]. 설명·보상은 title_mobile 이 팝업(multi_mode_info.gd ·
## battle_reward_info.gd — 대전·협동 같은 보상)으로 연다. 보상은 대전·협동이 같아 버튼 하나(2026-12-10 원더). 가로(Play PC)는 두 열: 왼쪽 트로피·냥이, 오른쪽 모드 카드.
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const SoloReward := preload("res://mobile/coop/solo_reward.gd")
const SoloRecord := preload("res://mobile/coop/solo_record.gd")

signal battle_pressed()  # [대전 시작] → 매칭 대기 화면
signal coop_pressed()  # [같이 오르기 시작] → 협동 판
signal solo_pressed()  # 싱글 무한모드 카드 [시작] → 매칭 없이 혼자 하는 판 (2026-12-12 원더, docs/systems/solo_endless.md)
signal solo_rank_pressed()  # 싱글 무한모드 카드 [순위] → 최고 층수 순위 팝업 (solo_rank_view.gd)
signal rank_pressed()  # [순위] → 멀티 순위 팝업 (battle_rank_view.gd)
signal info_pressed(mode: String)  # 모드 설명 아이콘 — "battle" · "coop"
signal reward_pressed(mode: String)  # 위 줄 [보상] — 대전·협동 같은 보상이라 늘 "multi" (2026-12-10 원더 "보상버튼을 하나로 합쳐줘")

const W := 960.0  # 내용 폭 (1080 기준 양옆 60)
const TROPHY_H := 240.0
const CAT_H := 270.0
const HERO := 190.0
const ICON := 84.0  # 설명·보상 아이콘 버튼
const START_H := 116.0
const SOLO_H := 190.0  # 싱글 무한모드 카드 (서바이벌 카드 아래)
const SOLO_BTN := Vector2(190.0, 104.0)  # 그 안 [순위] [시작]
const BTN_GAP := 20.0
## 세로 배치 (2026-12-09 원더 "UI 간격이 맞지 않는다" — docs/art/ui_spacing.md): 카드 사이 = 아래 테 + AIR + 위 테
## (UiKit.card_rim()), 줄 첫 카드 위·옆도 테만큼 비운다. [순위]는 업적 알약과 같은 줄(화면 좌표, 줄이지 않음).
const AIR := 28.0  # 카드 테 바깥끼리 틈
const ROW_H := 72.0  # 위 줄(업적 알약 · 순위) 높이 — title_mobile 의 알약과 같다
const RANK_W := 240.0
const ROW_AIR := 20.0  # 위 줄 ↔ 첫 카드 테
## 가로 두 열 (docs/systems/play_pc.md) — 2026-12-09 전 값 그대로: 왼쪽 = 위 줄·트로피·냥이, 오른쪽 = 모드 카드 줄.
const WIDE_TROPHY_Y := 150.0
const WIDE_CAT_Y := 470.0
const WIDE_MODE_GAP := 30.0
const WIDE_GAP := 80.0
const WIDE_H := WIDE_CAT_Y + CAT_H
const RANK_BTN := Rect2(W - 240.0, 0.0, 240.0, 72.0)  # 가로: 위 줄 오른쪽 (내용 좌표)
const REWARD_W := 200.0  # [보상] — [순위] 왼쪽, 사이 16
const REWARD_BTN := Rect2(W - 240.0 - 16.0 - REWARD_W, 0.0, REWARD_W, 72.0)
## 대전 잠시 끔 (2026-12-11 원더 "기존 대전 모드는 잠시 제거하고 협동 모드만 플레이 가능하도록") — 코드는 그대로 두고
## 로비 입구만 뺀다. true 로 돌리면 모드 카드 두 장 [냥이 대전 | 냥이 협동] 이 돌아온다. 하나면 카드가 내용 폭을 다 쓴다.
const BATTLE_ON := false
var MODES: Array = ["battle", "coop"] if BATTLE_ON else ["coop"]  # 상수 식에 조건을 못 써서 var

## 모드 카드 높이 — 한 장이면 그림을 왼쪽에 두는 낮은 카드(2026-12-12, 아래 싱글 카드 자리), 두 장이면 예전 세로 카드.
var MODE_H := 560.0 if BATTLE_ON else 390.0

## 세로 배치 (2026-12-13 원더 "UI·아트 개선안 모두 적용" — docs/systems/lobby.md 10절): 위에서부터
## 트로피 띠(낮게) → 서바이벌 큰 카드(화면 주인공 · 큰 시작 버튼) → 이번 주 보상 카드(낮게) → 싱글 무한모드.
const P_TROPHY_H := 150.0
const P_MODE_H := 640.0
const P_HERO := 300.0
const P_START_H := 140.0
const P_CAT_H := 200.0
const P_SOLO_H := 170.0
## 이번 배치의 카드 높이 (_lay 가 세로·가로로 낸다)
var trophy_h := TROPHY_H
var cat_h := CAT_H
var mode_h := 0.0
var solo_h := SOLO_H

var view := Vector2(1080.0, 1920.0)
## 이번 배치 (내용 좌표) — _lay() 가 테 두께로 낸다
var trophy_y := 0.0
var cat_y := 0.0
var mode_y := 0.0
var solo_y := 0.0
var mode_w := 0.0
var mode_gap := 0.0
var H := 0.0  # 내용 전체 높이 — 화면이 낮으면 통째로 줄인다
var top := 0.0  # 위 고정 바 아랫변
var bottom := 0.0  # 아래 탭 바 윗변
var rank_btn: Button
var start_btns: Array = []  # [대전 시작, 같이 오르기 시작]
var info_btns: Array = []
var solo_btn: Button
var solo_rank_btn: Button
var reward_btn: Button
var reward_btns: Array = []  # 예전 이름 (테스트) — [reward_btn] 하나
## 예전 이름(테스트·title_mobile 이 대전 시작 버튼을 찾는다)
var start_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rank_btn = Button.new()
	rank_btn.name = "MultiRank"
	rank_btn.text = tr("MULTI_RANK_BTN")
	rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(rank_btn, 28)
	rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		rank_pressed.emit())
	add_child(rank_btn)
	reward_btn = Button.new()
	reward_btn.name = "MultiReward"
	reward_btn.text = "   " + tr("CHAR_REWARD")  # 왼쪽에 선물 그림
	reward_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(reward_btn, 28)
	reward_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		reward_pressed.emit("multi"))
	reward_btn.draw.connect(func() -> void:
		var d := reward_btn.size.y * 0.66
		var dy := 4.0 if reward_btn.is_pressed() else 0.0
		UiKit.draw_tex(reward_btn, "gift.png", Rect2(Vector2(16.0, (reward_btn.size.y - d) / 2.0 - 4.0 + dy),
				Vector2(d, d))))
	add_child(reward_btn)
	reward_btns = [reward_btn]
	for i in MODES.size():
		var mode: String = MODES[i]
		var b := Button.new()
		b.name = "StartBattle" if mode == "battle" else "CoopStart"
		b.text = tr("BATTLE_START" if mode == "battle" else "COOP_START")
		UiKit.btn_play(b, 44)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			if mode == "battle":
				battle_pressed.emit()
			else:
				coop_pressed.emit())
		add_child(b)
		start_btns.append(b)
		info_btns.append(_icon_btn(mode + "Info", "art_info.png", func() -> void: info_pressed.emit(mode)))
	solo_btn = Button.new()
	solo_btn.name = "SoloStart"
	solo_btn.text = tr("SOLO_START")
	solo_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_play(solo_btn, 36)
	solo_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		solo_pressed.emit())
	add_child(solo_btn)
	solo_rank_btn = Button.new()
	solo_rank_btn.name = "SoloRank"
	solo_rank_btn.text = tr("MULTI_RANK_BTN")
	solo_rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(solo_rank_btn, 30)
	solo_rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		solo_rank_pressed.emit())
	add_child(solo_rank_btn)
	start_btn = start_btns[0]
	resized.connect(_place)
	_place()


## 그림 아이콘 버튼 (흰 버튼 + 그림). 글자 없음 — 그림은 버튼이 스스로 그린다.
func _icon_btn(id: String, icon: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(b, 20)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		on_press.call())
	b.draw.connect(func() -> void:
		var d := minf(b.size.x, b.size.y) * 0.78
		UiKit.draw_tex(b, icon, Rect2((b.size - Vector2(d, d)) / 2.0 - Vector2(0.0, 3.0), Vector2(d, d))))
	add_child(b)
	return b


## 테 두께로 카드 자리를 낸다 (세로). 가로는 예전 고정값.
func _lay() -> void:
	if _wide():
		trophy_h = TROPHY_H
		cat_h = CAT_H
		mode_h = MODE_H
		solo_h = SOLO_H
		trophy_y = WIDE_TROPHY_Y
		cat_y = WIDE_CAT_Y
		mode_gap = WIDE_MODE_GAP
		mode_w = (W - mode_gap * (MODES.size() - 1)) / float(MODES.size())
		H = WIDE_H
		return
	var rim := UiKit.card_rim()
	var low := not BATTLE_ON  # 서바이벌 한 장 = 새 세로 배치 (대전을 다시 켜면 예전 배치)
	trophy_h = P_TROPHY_H if low else TROPHY_H
	cat_h = P_CAT_H if low else CAT_H
	mode_h = P_MODE_H if low else MODE_H
	solo_h = P_SOLO_H if low else SOLO_H
	var gap := rim[3] + AIR + rim[1]
	trophy_y = rim[1]
	mode_gap = rim[2] + AIR + rim[0]
	mode_w = (W - mode_gap * (MODES.size() - 1)) / float(MODES.size())
	if low:  # 트로피 띠 → 서바이벌 → 이번 주 카드 → 싱글
		mode_y = trophy_y + trophy_h + gap
		cat_y = mode_y + mode_h + gap
		solo_y = cat_y + cat_h + gap
	else:
		cat_y = trophy_y + trophy_h + gap
		mode_y = cat_y + cat_h + gap
		solo_y = mode_y + mode_h + gap
	H = solo_y + solo_h + rim[3]


## 내용이 차지하는 자리 (테스트가 두 바 사이인지 본다). 세로는 위 줄 아래에서 시작하고, 남는 높이는
## 조금만(최대 80) 위에 둔다 — 가운데 맞춤이면 긴 폰에서 위 줄과 카드 사이가 멀리 벌어졌다.
func content_rect() -> Rect2:
	var s := _scale()
	if _wide():
		var ww := (W * 2.0 + WIDE_GAP) * s
		var hh := WIDE_H * s
		return Rect2((view.x - ww) / 2.0, top + (bottom - top - hh) / 2.0, ww, hh)
	var h := H * s
	var y0 := top + ROW_H + ROW_AIR
	var spare := maxf(bottom - y0 - h, 0.0)
	return Rect2((view.x - W * s) / 2.0, y0 + minf(spare * 0.3, 80.0), W * s, h)


func _wide() -> bool:
	return view.x > view.y


func _scale() -> float:
	if _wide():
		return minf(1.0, minf((bottom - top - 40.0) / WIDE_H,
				(view.x - 120.0) / (W * 2.0 + WIDE_GAP)))
	var rim := UiKit.card_rim()
	return minf(1.0, minf((bottom - top - ROW_H - ROW_AIR - 20.0) / maxf(H, 1.0),
			(view.x - 40.0) / (W + rim[0] + rim[2])))


## 모드 카드 i 의 자리 (내용 좌표 — 가로는 오른쪽 열).
func mode_rect(i: int) -> Rect2:
	var x := i * (mode_w + mode_gap)
	if _wide():
		return Rect2(W + WIDE_GAP + x, (WIDE_H - MODE_H - _wide_solo()) / 2.0, mode_w, MODE_H)
	return Rect2(x, mode_y, mode_w, mode_h)


## 가로: 모드 카드 아래 싱글 카드가 차지하는 높이 (틈 + 카드).
func _wide_solo() -> float:
	var rim := UiKit.card_rim()
	return rim[3] + AIR + rim[1] + SOLO_H


## 싱글 무한모드 카드 (내용 좌표).
func solo_rect() -> Rect2:
	if _wide():
		var m := mode_rect(0)
		return Rect2(W + WIDE_GAP, m.end.y + _wide_solo() - SOLO_H, W, SOLO_H)
	return Rect2(0.0, solo_y, W, solo_h)


func _put(b: Control, r: Rect2, font: int) -> void:
	var c := content_rect()
	var s := _scale()
	b.position = c.position + r.position * s
	b.size = r.size * s
	if font > 0:
		b.add_theme_font_size_override("font_size", UiKit.fs(int(font * s)))
	b.queue_redraw()


func _place() -> void:
	if rank_btn == null:
		return
	_lay()
	if _wide():
		_put(rank_btn, RANK_BTN, 28)
		_put(reward_btn, REWARD_BTN, 28)
	else:  # 업적 알약과 같은 줄, 오른쪽 끝을 알약 왼쪽 끝(52)과 같게 (코인·캔 알약은 2026-12-10부터 위 바 안)
		rank_btn.position = Vector2(view.x - 52.0 - RANK_W, top)
		rank_btn.size = Vector2(RANK_W, ROW_H)
		rank_btn.add_theme_font_size_override("font_size", UiKit.fs(28))
		reward_btn.position = Vector2(rank_btn.position.x - 16.0 - REWARD_W, top)
		reward_btn.size = Vector2(REWARD_W, ROW_H)
		reward_btn.add_theme_font_size_override("font_size", UiKit.fs(28))
	var hero := _hero_on()
	for i in MODES.size():
		var m := mode_rect(i)
		var sh := P_START_H if hero else START_H
		var row := Rect2(m.position.x + 24.0, m.end.y - sh - 26.0, m.size.x - 48.0, sh)
		_put(start_btns[i], row, 54 if hero else 44)
		var ix := m.position.x + 18.0 if BATTLE_ON else m.end.x - 18.0 - ICON
		_put(info_btns[i], Rect2(ix, m.position.y + 18.0, ICON, ICON), 0)
	var s := solo_rect()
	var by := s.position.y + (s.size.y - SOLO_BTN.y) / 2.0
	_put(solo_btn, Rect2(Vector2(s.end.x - 24.0 - SOLO_BTN.x, by), SOLO_BTN), 36)
	_put(solo_rank_btn, Rect2(Vector2(s.end.x - 24.0 - SOLO_BTN.x * 2.0 - BTN_GAP, by), SOLO_BTN), 30)


func refresh() -> void:
	_place()
	queue_redraw()


func _draw() -> void:
	_lay()
	UiKit.paint_backdrop(self, view, 0, true)
	var r := content_rect()
	var s := _scale()
	draw_set_transform(r.position, 0.0, Vector2(s, s))
	_draw_trophy()
	_draw_battle_cat()
	for i in MODES.size():
		_draw_mode(i)
	_draw_solo()
	draw_set_transform(Vector2.ZERO)


func _card(r: Rect2, face := UiKit.WHITE) -> void:
	UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 10.0), r.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, r, face, 40, 5)


## 모드 카드: 그림 · 이름 · 한 줄 설명 · (협동) 오늘 남은 보상 · 시작 버튼 자리.
func _draw_mode(i: int) -> void:
	var m := mode_rect(i)
	var battle: bool = MODES[i] == "battle"
	_card(m)
	if _hero_on():
		_draw_mode_hero(m)
		return
	if not BATTLE_ON:
		_draw_mode_low(m)
		return
	var cx := m.get_center().x
	UiKit.draw_tex(self, "battle_hero.png" if battle else "coop_hero.png",
			Rect2(cx - HERO / 2.0, m.position.y + 20.0, HERO, HERO))
	UiKit.text(self, tr("BATTLE_TITLE" if battle else "COOP_TITLE"), Vector2(cx, m.position.y + 268.0), 46,
			UiKit.TEXT, true, 1, m.size.x - 30.0)
	UiKit.text(self, tr("MULTI_BATTLE_LINE" if battle else "MULTI_COOP_LINE"), Vector2(cx, m.position.y + 314.0),
			24, UiKit.MUTED, false, 1, m.size.x - 30.0)
	var note := ""
	var col := UiKit.MUTED
	if battle:
		note = tr("BATTLE_RECORD").format({"games": Store.games(), "wins": Store.wins()})
	else:
		note = tr("COOP_LOBBY_BEST").format({"n": CoopRules.best()})
	UiKit.text(self, note, Vector2(cx, m.position.y + 364.0), 24, col, true, 1, m.size.x - 30.0)


## 세로 + 서바이벌 한 장 = 큰 카드 (2026-12-13).
func _hero_on() -> bool:
	return not BATTLE_ON and not _wide()


## 서바이벌 큰 카드: 위 띠(4마리 중 마지막까지) · 큰 이름 · 가운데 큰 그림 · 최고 기록 | 보상 한 줄 · 아래 큰 시작 버튼.
func _draw_mode_hero(m: Rect2) -> void:
	var cx := m.get_center().x
	var w := m.size.x - 60.0
	# 그림 뒤 햇살 판
	var glow := Rect2(m.position.x + 30.0, m.position.y + 150.0, m.size.x - 60.0, P_HERO + 10.0)
	UiKit.round_rect(self, glow, Color("eaf7ff"), 30)
	UiKit.text(self, tr("COOP_TITLE"), Vector2(cx, m.position.y + 76.0), 58, UiKit.BLUE_DEEP, true, 1,
			w - ICON * 2.0)
	UiKit.text(self, tr("MULTI_COOP_LINE"), Vector2(cx, m.position.y + 124.0), 26, UiKit.ORANGE_DEEP, true, 1, w)
	UiKit.draw_tex(self, "coop_hero.png", Rect2(cx - P_HERO / 2.0, glow.position.y + 4.0, P_HERO, P_HERO))
	var y := glow.end.y + 40.0
	UiKit.text(self, tr("COOP_LOBBY_BEST").format({"n": CoopRules.best()}), Vector2(m.position.x + 36.0, y), 26,
			UiKit.MUTED, true, 0, w * 0.45)
	UiKit.text(self, tr("MULTI_HERO_REWARD"), Vector2(m.end.x - 36.0, y), 24, UiKit.MUTED, false, 2, w * 0.55)


## 낮은 모드 카드 (서바이벌 한 장): 왼쪽 그림 · 오른쪽 이름 · 한 줄 · 최고 기록, 아래 시작 버튼.
func _draw_mode_low(m: Rect2) -> void:
	UiKit.draw_tex(self, "coop_hero.png", Rect2(m.position + Vector2(50.0, 26.0), Vector2(HERO, HERO)))
	var x := m.position.x + 280.0
	var y := m.position.y
	var w := m.end.x - x - 24.0
	UiKit.text(self, tr("COOP_TITLE"), Vector2(x, y + 90.0), 46, UiKit.TEXT, true, 0, w - ICON)
	UiKit.text(self, tr("MULTI_COOP_LINE"), Vector2(x, y + 144.0), 24, UiKit.MUTED, false, 0, w)
	UiKit.text(self, tr("COOP_LOBBY_BEST").format({"n": CoopRules.best()}), Vector2(x, y + 194.0), 24, UiKit.MUTED,
			true, 0, w)


## 싱글 무한모드 카드: 내 냥이 · 이름 · 최고 기록 · 오늘 받은 골드 · [순위][시작].
func _draw_solo() -> void:
	var r := solo_rect()
	_card(r)
	var plate := Rect2(r.position + Vector2(14.0, 14.0), Vector2(r.size.y - 28.0, r.size.y - 28.0))
	UiKit.round_rect(self, plate, UiKit.CARD_SKY, 28)
	_paint_fit(plate.grow(-10.0), GameState.selected_cat)
	var x := plate.end.x + 24.0
	var w := r.end.x - 24.0 - SOLO_BTN.x * 2.0 - BTN_GAP * 2.0 - x
	var best := SoloRecord.best()
	var k := r.size.y / SOLO_H  # 세로 새 배치는 카드가 조금 낮다
	UiKit.text(self, tr("SOLO_TITLE"), Vector2(x, r.position.y + 70.0 * k), 38, UiKit.TEXT, true, 0, w)
	UiKit.text(self, tr("COOP_LOBBY_BEST").format({"n": best}) if best > 0 else tr("SOLO_LOBBY_NONE"),
			Vector2(x, r.position.y + 114.0 * k), 24, UiKit.MUTED, true, 0, w)
	UiKit.text(self, tr("SOLO_LOBBY_GOLD").format({"n": SoloReward.today_gold(), "max": SoloReward.DAY_GOLD}),
			Vector2(x, r.position.y + 154.0 * k), 24, UiKit.MUTED, true, 0, w)


## 이번 주 대전 냥이 카드: 큰 얼굴 · `이번 주 대전 냥이` · 이름 · 모은 수/다음 단계 막대 · 이번 주 카드 n/30
## | 오른쪽 작은 칸: `다음 주` 얼굴 · 이름 · 바뀌기까지 남은 시간.
func _draw_battle_cat() -> void:
	var cat := GameState.battle_cat()
	if cat == "":
		return
	if _hero_on():
		_draw_cat_low(cat)
		return
	var card := Rect2(0.0, cat_y, W, CAT_H)
	UiKit.round_rect(self, Rect2(card.position + Vector2(0.0, 10.0), card.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, card, UiKit.WHITE, 40, 5)
	# 이번 주 냥이 — 그 냥이 색을 옅게 푼 판 위에 카드 높이를 다 채워 세운다 (캐릭터 타일과 같은 꼴)
	var plate := Rect2(14.0, card.position.y + 14.0, 232.0, CAT_H - 28.0)
	var tint := (GameState.get_cat(cat).get("body", UiKit.WHITE) as Color).lerp(UiKit.WHITE, 0.7)
	UiKit.round_rect(self, plate, tint, 28)
	_paint_fit(plate.grow(-6.0), cat)
	var x := 272.0
	var right := 664.0  # 다음 주 칸이 시작하는 곳
	UiKit.text(self, tr("BATTLE_CAT_WEEK"), Vector2(x, card.position.y + 48.0), 28,
			UiKit.ORANGE_DEEP, true, 0, right - x - 20.0)
	UiKit.text(self, tr(str(GameState.get_cat(cat).name)), Vector2(x, card.position.y + 108.0), 52,
			UiKit.TEXT, true, 0, right - x - 20.0)
	var bar := Rect2(x, card.position.y + 134.0, right - x - 30.0, 24.0)
	var prog := ""
	if GameState.cat_grade(cat) >= GameState.GRADE_MAX:
		UiKit.progress_bar(self, bar, 1.0, UiKit.GREEN)
		prog = tr("BATTLE_CAT_MAX")
	else:
		var have := GameState.copies_have(cat)
		var need := GameState.copies_need(cat)
		UiKit.progress_bar(self, bar, float(have) / maxf(float(need), 1.0), UiKit.GREEN)
		prog = tr("BATTLE_CAT_PROG").format({"have": have, "need": need})
	UiKit.text(self, prog, Vector2(x, card.position.y + 194.0), 26, UiKit.TEXT, true, 0, right - x - 20.0)
	UiKit.text(self, tr("BATTLE_CARDS_WEEK").format({"n": Reward.week_cards(), "max": Reward.WEEK_CAP})
			+ " · " + tr("BATTLE_CARDS_HOW"), Vector2(x, card.position.y + 238.0), 22, UiKit.MUTED, false,
			0, right - x - 20.0)
	# 다음 주 — 알아볼 수 있게 냥이를 칸 높이 절반 넘게
	var nxt := GameState.battle_cat(1)
	var box := Rect2(right, card.position.y + 14.0, W - right - 14.0, CAT_H - 28.0)
	UiKit.round_rect(self, box, Color("eef3f8"), 26)
	UiKit.text(self, tr("BATTLE_CAT_NEXT"), Vector2(box.get_center().x, box.position.y + 32.0), 22,
			UiKit.MUTED, true, 1, box.size.x - 16.0)
	_paint_fit(Rect2(box.position.x + 20.0, box.position.y + 42.0, box.size.x - 40.0, 120.0), nxt)
	UiKit.text(self, tr(str(GameState.get_cat(nxt).name)), Vector2(box.get_center().x,
			box.position.y + 192.0), 26, UiKit.TEXT, true, 1, box.size.x - 16.0)
	UiKit.text(self, tr("BATTLE_CAT_LEFT").format({"t": Ranks.week_remaining_text()}),
			Vector2(box.get_center().x, box.position.y + 224.0), 18, UiKit.MUTED, false, 1,
			box.size.x - 12.0)


## 냥이를 rect 안에 가득 (title.gd _fit_cat 과 같은 비율: 위 0.95 · 아래 0.57 · 옆 0.8).
func _paint_fit(rect: Rect2, cat: String) -> void:
	var k := minf(rect.size.y / 1.52, rect.size.x / 1.6)
	var at := Vector2(rect.get_center().x, rect.position.y + (rect.size.y - k * 1.52) / 2.0 + k * 0.95)
	Player.paint_cat(self, at, k, 0.0, true, false, GameState.cat_skin(cat))


## 내 트로피 카드: 메달 · 등급 · 점수 · 다음 등급까지 막대 · `대전·협동이 함께 써요`.
func _draw_trophy() -> void:
	var t := Store.trophy()
	if _hero_on():
		_draw_trophy_strip(t)
		return
	var card := Rect2(0.0, trophy_y, W, TROPHY_H)
	UiKit.round_rect(self, Rect2(card.position + Vector2(0.0, 10.0), card.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, card, UiKit.WHITE, 40, 5)
	var c := Vector2(140.0, card.get_center().y)
	_medal(c, 82.0, Rules.tier_index(t))
	var x := 260.0
	UiKit.text(self, tr(Rules.tier_key(t)), Vector2(x, card.position.y + 58.0), 40,
			Rules.tier_color(t).darkened(0.4), true, 0, 400.0)
	UiKit.text(self, tr("BATTLE_TROPHY_N").format({"n": UiKit.commas(t)}),
			Vector2(x, card.position.y + 142.0), 64, UiKit.TEXT, true, 0, W - x - 40.0)
	var span := Rules.tier_span(t)
	var bar := Rect2(x, card.position.y + 164.0, W - x - 50.0, 26.0)
	var k := 1.0
	var note := tr("BATTLE_TIER_TOP")
	if int(span[1]) > 0:
		k = clampf(float(t - int(span[0])) / float(int(span[1]) - int(span[0])), 0.0, 1.0)
		note = tr("BATTLE_TIER_NEXT").format({"n": int(span[1]) - t})
	UiKit.progress_bar(self, bar, k, UiKit.GREEN)  # 채움 그림이 초록이라 등급 색으로 물들이면 탁해진다
	UiKit.text(self, note, Vector2(x, card.position.y + 222.0), 26, UiKit.MUTED, true, 0, 330.0)
	if BATTLE_ON:  # 대전을 끈 동안은 '대전·협동이 함께 써요' 를 띄우지 않는다
		UiKit.text(self, tr("MULTI_TROPHY_SHARED"), Vector2(W - 50.0, card.position.y + 222.0), 22, UiKit.MUTED,
				true, 2, 300.0)


## 등급 그림(B안 머리 장비, 2026-12-12) — 반지름 r 원 자리를 채운다. 그림이 없으면 예전 코드 메달.
func _medal(c: Vector2, r: float, index: int) -> void:
	var tex := UiKit.tex(Rules.tier_image(index))
	if tex != null:
		var d := r * 2.1
		draw_texture_rect(tex, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
		return
	draw_circle(c, r, UiKit.INK)
	draw_circle(c, r - 6.0, Rules.TIERS[index][2])
	draw_circle(c, r - 22.0, Color(1, 1, 1, 0.35))
	UiKit.paw(self, c + Vector2(0.0, 7.0), r * 0.38, UiKit.INK)


## 세로 새 배치 (2026-12-13): 낮은 트로피 띠 — 등급 그림 · 등급 · 트로피 수 한 줄 · 막대 · 다음 등급까지.
func _draw_trophy_strip(t: int) -> void:
	var card := Rect2(0.0, trophy_y, W, trophy_h)
	_card(card)
	_medal(Vector2(84.0, card.get_center().y), 56.0, Rules.tier_index(t))
	var x := 168.0
	var tw := UiKit.text(self, tr(Rules.tier_key(t)), Vector2(x, card.position.y + 66.0), 36,
			Rules.tier_color(t).darkened(0.4), true, 0, 220.0)
	UiKit.text(self, tr("BATTLE_TROPHY_N").format({"n": UiKit.commas(t)}), Vector2(x + tw + 20.0,
			card.position.y + 66.0), 44, UiKit.TEXT, true, 0, W - x - tw - 60.0)
	var span := Rules.tier_span(t)
	var bar := Rect2(x, card.position.y + 92.0, W - x - 300.0, 24.0)
	var k := 1.0
	var note := tr("BATTLE_TIER_TOP")
	if int(span[1]) > 0:
		k = clampf(float(t - int(span[0])) / float(int(span[1]) - int(span[0])), 0.0, 1.0)
		note = tr("BATTLE_TIER_NEXT").format({"n": int(span[1]) - t})
	UiKit.progress_bar(self, bar, k, UiKit.GREEN)
	UiKit.text(self, note, Vector2(W - 36.0, card.position.y + 112.0), 24, UiKit.MUTED, true, 2, 250.0)


## 세로 새 배치: 낮은 이번 주 보상 카드 — 냥이 · 제목(남은 시간) · 이름 · 막대 · 카드 n/30 | 다음 주 작은 얼굴.
func _draw_cat_low(cat: String) -> void:
	var card := Rect2(0.0, cat_y, W, cat_h)
	_card(card)
	var plate := Rect2(14.0, card.position.y + 14.0, cat_h - 28.0, cat_h - 28.0)
	var tint := (GameState.get_cat(cat).get("body", UiKit.WHITE) as Color).lerp(UiKit.WHITE, 0.7)
	UiKit.round_rect(self, plate, tint, 26)
	_paint_fit(plate.grow(-6.0), cat)
	var x := plate.end.x + 24.0
	var right := W - 170.0
	var w := right - x - 16.0
	UiKit.text(self, tr("BATTLE_CAT_WEEK") + " · " + Ranks.week_remaining_text(), Vector2(x, card.position.y + 44.0),
			24, UiKit.ORANGE_DEEP, true, 0, w)
	UiKit.text(self, tr(str(GameState.get_cat(cat).name)), Vector2(x, card.position.y + 92.0), 40, UiKit.TEXT,
			true, 0, w)
	var bar := Rect2(x, card.position.y + 112.0, w, 22.0)
	var prog := ""
	if GameState.cat_grade(cat) >= GameState.GRADE_MAX:
		UiKit.progress_bar(self, bar, 1.0, UiKit.GREEN)
		prog = tr("BATTLE_CAT_MAX")
	else:
		var have := GameState.copies_have(cat)
		var need := GameState.copies_need(cat)
		UiKit.progress_bar(self, bar, float(have) / maxf(float(need), 1.0), UiKit.GREEN)
		prog = tr("BATTLE_CAT_PROG").format({"have": have, "need": need})
	UiKit.text(self, prog + "  ·  " + tr("BATTLE_CARDS_WEEK").format({"n": Reward.week_cards(),
			"max": Reward.WEEK_CAP}), Vector2(x, card.position.y + 168.0), 22, UiKit.MUTED, true, 0, w)
	var nxt := GameState.battle_cat(1)
	var box := Rect2(right, card.position.y + 14.0, W - right - 14.0, cat_h - 28.0)
	UiKit.round_rect(self, box, Color("eef3f8"), 22)
	UiKit.text(self, tr("BATTLE_CAT_NEXT"), Vector2(box.get_center().x, box.position.y + 30.0), 20, UiKit.MUTED,
			true, 1, box.size.x - 12.0)
	_paint_fit(Rect2(box.position.x + 16.0, box.position.y + 40.0, box.size.x - 32.0, box.size.y - 52.0), nxt)
