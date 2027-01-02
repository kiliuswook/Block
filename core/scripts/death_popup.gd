extends Control
## 결과창 (피그마 "팝업_엔딩"): 제목 · 유령 냥이 그림 · 통계 판(SCORE/LEVEL/LINES) ·
## 코인 줄 · 경험치 게이지 · [타이틀로][다시 도전]. 전부 코드로 짓는다.
##
## 보상 연출: 판이 끝나면 보상은 이미 세이브에 들어가 있지만, 화면은 그것을
## **두 단계로 나누어** 보여 준다 — ① 골드 코인이 결과창에서 상단 유저 HUD의
## 골드로 날아가 숫자가 올라가고 ② 그다음 결과창의 경험치 게이지가 차오르며
## 레벨업이 뜬다. 레벨이 올랐으면 정산 끝에 **레벨업 팝업**(피그마 "팝업_레벨업")이
## 결과창 위로 한 번 더 뜬다. 그동안 HUD는 `hold()`로 옛 값에 붙들어 두고, 끝나면
## `release()`. 화면을 누르면 그 단계가 즉시 끝나고 다음으로 넘어간다.

signal restart_pressed
signal title_pressed

const UiKit := preload("res://core/scripts/ui_kit.gd")
const BmUi := preload("res://core/scripts/bm_ui.gd")
const GachaShow := preload("res://core/scripts/gacha_show.gd")
const UiMotion := preload("res://core/scripts/ui_motion.gd")
const ResultFx := preload("res://core/scripts/result_fx.gd")
const LVUP_END := 1.08  # 별 시작 후 0.36초부터 골드와 XP를 차례로 강조
const LVUP_FX := 0.6  # 레벨업 창 축하 연출 (12-25 UI/UX 4차 49) — 별 튐 + 빛줄기 + 고리 + 별 조각, 업그레이드 연출과 같은 공용 그림
var _lvup_time := LVUP_END
var _lvup_tw: Tween

const GOLD := UiKit.GOLD_DEEP
const INK := UiKit.INK
const XP_COL := UiKit.GAUGE

## 연출 타이밍 (초).
const OPEN_HOLD := 0.45
const COIN_STEP := 0.09
const COIN_FLY := 0.5
const COIN_MAX := 8
const PHASE_GAP := 0.4
const XP_FILL := 1.1

var hud: CanvasLayer  # 상단 유저 HUD (main이 물려 준다 — 없으면 게이지만 돈다)

var solo_view: Control  # 싱글 전용 표시가 연결되어도 기존 정산과 레벨업은 유지한다.
var _up := false  # 세로 화면
var _panel: PanelContainer
var _title: Label
var _record_label: Label
var _stats_label: Label  # 문자열 통계 (열 통계가 없을 때)
var _stats_box: Control  # 통계 판 (열 통계)
var _stat_cols: Array = []  # [[제목, 값], ...]
var _reward_label: Label  # 예전 API 호환 — 보이지 않고 코인 줄이 대신한다
var _coin_row: Control  # "코인 +100 [coin]"
var _xp_gauge: Control
var _xp_label: Label
## 레벨업 팝업.
var _lvup: Control
var _lvup_face: Control
var _lvup_level := 0
var _lvup_gold := 0

