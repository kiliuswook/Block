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
const Server := preload("res://mobile/battle/battle_server.gd")
const RankView := preload("res://mobile/battle/battle_rank_view.gd")

signal battle_pressed()  # [대전 시작] → 매칭 대기 화면
signal coop_pressed()  # [같이 오르기 시작] → 협동 판
signal character_pressed()
signal solo_pressed()  # 싱글 무한모드 카드 [시작] → 매칭 없이 혼자 하는 판 (2026-12-12 원더, docs/systems/solo_endless.md)
signal solo_rank_pressed()  # 싱글 무한모드 카드 [순위] → 최고 층수 순위 팝업 (solo_rank_view.gd)
signal rank_pressed()  # [순위] → 멀티 순위 팝업 (battle_rank_view.gd)
signal info_pressed(mode: String)  # 모드 설명 아이콘 — "battle" · "coop"
signal friend_pressed()  # [친구와] → 비공개 방 (CrazyGames 판만, 2026-12-21 — coop.md 6.9절)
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
## 2026-12-13 2차 (원더 "시안이랑 안맞는게 있어"): 트로피는 카드가 아니라 위 줄 알약(업적·순위와 한 줄), 서바이벌
## 카드가 화면 대부분(위 리본 · 큰 이름 · 그림 360 · 기록|보상 한 줄 · 큰 시작), 보상 카드·싱글 카드는 낮게.
const P_TROPHY_H := 0.0
const P_MODE_H := 720.0
const P_HERO := 360.0
const P_START_H := 126.0
const P_REWARD_W := 170.0  # 서바이벌 카드 아래 줄 [순위][보상] 버튼 (2026-12-15 원더 "순위, 보상 버튼을 서바이벌 카드 안쪽으로")
const P_REWARD_H := 56.0
const P_REWARD_W_MAX := 270.0  # 긴 번역(Belohnungen·Recompensas…)은 버튼을 이만큼까지 넓힌다 (2026-12-17 언어 전수 점검)
const P_FOOT_PAD := 30.0  # 카드 면 끝 ↔ 아래 줄 내용 (docs/art/ui_spacing.md 2절 카드 안쪽 여백)
const P_FOOT_BTN_GAP := 14.0  # 아래 줄 [순위] ↔ [보상]
const P_FOOT_UP := 44.0  # 아래 줄 기준선을 시작 버튼 위로 띄우는 거리 (버튼 테 + 틈)
const P_CAT_H := 0.0  # 이번 주 냥이 카드는 보상 팝업 안으로 (2026-12-19 UI/UX 2차 3단계)
const P_MODE_H2 := 560.0  # 서바이벌 카드: 이름 · 그림 · [등급 점수 · 내 순위 | 순위 ›] 한 줄 (시작 버튼은 아래 띠)
const P_BAND_H := 134.0  # 주 버튼 띠 높이 (화면 1.2배 = 160 — docs/art/ui_spacing.md 8절)
const P_BAND_SIDE := 60.0  # 띠 양옆 (화면 72)
const P_BAND_AIR := 26.0  # 띠 ↔ 아래 탭·위 카드
const P_SOLO_BTN := Vector2(200.0, 116.0)  # 싱글 [시작] (보조 버튼 — 화면 120 넘게)
const P_SOLO_H := 150.0
## 2026-12-22 플레이 탭 UI/UX (원더 "플레이탭 ui/ux 개선해줘" — docs/systems/lobby.md 10-0절): 싱글 카드를 위로, 서바이벌 카드를
## 주 버튼 띠 바로 위로 옮겨 [서바이벌 카드 → 버티기 시작]을 한 묶음으로 둔다. 서바이벌 카드는 남는 높이만큼 커지고
## (P_MODE_H2 부터 끝없이 — 2026-12-22 2차 원더 "싱글탭과 서바이벌 탭이 벌어져있는게 보기 안좋아": 두 카드 사이는 늘 AIR 만)
## 그림도 같이 커진다(P_HERO ~ P_HERO_MAX).
const P_HERO_MAX := 640.0  # 그림 원본 640 — 화면에서 늘려 흐려지지 않는 만큼
const P_RANK_W := 170.0  # 위 줄 [순위]
const P_ACHV_W := 190.0  # 위 줄 업적 알약 (title_mobile 이 지은 버튼을 achv 로 물려 받아 자리만 잡는다)
const P_ENERGY_W := 176.0  # 위 줄 행동력 알약 (업적과 순위 사이 — title_mobile.ENERGY_ROW 와 같게)
const ROW_GAP := 14.0  # 위 줄 버튼 사이
const P_RIBBON := Color("ff8a00")
const P_TITLE := Color("2b5fd9")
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
var character_btn: Button
var solo_btn: Button
var friend_btn: Button  # CrazyGames 판만 — 서버에 비공개 방 함수가 있을 때만 보인다
const P_FRIEND_W := 300.0  # 주 버튼 띠 오른쪽 [친구와] (화면 좌표)
const P_FRIEND_GAP := 24.0
var solo_rank_btn: Button
var reward_btn: Button
var reward_btns: Array = []  # 예전 이름 (테스트) — [reward_btn] 하나
## 예전 이름(테스트·title_mobile 이 대전 시작 버튼을 찾는다)
var start_btn: Button
var achv: Control  # 업적 알약 (title_mobile) — 시안 배치에서 위 줄 가운데로 옮긴다
## 서바이벌 카드 아래 줄 `내 랭킹 n위` (2026-12-15 원더 "내 랭킹도 표시") — 순위 창과 같은 서버 값(battle_rank_board).
## 받아 온 것은 RankCache(1분)를 순위 창과 같이 쓴다. state: off(서버 없음·시험) · loading · ok · fail.
var my_rank_state := "off"
var _foot_w := P_REWARD_W * 2.0  # 아래 줄 두 버튼 폭 합 (_foot_btn_w)
var my_rank_me := {}  # {"rank", "trophy", "games"} — rank 0 = 아직 순위 없음(판 수 모자람)
var my_rank_min := 5
var _rank_req := 0
var energy: Control  # 위 줄에 행동력 알약을 둘 때만 (지금은 null — 2026-12-14 2차 원더: 행동력은 위 바 프로필 옆). 우편은 위 바 오른쪽


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rank_btn = Button.new()
	rank_btn.name = "MultiRank"
	rank_btn.text = tr("MULTI_RANK_BTN")
	rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(rank_btn, 28)  # 순위 = 흰 보조# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		rank_pressed.emit())
	rank_btn.draw.connect(func() -> void:  # 시안 배치에서만 왼쪽에 트로피 그림
		if not _hero_on():
			return
		var d := rank_btn.size.y * 0.56
		var dy := 4.0 if rank_btn.is_pressed() else 0.0
		UiKit.draw_tex(rank_btn, "art_trophy.png", Rect2(Vector2(20.0, (rank_btn.size.y - d) / 2.0 - 4.0 + dy),
				Vector2(d, d))))
	add_child(rank_btn)
	UiKit.grow_hit(rank_btn)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	reward_btn = Button.new()
	reward_btn.name = "MultiReward"
	reward_btn.text = "   " + tr("CHAR_REWARD")  # 왼쪽에 선물 그림
	reward_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(reward_btn, 28)  # 보상 = 흰 보조# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	reward_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		reward_pressed.emit("multi"))
	reward_btn.draw.connect(func() -> void:
		var d := reward_btn.size.y * 0.66
		var dy := 4.0 if reward_btn.is_pressed() else 0.0
		var x := 16.0 if reward_btn.text != "" else (reward_btn.size.x - d) / 2.0  # 시안: 그림만 (카드 왼쪽 위)
		UiKit.draw_tex(reward_btn, "gift.png", Rect2(Vector2(x, (reward_btn.size.y - d) / 2.0 - 4.0 + dy),
				Vector2(d, d))))
	add_child(reward_btn)
	UiKit.grow_hit(reward_btn)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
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
		if mode == "coop":  # 남은 판 수 배지 — 시작 버튼 안 오른쪽 (2026-12-13 2차, play_limit.md 2절)
			b.draw.connect(_draw_start_badge.bind(b))
		add_child(b)
		start_btns.append(b)
		info_btns.append(_icon_btn(mode + "Info", "art_info.png", func() -> void: info_pressed.emit(mode)))
	if preload("res://platform/crazy_games.gd").on():
		friend_btn = Button.new()
		friend_btn.name = "FriendStart"
		friend_btn.text = tr("COOP_FRIEND_BTN")
		friend_btn.focus_mode = Control.FOCUS_NONE
		UiKit.btn_normal(friend_btn, 40)  # 버튼 색 규칙 (12-25 UI/UX 4차 64): 친구와 하기 = 흰색
		friend_btn.visible = false
		friend_btn.pressed.connect(func() -> void:
			Sfx.play("click")
			friend_pressed.emit())
		add_child(friend_btn)
		_probe_friend.call_deferred()
	solo_btn = Button.new()
	solo_btn.name = "SoloStart"
	UiKit.grow_hit(solo_btn)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	solo_btn.text = tr("SOLO_START")
	solo_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_play(solo_btn, 36)
	solo_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		solo_pressed.emit())
	add_child(solo_btn)
	character_btn = Button.new()
	character_btn.name = "ChangeCharacter"
	character_btn.focus_mode = Control.FOCUS_NONE
	character_btn.flat = true
	character_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	character_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		character_pressed.emit())
	character_btn.draw.connect(_draw_change_badge)
	add_child(character_btn)
	solo_rank_btn = Button.new()
	solo_rank_btn.name = "SoloRank"
	UiKit.grow_hit(solo_rank_btn)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	solo_rank_btn.text = tr("MULTI_RANK_BTN")
	solo_rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_normal(solo_rank_btn, 30)  # 순위 = 흰 보조# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	solo_rank_btn.draw.connect(func() -> void:  # 시안: 트로피 그림만
		if not _hero_on():
			return
		var d := solo_rank_btn.size.y * 0.62
		var dy := 4.0 if solo_rank_btn.is_pressed() else 0.0
		UiKit.draw_tex(solo_rank_btn, "art_trophy.png", Rect2((solo_rank_btn.size - Vector2(d, d)) / 2.0
				+ Vector2(0.0, dy - 4.0), Vector2(d, d))))
	solo_rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		solo_rank_pressed.emit())
	add_child(solo_rank_btn)
	start_btn = start_btns[0]
	Bm.changed.connect(queue_redraw)  # 하루 판 수 알약 (광고 충전·VIP)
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
	UiKit.grow_hit(b)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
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
	mode_h = P_MODE_H2 if low else MODE_H
	solo_h = P_SOLO_H if low else SOLO_H
	var gap := rim[3] + AIR + rim[1]
	trophy_y = rim[1]
	mode_gap = rim[2] + AIR + rim[0]
	mode_w = (W - mode_gap * (MODES.size() - 1)) / float(MODES.size())
	if low and _hero_on():  # 2026-12-22: 싱글(위) → 서바이벌(아래, 주 버튼 띠 바로 위) — 서바이벌 카드가 남는 높이를 먹는다
		solo_y = rim[1]
		# 화면 높이를 내용 좌표로 — 세로 화면은 폭으로 줄어(_scale 의 두 번째 항) 그만큼 내용 좌표가 길다
		var sw := minf(1.0, (view.x - 40.0) / (W + rim[0] + rim[2]))
		var room := (_body_bottom() - top - _row_h() - 20.0) / sw  # _scale() 과 같은 여유
		var fixed := rim[1] + solo_h + gap + rim[3]
		mode_h = maxf(room - fixed, P_MODE_H2)
		mode_y = solo_y + solo_h + gap
		cat_y = mode_y + mode_h
		H = mode_y + mode_h + rim[3]
		return
	if low:  # (트로피는 위 줄 알약) 서바이벌 → 이번 주 카드 → 싱글
		mode_y = rim[1]
		cat_y = mode_y + mode_h
		solo_y = mode_y + mode_h + gap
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
	var y0 := top + _row_h()
	if _hero_on():  # 남는 높이는 _lay 가 두 카드 사이에 넣었다 — 위 바 바로 아래부터
		return Rect2((view.x - W * s) / 2.0, y0, W * s, h)
	var spare := maxf(_body_bottom() - y0 - h, 0.0)
	return Rect2((view.x - W * s) / 2.0, y0 + minf(spare * 0.3, 80.0), W * s, h)


