extends "res://core/scripts/bm_popup.gd"
## 대전 보상 정보 팝업 — 로비 `대전` 탭의 `보상 정보` 버튼(2026-12-07 원더). 판 순위 카드 · 주 끝 등급 카드 ·
## 주간 최종 랭킹(카드 + 캔)을 한 장에 보여 준다. 값은 battle_reward.gd 상수를 그대로 읽는다(따로 적지 않는다).
## docs/systems/battle.md 10.4절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")

const ROW_H := 60.0
const ROW_GAP := 8.0
const HEAD_H := 46.0
## 섹션 시작 y (본문 좌표)
const PLACE_Y := 92.0
const TIER_Y := 250.0
const RANK_Y := 660.0
const NOTE_Y := 1066.0
const NOTE_PAD := 30.0  # 2026-12-25 UI/UX: 아래 안내 세 줄 칸을 넓힌다 (줄어 33 px 이었다)


func _card_size() -> Vector2:
	return Vector2(900.0, 1420.0 + NOTE_PAD)  # 글자 5단계(2026-12-19) — 아래 안내 세 줄이 들어가게 1300 → 1420


func _ready() -> void:
	super()
	_set_title(tr("BATTLE_RW_TITLE"))


func open() -> void:
	_clear_body()
	var w := _body.size.x
	var cat := GameState.battle_cat()
	var nm := tr(str(GameState.get_cat(cat).name)) if cat != "" else ""
	# 2026-12-25 UI/UX 덜어내기: 아래 줄 '보상은 모두 이번 기간 보상 카드 냥이다냥(카드 1장 = 냥이 1마리)' 은
	# 이 줄과 같은 말이라 뺐다(36 px 단계에서 두 줄이 안 들어가 26 px 로 줄었다). 이 줄이 두 줄까지 쓴다.
	_text_label(Rect2(0.0, -8.0, w, 92.0), tr("BATTLE_RW_CAT").format({"name": nm}), 28, UiKit.TEXT,
			true, true)
	_plate(Rect2(0.0, PLACE_Y, w, TIER_Y - PLACE_Y - 16.0), _draw_place)
	_plate(Rect2(0.0, TIER_Y, w, RANK_Y - TIER_Y - 16.0), _draw_tiers)
	_plate(Rect2(0.0, RANK_Y, w, NOTE_Y - RANK_Y - 16.0), _draw_ranks)
	_text_label(Rect2(0.0, NOTE_Y, w, _body.size.y - NOTE_Y), tr("BATTLE_RW_NOTE"), 20, UiKit.MUTED,
			false, true)
	_show()


func _section_head(ci: Control, s: String) -> void:
	UiKit.text(ci, s, Vector2(4.0, 32.0), 28, UiKit.BROWN, true, 0, ci.size.x - 8.0)


## 판 순위: 1등 · 2등 · 3·4등 세 칸 (이번 주 받은 장수 / 상한).
func _draw_place(ci: Control) -> void:
	_section_head(ci, tr("BATTLE_RW_PLACE").format({"n": Reward.week_cards(), "max": Reward.WEEK_CAP}))
	var cells := [["BATTLE_RW_P1", Reward.PLACE_CARDS[0]], ["BATTLE_RW_P2", Reward.PLACE_CARDS[1]],
			["BATTLE_RW_P34", Reward.PLACE_CARDS[2]]]
	var cw := (ci.size.x - 2.0 * 12.0) / 3.0
	for i in cells.size():
		var r := Rect2(i * (cw + 12.0), HEAD_H + 4.0, cw, 82.0)
		UiKit.round_rect(ci, r, UiKit.PANEL, 14)
		UiKit.text(ci, tr(str(cells[i][0])), Vector2(r.get_center().x, r.position.y + 34.0), 24,
				UiKit.TEXT, true, 1, cw - 16.0)
		UiKit.text(ci, tr("BATTLE_RW_CARDS").format({"n": int(cells[i][1])}),
				Vector2(r.get_center().x, r.position.y + 68.0), 24,
				UiKit.ORANGE_DEEP if int(cells[i][1]) > 0 else UiKit.MUTED, true, 1, cw - 16.0)


