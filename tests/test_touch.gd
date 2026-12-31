extends Node
## 터치 컨트롤 회귀 테스트: 화면 터치 → 액션 상태 → 게임 반응.
## 이동 패드 슬라이드(왼→오른), 멀티터치(이동 + 점프), 일시정지 버튼(⏸ → 설정 패널),
## 한 손가락 제스처(touch_gesture.gd) 판정.

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	# 이 파일은 회전·내리기가 있던 예전 조작(덱의 회전·낙하 버튼)을 본다 — 지금 휴대폰 조작은 test_no_spin
	GameState.no_spin_rules = false
	GameState.mode = GameState.MODE_ENDLESS
	GameState.touch_scheme = GameState.TOUCH_BUTTONS  # 세이브에 남은 값과 상관없이 버튼부터
	GameState.simple_rules = false  # 이 파일은 기존 규칙의 조작을 본다 (간편 규칙은 test_simple)
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	var tc: CanvasLayer = inst.get_node("TouchControls")
	tc.visible = true
	await _frames(3)
	var pad: Control = tc.get_node("MovePad")
	var jump: Control = tc.get_node("JumpButton")
	var pause: Control = tc.get_node("MenuButton")
	var pr := pad.get_global_rect()
	# 왼쪽 반 누르기
	_touch(0, true, pr.position + Vector2(pr.size.x * 0.25, pr.size.y * 0.5))
	await _frames(2)
	_check("pad left pressed", Input.is_action_pressed("move_left"))
	_check("pad right not pressed", not Input.is_action_pressed("move_right"))
	# 떼지 않고 오른쪽 반으로 미끄러지기
	_drag(0, pr.position + Vector2(pr.size.x * 0.75, pr.size.y * 0.5))
	await _frames(2)
	_check("slide releases left", not Input.is_action_pressed("move_left"))
	_check("slide presses right", Input.is_action_pressed("move_right"))
	# 패드 밖으로 흘러도 붙잡는다
	_drag(0, pr.position + Vector2(pr.size.x * 0.75, pr.size.y + 120.0))
	await _frames(2)
	_check("drift outside keeps right", Input.is_action_pressed("move_right"))
	# 두 번째 손가락으로 점프 (멀티터치)
	_touch(1, true, jump.get_global_rect().get_center())
	await _frames(2)
	_check("jump pressed with pad held", Input.is_action_pressed("jump"))
	_check("pad still held", Input.is_action_pressed("move_right"))
	_check("jump button tracks finger", jump.touch_index == 1)
	_touch(1, false, jump.get_global_rect().get_center())
	_touch(0, false, pr.position)
	await _frames(2)
	_check("all released", not Input.is_action_pressed("jump") and not Input.is_action_pressed("move_right"))
	# 원형 버튼: 모서리 바깥은 안 눌린다
	_touch(2, true, jump.get_global_rect().position + Vector2(4.0, 4.0))
	await _frames(2)
	_check("circle corner misses", jump.touch_index == -1)
	_touch(2, false, jump.get_global_rect().position)
	await _frames(2)
	# ⏸ → 일시정지 패널
	_touch(3, true, pause.get_global_rect().get_center())
	await _frames(2)
	_touch(3, false, pause.get_global_rect().get_center())
	await _frames(2)
	_check("pause opens settings", inst.get_node("Board").is_paused and inst.settings_panel.visible)
	# 세로 일시정지는 설정 카드 + [계속하기][타이틀로 나가기][포기하기] (2026-12-07, run_suspend.md)
	_check("pause panel shows exit + give up", inst.settings_panel._pause_card.visible
			and inst.settings_panel._p_exit.visible and inst.settings_panel._p_give_up.visible)
	inst.queue_free()
	await _frames(2)
	await _test_gesture()
	await _test_pad()
	await _test_column()
	await _test_halves()
	await _test_mouse_and_switch()
	if _fails == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % _fails)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), _fails)


# --- 한 손가락 제스처 ------------------------------------------------------------

var _g: Control
var _log: Array[String] = []  # 판정된 제스처
var _seen := {}  # 게임이 물리 프레임에서 실제로 본 "방금 눌림" 횟수
var _base := Vector2.ZERO
var _at := Vector2.ZERO


