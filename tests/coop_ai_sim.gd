extends Node
## 서바이벌 AI 실력 시뮬레이션 (docs/systems/coop_ai.md) — 실제 판(coop_main.tscn)을 냥이 넷 모두 AI 로 돌린다.
##   godot --headless --fixed-fps 60 --path . res://tests/coop_ai_sim.tscn -- --trophy=1600 --skills=0.2,0.5,0.5,0.5 --runs=20 [--seed=1]
## --gear=bomb[:lv]: 네 자리 모두 이 장비(째깍 폭탄 시험, 2026-12-20). 단계를 빼면 4.
## --no-ai-weapons: AI 가 장비를 쓰지 않는다(2026-12-14 전과 견주기). 판마다 AI 장비 사용 수(wpn)를 찍는다.
## --skills: 자리 0~3 의 실력(0~1). "auto" 면 자리 1~3 은 판 트로피로 정한 AI 실력(CoopRules.ai_skill)을 쓴다.
## 판마다 자리별 탈락 순서·버틴 시간·쓰러진 까닭(용암·막대·깔림)을 찍고, 끝에 자리별 평균 순위·1위 비율을 모은다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CoopCat := preload("res://mobile/coop/coop_cat.gd")

var _cause := {}
const Weapons := preload("res://core/scripts/weapons.gd")
var _watch := "--watch" in OS.get_cmdline_user_args()
var _dump_at := -1.0
var _hist := {}
var _film := "--film" in OS.get_cmdline_user_args()
var _deaths: Array = []
var _trail := {}
var _wpn_uses := 0
var _ai_causes := {}  # AI 자리(1~3)만 — 쓰러진 까닭 (2026-12-15 AI 생존력)
var _ai_early := [0, 0]  # AI 가 20초 안 · 30초 안에 쓰러진 수
var _ai_n := 0


func _ready() -> void:
	var runs := 10
	var seed0 := 1
	var trophy := 1000
	var skills: Array = []
	var auto := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed0 = int(a.get_slice("=", 1))
		elif a.begins_with("--dump="):
			_dump_at = float(a.get_slice("=", 1))
		elif a.begins_with("--trophy="):
			trophy = int(a.get_slice("=", 1))
		elif a.begins_with("--skills="):
			var v := a.get_slice("=", 1)
			for s in v.split(","):
				if s == "auto":
					auto = true
					skills.append(-1.0)
				else:
					skills.append(float(s))
	while skills.size() < CoopRules.PLAYERS:
		skills.append(-1.0)
	CoopCat.ai_weapons = not ("--no-ai-weapons" in OS.get_cmdline_user_args())
	var w := get_window()
	w.size = Vector2i(540, 960)
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	await get_tree().process_frame
	Sfx.live_mute = true
	var place_sum := [0.0, 0.0, 0.0, 0.0]
	var wins := [0, 0, 0, 0]
	var life_sum := [0.0, 0.0, 0.0, 0.0]
	var causes := {}
	var times: Array = []
	for r in runs:
		seed(seed0 + r)
		var res: Dictionary = await _one(r, trophy, skills)
		times.append(res.time)
		for s in CoopRules.PLAYERS:
			place_sum[s] += float(res.places[s])
			if int(res.places[s]) == 1:
				wins[s] += 1
			life_sum[s] += float(res.life[s])
		for k: String in res.causes:
			causes[k] = int(causes.get(k, 0)) + 1
	print("== trophy %d head %d skills %s auto=%s runs %d ai_weapons %s uses/run %.1f" % [trophy,
			CoopRules.BattleRules.head_floors(float(trophy)), skills, auto, runs, CoopCat.ai_weapons, float(_wpn_uses) / runs])
	for s in CoopRules.PLAYERS:
		print("  seat %d skill %.2f: avg place %.2f · 1st %d%% · avg life %.0fs" % [s, _skill_of(s, skills, trophy),
				place_sum[s] / runs, 100 * wins[s] / runs, life_sum[s] / runs])
	times.sort()
	print("  match time: median %.0fs min %.0fs max %.0fs" % [times[times.size() / 2], times[0], times[-1]])
	print("  causes: %s" % [causes])
	var bins := [0, 0, 0, 0, 0]
	for d: float in _deaths:
		bins[mini(int(d / 15.0), 4)] += 1
	print("  deaths by time 0-15/15-30/30-45/45-60/60+: %s" % [bins])
	print("  AI seats: n %d · died<20s %d%% · died<30s %d%% · causes %s" % [_ai_n,
			100 * _ai_early[0] / maxi(_ai_n, 1), 100 * _ai_early[1] / maxi(_ai_n, 1), _ai_causes])
	get_tree().quit(0)


func _skill_of(seat: int, skills: Array, trophy: int) -> float:
	var s := float(skills[seat])
	return s if s >= 0.0 else CoopRules.ai_skill(float(trophy))


