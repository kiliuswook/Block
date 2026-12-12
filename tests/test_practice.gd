extends Node
## 연습 모드 회귀 + 난이도 시뮬레이션 (docs/systems/practice.md).
##   godot --headless --fixed-fps 60 --path . res://tests/test_practice.tscn -- [--runs=6] [--cap=600] [--skill=0.2] [--shots]
## 같은 서투른 AI 하나로 연습 판과 "서바이벌 규칙을 혼자" 를 돌려 버틴 시간을 견준다.
## 확인: 혼자 · 방해 없음 · 보상/기록/업적 값 그대로 · 결과창 · 다시 도전 · 로비 버튼에서 바로 시작.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const TrophyStore := preload("res://mobile/battle/trophy_store.gd")
const SCENE := "res://mobile/coop/coop_main.tscn"

var _fails := 0
var _shots := false
var _cap := 600.0
var _skill := 0.2


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	var runs := 6
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--cap="):
			_cap = float(a.get_slice("=", 1))
		elif a.begins_with("--skill="):
			_skill = float(a.get_slice("=", 1))
		elif a == "--shots":
			_shots = true
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	await _no_reward_run()
	var easy: Array = []
	var hard: Array = []
	for r in runs:
		easy.append(await _life(true, r))
		hard.append(await _life(false, r))
	if runs > 0:
		easy.sort()
		hard.sort()
		print("  practice life %s\n  survival-rules life %s" % [easy, hard])
		_check(easy[runs / 2] >= hard[runs / 2] * 2.0, "연습이 서바이벌 규칙보다 2배 넘게 오래 버틴다 (중앙값 %.0f초 · %.0f초)"
				% [easy[runs / 2], hard[runs / 2]])
	await _flow()
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _state() -> Array:
	return [GameState.gold, GameState.cans, GameState.xp, GameState.games_played, GameState.lines_total,
			GameState.height_total, GameState.best_height, TrophyStore.trophy(), CoopRules.best(),
			GameState.copies.duplicate(true), GameState.achv.duplicate()]


func _open(setup: Dictionary) -> Node:
	Engine.set_meta("coop_setup", setup)
	var inst: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(inst)
	await get_tree().process_frame
	return inst


func _wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await get_tree().physics_frame


func _no_reward_run() -> void:
	print("[practice] no reward")
	var before := _state()
	var inst: Node = await _open(CoopRules.practice_setup())
	var b: Node = inst.get_node("Board")
	_check(inst.practice and b.cats.size() == 1 and b.me == b.player, "혼자 하는 판")
	_check(not b.bombs and not b.hazards and b.diff_head == 0, "폭탄·방해 요소·앞당김 없음")
	_check(inst.coop.strip.size.x <= 0.0, "팀 줄 없음")
	_check(inst._best_floor() >= 0 and not inst._can_suspend(), "저장해 두고 나가기 없음")
	await _wait(1.0)
	if _shots:
		await _shot("count")
	await _wait(4.0)
	b.me.set("ai", true)
	var t := 0.0
	var ore := false
	while b.playing and t < 60.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		ore = ore or b.piece_ore >= 0 or not b.ore.is_empty()
		if _shots and is_equal_approx(snappedf(t, 0.01), 40.0):
			await _shot("play")
	b.run_time = 600.0
	_check(is_equal_approx(b.spawn_gap(), CoopRules.PRACTICE_GAP) and is_equal_approx(b._fall_interval(),
			CoopRules.PRACTICE_FALL), "시간이 지나도 블록이 빨라지지 않는다")
	b.run_time = t
	_check(b.jam_count == 0 and not ore, "방해 막대·금 블록 없음")
	if b.playing:
		if _shots:
			inst.settings_panel.open(false)
			inst.settings_panel._ask_give_up()
			await _wait(0.5)
			await _shot("give_up")
		inst._give_up()
	await _wait(2.5)
	_check(not b.playing and inst.death_popup.visible and not inst.result.visible, "포기하면 연습 결과창")
	if _shots:
		await _shot("result")
	var after := _state()
	_check(before == after, "골드·캔·경험치·트로피·카드·기록·업적 값이 그대로 %s" % ["" if before == after else str([before, after])])
	inst.queue_free()
	await _wait(0.1)


func _life(easy: bool, r: int) -> float:
	seed(100 + r)
	var st := CoopRules.practice_setup()
	st.practice = easy
	st.players[0]["skill"] = _skill
	st.players[0]["trophy"] = 1000
	var inst: Node = await _open(st)
	EventBus.game_over.disconnect(inst._on_game_over)  # 재는 판이라 정산하지 않는다 (PC 저장에 트로피·기록이 남지 않게)
	var b: Node = inst.get_node("Board")
	b.me.set("ai", true)
	while b.playing and b.run_time < _cap:
		await get_tree().physics_frame
	var life: float = b.run_time
	if _shots:
		await _shot("life_%s_%d" % ["easy" if easy else "hard", r])
	print("   %s run %d: %.0fs floor %d %s%s" % ["practice" if easy else "survival", r, life, b.best_height, b.down_why,
			" topout" if b.topped_out else ""])
	b.playing = false
	inst.queue_free()
	await _wait(0.1)
	return life


## 로비 [연습 모드] → 판 → [다시 도전] → [타이틀로]. 씬이 실제로 바뀌므로 이 노드를 루트로 옮겨 둔다.
func _flow() -> void:
	print("[practice] flow")
	var tree := get_tree()
	tree.current_scene = null
	var title: Node = (load("res://mobile/ui/title_mobile.tscn") as PackedScene).instantiate()
	tree.root.add_child(title)
	tree.current_scene = title
	await _wait(0.5)
	title._dismiss_splash()
	title._battle.practice_btn.pressed.emit()
	await _wait(0.5)
	var s: Node = tree.current_scene
	_check(s != null and s.get("practice") == true, "[연습 모드] → 매칭 없이 바로 연습 판")
	s.death_popup.restart_pressed.emit()
	await _wait(0.5)
	var s2: Node = tree.current_scene
	_check(s2 != null and s2 != s and s2.get("practice") == true, "[다시 도전] → 새 연습 판")
	s2.death_popup.title_pressed.emit()
	await _wait(1.0)
	var s3: Node = tree.current_scene
	_check(s3 != null and s3.get("practice") == null, "[타이틀로] → 판에서 나간다")


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp_shots/practice"))
	get_viewport().get_texture().get_image().save_png("res://.tmp_shots/practice/m_%s.png" % name)
