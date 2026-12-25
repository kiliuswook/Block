extends "res://core/scripts/bm_popup.gd"
## 뽑기 확률 팝업 — 지금 그 열에서 나올 수 있는 냥이와 확률 (게임산업법·구글 정책).
## 풀은 실제 뽑기와 같은 GameState.gacha_pool(mode), 확률은 GameState.gacha_odds(id, mode)에서 계산한다.
## 선택 뽑기는 이번 주 픽업 냥이가 맨 앞에 오고 PICKUP_RATE를 가져간다.
## 일반 뽑기는 모두 같은 확률이라 확률표 대신 "포함 냥이" 그림 격자로 보여 준다 (2026-12-07 원더 요청).
## 확률(1/n · %)은 위 요약 한 줄에 그대로 남긴다 (확률 공개 의무).

const ROW_H := 62.0
const ROWS := 8
const NAMES := ["SHOP_GACHA_RANDOM", "SHOP_GACHA_PICK", "SHOP_GACHA_CAN", "WPN_GACHA"]
const Weapons := preload("res://core/scripts/weapons.gd")
var random_name := NAMES[0]  # 일반 뽑기 이름 키 — 모바일 로비는 `캐릭터 뽑기` (title_mobile.gd)
# 포함 냥이 격자 (일반 뽑기)
const GRID_GAP := 14.0
const GRID_TOP := 96.0
const GEAR_GRID_TOP := 100.0  # 장비 뽑기 격자 시작 (2026-12-25 — 겹치는 머리 줄을 빼서)
const GEAR_NOTE_H := 180.0  # 장비 뽑기 아래 안내 두 줄 칸 (2026-12-25 — 잘렸다)
const NOTE_H := 96.0
const TILE_H_MAX := 168.0
# 냥이 그림 비율 — title.gd _fit_cat 과 같은 값
const CAT_UP := 0.95
const CAT_DOWN := 0.57
const CAT_SIDE := 0.8


func _card_size() -> Vector2:
	return Vector2(900.0, 960.0)  # 880 → 960: 포함 냥이 격자 4×4 + 안내 두 줄 (2026-12-07)


func _ready() -> void:
	super()
	_set_title(tr("ODDS_TITLE"))


func open(mode: int) -> void:
	_clear_body()
	if mode == GameState.GACHA_GEAR:
		_open_gears()
		_show()
		return
	_set_title(tr("ODDS_CATS_TITLE" if mode == GameState.GACHA_RANDOM else "ODDS_TITLE"))
	var w := _body.size.x
	var pool := GameState.gacha_pool(mode)
	var n := pool.size()
	_text_label(Rect2(0.0, -6.0, w, 46.0), tr(random_name if mode == GameState.GACHA_RANDOM else NAMES[mode]), 26, UiKit.TEXT, true, true)
	if n == 0:
		_text_label(Rect2(0.0, 220.0, w, 120.0), tr("ODDS_EMPTY"), 26, UiKit.MUTED, true, true)
		_show()
		return
	if mode == GameState.GACHA_RANDOM:
		_open_cats(pool)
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


## 일반 뽑기 — 포함 냥이를 그림 카드 격자로. 16종이면 4×4.
func _open_cats(pool: Array[String]) -> void:
	var w := _body.size.x
	var n := pool.size()
	var p := String.num(100.0 / n, 2)
	_text_label(Rect2(0.0, 42.0, w, 46.0), tr("ODDS_CATS_SUMMARY").format(
			{"n": n, "p": p}), 24, UiKit.TEXT, false, true)
	var cols := clampi(ceili(sqrt(float(n))), 1, 5)
	if n > 4 and cols < 4:
		cols = 4
	var rows := ceili(float(n) / cols)
	var tw := (w - GRID_GAP * (cols - 1)) / cols
	var avail := _body.size.y - GRID_TOP - NOTE_H
	var th := minf(TILE_H_MAX, (avail - GRID_GAP * (rows - 1)) / rows)
	var grid_w := tw * cols + GRID_GAP * (cols - 1)
	for i in n:
		var id := pool[i]
		var r := Rect2((i % cols) * (tw + GRID_GAP) + (w - grid_w) / 2.0,
				GRID_TOP + (i / cols) * (th + GRID_GAP), tw, th)
		_plate(r, func(ci: Control) -> void: _draw_cat_tile(ci, id))
	var note_y := GRID_TOP + rows * th + (rows - 1) * GRID_GAP + 10.0
	_text_label(Rect2(0.0, note_y, w, _body.size.y - note_y), tr("ODDS_NOTE"), 19,
			UiKit.MUTED, false, true)


## 냥이 카드 하나 — 그림 · 이름 · 다음 단계까지 (없는 냥이는 NEW 알약).
func _draw_cat_tile(ci: Control, id: String) -> void:
	var sz := ci.size
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, sz), UiKit.PANEL, 16)
	# 12-25 5차 72: 글자 단계로 커진 글자 키로 줄 높이를 잰다 — NEW·'n단계까지' 가 이름 아래를 가렸다
	var name_px := float(UiKit.fs_at(ci, 21))
	var sub_px := float(UiKit.fs_at(ci, 15))
	var name_h := name_px * 1.05 + 6.0
	var line_h := sub_px * 1.3 + 8.0
	var art := Rect2(10.0, 8.0, sz.x - 20.0, sz.y - 12.0 - name_h - line_h)
	# 시트 그림은 둘레 여백이 커서 _fit_cat 비율보다 1.25배 크게 그려야 칸을 채운다
	var s := minf(art.size.y / (CAT_UP + CAT_DOWN), art.size.x / (CAT_SIDE * 2.0)) * 1.25
	var at := Vector2(art.get_center().x,
			art.position.y + (art.size.y - s * (CAT_UP + CAT_DOWN)) / 2.0 + s * CAT_UP)
	Player.paint_cat(ci, at, s, 0.0, true, false, GameState.cat_skin(id))
	var name_y := art.end.y + name_px * 0.82 + 4.0
	UiKit.text(ci, tr(str(GameState.get_cat(id).name)), Vector2(sz.x / 2.0, name_y), 21,
			UiKit.TEXT, true, 1, sz.x - 16.0)
	_sub_line(ci, name_y + name_px * 0.3 + 8.0, sub_px, 15, GameState.cat_grade(id) == 0,
			tr("ODDS_COPIES").format({"left": GameState.copies_to_next(id),
			"grade": GameState.cat_grade(id) + 1}))


