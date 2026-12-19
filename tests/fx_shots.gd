extends Node
## 인게임 이펙트 스프라이트 점검 (docs/systems/fx_sprites.md, 2026-12-19 UI/UX 2차 5단계) — 1080×1920 세로, 무한의 계단.
## 판을 멈춰 두고 이펙트마다 같은 진행도(앞·가운데·끝)로 한 장씩 찍어 우물 부분을 잘라 붙인다.
## 실행: godot --path . res://tests/fx_shots.tscn [-- --tag=after] → .tmp_shots/fx/fx_<tag>.png
## (전후 비교: shared/assets/fx 를 잠시 치우고 --tag=before 로 돌리면 예전 코드 그림이 찍힌다)

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/fx"
const KS := [0.12, 0.45, 0.8]

var _tag := "after"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.substr(6)
	DirAccess.make_dir_recursive_absolute(OUT)
	GameState.rules = GameState.RULES_AIM
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	await _fit(Vector2i(1080, 1920))
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	await _secs(0.4)
	var b: EscapeBoard = inst.get_node("Board")
	var bottom := b.rows - 1
	for y in range(bottom - 2, bottom + 1):
		for x in range(1, 10):
			b.grid[Vector2i(x, y)] = "T" if x % 2 == 0 else "L"
	b.player.position = Vector2(8.5 * b.CELL, (bottom - 3) * b.CELL + b.CELL * 0.5 - 6.0)
	b.lava_y = (bottom + 2) * b.CELL
	b.bombs = false
	await _frames(3)
	b.process_mode = Node.PROCESS_MODE_DISABLED  # 판을 멈춘다 — 이펙트 나이는 손으로 정한다
	b.player.process_mode = Node.PROCESS_MODE_DISABLED
	var C := b.CELL
	var top := float(bottom - 12) * C
	var rows: Array[Image] = []
	for k: float in KS:
		b.dust.clear()
		b.shards.clear()
		b.sparks.clear()
		b.rings.clear()
		b.row_flash.clear()
		b.booms.clear()
		b.wfx.clear()
		seed(5)
		# 먼지 · 파편+타격 별 · 착지 링 · 줄 섬광 · 폭발 · 장풍 · 드릴 · 갈고리
		var p_dust := Vector2(2.0 * C, top + 2.5 * C)
		b._spawn_dust(p_dust, 7, 1.0)
		for d in b.dust:
			d[2] = float(d[3]) * k
			d[0] = (d[0] as Vector2) + (d[1] as Vector2) * 0.15 * k
		var p_sh := Vector2(5.0 * C, top + 2.5 * C)
		b._spawn_shards(p_sh, Color("ff7aa8"), 8)
		for sh in b.shards:
			sh[2] = b.SHARD_TIME * k
			sh[0] = (sh[0] as Vector2) + (sh[1] as Vector2) * 0.25 * k
			sh[5] = float(sh[5]) + k * 4.0
		for e in b.sparks:
			e[1] = b.SPARK_TIME * k
		b.rings.append([Vector2(8.0 * C, top + 3.0 * C), b.RING_TIME * k, C * 1.8, Color("7ad3ff").lerp(Color.WHITE, 0.6)])
		b.row_flash.append([int(top / C) + 5, b.ROW_FLASH_TIME * k])
		b.booms.append([Vector2(2.5 * C, top + 8.5 * C), b.BOOM_TIME * k])
		var ga := Vector2(6.0 * C, top + 10.0 * C)
		var gb := Vector2(8.5 * C, top + 7.5 * C)
		b.wfx.append([7, ga, gb, 0.0])
		b.wfx[-1][3] = b.wfx_life(b.wfx[-1]) * k
		var da := Vector2(4.5 * C, top + 11.0 * C)
		b.wfx.append([4, da, da + Vector2(0.0, 2.0 * C), 0.0])
		b.wfx[-1][3] = b.wfx_life(b.wfx[-1]) * k
		var ha := Vector2(0.5 * C, top + 12.5 * C)
		b.wfx.append([3, ha, ha + Vector2(6.0 * C, -1.5 * C), 0.0])
		b.wfx[-1][3] = b.wfx_life(b.wfx[-1]) * k
		b.queue_redraw()
		await _frames(3)
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/fx_%s_k%d.png" % [OUT, _tag, int(k * 100)])
		rows.append(img)
	print("FX SHOTS DONE ", _tag)
	get_tree().quit()


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = sz / 2
	await get_tree().process_frame
	await get_tree().process_frame


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) / 1000.0 < s:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
