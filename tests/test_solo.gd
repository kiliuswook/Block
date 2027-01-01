extends Node
## 싱글 무한모드 회귀 + 난이도 시뮬레이션 (docs/systems/solo_endless.md).
##   godot --headless --fixed-fps 60 --path . res://tests/test_solo.tscn -- --mobile [--runs=6] [--cap=900] [--skills=0.2,0.6,1.0] [--shots]
## 확인: 혼자 · 층이 오를수록 빨라짐 · 방해 요소 첫 바퀴는 하나씩 · 쓰러지면 끝 · 최고 층수와 소량 골드·경험치(하루 상한)만 남음 ·
## 주간 보드에 안 올림 · 되살아나기 스위치 · 순위 창 · 로비 버튼. --runs 는 AI 실력마다 몇 층에서 끝나는지 잰다.

const SoloRules := preload("res://mobile/coop/solo_rules.gd")
const SoloRecord := preload("res://mobile/coop/solo_record.gd")
const SoloReward := preload("res://mobile/coop/solo_reward.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const TrophyStore := preload("res://mobile/battle/trophy_store.gd")
const UiAudit := preload("res://tests/ui_audit.gd")
const SoloBot := preload("res://tests/solo_bot.gd")
const SCENE := "res://mobile/coop/coop_main.tscn"

var _fails := 0
var _shots := false
var _cap := 600.0
var _skill := 0.2
var _trace := false
var _bots: Array = []  # --bot=new,mid,pro — 오를 줄 아는 봇으로 난이도를 잰다
var _seed0 := 1
var _sim_only := false  # 난이도만 잰다
var _skills: Array = [0.2, 0.6, 1.0]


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
		elif a.begins_with("--bot="):
			_bots = Array(a.get_slice("=", 1).split(","))
			_sim_only = true
		elif a.begins_with("--seed="):
			_seed0 = int(a.get_slice("=", 1))
		elif a == "--trace":
			_trace = true
		elif a == "--sim-only":
			_sim_only = true
		elif a.begins_with("--skills="):
			_skills = Array(a.get_slice("=", 1).split(",")).map(func(x: String) -> float: return float(x))
		elif a == "--shots":
			_shots = true
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	if not _sim_only:
		_curves()
		await _no_reward_run()
		await _hazard_order()
		# 부활 창은 광고(또는 VIP)가 될 때만 뜬다 — `-- --mobile` 없이 돌리면 광고 없는 플랫폼이라 모의 광고를 켠다
		var plat_was: PlatformBase = Platform.impl
		if not Platform.supports_ads():
			var mock: PlatformBase = load("res://mobile/mobile_platform.gd").new()
			mock.set("mock", true)
			Platform.impl = mock
		await _decline_revive()
		await _revive_once()
		SoloRules.revives = 99  # 까닭마다 되살려 보는 시험 — 실제 판은 한 번
		await _revive_run()
		if not _shots:  # 창에서는 실제 시간이 걸린다
			await _revive_sim()
		SoloRules.revives = 1
		Platform.impl = plat_was
		await _rank_view()
	for bot: String in _bots:
		await _bot_runs(bot, runs)
	if not _bots.is_empty():
		get_tree().quit()
		return
	for sk: float in _skills:
		var floors: Array = []
		for r in runs:
			floors.append(await _life(sk, r))
		if runs > 0:
			floors.sort()
			print("  skill %.1f floors %s median %d" % [sk, floors, floors[runs / 2]])
	await _flow()
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), _fails)


func _state() -> Array:
	return [GameState.cans, GameState.games_played, GameState.lines_total,
			GameState.height_total, GameState.best_height, GameState.weekly_value("single"), GameState.weekly_value("endless"), TrophyStore.trophy(), CoopRules.best(),
			GameState.copies.duplicate(true)]


func _open(setup: Dictionary) -> Node:
	Engine.set_meta("coop_setup", setup)
	var inst: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(inst)
	await get_tree().process_frame
	var board: Node = inst.get_node("Board")
	board.me._rng.seed = int(setup.seed)
	board._gap_rng.seed = int(setup.seed)
	return inst


