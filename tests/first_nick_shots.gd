extends Node
## 첫 닉네임 입력 창 점검 캡처 (모바일 세로) — 새 세이브로 띄워야 창이 뜬다(APPDATA 를 임시 폴더로).
## 실행: godot --path . res://tests/first_nick_shots.tscn -- --mobile --nick-ask
## `-- --skip` 이면 건너뛰기(자동 이름 유지)만 본다 → m_first_nick_skip.png
## 결과: .tmp_shots/m_first_nick.png · m_first_nick_short.png · m_first_nick_done.png, 끝줄 first_nick_shots PASS/FAIL
## docs/systems/first_nick.md

const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots"
const TM := "res://mobile/ui/title_mobile.tscn"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	var ok := true
	var custom_before := GameState.nick_custom
	var inst: Node = (load(TM) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	await _wait(30)
	inst._dismiss_splash()
	await _wait(30)
	var pop: Control = inst._first_nick
	if custom_before:
		print("note: save already has a custom name — popup must not show")
		ok = pop == null or not pop.visible
	else:
		ok = pop != null and pop.visible
		_save("m_first_nick")
		if "--skip" in OS.get_cmdline_user_args():
			# 건너뛰기 — 자동 이름 그대로, 다시 묻지 않는다
			var auto := GameState.nickname
			inst._skip_first_nick()
			await _wait(20)
			ok = ok and not pop.visible and GameState.nickname == auto and GameState.nick_custom
			_save("m_first_nick_skip")
			print("first_nick_shots ", "PASS" if ok else "FAIL")
			get_tree().quit()
			return
		inst._first_nick_edit.text = "a"
		inst._confirm_first_nick()
		await _wait(10)
		ok = ok and pop.visible and inst._first_nick_msg.text != ""
		_save("m_first_nick_short")
		inst._first_nick_edit.text = "원더냥"
		inst._confirm_first_nick()
		await _wait(20)
		ok = ok and not pop.visible and GameState.nickname == "원더냥" and GameState.nick_custom
		_save("m_first_nick_done")
		# 이름을 정한 뒤 다시 타이틀을 열면 묻지 않는다.
		inst.queue_free()
		await _wait(5)
		inst = (load(TM) as PackedScene).instantiate()
		get_tree().root.add_child(inst)
		await _wait(20)
		inst._dismiss_splash()
		await _wait(10)
		ok = ok and (inst._first_nick == null or not inst._first_nick.visible)
	print("first_nick_shots ", "PASS" if ok else "FAIL")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(OUT + "/%s.png" % name)
