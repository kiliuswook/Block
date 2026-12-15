extends "res://core/scripts/bm_popup.gd"
## 대전 순위 팝업 — 로비 `대전` 탭의 `순위` 버튼 (2026-12-08 원더: "랭크모드 순위를 볼 수 있게. 전체 순위는
## 다 보여 주지 않고 상위권과 내 순위 위아래 10명 정도만"). docs/systems/battle.md 11절.
## 순위는 주간 최종 랭킹 보상과 같은 줄 세우기(이번 주 온라인 대전 5판 이상 · 트로피 순)이고,
## 서버 battle_rank_board() 가 상위 TOP 명 + 내 위아래 NEAR 명만 돌려준다 — 전체 목록은 받지 않는다.
## 줄을 누르면 그 유저의 프로필 팝업. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Server := preload("res://mobile/battle/battle_server.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")

## 보여 줄 범위 (자리값 — Claude 가 잡음, 원더 확인 전): 상위 10명 + 내 위아래 10명씩.
const TOP := 10
const NEAR := 10

const INFO_H := 56.0
## 표 머리 줄 (순위 · 등급 · 트로피 · 닉네임) — 2026-12-15 원더 "왼쪽부터 순위, 등급, 점수, 오른쪽 끝에 닉네임".
## 칸 자리는 줄 · 머리 줄 · 내 줄이 모두 같은 값을 쓴다 (docs/art/ui_spacing.md 3절 5).
const HEAD_Y := 64.0
const HEAD_H := 36.0
const LIST_Y := HEAD_Y + HEAD_H + 8.0
const COL_RANK_C := 46.0  # 순위 칸 가운데 (메달 70 폭)
const COL_TIER_X := 98.0  # 등급 그림 왼쪽
const TIER_ICON := 46.0
const COL_SCORE_R := 404.0  # 트로피 숫자 오른쪽 끝
const COL_NAME_X := 432.0  # 냥이 얼굴 왼쪽 — 그 뒤 닉네임
const FACE := 56.0
const PAD := 18.0  # 줄 안쪽 여백 (오른쪽 끝)
const ROW_H := 84.0
const ROW_GAP := 8.0
const GAP_H := 44.0  # 상위권과 내 주변 사이 "⋯" 줄
const MINE_H := 110.0
const WEEK_BG := Color("fff8d6")
const MINE_BG := Color("fff3bf")
const TOP_BG := [Color("fff6a8"), Color("efefef"), Color("f6dcb4")]

signal profile_pressed(entry: Dictionary)  # {"id","name","cat"} — title_mobile 이 프로필 팝업을 연다

var state := "loading"  # loading · ok · fail
var data := {}  # 서버 응답 {"week","total","min_games","me":{rank,trophy,games},"rows":[...]}
var _req := 0
var _info: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _empty: Label
var _mine: Control


func _card_size() -> Vector2:
	return Vector2(900.0, 1400.0)


func _ready() -> void:
	super()
	_set_title(tr("BATTLE_RANK_TITLE"))
	var w := _body.size.x
	var h := _body.size.y
	_info = _plate(Rect2(0.0, 0.0, w, INFO_H), _draw_info)
	_plate(Rect2(0.0, HEAD_Y, w - 12.0, HEAD_H), _draw_head)
	var mine_y := h - MINE_H
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0.0, LIST_Y)
	_scroll.size = Vector2(w, mine_y - 14.0 - LIST_Y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(ROW_GAP))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_empty = _text_label(Rect2(30.0, LIST_Y + 200.0, w - 60.0, 300.0), "", 28, UiKit.MUTED, true, true)
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mine = _plate(Rect2(0.0, mine_y, w, MINE_H), _draw_mine)


## 서버에서 받아 연다.
func open() -> void:
	_req += 1
	var req := _req
	state = "loading"
	data = {}
	_rebuild()
	_show()
	if not Server.available():
		state = "fail"
		_rebuild()
		return
	var d: Dictionary = await Server.rank_board(TOP, NEAR)
	if req != _req:
		return
	state = "ok" if d.has("rows") else "fail"
	data = d
	_rebuild()


## 받은 값으로 바로 연다 (시험·캡처).
func open_with(d: Dictionary) -> void:
	_req += 1
	state = "ok"
	data = d
	_rebuild()
	_show()


func _me() -> Dictionary:
	var m: Variant = data.get("me", {})
	return m if m is Dictionary else {}


