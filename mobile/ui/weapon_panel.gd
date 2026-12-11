extends Control
## 모바일 장비 화면 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/weapons.md 7절
##
## 2026-12-10 원더 "장비도 캐릭터와 같은 시스템 · 비슷한 디자인 · 설명은 간단한 말 + 실제 사용 영상":
## 캐릭터 페이지(docs/systems/character_select.md)와 같은 짜임으로 한 장을 위아래로 넘긴다.
##   ① 상세 카드 — 큰 그림 판(보고 있는 단계 모습) · 이름 · 종류/패키지/단계 알약 · 그 단계 효과 ·
##      [장착]/장착 중 · 모은 카드 게이지, 그 아래 1~4단계 버튼(단계 그림, 못 연 단계는 회색 + 자물쇠)
##   ② 사용 방법 카드 — 실제 판을 녹화한 짧은 영상(그림 띠 shared/assets/ui/clips/, tests/weapon_clips.gd) + 한두 줄 설명
##   ③ 전체 장비 카드 — 보유 n/m + 3열 카드(그림 · 이름 · 별 4개 · 게이지), 누르면 ①②가 그 장비로 바뀐다
## 간격은 docs/art/ui_spacing.md — 카드 자리는 UiKit.card_rim() + AIR 로 계산한다.
## 판정·지급은 GameState(draw_weapons·equip_weapon)가 하고 여기는 그리고 부를 뿐이다.
##
## 로비 `장비` 탭 (docs/systems/lobby.md 11절): `content_top` 을 주고 지으면 제목·뒤로가기 없이
## 탭 페이지가 된다. 갈래 줄(`장비 관리 | 장비 뽑기`, title_mobile 이 위에 얹는다)이 `set_sub()` 로
## 장비 페이지(0)와 큰 뽑기 판(1)을 갈아 보인다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

const HEAD_DROP := 118.0  # 좌상단 유저 HUD 아래에서 헤더 시작 (업적 화면과 같다)
const MARGIN := 20.0  # 화면 옆 끝 ↔ 카드 테 (ui_spacing.md 2절)
const AIR := 26.0  # 카드 테 바깥끼리 틈 (ui_spacing.md 2절 AIR 24~28)
const PAD := 24.0  # 카드 면 안쪽 여백
const PLATE := 250.0  # 상세 카드 큰 그림 판
const STAGE_H := 170.0  # 1~4단계 버튼 높이 (캐릭터 CHAR_STAGE_H_V 와 같다)
const STAGE_GAP := 12.0
const CLIP_W := 360.0  # 사용 영상 칸 (4:3)
const TILE_H := 300.0  # 전체 장비 카드 한 칸
const TILE_GAP := 16.0
const GACHA_H := 300.0
const RESULT_CELL := 150.0

signal closed

## 로비 탭으로 지을 때 — 내용이 시작하는 y · 끝나는 y (화면 좌표). 음수면 예전 전체 화면 페이지.
var content_top := -1.0
var content_bottom := 0.0
var sub := 0  # 로비 탭: 0 장비 · 1 장비 뽑기
## 참이면 장비 뽑기 판을 이 화면이 아니라 타이틀(title.gd `_build_gear_gacha`)이 따로 세운다 —
## 캐릭터 뽑기와 같은 카드·연출 (2026-12-11 원더). 갈래 1 에서도 이 화면의 옛 뽑기 판은 숨는다.
var gacha_outside := false
const GACHA_H_TAB := 760.0  # 로비 `장비 뽑기` 판 높이 (화면이 낮으면 줄인다)

