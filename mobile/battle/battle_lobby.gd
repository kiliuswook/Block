extends Control
## 로비 `대전` 탭 — 이번 주 대전 냥이 + 내 트로피 점수·등급 + [대전 시작] + 안내 세 줄 + 등급 줄
## (docs/systems/lobby.md 10절, docs/systems/battle.md 3.1절·10절). [대전 시작] → title_mobile 이 매칭 대기 화면을 띄운다.
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")

signal start_pressed()
signal info_pressed()  # 보상 정보 버튼 (2026-12-07) — title_mobile 이 battle_reward_info 팝업을 연다
signal rank_pressed()  # 순위 버튼 (2026-12-08) — title_mobile 이 battle_rank_view 팝업을 연다

const W := 960.0  # 카드 폭 (1080 기준 양옆 60)
## 2026-12-05 겹침 정리: 블록 스킨 판은 테가 rect 바깥으로 위 34 · 아래 25 px 나가고 버튼 돌기는 위로 약 30 px
## 솟는다. 묶음 사이를 그만큼 + 30 px 쯤 더 벌렸다(제목 ↔ 트로피 카드 · 카드 ↔ 돌기 · 안내 ↔ 등급 줄).
## 2026-12-05 대전 냥이 카드(CAT_*)를 제목 아래에 넣으며 그림을 280 → 170 으로 줄이고 안내 카드를 390 → 320 으로 낮췄다.
## 2026-12-05 2차: 블록 판 테에 숨 쉴 틈(UiKit.CARD_AIR)이 붙어 테가 위 49 · 아래 30 px 나간다 — 묶음 사이를
## 테 + 14 px 로 다시 잡고, 대전 냥이 카드는 냥이가 카드 높이를 채우게 키웠다(동그라미 r86 → 판 230×242).
const H := 1800.0  # 내용 전체 높이 — 화면이 낮으면 통째로 줄인다
const HERO := 170.0
const TITLE_Y := 236.0  # 제목 글자 기준선
const CAT_Y := 312.0  # 이번 주 대전 냥이 카드
const CAT_H := 270.0
const TROPHY_Y := 676.0
const TROPHY_H := 240.0
const START_Y := 994.0
const START_H := 150.0
const INFO_Y := 1216.0
const INFO_H := 320.0
const TIER_Y := 1582.0
const TIER_H := 210.0
const ROWS: Array = [
	["BATTLE_INFO_PLAYERS", "BATTLE_INFO_PLAYERS_DESC", Color("ff8a5b")],
	["BATTLE_INFO_ATTACK", "BATTLE_INFO_ATTACK_DESC", Color("ff5355")],
	["BATTLE_INFO_TROPHY", "BATTLE_INFO_TROPHY_DESC", Color("f5b400")],
]

var view := Vector2(1080.0, 1920.0)
var top := 0.0  # 위 고정 바 아랫변
var bottom := 0.0  # 아래 탭 바 윗변
var start_btn: Button
var info_btn: Button
var rank_btn: Button
## 보상 정보 버튼 자리 (내용 좌표, 제목 줄 오른쪽).
const INFO_BTN := Rect2(W - 220.0, 160.0, 220.0, 72.0)
## 순위 버튼 자리 (제목 줄 왼쪽 — 보상 정보와 마주 본다, 2026-12-08).
const RANK_BTN := Rect2(0.0, 160.0, 220.0, 72.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_btn = Button.new()
	start_btn.name = "StartBattle"
	start_btn.text = tr("BATTLE_START")
	UiKit.btn_play(start_btn, 64)
	start_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		start_pressed.emit())
	add_child(start_btn)
	info_btn = Button.new()
	info_btn.name = "RewardInfo"
	info_btn.text = tr("BATTLE_RW_BTN")
	info_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(info_btn, 28)
	info_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		info_pressed.emit())
	add_child(info_btn)
	rank_btn = Button.new()
	rank_btn.name = "BattleRank"
	rank_btn.text = tr("BATTLE_RANK_BTN")
	rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(rank_btn, 28)
	rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		rank_pressed.emit())
	add_child(rank_btn)
	resized.connect(_place)
	_place()


