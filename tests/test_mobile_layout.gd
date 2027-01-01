extends Node
## 모바일 화면 맞춤 회귀 테스트: 화면비 · 안전 여백마다 인게임 배치가 겹치거나 화면을 벗어나지 않는지,
## 판 도중 크기가 바뀌어도 다시 맞는지, 목록 끌기가 스크롤만 하고 타일은 누르지 않는지.
## 실행(창 필요): godot --path . res://tests/test_mobile_layout.tscn → ALL TESTS PASSED

const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const SIZES := [Vector2i(1080, 1620), Vector2i(1080, 1920), Vector2i(1080, 2160), Vector2i(1080, 2400),
		Vector2i(1080, 2640), Vector2i(1200, 1920), Vector2i(1440, 1920), Vector2i(1640, 1920)]
const M := "res://mobile/ui/main_mobile.tscn"
const T := "res://mobile/ui/title_mobile.tscn"

var _fails := 0


func _ready() -> void:
	await get_tree().process_frame
	for safe: Vector2 in [Vector2.ZERO, Vector2(110.0, 60.0)]:
		ScreenFit.debug_safe = safe
		for sz: Vector2i in SIZES:
			await _fit(sz)
			for mode: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
				GameState.mode = mode
				var inst: Node = (load(M) as PackedScene).instantiate()
				get_tree().root.add_child(inst)
				await _frames(3)
				_check_game(inst, "%s m%d safe%d" % [sz, mode, int(safe.x)])
				inst.queue_free()
				await _frames(1)
	await _test_resize()
	await _test_drag()
	_test_window_rule()
	await _test_restart()
	await _test_title_resize()
	await _test_title_menu()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if _fails > 0 else 0)


func _check_game(inst: Node, tag: String) -> void:
	var vp: Vector2 = inst.get_viewport_rect().size
	var safe := ScreenFit.safe(inst)
	var tc: Node = inst.get_node("TouchControls")
	_check(tag + " pause overlay fills viewport", inst.settings_panel.get_rect().is_equal_approx(Rect2(Vector2.ZERO, vp)))
	var deck: Control = tc.get_node("Deck")
	_check(tag + " deck bottom", is_equal_approx(deck.position.y + deck.size.y, vp.y)
			and is_equal_approx(deck.size.x, vp.x))
	var rects: Array[Rect2] = []
	for g: Dictionary in inst.hud_groups:
		var r: Rect2 = g["rect"] if g.has("rect") else inst._group_rect(g)
		_check(tag + " card inside %s" % r, r.position.x >= 0.0 and r.end.x <= vp.x + 0.5
				and r.position.y >= safe.x)
		for o in rects:
			_check(tag + " cards apart", not o.grow(-1.0).intersects(r.grow(-1.0)))
		rects.append(r)
	var menu: Rect2 = (tc.get_node("MenuButton") as Control).get_rect()
	for r in rects:
		_check(tag + " pause apart", not r.grow(-1.0).intersects(menu))
	_check(tag + " pause below notch", menu.position.y >= safe.x)
	for n: String in ["MovePad", "RotateButton", "DropButton", "JumpButton"]:
		if not (tc.get_node(n) as CanvasItem).visible:
			continue  # 회전·낙하 버튼은 모바일에서 뺐다(2026-12-09 cattris-no-spin) — 숨긴 버튼은 자리를 따지지 않는다 (12-25 3차 라)
		var c := (tc.get_node(n) as Control).get_rect()
		_check(tag + " %s in deck" % n, c.position.y >= deck.position.y
				and c.end.y <= vp.y - safe.y and c.position.x >= 0.0 and c.end.x <= vp.x)
	if GameState.mode == GameState.MODE_CLASSIC:
		var b: Node2D = inst.board
		var f := EscapeBoard.FRAME_OUT
		var pit := Rect2(b.position, Vector2(EscapeBoard.COLS, b.rows) * EscapeBoard.CELL
				* b.scale.x).grow(f)
		_check(tag + " pit above deck", pit.end.y <= deck.position.y)
		_check(tag + " pit in width", pit.position.x >= 0.0 and pit.end.x <= vp.x)
		for r in rects:
			_check(tag + " pit apart from card %s %s" % [r, pit],
					not r.grow(-1.0).intersects(pit.grow(-1.0)))
	# 긴 점수도 카드를 밀지 않는다.
	EventBus.score_changed.emit(123456789)
	for i in inst.hud_groups.size():
		var g: Dictionary = inst.hud_groups[i]
		var r: Rect2 = g["rect"] if g.has("rect") else inst._group_rect(g)
		_check(tag + " long score keeps card", r.is_equal_approx(rects[i]))


