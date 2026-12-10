extends Control
## 대전 결과창 — 딤 + 흰 카드: 내 순위(큰 글자) · 네 명의 순위 줄(얼굴 · 닉네임 · AI · 지운 줄) ·
## 트로피 증감(전 → 후, 등급) · 대전 냥이 카드(얼굴 + `+n` · 이번 주 n/30) · [로비로] [다시 대전].
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")

signal lobby_pressed()
signal again_pressed()

const CARD_W := 900.0
## 2026-12-05: 트로피 칸 ↔ 버튼 돌기 사이 70 px (예전엔 돌기가 칸에 닿았다).
## 같은 날 대전 냥이 카드 칸(CARDS_H)을 트로피 칸 아래에 더해 140 px 늘렸다.
const CARD_H := 1530.0  # 2026-12-10 골드·경험치 줄(PAY_H)만큼 늘림
const CARDS_H := 120.0
const PAY_H := 80.0  # 골드 · 경험치 줄 (battle_reward.pay_match)

var rows: Array = []  # Feed 순위 순
var my_rank := 4
var before := 1000
var delta := 0
var cards := {}  # battle_reward.award_match() 결과 (빈 사전 = 카드 칸 숨김 아님, 0장으로 보인다)
var pay := {}  # battle_reward.pay_match() 결과 — 골드·경험치 줄
var _t := 0.0
var _lobby: Button
var _again: Button
var _skins := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_lobby = Button.new()
	_lobby.text = tr("BATTLE_TO_LOBBY")
	UiKit.btn_normal(_lobby, 40)
	_lobby.pressed.connect(func() -> void:
		Sfx.play("click")
		lobby_pressed.emit())
	add_child(_lobby)
	_again = Button.new()
	_again.text = tr("BATTLE_AGAIN")
	UiKit.btn_primary(_again, 40)
	_again.pressed.connect(func() -> void:
		Sfx.play("click")
		again_pressed.emit())
	add_child(_again)


func open(standings: Array, rank: int, trophy_before: int, trophy_delta: int,
		card_info: Dictionary = {}, pay_info: Dictionary = {}) -> void:
	cards = card_info
	pay = pay_info
	rows = standings
	my_rank = rank
	before = trophy_before
	delta = trophy_delta
	_t = 0.0
	visible = true
	_layout()
	Sfx.play("record" if rank == 1 else "click")


func card() -> Rect2:
	var s := minf(1.0, minf((size.x - 60.0) / CARD_W, (size.y - 120.0) / CARD_H))
	var w := CARD_W * s
	var h := CARD_H * s
	return Rect2((size.x - w) / 2.0, (size.y - h) / 2.0, w, h)


func _scale() -> float:
	return card().size.x / CARD_W


func _layout() -> void:
	var c := card()
	var s := _scale()
	var bw := (CARD_W - 120.0) / 2.0 * s
	var bh := 130.0 * s
	var y := c.end.y - 50.0 * s - bh
	_lobby.position = Vector2(c.position.x + 40.0 * s, y)
	_lobby.size = Vector2(bw, bh)
	_again.position = Vector2(c.end.x - 40.0 * s - bw, y)
	_again.size = Vector2(bw, bh)


