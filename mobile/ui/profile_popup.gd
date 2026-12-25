extends "res://core/scripts/bm_popup.gd"
## 프로필 팝업 (2026-12-08 원더) — docs/systems/profile.md. class_name 없음 — preload.
##
## 두 가지로 연다:
##  · open_mine()          — 위 바의 프로필 카드를 눌렀을 때. 이름 바꾸기 연필 + 업적 트로피 3칸을 걸고 뺄 수 있다.
##  · open_user(entry)     — 랭킹 팝업에서 다른 유저(줄)를 눌렀을 때. 읽기만.
## 보이는 것: 얼굴 · 이름 · Lv · 얻은 트로피 수 → 대표 트로피 3칸 → 주간 랭킹 기록(끝난 주마다 모드 · 순위 / 참가자 · 기록).
## 다른 유저의 값은 서버 get_profile (Cloud.fetch_profile). 오프라인(시험·봇 보드)은 정해진 가짜 프로필.

const CatSprite := preload("res://core/scripts/cat_sprite.gd")

signal rename_pressed  # 내 프로필의 연필 — 타이틀이 닉네임 창을 연다

const HEAD_H := 150.0
const AVATAR := 130.0
const SLOT_Y := 196.0  # "대표 트로피" 제목 줄
const SLOT_H := 262.0
const SLOT_GAP := 18.0
const WEEK_Y := 552.0  # "주간 랭킹 기록" 제목 줄 (12-25 3차 42번: 524 → 552 — 트로피 칸과 틈 10 → 38)
const ROW_H := 66.0
const ROW_GAP := 8.0
const PICK_COLS := 5
const MAX_WEEK_ROWS := 40

var mine := false
var data := {}  # {"id","name","cat","level","shown","trophies","weeks"}
var state := "ok"  # ok · loading · fail · offline
var _pick_slot := -1  # 트로피 고르는 중인 칸 (-1 = 프로필 보기)
var _req := 0  # 늦게 온 응답이 다른 사람 프로필을 덮지 않게


func _card_size() -> Vector2:
	return Vector2(900.0, 1400.0)


func _ready() -> void:
	super()
	Achv.shown_changed.connect(func() -> void:
		if visible and mine:
			data = _my_data(data.get("weeks", []))
			_rebuild())


## 내 프로필 — 이름·냥이·트로피는 기기 값 그대로, 주간 기록만 서버에서 받는다.
func open_mine() -> void:
	mine = true
	_pick_slot = -1
	_set_title(tr("PROFILE_MY"))
	data = _my_data([])
	await _load(Ranks.my_id())


## 다른 유저 — 랭킹 줄 하나({"id","name","cat"}).
func open_user(entry: Dictionary) -> void:
	var id := str(entry.get("id", ""))
	if id == Ranks.my_id():
		await open_mine()
		return
	mine = false
	_pick_slot = -1
	_set_title(tr("PROFILE_TITLE"))
	data = {"id": id, "name": str(entry.get("name", "")), "cat": str(entry.get("cat", "")),
			"level": 0, "shown": [], "trophies": [], "weeks": []}
	await _load(id)


func _my_data(weeks: Array) -> Dictionary:
	return {"id": Ranks.my_id(), "name": GameState.display_name(), "cat": GameState.selected_cat,
			"level": Account.level(), "shown": Achv.shown(), "trophies": Achv.trophy_owned(),
			"weeks": weeks}


func _load(id: String) -> void:
	_req += 1
	var req := _req
	if not Ranks.online() or Ranks.backend() != Ranks.Backend.SERVER or id.begins_with("bot-"):
		if mine:
			state = "offline"
		else:
			data = mock_profile(data)
			state = "ok"
		_rebuild()
		_show()
		return
	state = "loading"
	_rebuild()
	_show()
	var got: Dictionary = await Cloud.fetch_profile(id)
	if req != _req or not visible:
		return
	if got.is_empty():
		state = "fail"
	else:
		state = "ok"
		if mine:
			data = _my_data(got.get("weeks", []) if got.get("weeks") is Array else [])
		else:
			for k in ["name", "cat", "level", "shown", "trophies", "weeks"]:
				var v: Variant = got.get(k)
				if v != null and not (v is String and str(v) == ""):
					data[k] = v
	_rebuild()


