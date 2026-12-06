extends Node
## 조작 버튼 누름 연출 캡처 (모바일 세로 1080×1920).
## 실행: godot --path . res://tests/touch_fx_shots.tscn -- --out=<폴더> [--tag=after]
## → <out>/touch_fx_<tag>.png : 줄마다 시각(누르기 전 · 0.03 · 0.08 · 0.16 · 0.3초 · 떼고 0.1초),
##   행은 회전 · 낙하 · 점프 · ◀ 패드. 덱 부분만 잘라 붙인다.

var _out := "E:/WonderWheel/Games/CatTris/dev/.tmp_shots/touch_fx"
var _tag := "now"
const TIMES := [0.0, 0.03, 0.08, 0.16, 0.3]


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			_tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(_out)
	var w := get_window()
	w.content_scale_size = Vector2i(1080, 1920)
	w.size = Vector2i(1080, 1920)
	GameState.mode = GameState.MODE_ENDLESS
	var inst: Node = (load("res://mobile/ui/main_mobile.tscn") as PackedScene).instantiate()
	add_child(inst)
	var tc: CanvasLayer = inst.get_node("TouchControls")
	tc.visible = true
	for i in 30:
		await get_tree().process_frame
	var b: Node = inst.get_node("Board")
	b.set("playing", false)  # 판은 멈추고 버튼 그림만 본다
	var deck: Control = tc.get_node("Deck")
	var top := int(deck.get_global_rect().position.y) - 40
	var rows: Array = []
	for nm: String in ["RotateButton", "DropButton", "JumpButton", "MovePad"]:
		var n: Control = tc.get_node(nm)
		var row: Array[Image] = []
		for t: float in TIMES + [-0.1]:
			await _settle()
			if t >= 0.0:
				_down(n, true)
				await _wait(t)
			else:  # 0.3초 누른 뒤 떼고 0.1초
				_down(n, true)
				await _wait(0.3)
				_down(n, false)
				await _wait(0.1)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var r := n.get_global_rect().grow(70.0)
			r.position.y -= 20.0
			var ri := Rect2i(r).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			row.append(img.get_region(ri))
			_down(n, false)
		rows.append(row)
	var cw := 0
	var ch := 0
	for row: Array in rows:
		cw = maxi(cw, (row[0] as Image).get_width())
		ch = maxi(ch, (row[0] as Image).get_height())
	var cols: int = (rows[0] as Array).size()
	var sheet := Image.create(cw * cols, ch * rows.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.2, 0.2, 0.2))
	for y in rows.size():
		for x in cols:
			var im: Image = rows[y][x]
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x * cw, y * ch))
	sheet.save_png("%s/touch_fx_%s.png" % [_out, _tag])
	print("touch fx shots -> ", _out, " top=", top)
	get_tree().quit()


func _down(n: Control, on: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 7
	ev.pressed = on
	var r := n.get_global_rect()
	ev.position = r.get_center() - Vector2(r.size.x * 0.25, 0.0) if n.has_method("_dir_at") \
			else r.get_center()
	n._input(ev)


func _settle() -> void:
	for i in 40:
		await get_tree().process_frame


func _wait(sec: float) -> void:
	if sec <= 0.0:
		await get_tree().process_frame
		return
	await get_tree().create_timer(sec).timeout
