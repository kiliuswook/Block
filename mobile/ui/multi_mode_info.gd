extends "res://core/scripts/bm_popup.gd"
## 멀티 모드 설명 팝업 — 로비 `멀티` 탭 모드 카드의 설명(ⓘ) 아이콘 (2026-12-09 원더 "각 모드의 설명과 보상정보는
## 아이콘버튼으로 빼서 팝업으로"). docs/systems/lobby.md 10절.
## 대전: 안내 세 줄(4명 동시 · 방해 막대 · 트로피) + 등급 줄(메달 다섯). 협동: 규칙 세 줄(한 우물 · 부활 2번 · 끝) +
## 순위별 트로피(1~4위 칸, 지금 트로피로 계산). 값은 battle_rules.gd · coop_rules.gd 를 그대로 읽는다. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")

const ROWS_Y := 0.0
const ROWS_H := 420.0
const LOW_Y := 450.0  # 아래 판 (대전 등급 줄 · 협동 트로피)
const LOW_H := 470.0  # 2026-12-25 UI/UX 2차: 360 → 470 — 협동 안내 글을 줄이지 않고 두 줄로

var mode := "battle"


func _card_size() -> Vector2:
	return Vector2(900.0, 1130.0)  # 2026-12-25: 1020 → 1130 (아래 판 +110)


func open(m: String) -> void:
	mode = m
	_set_title(tr("BATTLE_TITLE" if mode == "battle" else "COOP_TITLE"))
	_clear_body()
	# 대전은 아래 판이 짧고 위 줄 설명이 길다 — 위 판 +80 (2026-12-25 2차: 두 줄에 맞춰 35 px 로 줄던 설명을 세 줄까지)
	# 12-25 5차 76: 협동도 위 판 +80 — 세 줄 설명 줄의 제목이 위 구분선에 붙었다
	var up := 80.0
	_resize_h(1020.0 + up if mode == "battle" else _card_size().y + up)
	var w := _body.size.x
	_plate(Rect2(0.0, ROWS_Y, w, ROWS_H + up), _draw_rows)
	_plate(Rect2(0.0, LOW_Y + up, w, LOW_H), _draw_tiers if mode == "battle" else _draw_coop_trophy)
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
			# 2026-12-11 부활 없앰 → 부활 줄 대신 방해 막대 줄 (MAX_REVIVES 를 되살리면 예전 줄)
			["coop_revive.png", tr("COOP_RULE_REVIVE").format({"n": int(CoopRules.REVIVE_TIME),
					"max": CoopRules.MAX_REVIVES}), tr("COOP_RULE_REVIVE_DESC").format({"n": int(CoopRules.INVULN_TIME)})]
					if CoopRules.MAX_REVIVES > 0 else
					["art_bedrock.png", tr("COOP_RULE_JAM"), tr("COOP_RULE_JAM_DESC")],
			["ghost_e2", tr("COOP_RULE_END"), tr("COOP_RULE_END_DESC")],
		]
	var rh := ci.size.y / rows.size()
	for i in rows.size():
		var y := rh * i
		if i > 0:
			ci.draw_rect(Rect2(20.0, y - 1.5, ci.size.x - 40.0, 3.0), UiKit.PANEL_LINE)
		var d := minf(110.0, rh - 20.0)
		var c := Vector2(20.0 + d / 2.0, y + rh / 2.0)
		if rows[i][0] == "ghost_e2":
			preload("res://core/scripts/ghost_e2.gd").paint(ci, c, d, 0.2, true, 0.0)
		else:
			UiKit.draw_tex(ci, str(rows[i][0]), Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)))
		var x := d + 44.0
		var w := ci.size.x - x - 10.0
		# 설명이 긴 언어는 두 줄로 — 제목을 그만큼 올린다 (2026-12-18 언어별 글자 넘침)
		# 두 줄에 안 들어가면(글자가 줄어들면) 세 줄까지 — 줄이지 않는다 (2026-12-25 2차)
		var full := UiKit.fs_at(ci, 22)
		var wl := UiKit.wrap_lines(str(rows[i][2]), 22, false, w, 2, ci)
		var n := 3 if int(wl[0]) < full else wl.size() - 1
		var lh := UiKit.font().get_height(full)
		var lift := lh * (n - 1) / 2.0
		UiKit.text(ci, str(rows[i][1]), Vector2(x, y + rh / 2.0 - 10.0 - lift), 32, UiKit.TEXT, true, 0, w)
		UiKit.text_wrap(ci, str(rows[i][2]), Vector2(x, y + rh / 2.0 + 30.0 - lift), 22, UiKit.MUTED, false, w, n)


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
	# 두 줄까지 — 한 줄에 맞춰 화면 35 px 로 줄었다 (2026-12-25 2차)
	UiKit.text_wrap(ci, tr("MULTI_INFO_TROPHY_NOTE"), Vector2(ci.size.x / 2.0, 340.0), 20, UiKit.DESC_INK, false,
			ci.size.x - 10.0, 2, 1)