var _phase := ""  # "" | "gold" | "xp" | "done"
var _seq: Tween
var _gold_from := 0
var _gold_to := 0
var _xp_from := 0
var _xp_to := 0
var _xp_val := 0.0
var _lv_shown := 1
var _xp_line := ""
var _levelups := 0
var _earned_gold := 0
## 광고 보상 (모바일) — 골드 2배 · 레벨업 2배.
var _gold2x_btn: Button
var _lv2x_btn: Button
var _base_gold := 0  # 정산 골드 (하루 첫 판 2배를 곱하기 전)
var _gold2x_got := false
var _vip2x := false  # VIP가 골드 2배를 자동으로 받았다
var _lv2x := false  # VIP가 레벨업 2배를 자동으로 받았다
var _lv2x_got := false


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_gui_input)

	var dim := ColorRect.new()
	dim.color = UiKit.DIM
	dim.name = "ResultDim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.custom_minimum_size = Vector2(850.0, 0.0)
	var box := UiKit.card_box(UiKit.WHITE, 28)
	box.content_margin_left = 40.0
	box.content_margin_right = 40.0
	box.content_margin_top = 44.0
	box.content_margin_bottom = 30.0
	_panel.add_theme_stylebox_override("panel", box)
	center.add_child(_panel)
	var vp := get_viewport_rect().size
	if vp.y > vp.x:
		# 세로 화면은 PC 크기 카드를 통째로 키운다 (폰에서 글자·버튼이 작아진다).
		# 2026-12-05: 블록 판의 노란 테가 카드 바깥으로 나가니 양옆 70 px 씩 남긴다 (예전 32 — 테가 화면 밖에 잘렸다).
		var k := minf((vp.x - 140.0) / 850.0, 1.3)
		box.content_margin_bottom = 44.0  # 버튼 아래 두께가 판 입술에 닿지 않게
		# (컨테이너는 자식의 scale을 1로 되돌리므로 카드가 아니라 컨테이너를 키운다.)
		center.scale = Vector2(k, k)
		_up = true
		center.resized.connect(func() -> void: center.pivot_offset = center.size / 2.0)
		center.pivot_offset = center.size / 2.0

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_panel.add_child(v)

	_title = Label.new()
	_title.text = tr("POP_DEAD_TITLE")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_title, 44, UiKit.BROWN, true)
	if _up:
		_title.clip_text = true
	v.add_child(_title)

	# 공통 방울꼬리 유령.
	var ghost := preload("res://core/scripts/ghost_e2.gd").new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.custom_minimum_size = Vector2(240.0, 240.0)
	v.add_child(ghost)

	_record_label = Label.new()
	_record_label.text = tr("POP_NEW_RECORD")
	_record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_record_label, 28 if _up else 26, Color("8a5d00") if _up else GOLD, true)  # 세로: 화면 36 px · 대비 4.5:1 (12-25 2차)
	_record_label.clip_text = _up
	_record_label.visible = false
	v.add_child(_record_label)

	_stats_box = Control.new()
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.custom_minimum_size = Vector2(600.0, 130.0 if _up else 110.0)  # 세로: 글자 단계로 커진 제목·값 (2026-12-25 2차)
	_stats_box.draw.connect(func() -> void: _scoped(_draw_stats))
	v.add_child(_stats_box)

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_stats_label, 24, UiKit.MUTED)
	_stats_label.visible = false
	v.add_child(_stats_label)

	_reward_label = Label.new()
	_reward_label.visible = false
	v.add_child(_reward_label)

	_coin_row = Control.new()
	_coin_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_row.custom_minimum_size = Vector2(300.0, 52.0 if _up else 40.0)
	_coin_row.draw.connect(func() -> void: _scoped(_draw_coin_row))
	_coin_row.visible = false
	v.add_child(_coin_row)

	_xp_gauge = Control.new()
	_xp_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_gauge.custom_minimum_size = Vector2(560.0, 44.0 if _up else 30.0)
	_xp_gauge.draw.connect(func() -> void: _scoped(_draw_xp_gauge))
	_xp_gauge.visible = false
	v.add_child(_xp_gauge)

	_xp_label = Label.new()
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.label(_xp_label, 28 if _up else 20, UiKit.TEXT)  # 세로: 화면 27 → 36 px (12-25 2차)
	_xp_label.visible = false
	v.add_child(_xp_label)

	_gold2x_btn = BmUi.ad_button(26)
	_gold2x_btn.custom_minimum_size = Vector2(0.0, 66.0)
	_gold2x_btn.visible = false
	_gold2x_btn.pressed.connect(_on_gold2x)
	v.add_child(_gold2x_btn)
	Bm.changed.connect(func() -> void:
		if visible:
			_refresh_bm())

	v.add_child(_spacer(26.0 if _up else 6.0))  # 세로: 버튼 돌기가 경험치 줄에 닿지 않게 (2026-12-05)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)
	# 모바일은 타이틀 = 로비 (2026-12-25 2차 말 맞춤)
	var to_title := _make_button(tr("BATTLE_TO_LOBBY" if _up else "POP_TO_TITLE"), false)
	to_title.pressed.connect(func() -> void:
		_finish_all()
		title_pressed.emit())
	btns.add_child(to_title)
	var restart := _make_button(tr("POP_RETRY"), true)
	restart.pressed.connect(func() -> void:
		_finish_all()
		restart_pressed.emit())
	btns.add_child(restart)
	_build_levelup()


