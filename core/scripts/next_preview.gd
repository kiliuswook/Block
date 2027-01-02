extends Control
## NEXT 판 (피그마 "게임 플레이"): 흰 계기판 카드 위의 남색 둥근 판 안에 다음 블록.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const MINI := 40.0
const POP_TIME := 0.28  # 새 블록이 들어왔을 때 튀는 시간

## 판 가장자리 ↔ 블록 여백(양쪽 합). 좁은 판(세로 협동의 우물 옆 띠)은 줄여서 블록을 키운다.
var pad := 30.0

var next_type := ""
## 다음 블록이 나올 회전판을 알려 주는 판 (main.gd 가 물린다 — no_spin 판은 무작위 방향이다)
var board: Node = null
const DEFAULT_STYLE := 1
var preview_style := DEFAULT_STYLE
# Study 173 B. Keep the one-shot warning independent of the piece bounce.
const DANGER_TIME := 0.65
var _danger := false
var _danger_elapsed := DANGER_TIME
var _rot := 0
var _pop := 0.0  # 1 → 0 으로 잦아드는 팝


func _ready() -> void:
	set_process(false)
	# 회전판은 신호에 실리지 않아 판에서 읽는다 (리플레이는 replay_driver 가 매 줄 넣는다)
	var t := Timer.new()
	t.wait_time = 0.05
	t.autostart = true
	t.timeout.connect(func() -> void:
		_sync_danger() # Also catch a cleared queue on revive.
		var r := _board_rot()
		if r != _rot:
			_rot = r
			queue_redraw())
	add_child(t)
	EventBus.next_piece_changed.connect(func(t: String) -> void:
		var changed := next_type != t
		next_type = t
		_sync_danger(changed)
		preview_pop())


func _sync_danger(changed := false) -> void:
	var danger := next_type != "" and is_instance_valid(board) and board.has_method("paint_spike_face") and bool(board.get("next_spike"))
	if danger == _danger and not (danger and changed):
		return
	_danger = danger
	_danger_elapsed = 0.0 if danger else DANGER_TIME
	if danger:
		set_process(true)
	queue_redraw()


func _danger_background() -> void:
	# The label and piece retain their opacity throughout the single pulse.
	var pulse := sin(PI * _danger_elapsed / DANGER_TIME)
	var glow := Color("ff8d52")
	var top := Color("bd3652").lerp(glow, 0.23 * pulse * pulse)
	var bottom := Color("842241").lerp(glow, 0.23 * pulse * pulse)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var radius := minf(16.0, minf(size.x, size.y) * 0.5)
	for i in 4:
		var center := Vector2(size.x-radius if i<2 else radius, radius if i==0 or i==3 else size.y-radius)
		for j in 7:
			var pt := center + Vector2.from_angle((i-1+j/6.0)*PI*0.5)*radius
			points.append(pt)
			colors.append(top.lerp(bottom, pt.y / maxf(size.y, 1.0)))
	draw_polygon(points, colors)
	points.append(points[0])
	draw_polyline(points, Color("ffb7a554"), 1.8, true)


func preview_pop() -> void:
	_pop = 1.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_pop = maxf(_pop - delta / POP_TIME, 0.0)
	_danger_elapsed = minf(DANGER_TIME, _danger_elapsed + delta)
	if _pop <= 0.0 and _danger_elapsed >= DANGER_TIME:
		set_process(false)
	queue_redraw()


var caption_h := 0.0
var block_tiles: Dictionary = {}

