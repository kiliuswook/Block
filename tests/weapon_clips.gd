extends Node
## 장비 사용 장면 기록 (2026-12-10 원더 "설명은 간단한 말과 gif 같은 실제 사용 영상",
## 2026-12-20 원더 "영상이 아닌 코드로 렌더링" — 그림 띠 영상 대신 리플레이 기록).
## 실제 판(main_mobile.tscn, 1080×1920 세로)에 장비마다 쓰기 좋은 자리를 깔고 스킬을 쓰면서 판을 REC_HZ 로 기록한다.
## 결과: shared/assets/ui/clips/wpn_clips.res 하나 (메타 "clips" = {"<id>_<단계>": gzip(var_to_bytes(리플레이 v2))})
## — 장비 정보 팝업 `사용 방법` 이 보고 있는 단계 기록을 작은 판에서 다시 그린다 (core/scripts/gear_clip.gd).
## 단계마다 따로 기록한다 (2026-12-19 원더 "단계별로 효과가 다르기때문에 단계별 영상을 따로찍고 각각 단계에 맞게 보여주도록").
## 기록에는 화면 자리 "view"(냥이 둘레 4:3 폭 · 고정 자리 · 화면 경계, 판 좌표)를 함께 담는다 — 예전 영상이 자르던 자리와 같다.
## 실행: godot --path . res://tests/weapon_clips.tscn -- --bm-test  [--only=claw,hook] [--levels=1,4]
## (--only·--levels 로 일부만 다시 찍으면 나머지 기록은 그대로 둔다). 장비 동작·리플레이 형식이 바뀌면 다시 돌린다.
## 문서: docs/systems/weapons.md 9.2절

const Weapons := preload("res://core/scripts/weapons.gd")
const OUT_FILE := "res://shared/assets/ui/clips/wpn_clips.res"
const CROP := Vector2(520.0, 390.0)  # 냥이 둘레 (뷰포트 px, 4:3)
const SPRING_ZOOM := 1.45  # 스프링 발판: 바닥과 튀어 오른 꼭대기가 한 칸에 다 들어오게 넓게 찍는다
const REC_HZ := 30.0  # 기록 줄 / 초 (판 리플레이는 10 — 짧은 장면이라 촘촘히)
const LEAD := 0.33  # 쏘기 전 시간 (초)
const LENGTH := 2.67  # 장면 길이 (초, 예전 영상 32칸 ÷ 12fps)
## 째깍 폭탄: 놓고 → 왼쪽으로 비키고 → 5초 뒤 터지는 것까지 (2026-12-20)
const BOMB_LENGTH := 6.3
const BOMB_RUN := 0.55  # 놓은 뒤 왼쪽으로 달리는 시간 (초)
const BOARD_KEYS: Array[String] = ["simple", "aim", "turn", "no_float", "kind_hits", "air_moves", "no_dash",
		"pin_landed", "no_fever", "clear_floors", "no_spin", "bombs"]

var _fail := 0