func _physics_process(_delta: float) -> void:
	for a: String in ["jump", "soft_drop", "rotate_cw", "dash", "move_left", "move_right"]:
		if Input.is_action_just_pressed(a):
			_seen[a] = int(_seen.get(a, 0)) + 1


func _test_gesture() -> void:
	GameState.touch_scheme = GameState.TOUCH_GESTURE
	GameState.touch_games = {}
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	var tc: CanvasLayer = inst.get_node("TouchControls")
	tc.visible = true
	await _frames(3)
	_g = tc.get_node("GesturePad")
	_g.fired.connect(func(a: String, _d: int) -> void: _log.append(a))
	var board: Node = inst.get_node("Board")
	_check("gesture hides pad and buttons", not tc.get_node("MovePad").visible
			and not tc.get_node("JumpButton").visible and not tc.get_node("RotateButton").visible
			and not tc.get_node("DropButton").visible)
	_check("gate open while playing", _g.gate.call())
	# 시험이 길어 판 도중에 냥이가 죽는다 — 일시정지만 보고 막는다.
	_g.gate = func() -> bool: return not board.is_paused
	_check("gesture hint on first games", _g.show_hint)
	_base = _g.get_global_rect().get_center()
	# 천천히 밀기 → 이동, 되밀기 → 방향 전환
	await _start()
	await _path([Vector2(20, 0)], 0.1)
	_check("inside deadzone: no move", not Input.is_action_pressed("move_right"))
	await _path([Vector2(50, 0)], 0.1)
	_check("slide right moves right", Input.is_action_pressed("move_right"))
	await _path([Vector2(160, 0)], 0.3)
	await _path([Vector2(40, 0)], 0.3)
	_check("slide back flips to left", Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right"))
	await _path([Vector2(40, -900)], 1.6)
	_check("finger outside deck keeps moving", Input.is_action_pressed("move_left"))
	await _lift()
	_check("lift releases move", not Input.is_action_pressed("move_left"))
	_expect("slow slide fires nothing", [])
	# 위로 튕기기
	_seen.clear()
	await _start()
	await _path([Vector2(0, -130)], 0.1)
	await _lift()
	_expect("flick up = one jump", ["jump"])
	_check("game saw one jump press", int(_seen.get("jump", 0)) == 1)
	_check("jump released", not Input.is_action_pressed("jump"))
	# 아주 길게 튕겨도 한 번
	await _start()
	await _path([Vector2(0, -330)], 0.2)
	await _lift()
	_expect("long flick = one jump", ["jump"])
	# 떼지 않고 튕기기 → 되돌리기 → 튕기기 (빠르게 되돌려도 낙하가 아니다)
	_seen.clear()
	await _start()
	await _path([Vector2(0, -130), Vector2(0, 0), Vector2(0, -130)], 0.1)
	await _lift()
	_expect("two flicks in one touch = two jumps", ["jump", "jump"])
	_check("game saw two jump presses", int(_seen.get("jump", 0)) == 2)
	# 되돌리지 않고 멈칫했다가 위로 또
	await _start()
	await _path([Vector2(0, -110)], 0.09)
	await _hold(0.2)
	await _path([Vector2(0, -230)], 0.09)
	await _lift()
	_expect("pause then flick again = two jumps", ["jump", "jump"])
	# 달리면서 튕기기: 방향이 유지된다
	await _start()
	await _path([Vector2(60, 0)], 0.3)
	await _path([Vector2(20, -120)], 0.1)
	_check("running flick keeps direction", Input.is_action_pressed("move_right"))
	await _lift()
	_expect("running flick jumps", ["jump"])
	# 제자리 튕기기에서 엄지 호(옆으로 흐름)는 이동이 아니다
	_seen.clear()
	await _start()
	await _path([Vector2(-10, -40), Vector2(-45, -130)], 0.05)
	_check("flick arc does not walk", not _seen.has("move_left"))
	await _lift()
	_expect("arc flick jumps", ["jump"])
	# 래치: 밀던 방향은 조금 되돌아오거나 떨려도 이어진다
	_seen.clear()
	await _start()
	await _path([Vector2(40, 0), Vector2(20, 0), Vector2(36, 10), Vector2(14, -6)], 0.15)
	_check("small drift back keeps moving", Input.is_action_pressed("move_right"))
	_check("drift does not re-press", int(_seen.get("move_right", 0)) == 1)
	await _path([Vector2(3, 0)], 0.1)
	_check("clear pull back stops", not Input.is_action_pressed("move_right")
			and not Input.is_action_pressed("move_left"))
	await _path([Vector2(-28, 0)], 0.2)
	_check("pull back further reverses", Input.is_action_pressed("move_left"))
	await _path([Vector2(10, 0)], 0.2)
	_check("stop again from the left", not Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right"))
	await _lift()
	# 달리면서 튕기기 여러 번 + 천천히 되돌리기: 이동이 한 번도 안 끊긴다
	_seen.clear()
	await _start()
	await _path([Vector2(-60, 0)], 0.3)
	for i in 3:
		await _path([Vector2(-20, -130)], 0.1)
		await _path([Vector2(-60, 0)], 0.35)
	_check("running jumps never drop the run", Input.is_action_pressed("move_left")
			and int(_seen.get("move_left", 0)) == 1)
	_expect("three running flicks", ["jump", "jump", "jump"])
	await _path([Vector2(-70, 180)], 0.9)
	_check("slow vertical drag keeps the run", Input.is_action_pressed("move_left"))
	await _lift()
	# 비스듬히 천천히 밀어도 움직인다 (예전에는 세로로 친 몫이 이동을 먹었다)
	await _start()
	await _path([Vector2(40, -60)], 0.4)
	_check("slow steep diagonal still moves", Input.is_action_pressed("move_right"))
	await _lift()
	_expect("slow steep diagonal fires nothing", [])
	# 빠른 비스듬한 튕기기: 옆으로 충분히 갔으면 이동도 한다
	await _start()
	await _path([Vector2(75, -130)], 0.12)
	_check("committed diagonal flick moves", Input.is_action_pressed("move_right"))
	await _lift()
	_expect("committed diagonal flick jumps", ["jump"])
	# 숨긴 패드·버튼은 터치를 받지 않는다 (옛 자리 위를 지나도 반대 방향·점프가 안 눌린다)
	var old: Dictionary = {}
	for path: String in ["MovePad", "JumpButton", "RotateButton", "DropButton"]:
		old[path] = (tc.get_node(path) as Control).get_global_rect().get_center()
	for path: String in old:
		_seen.clear()
		_touch(2, true, old[path])
		await _frames(3)
		_check("hidden %s ignores touch" % path, _seen.is_empty())
		_g.test_now += 1.0
		_touch(2, false, old[path])
		await _frames(8)
	_seen.clear()
	_g.test_now += 1.0
	_touch(0, true, Vector2(500.0, _base.y + 40.0))
	_at = Vector2(500.0, _base.y + 40.0) - _base
	await _path([Vector2(60.0, _base.y + 40.0) - _base], 1.0)
	_check("sliding across old pad only goes left", Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right") and not _seen.has("move_right"))
	await _lift()
	_log.clear()
	# 다른 손가락이 가만히 닿아 있어도 미는 손가락이 이동한다
	_touch(1, true, _base + Vector2(-300, 60))
	await _start()
	await _path([Vector2(50, 0)], 0.2)
	_check("resting finger does not block move", Input.is_action_pressed("move_right"))
	_touch(1, false, _base + Vector2(-300, 60))
	await _frames(2)
	_check("lifting the resting finger keeps move", Input.is_action_pressed("move_right"))
	await _lift()
	_log.clear()
	# 덱 바로 위에서 시작해 미끄러져 들어온 손가락
	_touch(0, true, Vector2(_base.x, _g.global_position.y - 30.0))
	await _frames(1)
	_g.test_now += 1.0
	_at = Vector2.ZERO
	_drag(0, _base)
	await _path([Vector2(40, 0)], 0.2)
	_check("slid-in finger moves", Input.is_action_pressed("move_right"))
	await _lift()
	_log.clear()
	# PC 마우스: 왼쪽 버튼 끌기 = 손가락. 터치가 흉내 낸 마우스는 무시한다
	_log.clear()
	_seen.clear()
	_g.test_now += 1.0
	_mouse_btn(true, _base)
	await _frames(1)
	for i in 4:
		_g.test_now += 0.05
		_mouse_move(_base + Vector2(15.0 * (i + 1), 0.0), true)
		await _frames(1)
	_check("mouse drag moves", Input.is_action_pressed("move_right"))
	for i in 6:
		_g.test_now += 1.0 / 60.0
		_mouse_move(_base + Vector2(60.0, -22.0 * (i + 1)), true)
		await _frames(1)
	_g.test_now += 0.1
	_mouse_btn(false, _base + Vector2(60.0, -132.0))
	await _frames(8)
	_expect("mouse flick up jumps", ["jump"])
	_check("mouse release stops", not Input.is_action_pressed("move_right"))
	_g.test_now += 1.0
	_mouse_btn(true, _base)
	await _frames(1)
	_g.test_now += 0.08
	_mouse_btn(false, _base)
	await _frames(8)
	_expect("mouse click rotates", ["rotate_cw"])
	_g.test_now += 1.0
	_mouse_move(_base + Vector2(200.0, 0.0), false)
	await _frames(2)
	_check("hover does nothing", _g._main == -1 and not Input.is_action_pressed("move_right"))
	_mouse_btn(true, _base, MOUSE_BUTTON_RIGHT)
	await _frames(1)
	_check("right button ignored", _g._main == -1)
	_mouse_btn(false, _base, MOUSE_BUTTON_RIGHT)
	# 폰: 터치 하나가 마우스로도 한 번 더 온다 → 회전은 한 번
	_seen.clear()
	await _start()
	_mouse_btn(true, _base, MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION)
	await _frames(1)
	_check("emulated mouse is not a finger", _g._fingers.size() == 1)
	_mouse_btn(false, _base, MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION)
	await _lift()
	_expect("touch + emulated mouse = one rotate", ["rotate_cw"])
	_check("game saw one rotate", int(_seen.get("rotate_cw", 0)) == 1)
	# 톡
	_seen.clear()
	await _start()
	await _path([Vector2(5, 4)], 0.06)
	await _lift()
	_expect("tap = rotate", ["rotate_cw"])
	_check("game saw rotate", int(_seen.get("rotate_cw", 0)) == 1)
	await _start()
	await _hold(0.4)
	await _lift()
	_expect("long press is not a tap", [])
	# 아래로 튕기기
	_seen.clear()
	await _start()
	await _path([Vector2(0, 140)], 0.1)
	await _frames(8)
	_check("drop held while finger stays", Input.is_action_pressed("soft_drop"))
	await _path([Vector2(0, 80)], 0.1)
	await _frames(8)
	_check("drop released on the way back", not Input.is_action_pressed("soft_drop"))
	await _lift()
	_expect("flick down = soft drop", ["soft_drop"])
	_check("game saw soft drop", int(_seen.get("soft_drop", 0)) == 1)
	await _start()
	await _path([Vector2(0, 140), Vector2(0, 10), Vector2(0, 150)], 0.1)
	await _lift()
	_expect("two flicks down = two drops, no jump", ["soft_drop", "soft_drop"])
	_check("drop released on lift", not Input.is_action_pressed("soft_drop"))
	# 튕기기가 아닌 것
	await _start()
	await _path([Vector2(120, -50)], 0.12)
	await _lift()
	_expect("shallow diagonal is not a jump", [])
	await _start()
	await _path([Vector2(0, -150)], 0.7)
	await _lift()
	_expect("slow push up is not a jump", [])
	await _start()
	await _path([Vector2(0, 200)], 0.9)
	await _lift()
	_expect("slow drag down is not a drop", [])
	# 옆으로 휙
	_seen.clear()
	await _start()
	await _path([Vector2(-190, -5)], 0.08)
	_check("dash flick holds direction", Input.is_action_pressed("move_left"))
	await _lift()
	_expect("sideways flick = dash", ["dash"])
	_check("game saw dash", int(_seen.get("dash", 0)) == 1)
	await _start()
	await _path([Vector2(150, 0)], 0.2)
	await _lift()
	_expect("normal slide is not a dash", [])
	# 데드존 경계에서 떨어도 이동이 여러 번 눌리지 않는다 (더블탭 대시 방지)
	_seen.clear()
	await _start()
	await _path([Vector2(26, 0), Vector2(20, 0), Vector2(26, 0), Vector2(20, 0),
			Vector2(26, 0)], 0.05)
	await _lift()
	_check("deadzone jitter presses once", int(_seen.get("move_right", 0)) == 1)
	# 낮은 프레임: 끌기 이벤트 없이 누름 → 뗌만 와도 점프
	await _start()
	_g.test_now += 0.05
	_touch(0, false, _base + Vector2(0, -140))
	await _frames(8)
	_expect("low frame rate flick still jumps", ["jump"])
	# 두 번째 손가락은 톡·튕기기만 — 이동은 첫 손가락이 계속 잡는다
	await _start()
	await _path([Vector2(60, 0)], 0.2)
	_touch(1, true, _base + Vector2(200, 0))
	await _frames(1)
	_g.test_now += 0.05
	_touch(1, false, _base + Vector2(200, 0))
	await _frames(8)
	_check("second finger does not steal move", Input.is_action_pressed("move_right"))
	_expect("second finger tap rotates", ["rotate_cw"])
	# 일시정지하면 전부 놓고, 그동안은 받지 않는다
	board.is_paused = true
	await _frames(3)
	_check("pause releases everything", not Input.is_action_pressed("move_right"))
	board.is_paused = false
	await _frames(3)
	_check("unpause resumes the held direction", Input.is_action_pressed("move_right"))
	board.is_paused = true
	await _frames(3)
	_at = Vector2(60, 0)
	await _lift()
	await _start()
	await _path([Vector2(0, -130)], 0.1)
	await _lift()
	_expect("paused: gestures ignored", [])
	board.is_paused = false
	await _frames(8)
	_check("nothing held after unpause", not Input.is_action_pressed("move_right")
			and not Input.is_action_pressed("jump"))
	# 덱 밖(우물)에서 시작한 손가락은 받지 않는다
	_touch(0, true, Vector2(_base.x, 700.0))
	await _frames(1)
	_check("touch outside deck ignored", _g._main == -1)
	_touch(0, false, Vector2(_base.x, 700.0))
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	inst.queue_free()
	await _frames(2)
	# 기본값은 버튼 그대로
	var inst2: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst2)
	await _frames(2)
	_check("buttons mode has no gesture pad",
			inst2.get_node_or_null("TouchControls/GesturePad") == null
			and inst2.get_node("TouchControls/MovePad").visible)
	inst2.queue_free()
	await _frames(1)


# --- 조작 2~4안 --------------------------------------------------------------------

var _inst: Node


func _open_mode(scheme: int) -> void:
	GameState.touch_scheme = scheme
	GameState.touch_games = {}
	_inst = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_inst)
	_inst.get_node("TouchControls").visible = true
	await _frames(4)
	_g = _inst.get_node("TouchControls/GesturePad")
	_g.fired.connect(_on_fired)
	_base = _g.get_global_rect().get_center()
	var board: Node = _inst.get_node("Board")
	_g.gate = func() -> bool: return not board.is_paused
	_seen.clear()
	_log.clear()


func _on_fired(a: String, _d: int) -> void:
	_log.append(a)


func _close_mode() -> void:
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	_inst.queue_free()
	await _frames(3)


## 방식마다 남는 컨트롤만 보이고 입력을 받는다 (숨긴 것이 터치를 받던 버그 재발 방지).
func _check_controls(tag: String, shown: Array) -> void:
	var tc := _inst.get_node("TouchControls")
	for path: String in ["MovePad", "JumpButton", "RotateButton", "DropButton"]:
		var c := tc.get_node(path) as Control
		_check("%s: %s %s" % [tag, path, "shown" if path in shown else "hidden"],
				c.visible == (path in shown))
		if not path in shown:
			_check("%s: hidden %s takes no input" % [tag, path], not c.is_processing_input())


func _tap(at: Vector2, sec := 0.06, idx := 0) -> void:
	_g.test_now = maxf(_g.test_now, 0.0) + 1.0
	_touch(idx, true, at)
	await _frames(1)
	_g.test_now += sec
	_touch(idx, false, at)
	await _frames(8)


func _test_pad() -> void:
	await _open_mode(GameState.TOUCH_PAD)
	_check_controls("pad", ["MovePad", "RotateButton", "DropButton"])
	_check("pad: only the gesture reads the pad",
			not _inst.get_node("TouchControls/MovePad").is_processing_input())
	_base += Vector2(120.0, 0.0)
	await _start()
	await _frames(2)
	_check("pad: press right half moves right", Input.is_action_pressed("move_right"))
	_check("pad: view lit", _inst.get_node("TouchControls/MovePad").forced_dir == 1)
	await _path([Vector2(-240, 0)], 0.2)
	_check("pad: slide to left half", Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right"))
	await _path([Vector2(0, 0)], 0.2)
	_seen.clear()
	await _path([Vector2(-60, -150), Vector2(0, 0), Vector2(-60, -150)], 0.1)
	_check("pad: swiping up keeps the run", Input.is_action_pressed("move_right")
			and not _seen.has("move_left") and not _seen.has("move_right"))
	_expect("pad: two swipes = two jumps", ["jump", "jump"])
	await _lift()
	_check("pad: lift stops", not Input.is_action_pressed("move_right"))
	# 천천히 윗선을 넘겨도 한 번, 내렸다 다시 넘기면 또 한 번
	await _start()
	await _path([Vector2(0, -170)], 0.9)
	_expect("pad: slow slide over the top edge = one jump", ["jump"])
	await _path([Vector2(0, 0)], 0.6)
	await _path([Vector2(0, -170)], 0.9)
	_expect("pad: over the edge again = another jump", ["jump"])
	await _lift()
	# 튕기며 윗선까지 넘어도 두 번 세지 않는다
	await _start()
	await _path([Vector2(0, -260)], 0.16)
	await _lift()
	_expect("pad: one long swipe = one jump", ["jump"])
	# 톡·아래로는 아무 일 없다
	await _tap(_base)
	_expect("pad: tap is only a nudge", [])
	await _start()
	await _path([Vector2(0, 150)], 0.1)
	await _lift()
	_expect("pad: flick down does nothing", [])
	_check("pad: buttons still work", true)
	_seen.clear()
	var rot: Vector2 = _inst.get_node("TouchControls/RotateButton").get_global_rect().get_center()
	_touch(3, true, rot)
	await _frames(3)
	_check("pad: rotate button", int(_seen.get("rotate_cw", 0)) == 1)
	_touch(3, false, rot)
	await _frames(2)
	await _close_mode()


func _test_column() -> void:
	await _open_mode(GameState.TOUCH_COLUMN)
	_check_controls("column", [])
	var board: Node = _inst.get_node("Board")
	var p: Node = board.player
	var r := _g.get_global_rect()
	var col := func(c: int) -> Vector2:
		var w: float = (r.size.x - _g.column_margin * 2.0) / 10.0
		return Vector2(r.position.x + _g.column_margin + (c + 0.5) * w, r.get_center().y)
	var dashed := false
	for c: int in [1, 8, 7, 8, 6]:
		_g.test_now = maxf(_g.test_now, 0.0) + 1.0
		_touch(0, true, col.call(c))
		_g.test_now += 0.3
		for i in 150:
			await get_tree().physics_frame
			dashed = dashed or p.dash_timer > 0.0
			if i > 10 and absf(p.position.x / 64.0 - (c + 0.5)) < 0.33 and _g._dir == 0:
				break
		await _frames(6)
		_check("column: cat stands in column %d (at %.2f)" % [c, p.position.x / 64.0],
				absf(p.position.x / 64.0 - (c + 0.5)) < 0.45)
		_check("column: stopped", not Input.is_action_pressed("move_left")
				and not Input.is_action_pressed("move_right"))
		_touch(0, false, col.call(c))
		await _frames(2)
	_check("column: chasing never dashes", not dashed)
	# 톡 = 회전, 목표는 안 바뀐다
	_seen.clear()
	_log.clear()
	await _tap(col.call(1))
	_expect("column: tap rotates", ["rotate_cw"])
	_check("column: tap does not move", not _seen.has("move_left"))
	# 손을 떼면 멈춘다
	_g.test_now += 1.0
	_touch(0, true, col.call(0))
	_g.test_now += 0.3
	await _frames(4)
	_check("column: runs while held", Input.is_action_pressed("move_left"))
	_touch(0, false, col.call(0))
	await _frames(4)
	_check("column: lift stops", not Input.is_action_pressed("move_left"))
	# 튕기기
	_log.clear()
	_base = col.call(5)
	await _start()
	await _path([Vector2(0, -130), Vector2(0, 0), Vector2(0, -130)], 0.1)
	await _lift()
	_expect("column: two flicks = two jumps", ["jump", "jump"])
	await _start()
	await _path([Vector2(0, 140)], 0.1)
	await _frames(6)
	_check("column: drop held", Input.is_action_pressed("soft_drop"))
	await _lift()
	_expect("column: flick down = drop", ["soft_drop"])
	# 짧게 긋고 떼기 = 대시, 누른 채 끌기는 대시가 아니다
	await _start()
	await _path([Vector2(220, 0)], 0.1)
	await _lift()
	_expect("column: quick swipe = dash", ["dash"])
	await _start()
	await _path([Vector2(220, 0)], 0.1)
	await _hold(0.4)
	await _lift()
	_expect("column: drag and hold is not a dash", [])
	await _close_mode()


func _test_halves() -> void:
	await _open_mode(GameState.TOUCH_HALVES)
	_check_controls("halves", ["RotateButton", "DropButton"])
	_base += Vector2(250.0, 80.0)
	await _tap(_base)
	_expect("halves: tap = jump", ["jump"])
	_check("halves: tap does not walk", not _seen.has("move_right"))
	_seen.clear()
	await _tap(_base)
	await _tap(_base - Vector2(500, 0))
	_expect("halves: taps on either side jump", ["jump", "jump"])
	await _start()
	await _hold(0.2)
	_check("halves: hold right moves right", Input.is_action_pressed("move_right"))
	# 달리며 튕기기
	await _path([Vector2(-40, -140), Vector2(0, 0), Vector2(-40, -140)], 0.1)
	_expect("halves: flick up while running jumps", ["jump", "jump"])
	_check("halves: run kept", Input.is_action_pressed("move_right")
			and not _seen.has("move_left"))
	# 다른 엄지 톡 = 점프, 이동은 그대로
	await _tap_second()
	_expect("halves: other thumb taps jump", ["jump"])
	_check("halves: run kept under other tap", Input.is_action_pressed("move_right"))
	# 다른 엄지로 반대쪽을 꾹 → 방향 전환, 떼면 되돌아온다
	_touch(1, true, _base - Vector2(500, 0))
	await _hold(0.3)
	_check("halves: newest hold wins", Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right"))
	_touch(1, false, _base - Vector2(500, 0))
	await _frames(8)
	_check("halves: back to the first thumb", Input.is_action_pressed("move_right"))
	await _hold(0.4)
	await _lift()
	_check("halves: lift stops", not Input.is_action_pressed("move_right"))
	_expect("halves: long hold is not a jump", [])
	# 꾹 뗀 뒤 곧바로 같은 쪽 다시 꾹 = 대시
	await _start()
	await _hold(0.4)
	_touch(0, false, _base)
	await _frames(1)
	_g.test_now += 0.08
	_touch(0, true, _base)
	await _hold(0.2)
	_expect("halves: press again = dash", ["dash"])
	await _lift()
	_log.clear()
	# 작은 버튼은 판 위에서 따로 먹는다
	_seen.clear()
	for e: Array in [["RotateButton", "rotate_cw"], ["DropButton", "soft_drop"]]:
		var at: Vector2 = _inst.get_node("TouchControls/" + str(e[0])).get_global_rect().get_center()
		_g.test_now += 1.0
		_touch(4, true, at)
		await _frames(3)
		_check("halves: %s" % e[0], int(_seen.get(e[1], 0)) == 1)
		_check("halves: %s is not a side press" % e[0], not _g._fingers.has(4))
		_touch(4, false, at)
		await _frames(3)
	await _close_mode()


func _tap_second() -> void:
	_g.test_now += 0.3
	_touch(1, true, _base - Vector2(500, 0))
	await _frames(1)
	_g.test_now += 0.06
	_touch(1, false, _base - Vector2(500, 0))
	await _frames(8)


## 마우스로 기본 버튼·패드 · 판 도중 방식 바꾸기.
func _test_mouse_and_switch() -> void:
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	_inst = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_inst)
	var tc: Node = _inst.get_node("TouchControls")
	tc.visible = true
	await _frames(3)
	_seen.clear()
	var pad: Rect2 = tc.get_node("MovePad").get_global_rect()
	_mouse_btn(true, pad.position + pad.size * Vector2(0.75, 0.5))
	await _frames(3)
	_check("mouse: pad right", Input.is_action_pressed("move_right"))
	_mouse_move(pad.position + pad.size * Vector2(0.25, 0.5), true)
	await _frames(3)
	_check("mouse: pad slides left", Input.is_action_pressed("move_left")
			and not Input.is_action_pressed("move_right"))
	_mouse_btn(false, pad.position)
	await _frames(3)
	_check("mouse: pad release", not Input.is_action_pressed("move_left"))
	var jump: Vector2 = tc.get_node("JumpButton").get_global_rect().get_center()
	_touch(0, true, jump)
	_mouse_btn(true, jump, MOUSE_BUTTON_LEFT, InputEvent.DEVICE_ID_EMULATION)
	await _frames(3)
	_check("touch + emulated mouse: one jump", int(_seen.get("jump", 0)) == 1
			and tc.get_node("JumpButton").touch_index == 0)
	_touch(0, false, jump)
	await _frames(3)
	_mouse_btn(true, jump)
	await _frames(3)
	_check("mouse: jump button", Input.is_action_pressed("jump"))
	_mouse_btn(false, jump)
	await _frames(3)
	_check("mouse: jump released", not Input.is_action_pressed("jump"))
	# 판 도중 바꾸기: 다섯 방식을 한 바퀴 돌아도 남는 것과 꺼진 것이 맞다
	var want := {
		GameState.TOUCH_PAD: ["MovePad", "RotateButton", "DropButton"],
		GameState.TOUCH_HALVES: ["RotateButton", "DropButton"],
		GameState.TOUCH_COLUMN: [],
		GameState.TOUCH_GESTURE: [],
		GameState.TOUCH_BUTTONS: ["MovePad", "JumpButton", "RotateButton", "DropButton"],
	}
	for k: int in want:
		# 누르고 있는 채로 바꿔도 눌린 것이 남지 않는다
		_touch(5, true, jump)
		await _frames(2)
		_inst.settings_panel._pick_touch(k)
		_touch(5, false, jump)
		await _frames(8)
		_check_controls("switch %d" % k, want[k])
		var g := _inst.get_node("TouchControls/GesturePad") as Control
		_check("switch %d: gesture pad %s" % [k, "off" if k == 0 else "on"],
				g.visible == (k != 0) and g.is_processing_input() == (k != 0))
		_check("switch %d: nothing stuck" % k, not Input.is_action_pressed("jump")
				and not Input.is_action_pressed("move_left")
				and not Input.is_action_pressed("move_right"))
	_check("switch: buttons rebuilt at their size",
			(tc.get_node("RotateButton") as Control).size == Vector2(190, 190))
	_inst.queue_free()
	await _frames(2)


func _start() -> void:
	_log.clear()
	_g.test_now = maxf(_g.test_now, 0.0) + 1.0
	_at = Vector2.ZERO
	_touch(0, true, _base)
	await _frames(1)


## 구간마다 sec초 걸려 다음 점(기준점 기준)으로 — 60Hz로 쪼갠 끌기를 넣는다.
func _path(points: Array, sec: float) -> void:
	for p: Vector2 in points:
		var n := maxi(2, roundi(sec * 60.0))
		var from := _at
		for i in range(1, n + 1):
			_g.test_now += sec / n
			_at = from.lerp(p, float(i) / n)
			_drag(0, _base + _at)
			await _frames(1)


func _hold(sec: float) -> void:
	for i in roundi(sec * 60.0):
		_g.test_now += 1.0 / 60.0
		await _frames(1)


func _lift() -> void:
	_g.test_now += 1.0 / 60.0
	_touch(0, false, _base + _at)
	await _frames(8)
	await get_tree().physics_frame


func _expect(name: String, want: Array) -> void:
	var ok := _log.size() == want.size()
	for i in mini(_log.size(), want.size()):
		ok = ok and _log[i] == want[i]
	_check(name + ("" if ok else "  got " + str(_log)), ok)
	_log.clear()


func _touch(idx: int, pressed: bool, at: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = pressed
	ev.position = at
	get_viewport().push_input(ev, true)


func _mouse_btn(pressed: bool, at: Vector2, button := MOUSE_BUTTON_LEFT, device := 0) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	get_viewport().push_input(ev, true)


func _mouse_move(at: Vector2, held: bool) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	get_viewport().push_input(ev, true)


func _drag(idx: int, at: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = at
	get_viewport().push_input(ev, true)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(name: String, ok: bool) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + name)
	if not ok:
		_fails += 1