var _vw := 0.0
var _vh := 0.0
var _safe := Vector2.ZERO
var _view := ""  # 펼쳐 보는 장비
var _stage := 1  # 펼쳐 보는 단계 (1~4)
var _list: ScrollContainer  # 장비 페이지 (넘치면 끌어 넘긴다)
var _detail: Control
var _howto: Control
var _grid: Control
var _stage_btns: Array[Control] = []
var _tiles: Array[Control] = []
var _equip_btn: Button
var _clip_t := 0.0
var _clip_tex: Texture2D
var _clip_id := ""
var _gacha: Control
var _b1: Button
var _b10: Button
var _msg := ""
var _msg_t := 0.0
var _result: Control
var _got: Array = []
var _got_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := ScreenFit.ui_size(self)
	_safe = ScreenFit.safe(self)
	var drop := HEAD_DROP + _safe.x
	_vw = vp.x
	_vh = vp.y
	size = vp
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var lobby := content_top >= 0.0
	var head := Label.new()
	head.text = tr("WPN_TITLE")
	head.position = Vector2(303.0, 48.0 + drop)
	head.size = Vector2(_vw - 606.0, 62.0)
	head.clip_text = true
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 46)
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	head.visible = not lobby
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(_vw - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(back)
	back.visible = not lobby
	var top := content_top if lobby else 176.0 + drop
	var bottom := content_bottom if lobby else _vh - _safe.y - GACHA_H - 40.0
	var w := _vw - MARGIN * 2.0
	_view = GameState.equipped_weapon()
	if _view == "":
		_view = str(Weapons.IDS[0])
	_stage = clampi(GameState.weapon_level(_view), 1, Weapons.LV_MAX)
	_build_page(top, bottom)
	# 뽑기 판
	_gacha = Control.new()
	_gacha.position = Vector2(MARGIN + 20.0, bottom + 20.0)
	_gacha.size = Vector2(w - 40.0, GACHA_H)
	if lobby:  # 갈래 1 — 페이지 자리에 크게
		_gacha.position = Vector2(MARGIN + 20.0, content_top)
		_gacha.size = Vector2(w - 40.0, minf(GACHA_H_TAB, content_bottom - content_top - 20.0))
	_gacha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha.draw.connect(_draw_gacha)
	add_child(_gacha)
	var gw := _gacha.size.x
	var gh := _gacha.size.y
	var bh := 110.0 if lobby else 96.0
	_b1 = _pull_btn(1, Vector2(40.0, gh - bh - 24.0 - (12.0 if lobby else 0.0)), Vector2(gw / 2.0 - 60.0, bh))
	_b10 = _pull_btn(Weapons.GACHA_BULK, Vector2(gw / 2.0 + 20.0, gh - bh - 24.0 - (12.0 if lobby else 0.0)),
			Vector2(gw / 2.0 - 60.0, bh))
	# 결과 층 (누르면 닫힌다)
	_result = Control.new()
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.size = vp
	_result.visible = false
	_result.mouse_filter = Control.MOUSE_FILTER_STOP
	_result.draw.connect(_draw_result)
	_result.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			if _got_t > 0.35:
				_result.visible = false
				refresh())
	add_child(_result)
	if lobby:
		visible = true
		set_sub(sub)


