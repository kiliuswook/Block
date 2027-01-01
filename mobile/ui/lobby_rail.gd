extends Control
## PC 가로 로비의 왼쪽 세로 탭 레일 — 상점 · 뽑기 · 플레이 · 캐릭터 · 장비 (docs/systems/play_pc.md 10절).
## 세로 화면 아래 탭 바(lobby_tabs.gd)와 같은 일을 하고 쓰는 법도 같다(kinds · labels · at · badge ·
## draw_icon · tab_pressed). 가로 화면은 높이가 귀해서 아래 바(176px)를 왼쪽 폭 W 로 옮겼다.
## 지금 탭은 노란 판이 덮고 오른쪽으로 조금 나온다. 강조는 페이지 띠 위치(`at`)를 따라 미끄러진다.
## 타이틀 UI 층이 W 만큼 오른쪽으로 밀려 있으므로 이 노드는 x = -W 에 선다.
## (class_name 없음 — preload)

signal tab_pressed(index: int)

const UiKit := preload("res://core/scripts/ui_kit.gd")

const W := 168.0
const TAB_H := 148.0
const GAP := 34.0  # 블록 돌기가 위로 솟는 만큼 띄운다
const SIDE := 14.0
const PUSH := 10.0  # 지금 탭이 오른쪽으로 나오는 만큼
const BAR := Color("2f86bd")
const BAR_EDGE := Color("4aa6dc")

var kinds: Array[String] = []
var labels: Array[String] = []
var at := 2.0
var _dots := preload("res://mobile/ui/lobby_badges.gd").new()
var badge: Callable = func(_kind: String) -> bool: return false
var draw_icon: Callable
var bottom_inset := 0.0  # 아래 탭 바와 같은 모양으로 쓰려고 둔 자리 (가로에서는 0)

var _down := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func tab_rect(i: int) -> Rect2:
	var total := kinds.size() * TAB_H + (kinds.size() - 1) * GAP
	var y0 := (size.y - total) / 2.0 + 8.0
	return Rect2(SIDE, y0 + i * (TAB_H + GAP), W - SIDE * 2.0, TAB_H)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := -1
		for i in kinds.size():
			if tab_rect(i).grow(GAP / 2.0).has_point(event.position):
				hit = i
		if event.pressed:
			_down = hit
		else:
			if hit >= 0 and hit == _down:
				Sfx.play("click")
				tab_pressed.emit(hit)
			_down = -1
		queue_redraw()
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BAR)
	draw_rect(Rect2(size.x - 18.0, 0.0, 12.0, size.y), BAR_EDGE)
	draw_rect(Rect2(size.x - 6.0, 0.0, 6.0, size.y), UiKit.INK)
	var jelly := UiKit.jelly_on()
	var studs: bool = jelly and UiKit.skin_opt("studs")
	# 꺼진 탭 블록
	for i in kinds.size():
		if clampf(1.0 - absf(at - i), 0.0, 1.0) > 0.5:
			continue
		var r := tab_rect(i)
		if jelly:
			var tiles: Array = UiKit.skin_opt("tab_tiles")
			UiKit.draw_jelly(self, tiles[i % tiles.size()], r, studs, 30.0)
		else:
			UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 8.0), r.size), UiKit.BLUE_DEEP, 24)
			UiKit.round_rect(self, r.grow(4.0), UiKit.INK, 28)
			UiKit.round_rect(self, r, Color("3d97ff"), 24)
	# 노란 판이 강조 위치를 따라 미끄러진다
	var lo := clampi(int(floorf(at)), 0, kinds.size() - 1)
	var hi := clampi(lo + 1, 0, kinds.size() - 1)
	var plate := _plate(tab_rect(lo)).position.lerp(_plate(tab_rect(hi)).position, clampf(at - lo, 0.0, 1.0))
	var pr := Rect2(plate, _plate(tab_rect(lo)).size)
	if jelly:
		UiKit.draw_jelly(self, UiKit.skin_opt("tab_active"), pr, studs, 34.0)
	else:
		UiKit.round_rect(self, Rect2(pr.position + Vector2(0.0, 8.0), pr.size), UiKit.YELLOW_DEEP, 26)
		UiKit.round_rect(self, pr.grow(4.0), UiKit.INK, 30)
		UiKit.round_rect(self, pr, UiKit.YELLOW, 26)
	for i in kinds.size():
		var on := clampf(1.0 - absf(at - i), 0.0, 1.0)
		var r := tab_rect(i)
		r.position.x += PUSH * on
		var face := r
		if jelly:
			var off := UiKit.skin_face(UiKit.skin_opt("tab_tiles")[0], tab_rect(i))
			var act := UiKit.skin_face(UiKit.skin_opt("tab_active"), _plate(tab_rect(i)))
			face = Rect2(off.position.lerp(act.position, on), off.size.lerp(act.size, on))
		var fs := 26
		var y := face.end.y - fs * 0.3
		var pressed := i == _down
		var isz := minf(y - fs * 0.86 - 4.0 - face.position.y, face.size.x * 0.66) * (0.94 if pressed else 1.0)
		var cy := face.position.y + 2.0 + isz / 2.0
		var icon := Rect2(face.get_center().x - isz / 2.0, cy - isz / 2.0, isz, isz)
		if draw_icon.is_valid():
			draw_icon.call(self, kinds[i], icon)
		_dots.paint(self,kinds[i],int(badge.call(kinds[i])),Vector2(r.end.x-12,r.position.y+12),15,11)
		if on < 0.75:
			_outlined(labels[i], Vector2(face.get_center().x, y), fs, face.size.x - 8.0)
		else:
			UiKit.text(self, labels[i], Vector2(face.get_center().x, y), fs, UiKit.TEXT, true, 1,
					face.size.x - 8.0)


func _plate(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(PUSH, -6.0), r.size + Vector2(0.0, 6.0))


func _outlined(s: String, p: Vector2, fs: int, width: float) -> void:
	var f := UiKit.font_bold()
	fs = UiKit.fs(UiKit.fit_size(f, s, width, fs))  # 모바일 글자 배율
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var q := Vector2(p.x - w / 2.0, p.y)
	draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, UiKit.INK)
	draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.WHITE)
