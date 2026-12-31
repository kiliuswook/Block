extends Control
## 모바일 장비 화면 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/weapons.md 7절
##
## 2026-12-10 원더 "장비도 캐릭터와 같은 시스템 · 비슷한 디자인 · 설명은 간단한 말 + 실제 사용 영상",
## 2026-12-11 원더 "장비도 캐릭터 화면처럼" — 캐릭터 화면(docs/systems/character_select.md)과 같은 짜임:
##   위 `장착 장비` 한 줄 → 목록 [보유 장비] 3열 카드 → [아직 못 얻은 장비] 회색 카드
##   카드를 누르면 장비 정보 팝업: 큰 그림(보는 단계 모습) · 이름 · 종류/패키지/단계/장착 알약 · 그 단계 효과 ·
##   1~4단계 버튼 · 모은 카드 게이지 · 사용 장면(리플레이 기록을 작은 판에서 다시 그림 — core/scripts/gear_clip.gd,
##   기록은 tests/weapon_clips.gd, 2026-12-20 영상 → 코드 렌더) + 설명 ·
##   [장착] [업그레이드]. 단계는 업그레이드 버튼으로만 오른다(GameState.upgrade_weapon, 비용 없음).
## 간격은 docs/art/ui_spacing.md — 카드 자리는 UiKit.card_rim() + AIR 로 계산한다.
## 판정·지급은 GameState(draw_weapons·equip_weapon)가 하고 여기는 그리고 부를 뿐이다.
##
## 로비 `장비` 탭 (docs/systems/lobby.md 11절): `content_top` 을 주고 지으면 제목·뒤로가기 없이
## 탭 페이지가 된다. 장비 뽑기는 로비 `뽑기` 탭에 있다(2026-12-12) — 아래 뽑기 판은 전체 화면 페이지에서만 선다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const GearClip := preload("res://core/scripts/gear_clip.gd")

const HEAD_DROP := 118.0  # 좌상단 유저 HUD 아래에서 헤더 시작 (업적 화면과 같다)
const MARGIN := 20.0  # 화면 옆 끝 ↔ 카드 테 (ui_spacing.md 2절)
const AIR := 26.0  # 카드 테 바깥끼리 틈 (ui_spacing.md 2절 AIR 24~28)
const PAD := 24.0  # 카드 면 안쪽 여백
const STAGE_GAP := 14.0
const TILE_H := 300.0  # 장비 카드 한 칸
const REP_H := 188.0  # 위 `장착 장비` 줄 (캐릭터 화면 REP_H 와 같다)
const REP_AIR := 26.0
const REP_EMPTY_H := 420.0  # 장비가 하나도 없을 때 대표 칸 = 큰 빈 화면 안내 (2026-12-13 2차 시안)
const SEC_H := 76.0  # 구역 머리줄
const SEC_GAP := 30.0
## 장비 정보 팝업 (PC 크기로 짓고 통째로 키운다 — 타이틀 _make_overlay). 몸 폭 = POP_W - 80.
const POP_W := 800.0
const POP_PLATE := 280.0  # 큰 그림 한 변
const POP_STAGE_H := 150.0
const POP_PROG_H := 92.0
const POP_CLIP_H := 210.0  # 사용 장면 (4:3 → 폭 280)
const POP_BTN_H := 100.0
const POP_AIR := 30.0  # 블록 버튼 입술 ↔ 위 내용 (ui_spacing 26 이상)
const POP_H := 150.0 + POP_PLATE + 22.0 + POP_STAGE_H + POP_AIR + POP_PROG_H + POP_AIR + POP_CLIP_H + POP_AIR + POP_BTN_H
const TILE_GAP := 16.0
const GACHA_H := 300.0
const RESULT_CELL := 150.0

signal closed
signal gacha_wanted  # 장비가 하나도 없을 때 대표 칸 [장비 뽑기 가기] — 타이틀이 뽑기 탭 장비 열을 연다 (2026-12-13)
signal upgraded(id: String, lv: int)  # 장비를 한 단계 올렸다 — 타이틀이 업그레이드 연출을 띄우고 탭 알림 점을 갱신한다
signal notice(text: String)  # 팝업 위로 한 줄 알림 (골드 부족) — 타이틀이 토스트로 띄운다

## 팝업을 지어 주는 함수 (타이틀 _make_overlay: (제목, 닫기, 크기, ✕) → 메타 body/card 를 단 루트).
var overlay_maker: Callable

## 로비 탭으로 지을 때 — 내용이 시작하는 y · 끝나는 y (화면 좌표). 음수면 예전 전체 화면 페이지.
var content_top := -1.0
var content_bottom := 0.0

var _vw := 0.0
var _vh := 0.0
var _safe := Vector2.ZERO
var _view := ""  # 펼쳐 보는 장비
var _stage := 1  # 펼쳐 보는 단계 (1~4)
var _card: Control  # 장비 페이지 흰 카드
var _rep: Button  # 위 `장착 장비` 줄
var _list: ScrollContainer  # 목록 (넘치면 끌어 넘긴다)
var _heads: Array[Control] = []  # [보유 머리줄, 못 얻은 머리줄]
var _grids: Array[GridContainer] = []  # [보유 격자, 못 얻은 격자]
var _tiles_by: Dictionary = {}  # id → 칸
var _pop: Control  # 장비 정보 팝업 루트
var _detail: Control  # 팝업 몸 (그림·글·게이지·영상)
var _stage_btns: Array[Control] = []
var _tiles: Array[Control] = []
var _equip_btn: Button
var _upg_btn: Button
var _clip: SubViewportContainer  # 사용 장면 (gear_clip.gd)
var _clip_id := ""
var _clip_ok := false
var _gacha: Control
var _b1: Button
var _b10: Button
var _msg := ""
var _msg_t := 0.0
var _result: Control
var _got: Array = []
var _got_t := 0.0


