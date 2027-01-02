extends "res://mobile/ui/meadow_settings.gd"
## Portrait pause and confirmation for the shared endless / survival scene.
signal closed
signal touch_scheme_changed
signal quit_requested
signal suspend_requested
signal give_up_requested

const Art := preload("res://mobile/coop/play_art.gd")
const ASK := 10
const RESUMING := 11
var game: Node
var can_suspend := false
var give_up_body := ""
var skin := {}
var age := 0.0
var confirm_after := 0
var remaining := 0.0
var banner: Control

func _ready() -> void:
	super()
	# The co-op HUD is added after PopupLayer at the same canvas depth.
	var layer := get_parent() as CanvasLayer
	var original := layer.layer
	visibility_changed.connect(func():
		layer.layer = original+1 if visible else original
		_web_overlay(is_visible_in_tree()))

func _exit_tree() -> void:
	_web_overlay(false)

func _web_overlay(active: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.documentElement.classList.toggle('play-paused',%s)" % ("true" if active else "false"),true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06133ab8"))

func _fit() -> void:
	if panel.size.y<=0: return
	var vp := ScreenFit.ui_size(self)
	var safe := ScreenFit.safe(self)
	var h := vp.y-safe.x-safe.y
	var k := minf(vp.x/390.0,h/(panel.size.y+24))
	panel.scale = Vector2.ONE*k
	panel.position = Vector2(vp.x/2,safe.x+h/2)-panel.size*k/2

func relayout() -> void:
	_fit()

func open(_title: Variant = false) -> void:
	if visible: return
	skin = GameState.cat_skin(GameState.selected_cat)
	show()
	move_to_front()
	modulate.a = 1
	if game.feedback != null:
		modulate.a = 0
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(self,"modulate:a",1.,0.175)
	_main()

func _gui_input(_e: InputEvent) -> void:
	pass

func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("to_title"):
		close()
	get_viewport().set_input_as_handled()

func close() -> void:
	if not visible: return
	if game._gave_up:
		_finish()
	elif page==LAYOUT:
		editor.close()
	elif page==ASK:
		_main()
	elif page==MAIN:
		_resume()

func _finish() -> void:
	_end_volume()
	hide()
	if page == RESUMING and not game._gave_up and game._count <= 0 and game.feedback != null:
		game.feedback.resume()
	closed.emit()

func _resume() -> void:
	if not visible or page==RESUMING: return
	panel.mouse_filter = MOUSE_FILTER_STOP
	for item in panel.get_children():
		if item is Control: item.mouse_filter = MOUSE_FILTER_IGNORE
	_end_volume()
	banner = null
	page = RESUMING
	remaining = 1.5 if game.solo and game._count<=0 else 0.0
	var t := create_tween()
	t.tween_property(panel,"modulate:a",0.0,0.12)
	t.tween_callback(_start_resume)

func _start_resume() -> void:
	if not visible: return
	if remaining<=0:
		_finish()
		return
	_clear(RESUMING)
	panel.size = Vector2(160,110)
	_fit()
	panel.modulate.a = 1
	banner = _plate(Rect2(0,0,160,110),func(c):
		var center := Vector2(80, 53)
		c.draw_circle(center + Vector2.DOWN * 2, 50, INK)
		c.draw_circle(center, 46, SUN)
		_resume_digit(c, center, maxi(1, ceili(remaining * 2))))


# The ink bounds of 1, 2 and 3 differ from the font line box.
func _resume_digit(c: Control, center: Vector2, digit: int) -> void:
	const PX := 58 * 3
	var ts := TextServerManager.get_primary_interface()
	var font: RID = heading_font.get_rids()[0]
	var glyph := ts.font_get_glyph_index(font, PX, 48 + digit, 0)
	var size_px := Vector2i(PX, 0)
	var bounds := Rect2(ts.font_get_glyph_offset(font, size_px, glyph),
			ts.font_get_glyph_size(font, size_px, glyph))
	c.draw_set_transform(center, 0.0, Vector2.ONE / 3.0)
	c.draw_char(heading_font, -bounds.get_center(), str(digit), PX, INK)
	c.draw_set_transform(Vector2.ZERO)


func _process(dt: float) -> void:
	if not visible: return
	if page==RESUMING:
		if is_instance_valid(banner):
			remaining -= dt
			banner.queue_redraw()
			if remaining<=0: _finish()
	elif page==ASK or (page==MAIN and not game.solo):
		age += dt
		if is_instance_valid(banner): banner.queue_redraw()

func _main(_changed := -1) -> void:
	_clear(MAIN)
	panel.modulate.a = 1
	_sheet(tr("SET_PAUSE_TITLE"),459)
	banner = _plate(Rect2(18,65,318,56),_status)
	_plate(Rect2(18,132,318,174),func(c):
		_box(c,Rect2(0,0,318,174),ICE,18)
		for i in 3:
			var y := 28+55*i
			_sound_icon(c,i+1,Vector2(12,y-13))
			_txt(c,tr(["SET_VOL_BGM","SET_VOL_SFX","SET_VIBRATION"][i]),44,y,68,17)
			if i<2: c.draw_line(Vector2(12,y+27),Vector2(306,y+27),Color("d2e5f9"),1.2))
	for i in [1,2]:
		var track := _plate(Rect2(131,137+55*(i-1),198,46),_track.bind(i))
		track.mouse_filter = MOUSE_FILTER_STOP
		track.gui_input.connect(_volume.bind(track,i))
	for i in 4:
		var k: String = ["SET_VIBRATION_OFF","SET_VIB_LOW","SET_VIB_MID","SET_VIB_HIGH"][i]
		_key(Rect2(118+i*51,252,46,44),tr(k),_vibrate.bind(i),SUN if i==GameState.vibration else WHITE,16)
	_key(Rect2(18,318,318,50),"",_layout,ICE,17,15,func(b,y):
		_gamepad(b,Vector2(27,y))
		_txt(b,_ko("버튼 위치·크기",tr("TL_TITLE")),51,y,140,17)
		_txt(b,_ko("편집","Edit"),215,y,55,16,MUTED,true)
		b.draw_polyline(PackedVector2Array([Vector2(291,y-6),Vector2(297,y),Vector2(291,y+6)]),INK,2,true))
	_actions(false)

