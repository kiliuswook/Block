extends "res://tests/mobile_shots.gd"
## UI 연출 띠: 연출마다 8칸을 일정 간격으로 찍어 한 장(가로 8칸)으로 붙인다 (2026-12-25 UI/UX 점검, docs/art/ui_motion.md).
## 실행: godot --path . res://tests/motion_strip.tscn -- --mobile --motion --sizes=1080x1920 --out=res://.tmp_shots/motion
## → <out>/strip_<이름>.png (칸 하나 = 화면 1/4 크기), <out>/strips.txt (이름 · 칸 간격)
## `--motion` 이 없으면 시험 실행은 연출을 건너뛰어(UiMotion.instant) 모든 칸이 같다.

const STEP := 0.035  # 칸 간격 (게임 시간 초) — 열림 0.20 s 가 6칸쯤에 걸친다
const SLOW := 0.1  # 찍는 동안 Engine.time_scale — 화면 읽기가 한 프레임보다 느려 실시간으론 칸이 건너뛴다
const CELLS := 8
var _strip_log: PackedStringArray = []


func _run_all() -> void:
	MailBox.set_local(MAIL_SAMPLE.duplicate(true))  # 우편 버튼·팝업이 서게
	for k in 2:  # 판 전체 데우기 (첫 장면들은 프레임이 길어 연출이 한두 칸에 끝난다)
		await _strip_once("warm", func(i: Node) -> void: _lobby(i),
				func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)), STEP, false)
	await _strip("popup_open_mail", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	await _strip("popup_close_mail", func(i: Node) -> void:
			_lobby(i)
			i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)),
			func(i: Node) -> void: i._mail_pop.close())
	await _strip("overlay_open_nick", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._open_nick_pop())
	await _strip("tab_switch", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._lobby_goto(i.TAB_SHOP, true))
	await _strip("press", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void:
				var b := _big_button(i)
				if b != null:
					if OS.get_cmdline_user_args().has("--dbg"):
						print("DBG press ", b.text, " ", b.get_global_rect(), " meta=", b.has_meta("press_squish"), " sc=", b.scale)
					b.button_down.emit()
					get_tree().create_timer(0.07).timeout.connect(func() -> void:
						if OS.get_cmdline_user_args().has("--dbg"):
							print("DBG up sc=", b.scale, " tw=", b.has_meta("squish_tw"), " conns=", b.button_down.get_connections().size(), " ts=", Engine.time_scale)
						b.button_up.emit()), 0.03)
	await _strip("toast", func(i: Node) -> void: _lobby(i),
			func(i: Node) -> void: i._show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5)), 0.03)
	var f := FileAccess.open("%s/strips.txt" % _out, FileAccess.WRITE)
	f.store_string("\n".join(_strip_log) + "\n")
	f.close()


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


func _lobby(i: Node) -> void:
	i._dismiss_splash()
	i._lobby_goto(i.TAB_BATTLE, false)


func _strip(name: String, setup: Callable, act: Callable, step := STEP) -> void:
	if not _only.is_empty() and not (name in _only):
		return
	await _strip_once(name, setup, act, step, false)  # 데우기 — 첫 연출은 셰이더·글꼴 준비로 프레임이 길어 한 칸에 끝난다
	await _strip_once(name, setup, act, step, true)


func _strip_once(name: String, setup: Callable, act: Callable, step: float, keep: bool) -> void:
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	setup.call(inst)
	for k in 50:
		await get_tree().process_frame
	Engine.time_scale = SLOW
	act.call(inst)
	var frames: Array[Image] = []
	var t0 := Time.get_ticks_usec()
	var at: Array[String] = []
	for c in CELLS:
		var due := t0 + int(c * step / SLOW * 1000000.0)
		while Time.get_ticks_usec() < due:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		at.append("%.0f" % ((Time.get_ticks_usec() - t0) / 1000.0 * SLOW))
		if keep and OS.get_cmdline_user_args().has("--dbg"):
			var mp: Node = inst.get("_mail_pop")
			print("DBG ", name, " ", at[-1], " vis=", mp.visible, " a=", mp.get("_card").modulate.a, " ra=", mp.modulate.a)
		if keep:
			var img := get_viewport().get_texture().get_image()
			img.resize(img.get_width() / 4, img.get_height() / 4, Image.INTERPOLATE_BILINEAR)
			frames.append(img)
	Engine.time_scale = 1.0
	if keep:
		var cw := frames[0].get_width()
		var ch := frames[0].get_height()
		var sheet := Image.create(cw * CELLS + 6 * (CELLS - 1), ch, false, frames[0].get_format())
		sheet.fill(Color.WHITE)
		for c in CELLS:
			sheet.blit_rect(frames[c], Rect2i(0, 0, cw, ch), Vector2i(c * (cw + 6), 0))
		sheet.save_png("%s/strip_%s.png" % [_out, name])
		_strip_log.append("%s\tstep=%.3fs\tms=%s" % [name, step, ",".join(at)])
	inst.queue_free()
	await get_tree().process_frame
