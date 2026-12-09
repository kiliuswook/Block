extends "res://core/scripts/bm_popup.gd"
## 협동 보상 정보 팝업 — 로비 `멀티` 탭 협동 카드의 보상(선물) 아이콘 (2026-12-09 원더 "각 모드의 설명과 보상정보는
## 아이콘버튼으로 빼서 팝업으로"). 팀 보상표(1층마다 코인 · 층 구간 캔 · 오늘 남은 보상) + 주간 보상 안내(멀티 순위 하나 —
## 대전과 같은 주간 최종 랭킹 보상). 값은 coop_rules.gd 상수를 그대로 읽는다. docs/systems/coop.md 4·8절.
## class_name 없음 — preload.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")

const RW_Y := 0.0
const RW_H := 380.0
const WEEK_Y := 410.0
const WEEK_H := 150.0


func _card_size() -> Vector2:
	return Vector2(900.0, 780.0)


func _ready() -> void:
	super()
	_set_title(tr("COOP_RW_TITLE"))


func open() -> void:
	_clear_body()
	var w := _body.size.x
	_plate(Rect2(0.0, RW_Y, w, RW_H), _draw_team)
	_plate(Rect2(0.0, WEEK_Y, w, WEEK_H), _draw_week)
	_show()


## 팀 보상표: 1층마다 코인 · 층 구간 캔 네 칸(내 최고 기록이 닿은 칸은 노랗게) · 하루 보상 판 수.
func _draw_team(ci: Control) -> void:
	var w := ci.size.x
	UiKit.draw_tex(ci, "coop_reward.png", Rect2(0.0, 0.0, 76.0, 76.0))
	UiKit.text(ci, tr("COOP_RW_HEAD"), Vector2(92.0, 50.0), 28, UiKit.BROWN, true, 0, w - 100.0)
	var left := maxi(0, CoopRules.DAILY_REWARD_RUNS - CoopRules.rewarded_today())
	UiKit.coin_icon(ci, Vector2(28.0, 122.0), 44.0)
	UiKit.text(ci, tr("COOP_RW_GOLD").format({"n": CoopRules.GOLD_PER_FLOOR}), Vector2(62.0, 134.0), 28,
			UiKit.TEXT, true, 0, w / 2.0 - 70.0)
	UiKit.text(ci, tr("COOP_LOBBY_TODAY") + "  %d / %d" % [left, CoopRules.DAILY_REWARD_RUNS],
			Vector2(w, 134.0), 24, UiKit.ORANGE_DEEP if left > 0 else UiKit.MUTED, true, 2, w / 2.0 - 10.0)
	var tiers: Array = CoopRules.CAN_TIERS.duplicate()
	tiers.reverse()  # 낮은 층부터
	var best := CoopRules.best()
	var gap := 14.0
	var cw := (w - gap * (tiers.size() - 1)) / tiers.size()
	for i in tiers.size():
		var r := Rect2(i * (cw + gap), 172.0, cw, 96.0)
		var hit := best >= int(tiers[i][0])
		UiKit.round_rect(ci, r, UiKit.YELLOW if hit else UiKit.PANEL, 16)
		UiKit.text(ci, tr("HUD_FLOOR").format({"n": int(tiers[i][0])}), Vector2(r.get_center().x,
				r.position.y + 38.0), 26, UiKit.TEXT, true, 1, cw - 12.0)
		UiKit.can_icon(ci, Vector2(r.get_center().x - 26.0, r.position.y + 68.0), 32.0)
		UiKit.text(ci, "x%d" % int(tiers[i][1]), Vector2(r.get_center().x - 6.0, r.position.y + 80.0), 26,
				UiKit.TEXT, true, 0, cw / 2.0)
	var note := tr("COOP_RW_NOTE").format({"max": CoopRules.DAILY_REWARD_RUNS}) if left > 0 \
			else tr("COOP_RW_DONE")
	UiKit.text(ci, note, Vector2(w / 2.0, 318.0), 22, UiKit.MUTED if left > 0 else UiKit.ORANGE_DEEP, false, 1, w)
	UiKit.text(ci, tr("COOP_RW_TROPHY_NOTE"), Vector2(w / 2.0, 356.0), 22, UiKit.MUTED, false, 1, w)


## 주간 보상 — 협동 판도 멀티 순위(트로피)에 들어가 대전과 같은 주간 최종 랭킹 보상을 받는다.
func _draw_week(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, ci.size.y), Color("fff4d6"), 18)
	UiKit.art_icon(ci, "art_trophy.png", Vector2(66.0, ci.size.y / 2.0), 96.0)
	UiKit.text(ci, tr("COOP_RW_WEEK"), Vector2(130.0, 62.0), 28, UiKit.BROWN, true, 0, w - 150.0)
	UiKit.text(ci, tr("COOP_RW_WEEK_DESC"), Vector2(130.0, 106.0), 22, UiKit.MUTED, false, 0, w - 150.0)