## 장비 페이지 — 세 카드를 위에서부터 쌓아 넘기는 목록에 담는다 (ui_spacing.md 3절 규칙 1).
func _build_page(top: float, bottom: float) -> void:
	var rim := UiKit.card_rim()
	var fw := _vw - MARGIN * 2.0 - rim[0] - rim[2]  # 카드 면 폭
	var detail_h := PAD + PLATE + 18.0 + STAGE_H + PAD
	var howto_h := PAD + 44.0 + 14.0 + CLIP_W * 0.75 + PAD
	var tile_w := (fw - PAD * 2.0 - TILE_GAP * 2.0) / 3.0
	var rows := ceili(Weapons.IDS.size() / 3.0)
	var grid_h := PAD + 44.0 + 16.0 + rows * TILE_H + (rows - 1) * TILE_GAP + PAD
	var hs := [detail_h, howto_h, grid_h]
	var total := 0.0
	for h: float in hs:
		total += rim[1] + h + rim[3] + AIR
	total -= AIR
	_list = ScrollContainer.new()
	_list.name = "GearPage"
	# 넘기는 판은 화면 양옆을 반 여백씩 안으로 — 카드 테(MARGIN)는 그 안에 다 들어온다
	_list.position = Vector2(MARGIN * 0.5, top)
	_list.size = Vector2(_vw - MARGIN, bottom - top)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if total <= _list.size.y \
			else ScrollContainer.SCROLL_MODE_AUTO
	add_child(_list)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(_list.size.x, total)
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(holder)
	var y := 0.0
	var cards: Array[Control] = []
	for i in 3:
		var c := Control.new()
		c.position = Vector2(MARGIN * 0.5 + rim[0], y + rim[1])
		c.size = Vector2(fw, hs[i])
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		holder.add_child(c)
		UiKit.mark_card(c)
		cards.append(c)
		y += rim[1] + hs[i] + rim[3] + AIR
	_detail = cards[0]
	_detail.name = "GearDetail"
	_detail.draw.connect(_draw_detail)
	_howto = cards[1]
	_howto.name = "GearHowto"
	_howto.draw.connect(_draw_howto)
	_grid = cards[2]
	_grid.name = "GearGrid"
	_grid.draw.connect(_draw_grid_card)
	# 장착 버튼 — 큰 그림 판 오른쪽, 게이지 위
	var ix := PAD + PLATE + 28.0
	_equip_btn = Button.new()
	_equip_btn.focus_mode = Control.FOCUS_NONE
	_equip_btn.position = Vector2(ix, PAD + PLATE - 78.0 - 14.0 - 72.0)
	_equip_btn.size = Vector2(fw - ix - PAD, 72.0)
	_equip_btn.text = tr("WPN_EQUIP")
	UiKit.btn_primary(_equip_btn, 30)
	_equip_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		GameState.equip_weapon(_view)
		refresh())
	_detail.add_child(_equip_btn)
	# 1~4단계 버튼
	var sw := (fw - PAD * 2.0 - STAGE_GAP * (Weapons.LV_MAX - 1)) / Weapons.LV_MAX
	for i in Weapons.LV_MAX:
		var lvl := i + 1
		var b := _hit_btn(_detail, Rect2(PAD + i * (sw + STAGE_GAP), PAD + PLATE + 18.0, sw, STAGE_H))
		b.draw.connect(func() -> void: _draw_stage_btn(b, lvl))
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_stage = lvl
			refresh())
		_stage_btns.append(b)
	# 전체 장비 칸
	for i in Weapons.IDS.size():
		var id: String = Weapons.IDS[i]
		var r := Rect2(PAD + (i % 3) * (tile_w + TILE_GAP), PAD + 44.0 + 16.0 + floori(i / 3.0) * (TILE_H + TILE_GAP),
				tile_w, TILE_H)
		var t := _hit_btn(_grid, r)
		t.draw.connect(func() -> void: _draw_tile(t, id))
		t.pressed.connect(func() -> void:
			Sfx.play("click")
			_view = id
			_stage = clampi(GameState.weapon_level(id), 1, Weapons.LV_MAX)
			_list.scroll_vertical = 0  # 펼친 장비가 보이게 맨 위로
			refresh())
		_tiles.append(t)


## 그림만 그리는 누름 칸 — 끌어 넘기기는 drag_scroll 이 맡는다.
func _hit_btn(parent: Control, r: Rect2) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	parent.add_child(b)
	return b


## 로비 탭 갈래 — 0 무기 카드 · 1 무기 뽑기.
func set_sub(i: int) -> void:
	sub = i
	if content_top < 0.0:
		return
	if _list != null:
		_list.visible = i == 0
	_gacha.visible = i == 1 and not gacha_outside
	refresh()