func _rows() -> Array:
	var r: Variant = data.get("rows", [])
	return r if r is Array else []


func _min_games() -> int:
	return int(data.get("min_games", Reward.RANK_MIN_GAMES))


## 목록이 빌 때 가운데 글 (불러오는 중 · 실패 · 아무도 없음).
func _empty_text() -> String:
	match state:
		"loading":
			return tr("RANK_LOADING")
		"fail":
			return tr("BATTLE_RANK_FAIL")
	return tr("BATTLE_RANK_EMPTY").format({"n": _min_games()})


func _rebuild() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	_info.queue_redraw()
	_mine.queue_redraw()
	var rows := _rows()
	_empty.visible = state != "ok" or rows.is_empty()
	_empty.text = _empty_text()
	if _empty.visible:
		return
	var my_rank := int(_me().get("rank", 0))
	var prev := 0
	var focus: Control = null
	for e: Variant in rows:
		if not (e is Dictionary):
			continue
		var rank := int(e.get("rank", 0))
		if prev > 0 and rank > prev + 1:
			_list.add_child(_make_gap())
		prev = rank
		var row := _make_row(e, rank == my_rank)
		_list.add_child(row)
		if rank == my_rank:
			focus = row
	if focus != null and my_rank > TOP:  # 내 줄이 상위권 아래면 내 주변으로 내려 보여 준다
		await get_tree().process_frame
		if is_instance_valid(focus):
			_scroll.scroll_vertical = int(maxf(0.0, focus.position.y - _scroll.size.y / 2.0 + ROW_H / 2.0))


## 위 안내 띠: 초기화까지 남은 시간 · 순위에 든 사람 수 / 조건.
func _draw_info(ci: Control) -> void:
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, INFO_H), WEEK_BG, 16)
	var right := tr("BATTLE_RANK_RULE").format({"n": _min_games()})
	if state == "ok":
		right = tr("BATTLE_RANK_COUNT").format({"n": UiKit.commas(int(data.get("total", 0)))}) + " · " + right
	var rw := UiKit.text(ci, right, Vector2(w - 18.0, INFO_H / 2.0 + 8.0), 20, UiKit.GOLD_DEEP, true, 2,
			w * 0.55)
	UiKit.text(ci, tr("RANK_RESET_SHORT").format({"time": Ranks.week_remaining_text()}),
			Vector2(18.0, INFO_H / 2.0 + 8.0), 21, UiKit.TEXT, true, 0, w - rw - 52.0)


func _make_gap() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(_body.size.x - 12.0, GAP_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var cx := c.size.x / 2.0
		for k in 3:
			c.draw_circle(Vector2(cx + (k - 1) * 22.0, GAP_H / 2.0), 5.0, UiKit.SOFT))
	return c


## 냥이 얼굴 한 칸 (없는 냥이면 빈 칸).
func _face(ci: Control, r: Rect2, cat_id: String) -> void:
	UiKit.round_rect(ci, r, UiKit.CARD_SKY, 14)
	if cat_id == "" or not GameState.has_cat(cat_id):
		return
	var char_id := str(GameState.get_cat(cat_id).get("char", ""))
	var t := CatSprite.face_texture(char_id)
	if t != null:
		ci.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id))


func _rank_no(ci: Control, c: Vector2, rank: int) -> void:
	if rank >= 1 and rank <= 3:
		UiKit.draw_tex(ci, "medal%d.png" % rank, Rect2(c.x - 34.0, c.y - 34.0, 70.0, 64.0))
	else:
		UiKit.text(ci, str(rank), c + Vector2(0.0, 10.0), 28, Color(UiKit.TEXT, 0.75), true, 1, 70.0)


## 등급 칸 — 등급 그림 + 이름 (평민 · 중수 · 고수 · 초인 · 신). 등급이 없는 순위(싱글)는 덮어써 비운다.
func _tier(ci: Control, mid_y: float, trophy: int, fs: int) -> void:
	var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(trophy)))
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(COL_TIER_X, mid_y - TIER_ICON / 2.0, TIER_ICON, TIER_ICON), false)
	var x := COL_TIER_X + TIER_ICON + 8.0
	UiKit.text(ci, tr(Rules.tier_key(trophy)), Vector2(x, mid_y + fs * 0.42), fs, UiKit.TEXT, true, 0,
			_score_left() - x - 12.0)