func _layout() -> void:
	super()
	editor.done.connect(func(): touch_scheme_changed.emit())

func _actions(ask: bool) -> void:
	var y := panel.size.y-80
	var left := _key(Rect2(18,y,154,55),_ko("포기 확정","Confirm quit") if ask else tr("SET_GIVE_UP"),_confirm_quit if ask else _ask_give_up,GHOST if ask else WHITE,19,16)
	if ask:
		left.disabled = true
		var enable := func():
			if is_instance_valid(left): left.disabled = false
		get_tree().create_timer(0.35).timeout.connect(enable)
	_key(Rect2(182,y,154,55),_ko("계속하기",tr("SET_RESUME")),_resume,SUN,19,16)

func _mode() -> String:
	return _ko("싱글 무한모드","Solo endless") if game.solo else _ko("4인 냥이 서바이벌","4-cat survival")

func _status(c: Control) -> void:
	_box(c,Rect2(0,0,318,56),Color("086df7"),16)
	Art.pause_mark(c,Vector2(29,28),15.5)
	_txt(c,_mode(),54,28,153,17,Color.WHITE)
	var info := _ko("현재 %d층","Floor %d") % game.board.best_height
	if not game.solo:
		var alive := 0
		for cat in game.board.cats:
			if cat.alive: alive += 1
		info = _ko("생존 %d / %d","Alive %d / %d") % [alive,game.board.cats.size()]
	_box(c,Rect2(214,12,94,32),Color.WHITE,12)
	_txt(c,info,217,28,88,16,Color("073890"),true)

func _confirm_quit() -> void:
	if page!=ASK or not visible or Time.get_ticks_msec()<confirm_after: return
	give_up_requested.emit()

func _ask_give_up() -> void:
	_clear(ASK)
	confirm_after = Time.get_ticks_msec()+350
	age = 0
	_sheet(tr("SET_GIVE_UP_ASK_TITLE"),348 if game.solo else 376)
	banner = _plate(Rect2(18,65,318,125),_speech)
	banner.clip_contents = true
	var line := _ko("포기하면 이 판으로 돌아올 수 없어요.","You cannot rejoin this round.")
	var sub := _ko("일반 매칭에서는 평점이 바뀔 수 있어요.","Your rating may change in ranked play.")
	if game.solo:
		line = _ko("부활 없이 결과 화면으로 이동해요.","Go to results without reviving.")
		sub = _ko("도달한 층은 기록에 남아요.","Your floor will be recorded.") if game.board.best_height>0 else _ko("0층에서는 코인과 경험치가 없어요.","No coins or XP on floor 0.")
	elif game.friend:
		sub = _ko("친구전은 평점에 영향을 주지 않아요.","Friend matches do not change ratings.")
	var solo: bool = game.solo
	_plate(Rect2(18,199,318,55 if solo else 83),func(c):
		_txt(c,line,0,14,318,17,INK,true)
		if not solo:
			_txt(c,_ko("순위·층 보상과 카드를 받지 못해요.","No rank or floor rewards or cards."),0,41,318,17,DANGER,true)
		_txt(c,sub,0,40 if solo else 68,318,16,MUTED,true))
	_actions(true)

func _speech(c: Control) -> void:
	_box(c,Rect2(0,0,318,125),Color("078aff"),17)

	var bob := 1.5*sin(age*2.7)
	for p in [Vector2(31,124),Vector2(91,126),Vector2(281,137)]:
		c.draw_circle(p+Vector2(0,bob),39,Color("c0f1ff"))
	c.draw_circle(Vector2(61,188+bob),91,Color.WHITE)
	_box(c,Rect2(0,115,318,13),Color.WHITE,4)
	c.draw_set_transform(Vector2(61,107+bob),0,Vector2(1,0.16))
	c.draw_circle(Vector2.ZERO,36,Color("bfdfff"))
	c.draw_set_transform(Vector2.ZERO)
	_idle_cat(c,Vector2(61,73+bob),65,skin,age)
	_star(c,Vector2(106,22-bob),8)
	_box(c,Rect2(124,27,181,75),Color("076cce"),18)
	_box(c,Rect2(124,23,181,75),Color.WHITE,18)
	c.draw_colored_polygon(PackedVector2Array([Vector2(112,62),Vector2(126,53),Vector2(126,71)]),Color.WHITE)
	_txt(c,_mode(),129,45,171,16,INK,true)
	var summary := _ko("%d층에서 종료","End on floor %d") % game.board.best_height if game.solo else _ko("4위로 정산","Finish in 4th")
	_txt(c,summary,129,74,171,23,DANGER,true)