func _pull_btn(n: int, at: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = at
	b.size = sz
	b.text = tr("WPN_PULL_N").format({"n": n, "g": UiKit.commas(Weapons.price(n))})
	b.clip_text = true
	UiKit.btn_yellow(b, 32)
	b.pressed.connect(func() -> void: _pull(n))
	_gacha.add_child(b)
	return b


func _pull(n: int) -> void:
	if GameState.weapon_capacity() <= 0:
		_say(tr("WPN_ALL_MAX"))
		return
	var got := GameState.draw_weapons(n)
	if got.is_empty():
		Sfx.play("error")
		_say(tr("WPN_NO_GOLD"))
		return
	Sfx.play("record")
	_got = got
	_got_t = 0.0
	_result.visible = true
	move_child(_result, -1)
	refresh()


func _say(s: String) -> void:
	_msg = s
	_msg_t = 2.2
	_gacha.queue_redraw()


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	if content_top >= 0.0:  # 로비 탭은 닫히지 않는다 — 결과 층만
		_result.visible = false
		return
	visible = false
	_result.visible = false
	closed.emit()


## 뽑기 결과 층이 떠 있나 (로비 탭에서 Esc·뒤로가 먼저 닫는다).
func result_open() -> bool:
	return _result != null and _result.visible


func refresh() -> void:
	_equip_btn.visible = GameState.weapon_level(_view) > 0 and GameState.equipped_weapon() != _view
	for c: Control in [_detail, _howto, _grid]:
		c.queue_redraw()
	for b in _stage_btns:
		b.queue_redraw()
	for t in _tiles:
		t.queue_redraw()
	var cap := GameState.weapon_capacity()
	_b1.disabled = cap <= 0
	_b10.disabled = cap <= 0
	_gacha.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_t <= 0.0:
			_msg = ""
			_gacha.queue_redraw()
	if _result.visible:
		_got_t += delta
		_result.queue_redraw()
	if _list != null and _list.is_visible_in_tree():  # 사용 영상 — 그림 띠를 CLIP_FPS 로 돌린다
		_clip_t += delta
		_howto.queue_redraw()


func _draw() -> void:
	UiKit.paint_backdrop(self, size, 0, true)


# --- 그리기 -------------------------------------------------------------------------


func _card_box(ci: Control, r: Rect2, deep: Color, face: Color) -> void:
	UiKit.round_rect(ci, Rect2(r.position + Vector2(0.0, 8.0), r.size), deep, 28)
	UiKit.round_rect(ci, r, UiKit.INK, 28)
	UiKit.round_rect(ci, r.grow(-5.0), face, 24)


## 블록 스킨 카드 면 (테는 rect 바깥) — 다른 스킨은 예전 흰 카드.
func _skin_card(ci: Control) -> void:
	if UiKit.card_rim()[1] > 0.0:
		UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.WHITE, 28)
	else:
		_card_box(ci, Rect2(Vector2.ZERO, ci.size - Vector2(0.0, 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)


## 단계 그림 — 못 연 단계·없는 장비는 회색으로 눌러 그린다.
func _gear_art(ci: CanvasItem, id: String, lv: int, r: Rect2, lit: bool) -> void:
	var t := Weapons.icon_tex(id, lv)
	if t != null:
		ci.draw_texture_rect(t, r, false, Color.WHITE if lit else Color(0.25, 0.27, 0.33, 0.45))


func _tile(ci: CanvasItem, name: String, r: Rect2, fallback: Color) -> Rect2:
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, name, r, false, 30.0)
		return UiKit.skin_face(name, r, false, 30.0)
	UiKit.round_rect(ci, r, fallback, 22)
	return r


## ① 상세 카드: 큰 그림 판 · 이름 · 알약 · 효과 · 모은 카드 게이지 (장착 버튼·단계 버튼은 노드).
func _draw_detail() -> void:
	var ci := _detail
	_skin_card(ci)
	var id := _view
	var lv := GameState.weapon_level(id)
	var reached := lv >= _stage
	var plate := Rect2(PAD, PAD, PLATE, PLATE)
	var face := _tile(ci, "tile_yellow" if reached else "tile_gray", plate,
			Color("fff3c4") if reached else Color("e9eef4"))
	var art := minf(face.size.x, face.size.y) - 24.0
	_gear_art(ci, id, _stage, Rect2(face.get_center() - Vector2(art, art) / 2.0, Vector2(art, art)), true)
	var ix := plate.end.x + 28.0
	var iw := ci.size.x - ix - PAD
	# 이름 · 알약 줄 (종류 · 패키지 · 보는 단계)
	UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(ix, PAD + 40.0), 40, Color("2e1d00"), true, 0, iw)
	var py := PAD + 58.0
	var kx := ix
	kx += UiKit.pill(ci, tr(str(Weapons.KIND_KEY[id])), Vector2(kx, py), 40.0, 22, UiKit.WHITE, UiKit.CYAN_DEEP) + 8.0
	if GameState.is_package_gear(id):  # 상점 주간 패키지로만 얻는 장비 (docs/systems/package.md)
		kx += UiKit.pill(ci, tr("WPN_PKG_PILL"), Vector2(kx, py), 40.0, 22, UiKit.WHITE, UiKit.ORANGE_DEEP) + 8.0
	UiKit.pill(ci, tr("CHAR_REWARD_STEP").format({"n": _stage}), Vector2(kx, py), 40.0, 22,
			UiKit.WHITE, UiKit.GOLD_DEEP if _stage >= Weapons.LV_MAX else UiKit.PURPLE_DEEP)
	# 보는 단계의 효과 (두 줄까지)
	var eb := _equip_btn.position.y if _equip_btn.visible else PAD + PLATE - 78.0
	ci.draw_multiline_string(UiKit.font(), Vector2(ix, py + 40.0 + 34.0), Weapons.effect_text(id, _stage),
			HORIZONTAL_ALIGNMENT_LEFT, iw, 24, maxi(1, int((eb - py - 40.0 - 16.0) / 32.0)), UiKit.MUTED)
	if lv > 0 and GameState.equipped_weapon() == id:
		var t := tr("WPN_EQUIPPED")
		UiKit.pill(ci, t, Vector2(ix + iw - UiKit.text_width(t, 26, true) - 28.0, _equip_btn.position.y + 8.0), 56.0, 26,
				UiKit.WHITE, UiKit.GREEN_DEEP)
	_draw_prog(ci, Rect2(ix, PAD + PLATE - 78.0, iw, 78.0), id)