const GearBook := preload("res://mobile/ui/meadow_gear.gd")
var book: GearBook

func use_meadow(bottom: float) -> void:
	_card.hide()
	book = GearBook.new()
	add_child(book)
	book.setup(self, size, _safe, bottom)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 로비 페이지는 이미 레일을 뺀 폭이다. CanvasLayer 직속일 때만 보정한다.
	if get_parent() is CanvasLayer:
		offset_right = -ScreenFit.ui_left
	var vp := ScreenFit.ui_size(self)
	_safe = ScreenFit.safe(self)
	var drop := HEAD_DROP + _safe.x
	_vw = vp.x
	_vh = vp.y
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var lobby := content_top >= 0.0
	var head := Label.new()
	head.text = tr("WPN_TITLE")
	head.position = Vector2(303.0, 48.0 + drop)
	head.size = Vector2(_vw - 606.0, 62.0)
	head.clip_text = true
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", UiKit.fs(46))
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	head.visible = not lobby
	var back := Button.new()
	back.text = tr("SET_BACK_FULL")
	UiKit.grow_hit(back, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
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
	_gacha.visible = not lobby  # 로비의 장비 뽑기 = 뽑기 탭 (title.gd _build_gacha_col)
	_gacha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha.draw.connect(_draw_gacha)
	add_child(_gacha)
	var gw := _gacha.size.x
	var gh := _gacha.size.y
	var bh := 96.0
	_b1 = _pull_btn(1, Vector2(40.0, gh - bh - 24.0), Vector2(gw / 2.0 - 60.0, bh))
	_b10 = _pull_btn(Weapons.GACHA_BULK, Vector2(gw / 2.0 + 20.0, gh - bh - 24.0),
			Vector2(gw / 2.0 - 60.0, bh))
	# 결과 층 (누르면 닫힌다)
	_result = Control.new()
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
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
		refresh()


## 장비 페이지 (2026-12-11 원더 "장비도 캐릭터 화면처럼"): 흰 카드 한 장 =
##   위 `장착 장비` 한 줄(REP_H) → 한 스크롤 목록 [보유 장비 n / m] 격자 → [아직 못 얻은 장비 k] 회색 격자.
##   칸을 누르면 장비 정보 팝업(큰 그림 · 이름 · 효과 · 1~4단계 · 모은 카드 · 사용 영상 · [장착] [업그레이드]).
func _build_page(top: float, bottom: float) -> void:
	var rim := UiKit.card_rim()
	var fw := _vw - MARGIN * 2.0 - rim[0] - rim[2]  # 카드 면 폭
	_card = Control.new()
	_card.name = "GearCard"
	_card.position = Vector2(MARGIN + rim[0], top + rim[1])
	_card.size = Vector2(fw, bottom - top - rim[1] - rim[3])
	_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_card.draw.connect(func() -> void: _skin_card(_card))
	add_child(_card)
	UiKit.mark_card(_card)
	_rep = _hit_btn(_card, Rect2(PAD, PAD, fw - PAD * 2.0, REP_H))
	_rep.name = "GearRep"
	_rep.draw.connect(func() -> void: _draw_rep(_rep))
	_rep.pressed.connect(func() -> void:
		var id := GameState.equipped_weapon()
		if id == "":
			if _no_gear():
				Sfx.play("click")
				gacha_wanted.emit()
			return
		Sfx.play("click")
		_open_pop(id))
	_list = ScrollContainer.new()
	_list.name = "GearPage"
	var ly := PAD + REP_H + REP_AIR
	_list.position = Vector2(PAD * 0.5, ly)
	_list.size = Vector2(fw - PAD, _card.size.y - ly - PAD * 0.5)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_card.add_child(_list)
	var box := VBoxContainer.new()
	box.name = "GearList"
	box.custom_minimum_size = Vector2(_list.size.x, 0.0)
	box.add_theme_constant_override("separation", 0)
	_list.add_child(box)
	var inner := _list.size.x - PAD  # 칸 줄 폭 (양옆 PAD/2 — 고른 칸 테가 들어갈 자리)
	var tile_w := floorf((inner - TILE_GAP * 2.0) / 3.0)
	_heads.clear()
	_grids.clear()
	for locked: bool in [false, true]:
		var h := Control.new()
		h.custom_minimum_size = Vector2(0.0, SEC_H + (SEC_GAP if locked else 0.0))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.draw.connect(func() -> void: _draw_sec_head(h, locked))
		box.add_child(h)
		_heads.append(h)
		var row := MarginContainer.new()
		row.add_theme_constant_override("margin_left", int(PAD * 0.5))
		row.add_theme_constant_override("margin_right", int(PAD * 0.5))
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(row)
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", int(TILE_GAP))
		g.add_theme_constant_override("v_separation", int(TILE_GAP))
		g.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(g)
		_grids.append(g)
	var foot := Control.new()
	foot.custom_minimum_size = Vector2(0.0, 28.0)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(foot)
	for id: String in Weapons.IDS:
		var t := Button.new()
		t.flat = true
		t.focus_mode = Control.FOCUS_NONE
		t.custom_minimum_size = Vector2(tile_w, TILE_H)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		t.draw.connect(func() -> void: _draw_tile(t, id))
		t.pressed.connect(func() -> void:
			Sfx.play("click")
			_open_pop(id))
		_tiles_by[id] = t
		_tiles.append(t)
		_grids[0].add_child(t)
	_sort_tiles()
	_build_pop()


## 장비 정보 팝업 — 타이틀의 _make_overlay(overlay_maker)로 짓는다(딤 · 흰 카드 · 제목 · ✕ · 유저 HUD 어둡게 남기기까지(lobby.md 1-2절)
## 캐릭터 정보 팝업과 같다). 없으면(단독 실행) 같은 꼴을 여기서 짓는다.
func _build_pop() -> void:
	var sz := Vector2(POP_W, POP_H)
	if overlay_maker.is_valid():
		_pop = overlay_maker.call(tr("WPN_INFO_TITLE"), close_pop, sz, true)
	else:
		_pop = _own_overlay(sz)
	_pop.name = "GearInfoPop"
	var body: Control = _pop.get_meta("body")
	_detail = Control.new()
	_detail.name = "GearDetail"
	_detail.size = body.size
	_detail.mouse_filter = Control.MOUSE_FILTER_PASS
	_detail.draw.connect(_draw_detail)
	body.add_child(_detail)
	_clip = GearClip.new()
	_clip.name = "GearClip"
	var cr := _clip_rect()
	_clip.position = cr.position
	_clip.size = cr.size
	_clip.visible = false
	_detail.add_child(_clip)
	var bw := body.size.x
	# 1~4단계 버튼
	var sw := (bw - STAGE_GAP * (Weapons.LV_MAX - 1)) / Weapons.LV_MAX
	for i in Weapons.LV_MAX:
		var lvl := i + 1
		var b := _hit_btn(_detail, Rect2(i * (sw + STAGE_GAP), POP_PLATE + 22.0, sw, POP_STAGE_H))
		b.draw.connect(func() -> void: _draw_stage_btn(b, lvl))
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			_stage = lvl
			refresh())
		_stage_btns.append(b)
	var by := _pop_btn_y()
	var hw := (bw - 20.0) / 2.0
	_equip_btn = Button.new()
	_equip_btn.name = "GearEquip"
	_equip_btn.focus_mode = Control.FOCUS_NONE
	_equip_btn.position = Vector2(0.0, by)
	_equip_btn.size = Vector2(hw, POP_BTN_H)
	_equip_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		GameState.equip_weapon("" if GameState.equipped_weapon() == _view else _view)
		refresh())
	_detail.add_child(_equip_btn)
	_upg_btn = Button.new()
	_upg_btn.name = "GearUpgrade"
	_upg_btn.focus_mode = Control.FOCUS_NONE
	_upg_btn.position = Vector2(hw + 20.0, by)
	_upg_btn.size = Vector2(hw, POP_BTN_H)
	_upg_btn.pressed.connect(_do_upgrade)
	_upg_btn.draw.connect(func() -> void:  # 윗줄 업그레이드 그림 + 글자, 아랫줄 골드 값 (캐릭터 팝업과 같다)
		var lv := GameState.weapon_level(_view)
		draw_upgrade_btn(_upg_btn, tr("CHAR_UPGRADE_MAX") if lv >= Weapons.LV_MAX else tr("CHAR_UPGRADE"),
				GameState.weapon_upgrade_gold(_view), GameState.can_upgrade_weapon(_view)))
	_detail.add_child(_upg_btn)


