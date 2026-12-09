extends "res://mobile/battle/battle_rank_view.gd"
## 협동 순위 팝업 — 로비 `협동` 탭의 `순위` 버튼 (2026-12-09, 원더 "각 모드별로 랭킹을 관리").
## 대전 순위 팝업과 같은 틀(상위 10명 + 내 위아래 10명, 줄 → 프로필)이고 값만 다르다:
## 이번 주 팀 최고 층수(서버 coop_rank_board, docs/systems/coop.md 8절). 줄마다 그 순위의 주간 보상(골드 · 캔 —
## 대전과 따로, CoopRules.RANK_PRIZES).
## class_name 없음 — preload.

const CoopServer := preload("res://mobile/coop/coop_server.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")


func _ready() -> void:
	super()
	_set_title(tr("COOP_RANK_TITLE"))


func open() -> void:
	_req += 1
	var req := _req
	state = "loading"
	data = {}
	_rebuild()
	_show()
	if not CoopServer.available():
		state = "fail"
		_rebuild()
		return
	var d: Dictionary = await CoopServer.rank_board(TOP, NEAR)
	if req != _req:
		return
	state = "ok" if d.has("rows") else "fail"
	data = d
	_rebuild()


func _row_value(e: Dictionary) -> int:
	return int(e.get("floors", 0))


func _has_prize(rank: int) -> bool:
	return rank <= CoopRules.RANK_TOP


func _empty_text() -> String:
	match state:
		"loading":
			return tr("RANK_LOADING")
		"fail":
			return tr("BATTLE_RANK_FAIL")
	return tr("COOP_RANK_EMPTY")


## 층수 (계단 그림 대신 `n층` 글자만) — 오른쪽 끝 right 에 맞춘다. 그린 폭.
func _trophy(ci: Control, right: float, base_y: float, floors: int, fs: int) -> float:
	return UiKit.text(ci, tr("HUD_FLOOR").format({"n": UiKit.commas(floors)}), Vector2(right, base_y), fs,
			UiKit.TEXT, true, 2)


## 그 순위의 주간 협동 보상 (골드 · 캔)을 오른쪽 끝에 — 50위 밖이면 그리지 않는다. 그린 폭.
func _prize(ci: Control, right: float, mid_y: float, rank: int, fs: int) -> float:
	var p := CoopRules.rank_prize(rank)
	if int(p[0]) <= 0 and int(p[1]) <= 0:
		return 0.0
	var x := right
	x -= UiKit.text(ci, "x%d" % int(p[1]), Vector2(x, mid_y + fs * 0.36), fs, UiKit.TEXT, true, 2)
	x -= 2.0 + fs * 0.7
	UiKit.can_icon(ci, Vector2(x, mid_y), fs * 1.4)
	x -= fs * 0.7 + 12.0
	x -= UiKit.text(ci, UiKit.commas(int(p[0])), Vector2(x, mid_y + fs * 0.36), fs, UiKit.GOLD_DEEP, true, 2)
	x -= 2.0 + fs * 0.7
	UiKit.coin_icon(ci, Vector2(x, mid_y), fs * 1.4)
	x -= fs * 0.7
	return right - x


## 위 안내 띠: 초기화까지 남은 시간 · 순위 기준.
func _draw_info(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, INFO_H), WEEK_BG, 16)
	var right := tr("COOP_RANK_RULE")
	if state == "ok":
		right = tr("BATTLE_RANK_COUNT").format({"n": UiKit.commas(int(data.get("total", 0)))}) + " · " + right
	var rw := UiKit.text(ci, right, Vector2(w - 18.0, INFO_H / 2.0 + 8.0), 20, UiKit.GOLD_DEEP, true, 2,
			w * 0.55)
	UiKit.text(ci, tr("RANK_RESET_SHORT").format({"time": Ranks.week_remaining_text()}),
			Vector2(18.0, INFO_H / 2.0 + 8.0), 21, UiKit.TEXT, true, 0, w - rw - 52.0)


## 늘 보이는 내 순위 줄 — 순위 · 얼굴 · 이름 · 이번 주 최고 층(없으면 내 최고 기록 안내).
func _draw_mine(ci: Control) -> void:
	var w := ci.size.x
	var h := MINE_H - 6.0
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h), UiKit.YELLOW_DEEP, 22)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), MINE_BG, 22, 4, UiKit.INK)
	var me := _me()
	var rank := int(me.get("rank", 0)) if state == "ok" else 0
	var floors := int(me.get("floors", 0)) if state == "ok" else 0
	UiKit.text(ci, tr("RANK_MINE"), Vector2(22.0, 36.0), 20, UiKit.MUTED, true)
	UiKit.text(ci, tr("RANK_POSITION").format({"rank": UiKit.commas(rank)}) if rank > 0 else "-",
			Vector2(22.0, 80.0), 36, UiKit.TEXT, true, 0, 130.0)
	_face(ci, Rect2(162.0, (h - 64.0) / 2.0, 64.0, 64.0), GameState.selected_cat)
	var right := w - 22.0
	var col_w := _trophy(ci, right, 44.0, floors, 28)
	UiKit.text(ci, tr("COOP_RANK_WEEK_BEST"), Vector2(right, 80.0), 17, UiKit.MUTED, true, 2)
	var x := 244.0
	var room := maxf(w - x - col_w - 30.0, 120.0)
	if rank > 0:
		UiKit.text(ci, GameState.display_name(), Vector2(x, h / 2.0 + 10.0), 28, UiKit.TEXT, true, 0, room)
	else:
		UiKit.text(ci, GameState.display_name(), Vector2(x, 44.0), 26, UiKit.TEXT, true, 0, room)
		UiKit.text(ci, tr("COOP_RANK_NEED"), Vector2(x, 82.0), 19, UiKit.MUTED, true, 0, room)