## 모은 카드 게이지 — 캐릭터 `모은 냥이` 칸(_draw_char_prog)과 같은 모양.
func _draw_prog(ci: Control, r: Rect2, id: String) -> void:
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "btn_white", r, false, 26.0)
		r = UiKit.skin_face("btn_white", r, false, 26.0)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.WHITE, 16, 3, UiKit.INK)
	var pad := 14.0
	var w := r.size.x - pad * 2.0
	var lv := GameState.weapon_level(id)
	var by := r.position.y + 6.0 + 20.0
	if lv >= Weapons.LV_MAX:
		UiKit.text(ci, tr("WPN_COPIES_MAX"), Vector2(r.get_center().x, r.get_center().y + 8.0), 22, UiKit.GOLD_DEEP, true, 1, w)
		return
	var p := Weapons.progress(int(GameState.weapon_copies.get(id, 0)))
	var have := int(p[0])
	var need := maxi(int(p[1]), 1)
	var hint := tr("WPN_COPIES_NEXT").format({"left": need - have, "grade": lv + 1})
	if lv <= 0:
		hint = tr("WPN_PKG_LOCKED" if GameState.is_package_gear(id) else "WPN_LOCKED")
	var lw := UiKit.text(ci, tr("WPN_COPIES_LABEL"), Vector2(r.position.x + pad, by), 20, UiKit.INK, true, 0, w * 0.34)
	var cw := UiKit.text(ci, "%d / %d" % [have, need], Vector2(r.position.x + pad + lw + 8.0, by), 20, UiKit.INK, true)
	UiKit.text(ci, hint, Vector2(r.end.x - pad, by), 16, UiKit.MUTED, false, 2, w - lw - cw - 24.0)
	var bh := minf(16.0, r.end.y - by - 10.0)
	var bar := Rect2(r.position.x + pad, r.end.y - 6.0 - bh, w, bh)
	if UiKit.jelly_on():
		UiKit.draw_jelly_bar(ci, bar, float(have) / need)
	else:
		UiKit.progress_bar(ci, bar, float(have) / need, UiKit.PURPLE)


## 단계 버튼: 그 단계 그림 + `n단계`. 보는 단계는 파란 블록 테, 못 연 단계는 회색 + 자물쇠.
func _draw_stage_btn(ci: Control, lvl: int) -> void:
	var done := GameState.weapon_level(_view) >= lvl
	var on := lvl == _stage
	var r := Rect2(Vector2.ZERO, ci.size)
	if on:
		UiKit.select_rim_begin(ci, r.size, 30.0)
	var f := _tile(ci, "tile_peach" if done else "tile_gray", r.grow(-2.0),
			Color("fff3c4") if done else Color("e0e0e0"))
	var fs := 24
	var a := minf(f.size.x - 24.0, f.size.y - fs - 30.0)
	_gear_art(ci, _view, lvl, Rect2(f.get_center().x - a / 2.0, f.position.y + 8.0, a, a), done)
	UiKit.text(ci, tr("CHAR_REWARD_STEP").format({"n": lvl}), Vector2(f.get_center().x, f.end.y - 8.0), fs,
			Color("2e1d00") if done else Color("6a6a6a"), true, 1, f.size.x - 16.0)
	if not done:
		UiKit.lock_icon(ci, Vector2(f.end.x - 20.0, f.position.y + 20.0), 18.0)
	if on:
		UiKit.select_rim_end(ci)