func _wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await get_tree().physics_frame


func _no_reward_run() -> void:
	print("[solo] no reward")
	seed(_seed0)
	GameState.season.erase(SoloRecord.MODE)
	GameState.play_counts = {}
	var gold0: int = GameState.gold
	var xp0: int = GameState.xp
	var before := _state()
	var inst: Node = await _open(SoloRules.setup())
	var b: Node = inst.get_node("Board")
	_check(inst.solo and b.cats.size() == 1 and b.me == b.player, "혼자 하는 판")
	_check(b.haz_manual and b.diff_head == 0, "방해 요소는 차례표로만 · 앞당김 없음")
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
	if b.playing:
		b.run_time = 600.0
		b._solo_pace()
		_check(is_equal_approx(b.spawn_gap(), SoloRules.at(SoloRules.GAP, b.best_height)), "블록 간격은 시간이 아니라 층으로")
		b.run_time = t
	_check(not ore, "금 블록 없음")
	if b.playing:
		if _shots:
			inst.settings_panel.open(false)
			inst.settings_panel._ask_give_up()
			await _wait(0.5)
			await _shot("give_up")
		inst._give_up()
	# 자연 사망 시 광고가 가능하면 사용자가 결과 보기를 고르기 전에는 정산하지 않는다.
	for frame in 300:
		if inst.solo_down.visible and not Bm.busy:
			_check(GameState.gold == gold0 and GameState.xp == xp0, "부활 선택 전 보상 미지급")
			inst.solo_down.quit_btn.pressed.emit()
		if inst.death_popup.visible and inst.death_popup.solo_view.is_visible_in_tree():
			break
		await get_tree().physics_frame
	_check(not b.playing and inst.death_popup.visible and inst.death_popup.solo_view.is_visible_in_tree(), "판이 끝나면 싱글 결과창 (서바이벌과 같은 틀)")
	var top: int = b.best_height
	_check(top > 0 and SoloRecord.best() == top, "최고 층수가 남는다 (%d층)" % top)
	_check(not SoloRecord.note(top - 1) and SoloRecord.best() == top, "낮은 기록은 덮지 않는다")
	if _shots:
		await _shot("result")
	var after := _state()
	_check(GameState.gold - gold0 == SoloReward.gold_for(top) and GameState.xp - xp0 == SoloReward.xp_for(top)
			and SoloReward.today_gold() == SoloReward.gold_for(top), "소량 보상: %d층 → 골드 %d · 경험치 %d" % [top, GameState.gold - gold0, GameState.xp - xp0])
	_rewards()
	_check(before == after, "캔·트로피·카드·다른 기록은 그대로 %s" % ["" if before == after else str([before, after])])
	inst.queue_free()
	await _wait(0.1)


## 방해 요소가 HAZ_FIRST 초부터 HAZ_EVERY 간격으로 하나씩, 정한 순서로 나오고 둘이 겹치지 않는다 (맞아도 죽지 않게 해 두고 본다).
func _hazard_order() -> void:
	print("[solo] hazards one by one")
	seed(7)
	var inst: Node = await _open(SoloRules.setup())
	EventBus.game_over.disconnect(inst._on_game_over)
	var b: Node = inst.get_node("Board")
	b.lava_curve_m = [[0, 0.0], [100, 0.0]]
	var seen: Array = []
	var most := 0
	var n := 0
	while b.playing and b.jam_t < 150.0:
		b.me.set("invuln", 1.0)
		if b.jam_t > 5.0 and b.grid.size() > 40:  # 판이 넘치지 않게 비운다 (2026-12-15 칸이 커져 보이는 줄이 16줄 — 60 이면 넘친다)
			for c: Vector2i in b.grid.keys():
				if c.y < b.rows - 3 and not b.bomb_fuse.has(c) and str(b.grid[c]) != "K":
					b.grid.erase(c)
		await get_tree().physics_frame
		var h: Node2D = b._haz_node()
		most = maxi(most, int(not b.bar.is_empty()) + int(not b.bomb_drops.is_empty() or not b.bomb_fuse.is_empty())
				+ int(h.spike_pending or h._spike_live() > 0) + int(not h.bolts.is_empty()) + int(not h.fires.is_empty()))
		if b.solo_n > n:
			n = b.solo_n
			seen.append([_kind_now(b), snappedf(b.jam_t, 0.1)])
			if _shots:
				for k in 5:
					await _wait(1.5 if seen[-1][0] == "spike" else 0.6)
					await _shot("haz_%d_%s_%d" % [n, seen[-1][0], k])
	var kinds := seen.map(func(e: Array) -> String: return e[0])
	print("   ", seen, " end ", snappedf(b.jam_t, 0.1), " ", b.down_why)
	_check(kinds.slice(0, 5) == SoloRules.HAZ and kinds.size() >= 6, "첫 바퀴: 막대 → 폭탄 → 가시 → 번개 → 불덩이, 그 뒤로도 나온다")
	_check(not seen.is_empty() and absf(float(seen[0][1]) - SoloRules.HAZ_FIRST) < 1.5, "첫 방해 요소는 %d초" % int(SoloRules.HAZ_FIRST))
	_check(most == 1, "한 번에 한 가지만 (최대 %d)" % most)
	b.playing = false
	inst.queue_free()
	await _wait(0.1)