func _test_resize() -> void:
	ScreenFit.debug_safe = Vector2.ZERO
	GameState.mode = GameState.MODE_CLASSIC
	await _fit(Vector2i(1080, 2400))
	var inst: Node = (load(M) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(3)
	_check("long phone uses strip", inst._p_strip)
	await _fit(Vector2i(1640, 1920))
	await _frames(3)
	_check("unfolded uses side", not inst._p_strip)
	_check_game(inst, "after resize")
	_check("board still playing", inst.board.playing)
	inst.queue_free()
	await _frames(2)


func _test_drag() -> void:
	await _fit(Vector2i(1080, 1920))
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(2)
	inst._open_chars()
	await get_tree().create_timer(0.4).timeout  # 로비 — 캐릭터 탭으로 미끄러진다
	var sc: ScrollContainer = inst._char_scroll
	var view: String = inst._char_view
	var r := sc.get_global_rect()
	var at := r.position + Vector2(r.size.x * 0.35, r.size.y * 0.7)
	await _mouse_drag(at, Vector2(0.0, -160.0))
	_check("drag scrolls list", sc.scroll_vertical > 60)
	_check("drag does not press tile", inst._char_view == view)
	# 그냥 누르면 평소처럼 눌린다.
	await get_tree().create_timer(1.2).timeout
	sc.scroll_vertical = 0
	await _frames(2)
	var tile: Control = inst._tiles["cheese"]
	await _mouse_drag(tile.get_global_rect().get_center(), Vector2.ZERO)
	_check("tap presses tile", inst._char_view == "cheese")
	# 팝업이 덮고 있으면 뒤 목록은 움직이지 않는다.
	inst._open_feature_ask()
	await _frames(2)
	await _mouse_drag(at, Vector2(0.0, -160.0))
	_check("popup blocks list drag", sc.scroll_vertical == 0)
	inst._feature_ask.visible = false
	inst._close_char_pop()  # 타일을 누르면 정보 팝업이 뜬다 (2026-12-11) — 덮은 채로는 상점 탭으로 가지 않는다
	# 상점 페이지도 끌어서 스크롤되고, 끄는 동안 상품 버튼이 눌리거나 뒤 목록이 움직이지 않는다.
	var keep: PlatformBase = Platform.impl
	var save_on: bool = GameState.save_enabled
	GameState.save_enabled = false
	Platform.impl = load("res://mobile/mobile_platform.gd").new()
	Platform.impl.mock = true
	var cans: int = GameState.cans
	inst._user_hud.plus_pressed.emit("cans")
	await get_tree().create_timer(0.4).timeout
	var shop: ScrollContainer = inst._store.catalog_scroll
	var sr := shop.get_global_rect()
	await _mouse_drag(sr.position + Vector2(sr.size.x * 0.2, sr.size.y * 0.66), Vector2(0.0, -200.0))
	await get_tree().create_timer(0.6).timeout
	_check("drag scrolls shop", shop.scroll_vertical > 60)
	_check("shop drag does not buy", GameState.cans == cans and not Bm.busy)
	_check("shop blocks list behind", sc.scroll_vertical == 0)
	Platform.impl = keep
	GameState.save_enabled = save_on
	inst.queue_free()
	await _frames(2)


## 결과창에서 다시 도전하면 유저 HUD가 내려가고 큰 숫자 카드가 돌아온다.
func _test_restart() -> void:
	GameState.mode = GameState.MODE_ENDLESS
	await _fit(Vector2i(1080, 1920))
	var inst: Node = (load(M) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _frames(3)
	inst.get_node("Board")._kill_player()
	inst._reveal_user_hud()
	await _frames(2)
	_check("result shows hud", inst.user_hud.visible and not inst.height_label.visible)
	inst._restart()
	await _frames(2)
	_check("restart hides hud", not inst.user_hud.visible and inst.height_label.visible)
	_check_game(inst, "after restart")
	inst.queue_free()
	await _frames(2)


## 타이틀 화면은 크기가 바뀌면 새로 열고 보던 페이지로 돌아온다 (팝업 중에는 미룬다).
func _test_title_resize() -> void:
	await _fit(Vector2i(1080, 2400))
	get_tree().current_scene = null  # 이 테스트 노드는 남긴 채 씬만 바꾼다
	get_tree().change_scene_to_file(T)
	await _frames(5)
	var t: Node = get_tree().current_scene
	t._open_chars()
	t._open_feature_ask()
	await _fit(Vector2i(1640, 1920))
	await get_tree().create_timer(1.2).timeout
	_check("popup delays rebuild", get_tree().current_scene == t)
	t._feature_ask.visible = false
	await get_tree().create_timer(1.2).timeout
	var t2: Node = get_tree().current_scene
	_check("rebuilt for new size", t2 != t and absf(t2.vw - t2.get_viewport_rect().size.x) < 1.0)
	_check("page restored", t2._pager.page == t2.TAB_CHARS and not t2._splash)
	t2.queue_free()
	await _frames(2)


## 세로 로비 (2026-12-03, docs/systems/lobby.md): 위 고정 바(프로필 · 재화 · 톱니) + 아래 탭 바
## (상점 · 대전 · 협동 · 캐릭터 · 아이템, 2026-12-09) + 가운데 다섯 페이지. 화면비·안전 여백마다 바와 페이지가 겹치지 않고,
## 탭을 누르면 그 페이지로, 가로로 끌면 이웃 페이지로, 세로로 끌면 목록만 움직인다.
func _test_title_menu() -> void:
	# 스플래시는 앱을 켜고 처음 타이틀에서만 — 판을 마치고 돌아오면(씬을 다시 열면) 바로 플레이 탭.
	await _fit(Vector2i(1080, 1920))
	var ts: GDScript = load("res://mobile/ui/title_mobile.gd")
	ts.set("_splash_seen", false)
	for k in 2:
		var s: Node = (load(T) as PackedScene).instantiate()
		get_tree().root.add_child(s)
		await _frames(3)
		if k == 0:
			_check("first title shows the splash", s._splash)
		else:
			_check("title after a game skips the splash, battle tab",
					not s._splash and s._pager.page == s.TAB_HOME and s._tabs.visible)
		s.queue_free()
		await _frames(2)
	for safe: Vector2 in [Vector2.ZERO, Vector2(110.0, 60.0)]:
		ScreenFit.debug_safe = safe
		for sz: Vector2i in [Vector2i(1080, 1920), Vector2i(1080, 2400), Vector2i(1800, 2160),
				Vector2i(1200, 1920)]:
			await _fit(sz)
			var tag := "lobby %s safe%d" % [sz, int(safe.x)]
			var t := await _title()
			var vp: Vector2 = t.get_viewport_rect().size
			var screen := Rect2(Vector2.ZERO, vp)
			_check(tag + ": settings covers viewport", t._settings.get_rect().is_equal_approx(screen))
			_check(tag + ": gear covers slot", t._wpn.get_rect().is_equal_approx(screen))
			_check(tag + ": gear result covers panel", t._wpn._result.get_rect().is_equal_approx(screen))
			var area := Rect2(Vector2(0.0, safe.x), vp - Vector2(0.0, safe.x + safe.y))
			var top_r: Rect2 = t._topbar.get_global_rect()
			var tab_r: Rect2 = t._tabs.get_global_rect()
			var body := Rect2(0.0, top_r.end.y, vp.x, tab_r.position.y - top_r.end.y)
			_check(tag + ": battle tab first", t._pager.page == t.TAB_BATTLE and t.TAB_HOME == t.TAB_BATTLE)
			_check(tag + ": top bar under the notch", is_equal_approx(top_r.position.y, 0.0)
					and top_r.end.y >= safe.x + 150.0)
			_check(tag + ": tab bar on the bottom edge", is_equal_approx(tab_r.end.y, vp.y)
					and tab_r.position.y <= vp.y - safe.y - 150.0 and is_equal_approx(tab_r.size.x, vp.x))
			# 위 바 안: 프로필 카드 · 재화 · 톱니 (톱니는 12-10 아래 탭 바 오른쪽 끝 → 지금은 위 바 오른쪽 — 12-25 3차 라에서 시험을 지금 자리로).
			var head := {"card": t._user_hud.rect(),
					"wallet": Rect2(t._user_hud._wallet.position, t._user_hud._wallet.size)}
			for k: String in head:
				var r: Rect2 = head[k]
				_check("%s: %s in the top bar" % [tag, k], top_r.encloses(r) and area.encloses(r))
			_check(tag + ": gear in the top bar", top_r.encloses(t._gear_btn.get_global_rect()))
			_check(tag + ": card / wallet apart", not head.card.intersects(head.wallet))
			# 멀티 탭 — 대전·협동 한 화면(갈래 줄 없음, 2026-12-09 원더 2차). 위 줄 왼쪽에 업적 알약.
			_check(tag + ": tab kinds", t.TAB_KINDS == ["shop", "gacha", "battle", "chars", "items"])
			_check(tag + ": coop shares the multi tab", t.TAB_COOP == t.TAB_BATTLE)
			var ach: Rect2 = t._achv_btn.get_global_rect()
			# 2026-12-22 플레이 탭 UI/UX: 업적 알약은 위 바 [우편] 왼쪽 (lobby.md 10-0절) — 위 바 안, 프로필·행동력·우편과 겹치지 않게
			var in_bar: bool = t._achv_btn.get_parent() == t._topbar
			var achv_ok: bool = t._achv_btn.is_visible_in_tree()
			if in_bar:
				achv_ok = achv_ok and top_r.grow(1.0).encloses(ach) and not ach.intersects(head.card) \
						and (t._mail_btn == null or not ach.intersects(t._mail_btn.get_global_rect())) \
						and (t._energy_btn == null or not ach.intersects(t._energy_btn.get_global_rect()))
			else:
				achv_ok = achv_ok and body.grow(1.0).encloses(ach)
			_check(tag + ": achv pill placed (%s)" % ("top bar" if in_bar else "between the bars"), achv_ok)
			var ml: Control = t._battle
			var mp: Rect2 = ml.content_rect()
			_check(tag + ": multi page between the bars (%s)" % mp, body.grow(1.0).encloses(mp)
					and mp.size.x <= vp.x)
			var btns: Array = [ml.rank_btn, ml.solo_btn, ml.solo_rank_btn] + ml.start_btns + ml.info_btns + ml.reward_btns
			for i in btns.size():
				var bi: Rect2 = (btns[i] as Control).get_global_rect()
				_check("%s: multi button %s between the bars, clear of achv" % [tag, (btns[i] as Node).name],
						(btns[i] as Control).is_visible_in_tree() and body.grow(1.0).encloses(bi)
						and not bi.intersects(ach))
				for j in range(i + 1, btns.size()):
					_check("%s: %s / %s apart" % [tag, (btns[i] as Node).name, (btns[j] as Node).name],
							not bi.intersects((btns[j] as Control).get_global_rect()))
			_check(tag + ": stage cat retired", not t._stage_cat.is_visible_in_tree()
					and not t._seat_btn.is_visible_in_tree())
			_check(tag + ": no play cards", t.find_child("PlayBattle", true, false) == null
					and t.find_child("PlayCoop", true, false) == null)
			t._lobby_goto(t.TAB_ITEMS, false)
			await _frames(3)
			var gear_r: Rect2 = t._wpn._card.get_global_rect()
			_check("%s: gear page between the bars (%s)" % [tag, gear_r], body.grow(1.0).encloses(gear_r))
			_check(tag + ": no gacha in the gear tab", not t._wpn._gacha.is_visible_in_tree()
					and not t._gacha.is_visible_in_tree())
			# 다른 페이지 본문도 두 바 사이에.
			t._lobby_goto(t.TAB_SHOP, false)
			await _frames(3)
			_check(tag + ": shop card between the bars",
					body.grow(1.0).encloses(t._store.catalog_scroll.get_global_rect()))
			t._store.change(2)  # 골드 교환은 결제 지원 여부와 무관하게 두 상품을 표시한다.
			await _frames(3)
			_check_cards(t._store.body, tag + ": shop")
			t._lobby_goto(t.TAB_CHARS, false)
			await _frames(3)
			var ch: Rect2 = t._char_body.get_global_rect()
			_check(tag + ": character tab row hidden", not t._char_tabs[0].is_visible_in_tree())
			_check(tag + ": character page between the bars (%s)" % ch, body.grow(1.0).encloses(ch))
			t._lobby_goto(t.TAB_BATTLE, false)
			await _frames(3)
			var bt: Rect2 = t._battle.content_rect()
			_check(tag + ": battle page between the bars (%s)" % bt, body.grow(1.0).encloses(bt)
					and bt.size.x <= vp.x)
			t._open_gacha()
			await get_tree().create_timer(0.35).timeout
			var draw: Control = t._draw_book
			var selectors := draw.find_children("*", "Button", false, false)
			_check(tag + ": gacha tab", t._pager.page == t.TAB_GACHA and draw.is_visible_in_tree()
					and not t._chars.is_visible_in_tree() and selectors.size() == 2)
			for k in 2:
				await _tap(selectors[k].get_global_rect().get_center())
				var gr: Rect2 = draw.shelf.get_global_rect().merge(draw.machine.get_global_rect())
				_check("%s: gacha %d between bars %s" % [tag,k,gr], body.grow(1.0).encloses(gr))
				_check("%s: gacha %d shows one machine" % [tag,k], draw.gear == (k == 1)
						and draw.mode == t._gacha_modes()[k] and draw.machine.is_visible_in_tree()
						and draw.shelf.is_visible_in_tree() and not t._gacha.is_visible_in_tree())
			draw.select(0)
			# 탭을 누르면 그 페이지로.
			for i in t.TAB_KINDS.size():
				var at: Vector2 = t._tabs.tab_rect(i).get_center() + tab_r.position
				_mouse(at, true)
				await _frames(1)
				_mouse(at, false)
				await get_tree().create_timer(0.35).timeout
				_check("%s: tab %d opens its page" % [tag, i], t._pager.page == i
						and absf(t._pager.position_pages() - i) < 0.01)
				_check("%s: tab %d only its page drawn" % [tag, i],
						t._pager.slots.filter(func(s: Control) -> bool: return s.visible).size() == 1)
			# 가로로 끌면 이웃으로 (캐릭터 → 멀티 → 캐릭터).
			t._lobby_goto(t.TAB_CHARS, false)
			await _frames(3)
			var mid := body.position + body.size * Vector2(0.08, 0.62)
			await _mouse_drag(mid, Vector2(vp.x * 0.45, 0.0))
			await get_tree().create_timer(0.35).timeout
			_check(tag + ": swipe right goes to multi", t._pager.page == t.TAB_BATTLE)
			_check(tag + ": swipe does not press page buttons", not t._modes.visible
					and (t._matching == null or not t._matching.visible))
			await _mouse_drag(mid + Vector2(0.0, -80.0), Vector2(-vp.x * 0.45, 0.0))
			await get_tree().create_timer(0.35).timeout
			_check(tag + ": swipe left goes to chars", t._pager.page == t.TAB_CHARS)
			# 세로로 끌면 목록만 — 페이지는 그대로.
			t._lobby_goto(t.TAB_SHOP, false)
			await _frames(3)
			t._store.change(1)
			await _frames(3)
			var sr: Rect2 = t._store.catalog_scroll.get_global_rect()
			await _mouse_drag(sr.position + Vector2(sr.size.x * 0.5, sr.size.y * 0.6),
					Vector2(30.0, -200.0))
			await get_tree().create_timer(0.35).timeout
			_check(tag + ": vertical drag keeps the page", t._pager.page == t.TAB_SHOP)
			# 알림 점.
			_check(tag + ": badges", t.tab_badge("shop") == Bm.offered(Bm.DAILY_CAN)
					and t.tab_badge("gacha") == Bm.free_gacha_ready()
					and not t.tab_badge("battle") and not t.tab_badge("items"))
			# 뒤로: 대전 탭이 아니면 대전으로, 대전이면 종료 확인.
			t._lobby_back()
			await get_tree().create_timer(0.35).timeout
			_check(tag + ": back goes to battle", t._pager.page == t.TAB_HOME)
			t._lobby_back()
			await _frames(2)
			_check(tag + ": back on battle asks to quit", t._quit_pop.visible)
			t._quit_pop.visible = false
			# 톱니 = 설정 (바는 숨는다) · 알약 = 업적.
			await _tap(t._gear_btn.get_global_rect().get_center())
			_check(tag + ": gear opens settings", t._preferences != null and t._preferences.visible)
			if t._preferences != null:
				t._preferences.close()
			await _frames(20)
			_check(tag + ": bars back after settings", t._tabs.visible and t._topbar.visible)
			await _tap(t._achv_btn.get_global_rect().get_center())
			_check(tag + ": pill opens achievements", t._achv.visible)
			t._achv.close()
			await _frames(20)
			t._lobby_goto(t.TAB_ITEMS, false)
			await _frames(3)
			t._wpn.book.open_item("yarn")
			await _frames(20)
			_check(tag + ": modal above profile", t._wpn._pop.visible and t._user_hud._card.get_parent() == t._topbar
					and t._wpn._pop.is_greater_than(t._topbar))
			t._wpn.close_pop()
			await _frames(20)
			_check(tag + ": profile restored", t._user_hud._card.get_parent() == t._user_hud)
			print("title menu checked: ", tag)
			t.queue_free()
			await _frames(2)
	ScreenFit.debug_safe = Vector2.ZERO


func _tap(at: Vector2) -> void:
	_mouse(at, true)
	await _frames(1)
	_mouse(at, false)
	await _frames(3)


func _title() -> Node:
	var t: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _frames(3)
	t._dismiss_splash()
	await _frames(3)
	return t


## 휴대폰을 눕히면 세로 판을 가운데에, 세로로 길면 꽉 채운다.
func _test_window_rule() -> void:
	var w := Window.new()
	w.size = Vector2i(1170, 540)
	ScreenFit.fit_window(w)
	_check("landscape keeps portrait board", w.content_scale_size == ScreenFit.WIDE_BASE
			and w.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP)
	w.size = Vector2i(540, 1170)
	ScreenFit.fit_window(w)
	_check("portrait fills", w.content_scale_size == ScreenFit.BASE
			and w.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	w.free()


func _mouse_drag(from: Vector2, by: Vector2) -> void:
	_mouse(from, true)
	await _frames(1)
	if by != Vector2.ZERO:
		for i in 8:
			var m := InputEventMouseMotion.new()
			m.position = from + by * (i + 1) / 8.0
			m.global_position = m.position
			m.relative = by / 8.0
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			get_viewport().push_input(m, true)
			await _frames(1)
	_mouse(from + by, false)
	await _frames(2)


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	get_viewport().push_input(e, true)


## 블록 테를 두르는 카드(UiKit.mark_card)끼리 — 같은 부모 안에서 테까지 겹치지 않고, 부모 폭 안에 선다.
## 어느 화면이든 카드를 mark_card 로 표시하면 이 검사에 걸린다 (2026-12-05).
func _check_cards(root: Node, tag: String) -> void:
	var rim := UiKit.card_rim()
	var by_parent := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
			if c is Control and (c.has_meta(UiKit.CARD_META) or (n == root and c is Button)) and (c as Control).is_visible_in_tree():
				var lst: Array = by_parent.get(n, [])
				lst.append(c)
				by_parent[n] = lst
	var count := 0
	for par: Node in by_parent:
		var cards: Array = by_parent[par]
		var pw: float = (par as Control).size.x if par is Control else INF
		var outer: Array[Rect2] = []
		for c: Control in cards:
			var r := Rect2(c.position, c.size)
			if c.has_meta(UiKit.CARD_META):
				r = r.grow_individual(rim[0], rim[1], rim[2], rim[3])
			outer.append(r)
			count += 1
			_check("%s card inside parent width (%s / %.0f)" % [tag, r, pw],
					r.position.x >= -0.5 and r.end.x <= pw + 0.5)
		for i in outer.size():
			for j in range(i + 1, outer.size()):
				_check("%s cards apart (%s %s)" % [tag, outer[i], outer[j]],
						not outer[i].grow(-0.5).intersects(outer[j].grow(-0.5)))
	_check(tag + " has product cards", count >= 2)


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(name: String, ok: bool) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", name)
