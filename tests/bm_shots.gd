extends Node
## 모바일 BM 화면 캡처 (세로·가로). 저장 격리 권장 — APPDATA를 임시 폴더로.
## 실행(창 필요): godot --path . res://tests/bm_shots.tscn
##   -- --loc=en_XA (로케일) · --only=charge (이름에 든 것만) · --sizes=1080x2400 · --safe=90,48
## → .tmp_shots/bm/<화면>@<크기>.png

const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const OUT := "res://.tmp_shots/bm"

var _tag := ""
var _only := ""
var _loc := ""
var _impl: PlatformBase


func _ready() -> void:
	GameState.save_enabled = false
	var sizes: Array = ["1080x1920", "1920x1080"]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--loc="):
			_loc = a.get_slice("=", 1)
			TranslationServer.set_locale(_loc)
		elif a.begins_with("--only="):
			_only = a.get_slice("=", 1)
		elif a.begins_with("--sizes="):
			sizes = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--safe="):
			var v := a.get_slice("=", 1).split(",")
			ScreenFit.debug_safe = Vector2(v[0].to_float(), v[1].to_float())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await get_tree().process_frame
	_impl = load("res://mobile/mobile_platform.gd").new()
	_impl.mock = true
	Platform.impl = _impl
	for s: String in sizes:
		_tag = s + (("_" + _loc) if _loc != "" else "")
		await _fit(Vector2i(s.get_slice("x", 0).to_int(), s.get_slice("x", 1).to_int()))
		await _run()
	print("bm_shots done")
	get_tree().quit()


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	w.content_scale_size = Vector2i(1080, 1920) if sz.y > sz.x else Vector2i(1920, 1080)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
	for i in 3:
		await get_tree().process_frame


func _reset() -> void:
	GameState.gold = 12450
	GameState.cans = 37
	GameState.vip_until = ""
	GameState.ad_counts = {}
	GameState.free_gacha_at = 0
	GameState.iap_first = []
	GameState.starter_bought = false
	GameState.install_day = Time.get_date_string_from_system()
	GameState.nickname = "냥이-0421"
	_impl.mock_ready = true


func _shot(path: String, shot: String, setup: Callable) -> void:
	if _only != "" and not shot.contains(_only):
		return
	var inst: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	setup.call(inst)
	for i in 45:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s@%s.png" % [OUT, shot, _tag])
	inst.queue_free()
	await get_tree().process_frame


func _death(i: Node, reward: Dictionary, lvup := false) -> void:
	i.get_node("Board")._kill_player()
	var d: Control = i.get_node("PopupLayer/DeathPopup")
	i._reveal_user_hud()
	if lvup:
		GameState.xp = 160
		reward.merge({"xp": 60, "xp_from": 100}, true)
	d.open("", false, "+174", "", "+55 XP", reward,
			[["SCORE", "3,480"], ["LEVEL", "2"], ["LINES", "9"]])
	d.skip()
	d.skip()
	if not lvup:
		d._xp_gauge.visible = true


func _run() -> void:
	var up := not _tag.begins_with("1920")
	var t := "res://mobile/ui/title_mobile.tscn" if up else "res://core/scenes/title.tscn"
	var m := "res://mobile/ui/main_mobile.tscn" if up else "res://core/scenes/main.tscn"
	GameState.mode = GameState.MODE_CLASSIC
	_reset()
	var rw := {"gold": 174, "gold_from": 12276, "xp": 0, "xp_from": 30, "base": 87}
	await _shot(m, "result", func(i: Node) -> void: _death(i, rw.duplicate()))
	_reset()
	_impl.mock_ready = false
	await _shot(m, "result_wait", func(i: Node) -> void: _death(i, rw.duplicate()))
	_reset()
	GameState.vip_until = "2099-01-01"
	await _shot(m, "result_vip", func(i: Node) -> void:
			_death(i, {"gold": 261, "gold_from": 12189, "xp": 0, "xp_from": 30, "base": 87,
					"vip2x": true}))
	_reset()
	await _shot(m, "levelup", func(i: Node) -> void: _death(i, rw.duplicate(), true))
	_reset()
	GameState.vip_until = "2099-01-01"
	await _shot(m, "levelup_vip", func(i: Node) -> void:
			var r := rw.duplicate()
			r.merge({"lv2x": true, "vip2x": true})
			_death(i, r, true))
	_reset()
	await _shot(t, "shop", func(i: Node) -> void: i._open_gacha())
	if up:
		await _shot(t, "shop_pick", func(i: Node) -> void:
				i._open_gacha()
				i._set_gacha_tab(1))
		await _shot(t, "shop_can", func(i: Node) -> void:
				i._open_gacha()
				i._set_gacha_tab(2))
	# 무료 뽑기 30분 텀 — 한 번 뽑은 뒤 남은 시간
	GameState.free_gacha_at = Bm.now() - 9 * 60 - 18
	GameState.ad_counts = {"day": Bm.today(), "free_gacha": 1}
	await _shot(t, "shop_wait", func(i: Node) -> void: i._open_gacha())
	GameState.free_gacha_at = 0
	GameState.ad_counts = {}
	await _shot(t, "odds", func(i: Node) -> void:
			i._open_gacha()
			i._odds.open(0))
	await _shot(t, "odds_empty", func(i: Node) -> void:
			i._open_gacha()
			i._odds.open(1))
	GameState.gacha_can_pick = "wizard"
	await _shot(t, "odds_can", func(i: Node) -> void:
			i._open_gacha()
			i._odds.open(2))
	GameState.gacha_can_pick = ""
	await _shot(t, "charge", func(i: Node) -> void:
			i._dismiss_splash()
			i._charge.open())
	await _shot(t, "charge_gold", func(i: Node) -> void:
			i._dismiss_splash()
			i._charge.open(1)
			i._charge._say(tr("BM_GOT_GOLD").format({"n": "800"})))
	_reset()
	GameState.vip_until = "2099-01-01"
	GameState.starter_bought = true
	GameState.iap_first = ["cans_10", "cans_55", "cans_120", "cans_260", "cans_700"]
	GameState.ad_counts = {"day": Bm.today(), "daily_can": 1, "free_gacha": 3}
	await _shot(t, "charge_vip", func(i: Node) -> void:
			i._dismiss_splash()
			i._charge.open())
	await _shot(t, "shop_done", func(i: Node) -> void: i._open_gacha())
	await _shot(t, "hud_vip", func(i: Node) -> void: i._dismiss_splash())
	GameState.ad_counts = {}
	await _shot(t, "vip_daily_toast", func(i: Node) -> void: i._dismiss_splash())
	await _shot(t, "settings", func(i: Node) -> void: i._settings.open())
