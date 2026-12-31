extends Node
## 목록 끌기 · 관성 회귀 시험 (2026-12-25 UI/UX 3차): 모바일 로비 상점 · 업적 목록을 손가락으로 끌면 따라오고,
## 빠르게 놓으면 조금 더 가다 멈추며, 버튼 위에서 시작한 끌기는 그 버튼을 누르지 않는다. core/scripts/drag_scroll.gd.
## 실행: godot --path . res://tests/test_drag_scroll.tscn -- --mobile

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.attend_day = Bm.today()  # 첫 실행 출석 창이 목록을 덮지 않게
	var inst: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(20)
	inst._dismiss_splash()
	inst._lobby_goto(inst.TAB_SHOP, false)
	await _frames(20)
	inst._store.change(1)
	await _frames(4)
	var sc: ScrollContainer = inst._store.catalog_scroll
	var bar := sc.get_v_scroll_bar()
	_check("shop list scrolls", bar.max_value - bar.page > 0.0)
	var r := sc.get_global_rect()
	var p := r.get_center() + Vector2(0.0, r.size.y * 0.2)
	sc.scroll_vertical = 0
	await _frames(2)
	await _wait(1.0)  # 스플래시 → 로비 전환(약 1초) 동안은 입력을 전환이 받는다 — 다 끝난 뒤 시작
	# 천천히 끌기: 손가락을 따라온다
	_press(p, true)
	for k in 12:
		_move(p + Vector2(0.0, -10.0 * (k + 1)))
		await _frames(1)
	var expected := 120.0 / sc.get_global_transform().get_scale().y
	var dragged := sc.scroll_vertical
	_check("drag follows finger (%d)" % dragged, absf(dragged - expected) <= 5.0 and dragged > 0)
	# DragScroll measures the hold with a real monotonic clock, even under --fixed-fps.
	var held_until := Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < held_until:
		await _frames(1)
	_press(p + Vector2(0.0, -120.0), false)
	await _wait(0.3)
	_check("slow release keeps place (%d → %d)" % [dragged, sc.scroll_vertical], absi(sc.scroll_vertical - dragged) <= 4)
	# 빠르게 튕기기: 놓은 뒤에도 더 가다가 멈춘다
	sc.scroll_vertical = 0
	await _frames(2)
	var start := sc.scroll_vertical
	_press(p, true)
	for k in 6:
		_move(p + Vector2(0.0, -10.0 * (k + 1)))
		await _frames(1)
	var at_release := sc.scroll_vertical
	_press(p + Vector2(0.0, -60.0), false)
	await _wait(0.25)
	var after := sc.scroll_vertical
	_check("fling keeps going (%d → %d → %d)" % [start, at_release, after], after > at_release + 20)
	await _wait(1.5)
	var settled := sc.scroll_vertical
	await _wait(0.3)
	_check("fling stops (%d)" % settled, sc.scroll_vertical == settled)
	# 버튼 위에서 시작한 끌기는 그 버튼을 누르지 않는다
	sc.scroll_vertical = 0
	await _frames(3)
	var btn: BaseButton = null
	for c in sc.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() and r.encloses(b.get_global_rect()) and b.get_global_rect().size.y >= 40.0:
			btn = b
			break
	_check("found a button in the list", btn != null)
	if btn != null:
		var hits := [0]
		btn.pressed.connect(func() -> void: hits[0] += 1)
		var bp := btn.get_global_rect().get_center()
		_press(bp, true)
		for k in 8:
			_move(bp + Vector2(0.0, -12.0 * (k + 1)))
			await _frames(1)
		_press(bp + Vector2(0.0, -96.0), false)
		await _frames(4)
		_check("drag over button does not press it (%d)" % hits[0], hits[0] == 0)
	print("ALL TESTS PASSED" if _fails == 0 else "%d FAIL" % _fails)
	inst.queue_free()
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), _fails)


func _press(pos: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = pos
	ev.global_position = pos
	get_viewport().push_input(ev, true)


func _move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