## 보상 값: 층수에 비례 · 한 판 상한 · 하루 상한 · 다음 날 다시.
func _rewards() -> void:
	_check(SoloReward.gold_for(0) == 0 and SoloReward.gold_for(3) == 1 and SoloReward.gold_for(50) == 10
			and SoloReward.gold_for(500) == SoloReward.GOLD_MAX and SoloReward.xp_for(500) == SoloReward.XP_MAX, "층수만큼 조금, 한 판 상한")
	var day: String = Bm.debug_day
	Bm.debug_day = "2031-01-01"
	var sum := 0
	var last := {}
	for i in 12:
		last = SoloReward.pay(200)
		sum += int(last.gold)
	_check(sum == SoloReward.DAY_GOLD * (2 if Bm.vip_on() else 1) and last.capped and int(last.xp) == 0, "하루 상한 뒤에는 0 (합 %d)" % sum)
	Bm.debug_day = "2031-01-02"
	_check(int(SoloReward.pay(50).base) == 10, "다음 날 다시 받는다")
	Bm.debug_day = day
	GameState.play_counts = {}


## 쓰러지면 정산·결과창 없이 쓰러짐 창이 뜨고, [다시 살아나기]로 이어지고, [그만하기]로 끝난다. 까닭마다 한 번씩.
func _revive_run() -> void:
	print("[solo] down popup + revive")
	seed(11)
	var before := _state()
	var inst: Node = await _open(SoloRules.setup())
	var b: Node = inst.get_node("Board")
	b.me.set("invuln", 99.0)
	await _wait(12.0)
	for why: String in ["crush", "lava", "jam", "bomb", "spike", "bolt", "fire", "wipe"]:
		b.me.set("invuln", 0.0)
		b.bomb_drops.append([0, -2000.0, 0.5])
		b.grid[Vector2i(9, b.rows - 4)] = "K"
		b.grid[Vector2i(8, b.rows - 4)] = "B"
		var at: float = b.run_time
		match why:
			"wipe":
				for x in b.COLS:  # 우물을 꼭대기까지 채운다
					for y in range(b._endless_top_row() - 1, b.rows):
						if x != 4:
							b.grid[Vector2i(x, y)] = "T"
				b._top_out()
			"lava":
				b.lava_y = b.me.position.y - 10.0
				await _wait(0.1)
			_:
				b.hazard_kill(b.me, why)
		var down: bool = not b.playing and not b.me.alive
		await _wait(0.3)
		if _shots and why == "crush":
			await _shot("dead")
		await _wait(1.2)
		var pop: bool = inst.solo_down.visible and not inst.death_popup.visible and not inst.result.visible
		var text: String = inst.solo_down._why.text
		if _shots:
			await _shot("down_%s" % why)
			UiAudit.begin()
			UiAudit.redraw_all(inst)
			await RenderingServer.frame_post_draw
			var found := UiAudit.analyze(inst, get_viewport().get_visible_rect().size)
			UiAudit.end()
			_check(found.is_empty(), "쓰러짐 창 겹침·간격 0건 %s" % [found.map(func(f: Dictionary) -> String: return f.msg)])
		inst.solo_down.revive_btn.pressed.emit()
		await _until_playing(b)  # 모의 광고를 보고
		var up: bool = b.playing and b.me.alive and not b.is_paused and not inst.solo_down.visible
		var on_top := _on_top(b)
		var clean: bool = b.bar.is_empty() and b.bomb_drops.is_empty() and not b.grid.values().has("K") \
				and not b.grid.values().has("B")
		if _shots and why == "wipe":
			await _wait(0.4)
			await _shot("revived")
		await _wait(2.5)
		_check(down and pop and up and clean and on_top and b.playing and b.me.alive and b.run_time > at + 2.0,
				"%s: 쓰러짐 창(%s) → 가장 높은 블록 위에서 되살아나 이어짐 %s" % [why, text, [down, pop, up, clean, on_top, b.playing, b.down_why]])
	b.hazard_kill(b.me, "fire")
	b.me.set("invuln", 0.0)
	b.hazard_kill(b.me, "fire")
	await _wait(1.5)
	inst.solo_down.quit_btn.pressed.emit()
	await _wait(0.6)
	_check(inst.death_popup.solo_view.is_visible_in_tree() and not inst.solo_down.visible, "[그만하기] → 결과창")
	_check(before == _state(), "되살아나도 캔·트로피·카드·다른 기록은 그대로")
	_check(inst.solo_floor == b.best_height, "순위 층은 판이 끝날 때까지 오른 층 (%d / %d층)" % [inst.solo_floor, b.best_height])
	inst.queue_free()
	await _wait(0.1)


