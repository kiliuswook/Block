extends "res://core/scripts/bm_popup.gd"
## 멀티 모드 설명 팝업 — 로비 `멀티` 탭 모드 카드의 설명(ⓘ) 아이콘 (2026-12-09 원더 "각 모드의 설명과 보상정보는
## 아이콘버튼으로 빼서 팝업으로"). docs/systems/lobby.md 10절.
## 대전: 안내 세 줄(4명 동시 · 방해 막대 · 트로피) + 등급 줄(메달 다섯). 협동: 규칙 세 줄(한 우물 · 부활 · 끝) +
## 트로피 두 줄(팀 몫 · 팀 안 순위 몫). 값은 battle_rules.gd · coop_rules.gd 를 그대로 읽는다. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")

const ROWS_Y := 0.0
const ROWS_H := 420.0
const LOW_Y := 450.0  # 아래 판 (대전 등급 줄 · 협동 트로피)
const LOW_H := 360.0

var mode := "battle"


func _card_size() -> Vector2:
	return Vector2(900.0, 1020.0)


func open(m: String) -> void:
	mode = m
	_set_title(tr("BATTLE_TITLE" if mode == "battle" else "COOP_TITLE"))
	_clear_body()
	var w := _body.size.x
	_plate(Rect2(0.0, ROWS_Y, w, ROWS_H), _draw_rows)
	_plate(Rect2(0.0, LOW_Y, w, LOW_H), _draw_tiers if mode == "battle" else _draw_coop_trophy)
	_show()


## 안내 세 줄: 그림 · 굵은 제목 · 회색 설명 (코드 도형 없이 그림 아이콘만).
func _draw_rows(ci: Control) -> void:
	var rows: Array = []
	if mode == "battle":
		rows = [
			["battle_hero.png", tr("BATTLE_INFO_PLAYERS"), tr("BATTLE_INFO_PLAYERS_DESC")],
			["art_bedrock.png", tr("BATTLE_INFO_ATTACK"), tr("BATTLE_INFO_ATTACK_DESC")],
			["art_trophy.png", tr("BATTLE_INFO_TROPHY"), tr("BATTLE_INFO_TROPHY_DESC")],
		]
	else:
		rows = [
			["coop_team.png", tr("COOP_RULE_TEAM").format({"n": CoopRules.PLAYERS}), tr("COOP_RULE_TEAM_DESC")],
			["coop_revive.png", tr("COOP_RULE_REVIVE").format({"n": int(CoopRules.REVIVE_TIME)}),
					tr("COOP_RULE_REVIVE_DESC").format({"n": int(CoopRules.INVULN_TIME)})],
			["ghost_cat.png", tr("COOP_RULE_END"), tr("COOP_RULE_END_DESC")],
		]
	var rh := ci.size.y / rows.size()
	for i in rows.size():
		var y := rh * i
		if i > 0:
			ci.draw_rect(Rect2(20.0, y - 1.5, ci.size.x - 40.0, 3.0), UiKit.PANEL_LINE)
		var d := minf(110.0, rh - 20.0)
		var c := Vector2(20.0 + d / 2.0, y + rh / 2.0)
		UiKit.draw_tex(ci, str(rows[i][0]), Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)))
		var x := d + 44.0
		UiKit.text(ci, str(rows[i][1]), Vector2(x, y + rh / 2.0 - 10.0), 32, UiKit.TEXT, true, 0, ci.size.x - x - 10.0)
		UiKit.text(ci, str(rows[i][2]), Vector2(x, y + rh / 2.0 + 30.0), 22, UiKit.MUTED, false, 0,
				ci.size.x - x - 10.0)


## 등급 줄 — 메달 다섯, 지금 등급은 크게 + 노란 테, 아래에 시작 점수.
func _draw_tiers(ci: Control) -> void:
	UiKit.text(ci, tr("MULTI_INFO_TIERS"), Vector2(4.0, 34.0), 28, UiKit.BROWN, true, 0, ci.size.x - 8.0)
	var cur := Rules.tier_index(Store.trophy())
	var cw := ci.size.x / Rules.TIERS.size()
	for i in Rules.TIERS.size():
		var c := Vector2(cw * (i + 0.5), 150.0)
		var rr := 58.0 if i == cur else 46.0
		if i == cur:
			ci.draw_circle(c, rr + 8.0, UiKit.YELLOW)
			ci.draw_circle(c, rr + 2.0, UiKit.WHITE)
		var tex := UiKit.tex(Rules.tier_image(i))
		if tex != null:
			var d := rr * 2.1
			ci.draw_texture_rect(tex, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
		UiKit.text(ci, tr(Rules.TIERS[i][0]), Vector2(c.x, 252.0), 26, UiKit.TEXT, true, 1, cw - 8.0)
		UiKit.text(ci, UiKit.commas(int(Rules.TIERS[i][1])) + "+", Vector2(c.x, 288.0), 22, UiKit.MUTED, true, 1,
				cw - 8.0)
	UiKit.text(ci, tr("MULTI_INFO_TROPHY_NOTE"), Vector2(ci.size.x / 2.0, 340.0), 20, UiKit.MUTED, false, 1,
			ci.size.x - 10.0)


## 협동 트로피: 팀 몫(목표 층수) · 팀 안 순위 몫(1~4위 칸).
func _draw_coop_trophy(ci: Control) -> void:
	UiKit.text(ci, tr("COOP_INFO_TROPHY"), Vector2(4.0, 34.0), 28, UiKit.BROWN, true, 0, ci.size.x - 8.0)
	var t := Store.trophy()
	var r := Rect2(0.0, 60.0, ci.size.x, 96.0)
	UiKit.round_rect(ci, r, UiKit.PANEL, 14)
	UiKit.text(ci, tr("COOP_INFO_TEAM").format({"n": CoopRules.goal_floors(t), "max": CoopRules.TROPHY_TEAM_MAX}),
			Vector2(24.0, r.position.y + 42.0), 26, UiKit.TEXT, true, 0, ci.size.x - 48.0)
	UiKit.text(ci, tr("COOP_INFO_TEAM_DESC"), Vector2(24.0, r.position.y + 78.0), 20, UiKit.MUTED, false, 0,
			ci.size.x - 48.0)
	UiKit.text(ci, tr("COOP_INFO_PLACE"), Vector2(4.0, 206.0), 26, UiKit.TEXT, true, 0, ci.size.x - 8.0)
	var gap := 12.0
	var cw := (ci.size.x - gap * 3.0) / 4.0
	for i in 4:
		var cell := Rect2(i * (cw + gap), 226.0, cw, 92.0)
		var d := int(CoopRules.TROPHY_PLACE[i + 1])
		UiKit.round_rect(ci, cell, Color("fff4d6") if i == 0 else UiKit.PANEL, 14)
		UiKit.text(ci, tr("RANK_POSITION").format({"rank": i + 1}), Vector2(cell.get_center().x, cell.position.y + 38.0),
				24, UiKit.TEXT, true, 1, cw - 10.0)
		UiKit.text(ci, ("+%d" % d) if d > 0 else str(d), Vector2(cell.get_center().x, cell.position.y + 76.0), 28,
				UiKit.GREEN_DEEP if d > 0 else UiKit.RED, true, 1, cw - 10.0)
	UiKit.text(ci, tr("COOP_INFO_PLACE_DESC"), Vector2(ci.size.x / 2.0, 350.0), 20, UiKit.MUTED, false, 1,
			ci.size.x - 10.0)