func _one(r: int, trophy: int, skills: Array) -> Dictionary:
	var st := CoopRules.offline_setup(seed0_for(r))
	var players: Array = st.players
	var force := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--gear="):
			var g := a.get_slice("=", 1)
			force = Weapons.gear_code(g.get_slice(":", 0), int(g.get_slice(":", 1)) if ":" in g else 4)
	for i in players.size():
		players[i]["trophy"] = trophy
		if force != "":
			players[i]["gear"] = force
		if float(skills[i]) >= 0.0:
			players[i]["skill"] = float(skills[i])
	Engine.set_meta("coop_setup", st)
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	b.me.set("ai", true)
	if float(skills[0]) >= 0.0:
		b.me.set("skill", float(skills[0]))
	var died := {}
	var causes: Array = []
	var t := 0.0
	while not b.playing and t < 10.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	if "--ref" in OS.get_cmdline_user_args():
		b.me.set("saves", 0)  # 자리 0 = 사람 대신 (버팀 없음)
	var saves0: Array = b.cats.map(func(c: Player) -> int: return int(c.get("saves")))
	t = 0.0
	while b.playing and t < 900.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if _film and int(t * 60.0) % 30 == 0 and t < 30.0:
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp_shots/coop_ai"))
			get_viewport().get_texture().get_image().save_png("res://.tmp_shots/coop_ai/f%d_%04.1f.png" % [r, t])
		if _watch and int(t * 60.0) % 15 == 0:
			for c: Player in b.cats:
				var k := int(c.get("seat"))
				if c.alive:
					if not _trail.has(k):
						_trail[k] = []
					(_trail[k] as Array).append("(%d,%.1f tx%d jr%d ax%d %s %s)" % [int(c.position.x / b.CELL), c.rect().end.y / b.CELL, int(float(c.get("_target_x")) / b.CELL), int(c.get("_jump_row")), int(c.get("_ax")), "F" if c.on_floor else "a", c.get("_dbg")])
					if (_trail[k] as Array).size() > 12:
						(_trail[k] as Array).pop_front()
		if _watch and int(t * 60.0) % 30 == 0:
			var line := "   t=%.1f lava=%d best=%d |" % [b.run_time, int(b.lava_y / b.CELL), b.best_height]
			for c: Player in b.cats:
				if c.alive:
					line += " s%d r%d c%d tr%d tx%d ax%d |" % [int(c.get("seat")), int(c.rect().end.y / b.CELL),
							int(c.position.x / b.CELL), int(c.get("_target_row")), int(float(c.get("_target_x")) / b.CELL), int(c.get("_ax"))]
			print(line)
			if _dump_at > 0.0 and b.run_time >= _dump_at:
				_dump_at += 1.0
				var y0 := int(b.lava_y / b.CELL) - 12
				for y in range(y0, y0 + 14):
					var row := ("  ~ " if y == int(b.lava_y / b.CELL) else "    ") + "%3d " % y
					for x in b.COLS:
						var ch := "#" if b.grid.has(Vector2i(x, y)) else "."
						for c: Player in b.cats:
							if c.alive and int(c.position.x / b.CELL) == x and int(c.position.y / b.CELL) == y:
								ch = str(int(c.get("seat")))
						row += ch
					print(row)
				for c: Player in b.cats:
					if c.alive:
						print("    s%d pos=%s v=%s floor=%s wall=%d jr=%d" % [int(c.get("seat")), c.position.round(), c.velocity.round(), c.on_floor, c.wall_dir, int(c.get("_jump_row"))])
		for c: Player in b.cats:
			var s := int(c.get("seat"))
			if not c.alive and not died.has(s):
				died[s] = b.run_time
				_deaths.append(b.run_time)
				if _watch:
					print("   DIED s%d t=%.1f row=%.1f lava=%.1f why=%s" % [s, b.run_time, c.rect().end.y / b.CELL, b.lava_y / b.CELL, b.down_why.get(s, "?")])
					_hist[s] = true
					print("     trail ", " ".join(_trail.get(s, [])))
					var y0 := int(b.lava_y / b.CELL) - 8
					for y in range(y0, y0 + 10):
						var row := ("  ~ " if y == int(b.lava_y / b.CELL) else "    ") + "%3d " % y
						for x in b.COLS:
							var ch := "#" if b.grid.has(Vector2i(x, y)) else "."
							if b.grid.has(Vector2i(x, y)) and str(b.grid[Vector2i(x, y)]) in ["K", "B", "G"]:
								ch = str(b.grid[Vector2i(x, y)])
							row += ch
						print(row)
	for s in b.down_why:
		causes.append(str(b.down_why[s]))
		if int(s) != 0:
			var why := str(b.down_why[s])
			_ai_causes[why] = int(_ai_causes.get(why, 0)) + 1
	for s in range(1, CoopRules.PLAYERS):
		_ai_n += 1
		if died.has(s) and str(b.down_why.get(s, "")) != "wipe":
			if float(died[s]) < 20.0:
				_ai_early[0] += 1
			if float(died[s]) < 30.0:
				_ai_early[1] += 1
	var places := []
	var life := []
	for s in CoopRules.PLAYERS:
		places.append(CoopRules.final_place(b.out_place, inst.peaks, inst.cat_downs, s))
		life.append(float(died.get(s, b.run_time)))
	var wpn: Array = b.cats.map(func(c: Player) -> String: return "%s%d" % [str(c.get("gear_id")), int(c.get("w_used"))])
	for c: Player in b.cats:
		_wpn_uses += int(c.get("w_used"))
	print("  run %d: head %d time %.0fs floor %d places %s life %s causes %s skill %s saves %s used %d wpn %s" % [r + 1,
			b.diff_head, b.run_time, b.best_height, places, life.map(func(x: float) -> int: return int(x)), causes,
			b.cats.map(func(c: Player) -> String: return "%.2f" % float(c.get("skill"))), saves0, b.ai_saved, wpn])
	var out := {"places": places, "life": life, "causes": causes, "time": b.run_time}
	inst.queue_free()
	for i in 3:
		await get_tree().process_frame
	return out


func seed0_for(r: int) -> int:
	return 1000 + r * 17