## 7층 자연 사망 뒤 결과를 선택할 때까지 기다린 뒤 딱 한 번만 정산한다.
func _decline_revive() -> void:
	seed(17)
	GameState.play_counts = {}
	GameState.season.erase(SoloRecord.MODE)
	var inst: Node = await _open(SoloRules.setup())
	var b: Node = inst.get_node("Board")
	await _wait(5.0)
	b.best_height = 7
	var gold := GameState.gold
	var xp := GameState.xp
	b.hazard_kill(b.me, "fire")
	await _wait(2.5)
	_check(inst.solo_down.visible and not inst.death_popup.visible and GameState.gold == gold
			and GameState.xp == xp, "7층 사망 후 부활 선택 대기 중 미정산")
	inst.solo_down.quit_btn.pressed.emit()
	inst.solo_down.quit_btn.pressed.emit()
	await _wait(1.0)
	_check(inst.death_popup.solo_view.is_visible_in_tree() and SoloRecord.best() == 7
			and GameState.gold == gold + SoloReward.gold_for(7) and GameState.xp == xp + SoloReward.xp_for(7),
			"7층 결과 연속 터치 시 최고 기록과 골드·경험치 1회 반영")
	inst.queue_free()
	await _wait(0.1)


## 부활은 한 판에 한 번: 첫 쓰러짐 → 부활 창 → [부활하기](모의 광고) → 가장 높은 블록 위 → 두 번째 쓰러짐은 곧바로 결과창.
## VIP 면 광고 없이 같은 창의 버튼이 'VIP 부활하기'.
func _revive_once() -> void:
	print("[solo] revive once")
	for vip in [false, true]:
		var vip_was: String = GameState.vip_until
		GameState.vip_until = Bm.day_after(Bm.today(), 20) if vip else ""
		seed(21)
		var ups0: int = GameState.revives
		var inst: Node = await _open(SoloRules.setup())
		var b: Node = inst.get_node("Board")
		b.me.set("invuln", 99.0)
		await _wait(10.0)
		b.me.set("invuln", 0.0)
		b.hazard_kill(b.me, "bolt")
		await _wait(1.5)
		var pop: bool = inst.solo_down.visible and not inst.death_popup.visible
		var label := str(inst.solo_down.revive_btn.get_meta("label", ""))
		var ad_icon := bool(inst.solo_down.revive_btn.get_meta("ad", true))
		inst.solo_down.revive_btn.pressed.emit()
		await _until_playing(b)
		var on_top := _on_top(b)
		var up: bool = b.playing and b.me.alive and not inst.solo_down.visible
		_check(absf(b.me.invuln - CoopRules.INVULN_TIME) <= 0.04, "부활 무적 시작값")
		await _wait(CoopRules.INVULN_TIME - 0.1)
		b.hazard_kill(b.me, "bolt")
		_check(b.me.alive and b.playing and b.me.invuln > 0.0, "무적 종료 직전 피격 방어")
		await _wait(3.0 - CoopRules.INVULN_TIME + 0.1)
		_check(b.me.alive and b.playing and b.me.invuln <= 0.0, "3초 생존 및 무적 해제")
		b.hazard_kill(b.me, "bolt")
		await _wait(1.5)
		var done: bool = not inst.solo_down.visible and inst.death_popup.solo_view.is_visible_in_tree()
		_check(pop and up and on_top and done and GameState.revives == ups0 + 1
				and label == tr("REVIVE_VIP" if vip else "REVIVE_YES") and ad_icon != vip,
				"%s 부활 한 번: 창 → 부활(%s) → 다시 쓰러지면 결과창 %s"
				% ["VIP" if vip else "보통", label, [pop, up, on_top, done, GameState.revives - ups0, ad_icon]])
		_check(inst.solo_floor == b.best_height, "순위·보상 층 = 부활 뒤까지 오른 층 (%d층)" % b.best_height)
		GameState.vip_until = vip_was
		GameState.revives = ups0
		inst.queue_free()
		await _wait(0.1)


