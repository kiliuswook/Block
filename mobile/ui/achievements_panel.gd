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

## 좌상단 유저 HUD 아래에서 헤더가 시작한다 (타이틀의 다른 전체 화면 페이지와 같은 규칙).
const HEAD_DROP := 118.0
const MARGIN := 28.0
const ROW_H := 196.0
const ROW_GAP := 14.0
const BADGE := 92.0
const SIDE := 216.0  # 오른쪽 보상 칸 폭
const CLAIM_BG := Color("fff3bf")  # 받을 보상이 있는 줄

signal closed

var _list: VBoxContainer
var _count: Label
var _all: Button  # 모두 받기
var _toast: Label
var _row_w := 0.0
var _vw := 0.0
var _vh := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vp := get_viewport_rect().size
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
	head.add_theme_font_size_override("font_size", 46)
	head.add_theme_color_override("font_color", UiKit.INK)
	add_child(head)
	var back := Button.new()
	# 다른 전체 화면 페이지와 같은 자리·크기 (title.gd의 BACK_BTN_V · PAGE_MARGIN).
	back.text = tr("SET_BACK_FULL")
	back.size = Vector2(241.0, 84.0)
	back.position = Vector2(_vw - 241.0 - 52.0, 60.0 + drop)
	UiKit.btn_normal(back, 30)
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(back)
	_count = Label.new()
	_count.position = Vector2(MARGIN, 112.0 + drop)
	_count.size = Vector2(_vw - MARGIN * 2.0, 36.0)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_size_override("font_size", 24)
	_count.add_theme_color_override("font_color", UiKit.GOLD_DEEP)
	add_child(_count)
	var top := 176.0 + drop
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(MARGIN, top)
	scroll.size = Vector2(_vw - MARGIN * 2.0, _vh - top - MARGIN - safe.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", int(ROW_GAP))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_row_w = scroll.size.x - 20.0
	_all = Button.new()
	_all.text = tr("ACHV_CLAIM_ALL")
	_all.clip_text = true
	_all.size = Vector2(241.0, 84.0)
	_all.position = Vector2(52.0, 60.0 + drop)
	_all.focus_mode = Control.FOCUS_NONE
	UiKit.btn_yellow(_all, 30)
	_all.pressed.connect(func() -> void:
		Sfx.play("click")
		var got := Achv.claim_all()
		if not got.is_empty():
			Sfx.play("gold")
			_say(_reward_line(got[0]) if got.size() == 1 else tr("ACHV_GOT_ALL")))
	add_child(_all)
	_toast = Label.new()
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.clip_text = true
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.size = Vector2(_vw - 160.0, 96.0)
	_toast.position = Vector2(80.0, _vh - safe.y - 190.0)
	UiKit.label(_toast, 34, UiKit.WHITE, true)
	_toast.add_theme_stylebox_override("normal", UiKit.card_box(Color(UiKit.INK, 0.9), 30))
	add_child(_toast)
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
		b.position = Vector2(w - SIDE + 8.0, ROW_H - 70.0 - 20.0)
		UiKit.btn_yellow(b, 30)
		b.pressed.connect(func() -> void:
			var got := Achv.claim(c)
			if got.is_empty():
				return
			Sfx.play("gold")
			_say(_reward_line(got)))
		row.add_child(b)
	return row


func _draw_row(ci: Control, c: Dictionary) -> void:
	var w := ci.size.x
	var n := Achv.tier_count(c)
	var done := Achv.chain_done(c)
	var i := mini(Achv.next_tier(c), n - 1)  # 보여 줄 단계 — 다 받았으면 마지막 단계
	var can_claim := Achv.claimable(c)
	var goal := int(c.goals[i])
	var card := Rect2(Vector2.ZERO, ci.size)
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
	var step_w := 0.0 if step == "" else UiKit.text_width(step, 24, true) + 28.0 + 12.0
	var name_w := UiKit.text(ci, name_s, Vector2(x, 54.0), 36, UiKit.TEXT, true, 0, tw - step_w)
	if step != "":
		UiKit.pill(ci, step, Vector2(x + name_w + 12.0, 24.0), 40.0, 24, UiKit.WHITE,
				UiKit.GRAY_DEEP if not done else UiKit.GOLD_DEEP)
	UiKit.text(ci, tr("ACHV_%s_DESC" % c.id).format({"n": UiKit.commas(goal)}),
			Vector2(x, 98.0), 27, UiKit.MUTED, false, 0, tw)
	# 진행 — 숫자를 오른쪽 끝에 먼저 앉히고 바는 그 앞까지만.
	var cur := goal if (done or can_claim) else mini(Achv.value(str(c.id)), goal)
	var num := "%s / %s" % [UiKit.commas(cur), UiKit.commas(goal)]
	var nw := UiKit.text_width(num, 26, true)
	var bar := Rect2(x, ROW_H - 58.0, maxf(60.0, tw - nw - 16.0), 22.0)
	UiKit.round_rect(ci, bar, UiKit.PANEL_LINE, 11)
	var frac := clampf(float(cur) / float(maxi(goal, 1)), 0.0, 1.0)
	if frac > 0.03:
		UiKit.round_rect(ci, Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
				UiKit.YELLOW_DEEP if (done or can_claim) else UiKit.GREEN, 11)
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


## 보상 한 덩이 — 캔 아이콘 또는 냥이 얼굴 + ×n. at = 가운데.
func _draw_reward(ci: Control, reward: Dictionary, at: Vector2, width: float) -> void:
	var count := "×%d" % int(reward.get("n", reward.get("cans", 0)))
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
	else:
		UiKit.can_icon(ci, Vector2(left + icon / 2.0, at.y), icon * 0.86)
	UiKit.text(ci, count, Vector2(left + icon + 8.0, at.y + 13.0), 36, UiKit.TEXT, true, 0,
			maxf(width - icon - 8.0, 40.0))


## 받은 보상 한 줄 ("캔 2개를 받았어요!").
func _reward_line(got: Dictionary) -> String:
	if got.has("cat"):
		return tr("ACHV_GOT_CAT").format({"name": tr(str(GameState.get_cat(str(got.cat)).name)),
				"n": int(got.n)})
	return tr("ACHV_GOT_CANS").format({"n": int(got.get("cans", 0))})


func _say(line: String) -> void:
	_toast.text = line
	_toast.visible = true
	_toast.modulate.a = 1.0
	move_child(_toast, -1)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void: _toast.visible = false)


func open() -> void:
	# 들어올 때 한 번 더 판정한다 — 상태형은 소급 적용이라 여기서 열릴 수 있다.
	Achv.check()
	refresh()
	visible = true


## 줄을 다시 짓는다 — 받을 보상이 있는 줄기 → 진행 중 → 다 끝낸 줄기 순서.
func refresh() -> void:
	_count.text = tr("ACHV_DONE_COUNT").format({"n": Achv.done_count(), "m": Achv.total()})
	_all.visible = Achv.claimable_count() > 0
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	for pass_no in 3:
		for c in Achv.chains():
			var rank := 0 if Achv.claimable(c) else (2 if Achv.chain_done(c) else 1)
			if rank == pass_no:
				_list.add_child(_make_row(c, _row_w))


func close() -> void:
	visible = false
	closed.emit()
