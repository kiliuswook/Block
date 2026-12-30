extends Control
## 모바일 로비 아래 탭 바 — 상점 · 뽑기 · 플레이 · 캐릭터 · 장비 (docs/systems/lobby.md).
## 지금 탭은 넓어지고 노란 판 위로 솟으며 이름이 커진다. 강조는 페이지 띠 위치(`at`)를
## 따라 미끄러진다(스와이프 도중에도 손가락을 따라간다). 탭 그림 오른쪽 위에 알림 점.
## 그림은 타이틀이 `draw_icon`(ci, kind, rect)로 그려 준다 — 기존 에셋 조합.
## (class_name 없음 — preload)

signal tab_pressed(index: int)

const UiKit := preload("res://core/scripts/ui_kit.gd")

const BAR_H := 176.0  # 안전 여백을 뺀 높이
const LIFT := 16.0  # 지금 탭이 솟는 높이
## 지금 탭 판(LIFT) + 그 위 돌기가 바 윗선 위로 솟는 높이(약 27 px) + 틈 — 페이지 본문은 바 윗선이 아니라
## 이만큼 위에서 끝낸다 (2026-12-05 2차: 대전 탭 등급 줄·상점 카드가 솟은 탭에 덮였다). title_mobile._page_bottom().
const RISE := 34.0
const WIDE := 1.45  # 지금 탭의 폭 (다른 탭 = 1)
## 블록 스킨 탭 면 안쪽 여백 [가로, 위, 아래] — 그림이 윗테에, 이름이 아래 두께에 붙어 보였다 (2026-12-06 원더,
## 같은 날 "위쪽 여백 더" → 위 7 → 16).
const FACE_PAD := Vector3(8.0, 16.0, 7.0)
const BAR := Color("2f86bd")
const BAR_TOP := Color("4aa6dc")
## 젤리 스킨에서 탭마다 깔리는 타일 색 (시안 B)

var kinds: Array[String] = []
var labels: Array[String] = []
var at := 2.0  # 강조 위치 (페이지 단위, 소수 = 넘기는 중)
var badge: Callable = func(_kind: String) -> bool: return false
var draw_icon: Callable
var bottom_inset := 0.0
var end_w := 0.0  # 오른쪽 끝에 비워 두는 폭 — 설정 톱니 자리 (title_mobile 이 버튼을 앉힌다, 2026-12-10)

var _down := -1
var _pop_i := -1  # 방금 고른 탭 — 아이콘이 한 번 튄다 (2026-12-25 UI/UX 2차, ui_motion.md TAB)
var _pop_t := 1.0


## 탭 아이콘 튕김 0.28초 (1 → 1.18 → 1).
func bounce(i: int) -> void:
	_pop_i = i
	_pop_t = 0.0
	if preload("res://core/scripts/ui_motion.gd")._skip():
		_pop_t = 1.0
		return
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		_pop_t = t
		queue_redraw(), 0.0, 1.0, 0.28)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