## 등급 칸이 있나 (싱글 순위는 없다).
func _has_tier() -> bool:
	return true


## 점수 칸 오른쪽 끝 · 왼쪽 끝 (등급 칸이 없으면 순위 바로 옆으로 당긴다).
func _score_right() -> float:
	return COL_SCORE_R


func _score_left() -> float:
	return COL_SCORE_R - 112.0


func _name_x() -> float:
	return COL_NAME_X


## 점수 칸 — 트로피 숫자 (오른쪽 맞춤).
func _score(ci: Control, mid_y: float, v: int, fs: int) -> void:
	UiKit.text(ci, UiKit.commas(v), Vector2(_score_right(), mid_y + fs * 0.42), fs, UiKit.TEXT, true, 2,
			_score_right() - _score_left())


func _score_head() -> String:
	return tr("RANK_COL_TROPHY")


## 그 순위의 주간 랭킹 보상 (카드 · 캔)을 오른쪽 끝에 — 50위 밖이면 그리지 않는다. 그린 폭.
func _prize(ci: Control, right: float, mid_y: float, rank: int, fs: int) -> float:
	var p := Reward.rank_prize(rank)
	if int(p[0]) <= 0 and int(p[1]) <= 0:
		return 0.0
	var x := right
	x -= UiKit.text(ci, "x%d" % int(p[1]), Vector2(x, mid_y + fs * 0.36), fs, UiKit.TEXT, true, 2)
	x -= 2.0 + fs * 0.7
	UiKit.can_icon(ci, Vector2(x, mid_y), fs * 1.4)
	x -= fs * 0.7
	if int(p[0]) > 0:
		x -= 12.0
		x -= UiKit.text(ci, tr("BATTLE_RW_CARDS").format({"n": int(p[0])}), Vector2(x, mid_y + fs * 0.36), fs,
				UiKit.ORANGE_DEEP, true, 2)
	return right - x


## 줄의 값 (트로피).
func _row_value(e: Dictionary) -> int:
	return int(e.get("trophy", 0))


## 표 머리 줄 — 칸 이름을 줄과 같은 x 에.
func _draw_head(ci: Control) -> void:
	var y := HEAD_H / 2.0 + 7.0
	var col := UiKit.MUTED
	UiKit.text(ci, tr("RANK_COL_RANK"), Vector2(COL_RANK_C, y), 18, col, true, 1, 88.0)
	if _has_tier():
		UiKit.text(ci, tr("RANK_COL_TIER"), Vector2(COL_TIER_X, y), 18, col, true, 0, _score_left() - COL_TIER_X)
	UiKit.text(ci, _score_head(), Vector2(_score_right(), y), 18, col, true, 2, _score_right() - _score_left())
	UiKit.text(ci, tr("RANK_COL_NAME"), Vector2(_name_x(), y), 18, col, true, 0, ci.size.x - PAD - _name_x())


## 닉네임 칸 — 냥이 얼굴 + 이름 (+ 내 줄이면 `나` 알약). r 안에서 세로 가운데.
func _name_cell(ci: Control, r: Rect2, nm: String, cat: String, mine: bool) -> void:
	var mid := r.position.y + r.size.y / 2.0
	_face(ci, Rect2(r.position.x, mid - FACE / 2.0, FACE, FACE), cat)
	var x := r.position.x + FACE + 12.0
	var room := r.end.x - x
	var me := tr("RANK_ME")
	var me_w := (UiKit.text_width(me, 18, true) + 24.0 + 10.0) if mine else 0.0
	var nw := UiKit.text(ci, nm, Vector2(x, mid + 11.0), 28, UiKit.TEXT, true, 0, maxf(room - me_w, 80.0))
	if mine:
		UiKit.pill(ci, me, Vector2(x + nw + 10.0, mid - 16.0), 32.0, 18, UiKit.WHITE, UiKit.GOLD_DEEP, true, 12.0)


