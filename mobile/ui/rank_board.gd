extends Control
## 모바일 랭킹 팝업 본문 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/ranking.md
##
## 팝업은 **한 모드의 순위만** 보여 준다 — 어느 모드인지는 연 쪽(모드 카드의 `랭킹 보기`)이 정하고
## 제목에 적힌다. 위에서부터: [주간 | 시즌] 전환 → 안내 띠(주간: 초기화까지 남은 시간 · 보상 범위 /
## 시즌: 안내 한 줄) →
## 순위 목록(줄마다 그 순위의 주간 보상) → 늘 보이는 내 순위 줄 → 닫기.
## 값은 전부 `Ranks`에서 읽는다. 여기는 그리기만 한다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")

const SEG_H := 54.0
const INFO_Y := 64.0
const INFO_H := 80.0  # 12-25 UI/UX 4차 59: 48 → 80 — 시즌 안내 한 줄이 칸에 맞춰 화면 33 px 로 줄었다 → 두 줄 36 px
const LIST_Y := 154.0
const ROW_H := 100.0  # 줄 높이 화면 120 px (12-25 UI/UX 4차 65, 전 68 = 화면 82)
const ROW_GAP := 8.0
const MINE_H := 104.0  # 2026-12-25 UI/UX 2차: 78 → 104 — 두 줄 안내(36 px 단계)가 칸을 넘어 닫기 버튼과 겹쳤다
const CLOSE_H := 100.0  # 2026-12-25 2차: 60 → 100 — 팝업 주 버튼 화면 120 px 규칙으로 커진 버튼이 내 순위 줄을 덮었다
const MAX_ROWS := 50
const WEEK_BG := Color("fff8d6")
const ALL_BG := Color("e6f6ff")
const MINE_BG := Color("fff3bf")
const TOP_BG := [Color("fff6a8"), Color("efefef"), Color("f6dcb4")]

signal scope_changed(weekly: bool)
signal close_pressed
signal replay_pressed(entry: Dictionary, name_text: String, v: int)
signal profile_pressed(entry: Dictionary)  # 줄(얼굴·이름)을 눌렀다 — 그 유저의 프로필 팝업 (docs/systems/profile.md)

var mode := "classic"
var weekly := true

var _seg: Control
var _info: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _empty: Label
var _mine: Control
var _note: Label
var _row_w := 0.0


func build(sz: Vector2) -> void:
	size = sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bw := sz.x
	var bh := sz.y
	# [주간 | 시즌] 전환 (스팀·HTTP 백엔드면 예전 누적 — Ranks.long_key())
	_seg = Control.new()
	_seg.size = Vector2(bw, SEG_H)
	_seg.draw.connect(_draw_seg)
	add_child(_seg)
	for i in 2:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(bw / 2.0 * i, 0.0)
		b.size = Vector2(bw / 2.0, SEG_H)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void:
			if weekly == (i == 0):
				return
			Sfx.play("click")
			scope_changed.emit(i == 0))
		_seg.add_child(b)
	_info = Control.new()
	_info.position = Vector2(0.0, INFO_Y)
	_info.size = Vector2(bw, INFO_H)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.draw.connect(_draw_info)
	add_child(_info)
	var mine_y := bh - CLOSE_H - 12.0 - MINE_H
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0.0, LIST_Y)
	_scroll.size = Vector2(bw, mine_y - 10.0 - LIST_Y)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(ROW_GAP))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_row_w = bw - 12.0
	_empty = Label.new()
	_empty.position = Vector2(20.0, LIST_Y)
	_empty.size = Vector2(bw - 40.0, _scroll.size.y)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.label(_empty, 20, UiKit.MUTED, true)
	add_child(_empty)
	_mine = Control.new()
	_mine.position = Vector2(0.0, mine_y)
	_mine.size = Vector2(bw, MINE_H)
	_mine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mine.draw.connect(_draw_mine)
	add_child(_mine)
	var close := Button.new()
	close.text = tr("SET_CLOSE")
	close.size = Vector2(250.0, CLOSE_H)
	close.position = Vector2((bw - 250.0) / 2.0, bh - CLOSE_H - 4.0)
	close.focus_mode = Control.FOCUS_NONE
	UiKit.btn_card(close, UiKit.GRAY_DEEP, 24)
	close.pressed.connect(func() -> void: close_pressed.emit())
	add_child(close)
	_note = Label.new()  # 오프라인(임시 데이터) 안내 — 닫기 버튼 왼쪽
	_note.position = Vector2(0.0, bh - CLOSE_H - 4.0)
	_note.size = Vector2((bw - 250.0) / 2.0 - 10.0, CLOSE_H)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.clip_text = true
	_note.set_meta("tf_min", 0.45)  # 닫기 버튼 옆 좁은 칸의 작은 안내 — 오프라인에서만 보인다  # 칸 높이에 맞춰 TextFit 이 줄인다 — 긴 번역이 판 밖으로 나갔다 (2026-12-19)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.text = tr("RANK_MOCK_NOTE")
	UiKit.label(_note, 13, UiKit.MUTED)
	add_child(_note)


