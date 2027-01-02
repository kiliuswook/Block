extends Node
## 냥이 무기 회귀 테스트 — docs/systems/weapons.md
## 실행: godot --headless --path . res://tests/test_weapons.tscn → ALL TESTS PASSED

const Weapons := preload("res://core/scripts/weapons.gd")
const RunSuspend := preload("res://core/scripts/run_suspend.gd")
const TouchLayout := preload("res://core/scripts/touch_layout.gd")
const DT := 1.0 / 60.0

var failures := 0
var board: Node2D
var player: Node2D
var start_cd := 0.0  # 판을 연 순간의 쿨타임 (2026-12-20: 판 시작에도 쿨타임부터)


func _ready() -> void:
	GameState.save_enabled = false
	_test_tables()
	_test_gacha()
	_test_board(GameState.MODE_CLASSIC)
	_test_board(GameState.MODE_ENDLESS)
	_test_keys()
	_test_stack_order()
	_test_starter_gear()
	_test_no_dash()
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	board.queue_free()
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), failures)


## 떨어지는 블록 순서가 뒤바뀌어도(장풍으로 먼저 나온 블록이 나중 블록 위로 간 경우) 아래 블록을 따라 내려온다 —
## 떨어지는 블록 위에 '앉아' 앉은 블록 고정(pin_landed)에 걸려 공중에 멈추던 문제 (2026-12-19 원더 제보 "멀티에서 블록이 공중에서 멈춤").
func _test_stack_order() -> void:
	for mode in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		var tag := "stage" if mode == GameState.MODE_CLASSIC else "endless"
		_new_board(mode, "", 0)
		board.playing = true
		board.pin_landed = true
		var r: int = board.rows - 1
		_cat_at(Vector2i(0, r), 1)
		# 먼저 나온 블록(0번)이 위, 나중 블록(1번)이 바로 아래 — 둘 다 떨어지는 중
		board.loose.append({"t": "O", "r": 0, "p": Vector2i(5, r - 12), "s": 1, "ft": 0.0, "lt": 0.0, "o": -1, "f0": r - 12})
		board.loose.append({"t": "O", "r": 0, "p": Vector2i(5, r - 10), "s": 1, "ft": 0.0, "lt": 0.0, "o": -1, "f0": r - 10})
		for k in int(8.0 / DT):
			board._step_loose(DT)
		var top_y := 999
		for c: Vector2i in board.grid:
			top_y = mini(top_y, c.y)
		_check(board.loose.is_empty() and board.grid.size() == 8 and top_y >= r - 4,
				tag + ": upper block follows the lower falling block down (no mid-air stop, top row %d)" % top_y)


## 대시 없음 판 (2026-12-17 원더 "좌우 대쉬기능을 제거") — 대시 키를 눌러도 대시가 나가지 않는다.
## 맨 끝에 둔다: 프레임이 흐르지 않아 눌린 키(just pressed)가 뒤 시험까지 남는다.
func _test_no_dash() -> void:
	_new_board(GameState.MODE_ENDLESS, "", 0)
	board.playing = true
	board.no_dash = true
	_cat_at(Vector2i(4, board.rows - 1), 1)
	Input.action_press("dash")
	player._physics_process(DT)
	_check(player.dash_timer <= 0.0, "no dash when no_dash")
	board.no_dash = false
	player.dash_cooldown = 0.0
	player._physics_process(DT)
	_check(player.dash_timer > 0.0, "dash still works on boards without no_dash (PC)")
	Input.action_release("dash")