## stats: 한 줄 통계 (stat_cols가 비었을 때만 보인다).
## stat_cols: [[제목, 값], ...] — 통계 판 세 열.
## reward: {"gold", "gold_from", "xp", "xp_from"} — 비어 있으면 연출 없이 줄만.
func open(stats: String, new_record: bool, earned := "", title_text := "",
		xp_line := "", reward := {}, stat_cols: Array = []) -> void:
	_title.text = title_text if title_text != "" else tr("POP_DEAD_TITLE")
	_stat_cols = stat_cols
	_stats_box.visible = not stat_cols.is_empty()
	_stats_box.queue_redraw()
	_stats_label.text = stats
	_stats_label.visible = stat_cols.is_empty() and stats != ""
	_record_label.visible = new_record
	_reward_label.text = earned
	_earned_gold = int(reward.get("gold", 0))
	_xp_line = xp_line
	_xp_label.text = xp_line
	_lvup.visible = false
	_base_gold = int(reward.get("base", 0))
	_vip2x = bool(reward.get("vip2x", false))
	_lv2x = bool(reward.get("lv2x", false))
	_gold2x_got = false
	_lv2x_got = false
	_setup_reward(earned, xp_line, reward)
	_refresh_bm()
	visible = true
	_panel.visible = solo_view == null
	_panel.modulate.a = 0.0
	await get_tree().process_frame
	_lift_buttons(_panel)
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.15)
	if _phase == "gold":
		_seq = create_tween()
		_seq.tween_interval(OPEN_HOLD)
		_seq.tween_callback(_run_gold)


func close() -> void:
	_kill_seq()
	_phase = ""
	if hud:
		hud.release()
	_lvup.visible = false
	visible = false


# --- 보상 연출 ---------------------------------------------------------------


func _setup_reward(earned: String, xp_line: String, reward: Dictionary) -> void:
	_kill_seq()
	_levelups = 0
	_lvup_gold = 0
	var gold: int = int(reward.get("gold", 0))
	var xp: int = int(reward.get("xp", 0))
	if reward.is_empty() or (gold <= 0 and xp <= 0):
		_phase = "done"
		_coin_row.visible = earned != "" or gold > 0
		_coin_row.queue_redraw()
		_xp_label.visible = xp_line != ""
		_xp_gauge.visible = xp_line != ""
		_xp_val = float(GameState.xp)
		_xp_gauge.queue_redraw()
		if hud:
			hud.release()
		return
	_gold_from = int(reward.get("gold_from", GameState.gold))
	_gold_to = _gold_from + gold
	_xp_from = int(reward.get("xp_from", GameState.xp))
	_xp_to = _xp_from + xp
	_xp_val = float(_xp_from)
	_lv_shown = Account.level_at(_xp_from)
	_coin_row.visible = false
	_xp_label.visible = false
	_xp_gauge.visible = true
	_xp_gauge.queue_redraw()
	if hud:
		hud.hold(_gold_from, _xp_from)
	_phase = "gold"


## ① 골드: 코인이 결과창에서 지갑으로 날아가고, 숫자가 따라 올라간다.
func _run_gold() -> void:
	if _phase != "gold":
		return
	if _gold_to <= _gold_from or hud == null:
		_run_xp()
		return
	_coin_row.visible = true
	_coin_row.queue_redraw()
	var total := _gold_to - _gold_from
	var coins := clampi(total / 12 + 3, 3, COIN_MAX)
	var from := _coin_origin()
	Sfx.play("gold")
	for i in coins:
		var idx := i
		var jitter := Vector2(randf_range(-70.0, 70.0), randf_range(-24.0, 24.0))
		hud.fly_coin(from + jitter, idx * COIN_STEP, COIN_FLY,
				func() -> void: _on_coin_land(idx + 1, coins, total))
	_seq = create_tween()
	_seq.tween_interval(coins * COIN_STEP + COIN_FLY + PHASE_GAP)
	_seq.tween_callback(_run_xp)


func _on_coin_land(nth: int, coins: int, total: int) -> void:
	if _phase != "gold" or hud == null:
		return
	if nth == 1:
		hud.pop_gain(total)
	Sfx.play("gold", 1.0 + 0.05 * nth)
	hud.set_gold_shown(_gold_from + int(round(float(total) * nth / coins)))


## ② 경험치: 결과창 게이지가 차오르고, 레벨이 오르면 정산 끝에 레벨업 팝업.
func _run_xp() -> void:
	if _phase == "done":
		return
	_phase = "xp"
	if hud:
		hud.set_gold_shown(_gold_to)
	_coin_row.visible = _gold_to > _gold_from or _reward_label.text != ""
	_xp_label.text = tr("HUD_XP_EARNED").format({"xp": _xp_to - _xp_from})
	_xp_label.visible = _xp_to > _xp_from
	if _xp_to <= _xp_from:
		_finish()
		return
	_seq = create_tween()
	_seq.tween_method(_set_xp_val, float(_xp_from), float(_xp_to), XP_FILL) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_seq.tween_interval(PHASE_GAP)
	_seq.tween_callback(_finish)


