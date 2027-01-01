extends "res://mobile/ui/meadow_buttons.gd"

const Coupon := preload("res://core/scripts/coupon_popup.gd")
const Controls := preload("res://mobile/ui/meadow_controls.gd")
const VOLUMES := ["master","bgm","sfx"]
const NAMES := ["SET_VOL_MASTER","SET_VOL_BGM","SET_VOL_SFX"]
enum { MAIN, LANGUAGE, COUPON, RECEIVED, RESET, LAYOUT }
var page := MAIN
var mail: Control
var editor: Control
var lock := false
var mascot: Control
var bounce := 0.0
var rhythm := 0.0
var slider := -1
var _tracks: Array[Control] = []
var _grip := [0.0,0.0,0.0]
var _picked_language := ""
var field: LineEdit
var submit: Button
var hint: Control
var msg := ""
var checked := false
var flight: Control
var elapsed := 0.0

func in_practice() -> bool:
	return page==LAYOUT

func open(target: Variant) -> void:
	mail = target
	show()
	_main()

func _clear(next: int) -> void:
	_end_volume()
	_tracks.clear()
	_grip.fill(0.0)
	page = next
	mascot = null
	field = null
	if is_instance_valid(flight):
		flight.queue_free()
	flight = null
	for child in panel.get_children():
		child.queue_free()

func close() -> void:
	if lock: return
	if page==LAYOUT:
		editor.close()
	elif page==MAIN:
		_end_volume()
		dialog.dismiss(hide)
	else:
		_main()

func _process(dt: float) -> void:
	if not visible: return
	for i in _tracks.size():
		var active := slider==i and not M.Motion._skip()
		var amount := move_toward(float(_grip[i]),1.0 if active else 0.0,dt/(0.09 if active else 0.165))
		if amount!=_grip[i]:
			_grip[i] = amount
			_tracks[i].queue_redraw()
	if mascot and (slider>=0 or bounce>0):
		rhythm += dt
		bounce = 0.55 if slider>=0 else maxf(0,bounce-dt)
		mascot.queue_redraw()
	if flight and elapsed<1.3:
		elapsed += dt
		flight.queue_redraw()

func _selection(b: Button) -> void:
	if M.Motion._skip(): return
	_flash_check(b.position+Vector2(b.size.x-2,1))
	var tw := b.create_tween()
	tw.tween_method(func(u: float):
		b.set_meta("selection_zoom",1.0+0.095*sin(PI*u))
		b.queue_redraw(),0.0,1.0,0.27)