func _test_tables() -> void:
	# 냥이와 같은 단계표 1·10·40·100 (2026-12-10 원더: 장비도 캐릭터와 같은 시스템)
	_check(Weapons.LV_COPIES == [1, 10, 40, 100] and Weapons.copies_max() == 151, "levels: same table as cats")
	_check(Weapons.level_of(0) == 0 and Weapons.level_of(1) == 1 and Weapons.level_of(10) == 1 and Weapons.level_of(11) == 2
			and Weapons.level_of(Weapons.copies_max()) == Weapons.LV_MAX and Weapons.LV_MAX == 4, "levels: 0/1/10/11/max=4")
	_check(Weapons.progress(2) == [1, 10], "progress: 2 copies = 1/10 toward grade 2")
	# 예전 저장(1·4·10·25)은 같은 단계 · 같은 진행 비율로
	_check(Weapons.convert_old(0) == 0 and Weapons.convert_old(1) == 1 and Weapons.convert_old(5) == 11
			and Weapons.convert_old(3) == 6 and Weapons.convert_old(40) == 151, "old save: same grade + ratio")
	_check(Weapons.icon("claw", 1) == "wpn_claw.png" and Weapons.icon("claw", 3) == "wpn_claw_3.png", "icon: per grade")
	# 원더 세부안: 직선 1→4발 · 부채꼴 2→5발 · 근접 길이·각도 증가
	_check(Weapons.stat("claw", "shots", 1) == 1 and Weapons.stat("claw", "shots", 4) == 4, "claw: 1 → 4 shots")
	_check(Weapons.stat("yarn", "rays", 1) == 2 and Weapons.stat("yarn", "rays", 4) == 5, "yarn: 2 → 5 shots")
	var grows := true
	for lv in range(2, Weapons.LV_MAX + 1):
		grows = grows and Weapons.stat("paw", "reach", lv) > Weapons.stat("paw", "reach", lv - 1) 				and Weapons.stat("paw", "arc", lv) > Weapons.stat("paw", "arc", lv - 1)
	_check(grows, "paw: reach and arc grow every level")
	# 원더 추가 3종 (2026-12-09): 갈고리 사거리·연속 2회 · 드릴 칸 수 · 수류탄 범위·폭탄
	_check(Weapons.IDS.size() == 9 and Weapons.stat("hook", "range", 4) > Weapons.stat("hook", "range", 1)
			and Weapons.stat("hook", "charges", 1) == 1 and Weapons.stat("hook", "charges", 4) == 2, "hook: range grows, up to 2 in a row")
	_check(Weapons.stat("drill", "cells", 4) > Weapons.stat("drill", "cells", 1), "drill: more cells")
	_check(Weapons.stat("nade", "size", 1) == 3 and Weapons.stat("nade", "size", 4) > 3
			and Weapons.stat("nade", "size", 2) == 5 and Weapons.stat("nade", "round", 2) == 2, "nade: 3×3 → diamond → round → 5×5")
	for id in Weapons.IDS:
		_check(Weapons.effect_text(id, 1) != "" and not "%" in Weapons.effect_text(id, 4), "%s: effect text" % id)
	_check(Weapons.price(1) == Weapons.GACHA_PRICE and Weapons.price(10) == Weapons.GACHA_BULK_PRICE,
			"price: 1 and 10")
	_check(is_equal_approx(Weapons.COOLDOWN, 10.0), "cooldown: 10 s (원더)")
	# 째깍 폭탄 (2026-12-20 원더): 5초 심지 · 십자 5 → 3×3 9칸이 최대, 단계는 쿨타임 16 → 14 → 12 → 10초 (2026-12-21 원더)
	_check(Weapons.IDS[-1] == "bomb" and is_equal_approx(Weapons.PLANT_FUSE, 5.0) and Weapons.CODE["bomb"] == 8,
			"bomb: last id, 5 s fuse, replay code 8")
	var sizes: Array = []
	for lv in range(1, Weapons.LV_MAX + 1):
		sizes.append(Weapons.area("bomb", lv).size())
	_check(sizes == [5, 5, 9, 12], "bomb: blast cells per grade %s (+ · + · 3×3 · 3×3 + up/left/right)" % str(sizes))
	var a4 := Weapons.area("bomb", 4)
	_check(a4.has(Vector2i(0, -2)) and a4.has(Vector2i(-2, 0)) and a4.has(Vector2i(2, 0)) and not a4.has(Vector2i(0, 2))
			and not Weapons.area("bomb", 2).has(Vector2i(1, 1)), "bomb: Lv2 is a +, Lv4 reaches 2 up/left/right but not down")
	var cds: Array = []
	for lv in range(1, Weapons.LV_MAX + 1):
		cds.append(int(Weapons.cooldown("bomb", lv)))
	_check(cds == [16, 14, 14, 14], "bomb: cooldown per grade %s" % str(cds))
	_check(Weapons.start_cooldown("bomb", 4) > Weapons.start_cooldown("claw", 4) and int(Weapons.start_cooldown("bomb", 1)) == 16
			and Weapons.cooldown("nade", 1) == Weapons.COOLDOWN and Weapons.cooldown("nade", 4) == Weapons.COOLDOWN,
			"bomb: start cooldown 16 s (others 10), other gear stays 10 s")
	_check(Weapons.effect_text("bomb", 4).contains("14") and Weapons.effect_text("bomb", 1).contains("16"),
			"bomb: info shows the cooldown (%s)" % Weapons.effect_text("bomb", 1))
	_check(Weapons.area("nade", 2).size() == 13, "nade: same area helper (diamond 13)")


## 처음 실행 선물: 발톱 빔 1장·1단계·맨손이면 장착, 이미 다른 장비를 끼고 있으면 그대로 (2026-12-24)
func _test_starter_gear() -> void:
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = ""
	GameState.grant_starter_gear()
	_check(int(GameState.weapon_copies.get("claw", 0)) == 1 and GameState.weapon_level("claw") == 1
			and GameState.equipped_weapon() == "claw", "starter: claw beam Lv1 given and auto-equipped")
	GameState.weapon_copies = {"yarn": 1}
	GameState.weapon_levels = {"yarn": 1}
	GameState.weapon_equipped = "yarn"
	GameState.grant_starter_gear()
	_check(GameState.equipped_weapon() == "yarn" and GameState.weapon_level("claw") == 1,
			"starter: keeps the gear already equipped")


func _test_gacha() -> void:
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = ""
	GameState.gold = 100000
	GameState.cans = Weapons.GACHA_PRICE - 1
	_check(GameState.draw_weapons(1).is_empty() and GameState.cans == Weapons.GACHA_PRICE - 1
			and GameState.gold == 100000, "gacha: cans only — gold does not buy gear (2026-12-13)")
	GameState.cans = 1000
	var got := GameState.draw_weapons(10)
	_check(got.size() == 10 and GameState.cans == 1000 - Weapons.GACHA_BULK_PRICE and GameState.gold == 100000,
			"gacha: 10 pulls charged in cans")
	_check(GameState.equipped_weapon() != "", "gacha: first weapon auto-equipped")
	var fresh := 0
	for g: Dictionary in got:
		fresh += 1 if g.fresh else 0
	var owned := 0
	for id in Weapons.IDS:
		owned += 1 if GameState.weapon_level(id) > 0 else 0
	_check(fresh == owned, "gacha: one NEW per weapon obtained")
	# 만렙은 빠진다
	GameState.weapon_copies = {}
	for id in Weapons.IDS:
		GameState.weapon_copies[id] = Weapons.copies_max()
	GameState.weapon_copies["paw"] = Weapons.copies_max() - 2
	var g2 := GameState.draw_weapons(10)
	_check(g2.size() == 2 and str(g2[0].id) == "paw", "gacha: only non-max weapons, stops at cap")
	_check(GameState.weapon_capacity() == 0 and GameState.draw_weapons(1).is_empty(), "gacha: all max → no pull")
	_check(GameState.equip_weapon("yarn") and GameState.equipped_weapon() == "yarn", "equip: one at a time")
	GameState.weapon_copies = {"claw": 1}
	_check(not GameState.equip_weapon("paw"), "equip: not owned refused")
	var d := GameState.save_dict()
	_check(d.has("weapon_copies") and d.has("weapon_equipped"), "save: weapon fields")


