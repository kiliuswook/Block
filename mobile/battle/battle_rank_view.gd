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
const LIST_Y := 72.0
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


## 트로피 (등급 그림 + 숫자)를 오른쪽 끝 right 에 맞춰 그린다. 그린 폭.
func _trophy(ci: Control, right: float, base_y: float, trophy: int, fs: int) -> float:
	var w := UiKit.text(ci, UiKit.commas(trophy), Vector2(right, base_y), fs, UiKit.TEXT, true, 2)
	var icon := fs * 1.5
	var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(trophy)))
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(right - w - 6.0 - icon, base_y - fs * 0.36 - icon / 2.0 - 2.0,
				icon, icon), false)
	return w + 6.0 + icon


## 그 순위의 주간 랭킹 보상 (카드 · 캔)을 오른쪽 끝에 — 50위 밖이면 그리지 않는다. 그린 폭.
func _prize(ci: Control, right: float, mid_y: float, rank: int, fs: int) -> float:
	var p := Reward.rank_prize(rank)
	if int(p[0]) <= 0 and int(p[1]) <= 0:
		return 0.0
	var x := right
	x -= UiKit.text(ci, "x%d" % int(p[1]), Vector2(x, mid_y + fs * 0.36), fs, UiKit.TEXT, true, 2)
	x -= 2.0 + fs * 0.7
	UiKit.can_icon(ci, Vector2(x, mid_y), fs * 1.4)
	x -= fs * 0.7 + 12.0
	x -= UiKit.text(ci, tr("BATTLE_RW_CARDS").format({"n": int(p[0])}), Vector2(x, mid_y + fs * 0.36), fs,
			UiKit.ORANGE_DEEP, true, 2)
	return right - x


## 줄의 값 (트로피). 협동 순위(coop_rank_view.gd)는 층수를 돌려준다.
func _row_value(e: Dictionary) -> int:
	return int(e.get("trophy", 0))


## 그 순위에 주간 보상 줄을 그리나 (협동 순위는 보상이 없다).
func _has_prize(rank: int) -> bool:
	return rank <= Reward.RANK_TOP


## 순위 한 줄 — 순위 · 얼굴 · 이름 · (트로피 / 그 순위의 주간 보상). 누르면 프로필.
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
		_rank_no(row, Vector2(46.0, ROW_H / 2.0), rank)
		_face(row, Rect2(94.0, (ROW_H - 60.0) / 2.0, 60.0, 60.0), cat)
		var right := rw - 18.0
		var has_prize := _has_prize(rank)
		var col_w := _trophy(row, right, 38.0 if has_prize else ROW_H / 2.0 + 10.0,
				_row_value(e), 26)
		if has_prize:
			col_w = maxf(col_w, _prize(row, right, 60.0, rank, 18))
		var room := rw - 172.0 - col_w - 24.0
		var me := tr("RANK_ME")
		var me_w := (UiKit.text_width(me, 18, true) + 24.0 + 10.0) if mine else 0.0
		var nw := UiKit.text(row, nm, Vector2(172.0, ROW_H / 2.0 + 10.0), 28, UiKit.TEXT, true, 0,
				maxf(room - me_w, 80.0))
		if mine:
			UiKit.pill(row, me, Vector2(172.0 + nw + 10.0, ROW_H / 2.0 - 16.0), 32.0, 18,
					UiKit.WHITE, UiKit.GOLD_DEEP, true, 12.0))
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


## 늘 보이는 내 순위 줄. 순위에 없으면 이번 주 판 수와 조건을 알려 준다.
func _draw_mine(ci: Control) -> void:
	var w := ci.size.x
	var h := MINE_H - 6.0
	UiKit.round_rect(ci, Rect2(0.0, 6.0, w, h), UiKit.YELLOW_DEEP, 22)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, h), MINE_BG, 22, 4, UiKit.INK)
	var me := _me()
	var rank := int(me.get("rank", 0)) if state == "ok" else 0
	var trophy := int(me.get("trophy", Store.trophy())) if state == "ok" else Store.trophy()
	UiKit.text(ci, tr("RANK_MINE"), Vector2(22.0, 36.0), 20, UiKit.MUTED, true)
	UiKit.text(ci, tr("RANK_POSITION").format({"rank": UiKit.commas(rank)}) if rank > 0 else "-",
			Vector2(22.0, 80.0), 36, UiKit.TEXT, true, 0, 130.0)
	_face(ci, Rect2(162.0, (h - 64.0) / 2.0, 64.0, 64.0), GameState.selected_cat)
	var right := w - 22.0
	var tw := _trophy(ci, right, 44.0, trophy, 28)
	var col_w := tw
	var sub := ""
	if rank > 0:
		var pw := _prize(ci, right, 74.0, rank, 19)
		if pw > 0.0:
			var lab := tr("RANK_EXPECT")
			UiKit.text(ci, lab, Vector2(right - pw - 10.0, 81.0), 17, UiKit.MUTED, true, 2)
			col_w = maxf(col_w, pw + 10.0 + UiKit.text_width(lab, 17, true))
		else:
			sub = tr("BATTLE_RANK_NO_PRIZE").format({"n": Reward.RANK_TOP})
	elif state == "ok":
		sub = tr("BATTLE_RANK_NEED").format({"n": int(me.get("games", 0)), "min": _min_games()})
	var x := 244.0
	var room := maxf(w - x - col_w - 30.0, 120.0)
	if sub == "":
		UiKit.text(ci, GameState.display_name(), Vector2(x, h / 2.0 + 10.0), 28, UiKit.TEXT, true, 0, room)
	else:
		UiKit.text(ci, GameState.display_name(), Vector2(x, 44.0), 26, UiKit.TEXT, true, 0, room)
		UiKit.text(ci, sub, Vector2(x, 82.0), 19, UiKit.MUTED, true, 0, w - x - 22.0)