func _pop_prog_y() -> float:
	return POP_PLATE + 22.0 + POP_STAGE_H + POP_AIR


func _pop_howto_y() -> float:
	return _pop_prog_y() + POP_PROG_H + POP_AIR


## 사용 장면 칸 (팝업 몸 좌표, 4:3)
func _clip_rect() -> Rect2:
	var y := _pop_howto_y()
	return Rect2(4.0, y + 4.0, POP_CLIP_H * 4.0 / 3.0 - 8.0, POP_CLIP_H - 8.0)


func _pop_btn_y() -> float:
	return _pop_howto_y() + POP_CLIP_H + POP_AIR


## overlay_maker 가 없을 때 쓰는 같은 꼴 팝업 (딤 · 흰 카드 · 제목 · ✕, 메타 body/card).
func _own_overlay(sz: Vector2) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := Button.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiKit.DIM
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, sb)
	dim.pressed.connect(close_pop)
	root.add_child(dim)
	var card := Panel.new()
	card.position = ((Vector2(_vw, _vh) - sz) / 2.0).floor()
	card.size = sz
	card.add_theme_stylebox_override("panel", UiKit.card_box(UiKit.WHITE, 20))
	root.add_child(card)
	var head := Label.new()
	head.text = tr("WPN_INFO_TITLE")
	head.position = Vector2(0.0, 28.0)
	head.size = Vector2(sz.x, 64.0)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(head, 50, UiKit.BROWN, true)
	card.add_child(head)
	var body := Control.new()
	body.position = Vector2(40.0, 110.0)
	body.size = Vector2(sz.x - 80.0, sz.y - 150.0)
	card.add_child(body)
	root.set_meta("body", body)
	root.set_meta("card", card)
	return root