## 오프라인(봇 보드·시험 실행)용 가짜 프로필 — 같은 사람은 늘 같은 값.
static func mock_profile(base: Dictionary) -> Dictionary:
	var d := base.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cattris-profile-" + str(base.get("id", "")))
	var owned: Array = []
	for t: Dictionary in Achv.trophies():
		if rng.randf() < 0.45:
			owned.append(str(t.id))
	var shown: Array = []
	for id: String in owned:
		if shown.size() < 3:
			shown.append(id)
	while shown.size() < 3:
		shown.append("")
	d["trophies"] = owned
	d["shown"] = shown
	d["level"] = rng.randi_range(8, 50)
	var weeks: Array = []
	var w := Ranks.prev_week_id()
	for i in 7:
		for mode_key: String in ["classic", "endless"]:
			if rng.randf() < 0.3:
				continue
			var players := rng.randi_range(80, 400)
			var rank := rng.randi_range(1, 60) if rng.randf() < 0.7 else rng.randi_range(1, players)
			var v := rng.randi_range(20000, 260000) if mode_key == "classic" else rng.randi_range(18, 140)
			weeks.append({"week": w - i, "mode": mode_key, "rank": rank, "value": v,
					"players": players})
	d["weeks"] = weeks
	return d


# --- 그리기 -----------------------------------------------------------------------


func _rebuild() -> void:
	_rebuild_body()
	if is_visible_in_tree():  # 응답 뒤 다시 지은 버튼도 36 px 단계로 (4차 67: 실패 화면 '이름 바꾸기' 32 px)
		UiKit.lift_small(_body)


func _rebuild_body() -> void:
	_clear_body()
	if _pick_slot >= 0:
		_build_picker()
		return
	var w := _body.size.x
	_plate(Rect2(0.0, 0.0, w, HEAD_H), _draw_head)
	if mine:
		var pen := Button.new()
		pen.focus_mode = Control.FOCUS_NONE
		pen.size = Vector2(290.0, 66.0)  # 2026-12-25 250 → 290 (글자가 칸에 맞춰 줄었다)
		pen.position = Vector2(w - 290.0, HEAD_H - 66.0 - 12.0)  # 12-25 2차: 아래로 — ✕ 누르는 칸과 겹쳤다(42 → 72)
		pen.text = tr("PROFILE_RENAME")
		pen.clip_text = true
		UiKit.btn_card(pen, UiKit.GRAY_DEEP, 24)
		pen.pressed.connect(func() -> void:
			Sfx.play("click")
			rename_pressed.emit())
		_body.add_child(pen)
	_plate(Rect2(0.0, SLOT_Y, w, 50.0), func(ci: Control) -> void:
		_section_head(ci, tr("PROFILE_TROPHIES"))
		if mine:
			UiKit.text(ci, tr("PROFILE_TROPHY_HINT"), Vector2(w, 34.0), 19, UiKit.MUTED, false, 2,
					w * 0.55))
	var shown := _shown()
	var sw := (w - SLOT_GAP * 2.0) / 3.0
	for i in 3:
		var r := Rect2(i * (sw + SLOT_GAP), SLOT_Y + 56.0, sw, SLOT_H)
		var id := shown[i]
		_plate(r, func(ci: Control) -> void: _draw_slot(ci, id))
		if mine:
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.position = r.position
			b.size = r.size
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.pressed.connect(func() -> void:
				Sfx.play("click")
				_pick_slot = i
				_rebuild())
			_body.add_child(b)
	_plate(Rect2(0.0, WEEK_Y, w, 90.0), _draw_week_head)
	var top := WEEK_Y + 96.0
	var list_h := _body.size.y - top
	if state != "ok" or (data.get("weeks", []) as Array).is_empty():
		var msg := tr("PROFILE_NO_WEEKS")
		match state:
			"loading":
				msg = tr("PROFILE_LOADING")
			"fail":
				msg = tr("PROFILE_FAIL")
			"offline":
				msg = tr("PROFILE_OFFLINE")
		# 빈 상태: 그림 + 한 줄, 카드는 그 끝까지만 (2026-12-25 UI/UX 23·27번 — 아래 절반이 비었다)
		var lab := _text_label(Rect2(20.0, top + 150.0, w - 40.0, 110.0), msg, 24, UiKit.MUTED, false, true)
		UiKit.empty_art(lab, "art_medal.png", 120.0, 10.0)  # 3차 43번: 유령 대신 메달
		var foot := 0.0
		if state == "fail":  # 못 받았으면 [다시 시도] (12-25 UI/UX 4차 56 — 우편과 같은 초록 버튼)
			var rb := Button.new()
			rb.text = tr("MAIL_RETRY")
			rb.size = Vector2(320.0, 120.0)
			rb.position = Vector2((w - 320.0) / 2.0, top + 150.0 + 110.0 + 20.0)
			rb.focus_mode = Control.FOCUS_NONE
			UiKit.btn_primary(rb, 36)
			rb.pressed.connect(func() -> void:
				Sfx.play("click")
				_load(str(data.get("id", ""))))
			_body.add_child(rb)
			foot = 20.0 + 120.0
		_card.size.y = minf(_card_size().y, _body.position.y + top + 150.0 + 110.0 + foot + 40.0)
		return
	_card.size.y = _card_size().y
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(0.0, top)
	scroll.size = Vector2(w, list_h)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(ROW_GAP))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var weeks: Array = data.get("weeks", [])
	for i in mini(weeks.size(), MAX_WEEK_ROWS):
		var e: Variant = weeks[i]
		if not e is Dictionary:
			continue
		var row := Control.new()
		row.custom_minimum_size = Vector2(w - 12.0, ROW_H)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var ed: Dictionary = e
		row.draw.connect(func() -> void: _draw_week_row(row, ed))
		box.add_child(row)


