extends Control
## 영상 한 편을 이 컨트롤 전체에 "꽉 채워"(비율 유지, 넘치는 쪽은 잘림) 틀어 주는 판.
## 인트로(mobile/ui/intro_video.gd)와 뽑기 연출(gacha_show.gd)이 같이 쓴다.
## 영상 파일 경로는 쓰는 쪽이 넘긴다 — core 는 mobile/ 을 알지 못한다.
##
## 안전장치: 파일이 없거나 못 읽으면 open() 이 false, 재생 위치가 STALL 초 동안 그대로거나
## max_time 을 넘기면 끝난 것으로 친다(웹에서 디코딩이 멈춰도 게임이 갇히지 않게).
## class_name 없음 — preload 로 쓴다.

signal ended

const STALL := 2.0  # 재생 위치가 이만큼 멈춰 있으면 끝낸다 (초)
const FALLBACK_SIZE := Vector2(720.0, 1280.0)

var player: VideoStreamPlayer
var max_time := 0.0  # 0 = 시간 제한 없음
var _t := 0.0
var _last_pos := -1.0
var _still := 0.0
var _over := false
var _fitted := Vector2.ZERO


## 영상을 열고 바로 튼다. 못 열면 false.
func open(path: String) -> bool:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if path == "" or not ResourceLoader.exists(path):
		return false
	var s := load(path) as VideoStream
	if s == null:
		return false
	player = VideoStreamPlayer.new()
	player.stream = s
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player)
	player.finished.connect(_end)
	resized.connect(_fit)
	player.play()
	_fit()
	return true


func pos() -> float:
	return player.stream_position if player != null else 0.0


func length() -> float:
	return player.get_stream_length() if player != null else 0.0


func is_over() -> bool:
	return _over


## 지금 그림에서 멈춘다 (마지막 그림을 남긴 채 페이드할 때).
func hold() -> void:
	if player != null:
		player.paused = true
	_over = true


func _video_size() -> Vector2:
	var tex := player.get_video_texture() if player != null else null
	if tex != null and tex.get_width() > 0:
		return Vector2(tex.get_size())
	return FALLBACK_SIZE


func _fit() -> void:
	if player == null:
		return
	var ts := _video_size()
	_fitted = ts
	var k := maxf(size.x / ts.x, size.y / ts.y)
	player.size = (ts * k).ceil()
	player.position = ((size - player.size) * 0.5).floor()


func _process(delta: float) -> void:
	if player == null or _over:
		return
	if _video_size() != _fitted:
		_fit()
	_t += delta
	var p := player.stream_position
	if p > _last_pos + 0.0005:
		_last_pos = p
		_still = 0.0
	else:
		_still += delta
	if _still > STALL or (max_time > 0.0 and _t > max_time) \
			or (not player.is_playing() and _t > 0.5):
		_end()


func _end() -> void:
	if _over:
		return
	_over = true
	ended.emit()
