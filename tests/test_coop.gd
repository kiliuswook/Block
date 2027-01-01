extends Node
## 협동 판 회귀 + 시뮬레이션 (docs/systems/coop.md 7절).
## 실제 판(coop_main.tscn, 세로)을 내 냥이까지 AI 로 돌려 끝까지 논다.
##   godot --headless --fixed-fps 60 --path . res://tests/test_coop.tscn -- [--runs=3] [--seed=1] [--shots]
## 확인: 냥이 넷 · 쓰러지면 REVIVE_TIME 뒤 부활(MAX_REVIVES 번까지) · 그다음은 탈락(순위 = 남은 수) ·
## 마지막 1마리가 남으면 끝 · 순위별 트로피.
## --shots: 화면이 있을 때 판 도중·내가 쓰러진 때·결과창을 .tmp_shots/coop/ 에 찍는다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")

var _fails := 0
var _shots := false


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	var runs := 3
	var seed0 := 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed0 = int(a.get_slice("=", 1))
		elif a == "--shots":
			_shots = true
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	_rules()
	_hazard_gaze()
	for r in runs:
		seed(seed0 + r)
		Engine.set_meta("coop_setup", CoopRules.offline_setup(seed0 + r))
		await _one_run(r)
	await _forfeit_run()
	await _see_result_run()
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 1 if _fails else 0)


func _hazard_gaze() -> void:
	var board := preload("res://mobile/coop/coop_board.gd").new()
	var a := Player.new()
	var b := Player.new()
	board.cats = [a, b]
	var origin := Vector2(140, 320)
	a.position = origin + Vector2.LEFT * 80
	b.position = origin + Vector2.DOWN * 30
	_check(board._nearest_cat_gaze(origin) == Vector2.DOWN, "가장 가까운 냥이")
	b.position = origin + Vector2.UP * 80
	_check(board._nearest_cat_gaze(origin) == Vector2.LEFT, "같은 거리에서는 자리 순서 유지")
	a.alive = false
	_check(board._nearest_cat_gaze(origin) == Vector2.UP, "쓰러진 냥이 제외")
	b.alive = false
	_check(board._nearest_cat_gaze(origin) == Vector2.ZERO, "남은 냥이가 없으면 정면")
	a.alive = true
	a.position = origin + Vector2(3, -4)
	_check(board._nearest_cat_gaze(origin).is_equal_approx(Vector2(0.6, -0.8)), "부활 후 대각선 시선")
	a.free()
	b.free()
	board.free()


func _rules() -> void:
	print("[coop] rules")
	# 협동 트로피 = 판 순위별, 대전과 같은 식 (AI 동료 셋 — 서버 coop_delta 와 같은 값, ops/coop_place_trophy.sql 확인 쿼리)
	_check(CoopRules.trophy_delta(1000, 1) == 8, "1000 · 1위 = +8 (2026-12-16 반값)")
	_check(CoopRules.trophy_delta(1000, 4) == -3, "1000 · 4위 = -3 (평민 절반)")
	_check(CoopRules.trophy_delta(1600, 2) == 3, "1600 · 2위 = +3")
	_check(CoopRules.trophy_delta(1600, 4) == -6, "1600 · 4위 = -6")
	_check(CoopRules.trophy_delta(3, 4) >= -3, "0 아래로 안 내려감")
	_check(CoopRules.final_place({2: 4, 0: 3}, [10, 20, 5, 20], [0, 0, 0, 1], 0) == 3, "탈락한 자리는 탈락 때 순위")
	_check(CoopRules.final_place({2: 4, 0: 3}, [10, 20, 5, 20], [0, 0, 0, 1], 3) == 2, "남은 냥이끼리 같은 층이면 덜 쓰러진 쪽이 앞")
	_check(CoopRules.final_place({2: 4, 0: 3}, [10, 20, 5, 20], [0, 0, 0, 1], 1) == 1, "끝까지 남아 높이 오른 냥이 1위")
	_check(CoopRules.final_place({}, [7, 7, 7, 7], [1, 1, 1, 1], 2) == 1, "모두 같으면 내가 1위")
	var st := CoopRules.offline_setup(5)
	_check((st.players as Array).size() == CoopRules.PLAYERS, "오프라인 판 = %d자리" % CoopRules.PLAYERS)