func _shown() -> Array[String]:
	var out: Array[String] = []
	var arr: Variant = data.get("shown", [])
	for i in 3:
		var id := ""
		if arr is Array and i < (arr as Array).size():
			id = str(arr[i])
		if Achv.trophy(id).is_empty():
			id = ""
		out.append(id)
	return out


func _section_head(ci: Control, s: String) -> void:
	UiKit.text(ci, s, Vector2(4.0, 36.0), 30, UiKit.BROWN, true, 0, ci.size.x * 0.5)


func _draw_head(ci: Control) -> void:
	var c := Vector2(AVATAR / 2.0 + 4.0, HEAD_H / 2.0)
	ci.draw_circle(c, AVATAR / 2.0, UiKit.INK)
	ci.draw_circle(c, AVATAR / 2.0 - 5.0, UiKit.CARD_SKY)
	var cat_id := str(data.get("cat", ""))
	if mine:
		Player.paint_cat(ci, c + Vector2(0.0, AVATAR * 0.06), AVATAR * 0.5, 0.0, true, false,
				GameState.cat_skin(GameState.featured_cat()))
	elif GameState.has_cat(cat_id):
		var char_id := str(GameState.get_cat(cat_id).get("char", ""))
		var t := CatSprite.face_texture(char_id)
		if t != null:
			var r := Rect2(c - Vector2(AVATAR, AVATAR) * 0.36, Vector2(AVATAR, AVATAR) * 0.72)
			ci.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id))
	var x := AVATAR + 30.0
	var name_w := ci.size.x - x - (310.0 if mine else 0.0)  # [이름 바꾸기] 290 + 틈 20 (12-25 2차 — 일본어 줄이 버튼 밑으로 들어갔다)
	UiKit.text(ci, str(data.get("name", "")), Vector2(x, 66.0), 38, UiKit.TEXT, true, 0, name_w)
	var line := ""
	var lv := int(data.get("level", 0))
	if lv > 0:
		line = tr("PROFILE_LEVEL").format({"n": lv}) + "   "
	var owned: Variant = data.get("trophies", [])
	var n := (owned as Array).size() if owned is Array else 0
	if state == "ok" or mine:
		line += tr("PROFILE_TROPHY_N").format({"n": n, "m": Achv.trophies().size()})
	UiKit.text_wrap(ci, line.replace("   ", " · "), Vector2(x, 112.0), 24, UiKit.MUTED, true, name_w, 2)  # 길면 두 줄