func _draw() -> void:
	if _danger and size.x > 0 and size.y > 0:
		_danger_background()
	else:
		UiKit.round_rect(self, Rect2(Vector2.ZERO, size), UiKit.well_color(), 16)
	if caption_h > 0.0:
		UiKit.text(self, "NEXT", Vector2(size.x * 0.5, caption_h * 0.86), int(caption_h * 0.72), Color("fff8f0") if _danger else Color("cbe3ff"), true, 1, size.x)
	if next_type == "":
		return
	_rot = _board_rot()
	var cells: Array = Board.SHAPES[next_type][_rot]
	var minc := Vector2i(9, 9)
	var maxc := Vector2i(-9, -9)
	for c in cells:
		minc = minc.min(c)
		maxc = maxc.max(c)
	var span := Vector2(maxc - minc + Vector2i.ONE)
	var mini := minf(MINI, minf((size.x - pad) / span.x, (size.y - pad - caption_h) / span.y))
	var origin := size / 2.0 + Vector2(0, caption_h * 0.5) - span * mini / 2.0 - Vector2(minc) * mini
	var icy: bool = is_instance_valid(board) and board is EscapeBoard and board.treats != null and board.treats.upcoming.size() == cells.size()
	var tile: Texture2D = block_tiles.get(next_type)
	var grow := 1.0 + 0.18 * ease(_pop, 0.4)
	var center := size / 2.0
	var scale_xy := Vector2(grow, grow)
	if preview_style > 0 and _pop > 0.0:
		var f := 1.0 - _pop
		var spring := sin(PI * f)
		var offset := Vector2.ZERO
		scale_xy = Vector2.ONE
		match preview_style:
			1:
				scale_xy *= 1.0 - 0.16 * _pop * _pop
				offset.y = -mini * 0.24 * _pop * _pop + mini * 0.075 * spring
			2:
				var k := 0.13 * sin(TAU * f) * _pop
				scale_xy = Vector2(1.0 + k * 0.58, 1.0 - k)
			3:
				var border := StyleBoxFlat.new()
				border.draw_center = false
				border.set_corner_radius_all(16)
				border.set_border_width_all(maxi(2,roundi(size.y * 0.046)))
				border.border_color = Color(0.49, 0.88, 1.0, spring)
				draw_style_box(border, Rect2(Vector2.ZERO, size))
		center += offset + Vector2(0, caption_h * 0.5 * (1.0 - scale_xy.y))
	draw_set_transform(center, 0.0, scale_xy)
	# 가시 블록(docs/systems/hazards.md ①)이면 판과 같은 가시 그림으로 — 다음 블록이 가시인 줄 미리 안다
	var spike := board != null and is_instance_valid(board) and bool(board.get("next_spike"))
	var spike_tex: Texture2D = UiKit.tex("art_spike.png") if spike else null
	for c in cells:
		var p: Vector2 = origin + Vector2(c) * mini - size / 2.0
		if spike and board.has_method("paint_spike_face"):
			board.call("paint_spike_face", self, Rect2(p,Vector2.ONE * mini), 1.0, true)
		elif spike_tex != null:
			var s := Vector2.ONE * mini / 0.72  # hazards.SPIKE_ART — 몸통이 칸에 딱 맞게
			draw_texture_rect(spike_tex, Rect2(p + Vector2.ONE * mini * 0.5 - s * 0.5, s), false)
		elif tile != null:
			draw_texture_rect(tile, Rect2(p, Vector2.ONE * mini), false)
		else:
			UiKit.block(self, Rect2(p + Vector2(2.0, 2.0), Vector2.ONE * (mini - 4.0)),
					Board.COLORS[next_type], 3.0)
		if icy:
			board.treats.coat(self,Rect2(p,Vector2.ONE*mini),board.treats.upcoming[cells.find(c)])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if icy and caption_h > 0.0:
		var radius := size.y * 0.115
		var at := Vector2(size.x * 0.155, size.y * 0.225)
		draw_circle(at, radius * 1.33, Color("0d567b"))
		for j in 6:
			var arm := Vector2.from_angle(j * PI / 3) * radius
			draw_line(at, at + arm, Color.WHITE, 2.8, true)
			for side in [-1, 1]:
				draw_line(at + arm * 0.52, at + arm * 0.76 + arm.orthogonal() * 0.22 * side, Color.WHITE, 2, true)
	if _pop > 0.0 and preview_style == 0:
		UiKit.round_rect(self, Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 0.95, 0.25 * _pop), 16)


func _board_rot() -> int:
	if board == null or not is_instance_valid(board):
		return 0
	return clampi(int(board.get("next_rot")), 0, 3) if board.get("no_spin") else 0
