extends Node
## 캐릭터 변경 화면 캡처 — 가로·세로에서 전체 격자 / 단계 미리보기 / 잠긴 냥이 / 보유 키캡 / 나만의 냥이.
## 실행(저장 격리 권장 — APPDATA를 임시 폴더로): godot --path . res://tests/char_select_shots.tscn
##   -- --out=E:/.../dir   --loc=en_XA
## → <out>/char_<상태>@<크기>.png

const SIZES := ["1920x1080", "1080x1920", "1080x2400", "1640x1920"]

var _out := "res://.tmp_shots/char_select"


func _ready() -> void:
	GameState.save_enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--loc="):
			TranslationServer.set_locale(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	GameState.keycaps = {}
	_fill("cream", 1, 9)
	_fill("cheese", 2, 14)
	_fill("ninja", 4, 0)
	_fill("gray", 1, 20)
	_fill("strawberry", 3, 5)
	_fill("baker", 0, 7)
	GameState.selected_cat = "cheese"
	GameState.feature_cat = "ninja"
	await get_tree().process_frame
	for s: String in SIZES:
		var sz := Vector2i(s.get_slice("x", 0).to_int(), s.get_slice("x", 1).to_int())
		var w := get_window()
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = Vector2i(1080, 1920) if sz.y > sz.x else Vector2i(1920, 1080)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
		for i in 3:
			await get_tree().process_frame
		await _run(s, "res://mobile/ui/title_mobile.tscn" if sz.y > sz.x
				else "res://core/scenes/title.tscn")
	print("char_select_shots done")
	get_tree().quit()


## rings 바퀴를 채우고 다음 바퀴 앞 글자 more개.
func _fill(id: String, rings: int, more: int) -> void:
	var d := {}
	for i in 26:
		var n := rings + (1 if i < more else 0)
		if n > 0:
			d[char(65 + i)] = n
	GameState.keycaps[id] = d


func _run(tag: String, scene: String) -> void:
	var t: Node = (load(scene) as PackedScene).instantiate()
	get_tree().root.add_child(t)
	await _wait()
	t._open_chars(true)
	await _snap("grid", tag)
	(t._char_stage_btns[3] as Button).pressed.emit()
	await _snap("stage4", tag)
	(t._tiles["baker"] as Button).pressed.emit()
	assert(GameState.selected_cat == "cheese", "잠긴 냥이가 선택됨")
	await _snap("locked", tag)
	(t._char_stage_btns[3] as Button).pressed.emit()
	await _snap("locked4", tag)
	(t._tiles["strawberry"] as Button).pressed.emit()
	assert(GameState.selected_cat == "strawberry", "가진 냥이가 선택되지 않음")
	assert(t._char_stage == 3, "새 냥이의 지금 단계부터 보이지 않음")
	(t._char_keys_btn as Button).pressed.emit()
	assert(t._keycap_dex.visible and t._keycap_cat == "strawberry", "보유 키캡 팝업이 안 열림")
	(t._keycap_keys["C"] as Button).pressed.emit()
	assert(t._keycap_letter == "C", "키캡이 안 골라짐")
	await _snap("keycaps", tag)
	(t._keycap_keys["Z"] as Button).pressed.emit()
	await _snap("keycaps_none", tag)
	t._keycap_dex.visible = false
	t._set_char_tab(1)
	await _snap("mine", tag)
	t._set_char_tab(0)
	await _snap("back", tag)
	GameState.selected_cat = "cheese"
	t.queue_free()
	await _wait()


func _wait() -> void:
	for i in 12:
		await get_tree().process_frame


func _snap(name: String, tag: String) -> void:
	await _wait()
	get_viewport().get_texture().get_image().save_png("%s/char_%s@%s.png" % [_out, name, tag])
