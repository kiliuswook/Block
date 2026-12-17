extends Node
## 서바이벌 판 시작 용암 점검 (docs/systems/coop.md 용암 시작 멈춤) — 실제 판(coop_main.tscn)을 넷 다 AI 로 돌려
## 첫 블록이 바닥에 닿는 순간 용암이 바닥에서 몇 칸 아래인지, 그 뒤 초마다 용암과 바닥 거리를 찍는다.
##   godot --headless --fixed-fps 60 --path . res://tests/lava_start_probe.tscn -- --trophy=2000 --runs=3
## 결과는 user://lava_start_probe.txt 에도 남긴다.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
var _out: Array = []


func _log(s: String) -> void:
	print(s)
	_out.append(s)


func _ready() -> void:
	var runs := 3
	var trophy := 2000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--trophy="):
			trophy = int(a.get_slice("=", 1))
	var w := get_window()
	w.size = Vector2i(540, 960)
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	await get_tree().process_frame
	Sfx.live_mute = true
	for r in runs:
		seed(100 + r)
		await _one(r, trophy)
	var f := FileAccess.open("user://lava_start_probe.txt", FileAccess.WRITE)
	f.store_string("\n".join(_out))
	f.close()
	get_tree().quit(0)


func _one(r: int, trophy: int) -> void:
	var st := CoopRules.offline_setup(100 + r)
	for p: Dictionary in st.players:
		p["trophy"] = trophy
	Engine.set_meta("coop_setup", st)
	var inst: Node = (load("res://mobile/coop/coop_main.tscn") as PackedScene).instantiate()
	add_child(inst)
	var b: Node = inst.get_node("Board")
	await get_tree().process_frame
	b.me.set("ai", true)
	var t := 0.0
	while not b.playing and t < 10.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	var cell: float = b.CELL
	var floor_y: float = b.rows * cell
	var lava0: float = b.lava_y
	_log("run %d: trophy %d head %d lava speed %.1f px/s (%.2f칸/초) · 시작 용암 = 바닥 아래 %.1f칸 · 첫 착지 뒤 멈춤 %.1fs" % [r + 1, trophy,
			b.diff_head, b._lava_speed(), b._lava_speed() / cell, (lava0 - floor_y) / cell, b.LAVA_HOLD_AFTER_LAND])
	var n0: int = b.grid.size()
	var landed := false
	var next_mark := 1.0
	t = 0.0
	while b.playing and t < 30.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not landed and b.grid.size() > n0:
			landed = true
			_log("   첫 블록 착지 t=%.2fs · 용암 = 바닥 아래 %.2f칸 (%.0fpx)" % [b.run_time, (b.lava_y - floor_y) / cell, b.lava_y - floor_y])
		if b.run_time >= next_mark:
			_log("   t=%2.0fs 용암-바닥 %.2f칸 · 블록 %d칸 · 최고층 %d" % [b.run_time, (b.lava_y - floor_y) / cell, b.grid.size(), b.best_height])
			next_mark += 1.0
			if next_mark > 12.0 and landed:
				break
	inst.queue_free()
	for i in 3:
		await get_tree().process_frame
