extends Node
## 모바일 상점·캡슐 뽑기 캡처 (세로). 저장 격리 권장 — APPDATA를 임시 폴더로.
## 실행(창 필요): godot --path . res://tests/shop_shots.tscn   -- --loc=en_XA
## → .tmp_shots/shop/<화면>@<크기>.png

const OUT := "res://.tmp_shots/shop"

var _impl: PlatformBase
var _suffix := ""


func _ready() -> void:
	GameState.save_enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--loc="):
			_suffix = "_" + a.get_slice("=", 1)
			TranslationServer.set_locale(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await get_tree().process_frame
	_impl = load("res://mobile/mobile_platform.gd").new()
	Platform.impl = _impl
	for s: String in ["1080x1920", "1080x2400", "1640x1920"]:
		var w := get_window()
		var sz := Vector2i(s.get_slice("x", 0).to_int(), s.get_slice("x", 1).to_int())
		w.borderless = true
		w.position = Vector2i.ZERO
		w.content_scale_size = Vector2i(1080, 1920)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
		for i in 3:
			await get_tree().process_frame
		await _run(s + _suffix)
	print("shop_shots done")
	get_tree().quit()


func _run(tag: String) -> void:
	GameState.gold = 12450
	GameState.cans = 37
	GameState.vip_until = ""
	GameState.ad_counts = {}
	GameState.iap_first = []
	GameState.starter_bought = false
	GameState.install_day = Time.get_date_string_from_system()
	_impl.mock = true
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate()
	get_tree().root.add_child(t)
	t._dismiss_splash()
	await _snap("menu", tag)
	t._open_gacha()
	await _snap("gacha", tag)
	t._user_hud.plus_pressed.emit("cans")
	await _snap("shop", tag)
	t._shop._say(tr("BM_GOT_CANS").format({"n": 1}))
	await _snap("shop_toast", tag)
	t._shop.close()
	t._user_hud.plus_pressed.emit("gold")
	await _snap("shop_gold", tag)
	t._shop.close()
	_impl.mock = false
	t._user_hud.plus_pressed.emit("cans")
	await _snap("shop_plain", tag)
	t.queue_free()
	await get_tree().process_frame


func _snap(shot: String, tag: String) -> void:
	for i in 25:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s@%s.png" % [OUT, shot, tag])