## 부활 창 [부활하기] 뒤 — 모의 광고가 끝나 판이 다시 돌 때까지 (최대 3초).
func _until_playing(b: Node) -> void:
	for i in 180:
		if b.playing:
			return
		await get_tree().physics_frame


## 냥이가 가장 높은 블록 위에 섰는가 — 발이 맨 위 줄 윗면 바로 위 (되살아난 첫 프레임 기준, 위로 튀어 오름 허용).
func _on_top(b: Node) -> bool:
	var top := 1 << 30
	for c: Vector2i in b.grid.keys():
		top = mini(top, c.y)
	var feet: float = b.me.position.y + 25.0
	return top == 1 << 30 or (feet <= float(top) * b.CELL + 1.0 and feet >= float(top) * b.CELL - b.CELL * 2.0)


## 서투른 AI 를 5분 동안 쓰러질 때마다 되살린다 — 되살아나자마자 또 쓰러지는 일(3초 안)을 기록하고 실제 무적 시간 안에는 사망이 없어야 하며, 방해 요소를 모두 만난다.
func _revive_sim() -> void:
	for r in 3:
		seed(300 + r)
		var st := SoloRules.setup()
		st.players[0]["skill"] = _skill
		var inst: Node = await _open(st)
		var b: Node = inst.get_node("Board")
		b.me.set("ai", true)
		var ups := 0
		var last := -1.0
		var short := 0
		var early := 0
		var whys := {}
		var guard := 0
		while b.run_time < 300.0 and guard < 60 * 900:
			guard += 1
			await get_tree().physics_frame
			if inst.solo_down.visible and not Bm.busy:
				if last >= 0.0 and b.run_time - last < 3.0:
					short += 1
					print("revive interval seed=", st.seed, " dt=", b.run_time - last, " cause=", b.down_why)
					if b.run_time - last < CoopRules.INVULN_TIME - 1.0 / 60.0:
						early += 1
				var why := str(b.down_why.get(0, ""))
				whys[why] = int(whys.get(why, 0)) + 1
				ups += 1
				inst.solo_down.revive_btn.pressed.emit()
				await _until_playing(b)
				if not b.playing or not b.me.alive:
					_check(false, "부활 실패 seed=%s" % st.seed)
					break
				last = b.run_time
		_check(b.run_time >= 300.0 and ups > 0 and early == 0 and b.solo_n >= 5,
				"5분 %d: 되살아난 수 %d %s · 방해 요소 %d번 · 3초 안에 또 쓰러짐 %d · %d층"
				% [r, ups, whys, b.solo_n, short, b.best_height])
		b.playing = false
		inst.queue_free()
		await _wait(0.1)