## 보드를 바꿔 다시 짓는다.
func show_board(mode_key: String, is_weekly: bool) -> void:
	mode = mode_key
	weekly = is_weekly
	_seg.queue_redraw()
	_info.queue_redraw()
	_mine.queue_redraw()
	_note.visible = not Ranks.online()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_scroll.scroll_vertical = 0
	var list := Ranks.entries(mode, weekly)
	_empty.visible = list.is_empty()
	if list.is_empty():
		_empty.text = tr("RANK_LOADING") if (Ranks.online() and Ranks.busy) \
				else tr("RANK_BE_FIRST")
		return
	var mine := Ranks.my_id()
	for i in mini(list.size(), MAX_ROWS):
		var e: Dictionary = list[i]
		_list.add_child(_make_row(i + 1, e, str(e.get("id")) == mine))
	preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children())  # 줄 차례 등장 (12-25 2차)


func _draw_seg() -> void:
	var w := _seg.size.x
	UiKit.round_rect(_seg, Rect2(0.0, 0.0, w, SEG_H), Color("ececec"), int(SEG_H / 2.0))
	var on := 0 if weekly else 1
	var pill := Rect2(w / 2.0 * on + 4.0, 4.0, w / 2.0 - 8.0, SEG_H - 8.0)
	UiKit.round_rect_outline(_seg, pill, UiKit.YELLOW if weekly else UiKit.RANK_BLUE,
			int(pill.size.y / 2.0), 3, UiKit.INK)
	for i in 2:
		UiKit.text(_seg, tr("RANK_WEEKLY" if i == 0 else Ranks.long_key()),
				Vector2(w / 4.0 + w / 2.0 * i, SEG_H / 2.0 + 8.0), 21,
				UiKit.TEXT if i == on else UiKit.MUTED, true, 1, w / 2.0 - 40.0)


func _draw_info() -> void:
	var w := _info.size.x
	UiKit.round_rect(_info, Rect2(0.0, 0.0, w, INFO_H), WEEK_BG if weekly else ALL_BG, 14)
	if not weekly:  # 시즌(모바일) / 누적(스팀·HTTP) — 안내 한 줄
		var note := tr("RANK_SEASON_NOTE" if Ranks.seasonal() else "RANK_ALLTIME_NOTE")
		var lines := UiKit.wrap_lines(note, 16, true, w - 32.0, 2, _info)
		var lh := UiKit.font_bold().get_height(int(lines[0]))
		UiKit.text_wrap(_info, note, Vector2(w / 2.0, INFO_H / 2.0 + 8.0 - lh * (lines.size() - 2) / 2.0), 16,
				UiKit.MUTED, true, w - 32.0, 2, 1)
		return
	var right := tr("RANK_REWARD_UPTO").format({"n": Ranks.CAN_RANKS})
	var rw := UiKit.text(_info, right, Vector2(w - 16.0, INFO_H / 2.0 + 6.0), 16,
			UiKit.GOLD_DEEP, true, 2, w * 0.42)
	UiKit.text(_info, tr("RANK_RESET_SHORT").format({"time": Ranks.week_remaining_text()}),
			Vector2(16.0, INFO_H / 2.0 + 6.0), 17, UiKit.TEXT, true, 0, w - rw - 48.0)


