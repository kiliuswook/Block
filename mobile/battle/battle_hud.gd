extends Control
## 대전 판 위의 계기판 — 위 바(⏸ 자리 · NEXT 자리 · 남은 시간 · 지운 줄 · 생존 n/4),
## 내 우물 왼쪽의 받을 방해 줄 막대(빨강, 1줄 = 한 칸), 판을 여는 3·2·1, 방해 줄이 날아가는 화살.
## 자리는 battle_main.gd 의 _layout_battle() 이 정해 준다. class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")

var match_node: Node  # battle_match.gd
var board: Node2D
var bar := Rect2()  # 위 바
var next_rect := Rect2()  # NEXT 판 자리 (NextPreview 노드가 그 위에 선다)
var meter := Rect2()  # 받을 방해 줄 막대 자리 (아래 끝 = 우물 보이는 아래 끝)
var row_px := 64.0  # 화면에서 한 줄 높이
var focus := Vector2(-1.0, -1.0)  # 3·2·1 · 연결 중 글의 가운데 (음수 = 화면 가운데, 가로 PC 는 내 우물 가운데)
var countdown := 0.0  # > 0 이면 큰 숫자
var waiting := ""  # 비어 있지 않으면 3·2·1 자리에 띄우는 글 (네트워크 대전: 상대와 연결하는 중)
var shots: Array = []  # [from 화면 좌표, to 화면 좌표, 나이, 줄 수]
var _blink := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_blink += delta
	for s: Array in shots:
		s[2] = float(s[2]) + delta
	shots = shots.filter(func(s: Array) -> bool: return float(s[2]) < 0.55)
	queue_redraw()


func shoot(from: Vector2, to: Vector2, n: int) -> void:
	shots.append([from, to, 0.0, n])


func _draw() -> void:
	if match_node == null:
		return
	_draw_bar()
	_draw_meter()
	for s: Array in shots:
		var t := clampf(float(s[2]) / 0.45, 0.0, 1.0)
		var p: Vector2 = (s[0] as Vector2).lerp(s[1], t * t)
		var a := 1.0 - clampf((float(s[2]) - 0.45) / 0.1, 0.0, 1.0)
		draw_circle(p, 22.0, Color(UiKit.INK, a))
		draw_circle(p, 18.0, Color(UiKit.RED, a))
		UiKit.text(self, str(s[3]), p + Vector2(0.0, 8.0), 22, Color(1, 1, 1, a), true, 1)
	if waiting != "":
		var wc := _focus() - Vector2(0.0, 120.0)
		var dots := ".".repeat(int(_blink * 2.0) % 4)
		UiKit.center_text_outlined(self, waiting.trim_suffix("...") + dots, wc.y, size.x - 80.0, 64,
				UiKit.WHITE, wc.x - (size.x - 80.0) / 2.0, 10, UiKit.font_black())
	elif countdown > 0.0:
		var n := int(ceil(countdown))
		var f: float = countdown - floorf(countdown)
		var k: float = 1.0 + 0.4 * f
		var c := _focus() - Vector2(0.0, 120.0)
		draw_set_transform(c, 0.0, Vector2(k, k))
		UiKit.center_text_outlined(self, str(n), 60.0, 400.0, 220, UiKit.WHITE, -200.0, 18,
				UiKit.font_black())
		draw_set_transform(Vector2.ZERO)


func _focus() -> Vector2:
	return focus if focus.x >= 0.0 else size / 2.0


func _draw_bar() -> void:
	UiKit.round_rect(self, Rect2(bar.position + Vector2(0.0, 8.0), bar.size), UiKit.BLUE_DEEP, 30)
	UiKit.round_rect_outline(self, bar, UiKit.WHITE, 30, 4)
	var m: Node = match_node
	var x0 := next_rect.end.x + 20.0
	var w := bar.end.x - x0 - 16.0
	var cw := w / 3.0
	var cy := bar.position.y
	# 남은 시간
	var left: float = m.time_left()
	var tc := UiKit.RED if left <= 30.0 and fmod(_blink, 1.0) < 0.5 else UiKit.TEXT
	UiKit.text(self, tr("BATTLE_HUD_TIME"), Vector2(x0 + cw * 0.5, cy + 36.0), 22, UiKit.LABEL, true, 1, cw - 8.0)
	UiKit.text(self, Rules.clock(left), Vector2(x0 + cw * 0.5, cy + 90.0), 50, tc, true, 1, cw - 8.0)
	# 지운 줄 (스테이지 우물 — 4분이 지나면 이 수로 순위를 매긴다)
	var fl: int = board.total_lines if board != null else 0
	UiKit.text(self, tr("BATTLE_HUD_LINES"), Vector2(x0 + cw * 1.5, cy + 36.0), 22, UiKit.LABEL, true, 1, cw - 8.0)
	UiKit.text(self, tr("BATTLE_LINES_N").format({"n": fl}), Vector2(x0 + cw * 1.5, cy + 90.0), 46,
			UiKit.ORANGE_DEEP, true, 1, cw - 8.0)
	# 생존
	UiKit.text(self, tr("BATTLE_HUD_ALIVE"), Vector2(x0 + cw * 2.5, cy + 36.0), 22, UiKit.LABEL, true, 1, cw - 8.0)
	UiKit.text(self, "%d/%d" % [m.alive_count(), m.feeds.size()], Vector2(x0 + cw * 2.5, cy + 90.0),
			46, UiKit.TEXT, true, 1, cw - 8.0)
	for k in 2:
		var dx := x0 + cw * (k + 1)
		draw_rect(Rect2(dx - 1.5, cy + 22.0, 3.0, bar.size.y - 44.0), UiKit.PANEL_LINE)


## 받을 방해 줄 — 우물 왼쪽 세로 막대. 아래에서부터 1줄 = 한 칸, 블록 차례 직전엔 깜빡인다.
func _draw_meter() -> void:
	var m: Node = match_node
	UiKit.round_rect(self, meter, Color(0.07, 0.1, 0.17, 0.55), 10)
	var n: int = m.pending_rows(0)
	if n <= 0:
		return
	var h := minf(n * row_px, meter.size.y)
	var r := Rect2(meter.position.x, meter.end.y - h, meter.size.x, h)
	var hot: bool = board != null and board.cat_turn() and board.piece_state != 0
	var col := UiKit.RED
	if hot and fmod(_blink, 0.3) < 0.15:
		col = Color("ffb0a0")
	UiKit.round_rect(self, r, col, 8)
	for i in range(1, mini(n, int(meter.size.y / row_px))):
		draw_rect(Rect2(r.position.x + 3.0, meter.end.y - i * row_px - 1.0, r.size.x - 6.0, 2.0),
				Color(1, 1, 1, 0.45))
	UiKit.round_rect_outline(self, Rect2(r.position.x - 6.0, r.position.y - 44.0, r.size.x + 12.0, 38.0),
			UiKit.WHITE, 12, 3, UiKit.RED)
	UiKit.text(self, str(n), Vector2(r.get_center().x, r.position.y - 14.0), 26, UiKit.RED, true, 1)