## 보유 칸은 위 격자(장착 → 업그레이드 가능 → 단계 높은 순 → 원래 순서), 못 얻은 칸은 아래 격자(원래 순서).
func _sort_tiles() -> void:
	if _grids.size() < 2:
		return
	var owned: Array[String] = []
	var locked: Array[String] = []
	for id: String in Weapons.IDS:
		if GameState.weapon_level(id) > 0:
			owned.append(id)
		else:
			locked.append(id)
	var eq := GameState.equipped_weapon()
	owned.sort_custom(func(a: String, b: String) -> bool:
		var ka := [0 if a == eq else 1, 0 if GameState.can_upgrade_weapon(a) else 1, -GameState.weapon_level(a),
				Weapons.IDS.find(a)]
		var kb := [0 if b == eq else 1, 0 if GameState.can_upgrade_weapon(b) else 1, -GameState.weapon_level(b),
				Weapons.IDS.find(b)]
		for i in ka.size():
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)
	for k in 2:
		var ids: Array[String] = owned if k == 0 else locked
		var g: GridContainer = _grids[k]
		for i in ids.size():
			var t: Control = _tiles_by[ids[i]]
			if t.get_parent() != g:
				t.get_parent().remove_child(t)
				g.add_child(t)
			g.move_child(t, i)
	_heads[0].visible = not owned.is_empty()
	_grids[0].get_parent().visible = not owned.is_empty()
	_heads[1].visible = not locked.is_empty()
	_grids[1].get_parent().visible = not locked.is_empty()
	for h in _heads:
		h.queue_redraw()
	_fit_rep()


## 대표 칸 높이 — 장비가 없으면 큰 빈 화면 안내, 있으면 한 줄. 아래 목록이 그만큼 내려간다.
func _fit_rep() -> void:
	if _rep == null or _list == null:
		return
	var h := REP_EMPTY_H if _no_gear() else REP_H
	_rep.size.y = h
	var ly := PAD + h + REP_AIR
	_list.position.y = ly
	_list.size.y = _card.size.y - ly - PAD * 0.5


func _open_pop(id: String) -> void:
	_view = id
	_stage = clampi(GameState.weapon_level(id), 1, Weapons.LV_MAX)
	_clip_id = ""
	if _pop.get_parent() != null:
		_pop.get_parent().move_child(_pop, -1)
	_pop.visible = true
	refresh()


func close_pop() -> void:
	if book != null and book.zoom:
		book.toggle_zoom()
		return
	if _pop == null or not _pop.visible:
		return
	_pop.visible = false
	if book != null:
		book.on_closed()
	_clip.stop()
	_clip.visible = false
	_clip_id = ""
	refresh()


## 장비 정보 팝업이 떠 있나 (로비에서 Esc·뒤로가 먼저 닫는다).
func pop_open() -> bool:
	return _pop != null and _pop.visible


## [업그레이드] — 다음 단계 몫을 다 모았을 때만 눌린다. 카드 + 골드(Weapons.LV_GOLD), GameState.upgrade_weapon.
## 골드가 모자라면 `골드가 부족하다냥!` (뽑기와 같은 알림).
func _do_upgrade() -> void:
	var id := _view
	if not GameState.upgrade_weapon(id):
		Sfx.play("error")
		if GameState.weapon_cards_ready(id):
			notice.emit(tr("SHOP_NO_GOLD"))
		return
	var lv := GameState.weapon_level(id)
	_stage = lv
	Achv.check()
	refresh()
	upgraded.emit(id, lv)


## 카드 수 게이지 — 냥이·장비 목록 칸 공통 (2026-12-15 원더 "3단계가 넘어가면 99/100 처럼 텍스트 공간이 부족해").
## 막대가 칸 폭을 다 쓰고 `모은 수/필요 수`(만렙은 MAX)는 막대 한가운데에 잉크 테 흰 글자로 얹는다 — 옆에 숫자 자리를
## 따로 두지 않아 151/151 같은 세 자리 수도 잘리지 않는다(넘치면 막대 폭에 맞춰 글자를 줄인다).
## 숫자가 든 막대 키: 숫자(size, 글자 단계 적용)의 글자 키 + 여백, 최소 min_h.
static func bar_h(ci: CanvasItem, size: int, min_h: float) -> float:
	var px := UiKit.fs_at(ci, size)
	return maxf(min_h, UiKit.font_bold().get_height(px) + 6.0)  # 글자 칸(위·아래 여백 포함)이 막대 안에


static func draw_count_bar(ci: CanvasItem, r: Rect2, ratio: float, s: String, size: int) -> void:
	if UiKit.jelly_on():
		# UiKit.draw_jelly_bar 와 같은 그림. 차오른 몫은 홈 안에 들어앉은 그림이라 UI 점검(JellyBox.audit)에는 홈만
		# 남긴다 — 안 그러면 가운데 숫자가 차오른 몫의 끝을 지날 때마다 '글자가 테를 밟음'으로 잡힌다.
		UiKit.draw_jelly(ci, "bar_track", r, true)
		if ratio > 0.0:
			var fill := r.grow(-maxf(2.0, r.size.y * 0.12))
			fill.size.x = maxf(fill.size.y, fill.size.x * clampf(ratio, 0.0, 1.0))
			var was: bool = UiKit.JellyBox.audit_on
			UiKit.JellyBox.audit_on = false
			UiKit.draw_jelly(ci, "bar_fill", fill, true, 40.0)
			UiKit.JellyBox.audit_on = was
	else:
		UiKit.progress_bar(ci, r, ratio, UiKit.GREEN)
	# 글자는 막대 안쪽 면(둥근 끝·테 안) 가운데에 — 글자 윗선~밑줄(ascent×0.78)을 세로 가운데에 맞춘다
	# 2026-12-25 UI/UX 2차: 막대 안 숫자도 글자 단계(화면 36 px)를 따른다 — 막대 높이에 묶어 둔 숫자는 화면 20 px 였다.
	# 막대보다 조금 큰 숫자는 흰 글자 + 진한 테두리라 막대 위에 얹혀 읽힌다.
	var f := UiKit.font_bold()
	var px := UiKit.fs_at(ci, size)
	var base := r.get_center().y + f.get_ascent(px) * 0.39
	var side := r.size.y * 0.45
	UiKit.center_text_outlined(ci, s, base, r.size.x - side * 2.0, size, UiKit.WHITE, r.position.x + side,
			maxi(4, int(px * 0.3)))