func _process(delta_t: float) -> void:
	if visible:
		_t += delta_t
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	if size != Vector2.ZERO:
		_layout()
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.DIM)
	var c := card()
	var s := _scale()
	draw_set_transform(c.position, 0.0, Vector2(s, s))
	UiKit.round_rect(self, Rect2(0.0, 0.0, CARD_W, CARD_H), UiKit.WHITE, 44)
	# 내 순위
	var title := tr("BATTLE_RANK").format({"n": my_rank})
	var col: Color = [UiKit.GOLD, UiKit.GOLD, Color("9aa7b8"), Color("c98a55"), UiKit.MUTED][clampi(my_rank, 0, 4)]
	UiKit.center_text_outlined(self, title, 170.0, CARD_W - 80.0, 130, col, 40.0, 14, UiKit.font_black())
	UiKit.center_text(self, tr("BATTLE_RESULT_SUB_%d" % clampi(my_rank, 1, 4)), 236.0, CARD_W - 80.0, 34,
			UiKit.MUTED, 40.0, true)
	# 순위 줄
	var top := 280.0
	var rh := 118.0
	for i in rows.size():
		var f: RefCounted = rows[i]
		var r := Rect2(40.0, top + i * (rh + 12.0), CARD_W - 80.0, rh)
		var mine: bool = f.is_me
		UiKit.round_rect(self, r, UiKit.TRAY if mine else UiKit.PANEL, 24)
		if mine:
			UiKit.round_rect_outline(self, r, Color(0, 0, 0, 0), 24, 4, UiKit.YELLOW_DEEP)
		var rk: int = f.rank if f.rank > 0 else i + 1
		UiKit.text(self, str(rk), Vector2(r.position.x + 52.0, r.get_center().y + 22.0), 60, UiKit.TEXT, true, 1)
		var fc := Vector2(r.position.x + 150.0, r.get_center().y)
		draw_circle(fc, 54.0, UiKit.INK)
		draw_circle(fc, 50.0, Color("959595"))
		Player.paint_cat(self, fc + Vector2(0.0, 8.0), 62.0, 0.0, f.alive or rk == 1, false, _skin(f))
		var nx := fc.x + 72.0
		var tag := 0.0
		if f.is_ai:
			tag = UiKit.pill(self, "AI", Vector2(r.end.x - 230.0, r.position.y + 18.0), 34.0, 22,
					UiKit.WHITE, UiKit.PURPLE, true, 10.0) + 12.0
		UiKit.text(self, f.nick, Vector2(nx, r.position.y + 50.0), 36, UiKit.TEXT, true, 0,
				r.end.x - 250.0 - nx)
		UiKit.text(self, tr("HUD_FLOOR").format({"n": f.floors}), Vector2(nx, r.position.y + 96.0), 30,
				UiKit.ORANGE_DEEP, true)  # 무한의 계단 우물 — 층수 (2026-12-09)
		var why := tr("BATTLE_OUT") if not f.alive and rk > 1 else ""
		UiKit.text(self, why, Vector2(r.end.x - 24.0, r.position.y + 96.0), 26, UiKit.MUTED, true, 2)
		if mine:
			UiKit.text(self, tr("BATTLE_ME"), Vector2(r.end.x - 24.0, r.position.y + 54.0), 28,
					UiKit.YELLOW_DEEP, true, 2)
	# 트로피
	var ty := top + 4 * (rh + 12.0) + 20.0
	var box := Rect2(40.0, ty, CARD_W - 80.0, 200.0)
	UiKit.round_rect_outline(self, box, UiKit.CARD_SKY, 28, 4, UiKit.BLUE_DEEP)
	var k := clampf(_t / 0.9, 0.0, 1.0)
	var now := before + int(round(delta * (k * k * (3.0 - 2.0 * k))))
	var after := maxi(before + delta, 0)
	_trophy_icon(Vector2(box.position.x + 90.0, box.get_center().y), 52.0, Rules.tier_index(after))
	UiKit.text(self, UiKit.commas(now), Vector2(box.position.x + 170.0, box.position.y + 102.0), 66,
			UiKit.TEXT, true)
	var dtxt := ("+%d" % delta) if delta >= 0 else str(delta)
	UiKit.text(self, dtxt, Vector2(box.end.x - 36.0, box.position.y + 100.0), 60,
			UiKit.GREEN_DEEP if delta >= 0 else UiKit.RED, true, 2)
	var tier := tr(Rules.tier_key(after))
	if Rules.tier_index(after) != Rules.tier_index(before):
		tier = tr("BATTLE_TIER_CHANGED").format({"tier": tier})
	UiKit.text(self, tier, Vector2(box.position.x + 170.0, box.position.y + 160.0), 32,
			Rules.tier_color(after).darkened(0.35), true, 0, box.size.x - 220.0)
	_draw_cards(Rect2(40.0, box.end.y + 20.0, CARD_W - 80.0, CARDS_H))
	_draw_pay(Rect2(40.0, box.end.y + 20.0 + CARDS_H + 16.0, CARD_W - 80.0, PAY_H))
	draw_set_transform(Vector2.ZERO)


