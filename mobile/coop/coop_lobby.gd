extends Control
## 로비 `멀티` 탭의 `협동` 갈래 — 협동 멀티플레이 진입 화면 (2026-12-09 원더 "대전, 협동은 각 멀티플레이 진입 화면으로
## 꾸며줘. 각 모드별로 랭킹을 관리" → 수정 "대전과 협동은 하나의 탭에서. 트로피는 함께 쓰고 랭크는 나눠져. 보상도 따로").
## 대전 갈래(battle_lobby.gd)와 같은 틀: 그림 · 제목(왼쪽 노란 `순위`) · 내 기록 카드(최고 층 · 트로피(대전과 함께) ·
## 이번 주 순위) · 주황 [같이 오르기 시작] · 규칙 세 줄 · 팀 보상표(코인 · 트로피 · 캔 구간 · 오늘 남은 보상).
## 값은 coop_rules.gd, 순위는 coop_server.gd. docs/systems/lobby.md 11절 · coop.md 4절.
## 예전 플레이 탭 [냥이 협동] 카드 → 협동 안내 창(coop_pop.gd)을 이 탭이 대신한다. class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CoopServer := preload("res://mobile/coop/coop_server.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")

signal start_pressed()
signal rank_pressed()

const W := 960.0
const H := 1660.0  # 내용 전체 높이 — 화면이 낮으면 통째로 줄인다
const HERO := 190.0
const TITLE_Y := 256.0
const REC_Y := 330.0  # 내 기록 카드
const REC_H := 230.0
const START_Y := 626.0
const START_H := 150.0
const RULE_Y := 850.0
const RULE_H := 330.0
const RW_Y := 1250.0
const RW_H := 400.0
const RANK_BTN := Rect2(0.0, 170.0, 220.0, 72.0)
const ORANGE := Color("ffa52e")
const ORANGE_DEEP := Color("d1740a")

var view := Vector2(1080.0, 1920.0)
var top := 0.0  # 위 고정 바 아랫변
var bottom := 0.0  # 아래 탭 바 윗변
var start_btn: Button
var rank_btn: Button
var week_rank := -1  # 이번 주 내 순위 (-1 = 모름 · 0 = 순위 밖)
var _req := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_btn = Button.new()
	start_btn.name = "CoopStart"
	start_btn.text = tr("COOP_START")
	UiKit.btn_play(start_btn, 60)
	start_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		start_pressed.emit())
	add_child(start_btn)
	rank_btn = Button.new()
	rank_btn.name = "CoopRank"
	rank_btn.text = tr("BATTLE_RANK_BTN")
	rank_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(rank_btn, 28)
	rank_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		rank_pressed.emit())
	add_child(rank_btn)
	resized.connect(_place)
	_place()


func _scale() -> float:
	return minf(1.0, minf((bottom - top - 40.0) / H, (view.x - 60.0) / W))


## 내용이 차지하는 자리 (테스트가 두 바 사이인지 본다).
func content_rect() -> Rect2:
	var s := _scale()
	var h := H * s
	return Rect2((view.x - W * s) / 2.0, top + (bottom - top - h) / 2.0, W * s, h)


func _place() -> void:
	if start_btn == null:
		return
	var r := content_rect()
	var s := _scale()
	start_btn.position = r.position + Vector2(120.0, START_Y) * s
	start_btn.size = Vector2(W - 240.0, START_H) * s
	start_btn.add_theme_font_size_override("font_size", int(60 * s))
	rank_btn.position = r.position + RANK_BTN.position * s
	rank_btn.size = RANK_BTN.size * s
	rank_btn.add_theme_font_size_override("font_size", int(28 * s))


## 탭에 들어설 때 — 다시 그리고 이번 주 순위를 서버에 묻는다(서버가 없으면 `-`).
func refresh() -> void:
	_place()
	queue_redraw()
	if not CoopServer.available():
		return
	_req += 1
	var req := _req
	var d: Dictionary = await CoopServer.rank_board(1, 0)
	if req != _req or not is_inside_tree():
		return
	if d.has("me"):
		week_rank = int((d.me as Dictionary).get("rank", 0)) if d.me is Dictionary else 0
		queue_redraw()


