extends Node
## 설정 화면에서 위 바(프로필·재화·우편·설정)를 누를 수 없는가 (2026-12-19 원더 "설정 화면에서 뒷배경 버튼은 눌리지 않게 해줘").
## 설정을 열면 막히고, 닫으면 다시 눌린다. 실행: godot --path . res://tests/test_settings_lock.tscn -- --mobile → ALL TESTS PASSED

const ScreenFit := preload("res://core/scripts/screen_fit.gd")

var _fail := 0


func _ready() -> void:
	var w := get_window()
	w.content_scale_size = ScreenFit.BASE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	for i in 3:
		await get_tree().process_frame
	var t: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _frames(40)
	if t.get("_splash"):
		t.call("_close_splash") if t.has_method("_close_splash") else null
		await _frames(20)
	t.get("_settings").open()
	await _frames(10)
	t.get("_settings").close()
	await _frames(10)
	_check(_stops(t) > 0, "lobby: top bar can be pressed (%d)" % _stops(t))
	t.get("_settings").open()
	await _frames(10)
	_check(_stops(t) == 0, "settings: top bar can't be pressed (%d left)" % _stops(t))
	t.get("_settings").close()
	await _frames(10)
	_check(_stops(t) > 0, "closed: top bar works again (%d)" % _stops(t))
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


## 위 바에서 누를 수 있는(보이고 MOUSE_FILTER_STOP 인) 버튼 수
func _stops(t: Node) -> int:
	var n := 0
	var roots: Array = [t.get("_user_hud"), t.get("_gear_btn"), t.get("_mail_btn")]
	for r in roots:
		if r is Node:
			n += _count(r)
	return n


func _count(n: Node) -> int:
	var k := 0
	if n is Control and (n as Control).is_visible_in_tree() and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		k += 1
	for c in n.get_children():
		k += _count(c)
	return k


func _check(ok: bool, what: String) -> void:
	print(("  PASS: " if ok else "  FAIL: ") + what)
	if not ok:
		_fail += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