## 골드 · 경험치 줄: 왼쪽 코인 `+60` | 오른쪽 `경험치 +60` (레벨이 오르면 `Lv.9`).
func _draw_pay(box: Rect2) -> void:
	UiKit.round_rect(self, box, UiKit.PANEL, 22)
	var cy := box.get_center().y
	var g := int(pay.get("gold", 0)) + int(pay.get("level_gold", 0))
	UiKit.draw_tex(self, "coin.png", Rect2(box.position.x + 24.0, cy - 26.0, 52.0, 52.0))
	UiKit.text(self, tr("HUD_EARNED").format({"gold": UiKit.commas(g)}),
			Vector2(box.position.x + 90.0, cy + 13.0), 34, UiKit.GOLD_DEEP, true)
	var xl := tr("HUD_XP_EARNED").format({"xp": int(pay.get("xp", 0))})
	var lv: Array = pay.get("levels", [])
	if not lv.is_empty():
		xl += "   Lv.%d" % int(lv[-1])
	UiKit.text(self, xl, Vector2(box.end.x - 28.0, cy + 13.0), 34, UiKit.BLUE_DEEP, true, 2)


## 대전 냥이 카드 칸: 냥이 얼굴 · 이름 · 한 줄 안내 | `+n` · `이번 주 카드 n/30`.
func _draw_cards(box: Rect2) -> void:
	var cat := str(cards.get("cat", GameState.battle_cat()))
	if cat == "":
		return
	UiKit.round_rect(self, box, Color("fff6d6"), 28)
	UiKit.round_rect_outline(self, box, Color(0, 0, 0, 0), 28, 4, UiKit.YELLOW_DEEP)
	var fc := Vector2(box.position.x + 70.0, box.get_center().y)
	draw_circle(fc, 54.0, UiKit.INK)
	draw_circle(fc, 50.0, UiKit.WHITE)
	if not _skins.has("_card"):
		_skins["_card"] = GameState.cat_skin(cat)
	Player.paint_cat(self, fc + Vector2(0.0, 8.0), 62.0, 0.0, true, false, _skins["_card"])
	var n := int(cards.get("n", 0))
	var x := fc.x + 72.0
	var name_w := box.end.x - 250.0 - x
	UiKit.text(self, tr("BATTLE_CAT_WEEK") + " · " + tr(str(GameState.get_cat(cat).name)),
			Vector2(x, box.position.y + 48.0), 28, UiKit.TEXT, true, 0, name_w)
	var note := ""
	var note_col := UiKit.MUTED
	if bool(cards.get("grade_up", false)):
		var g := int(cards.get("grade", 1))
		note = tr("BATTLE_CARDS_JOIN") if g <= 1 else tr("BATTLE_CARDS_STAGE").format({"grade": g})
		note_col = UiKit.GREEN_DEEP
	elif n == 0 and bool(cards.get("maxed", false)):
		note = tr("BATTLE_CARDS_MAXED")
	elif n == 0 and bool(cards.get("capped", false)):
		note = tr("BATTLE_CARDS_CAP")
	elif n == 0:
		note = tr("BATTLE_CARDS_NONE")
	elif GameState.cat_grade(cat) >= GameState.GRADE_MAX:
		note = tr("BATTLE_CAT_MAX")
	else:
		note = tr("BATTLE_CAT_PROG").format({"have": GameState.copies_have(cat),
				"need": GameState.copies_need(cat)})
	UiKit.text(self, note, Vector2(x, box.position.y + 92.0), 26, note_col, true, 0, name_w)
	UiKit.text(self, "+%d" % n, Vector2(box.end.x - 28.0, box.position.y + 58.0), 54,
			UiKit.ORANGE_DEEP if n > 0 else UiKit.MUTED, true, 2)
	var wk := int(cards.get("week_cards", Reward.week_cards()))
	UiKit.text(self, tr("BATTLE_CARDS_WEEK").format({"n": wk, "max": Reward.WEEK_CAP}),
			Vector2(box.end.x - 28.0, box.position.y + 96.0), 22, UiKit.MUTED, true, 2, 230.0)


## 등급 그림(A안 트로피 컵, 2026-12-05). 그림이 없으면 예전 코드 메달.
func _trophy_icon(c: Vector2, r: float, index: int) -> void:
	var tex := UiKit.tex(Rules.tier_image(index))
	if tex != null:
		var d := r * 2.3
		draw_texture_rect(tex, Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)), false)
		return
	draw_circle(c, r, UiKit.INK)
	draw_circle(c, r - 5.0, Rules.TIERS[index][2])
	draw_circle(c, r - 16.0, Color(1, 1, 1, 0.35))
	UiKit.paw(self, c + Vector2(0.0, 4.0), r * 0.4, UiKit.INK)


func _skin(f: RefCounted) -> Dictionary:
	if not _skins.has(f.id):
		_skins[f.id] = GameState.cat_skin(f.cat) if f.is_me else GameState.cat_skin(f.cat, 0)
	return _skins[f.id]