## 협동 트로피: 판 순위(탈락 순서)별 1~4위 칸 — 값은 지금 내 트로피와 같은 점수의 사람 상대 셋으로
## CoopRules.trophy_delta 를 돌린 것(2026-12-16 상대 트로피 반영 — 그 아래 한 줄이 높은·낮은 상대를 알린다).
func _draw_coop_trophy(ci: Control) -> void:
	UiKit.text(ci, tr("COOP_INFO_TROPHY"), Vector2(4.0, 34.0), 28, UiKit.BROWN, true, 0, ci.size.x - 8.0)
	# 2026-12-25 UI/UX 2차: 한 줄에 맞춰 25 px 로 줄던 안내 글을 줄바꿈으로 (36 px 단계 그대로)
	var top := _wrap(ci, tr("COOP_INFO_PLACE"), 80.0, ci.size.x - 8.0, 0) + 12.0
	var t := Store.trophy()
	var gap := 12.0
	var cw := (ci.size.x - gap * 3.0) / 4.0
	for i in 4:
		var cell := Rect2(i * (cw + gap), top, cw, 150.0)
		var d := CoopRules.trophy_delta(t, i + 1, [[t, false], [t, false], [t, false]])
		UiKit.round_rect(ci, cell, Color("fff4d6") if i == 0 else UiKit.PANEL, 14)
		UiKit.text(ci, tr("RANK_POSITION").format({"rank": i + 1}), Vector2(cell.get_center().x, cell.position.y + 50.0),
				28, UiKit.TEXT, true, 1, cw - 10.0)
		UiKit.text(ci, ("+%d" % d) if d > 0 else str(d), Vector2(cell.get_center().x, cell.position.y + 112.0), 40,
				UiKit.GREEN_TEXT if d > 0 else UiKit.RED_TEXT, true, 1, cw - 10.0)
	var y := _wrap(ci, tr("COOP_INFO_ELO"), top + 190.0, ci.size.x - 10.0, 1)
	_wrap(ci, tr("COOP_INFO_PLACE_DESC"), y + 6.0, ci.size.x - 10.0, 1)


## 회색 설명 글을 두 줄까지 줄바꿈해 그리고 다음 줄 기준선을 돌려준다 (align 0 = 왼쪽 4, 1 = 가운데).
func _wrap(ci: Control, s: String, base_y: float, w: float, align: int) -> float:
	var lines := UiKit.wrap_lines(s, 22, false, w, 2, ci)
	var x := 4.0 if align == 0 else ci.size.x / 2.0
	var n := UiKit.text_wrap(ci, s, Vector2(x, base_y), 22, UiKit.MUTED, false, w, 2, align)
	return base_y + UiKit.font().get_height(int(lines[0])) * n