## 장비 뽑기 — 포함 장비를 그림 카드 격자로 (냥이 일반 뽑기의 "포함 냥이"와 같은 꼴, 2026-12-11).
## 풀은 실제 뽑기와 같은 GameState.weapon_pool() — 최고 단계 장비는 빠지고 나머지는 같은 확률.
func _open_gears() -> void:
	_set_title(tr("ODDS_GEARS_TITLE"))
	var w := _body.size.x
	var pool := GameState.weapon_pool()
	var n := pool.size()
	# 2026-12-25 UI/UX: 제목(포함 장비) 아래 '장비 뽑기' 줄은 겹치는 말이라 뺐다 — 요약 한 줄 + 격자 + 안내(잘리던 것)
	if n == 0:
		_text_label(Rect2(0.0, 220.0, w, 120.0), tr("WPN_ALL_MAX"), 26, UiKit.TEXT, true, true)
		return
	_text_label(Rect2(0.0, -6.0, w, 94.0), tr("ODDS_GEARS_SUMMARY").format(
			{"n": n, "p": String.num(100.0 / n, 2)}), 24, UiKit.TEXT, false, true)
	var top := GEAR_GRID_TOP
	var cols := 3
	var rows := ceili(float(n) / cols)
	var tw := (w - GRID_GAP * (cols - 1)) / cols
	var th := minf(TILE_H_MAX * 1.5, (_body.size.y - top - GEAR_NOTE_H - GRID_GAP * (rows - 1)) / rows)
	for i in n:
		var id := pool[i]
		var r := Rect2((i % cols) * (tw + GRID_GAP), top + (i / cols) * (th + GRID_GAP), tw, th)
		_plate(r, func(ci: Control) -> void: _draw_gear_tile(ci, id))
	var note_y := top + rows * th + (rows - 1) * GRID_GAP + 12.0
	_text_label(Rect2(0.0, note_y, w, _body.size.y - note_y), tr("ODDS_GEAR_NOTE"), 19,
			UiKit.MUTED, false, true)


## 장비 카드 하나 — 지금 단계 그림 · 이름 · 다음 단계까지 (없는 장비는 NEW 알약).
func _draw_gear_tile(ci: Control, id: String) -> void:
	var sz := ci.size
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, sz), UiKit.PANEL, 16)
	var name_px := float(UiKit.fs_at(ci, 24))
	var sub_px := float(UiKit.fs_at(ci, 17))
	var name_h := name_px * 1.05 + 6.0
	var line_h := sub_px * 1.3 + 8.0
	var lv := GameState.weapon_level(id)
	var side := minf(sz.x - 28.0, sz.y - 18.0 - name_h - line_h)
	var tex := Weapons.icon_tex(id, maxi(lv, 1))
	if tex != null:
		ci.draw_texture_rect(tex, Rect2((sz.x - side) / 2.0, 8.0, side, side), false)
	var name_y := 8.0 + side + name_px * 0.82 + 4.0
	UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(sz.x / 2.0, name_y), 24,
			UiKit.TEXT, true, 1, sz.x - 16.0)
	var pr := GameState.weapon_progress(id)
	_sub_line(ci, name_y + name_px * 0.3 + 8.0, sub_px, 17, lv == 0,
			tr("ODDS_GEAR_LEFT").format({"left": maxi(0, int(pr[1]) - int(pr[0])), "grade": lv + 1}))


## 이름 아래 한 줄 — 없는 것은 NEW 알약, 있는 것은 '다음 단계까지' 글자. top = 그 줄 윗선 (이름 글자 아래 + 틈).
func _sub_line(ci: Control, top: float, px: float, size: int, is_new: bool, s: String) -> void:
	var sz := ci.size
	if is_new:
		var h := px * 1.3
		_new_pill(ci, sz.x / 2.0, top, h, size)
	else:
		UiKit.text(ci, s, Vector2(sz.x / 2.0, top + px * 0.86), size, UiKit.MUTED, false, 1, sz.x - 16.0)


## `NEW` 알약 — 글자 단계 크기(UiKit.pill 이 글자에 맞춰 알약을 키운다)로 가운데 맞춤.
## 2026-12-25 UI/UX 2차: 고정 68×22 알약에 맞춰 글자가 화면 27 px 로 줄었다.
func _new_pill(ci: Control, cx: float, y: float, h: float, size: int) -> void:
	var t := tr("ODDS_CAT_NEW")
	var pad := 10.0
	var w := UiKit.font_bold().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs_at(ci, size)).x + pad * 2.0
	UiKit.pill(ci, t, Vector2(cx - w / 2.0, y), h, size, UiKit.BROWN, UiKit.YELLOW, true, pad)