## 내용이 차지하는 자리 (테스트가 두 바 사이인지 본다).
func content_rect() -> Rect2:
	var s := _scale()
	if _wide():
		var ww := (W * 2.0 + WIDE_GAP) * s
		var hh := WIDE_H * s
		return Rect2((view.x - ww) / 2.0, top + (bottom - top - hh) / 2.0, ww, hh)
	var h := H * s
	return Rect2((view.x - W * s) / 2.0, top + (bottom - top - h) / 2.0, W * s, h)


## PC용 Google Play Games 가로 로비 (docs/systems/play_pc.md): 두 열 — 왼쪽 제목·대전 냥이·트로피·
## [대전 시작], 오른쪽 안내·등급 줄. 세로 한 열을 그대로 줄이면 글자가 너무 작아진다.
const WIDE_GAP := 80.0
const WIDE_H := START_Y + START_H  # 왼쪽 열 높이 (오른쪽 열은 그 가운데)
const WIDE_RIGHT_DY := (WIDE_H - (TIER_Y + TIER_H - INFO_Y)) / 2.0 - INFO_Y


func _wide() -> bool:
	return view.x > view.y


func _scale() -> float:
	if _wide():
		return minf(1.0, minf((bottom - top - 40.0) / WIDE_H,
				(view.x - 120.0) / (W * 2.0 + WIDE_GAP)))
	return minf(1.0, minf((bottom - top - 40.0) / H, (view.x - 60.0) / W))


func _place() -> void:
	if start_btn == null:
		return
	var r := content_rect()
	var s := _scale()
	start_btn.position = r.position + Vector2(120.0, START_Y) * s
	start_btn.size = Vector2(W - 240.0, START_H) * s
	start_btn.add_theme_font_size_override("font_size", int(64 * s))
	if info_btn != null:
		info_btn.position = r.position + INFO_BTN.position * s
		info_btn.size = INFO_BTN.size * s
		info_btn.add_theme_font_size_override("font_size", int(28 * s))
	if rank_btn != null:
		rank_btn.position = r.position + RANK_BTN.position * s
		rank_btn.size = RANK_BTN.size * s
		rank_btn.add_theme_font_size_override("font_size", int(28 * s))


func refresh() -> void:
	_place()
	queue_redraw()


func _draw() -> void:
	UiKit.paint_backdrop(self, view, 0, true)
	var r := content_rect()
	var s := _scale()
	draw_set_transform(r.position, 0.0, Vector2(s, s))
	draw_texture_rect(UiKit.tex("battle_hero.png"), Rect2((W - HERO) / 2.0, 0.0, HERO, HERO), false)
	UiKit.center_text_outlined(self, tr("BATTLE_TITLE"), TITLE_Y, W - 80.0, 80, UiKit.WHITE, 40.0,
			12, UiKit.font_black())
	_draw_battle_cat()
	_draw_trophy()
	if _wide():  # 오른쪽 열: 안내·등급 줄을 왼쪽 열 높이 가운데로
		draw_set_transform(r.position + Vector2(W + WIDE_GAP, WIDE_RIGHT_DY) * s, 0.0, Vector2(s, s))
	_draw_info()
	_draw_tiers()
	draw_set_transform(Vector2.ZERO)


## 이번 주 대전 냥이 카드: 큰 얼굴 · `이번 주 대전 냥이` · 이름 · 모은 수/다음 단계 막대 · 이번 주 카드 n/30
## | 오른쪽 작은 칸: `다음 주` 얼굴 · 이름 · 바뀌기까지 남은 시간.
func _draw_battle_cat() -> void:
	var cat := GameState.battle_cat()
	if cat == "":
		return
	var card := Rect2(0.0, CAT_Y, W, CAT_H)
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


