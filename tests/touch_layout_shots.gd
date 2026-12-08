extends Node
## 조작 버튼 배치 편집 점검 (docs/systems/touch_layout.md). 인게임 일시정지 → 조작 버튼 배치 화면을 열고
## 마우스(터치 흉내)로 끌어 옮기기 · 크기 바꾸기 · 겹침 막기 · 저장 → 실제 덱에 그대로 서는지,
## 덱(우물 아래) 밖으로 나가지 않는지 본다. 타이틀 설정 줄도 찍는다.
## 실행: godot --path . res://tests/touch_layout_shots.tscn -- --bm-test [--size=1080x2400] [--safe=80,40]
##   → .tmp_shots/touch_layout/*.png, 끝에 ALL TESTS PASSED

const TouchLayout := preload("res://core/scripts/touch_layout.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/touch_layout"

var _fail := 0
var _tag := ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	# 회전·낙하 버튼까지 네 개를 옮겨 보는 시험 — 회전·내리기 없는 지금 휴대폰 판(패드·점프 둘)은 test_no_spin
	GameState.no_spin_rules = "--no-spin" in OS.get_cmdline_user_args()
	var sz := Vector2i(1080, 1920)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--size="):
			var p := a.substr(7).split("x")
			sz = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--safe="):
			var q := a.substr(7).split(",")
			ScreenFit.debug_safe = Vector2(float(q[0]), float(q[1]))
	_tag = "%dx%d" % [sz.x, sz.y]
	_check("--bm-test" in OS.get_cmdline_user_args(), "run with -- --bm-test (sandboxed save)")
	await _fit(sz)
	GameState.touch_layout = {}
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	Sfx.live_mute = true
	_check(not GameState.TOUCH_PICKER, "scheme picker hidden (buttons only)")
	await _game()
	await _title()
	GameState.touch_layout = {}
	GameState.save_game()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _game() -> void:
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await _frames(20)
	var vp: Vector2 = inst.get_viewport_rect().size
	var safe := ScreenFit.safe(inst)
	var touch: Node = inst.get_node("TouchControls")
	for n: String in ["MovePad", "DropButton", "JumpButton"]:
		var c := touch.get_node(n) as Control
		if c.visible:
			_check(c.position.distance_to(TouchLayout.default_rect(n, vp, safe).position) < 1.0,
					"%s default spot unchanged" % n)
	_shot("game_default")
	inst._open_pause()
	await _frames(4)
	var sp: Control = inst.settings_panel
	_check(sp._p_touch.text == tr("SET_TOUCH_LAYOUT_DEFAULT"), "pause row says default layout")
	_shot("pause")
	sp._on_touch_row()
	await _frames(4)
	var ed: Control = sp.get_child(sp.get_child_count() - 1)
	_check(ed.has_method("_finish"), "editor opened from pause")
	_shot("editor_open")
	# 회전을 이동 패드 위 빈 곳(왼쪽 위)으로 끌기
	var r0: Rect2 = ed._rects["RotateButton"]
	await _drag(r0.get_center(), Vector2(250.0, vp.y - safe.y - 410.0))
	var r1: Rect2 = ed._rects["RotateButton"]
	_check(r1.get_center().distance_to(r0.get_center()) > 300.0, "rotate dragged (%s -> %s)" % [r0.position, r1.position])
	_check(TouchLayout.deck_rect(vp, safe).encloses(r1), "rotate stays inside the deck")
	var j1: Rect2 = ed._rects["JumpButton"]
	# 우물 쪽으로 멀리 끌어도 덱 안
	await _drag(j1.get_center(), Vector2(vp.x * 0.5, 200.0))
	_check(TouchLayout.deck_rect(vp, safe).encloses(ed._rects["JumpButton"]), "drag to well is clamped")
	# 낙하를 점프 위로 → 겹치지 않는다
	var d0: Rect2 = ed._rects["DropButton"]
	await _drag(d0.get_center(), (ed._rects["JumpButton"] as Rect2).get_center())
	_check(not ed._shapes_hit("DropButton", ed._rects["DropButton"], "JumpButton", ed._rects["JumpButton"]),
			"drop cannot overlap jump")
	# 크기: 이동 패드 키우기·줄이기
	ed._sel = "MovePad"
	for i in 10:
		ed._rescale(-0.1)
	_check(is_equal_approx(snappedf(ed._scale_of("MovePad"), 0.01), TouchLayout.SCALE_MIN), "pad shrinks to min")
	ed._rescale(0.1)
	ed._sel = "JumpButton"
	ed._rescale(0.1)
	ed._sync()
	await _frames(2)
	_shot("editor_moved")
	var want := {}
	for n: String in TouchLayout.NODES:
		want[n] = ed._rects[n]
	ed._finish(true)
	await _frames(6)
	_check(not GameState.touch_layout.is_empty(), "layout saved")
	_check(sp._p_touch.text == tr("SET_TOUCH_LAYOUT_CUSTOM"), "pause row says custom")
	sp.close()
	await _frames(6)
	for n: String in ["MovePad", "DropButton", "JumpButton", "RotateButton"]:
		var c := touch.get_node(n) as Control
		if not c.visible:
			continue
		var r: Rect2 = want[n]
		if n == "RotateButton" and inst.board.turn and inst.board.block_turn() and not inst.board.aim:
			continue  # 턴 규칙 블록 차례: 회전이 점프 자리로 간다
		_check(Rect2(c.position, c.size).is_equal_approx(r) or c.position.distance_to(r.position) < 1.5,
				"%s placed where saved (%s vs %s)" % [n, c.position, r.position])
		_check(c.position.y >= vp.y - 520.0 - safe.y - 0.5, "%s below the well" % n)
	_shot("game_custom")
	# 극단 저장값도 덱 안으로
	GameState.touch_layout = {"JumpButton": [0.0, 0.0, 1.4], "MovePad": [1.0, 520.0, 1.4]}
	inst._layout_portrait()
	await _frames(2)
	for n: String in ["JumpButton", "MovePad"]:
		var c := touch.get_node(n) as Control
		if c.visible:
			_check(TouchLayout.deck_rect(vp, safe).grow(0.5).encloses(Rect2(c.position, c.size)),
					"%s extreme value kept inside deck" % n)
	# 기본값으로 → 비운다
	GameState.touch_layout = want_layout(want, vp, safe)
	inst._open_pause()
	await _frames(2)
	sp._on_touch_row()
	await _frames(2)
	ed = sp.get_child(sp.get_child_count() - 1)
	ed._reset()
	ed._finish(true)
	await _frames(4)
	_check(GameState.touch_layout.is_empty(), "reset + save clears the layout")
	sp.close()
	inst.queue_free()
	await _frames(4)


func want_layout(rects: Dictionary, vp: Vector2, safe: Vector2) -> Dictionary:
	var out := {}
	for n: String in rects:
		out[n] = TouchLayout.encode(n, rects[n], vp, safe)
	return out


func _title() -> void:
	var title: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	add_child(title)
	await _frames(10)
	if title.get("_splash"):
		title._set_splash(false)
	await _frames(4)
	var sp: Control = title._settings
	sp.open(true)
	await _frames(4)
	_check(sp._touch_row.visible and sp._touch_label.text == tr("SET_TOUCH_LAYOUT_DEFAULT"),
			"title settings row = button layout")
	_shot("title_settings")
	sp._on_touch_row()
	await _frames(4)
	_shot("title_editor")
	var ed: Control = sp.get_child(sp.get_child_count() - 1)
	ed._finish(false)
	await _frames(2)
	sp.close()
	title.queue_free()
	await _frames(4)


func _drag(from: Vector2, to: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = from
	b.global_position = from
	get_viewport().push_input(b, true)
	await _frames(1)
	for i in range(1, 9):
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, i / 8.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(m, true)
		await _frames(1)
	var u := InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = to
	u.global_position = to
	get_viewport().push_input(u, true)
	await _frames(1)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/m_%s_%s.png" % [OUT, name, _tag])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await _frames(6)
