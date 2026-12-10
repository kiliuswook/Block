extends Control
## 상대 판 하나를 작게 그린다 — 상대 판 스트림(board_feed.gd)만 읽는다(AI·네트워크 상대 구분 없음).
## 위: 냥이 얼굴 · 닉네임(AI 표시) · 층수. 아래: 냥이를 따라 오르내리는 무한의 계단 우물(폭에 맞춘 칸) + 용암.
## 공격을 보내면 테두리가 빨갛게 번쩍이고, 탈락하면 회색 + 순위 도장. 관전 화면도 같은 그림을 크게 쓴다.
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")

signal pressed()

const COLS := 10
const FLOOR := 20  # 출발 바닥 줄 (escape_board PIT_ROWS) — 이 줄이 암반
const HEAD_H := 64.0
const PAD := 10.0

var feed: Feed
var big := false  # 관전 화면
var picked := false  # 관전 중인 판 (작은 판에 노란 테)
var _cam := 0.0  # 화면 맨 윗줄 (냥이를 따라간다)
var _skin: Dictionary = {}
var _skin_of := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) \
			or (e is InputEventScreenTouch and e.pressed):
		pressed.emit()
		accept_event()


func _process(_delta: float) -> void:
	if feed == null:
		return
	var rows := _rows_shown()
	var want := feed.cat_pos.y - rows * 0.62
	want = minf(want, float(FLOOR) + 3.6 - rows)  # 출발 바닥 밑 용암까지만 내려간다
	_cam = lerpf(_cam, want, 0.15) if _cam != 0.0 else want
	queue_redraw()


func head_h() -> float:
	return HEAD_H * (1.4 if big else 1.0)


## 우물 자리 — 폭에 칸을 맞추고, 관전 화면처럼 넓으면 세로가 다 들어가는 쪽으로 (가로는 가운데).
func well_rect() -> Rect2:
	var hh := head_h()
	var area := Rect2(PAD, hh, size.x - PAD * 2.0, size.y - hh - PAD)
	var cell := maxf(minf(area.size.x / COLS, area.size.y / 12.0), 1.0)
	var w := cell * COLS
	return Rect2(area.position.x + (area.size.x - w) / 2.0, area.position.y, w, area.size.y)


func _cell() -> float:
	return well_rect().size.x / COLS


func _rows_shown() -> float:
	return well_rect().size.y / maxf(_cell(), 1.0)


func _draw() -> void:
	if feed == null:
		return
	var r := Rect2(Vector2.ZERO, size)
	var border := UiKit.INK
	var bw := 4
	if feed.flash > 0.0:
		border = UiKit.RED.lerp(UiKit.INK, 1.0 - feed.flash)
		bw = 4 + int(4.0 * feed.flash)
	elif picked:
		border = UiKit.YELLOW
		bw = 6
	UiKit.round_rect_outline(self, r, UiKit.WHITE, 18, bw, border)
	_draw_head()
	var w := well_rect()
	UiKit.round_rect(self, w, UiKit.well_color(), 10)
	var cell := _cell()
	var top := _cam
	var shown := _rows_shown()
	var y0 := int(floor(top)) - 1
	var y1 := int(ceil(top + shown))
	# 격자
	for c: Vector2i in feed.grid:
		if c.y < y0 or c.y > y1:
			continue
		_block(w, cell, Vector2(c.x, c.y - top), Feed.type_color(int(feed.grid[c])))
	# 출발 바닥 (암반)
	if FLOOR <= y1:
		var by := w.position.y + (FLOOR - top) * cell
		if by < w.end.y:
			draw_rect(Rect2(w.position.x, by, w.size.x, minf(cell, w.end.y - by)), Color("3d4a63"))
	# 용암 — 윗면부터 우물 아래 끝까지
	var ly := w.position.y + (feed.lava - top) * cell
	if ly < w.end.y:
		var lr := Rect2(w.position.x, maxf(ly, w.position.y), w.size.x, w.end.y - maxf(ly, w.position.y))
		draw_rect(lr, Color("ff6a2b"))
		draw_rect(Rect2(lr.position, Vector2(lr.size.x, minf(cell * 0.3, lr.size.y))), Color("ffc24a"))
	# 위험: 용암이 냥이 발밑 4줄 안이면 우물 아래쪽이 붉게 깜빡인다
	if feed.alive and feed.lava_gap() < 4.0:
		var a := 0.18 + 0.14 * absf(sin(Time.get_ticks_msec() * 0.006))
		draw_rect(Rect2(w.position.x, w.end.y - w.size.y * 0.3, w.size.x, w.size.y * 0.3), Color(1.0, 0.25, 0.2, a))
	# 떠 있는 블록 (블록 차례에는 깜빡인다)
	if feed.alive and feed.piece >= 0:
		var t: String = Board.PIECES[clampi(feed.piece, 0, 6)]
		var col: Color = Board.COLORS[t]
		col.a = 0.55 + (0.35 * absf(sin(Time.get_ticks_msec() * 0.008)) if feed.phase == 1 else 0.35)
		for c: Vector2i in Board.SHAPES[t][clampi(feed.piece_rot, 0, 3)]:
			var p := Vector2(feed.piece_at) + Vector2(c)
			if p.y >= top - 1.0 and p.y <= top + shown:
				_block(w, cell, Vector2(p.x, p.y - top), col)
	# 냥이
	var cp := w.position + Vector2(feed.cat_pos.x, feed.cat_pos.y - top) * cell
	if cp.y > w.position.y and cp.y < w.end.y + cell:
		Player.paint_cat(self, cp - Vector2(0.0, cell * 0.39), cell * 0.82, 0.0, feed.alive and not feed.down, false,
				_cat_skin())
	# 받은 방해 막대 (경고 중이면 우물 위쪽이 붉게 깜빡이고 막대가 맨 위에 붙어 있다)
	if feed.alive and feed.bar.size() >= 3:
		var by := float(feed.bar[0])
		var st := int(feed.bar[1])
		var holes := int(feed.bar[2])
		var bcol := Color("8a8f9c")
		if st == 0:
			var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.019)
			draw_rect(w, Color(1.0, 0.25, 0.2, 0.10 + 0.10 * blink))
			bcol = bcol.lerp(Color("ff5a4e"), blink * 0.6)
			by = maxf(by, top)
		for x in 10:
			if holes & (1 << x) == 0 and by >= top - 1.0 and by <= top + shown:
				_block(w, cell, Vector2(x, by - top), bcol)
	# 방해 막대를 받은 순간: 위쪽이 붉게 번쩍
	if feed.hit > 0.0:
		var hb := Rect2(w.position.x, w.position.y, w.size.x, w.size.y * 0.35)
		draw_rect(hb, Color(1.0, 0.25, 0.2, 0.35 * feed.hit))
	if not feed.alive:
		UiKit.round_rect(self, r.grow(-2.0), Color(0.35, 0.35, 0.38, 0.62), 16)
		_draw_stamp()