## ② 사용 방법: 실제 판 녹화(그림 띠) + 짧은 설명.
func _draw_howto() -> void:
	var ci := _howto
	_skin_card(ci)
	UiKit.text(ci, tr("WPN_HOWTO_TITLE"), Vector2(PAD, PAD + 34.0), 30, Color("2e1d00"), true)
	var cr := Rect2(PAD, PAD + 44.0 + 14.0, CLIP_W, CLIP_W * 0.75)
	UiKit.round_rect(ci, cr.grow(4.0), UiKit.INK, 20)
	UiKit.round_rect(ci, cr, UiKit.NAVY, 16)
	if _clip_id != _view:
		_clip_id = _view
		_clip_t = 0.0
		var path := Weapons.clip_path(_view)
		_clip_tex = load(path) if ResourceLoader.exists(path) else null
	if _clip_tex != null:
		var fw := _clip_tex.get_width() / float(Weapons.CLIP_COLS)
		var rows := ceili(Weapons.CLIP_FRAMES / float(Weapons.CLIP_COLS))
		var fh := _clip_tex.get_height() / float(rows)
		var k := int(_clip_t * Weapons.CLIP_FPS) % Weapons.CLIP_FRAMES
		ci.draw_texture_rect_region(_clip_tex, cr,
				Rect2((k % Weapons.CLIP_COLS) * fw, floori(k / float(Weapons.CLIP_COLS)) * fh, fw, fh))
	else:
		var a := cr.size.y * 0.6
		_gear_art(ci, _view, 1, Rect2(cr.get_center() - Vector2(a, a) / 2.0, Vector2(a, a)), true)
	var tx := cr.end.x + 24.0
	var tw := ci.size.x - tx - PAD
	ci.draw_multiline_string(UiKit.font(), Vector2(tx, cr.position.y + 30.0), tr(str(Weapons.HOWTO_KEY[_view])),
			HORIZONTAL_ALIGNMENT_LEFT, tw, 24, 7, UiKit.TEXT)


## ③ 전체 장비: 머리줄(보유 n/m)만 — 칸은 각자 그린다.
func _draw_grid_card() -> void:
	var ci := _grid
	_skin_card(ci)
	var owned := 0
	for id in Weapons.IDS:
		owned += 1 if GameState.weapon_level(id) > 0 else 0
	var w := UiKit.text(ci, tr("WPN_ALL"), Vector2(PAD, PAD + 34.0), 30, Color("2e1d00"), true)
	UiKit.text(ci, tr("CHAR_ALL_OWNED").format({"n": owned, "m": Weapons.IDS.size()}),
			Vector2(PAD + w + 16.0, PAD + 34.0), 26, Color("7d7d7d"))


