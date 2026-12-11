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
var _rot := 0
var _pop := 0.0  # 1 → 0 으로 잦아드는 팝


func _ready() -> void:
	set_process(false)
	# 회전판은 신호에 실리지 않아 판에서 읽는다 (리플레이는 replay_driver 가 매 줄 넣는다)
	var t := Timer.new()
	t.wait_time = 0.05
	t.autostart = true
	t.timeout.connect(func() -> void:
		var r := _board_rot()
		if r != _rot:
			_rot = r
			queue_redraw())
	add_child(t)
	EventBus.next_piece_changed.connect(func(t: String) -> void:
		next_type = t
		_pop = 1.0
		set_process(true)
		queue_redraw())


func _process(delta: float) -> void:
	_pop = maxf(_pop - delta / POP_TIME, 0.0)
	if _pop <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	UiKit.round_rect(self, Rect2(Vector2.ZERO, size), UiKit.well_color(), 16)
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
	var mini := minf(MINI, minf((size.x - pad) / span.x, (size.y - pad) / span.y))
	var origin := size / 2.0 - span * mini / 2.0 - Vector2(minc) * mini
	var color: Color = Board.COLORS[next_type]
	var grow := 1.0 + 0.18 * ease(_pop, 0.4)
	draw_set_transform(size / 2.0, 0.0, Vector2(grow, grow))
	# 가시 블록(docs/systems/hazards.md ①)이면 판과 같은 가시 그림으로 — 다음 블록이 가시인 줄 미리 안다
	var spike := board != null and is_instance_valid(board) and bool(board.get("next_spike"))
	var spike_tex: Texture2D = UiKit.tex("art_spike.png") if spike else null
	for c in cells:
		var p: Vector2 = origin + Vector2(c) * mini - size / 2.0
		if spike_tex != null:
			var s := Vector2.ONE * mini / 0.72  # hazards.SPIKE_ART — 몸통이 칸에 딱 맞게
			draw_texture_rect(spike_tex, Rect2(p + Vector2.ONE * mini * 0.5 - s * 0.5, s), false)
		else:
			UiKit.block(self, Rect2(p + Vector2(2.0, 2.0), Vector2.ONE * (mini - 4.0)),
					color, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _pop > 0.0:
		UiKit.round_rect(self, Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 0.95, 0.25 * _pop), 16)


func _board_rot() -> int:
	if board == null or not is_instance_valid(board):
		return 0
	return clampi(int(board.get("next_rot")), 0, 3) if board.get("no_spin") else 0
