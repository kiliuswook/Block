extends Control
## 모바일 전용 업적 화면 (class_name 없음 — preload/new 로 쓴다). 명세: docs/systems/achievements.md
##
## 스팀 빌드에는 이 화면이 없다 — 오버레이(Shift+Tab)가 목록·진행률을 다 보여 주기 때문이다.
## 모바일에는 그런 게 없어서 플레이 탭의 업적 알약으로 여기에 들어온다.
##
## 한 줄 = 연계 업적 한 줄기. 지금 단계(다음에 보상을 받을 단계)의 목표·진행·보상을 보여 주고,
## 목표를 채웠으면 `받기` 버튼이 뜬다. 받으면 다음 단계로 넘어간다.
## 판정·보상 지급은 전부 `Achv`가 한다 — 여기는 읽어서 그리고 `Achv.claim()`을 부를 뿐이다.
##
## 표시 문자열: ACHV_<줄기>_NAME / ACHV_<줄기>_DESC ({n} = 목표) (/i18n 규칙).

const UiKit := preload("res://core/scripts/ui_kit.gd")
const UserHud := preload("res://core/scripts/user_hud.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const GachaShow := preload("res://core/scripts/gacha_show.gd")
const ProfilePopup := preload("res://mobile/ui/profile_popup.gd")
const SHELF_COLS := 5
const SHELF_GAP := 12.0
const SHELF_HEAD := 74.0

## 좌상단 유저 HUD 아래에서 헤더가 시작한다 (타이틀의 다른 전체 화면 페이지와 같은 규칙).
const HEAD_DROP := 118.0
const MARGIN := 28.0
const ROW_H := 196.0
const ROW_GAP := 26.0  # 2026-12-05 14 → 26: 줄 카드 입술과 다음 카드 귀가 맞닿아 보였다
const BADGE := 92.0
const SIDE := 216.0  # 오른쪽 보상 칸 폭
const CLAIM_BG := Color("fff3bf")  # 받을 보상이 있는 줄
const CLAIM_TINT := Color(1.0, 0.80, 0.62)  # 그림 스킨: 받을 보상이 있는 줄의 판 (노란 테 → 주황, 크림 → 살구)
const DONE_TINT := Color(0.80, 0.80, 0.84)  # 그림 스킨: 모든 단계를 끝낸 줄기의 판 (회색)
## 그림 스킨 판: 모서리 30 px (= 판 그림 배율 30/61). 판 그림(338×360)의 크림 안쪽은 테 왼·오 42 · 위 69(귀 포함) · 아래 50 px
## → 화면에서 21 · 34 · 25 px. 내용 줄(ROW_H)을 그 안쪽에 앉히는 바깥 여백(position = 왼·위, size = 오·아래).
const SKIN_CORNER := 30.0
const SKIN_PAD := Rect2(22.0, 35.0, 22.0, 26.0)

## 보상 획득 연출 — 받기 버튼에서 보상이 튀어나와 화면 가운데에 모이고, 빛살·종이 조각이 터진다.
const FX_FLY := 0.38  # 버튼 → 가운데
const FX_STAGGER := 0.07  # 보상 사이 간격
const FX_HOLD := 1.7  # 다 모인 뒤 머무는 시간
const FX_OUT := 0.28  # 사라지기
const FX_SKIP_AFTER := 0.45  # 이 뒤부터 화면을 누르면 바로 닫힌다
const FX_COLS := 4
const FX_CELL := Vector2(210.0, 236.0)
const FX_ICON := 136.0
const FX_PAD := 44.0  # 보상 카드 크림 면 안쪽 여백 (상하좌우 같게)
const FX_LINE_SIZE := 38  # 안내 줄 글자 크기
const FX_LINE_GAP := 170.0  # 마지막 줄 냥이 가운데 → 안내 줄 바닥선
const FX_CORNER := 60.0

signal closed
## 업적 보상 캔이 위 바 재화로 날아가는 연출 (2026-12-25 UI/UX 3차 — 우편·출석과 같은 함수, title_mobile._celebrate)
signal reward_hold(cans: int)  # 받은 그 프레임 — 알약 숫자를 이전 값으로 붙든다
signal reward_fly(from: Vector2, cans: int)  # 가운데 보상 카드가 걷힌 순간 — 캔 자리(화면 좌표)에서 날린다

var _list: Container  # 세로 화면 = 한 줄씩(VBox), PC 가로 = 두 열(Grid)
var _count: Label
var _all: Button  # 모두 받기
var _fx: Control  # 보상 획득 연출 층
var _fx_items: Array[Dictionary] = []  # [{"cat": id 또는 "", "n": 수}]
var _fx_line := ""
var _fx_from := Vector2.ZERO
var _fx_t := -1.0  # < 0 = 꺼짐
var _fx_end := 0.0  # 사라지기 시작하는 때
var _row_w := 0.0
var _vw := 0.0
var _vh := 0.0
var _tinfo: Control  # 업적 트로피 상세 창 (진열장 칸을 눌렀을 때)
var _back: Button  # 세로: 왼쪽 위 [← 업적]


func fx_playing() -> bool:
	return _fx != null and _fx.visible


## 세로 머리 줄을 설정 화면과 같은 규칙으로 (2026-12-25 UI/UX 2차 라): 왼쪽 위 [← 업적](뒤로 그림 + 화면 이름),
## 오른쪽 위 행동 버튼 [모두 받기], 그 사이 한 줄 진행 글자. 가운데 큰 제목은 없앤다.
func _portrait_head(head: Label, back: Button, drop: float) -> void:
	head.visible = false
	_back = back
	back.text = tr("ACHV_TITLE")
	var need := 66.0 + UiKit.text_width(back.text, 30, true) + 40.0
	back.size = Vector2(clampf(ceilf(need), 250.0, floorf((_vw - 52.0 * 2.0 - 24.0) / 2.0)), 84.0)
	back.position = Vector2(52.0, 60.0 + drop)
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.pad_label(back, 22.0 + 52.0 - 8.0)  # 그림 자리 (settings_panel 과 같은 값)
	var ic := Control.new()
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func() -> void:
		var d := 52.0
		var dy := 4.0 if back.is_pressed() else 0.0
		UiKit.draw_tex(ic, "art_back.png", Rect2(Vector2(22.0, (back.size.y - d) / 2.0 - 4.0 + dy), Vector2(d, d))))
	back.add_child(ic)
	_all.size = Vector2(maxf(250.0, ceilf(UiKit.text_width(_all.text, 30, true) + 56.0)), 84.0)
	_all.size.x = minf(_all.size.x, floorf((_vw - 52.0 * 2.0 - 24.0) / 2.0))
	_all.position = Vector2(_vw - 52.0 - _all.size.x, 60.0 + drop)
	_count.position.y = 60.0 + drop + (84.0 - 36.0) / 2.0 - 4.0
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_count.add_theme_color_override("font_color", UiKit.DESC_INK)
var _tinfo_id := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := ScreenFit.ui_size(self)
	var safe := ScreenFit.safe(self)
	var drop := HEAD_DROP + safe.x
	_vw = vp.x
	_vh = vp.y
	size = vp
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var head := Label.new()
	head.text = tr("ACHV_TITLE")
	head.position = Vector2(0.0, 48.0 + drop)
	head.position.x = 303.0  # 오른쪽 뒤로가기와 같은 폭을 왼쪽에도 비운다
	head.size = Vector2(_vw - 606.0, 62.0)
	head.clip_text = true
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", UiKit.fs(46))
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	var back := Button.new()
	# 다른 전체 화면 페이지와 같은 자리·크기 (title.gd의 BACK_BTN_V · PAGE_MARGIN).
	back.text = tr("SET_BACK_FULL")
	UiKit.grow_hit(back, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(_vw - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(back)
	_count = Label.new()
	_count.position = Vector2(MARGIN, 114.0 + drop)
	_count.size = Vector2(_vw - MARGIN * 2.0, 36.0)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_size_override("font_size", UiKit.fs(24))
	_count.add_theme_color_override("font_color", UiKit.GOLD_DEEP)
	if _vh > _vw:  # 세로: 양옆 버튼(모두 받기·뒤로) 사이에만 — 긴 번역이 버튼 밑으로 들어가지 않게 (2026-12-18)
		_count.position.x = 303.0
		_count.size.x = _vw - 606.0
		_count.clip_text = true
	add_child(_count)
	var top := 192.0 + drop  # 글자 배율 1.2 뒤 소제목이 첫 카드 테에 닿지 않게 (2026-12-11)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(MARGIN, top)
	scroll.size = Vector2(_vw - MARGIN * 2.0, _vh - top - MARGIN - safe.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_row_w = scroll.size.x - 20.0
	if _vw > _vh:  # PC 가로(docs/systems/play_pc.md 10절): 화면 폭 한 줄은 너무 길다 — 두 열
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", int(ROW_GAP))
		grid.add_theme_constant_override("v_separation", int(ROW_GAP))
		_list = grid
		_row_w = (_row_w - ROW_GAP) / 2.0
	else:
		_list = VBoxContainer.new()
		_list.add_theme_constant_override("separation", int(ROW_GAP))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_all = Button.new()
	_all.text = tr("ACHV_CLAIM_ALL")
	UiKit.grow_hit(_all, 120.0, 14.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	_all.clip_text = true
	_all.size = Vector2(241.0, 84.0)
	_all.position = Vector2(52.0, 60.0 + drop)
	_all.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(_all, 30)  # 모두 받기 = 초록# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	_all.pressed.connect(func() -> void:
		Sfx.play("click")
		var from := _all.position + _all.size / 2.0
		var got := Achv.claim_all()
		if not got.is_empty():
			_play_fx(got, from))
	add_child(_all)
	if _vh > _vw:
		_portrait_head(head, back, drop)
	_build_trophy_info()
	_fx = Control.new()
	_fx.visible = false
	_fx.size = Vector2(_vw, _vh)
	_fx.mouse_filter = Control.MOUSE_FILTER_STOP  # 연출 중에는 아래 버튼이 눌리지 않는다
	_fx.set_meta("ui_dim", true)  # 연출 뒤는 딤(_draw_fx 의 draw_rect) — 간격 감사·측정이 뒤 화면을 보지 않게 (2026-12-25)
	_fx.draw.connect(_draw_fx)
	_fx.gui_input.connect(func(ev: InputEvent) -> void:
		var down: bool = (ev is InputEventMouseButton and ev.pressed) \
				or (ev is InputEventScreenTouch and ev.pressed)
		if down:
			skip_fx())
	add_child(_fx)
	Achv.changed.connect(func() -> void:
		if visible:
			refresh())


func _draw() -> void:
	UiKit.paint_backdrop(self, Vector2(_vw, _vh), 23)


## 줄 하나 = 뱃지 + 이름·단계 + 설명 + 진행 바 + 보상(받기 버튼).
func _make_row(c: Dictionary, w: float) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(w, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.draw.connect(func() -> void: _draw_row(row, c))
	if Achv.claimable(c):
		var b := Button.new()
		b.text = tr("ACHV_CLAIM")
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # 버튼 위에서 끌어도 목록이 넘어간다
		b.size = Vector2(SIDE - 32.0, 70.0)
		UiKit.grow_hit(b, 120.0, 20.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
		b.position = Vector2(w - SIDE + 8.0, ROW_H - 70.0 - 20.0)
		UiKit.btn_primary(b, 30)  # 받기 = 초록# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
		b.pressed.connect(func() -> void:
			var from := b.global_position - global_position + b.size / 2.0
			var got := Achv.claim(c)
			if got.is_empty():
				return
			_play_fx([got], from))
		row.add_child(b)
	if not UiKit.jelly_on():
		return row
	# 그림 스킨: 판 그림의 노란 테 안(크림)에만 내용이 앉게, 판을 줄 바깥에 한 겹 더 두른다.
	var outer := Control.new()
	outer.custom_minimum_size = Vector2(w, ROW_H + SKIN_PAD.position.y + SKIN_PAD.size.y)
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.draw.connect(func() -> void:
		_draw_skin_card(outer, Rect2(Vector2.ZERO, outer.size), Achv.claimable(c), Achv.chain_done(c)))
	row.custom_minimum_size = Vector2(w - SKIN_PAD.position.x - SKIN_PAD.size.x, ROW_H)
	row.size = row.custom_minimum_size
	row.position = SKIN_PAD.position
	if Achv.claimable(c):
		var b: Button = row.get_child(0)
		b.position.x = row.size.x - SIDE + 8.0
	outer.add_child(row)
	return outer


func _draw_row(ci: Control, c: Dictionary) -> void:
	var w := ci.size.x
	var n := Achv.tier_count(c)
	var done := Achv.chain_done(c)
	var i := mini(Achv.next_tier(c), n - 1)  # 보여 줄 단계 — 다 받았으면 마지막 단계
	var can_claim := Achv.claimable(c)
	var goal := int(c.goals[i])
	var card := Rect2(Vector2.ZERO, ci.size)
	if not UiKit.jelly_on():  # 그림 스킨은 판을 바깥 줄(_make_row 의 outer)이 그린다
		UiKit.round_rect(ci, Rect2(card.position + Vector2(0.0, 6.0), card.size),
				UiKit.YELLOW_DEEP if can_claim else UiKit.BLUE_DEEP, 26)
		UiKit.round_rect_outline(ci, card, CLAIM_BG if can_claim else UiKit.WHITE, 26, 4)
	# 뱃지 — 다 끝낸 줄기는 금색 별, 아니면 지금 단계 숫자.
	var bc := Vector2(24.0 + BADGE / 2.0, ROW_H / 2.0)
	ci.draw_circle(bc, BADGE / 2.0, UiKit.INK)
	ci.draw_circle(bc, BADGE / 2.0 - 5.0,
			UiKit.YELLOW if (done or can_claim) else UiKit.CARD_SKY)
	if done:
		UiKit.draw_tex(ci, "star_big.png", Rect2(bc - Vector2(31.0, 32.0), Vector2(62.0, 59.0)))
	else:
		UiKit.text(ci, str(i + 1), bc + Vector2(0.0, 18.0), 50, UiKit.TEXT, true, 1)
	var x := 24.0 + BADGE + 22.0
	var tw := w - x - SIDE - 12.0
	var name_s := tr("ACHV_%s_NAME" % c.id)
	var step := "" if n <= 1 else tr("ACHV_TIER").format({"i": i + 1, "m": n})
	# 이름 뒤 알약(단계 · 완료)까지 이름 칸 안에 넣는다 — 긴 번역(Stufe 1/6 · Fertig)이 보상 그림을 덮었다
	# (2026-12-17 언어 전수 점검). 알약이 길면 알약 글자를 24 → 20 으로 줄이고, 이름은 남는 폭에 맞춘다.
	var show_done := can_claim and UiKit.jelly_on()
	var pfs := 24
	var pills_w := func(fs: int) -> float:
		var pw := 0.0 if step == "" else UiKit.text_width(step, fs, true) + 28.0 + 12.0
		if show_done:
			pw += UiKit.text_width(tr("ACHV_COMPLETE"), fs, true) + 28.0 + 12.0
		return pw
	if minf(UiKit.text_width(name_s, 36, true), 160.0) + float(pills_w.call(pfs)) > tw:
		pfs = 20
	var step_w := 0.0 if step == "" else UiKit.text_width(step, pfs, true) + 28.0 + 12.0
	var name_w := UiKit.text(ci, name_s, Vector2(x, 54.0), 36, UiKit.TEXT, true, 0,
			maxf(tw - float(pills_w.call(pfs)), 80.0))
	if step != "":
		UiKit.pill(ci, step, Vector2(x + name_w + 12.0, 24.0), 40.0, pfs, UiKit.WHITE,
				UiKit.GRAY_DEEP if not done else UiKit.GOLD_DEEP)
	if show_done:  # 달성 표시 — 단계 알약 옆 초록 '완료'
		var px := x + name_w + 12.0 + (step_w if step != "" else 0.0)
		UiKit.pill(ci, tr("ACHV_COMPLETE"), Vector2(px, 24.0), 40.0, pfs, UiKit.WHITE, UiKit.GREEN_DEEP)
	UiKit.text(ci, tr("ACHV_%s_DESC" % c.id).format({"n": UiKit.commas(goal)}),
			Vector2(x, 98.0), 27, UiKit.MUTED, false, 0, tw)
	# 진행 — 숫자를 오른쪽 끝에 먼저 앉히고 바는 그 앞까지만.
	var cur := goal if (done or can_claim) else mini(Achv.value(str(c.id)), goal)
	var num := "%s / %s" % [UiKit.commas(cur), UiKit.commas(goal)]
	var nw := UiKit.text_width(num, 26, true)
	var bar := Rect2(x, ROW_H - 58.0, maxf(60.0, tw - nw - 16.0), 22.0)
	var frac := clampf(float(cur) / float(maxi(goal, 1)), 0.0, 1.0)
	UiKit.progress_bar(ci, bar, frac if frac > 0.03 else 0.0,
			UiKit.YELLOW_DEEP if (done or can_claim) else UiKit.GREEN)
	UiKit.text(ci, num, Vector2(x + tw, bar.position.y + 20.0), 26, UiKit.TEXT, true, 2)
	# 보상 칸
	var sx := w - SIDE + 8.0
	var sw := SIDE - 32.0
	var mid := sx + sw / 2.0
	if done:
		UiKit.check_badge(ci, Vector2(mid, 74.0), 26.0)
		UiKit.text(ci, tr("ACHV_COMPLETE"), Vector2(mid, 142.0), 28, UiKit.MUTED, true, 1, sw)
		return
	_draw_reward(ci, c.rewards[i], Vector2(mid, 62.0 if can_claim else ROW_H / 2.0), sw)


## 그림 스킨 업적 카드. 달성(받기 대기) = 판을 주황으로 물들임 + 이름 옆 초록 '완료' 알약, 다 끝낸 줄기 = 판을 회색으로 눌러 뒤로 물린다.
func _draw_skin_card(ci: Control, card: Rect2, can_claim: bool, done: bool) -> void:
	# 판 그림 뒤에 사각형을 깔면 위 귀 사이(투명)로 비쳐 띠가 생긴다 — 판 자체를 물들인다.
	var mod := Color.WHITE
	if can_claim:
		mod = CLAIM_TINT
	elif done:
		mod = DONE_TINT
	UiKit.draw_jelly(ci, "glass_panel", card, false, SKIN_CORNER, 0.0, mod)


## 보상 한 덩이 — 캔 아이콘 또는 냥이 얼굴 + ×n. at = 가운데.
func _draw_reward(ci: Control, reward: Dictionary, at: Vector2, width: float) -> void:
	var count := "×%d" % int(reward.get("n", reward.get("cans", reward.get("energy", 0))))
	var cw := UiKit.text_width(count, 36, true)
	var icon := 68.0
	var left := at.x - (icon + 8.0 + cw) / 2.0
	if reward.has("cat"):
		var char_id := str(GameState.get_cat(str(reward.cat)).get("char", ""))
		var t := CatSprite.face_texture(char_id)
		var r := Rect2(left, at.y - icon / 2.0, icon, icon)
		UiKit.round_rect(ci, r.grow(4.0), UiKit.INK, 14)
		UiKit.round_rect(ci, r, UiKit.CARD_SKY, 11)
		if t != null:
			ci.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id))
	elif reward.has("energy"):  # 행동력 (2026-12-14)
		UiKit.draw_tex(ci, "art_energy.png", Rect2(left, at.y - icon / 2.0, icon, icon))
	else:
		UiKit.can_icon(ci, Vector2(left + icon / 2.0, at.y), icon * 0.86)
	UiKit.text(ci, count, Vector2(left + icon + 8.0, at.y + 13.0), 36, UiKit.TEXT, true, 0,
			maxf(width - icon - 8.0, 40.0))


## 받은 보상 한 줄 ("캔 2개를 받았어요!").
func _reward_line(got: Dictionary) -> String:
	if got.has("cat"):
		return tr("ACHV_GOT_CAT").format({"name": tr(str(GameState.get_cat(str(got.cat)).name)),
				"n": int(got.n)})
	if got.has("energy"):
		return tr("ACHV_GOT_ENERGY").format({"n": int(got.energy)})
	return tr("ACHV_GOT_CANS").format({"n": int(got.get("cans", 0))})


## 받은 보상을 냥이별·캔으로 묶는다 (모두 받기는 여러 단계가 한꺼번에 온다).
func _fx_bundle(got: Array) -> Array[Dictionary]:
	var cans := 0
	var energy := 0
	var cats := {}
	for g: Dictionary in got:
		cans += int(g.get("cans", 0))
		energy += int(g.get("energy", 0))
		if g.has("cat"):
			cats[str(g.cat)] = int(cats.get(str(g.cat), 0)) + int(g.n)
	var out: Array[Dictionary] = []
	for id: String in cats:
		out.append({"cat": id, "n": int(cats[id])})
	if cans > 0:
		out.append({"cat": "", "n": cans})
	if energy > 0:
		out.append({"cat": "", "n": energy, "energy": true})
	return out


## 보상 획득 연출을 튼다. from = 누른 버튼의 가운데 (이 화면 좌표).
var _fx_cans := 0  # 이번 연출의 캔 — 끝나면 위 바로 날린다


func _play_fx(got: Array, from: Vector2) -> void:
	_fx_items = _fx_bundle(got)
	if _fx_items.is_empty():
		return
	_fx_cans = 0
	for it: Dictionary in _fx_items:
		if str(it.cat) == "" and not it.get("energy", false):
			_fx_cans += int(it.n)
	if _fx_cans > 0:
		reward_hold.emit(_fx_cans)
	_fx_line = _reward_line(got[0]) if got.size() == 1 else tr("ACHV_GOT_ALL")
	_fx_from = from
	_fx_t = 0.0
	_fx_end = FX_FLY + FX_STAGGER * (_fx_items.size() - 1) + FX_HOLD
	_fx.visible = true
	move_child(_fx, -1)
	_fx.queue_redraw()
	Sfx.play("milestone" if _fx_items.size() > 1 or _fx_items[0].cat != "" else "gold")
	GameState.haptic(0.5, 0.12)


## 화면을 눌렀다 — 보상이 다 모인 뒤라면 바로 닫는다.
func skip_fx() -> void:
	if _fx_t >= FX_SKIP_AFTER and _fx_t < _fx_end:
		_fx_t = _fx_end


func fx_on() -> bool:
	return _fx_t >= 0.0


func _process(delta: float) -> void:
	if _fx_t < 0.0:
		return
	_fx_t += delta
	if _fx_t >= _fx_end + FX_OUT or not visible:
		_fx_t = -1.0
		_fx.visible = false
		if _fx_cans > 0:
			var spot := _fx_spot(_fx_items.size() - 1)
			for i in _fx_items.size():
				if str(_fx_items[i].cat) == "" and not _fx_items[i].get("energy", false):
					spot = _fx_spot(i)
			reward_fly.emit(get_global_transform_with_canvas() * spot, _fx_cans)
			_fx_cans = 0
		return
	_fx.queue_redraw()


## 보상 i 가 앉는 자리 — 한 줄에 FX_COLS 개, 화면 가운데에 모은다.
func _fx_spot(i: int) -> Vector2:
	var n := _fx_items.size()
	var rows := ceili(float(n) / FX_COLS)
	var row := i / FX_COLS
	var in_row := mini(FX_COLS, n - row * FX_COLS)
	var col := i % FX_COLS
	return Vector2(_vw / 2.0 + (col - (in_row - 1) / 2.0) * _fx_cell_x(),
			_vh * 0.44 + (row - (rows - 1) / 2.0) * FX_CELL.y)


func _draw_fx() -> void:
	if _fx_t < 0.0:
		return
	var out := clampf((_fx_t - _fx_end) / FX_OUT, 0.0, 1.0)
	var a := 1.0 - out
	var n := _fx_items.size()
	var rows := ceili(float(n) / FX_COLS)
	var mid := Vector2(_vw / 2.0, _vh * 0.44)
	var gather := FX_FLY + FX_STAGGER * (n - 1)  # 다 모이는 때
	_fx.draw_rect(Rect2(Vector2.ZERO, _fx.size),
			Color(0.09, 0.13, 0.18, 0.8 * a * clampf(_fx_t / 0.18, 0.0, 1.0)))
	var glow := clampf((_fx_t - FX_FLY * 0.6) / 0.3, 0.0, 1.0) * a
	if glow > 0.0:
		var reach := 300.0 + 60.0 * rows
		GachaShow.rays(_fx, mid, reach, _fx_t * 0.7, 14, Color(1.0, 0.82, 0.25, 0.55 * glow))
		GachaShow.rays(_fx, mid, reach * 0.72, -_fx_t * 1.1, 10, Color(1.0, 0.95, 0.6, 0.45 * glow))
	GachaShow.ring(_fx, mid, (_fx_t - FX_FLY) / 0.45, 260.0)
	# 보상이 앉는 흰 카드 — 줄 수만큼 길어지고, 툭 튀어나오며 뜬다.
	var cu := clampf(_fx_t / 0.26, 0.0, 1.0)
	var cs := lerpf(0.7, 1.0, GachaShow._back(cu)) * (1.0 - 0.12 * out)
	var lay := _fx_layout(n, rows)
	var card: Rect2 = lay.card
	var line_w: float = lay.line_w
	if UiKit.jelly_on():  # 그림 스킨: 판 그림이 테두리·두께를 다 갖고 있다 — 잉크 판·그림자를 깔면 뒤로 검게 비친다
		# 배율을 그리기 변환 대신 칸에 바로 곱한다 — 겹침 점검(--audit)은 그리기 변환을 모르고 칸을 (0,0) 둘레로 읽었다 (2026-12-25)
		UiKit.draw_jelly(_fx, "glass_panel", Rect2(mid + card.position * cs, card.size * cs), false, FX_CORNER,
				0.0, Color(1, 1, 1, a * cu))
	_fx.draw_set_transform(mid, 0.0, Vector2(cs, cs))
	if not UiKit.jelly_on():
		UiKit.round_rect(_fx, Rect2(card.position + Vector2(0.0, 10.0), card.size).grow(6.0),
				Color(UiKit.INK, a * cu), 46)
		UiKit.round_rect(_fx, card.grow(6.0), Color(UiKit.INK, a * cu), 46)
		UiKit.round_rect(_fx, card, Color(UiKit.WHITE, a * cu), 40)
	_fx.draw_set_transform(Vector2.ZERO)
	for i in n:
		var it := _fx_items[i]
		var u := clampf((_fx_t - FX_STAGGER * i) / FX_FLY, 0.0, 1.0)
		if u <= 0.0:
			continue
		var e := 1.0 - pow(1.0 - u, 3.0)
		var spot := _fx_spot(i)
		var p := _fx_from.lerp(spot, e)
		p.y -= sin(u * PI) * 120.0  # 포물선으로 솟았다 앉는다
		var s := lerpf(0.3, 1.0, GachaShow._back(u)) * (1.0 - 0.25 * out)
		_fx.draw_set_transform(p, 0.0, Vector2(s, s))
		var r := Rect2(Vector2(-FX_ICON, -FX_ICON) / 2.0 - Vector2(0.0, 24.0),
				Vector2(FX_ICON, FX_ICON))
		if str(it.cat) != "":
			var char_id := str(GameState.get_cat(str(it.cat)).get("char", ""))
			var t := CatSprite.face_texture(char_id)
			UiKit.round_rect(_fx, r.grow(7.0), Color(UiKit.INK, a), 26)
			UiKit.round_rect(_fx, r, Color(UiKit.CARD_SKY, a), 20)
			if t != null:
				_fx.draw_texture_rect_region(t, r, CatSprite.face_rect(char_id),
						Color(1, 1, 1, a))
		else:
			_fx.draw_set_transform(p, 0.0, Vector2(s, s) * (1.0 if a >= 1.0 else maxf(a, 0.01)))
			if it.get("energy", false):
				UiKit.draw_tex(_fx, "art_energy.png", r)
			else:
				UiKit.can_icon(_fx, r.get_center(), FX_ICON * 0.92)
			_fx.draw_set_transform(p, 0.0, Vector2(s, s))
		if u >= 1.0:
			var pop := clampf((_fx_t - FX_STAGGER * i - FX_FLY) / 0.18, 0.0, 1.0)
			var ts := 0.6 + 0.4 * GachaShow._back(pop)
			if ts >= 0.999 and out <= 0.0:  # 다 튀어나온 뒤에는 변환 없이 제자리에 (겹침 점검이 칸을 바로 읽는다)
				_fx.draw_set_transform(Vector2.ZERO)
				UiKit.text(_fx, "×%d" % int(it.n), p + Vector2(0.0, 100.0), 50, Color(UiKit.TEXT, a),
						true, 1)
			else:
				_fx.draw_set_transform(p + Vector2(0.0, 84.0), 0.0, Vector2(ts, ts))
				UiKit.text(_fx, "×%d" % int(it.n), Vector2(0.0, 16.0), 50, Color(UiKit.TEXT, a),
						true, 1)
	_fx.draw_set_transform(Vector2.ZERO)
	GachaShow.burst(_fx, mid, (_fx_t - gather) / 1.2, 16 + 6 * mini(n, 4), 460.0, 7)
	_fx.draw_set_transform(Vector2.ZERO)
	var la := clampf((_fx_t - gather) / 0.2, 0.0, 1.0) * a
	if la > 0.0:
		UiKit.text(_fx, _fx_line, Vector2(_vw / 2.0, mid.y + float(lay.line_y)), FX_LINE_SIZE,
				Color(UiKit.BROWN, la), true, 1, line_w)


## 보상 칸 가로 간격 — 화면 폭(로비 900)에 한 줄 4칸이 다 들어가게 줄인다 (12-25 UI/UX 5차 71:
## 4칸 줄이 카드보다 넓어 양 끝 보상이 노란 테를 넘었다).
func _fx_room() -> float:
	var ins := _fx_insets()
	return _vw - 96.0 - ins[0] - ins[2] - FX_PAD * 2.0


func _fx_cell_x() -> float:
	var cols := mini(_fx_items.size(), FX_COLS)
	if cols <= 1:
		return FX_CELL.x
	return minf(FX_CELL.x, (_fx_room() - FX_ICON - 14.0 - 24.0) / float(cols - 1))


## 보상 카드 자리 (가운데 기준, 크기 1일 때). 크림 안쪽 면 = 내용(맨 위 냥이 칸 ~ 맨 아래 안내 줄)을
## 상하좌우 같은 FX_PAD 만큼 감싼 것, 판 그림은 그 바깥에 노란 테·귀·아래 두께를 더한다
## (2026-12-06 원더: 위는 좁고 아래 글자가 테에 붙고 좌우만 넓었다).
func _fx_layout(n: int, rows: int) -> Dictionary:
	var half := (rows - 1) * FX_CELL.y / 2.0
	var top := -half - 24.0 - FX_ICON / 2.0 - 7.0  # 첫 줄 냥이 칸 윗선 (잉크 테 7 포함)
	var line_y := half + FX_LINE_GAP  # 안내 줄 글자 바닥선
	var f := UiKit.font_bold()
	var bottom := line_y + f.get_descent(FX_LINE_SIZE)
	var ins := _fx_insets()
	var room := _fx_room()  # 화면에 들어가는 내용 폭
	var row_w := (mini(n, FX_COLS) - 1) * _fx_cell_x() + FX_ICON + 14.0 + 24.0
	var line_w := minf(UiKit.text_width(_fx_line, FX_LINE_SIZE, true), room)
	var w := minf(maxf(row_w, line_w), room)
	var face := Rect2(-w / 2.0 - FX_PAD, top - FX_PAD, w + FX_PAD * 2.0, bottom - top + FX_PAD * 2.0)
	var card := Rect2(face.position - Vector2(ins[0], ins[1]),
			face.size + Vector2(ins[0] + ins[2], ins[1] + ins[3]))
	return {"card": card, "face": face, "line_y": line_y, "line_w": line_w}


## 판 그림(glass_panel, 모서리 FX_CORNER)의 테 두께 [왼, 위, 오, 아래] — 그림 스킨이 아니면 0.
func _fx_insets() -> Array[float]:
	if not UiKit.jelly_on():
		return [0.0, 0.0, 0.0, 0.0]
	var probe := Rect2(0.0, 0.0, 1000.0, 1000.0)
	var face := UiKit.skin_face("glass_panel", probe, false, FX_CORNER)
	return [face.position.x, face.position.y, probe.end.x - face.end.x, probe.end.y - face.end.y]


func open() -> void:
	# 들어올 때 한 번 더 판정한다 — 상태형은 소급 적용이라 여기서 열릴 수 있다.
	Achv.check()
	refresh()
	visible = true
	preload("res://core/scripts/ui_motion.gd").list_in(_list.get_children())  # 줄 차례 등장 (12-25 2차)


## 줄을 다시 짓는다 — 받을 보상이 있는 줄기 → 진행 중 → 다 끝낸 줄기 순서.
func refresh() -> void:
	_count.text = tr("ACHV_DONE_COUNT").format({"n": Achv.done_count(), "m": Achv.total()})
	_all.visible = Achv.claimable_count() > 0
	if _vh > _vw and _back != null:  # 세로 머리 줄: 진행 글자는 [← 업적] 오른쪽 ~ [모두 받기] 왼쪽 (없으면 화면 끝까지)
		var x0 := _back.position.x + _back.size.x + 20.0
		var x1 := (_all.position.x - 20.0) if _all.visible else _vw - 52.0
		_count.position.x = x0
		_count.size.x = maxf(x1 - x0, 60.0)
		# 긴 언어(영·포·터·폴)는 문장이 사이 칸에 안 들어간다 — 숫자만 "11 / 32" 로 줄인다 (12-25 2차 13개 언어 점검)
		var f: Font = _count.get_theme_font("font")
		var px: int = _count.get_theme_font_size("font_size")
		if f != null and f.get_string_size(_count.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _count.size.x:
			_count.text = "%d / %d" % [Achv.done_count(), Achv.total()]
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	_list.add_child(_make_shelf(_row_w))
	for pass_no in 3:
		for c in Achv.chains():
			var rank := 0 if Achv.claimable(c) else (2 if Achv.chain_done(c) else 1)
			if rank == pass_no:
				_list.add_child(_make_row(c, _row_w))


func close() -> void:
	visible = false
	_tinfo.visible = false
	closed.emit()


# --- 업적 트로피 진열장 (2026-12-08, docs/systems/achievements.md 7절) -------------------------


## 맨 위 카드 — `업적 트로피 n / 10` + 5칸 × 2줄. 칸을 누르면 상세 창.
func _make_shelf(w: float) -> Control:
	var pad := SKIN_PAD if UiKit.jelly_on() else Rect2(20.0, 18.0, 20.0, 22.0)
	var iw := w - pad.position.x - pad.size.x - 16.0
	var cw := (iw - SHELF_GAP * (SHELF_COLS - 1)) / SHELF_COLS
	var ch := cw + 92.0  # 이름 두 줄 자리 (2026-12-25 UI/UX 2차, 52 → 92)
	var rows := ceili(float(Achv.trophies().size()) / SHELF_COLS)
	var h := pad.position.y + SHELF_HEAD + rows * ch + (rows - 1) * SHELF_GAP + pad.size.y + 10.0
	var card := Control.new()
	card.custom_minimum_size = Vector2(w, h)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, card.size)
		if UiKit.jelly_on():
			UiKit.draw_jelly(card, "glass_panel", r, false, SKIN_CORNER)
		else:
			UiKit.round_rect(card, Rect2(r.position + Vector2(0.0, 6.0), r.size), UiKit.YELLOW_DEEP, 26)
			UiKit.round_rect_outline(card, r, UiKit.WHITE, 26, 4)
		var x0 := pad.position.x + 8.0
		# 제목 · 개수 알약 · 안내 글을 한 줄에 차례로 — 안내 글은 알약 뒤 남는 폭에 맞춘다
		# (긴 번역에서 셋이 겹쳤다, 2026-12-17 언어 전수 점검)
		var tw := UiKit.text(card, tr("TROPHY_SHELF"), Vector2(x0, pad.position.y + 46.0), 36, UiKit.TEXT,
				true, 0, iw * 0.5)
		var got := Achv.trophy_owned().size()
		var pw := UiKit.pill(card, "%d / %d" % [got, Achv.trophies().size()],
				Vector2(x0 + tw + 14.0, pad.position.y + 14.0),
				40.0, 24, UiKit.WHITE, UiKit.GOLD_DEEP if got > 0 else UiKit.GRAY_DEEP)
		var right := card.size.x - pad.size.x - 8.0
		UiKit.text(card, tr("TROPHY_SHELF_HINT"), Vector2(right, pad.position.y + 44.0), 22, UiKit.MUTED,
				false, 2, maxf(right - (x0 + tw + 14.0 + pw + 16.0), 60.0)))
	for i in Achv.trophies().size():
		var id := str(Achv.trophies()[i].id)
		var cell := Button.new()
		cell.flat = true
		cell.focus_mode = Control.FOCUS_NONE
		cell.mouse_filter = Control.MOUSE_FILTER_PASS  # 칸 위에서 끌어도 목록이 넘어간다
		for st in ["normal", "hover", "pressed", "focus"]:
			cell.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		cell.position = Vector2(pad.position.x + 8.0 + (i % SHELF_COLS) * (cw + SHELF_GAP),
				pad.position.y + SHELF_HEAD + (i / SHELF_COLS) * (ch + SHELF_GAP))
		cell.size = Vector2(cw, ch)
		cell.draw.connect(func() -> void:
			ProfilePopup.draw_trophy_cell(cell, id, Achv.trophy_has(id)))
		cell.pressed.connect(func() -> void:
			Sfx.play("click")
			_open_trophy(id))
		card.add_child(cell)
	return card


func _build_trophy_info() -> void:
	_tinfo = Control.new()
	_tinfo.visible = false
	_tinfo.size = Vector2(_vw, _vh)
	_tinfo.mouse_filter = Control.MOUSE_FILTER_STOP
	_tinfo.draw.connect(_draw_trophy_info)
	_tinfo.gui_input.connect(func(ev: InputEvent) -> void:
		var down: bool = (ev is InputEventMouseButton and ev.pressed) 				or (ev is InputEventScreenTouch and ev.pressed)
		if down:
			Sfx.play("click")
			_tinfo.visible = false)
	add_child(_tinfo)


func _open_trophy(id: String) -> void:
	_tinfo_id = id
	move_child(_tinfo, -1)
	_tinfo.visible = true
	_tinfo.queue_redraw()


## 상세 창 — 큰 그림 · 이름 · 얻는 조건 · 진행 막대 · 얻었는지. 아무 데나 누르면 닫힌다.
func _trophy_info_rect() -> Rect2:
	var w := minf(_vw - 120.0, 820.0)
	var h := 1000.0
	return Rect2((_vw - w) / 2.0, (_vh - h) / 2.0, w, h)


func _draw_trophy_info() -> void:
	_tinfo.draw_rect(Rect2(Vector2.ZERO, _tinfo.size), UiKit.DIM)
	var id := _tinfo_id
	var t := Achv.trophy(id)
	if t.is_empty():
		return
	var r := _trophy_info_rect()
	if UiKit.jelly_on():
		UiKit.draw_jelly(_tinfo, "glass_panel", r, false, 44.0)
	else:
		UiKit.round_rect_outline(_tinfo, r, UiKit.WHITE, 30, 4)
	var has := Achv.trophy_has(id)
	var cx := r.get_center().x
	var key := id.trim_prefix("TR_")
	var pic := 440.0
	var pr := Rect2(cx - pic / 2.0, r.position.y + 70.0, pic, pic)
	UiKit.draw_tex(_tinfo, Achv.trophy_tex(id), pr, Color.WHITE if has else Color(0.0, 0.0, 0.0, 0.25))
	if not has:
		UiKit.lock_icon(_tinfo, pr.get_center(), 90.0)
	var y := pr.end.y + 70.0
	UiKit.text(_tinfo, tr("TROPHY_%s_NAME" % key), Vector2(cx, y), 48, UiKit.TEXT, true, 1, r.size.x - 120.0)
	var prog := Achv.trophy_progress(id)
	y += 60.0
	UiKit.text(_tinfo, tr("TROPHY_%s_DESC" % key).format({"n": UiKit.commas(prog.y)}), Vector2(cx, y),
			30, UiKit.MUTED, false, 1, r.size.x - 120.0)
	y += 50.0
	var num := "%s / %s" % [UiKit.commas(prog.x), UiKit.commas(prog.y)]
	var bw := r.size.x - 200.0
	var bar := Rect2(cx - bw / 2.0, y, bw, 28.0)
	UiKit.progress_bar(_tinfo, bar, clampf(float(prog.x) / float(maxi(prog.y, 1)), 0.0, 1.0),
			UiKit.YELLOW_DEEP if has else UiKit.GREEN)
	UiKit.text(_tinfo, num, Vector2(cx, y + 74.0), 30, UiKit.TEXT, true, 1)
	UiKit.text(_tinfo, tr("TROPHY_GOT" if has else "TROPHY_LOCKED"), Vector2(cx, r.end.y - 60.0), 28,
			UiKit.GREEN_DEEP if has else UiKit.MUTED, true, 1, r.size.x - 120.0)