## 업그레이드 버튼 얼굴 — 냥이·장비 팝업 공통 (2026-12-15 원더 "업그레이드를 할때도 골드 재화가 필요하도록").
## 윗줄 = 업그레이드 그림 + 글자, 아랫줄 = 코인 + 골드 값. 골드가 모자라면(카드는 다 모았는데 ok 거짓) 값이 빨강,
## 카드가 모자라 꺼진 버튼은 흐리게. cost 0(만렙)이면 글자 한 줄만. 버튼 text 는 비워 두고 이걸로 그린다.
static func draw_upgrade_btn(b: Button, label: String, cost: int, ok: bool) -> void:
	var dy := 5.0 if b.is_pressed() else 0.0
	var on := not b.disabled
	var ink := Color(UiKit.BTN_TEXT, 1.0 if on else 0.4)
	var room := b.size.x - 32.0
	if cost <= 0:
		UiKit.text(b, label, Vector2(b.size.x / 2.0, b.size.y / 2.0 + 11.0 + dy), 30, ink, true, 1, room)
		return
	var d := 40.0 if on else 0.0  # 업그레이드 그림 (꺼진 버튼은 그림 없이)
	var lw := minf(UiKit.text_width(label, 30, true), room - (d + 8.0 if on else 0.0))
	var y1 := b.size.y * 0.42 + dy
	var x := b.size.x / 2.0 - (lw + (d + 8.0 if on else 0.0)) / 2.0
	if on:
		UiKit.art_icon(b, "art_upgrade.png", Vector2(x + d / 2.0, y1 - 11.0), d)
		x += d + 8.0
	UiKit.text(b, label, Vector2(x, y1), 30, ink, true, 0, lw)
	var cs := UiKit.commas(cost)
	var ch := 30.0
	var cw := UiKit.text_width(cs, 26, true)
	var y2 := b.size.y * 0.80 + dy
	var cx := b.size.x / 2.0 - (ch + 6.0 + cw) / 2.0
	UiKit.coin_icon(b, Vector2(cx + ch / 2.0, y2 - 10.0), ch)
	UiKit.text(b, cs, Vector2(cx + ch + 6.0, y2), 26,
			UiKit.RED_DEEP if on and not ok else ink, true)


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
		_say(tr("SHOP_NO_CANS"))  # 2026-12-13: 장비 뽑기는 캔으로만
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
	if pop_open():  # 정보 팝업이 먼저 닫힌다
		close_pop()
		return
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
	if book != null:
		book.refresh()
		return
	var lv := GameState.weapon_level(_view)
	var equipped := lv > 0 and GameState.equipped_weapon() == _view
	_equip_btn.visible = lv > 0
	_equip_btn.text = tr("WPN_UNEQUIP") if equipped else tr("WPN_EQUIP")
	UiKit.btn_primary(_equip_btn, 30)  # 버튼 색 규칙 (12-25 UI/UX 4차 64): 장착 = 초록
	var ready := GameState.can_upgrade_weapon(_view)
	_upg_btn.visible = lv > 0
	# 버튼 줄이 없는(아직 없는) 장비는 카드를 사용 방법 칸 끝까지만 — 아래가 비던 것 (2026-12-25 UI/UX 23번)
	if _pop != null and _pop.has_meta("card"):
		(_pop.get_meta("card") as Control).size.y = POP_H if lv > 0 else POP_H - POP_BTN_H - POP_AIR
	_upg_btn.disabled = not GameState.weapon_cards_ready(_view)  # 골드만 모자라면 눌려서 `골드 부족` 알림
	_upg_btn.text = ""  # 글자·골드 값은 draw_upgrade_btn 이 그린다
	if ready:
		UiKit.btn_yellow(_upg_btn, 32)  # 버튼 색 규칙 (12-25 UI/UX 4차 64): 골드를 쓰는 업그레이드 = 노랑
	else:
		UiKit.btn_normal(_upg_btn, 30)
	_sort_tiles()
	for c: Control in [_detail, _card, _rep, _upg_btn]:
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
	if book == null and pop_open():  # 사용 장면 — 펼쳐 보는 단계의 기록을 튼다 (2026-12-19 원더 "단계별 영상")
		var key := "%s_%d" % [_view, _stage]
		if _clip_id != key:
			_clip_id = key
			_clip_ok = _clip.play(_view, _stage)
			_clip.visible = _clip_ok
			_detail.queue_redraw()


func _draw() -> void:
	if book != null:
		return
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