func _main(changed := -1) -> void:
	_clear(MAIN)
	var has_coupon := Coupon.shown()
	var h := 716 if has_coupon else 659
	_sheet(tr("SET_TITLE"),h)
	mascot = _plate(Rect2(18,65,318,87),_header)
	_plate(Rect2(18,162,318,227),func(c):
		_box(c,Rect2(0,0,318,227),ICE,18)
		for i in 3:
			var y := 29+54*i
			c.draw_line(Vector2(12,y+27),Vector2(306,y+27),Color("d2e5f9"),1.2)
			_sound_icon(c,i,Vector2(12,y-13))
			_txt(c,tr(NAMES[i]),45,y,67,17)
		_sound_icon(c,3,Vector2(12,183))
		_txt(c,tr("SET_VIBRATION"),45,196,48,17))
	for i in 3:
		var track := _plate(Rect2(131,168+54*i,198,46),_track.bind(i))
		_tracks.append(track)
		track.mouse_filter = MOUSE_FILTER_STOP
		track.gui_input.connect(_volume.bind(track,i))
	for i in 4:
		var name_key: String = ["SET_VIBRATION_OFF","SET_VIB_LOW","SET_VIB_MID","SET_VIB_HIGH"][i]
		var option := _key(Rect2(117+i*50,337,45,42),tr(name_key),_vibrate.bind(i),SUN if i==GameState.vibration else WHITE,16)
		if i==changed: _selection(option)
	var actions := [_language.bind(TranslationServer.get_locale()),_layout,_coupon]
	var labels := [tr("SET_LANGUAGE"),_ko("버튼 위치·크기",tr("TL_TITLE")),tr("SET_COUPON")]
	var right := [_native(TranslationServer.get_locale()),_ko("편집","Edit"),""]
	for i in (3 if has_coupon else 2):
		_key(Rect2(18,402+i*57,318,50),"",actions[i],ICE,17,15,func(b,y):
			var p := Vector2(27,y)
			if i==0:
				b.draw_circle(p,10,CYAN)
				b.draw_circle(p,10,INK,false,1.8,true)
				b.draw_line(p-Vector2(10,0),p+Vector2(10,0),INK,1.7)
				for j in [-1,1]:
					b.draw_arc(p+Vector2(11*j,0),15,PI*(0.75 if j==1 else -0.25),PI*(1.25 if j==1 else 0.25),16,INK,1.5,true)
			elif i==1: _gamepad(b,p)
			else: _picture(b,"art_ticket.png",Rect2(14,y-13,26,26))
			_txt(b,labels[i],51,y,124,17)
			_txt(b,right[i],177,y,101,16,MUTED,true)
			b.draw_polyline(PackedVector2Array([Vector2(291,y-6),Vector2(297,y),Vector2(291,y+6)]),INK,2,true))
	_plate(Rect2(23,h-128,128,36),func(c):
		_txt(c,"v"+str(ProjectSettings.get_setting("application/config/version","")),0,18,122,14,MUTED))
	_key(Rect2(236,h-129,100,37),_ko("게임 초기화","Reset game"),_reset_page,GHOST,14,12)
	_footer(tr("SET_CLOSE"),close)

func _header(c: Control) -> void:
	_sky(c)
	for side in 2:
		var cloud := PackedVector2Array()
		for i in 17:
			var v := i*PI/32.0
			var x := 18-18*cos(v)
			cloud.append(Vector2(x if side==0 else 318-x,69+18*sin(v)))
		for i in 17:
			var v := i*PI/32.0
			var x := 34*cos(v)
			cloud.append(Vector2(x if side==0 else 318-x,87-24*sin(v)))
		c.draw_colored_polygon(cloud,Color("c8f2ff"))
	var lift := absf(sin(rhythm*13))*minf(1,bounce*5)*5
	var wave := sin(rhythm*7)*minf(1,bounce*5)
	var p := Vector2(55,38-lift*0.48+wave*2)
	c.draw_arc(p,26,PI,TAU,40,INK,9,true)
	c.draw_arc(p,26,PI,TAU,40,Color("ff7f9d"),4.8,true)
	Player.paint_cat(c,p+Vector2(0,18),44,0,true,false,GameState.cat_skin(GameState.selected_cat))
	for d in [-1,1]:
		var q := p+Vector2(d*26,10)
		_box(c,Rect2(q-Vector2(7,13),Vector2(14,26)),Color("ff82b1"),7,2)
		_box(c,Rect2(q+Vector2(-3+2*d,-8),Vector2(6,16)),Color("efffff"),3)
		var k := Vector2(55+41*d,24+9*d+wave*3)
		c.draw_circle(k,4,SUN)
		c.draw_line(k+Vector2(3,0),k+Vector2(3,-12),SUN,3,true)
		c.draw_line(k+Vector2(2,-12),k+Vector2(9,-10),SUN,3,true)
	_box(c,Rect2(110,13,195,64),Color("f5fcff"),15)
	_txt(c,_ko("소리와 진동","Sound & vibration"),123,33,171,20)
	_txt(c,_ko("바꾸면 바로 저장돼요","Changes save automatically"),123,58,171,15,MUTED)