func _new_board(mode: int, wid: String, lv: int) -> void:
	if board != null:
		board.queue_free()
	GameState.mode = mode
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}  # 단계를 박지 않은 장비 = 모은 카드만큼 (직접 업그레이드는 test 밖)
	if wid != "":
		var n := 0
		for i in lv:
			n += Weapons.LV_COPIES[i]
		GameState.weapon_copies[wid] = n
	GameState.weapon_equipped = wid
	board = load("res://core/scripts/escape_board.gd").new()
	player = load("res://core/scripts/player.gd").new()
	player.name = "Player"
	board.add_child(player)
	add_child(board)
	board.weapons = true
	board.start_game()
	board.bombs = true
	board.haz_manual = true
	board.grid.clear()
	board.ore.clear()
	board.piece_type = ""
	board.loose.clear()
	start_cd = board.weapon_cd
	board.weapon_cd = 0.0  # 아래 시험들은 바로 쏜다 — 판 시작 쿨타임은 start_cd 로 따로 본다


func _cat_at(c: Vector2i, facing: int) -> void:
	player.position = Vector2((c.x + 0.5) * EscapeBoard.CELL, (c.y + 0.5) * EscapeBoard.CELL)
	player.facing = facing


## 냥이 위 칸들에 블록 — 옆 칸 암반에 붙여 둬서 무한에서도 내려앉지 않는다.
func _stack(x: int, ys: Array) -> void:
	var side := x + 1 if x + 1 < EscapeBoard.COLS else x - 1
	for y: int in ys:
		board.grid[Vector2i(x, y)] = "I"
		board.grid[Vector2i(side, y)] = "I"
		board.anchor[Vector2i(side, y)] = true


func _run(sec: float) -> void:
	for i in int(sec / DT):
		board._plant_step(DT)
		board._weapon_step(DT)
		board._bomb_step(DT)  # 불붙은 폭탄(심지 0)이 터진다 — 판 폭탄은 haz_manual 이라 새로 떨어지지 않는다
		board._age_fx(DT)


func _test_board(mode: int) -> void:
	var tag := "stage" if mode == GameState.MODE_CLASSIC else "endless"
	var r: int = board.rows - 2 if board != null else 20
	# 맨손 — 스킬 없음
	_new_board(mode, "", 0)
	r = board.rows - 1  # 맨 아래 줄 — 무한은 부순 뒤 뜬 칸이 내려앉는다
	_check(board.weapon_id == "" and not board.weapon_fire(), tag + ": bare hands cannot fire")
	# 직선 Lv1: 위로 한 발, 블록 1칸, 닿는 시각에 부서진다, 쿨타임 10초
	_new_board(mode, "claw", 1)
	_check(is_equal_approx(start_cd, Weapons.START_COOLDOWN) and start_cd >= Weapons.COOLDOWN,
			tag + ": cooldown already running at start (2026-12-20 원더)")
	board.weapon_cd = start_cd
	_check(not board.weapon_ready() and not board.weapon_fire() and board.weapon_cd_frac() > 0.99, tag + ": not usable at start")
	_run(Weapons.START_COOLDOWN)
	_check(board.weapon_id == "claw" and board.weapon_lv == 1 and board.weapon_ready(), tag + ": claw ready after the start cooldown")
	_cat_at(Vector2i(4, r), 1)
	_stack(4, [r - 2, r - 3])
	board.grid[Vector2i(6, r)] = "I"  # 옆은 안 맞는다
	_check(board.weapon_fire(), tag + ": claw fires")
	_check(board.grid.has(Vector2i(4, r - 2)), tag + ": claw hit waits for travel")
	_run(0.4)
	_check(not board.grid.has(Vector2i(4, r - 2)) and board.grid.has(Vector2i(4, r - 3)) and board.grid.has(Vector2i(6, r)),
			tag + ": claw Lv1 breaks 1 block straight up")
	_check(not board.weapon_fire() and board.weapon_cd > 9.0, tag + ": cooldown blocks re-fire")
	_run(Weapons.COOLDOWN)
	_check(board.weapon_ready(), tag + ": ready after 10 s")
	_check(board.wfx.size() == 0, tag + ": shot fx expired")
	# 직선 Lv3: 3발이 잇달아 위로 3칸
	_new_board(mode, "claw", 3)
	_cat_at(Vector2i(4, r), 1)
	_stack(4, [r - 2, r - 3, r - 4, r - 5])
	board.weapon_fire()
	# 2026-12-15: 한 발씩 SHOT_GAP 텀을 두고 — 처음엔 1발만, 텀마다 1발씩 늘어 3발
	_check(board.wfx.size() == 1 and board.weapon_shots.size() == 2, tag + ": claw Lv3 fires 1 now, 2 queued")
	_run(Weapons.SHOT_GAP + 0.02)
	_check(board.wfx.size() == 2, tag + ": claw 2nd shot after gap")
	_run(Weapons.SHOT_GAP)
	_check(board.weapon_shots.is_empty(), tag + ": claw Lv3 = 3 shots (all left)")
	_run(0.8)
	_check(board.weapon_breaks == 3 and board.grid.has(Vector2i(4, r - 5)), tag + ": claw Lv3 digs 3 cells up")
	# 암반은 막는다
	_new_board(mode, "claw", 4)
	_cat_at(Vector2i(4, r), 1)
	board.grid[Vector2i(4, r - 2)] = "I"
	board.anchor[Vector2i(4, r - 2)] = true
	_stack(4, [r - 3])
	board.weapon_fire()
	_run(0.8)
	_check(board.grid.has(Vector2i(4, r - 2)) and board.grid.has(Vector2i(4, r - 3)), tag + ": bedrock stops the shot")
	board.anchor.clear()
	# 부채꼴 Lv1 = 2발, Lv4 = 5발 — 위쪽 한 줄에 발마다 1칸씩
	for lv in [1, 4]:
		_new_board(mode, "yarn", lv)
		_cat_at(Vector2i(4, r), 1)
		for x in EscapeBoard.COLS:
			board.grid[Vector2i(x, r - 3)] = "O"
			board.grid[Vector2i(x, r - 4)] = "O"
			board.anchor[Vector2i(x, r - 4)] = true  # 위 줄은 암반 — 한 줄만 맞는다
		var want := Weapons.stat("yarn", "rays", lv)
		board.weapon_fire()
		_check(board.wfx.size() == want, tag + ": yarn Lv%d = %d shots" % [lv, want])
		_run(0.6)
		_check(board.weapon_breaks == want, tag + ": yarn Lv%d breaks %d blocks (%d)" % [lv, want, board.weapon_breaks])
		board.anchor.clear()
	# 근접 Lv1: 바라보는 쪽 짧은 부채꼴 — 앞·앞 위는 맞고, 먼 칸·등 뒤는 안 맞는다
	_new_board(mode, "paw", 1)
	_cat_at(Vector2i(4, r), -1)
	board.grid[Vector2i(3, r)] = "T"
	_stack(3, [r - 1])
	board.grid[Vector2i(1, r)] = "T"  # 3칸 앞은 밖
	board.grid[Vector2i(5, r)] = "T"  # 등 뒤
	var s0: int = board.run_score
	board.weapon_fire()
	_run(0.2)
	_check(not board.grid.has(Vector2i(3, r)) and not board.grid.has(Vector2i(3, r - 1))
			and board.grid.has(Vector2i(1, r)) and board.grid.has(Vector2i(5, r)), tag + ": paw arc in front only")
	_check(board.run_score > s0 and board.weapon_breaks == 2, tag + ": breaks score")
	# 근접 Lv4: 더 길고 넓다 — 3칸 앞·머리 위까지
	_new_board(mode, "paw", 4)
	_cat_at(Vector2i(5, r), -1)
	board.grid[Vector2i(3, r)] = "T"
	_stack(4, [r - 2])
	board.weapon_fire()
	_run(0.2)
	_check(board.weapon_breaks == 2, tag + ": paw Lv4 reaches farther and wider (%d)" % board.weapon_breaks)
	# 떨어지는 블록은 맞은 한 칸만 (2026-12-15 원더 "블록 전체가 아닌 한 칸")
	_new_board(mode, "claw", 1)
	board.loose.append({"t": "O", "r": 0, "p": Vector2i(4, r - 5), "s": 0, "ft": 0.0, "lt": 0.0, "o": -1, "f0": 0.0})
	var cells: Array = board._loose_cells(board.loose[0])
	var cx: int = (cells[0] as Vector2i).x
	_cat_at(Vector2i(cx, r), 1)
	board.weapon_fire()
	_run(0.5)
	_check(board.loose.size() == 1 and board._loose_cells(board.loose[0]).size() == 3 and board.weapon_breaks == 1,
			tag + ": falling piece loses 1 cell")
	_run(Weapons.COOLDOWN)
	board.weapon_fire()
	_run(0.5)
	_check(board.loose.size() == 1 and board._loose_cells(board.loose[0]).size() == 2, tag + ": next shot takes the next cell")
	# 기록: 규칙에 무기가 남는다
	var rules: Dictionary = board.rec_export().get("rules", {})
	_check(bool(rules.get("weapons", false)) and str(rules.get("weapon", "")) == "claw", tag + ": replay rules carry weapon")
	_test_new(mode, tag, r)


