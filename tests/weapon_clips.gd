extends Node
## 장비 사용 영상 만들기 (2026-12-10 원더 "설명은 간단한 말과 gif 같은 실제 사용 영상").
## 실제 판(main_mobile.tscn, 1080×1920 세로)에 장비마다 쓰기 좋은 자리를 깔고 스킬을 쓴 다음,
## 냥이 둘레를 CLIP_FPS 로 CLIP_FRAMES 장 찍어 그림 띠 하나로 붙인다 (CLIP_COLS 칸씩 줄).
## 결과: shared/assets/ui/clips/wpn_clip_<id>_<단계>.webp (손실 WebP) — 장비 정보 팝업 `사용 방법` 이 보고 있는 단계 영상을 돌린다.
## 단계마다 따로 찍는다 (2026-12-19 원더 "단계별로 효과가 다르기때문에 단계별 영상을 따로찍고 각각 단계에 맞게 보여주도록").
## 실행: godot --path . res://tests/weapon_clips.tscn -- --bm-test  [--only=claw,hook] [--levels=1,4]
## 다 만든 뒤 --import 를 다시 돌린다. 문서: docs/systems/weapons.md 7절

const Weapons := preload("res://core/scripts/weapons.gd")
const OUT_DIR := "E:/WonderWheel/Games/CatTris/dev/shared/assets/ui/clips"
const CROP := Vector2(520.0, 390.0)  # 냥이 둘레 (뷰포트 px, 4:3)
const FRAME := Vector2i(320, 240)  # 띠 한 칸
const SPRING_ZOOM := 1.45  # 스프링 발판: 바닥과 튀어 오른 꼭대기가 한 칸에 다 들어오게 넓게 찍는다
const LEAD := 4  # 쏘기 전 칸 수

var _fail := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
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
	for id in Weapons.IDS:
		if only.is_empty() or id in only:
			for lv in levels:
				await _record(id, lv)
	GameState.weapon_copies = {}
	GameState.weapon_equipped = ""
	GameState.weapon_levels = {}
	GameState.save_game()
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED %d" % _fail)
	get_tree().quit()


func _record(id: String, lv: int) -> void:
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
	var tc: CanvasLayer = inst.get_node_or_null("TouchControls")
	if tc != null:
		tc.visible = false  # 영상에는 판만
	var floor_row := _stage(b, id)
	b.player.position = Vector2(3.5 * b.CELL, (floor_row - 1) * b.CELL + b.CELL * 0.5 - 6.0)
	b.player.velocity = Vector2.ZERO
	b.player.facing = 1
	await _secs(0.5)
	var frames: Array[Image] = []
	var step := 1.0 / Weapons.CLIP_FPS
	var fired := false
	# 스프링 발판은 튀어 오르는 높이가 보이게 화면을 출발 자리에 묶는다 (냥이를 따라가면 제자리처럼 보인다)
	var anchor: Variant = b.player.position + Vector2(0.0, -1.6 * b.CELL) if id in ["spring", "gust"] else null
	for k in Weapons.CLIP_FRAMES:
		if k == LEAD:
			fired = b.weapon_fire(0)
		frames.append(_grab(b, anchor))
		await _secs(step)
	_check(fired, "%s Lv%d: skill fired" % [id, lv])
	var rows := ceili(Weapons.CLIP_FRAMES / float(Weapons.CLIP_COLS))
	var sheet := Image.create(FRAME.x * Weapons.CLIP_COLS, FRAME.y * rows, false, Image.FORMAT_RGB8)
	for k in frames.size():
		sheet.blit_rect(frames[k], Rect2i(Vector2i.ZERO, FRAME),
				Vector2i((k % Weapons.CLIP_COLS) * FRAME.x, (k / Weapons.CLIP_COLS) * FRAME.y))
	var path := "%s/wpn_clip_%s_%d.webp" % [OUT_DIR, id, lv]
	_check(sheet.save_webp(path, true, 0.72) == OK, "%s Lv%d: saved %s" % [id, lv, path.get_file()])
	inst.queue_free()
	await _secs(0.2)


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
		"gust":  # 머리 위로 떨어지는 블록 — 위로 날려 보낸다 (2026-12-17)
			b.loose.clear()
			b.loose.append({"t": "O", "r": 0, "p": Vector2i(3, fl - 7), "s": b.PieceState.FALLING, "ft": 0.0,
					"lt": 0.0, "o": -1, "f0": fl - 7})
	if b.mode == b.Mode.ENDLESS:
		b.lava_y = (b.rows + 6) * b.CELL
	return fl


## 냥이 둘레를 잘라 한 칸 크기로 줄인다 (냥이가 칸의 아래쪽 65% 자리에 오게).
func _grab(b: EscapeBoard, anchor: Variant = null) -> Image:
	var img := get_viewport().get_texture().get_image()
	var k := img.get_width() / get_viewport().get_visible_rect().size.x  # 창 px / 뷰포트 px
	var at := b.player.get_global_transform_with_canvas().origin * k
	if anchor != null:
		at = (b.get_global_transform_with_canvas() * (anchor as Vector2)) * k
	var crop := CROP * k * (SPRING_ZOOM if anchor != null else 1.0)
	var vs := Vector2(img.get_size())
	var o := (at - Vector2(crop.x * 0.5, crop.y * 0.65)).clamp(Vector2.ZERO, vs - crop)
	var r := img.get_region(Rect2i(Vector2i(o), Vector2i(crop)))
	r.convert(Image.FORMAT_RGB8)
	r.resize(FRAME.x, FRAME.y, Image.INTERPOLATE_LANCZOS)
	return r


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
