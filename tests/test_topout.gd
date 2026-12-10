extends Node
## 블록 아웃 회귀 (docs/systems/topout.md, 2026-12-10 원더 "대전·무한에서 예전 스테이지 모드처럼, 생성된 블록이
## 내려올 자리가 없으면 즉시 종료").
## 실제 대전 판(battle_main.tscn)·협동 판(coop_main.tscn)을 세로로 열고:
##  - 블록이 나오는 줄(_endless_top_row) 바로 아래가 비어 있으면 판이 계속된다.
##  - 나온 자리 바로 아래가 쌓인 블록이면(한 칸도 못 내려옴) 즉시 끝 — 대전은 부활 없이 탈락(why "top"),
##    협동은 판 전체가 끝난다.
##  - 쌓인 블록이 그 줄 위로 넘어도 같다.
##  - 대전 AI 판도 같은 규칙으로 탈락한다.
##   godot --headless --path . res://tests/test_topout.tscn → ALL TESTS PASSED

const AI := preload("res://mobile/battle/ai_player.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	GameState.no_spin_rules = true
	for scene: String in ["res://mobile/battle/battle_main.tscn", "res://mobile/coop/coop_main.tscn"]:
		for kind: String in ["free", "blocked", "overflow"]:
			await _case(scene, kind)
	_ai_case()
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()


func _case(scene: String, kind: String) -> void:
	var tag := "%s %s" % ["battle" if scene.contains("battle") else "coop", kind]
	var inst: Node = (load(scene) as PackedScene).instantiate()
	add_child(inst)
	var b: Node2D = inst.get_node("Board")
	var t0 := Time.get_ticks_msec()
	while not b.playing and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_check(b.playing, "%s: 판 시작" % tag)
	_check(b.topout_rules(), "%s: 블록 아웃 판" % tag)
	var events: Array = []
	if b.has_signal("stream"):
		b.stream.connect(func(e: Dictionary) -> void: events.append(e))
	b.loose.clear()
	b.await_spawn = false
	var top: int = b._endless_top_row()
	match kind:
		"free":
			b._spawn_piece()
			_check(b.playing and not b.topped_out, "%s: 나올 자리 아래가 비면 계속" % tag)
		"blocked":
			# 블록 상자 둘째 줄 아래(top+2)를 꽉 채운다 — 어느 모양·방향이든 한 칸도 못 내려온다
			for x in b.COLS:
				b.grid[Vector2i(x, top + 2)] = "G"
			b._spawn_piece()
			_check(not b.playing and b.topped_out, "%s: 한 칸도 못 내려오면 즉시 끝" % tag)
		"overflow":
			b._merge_piece("O", 0, Vector2i(3, top - 3))
			_check(not b.playing and b.topped_out, "%s: 쌓인 블록이 나오는 줄 위로 넘으면 끝" % tag)
	if kind != "free":
		if b.has_method("standing_count"):
			_check(b.alive_count() == 0, "%s: 협동은 판 전체가 끝 (살아 있는 냥이 %d)" % [tag, b.alive_count()])
		else:
			_check(not b.can_revive(), "%s: 대전은 부활 없이 탈락" % tag)
			var why := ""
			for e: Dictionary in events:
				if e.get("k") == "die":
					why = str(e.get("why"))
			_check(why == "top", "%s: 탈락 까닭 top (%s)" % [tag, why])
	inst.queue_free()
	await get_tree().process_frame


## 대전 AI 판: 냥이 발 위 SPAWN_ABOVE 줄(블록이 나오는 줄) 바로 아래가 막히면 부활이 남아도 탈락.
func _ai_case() -> void:
	var feed := Feed.new()
	var ai := AI.new()
	ai.feed = feed
	ai.no_spin = true
	var why: Array = [""]  # 람다는 지역 변수를 값으로 붙잡는다 — 배열로 받는다
	ai.on_die = func(w: String) -> void: why[0] = w
	ai.setup(7, 7, 0.5)
	var top: int = ai._feet_row() - AI.SPAWN_ABOVE
	for x in AI.COLS:
		ai._grid[Vector2i(x, top + 2)] = 1
	ai._spawn()
	_check(why[0] == "top" and not ai.alive(), "ai: 나올 자리가 막히면 부활 없이 탈락 (%s)" % why[0])