## 탭 i 의 자리 — 폭은 강조 위치와 가까울수록 넓다.
func tab_rect(i: int) -> Rect2:
	var ws: Array[float] = []
	var total := 0.0
	for k in kinds.size():
		var w := 1.0 + (WIDE - 1.0) * clampf(1.0 - absf(at - k), 0.0, 1.0)
		ws.append(w)
		total += w
	var x := 0.0
	var span := size.x - end_w
	for k in i:
		x += ws[k] / total * span
	return Rect2(x, 0.0, ws[i] / total * span, BAR_H)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := -1
		var flat: bool = UiKit.jelly_on() and UiKit.skin_opt("studs")
		for i in kinds.size():
			var tr_ := _flat_rect(i) if flat else tab_rect(i)
			if tr_.grow_side(SIDE_TOP, LIFT).has_point(event.position):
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
	if UiKit.jelly_on() and UiKit.skin_opt("studs"):
		_draw_flat()  # 블록 스킨 = 2026-12-13 시안 모양
		return
	# 바 — 젤리 스킨이면 파란 젤리 판(양 끝·아래 둥근 끝은 화면 밖으로), 아니면 진한 파랑 + 잉크 윗선.
	var jelly := UiKit.jelly_on()
	var studs: bool = jelly and UiKit.skin_opt("studs")
	if jelly:  # 젤리: 유리 쟁반 + 탭마다 제 색 젤리 타일 (시안 B) / 블록: 파란 블록 + 탭마다 돌기 달린 파란 블록 (시안 D)
		draw_rect(Rect2(0.0, 50.0, size.x, size.y - 50.0), UiKit.skin_opt("tab_fill"))
		UiKit.draw_jelly(self, "tabbar_glass", Rect2(-70.0, 0.0, size.x + 140.0, size.y + 80.0), false, 80.0)
		for i in kinds.size():
			var tr_ := tab_rect(i)
			var on := clampf(1.0 - absf(at - i), 0.0, 1.0)
			if on > 0.5:
				continue  # 지금 탭은 아래 노란 판이 덮는다
			var tile := Rect2(tr_.position.x + 6.0, 14.0, tr_.size.x - 12.0, BAR_H - 26.0)
			var tiles: Array = UiKit.skin_opt("tab_tiles")
			if studs:  # 돌기는 버튼처럼 높이에 맞춰 그려야 붙는다
				tile = Rect2(tr_.position.x + 4.0, 22.0, tr_.size.x - 8.0, BAR_H - 34.0)
			UiKit.draw_jelly(self, tiles[i % tiles.size()], tile, studs, 34.0)
	else:
		draw_rect(Rect2(0.0, 0.0, size.x, size.y), BAR)
		draw_rect(Rect2(0.0, 0.0, size.x, 14.0), BAR_TOP)
		draw_rect(Rect2(0.0, 0.0, size.x, 5.0), UiKit.INK)
	for i in kinds.size():
		var r := tab_rect(i)
		if i > 0 and not jelly:
			draw_rect(Rect2(r.position.x - 1.0, 30.0, 2.0, BAR_H - 60.0), Color(1, 1, 1, 0.18))
	# 노란 판 하나가 강조 위치를 따라 미끄러진다 (두 탭 사이에서는 두 자리 사이).
	var lo := clampi(int(floorf(at)), 0, kinds.size() - 1)
	var hi := clampi(lo + 1, 0, kinds.size() - 1)
	var f := clampf(at - lo, 0.0, 1.0)
	var ra := tab_rect(lo)
	var rb := tab_rect(hi)
	var pr := Rect2(ra.position.lerp(rb.position, f), ra.size.lerp(rb.size, f))
	var plate := Rect2(pr.position.x + 8.0, 12.0 - LIFT, pr.size.x - 16.0, BAR_H - 22.0)
	if jelly:
		UiKit.draw_jelly(self, UiKit.skin_opt("tab_active"), plate, studs, 44.0)
	else:
		UiKit.round_rect(self, Rect2(plate.position + Vector2(0.0, 8.0), plate.size), UiKit.YELLOW_DEEP, 26)
		UiKit.round_rect(self, plate.grow(4.0), UiKit.INK, 30)
		UiKit.round_rect(self, plate, UiKit.YELLOW, 26)
	for i in kinds.size():
		var r := tab_rect(i)
		var on := clampf(1.0 - absf(at - i), 0.0, 1.0)
		var lift := LIFT * on
		var pressed := i == _down
		var isz := lerpf(86.0, 112.0, on) * (0.94 if pressed else 1.0)
		if i == _pop_i and _pop_t < 1.0:
			isz *= 1.0 + 0.18 * sin(PI * _pop_t)
		var cy := lerpf(BAR_H * 0.42, BAR_H * 0.38 - lift, on)
		var fs := int(lerpf(26.0, 32.0, on))
		var y := lerpf(BAR_H - 22.0, BAR_H - 26.0 - lift, on)
		if studs:  # 블록: 아이콘·이름을 블록의 안쪽 면(테·아래 두께 제외)에만 앉힌다 (2026-12-04)
			var face := _tab_face(r, on).grow_individual(-FACE_PAD.x, -FACE_PAD.y, -FACE_PAD.x, -FACE_PAD.z)
			fs = int(lerpf(24.0, 28.0, on))
			y = face.end.y - fs * 0.24
			var itop := face.position.y + 2.0
			var ibot := y - fs * 0.86 - 2.0
			isz = minf(ibot - itop, face.size.x * 0.62) * (0.94 if pressed else 1.0)
			cy = (itop + ibot) / 2.0
		var icon := Rect2(r.get_center().x - isz / 2.0, cy - isz / 2.0, isz, isz)
		if draw_icon.is_valid():
			draw_icon.call(self, kinds[i], icon)
		if badge.call(kinds[i]):
			var c := icon.position + Vector2(icon.size.x * 0.92, icon.size.y * 0.08)
			if studs:  # 면의 오른쪽 위 구석 — 그림(작다)을 덮지 않게 (2026-12-12)
				var fr := _tab_face(r, on)
				c = Vector2(fr.end.x - 12.0, fr.position.y + 14.0)
			draw_circle(c, 15.0, UiKit.WHITE)
			draw_circle(c, 11.5, UiKit.RED)
		var col := UiKit.TEXT
		if studs and on < 0.75:  # 블록: 파란 블록 위 흰 글자 + 잉크 테
			_outlined(labels[i], Vector2(r.get_center().x, y), fs, r.size.x - 16.0)
		elif on < 0.75 and not jelly:
			_outlined(labels[i], Vector2(r.get_center().x, y), fs, r.size.x - 16.0)
		else:
			UiKit.text(self, labels[i], Vector2(r.get_center().x, y), fs, col, true, 1,
					r.size.x - 28.0)


