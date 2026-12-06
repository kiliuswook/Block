extends Node
## 그림 한 줄(frames/000001.jpg …)을 Godot 무비 라이터로 Ogg Theora 에 굽는다 — tools/make_videos.py 가 부른다.
## ffmpeg 8.1 의 libtheora 인코더가 낸 파일은 키프레임 사이 그림이 깨져서(Godot·ffmpeg 둘 다 못 읽음)
## 엔진에 들어 있는 libtheora(MovieWriterOGV)로 굽는다.
## godot --path . --resolution 720x1280 --write-movie out.ogv --fixed-fps 30 res://tests/ogv_encode.tscn -- --frames=<폴더> --count=<n>

var _dir := ""
var _count := 0
var _i := 0
var _rect: TextureRect


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			_dir = a.get_slice("=", 1)
		elif a.begins_with("--count="):
			_count = int(a.get_slice("=", 1))
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_rect = TextureRect.new()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(_rect)
	_show(1)


func _show(i: int) -> void:
	var img := Image.load_from_file(_dir.path_join("%06d.jpg" % i))
	if img != null:
		_rect.texture = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	_i += 1
	if _i >= _count:
		get_tree().quit()
		return
	_show(_i + 1)