## 카드 위 줄(업적 알약) 몫의 높이. 세로 시안은 2026-12-22부터 업적 알약이 위 바에 서서(title_mobile, achv = null) 0.
func _row_h() -> float:
	if _hero_on() and achv == null:
		return 0.0
	return ROW_H + ROW_AIR


## 서버에 비공개 방 함수가 있으면 [친구와]를 보인다 (SQL 적용 전에는 공개 매칭만).
func _probe_friend() -> void:
	var ok: bool = await preload("res://mobile/coop/coop_server.gd").private_ok()
	if friend_btn == null or not is_instance_valid(friend_btn):
		return
	friend_btn.visible = (ok or "--friend-ui" in OS.get_cmdline_user_args()) and _hero_on()
	print("[Coop] friend rooms ", "on" if friend_btn.visible else "off (server)")
	_place()


## 카드가 설 수 있는 아래 끝 — 세로 시안은 주 버튼 띠 위 (2026-12-19).
func _body_bottom() -> float:
	if _hero_on():
		return band_rect().position.y - P_BAND_AIR
	return bottom


## 주 버튼 띠 [버티기 시작] — 아래 탭 바로 위, 화면 폭 - 양옆 (화면 좌표).
func band_rect() -> Rect2:
	return Rect2(P_BAND_SIDE, bottom - P_BAND_AIR - P_BAND_H, view.x - P_BAND_SIDE * 2.0, P_BAND_H)