## 2026-12-13 UI 개선 시안 모양 (원더 "시안이랑 맞게"): 파란 그라데이션 바 하나, 탭마다 깔던 블록 타일은
## 없다. 지금 탭만 흰 테 두른 노란 타일로 솟고(아래 진노랑 그림자) 그림·이름이 커진다. 다른 탭 이름은 흰
## 글자 + 진파랑 그림자. 탭 폭은 모두 같다(WIDE 무시 — 시안 5칸 균등).
const MeadowUI := preload("res://core/scripts/meadow_ui.gd")
var meadow_index := -1
const FLAT_TOP := Color("2a8cff")
const FLAT_BOT := Color("1066e0")
const FLAT_LINE := Color("0b4fb8")
const FLAT_SHADOW := Color("0a3d8f")
const FLAT_ON_TEXT := Color("5a3a00")
const FLAT_ON_DEEP := Color("b88a00")


## 판 그림(스킨 카드)으로 바뀌지 않는 맨 둥근 상자.
func _box(r: Rect2, col: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)


func _flat_rect(i: int) -> Rect2:
	var w := (size.x - end_w) / float(kinds.size())
	return Rect2(w * i, 0.0, w, BAR_H)


func _draw_meadow_tabs() -> void:
	var ink := MeadowUI.NAVY
	draw_rect(Rect2(0,38,size.x,size.y-38),Color("101f57"))
	_box(Rect2(0,4,size.x,BAR_H-4),Color("101f57"),39)
	var ids := [MeadowUI.SHOP,MeadowUI.CAPSULE,MeadowUI.CUP,MeadowUI.CAT,MeadowUI.GUN]
	for i in kinds.size():
		var r := _flat_rect(i)
		var x := r.get_center().x
		var selected := i == roundi(at)
		var shift := 6 if _down==i else 0
		var y := (54.0 if selected else 69.0)+shift
		var d := (101.0 if selected else 91.0) * (0.93 if _down == i else 1.0)
		if selected:
			var plate := Rect2(x-r.size.x/2-3,-7,r.size.x+6,174)
			_box(plate.grow(7),ink,46)
			_box(plate,Color("ffa916"),40)
			plate.position.y += shift
			plate.size.y -= 12
			_box(plate,Color("ffe229"),40)
			draw_arc(plate.position+Vector2(32,32),19,PI,1.5*PI,12,Color("ffffffbb"),4,true)
		MeadowUI.icon(self,ids[i],Rect2(x-d/2,y-d/2,d,d))
		if badge.call(kinds[i]):
			var dot := Vector2(r.end.x-24,25)
			draw_circle(dot,14,Color.WHITE,true,-1,true)
			draw_circle(dot,10,UiKit.RED,true,-1,true)
		MeadowUI.label(self,labels[i],Rect2(r.position.x+5,(98 if selected else 111)+shift,r.size.x-10,50),41,ink if selected else Color.WHITE)


