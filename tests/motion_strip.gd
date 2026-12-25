extends "res://tests/mobile_shots.gd"
## UI 연출 띠: 연출마다 8칸을 일정 간격으로 찍어 한 장(가로 8칸)으로 붙인다 (2026-12-25 UI/UX 점검, docs/art/ui_motion.md).
## 실행: godot --path . res://tests/motion_strip.tscn -- --mobile --motion --sizes=1080x1920 --out=res://.tmp_shots/motion
## → <out>/strip_<이름>.png (칸 하나 = 화면 1/4 크기), <out>/strips.txt (이름 · 칸 간격)
## `--motion` 이 없으면 시험 실행은 연출을 건너뛰어(UiMotion.instant) 모든 칸이 같다.

const STEP := 0.035  # 칸 간격 (게임 시간 초) — 열림 0.20 s 가 6칸쯤에 걸친다
const SLOW := 0.1  # 찍는 동안 Engine.time_scale — 화면 읽기가 한 프레임보다 느려 실시간으론 칸이 건너뛴다
const CELLS := 8
const PRE := 2  # 연출 시작 2칸 전부터 찍는다 (2026-12-25 UI/UX 3차)
const CELL_W := 270
var _fresh_title := false  # 타이틀 스플래시부터 찍는 띠
var _cells := CELLS  # 긴 연출은 칸을 더 쓴다 (12-25 4차 48: 타이틀→로비 등)
var _strip_log: PackedStringArray = []


