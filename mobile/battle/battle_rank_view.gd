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
## 표 머리 줄 (순위 · 등급 · 닉네임 · 트로피) — 2026-12-15 원더 승인 추천안: 순위 · 등급 그림 · 얼굴+닉네임 ··· 트로피(오른쪽 끝).
## 칸 자리는 줄 · 머리 줄 · 내 줄이 모두 같은 값을 쓴다 (docs/art/ui_spacing.md 3절 5).
const HEAD_Y := 64.0
const HEAD_H := 36.0
const LIST_Y := HEAD_Y + HEAD_H + 8.0
const COL_RANK_C := 46.0  # 순위 칸 가운데 (메달 70 폭)
const COL_TIER_C := 122.0  # 등급 그림 가운데
const TIER_ICON := 46.0
const COL_NAME_X := 162.0  # 냥이 얼굴 왼쪽 — 그 뒤 닉네임
const SCORE_W := 130.0  # 트로피 칸 폭 (오른쪽 맞춤)
const FACE := 56.0
const PAD := 22.0  # 줄 안쪽 여백 (오른쪽 끝)
const BAND_H := 40.0  # 등급이 바뀌는 자리의 구분 띠 `── 고수 ──`
const ROW_H := 100.0  # 줄 높이 화면 120 px (12-25 UI/UX 4차 65, 전 84 = 화면 101)
const ROW_GAP := 8.0
const GAP_H := 44.0  # 상위권과 내 주변 사이 "⋯" 줄
const MINE_H := 150.0  # 12-25 3차 42번: 110 → 126 · 4차 59: 126 → 150 — 안내 줄(`이번 기간 2/5판 · …`)을 두 줄로 (한 줄이면 화면 24 px)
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
	UiKit.empty_art(_empty, "art_trophy.png")  # 빈 상태 그림 (27번) — 쓰러진 유령 대신 차분한 트로피 (3차 43번)
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 못 받았으면 [다시 시도] (12-25 UI/UX 4차 56 — 우편·프로필과 같은 초록 버튼)
	_retry = Button.new()
	_retry.text = tr("MAIL_RETRY")
	_retry.size = Vector2(320.0, 120.0)
	_retry.position = Vector2((w - 320.0) / 2.0, LIST_Y + 520.0)
	_retry.focus_mode = Control.FOCUS_NONE
	_retry.visible = false
	UiKit.btn_primary(_retry, 36)
	_retry.pressed.connect(func() -> void:
		Sfx.play("click")
		open())
	_body.add_child(_retry)
	_mine = _plate(Rect2(0.0, mine_y, w, MINE_H), _draw_mine)


var _retry: Button


## [다시 시도] 를 보일 화면인가 — 싱글 순위(solo_rank_view)는 제 open 으로 다시 받는다.
func _can_retry() -> bool:
	return true


## 서버에서 받아 연다.
func open() -> void:
	_req += 1
	var req := _req
	state = "loading"
	data = {}
	_shown_ms = Time.get_ticks_msec()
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
var _shown_ms := 0


func _just_opened() -> bool:
	return Time.get_ticks_msec() - _shown_ms < 150


func open_with(d: Dictionary) -> void:
	_req += 1
	state = "ok"
	data = d
	_shown_ms = Time.get_ticks_msec()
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
	_retry.visible = state == "fail" and _can_retry()
	if _empty.visible:
		return
	var my_rank := int(_me().get("rank", 0))
	var prev := 0
	var band := -1  # 지금 띠의 등급 — ⋯ 뒤에는 같은 등급이어도 띠를 다시 단다
	var focus: Control = null
	for e: Variant in rows:
		if not (e is Dictionary):
			continue
		var rank := int(e.get("rank", 0))
		if prev > 0 and rank > prev + 1:
			_list.add_child(_make_gap())
			band = -1
		prev = rank
		if _has_tier():
			var t := Rules.tier_index(_row_value(e))
			if t != band:
				_list.add_child(_make_band(_row_value(e)))
				band = t
		var row := _make_row(e, rank == my_rank)
		_list.add_child(row)
		if rank == my_rank:
			focus = row
	# 줄 차례 등장 — 우편·업적과 같은 규칙 (2026-12-25 UI/UX 3차, ui_motion.md LIST_IN). 불러오는 중 → 받은 목록은 바로 차례로
	preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children(), 0.0 if state == "ok" and _list.get_child_count() > 0 and not _just_opened() else preload("res://core/scripts/ui_motion.gd").LIST_DELAY)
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


