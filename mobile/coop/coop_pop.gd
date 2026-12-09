extends "res://core/scripts/bm_popup.gd"
## 협동 모드 안내 창 — 플레이 탭 [냥이 협동] 카드를 누르면 뜬다 (docs/systems/coop.md 4절).
## 그림 · 내 협동 최고 기록·오늘 남은 보상 · 규칙 세 줄 · 팀 보상표 · [같이 오르기 시작].
## 값은 coop_rules.gd 상수를 그대로 읽는다. class_name 없음 — preload.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const COOP_SCENE := "res://mobile/coop/coop_main.tscn"

## 본문 좌표 (폭 820)
const HERO := 300.0
const SUB_Y := 306.0
const RULE_Y := 372.0
const RULE_H := 336.0
const RW_Y := 728.0
const RW_H := 300.0
const START_Y := 1066.0
const START_H := 140.0

var _start_btn: Button


func _card_size() -> Vector2:
	return Vector2(900.0, 1380.0)


func _ready() -> void:
	super()
	_set_title(tr("COOP_TITLE"))


func open() -> void:
	_clear_body()
	var w := _body.size.x
	_plate(Rect2(0.0, 0.0, w, HERO), func(ci: Control) -> void:
		UiKit.draw_tex(ci, "coop_hero.png", Rect2((ci.size.x - HERO) / 2.0, 0.0, HERO, HERO)))
	var left := maxi(0, CoopRules.DAILY_REWARD_RUNS - CoopRules.rewarded_today())
	_text_label(Rect2(0.0, SUB_Y, w, 44.0), tr("COOP_SUB").format({"best": CoopRules.best(),
			"n": left, "max": CoopRules.DAILY_REWARD_RUNS}), 28, UiKit.TEXT, true, true)
	_plate(Rect2(0.0, RULE_Y, w, RULE_H), _draw_rules)
	_plate(Rect2(0.0, RW_Y, w, RW_H), _draw_rewards.bind(left))
	_start_btn = Button.new()
	_start_btn.name = "CoopStart"
	_start_btn.text = tr("COOP_START")
	_start_btn.focus_mode = Control.FOCUS_NONE
	UiKit.btn_play(_start_btn, 56)
	_start_btn.position = Vector2(60.0, START_Y)
	_start_btn.size = Vector2(w - 120.0, START_H)
	_start_btn.pressed.connect(start)
	_body.add_child(_start_btn)
	_show()


## 협동 판으로 (1단계: 나 + AI 동료 셋 — 자리 구성은 coop_main 이 offline_setup 으로 짓는다).
func start() -> void:
	Sfx.play("click")
	if Engine.has_meta("coop_setup"):
		Engine.remove_meta("coop_setup")
	get_tree().change_scene_to_file(COOP_SCENE)


## 규칙 세 줄: 그림 · 굵은 제목 · 회색 설명.
func _draw_rules(ci: Control) -> void:
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 24)
	var rows := [
		["coop_team.png", tr("COOP_RULE_TEAM").format({"n": CoopRules.PLAYERS}), tr("COOP_RULE_TEAM_DESC")],
		["coop_revive.png", tr("COOP_RULE_REVIVE").format({"n": int(CoopRules.REVIVE_TIME)}),
				tr("COOP_RULE_REVIVE_DESC").format({"n": int(CoopRules.INVULN_TIME)})],
		["ghost_cat.png", tr("COOP_RULE_END"), tr("COOP_RULE_END_DESC")],
	]
	var rh := ci.size.y / rows.size()
	for i in rows.size():
		var y := rh * i
		if i > 0:
			ci.draw_rect(Rect2(30.0, y - 1.5, ci.size.x - 60.0, 3.0), UiKit.PANEL_LINE)
		var d := rh - 20.0
		UiKit.draw_tex(ci, str(rows[i][0]), Rect2(24.0, y + 10.0, d, d))
		UiKit.text(ci, str(rows[i][1]), Vector2(d + 50.0, y + rh / 2.0 - 6.0), 32, UiKit.TEXT, true, 0,
				ci.size.x - d - 70.0)
		UiKit.text(ci, str(rows[i][2]), Vector2(d + 50.0, y + rh / 2.0 + 30.0), 22, UiKit.MUTED, false, 0,
				ci.size.x - d - 70.0)


## 팀 보상표: 제목(+ 보상 그림) · 1층마다 코인 · 층 구간 캔 네 칸(내 최고 기록이 닿은 칸은 노랗게).
func _draw_rewards(ci: Control, left: int) -> void:
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 24)
	UiKit.draw_tex(ci, "coop_reward.png", Rect2(20.0, 12.0, 76.0, 76.0))
	UiKit.text(ci, tr("COOP_RW_HEAD"), Vector2(108.0, 52.0), 28, UiKit.BROWN, true, 0, ci.size.x - 130.0)
	UiKit.coin_icon(ci, Vector2(44.0, 120.0), 40.0)
	UiKit.text(ci, tr("COOP_RW_GOLD").format({"n": CoopRules.GOLD_PER_FLOOR}), Vector2(74.0, 132.0), 28,
			UiKit.TEXT, true, 0, ci.size.x - 190.0)
	var tiers: Array = CoopRules.CAN_TIERS.duplicate()
	tiers.reverse()  # 낮은 층부터
	var best := CoopRules.best()
	var gap := 12.0
	var cw := (ci.size.x - 40.0 - gap * (tiers.size() - 1)) / tiers.size()
	for i in tiers.size():
		var r := Rect2(20.0 + i * (cw + gap), 160.0, cw, 92.0)
		var hit := best >= int(tiers[i][0])
		UiKit.round_rect(ci, r, UiKit.YELLOW if hit else UiKit.WHITE, 16)
		UiKit.text(ci, tr("HUD_FLOOR").format({"n": int(tiers[i][0])}), Vector2(r.get_center().x, r.position.y + 36.0),
				24, UiKit.TEXT, true, 1, cw - 12.0)
		UiKit.can_icon(ci, Vector2(r.get_center().x - 26.0, r.position.y + 66.0), 30.0)
		UiKit.text(ci, "x%d" % int(tiers[i][1]), Vector2(r.get_center().x - 6.0, r.position.y + 76.0), 24,
				UiKit.TEXT, true, 0, cw / 2.0)
	var note := tr("COOP_RW_NOTE").format({"max": CoopRules.DAILY_REWARD_RUNS}) if left > 0 \
			else tr("COOP_RW_DONE")
	UiKit.text(ci, note, Vector2(ci.size.x / 2.0, 286.0), 20, UiKit.MUTED if left > 0 else UiKit.ORANGE_DEEP,
			false, 1, ci.size.x - 40.0)