## 장비 정보 팝업 몸: 큰 그림 | 이름 · 알약 · 효과 → (1~4단계 버튼) → 모은 카드 게이지 → 사용 영상 + 설명 →
## ([장착] [업그레이드] 버튼).
func _draw_detail() -> void:
	var ci := _detail
	var id := _view
	if id == "":
		return
	var lv := GameState.weapon_level(id)
	var reached := lv >= _stage
	var plate := Rect2(0.0, 0.0, POP_PLATE, POP_PLATE)
	var face := _tile(ci, "tile_yellow" if reached else "tile_gray", plate,
			Color("fff3c4") if reached else Color("e9eef4"))
	var art := minf(face.size.x, face.size.y) - 24.0
	_gear_art(ci, id, _stage, Rect2(face.get_center() - Vector2(art, art) / 2.0, Vector2(art, art)), true)
	var ix := plate.end.x + 28.0
	var iw := ci.size.x - ix
	# 이름 · 알약 줄 (종류 · 패키지 · 보는 단계 · 장착 중)
	UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(ix, 62.0), 44, Color("2e1d00"), true, 0, iw)
	var py := 84.0  # 12-25 5차 76: 이름이 팝업 제목(장비 정보)에 붙었다 — 이름·알약 줄을 18 내림
	var kx := ix
	kx += UiKit.pill(ci, tr(str(Weapons.KIND_KEY[id])), Vector2(kx, py), 42.0, 23, UiKit.WHITE, UiKit.CYAN_DEEP) + 8.0
	if GameState.is_package_gear(id):  # 상점 주간 패키지로만 얻는 장비 (docs/systems/package.md)
		kx += UiKit.pill(ci, tr("WPN_PKG_PILL"), Vector2(kx, py), 42.0, 23, UiKit.WHITE, UiKit.ORANGE_DEEP) + 8.0
	kx += UiKit.pill(ci, tr("CHAR_REWARD_STEP").format({"n": _stage}), Vector2(kx, py), 42.0, 23,
			UiKit.WHITE, UiKit.GOLD_DEEP if _stage >= Weapons.LV_MAX else UiKit.PURPLE_DEEP) + 8.0
	var ey := py + 42.0 + 14.0
	if lv > 0 and GameState.equipped_weapon() == id:
		UiKit.pill(ci, tr("WPN_EQUIPPED"), Vector2(ix, ey), 42.0, 23, UiKit.WHITE, UiKit.GREEN_DEEP)
		ey += 42.0 + 14.0
	# 보는 단계의 효과 (남는 줄만큼)
	ci.draw_multiline_string(UiKit.font(), Vector2(ix, ey + 26.0), Weapons.effect_text(id, _stage),
			HORIZONTAL_ALIGNMENT_LEFT, iw, UiKit.fs(26), maxi(1, int((POP_PLATE - ey - 4.0) / UiKit.fs(34))), UiKit.MUTED)
	_draw_prog(ci, Rect2(0.0, _pop_prog_y(), ci.size.x, POP_PROG_H), id)
	_draw_howto(ci, _pop_howto_y())


## 모은 카드 게이지 — 캐릭터 팝업 `모은 냥이` 칸과 같은 모양. 업그레이드를 미뤄 더 모았으면 n 이 필요 수보다 크다.
func _draw_prog(ci: Control, r: Rect2, id: String) -> void:
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, "btn_white", r, false, 30.0)
		r = UiKit.skin_face("btn_white", r, false, 30.0)
	else:
		UiKit.round_rect_outline(ci, r, UiKit.WHITE, 16, 3, UiKit.INK)
	var pad := 18.0
	var w := r.size.x - pad * 2.0
	var lv := GameState.weapon_level(id)
	if lv >= Weapons.LV_MAX:
		UiKit.text(ci, tr("WPN_COPIES_MAX"), r.get_center() + Vector2(0.0, 9.0), 26, UiKit.GOLD_DEEP, true, 1, w)
		return
	var p := GameState.weapon_progress(id)
	var have := int(p[0])
	var need := maxi(int(p[1]), 1)
	var ready := GameState.can_upgrade_weapon(id)
	var cards := GameState.weapon_cards_ready(id)
	var hint := tr("WPN_COPIES_NEXT").format({"left": maxi(0, need - have), "grade": lv + 1})
	if ready:
		hint = tr("CHAR_UPGRADE_READY")
	elif cards:
		hint = tr("UPG_NEED_GOLD").format({"g": UiKit.commas(GameState.weapon_upgrade_gold(id) - GameState.gold)})
	elif lv <= 0:
		hint = tr("WPN_PKG_LOCKED" if GameState.is_package_gear(id) else "WPN_LOCKED")
	var by := r.position.y + 6.0 + 22.0
	var lw := UiKit.text(ci, tr("WPN_COPIES_LABEL"), Vector2(r.position.x + pad, by), 26, UiKit.INK, true, 0, w * 0.4)
	var cw := UiKit.text(ci, "%d / %d" % [have, need], Vector2(r.position.x + pad + lw + 12.0, by), 26,
			UiKit.GREEN_DEEP if cards else UiKit.INK, true)
	UiKit.text(ci, hint, Vector2(r.end.x - pad, by), 21,
			UiKit.GREEN_DEEP if ready else (UiKit.RED_DEEP if cards else UiKit.MUTED), cards, 2, w - lw - cw - 30.0)
	var bh := minf(22.0, r.end.y - by - 12.0)
	var bar := Rect2(r.position.x + pad, r.end.y - 6.0 - bh, w, bh)
	if UiKit.jelly_on():
		UiKit.draw_jelly_bar(ci, bar, minf(1.0, float(have) / need))
	else:
		UiKit.progress_bar(ci, bar, minf(1.0, float(have) / need), UiKit.PURPLE)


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
			Color("2e1d00") if done else Color("4f4f4f"), true, 1, f.size.x - 16.0)
	if not done:
		UiKit.lock_icon(ci, Vector2(f.end.x - 20.0, f.position.y + 20.0), 18.0)
	if on:
		UiKit.select_rim_end(ci)