## 등급 구분 띠 — `── (그림) 고수 ──`. 그 등급이 시작되는 줄 위에 한 번 (줄마다 등급 이름을 되풀이하지 않는다).
func _make_band(trophy: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(_list_w(), BAND_H)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var mid := BAND_H / 2.0
		var nm := tr(Rules.tier_key(trophy))
		var icon := 28.0
		var tw := UiKit.text_width(nm, 18, true)
		var cw := icon + 8.0 + tw
		var x0 := (c.size.x - cw) / 2.0
		var line := Color(UiKit.MUTED, 0.35)
		c.draw_line(Vector2(PAD, mid), Vector2(x0 - 14.0, mid), line, 2.0)
		c.draw_line(Vector2(x0 + cw + 14.0, mid), Vector2(c.size.x - PAD, mid), line, 2.0)
		var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(trophy)))
		if tex != null:
			c.draw_texture_rect(tex, Rect2(x0, mid - icon / 2.0, icon, icon), false)
		UiKit.text(c, nm, Vector2(x0 + icon + 8.0, mid + 8.0), 18, Rules.tier_color(trophy).darkened(0.25), true))
	return c


## 목록 줄 폭 (스크롤 막대 자리를 뺀 폭) — 내 줄도 이 폭에 칸을 맞춘다.
func _list_w() -> float:
	return _body.size.x - 12.0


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


## 등급 칸 — 등급 그림만 (이름은 등급 구분 띠와 내 줄이 보여 준다).
func _tier(ci: Control, mid_y: float, trophy: int) -> void:
	var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(trophy)))
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(COL_TIER_C - TIER_ICON / 2.0, mid_y - TIER_ICON / 2.0, TIER_ICON, TIER_ICON), false)


## 등급 칸이 있나 (싱글 순위는 없다).
func _has_tier() -> bool:
	return true


## 닉네임 칸 왼쪽 (등급 칸이 없으면 순위 바로 옆으로 당긴다).
func _name_x() -> float:
	return COL_NAME_X


## 트로피 칸 오른쪽 끝 · 왼쪽 끝 — 목록 줄 오른쪽 끝에 맞춘다.
func _score_right() -> float:
	return _list_w() - PAD


func _score_left() -> float:
	return _score_right() - SCORE_W


## 점수 칸 — 트로피 숫자 (오른쪽 맞춤, 이름보다 한 단계 작게).
func _score(ci: Control, mid_y: float, v: int, fs: int) -> void:
	UiKit.text(ci, UiKit.commas(v), Vector2(_score_right(), mid_y + fs * 0.42), fs, UiKit.GOLD_TEXT, true, 2, SCORE_W)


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
		UiKit.text(ci, tr("RANK_COL_TIER"), Vector2(COL_TIER_C, y), 18, col, true, 1, 70.0)
	UiKit.text(ci, tr("RANK_COL_NAME"), Vector2(_name_x(), y), 18, col, true, 0, _score_left() - _name_x())
	UiKit.text(ci, _score_head(), Vector2(_score_right(), y), 18, col, true, 2, SCORE_W)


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


## 순위 한 줄 — 순위 · 등급 그림 · 얼굴 + 닉네임 ··· 트로피 (2026-12-15 원더). 누르면 프로필.
## 주간 보상은 줄마다 그리지 않는다 — 내 줄(아래)과 `보상` 팝업이 보여 준다.
func _make_row(e: Dictionary, mine: bool) -> Control:
	var row := Control.new()
	var rw := _list_w()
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
			_tier(row, mid, _row_value(e))
		_name_cell(row, Rect2(_name_x(), 0.0, _score_left() - 12.0 - _name_x(), ROW_H), nm, cat, mine)
		_score(row, mid, _row_value(e), 24))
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