## AI 하나가 쓰러질 때까지 오른 층.
func _life(sk: float, r: int) -> int:
	seed(100 + r)
	var st := SoloRules.setup()
	st.players[0]["skill"] = sk
	var inst: Node = await _open(st)
	EventBus.game_over.disconnect(inst._on_game_over)  # 재는 판이라 기록을 남기지 않는다
	var b: Node = inst.get_node("Board")
	b.me.set("ai", true)
	var tr_t := 0.0
	while b.playing and b.run_time < _cap:
		await get_tree().physics_frame
		if _trace and b.run_time >= tr_t:
			tr_t += 5.0
			var surf := EscapeBoard.col_surface(b.grid, -100000, b.rows, b.COLS)
			var cat_row := int(floor(b.me.position.y / b.CELL))
			var rel: Array = Array(surf).map(func(x: int) -> int: return cat_row - x)
			print("     %3.0fs 층 %d 냥이 줄 %d · 열 높이(냥이 기준) %s · 나오는 줄 +%d" % [b.run_time, b.best_height, b.rows - cat_row, rel, cat_row - b._endless_top_row()])
	var f: int = b.best_height
	print("   skill %.1f run %d: %d층 %.0f초 haz %d %s%s" % [sk, r, f, b.run_time, b.solo_n, b.down_why,
			" (시간 끝)" if b.playing else ""])
	if _shots or _sim_only:
		await _shot("life_%.1f_%d" % [sk, r])
	b.playing = false
	inst.queue_free()
	await _wait(0.1)
	return f


## 봇이 쓰러질 때까지 — 층 · 시간 · 까닭, 끝에 정렬한 층과 가운데.
func _bot_runs(level: String, runs: int) -> void:
	var floors: Array = []
	var times: Array = []
	var whys := {}
	for r in runs:
		seed(_seed0 + r)
		var st := SoloRules.setup()
		st.seed = _seed0 + r
		var inst: Node = await _open(st)
		EventBus.game_over.disconnect(inst._on_game_over)
		var b: Node = inst.get_node("Board")
		b._gap_rng.seed = _seed0 + r
		var bot := SoloBot.new(b, level, _seed0 + r)
		var marks := {}
		while b.playing and b.run_time < _cap:
			await get_tree().physics_frame
			bot.step(1.0 / 60.0)
			var m := int(b.best_height / 50) * 50
			if m > 0 and not marks.has(m):
				marks[m] = int(b.run_time)
		var why: String = str(b.down_why.get(0, "")) if not b.playing else "cap"
		whys[why] = int(whys.get(why, 0)) + 1
		floors.append(b.best_height)
		times.append(int(b.run_time))
		print("   bot %s run %d: %d층 %d초 haz %d dig %d %s 지나온 %s" % [level, r, b.best_height, b.run_time, b.solo_n, bot.digs, why, marks])
		b.playing = false
		inst.queue_free()
		await _wait(0.1)
	floors.sort()
	times.sort()
	print("BOT %s floors %s median %d · 시간 가운데 %d초 · %s" % [level, floors, floors[runs / 2], times[runs / 2], whys])


## 곡선: 층이 오르면 늘 빨라지거나 그대로다.
func _curves() -> void:
	var ok := true
	for f in 260:
		ok = ok and SoloRules.at(SoloRules.GAP, f + 1) <= SoloRules.at(SoloRules.GAP, f) \
				and SoloRules.at(SoloRules.FALL, f + 1) <= SoloRules.at(SoloRules.FALL, f) \
				and SoloRules.at(SoloRules.HAZ_EVERY, f + 1) <= SoloRules.at(SoloRules.HAZ_EVERY, f) \
				and EscapeBoard.lava_curve_speed(SoloRules.LAVA, f + 1) > EscapeBoard.lava_curve_speed(SoloRules.LAVA, f) \
				and SoloRules.jam_gaps(f + 1) <= SoloRules.jam_gaps(f) and SoloRules.jam_gaps(f) >= 1
	_check(ok, "층이 오를수록 간격·낙하·용암·방해 요소가 어려워진다 (막대 빈 칸은 늘 1칸 이상)")


