extends Node
## 스토어 스크린샷용 서바이벌 판 장면 — 냥이 넷 모두 AI 로 실제 판(coop_main.tscn)을 돌리며 1초마다 찍는다.
## 이름은 사람 같은 닉네임, 냥이·장비는 골라 둔다. 저장은 건드리지 않는다(DevRun 오프라인).
##   godot --fixed-fps 60 --path . res://tests/store_ingame_cap.tscn -- --mobile [--seed=7] [--from=8] [--to=45] [--loc=en --out=res://.tmp_shots_en/store_ingame]
## → .tmp_shots/store_ingame/s<seed>_<초>.png

const CoopRules := preload("res://mobile/coop/coop_rules.gd")

const NICKS := ["치즈냥", "Mango", "구름빵", "Tofu"]
const CATS := ["strawberry", "baker", "pirate", "space"]
const GEAR := ["claw:3", "yarn:3", "drill:2", "claw:2"]


var _out := "res://.tmp_shots/store_ingame"


func _ready() -> void:
	var seed_v := 7
	var from := 8.0
	var to := 45.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--from="):
			from = float(a.get_slice("=", 1))
		elif a.begins_with("--to="):
			to = float(a.get_slice("=", 1))
		elif a.begins_with("--loc="):  # 영어판 스토어 그림 (2026-12-15)
			TranslationServer.set_locale(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
	DisplayServer.window_set_size(Vector2i(731, 1300))
	await get_tree().process_frame
	await get_tree().process_frame
	var players: Array = []
	for i in 4:
		players.append({"nick": NICKS[i], "cat": CATS[i], "ai": i > 0, "me": i == 0,
				"gear": GEAR[i], "trophy": 1300})
	Engine.set_meta("coop_setup", {"seed": seed_v, "players": players})
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	b.me.set("ai", true)
	var t := 0.0
	while not b.playing and t < 10.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	var out := _out
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	t = 0.0
	var next := from
	while b.playing and t < to:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if t >= next:
			next += 1.0
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/s%d_%02d.png" % [out, seed_v, int(t)])
	print("done t=%.1f" % t)
	get_tree().quit()