func _set_xp_val(v: float) -> void:
	_xp_val = v
	var lv := Account.level_at(int(v))
	while _lv_shown < lv:
		_lv_shown += 1
		_level_up(_lv_shown)
	if is_instance_valid(_xp_gauge):
		_xp_gauge.queue_redraw()


## 레벨업 — 보상 골드가 지갑으로 얹힌다 (이미 지급된 값의 표시분).
func _level_up(lv: int) -> void:
	_levelups += 1
	_lvup_level = lv
	var reward := Account.level_reward(lv) * (2 if _lv2x else 1)
	_lvup_gold += reward
	Sfx.play("record")
	if hud:
		hud.set_gold_shown(hud.gold_shown() + reward)
		hud.pop_gain(reward)
	var tw := create_tween()
	tw.tween_property(_xp_gauge, "modulate", Color(1.4, 1.4, 1.4), 0.1)
	tw.tween_property(_xp_gauge, "modulate", Color.WHITE, 0.25)


## 정산 끝 — 결과 줄을 최종본으로 맞추고 HUD를 실제 값으로 놓아 준다.
## 레벨이 올랐으면 레벨업 팝업을 결과창 위에 띄운다.
func _finish() -> void:
	_kill_seq()
	_phase = "done"
	_xp_val = float(_xp_to)
	if is_instance_valid(_xp_gauge):
		_xp_gauge.queue_redraw()
	_xp_label.text = tr("HUD_XP_EARNED").format({"xp": _xp_to - _xp_from}) \
			if _xp_to > _xp_from else _xp_line
	_xp_label.visible = _xp_label.text != ""
	_coin_row.visible = _gold_to > _gold_from or _reward_label.text != ""
	if hud:
		hud.release()
	_refresh_bm()
	if _levelups > 0:
		_open_levelup()


func _on_gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		skip()


func skip() -> void:
	if solo_view != null and _phase in ["gold","xp"]:
		solo_view.show_record_fx = false
		_kill_seq()
		_set_xp_val(float(_xp_to))
		_finish()
		return
	if _phase == "gold":
		_kill_seq()
		if hud:
			hud.set_gold_shown(_gold_to)
			hud.pop_gain(_gold_to - _gold_from)
		_run_xp()
	elif _phase == "xp":
		_kill_seq()
		_set_xp_val(float(_xp_to))
		_finish()


func _finish_all() -> void:
	if _phase == "gold" or _phase == "xp":
		_kill_seq()
		_set_xp_val(float(_xp_to))
		_levelups = 0  # 버튼으로 나가면 레벨업 팝업은 건너뛴다
		_finish()
	_lvup.visible = false


# --- 광고 보상 (모바일 BM — 판정·지급은 Bm) --------------------------------------------


## 두 버튼의 문구·상태. 정산 연출이 끝나야 누를 수 있다.
func _refresh_bm() -> void:
	var gold_s := "+%s" % UiKit.commas(_base_gold)
	_gold2x_btn.visible = _vip2x or _gold2x_got or Bm.gold2x_ok(_base_gold)
	if _vip2x:
		BmUi.set_ad_button(_gold2x_btn, tr("BM_GOLD2X_VIP"), "gold", gold_s, BmUi.DONE)
	elif _gold2x_got:
		BmUi.set_ad_button(_gold2x_btn, tr("BM_GOLD2X_GOT"), "gold", gold_s, BmUi.DONE)
	elif Bm.ad_ready(Bm.GOLD2X):
		BmUi.set_ad_button(_gold2x_btn, tr("BM_GOLD2X"), "gold", gold_s, BmUi.READY,
				not Bm.vip_on())
	else:
		BmUi.set_ad_button(_gold2x_btn, "", "", "", BmUi.WAIT)
	if _gold2x_btn.visible and _phase != "done":
		_gold2x_btn.disabled = true
	var lv_s := "+%s" % UiKit.commas(_lvup_gold)
	_lv2x_btn.visible = _lv2x or _lv2x_got or (_lvup_gold > 0 and Bm.offered(Bm.LEVELUP2X))
	if _lv2x:
		BmUi.set_ad_button(_lv2x_btn, tr("BM_LEVELUP2X_VIP"), "", "", BmUi.DONE)
	elif _lv2x_got:
		BmUi.set_ad_button(_lv2x_btn, tr("BM_LEVELUP2X_GOT"), "", "", BmUi.DONE)
	elif Bm.ad_ready(Bm.LEVELUP2X):
		BmUi.set_ad_button(_lv2x_btn, tr("BM_LEVELUP2X"), "gold", lv_s, BmUi.READY,
				not Bm.vip_on())
	else:
		BmUi.set_ad_button(_lv2x_btn, "", "", "", BmUi.WAIT)
	_layout_solo_level()


