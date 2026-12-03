extends "res://core/scripts/bm_popup.gd"
## 뽑기 확률 팝업 — 지금 그 열에서 나올 수 있는 냥이와 확률 (게임산업법·구글 정책).
## 풀은 실제 뽑기와 같은 GameState.gacha_pool(mode), 확률은 GameState.gacha_odds(id, mode)에서 계산한다.
## 선택 뽑기는 이번 주 픽업 냥이가 맨 앞에 오고 PICKUP_RATE를 가져간다.

const ROW_H := 62.0
const ROWS := 8
const NAMES := ["SHOP_GACHA_RANDOM", "SHOP_GACHA_PICK", "SHOP_GACHA_CAN"]


func _card_size() -> Vector2:
	return Vector2(900.0, 880.0)


func _ready() -> void:
	super()
	_set_title(tr("ODDS_TITLE"))


func open(mode: int) -> void:
	_clear_body()
	var w := _body.size.x
	var pool := GameState.gacha_pool(mode)
	var n := pool.size()
	_text_label(Rect2(0.0, -6.0, w, 46.0), tr(NAMES[mode]), 26, UiKit.TEXT, true, true)
	if n == 0:
		_text_label(Rect2(0.0, 220.0, w, 120.0), tr("ODDS_EMPTY"), 26, UiKit.MUTED, true, true)
		_show()
		return
	var summary := tr("ODDS_SUMMARY").format({"n": n})
	if mode == GameState.GACHA_PICK and n > 1:
		var p := GameState.PICKUP_RATE * 100.0
		summary = tr("ODDS_PICKUP").format({"p": String.num(p, 0), "q": String.num(100.0 - p, 0)})
	_text_label(Rect2(0.0, 42.0, w, 46.0), summary, 24, UiKit.TEXT, false, true)
	var cols := 1 if n == 1 else 2
	var cw := (w - 16.0 * (cols - 1)) / cols
	for i in n:
		var id := pool[i]
		var r := Rect2((i % cols) * (cw + 16.0), 96.0 + (i / cols) * (ROW_H + 6.0), cw, ROW_H)
		_plate(r, func(ci: Control) -> void: _draw_row(ci, id, n, mode))
	_text_label(Rect2(0.0, 96.0 + ROWS * (ROW_H + 6.0) + 4.0, w, _body.size.y - 100.0
			- ROWS * (ROW_H + 6.0)), tr("ODDS_NOTE"), 19, UiKit.MUTED, false, true)
	_show()


func _draw_row(ci: Control, id: String, n: int, mode: int) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.PANEL, 12)
	UiKit.text(ci, tr(str(GameState.get_cat(id).name)), Vector2(16.0, 28.0), 22, UiKit.TEXT, true,
			0, w - 180.0)
	var grade := GameState.cat_grade(id)
	var line := tr("ODDS_NEW_CAT") if grade == 0 else tr("ODDS_COPIES").format(
			{"left": GameState.copies_to_next(id), "grade": grade + 1})
	UiKit.text(ci, line, Vector2(16.0, 52.0), 16,
			UiKit.MUTED, false, 0, w - 180.0)
	var odds := GameState.gacha_odds(id, mode)
	if mode == GameState.GACHA_PICK:
		UiKit.text(ci, "%s%%" % String.num(odds * 100.0, 2), Vector2(w - 16.0, 40.0), 22,
				UiKit.TEXT, true, 2)
	else:
		UiKit.text(ci, "1/%d" % n, Vector2(w - 16.0, 28.0), 22, UiKit.TEXT, true, 2)
		UiKit.text(ci, "%s%%" % String.num(odds * 100.0, 2), Vector2(w - 16.0, 52.0), 16,
				UiKit.MUTED, false, 2)
