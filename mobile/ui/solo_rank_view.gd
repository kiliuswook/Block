extends "res://mobile/battle/battle_rank_view.gd"
## 싱글 무한모드 순위 팝업 — 최고 층수 순 (docs/systems/solo_endless.md 2절). 틀·줄·프로필 열기는 멀티 순위와 같고
## 트로피 대신 층수, 주간 초기화·보상 줄이 없다. 상위 TOP 명 + 내 위아래 NEAR 명만 받는다. class_name 없음 — preload.

const Record := preload("res://mobile/coop/solo_record.gd")


func _ready() -> void:
	super()
	_set_title(tr("SOLO_RANK_TITLE"))


func open() -> void:
	_req += 1
	var req := _req
	state = "loading"
	data = {}
	_rebuild()
	_show()
	var d: Dictionary = await Record.board(TOP, NEAR)
	if req != _req:
		return
	state = "ok" if d.has("rows") else "fail"
	data = d
	_rebuild()


func _empty_text() -> String:
	return tr("SOLO_RANK_EMPTY") if state == "ok" else super()


func _draw_info(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, INFO_H), WEEK_BG, 16)
	var rw := 0.0
	if state == "ok":
		rw = UiKit.text(ci, tr("BATTLE_RANK_COUNT").format({"n": UiKit.commas(int(data.get("total", 0)))}),
				Vector2(w - 18.0, INFO_H / 2.0 + 8.0), 20, UiKit.GOLD_DEEP, true, 2, w * 0.4)
	UiKit.text(ci, tr("SOLO_RANK_RULE"), Vector2(18.0, INFO_H / 2.0 + 8.0), 21, UiKit.TEXT, true, 0, w - rw - 52.0)


func _row_value(e: Dictionary) -> int:
	return int(e.get("floors", 0))


## 싱글 순위는 등급 칸이 없다 — 층수를 순위 바로 옆으로 당긴다 (2026-12-15, 멀티 순위와 같은 칸 짜임).
func _has_tier() -> bool:
	return false


func _score_right() -> float:
	return COL_TIER_X + 150.0


func _score_left() -> float:
	return COL_TIER_X


func _name_x() -> float:
	return _score_right() + 34.0


func _score_head() -> String:
	return tr("RANK_COL_FLOORS")


## 점수 칸 — 층수.
func _score(ci: Control, mid_y: float, floors: int, fs: int) -> void:
	UiKit.text(ci, tr("HUD_FLOOR").format({"n": UiKit.commas(floors)}), Vector2(_score_right(), mid_y + fs * 0.42),
			fs, UiKit.TEXT, true, 2, _score_right() - _score_left())


func _draw_mine(ci: Control) -> void:
	var w := ci.size.x
	var h := MINE_H - 6.0
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h), UiKit.YELLOW_DEEP, 22)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), MINE_BG, 22, 4, UiKit.INK)
	var rank := int(_me().get("rank", 0)) if state == "ok" else 0
	var floors := maxi(int(_me().get("floors", 0)), Record.best())
	_mine_rank(ci, h, rank)
	if floors > 0:
		_score(ci, h / 2.0, floors, 28)
	_mine_name(ci, Rect2(_name_x(), 0.0, w - PAD - 4.0 - _name_x(), h), "" if floors > 0 else tr("SOLO_RANK_NONE"), 0.0)