## 주 끝 등급: 다섯 줄 (메달 · 등급 · 트로피 범위 · 카드). 지금 내 등급 줄은 노랗게.
func _draw_tiers(ci: Control) -> void:
	_section_head(ci, tr("BATTLE_RW_TIER").format({"n": Reward.week_games(), "min": Reward.TIER_MIN_GAMES}))
	var cur := Rules.tier_index(Store.trophy())
	for i in Rules.TIERS.size():
		var r := Rect2(0.0, HEAD_H + 4.0 + i * (ROW_H + ROW_GAP), ci.size.x, ROW_H)
		UiKit.round_rect(ci, r, UiKit.YELLOW if i == cur else UiKit.PANEL, 14)
		var tex := UiKit.tex(Rules.tier_image(i))
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(r.position + Vector2(12.0, 5.0), Vector2(50.0, 50.0)), false)
		UiKit.text(ci, tr(str(Rules.TIERS[i][0])), Vector2(80.0, r.position.y + 40.0), 26,
				UiKit.TEXT, true, 0, 190.0)
		var lo := int(Rules.TIERS[i][1])
		var range_s := UiKit.commas(lo) + "+"
		if i + 1 < Rules.TIERS.size():
			range_s = "%s~%s" % [UiKit.commas(lo), UiKit.commas(int(Rules.TIERS[i + 1][1]) - 1)]
		UiKit.text(ci, range_s, Vector2(290.0, r.position.y + 40.0), 22, UiKit.MUTED, false, 0, 220.0)
		if i == cur:
			UiKit.text(ci, tr("BATTLE_RW_NOW"), Vector2(540.0, r.position.y + 40.0), 22, UiKit.ORANGE_DEEP,
					true, 0, 90.0)
		UiKit.text(ci, tr("BATTLE_RW_CARDS").format({"n": Reward.TIER_CARDS[i]}),
				Vector2(r.end.x - 20.0, r.position.y + 40.0), 26, UiKit.TEXT, true, 2, 150.0)


## 주간 최종 랭킹: 다섯 줄 (순위 · 캔 — 2026-12-15부터 카드 없음, 카드가 있는 줄만 카드 표시).
func _draw_ranks(ci: Control) -> void:
	_section_head(ci, tr("BATTLE_RW_TOP").format({"min": Reward.RANK_MIN_GAMES, "top": Reward.RANK_TOP}))
	var from := 1
	for i in Reward.RANK_PRIZES.size():
		var row: Array = Reward.RANK_PRIZES[i]
		var to := int(row[0])
		var r := Rect2(0.0, HEAD_H + 4.0 + i * (ROW_H + ROW_GAP), ci.size.x, ROW_H)
		UiKit.round_rect(ci, r, Color("fff4d6") if i == 0 else UiKit.PANEL, 14)
		var label := tr("BATTLE_RW_RANK_ONE").format({"a": to}) if from == to \
				else tr("BATTLE_RW_RANK_RANGE").format({"a": from, "b": to})
		UiKit.text(ci, label, Vector2(24.0, r.position.y + 40.0), 26, UiKit.TEXT, true, 0, 220.0)
		if int(row[1]) > 0:
			UiKit.text(ci, tr("BATTLE_RW_CARDS").format({"n": int(row[1])}),
					Vector2(r.end.x - 200.0, r.position.y + 40.0), 26, UiKit.TEXT, true, 2, 170.0)
		UiKit.can_icon(ci, Vector2(r.end.x - 150.0, r.get_center().y), 40.0)
		UiKit.text(ci, "x%d" % int(row[2]), Vector2(r.end.x - 122.0, r.position.y + 40.0), 26,
				UiKit.TEXT, true, 0, 100.0)
		from = to + 1