func _track(c: Control,i: int) -> void:
	var v := Sfx.get_volume(VOLUMES[i])
	_box(c,Rect2(6,16,137,14),Color("cddff3"),7,2)
	_box(c,Rect2(8,18,10+113*v,10),CYAN,5)
	var p := Vector2(18+113*v,23)
	var hold := smoothstep(0.0,1.0,float(_grip[i]))
	if hold>0:
		c.draw_circle(p,17,Color("00bad7",hold),false,2,true)
		var zoom := 1.0+0.19*hold
		c.draw_set_transform(p*(1.0-zoom),0,Vector2.ONE*zoom)
	c.draw_circle(p,12,INK,true,-1,true)
	c.draw_circle(p,10,Color("ffa400"),true,-1,true)
	c.draw_circle(p-Vector2(0,1.6),9.3,SUN,true,-1,true)
	c.draw_circle(p-Vector2(3,5),2,Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)
	_txt(c,"%d%%"%roundi(v*100),151,23,44,16,MUTED,true)

func _volume(e: InputEvent,c: Control,i: int) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if not e.pressed:
			_end_volume()
			return
		slider = i
		rhythm = 0
	elif not e is InputEventMouseMotion: return
	if slider!=i: return
	var value := snappedf(clampf((e.position.x-18)/113.0,0,1),0.01)
	Sfx.set_volume(VOLUMES[i],value,false)
	bounce = 0.55
	c.queue_redraw()

func _notification(what: int) -> void:
	# The OS may swallow the release when switching apps during a drag.
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_end_volume(false)

func _end_volume(preview_sound := true) -> void:
	if slider<0: return
	GameState.save_game()
	if preview_sound and slider==2: Sfx.play("jump")
	slider = -1

func _vibrate(i: int) -> void:
	var changed := i!=GameState.vibration
	GameState.vibration = i
	GameState.save_game()
	GameState.haptic(1.0,0.035*i)
	_main(i if changed else -1)

func _language(code: String) -> void:
	var changed := page==LANGUAGE and _picked_language!=code
	_picked_language = code
	_clear(LANGUAGE)
	var current := TranslationServer.get_locale()
	_sheet(_ko("언어 선택",tr("SET_LANGUAGE")),606)
	var codes := I18n.codes()
	for i in codes.size():
		var k := codes[i]
		var picked := k==code
		var native := _native(k)
		var label := ("✓  " if picked else "")+native
		var option := _key(Rect2(18+i%2*163,66+floori(i/2.0)*58,155,49),label,_language.bind(k),SUN if picked else ICE,16)
		if picked and changed: _selection(option)
	_plate(Rect2(18,476,318,41),func(c):
		var s := _native(current)
		_txt(c,(_ko("현재 언어 · ","Current · ")+s) if current==code else s+"   →   "+_native(code),0,21,318,19,INK,true))
	_pair(tr("SET_APPLY"),_apply.bind(code)).disabled = code==current

func _apply(code: String) -> void:
	I18n.apply(code)
	GameState.save_game()
	get_tree().reload_current_scene()

func _layout() -> void:
	if page!=MAIN or not visible or dialog.closing: return
	_clear(LAYOUT)
	panel.hide()
	editor = Controls.new()
	add_child(editor)
	editor.done.connect(func():
		var saved := bool(editor.saved)
		editor.queue_free()
		panel.show()
		_main()
		if saved and not M.Motion._skip():
			var note := _plate(Rect2(64,464,225,40),func(c):
				_box(c,Rect2(0,0,225,40),INK,18)
				_txt(c,_ko("✓  배치 저장 완료","✓  Layout saved"),4,20,217,17,Color.WHITE,true))
			note.modulate.a = 0
			var tw := note.create_tween()
			tw.tween_property(note,"modulate:a",1.0,0.09)
			tw.tween_interval(0.47)
			tw.tween_property(note,"modulate:a",0.0,0.20)
			tw.tween_callback(note.queue_free))