func _phys(sec: float) -> void:
	for i in int(sec / DT):
		board._plant_step(DT)
		board._weapon_step(DT)
		player._physics_process(DT)
		board._age_fx(DT)


func _test_new(mode: int, tag: String, r: int) -> void:
	# 갈고리 Lv1: 오른쪽 위 블록 턱에 걸어 그 위로 올라선다 (6칸 안)
	_new_board(mode, "hook", 1)
	board.playing = true
	_cat_at(Vector2i(2, r), 1)
	_stack(5, [r - 1, r - 2, r - 3])  # 5열 블록 벽 + 6열 암반
	var y0: float = player.position.y
	_check(board.weapon_fire(), tag + ": hook fires")
	_check(board.weapon_cd > 9.0, tag + ": hook Lv1 = one use then cooldown")
	_phys(0.6)
	_check(player.position.y < y0 - EscapeBoard.CELL * 1.5, tag + ": hook pulls the cat up (%.0f → %.0f)" % [y0, player.position.y])
	# 걸 곳이 없으면 쓰지 않은 것 — 쿨타임 안 듦 (위·옆이 모두 막힌 구석: 벽까지 못 간다)
	_new_board(mode, "hook", 1)
	board.playing = true
	_cat_at(Vector2i(0, r), -1)
	for y in range(r - 3, r):
		board.grid[Vector2i(0, y)] = "I"
		board.grid[Vector2i(1, y)] = "I"
	board.grid[Vector2i(1, r)] = "I"
	var fired_nothing: bool = board.weapon_fire()
	_check(not fired_nothing and board.weapon_ready(), tag + ": hook with nothing in reach does not fire")
	# 판 가운데에서도 옆 벽까지 닿는다 (Lv1 = 6칸, 2026-12-14) — 공중 동작 판에서는 그 벽에 붙는다
	_new_board(mode, "hook", 1)
	board.playing = true
	board.air_moves = true
	_cat_at(Vector2i(4, r - 2), 1)
	player.on_floor = false
	var yw: float = player.position.y
	_check(board.weapon_fire(), tag + ": hook reaches the side wall from the middle")
	_phys(0.45)
	_check(player.position.x > (EscapeBoard.COLS - 1) * EscapeBoard.CELL and player.position.y < yw - 4.0,
			tag + ": pulled up to the wall (%.0f, %.0f)" % [player.position.x, player.position.y])
	_check(player.cling_side == 1, tag + ": clings to the wall after the hook")
	_phys(0.3)
	_check(player.cling_side == 1 and absf(player.velocity.y) < 1.0, tag + ": stays on the wall without pressing")
	# 벽에도 걸린다 (Lv4 = 10칸 — 벽에서 반대편 벽까지)
	_new_board(mode, "hook", 4)
	board.playing = true
	_cat_at(Vector2i(EscapeBoard.COLS - 3, r), 1)
	_check(board.weapon_fire(), tag + ": hook catches the wall")
	_check(board.weapon_cd == 0.0 and board.weapon_chain == 1, tag + ": hook Lv4 can go again")
	_phys(0.5)
	_check(board.weapon_fire() and board.weapon_cd > 9.0, tag + ": second hook, then cooldown")
	# 스프링 발판 (2026-12-14): Lv1 = 4칸 높이로 튀어 오른다 — 바닥에서도 공중에서도, 블록은 그대로
	_new_board(mode, "spring", 1)
	board.playing = true
	board.grid[Vector2i(3, r - 6)] = "I"
	board.grid[Vector2i(4, r - 6)] = "I"
	_cat_at(Vector2i(6, r), 1)
	var ys: float = player.position.y
	var n0: int = board.grid.size()
	_check(board.weapon_fire(), tag + ": spring fires on the floor")
	_check(board.weapon_cd > 9.0, tag + ": spring Lv1 = one use then cooldown")
	_check(player.velocity.is_finite(), tag + ": finite launch speed before first physics tick")
	if not player.velocity.is_finite():
		return
	var top: float = ys
	for i in int(0.6 / DT):
		board._weapon_step(DT)
		player._physics_process(DT)
		top = minf(top, player.position.y)
	var rise: float = (ys - top) / EscapeBoard.CELL
	_check(rise > 3.5 and rise < 4.6, tag + ": spring Lv1 rises about 4 tiles (%.2f)" % rise)
	_check(board.grid.size() == n0, tag + ": spring breaks nothing")
	_new_board(mode, "spring", 3)
	board.playing = true
	_cat_at(Vector2i(6, r - 3), 1)
	player.on_floor = false
	player.velocity.y = 600.0  # 떨어지는 중
	_check(board.weapon_fire() and player.velocity.y < -1000.0, tag + ": spring works in mid-air (Lv3)")
	_check(board.weapon_cd == 0.0 and board.weapon_chain == 1, tag + ": spring Lv3 can go again")
	_phys(0.3)
	_check(board.weapon_fire() and board.weapon_cd > 9.0, tag + ": second spring, then cooldown")
	# 냥냥 장풍 (2026-12-17): 떨어지는 블록을 서서 쓰면 위로, ◀▶ 누르며 쓰면 옆으로 cells 칸 — 부수지 않는다
	_new_board(mode, "gust", 1)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	_check(not board.weapon_fire(0) and board.weapon_cd == 0.0, tag + ": gust needs a falling block (no cooldown)")
	board.loose.append({"t": "O", "r": 0, "p": Vector2i(4, r - 8), "s": 1, "ft": 0.0, "lt": 0.0, "o": -1, "f0": r - 8})
	var gy: int = (board.loose[0].p as Vector2i).y
	var gn: int = board._loose_cells(board.loose[0]).size()
	_check(board.weapon_fire(0) and board.weapon_cd > 9.0, tag + ": gust fires up")
	_check((board.loose[0].p as Vector2i).y == gy - 2 and board._loose_cells(board.loose[0]).size() == gn,
			tag + ": gust Lv1 blows the block 2 up, unbroken")
	_new_board(mode, "gust", 3)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.loose.append({"t": "O", "r": 0, "p": Vector2i(3, r - 8), "s": 1, "ft": 0.0, "lt": 0.0, "o": -1, "f0": r - 8})
	var gx: int = (board.loose[0].p as Vector2i).x
	_check(board.weapon_fire(1), tag + ": gust fires sideways")
	_check((board.loose[0].p as Vector2i).x == gx + 4, tag + ": gust Lv3 blows it 4 right")
	_new_board(mode, "gust", 4)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.loose.append({"t": "O", "r": 0, "p": Vector2i(6, r - 8), "s": 1, "ft": 0.0, "lt": 0.0, "o": -1, "f0": r - 8})
	board.grid[Vector2i(EscapeBoard.COLS - 1, r - 8)] = "I"
	var cx0: int = (board._loose_cells(board.loose[0])[0] as Vector2i).x
	board.weapon_fire(1)
	var cmax := 0
	for c: Vector2i in board._loose_cells(board.loose[0]):
		cmax = maxi(cmax, c.x)
	_check(cmax == EscapeBoard.COLS - 2 and cx0 < cmax, tag + ": gust stops at a block")
	# 드릴 Lv2: 서서 쓰면 아래로 3칸, 옆으로 누르며 쓰면 옆으로
	_new_board(mode, "drill", 2)
	_cat_at(Vector2i(4, r - 4), 1)
	for y in range(r - 3, r + 1):
		for x in EscapeBoard.COLS:
			board.grid[Vector2i(x, y)] = "O"
	_check(board.weapon_fire(0), tag + ": drill fires down")
	_run(0.5)
	_check(not board.grid.has(Vector2i(4, r - 3)) and not board.grid.has(Vector2i(4, r - 1))
			and board.grid.has(Vector2i(4, r)) and board.weapon_breaks == 3, tag + ": drill Lv2 bores 3 down (%d)" % board.weapon_breaks)
	_new_board(mode, "drill", 1)
	_cat_at(Vector2i(4, r), 1)
	for x in range(0, 4):
		board.grid[Vector2i(x, r)] = "O"
	_check(board.weapon_fire(-1), tag + ": drill fires sideways")
	_run(0.5)
	_check(board.weapon_breaks == 2 and not board.grid.has(Vector2i(2, r)), tag + ": drill Lv1 bores 2 to the side (%d)" % board.weapon_breaks)
	_new_board(mode, "drill", 1)
	_cat_at(Vector2i(4, r), 1)
	_check(not board.weapon_fire(1) and board.weapon_ready(), tag + ": drill with nothing to bore does not fire")
	# 수류탄 Lv1: 포물선으로 날아가 3×3 — 냥이 앞 벽 블록에 닿아 터진다
	_new_board(mode, "nade", 1)
	_cat_at(Vector2i(2, r), 1)
	for y in range(r - 4, r + 1):
		for x in range(5, EscapeBoard.COLS):
			board.grid[Vector2i(x, y)] = "O"
	board.grid[Vector2i(6, r - 2)] = EscapeBoard.BOMB
	board.bomb_fuse[Vector2i(6, r - 2)] = 3.0
	_check(board.weapon_fire(), tag + ": nade thrown")
	_check(board.wfx.size() == 1 and int(board.wfx[0][0]) == 5, tag + ": nade fx recorded")
	_run(1.0)
	_check(board.weapon_breaks >= 5 and board.weapon_breaks <= 8, tag + ": nade Lv1 breaks up to 3×3 (bomb goes off instead) (%d)" % board.weapon_breaks)
	_check(board.bomb_count == 1 and not board.grid.has(Vector2i(6, r - 2)), tag + ": nade sets the bomb off (2026-12-28)")
	_new_board(mode, "nade", 2)
	_cat_at(Vector2i(2, r), 1)
	for y in range(r - 4, r + 1):
		for x in range(5, EscapeBoard.COLS):
			board.grid[Vector2i(x, y)] = "O"
	var hit := Vector2i(-1, -1)
	# 맞을 자리를 미리 재서 그 옆에 폭탄
	board.weapon_fire()
	var e: Array = board.weapon_hits[0][1]
	hit = e[1]
	var bc := hit + Vector2i(1, 0)
	board.grid[bc] = EscapeBoard.BOMB
	board.bomb_fuse[bc] = 3.0
	_run(0.9)
	_check(not board.grid.has(bc) and not board.bomb_fuse.has(bc) and board.bomb_count == 1 and player.alive,
			tag + ": nade Lv2 sets the bomb beside it off (2026-12-28)")
	_test_all_blocks(mode, tag, r)
	_test_bomb(mode, tag, r)