## 트로피 칸 하나 — 그림 + 이름. 빈칸은 내 프로필이면 "+ 걸기", 남이면 흐린 "비어 있음".
func _draw_slot(ci: Control, id: String) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	if id == "":
		UiKit.round_rect(ci, r, UiKit.PANEL, 22)
		var c := r.get_center() - Vector2(0.0, 22.0)
		if mine:
			ci.draw_circle(c, 40.0, UiKit.WHITE)
			ci.draw_line(c - Vector2(18.0, 0.0), c + Vector2(18.0, 0.0), UiKit.MUTED, 7.0, true)
			ci.draw_line(c - Vector2(0.0, 18.0), c + Vector2(0.0, 18.0), UiKit.MUTED, 7.0, true)
		UiKit.text(ci, tr("PROFILE_SLOT_ADD" if mine else "PROFILE_SLOT_EMPTY"),
				Vector2(r.size.x / 2.0, r.size.y - 40.0), 22, UiKit.MUTED, true, 1, r.size.x - 20.0)
		return
	UiKit.round_rect_outline(ci, r, UiKit.TRAY, 22, 4, UiKit.YELLOW_DEEP)
	var s := r.size.x - 50.0
	UiKit.draw_tex(ci, Achv.trophy_tex(id), Rect2((r.size.x - s) / 2.0, 12.0, s, s))
	UiKit.text(ci, tr("TROPHY_%s_NAME" % id.trim_prefix("TR_")), Vector2(r.size.x / 2.0,
			r.size.y - 22.0), 22, UiKit.TEXT, true, 1, r.size.x - 20.0)


func _draw_week_head(ci: Control) -> void:
	_section_head(ci, tr("PROFILE_WEEKS"))
	# 모드별 최고 순위 한 줄
	var best := {}
	for e: Variant in data.get("weeks", []):
		if e is Dictionary:
			var m := str(e.get("mode", ""))
			var rk := int(e.get("rank", 0))
			if rk > 0 and (not best.has(m) or rk < int(best[m])):
				best[m] = rk
	var parts: Array[String] = []
	for m: String in ["classic", "endless"]:
		if best.has(m):
			parts.append("%s %s" % [tr("MODE_CLASSIC" if m == "classic" else "MODE_ENDLESS"),
					tr("RANK_POSITION").format({"rank": best[m]})])
	if not parts.is_empty():
		UiKit.text(ci, tr("PROFILE_BEST") + "  " + "  ·  ".join(parts), Vector2(4.0, 78.0), 21,
				UiKit.GOLD_DEEP, true, 0, ci.size.x - 8.0)


## 한 줄: 주(월요일 날짜) · 모드 알약 · 순위(1~3위 메달) / 참가자 · 기록.
func _draw_week_row(ci: Control, e: Dictionary) -> void:
	var w := ci.size.x
	var rank := int(e.get("rank", 0))
	var bg := Color("fffaf0")
	if rank >= 1 and rank <= 3:
		bg = [Color("fff6a8"), Color("efefef"), Color("f6dcb4")][rank - 1]
	UiKit.round_rect(ci, Rect2(0.0, 0.0, w, ROW_H), bg, 18)
	var mid := ROW_H / 2.0
	UiKit.text(ci, week_label(int(e.get("week", 0))), Vector2(18.0, mid + 8.0), 21, UiKit.TEXT,
			true, 0, 170.0)
	var mode_key := str(e.get("mode", ""))
	var pill := tr("MODE_CLASSIC" if mode_key == "classic" else "MODE_ENDLESS")
	UiKit.pill(ci, pill, Vector2(200.0, mid - 17.0), 34.0, 17, UiKit.WHITE,
			UiKit.GREEN_DEEP if mode_key == "classic" else UiKit.ORANGE)
	var rx := 470.0
	if rank >= 1 and rank <= 3:
		UiKit.draw_tex(ci, "medal%d.png" % rank, Rect2(rx - 26.0, mid - 26.0, 54.0, 50.0))
	var rt := tr("PROFILE_RANK").format({"rank": rank, "n": int(e.get("players", 0))})
	UiKit.text(ci, rt, Vector2(rx + 36.0, mid + 8.0), 21, UiKit.TEXT, true, 0, 150.0)
	UiKit.text(ci, Ranks.value_text(mode_key, int(e.get("value", 0))), Vector2(w - 16.0, mid + 8.0),
			21, UiKit.TEXT, true, 2, 130.0)


## 주 번호 → 그 주 월요일(KST) 날짜 "12월 1일 주".
static func week_label(week: int) -> String:
	var t := Ranks.WEEK_ANCHOR + week * Ranks.WEEK_LEN + 9 * 3600
	var d := Time.get_datetime_dict_from_unix_time(t)
	return TranslationServer.translate("PROFILE_WEEK").format({"m": d.month, "d": d.day})


# --- 트로피 고르기 (내 프로필) ------------------------------------------------------------


