extends Node
## 장비 탭(세로 로비) 캡처 + 업그레이드 확인 — 장착 장비 줄 · 보유/못 얻은 장비 목록 · 정보 팝업 · 직접 업그레이드
## (2026-12-11 원더 "장비도 캐릭터 화면처럼").
## 실행: godot --path . res://tests/gear_coll_shots.tscn -- --sizes=1080x1920,1080x2400 [--out=res://...]
## → <out>/gear_<상태>@<크기>.png, 마지막 줄 `ALL TESTS PASSED`

const Weapons := preload("res://core/scripts/weapons.gd")

var _out := "res://.tmp_shots/gear_coll"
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


## 저장 규칙: 장비 카드가 들어와도 단계는 그대로, 업그레이드 버튼으로만 오른다.
func _rules() -> void:
	GameState.weapon_copies = {"claw": 1 + 10 + 3}  # 옛 세이브처럼 카드만 — 자동 단계
	GameState.weapon_levels = {}
	_check(GameState.weapon_level("claw") == 2, "단계를 박은 적 없는 장비는 모은 수만큼 (옛 세이브)")
	GameState.gold = 99999
	GameState.cans = 999  # 장비 뽑기는 캔으로만 (2026-12-13)
	var got := GameState.draw_weapons(10)
	_check(got.size() == 10, "장비 10장 뽑기")
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	# 뽑기와 같은 길 — 카드가 들어오기 전에 단계를 박는다
	GameState._pin_weapon("yarn")
	GameState.weapon_copies["yarn"] = 1
	_check(GameState.weapon_level("yarn") == 0 or GameState.weapon_level("yarn") == 1, "첫 장")
	GameState._pin_weapon("yarn")
	GameState.weapon_copies["yarn"] = 1 + 12
	_check(GameState.weapon_level("yarn") == 1, "10장을 넘게 모아도 저절로 오르지 않는다")
	GameState.gold = Weapons.LV_GOLD[0] - 1
	_check(GameState.weapon_cards_ready("yarn") and not GameState.can_upgrade_weapon("yarn")
			and not GameState.upgrade_weapon("yarn") and GameState.weapon_level("yarn") == 1
			and GameState.gold == Weapons.LV_GOLD[0] - 1, "골드가 모자라면 못 올리고 골드도 그대로")
	_check(GameState.upgradable_weapons() == 0, "골드가 모자라면 알림 점 없음")
	GameState.gold = 99999
	_check(GameState.weapon_level_ready("yarn") == 2 and GameState.can_upgrade_weapon("yarn"), "업그레이드 가능")
	_check(GameState.weapon_progress("yarn") == [12, 10], "게이지 숫자는 12 / 10")
	_check(GameState.upgradable_weapons() == 1, "업그레이드 가능 장비 수")
	_check(GameState.upgrade_weapon("yarn") and GameState.weapon_level("yarn") == 2
			and GameState.gold == 99999 - Weapons.LV_GOLD[0], "업그레이드 → 2단계, 골드 차감")
	_check(not GameState.upgrade_weapon("yarn"), "다음 몫이 모자라면 못 올린다")
	_check(GameState.weapon_progress("yarn") == [2, 40], "남은 2장은 다음 단계 몫으로")
	_check(GameState.weapon_pool().has("yarn"), "만렙 카드 전에는 뽑기에 남는다")


func _run(tag: String) -> void:
	GameState.mobile_override = 1
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	for pair: Array in [["claw", 2, 14], ["yarn", 1, 3], ["paw", 4, 0], ["hook", 1, 0],
			["nade", 3, 99], ["spring", 3, 151]]:  # 세 자리 수 99/100·151/100 (2026-12-15 게이지)
		var id := str(pair[0])
		var n := 0
		for i in int(pair[1]):
			n += Weapons.LV_COPIES[i]
		GameState.weapon_copies[id] = n + int(pair[2])
		GameState.weapon_levels[id] = int(pair[1])  # claw 는 업그레이드 가능(14/40 → 아님), 아래에서 맞춘다
	GameState.weapon_copies["claw"] = 1 + 10 + 40 + 5  # 2단계인데 카드는 3단계 몫까지 — 업그레이드 가능
	GameState.weapon_equipped = "claw"
	GameState.gold = 99999
	var t: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _wait()
	t._dismiss_splash()
	t._lobby_goto(t.TAB_ITEMS, false)
	var w: Control = t._wpn
	w.refresh()
	await _snap("list", tag)
	_check(t.tab_badge("items"), "장비 탭 알림 점")
	(w._tiles_by["claw"] as Button).pressed.emit()
	GameState.gold = Weapons.LV_GOLD[1] - 200  # 카드는 됐는데 골드가 모자람
	GameState.notify_wallet()  # 탭 알림 점도 다시 그린다
	w.refresh()
	await _snap("pop_gold_short", tag)
	_check(not w._upg_btn.disabled and not GameState.can_upgrade_weapon("claw"), "골드만 모자라면 버튼은 눌린다")
	_check(not t.tab_badge("items"), "골드가 모자라면 장비 탭 알림 점 없음")
	w._upg_btn.pressed.emit()
	await _snap("pop_gold_toast", tag)
	_check(GameState.weapon_level("claw") == 2 and t._toast.visible, "골드 부족 알림, 단계 그대로")
	GameState.gold = 99999
	w.refresh()
	await _snap("pop_ready", tag)
	_check(w.pop_open() and not w._upg_btn.disabled, "업그레이드 가능한 장비 팝업의 버튼이 살아 있다")
	w._upg_btn.pressed.emit()
	await _show_steps(t, tag)
	await _snap("pop_upgraded", tag)
	_check(GameState.weapon_level("claw") == 3, "버튼으로 3단계")
	_check(w._upg_btn.disabled, "다음 몫이 모자라면 버튼이 꺼진다")
	w.close_pop()
	(w._tiles_by["yarn"] as Button).pressed.emit()
	await _snap("pop_owned", tag)
	_check(not w._equip_btn.disabled, "장착하지 않은 장비는 장착 버튼이 살아 있다")
	w._equip_btn.pressed.emit()
	_check(GameState.equipped_weapon() == "yarn", "장착")
	w.close_pop()
	(w._tiles_by["drill"] as Button).pressed.emit()
	await _snap("pop_locked", tag)
	_check(not w._upg_btn.visible and not w._equip_btn.visible, "못 얻은 장비는 버튼이 없다")
	w.close_pop()
	(w._tiles_by["paw"] as Button).pressed.emit()
	await _snap("pop_max", tag)
	w.close_pop()
	await _snap("list_after", tag)
	GameState.weapon_equipped = ""
	w.refresh()
	await _snap("list_bare", tag)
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
	get_viewport().get_texture().get_image().save_png("%s/gear_%s@%s.png" % [_out, name, tag])