## 2026-12-13 원더 "장비 스킬로는 모든 블록을 파괴할 수 있게 — 폭탄, 가시블록까지도".
func _test_all_blocks(mode: int, tag: String, r: int) -> void:
	for kind: String in [EscapeBoard.BOMB, "K", EscapeBoard.GARBAGE]:
		for wid: String in ["claw", "yarn", "paw", "drill", "nade"]:
			_new_board(mode, wid, 1)
			board.hard_jam = true
			_cat_at(Vector2i(4, r - 3), 1)
			var cells: Array = []
			match wid:
				"claw": cells = [Vector2i(4, r - 5)]
				"yarn": cells = [Vector2i(4, r - 5), Vector2i(3, r - 5), Vector2i(5, r - 5)]
				"paw": cells = [Vector2i(5, r - 3), Vector2i(5, r - 4)]
				"drill": cells = [Vector2i(4, r - 2)]
				"nade": cells = [Vector2i(5, r - 3), Vector2i(5, r - 4), Vector2i(5, r - 5)]
			for c: Vector2i in cells:
				board.grid[c] = kind
				if kind == EscapeBoard.BOMB:
					board.bomb_fuse[c] = 3.0
			board.weapon_fire()
			_run(0.9)
			var left := 0
			for c: Vector2i in board.grid:
				if str(board.grid[c]) == kind:
					left += 1
			if kind == EscapeBoard.BOMB:
				# 장비에 맞은 폭탄은 부서지지 않고 곧바로 터진다 (2026-12-28 원더) — 맞은 것 + 3×3 에 휘말린 것
				_check(left < cells.size() and board.bomb_count >= 1 and board.bomb_fuse.size() == left,
						tag + ": %s sets %s off (%d/%d left, %d boom)" % [wid, kind, left, cells.size(), board.bomb_count])
				continue
			_check(left < cells.size() and board.weapon_breaks > 0 and board.bomb_count == 0
					and board.bomb_fuse.size() == 0,
					tag + ": %s breaks %s (%d/%d left)" % [wid, kind, left, cells.size()])
	# 떨어지는 폭탄 · 떨어지는 가시 블록
	_new_board(mode, "claw", 1)
	_cat_at(Vector2i(4, r), 1)
	board.bomb_drops.append([4, float((r - 5) * EscapeBoard.CELL), 0.0])
	board.weapon_fire()
	_run(0.5)
	_check(board.bomb_drops.is_empty() and board.bomb_count == 1 and board.weapon_breaks == 0,
			tag + ": falling bomb hit by gear goes off in the air (2026-12-28)")
	_new_board(mode, "claw", 1)
	board.loose.append({"t": "O", "r": 0, "p": Vector2i(4, r - 5), "s": 0, "ft": 0.0, "lt": 0.0, "o": -1, "f0": 0.0, "k": true})
	_cat_at(Vector2i((board._loose_cells(board.loose[0])[0] as Vector2i).x, r), 1)
	board.weapon_fire()
	_run(0.5)
	_check(board.loose.size() == 1 and board._loose_cells(board.loose[0]).size() == 3 and board.weapon_breaks == 1,
			tag + ": falling spike piece loses 1 cell")