func _one_run(r: int) -> void:
	print("[coop] run %d" % (r + 1))
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	for cat in b.cats:
		cat._rng.seed = b.ai_seed * 7919 + cat.seat
	b._gap_rng.seed = b.ai_seed
	b.me.set("ai", true)  # 시험: 내 냥이도 AI 가 몬다
	b.trace = "--trace" in OS.get_cmdline_user_args()
	_check(b.cats.size() == CoopRules.PLAYERS, "냥이 %d마리" % b.cats.size())
	_check(b.me == b.player and bool(b.me.get("mine")), "내 냥이 = $Player")
	var t := 0.0
	var countdown_ok := true
	var countdown_frames := 0
	var downs_seen := 0
	var revive_ok := true
	var down_at := {}
	var shot_me := false
	var mid_shot := false
	var jam_warn_shot := false
	var jam_fall_shot := false
	while b.playing and t < 900.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if inst._count > 0.0:
			countdown_frames += 1
			for cat in b.cats:
				countdown_ok = countdown_ok and cat._motion_pose()[0].is_equal_approx(Vector2.ONE) and cat._squeeze != null
		for c: Player in b.cats:
			var s := int(c.get("seat"))
			if not c.alive and not down_at.has(s):
				down_at[s] = b.run_time
				downs_seen += 1
			elif c.alive and down_at.has(s):
				var gap: float = b.run_time - float(down_at[s])
				if absf(gap - CoopRules.REVIVE_TIME) > 0.3:
					revive_ok = false
					print("   revive gap %.2f" % gap)
				down_at.erase(s)
		if "--film" in OS.get_cmdline_user_args() and int(t * 60.0) % 300 == 0:
			await _shot("coop_film_%d_%03d" % [r, int(t)])
		# 방해 막대 (2026-12-11): 경고 1초쯤 · 떨어지는 중을 한 장씩
		if _shots and not jam_warn_shot and not b.bar.is_empty() and int(b.bar.s) == 0 and float(b.bar.t) > 1.0:
			jam_warn_shot = true
			await _shot("coop_jam_warn_%d" % r)
		if _shots and not jam_fall_shot and not b.bar.is_empty() and int(b.bar.s) == 1 and float(b.bar.t) > 0.25:
			jam_fall_shot = true
			await _shot("coop_jam_fall_%d" % r)
		if _shots and not mid_shot and b.best_height >= 15:
			mid_shot = true
			await _shot("coop_play_%d" % r)
		if _shots and not shot_me and not b.me.alive and b.playing:
			shot_me = true
			await get_tree().create_timer(0.5).timeout
			await _shot("coop_down_%d" % r)
	print("   floor=%d time=%.0fs downs=%d lines=%d bombs=%d" % [b.best_height, b.run_time, b.downs,
			b.total_lines, b.bomb_count])
	_check(not b.playing, "판이 끝났다 (%.0f초)" % t)
	_check(countdown_frames > 0 and countdown_ok, "Countdown uses the neutral rig for every cat")
	_check(b.standing_count() <= 1 or b.alive_count() == 0, "끝: 탈락 안 한 냥이 %d · 산 냥이 %d" % [b.standing_count(), b.alive_count()])
	# 끝나는 길 둘: 마지막 1마리만 남음(탈락 셋) · 판 전체 쓰러짐(블록 아웃·넘침, 또는 한꺼번에 다 쓰러짐)
	_check(b.out_place.size() >= CoopRules.PLAYERS - 1 or b.alive_count() == 0, "탈락 %d마리 · 산 냥이 %d" % [
			b.out_place.size(), b.alive_count()])
	var places := {}
	for k in b.out_place:
		places[int(b.out_place[k])] = true
	_check(places.size() == b.out_place.size() and not places.has(1), "탈락 순위가 겹치지 않고 1위는 남은 냥이 %s" % [b.out_place])
	for k in b.out_place:
		_check(int(b.revives[int(k)]) == 0, "자리 %d 부활을 다 쓰고 탈락" % int(k))
	var inst_main: Node = inst
	var mp: int = inst_main.my_place()
	_check(mp >= 1 and mp <= CoopRules.PLAYERS, "내 판 순위 %d" % mp)
	_check(revive_ok, "쓰러진 뒤 %.0f초에 부활" % CoopRules.REVIVE_TIME)
	_check(b.best_height > 0, "층수 기록 %d" % b.best_height)
	if r == 0:
		_hard_jam(b)
		_hook_rope(b)
	await get_tree().create_timer(2.5).timeout
	var pop: Control = inst.get_node("PopupLayer/CoopResult")  # 대전과 같은 결과창 (2026-12-10)
	_check(pop.visible, "결과창이 떴다")
	_check(int(pop.my_rank) == mp and pop.rows.size() == CoopRules.PLAYERS, "결과창 순위 %d · 줄 %d" % [
			int(pop.my_rank), pop.rows.size()])
	pop.skip()
	if _shots:
		await _shot("coop_result_%d" % r)
	inst.queue_free()
	for i in 3:
		await get_tree().process_frame


