extends Node
## 캐릭터 탭(세로 로비) 캡처 + 업그레이드 확인 — 보유/못 만난 냥이 목록 · 정보 팝업 · 직접 업그레이드 (2026-12-11).
## 실행: godot --path . res://tests/char_coll_shots.tscn -- --sizes=1080x1920,1080x2400 [--out=res://...]
## → <out>/coll_<상태>@<크기>.png, 마지막 줄 `ALL TESTS PASSED`

var _out := "res://.tmp_shots/char_coll"
var _sizes: PackedStringArray = ["1080x1920", "1080x2400"]
var _fails := 0


func _ready() -> void:
	GameState.save_enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--sizes="):
			_sizes = a.get_slice("=", 1).split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_rules()
	for s: String in _sizes:
		var sz := Vector2i(s.get_slice("x", 0).to_int(), s.get_slice("x", 1).to_int())
		var w := get_window()
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = Vector2i(1080, 1920)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
		for i in 3:
			await get_tree().process_frame
		await _run(s)
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED %d" % _fails)
	get_tree().quit()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)


## 저장 규칙: 카드가 들어와도 단계는 그대로, 업그레이드 버튼으로만 오른다.
func _rules() -> void:
	GameState.copies = {}
	GameState.cat_levels = {}
	GameState.copies["black"] = GameState.copies_for("black", 2, 3)  # 옛 세이브처럼 copies 만 — 자동 단계
	_check(GameState.cat_grade("black") == 2, "단계를 박은 적 없는 냥이는 모은 수만큼 (옛 세이브)")
	GameState.add_copy("pirate", false)
	_check(GameState.cat_grade("pirate") == 1, "첫 한 마리 = 합류 1단계")
	for i in 12:
		GameState.add_copy("pirate", false)
	_check(GameState.cat_grade("pirate") == 1, "10마리를 넘게 모아도 저절로 오르지 않는다")
	GameState.gold = GameState.UPGRADE_GOLD[0] - 1
	_check(GameState.cat_cards_ready("pirate") and not GameState.can_upgrade_cat("pirate")
			and not GameState.upgrade_cat("pirate") and GameState.cat_grade("pirate") == 1, "골드가 모자라면 못 올린다")
	GameState.gold = 99999
	_check(GameState.cat_grade_ready("pirate") == 2 and GameState.can_upgrade_cat("pirate"), "업그레이드 가능")
	_check(GameState.copies_have_raw("pirate") == 12 and GameState.copies_have("pirate") == 10,
			"게이지는 필요 수에서 멈추고 숫자는 12/10")
	_check(GameState.copies_to_next("pirate") == 0, "더 모을 것 없음")
	_check(GameState.upgrade_cat("pirate") and GameState.cat_grade("pirate") == 2
			and GameState.gold == 99999 - GameState.UPGRADE_GOLD[0], "업그레이드 → 2단계, 골드 차감")
	_check(not GameState.upgrade_cat("pirate"), "다음 몫이 모자라면 못 올린다")
	_check(GameState.copies_have_raw("pirate") == 2, "남은 2마리는 다음 단계 몫으로")
	GameState.add_copy("black", false)
	_check(GameState.cat_grade("black") == 2, "옛 냥이도 새 카드부터는 박힌다")
	_check(GameState.upgradable_cats() >= 0, "upgradable_cats")


func _run(tag: String) -> void:
	GameState.mobile_override = 1
	GameState.copies = {}
	GameState.cat_levels = {}
	for pair: Array in [["cream", 4, 0], ["cheese", 1, 14], ["black", 1, 4], ["gray", 2, 3],
			["pirate", 3, 99], ["ninja", 3, 151], ["strawberry", 2, 50]]:  # 세 자리 수 99/100·151/100 (2026-12-15 게이지)
		var id := str(pair[0])
		GameState.copies[id] = GameState.copies_for(id, int(pair[1]), int(pair[2]))
		GameState.cat_levels[id] = int(pair[1])  # 단계를 박아 둔다 — cheese·strawberry 는 업그레이드 가능
	GameState.selected_cat = "cheese"
	GameState.gold = 99999
	var t: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _wait()
	t._dismiss_splash()
	t._open_chars()
	await _snap("list", tag)
	t._char_scroll.scroll_vertical = 100000
	await _snap("list_end", tag)
	t._char_scroll.scroll_vertical = 0
	(t._tiles["cheese"] as Button).pressed.emit()
	GameState.gold = GameState.UPGRADE_GOLD[0] - 120  # 카드는 됐는데 골드가 모자람
	GameState.notify_wallet()  # 탭 알림 점도 다시 그린다
	t._refresh_char_page()
	await _snap("pop_gold_short", tag)
	_check(not t._char_upg.disabled and not GameState.can_upgrade_cat("cheese"), "골드만 모자라면 버튼은 눌린다")
	t._char_upg.pressed.emit()
	await _snap("pop_gold_toast", tag)
	_check(GameState.cat_grade("cheese") == 1 and t._toast.visible, "골드 부족 알림, 단계 그대로")
	GameState.gold = 99999
	t._refresh_char_page()
	await _snap("pop_ready", tag)
	_check(t._char_pop.visible and not t._char_upg.disabled, "업그레이드 가능한 냥이 팝업의 버튼이 살아 있다")
	t._char_upg.pressed.emit()
	await _show_steps(t, tag)
	await _snap("pop_upgraded", tag)
	_check(GameState.cat_grade("cheese") == 2, "버튼으로 2단계")
	_check(t._char_upg.disabled, "다음 몫이 모자라면 버튼이 꺼진다")
	t._close_char_pop()
	(t._tiles["robot"] as Button).pressed.emit()
	await _snap("pop_locked", tag)
	_check(not t._char_upg.visible, "잠긴 냥이는 업그레이드 버튼이 없다")
	t._close_char_pop()
	(t._tiles["cream"] as Button).pressed.emit()
	await _snap("pop_max", tag)
	t._close_char_pop()
	await _snap("list_after", tag)
	GameState.mobile_override = -1
	t.queue_free()
	await _wait()


## 업그레이드 연출: 모으기 → 번쩍 → 다 보임 → 누르면 닫힘 (2026-12-12).
func _show_steps(t: Node, tag: String) -> void:
	var u: Control = t._upg_show
	_check(u != null and u.visible, "업그레이드 연출이 뜬다")
	u.set_process(false)
	var at := 0.0
	for step: Array in [["charge", 0.62], ["boom", 1.3], ["star", 1.72], ["done", 2.9]]:
		while at < float(step[1]):
			u._process(0.02)
			at += 0.02
		await _snap("fx_" + str(step[0]), tag)
	u.t = u.T_CHARGE + 0.1
	u.tap()
	_check(u.visible, "번쩍 직후 연타로는 닫히지 않는다")
	u.t = u.T_CHARGE + u.SHOW_LOCK + 0.1
	u.tap()
	_check(not u.visible, "누르면 닫힌다")
	u.set_process(true)


func _wait() -> void:
	for i in 14:
		await get_tree().process_frame


func _snap(name: String, tag: String) -> void:
	await _wait()
	get_viewport().get_texture().get_image().save_png("%s/coll_%s@%s.png" % [_out, name, tag])