## 째깍 폭탄 (2026-12-20 원더): 냥이 자리에 놓고 5초 뒤 터진다 — 범위 블록을 부수고 범위 안 냥이는 나라도 쓰러진다.
## 한 열에 남은 칸 수 (무한은 부순 뒤 뜬 칸이 내려앉아 자리가 바뀐다 — 수로 센다)
func _col_cells(x: int, r: int) -> int:
	var n := 0
	for y in range(r - 6, r + 1):
		if board.grid.has(Vector2i(x, y)):
			n += 1
	return n


func _test_bomb(mode: int, tag: String, r: int) -> void:
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.grid[Vector2i(5, r)] = "I"  # 십자 안
	board.grid[Vector2i(5, r - 1)] = "I"  # 대각선 — 1단계 십자 밖
	board.grid[Vector2i(7, r)] = "I"  # 밖
	_check(board.weapon_fire() and board.plants.size() == 1 and is_equal_approx(board.weapon_cd, 16.0), tag + ": bomb planted, Lv1 cooldown 16 s")
	_check(board.wfx.any(func(e: Array) -> bool: return int(e[0]) == 8), tag + ": bomb drawn (wfx 8 — replay/co-op)")
	_run(4.8)
	_check(board.grid.has(Vector2i(5, r)) and board.plants.size() == 1, tag + ": bomb waits 5 s")
	_cat_at(Vector2i(8, r), 1)  # 비킨다
	_run(0.4)
	# 5열: 십자 안 (5, r) 은 부서지고 대각선 (5, r-1) 하나만 남는다(무한은 그 칸이 내려앉는다)
	_check(board.plants.is_empty()
			and _col_cells(5, r) == 1 and board.grid.has(Vector2i(7, r)) and board.bomb_count == 0,
			tag + ": bomb Lv1 breaks its + only")
	_check(player.alive and board.playing, tag + ": cat that ran clear survives")
	# 놓고 그대로 있으면 나도 쓰러진다
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.weapon_fire()
	_run(5.2)
	_check(not player.alive and not board.playing, tag + ": bomb kills its own cat")
	# 4단계 12칸: 3×3 + 위·좌·우 두 칸째. 두 칸 옆은 부서지고 세 칸 옆·두 칸 옆 위 대각은 남는다. 쿨타임 14초, 판 시작은 16초
	_new_board(mode, "bomb", 4)
	_check(is_equal_approx(start_cd, 16.0), tag + ": bomb start cooldown 16 s even at Lv4")
	board.weapon_cd = start_cd
	_check(board.weapon_cd_frac() > 0.99 and not board.weapon_fire(), tag + ": bomb start cooldown shows full")
	board.weapon_cd = 0.0
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.grid[Vector2i(5, r - 1)] = "I"  # 대각선 — 부서진다
	board.grid[Vector2i(6, r)] = "I"  # 두 칸 옆 — 부서진다
	board.grid[Vector2i(6, r - 1)] = "I"  # 두 칸 옆 한 칸 위 — 남는다
	board.grid[Vector2i(7, r)] = "I"  # 세 칸 옆 — 남는다
	board.weapon_fire()
	_check(is_equal_approx(board.weapon_cd, 14.0) and board.weapon_cd_frac() > 0.99, tag + ": bomb Lv4 cooldown 14 s (2026-12-22)")
	_cat_at(Vector2i(8, r - 3), 1)
	_run(5.2)
	_check(board.grid.has(Vector2i(7, r)) and _col_cells(6, r) == 1 and _col_cells(5, r) == 0
			and player.alive, tag + ": bomb Lv4 = 12 cells (3×3 + 2 left/right/up)")
	# 다른 째깍 폭탄 범위에 있으면 따라 터진다
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(2, r), 1)
	board.weapon_fire()
	_run(2.0)
	board.weapon_cd = 0.0
	_cat_at(Vector2i(3, r), 1)
	board.weapon_fire()
	_cat_at(Vector2i(8, r - 3), 1)
	_run(3.3)
	_check(board.plants.is_empty(), tag + ": second bomb in the blast goes off with the first")
	# 째깍 폭탄 범위 안 방해 폭탄은 부서지지 않고 따라 터진다 (2026-12-28 원더)
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(2, r), 1)
	board.grid[Vector2i(2, r - 1)] = EscapeBoard.BOMB
	board.bomb_fuse[Vector2i(2, r - 1)] = 30.0
	board.weapon_fire()
	_cat_at(Vector2i(8, r - 3), 1)
	_run(5.3)
	_check(board.plants.is_empty() and board.bomb_count == 1 and not board.grid.has(Vector2i(2, r - 1)),
			tag + ": tick bomb blast sets the hazard bomb off")
	_test_jam_bomb(mode, tag, r)


