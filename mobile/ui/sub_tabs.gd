extends Control
## 로비 탭 안의 작은 갈래 줄 — `캐릭터 | 냥이 뽑기` · `아이템 | 아이템 뽑기` (docs/systems/lobby.md 11절, 2026-12-09).
## 흰 트랙 위에 칸 둘, 고른 칸은 파란 블록 + 흰 글자. 아래 탭 바(노란 판)·뽑기 열 탭(노란/회색 탭)과
## 헷갈리지 않게 생김새를 달리했다. 칸 오른쪽 위 알림 점은 `badge`(index) → bool.
## (class_name 없음 — preload)

signal picked(index: int)

const UiKit := preload("res://core/scripts/ui_kit.gd")

const H := 84.0  # 높이 (아래 두께 포함)
const DEPTH := 8.0  # 블록 두께
const FACE := Color("2f86bd")  # 위 바와 같은 파랑
const FACE_DEEP := Color("256f9f")
const TRACK := Color("ffffff")
const TRACK_DEEP := Color("b8d6ea")

var labels: Array[String] = []
var at := 0
var badge: Callable = func(_i: int) -> bool: return false
var _btns: Array[Button] = []


func setup(names: Array) -> void:
	labels.assign(names)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in labels.size():
		var b := Button.new()
		b.name = "Sub%d" % i
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func() -> void:
			if at == i:
				return
			Sfx.play("click")
			picked.emit(i))
		b.button_down.connect(queue_redraw)
		b.button_up.connect(queue_redraw)
		add_child(b)
		_btns.append(b)
	resized.connect(_place)
	_place()


func set_at(i: int) -> void:
	at = i
	queue_redraw()


func button(i: int) -> Button:
	return _btns[i]


func _place() -> void:
	var n := maxi(_btns.size(), 1)
	var cw := (size.x - 16.0) / n
	for i in _btns.size():
		_btns[i].position = Vector2(8.0 + i * cw, 0.0)
		_btns[i].size = Vector2(cw, H)


func _draw() -> void:
	var w := size.x
	var face_h := H - DEPTH
	# 트랙: 흰 판 + 옅은 파랑 두께 + 잉크 테
	UiKit.round_rect(self, Rect2(0.0, DEPTH, w, face_h), UiKit.INK, 28)
	UiKit.round_rect(self, Rect2(0.0, 0.0, w, face_h), UiKit.INK, 28)
	UiKit.round_rect(self, Rect2(4.0, 4.0, w - 8.0, face_h - 4.0), TRACK_DEEP, 24)
	UiKit.round_rect(self, Rect2(4.0, 4.0, w - 8.0, face_h - 10.0), TRACK, 24)
	var n := maxi(labels.size(), 1)
	var cw := (w - 16.0) / n
	for i in labels.size():
		var r := Rect2(8.0 + i * cw + 2.0, 9.0, cw - 4.0, face_h - 18.0)
		var down := _btns.size() > i and _btns[i].is_pressed()
		if i == at:
			UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 6.0), r.size), FACE_DEEP, 20)
			UiKit.round_rect(self, r.grow(0.0), FACE, 20)
			UiKit.text(self, labels[i], Vector2(r.get_center().x, r.get_center().y + 11.0), 32, UiKit.WHITE,
					true, 1, r.size.x - 20.0)
		else:
			var dy := 3.0 if down else 0.0
			UiKit.text(self, labels[i], Vector2(r.get_center().x, r.get_center().y + 11.0 + dy), 30,
					Color("6b7a88"), true, 1, r.size.x - 20.0)
		if badge.call(i):
			var dot := Vector2(r.end.x - 16.0, r.position.y + 10.0)
			draw_circle(dot, 13.0, UiKit.INK)
			draw_circle(dot, 9.5, UiKit.RED)