## 전체 장비 한 칸 — 캐릭터 칸(title_mobile._draw_tile_jelly)과 같은 짜임: 그림 · 이름 · 별 4 · 게이지.
func _draw_tile(ci: Control, id: String) -> void:
	var lv := GameState.weapon_level(id)
	var have := lv > 0
	var viewing := id == _view
	var equipped := have and GameState.equipped_weapon() == id
	var r := Rect2(Vector2.ZERO, ci.size)
	if viewing:
		UiKit.select_rim_begin(ci, r.size, 30.0)
	var f := _tile(ci, "tile_yellow" if equipped else ("tile_peach" if have else "tile_gray"), r.grow(-2.0),
			Color("fff3c4") if have else Color("eceff3"))
	# 아래에서 위로 쌓는다 (ui_spacing.md 3절 규칙 4): 게이지 → 별 → 이름 → 남는 자리에 그림
	var gy := f.end.y - 12.0 - 16.0
	var star_y := gy - 22.0
	var ny := star_y - 20.0
	var a := minf(f.size.x - 36.0, ny - 30.0 - f.position.y - 10.0)
	var art := Rect2(f.get_center().x - a / 2.0, f.position.y + 10.0, a, a)
	_gear_art(ci, id, maxi(lv, 1), art, have)
	if GameState.is_package_gear(id):
		UiKit.pill(ci, tr("WPN_PKG_PILL"), f.position + Vector2(8.0, 8.0), 30.0, 17, UiKit.WHITE, UiKit.ORANGE_DEEP, true, 9.0)
	var corner := Vector2(f.end.x - 18.0, f.position.y + 18.0)
	if equipped:
		UiKit.check_badge(ci, corner, 14.0, Color("272727"))
	elif not have:
		UiKit.lock_icon(ci, corner, 18.0, Color("8b95a1"))
	UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(f.get_center().x, ny), 23,
			UiKit.TEXT if have else Color("8c93a8"), true, 1, f.size.x - 16.0)
	var sr := 10.0
	var step := sr * 2.0 + 5.0
	var sx := f.get_center().x - step * (Weapons.LV_MAX - 1) / 2.0
	for i in Weapons.LV_MAX:
		_star(ci, Vector2(sx + i * step, star_y), sr, i < lv)
	var maxed := lv >= Weapons.LV_MAX
	var p := Weapons.progress(int(GameState.weapon_copies.get(id, 0)))
	var prog := "MAX" if maxed else "%d/%d" % [int(p[0]), int(p[1])]
	var pw := UiKit.text_width("100/100", 16, true)
	var gauge := Rect2(f.position.x + 12.0, gy, f.size.x - 24.0 - pw - 6.0, 16.0)
	var ratio := 1.0 if maxed else float(p[0]) / maxf(float(p[1]), 1.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly_bar(ci, gauge, ratio if have else 0.0)
	else:
		UiKit.progress_bar(ci, gauge, ratio if have else 0.0, UiKit.GREEN)
	UiKit.text(ci, prog, Vector2(f.end.x - 10.0, gy + 14.0), 16, Color("5b6472") if have else Color("9aa1b5"), true, 2)
	if viewing:
		UiKit.select_rim_end(ci)


func _star(ci: CanvasItem, c: Vector2, r: float, on: bool) -> void:
	if on and UiKit.art_icon(ci, "star_big.png", c, r * 2.3):  # 채운 별은 별 그림, 빈 별은 도형 (캐릭터 칸과 같다)
		return
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.5))
	ci.draw_colored_polygon(pts, Color("ffb800") if on else Color(1, 1, 1, 0.75))


func _draw_gacha() -> void:
	var ci := _gacha
	var w := ci.size.x
	if ci.size.y > GACHA_H + 50.0:
		_draw_gacha_big(ci)
		return
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, GACHA_H - 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GACHA"), Vector2(w / 2.0, 64.0), 40, UiKit.BROWN, true, 1, w - 80.0)
	var line := _msg if _msg != "" else (tr("WPN_ALL_MAX") if GameState.weapon_capacity() <= 0
			else tr("WPN_RATE").format({"n": GameState.weapon_pool().size()}))
	UiKit.text(ci, line, Vector2(w / 2.0, 118.0), 26, UiKit.RED if _msg != "" else UiKit.MUTED, false, 1, w - 80.0)
	# 장비 그림 — 뽑기에 드는 장비만(패키지 전용 장비는 빠진다), 만렙이 아닌 것만 진하게
	var pool := GameState.weapon_pool()
	var gears := GameState.gacha_gears()
	for i in gears.size():
		var id: String = gears[i]
		var t := Weapons.icon_tex(id, maxi(GameState.weapon_level(id), 1))
		if t == null:
			continue
		var c := Vector2(w / 2.0 + (i - (gears.size() - 1) / 2.0) * 74.0, 152.0)
		ci.draw_texture_rect(t, Rect2(c - Vector2(30.0, 30.0), Vector2(60.0, 60.0)), false,
				Color.WHITE if id in pool else Color(1, 1, 1, 0.3))


