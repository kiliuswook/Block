extends Control
## 인게임 리플레이의 재생 조작 바 (docs/systems/replay.md).
## 세로는 터치 덱 자리를 그대로 덮고(조작 버튼이 없으니 그 자리가 빈다), 가로(Play PC)는
## 화면 아래 가운데에 카드로 선다. 그리기는 UiKit, 버튼은 UiKit 버튼 스타일.
##   위 줄: REPLAY 띠 + 누구 · 기록  /  지난 시간 / 전체
##   가운데: 진행 막대 (누르거나 끌어서 옮기기)
##   아래 줄: [처음] [재생·멈춤] [배속 x1·x2·x4] [나가기]

signal exit_pressed

const SPEEDS := [1.0, 2.0, 4.0]
const UiKit := preload("res://core/scripts/ui_kit.gd")
const PAD := 36.0
const ROW_H := 112.0

var driver: Node  # replay_driver.gd
var header := ""
var land := false  # 가로(Play PC) 배치

var _back_btn: Button
var _play_btn: Button
var _speed_btn: Button
var _exit_btn: Button
var _bar := Rect2()
var _dragging := false
var _speed_i := 0
var _was_done := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_back_btn = _make_btn("REPLAY_RESTART", func() -> void:
		driver.restart()
		_sync())
	UiKit.btn_normal(_back_btn, 34)
	_play_btn = _make_btn("", func() -> void: _toggle())
	UiKit.btn_primary(_play_btn, 34)
	_play_btn.draw.connect(_draw_play_icon)
	_speed_btn = _make_btn("", func() -> void:
		_speed_i = (_speed_i + 1) % SPEEDS.size()
		driver.speed = SPEEDS[_speed_i]
		_sync())
	UiKit.btn_yellow(_speed_btn, 36)
	_exit_btn = _make_btn("REPLAY_EXIT", func() -> void: exit_pressed.emit())
	UiKit.btn_normal(_exit_btn, 34)
	_sync()


func _make_btn(key: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = tr(key) if key != "" else ""
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.pressed.connect(func() -> void:
		Sfx.play_rec("click")
		act.call())
	add_child(b)
	UiKit.grow_hit(b, 120.0, 30.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)
	return b


## 자리를 다시 잡는다 — 세로는 덱 사각형, 가로는 화면 아래 카드.
func place(r: Rect2) -> void:
	position = r.position
	size = r.size
	var inner := Rect2(Vector2(PAD, PAD * 0.8), size - Vector2(PAD * 2.0, PAD * 0.8 + 18.0))
	# 아래 줄 버튼: 처음 · 재생 · 배속 · 나가기 (재생이 가장 크다)
	var bw := inner.size.x
	var gap := 20.0
	var unit := (bw - gap * 3.0) / 4.6
	var y := inner.end.y - ROW_H
	var x := inner.position.x
	for pair: Array in [[_back_btn, 1.0], [_play_btn, 1.6], [_speed_btn, 0.9], [_exit_btn, 1.1]]:
		var b: Button = pair[0]
		b.position = Vector2(x, y)
		b.size = Vector2(unit * float(pair[1]), ROW_H)
		x += b.size.x + gap
	# 진행 막대: 버튼 줄 위
	_bar = Rect2(inner.position.x, y - 62.0, bw, 26.0)
	queue_redraw()


func _toggle() -> void:
	if driver.done:
		driver.restart()
	else:
		driver.running = not driver.running
	_sync()


func toggle() -> void:
	_toggle()


func _sync() -> void:
	if driver == null or _speed_btn == null:
		return
	_speed_btn.text = "x%d" % int(SPEEDS[_speed_i])
	_play_btn.text = tr("REPLAY_AGAIN") if driver.done else ""
	_play_btn.queue_redraw()
	queue_redraw()


## 재생 버튼 얼굴: 재생 중이면 ❚❚, 멈췄으면 ▶ 그림 (끝났으면 글자 `다시 보기`).
func _draw_play_icon() -> void:
	if driver == null or driver.done:
		return
	var c := _play_btn.size / 2.0 - Vector2(0.0, 3.0)
	var d := minf(_play_btn.size.y * 0.5, 58.0)
	if driver.running:
		var w := d * 0.24
		for sx: float in [-1.0, 1.0]:
			UiKit.round_rect(_play_btn, Rect2(c + Vector2(sx * d * 0.22 - w / 2.0, -d / 2.0),
					Vector2(w, d)), UiKit.INK, int(w / 2.0))
	elif not UiKit.art_icon(_play_btn, "art_play.png", c, d * 1.25):
		_play_btn.draw_colored_polygon(PackedVector2Array([c + Vector2(-d * 0.32, -d * 0.45),
				c + Vector2(d * 0.45, 0.0), c + Vector2(-d * 0.32, d * 0.45)]), UiKit.INK)


func _process(_delta: float) -> void:
	if driver == null:
		return
	if driver.done != _was_done:
		_was_done = driver.done
		_sync()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var at := Vector2.INF
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _bar.grow_individual(0.0, 40.0, 0.0, 30.0).has_point(event.position):
			_dragging = true
			at = event.position
		elif not event.pressed:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		at = event.position
	elif event is InputEventScreenTouch:
		if event.pressed and _bar.grow_individual(0.0, 40.0, 0.0, 30.0).has_point(event.position):
			_dragging = true
			at = event.position
		elif not event.pressed:
			_dragging = false
	elif event is InputEventScreenDrag and _dragging:
		at = event.position
	if at != Vector2.INF:
		driver.seek_ratio(clampf((at.x - _bar.position.x) / _bar.size.x, 0.0, 1.0))
		_sync()
		accept_event()


func _draw() -> void:
	# 바탕: 세로는 덱 위에 한 겹 더 (덱 무늬가 비쳐 글자가 묻히지 않게), 가로는 흰 카드.
	var bg := Rect2(Vector2(14.0, 14.0), size - Vector2(28.0, 28.0))
	UiKit.round_rect(self, bg, Color(UiKit.INK, 0.9), 34)
	UiKit.round_rect(self, bg.grow(-5.0), UiKit.WHITE, 30)
	if driver == null:
		return
	var top := _bar.position.y - 30.0
	# REPLAY 띠
	var tag := tr("REPLAY_TAG")
	var tw: float = UiKit.text_width(tag, 30, true) + 36.0
	var tag_r := Rect2(_bar.position.x, top - 58.0, tw, 50.0)
	UiKit.round_rect(self, tag_r, UiKit.RED, 25)
	UiKit.text(self, tag, Vector2(tag_r.get_center().x, tag_r.end.y - 14.0), 30, UiKit.WHITE, true, 1)
	# 시간 (오른쪽)
	var time_s := "%s / %s" % [_clock(driver.t), _clock(driver.length())]
	var time_w: float = UiKit.text(self, time_s, Vector2(_bar.end.x, tag_r.end.y - 12.0), 32, UiKit.TEXT,
			true, 2)
	# 누구 · 기록 (가운데 남는 폭)
	var name_x := tag_r.end.x + 20.0
	UiKit.text(self, header, Vector2(name_x, tag_r.end.y - 12.0), 34, UiKit.BROWN, true, 0,
			_bar.end.x - time_w - 24.0 - name_x)
	# 진행 막대 + 손잡이
	UiKit.progress_bar(self, _bar, driver.progress(), UiKit.RED)
	var kx: float = _bar.position.x + _bar.size.x * driver.progress()
	var kc := Vector2(kx, _bar.get_center().y)
	draw_circle(kc, 25.0, UiKit.INK)
	draw_circle(kc, 19.0, UiKit.WHITE)


static func _clock(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]
