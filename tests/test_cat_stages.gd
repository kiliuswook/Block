extends Node
## 냥이 단계 조립 회귀 (docs/systems/cat_stages.md): 단계 파츠가 있는 냥이는 1단계 그림 + 파츠를
## 게임이 조립한다. 조립한 그림이 예전 단계 완성 그림(있으면)과 같은지, 캐시가 같은 것을 돌려주는지 본다.
## 실행: godot --headless --path . res://tests/test_cat_stages.tscn → ALL TESTS PASSED

const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const StageLayouts := preload("res://core/scripts/stage_layouts.gd")

var _fail := 0


func _ready() -> void:
	var compared := 0
	for cid: String in StageLayouts.STAGES:
		for gray in [false, true]:
			for t in range(1, 4):
				var tex := CatSprite.tier_texture(cid, t, gray)
				_check(tex != null, "%s t%d gray=%s 조립됨" % [cid, t, gray])
				if tex == null:
					continue
				_check(CatSprite.tier_texture(cid, t, gray) == tex, "%s t%d 캐시" % [cid, t])
				var t0 := CatSprite.tier_texture(cid, 0, gray)
				_check(tex.get_size() == t0.get_size(), "%s t%d 크기 = 1단계" % [cid, t])
				var old_path := "res://shared/assets/cats/%s%s_t%d.png" % ["gray/" if gray else "", cid, t]
				if ResourceLoader.exists(old_path):
					var a := tex.get_image()
					var b := (load(old_path) as Texture2D).get_image()
					b.decompress()
					b.convert(Image.FORMAT_RGBA8)
					var bad := 0
					for y in range(0, a.get_height(), 2):
						for x in range(0, a.get_width(), 2):
							var ca := a.get_pixel(x, y)
							var cb := b.get_pixel(x, y)
							if absf(ca.a - cb.a) > 0.12 or (cb.a > 0.5 and maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))) > 0.12):
								bad += 1
					compared += 1
					if bad >= 250 and OS.get_cmdline_user_args().has("--dump"):
						_dump(a, b, "%s_t%d" % [cid, t])
					_check(bad < 250, "%s t%d gray=%s 예전 그림과 같음 (다른 점 %d / 손실 압축 가장자리 잡음 250 미만)" % [cid, t, gray, bad])
	print("예전 그림과 비교한 장: %d" % compared)
	print("ALL TESTS PASSED" if _fail == 0 else "FAILED: %d" % _fail)
	get_tree().quit(1 if _fail else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fail += 1
		print("  FAIL ", what)


## 조립 | 예전 | 차이(빨강) 나란히 — .tmp_shots/stage_diff_<id>.png (-- --dump 일 때만).
func _dump(a: Image, b: Image, tag: String) -> void:
	var w := a.get_width()
	var d := Image.create_empty(w * 3, a.get_height(), false, Image.FORMAT_RGBA8)
	d.fill(Color.WHITE)
	d.blend_rect(a, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i.ZERO)
	d.blend_rect(b, Rect2i(Vector2i.ZERO, a.get_size()), Vector2i(w, 0))
	for y in a.get_height():
		for x in w:
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var m := maxf(absf(ca.a - cb.a), maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b))))
			d.set_pixel(x + w * 2, y, Color(1, 1 - m * 4, 1 - m * 4))
	d.save_png("E:/WonderWheel/Games/CatTris/dev/.tmp_shots/stage_diff_%s.png" % tag)