func _build_picker() -> void:
	var w := _body.size.x
	var cur := _shown()[_pick_slot]
	_text_label(Rect2(0.0, 0.0, w, 44.0), tr("PROFILE_PICK").format({"n": _pick_slot + 1}), 30,
			UiKit.BROWN, true, true)
	var owned := Achv.trophy_owned()
	_text_label(Rect2(0.0, 50.0, w, 70.0), tr("PROFILE_PICK_NONE") if owned.is_empty()
			else tr("PROFILE_PICK_HINT"), 21, UiKit.MUTED, false, true)
	var cw := (w - 12.0 * (PICK_COLS - 1)) / PICK_COLS
	var ch := cw + 96.0  # 이름 두 줄 자리 (2026-12-25 2차, 64 → 96)
	for i in Achv.trophies().size():
		var t: Dictionary = Achv.trophies()[i]
		var id := str(t.id)
		var r := Rect2((i % PICK_COLS) * (cw + 12.0), 140.0 + (i / PICK_COLS) * (ch + 14.0), cw, ch)
		var has := Achv.trophy_has(id)
		_plate(r, func(ci: Control) -> void: draw_trophy_cell(ci, id, has, id == cur))
		if has:
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.position = r.position
			b.size = r.size
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.pressed.connect(func() -> void:
				Sfx.play("click")
				var slot := _pick_slot
				_pick_slot = -1
				Achv.set_shown(slot, id)
				_rebuild())
			_body.add_child(b)
	var by := _body.size.y - 90.0
	var back := Button.new()
	back.text = tr("SET_BACK")
	back.size = Vector2(260.0, 80.0)
	back.position = Vector2(w / 2.0 + (10.0 if cur != "" else -130.0), by)
	back.focus_mode = Control.FOCUS_NONE
	UiKit.btn_card(back, UiKit.GRAY_DEEP, 28)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		_pick_slot = -1
		_rebuild())
	_body.add_child(back)
	if cur != "":
		var rm := Button.new()
		rm.text = tr("PROFILE_REMOVE")
		rm.size = Vector2(260.0, 80.0)
		rm.position = Vector2(w / 2.0 - 270.0, by)
		rm.focus_mode = Control.FOCUS_NONE
		UiKit.btn_normal(rm, 28)  # 빼기 = 흰 부정# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
		rm.pressed.connect(func() -> void:
			Sfx.play("click")
			var slot := _pick_slot
			_pick_slot = -1
			Achv.set_shown(slot, "")
			_rebuild())
		_body.add_child(rm)


## 트로피 칸 (고르기 격자 · 업적 화면 진열장이 같이 쓴다) — 얻은 것은 그림 + 이름, 못 얻은 것은 어두운 그림자 + 자물쇠.
static func draw_trophy_cell(ci: Control, id: String, has: bool, selected := false) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	if selected:
		UiKit.round_rect_outline(ci, r, UiKit.TRAY, 18, 5, UiKit.SELECT_COL)
	elif has:
		UiKit.round_rect_outline(ci, r, UiKit.TRAY, 18, 3, UiKit.YELLOW_DEEP)
	else:
		UiKit.round_rect(ci, r, UiKit.PANEL, 18)
	var s := r.size.x - 22.0
	var pic := Rect2((r.size.x - s) / 2.0, 8.0, s, s)
	UiKit.draw_tex(ci, Achv.trophy_tex(id), pic, Color.WHITE if has else Color(0.0, 0.0, 0.0, 0.22))
	if not has:
		UiKit.lock_icon(ci, pic.get_center(), s * 0.28)
	var name_s := TranslationServer.translate("TROPHY_%s_NAME" % id.trim_prefix("TR_"))
	# 2026-12-25 UI/UX 2차: 한 줄에 맞춰 줄이면 이름마다 크기가 달랐다(화면 28~34 px) — 같은 크기로 두 줄까지
	var lines := UiKit.wrap_lines(name_s, 18, true, r.size.x - 10.0, 2, ci)
	var lh := UiKit.font_bold().get_height(int(lines[0]))
	var n := lines.size() - 1
	var y0 := pic.end.y + (r.size.y - pic.end.y - lh * n) / 2.0 + lh * 0.74
	UiKit.text_wrap(ci, name_s, Vector2(r.size.x / 2.0, y0), 18,
			UiKit.TEXT if has else UiKit.MUTED, true, r.size.x - 10.0, 2, 1)