func _ready() -> void:
	_check("--bm-test" in OS.get_cmdline_user_args(), "run with -- --bm-test (sandboxed save)")
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	GameState.touch_layout = {}
	Sfx.live_mute = true
	await _fit()
	var only: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			for x in a.substr(7).split(","):
				only.append(x)
	var levels: Array[int] = [1, 2, 3, 4]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels.clear()
			for x in a.substr(9).split(","):
				levels.append(int(x))
	var r: Resource = load(OUT_FILE) if ResourceLoader.exists(OUT_FILE) else Resource.new()
	var clips: Dictionary = r.get_meta("clips", {}) if r != null else {}
	for id in Weapons.IDS:
		if only.is_empty() or id in only:
			for lv in levels:
				var d := await _record(id, lv)
				if not d.is_empty():
					clips["%s_%d" % [id, lv]] = var_to_bytes(d).compress(FileAccess.COMPRESSION_GZIP)
	var out := Resource.new()
	out.set_meta("clips", clips)
	var total := 0
	for k: String in clips:
		total += (clips[k] as PackedByteArray).size()
	_check(ResourceSaver.save(out, OUT_FILE, ResourceSaver.FLAG_COMPRESS) == OK,
			"saved %s (%d clips, %.1f KB data)" % [OUT_FILE, clips.size(), total / 1024.0])
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.weapon_levels = {}
	GameState.save_game()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _record(id: String, lv: int) -> Dictionary:
	var n := 0
	for i in lv:
		n += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {id: n}
	GameState.weapon_equipped = id
	GameState.weapon_levels = {id: lv}
	GameState.mode = GameState.MODE_CLASSIC
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await _secs(0.6)
	var b: EscapeBoard = inst.get_node("Board")
	_check(b.weapons and b.weapon_id == id and b.weapon_lv == lv, "%s Lv%d: board holds the gear (lv %d)" % [id, lv, b.weapon_lv])
	b.loose.clear()
	var floor_row := _stage(b, id)
	# 장면 동안 판의 블록은 나오지 않게 — 무작위로 떨어진 블록이 냥이를 덮으면 장비 모습이 가려진다
	b.piece_type = ""
	b.await_spawn = true
	b.spawn_wait = 1.0e6
	b.land_grace_t = -1.0e6
	b.player.position = Vector2(3.5 * b.CELL, (floor_row - 1) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	b.player.facing = 1
	b.weapon_cd = 0.0  # 판 시작 쿨타임(2026-12-20)을 건너뛴다 — 장면은 바로 쓴다
	await _secs(0.5)
	# 스프링 발판은 튀어 오르는 높이가 보이게 화면을 출발 자리에 묶는다 (냥이를 따라가면 제자리처럼 보인다)
	var anchor: Variant = b.player.position + Vector2(0.0, -1.6 * b.CELL) if id in ["spring", "gust"] else null
	if id == "bomb":  # 놓은 자리와 비킨 자리(왼쪽 끝)가 한 화면에
		anchor = Vector2(2.0 * b.CELL, b.player.position.y - 0.8 * b.CELL)
	# 화면 자리 (판 좌표): 뷰포트 px → 판 배율로 나눈다
	var xf := b.get_global_transform_with_canvas()
	var k := xf.get_scale().x
	var vs := get_viewport().get_visible_rect().size
	var inv := xf.affine_inverse()
	var view := {"w": CROP.x / k * (SPRING_ZOOM if anchor != null else 1.0),
			"bounds": Rect2(inv * Vector2.ZERO, inv * vs - inv * Vector2.ZERO)}
	if anchor != null:
		view["anchor"] = anchor
	# 여기서부터 기록: 판을 연 순간처럼 다시 시작하고(격자 전체가 첫 줄에 들어간다), 줄은 REC_HZ 로 직접 적는다.
	b._rec_begin()
	b._rec_timer = -1.0e6  # 판 자체의 10Hz 기록은 멈춘다
	b._rec_frame()
	b._rec_opening = false
	var step := 1.0 / REC_HZ
	var fired := false
	var t := 0.0
	var length := BOMB_LENGTH if id == "bomb" else LENGTH
	var fired_t := 0.0
	while t < length:
		await _secs(step)
		t += step
		if not fired and t >= LEAD:
			fired = b.weapon_fire(0)
			fired_t = t
			if fired and id == "bomb":
				Input.action_press("move_left")
		if id == "bomb" and fired and t - fired_t >= BOMB_RUN and Input.is_action_pressed("move_left"):
			Input.action_release("move_left")
		b._rec_frame()
	Input.action_release("move_left")
	if id == "bomb":
		_check(b.player.alive and b.plants.is_empty(), "%s Lv%d: blew up and the cat ran clear" % [id, lv])
	_check(fired, "%s Lv%d: skill fired" % [id, lv])
	var d := b.rec_export()
	d["step"] = step
	d["view"] = view
	var keys := {}
	for key in BOARD_KEYS:
		keys[key] = b.get(key)
	d["board"] = keys
	_check(int(d.get("frames", PackedInt32Array()).size()) > 0, "%s Lv%d: %d rows" % [id, lv, d.get("frames", PackedInt32Array()).size() / b.REC_STRIDE])
	inst.queue_free()
	await _secs(0.2)
	return d


## 장비마다 쓰는 모습이 잘 보이는 자리를 깐다. 돌려주는 값 = 냥이가 딛고 선 줄.
func _stage(b: EscapeBoard, id: String) -> int:
	b.grid.clear()
	var fl := b.rows - 4  # 냥이 발판 — 우물 바닥보다 조금 위(영상 칸 안에 위아래가 다 들어오게)
	for y in range(fl, b.rows):
		for x in range(0, 9):  # 맨 오른쪽 한 칸은 비운다 — 꽉 찬 줄이 녹화 중에 지워지지 않게
			b.grid[Vector2i(x, y)] = "T" if (x + y) % 2 == 0 else "L"
	match id:
		"claw", "yarn":  # 머리 위 천장
			for y in range(fl - 6, fl - 3):
				for x in range(0, 9):
					b.grid[Vector2i(x, y)] = "Z" if (x + y) % 2 == 0 else "O"
		"paw":  # 앞쪽 벽
			for y in range(fl - 3, fl):
				for x in range(5, 8):
					b.grid[Vector2i(x, y)] = "J" if (x + y) % 2 == 0 else "S"
		"hook":  # 오른쪽 위 턱
			for x in range(6, 10):
				b.grid[Vector2i(x, fl - 4)] = "I"
		"drill":  # 두꺼운 바닥 — 아래로 뚫는다
			for y in range(fl, b.rows):
				for x in range(2, 6):
					b.grid[Vector2i(x, y)] = "O"
		"nade":  # 조금 떨어진 앞 벽
			for y in range(fl - 3, fl):
				for x in range(6, 9):
					b.grid[Vector2i(x, y)] = "J" if (x + y) % 2 == 0 else "S"
		"spring":  # 뚫린 하늘 — 가운데에서 높이 튀어 오른다 (벽 없음)
			pass
		"bomb":  # 오른쪽 벽 — 놓고 왼쪽으로 비키면 벽이 터진다 (2026-12-20)
			for y in range(fl - 3, fl):
				for x in range(4, 7):
					b.grid[Vector2i(x, y)] = "J" if (x + y) % 2 == 0 else "S"
		"gust":  # 머리 위로 떨어지는 블록 — 위로 날려 보낸다 (2026-12-17)
			b.loose.clear()
			b.loose.append({"t": "O", "r": 0, "p": Vector2i(3, fl - 7), "s": b.PieceState.FALLING, "ft": 0.0,
					"lt": 0.0, "o": -1, "f0": fl - 7})
	if b.mode == b.Mode.ENDLESS:
		b.lava_y = (b.rows + 6) * b.CELL
	return fl


func _fit() -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_fail += 1
		print("  FAIL ", what)
