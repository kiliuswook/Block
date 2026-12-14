extends Control
## 마이크 버튼 (서바이벌 판 왼쪽 띠, ⏸ 아래 — docs/systems/voice_chat.md 3절).
## 누르면 마이크를 켜고/끈다. 켜져 있으면 art_mic(노란 마이크), 꺼져 있으면 art_mic_off(회색 + 빨간 줄).
## 내가 말하는 동안은 둘레에 초록 고리가 숨 쉬듯 커진다. ⏸ 버튼과 같은 크기·같은 흰 원 + 잉크 테 + 아래 두께.
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")

signal toggled_mic()

var voice: Node  # voice_chat.gd
var _down := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _gui_input(e: InputEvent) -> void:
	var press := (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) \
			or e is InputEventScreenTouch
	if not press:
		return
	if e.is_pressed():
		_down = true
	elif _down:
		_down = false
		toggled_mic.emit()
	accept_event()
	queue_redraw()


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var bevel := 0.0 if _down else 7.0
	var on: bool = voice != null and bool(voice.get("mic_on"))
	var talk: bool = voice != null and voice.call("talking")
	if talk:  # 말하는 중 — 초록 고리
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 110.0)
		draw_circle(c, r + 6.0 + 6.0 * k, Color(UiKit.GREEN, 0.55))
	draw_circle(c + Vector2(0.0, 7.0), r - 2.0, UiKit.INK)  # 아래 두께
	var face := c + Vector2(0.0, 7.0 - bevel)
	draw_circle(face, r - 2.0, UiKit.INK)
	draw_circle(face, r - 6.0, UiKit.WHITE if on else Color("e9e9e9"))
	var s := (r - 6.0) * 1.5
	UiKit.draw_tex(self, "art_mic.png" if on else "art_mic_off.png", Rect2(face - Vector2(s, s) * 0.5, Vector2(s, s)))