func _wide() -> bool:
	return view.x > view.y


func _scale() -> float:
	if _wide():
		return minf(1.0, minf((bottom - top - 40.0) / WIDE_H,
				(view.x - 120.0) / (W * 2.0 + WIDE_GAP)))
	var rim := UiKit.card_rim()
	return minf(1.0, minf((_body_bottom() - top - _row_h() - 20.0) / maxf(H, 1.0),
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
	elif _hero_on():  # 시안: [트로피 알약 ......][업적] 한 줄. [순위][보상]은 서바이벌 카드 아래 줄 (2026-12-15)
		var x := view.x - 52.0 + ROW_GAP
		if energy != null:
			energy.size = Vector2(P_ENERGY_W, ROW_H)
			x -= ROW_GAP + P_ENERGY_W
			energy.position = Vector2(x, top)
		if achv != null:
			achv.size = Vector2(P_ACHV_W, ROW_H)
			achv.position = Vector2(x - ROW_GAP - P_ACHV_W, top)
	else:  # 업적 알약과 같은 줄, 오른쪽 끝을 알약 왼쪽 끝(52)과 같게 (코인·캔 알약은 2026-12-10부터 위 바 안)
		rank_btn.position = Vector2(view.x - 52.0 - RANK_W, top)
		rank_btn.size = Vector2(RANK_W, ROW_H)
		rank_btn.add_theme_font_size_override("font_size", UiKit.fs(28))
		reward_btn.position = Vector2(rank_btn.position.x - 16.0 - REWARD_W, top)
		reward_btn.size = Vector2(REWARD_W, ROW_H)
		reward_btn.add_theme_font_size_override("font_size", UiKit.fs(28))
		if energy != null:
			energy.size = Vector2(P_ENERGY_W, ROW_H)
			energy.position = Vector2(reward_btn.position.x - 16.0 - P_ENERGY_W, top)
	var hero := _hero_on()
	for i in MODES.size():
		var m := mode_rect(i)
		var sh := P_START_H if hero else START_H
		var row := Rect2(m.position.x + 24.0, m.end.y - sh - 26.0, m.size.x - 48.0, sh)
		if hero:
			row = Rect2(m.position.x + 20.0, m.end.y - sh - 20.0, m.size.x - 40.0, sh)
		if hero:  # 시작 버튼은 카드 밖 아래 띠 (화면 좌표 — 배율 없이 늘 같은 크기)
			var b: Button = start_btns[i]
			var band := band_rect()
			if friend_btn != null and friend_btn.visible:  # [버티기 시작 ......][친구와] 같은 띠 한 줄
				friend_btn.size = Vector2(P_FRIEND_W, band.size.y)
				friend_btn.position = Vector2(band.end.x - P_FRIEND_W, band.position.y)
				friend_btn.add_theme_font_size_override("font_size", UiKit.fs(40))
				band.size.x -= P_FRIEND_W + P_FRIEND_GAP
			b.position = band.position
			b.size = band.size
			b.add_theme_font_size_override("font_size", UiKit.fs(54))
			b.queue_redraw()
		else:
			_put(start_btns[i], row, 44)
		if MODES[i] == "coop":
			_shift_label(start_btns[i], _badge_w(_scale()) + 22.0 * _scale() if Bm.plays_on() else 0.0)
		var ix := m.position.x + 18.0 if BATTLE_ON else m.end.x - 18.0 - ICON
		_put(info_btns[i], Rect2(ix, m.position.y + 18.0, ICON, ICON), 0)
		if hero:  # 보상은 ⓘ 와 마주 보는 왼쪽 위 그림 버튼 하나
			reward_btn.text = ""
			UiKit.pad_label(reward_btn, 0.0)
			_put(reward_btn, Rect2(m.position.x + 18.0, m.position.y + 18.0, ICON, ICON), 0)
	if hero:  # 카드 아래 줄 오른쪽 [순위][보상] 노란 버튼 둘 (2026-12-15 원더 — 순위는 위 줄에서 카드 안으로,
		# 보상은 12-14 "서바이벌 보상정보 버튼이 사라졌어" 로 되살린 자리). 내용 좌표.
		var m := mode_rect(0)
		var fh := P_REWARD_H + 12.0
		var y := _hero_foot_mid(m) - fh / 2.0
		var label := tr("MULTI_RANK_BTN") + " ›"
		var kw := _foot_btn_w(label, 20.0 + fh * 0.56 + 4.0)
		_foot_w = kw
		_put(rank_btn, Rect2(m.end.x - P_FOOT_PAD - kw, y, kw, fh), 26)
		rank_btn.text = label
		# 그림 자리는 빈칸이 아니라 왼쪽 여백으로 비운다 — 긴 번역은 TextFit 이 줄인다 (2026-12-17 언어 전수 점검)
		UiKit.pad_label(rank_btn, 20.0 + rank_btn.size.y * 0.56 + 4.0)
	var s := solo_rect()
	character_btn.visible = hero
	if hero:
		_put(character_btn, Rect2(s.position, Vector2.ONE * s.size.y), 0)
	if hero:  # [트로피 그림] [시작]
		var sb := P_SOLO_BTN
		var hy := s.position.y + (s.size.y - sb.y) / 2.0
		_put(solo_btn, Rect2(Vector2(s.end.x - 24.0 - sb.x, hy), sb), 38)
		_put(solo_rank_btn, Rect2(Vector2(s.end.x - 24.0 - sb.x - BTN_GAP - sb.y, hy), Vector2(sb.y, sb.y)), 0)
		solo_rank_btn.text = ""
		return
	solo_rank_btn.text = tr("MULTI_RANK_BTN")
	var by := s.position.y + (s.size.y - SOLO_BTN.y) / 2.0
	_put(solo_btn, Rect2(Vector2(s.end.x - 24.0 - SOLO_BTN.x, by), SOLO_BTN), 36)
	_put(solo_rank_btn, Rect2(Vector2(s.end.x - 24.0 - SOLO_BTN.x * 2.0 - BTN_GAP, by), SOLO_BTN), 30)


## 버튼 글자를 오른쪽 배지만큼 왼쪽으로 — 스타일박스 오른쪽 여백을 늘린다(상태마다 복사본).
## 스킨 스타일박스(jelly_box.gd)는 스크립트 변수라 duplicate() 가 옮기지 않아 손으로 옮긴다.
func _shift_label(b: Button, px: float) -> void:
	UiKit.pad_label(b, 0.0, px)


func refresh() -> void:
	_place()
	queue_redraw()
	_fetch_my_rank()


## 내 서바이벌 순위를 받아 카드 아래 줄에 쓴다. 순위 창과 같은 호출·같은 보관(1분)이라 창을 열 때 다시 부르지 않는다.
func _fetch_my_rank() -> void:
	if not _hero_on() or not is_inside_tree():
		return
	if not Server.available():
		my_rank_state = "off"
		return
	_rank_req += 1
	var req := _rank_req
	if my_rank_state != "ok":
		my_rank_state = "loading"
	var d: Dictionary = await Server.rank_board(RankView.TOP, RankView.NEAR)
	if req != _rank_req or not is_instance_valid(self):
		return
	if d.has("rows"):
		var me: Variant = d.get("me", {})
		set_my_rank(me if me is Dictionary else {}, int(d.get("min_games", Reward.RANK_MIN_GAMES)))
	else:
		my_rank_state = "fail"
		queue_redraw()


## 받은 값으로 바로 쓴다 (서버 응답 · 시험·캡처).
func set_my_rank(me: Dictionary, min_games := Reward.RANK_MIN_GAMES) -> void:
	my_rank_state = "ok"
	my_rank_me = me
	my_rank_min = min_games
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
	# 하루 판 수 알약 (2026-12-13 원더 "싱글, 멀티 각각 하루에 3판" — docs/systems/play_limit.md 2절):
	# 싱글 카드 오른쪽 위 모서리, 카드 윗테에 걸친다. 멀티는 2차("멀티 남은 플레이수 표시가 잘 인지되지 않아")부터
	# 카드 모서리가 아니라 [버티기 시작] 버튼 안 오른쪽의 큰 배지(_draw_start_badge).
	_draw_plays_tag(solo_rect(), Bm.PLAY_SINGLE, true)
	draw_set_transform(Vector2.ZERO)


## 서바이벌 시작 버튼 안 오른쪽 배지 — 한 판에 드는 행동력 `[번개 냥이] ×1` (2026-12-14 행동력, energy.md 3절).
## 행동력이 모자라면 빨간 `[번개] 충전`(누르면 행동력 창). 버튼 글자는 _place 가 배지 폭만큼 왼쪽으로 민다(_badge_w).
func _draw_start_badge(b: Button) -> void:
	if not Bm.plays_on():
		return
	var s := _scale()
	var w := _badge_w(s)
	var h := minf(b.size.y * 0.6, 76.0 * s)
	var dy := 6.0 * s if b.is_pressed() else 0.0
	var r := Rect2(b.size.x - w - 22.0 * s, (b.size.y - 10.0 * s - h) / 2.0 + dy, w, h)
	var out := Bm.energy() < Bm.ENERGY_COST
	UiKit.round_rect_outline(b, r, UiKit.RED if out else UiKit.WHITE, int(h / 2.0), 4)
	var d := h - 10.0 * s
	UiKit.draw_tex(b, "art_energy.png", Rect2(r.position.x + 8.0 * s, r.get_center().y - d / 2.0, d, d))
	var fs := int((28 if out else 36) * s)
	var txt := tr("ENERGY_TAG_OUT") if out else "×%d" % Bm.ENERGY_COST
	UiKit.text(b, txt, Vector2(r.position.x + 14.0 * s + d, r.get_center().y + fs * 0.4 * UiKit.text_k), fs,
			UiKit.WHITE if out else UiKit.TEXT, true, 0, r.end.x - 12.0 * s - (r.position.x + 14.0 * s + d))


## 서바이벌 시작 버튼 배지 폭 (내용 좌표 × s).
func _badge_w(s: float) -> float:
	return 170.0 * s


## 싱글 카드 윗테 알약 `[번개] ×1` — 한 판에 드는 행동력 (2026-12-14). 모자라면 빨간 글자.
func _draw_plays_tag(card: Rect2, _mode: int, right: bool) -> void:
	if not Bm.plays_on():
		return
	var out := Bm.energy() < Bm.ENERGY_COST
	var txt := "×%d" % Bm.ENERGY_COST
	var fs := 26
	var ic := 34.0
	var w := ic + 8.0 + UiKit.text_width(txt, fs, true) + 30.0
	var x := card.end.x - 30.0 - w if right else card.position.x + 30.0
	var r := Rect2(x, card.position.y - 20.0, w, 42.0)
	UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 4.0), r.size), Color(0, 0, 0, 0.25), 21)
	UiKit.round_rect_outline(self, r, UiKit.WHITE, 21, 3)
	UiKit.draw_tex(self, "art_energy.png", Rect2(r.position.x + 12.0, r.get_center().y - ic / 2.0, ic, ic))
	UiKit.text(self, txt, Vector2(r.position.x + 20.0 + ic, r.position.y + 31.0), fs,
			UiKit.RED if out else UiKit.TEXT, true)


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