func _run_all() -> void:
	MailBox.set_local(MAIL_SAMPLE.duplicate(true))  # 우편 버튼·팝업이 서게
	for k in 2:  # 판 전체 데우기 (첫 장면들은 프레임이 길어 연출이 한두 칸에 끝난다)
		await _strip_once("warm", func(i: Node) -> void: _lobby(i),
				func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)), STEP, false)
	await _strip("popup_open_mail", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	await _strip("popup_close_mail", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop.close(), STEP,
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	await _strip("overlay_open_nick", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._open_nick_pop())
	await _strip("tab_switch", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._lobby_goto(i.TAB_SHOP, true))
	# 누름: 두 칸(0·35ms)은 누르기 전, 70ms 에 누르고 175ms 에 뗀다 — 누르고 있는 칸·떼고 튕기는 칸이 다 들어간다
	await _strip("press", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void:
				var b: Button = i._battle.start_btn if i._battle != null else _big_button(i)  # 플레이 탭 큰 시작 버튼
				if b == null:
					return
				_press_later(b))
	await _strip("overlay_close_nick", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void:
				var root: Control = i._nick_pop
				(root.get_meta("user_close") as Callable).call(), STEP,
			func(i: Node) -> void: i._open_nick_pop())
	await _strip("toast", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5)), 0.03)
	# 알림 글 퇴장: 1.6초 머문 뒤 0.25초 — 1.55초부터 찍는다
	await _strip("toast_out", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: pass, 0.045,
			func(i: Node) -> void:
				i._show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5))
				await get_tree().create_timer(1.05).timeout)
	# --- 2차 띠 (2026-12-25): 보상 받기 · 목록 등장 · 설정 · 다섯 탭 ---
	await _strip("mail_claim", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop._all.pressed.emit(), 0.16,
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	await _strip("mail_claim_fine", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop._all.pressed.emit(), 0.017,
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	# 4차 47·48: 타이틀 → 로비 꾸꾹이 전환과 그 뒤 자동 출석 창 (전환이 다 끝나고 0.2초 뒤에 떠야 한다)
	_fresh_title = true
	await _strip_n("title_to_lobby_attend", 20, func(i: Node) -> void: GameState.attend_day = "",
			func(i: Node) -> void: i._dismiss_splash(), 0.1)
	_fresh_title = false
	await _strip("mail_list_in", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	await _strip("achv_open", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._open_achv())
	await _strip("attend_stamp", func(i: Node) -> void:
				GameState.attend_day = ""
				_lobby(i),
			func(i: Node) -> void: i._attend_pop.open(), 0.16)
	await _strip("settings_open", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._settings.open())
	await _strip("settings_close", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._settings.close(), STEP,
			func(i: Node) -> void: i._settings.open())
	# --- 3차 띠 (2026-12-25): 뽑기 1회 · 10회 전부 · 캐릭터 업그레이드 ---
	await _strip("gacha_1", func(i: Node) -> void:
				GameState.gold = 99999
				i._dismiss_splash()
				i._lobby_goto(i.TAB_GACHA, false),
			func(i: Node) -> void:
				i._gacha_n[GameState.GACHA_RANDOM] = 1
				i._on_gacha(GameState.GACHA_RANDOM), 0.35)
	await _strip("gacha_10", func(i: Node) -> void:
				GameState.gold = 99999
				i._dismiss_splash()
				i._lobby_goto(i.TAB_GACHA, false),
			func(i: Node) -> void:
				i._gacha_n[GameState.GACHA_RANDOM] = 10
				i._on_gacha(GameState.GACHA_RANDOM), 0.8)
	await _strip("upgrade_cat", func(i: Node) -> void:
				GameState.gold = 99999
				i._dismiss_splash()
				i._lobby_goto(i.TAB_CHARS, false),
			func(i: Node) -> void: i._do_char_upgrade(), 0.2,
			func(i: Node) -> void:  # 데우기 판이 이미 올렸으니 판마다 1단계로 돌려 2단계 몫을 채운다
				var id := GameState.selected_cat
				GameState.cat_levels[id] = 1
				GameState.copies[id] = GameState.copies_for(id, 2, 0)
				i._char_view = id
				i._open_char_pop())
	for t in 5:
		await _strip("tab_%d_%s" % [t, i_kind(t)], func(i: Node) -> void:
					i._dismiss_splash()
					i._lobby_goto((t + 1) % 5, false),
				func(i: Node) -> void: i._lobby_goto(t, true))
	var f := FileAccess.open("%s/strips.txt" % _out, FileAccess.WRITE)
	f.store_string("\n".join(_strip_log) + "\n")
	f.close()


## 띠 시각(느린 시간)으로 70 ms 에 누르고 175 ms 에 뗀다 — 타이머는 데우기 판의 것이 다음 판에 섞여 쓰지 않는다.
func _press_later(b: Button) -> void:
	var t0 := Time.get_ticks_usec()
	var down := false
	while is_instance_valid(b):
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 * SLOW
		if not down and ms >= 70.0:
			down = true
			b.button_down.emit()
		if ms >= 175.0:
			b.button_up.emit()
			return
		await get_tree().process_frame


## 화면에 보이는 가장 큰 글자 버튼 (누름 몸짓 띠용) — 누르지는 않는다(신호만).
func _big_button(i: Node) -> Button:
	var best: Button = null
	var st: Array[Node] = [i]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is Button and (n as Button).is_visible_in_tree() and (n as Button).text != "" \
				and (best == null or (n as Button).size.x > best.size.x) and (n as Button).size.y < 300.0:
			best = n
	return best


func i_kind(t: int) -> String:
	return ["shop", "gacha", "play", "chars", "items"][t]


func _lobby(i: Node) -> void:
	i._dismiss_splash()
	i._lobby_goto(i.TAB_BATTLE, false)


## 칸 수를 바꿔 찍는다 (긴 연출).
func _strip_n(name: String, n: int, setup: Callable, act: Callable, step := STEP, pre := Callable()) -> void:
	_cells = n
	await _strip(name, setup, act, step, pre)
	_cells = CELLS


## pre = 판이 자리 잡은 뒤(50 프레임) 띠 직전에 부른다 — 닫힘 띠는 여기서 팝업을 열어 둔다
## (설정 단계에서 연 팝업은 로비가 처음 그려지며 닫혀 첫 칸부터 비어 있었다, 2026-12-25 2차).
func _strip(name: String, setup: Callable, act: Callable, step := STEP, pre := Callable()) -> void:
	if not _only.is_empty() and not (name in _only):
		return
	await _strip_once(name, setup, act, step, false, pre)  # 데우기 — 첫 연출은 셰이더·글꼴 준비로 프레임이 길어 한 칸에 끝난다
	await _strip_once(name, setup, act, step, true, pre)


func _strip_once(name: String, setup: Callable, act: Callable, step: float, keep: bool,
		pre := Callable()) -> void:
	var scene := load(T) as PackedScene
	if _fresh_title:  # 앱을 막 켠 것처럼 스플래시부터 (static _splash_seen 은 앞 띠에서 켜져 있다)
		load("res://mobile/ui/title_mobile.gd").set("_splash_seen", false)
	var inst: Node = scene.instantiate()
	if _fresh_title:
		inst.set("_splash_seen", false)
	get_tree().root.add_child(inst)
	setup.call(inst)
	for k in 50:
		await get_tree().process_frame
	if pre.is_valid():
		await pre.call(inst)
		for k in 30:  # 열림 연출(0.2초)이 다 끝나게
			await get_tree().process_frame
	Engine.time_scale = SLOW
	var frames: Array[Image] = []
	var tstart := Time.get_ticks_usec()
	var t0 := tstart + int(PRE * step / SLOW * 1000000.0)  # 연출 시작 — 앞 PRE 칸은 시작 전 (3차, 칸 ms 는 음수)
	var acted := false
	var at: Array[String] = []
	var last := tstart
	var worst := 0.0  # 띠 동안 가장 긴 프레임(실제 ms) — 끊김 확인용
	for c in _cells + PRE:
		if c == PRE and not acted:
			acted = true
			t0 = Time.get_ticks_usec()
			act.call(inst)
		var due := t0 + int((c - PRE) * step / SLOW * 1000000.0)
		while Time.get_ticks_usec() < due:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
		await RenderingServer.frame_post_draw
		at.append("%.0f" % ((Time.get_ticks_usec() - t0) / 1000.0 * SLOW))
		if keep and OS.get_cmdline_user_args().has("--dbg"):
			var sb: Button = inst._battle.start_btn
			print("DBG ", name, " ", at[-1], " sc=", sb.scale, " mod=", sb.self_modulate, " pos=", sb.global_position, " sz=", sb.size)
		if keep:
			var img := get_viewport().get_texture().get_image()
			img.resize(CELL_W, roundi(img.get_height() * float(CELL_W) / img.get_width()), Image.INTERPOLATE_BILINEAR)  # 칸 폭 270 px (창 크기와 상관없이)
			frames.append(img)
		last = Time.get_ticks_usec()  # 찍는 데 든 시간은 빼고 잰다
	Engine.time_scale = 1.0
	if keep:
		var cw := frames[0].get_width()
		var ch := frames[0].get_height()
		var nf := frames.size()
		var sheet := Image.create(cw * nf + 6 * (nf - 1), ch, false, frames[0].get_format())
		sheet.fill(Color.WHITE)
		for c in nf:
			sheet.blit_rect(frames[c], Rect2i(0, 0, cw, ch), Vector2i(c * (cw + 6), 0))
		sheet.save_png("%s/strip_%s.png" % [_out, name])
		_strip_log.append("%s\tstep=%.3fs\tms=%s\tworst_frame=%.1fms" % [name, step, ",".join(at), worst])
	inst.queue_free()
	await get_tree().process_frame