func _on_gold2x() -> void:
	Sfx.play("click")
	var run := _base_gold
	var got: int = await Bm.claim_gold2x(run)
	if got <= 0 or not visible or _base_gold != run:
		_refresh_bm()
		if Bm.showcase():
			BmUi.set_ad_button(_gold2x_btn, Bm.fail_text(true), "", "", BmUi.DONE)
		return
	_gold2x_got = true
	_gold_to += got
	_earned_gold += got
	_coin_row.queue_redraw()
	_refresh_bm()
	_fly_bonus(got)


func _on_levelup2x() -> void:
	Sfx.play("click")
	var got: int = await Bm.claim_levelup2x(_lvup_gold)
	if got <= 0 or not visible or not _lvup.visible:
		_refresh_bm()
		if Bm.showcase():
			BmUi.set_ad_button(_lv2x_btn, Bm.fail_text(true), "", "", BmUi.DONE)
			_layout_solo_level()
		return
	_lv2x_got = true
	_lvup_gold += got
	_lvup_face.queue_redraw()
	_refresh_bm()
	_fly_bonus(got)


## 덤으로 받은 골드 — 이미 지갑에 들어갔다. 코인 몇 닢만 날리고 숫자를 맞춘다.
func _fly_bonus(amount: int) -> void:
	Sfx.play("gold")
	if hud == null:
		return
	var from := _coin_origin()
	for i in COIN_MAX:
		var jitter := Vector2(randf_range(-70.0, 70.0), randf_range(-24.0, 24.0))
		hud.fly_coin(from + jitter, i * COIN_STEP, COIN_FLY, Callable())
	hud.pop_gain(amount)
	hud.refresh()


func _kill_seq() -> void:
	if _seq != null and _seq.is_valid():
		_seq.kill()
	_seq = null


func _coin_origin() -> Vector2:
	if solo_view != null:
		return solo_view.coin_origin()
	if is_instance_valid(_coin_row) and _coin_row.visible:
		return _coin_row.get_global_rect().get_center()
	return _panel.get_global_rect().get_center()


# --- 그리기 --------------------------------------------------------------------


## 통계 판 — 회색 판에 세 열(제목 16 · 값 32), 사이 세로선.
func _draw_stats() -> void:
	var ci := _stats_box
	var w := ci.size.x
	var h := ci.size.y
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), Color("f5f5f5"), 16)
	var n := _stat_cols.size()
	if n == 0:
		return
	var cw := w / n
	for i in n:
		var col: Array = _stat_cols[i]
		var cx := cw * (i + 0.5)
		var dy := 10.0 if _up else 0.0
		UiKit.text(ci, str(col[0]), Vector2(cx, 34.0 + dy * 0.6), 16, UiKit.TEXT, true, 1, cw - 16.0)
		UiKit.text(ci, str(col[1]), Vector2(cx, 84.0 + dy * 2.0), 32, UiKit.TEXT, true, 1, cw - 16.0)
		if i > 0:
			ci.draw_line(Vector2(cw * i, 20.0), Vector2(cw * i, h - 20.0), UiKit.PANEL_LINE,
					2.0)


## "코인 +100 [coin]".
func _draw_coin_row() -> void:
	var ci := _coin_row
	var amount := _gold_to - _gold_from if _phase != "done" or _gold_to > _gold_from \
			else _earned_gold
	if amount <= 0 and _reward_label.text != "":
		UiKit.text(ci, _reward_label.text, Vector2(ci.size.x / 2.0, 36.0 if _up else 28.0), 22,
				Color("8a5d00") if _up else GOLD, true, 1)  # 세로: 대비 4.5:1 (12-25 2차, GOLD_DEEP 은 3.0:1)
		return
	var label := tr("POP_REWARD_GOLD" if _up else "POP_COIN")  # 모바일 재화 이름은 골드
	var num := "+%s" % UiKit.commas(amount)
	# 그리는 크기(글자 단계 포함)로 잰다 — text_width 는 단계를 모른다
	var lw := UiKit.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs_at(ci, 22)).x
	var nw := UiKit.font_bold().get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs_at(ci, 26)).x
	var total := lw + 8.0 + nw + 10.0 + 30.0
	var x := (ci.size.x - total) / 2.0
	var by := 36.0 if _up else 28.0
	UiKit.text(ci, label, Vector2(x, by), 22, UiKit.TEXT)
	UiKit.text(ci, num, Vector2(x + lw + 8.0, by + 1.0), 26, UiKit.TEXT, true)
	UiKit.coin_icon(ci, Vector2(x + lw + 8.0 + nw + 10.0 + 15.0, by - 8.0), 30.0)