## 서바이벌 큰 카드: 위 띠 · 큰 이름 · 가운데 큰 그림 · 내 랭킹 | [순위][보상] 한 줄 · 아래 큰 시작 버튼.
## (최고 층수 줄은 2026-12-15 원더 "서바이벌 최고층수 표시제거" 로 뺐다.)
func _draw_mode_hero(m: Rect2) -> void:
	var cx := m.get_center().x
	var w := m.size.x - 60.0
	# 위 한 줄 설명 리본은 뺐다 — 규칙은 ⓘ (2026-12-19 원더 "캐주얼 게임 치고는 정보량이 너무 많다")
	var ty := m.position.y + 84.0
	UiKit.text(self, tr("LOBBY_SURVIVAL_4"), Vector2(cx, ty + 5.0), 60, UiKit.WHITE, true, 1, w - ICON * 2.0)
	UiKit.text(self, tr("LOBBY_SURVIVAL_4"), Vector2(cx, ty), 60, P_TITLE, true, 1, w - ICON * 2.0)
	# 그림은 제목 아래 ~ 아래 줄 위 칸에 가운데로, 카드가 커지면 같이 커진다 (2026-12-22, P_HERO ~ P_HERO_MAX)
	var a0 := ty + 18.0
	var a1 := m.end.y - P_FOOT_PAD - (P_REWARD_H + 12.0)
	var d := clampf(minf(a1 - a0, m.size.x - 160.0), P_HERO * 0.8, P_HERO_MAX)
	UiKit.draw_tex(self, "coop_hero.png", Rect2(cx - d / 2.0, (a0 + a1 - d) / 2.0, d, d))
	_draw_my_rank(m)
	# 오른쪽은 노란 [순위][보상] 버튼(rank_btn · reward_btn) — 순위 창 · 보상 정보 팝업