## 사용 방법 (팝업 안): 실제 판 장면(GearClip 이 이 칸 위에 그린다) + 제목 · 짧은 설명.
func _draw_howto(ci: Control, y: float) -> void:
	var cr := _clip_rect()
	UiKit.round_rect(ci, cr.grow(4.0), UiKit.INK, 20)
	UiKit.round_rect(ci, cr, UiKit.NAVY, 16)
	if not _clip_ok:  # 기록이 없는 장비: 그 단계 그림
		var a := cr.size.y * 0.6
		_gear_art(ci, _view, _stage, Rect2(cr.get_center() - Vector2(a, a) / 2.0, Vector2(a, a)), true)
	var tx := POP_PLATE + 28.0
	var tw := ci.size.x - tx
	UiKit.text(ci, tr("WPN_HOWTO_TITLE"), Vector2(tx, y + 32.0), 30, Color("2e1d00"), true, 0, tw)
	ci.draw_multiline_string(UiKit.font(), Vector2(tx, y + 32.0 + 40.0), tr(str(Weapons.HOWTO_KEY[_view])),
			HORIZONTAL_ALIGNMENT_LEFT, tw, UiKit.fs(24), int((POP_CLIP_H - 50.0) / UiKit.fs(30)), UiKit.TEXT)


## 위 `장착 장비` 줄: 노란 타일 · 장비 그림 · `장착 장비` · 이름 + 단계 별 · 모은 카드 막대. 업그레이드할 수 있으면
## 오른쪽 끝에 업그레이드 그림. 맨손이면 회색 줄 + 안내.
func _draw_rep(ci: Button) -> void:
	var id := GameState.equipped_weapon()
	var r := Rect2(Vector2(0.0, 4.0 if ci.is_pressed() and id != "" else 0.0), ci.size)
	var tile := "tile_yellow" if id != "" else ("tile_blue" if _no_gear() else "tile_gray")
	var f := r.grow(-14.0)
	if UiKit.jelly_on():
		UiKit.draw_jelly(ci, tile, r, false, 34.0)
		if UiKit.rimmed():
			f = UiKit.skin_face(tile, r, false, 34.0).grow(-6.0)
	else:
		UiKit.round_rect_outline(ci, r, Color("fff8d6") if id != "" else Color("eceff3"), 24, 5,
				Color("ffb800") if id != "" else Color("c4ccd6"))
	if id == "" and _no_gear():
		_draw_rep_empty(ci, f)
		return
	if id == "":
		UiKit.text(ci, tr("WPN_REP_NONE"), Vector2(f.get_center().x, f.get_center().y - 6.0), 32, UiKit.BROWN, true, 1,
				f.size.x - 20.0)
		UiKit.text(ci, tr("WPN_REP_HINT"), Vector2(f.get_center().x, f.get_center().y + 36.0), 24, UiKit.MUTED, false, 1,
				f.size.x - 20.0)
		return
	var lv := GameState.weapon_level(id)
	var cs := f.size.y
	_gear_art(ci, id, lv, Rect2(f.position.x + 6.0, f.position.y, cs, cs).grow(-8.0), true)
	var x := f.position.x + cs + 26.0
	var ready := GameState.can_upgrade_weapon(id)
	# 캐릭터 대표 칸(title_mobile._draw_char_rep)과 같은 틀: 오른쪽 200 폭 [업그레이드] 모양 버튼 — 누르면 정보 팝업 (12-25 UI/UX 3차)
	var btn_w := 200.0
	var right := f.end.x - btn_w - 16.0
	var tw := right - x
	var y := f.position.y + 28.0
	UiKit.text(ci, tr("WPN_REP"), Vector2(x, y), 24, Color("6b5208"), true, 0, tw)
	y += 52.0
	var sr := 13.0
	var stars_w := Weapons.LV_MAX * (sr * 2.0 + 8.0)
	var nw := UiKit.text(ci, tr(str(Weapons.NAME_KEY[id])), Vector2(x, y), 42, UiKit.BROWN, true, 0, tw - stars_w - 16.0)
	for i in Weapons.LV_MAX:
		_star(ci, Vector2(x + nw + 16.0 + sr + i * (sr * 2.0 + 8.0), y - 15.0), sr, i < lv)
	var maxed := lv >= Weapons.LV_MAX
	var p := GameState.weapon_progress(id)
	var prog := tr("WPN_COPIES_MAX") if maxed else "%d / %d" % [int(p[0]), int(p[1])]
	var pw := UiKit.text_width(prog, 24, true)
	var bar := Rect2(x, f.end.y - 24.0, maxf(40.0, tw - pw - 14.0), 22.0)
	UiKit.progress_bar(ci, bar, 1.0 if maxed else minf(1.0, float(p[0]) / maxf(1.0, float(p[1]))), UiKit.GREEN)
	UiKit.text(ci, prog, Vector2(bar.end.x + 12.0, bar.end.y - 2.0), 24, UiKit.GREEN_DEEP if ready else UiKit.TEXT, true)
	var br := Rect2(f.end.x - btn_w - 4.0, f.get_center().y - 36.0, btn_w, 64.0)
	var face := UiKit.GREEN if ready else (Color("c9ced6") if maxed else UiKit.YELLOW)
	var deep := UiKit.GREEN_DEEP if ready else (Color("9aa1ab") if maxed else UiKit.YELLOW_DEEP)
	UiKit.round_rect(ci, Rect2(br.position + Vector2(0.0, 7.0), br.size), deep, 18)
	UiKit.round_rect_outline(ci, br, face, 18, 3, UiKit.INK)
	UiKit.text(ci, tr("CHAR_UPGRADE_MAX") if maxed else tr("CHAR_UPGRADE"), Vector2(br.get_center().x,
			br.get_center().y + 10.0), 26, UiKit.INK, true, 1, btn_w - 20.0)


## 장비를 하나도 안 가졌나 — 대표 칸이 빈 화면 안내로 바뀐다.
func _no_gear() -> bool:
	for id: String in Weapons.IDS:
		if int(GameState.weapon_copies.get(id, 0)) > 0:
			return false
	return true


