extends Node
## 냥이 무기 점검 (docs/systems/weapons.md) — 1080×1920 세로.
## 스테이지·무한 각각 무기를 들고 판을 열어: 스킬 버튼(무기 그림) → 쏘기(발사체·타격 그림) →
## 쿨타임 덮개, 리플레이에서 같은 그림이 다시 보이는지, 대전에는 버튼이 없는지,
## 로비 '무기' 알약 → 무기 화면 → 뽑기 결과까지 찍는다.
## 실행: godot --path . res://tests/weapon_shots.tscn -- --bm-test → .tmp_shots/weapons/*.png, 끝에 ALL TESTS PASSED

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/weapons"
const Weapons := preload("res://core/scripts/weapons.gd")

var _fail := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_check("--bm-test" in OS.get_cmdline_user_args(), "run with -- --bm-test (sandboxed save)")
	if _fail > 0:  # 실제 저장 파일에 골드·장비를 쓰게 되므로 여기서 멈춘다 (2026-12-12)
		get_tree().quit(1)
		return
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	GameState.touch_layout = {}
	Sfx.live_mute = true
	await _fit(Vector2i(1080, 1920))
	var plan := [[GameState.MODE_CLASSIC, "yarn", 4, "stage"], [GameState.MODE_ENDLESS, "paw", 3, "endless"],
			[GameState.MODE_CLASSIC, "claw", 4, "stage_claw"],
			# 원더 추가 3종 (2026-12-09)
			[GameState.MODE_ENDLESS, "hook", 4, "endless_hook"], [GameState.MODE_CLASSIC, "drill", 3, "stage_drill"],
			[GameState.MODE_ENDLESS, "nade", 4, "endless_nade"]]
	for p: Array in plan:
		await _game(int(p[0]), str(p[1]), int(p[2]), str(p[3]))
	await _battle()
	await _title()
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.save_game()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _own(id: String, lv: int) -> void:
	var n := 0
	for i in lv:
		n += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {id: n}
	GameState.weapon_equipped = id