## 경험치 게이지: Lv.N [파란 바] 64 / 120 XP
func _draw_xp_gauge() -> void:
	var ci := _xp_gauge
	var total := int(_xp_val)
	var lv := Account.level_at(total)
	var w: float = ci.size.x
	var lv_text := tr("MENU_LEVEL").format({"level": lv})
	var ty := 34.0 if _up else 22.0  # 세로: 글자 단계로 커진 글자 밑줄
	var lv_w := UiKit.text(ci, lv_text, Vector2(0.0, ty), 18, UiKit.TEXT, true)
	var need := Account.xp_to_next_at(total)
	var count_w := 0.0
	if need <= 0:
		count_w = UiKit.text(ci, tr("MENU_LEVEL_MAX"), Vector2(w, ty), 18, UiKit.TEXT,
				true, 2)
	else:
		var rest := " / %d XP" % need
		var rw := UiKit.text(ci, rest, Vector2(w, ty), 18, UiKit.TEXT, false, 2)
		var cw := UiKit.text(ci, str(Account.xp_in_level_at(total)), Vector2(w - rw, ty),
				18, UiKit.TEXT, true, 2)
		count_w = rw + cw
	var bar := Rect2(lv_w + 12.0, 16.0 if _up else 6.0, w - lv_w - 12.0 - count_w - 12.0, 16.0)
	UiKit.round_rect(ci, bar, Color("ededed"), 8)
	var fill := bar
	fill.size.x = maxf(8.0, bar.size.x * Account.progress_at(total))
	UiKit.round_rect(ci, fill, XP_COL, 8)


# --- 레벨업 팝업 (피그마 "팝업_레벨업") --------------------------------------------------


const LVUP_BTN_H := 110.0
const LVUP_BTN_GAP := 34.0  # 젤리 돌기 10 + 틈 24


