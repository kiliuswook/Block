extends Control
## 로비 `대전` 탭 — 아직 만들지 않은 대전 모드의 준비중 안내 (docs/systems/lobby.md 10절).
## 정보 일부만 보여 준다: 2~6명 동시 대전 · 개인 트로피 점수와 등급 · 대전으로 점수를 올리고 보상.
## 누를 것은 없다(좌우 넘기기만). 실제 대전 규칙·수치는 아직 없다.
## (class_name 없음 — preload)

const UiKit := preload("res://core/scripts/ui_kit.gd")

const W := 960.0  # 카드 폭 (1080 기준 양옆 60)
const H := 1512.0  # 내용 전체 높이 (그림 ~ 등급 줄) — 화면이 낮으면 통째로 줄인다
## 등급 이름(번역 키)과 메달 색 — 자리값. 실제 등급 수·이름·점수 구간은 대전을 만들 때 정한다.
const TIERS: Array = [
	["BATTLE_TIER_1", Color("c98a55")],
	["BATTLE_TIER_2", Color("cfd8e3")],
	["BATTLE_TIER_3", Color("f5b400")],
	["BATTLE_TIER_4", Color("5cc4ea")],
	["BATTLE_TIER_5", Color("9b5de5")],
]
const ROWS: Array = [
	["BATTLE_INFO_PLAYERS", "BATTLE_INFO_PLAYERS_DESC", Color("ff8a5b")],
	["BATTLE_INFO_TROPHY", "BATTLE_INFO_TROPHY_DESC", Color("f5b400")],
	["BATTLE_INFO_REWARD", "BATTLE_INFO_REWARD_DESC", Color("a8e63a")],
]

var view := Vector2(1080.0, 1920.0)
var top := 0.0  # 위 고정 바 아랫변
var bottom := 0.0  # 아래 탭 바 윗변


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## 내용이 차지하는 자리 (테스트가 두 바 사이인지 본다).
func content_rect() -> Rect2:
	var s := _scale()
	var h := H * s
	return Rect2((view.x - W * s) / 2.0, top + (bottom - top - h) / 2.0, W * s, h)


func _scale() -> float:
	return minf(1.0, minf((bottom - top - 40.0) / H, (view.x - 60.0) / W))


func _draw() -> void:
	UiKit.paint_backdrop(self, view, 0, true)
	var r := content_rect()
	var s := _scale()
	draw_set_transform(r.position, 0.0, Vector2(s, s))
	# 그림 (두 냥이가 트로피를 사이에 두고 마주 본다) + 제목 + 준비중 알약
	var hero := 430.0
	draw_texture_rect(UiKit.tex("battle_hero.png"), Rect2((W - hero) / 2.0, 0.0, hero, hero), false)
	UiKit.center_text_outlined(self, tr("BATTLE_TITLE"), hero + 82.0, W - 80.0, 84, UiKit.WHITE, 40.0,
			12, UiKit.font_black())
	var soon := tr("BATTLE_SOON")
	var pw := UiKit.text_width(soon, 40, true) + 80.0
	var pill := Rect2((W - pw) / 2.0, hero + 116.0, pw, 76.0)
	UiKit.round_rect(self, Rect2(pill.position + Vector2(0.0, 7.0), pill.size), UiKit.YELLOW_DEEP, 38)
	UiKit.round_rect_outline(self, pill, UiKit.YELLOW, 38, 5)
	UiKit.center_text(self, soon, pill.get_center().y + 15.0, pill.size.x - 40.0, 40, UiKit.TEXT,
			pill.position.x + 20.0, true)
	# 안내 카드 — 세 줄
	var card := Rect2(0.0, hero + 236.0, W, 560.0)
	UiKit.round_rect(self, Rect2(card.position + Vector2(0.0, 10.0), card.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, card, UiKit.WHITE, 40, 5)
	var rh := (card.size.y - 40.0) / ROWS.size()
	for i in ROWS.size():
		var y := card.position.y + 20.0 + rh * i
		if i > 0:
			draw_rect(Rect2(48.0, y - 1.5, W - 96.0, 3.0), UiKit.PANEL_LINE)
		var c := Vector2(120.0, y + rh / 2.0)
		draw_circle(c, 56.0, UiKit.INK)
		draw_circle(c, 51.0, ROWS[i][2])
		UiKit.paw(self, c + Vector2(0.0, 6.0), 24.0, UiKit.WHITE)
		UiKit.text(self, tr(ROWS[i][0]), Vector2(206.0, y + rh / 2.0 - 8.0), 46, UiKit.TEXT, true, 0,
				W - 250.0)
		UiKit.text(self, tr(ROWS[i][1]), Vector2(206.0, y + rh / 2.0 + 42.0), 32, UiKit.MUTED, false, 0,
				W - 250.0)
	# 등급 줄 — 메달 다섯 (낮은 등급 → 높은 등급)
	var tier := Rect2(0.0, card.end.y + 44.0, W, 230.0)
	UiKit.round_rect(self, Rect2(tier.position + Vector2(0.0, 10.0), tier.size), UiKit.BLUE_DEEP, 40)
	UiKit.round_rect_outline(self, tier, UiKit.CARD_SKY, 40, 5)
	var cw := (W - 60.0) / TIERS.size()
	for i in TIERS.size():
		var c := Vector2(30.0 + cw * (i + 0.5), tier.position.y + 92.0)
		if i > 0:
			UiKit.text(self, "›", c - Vector2(cw / 2.0, -16.0), 48, UiKit.SOFT, true, 1)
		draw_circle(c, 54.0, UiKit.INK)
		draw_circle(c, 49.0, TIERS[i][1])
		draw_circle(c, 36.0, Color(1.0, 1.0, 1.0, 0.35))
		UiKit.paw(self, c + Vector2(0.0, 5.0), 20.0, UiKit.INK)
		UiKit.text(self, tr(TIERS[i][0]), Vector2(c.x, tier.position.y + 196.0), 30, UiKit.TEXT, true, 1,
				cw - 16.0)
	draw_set_transform(Vector2.ZERO)