## 주간 보상을 오른쪽 끝(right)에 맞춰 그린다 — [코인 n] [캔 ×n]. 그린 폭을 돌려준다.
func _draw_prize(ci: Control, right: float, mid_y: float, rank: int, fs: int) -> float:
	var gold := Ranks.weekly_gold(rank)
	var cans := Ranks.weekly_cans(rank)
	var x := right
	var icon := fs * 1.35
	if cans > 0:
		x -= UiKit.text(ci, "×%d" % cans, Vector2(x, mid_y + fs * 0.36), fs, UiKit.TEXT, true, 2)
		x -= 3.0 + icon / 2.0
		UiKit.can_icon(ci, Vector2(x, mid_y), icon)
		x -= icon / 2.0 + 10.0
	if gold > 0:
		x -= UiKit.text(ci, UiKit.commas(gold), Vector2(x, mid_y + fs * 0.36), fs, UiKit.TEXT,
				true, 2)
		x -= 3.0 + icon / 2.0
		UiKit.coin_icon(ci, Vector2(x, mid_y), icon)
		x -= icon / 2.0
	return right - x


## 냥이 얼굴 한 칸.
func _draw_face(ci: Control, r: Rect2, cat_id: String) -> void:
	UiKit.round_rect(ci, r, UiKit.CARD_SKY, 12)
	var char_id := str(GameState.get_cat(cat_id).get("char", ""))
	var t := CatSprite.face_texture(char_id)
	if t != null:
		ci.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id))


func _draw_rank_no(ci: Control, c: Vector2, rank: int) -> void:
	if rank >= 1 and rank <= 3:
		UiKit.draw_tex(ci, "medal%d.png" % rank, Rect2(c.x - 30.0, c.y - 30.0, 62.0, 57.0))
	else:
		UiKit.text(ci, str(rank), c + Vector2(0.0, 8.0), 22, Color(UiKit.TEXT, 0.7), true, 1,
				52.0)