## 지금 막 나온 방해 요소의 종류 (판에 보이는 것으로 안다).
func _kind_now(b: Node) -> String:
	var h: Node2D = b._haz_node()
	if not b.bar.is_empty():
		return "jam"
	if not b.bomb_drops.is_empty():
		return "bomb"
	if not h.bolts.is_empty():
		return "bolt"
	if not h.fires.is_empty():
		return "fire"
	return "spike"


## 순위 창 — 상위권 + 내 주변, 내 순위 없음, 실패.
func _rank_view() -> void:
	print("[solo] rank view")
	var v: Control = (load("res://mobile/ui/solo_rank_view.gd") as GDScript).new()
	add_child(v)
	var rows: Array = []
	for r: int in range(1, 11) + range(27, 48):
		rows.append({"rank": r, "id": "u%d" % r, "name": "냥이-%d" % (2000 + r), "cat": "cream", "floors": 180 - r * 3})
	v.open_with({"total": 1234, "me": {"rank": 37, "floors": 69}, "rows": rows})
	await _wait(0.6)
	_check(v.visible and v._list.get_child_count() == rows.size() + 1, "상위 10명 + 내 주변, 사이에 ⋯ 한 줄")
	if _shots:
		await _audit_shot(v, "rank")
	v.open_with({"total": 0, "me": {"rank": 0, "floors": 0}, "rows": []})
	await _wait(0.3)
	_check(v._empty.visible and v._empty.text == tr("SOLO_RANK_EMPTY"), "아무도 없으면 안내 글")
	if _shots:
		await _audit_shot(v, "rank_empty")
	v.queue_free()


func _audit_shot(n: Node, name: String) -> void:
	await _shot(name)
	if DisplayServer.get_name() == "headless":
		return
	UiAudit.begin()
	UiAudit.redraw_all(n)
	await RenderingServer.frame_post_draw
	var found := UiAudit.analyze(n, get_viewport().get_visible_rect().size)
	UiAudit.end()
	_check(found.is_empty(), "%s 겹침·간격 0건 %s" % [name, found.map(func(f: Dictionary) -> String: return f.msg)])


## 로비 [싱글 무한모드] → 판 → [다시 도전] → [타이틀로]. 씬이 실제로 바뀌므로 이 노드를 루트로 옮겨 둔다.
func _flow() -> void:
	print("[solo] flow")
	var tree := get_tree()
	tree.current_scene = null
	# Keep shared lobby/game scripts loaded across scene changes until the test exits.
	var title: Node = preload("res://mobile/ui/title_mobile.tscn").instantiate()
	tree.root.add_child(title)
	tree.current_scene = title
	await _wait(0.5)
	title._dismiss_splash()
	title._battle.solo_btn.pressed.emit()
	for frame in 300:
		await tree.process_frame
		if tree.current_scene != null and tree.current_scene != title:
			break
	var s: Node = tree.current_scene
	_check(s != null and s.get("solo") == true, "[싱글 무한모드] → 매칭 없이 바로 싱글 판")
	if s == null or s.get("solo") != true:
		return
	s.death_popup.restart_pressed.emit()
	await _wait(0.5)
	var s2: Node = tree.current_scene
	_check(s2 != null and s2 != s and s2.get("solo") == true, "[다시 도전] → 새 싱글 판")
	if s2 == null or s2.get("solo") != true:
		return
	s2.death_popup.title_pressed.emit()
	await _wait(1.0)
	var s3: Node = tree.current_scene
	_check(s3 != null and s3.get("solo") == null, "[타이틀로] → 판에서 나간다")
	if s3 != null:
		s3.queue_free()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp_shots/solo"))
	get_viewport().get_texture().get_image().save_png("res://.tmp_shots/solo/m_%s.png" % name)
