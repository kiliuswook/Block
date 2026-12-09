extends Node
## 협동 판 회귀 + 시뮬레이션 (docs/systems/coop.md 7절).
## 실제 판(coop_main.tscn, 세로)을 내 냥이까지 AI 로 돌려 끝까지 논다.
##   godot --headless --fixed-fps 60 --path . res://tests/test_coop.tscn -- [--runs=3] [--seed=1] [--shots]
## 확인: 냥이 넷 · 쓰러지면 REVIVE_TIME 뒤 부활 · 모두 쓰러지면 끝 · 보상 표 · 하루 보상 한도.
## --shots: 화면이 있을 때 판 도중·내가 쓰러진 때·결과창을 .tmp_shots/coop/ 에 찍는다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")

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
	for r in runs:
		seed(seed0 + r)
		await _one_run(r)
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _rules() -> void:
	print("[coop] rules")
	_check(CoopRules.reward_for(0).gold == 0 and CoopRules.reward_for(0).cans == 0, "0층 = 보상 없음")
	_check(CoopRules.reward_for(29).cans == 0 and CoopRules.reward_for(30).cans == 1, "30층부터 캔 1")
	_check(CoopRules.reward_for(99).cans == 2 and CoopRules.reward_for(100).cans == 3, "60~99층 캔 2, 100층 캔 3")
	_check(CoopRules.reward_for(200).cans == 5, "150층 넘으면 캔 5")
	_check(CoopRules.reward_for(57).gold == 57 * CoopRules.GOLD_PER_FLOOR, "골드 = 층 × 3")
	# 협동 트로피 (팀 몫 + 팀 안 순위 몫 — 서버 coop_delta 와 같은 값, ops/multi_rank.sql 확인 쿼리)
	_check(CoopRules.goal_floors(1000) == 30 and CoopRules.goal_floors(1600) == 60 and CoopRules.goal_floors(800) == 30,
			"목표 층수 = 30 + (트로피-1000)/20")
	_check(CoopRules.trophy_delta(1000, 30, 1) == 8, "1000 · 30층 · 1위 = +8")
	_check(CoopRules.trophy_delta(1000, 10, 4) == -7, "1000 · 10층 · 4위 = (-7-8)/2 = -7 (브론즈 절반)")
	_check(CoopRules.trophy_delta(1600, 100, 2) == 13, "1600 · 100층 · 2위 = +10 +3")
	_check(CoopRules.trophy_delta(1600, 0, 4) == -18, "1600 · 0층 · 4위 = -10 -8")
	_check(CoopRules.trophy_delta(3, 0, 4) == -3, "0 아래로 안 내려감")
	_check(CoopRules.place_of([10, 20, 5, 20], [0, 0, 0, 1], 0) == 3, "팀 안 순위: 높이 오른 순")
	_check(CoopRules.place_of([10, 20, 5, 20], [0, 0, 0, 1], 3) == 2, "같은 층이면 덜 쓰러진 쪽이 앞")
	_check(CoopRules.place_of([7, 7, 7, 7], [1, 1, 1, 1], 2) == 1, "모두 같으면 내가 1위")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoopRules.SAVE_PATH))
	var took := 0
	for i in CoopRules.DAILY_REWARD_RUNS + 2:
		if CoopRules.take_reward_run():
			took += 1
	_check(took == CoopRules.DAILY_REWARD_RUNS, "하루 보상 %d판까지 (%d)" % [CoopRules.DAILY_REWARD_RUNS, took])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CoopRules.SAVE_PATH))
	var st := CoopRules.offline_setup(5)
	_check((st.players as Array).size() == CoopRules.PLAYERS, "오프라인 판 = %d자리" % CoopRules.PLAYERS)


func _one_run(r: int) -> void:
	print("[coop] run %d" % (r + 1))
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	b.me.set("ai", true)  # 시험: 내 냥이도 AI 가 몬다
	b.trace = "--trace" in OS.get_cmdline_user_args()
	_check(b.cats.size() == CoopRules.PLAYERS, "냥이 %d마리" % b.cats.size())
	_check(b.me == b.player and bool(b.me.get("mine")), "내 냥이 = $Player")
	var t := 0.0
	var downs_seen := 0
	var revive_ok := true
	var down_at := {}
	var shot_me := false
	var mid_shot := false
	while b.playing and t < 900.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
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
		if _shots and not mid_shot and b.best_height >= 15:
			mid_shot = true
			await _shot("coop_play_%d" % r)
		if _shots and not shot_me and not b.me.alive and b.playing:
			shot_me = true
			await get_tree().create_timer(0.5).timeout
			await _shot("coop_down_%d" % r)
	print("   floor=%d time=%.0fs downs=%d lines=%d bombs=%d" % [b.best_height, b.run_time, b.downs,
			b.total_lines, b.bomb_count])
	_check(not b.playing, "모두 쓰러져 판이 끝났다 (%.0f초)" % t)
	_check(b.alive_count() == 0, "끝날 때 산 냥이 0")
	_check(b.downs >= CoopRules.PLAYERS, "쓰러짐 %d번" % b.downs)
	_check(revive_ok, "쓰러진 뒤 %.0f초에 부활" % CoopRules.REVIVE_TIME)
	_check(b.best_height > 0, "층수 기록 %d" % b.best_height)
	await get_tree().create_timer(2.5).timeout
	var pop: Control = inst.get_node("PopupLayer/DeathPopup")
	_check(pop.visible, "결과창이 떴다")
	if _shots:
		await _shot("coop_result_%d" % r)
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