## 순위 한 줄 — 순위 · 얼굴 · 이름 · (기록 / 그 순위의 주간 보상 또는 STAGE).
func _make_row(rank: int, e: Dictionary, mine: bool) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(_row_w, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var name_text := str(e.get("name", "???"))
	var v := int(e.get("v", 0))
	var replay := Ranks.has_replay_for(mode, e, weekly)  # 주간 · 시즌 둘 다 ▶
	row.draw.connect(func() -> void:
		var w := _row_w
		var bg := Color("fffaf0")
		if mine:
			bg = MINE_BG
		elif rank <= 3:
			bg = TOP_BG[rank - 1]
		if mine:
			UiKit.round_rect_outline(row, Rect2(0.0, 0.0, w, ROW_H), bg, 18, 3, UiKit.GOLD_DEEP)
		else:
			UiKit.round_rect(row, Rect2(0.0, 0.0, w, ROW_H), bg, 18)
		_draw_rank_no(row, Vector2(36.0, ROW_H / 2.0), rank)
		_draw_face(row, Rect2(72.0, (ROW_H - 46.0) / 2.0, 46.0, 46.0), str(e.get("cat", "")))
		# 오른쪽 열 — 기록, 그 아래 보상(주간) 또는 STAGE(시즌 스테이지 모드)
		var right := w - 16.0
		var stage := int(e.get("stage", 0)) if (not weekly and mode == "classic") else 0
		var has_prize := weekly and (Ranks.weekly_gold(rank) > 0 or Ranks.weekly_cans(rank) > 0)
		var two := has_prize or stage > 0
		var vw_ := UiKit.text(row, Ranks.value_text(mode, v),
				Vector2(right, ROW_H / 2.0 - 3.0 if two else ROW_H / 2.0 + 8.0), 21, UiKit.TEXT, true, 2)
		var col_w := vw_
		if has_prize:
			col_w = maxf(col_w, _draw_prize(row, right, ROW_H / 2.0 + 15.0, rank, 15))
		elif stage > 0:
			col_w = maxf(col_w, UiKit.text(row, "%s %d" % [tr("RANK_STAGE"), stage],
					Vector2(right, ROW_H / 2.0 + 20.0), 15, UiKit.MUTED, true, 2))
		var name_room := w - 130.0 - col_w - 28.0 - (58.0 if replay else 0.0)
		var me := tr("RANK_ME")
		var me_w := (UiKit.text_width(me, 14, true) + 20.0 + 8.0) if mine else 0.0
		var nw := UiKit.text_ellipsis(row, name_text, Vector2(130.0, ROW_H / 2.0 + 8.0), 21, UiKit.TEXT,
				true, 0, maxf(name_room - me_w, 60.0))  # 줄이지 않고 … (2026-12-25 2차 — 이름이 화면 20 px 로 줄었다)
		if mine:
			UiKit.pill(row, me, Vector2(130.0 + nw + 8.0, ROW_H / 2.0 - 13.0), 26.0, 14,
					UiKit.WHITE, UiKit.GOLD_DEEP, true, 10.0))
	# 줄 전체 = 프로필 열기 (▶ 는 그 위에 따로 선다). 끌면 목록이 넘어가게 PASS.
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_filter = Control.MOUSE_FILTER_PASS
	hit.size = Vector2(_row_w, ROW_H)
	for st in ["normal", "hover", "pressed", "focus"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hit.pressed.connect(func() -> void:
		Sfx.play("click")
		profile_pressed.emit(e))
	row.add_child(hit)
	if replay:
		var play := Button.new()
		play.text = "▶"
		play.focus_mode = Control.FOCUS_NONE
		play.mouse_filter = Control.MOUSE_FILTER_PASS
		play.size = Vector2(48.0, 40.0)
		play.position = Vector2(_row_w - 16.0 - 150.0 - 52.0, (ROW_H - 44.0) / 2.0)
		UiKit.btn_card(play, UiKit.BLUE_DEEP, 15)
		play.pressed.connect(func() -> void:
			Sfx.play("click")
			replay_pressed.emit(e, name_text, v))
		row.add_child(play)
	return row


## 늘 보이는 내 순위 줄 — 순위 · 얼굴 · 이름 · 기록 · (주간) 지금 순위의 보상.
func _draw_mine() -> void:
	var ci := _mine
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(0.0, 5.0, w, MINE_H - 5.0), UiKit.YELLOW_DEEP, 20)
	UiKit.round_rect_outline(ci, Rect2(0.0, 0.0, w, MINE_H - 5.0), MINE_BG, 20, 3, UiKit.INK)
	var h := MINE_H - 5.0
	var rank := Ranks.my_rank(mode, weekly)
	var v := Ranks.board_value(mode, weekly)
	UiKit.text(ci, tr("RANK_MINE"), Vector2(18.0, 36.0), 14, UiKit.MUTED, true, 0, 92.0)
	UiKit.text(ci, tr("RANK_POSITION").format({"rank": rank}) if rank > 0 else "-",
			Vector2(18.0, 80.0), 27, UiKit.TEXT, true, 0, 92.0)
	_draw_face(ci, Rect2(118.0, (h - 52.0) / 2.0, 52.0, 52.0), GameState.selected_cat)
	if rank <= 0:
		var line := tr("RANK_NONE") if v <= 0 else tr("RANK_SUBMITTING")
		# 두 줄까지 나눠 가운데에 (2026-12-19 글자 단계 — 한 줄이면 칸을 넘는다)
		var wl := UiKit.wrap_lines(line, 17, true, w - 196.0, 2, ci)
		var lh := UiKit.font_bold().get_height(int(wl[0]))
		UiKit.text_wrap(ci, line, Vector2(176.0, h / 2.0 + lh * 0.36 - lh * (wl.size() - 2) / 2.0), 17, UiKit.MUTED,
				true, w - 196.0, 2)
		return
	var right := w - 18.0
	var has_prize := weekly and (Ranks.weekly_gold(rank) > 0 or Ranks.weekly_cans(rank) > 0)
	var col_w := UiKit.text(ci, Ranks.value_text(mode, v),
			Vector2(right, 33.0 if weekly else h / 2.0 + 9.0), 23, UiKit.TEXT, true, 2)
	if has_prize:
		var pw := _draw_prize(ci, right, 54.0, rank, 16)
		UiKit.text(ci, tr("RANK_EXPECT"), Vector2(right - pw - 8.0, 60.0), 13, UiKit.MUTED, true, 2)
		col_w = maxf(col_w, pw + 8.0 + UiKit.text_width(tr("RANK_EXPECT"), 13, true))
	elif weekly:
		col_w = maxf(col_w, UiKit.text(ci, tr("RANK_NO_PRIZE").format({"n": Ranks.CAN_RANKS}),
				Vector2(right, 60.0), 13, UiKit.MUTED, true, 2))
	UiKit.text_ellipsis(ci, GameState.display_name(), Vector2(176.0, h / 2.0 + 8.0), 21, UiKit.TEXT, true,
			0, maxf(w - 176.0 - col_w - 40.0, 60.0))