## 서바이벌 카드 아래 줄 왼쪽 한 줄: 등급 메달 · `평민 1,189 · 214위` (순위 없음이면 `· n/5판`).
## 2026-12-19 UI/UX 2차 3단계 — 위 줄 트로피 알약과 `내 랭킹` 을 이 한 줄로 합쳤다. 오른쪽은 [순위 ›] (rank_btn).
func _draw_my_rank(m: Rect2) -> void:
	var mid := _hero_foot_mid(m)
	var x := m.position.x + P_FOOT_PAD
	var room := m.size.x - P_FOOT_PAD * 2.0 - _foot_w - 20.0
	var t := Store.trophy()
	_medal(Vector2(x + 26.0, mid), 26.0, Rules.tier_index(t))
	x += 64.0
	room -= 64.0
	var rank := int(my_rank_me.get("rank", 0)) if my_rank_state == "ok" else 0
	var tail := ""
	if rank > 0:
		tail = tr("RANK_POSITION").format({"rank": UiKit.commas(rank)})
	elif my_rank_state == "ok":  # 아직 순위 없음 — 이번 기간 판 수 / 필요 판 수
		tail = tr("MULTI_RANK_NEED_SHORT").format({"n": int(my_rank_me.get("games", 0)), "min": my_rank_min})
	var line := tr(Rules.tier_key(t)) + " " + UiKit.commas(t)
	if tail != "":
		line += " · " + tail
	UiKit.text(self, line, Vector2(x, mid + 12.0), 32, UiKit.TEXT, true, 0, room)