func _draw_flat() -> void:
	var meadow := meadow_index >= 0 and roundi(at) in [meadow_index-2,meadow_index-1,meadow_index,meadow_index+1,meadow_index+2]
	if meadow:
		_draw_meadow_tabs()
		return
	var steps := 16
	for k in steps:  # 세로 그라데이션
		var y0 := size.y * k / steps
		draw_rect(Rect2(0.0, y0, size.x, size.y / steps + 1.0), FLAT_TOP.lerp(FLAT_BOT, float(k) / (steps - 1)))
	draw_rect(Rect2(0.0, 0.0, size.x, 7.0), FLAT_LINE)
	var lo := clampi(int(floorf(at)), 0, kinds.size() - 1)
	var hi := clampi(lo + 1, 0, kinds.size() - 1)
	var f := clampf(at - lo, 0.0, 1.0)
	var pr := Rect2(_flat_rect(lo).position.lerp(_flat_rect(hi).position, f), _flat_rect(lo).size)
	var plate := Rect2(pr.position.x + 10.0, 14.0 - LIFT, pr.size.x - 20.0, BAR_H - 24.0)
	_box(Rect2(plate.position + Vector2(0.0, 8.0), plate.size).grow(5.0), FLAT_ON_DEEP, 34)
	_box(plate.grow(5.0), UiKit.WHITE, 34)
	_box(plate, UiKit.YELLOW, 30)
	for i in kinds.size():
		var r := _flat_rect(i)
		var on := clampf(1.0 - absf(at - i), 0.0, 1.0)
		var pressed := i == _down
		var isz := lerpf(90.0, 112.0, on) * (0.94 if pressed else 1.0)
		var fs := int(lerpf(25.0, 26.0, on))
		var y := BAR_H - 20.0 - LIFT * on
		var cy := y - UiKit.fs(fs) * 0.95 - isz / 2.0
		var icon := Rect2(r.get_center().x - isz / 2.0, cy - isz / 2.0, isz, isz)
		if draw_icon.is_valid():
			draw_icon.call(self, kinds[i], icon)
		if badge.call(kinds[i]):
			var c := Vector2(r.end.x - 26.0, 14.0 - LIFT * on + 10.0)
			draw_circle(c, 15.0, UiKit.WHITE)
			draw_circle(c, 11.5, UiKit.RED)
		var font := UiKit.font_extra()
		var size_ := UiKit.fs(UiKit.fit_size(font, labels[i], r.size.x - 20.0, fs))
		var w := font.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		var p := Vector2(r.get_center().x - w / 2.0, y)
		if on > 0.5:
			draw_string(font, p, labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, FLAT_ON_TEXT)
		else:
			draw_string(font, p + Vector2(0.0, 3.0), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, FLAT_SHADOW)
			draw_string(font, p, labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, UiKit.WHITE)


## 블록 스킨: 탭 i 의 안쪽 면. 꺼진 파란 블록 면과 켜진 노란 판 면을 on(0~1)으로 섞는다.
func _tab_face(r: Rect2, on: float) -> Rect2:
	var tiles: Array = UiKit.skin_opt("tab_tiles")
	var off := UiKit.skin_face(tiles[0], Rect2(r.position.x + 4.0, 22.0, r.size.x - 8.0, BAR_H - 34.0))
	var act := UiKit.skin_face(UiKit.skin_opt("tab_active"),
			Rect2(r.position.x + 8.0, 12.0 - LIFT, r.size.x - 16.0, BAR_H - 22.0))
	return Rect2(off.position.lerp(act.position, on), off.size.lerp(act.size, on))


## 흰 글자 + 잉크 테 (어두운 바 위의 비활성 탭 이름).
func _outlined(s: String, at: Vector2, fs: int, width: float) -> void:
	var f := UiKit.font_bold()
	fs = UiKit.fs(UiKit.fit_size(f, s, width, fs))  # 모바일 글자 배율
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(at.x - w / 2.0, at.y)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, UiKit.INK)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.WHITE)