## 방해 막대 블록은 냥이가 몸으로 못 부수고(2026-12-11 원더) 장비 스킬·폭탄으로 부서진다 (2026-12-13 원더).
func _hard_jam(b: Node) -> void:
	_check(bool(b.hard_jam), "서바이벌 판은 hard_jam 켬")
	var c := Vector2i(-1, -1)
	for y in range(4, int(b.rows) - 2):
		for x in range(1, EscapeBoard.COLS - 1):
			var q := Vector2i(x, y)
			if not b.grid.has(q) and not b.grid.has(q + Vector2i.UP) and not b.grid.has(q + Vector2i.RIGHT):
				c = q
				break
		if c.x >= 0:
			break
	b.grid[c] = EscapeBoard.GARBAGE
	_check(not b.break_cell_in_rect(b._cell_rect(c), true) and b.grid.has(c), "머리 받기로 방해 블록이 안 부서진다")
	b._weapon_land(c)
	_check(not b.grid.has(c), "장비 스킬로 방해 블록이 부서진다")
	b.grid[c] = EscapeBoard.GARBAGE
	b.ride.append({"x": c.x, "y": float(c.y - 1), "v": 0.0})
	var rides: int = b.ride.size()
	b._weapon_land({"ride": b.ride[rides - 1]})
	_check(b.ride.size() == rides - 1, "떨어지는 블록 위 방해 칸도 장비 스킬로 부서진다")
	b.grid[c + Vector2i.RIGHT] = "T"
	b._weapon_land(c + Vector2i.RIGHT)
	_check(not b.grid.has(c + Vector2i.RIGHT), "보통 블록은 무기로 부서진다")
	b.grid[c + Vector2i.UP] = EscapeBoard.BOMB
	b._bomb_explode(c + Vector2i.UP)
	_check(not b.grid.has(c), "폭탄으로는 방해 블록이 부서진다")
	# 방해 막대 칸이 폭탄 위에 떨어지면 남은 심지와 상관없이 곧바로 터진다 (2026-12-28 원더)
	# 종료된 판의 다른 심지와 낙하 폭탄을 격리하고 대상 폭탄의 접촉 프레임을 검사한다.
	b.bomb_fuse.clear()
	b.bomb_drops.clear()
	b.plants.clear()
	var manual: bool = b.haz_manual
	b.haz_manual = true
	var bc := Vector2i(c.x, c.y)
	# 반대쪽 폭탄이 먼저 터져도 대상 칸의 접촉과 폭발을 끝까지 검사한다.
	var other := Vector2i(0 if bc.x >= 4 else EscapeBoard.COLS - 1, bc.y)
	b.grid[other] = EscapeBoard.BOMB
	b.bomb_fuse[other] = 0.2
	for q: Vector2i in b.grid.keys():
		if q.x == bc.x and q.y < bc.y:
			b.grid.erase(q)
	b.loose.clear()  # 그 열을 지나던 블록에 막대가 먼저 걸리면 시험이 흔들린다
	b.ride.clear()
	b.grid[bc] = EscapeBoard.BOMB
	b.bomb_fuse[bc] = 30.0
	var holes := {}
	for x in EscapeBoard.COLS:
		if x != bc.x:
			holes[x] = true
	b.bar = {"y": float(bc.y - 6), "s": 1, "t": 0.0, "v": 0.0, "gaps": holes.duplicate(), "holes": holes}
	var was_playing: bool = b.playing
	b.is_paused = true  # 판 걸음을 멈추고 막대·폭탄만 손으로 돌린다
	b.playing = true
	var booms0: int = b.bomb_count
	var tt := 0.0
	var contact := false
	var other_first := false
	while tt < 2.0 and not b.bar.is_empty():
		var before: float = b.bomb_fuse.get(bc, -1.0)
		b._jam_fall(1.0 / 60.0)
		b._ride_step(1.0 / 60.0)
		if b.bar.is_empty():
			contact = before > 25.0 and b.bomb_fuse.get(bc, -1.0) == 0.0
		b._bomb_step(1.0 / 60.0)
		if not b.grid.has(other) and b.grid.has(bc) and b.bomb_count == booms0 + 1:
			other_first = true
		tt += 1.0 / 60.0
	_check(other_first, "다른 폭탄이 먼저 터지는 조건 재현")
	_check(contact and b.bomb_count == booms0 + 2 and not b.bomb_fuse.has(bc) and not b.grid.has(bc) and tt < 2.0,
			"방해 막대가 폭탄 위에 떨어지면 곧바로 터진다 (%.2f초, 접촉=%s 총 폭발=%d 잔여=%s)" % [tt, contact, b.bomb_count - booms0, b.grid.get(bc)])
	b.bar = {}
	b.playing = was_playing
	b.haz_manual = manual
	b.is_paused = false