## 늘 보이는 내 순위 줄 — 위 줄과 같은 칸(순위 · 등급 · 닉네임 · 트로피). 등급 그림 아래에 등급 이름,
## 닉네임 아래 한 줄에 지금 순위 보상(캔) 또는 순위 밖 안내.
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
	_tier(ci, mid - 14.0, trophy)
	UiKit.text(ci, tr(Rules.tier_key(trophy)), Vector2(COL_TIER_C, h - 18.0), 19, Rules.tier_color(trophy).darkened(0.25),
			true, 1, 70.0)
	_score(ci, mid, trophy, 28)
	var sub := ""
	var prize := false
	if rank > 0:
		prize = int(Reward.rank_prize(rank)[1]) > 0
		sub = tr("RANK_EXPECT") if prize else tr("BATTLE_RANK_NO_PRIZE").format({"n": Reward.RANK_TOP})
	elif state == "ok":
		sub = tr("BATTLE_RANK_NEED").format({"n": int(me.get("games", 0)), "min": _min_games()})
	_mine_name(ci, Rect2(_name_x(), 0.0, _score_left() - 12.0 - _name_x(), h), sub, rank if prize else 0)


## 내 줄 순위 칸 — 위 줄과 같은 자리에 `n위` 하나(가운데). 예전 작은 `내 랭킹` 글자는 칸 왼쪽 테에 붙어
## 삐져나와 뺐고, 내 줄이라는 표시는 이름 옆 `나` 알약이 맡는다 (2026-12-25 UI/UX 2차 #8).
func _mine_rank(ci: Control, h: float, rank: int) -> void:
	var t := tr("RANK_POSITION").format({"rank": UiKit.commas(rank)}) if rank > 0 else "-"
	UiKit.text(ci, t, Vector2(COL_RANK_C + 4.0, h / 2.0 + 11.0), 28, UiKit.TEXT, true, 1, 76.0)


## 내 줄 닉네임 칸 — 아랫줄(sub)이 있으면 이름은 위, sub 는 아래. prize_rank > 0 이면 sub 뒤에 그 순위 보상(캔).
func _mine_name(ci: Control, r: Rect2, sub: String, prize_rank: int) -> void:
	if sub == "":
		_name_cell(ci, r, GameState.display_name(), GameState.selected_cat, true)
		return
	_face(ci, Rect2(r.position.x, (r.size.y - FACE) / 2.0, FACE, FACE), GameState.selected_cat)
	var x := r.position.x + FACE + 12.0
	var me := tr("RANK_ME")
	var me_w := UiKit.text_width(me, 18, true) + 24.0 + 10.0
	var nw := UiKit.text(ci, GameState.display_name(), Vector2(x, 50.0), 26, UiKit.TEXT, true, 0, maxf(r.end.x - x - me_w, 80.0))
	UiKit.pill(ci, me, Vector2(x + nw + 10.0, 50.0 - 27.0), 32.0, 18, UiKit.WHITE, UiKit.GOLD_DEEP, true, 12.0)
	var pw := 0.0  # 캔 그림 + xN 자리 (_prize 와 같은 셈)
	if prize_rank > 0:
		pw = 12.0 + UiKit.text_width("x%d" % int(Reward.rank_prize(prize_rank)[1]), 19, true) + 2.0 + 19 * 1.4
	if prize_rank <= 0:  # 안내 줄 — 칸에 맞춰 줄이지 않고 두 줄로 (12-25 UI/UX 4차 59)
		UiKit.text_wrap(ci, sub, Vector2(x, 86.0), 20, UiKit.MUTED, true, maxf(r.end.x - x, 60.0), 2)
		return
	var sw := UiKit.text(ci, sub, Vector2(x, 88.0), 20, UiKit.MUTED, true, 0, maxf(r.end.x - x - pw, 60.0))
	if prize_rank > 0:
		_prize(ci, x + sw + pw, 82.0, prize_rank, 19)