func _build_levelup() -> void:
	_lvup = Control.new()
	_lvup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lvup.visible = false
	_lvup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_lvup)
	# 세로: 뒤 결과 카드가 레벨업 카드 위아래로 삐져나와 회색 판처럼 겹쳐 보였다 — 레벨업이 떠 있는 동안 접어 둔다 (12-25 UI/UX 3차 28)
	_lvup.visibility_changed.connect(func() -> void:
		if _up:
			(_panel.get_parent() as Control).visible = not _lvup.visible)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvup.add_child(dim)
	_lvup_face = Control.new()
	_lvup_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lvup_face.draw.connect(func() -> void:
		if solo_view != null:
			solo_view.draw_level_card(_lvup_face, _lvup_time, _lvup_gold, _xp_from, _xp_to)
		else:
			_scoped(_draw_levelup))
	_lvup.resized.connect(_layout_solo_level)
	_lvup.add_child(_lvup_face)
	var ok := Button.new()
	ok.text = tr("UI_CONFIRM")
	ok.size = Vector2(400.0, 110.0)  # 2026-12-25 2차: 68 → 110 (팝업 주 버튼 화면 120 px — 화면 75 px 였다)
	UiKit.btn_primary(ok, 28)  # 하나뿐인 [확인] = 초록 (12-25 4차 64, docs/art/ui_buttons.md)
	ok.pressed.connect(func() -> void:
		Sfx.play("click")
		_lvup.visible = false)
	_lvup_face.add_child(ok)
	UiKit.grow_hit(ok, 120.0, 40.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	_lvup.set_meta("ok", ok)
	_lv2x_btn = BmUi.ad_button(26)
	_lv2x_btn.size = Vector2(400.0, LVUP_BTN_H)  # 12-25 5차 70: [확인]과 같은 높이
	_lv2x_btn.pressed.connect(_on_levelup2x)
	_lvup_face.add_child(_lv2x_btn)
	UiKit.grow_hit(_lv2x_btn, 120.0, 40.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)


func _layout_solo_level() -> void:
	if solo_view != null and _lvup.visible:
		solo_view.layout_level_card(_lvup_face, _lvup.get_meta("ok"), _lv2x_btn)


func _open_levelup() -> void:
	var vp := get_viewport_rect().size
	_refresh_bm()
	if solo_view == null:
		# 12-25 5차 70: [보상 2배]가 [확인]에 겹쳐 닿았다 — 두 버튼 같은 높이 LVUP_BTN_H, 사이 LVUP_BTN_GAP(돌기 포함)
		var card := Vector2(850.0, 950.0 if _lv2x_btn.visible else 810.0)
		_lv2x_btn.position = Vector2((card.x - 400.0) / 2.0,
				card.y - 30.0 - LVUP_BTN_H - LVUP_BTN_GAP - LVUP_BTN_H)
		_lvup_face.position = ((vp - card) / 2.0).floor()
		_lvup_face.size = card
		if vp.y > vp.x:
			_lvup_face.pivot_offset = card / 2.0
			_lvup_face.scale = Vector2.ONE * minf((vp.x - 140.0) / card.x, 1.3)
		var ok: Button = _lvup.get_meta("ok")
		ok.position = Vector2((card.x - ok.size.x) / 2.0, card.y - 30.0 - ok.size.y)
	_lvup.visible = true
	_lvup_face.queue_redraw()
	if solo_view != null:
		_layout_solo_level()
	else:
		_lift_buttons(_lvup)
	Sfx.play("record")
	if _lvup_tw != null and _lvup_tw.is_valid():
		_lvup_tw.kill()
	var duration := 1.92 if solo_view != null else LVUP_END
	_lvup_time = duration
	if not UiMotion._skip():
		_lvup_time = 0.0
		_lvup_tw = create_tween()
		_lvup_tw.tween_method(func(v: float) -> void:
			_lvup_time = v
			_lvup_face.queue_redraw(), 0.0, duration, duration)


func _draw_levelup() -> void:
	var ci := _lvup_face
	var w := ci.size.x
	UiKit.round_rect(ci, Rect2(Vector2.ZERO, ci.size), UiKit.WHITE, 28)
	UiKit.text(ci, tr("POP_LEVEL_UP"), Vector2(w / 2.0, 90.0), 44, UiKit.BROWN, true, 1)
	# 별 + LEVEL N. 열릴 때 LVUP_FX 초: 빛줄기가 떴다 잦아들고, 별이 튀어 앉고, 고리·별 조각이 한 번 터진다 (4차 49)
	var u := minf(_lvup_time/LVUP_FX,1.0)
	var sc := Vector2(w / 2.0, 215.0)
	if u < 1.0:
		var ra := sin(u * PI)  # 떴다 잦아듦
		GachaShow.rays(ci, sc, 260.0, u * 1.4, 12, Color(1.0, 0.86, 0.35, 0.55 * ra))
		GachaShow.ring(ci, sc, (u - 0.15) / 0.7, 190.0)
		GachaShow.burst(ci, sc, (u - 0.1) / 0.9, 12, 200.0, 23, true)
	var pop := 1.0
	if u < 1.0:
		pop = lerpf(0.55, 1.15, minf(u / 0.45, 1.0)) if u < 0.45 else lerpf(1.15, 1.0, (u - 0.45) / 0.55)
	var star := Rect2(sc - Vector2(100.0, 95.0) * pop, Vector2(200.0, 190.0) * pop)
	UiKit.draw_tex(ci, "star_big.png", star)
	# 별 중심을 기준으로 두 줄을 묶고, 숫자만 자신의 중심에서 한 박자 늦게 튀긴다.
	ci.draw_set_transform(sc*(1.0-pop),0,Vector2.ONE*pop)
	UiKit.text(ci, tr("HUD_LEVEL_CAPTION"), Vector2(sc.x, 210.0 if _up else 212.0), 14,
			Color("6b4500") if _up else Color("b8860b"), _up, 1, 120.0)
	var rise := smoothstep(0.13,0.51,u)
	var zoom := pop*(0.48+0.52*rise+0.17*sin(PI*smoothstep(0.31,0.73,u)))
	var pivot := Vector2(sc.x,230.0)
	var center := sc+(pivot-sc)*pop+Vector2.DOWN*(1.0-rise)*6*pop
	ci.draw_set_transform(center-pivot*zoom,0,Vector2.ONE*zoom)
	var ink := Color(UiKit.BROWN if _up else UiKit.WHITE,smoothstep(0.13,0.36,u))
	UiKit.text(ci, "%02d" % _lvup_level, Vector2(sc.x,251.0 if _up else 246.0),36,ink,true,1)
	ci.draw_set_transform(Vector2.ZERO)
	# 보상 칩 — 골드.
	var chip := Rect2(w / 2.0 - 110.0, 340.0, 220.0, 200.0)
	var bonus := _lvup_time-0.36
	var gold_phase := (bonus-0.115)/0.37
	var gold_pulse := ResultFx.pulse(gold_phase)
	var grow := 1.0+0.08*gold_pulse
	ci.draw_set_transform(chip.get_center()*(1.0-grow),0,Vector2.ONE*grow)
	UiKit.round_rect_outline(ci, chip, Color("f5f5f5"), 14, 2, UiKit.PANEL_LINE)
	UiKit.text(ci, tr("POP_REWARD_GOLD"), Vector2(chip.get_center().x, chip.position.y + 30.0),
			14, UiKit.TEXT, true, 1)
	UiKit.coin_icon(ci, chip.get_center() + Vector2(0.0, 6.0), 90.0)
	UiKit.text(ci, "+%s" % UiKit.commas(_lvup_gold), Vector2(chip.get_center().x,
			chip.end.y - 24.0), 26, UiKit.TEXT, true, 1)
	if gold_pulse>0:
		UiKit.round_rect_outline(ci,chip,Color.TRANSPARENT,14,6,Color("ffb510",gold_pulse))
		ResultFx.glint(ci,chip.grow(-6),gold_phase)
	ci.draw_set_transform(Vector2.ZERO)
	ResultFx.trail(ci,sc+Vector2.DOWN*85,chip.get_center()-Vector2.DOWN*62,18,bonus/0.22)
	# 게이지.
	var total := _xp_to
	var lv := Account.level_at(total)
	var bar := Rect2(w / 2.0 - 180.0, 590.0, 360.0, 16.0)  # 12-25 5차 70: 'n / m XP' 가 카드 테에 닿아 줄임
	var lv_text := tr("MENU_LEVEL").format({"level": lv})
	UiKit.text(ci, lv_text, Vector2(bar.position.x - 12.0, bar.position.y + 14.0), 18,
			UiKit.TEXT, true, 2)
	UiKit.round_rect(ci, bar, Color("ededed"), 8)
	var fill := bar
	fill.size.x = maxf(8.0, bar.size.x * Account.progress_at(total))
	UiKit.round_rect(ci, fill, XP_COL, 8)
	var xp_phase := (bonus-0.35)/0.37
	if xp_phase>0 and xp_phase<1:
		UiKit.round_rect_outline(ci,bar.grow(9),Color.TRANSPARENT,15,5,Color("20a4ff",ResultFx.pulse(xp_phase)))
		ResultFx.Art.sparkle(ci,bar.position+Vector2(13+13*smoothstep(0,1,xp_phase),8),15*ResultFx.pulse(xp_phase),Color("ffe42a"))
	var need := Account.xp_to_next_at(total)
	var count := tr("MENU_LEVEL_MAX") if need <= 0 \
			else "%d / %d XP" % [Account.xp_in_level_at(total), need]
	UiKit.text(ci, count, Vector2(bar.end.x + 12.0, bar.position.y + 14.0), 18, UiKit.TEXT)


## 세로(모바일) 결과창은 그리는 동안만 글자 단계를 켠다 — 인게임 뷰포트는 단계가 꺼져 있어 판 위 숫자·라벨이
## 화면 19~29 px 였다 (2026-12-25 UI/UX 2차). 인게임 HUD 는 그대로다.
func _scoped(f: Callable) -> void:
	if not _up:
		f.call()
		return
	UiKit.tier_scope(true)
	f.call()
	UiKit.tier_scope(false)


func _spacer(h: float) -> Control:
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.custom_minimum_size = Vector2(0.0, h)
	return s


func _make_button(label: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.clip_text = true  # 긴 번역이 카드를 넓히지 않게
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.custom_minimum_size = Vector2(380.0, 110.0)  # 2026-12-25 70 → 110 (화면 120 px, UI/UX 점검)
	if primary:
		UiKit.btn_primary(b, 28)
	else:
		UiKit.btn_card(b, UiKit.GRAY_DEEP, 28)
	return b


## 주 버튼 글자를 로비 팝업과 같은 화면 42 px 로 (12-25 UI/UX 4차 63: 판 위 결과·레벨업 창은 38 px 였다).
## 판 위에서는 글자 단계가 꺼져 있어 잠깐 켜고 UiKit.lift_small 을 부른다 (세로 화면만 — 가로는 그대로).
func _lift_buttons(root: Control) -> void:
	var vp := get_viewport_rect().size
	if vp.y <= vp.x:
		return
	UiKit.tier_scope(true)
	UiKit.lift_small(root)
	UiKit.tier_scope(false)