## 아래 줄 [순위]·[보상] 버튼 폭 (내용 좌표): 보통 P_REWARD_W, 글자 + 그림 자리가 더 길면 P_REWARD_W_MAX 까지.
## 그래도 넘치는 몫은 TextFit 이 글자를 줄인다.
func _foot_btn_w(label: String, icon_px: float) -> float:
	var need := icon_px + UiKit.text_width(label, 24, true) + 40.0  # 글자 양옆 여백(버튼 테 안쪽)
	return clampf(need, P_REWARD_W, P_REWARD_W_MAX)


## 서바이벌 큰 카드 아래 줄(내 랭킹 · [순위][보상] 버튼)의 가운데 y — 시작 버튼 위로 P_FOOT_UP + 버튼 반 높이.
func _hero_foot_mid(m: Rect2) -> float:
	return m.end.y - P_FOOT_PAD - (P_REWARD_H + 12.0) / 2.0


## 판 그림으로 바뀌지 않는 맨 둥근 상자.
func _flat(r: Rect2, col: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)


## 시안 위 줄 왼쪽 트로피 알약 (화면 좌표): 등급 메달 · `평민 1,006` · 오른쪽 `다음 194`.
func _draw_trophy_row(t: int) -> void:
	var right := (achv.position.x if achv != null else view.x - 52.0 - P_ACHV_W) - ROW_GAP
	var r := Rect2(52.0, top, right - 52.0, ROW_H)
	_flat(Rect2(r.position + Vector2(0.0, 6.0), r.size).grow(4.0), UiKit.BLUE_DEEP, 30)
	_flat(r.grow(4.0), UiKit.INK, 30)
	_flat(r, UiKit.WHITE, 26)
	_medal(Vector2(r.position.x + 38.0, r.get_center().y), 28.0, Rules.tier_index(t))
	var span := Rules.tier_span(t)
	var note := tr("BATTLE_TIER_TOP")
	if int(span[1]) > 0:
		note = tr("MULTI_TIER_NEXT_SHORT").format({"n": int(span[1]) - t})
	var nw := UiKit.text(self, note, Vector2(r.end.x - 16.0, r.position.y + 46.0), 18, UiKit.MUTED, true, 2, 110.0)
	UiKit.text(self, tr(Rules.tier_key(t)) + " " + UiKit.commas(t), Vector2(r.position.x + 76.0,
			r.position.y + 48.0), 28, UiKit.TEXT, true, 0, r.size.x - 76.0 - nw - 26.0)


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
## 대표 냥이 그림 전체가 캐릭터 탭으로 연결된다.
func _draw_change_badge() -> void:
	var k := character_btn.size.x / P_SOLO_H
	character_btn.draw_set_transform(Vector2(126, 114) * k, 0.0, Vector2.ONE * k)
	character_btn.draw_circle(Vector2.ZERO, 26, UiKit.WHITE, true, -1, true)
	character_btn.draw_circle(Vector2.ZERO, 22, P_TITLE, true, -1, true)
	for side in [-1.0, 1.0]:
		var end := Vector2(12, -6) * float(side)
		character_btn.draw_line(Vector2(-end.x, end.y), end, UiKit.WHITE, 5, true)
		character_btn.draw_line(end, end - Vector2(8, 8) * float(side), UiKit.WHITE, 5, true)
	character_btn.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_solo() -> void:
	var r := solo_rect()
	if _hero_on():  # 시안: 노란 카드 (2026-12-13 2차)
		_card(r, Color("fff1a8"))
	else:
		_card(r)
	var plate := Rect2(r.position + Vector2(14.0, 14.0), Vector2(r.size.y - 28.0, r.size.y - 28.0))
	UiKit.round_rect(self, plate, UiKit.CARD_SKY, 28)
	_paint_fit(plate.grow(-10.0), GameState.selected_cat)
	var x := plate.end.x + 24.0
	var w := r.end.x - 24.0 - SOLO_BTN.x * 2.0 - BTN_GAP * 2.0 - x
	var best := SoloRecord.best()
	var k := r.size.y / SOLO_H  # 세로 새 배치는 카드가 조금 낮다
	if _hero_on():  # 이름 + 내 최고 (오늘 골드는 판 결과에서 — 2026-12-19 UI/UX 2차 3단계)
		w = r.end.x - 24.0 - P_SOLO_BTN.x - BTN_GAP * 2.0 - P_SOLO_BTN.y - x
		UiKit.text(self, tr("SOLO_TITLE"), Vector2(x, r.position.y + 64.0), 38, UiKit.TEXT, true, 0, w)
		UiKit.text(self, tr("COOP_LOBBY_BEST").format({"n": best}) if best > 0 else tr("SOLO_LOBBY_NONE"),
				Vector2(x, r.position.y + 114.0), 28, UiKit.DESC_INK, true, 0, w)
		return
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
	if _hero_on():  # 이번 주 냥이 카드는 보상 팝업(🎁)이 보여 준다 — 2026-12-19 UI/UX 2차 3단계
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
		return  # 위 줄 알약 (_draw_trophy_row)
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
	UiKit.text(self, tr("BATTLE_CAT_WEEK") + " · " + Ranks.week_remaining_text(), Vector2(x, card.position.y + 38.0),
			22, UiKit.ORANGE_DEEP, true, 0, w)
	UiKit.text(self, tr(str(GameState.get_cat(cat).name)), Vector2(x, card.position.y + 82.0), 36, UiKit.TEXT,
			true, 0, w)
	var bar := Rect2(x, card.position.y + 98.0, w, 18.0)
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
			"max": Reward.WEEK_CAP}), Vector2(x, card.position.y + 146.0), 20, UiKit.MUTED, true, 0, w)
	# 다음 주 냥이 — 시안처럼 판 없이 작게 (2026-12-13 2차)
	var nxt := GameState.battle_cat(1)
	var box := Rect2(right + 10.0, card.position.y + 10.0, W - right - 30.0, cat_h - 20.0)
	UiKit.text(self, tr("BATTLE_CAT_NEXT"), Vector2(box.get_center().x, box.position.y + 22.0), 18, UiKit.MUTED,
			true, 1, box.size.x)
	_paint_fit(Rect2(box.position.x + 14.0, box.position.y + 32.0, box.size.x - 28.0, box.size.y - 34.0), nxt)