## 내 트로피 카드: 메달 · 등급 · 점수 · 다음 등급까지 막대 · 전적.
func _draw_trophy() -> void:
	var t := Store.trophy()
	var card := Rect2(0.0, TROPHY_Y, W, TROPHY_H)
	UiKit.round_rect(self, Rect2(card.position + Vector2(0.0, 10.0), card.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, card, UiKit.WHITE, 40, 5)
	var c := Vector2(140.0, card.get_center().y)
	_medal(c, 82.0, Rules.tier_index(t))
	var x := 260.0
	UiKit.text(self, tr(Rules.tier_key(t)), Vector2(x, card.position.y + 66.0), 40,
			Rules.tier_color(t).darkened(0.4), true, 0, 400.0)
	UiKit.text(self, tr("BATTLE_TROPHY_N").format({"n": UiKit.commas(t)}),
			Vector2(x, card.position.y + 138.0), 64, UiKit.TEXT, true, 0, W - x - 40.0)
	var span := Rules.tier_span(t)
	var bar := Rect2(x, card.position.y + 164.0, W - x - 50.0, 26.0)
	var k := 1.0
	var note := tr("BATTLE_TIER_TOP")
	if int(span[1]) > 0:
		k = clampf(float(t - int(span[0])) / float(int(span[1]) - int(span[0])), 0.0, 1.0)
		note = tr("BATTLE_TIER_NEXT").format({"n": int(span[1]) - t})
	UiKit.progress_bar(self, bar, k, Rules.tier_color(t))
	UiKit.text(self, note, Vector2(x, card.position.y + 222.0), 26, UiKit.MUTED, true, 0, 330.0)
	var rec := tr("BATTLE_RECORD").format({"games": Store.games(), "wins": Store.wins()})
	UiKit.text(self, rec, Vector2(W - 50.0, card.position.y + 222.0), 26, UiKit.MUTED, true, 2, 300.0)


## 등급 그림(A안 트로피 컵, 2026-12-05) — 반지름 r 원 자리를 채운다. 그림이 없으면 예전 코드 메달.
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


func _draw_info() -> void:
	var card := Rect2(0.0, INFO_Y, W, INFO_H)
	UiKit.round_rect(self, Rect2(card.position + Vector2(0.0, 10.0), card.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, card, UiKit.WHITE, 40, 5)
	var rh := (card.size.y - 30.0) / ROWS.size()
	for i in ROWS.size():
		var y := card.position.y + 15.0 + rh * i
		if i > 0:
			draw_rect(Rect2(48.0, y - 1.5, W - 96.0, 3.0), UiKit.PANEL_LINE)
		var c := Vector2(110.0, y + rh / 2.0)
		var cr := minf(48.0, rh / 2.0 - 8.0)
		draw_circle(c, cr, UiKit.INK)
		draw_circle(c, cr - 5.0, ROWS[i][2])
		UiKit.paw(self, c + Vector2(0.0, 5.0), cr * 0.42, UiKit.WHITE)
		UiKit.text(self, tr(ROWS[i][0]), Vector2(186.0, y + rh / 2.0 - 6.0), 36, UiKit.TEXT, true, 0,
				W - 230.0)
		UiKit.text(self, tr(ROWS[i][1]), Vector2(186.0, y + rh / 2.0 + 32.0), 26, UiKit.MUTED, false, 0,
				W - 230.0)


## 등급 줄 — 메달 다섯, 지금 등급은 크게 + 노란 테, 아래에 시작 점수.
func _draw_tiers() -> void:
	var tier := Rect2(0.0, TIER_Y, W, TIER_H)
	UiKit.round_rect(self, Rect2(tier.position + Vector2(0.0, 10.0), tier.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, tier, UiKit.CARD_SKY, 40, 5)
	var cur := Rules.tier_index(Store.trophy())
	var cw := (W - 60.0) / Rules.TIERS.size()
	for i in Rules.TIERS.size():
		var c := Vector2(30.0 + cw * (i + 0.5), tier.position.y + 78.0)
		if i > 0:
			UiKit.text(self, "›", c - Vector2(cw / 2.0, -16.0), 48, UiKit.SOFT, true, 1)
		var rr := 54.0 if i == cur else 44.0
		if i == cur:
			draw_circle(c, rr + 8.0, UiKit.YELLOW)
			draw_circle(c, rr + 2.0, UiKit.WHITE)
		_medal(c, rr, i)
		UiKit.text(self, tr(Rules.TIERS[i][0]), Vector2(c.x, tier.position.y + 160.0), 28,
				UiKit.TEXT, true, 1, cw - 12.0)
		UiKit.text(self, UiKit.commas(int(Rules.TIERS[i][1])) + "+", Vector2(c.x, tier.position.y + 194.0),
				22, UiKit.MUTED, true, 1, cw - 12.0)