## 방해 블록에 닿은 폭탄은 남은 심지와 상관없이 곧바로 터진다 (2026-12-28 원더 "그 블록에 폭탄이 맞으면 바로 폭발").
func _test_jam_bomb(mode: int, tag: String, r: int) -> void:
	# ① 앉은 폭탄 위에 방해 칸이 쌓인다 (대전·협동 막대가 부르는 jam_settled)
	_new_board(mode, "", 0)
	board.playing = true
	_cat_at(Vector2i(8, r), 1)
	board.grid[Vector2i(3, r)] = EscapeBoard.BOMB
	board.bomb_fuse[Vector2i(3, r)] = 30.0
	board.grid[Vector2i(3, r - 1)] = EscapeBoard.GARBAGE
	board.jam_settled(Vector2i(3, r - 1))
	_run(0.1)
	_check(board.bomb_count == 1 and not board.grid.has(Vector2i(3, r)) and not board.grid.has(Vector2i(3, r - 1)),
			tag + ": jam on a bomb sets it off at once (jam cell broken too)")
	# ② 보통 블록이 폭탄 위에 앉아도 그대로 (심지대로)
	_new_board(mode, "", 0)
	board.playing = true
	_cat_at(Vector2i(8, r), 1)
	board.grid[Vector2i(3, r)] = EscapeBoard.BOMB
	board.bomb_fuse[Vector2i(3, r)] = 30.0
	board.grid[Vector2i(3, r - 1)] = "O"
	_run(0.5)
	_check(board.bomb_count == 0 and board.grid.has(Vector2i(3, r)), tag + ": normal block on a bomb keeps the fuse")
	# ③ 떨어지는 폭탄이 방해 블록 위에 앉으면 곧바로
	_new_board(mode, "", 0)
	board.playing = true
	_cat_at(Vector2i(8, r), 1)
	board.grid[Vector2i(3, r)] = EscapeBoard.GARBAGE
	board.bomb_drops.append([3, float((r - 6) * EscapeBoard.CELL), 0.0])
	_run(1.5)
	_check(board.bomb_drops.is_empty() and board.bomb_count == 1 and not board.grid.has(Vector2i(3, r)),
			tag + ": bomb landing on a jam block goes off at once")
	# ④ 째깍 폭탄 칸을 방해 칸이 덮는다
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(3, r), 1)
	board.weapon_fire()
	_cat_at(Vector2i(8, r - 3), 1)
	board.grid[Vector2i(3, r)] = EscapeBoard.GARBAGE
	board.jam_settled(Vector2i(3, r))
	_run(0.1)
	_check(board.plants.is_empty() and not board.grid.has(Vector2i(3, r)), tag + ": jam on a tick bomb sets it off at once")
	# ⑤ 떨어지는 방해 칸이 공중의 째깍 폭탄을 스친다
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(3, r - 3), 1)
	board.weapon_fire()
	_cat_at(Vector2i(8, r - 3), 1)
	board.jam_touch(board._cell_rect(Vector2i(3, r - 3)).grow(-4.0))
	_run(0.1)
	_check(board.plants.is_empty(), tag + ": falling jam brushing a tick bomb sets it off")
	_test_bomb_body(mode, tag, r)


