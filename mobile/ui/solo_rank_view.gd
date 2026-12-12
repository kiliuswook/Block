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


func _has_prize(_rank: int) -> bool:
	return false


## 줄 오른쪽 값 — 층수.
func _trophy(ci: Control, right: float, base_y: float, floors: int, fs: int) -> float:
	return UiKit.text(ci, tr("HUD_FLOOR").format({"n": UiKit.commas(floors)}), Vector2(right, base_y), fs + 4,
			UiKit.TEXT, true, 2)


func _draw_mine(ci: Control) -> void:
	var w := ci.size.x
	var h := MINE_H - 6.0
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h), UiKit.YELLOW_DEEP, 22)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), MINE_BG, 22, 4, UiKit.INK)
	var rank := int(_me().get("rank", 0)) if state == "ok" else 0
	var floors := maxi(int(_me().get("floors", 0)), Record.best())
	UiKit.text(ci, tr("RANK_MINE"), Vector2(22.0, 36.0), 20, UiKit.MUTED, true)
	UiKit.text(ci, tr("RANK_POSITION").format({"rank": UiKit.commas(rank)}) if rank > 0 else "-",
			Vector2(22.0, 80.0), 36, UiKit.TEXT, true, 0, 130.0)
	_face(ci, Rect2(162.0, (h - 64.0) / 2.0, 64.0, 64.0), GameState.selected_cat)
	var vw := _trophy(ci, w - 22.0, h / 2.0 + 12.0, floors, 32) if floors > 0 else 0.0
	var room := maxf(w - 244.0 - vw - 52.0, 120.0)
	if floors > 0:
		UiKit.text(ci, GameState.display_name(), Vector2(244.0, h / 2.0 + 10.0), 28, UiKit.TEXT, true, 0, room)
	else:
		UiKit.text(ci, GameState.display_name(), Vector2(244.0, 44.0), 26, UiKit.TEXT, true, 0, room)
		UiKit.text(ci, tr("SOLO_RANK_NONE"), Vector2(244.0, 82.0), 19, UiKit.MUTED, true, 0, room)
