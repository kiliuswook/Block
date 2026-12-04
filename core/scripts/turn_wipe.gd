extends Control
## 턴 규칙: 블록 차례 ↔ 냥이 차례가 바뀔 때 화면 전체에 짧게 지나가는 전환 연출
## (2026-12-04 원더 "화면 전체에 전환 연출"). 화면 가장자리가 그 차례 색으로 번쩍이고,
## 비스듬한 띠가 왼쪽에서 들어와 `블록 차례` / `냥이 차례`를 보여 준 뒤 오른쪽으로 빠진다.
## 입력을 막지 않고(MOUSE_FILTER_IGNORE) 게임 상태도 건드리지 않는다 — 그동안에도 조작은 그대로다.
## main.gd가 차례가 바뀌는 순간 play()를 부른다. class_name 없음 — preload로 참조한다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const WIPE_TIME := 0.62  # 전체 길이 (초) — 냥이 차례가 1초 남짓일 수 있어 짧게 둔다
const IN_END := 0.17  # 띠가 다 들어오는 시각
const OUT_START := 0.42  # 띠가 빠지기 시작하는 시각
const BAND_Y := 0.40  # 띠 가운데 높이 (화면 높이 비율)
const BAND_H := 150.0  # 띠 두께 (px, 1080 폭 기준)
const SKEW := 70.0  # 띠 양 끝을 비스듬히 미는 거리
const EDGE_W := 46.0  # 화면 가장자리 번쩍임 두께
const FLASH_TIME := 0.1  # 시작 순간 흰 번쩍임
const CAT_COLOR := Color("ffb81f")  # 냥이 차례 색 (발바닥 금빛)
const BLOCK_FALLBACK := Color("3aa8b5")

var _t := -1.0  # 흐른 시간, < 0 = 쉬는 중
var _block := true  # 블록 차례로 바뀌었나
var _piece := ""  # 블록 차례면 그 블록 모양 (띠 아이콘·색)
var _col := CAT_COLOR


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## block = 블록 차례가 시작됐나 (거짓 = 냥이 차례). piece = 지금 블록 모양 ("" 가능).
func play(block: bool, piece: String = "") -> void:
	_block = block
	_piece = piece if Board.SHAPES.has(piece) else ""
	if block:
		_col = Board.COLORS.get(_piece, BLOCK_FALLBACK)
		_col = _col.lightened(0.15)
	else:
		_col = CAT_COLOR
	_t = 0.0
	set_process(true)
	queue_redraw()


func playing() -> bool:
	return _t >= 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= WIPE_TIME:
		_t = -1.0
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var vp := get_viewport_rect().size
	var k := vp.x / 1080.0  # 1080 폭 기준 크기
	var t := _t
	# 1) 시작 순간 흰 번쩍임 — 차례가 "철컥" 바뀌는 느낌.
	if t < FLASH_TIME:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(1, 1, 1, 0.22 * (1.0 - t / FLASH_TIME)))
	# 2) 화면 가장자리가 차례 색으로 번쩍였다 가라앉는다 (안쪽으로 옅어지는 겹 테).
	var edge_a := 1.0 - ease(clampf(t / WIPE_TIME, 0.0, 1.0), 0.6)
	var ew := EDGE_W * k
	for i in 6:
		var w := ew * (1.0 - i / 6.0)
		var a := edge_a * 0.5 * (1.0 - i / 6.0)
		var c := Color(_col, a)
		draw_rect(Rect2(0, 0, vp.x, w), c)
		draw_rect(Rect2(0, vp.y - w, vp.x, w), c)
		draw_rect(Rect2(0, 0, w, vp.y), c)
		draw_rect(Rect2(vp.x - w, 0, w, vp.y), c)
	# 3) 비스듬한 띠: 왼쪽에서 들어와 잠깐 머물고 오른쪽으로 빠진다.
	var x := 0.0  # 띠의 가로 밀림 (0 = 제자리)
	if t < IN_END:
		x = -vp.x * 1.25 * (1.0 - ease(t / IN_END, 0.35))
	elif t > OUT_START:
		x = vp.x * 1.25 * ease((t - OUT_START) / (WIPE_TIME - OUT_START), 2.6)
	var cy := vp.y * BAND_Y
	var h := BAND_H * k
	var s := SKEW * k
	# 띠 뒤로 흐르는 속도선
	for i in 5:
		var ly := cy + (i - 2) * h * 0.42
		var len := vp.x * (0.35 + 0.12 * float((i * 3) % 4))
		var lx := x + vp.x * 0.5 - len * 0.5 + (i - 2) * 40.0 * k - vp.x * 0.15
		draw_line(Vector2(lx, ly), Vector2(lx + len, ly), Color(1, 1, 1, 0.35), 6.0 * k)
	var band := PackedVector2Array([
		Vector2(x - s, cy - h / 2.0), Vector2(x + vp.x + s * 2.0, cy - h / 2.0),
		Vector2(x + vp.x + s, cy + h / 2.0), Vector2(x - s * 2.0, cy + h / 2.0)])
	var ink := PackedVector2Array([band[0] + Vector2(0, -8 * k), band[1] + Vector2(0, -8 * k),
		band[2] + Vector2(0, 8 * k), band[3] + Vector2(0, 8 * k)])
	draw_colored_polygon(ink, Color(UiKit.INK, 0.9))
	draw_colored_polygon(band, Color(_col, 0.93))
	# 띠 윗면 하이라이트 (빛은 늘 위에서)
	var hi := PackedVector2Array([band[0], band[1],
		band[1].lerp(band[2], 0.18), band[0].lerp(band[3], 0.18)])
	draw_colored_polygon(hi, Color(1, 1, 1, 0.25))
	# 4) 아이콘 + 글자
	var label := tr("TURN_BLOCK") if _block else tr("TURN_CAT")
	var fs := int(78 * k)
	var f := UiKit.font_extra()
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var icon_w := 110.0 * k
	var gap := 26.0 * k
	var total := icon_w + gap + tw
	var left := x + vp.x * 0.5 - total / 2.0
	var icon_c := Vector2(left + icon_w / 2.0, cy)
	if _block:
		_draw_piece_icon(icon_c, 36.0 * k)
	else:
		UiKit.paw(self, icon_c, 40.0 * k, UiKit.WHITE)
	var base := Vector2(left + icon_w + gap, cy + fs * 0.36)
	draw_string_outline(f, base, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(14 * k), UiKit.INK)
	draw_string(f, base, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.WHITE)


## 블록 차례 아이콘: 지금 블록 모양 (없으면 T).
func _draw_piece_icon(at: Vector2, cell: float) -> void:
	var type := _piece if _piece != "" else "T"
	var cells: Array = Board.SHAPES[type][0]
	var minc := Vector2i(9, 9)
	var maxc := Vector2i(-9, -9)
	for c: Vector2i in cells:
		minc = minc.min(c)
		maxc = maxc.max(c)
	var span := Vector2(maxc - minc + Vector2i.ONE)
	var origin := at - span * cell / 2.0 - Vector2(minc) * cell
	for c: Vector2i in cells:
		UiKit.block(self, Rect2(origin + Vector2(c) * cell, Vector2(cell, cell)),
				Color.WHITE, 3.0)