func _block(w: Rect2, cell: float, at: Vector2, col: Color) -> void:
	var p := w.position + at * cell
	var full := Rect2(p, Vector2(cell, cell))
	if w.encloses(full.grow(-0.01)):
		EscapeBoard.paint_block(self, p, cell, col)  # 내 우물과 같은 블록 모양 (2026-12-05)
		return
	# 우물 위·아래 끝에 걸린 칸만 잘린 납작한 칸으로 그린다.
	var br := full.intersection(w)
	if br.size.x <= 0.0 or br.size.y <= 0.0:
		return
	draw_rect(br.grow(-0.5), col)
	var hl := Rect2(br.position, Vector2(br.size.x, minf(br.size.y, cell * 0.2)))
	draw_rect(hl.grow(-0.5), Color(1, 1, 1, 0.28 * col.a))
	draw_rect(br.grow(-0.5), Color(0, 0, 0, 0.35 * col.a), false, maxf(1.0, cell * 0.08))


func _draw_head() -> void:
	var hh := head_h()
	var s := hh / HEAD_H
	var c := Vector2(PAD + 26.0 * s, hh * 0.5 + 2.0)
	draw_circle(c, 25.0 * s, UiKit.INK)
	draw_circle(c, 22.0 * s, Color("959595"))
	Player.paint_cat(self, c + Vector2(0.0, 3.0 * s), 22.0 * s, 0.0, true, false, _cat_skin())
	var x := c.x + 32.0 * s
	var name_w := size.x - x - PAD - 4.0
	var tag_w := 0.0
	if feed.is_ai:
		tag_w = UiKit.pill(self, "AI", Vector2(size.x - PAD - 46.0 * s, 8.0 * s), 24.0 * s,
				int(16 * s), UiKit.WHITE, UiKit.PURPLE, true, 8.0 * s)
	UiKit.text(self, feed.nick, Vector2(x, 28.0 * s), int(20 * s), UiKit.TEXT, true, 0,
			name_w - tag_w - 6.0)
	UiKit.text(self, tr("HUD_FLOOR").format({"n": feed.floors}), Vector2(x, 54.0 * s), int(22 * s),
			UiKit.ORANGE_DEEP, true, 0, name_w)


func _draw_stamp() -> void:
	var s := tr("BATTLE_RANK").format({"n": feed.rank})
	var c := well_rect().get_center()
	var fs := int(clampf(size.x * 0.2, 30.0, 96.0))
	var tw := UiKit.text_width(s, fs, true) + fs * 0.9
	var stamp := Rect2(c - Vector2(tw, fs * 1.4) / 2.0, Vector2(tw, fs * 1.4))
	draw_set_transform(c, -0.18, Vector2.ONE)
	stamp.position -= c
	UiKit.round_rect_outline(self, stamp, Color(1, 1, 1, 0.92), int(fs * 0.3), maxi(3, fs / 10),
			UiKit.RED)
	UiKit.text(self, s, Vector2(0.0, fs * 0.36), fs, UiKit.RED, true, 1)
	draw_set_transform(Vector2.ZERO)


func _cat_skin() -> Dictionary:
	if _skin_of != feed.cat:
		_skin_of = feed.cat
		_skin = GameState.cat_skin(feed.cat) if feed.is_me else GameState.cat_skin(feed.cat, 0)
	return _skin