func _draw() -> void:
	UiKit.paint_backdrop(self, view, 0, true)
	var r := content_rect()
	var s := _scale()
	draw_set_transform(r.position, 0.0, Vector2(s, s))
	UiKit.draw_tex(self, "coop_hero.png", Rect2((W - HERO) / 2.0, 0.0, HERO, HERO))
	UiKit.center_text_outlined(self, tr("COOP_TITLE"), TITLE_Y, W - 80.0, 80, UiKit.WHITE, 40.0,
			12, UiKit.font_black())
	_draw_record()
	_draw_rules()
	_draw_rewards()
	draw_set_transform(Vector2.ZERO)


func _card(r: Rect2, face := UiKit.WHITE) -> void:
	UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 10.0), r.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, r, face, 40, 5)


## 내 기록 카드: 팀 그림 · `우리 팀 최고 기록` n층 | 트로피(대전과 함께 쓰는 값 — 등급 그림 + 숫자) · 이번 주 순위.
func _draw_record() -> void:
	var card := Rect2(0.0, REC_Y, W, REC_H)
	_card(card)
	var plate := Rect2(18.0, REC_Y + 18.0, REC_H - 36.0, REC_H - 36.0)
	UiKit.round_rect(self, plate, Color("ffe9c8"), 28)
	UiKit.draw_tex(self, "coop_team.png", plate.grow(-12.0))
	var x := plate.end.x + 30.0
	var mid := 560.0  # 오른쪽 칸 시작
	UiKit.text(self, tr("COOP_LOBBY_BEST"), Vector2(x, REC_Y + 62.0), 28, ORANGE_DEEP, true, 0, mid - x - 20.0)
	UiKit.text(self, tr("HUD_FLOOR").format({"n": UiKit.commas(CoopRules.best())}),
			Vector2(x, REC_Y + 150.0), 76, UiKit.TEXT, true, 0, mid - x - 20.0)
	var box := Rect2(mid, REC_Y + 18.0, W - mid - 18.0, REC_H - 36.0)
	UiKit.round_rect(self, box, Color("eef3f8"), 26)
	var cx := box.get_center().x
	# 위: 트로피 — 등급 그림 + `트로피 n` (대전과 같은 값)
	var t := Store.trophy()
	var icon := 64.0
	var label := tr("BATTLE_TROPHY_N").format({"n": UiKit.commas(t)})
	var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(t)))
	var lw := minf(UiKit.text_width(label, 32, true), box.size.x - icon - 40.0)
	var lx := cx - (icon + 12.0 + lw) / 2.0
	if tex != null:
		draw_texture_rect(tex, Rect2(lx, box.position.y + 14.0, icon, icon), false)
	UiKit.text(self, label, Vector2(lx + icon + 12.0, box.position.y + 58.0), 32, Rules.tier_color(t).darkened(0.4),
			true, 0, box.size.x - icon - 40.0)
	UiKit.text(self, tr("COOP_LOBBY_TROPHY_SHARED"), Vector2(cx, box.position.y + 100.0), 19, UiKit.MUTED, true, 1,
			box.size.x - 16.0)
	draw_rect(Rect2(box.position.x + 24.0, box.position.y + 114.0, box.size.x - 48.0, 3.0), UiKit.PANEL_LINE)
	# 아래: 이번 주 순위
	var rk := "-"
	if week_rank > 0:
		rk = tr("RANK_POSITION").format({"rank": UiKit.commas(week_rank)})
	UiKit.text(self, tr("COOP_LOBBY_WEEK_RANK"), Vector2(box.position.x + 24.0, box.position.y + 164.0), 22,
			UiKit.MUTED, true, 0, box.size.x * 0.5)
	UiKit.text(self, rk, Vector2(box.end.x - 24.0, box.position.y + 168.0), 34, UiKit.TEXT, true, 2,
			box.size.x * 0.45)


## 규칙 세 줄: 그림 · 굵은 제목 · 회색 설명 (협동 안내 창과 같은 글).
func _draw_rules() -> void:
	var card := Rect2(0.0, RULE_Y, W, RULE_H)
	_card(card)
	var rows := [
		["coop_team.png", tr("COOP_RULE_TEAM").format({"n": CoopRules.PLAYERS}), tr("COOP_RULE_TEAM_DESC")],
		["coop_revive.png", tr("COOP_RULE_REVIVE").format({"n": int(CoopRules.REVIVE_TIME)}),
				tr("COOP_RULE_REVIVE_DESC").format({"n": int(CoopRules.INVULN_TIME)})],
		["ghost_cat.png", tr("COOP_RULE_END"), tr("COOP_RULE_END_DESC")],
	]
	var rh := (RULE_H - 30.0) / rows.size()
	for i in rows.size():
		var y := RULE_Y + 15.0 + rh * i
		if i > 0:
			draw_rect(Rect2(48.0, y - 1.5, W - 96.0, 3.0), UiKit.PANEL_LINE)
		var d := rh - 16.0
		UiKit.draw_tex(self, str(rows[i][0]), Rect2(60.0, y + 8.0, d, d))
		UiKit.text(self, str(rows[i][1]), Vector2(d + 100.0, y + rh / 2.0 - 6.0), 34, UiKit.TEXT, true, 0,
				W - d - 140.0)
		UiKit.text(self, str(rows[i][2]), Vector2(d + 100.0, y + rh / 2.0 + 30.0), 24, UiKit.MUTED, false, 0,
				W - d - 140.0)