## 빈 화면 안내 (2026-12-13 개선안): 왼쪽 빈 보물 상자 그림 · `아직 장비가 없어요` · 한 줄 안내 · 초록 [장비 뽑기 가기] 모양.
func _draw_rep_empty(ci: Control, f: Rect2) -> void:
	# 시안(2026-12-13 2차): 가운데 큰 빈 상자 그림 → 제목 → 안내 → 초록 `장비 뽑기 가기`
	var cx := f.get_center().x
	var d := f.size.y * 0.5
	UiKit.draw_tex(ci, "art_empty_chest.png", Rect2(cx - d * 0.6, f.position.y - 4.0, d * 1.2, d))
	var y := f.position.y + d + 34.0
	UiKit.text(ci, tr("WPN_EMPTY_TITLE"), Vector2(cx, y), 32, UiKit.BROWN, true, 1, f.size.x - 20.0)
	UiKit.text(ci, tr("WPN_EMPTY_HINT"), Vector2(cx, y + 38.0), 22, UiKit.MUTED, false, 1, f.size.x - 20.0)
	var b := Rect2(cx - 180.0, y + 60.0, 360.0, f.end.y - y - 64.0)
	UiKit.round_rect(ci, Rect2(b.position + Vector2(0.0, 7.0), b.size), UiKit.GREEN_DEEP, 20)
	UiKit.round_rect_outline(ci, b, UiKit.GREEN, 20, 4, UiKit.INK)
	UiKit.text(ci, tr("WPN_EMPTY_GO"), Vector2(cx, b.get_center().y + 10.0), 28, UiKit.WHITE, true, 1, b.size.x - 20.0)


## 구역 머리줄 — `보유 장비` + 파란 알약 `n / m`, `아직 못 얻은 장비` + 회색 알약 `k` (캐릭터 화면과 같다).
func _draw_sec_head(ci: Control, locked: bool) -> void:
	var owned := 0
	for id in Weapons.IDS:
		owned += 1 if GameState.weapon_level(id) > 0 else 0
	var total := Weapons.IDS.size()
	var y := ci.size.y - 24.0
	var title := tr("WPN_SEC_LOCKED") if locked else tr("WPN_SEC_OWNED")
	var w := UiKit.text(ci, title, Vector2(PAD * 0.5 + 4.0, y), 32, Color("4f5763") if locked else UiKit.BROWN, true)
	var pill := str(total - owned) if locked else "%d / %d" % [owned, total]
	UiKit.pill(ci, pill, Vector2(PAD * 0.5 + w + 18.0, y - 31.0), 40.0, 23, UiKit.WHITE,
			Color("9aa3ad") if locked else Color("2f86bd"), true, 16.0)
	if locked:  # 구역 사이 가는 선
		ci.draw_line(Vector2(PAD * 0.5 + 4.0, 10.0), Vector2(ci.size.x - PAD * 0.5 - 4.0, 10.0), Color(UiKit.INK, 0.12), 2.0)


## 장비 한 칸 — 캐릭터 칸과 같은 짜임: 그림 · 이름 · 별 4 · 게이지. 업그레이드를 기다리면 게이지가 차고
## 왼쪽 끝에 업그레이드 그림.
func _draw_tile(ci: Control, id: String) -> void:
	var lv := GameState.weapon_level(id)
	var have := lv > 0
	var viewing := id == _view and pop_open()
	var equipped := have and GameState.equipped_weapon() == id
	var r := Rect2(Vector2.ZERO, ci.size)
	if viewing:
		UiKit.select_rim_begin(ci, r.size, 30.0)
	var f := _tile(ci, "tile_yellow" if equipped else ("tile_peach" if have else "tile_gray"), r.grow(-2.0),
			Color("fff3c4") if have else Color("eceff3"))
	# 아래에서 위로 쌓는다 (ui_spacing.md 3절 규칙 4): 게이지 → 별 → 이름 → 남는 자리에 그림
	var bh := bar_h(ci, 15, 26.0)  # 막대 키 = 숫자 키 (2026-12-25 2차 — 36 px 숫자가 막대·칸 테를 넘었다)
	var gy := f.end.y - 10.0 - bh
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
			UiKit.TEXT if have else Color("474d5e"), true, 1, f.size.x - 16.0)  # 잠긴 이름 565d70 — 회색 칸 위 대비 4.5:1 (2026-12-25 2차, 예전 8c93a8)
	var sr := 10.0
	var step := sr * 2.0 + 5.0
	var sx := f.get_center().x - step * (Weapons.LV_MAX - 1) / 2.0
	for i in Weapons.LV_MAX:
		_star(ci, Vector2(sx + i * step, star_y), sr, i < lv)
	var maxed := lv >= Weapons.LV_MAX
	var ready := GameState.can_upgrade_weapon(id)
	var p := GameState.weapon_progress(id)
	var prog := "MAX" if maxed else "%d/%d" % [int(p[0]), maxi(1, int(p[1]))]
	if not have:
		prog = "0/1"
	var gx := f.position.x + 12.0
	if ready:  # 업그레이드 기다림 — 게이지 왼쪽 끝에 업그레이드 그림
		UiKit.art_icon(ci, "art_upgrade.png", Vector2(gx + 13.0, gy + 13.0), 32.0)
		gx += 30.0
	var gauge := Rect2(gx, gy, f.end.x - 12.0 - gx, bh)
	var ratio := 1.0 if maxed or ready else minf(1.0, float(p[0]) / maxf(float(p[1]), 1.0))
	draw_count_bar(ci, gauge, ratio if have else 0.0, prog, 15)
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