func _reset_page() -> void:
	_clear(RESET)
	checked = false
	_sheet(_ko("게임 초기화","Reset game"),421)
	_plate(Rect2(18,64,318,188),func(c):
		var tri := PackedVector2Array([Vector2(159,5),Vector2(194,65),Vector2(124,65),Vector2(159,5)])
		c.draw_colored_polygon(tri,SUN)
		c.draw_polyline(tri,INK,3,true)
		_txt(c,"!",131,42,56,39,INK,true)
		_txt(c,_ko("게임을 초기화할까요?","Reset all progress?"),0,95,318,21,INK,true)
		_box(c,Rect2(0,122,318,80),Color("fff0e6"),16)
		_txt(c,_ko("게임 기록과 보유 재화, 해금 내역이","All progress, currency and unlocks"),6,149,306,16,DANGER,true)
		_txt(c,_ko("모두 삭제되며 되돌릴 수 없어요.","will be permanently deleted."),6,174,306,16,DANGER,true))
	submit = _pair(_ko("초기화","Reset"),_wipe,WARN)
	submit.disabled = true
	var checkbox := _hit(Rect2(18,277,318,48),_confirm)
	checkbox.draw.connect(func():
		var dy := 2.7*M.press_depth(checkbox)
		_box(checkbox,Rect2(48,11+dy,26,26-dy),Color("b3cfed"),7,2)
		_box(checkbox,Rect2(50,13+dy,22,19),CYAN if checked else WHITE,5)
		if checked: _txt(checkbox,"✓",48,22+dy,26,18,INK,true)
		_txt(checkbox,_ko("삭제할 내용을 확인했어요","I understand this is permanent"),83,23,211,16))

func _confirm() -> void:
	if lock: return
	checked = not checked
	submit.disabled = not checked
	for c in panel.get_children(): c.queue_redraw()

func _wipe() -> void:
	if lock or not checked or page!=RESET: return
	lock = true
	for c in panel.get_children():
		if c is Button: c.disabled = true
	_plate(Rect2(18,274,318,54),func(c):
		_box(c,Rect2(0,0,318,54),WHITE)
		_txt(c,tr("SET_RESETTING"),0,27,318,17,INK,true))
	await Ranks.wipe_mine()
	GameState.reset_all()
	Replays.clear_all()
	get_tree().reload_current_scene()

func _coupon() -> void:
	_clear(COUPON)
	_sheet(tr("SET_COUPON"),457)
	_plate(Rect2(18,65,318,140),func(c):
		_sky(c)
		_picture(c,"sky_coupon.png",Rect2(111,22,96,96))
		_star(c,Vector2(52,57),10)
		_star(c,Vector2(257,97),10)
		_txt(c,_ko("쿠폰 코드를 입력해 주세요.","Enter your coupon code."),0,165,318,16,MUTED,true)
		_txt(c,_ko("등록한 보상은 우편함으로 보내 드려요.","Rewards will arrive in your mailbox."),0,189,318,16,MUTED,true))
	field = LineEdit.new()
	field.max_length = Coupon.CODE_MAX
	field.placeholder_text = tr("COUPON_PLACEHOLDER")
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.position = Vector2(18,277)
	field.scale = Vector2.ONE/3
	field.size = Vector2(954,165)
	var sb := StyleBoxFlat.new()
	sb.bg_color = ICE
	sb.border_color = INK
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(42)
	field.add_theme_stylebox_override("normal",sb)
	field.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	field.add_theme_font_override("font",profile_font)
	field.add_theme_font_size_override("font_size",63)
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("caret_color",INK)
	field.add_theme_color_override("font_placeholder_color",MUTED)
	panel.add_child(field)
	msg = ""
	hint = _plate(Rect2(18,334,318,40),func(c):
		var text := msg if msg!="" else _ko("영문과 숫자 4~16자","4–16 letters or digits")
		_txt(c,text,0,20,318,15,MUTED if msg=="" or lock else DANGER,true))
	submit = _footer(_ko("쿠폰 등록",tr("COUPON_SUBMIT")),_redeem)
	submit.disabled = true
	field.text_changed.connect(func(s):
		if lock: return
		submit.disabled = not Coupon.well_formed(Coupon.norm(s))
		msg = tr("COUPON_BAD_FORMAT") if submit.disabled and s!="" else ""
		hint.queue_redraw())
	field.text_submitted.connect(func(_s): _redeem.call_deferred())

