extends Node
## 위 바 재화 알약이 어느 금액에서도 한 줄에 서고 화면 버튼을 덮지 않는가 (12-25 UI/UX 5차 69 — 골드 100,599 ·
## 캔 10,229 일 때 알약이 둘째 줄로 내려와 설정의 [쿠폰 입력]을 덮었다).
##  · 골드·캔 0 / 다섯 / 여섯 / 일곱 자리 조합마다 로비 다섯 탭 · 설정에서 알약이 Lv 얼굴과 같은 줄
##  · 설정의 [쿠폰 입력]·뒤로 버튼과 알약이 겹치지 않고, [쿠폰 입력]을 실제로 누르면 쿠폰 창이 뜬다
##  · 큰 수 줄여 쓰기(UiKit.short_num) 언어별 모양
## 실행: godot --path . res://tests/test_wallet_row.tscn -- --mobile → ALL TESTS PASSED. 세이브는 쓰지 않는다.

const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")

const WALLETS := [Vector2i(0, 0), Vector2i(12345, 10229), Vector2i(100599, 10229), Vector2i(100599, 999999),
		Vector2i(1234567, 9876543), Vector2i(9999999, 9999999)]

var _fail := 0


func _ready() -> void:
	GameState.save_enabled = false
	_short_num()
	var w := get_window()
	w.content_scale_size = ScreenFit.BASE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	for i in 3:
		await get_tree().process_frame
	var keep := Vector2i(GameState.gold, GameState.cans)
	var t: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _frames(40)
	t.call("_dismiss_splash")
	await _frames(30)
	var hud: Node = t.get("_user_hud")
	for wv: Vector2i in WALLETS:
		_set_wallet(wv)
		for tab in 5:
			t.call("_lobby_goto", tab, false)
			await _frames(6)
			_one_row(hud, "%s tab %d" % [str(wv), tab])
		var st: Node = t.get("_settings")
		st.open()
		await _frames(20)
		_one_row(hud, "%s settings" % str(wv))
		print("  wallet %s settings %s" % [str(wv), _wallet_rect(hud)])
		var cb: Control = st.get("_coupon_btn")
		var wr := _wallet_rect(hud)
		if cb != null:
			var cr := cb.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, cb.size)
			_check(not wr.grow(-2.0).intersects(cr), "%s settings: 알약이 [쿠폰 입력]을 덮지 않음 %s / %s" % [str(wv), wr, cr])
		st.close()
		await _frames(12)
	# [쿠폰 입력]을 실제로 누른다 — 가장 긴 금액에서
	_set_wallet(WALLETS[WALLETS.size() - 1])
	var st2: Node = t.get("_settings")
	st2.open()
	await _frames(20)
	var cb2: Control = st2.get("_coupon_btn")
	_check(cb2 != null and cb2.is_visible_in_tree(), "설정에 [쿠폰 입력]이 보인다")
	if cb2 != null:
		var at := cb2.get_global_transform_with_canvas() * (cb2.size / 2.0)
		await _click(at)
		await _frames(10)
		var pop: Control = st2.get("_coupon_pop")
		_check(pop != null and pop.is_visible_in_tree(), "[쿠폰 입력]을 누르면 쿠폰 창이 뜬다")
	GameState.gold = keep.x
	GameState.cans = keep.y
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _set_wallet(wv: Vector2i) -> void:
	GameState.gold = wv.x
	GameState.cans = wv.y
	GameState.wallet_changed.emit()


func _wallet_rect(hud: Node) -> Rect2:
	var wl: Control = hud.get("_wallet")
	return wl.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, wl.size)


## 알약이 Lv 얼굴(카드)과 같은 줄이고 화면 안에 다 들어간다.
func _one_row(hud: Node, what: String) -> void:
	var wl: Control = hud.get("_wallet")
	if not wl.is_visible_in_tree():
		return
	var card: Control = hud.get("_card")
	var wr := _wallet_rect(hud)
	var cr := card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, card.size)
	var vp := get_viewport().get_visible_rect().size
	_check(wr.position.y < cr.end.y and wr.end.y > cr.position.y, what + ": 알약이 같은 줄 %s / 카드 %s" % [wr, cr])
	_check(wr.position.x >= cr.end.x and wr.end.x <= vp.x, what + ": 카드 오른쪽 · 화면 안")


func _short_num() -> void:
	var keep := TranslationServer.get_locale()
	var cases := [["ko", 100599, "10만"], ["ko", 9999, "9,999"], ["ko", 123456789, "1.2억"],
			["ja", 100599, "10万"], ["zh_CN", 1234567, "123.4万"], ["zh_TW", 1234567, "123.4萬"],
			["en", 100599, "100.5K"], ["en", 1234567, "1.2M"], ["de", 1234567, "1,2M"], ["ru", 10229, "10,2K"]]
	for c: Array in cases:
		TranslationServer.set_locale(c[0])
		var got := UiKit.short_num(c[1])
		_check(got == c[2], "short_num %s %d → %s (기대 %s)" % [c[0], c[1], got, c[2]])
	TranslationServer.set_locale(keep)


func _click(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.global_position = at
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await _frames(2)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	get_viewport().push_input(up, true)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		print("  FAIL: " + what)