## 순위 한 줄 — 순위 · 등급 · 트로피 · 얼굴 + 닉네임 (2026-12-15 원더). 누르면 프로필.
## 주간 보상은 줄마다 그리지 않는다 — 내 줄(아래)과 `보상` 팝업이 보여 준다.
func _make_row(e: Dictionary, mine: bool) -> Control:
	var row := Control.new()
	var rw := _body.size.x - 12.0
	row.custom_minimum_size = Vector2(rw, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var rank := int(e.get("rank", 0))
	var nm := str(e.get("name", ""))
	if mine:
		nm = GameState.display_name()
	if nm == "":
		nm = "???"
	var cat := GameState.selected_cat if mine else str(e.get("cat", ""))
	row.draw.connect(func() -> void:
		var bg := Color("fffaf0")
		if mine:
			bg = MINE_BG
		elif rank <= 3:
			bg = TOP_BG[rank - 1]
		if mine:
			UiKit.round_rect_outline(row, Rect2(0.0, 0.0, rw, ROW_H), bg, 20, 4, UiKit.GOLD_DEEP)
		else:
			UiKit.round_rect(row, Rect2(0.0, 0.0, rw, ROW_H), bg, 20)
		var mid := ROW_H / 2.0
		_rank_no(row, Vector2(COL_RANK_C, mid), rank)
		if _has_tier():
			_tier(row, mid, _row_value(e), 22)
		_score(row, mid, _row_value(e), 28)
		_name_cell(row, Rect2(_name_x(), 0.0, rw - PAD - _name_x(), ROW_H), nm, cat, mine))
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_filter = Control.MOUSE_FILTER_PASS
	hit.size = Vector2(rw, ROW_H)
	for st in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hit.pressed.connect(func() -> void:
		Sfx.play("click")
		profile_pressed.emit({"id": str(e.get("id", "")), "name": nm, "cat": cat}))
	row.add_child(hit)
	return row


## 늘 보이는 내 순위 줄 — 위 줄과 같은 칸(순위 · 등급 · 트로피 · 닉네임). 닉네임 아래 한 줄에 지금 순위 보상,
## 순위에 없으면 이번 주 판 수와 조건.
func _draw_mine(ci: Control) -> void:
	var w := ci.size.x
	var h := MINE_H - 6.0
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h), UiKit.YELLOW_DEEP, 22)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), MINE_BG, 22, 4, UiKit.INK)
	var me := _me()
	var rank := int(me.get("rank", 0)) if state == "ok" else 0
	var trophy := int(me.get("trophy", Store.trophy())) if state == "ok" else Store.trophy()
	var mid := h / 2.0
	_mine_rank(ci, h, rank)
	_tier(ci, mid, trophy, 22)
	_score(ci, mid, trophy, 28)
	var sub := ""
	var prize_w := 0.0
	var right := w - PAD - 4.0
	if rank > 0:
		prize_w = _prize(ci, right, 74.0, rank, 19)
		if prize_w > 0.0:
			sub = tr("RANK_EXPECT")
		else:
			sub = tr("BATTLE_RANK_NO_PRIZE").format({"n": Reward.RANK_TOP})
	elif state == "ok":
		sub = tr("BATTLE_RANK_NEED").format({"n": int(me.get("games", 0)), "min": _min_games()})
	_mine_name(ci, Rect2(_name_x(), 0.0, right - _name_x(), h), sub, prize_w)


## 내 줄 순위 칸 — 작은 `내 랭킹` + 큰 `n위`.
func _mine_rank(ci: Control, h: float, rank: int) -> void:
	UiKit.text(ci, tr("RANK_MINE"), Vector2(COL_RANK_C, 34.0), 17, UiKit.MUTED, true, 1, 88.0)
	UiKit.text(ci, tr("RANK_POSITION").format({"rank": UiKit.commas(rank)}) if rank > 0 else "-",
			Vector2(COL_RANK_C, h - 22.0), 30, UiKit.TEXT, true, 1, 88.0)


## 내 줄 닉네임 칸 — 아랫줄(sub)이 있으면 이름은 위, sub 는 아래 (오른쪽 prize_w 만큼은 보상 그림 자리).
func _mine_name(ci: Control, r: Rect2, sub: String, prize_w: float) -> void:
	if sub == "":
		_name_cell(ci, r, GameState.display_name(), GameState.selected_cat, false)
		return
	_face(ci, Rect2(r.position.x, (r.size.y - FACE) / 2.0, FACE, FACE), GameState.selected_cat)
	var x := r.position.x + FACE + 12.0
	UiKit.text(ci, GameState.display_name(), Vector2(x, 46.0), 26, UiKit.TEXT, true, 0, r.end.x - x)
	var room := r.end.x - x - (prize_w + 10.0 if prize_w > 0.0 else 0.0)
	UiKit.text(ci, sub, Vector2(x, 81.0), 17, UiKit.MUTED, true, 0, maxf(room, 60.0))