func _redeem() -> void:
	if lock or page!=COUPON or submit.disabled: return
	var code := Coupon.norm(field.text)
	if not Coupon.well_formed(code): return
	lock = true
	submit.disabled = true
	field.release_focus()
	field.editable = false
	msg = tr("COUPON_WORKING")
	hint.queue_redraw()
	var result := await Cloud.redeem_coupon(code)
	if not is_inside_tree(): return
	lock = false
	if result!="ok":
		msg = tr(Coupon.MSG.get(result,"COUPON_NET"))
		field.editable = true
		submit.disabled = false
		hint.queue_redraw()
		Sfx.play("error")
		return
	Sfx.play("record")
	_clear(RECEIVED)
	_sheet(_ko("쿠폰 등록 완료","Coupon redeemed"),365)
	_plate(Rect2(18,65,318,140),func(c):
		_sky(c)
		_picture(c,"sky_letter.png",Rect2(109,20,100,100))
		_txt(c,_ko("보상을 우편함으로 보냈어요.","Rewards sent to your mailbox."),0,166,318,17,INK,true)
		_txt(c,_ko("로비 상단의 편지 버튼에서 확인하세요.","Tap the mail icon in the lobby."),0,192,318,16,MUTED,true))
	_footer(tr("UI_OK"),close)
	if not is_instance_valid(mail): return
	elapsed = 0
	flight = Control.new()
	flight.mouse_filter = MOUSE_FILTER_IGNORE
	flight.draw.connect(_fly)
	add_child(flight)

func _fly() -> void:
	var t := smoothstep(0.1,0.98,elapsed)
	if t>=1 or not is_instance_valid(mail): return
	var target := mail.get_global_rect().get_center()-global_position
	var start := panel.position+Vector2(177,135)*panel.scale
	var p := start.lerp(target,t)+Vector2(-63,-24)*panel.scale*sin(t*PI)
	var r := lerpf(33,14,t)*panel.scale.x
	_picture(flight,"art_mail.png",Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r))
	_star(flight,p+Vector2(r,r),r*0.24)
func _native(code: String) -> String:
	return "中文 (CN)" if code=="zh_CN" else I18n.native_name(code)

func _sound_icon(c: Control,i: int,p: Vector2) -> void:
	c.draw_set_transform(p)
	match i:
		2:
			_picture(c,"art_sfx.png",Rect2(0,0,26,26))
		0:
			var shape := PackedVector2Array([Vector2(3,9),Vector2(8,9),Vector2(15,3),Vector2(15,23),Vector2(8,17),Vector2(3,17),Vector2(3,9)])
			for r in [6,10]:
				c.draw_arc(Vector2(14,13),r,-0.76,0.76,10,INK,1.8,true)
			c.draw_colored_polygon(shape,CYAN)
			c.draw_polyline(shape,INK,1.8,true)
		1:
			var path := PackedVector2Array([Vector2(10,19),Vector2(10,7),Vector2(21,4),Vector2(21,16)])
			c.draw_polyline(path,INK,2.4,true)
			c.draw_line(Vector2(10,10),Vector2(21,7),INK,2)
			for pos in [Vector2(7,19),Vector2(18,16)]:
				c.draw_circle(pos,4,INK)
				c.draw_circle(pos,2.5,Color("c394fa"))
		3:
			_box(c,Rect2(7,3,12,20),Color("63e5c3"),4,2)
			c.draw_circle(Vector2(13,19),1.2,INK)
			for d in [-1,1]:
				var x := 13+10*int(d)
				c.draw_polyline(PackedVector2Array([Vector2(x,7),Vector2(x-2,11),Vector2(x+1,15),Vector2(x,18)]),INK,1.8,true)
	c.draw_set_transform(Vector2.ZERO)