## 2026-12-28 원더 "광선 발사체에 맞으면 폭탄이 바로 폭발 · 폭탄 블록에도 충돌 처리가 되게 해서 캐릭터가 뚫고 지나가지 않게".
func _test_bomb_body(mode: int, tag: String, r: int) -> void:
	var cell := func(c: Vector2i) -> Rect2: return board._cell_rect(c)
	# ① 빔이 째깍 폭탄을 맞히면 곧바로 터진다 (다른 냥이가 놓은 폭탄 — 장비는 하나라 내 폭탄을 내 빔으로 쏠 일은 없다)
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(4, r - 3), 1)
	board.weapon_fire()
	board.weapon_id = "claw"
	board.weapon_lv = 1
	board.weapon_cd = 0.0
	_cat_at(Vector2i(4, r), 1)
	_check(board.weapon_fire(), tag + ": claw fires at the tick bomb above")
	_run(0.4)
	_check(board.plants.is_empty() and player.alive, tag + ": beam hit sets the tick bomb off at once (cat 3 below lives)")
	# ② 째깍 폭탄은 막는다 — 놓은 냥이는 그 칸을 벗어날 때까지 빠져나갈 수 있다
	_new_board(mode, "bomb", 1)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.weapon_fire()
	var pc: Rect2 = cell.call(Vector2i(4, r))
	_check(not board.rect_blocked_for_player(player.rect().grow(-2.0)), tag + ": planter standing on its tick bomb is not stuck")
	_cat_at(Vector2i(6, r), 1)
	_check(board.rect_blocked_for_player(Rect2(pc.position + Vector2(-20.0, 8.0), Vector2(50.0, 50.0))),
			tag + ": tick bomb blocks a cat walking into it")
	_check(board.rect_blocked_for_player(Rect2(pc.position + Vector2(7.0, -48.0), Vector2(50.0, 50.0)))
			and not board.rect_blocked_for_player(Rect2(pc.position + Vector2(7.0, -50.5), Vector2(50.0, 50.0))),
			tag + ": cat can stand on top of a tick bomb")
	# ③ 떨어지는 폭탄은 막고, 냥이 머리 위로 오면 얹혀 기다리다 비키면 마저 떨어진다
	_new_board(mode, "", 0)
	board.playing = true
	_cat_at(Vector2i(4, r), 1)
	board.bomb_drops.append([4, float((r - 6) * EscapeBoard.CELL), 0.0])
	_run(1.5)
	var waited: bool = board.bomb_drops.size() == 1 and float(board.bomb_drops[0][1]) + EscapeBoard.CELL <= player.rect().position.y + 0.5
	_check(waited, tag + ": falling bomb rests on the cat's head instead of passing through")
	if waited:
		_check(board.bomb_drops[0].size() == 4 and float(board.bomb_drops[0][3]) < EscapeBoard.BOMB_FUSE,
				tag + ": head contact arms the falling bomb")
		var br := Rect2(float(board.bomb_drops[0][0]) * EscapeBoard.CELL, float(board.bomb_drops[0][1]), EscapeBoard.CELL, EscapeBoard.CELL)
		_check(board.rect_blocked_for_player(Rect2(player.rect().position + Vector2(0.0, -12.0), player.rect().size)),
				tag + ": cat cannot jump up through the falling bomb")
		_check(br.end.y <= player.rect().position.y + 0.5, tag + ": bomb sits above the cat")
	_cat_at(Vector2i(7, r), 1)
	_run(1.5)
	_check(board.bomb_drops.is_empty() and board.grid.get(Vector2i(4, r), "") == EscapeBoard.BOMB, tag + ": then it lands once the cat moves")
	_check(float(board.bomb_fuse.get(Vector2i(4, r), EscapeBoard.BOMB_FUSE)) < EscapeBoard.BOMB_FUSE - 1.5,
			tag + ": moving off the bomb keeps the elapsed fuse")
	# ④ 동료 화면: 받은 그림(wfx 8번)만 있어도 막고, 그 자리 폭발 그림이 오면 걷는다
	_new_board(mode, "", 0)
	_cat_at(Vector2i(8, r), 1)
	var at: Vector2 = (cell.call(Vector2i(3, r)) as Rect2).get_center()
	board.wfx.append([8, at, Vector2(1.0, Weapons.PLANT_FUSE), 0.5, true])
	_check(board.rect_blocked_for_player((cell.call(Vector2i(3, r)) as Rect2).grow(-8.0)), tag + ": follower view: tick bomb from wfx blocks")
	board.booms.append([at, 0.0])
	board._age_fx(DT)
	_check(not board.rect_blocked_for_player((cell.call(Vector2i(3, r)) as Rect2).grow(-8.0)), tag + ": follower view: blown tick bomb stops blocking")


func _test_keys() -> void:
	_check("weapons" in RunSuspend.RULE_KEYS and "weapon_hits" in RunSuspend.BOARD_SKIP, "suspend: rule key + pending hits skipped")
	_check("SkillButton" in TouchLayout.NODES and "SkillButton" in TouchLayout.nodes(), "layout: SkillButton editable")
	var vp := Vector2(1080, 1920)
	var sk := TouchLayout.rect_of("SkillButton", vp, Vector2.ZERO, {})
	var jp := TouchLayout.rect_of("JumpButton", vp, Vector2.ZERO, {})
	var mp := TouchLayout.rect_of("MovePad", vp, Vector2.ZERO, {})
	_check(sk.get_center().distance_to(jp.get_center()) > (sk.size.x + jp.size.x) / 2.0 and not sk.intersects(mp),
			"layout: default skill spot clear of jump and pad")
	_check(InputMap.has_action("skill"), "input: skill action")


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)
