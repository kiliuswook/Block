extends "res://tests/mobile_shots.gd"
## 업적 트로피·프로필 팝업 세로 캡처 (docs/systems/profile.md).
## 실행(저장 격리 — APPDATA를 임시 폴더로): godot --path . res://tests/profile_shots.tscn
##   -- --sizes=1080x2400 --out=E:/.../dir
## → <out>/trophy_shelf · trophy_info · trophy_locked · profile_mine · profile_pick · profile_user @<크기>.png


func _run_all() -> void:
	# 트로피 셋을 가진 상태 (PLAY·HEIGHT·CATS 단계 업적 해금)
	GameState.achv = ["PLAY_2000", "HEIGHT_200", "CATS_20"]
	GameState.trophy_shown = ["TR_HEIGHT", "TR_PLAY", ""]
	var inst: Node = (load(T) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	inst._dismiss_splash()
	inst._open_achv()
	await _wait(40)
	_save("trophy_shelf")
	inst._achv._open_trophy("TR_HEIGHT")
	await _wait(10)
	_save("trophy_info")
	inst._achv._open_trophy("TR_MASTER")
	await _wait(10)
	_save("trophy_locked")
	inst._achv.close()
	inst.open_profile()
	await _wait(20)
	_save("profile_mine")
	inst._profile._pick_slot = 2
	inst._profile._rebuild()
	await _wait(10)
	_save("profile_pick")
	inst._profile.visible = false
	inst._open_ranks()
	await _wait(20)
	var other := {}
	for e: Dictionary in Ranks.entries("endless", true):
		if str(e.get("id", "")) != Ranks.my_id():
			other = e
			break
	if other.is_empty():
		other = {"id": "bot-1", "name": "냥냥펀치", "cat": "char02"}
	inst._profile.open_user(other)
	await _wait(20)
	_save("profile_user")
	var ok: bool = Achv.trophy_owned().size() == 3 and str(Achv.shown()) == str(["TR_HEIGHT", "TR_PLAY", ""])
	print("owned %s shown %s" % [Achv.trophy_owned(), Achv.shown()])
	print("PASS" if ok else "FAIL")
	inst.queue_free()
	await get_tree().process_frame


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s@%s.png" % [_out, name, _tag])
