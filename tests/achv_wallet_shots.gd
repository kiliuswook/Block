extends "res://tests/mobile_shots.gd"
## 업적 보상을 받으면 상단 재화(캔)가 바로 바뀌는지 — 받기 전·후 세로 캡처 + 값 확인.
## 실행(저장 격리 — APPDATA를 임시 폴더로): godot --path . res://tests/achv_wallet_shots.tscn
##   -- --sizes=1080x2400 --out=E:/.../dir
## → <out>/achv_wallet_before@<크기>.png · achv_wallet_after@<크기>.png, 마지막 줄 PASS/FAIL


func _run_all() -> void:
	GameState.achv = []
	GameState.achv_claimed = ["HEIGHT_25", "GRADE_2", "GRADE_3", "GRADE_4", "GACHA_10"]
	GameState.best_height = 63
	GameState.games_played = 214
	GameState.gacha_drawn = 37
	GameState.gold_earned = 3420
	GameState.lines_total = 356
	GameState.cans = 9  # 두 자리로 넘어가면 알약 폭이 바뀐다
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	inst._dismiss_splash()
	inst._open_achv()
	for i in 40:
		await get_tree().process_frame
	var hud: CanvasLayer = inst._user_hud
	var before := GameState.cans
	get_viewport().get_texture().get_image().save_png("%s/achv_wallet_before@%s.png" % [_out, _tag])
	inst._achv._all.pressed.emit()  # 실제 `모두 받기` 버튼 경로
	var after := GameState.cans
	await get_tree().process_frame
	await get_tree().process_frame
	# 연출 카드가 닫힌 뒤 화면 (HUD는 연출 중에도 이미 바뀌어 있다)
	inst._achv._fx_t = inst._achv._fx_end + 1.0
	for i in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/achv_wallet_after@%s.png" % [_out, _tag])
	# HUD가 그리는 폭은 캔 글자로 정해진다 — 새 값 글자 폭과 같아야 한다.
	var want: float = hud._pill_w(hud._gold_text()) + hud.PILL_GAP + hud._pill_w(preload("res://core/scripts/ui_kit.gd").commas(GameState.cans))
	var ok: bool = after > before and is_equal_approx(hud._wallet.size.x, want)
	print("cans %d -> %d, hud wallet w %.1f (want %.1f)" % [before, after, hud._wallet.size.x, want])
	print("PASS" if ok else "FAIL")
	inst.queue_free()
	await get_tree().process_frame