## 로비 `아이템 뽑기` 판 — 제목 · 확률 한 줄 · 무기 셋을 크게(이름 · Lv, 뽑기에 든 것만 진하게) · [1회][10회].
func _draw_gacha_big(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	_card_box(ci, Rect2(Vector2.ZERO, Vector2(w, h - 8.0)), UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GACHA"), Vector2(w / 2.0, 78.0), 48, UiKit.BROWN, true, 1, w - 80.0)
	var line := _msg if _msg != "" else (tr("WPN_ALL_MAX") if GameState.weapon_capacity() <= 0
			else tr("WPN_RATE").format({"n": GameState.weapon_pool().size()}))
	UiKit.text(ci, line, Vector2(w / 2.0, 136.0), 28, UiKit.RED if _msg != "" else UiKit.MUTED, false, 1, w - 80.0)
	var pool := GameState.weapon_pool()
	var btn_top := _b1.position.y if _b1 != null else h - 150.0
	var room := btn_top - 170.0
	# 한 줄 3칸 — 뽑기에 드는 장비만 (패키지 전용 장비는 빠진다, 2026-12-10)
	var gears := GameState.gacha_gears()
	var per := 3
	var lines := maxi(1, ceili(float(gears.size()) / per))
	var row_h := room / lines
	var cell := minf(minf(230.0, (w - 100.0) / 3.0 - 20.0), row_h - 100.0)
	var step := (w - 80.0) / 3.0
	for i in gears.size():
		var id: String = gears[i]
		var cx := 40.0 + step * (i % per + 0.5)
		var cy := 170.0 + row_h * floori(float(i) / per) + (row_h - cell - 90.0) / 2.0
		var r := Rect2(cx - cell / 2.0, cy, cell, cell)
		var on := id in pool
		UiKit.round_rect(ci, r, UiKit.CARD_SKY if on else Color("eceff3"), 28)
		var t := Weapons.icon_tex(id, maxi(GameState.weapon_level(id), 1))
		if t != null:
			ci.draw_texture_rect(t, r.grow(-cell * 0.1), false, Color.WHITE if on else Color(1, 1, 1, 0.35))
		UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(cx, r.end.y + 42.0), 28, UiKit.TEXT, true, 1, step - 12.0)
		var lv := GameState.weapon_level(id)
		var sub_line := tr("WPN_MAX") if lv >= Weapons.LV_MAX else (tr("CHAR_REWARD_STEP").format({"n": lv}) if lv > 0 else tr("WPN_LOCKED"))
		UiKit.text(ci, sub_line, Vector2(cx, r.end.y + 78.0), 24,
				UiKit.GOLD_DEEP if lv >= Weapons.LV_MAX else UiKit.MUTED, true, 1, step - 12.0)


func _draw_result() -> void:
	var ci := _result
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.16, 0.16, 0.16, 0.72))
	var n := _got.size()
	var cols := mini(n, 5)
	var rows := ceili(float(n) / 5.0)
	var cw := RESULT_CELL + 18.0
	var ch := RESULT_CELL + 70.0
	var box := Rect2(0.0, 0.0, cols * cw + 80.0, rows * ch + 200.0)
	box.size.x = maxf(box.size.x, 640.0)
	box.position = (size - box.size) / 2.0
	_card_box(ci, box, UiKit.BLUE_DEEP, UiKit.WHITE)
	UiKit.text(ci, tr("WPN_GOT"), Vector2(box.get_center().x, box.position.y + 72.0), 42, UiKit.BROWN, true, 1)
	var x0 := box.get_center().x - cols * cw / 2.0
	for i in n:
		var g: Dictionary = _got[i]
		var k := clampf((_got_t - i * 0.08) / 0.25, 0.0, 1.0)
		if k <= 0.0:
			continue
		var cx := x0 + (i % 5) * cw + cw / 2.0
		var cy := box.position.y + 110.0 + (i / 5) * ch + RESULT_CELL / 2.0
		var s := RESULT_CELL * (0.6 + 0.4 * (1.0 - pow(1.0 - k, 3.0)))
		var r := Rect2(Vector2(cx, cy) - Vector2(s, s) / 2.0, Vector2(s, s))
		UiKit.round_rect(ci, r, UiKit.INK, 22)
		UiKit.round_rect(ci, r.grow(-4.0), Color("fff3bf") if g.fresh else UiKit.CARD_SKY, 19)
		var t := Weapons.icon_tex(str(g.id), int(g.lv))
		if t != null:
			ci.draw_texture_rect(t, r.grow(-12.0), false)
		var tag := ""
		var tc := UiKit.GREEN_DEEP
		if g.fresh:
			tag = tr("WPN_NEW")
			tc = UiKit.RED
		elif g.lv_up:
			tag = tr("CHAR_REWARD_STEP").format({"n": int(g.lv)})
			tc = UiKit.PURPLE_DEEP
		if tag != "":
			var pw := UiKit.text_width(tag, 22, true) + 24.0
			UiKit.pill(ci, tag, Vector2(cx - pw / 2.0, r.end.y + 8.0), 36.0, 22, UiKit.WHITE, tc, true, 12.0)
	UiKit.text(ci, tr("WPN_TAP_CLOSE"), Vector2(box.get_center().x, box.end.y - 30.0), 24, UiKit.MUTED, false, 1)