## 팀 보상표: 1층마다 코인 · 층 구간 캔 네 칸(내 최고 기록이 닿은 칸은 노랗게) · 하루 보상 판 수.
func _draw_rewards() -> void:
	var card := Rect2(0.0, RW_Y, W, RW_H)
	_card(card, UiKit.CARD_SKY)
	UiKit.draw_tex(self, "coop_reward.png", Rect2(40.0, RW_Y + 18.0, 84.0, 84.0))
	UiKit.text(self, tr("COOP_RW_HEAD"), Vector2(140.0, RW_Y + 74.0), 34, UiKit.BROWN, true, 0, W - 180.0)
	var left := maxi(0, CoopRules.DAILY_REWARD_RUNS - CoopRules.rewarded_today())
	UiKit.text(self, tr("COOP_LOBBY_TODAY") + "  %d / %d" % [left, CoopRules.DAILY_REWARD_RUNS],
			Vector2(W - 40.0, RW_Y + 72.0), 24, UiKit.ORANGE_DEEP if left > 0 else UiKit.MUTED, true, 2, 300.0)
	UiKit.coin_icon(self, Vector2(70.0, RW_Y + 146.0), 46.0)
	UiKit.text(self, tr("COOP_RW_GOLD").format({"n": CoopRules.GOLD_PER_FLOOR}), Vector2(106.0, RW_Y + 158.0),
			30, UiKit.TEXT, true, 0, W / 2.0 - 120.0)
	var ttex := UiKit.tex(Rules.tier_image(Rules.tier_index(Store.trophy())))
	if ttex != null:
		draw_texture_rect(ttex, Rect2(W / 2.0 - 4.0, RW_Y + 120.0, 52.0, 52.0), false)
	UiKit.text(self, tr("COOP_RW_TROPHY").format({"n": CoopRules.TROPHY_FLOORS, "max": CoopRules.TROPHY_MAX}),
			Vector2(W / 2.0 + 56.0, RW_Y + 158.0), 30, UiKit.TEXT, true, 0, W / 2.0 - 96.0)
	var tiers: Array = CoopRules.CAN_TIERS.duplicate()
	tiers.reverse()  # 낮은 층부터
	var best := CoopRules.best()
	var gap := 16.0
	var cw := (W - 80.0 - gap * (tiers.size() - 1)) / tiers.size()
	for i in tiers.size():
		# 높이 100 미만 — 흰 상자가 블록 스킨 카드 틀(위·아래로 내미는 테)로 바뀌지 않게 (UiKit._jelly_card)
		var r := Rect2(40.0 + i * (cw + gap), RW_Y + 200.0, cw, 96.0)
		var hit := best >= int(tiers[i][0])
		UiKit.round_rect(self, r, UiKit.YELLOW if hit else UiKit.WHITE, 18)
		UiKit.text(self, tr("HUD_FLOOR").format({"n": int(tiers[i][0])}), Vector2(r.get_center().x,
				r.position.y + 38.0), 28, UiKit.TEXT, true, 1, cw - 12.0)
		UiKit.can_icon(self, Vector2(r.get_center().x - 28.0, r.position.y + 68.0), 34.0)
		UiKit.text(self, "x%d" % int(tiers[i][1]), Vector2(r.get_center().x - 6.0, r.position.y + 80.0), 28,
				UiKit.TEXT, true, 0, cw / 2.0)
	var note := tr("COOP_RW_NOTE").format({"max": CoopRules.DAILY_REWARD_RUNS}) if left > 0 \
			else tr("COOP_RW_DONE")
	UiKit.text(self, note, Vector2(W / 2.0, RW_Y + 352.0), 24, UiKit.MUTED if left > 0 else UiKit.ORANGE_DEEP,
			false, 1, W - 80.0)