## 갈고리 줄은 끌려가는 냥이에서 나간다 — AI 가 쓴 갈고리가 내 냥이에서 나가던 것 (2026-12-15 원더 제보).
func _hook_rope(b: Node) -> void:
	var mine: Player = b.player
	var other: Player = null
	for c: Player in b.cats:
		if c != mine:
			other = c
			break
	var was_alive := other.alive
	other.alive = true  # 판 끝이라 쓰러져 있을 수 있다
	var hp := other.position + Vector2(0.0, -EscapeBoard.CELL * 4.0)
	other.hook_start(hp, 0.3)
	_check(b._hook_owner(hp) == other, "AI 갈고리 줄 = AI 냥이에서")
	_check(b._hook_owner(mine.position + Vector2(0.0, -EscapeBoard.CELL * 30.0)) == null, "끌려가는 냥이가 없으면 줄 주인 없음")
	other.hook_on = false
	other.alive = was_alive


## 포기와 정상 탈락은 모두 4위가 될 수 있지만 포기에는 종료 보상이 없다.
func _forfeit_run() -> void:
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	for i in 600:
		await get_tree().physics_frame
		if b.playing and not b.is_paused:
			break
	_check(b.playing and not b.is_paused, "포기 전 경기 진행 중")
	inst.peaks[b.cats.find(b.me)] = 7
	var before := [GameState.gold, GameState.xp, Reward.week_cards(), Reward.week_games()]
	inst._give_up()
	await get_tree().create_timer(1.5).timeout
	var pop: Control = inst.result
	_check(pop.visible and pop.my_rank == 4, "포기 결과는 4위")
	_check(pop.pay.get("floors") == 7 and pop.pay.get("gold") == 0 and pop.pay.get("xp") == 0 and pop.cards.get("n") == 0, "7층 포기 시 순위·층 골드, XP, 카드 0")
	var after := [GameState.gold, GameState.xp, Reward.week_cards(), Reward.week_games()]
	_check(before == after, "포기 전후 골드·XP·주간 카드·보상 판수 유지 %s → %s" % [before, after])
	inst.queue_free()
	await get_tree().process_frame


## 먼저 탈락 → 관전 중 [결과 보기] (2026-12-11 원더): 판 끝을 기다리지 않고 결과창, 내 순위 = 탈락 순위.
func _see_result_run() -> void:
	print("[coop] see result early")
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	var t := 0.0
	while b.is_paused and t < 10.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	await get_tree().create_timer(1.0).timeout
	var btn: Button = inst.see_btn
	_check(not btn.visible, "살아 있을 땐 [결과 보기]가 없다")
	b._kill_cat(b.me, true)
	await get_tree().create_timer(0.6).timeout
	_check(b.playing and btn.visible, "탈락 뒤 판이 도는 동안 [결과 보기]가 보인다")
	var mine := int(b.out_place.get(int(b.me.get("seat")), 0))
	if _shots:
		await _shot("coop_watch_result_btn")
	var games := Reward.week_games()
	btn.pressed.emit()
	await get_tree().create_timer(0.8).timeout
	var pop: Control = inst.get_node("PopupLayer/CoopResult")
	_check(pop.visible and b.is_paused, "누르면 바로 결과창 · 판은 멈춤")
	_check(mine == CoopRules.PLAYERS and int(pop.my_rank) == mine, "결과창 순위 = 탈락 순위 %d" % mine)
	_check(pop.pay.get("place_gold") == 8 and pop.pay.get("xp", 0) >= 25 and Reward.week_games() == games + 1, "정상 4위 결과 보기 보상과 판수 +1 유지")
	_check(not btn.visible, "결과창에서는 버튼이 숨는다")
	pop.skip()
	if _shots:
		await _shot("coop_watch_result")
	inst.queue_free()
	for i in 3:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp_shots/coop"))
	get_viewport().get_texture().get_image().save_png("res://.tmp_shots/coop/m_%s.png" % name)
	print("   shot %s" % name)