func _game(mode: int, id: String, lv: int, tag: String) -> void:
	_own(id, lv)
	GameState.mode = mode
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	inst.get_node("TouchControls").visible = true
	await _secs(0.5)
	var b: EscapeBoard = inst.get_node("Board")
	_check(b.weapons and b.weapon_id == id and b.weapon_lv == lv, "%s: board holds %s Lv%d" % [tag, id, lv])
	var btn: Control = inst.get_node("TouchControls/SkillButton")
	_check(btn != null and btn.visible, "%s: skill button shown" % tag)
	# 냥이 둘레에 블록을 깐다
	var bottom := b.rows - 1
	for y in range(bottom - 1, bottom + 1):
		for x in range(0, 10):
			if x != 2:
				b.grid[Vector2i(x, y)] = "T" if (x + y) % 2 == 0 else "L"
	for x in range(4, 8):
		b.grid[Vector2i(x, bottom - 4)] = "J"
	for y in range(bottom - 7, bottom - 4):
		for x in range(0, 5):
			b.grid[Vector2i(x, y)] = "Z" if (x + y) % 2 == 0 else "O"
	b.grid[Vector2i(4, bottom - 2)] = "S"
	b.grid[Vector2i(5, bottom - 3)] = "S"
	b.player.position = Vector2(2.5 * b.CELL, (bottom - 2) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	b.player.facing = 1
	if mode == GameState.MODE_ENDLESS:
		b.lava_y = (bottom + 6) * b.CELL
	await _frames(3)
	_shot("%s_0_ready" % tag)
	var before := b.grid.size()
	var y_before := b.player.position.y
	if id == "drill":
		_check(b.weapon_fire(1), "%s: drill sideways" % tag)  # ◀▶ 를 누른 채 쓴 것과 같다
	else:
		_tap_skill()
	await _secs(0.07)
	_shot("%s_1_fire" % tag)
	await _secs(0.2)
	_shot("%s_1b_mid" % tag)
	await _secs(0.4)
	if id == "hook":
		_check(b.player.position.y < y_before - b.CELL, "%s: hook pulled the cat up (%.0f → %.0f)" % [tag, y_before, b.player.position.y])
	else:
		_check(b.grid.size() < before, "%s: blocks broken (%d → %d)" % [tag, before, b.grid.size()])
	if id == "hook" and Weapons.stat("hook", "charges", lv) > 1:
		_check(b.weapon_cd == 0.0 and b.weapon_chain == 1, "%s: hook can go once more before cooldown" % tag)
	else:
		_check(b.weapon_cd > 8.0, "%s: cooldown running (%.1f)" % [tag, b.weapon_cd])
		await _frames(2)
		_check(float(btn.get("cool")) > 0.5, "%s: button shows cooldown" % tag)
	_shot("%s_2_cool" % tag)
	# 리플레이 기록에 무기 그림이 있다
	var rep: Dictionary = b.rec_export()
	var wn := 0
	for e: Array in rep.fx:
		wn += 1 if e.size() > 2 and str(e[1]) == "ar" and str(e[2]) == "wfx" else 0
	_check(wn >= 1, "%s: replay records weapon fx (%d)" % [tag, wn])
	_check(str((rep.rules as Dictionary).get("weapon", "")) == id, "%s: replay rules carry weapon" % tag)
	inst.queue_free()
	await _frames(4)
	Replays._pending = Replays.normalize(Replays.decode(Replays.encode(rep, 10000000)))
	Replays._pending_head = "테스트냥"
	var view: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(view)
	await _frames(2)
	var drv: Node = view.replay_driver
	var vb: EscapeBoard = view.board
	var vbtn: Node = view.get_node_or_null("TouchControls/SkillButton")
	_check(vbtn == null or not (vbtn as Control).visible, "%s: no skill button in replay" % tag)
	var saw := false
	var t0 := Time.get_ticks_msec()
	while not drv.done and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
		if not saw and not vb.wfx.is_empty():
			saw = true
			drv.running = false
			await _frames(2)
			_shot("%s_3_replay" % tag)
			drv.running = true
	_check(saw, "%s: replay shows the weapon shot" % tag)
	drv.seek_ratio(0.0)
	await _frames(2)
	_check(vb.wfx.is_empty(), "%s: seek clears weapon fx" % tag)
	view.queue_free()
	await _frames(4)


func _tap_skill() -> void:
	var ev := InputEventAction.new()
	ev.action = "skill"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = "skill"
	up.pressed = false
	Input.parse_input_event(up)


func _battle() -> void:
	_own("claw", 1)
	GameState.mode = GameState.MODE_CLASSIC
	var path := "res://mobile/battle/battle_main.tscn"
	if not ResourceLoader.exists(path):
		print("  (battle scene not found — skipped)")
		return
	var inst: Node = (load(path) as PackedScene).instantiate()
	add_child(inst)
	await _secs(0.5)
	var b: EscapeBoard = inst.get_node("Board")
	var btn: Node = inst.get_node_or_null("TouchControls/SkillButton")
	_check(b.weapons and b.weapon_id == "claw", "battle: weapon on the board (원더: 대전도 스킬)")
	_check(btn != null and (btn as Control).visible, "battle: skill button shown")
	# 카운트다운이 끝나고 냥이를 움직일 수 있을 때까지
	var t0 := Time.get_ticks_msec()
	# 3·2·1 동안은 playing 이 참이어도 판이 멈춰 있다(is_paused) — 그 사이 스킬을 누르면 아무 일도 없다.
	while (not b.playing or b.is_paused or b._weapon_frozen()) and Time.get_ticks_msec() - t0 < 15000:
		await _frames(1)
	# 부순 칸은 상대 거울로 가는 격자 바뀜에 실린다
	var bottom := b.rows - 1
	b.player.position = Vector2(4.5 * b.CELL, (bottom - 1) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	for x in range(3, 7):
		b.grid[Vector2i(x, bottom - 4)] = "J"
	# 대전 판은 뜬 칸이 늘 떨어진다(2026-12-09 방해 칸 물리) — 양 끝에 기둥을 세워 줄을 받친다. 안 받치면 스킬이 닿기 전에
	# 줄이 내려앉아 빈 칸을 맞힌다.
	for y in range(bottom - 3, bottom):
		b.grid[Vector2i(2, y)] = "J"
		b.grid[Vector2i(7, y)] = "J"
	b.grid[Vector2i(2, bottom - 4)] = "J"
	b.grid[Vector2i(7, bottom - 4)] = "J"
	await _frames(3)
	var before := b.grid.size()
	_tap_skill()
	await _secs(0.07)
	_shot("battle")
	await _secs(0.6)
	_check(b.grid.size() < before, "battle: skill breaks blocks (%d → %d)" % [before, b.grid.size()])
	var shadow: Dictionary = b.get("_shadow")
	_check(shadow != null and shadow.size() == b.grid.size(), "battle: broken cells sent to the mirror")
	inst.queue_free()
	await _frames(4)


func _title() -> void:
	GameState.weapon_copies = {"claw": 2}
	GameState.weapon_equipped = "claw"
	GameState.gold = 5000
	GameState.cans = 500  # 2026-12-13: 장비 뽑기는 캔
	var t: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	add_child(t)
	await _secs(0.8)
	if t.get("_splash"):
		t._set_splash(false)
	await _secs(0.3)
	# 2026-12-09 무기는 로비 `아이템` 탭 (뽑기는 `뽑기` 탭, 2026-12-12) — 예전 플레이 탭 알약은 없다.
	t._lobby_goto(t.TAB_ITEMS, false)
	await _secs(0.3)
	_check(t._wpn != null and t._wpn.is_visible_in_tree(), "lobby: items tab shows the weapon page")
	_shot("title_items")
	t._lobby_goto(t.TAB_GACHA, false)
	t._set_gacha_tab(t._gacha_modes().find(GameState.GACHA_GEAR))
	await _secs(0.3)
	_shot("panel")
	var cans0: int = GameState.cans
	t._gacha_n[GameState.GACHA_GEAR] = 10
	t._on_gacha(GameState.GACHA_GEAR)
	t._pull_t = 99.0
	await _secs(1.4)
	_check(t._gacha_result.visible, "panel: result shown after 10 pulls")
	_check(GameState.cans == cans0 - Weapons.GACHA_BULK_PRICE, "panel: 10 pulls cost %d cans" % Weapons.GACHA_BULK_PRICE)
	_shot("panel_result")
	t._close_gacha()
	await _frames(3)
	_shot("panel_after")
	await _frames(3)
	t.queue_free()
	await _frames(4)


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
	await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, name])


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_fail += 1
		print("  FAIL ", what)
