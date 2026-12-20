extends Node
## 블록 착지 이펙트 점검 (docs/systems/fx_sprites.md 4절) — 실제 싱글 판(coop_main.tscn)에서 블록이 닿는 순간부터
## 몇 프레임 간격으로 찍어, 닿은 자리 둘레를 잘라 가로로 이어 붙인다.
## 실행: godot --path . res://tests/land_fx_shots.tscn [-- --tag=after] → .tmp_shots/land_fx/land_<tag>.png

const SoloRules := preload("res://mobile/coop/solo_rules.gd")
const SCENE := "res://mobile/coop/coop_main.tscn"
const OUT := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/land_fx"
const STEPS := [0, 2, 4, 7, 10, 14, 19, 25]  # 닿은 뒤 몇 프레임째 (60fps)

var _tag := "after"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			_tag = a.substr(6)
	DirAccess.make_dir_recursive_absolute(OUT)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(540, 960)
	await get_tree().process_frame
	Sfx.live_mute = true
	seed(7)
	Engine.set_meta("coop_setup", SoloRules.setup())
	var inst: Node = (load(SCENE) as PackedScene).instantiate()
	add_child(inst)
	await get_tree().process_frame
	var b: EscapeBoard = inst.board if "board" in inst else inst.get_node("Board")
	var strips: Array[Image] = []
	var shots := 0
	var guard := 0
	while shots < 3 and guard < 60 * 40:
		guard += 1
		var before := b.lands.size()
		await get_tree().physics_frame
		if b.lands.size() > before:
			var mid: Vector2 = b.lands[b.lands.size() - 1][0]
			var imgs: Array[Image] = []
			var f := 0
			for s: int in STEPS:
				while f < s:
					await get_tree().process_frame
					f += 1
				await RenderingServer.frame_post_draw
				imgs.append(get_viewport().get_texture().get_image())
			var scr: Vector2 = b.get_global_transform_with_canvas() * mid
			strips.append(_strip(imgs, scr))
			shots += 1
	var out := Image.create(strips[0].get_width(), strips[0].get_height() * strips.size(), false, Image.FORMAT_RGBA8)
	for i in strips.size():
		out.blit_rect(strips[i], Rect2i(Vector2i.ZERO, strips[i].get_size()), Vector2i(0, i * strips[i].get_height()))
	out.save_png("%s/land_%s.png" % [OUT, _tag])
	print("LAND FX SHOTS DONE ", _tag, " ", strips.size())
	get_tree().quit()


func _strip(imgs: Array[Image], scr: Vector2) -> Image:
	var vs := imgs[0].get_size()
	var k := float(vs.x) / 1080.0
	var cw := int(460 * k)
	var ch := int(300 * k)
	var x0 := clampi(int(scr.x * k) - cw / 2, 0, vs.x - cw)
	var y0 := clampi(int(scr.y * k) - ch / 2, 0, vs.y - ch)
	var out := Image.create(cw * imgs.size(), ch, false, Image.FORMAT_RGBA8)
	for i in imgs.size():
		var im := imgs[i]
		im.convert(Image.FORMAT_RGBA8)
		out.blit_rect(im, Rect2i(x0, y0, cw, ch), Vector2i(i * cw, 0))
	return out
