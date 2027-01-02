extends Control
## 협동 판 위에 뜨는 것 — docs/systems/coop.md 3절.
##  - 팀 줄: 덱 바로 위에 자리 넷(얼굴 · 이름 · 살아 있음 / 부활까지 n초). 누르면 내가 쓰러졌을 때 그 동료를 본다.
##  - 시작 전 3·2·1 (우물 가운데 큰 숫자).
##  - 내가 쓰러졌을 때: 가운데 "부활까지 n" + 남은 부활 + "동료를 보는 중" (탈락이면 "탈락" + 순위).
##  - 누가 탈락하면 우물 위쪽에 알림 띠 "<이름> 탈락 · n위" (2026-12-09 원더 "룰 변경으로 인한 UX 개선").
## 칸 안 자리는 docs/art/ui_spacing.md 규칙(안쪽 여백 PAD · 줄 간격) — 숫자를 칸 높이 비율로 흩지 않는다.
## 그림은 _draw() 하나. 자리(strip)는 coop_main 이 정한다.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const SoloRecord := preload("res://mobile/coop/solo_record.gd")

signal seat_pressed(seat: int)
## 팀 줄 칸 오른쪽 위 스피커를 눌렀다 — 그 사람 소리 끄기/켜기 (음성 채팅, 2026-12-14)
signal mute_pressed(seat: int)

var board: Node  # coop_board
var strip := Rect2()  # 팀 줄 자리 (화면 좌표)
## 팀 줄을 왼쪽 띠에 세로 아이콘 카드로 세운다(2026-12-15 원더 "하단 캐릭터 정보 4인을 아이콘화해서 왼쪽에 상태 표시,
## 세로 길이를 더 확보") — 카드 하나 = 얼굴 + 이름 한 줄, 상태는 얼굴 옆 배지·카드 색. 거짓이면 예전 가로 줄.
var column := false
var has_mic := false
var top_unit := 0.0
var top_origin := Vector2.ZERO
const CARD_GAP := 14.0  # 세로 카드 사이
const CARD_PAD := 8.0  # 세로 카드 안쪽 여백
const CARD_FACE := 70.0  # 세로 카드 얼굴 칸
const CARD_NAME := 26.0  # 세로 카드 이름 줄 (글자 20)
const CARD_VOICE := 30.0  # 세로 카드 오른쪽 위 스피커
## 세로 카드 높이 = 여백 + 얼굴 + 이름 줄 + 여백 (coop_main 이 띠 높이를 잴 때 쓴다)
const CARD_H := CARD_PAD + CARD_FACE + CARD_NAME + CARD_PAD
var center := Vector2()  # 우물 가운데 (화면 좌표) — 3·2·1 · 부활 카운트
var count := 0.0  # 남은 3·2·1 (0 = 끝)
var count_word := ""  # 비어 있지 않으면 숫자 대신 이 말 (대기룸 판의 '시작!', 2026-12-13)
var count_text := "COOP_TOGETHER"  # 3·2·1 아래 한 줄 (싱글 무한모드는 다른 말)
var floor_rect := Rect2()  # 싱글 무한모드: 지금 층 · 최고 층 판 (비면 안 그린다)
var waiting := false  # 온라인 판: 동료와 연결하는 중 (방장의 시작 신호 전, 2026-12-10)
var toast_y := 0.0  # 알림 띠 가운데 y (우물 위쪽)
var _toasts: Array = []  # [{text, t}] — 위에서부터 쌓인다
## 연결 표시 (2026-12-11, coop.md 6.5절) — coop_main 이 매 프레임 넣는다
var lag: Array = []  # 소식이 끊긴 자리 — 팀 줄 상태 칸에 '연결 확인 중'
var net_note := ""  # 우물 위 알림 띠 자리에 머무는 한 줄 (방장의 판 흐름이 끊겼을 때 '연결이 불안정해요')
var voice: Node  # voice_chat.gd — 사람과 이어진 판만 (docs/systems/voice_chat.md 3절)
const VOICE_ICON := 40.0  # 팀 줄 칸 오른쪽 위 스피커·마이크 그림
const VOICE_HIT := 72.0  # 스피커를 누르는 칸 (그림보다 넉넉히)
const TOAST_TIME := 2.4
const PAD := 12.0  # 팀 줄 칸 안쪽 여백
const PIP := 34.0  # 남은 부활 그림 한 칸


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


const HeightArt := preload("res://mobile/coop/play_art.gd")
var _last_height := -1
var _height_age := 1.0
var _height_style := 0
var _height_replay := 0

func _process(delta: float) -> void:
	if is_instance_valid(board) and board.solo and top_unit > 0.0:
		var value := int(board.best_height)
		var replay := _height_replay != HeightArt.height_replay
		if (_last_height >= 0 and value > _last_height) or replay:
			var style := HeightArt.height_style(_last_height, value)
			if not replay and HeightArt.height_mode == HeightArt.DEFAULT_HEIGHT and _height_style == 3 and _height_age < 0.38 and style == 1:
				_height_age += delta
			else:
				_height_style = style
				_height_age = 0.0
		elif value < _last_height:
			_height_age = 1.0
		else:
			_height_age = minf(_height_age + delta, 1.0)
		_last_height = value
		_height_replay = HeightArt.height_replay
	if _four_seats() and not board.me.alive and board.me.out:
		_observer_age = minf(0.36, _observer_age + delta)
	else:
		_observer_age = 0.0
	_tick_identity(delta)
	_tick_rewards(delta)
	if count_word!="" and top_unit>0 and count>0:
		_mark_left = 1.0
	else:
		_mark_left = maxf(0,_mark_left-delta)
	for t in _toasts:
		t.t += delta
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return float(t.t) < TOAST_TIME)
	queue_redraw()


## 우물 위쪽 알림 띠 하나 (탈락 등).
func toast(text: String, milestone := false) -> void:
	_toasts.append({"text": text, "t": 0.0, "milestone": milestone})
	if _toasts.size() > 3:
		_toasts.pop_front()


## 팀 줄의 i 번째 칸 (화면 좌표).
func slot_rect(i: int, n: int) -> Rect2:
	if column:
		return Rect2(strip.position + Vector2(0.0, (CARD_H + CARD_GAP) * float(i)), Vector2(strip.size.x, CARD_H))
	var gap := 12.0
	var w := (strip.size.x - gap * float(n - 1)) / float(n)
	return Rect2(strip.position + Vector2((w + gap) * float(i), 0.0), Vector2(w, strip.size.y))


func _gui_input(_e: InputEvent) -> void:
	pass


## 팀 줄 칸을 누르면 그 동료를 본다 — coop_main._unhandled_input 이 부른다.
func try_press(at: Vector2) -> bool:
	if board == null or not strip.has_point(at):
		return false
	var n: int = board.cats.size()
	for i in n:
		if slot_rect(i, n).has_point(at):
			if _voice_seat(i) and i != int(voice.get("my_seat")) and _voice_hit(i, n).has_point(at):
				mute_pressed.emit(i)
			else:
				seat_pressed.emit(i)
			return true
	return false


## 음성 표시를 다는 칸 = 사람 자리 (AI 동료는 말하지 않는다)
func _voice_seat(i: int) -> bool:
	if voice == null or not bool(voice.get("enabled")) or i >= board.cats.size():
		return false
	return not bool((board.cats[i] as Player).get("ai"))


func _voice_rect(i: int, n: int) -> Rect2:
	var r := slot_rect(i, n)
	if top_unit > 0.0:
		return Rect2(r.position + Vector2(23, 0) * top_unit, Vector2.ONE * 16 * top_unit)
	if column:
		return Rect2(Vector2(r.end.x - CARD_PAD - CARD_VOICE + 4.0, r.position.y + CARD_PAD - 2.0), Vector2(CARD_VOICE, CARD_VOICE))
	return Rect2(Vector2(r.end.x - PAD - VOICE_ICON + 4.0, r.position.y + PAD - 4.0), Vector2(VOICE_ICON, VOICE_ICON))


func _voice_hit(i: int, n: int) -> Rect2:
	var r := slot_rect(i, n)
	if top_unit > 0.0:
		return Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5))
	if column:
		return Rect2(Vector2(r.end.x - 52.0, r.position.y), Vector2(52.0, 52.0))
	return Rect2(Vector2(r.end.x - VOICE_HIT, r.position.y), Vector2(VOICE_HIT, VOICE_HIT))


## 칸 오른쪽 위: 음소거면 art_sound_off, 말하는 중이면 숨 쉬는 art_sound, 아니면 흐린 art_sound(누르면 끈다는 표시).
## 내 칸은 마이크가 켜졌을 때만 art_mic (말하는 중이면 숨 쉰다).
func _draw_voice(i: int, n: int) -> void:
	var seat := i
	var r := _voice_rect(i, n)
	var mine := seat == int(voice.get("my_seat"))
	var talk: bool = voice.call("speaking", seat)
	var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() / 90.0) if talk else 1.0
	var rr := Rect2(r.get_center() - r.size * pulse * 0.5, r.size * pulse)
	if mine:
		if bool(voice.get("mic_on")):
			UiKit.draw_tex(self, "art_mic.png", rr, Color(1, 1, 1, 1.0 if talk else 0.55))
		return
	if (voice.get("muted") as Dictionary).has(seat):
		UiKit.draw_tex(self, "art_sound_off.png", rr)
	else:
		UiKit.draw_tex(self, "art_sound.png", rr, Color(1, 1, 1, 1.0 if talk else 0.4))


# 166 B/A. The HUD owns these markers so they are never occluded by another cat.
var _badge_age := 0.0
var _badge_exit := 0.15
var _badge_open := false
var _near_age := 0.0
var _apart_age := 0.0
const WATCH_MINT := Color("56ffe0")
var _focus_seat := -1
var _focus_age := 0.0
var _pointer_visible := false
var _pointer_amount := 0.0
var _pointer_clock := 0.0

# Rounded corners keep the local pointer inside the original 36 x 24 footprint.
static var _pointer_shape := _make_pointer_shape()

static func _make_pointer_shape() -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [Vector2(-19,-20), Vector2(19,-20), Vector2(0,2)]
	for i in 3:
		var vertex: Vector2 = corners[i]
		var start := vertex.move_toward(corners[(i + 2) % 3], 8.0)
		var end := vertex.move_toward(corners[(i + 1) % 3], 8.0)
		for step in 7:
			var t := step / 6.0
			points.append(start.lerp(vertex,t).lerp(vertex.lerp(end,t),t))
	points.append(points[0])
	return points

func _four_seats() -> bool:
	return is_instance_valid(board) and not board.solo and board.cats.size() == 4 and is_instance_valid(board.me)

func _clear_pointer() -> void:
	_near_age = 0.0
	_apart_age = 0.0
	_pointer_amount = 0.0
	_pointer_visible = false
	_pointer_clock = 0.0

func _tick_identity(dt: float) -> void:
	if not _four_seats():
		return
	var me: Player = board.me
	var ready_phase := waiting or count > 0.0
	var watching := not me.alive and bool(me.get("out")) and bool(board.playing)
	# The camera can advance automatically after the requested seat drops out.
	var target := int(board.view_cat().seat) if watching and not ready_phase else -1
	if target != _focus_seat:
		_focus_seat = target
		_focus_age = 0.0
	if target >= 0 and not board.is_paused:
		_focus_age = minf(0.32, _focus_age + dt)
	var show_numbers := ready_phase or watching
	if show_numbers:
		if not _badge_open:
			_badge_age = 0.0
		_badge_age = minf(0.2, _badge_age + dt)
		_badge_exit = 0.0
	else:
		_badge_exit = minf(0.15, _badge_exit + dt)
	_badge_open = show_numbers
	if ready_phase or not me.alive or not board.playing:
		_clear_pointer()
		return
	if board.is_paused:
		return
	var near := false
	for c: Player in board.cats:
		if c == me or not c.alive:
			continue
		var gap := (c.position - me.position).abs()
		if gap.x < 48.0 and gap.y < 62.0:
			near = true
			break
	if near:
		_apart_age = 0.0
		_near_age += dt
		if _near_age >= 0.032:
			_pointer_visible = true
	else:
		_near_age = 0.0
		_apart_age += dt
		if _apart_age >= 0.2:
			_pointer_visible = false
	_pointer_amount = move_toward(_pointer_amount, 1.0 if _pointer_visible else 0.0, dt / (0.09 if _pointer_visible else 0.2))
	_pointer_clock = _pointer_clock + dt if _pointer_amount > 0.0 else 0.0

# Reserve the full pulse of JellyHazards.plant_timer, including the final beat.
# wfx also carries remote timers on clients that don't own the fuse.
func _clear_plant_timers(tip: Vector2, trf: Transform2D, unit: float, limit: float) -> Vector2:
	for pass_index in board.wfx.size():
		var previous := tip.y
		for fx: Array in board.wfx:
			if int(fx[0]) != 8 or float(fx[3]) >= (fx[2] as Vector2).y:
				continue
			var center := trf * (fx[1] as Vector2) - Vector2(0, 56.0 * unit)
			if absf(tip.x - center.x) > 56.0 * unit:
				continue
			var above := center.y - 37.0 * unit
			if tip.y > above and tip.y - 23.0 * unit < center.y + 40.0 * unit:
				tip.y = above
		if tip.y == previous or tip.y < limit:
			break
	return tip


func _draw_identity() -> void:
	if not _four_seats() or (_pointer_amount <= 0.0 and _badge_exit >= 0.15):
		return
	var trf := get_global_transform_with_canvas().affine_inverse() * (board as Node2D).get_global_transform_with_canvas()
	var unit := trf.x.length()
	var ceiling := float(board.portrait_top) if top_unit > 0.0 else 0.0
	var white := Color.WHITE
	var navy := Color("142047")
	if _badge_exit < 0.15:
		var t := _badge_age / 0.2
		var fade := _badge_exit / 0.15
		white.a = minf(1.0, t * 3.0) * (1.0 - fade)
		navy.a = white.a
		var z := unit * (0.78 + 0.22 * t + 0.15 * sin(t * PI))
		var used: Array[Rect2] = []
		for c: Player in board.cats:
			if c == board.me or not c.alive:
				continue
			var p := trf * c.position - Vector2(0, (94.0 + fade * 12.0) * unit)
			var r := Rect2(p - Vector2(26, 23)*unit, Vector2(52,46)*unit)
			for pass_id in used.size():
				for other in used:
					if r.intersects(other):
						r.position.y = other.position.y - r.size.y
			used.append(r)
			p = r.get_center()
			if p.y < ceiling + 21.0 * unit:
				continue
			var focused := int(c.get("seat")) == _focus_seat
			var pop := 1.0 + 0.18 * sin(PI * minf(1.0, _focus_age / 0.25)) if focused else 1.0
			draw_set_transform(p, 0.0, Vector2.ONE * z * pop)
			var rim := WATCH_MINT if focused else white
			var fill := WATCH_MINT if focused else navy
			if focused:
				UiKit.round_rect(self, Rect2(-28,-23,56,44), navy, 15)
				draw_colored_polygon([Vector2(-14,14),Vector2(0,30),Vector2(14,14)],navy)
			UiKit.round_rect(self, Rect2(-24.5,-19.5,49,37), rim, 13)
			draw_colored_polygon([Vector2(-10,15),Vector2(0,25),Vector2(10,15)],rim)
			UiKit.round_rect(self, Rect2(-21.5,-16.5,43,31), fill, 10)
			draw_colored_polygon([Vector2(-8,13),Vector2(0,21),Vector2(8,13)],fill)
			Launch.label(self, str(int(c.get("seat")) + 1), Rect2(-21.5,-16.5,43,31),
					27, navy if focused else white)
	if _pointer_amount > 0.0 and board.me.alive:
		var me: Player = board.me
		var lift := 34.0 if me.scare > 0.35 else 0.0
		var tip := trf * me.position - Vector2(0, (72.0 + lift + 2.5*sin(TAU*_pointer_clock))*unit)
		var limit := ceiling + 25.0 * unit
		tip.y = maxf(tip.y, limit)
		if not board.wfx.is_empty():
			tip = _clear_plant_timers(tip, trf, unit, limit)
			if tip.y < limit:
				return
		var opacity := smoothstep(0.0,1.0,_pointer_amount)
		var factor := 0.72 + 0.28*opacity
		factor *= 1.0 + 0.15 * sin(PI * minf(1.0, _pointer_clock / 0.22))
		draw_set_transform(tip,0.0,Vector2.ONE*unit*factor)
		draw_colored_polygon(_pointer_shape, Color(Color("ffdb36"),opacity))
		draw_polyline(_pointer_shape, Color(Color("162146"),opacity),3.5,true)
		draw_line(Vector2(-8,-15),Vector2(6,-15),Color(Color("fff6bc"),opacity),2.6,true)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if board == null:
		return
	if top_unit > 0.0:
		_draw_top()
	else:
		_draw_strip()
	if top_unit <= 0.0 and floor_rect.size.x > 0.0:
		_draw_floor()
	_draw_identity()
	if waiting:
		var dots := ".".repeat(1 + int(Time.get_ticks_msec() / 400) % 3)
		UiKit.text(self, tr("COOP_NET_WAIT").trim_suffix("...") + dots, center + Vector2(0.0, 40.0), 44,
				UiKit.WHITE, true, 1, size.x - 80.0)
		return
	if top_unit>0 and count_word!="" and (count>0 or _mark_left>0):
		if count>0: _launch()
		if is_instance_valid(board.me) and not _four_seats(): _my_marker()
		if count>0: return
	if count > 0.0:
		if top_unit > 0 and count_word.is_empty() and (board.solo or _four_seats()):
			var progress := ceilf(count) - count
			var pulse := 1.0 + 0.14 * sin(minf(1.0,progress/0.42)*PI)
			_launch_font.variation_embolden = 0.14
			draw_set_transform(center,0,Vector2.ONE*pulse)
			draw_circle(Vector2.ZERO,46*top_unit,Color("121f48"),true,-1,true)
			draw_circle(Vector2(0,-2)*top_unit,41*top_unit,Color("ffdf37"),true,-1,true)
			draw_string(UiKit.font_extra(),Vector2(-50,21)*top_unit,str(ceili(count)),HORIZONTAL_ALIGNMENT_CENTER,100*top_unit,roundi(62*top_unit),Color("111e48"))
			_launch_line(tr(count_text),75,20,4,335,Color.WHITE)
			draw_set_transform(Vector2.ZERO)
			return
		var n := int(ceil(count))
		if count_word != "":
			UiKit.text(self, tr(count_word), center + Vector2(0.0, 50.0), 150, UiKit.WHITE, true, 1)
		else:
			UiKit.text(self, str(n), center + Vector2(0.0, 70.0), 220, UiKit.WHITE, true, 1)
		UiKit.text(self, tr(count_text), center + Vector2(0.0, 150.0), 44, UiKit.CREAM, true, 1)
		return
	_draw_rewards()
	_draw_jam_warn()
	_draw_toasts()
	var me: Player = board.me
	if board.solo and is_instance_valid(me):
		_solo_status(me)
	if me != null and not me.alive and board.playing and not board.solo:
		if me.get("out") and top_unit>0:
			_draw_observer(me)
			return
		# 한 줄씩 위에서 아래로: 제목 · 큰 숫자 · 남은 부활 · 동료를 보는 중 (줄 사이 20)
		var box := Rect2(center + Vector2(-300.0, -160.0), Vector2(600.0, 300.0))
		draw_style_box(_dim_box(), box)
		var cx := box.get_center().x
		var y0 := box.position.y
		if bool(me.get("out")):
			# 부활을 다 썼다 — 탈락, 순위는 그때 남은 인원
			var place := int(board.out_place.get(int(me.get("seat")), 0))
			UiKit.text(self, tr("COOP_OUT"), Vector2(cx, y0 + 66.0), 40, UiKit.CREAM, true, 1)
			UiKit.text(self, tr("RANK_POSITION").format({"rank": place}), Vector2(cx, y0 + 168.0), 84,
					UiKit.WHITE, true, 1)
			UiKit.text(self, tr("COOP_OUT_WAIT"), Vector2(cx, y0 + 214.0), 28, UiKit.CREAM, true, 1, 560.0)
		else:
			var left := maxf(float(me.get("revive_left")), 0.0)
			var lives := _lives(int(me.get("seat")))
			UiKit.text(self, tr("COOP_REVIVE_IN"), Vector2(cx, y0 + 66.0), 40, UiKit.CREAM, true, 1)
			UiKit.text(self, str(int(ceil(left))), Vector2(cx, y0 + 168.0), 96, UiKit.WHITE, true, 1)
			if lives > 0:
				UiKit.text(self, tr("COOP_REVIVES_LEFT").format({"n": lives}), Vector2(cx, y0 + 214.0), 30,
						UiKit.CREAM, true, 1, 560.0)
			else:  # 이번이 마지막 부활 — 다음에 쓰러지면 탈락
				UiKit.text(self, tr("COOP_LAST_LIFE"), Vector2(cx, y0 + 214.0), 30, UiKit.YELLOW, true, 1, 560.0)
		UiKit.text(self, tr("COOP_WATCHING"), Vector2(cx, y0 + 262.0), 26, UiKit.CREAM, false, 1, 560.0)


## 방해 막대 경고 (2026-12-13 개선안): 막대가 경고 상태인 동안 화면 위쪽이 붉게 물들고, 알림 띠 자리에
## 흰 알약 [경고 그림 + `방해 블록이 떨어져요!`]이 깜빡인다. 우물 안 빨간 열 띠(coop_board)는 그대로다.
func _draw_jam_warn() -> void:
	var bar := _warning_bar()
	if not (bar is Dictionary) or (bar as Dictionary).is_empty() or int(bar.s) != 0:
		return
	# A short, language-independent countdown driven by the same clock as the bar.
	var left := maxf(0.0, CoopRules.BattleRules.BAR_WARN - float(bar.t))
	var fade := clampf((left - 0.065) / 0.105, 0.0, 1.0)
	if fade <= 0.0:
		return
	var u: float = board.jam_ui_scale()
	var xf: Transform2D = board.get_global_transform_with_canvas()
	var center := xf * Vector2(board.COLS * board.CELL * 0.5,board._view_top_y())
	draw_set_transform(center + Vector2(0,32*u),0.0,Vector2.ONE*u)
	var gold := Color("ffda45")
	var light := Color("fffdf6")
	gold.a = fade
	light.a = fade
	_timer_pill(-97.5,-21,195,46,Color(0.05,0.07,0.19,fade))
	_timer_pill(-97.5,-23,195,46,gold)
	_timer_pill(-95,-20.5,190,41,Color(0.14,0.18,0.35,fade))
	var ratio := left / CoopRules.BattleRules.BAR_WARN
	draw_arc(Vector2(-72,0),12,-PI/2,TAU*ratio-PI/2,36,gold,4,true)
	draw_polyline(PackedVector2Array([Vector2(-72,-6),Vector2(-72,0),Vector2(-68,3)]),light,2.8,true)
	var fill := gold if left >= 0.5 else Color(1.0,0.52,0.40,fade)
	for j in 8:
		var x := -49.0 + j*12
		draw_rect(Rect2(x,-8,9,16),Color(0.06,0.09,0.2,fade))
		var amount := clampf(ratio * 8.0 - j,0.0,1.0)
		if amount > 0.0:
			draw_rect(Rect2(x,-8,9*amount,16),fill)
	draw_set_transform(Vector2.ZERO)
	draw_string(UiKit.font_bold(),center + Vector2(48,39)*u,"%.1f" % (ceilf(left*10.0)/10.0),
			HORIZONTAL_ALIGNMENT_CENTER,44*u,roundi(21*u),light)


var _timer_shapes := {}

func _timer_pill(x: float,y: float,w: float,h: float,col: Color) -> void:
	if not _timer_shapes.has(y):
		var shape := StyleBoxFlat.new()
		shape.set_corner_radius_all(roundi(h*0.5))
		shape.corner_detail = 14
		_timer_shapes[y] = shape
	var capsule: StyleBoxFlat = _timer_shapes[y]
	capsule.bg_color = col
	draw_style_box(capsule,Rect2(x,y,w,h))


func _lives(seat: int) -> int:
	return int(board.revives[seat]) if seat >= 0 and seat < board.revives.size() else 0


func _draw_toasts() -> void:
	var rows: Array = _toasts.duplicate()
	var offset := 0.0
	if _warning_active():
		offset = 232.0 * board.jam_ui_scale()
	elif not _notices.is_empty() and _notices[0].seat >= 0:
		offset = 92.0 * top_unit
	if net_note != "":
		rows.append({"text": net_note, "t": 0.5, "stay": true})  # 사라지지 않는 띠 — 알림 띠 줄 맨 아래
	for i in rows.size():
		var t: Dictionary = rows[i]
		var a := clampf(minf(float(t.t) / 0.15, (TOAST_TIME - float(t.t)) / 0.4), 0.0, 1.0)
		if bool(t.get("stay", false)):
			a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 160.0)  # 천천히 깜빡여 '지금 상태' 임을 보인다
		# 폭은 화면 기준 — 이 Control 의 size 는 CanvasLayer 아래에서 0 으로 남을 때가 있어 띠가 왼쪽 밖으로 나갔다 (2026-12-11)
		var vw := get_viewport_rect().size.x
		if t.get("milestone",false):
			var fs := UiKit.fit_size(Launch.FONT,t.text,vw - 80.0,48,22)
			var base := Vector2(0,toast_y + offset + i * 76.0 + (Launch.FONT.get_ascent(fs) - Launch.FONT.get_descent(fs)) * 0.5)
			draw_string_outline(Launch.FONT,base + Vector2.DOWN*3,t.text,HORIZONTAL_ALIGNMENT_CENTER,vw,fs,9,Color(Launch.NAVY,a))
			draw_string_outline(Launch.FONT,base,t.text,HORIZONTAL_ALIGNMENT_CENTER,vw,fs,9,Color(Launch.NAVY,a))
			draw_string(Launch.FONT,base,t.text,HORIZONTAL_ALIGNMENT_CENTER,vw,fs,Color(Color("ffe139"),a))
			continue
		var w := minf(UiKit.text_width(str(t.text), 32, true) + 64.0, vw - 80.0)
		var r := Rect2(Vector2(vw * 0.5 - w * 0.5, toast_y + offset - 32.0 + i * 76.0), Vector2(w, 64.0))
		var sb := _dim_box().duplicate() as StyleBoxFlat
		sb.bg_color.a *= a
		sb.set_corner_radius_all(32)
		draw_style_box(sb, r)
		UiKit.text(self, str(t.text), Vector2(r.get_center().x, r.position.y + 43.0), 32,
				Color(UiKit.WHITE, a), true, 1, w - 40.0)


var _dim: StyleBoxFlat
func _dim_box() -> StyleBoxFlat:
	if _dim == null:
		_dim = StyleBoxFlat.new()
		_dim.bg_color = Color(0.09, 0.13, 0.18, 0.72)
		_dim.set_corner_radius_all(36)
	return _dim


var _card: StyleBoxFlat
var _card_down: StyleBoxFlat
func _slot_box(down: bool) -> StyleBoxFlat:
	if _card == null:
		_card = StyleBoxFlat.new()
		_card.bg_color = Color(1, 1, 1, 0.94)
		_card.set_corner_radius_all(22)
		_card.border_color = UiKit.INK
		_card.set_border_width_all(3)
		_card_down = _card.duplicate()
		_card_down.bg_color = Color(0.82, 0.84, 0.88, 0.94)
	return _card_down if down else _card


## 지금 층(큰 글자)과 그 아래 최고 층 — NEXT 와 같은 남색 판.
func _draw_floor() -> void:
	var r := floor_rect
	UiKit.round_rect_outline(self, r, UiKit.NAVY, 16, 4, UiKit.INK)
	var best := maxi(SoloRecord.best(), board.best_height)
	UiKit.text(self, tr("HUD_FLOOR").format({"n": board.best_height}), Vector2(r.get_center().x, r.position.y + 58.0),
			34, UiKit.WHITE, true, 1, r.size.x - 16.0)
	UiKit.text(self, tr("SOLO_HUD_BEST").format({"n": best}), Vector2(r.get_center().x, r.end.y - 24.0), 20,
			UiKit.YELLOW, true, 1, r.size.x - 12.0)


func _draw_strip() -> void:
	if strip.size.x <= 0.0:
		return
	var n: int = board.cats.size()
	if column:
		for i in n:
			_draw_card(i, n)
		return
	for i in n:
		var c: Player = board.cats[i]
		var r := slot_rect(i, n)
		var down := not c.alive
		draw_style_box(_slot_box(down), r)
		if bool(c.get("mine")):
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(24)
			ring.border_color = UiKit.YELLOW
			ring.set_border_width_all(5)
			draw_style_box(ring, r.grow(3.0))
		# 얼굴
		var face_c := r.position + Vector2(r.size.y * 0.5, r.size.y * 0.5)
		var face_s := r.size.y * 0.62
		Player.paint_cat(self, face_c, face_s, 0.0, not down, false, c.play_appearance())
		# 이름 + 상태 — 얼굴 오른쪽 한 열, 위 줄 이름 · 아래 줄 상태 (칸 안쪽 여백 PAD)
		var tx := r.position.x + r.size.y * 0.98
		var tw := r.end.x - tx - PAD
		var name_y := r.position.y + PAD + 26.0  # 24 글자 기준선
		var name_w := tw
		if _voice_seat(i):
			_draw_voice(i, n)
			name_w = tw - VOICE_ICON  # 이름은 스피커 그림 앞에서 멈춘다
		var row := Rect2(tx, r.end.y - PAD - PIP, tw, PIP)  # 아래 줄
		var nick := str(c.get("nick"))
		if bool(c.get("mine")):
			nick = tr("BATTLE_ME")
		UiKit.text(self, nick, Vector2(tx, name_y), 24, UiKit.TEXT, true, 0, name_w)
		var seat := int(c.get("seat"))
		if bool(c.get("out")):
			# 탈락 — 순위만
			UiKit.text(self, tr("COOP_OUT_PLACE").format({"rank": int(board.out_place.get(seat, 0))}),
					Vector2(tx, row.position.y + 23.0), 22, UiKit.MUTED, true, 0, tw)
		elif down:
			# 부활 막대 + 남은 초 (같은 줄)
			var left := maxf(float(c.get("revive_left")), 0.0)
			var frac := clampf(1.0 - left / CoopRules.REVIVE_TIME, 0.0, 1.0)
			var sec := tr("COOP_SEC").format({"n": int(ceil(left))})
			var sw := UiKit.text_width(sec, 22, true)
			UiKit.progress_bar(self, Rect2(tx, row.position.y + 8.0, maxf(tw - sw - 10.0, 20.0), 14.0), frac,
					UiKit.ORANGE)
			UiKit.text(self, sec, Vector2(row.end.x, row.position.y + 23.0), 22, UiKit.ORANGE_DEEP, true, 2, sw + 4.0)
		elif seat in lag:
			# 그 사람 기기에서 소식이 끊겼다 (2026-12-11) — LOST_AFTER 가 지나면 AI 가 이어받는다
			UiKit.text(self, tr("COOP_NET_LAG"), Vector2(tx, row.position.y + 23.0), 22, UiKit.ORANGE_DEEP, true, 0, tw)
		elif float(c.get("scare")) > 0.55:
			# 위험 (2026-12-13): 머리 위로 블록이 바짝 왔다 — 칸을 붉게 깔고 '위험!'
			UiKit.round_rect(self, r.grow(-3.0), Color(1.0, 0.3, 0.25, 0.22), 20)
			UiKit.text(self, tr("COOP_DANGER"), Vector2(tx, row.position.y + 23.0), 22, UiKit.RED, true, 0, tw)
		elif CoopRules.MAX_REVIVES <= 0:
			# 부활 없는 판(2026-12-11) — 살아 있으면 '버티는 중'
			UiKit.text(self, tr("COOP_ALIVE"), Vector2(tx, row.position.y + 23.0), 22, UiKit.GREEN_DEEP, true, 0, tw)
		else:
			# 남은 부활 = 하트 그림(art_heart, 고양이 귀 + 천사 고리) (쓴 것은 흐리게). 다 쓰면 '마지막'
			var lives := _lives(seat)
			for k in CoopRules.MAX_REVIVES:
				var pr := Rect2(tx + k * (PIP + 4.0), row.position.y, PIP, PIP)
				var tex := UiKit.tex("art_heart.png")
				if tex != null:
					draw_texture_rect(tex, pr, false, Color(1, 1, 1, 1.0 if k < lives else 0.22))
			if lives <= 0:
				UiKit.text(self, tr("COOP_LAST"), Vector2(tx + CoopRules.MAX_REVIVES * (PIP + 4.0) + 4.0,
						row.position.y + 23.0), 20, UiKit.RED, true, 0, tw - CoopRules.MAX_REVIVES * (PIP + 4.0))


## 왼쪽 띠의 세로 카드 하나 (column) — 얼굴 · 이름(나는 `나`) 한 줄, 상태는 그림으로:
##  버티는 중 = 얼굴 오른쪽 아래 초록 점 · 위험 = 카드 붉게 + 빨간 `!` 배지 · 연결 확인 중 = 주황 `…` 배지 ·
##  쓰러짐(부활 대기) = 이름 자리에 부활 막대 · 탈락 = 회색 카드 + 쓰러진 얼굴 + 이름 자리에 `n위`.
func _draw_card(i: int, n: int) -> void:
	var c: Player = board.cats[i]
	var r := slot_rect(i, n)
	var down := not c.alive
	var seat := int(c.get("seat"))
	var out := bool(c.get("out"))
	var danger := not down and not (seat in lag) and float(c.get("scare")) > 0.55
	draw_style_box(_slot_box(down), r)
	if danger:
		UiKit.round_rect(self, r.grow(-3.0), Color(1.0, 0.3, 0.25, 0.28), 20)
	if bool(c.get("mine")):
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(24)
		ring.border_color = UiKit.YELLOW
		ring.set_border_width_all(5)
		draw_style_box(ring, r.grow(3.0))
	var face_c := Vector2(r.get_center().x, r.position.y + CARD_PAD + CARD_FACE * 0.5)
	Player.paint_cat(self, face_c, CARD_FACE * 0.86, 0.0, not down, false, c.play_appearance())
	if _voice_seat(i):
		_draw_voice(i, n)
	# 상태 배지 — 얼굴 오른쪽 아래
	var badge := face_c + Vector2(CARD_FACE * 0.42, CARD_FACE * 0.32)
	if not down:
		if seat in lag:
			_badge(badge, UiKit.ORANGE, "…")
		elif danger:
			_badge(badge, UiKit.RED, "!")
		else:
			_badge(badge, UiKit.GREEN, "")
	# 이름 줄 (아래 여백 위)
	var line := Rect2(r.position.x + CARD_PAD, r.end.y - CARD_PAD - CARD_NAME, r.size.x - CARD_PAD * 2.0, CARD_NAME)
	var base_y := line.position.y + 20.0
	if out:
		UiKit.text(self, tr("RANK_POSITION").format({"rank": int(board.out_place.get(seat, 0))}),
				Vector2(line.get_center().x, base_y), 22, UiKit.MUTED, true, 1, line.size.x)
	elif down:
		var left := maxf(float(c.get("revive_left")), 0.0)
		var frac := clampf(1.0 - left / CoopRules.REVIVE_TIME, 0.0, 1.0)
		UiKit.progress_bar(self, Rect2(line.position.x, line.get_center().y - 7.0, line.size.x, 14.0), frac, UiKit.ORANGE)
	else:
		var nick := tr("BATTLE_ME") if bool(c.get("mine")) else str(c.get("nick"))
		UiKit.text(self, nick, Vector2(line.get_center().x, base_y), 20, UiKit.TEXT, true, 1, line.size.x)


## 얼굴 옆 동그란 상태 배지 (잉크 테 + 색, 가운데 기호 하나).
func _badge(at: Vector2, col: Color, mark: String) -> void:
	var rad := 13.0
	draw_circle(at, rad + 3.0, UiKit.INK)
	draw_circle(at, rad, col)
	if mark != "":
		UiKit.text(self, mark, at + Vector2(0.0, 8.0), 20, UiKit.WHITE, true, 1, rad * 2.0 + 8.0)


# 148 B: keep translated labels independent of the number width.
func _stat_card(title: String, value: String, solo: bool, final_pair := false) -> void:
	var u := top_unit
	var compact := not solo and has_mic
	var w := 100.0 if solo else (40.0 if compact else 80.0)
	var center := top_origin + Vector2(47.0 + w * 0.5, 0) * u
	var rect := Rect2(top_origin + Vector2(47, 6) * u, Vector2(w, 52) * u)
	var card := Color("ffedb1") if solo else Color("caf4ed")
	UiKit.round_rect(self, rect, Color("ffdf65") if final_pair else card, roundi(13 * u))
	UiKit.text(self, title, center + Vector2(0, 23) * u, roundi((9.5 if compact else 13.0) * u),
			Color("553c12") if solo else Color("105452"), true, 1, (w - 7) * u)
	UiKit.text(self, value, center + Vector2(0, 49) * u, roundi((17 if compact else 21) * u),
			Color("111c50"), true, 1, (w - 6) * u)


func _draw_top() -> void:
	var u := top_unit
	var ink := Color("111c50")
	var h := top_origin.y
	if board.solo:
		var floor_number := int(board.best_height)
		var best := maxi(SoloRecord.best(), floor_number)
		_stat_card(tr("SOLO_STAT_BEST"), str(best), true)
		HeightArt.paint_height(self, top_origin, u, floor_number, _height_age, _height_style)
		return
	var n: int = board.cats.size()
	var four := n == 4
	var alive := 0
	for i in n:
		var cat: Player = board.cats[i]
		if cat.alive:
			alive += 1
		var r := slot_rect(i, n)
		var p := Vector2(r.get_center().x, h + 26 * u)
		var mine := bool(cat.get("mine"))
		var seat := int(cat.get("seat"))
		var gold := Color("ffdc5d")
		draw_circle(p, 18.8 * u, ink if mine else Color("95b6db"), true, -1, true)
		draw_circle(p, 17.2 * u, (gold if mine else Color("e6f6ff")) if cat.alive else Color("a7b5c7"), true, -1, true)
		Player.paint_cat(self, p, 22 * u, 0.0, cat.alive, false, cat.play_appearance())
		if _voice_seat(i):
			_draw_voice(i, n)
		var line := Rect2(p + Vector2(-16, 12) * u, Vector2(32, 15) * u)
		if not cat.alive and not bool(cat.get("out")):
			var left := float(cat.get("revive_left"))
			UiKit.progress_bar(self, line, clampf(1.0 - left / CoopRules.REVIVE_TIME, 0, 1), UiKit.ORANGE)
			continue
		if four:
			line = Rect2(p + Vector2(-18, 12) * u, Vector2(36, 17) * u)
		var tag := tr("BATTLE_ME") if mine else str(seat + 1)
		var tag_color := gold if mine else ink
		var focused := four and seat == _focus_seat and cat.alive
		if focused:
			var radius := (18.7 + sin(PI * _focus_age / 0.32)) * u
			draw_circle(p, radius, ink, false, 4.1 * u, true)
			draw_circle(p, radius, WATCH_MINT, false, 2.1 * u, true)
			tag_color = WATCH_MINT
			UiKit.round_rect(self, line.grow(1.4*u), ink, int(8*u))
		if not cat.alive:
			var rank := int(board.out_place.get(seat, 0))
			tag = tr("RANK_POSITION").format({"rank": rank})
			if four:
				tag = "#%d" % rank if rank > 0 else "–"
				if not mine:
					tag_color = Color("465779")
		UiKit.round_rect(self, line, tag_color, int(7 * u))
		UiKit.text(self, tag, line.get_center() + Vector2(0, 3.5 * u), int((10.5 if four else 9.0) * u),
				ink if mine or focused else Color.WHITE, true, 1, (34 if four else 30) * u)
		if cat.alive:
			var danger := float(cat.get("scare")) > 0.55
			if seat in lag or danger:
				_badge(p + Vector2(13, 6) * u, UiKit.ORANGE if seat in lag else UiKit.RED, "…" if seat in lag else "!")
			elif not mine:
				draw_circle(p + Vector2(13, 6) * u, 4.3 * u, ink)
				draw_circle(p + Vector2(13, 6) * u, 3.2 * u, Color("82ed86"))
	var count_label := "%d/%d" % [alive, n]
	if four:
		_stat_card(tr("BATTLE_HUD_ALIVE"), count_label, false, alive == 2 and board.playing)
	else:
		var x := top_origin.x + (68.0 if has_mic else 87.0) * u
		var width := (40.0 if has_mic else 76.0) * u
		UiKit.text(self, tr("BATTLE_HUD_ALIVE"), Vector2(x, h + 23 * u), int(9.5 * u), Color("405879"), true, 1, width)
		UiKit.text(self, count_label, Vector2(x, h + 49 * u), int(18 * u), ink, true, 1, width)


const Launch := preload("res://core/scripts/meadow_ui.gd")
var _launch_font: FontVariation = Launch.FONT.duplicate()
var _mark_left := 0.0

func _launch_line(t: String,y: float,px: int,edge: int,w: float,col: Color) -> void:
	var font := _launch_font
	var fs := roundi(px*top_unit)
	var width := font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	fs = maxi(1,floori(fs*minf(1,w*top_unit/maxf(1,width))))
	var pos := Vector2(-w*top_unit/2,y*top_unit+(font.get_ascent(fs)-font.get_descent(fs))/2)
	for dy in [3,0]:
		draw_string_outline(font,pos+Vector2(0,dy*top_unit),t,HORIZONTAL_ALIGNMENT_CENTER,w*top_unit,fs,roundi(edge*top_unit),Launch.NAVY)
	draw_string(font,pos,t,HORIZONTAL_ALIGNMENT_CENTER,w*top_unit,fs,col)

func _launch() -> void:
	_launch_font.variation_embolden = 0.14
	var age := maxf(0,0.8-count)
	var f := clampf(age/0.28,0,1)
	var scale_in := _launch_scale(f)
	var sun := Color("ffe125")
	draw_set_transform(center-Vector2(0,9*top_unit),0,Vector2.ONE*scale_in)
	_launch_line(tr(count_word),0,79,8,212,sun)
	_launch_line(tr(count_text),58,22,4,338,Color.WHITE)
	_launch_stars(center - Vector2(0, 9) * top_unit, age, f, top_unit, 3)

# Study 140. The board owns scoring and the hit-stop clock. Only this HUD
# extends the presentation after the one-second board effect has expired.
const REWARD_SUN := Color("ffe125")
const REWARD_DELAY := 0.14
const REWARD_DURATION := 1.28
const NOTICE_DURATION := 1.82
const RECORD_NOTICE_DURATION := 1.42
var _reward_age := REWARD_DURATION
var _reward_lines := 0
var _reward_combo := 0
var _notices: Array[Dictionary] = []
var _notice_age := 0.0
var _icon_age := 0.0

func reset_rewards() -> void:
	_reward_lines = 0
	_notices.clear()
	_notice_age = 0.0
	_icon_age = 0.0

func show_clear(lines: int, chain: int) -> void:
	_reward_lines = lines
	_reward_combo = chain
	_reward_age = -REWARD_DELAY

func record_notice(floor_number: int) -> void:
	if top_unit <= 0:
		toast(tr("POP_NEW_RECORD"))
		return
	var title := tr("POP_NEW_RECORD").replace("☆", "").strip_edges()
	if TranslationServer.get_locale().get_slice("_", 0) == "ko":
		title = "신기록!"
	_notices.append({"seat": -1, "title": title, "sub": tr("HUD_FLOOR").format({"n": floor_number})})

func out_notice(seat: int, nickname: String, rank: int) -> void:
	var fmt := tr("COOP_OUT_TOAST")
	if top_unit <= 0:
		toast(fmt.format({"name": nickname, "rank": rank}))
		return
	# Split the localized template before inserting a nickname that may contain ·.
	var title := fmt.get_slice("·", 0).strip_edges().format({"name": nickname, "rank": rank})
	_notices.append({"seat": seat, "title": title, "sub": tr("RANK_POSITION").format({"rank": rank})})

func _warning_bar() -> Dictionary:
	return board.bar if board != null else {}

func _warning_active() -> bool:
	var bar := _warning_bar()
	return not bar.is_empty() and int(bar.s) == 0

func _reward_clock() -> float:
	return board.floor_pop_age

func center_busy() -> bool:
	# 부활 보호 표시가 끝나면 기존 대기열에서 돌파 문구를 한 번만 재생한다.
	if board != null and board.solo and is_instance_valid(board.me) and board.me.alive and float(board.me.get("invuln")) > 0:
		return true
	return top_unit > 0 and (_reward_lines > 0 or (not _notices.is_empty() and _notices[0].seat < 0))

func _hold_notice() -> bool:
	# Only defer new elimination text while the descending bar crosses the banner.
	if not _notices.is_empty() and _notices[0].seat >= 0 and _notice_age == 0.0:
		var bar := _warning_bar()
		if not bar.is_empty() and int(bar.s) == 1 and float(bar.y) * board.CELL < board._view_top_y() + 2.6 * board.CELL:
			return true
	return _warning_active() or (not _notices.is_empty() and _notices[0].seat < 0 and _reward_lines > 0)

func _tick_rewards(delta: float) -> void:
	if board == null or board.is_paused or waiting or count > 0:
		return
	if _reward_lines > 0:
		var clock := _reward_clock()
		if clock < EscapeBoard.BANNER_TIME:
			_reward_age = clock - REWARD_DELAY
		else:
			_reward_age += delta
		if _reward_age >= REWARD_DURATION:
			_reward_lines = 0
	if _notices.is_empty():
		return
	if _hold_notice():
		_icon_age += delta
		_notice_age = 0.0
		return
	_icon_age = 0.0
	_notice_age += delta
	var duration := RECORD_NOTICE_DURATION if _notices[0].seat < 0 else NOTICE_DURATION
	if _notice_age >= duration:
		_notices.pop_front()
		_notice_age = 0.0

func _launch_scale(f: float) -> float:
	return 1.0 - 0.45 * pow(1.0 - f, 2) * cos(PI * 1.65 * f)

func _launch_star(at: Vector2, radius: float, tint: Color) -> void:
	if radius < 0.2:
		return
	draw_set_transform(at, 0, Vector2.ONE * radius)
	var star := PackedVector2Array([Vector2(0,-1.2),Vector2(.32,-.32),Vector2(1,0),Vector2(.32,.32),Vector2(0,1.2),Vector2(-.32,.32),Vector2(-1,0),Vector2(-.32,-.32)])
	draw_colored_polygon(star, Launch.NAVY)
	for j in star.size():
		star[j] *= 0.68
	draw_colored_polygon(star, tint)

func _launch_stars(at: Vector2, age: float, f: float, ratio: float, amount: int) -> void:
	for side in [-1, 1]:
		for i in amount:
			var pt: Vector2 = [Vector2(124,-22),Vector2(146,5),Vector2(114,38)][i]
			pt.x *= side * (0.82 + 0.18 * f)
			var radius := (14 - i * 3.5) * (0.88 + 0.16 * sin(age * 11 + i)) * f
			_launch_star(at + pt * ratio, radius * ratio, [REWARD_SUN, Color("3ce7ff"), Color.WHITE][i])
	draw_set_transform(Vector2.ZERO)

func _reward_text(at: Vector2, age: float, duration: float, ratio: float, title: String, sub: String, stars: int) -> void:
	if age < 0 or age >= duration:
		return
	var f := clampf(age / 0.28, 0, 1)
	var z := _launch_scale(f) * (1.0 - pow(clampf((age - duration + 0.18) / 0.18, 0, 1), 3))
	if z < 0.08:
		return
	draw_set_transform(at, 0, Vector2.ONE * z)
	_launch_line(title, 0, roundi(79 * ratio), maxi(4, roundi(8 * ratio)), 212, REWARD_SUN)
	if sub != "" and age > 0.06:
		draw_set_transform(at, 0, Vector2.ONE * z * lerpf(0.8, 1.0, minf(1, (age - 0.06) / 0.1)))
		_launch_line(sub, roundi(39 * ratio + 16), 21, 4, 240, Color.WHITE)
	_launch_stars(at, age, f, top_unit * ratio * z, stars)

func _draw_rewards() -> void:
	if top_unit <= 0 or (_reward_lines == 0 and _notices.is_empty()):
		return
	if not board.solo and is_instance_valid(board.me) and not board.me.alive:
		return
	_launch_font.variation_embolden = 0.14
	var at := center - Vector2(0, 28) * top_unit
	if _reward_lines > 0:
		var n := clampi(_reward_lines, 1, 4)
		var caption := tr("FX_LINE_%d" % n) if n > 1 else ""
		if _reward_combo >= 2:
			caption += ("  " if n > 1 else "") + tr("FX_COMBO").format({"n": _reward_combo})
		var ratio: float = [0.0, 0.43, 0.62, 0.76, 0.90][n]
		if n == 1 and _reward_combo >= 2:
			ratio = 0.52
		_reward_text(at, _reward_age, REWARD_DURATION, ratio, tr("FX_FLOOR_UP").format({"n": _reward_lines}), caption, [0,0,0,2,3][n])
	if _notices.is_empty():
		return
	var item := _notices[0]
	var record: bool = item.seat < 0
	if _warning_active():
		var u: float = board.jam_ui_scale()
		var pos: Vector2 = board.get_global_transform_with_canvas() * Vector2(board.COLS * board.CELL * 0.5, board._view_top_y()) + Vector2(124, 32) * u
		var z := _launch_scale(clampf(_icon_age / 0.28, 0, 1))
		draw_circle(pos, 15 * top_unit * z, Launch.NAVY)
		if record:
			_launch_star(pos, 12 * top_unit * z, REWARD_SUN)
		else:
			draw_set_transform(pos, 0, Vector2.ONE * z)
			_launch_line(str(item.seat + 1), 0, 18, 2, 28, REWARD_SUN)
		draw_set_transform(Vector2.ZERO)
	elif not _hold_notice():
		if record:
			at.y = board.portrait_top + 72 * top_unit
			var live_floor := tr("HUD_FLOOR").format({"n": board.best_height})
			_reward_text(at, _notice_age, RECORD_NOTICE_DURATION, 0.56, item.title, live_floor, 2)
		else:
			at.y = board.portrait_top + 34 * top_unit
			_reward_text(at, _notice_age, NOTICE_DURATION, 0.5, item.title, item.sub, 0)



func _my_marker() -> void:
	var pt: Vector2 = get_global_transform_with_canvas().affine_inverse()*board.me.get_global_transform_with_canvas().origin
	var alpha := minf(1,_mark_left*4)
	var ink := Color(Launch.NAVY,alpha)
	var sun := Color(Color("ffe125"),alpha)
	draw_set_transform(pt+Vector2(0,-54+2*sin(_mark_left*8))*top_unit,0,Vector2.ONE*top_unit)
	var b := StyleBoxFlat.new()
	b.bg_color = sun
	b.border_color = ink
	b.set_border_width_all(2)
	b.set_corner_radius_all(14)
	draw_style_box(b,Rect2(-23,-15,46,29))
	draw_colored_polygon([Vector2(-10,12),Vector2(0,22),Vector2(10,12)],ink)
	draw_colored_polygon([Vector2(-9,10),Vector2(0,19),Vector2(9,10)],sun)
	draw_set_transform(pt+Vector2(0,-54+2*sin(_mark_left*8))*top_unit,0,Vector2.ONE*top_unit/3)
	Launch.label(self,tr("BATTLE_ME"),Rect2(-60,-44,120,88),48,ink,true,_launch_font)
	draw_set_transform(Vector2.ZERO)


const FinishUI := preload("res://mobile/ui/meadow_finish.gd")
var _observer_age := 0.0
var watch_bottom := 0.0

func _draw_observer(me: Player) -> void:
	var place := int(board.out_place.get(int(me.get("seat")),0))
	var alive := 0
	for c in board.cats:
		if c.alive: alive+=1
	var p := FinishUI.new(self,Vector2(get_viewport_rect().size.x/2-183*top_unit,watch_bottom-94*top_unit),top_unit)
	p.box(-13,-10,392,109,0,Color("e6f3ff"))
	p.panel(366,81,23)
	if _four_seats():
		p.box(71,11,149,30,10,Color("ffedb0"))
	p.cat(Vector2(44,36-7*sin(PI*_observer_age/0.36)),38,GameState.cat_skin(GameState.selected_cat))
	p.text("내 순위 %d위"%place if FinishUI.ko() else tr("RANK_POSITION").format({"rank":place}),76,26,140,19,FinishUI.Ink,-1)
	p.text("관전 중 · %d마리 생존"%alive if FinishUI.ko() else tr("COOP_WATCHING"),76,51,141,14,FinishUI.Muted,-1)
	p.finish()

var show_down_hint := false
const SoloPaint := preload("res://mobile/ui/meadow_finish.gd")
const Down := preload("res://mobile/coop/solo_down.gd")

func _solo_status(me: Player) -> void:
	var remaining := float(me.get("invuln"))
	if me.alive and remaining<=0: return
	var key := str(board.down_why.get(int(me.get("seat")),""))
	if not me.alive and (not show_down_hint or key.is_empty()): return
	var vp := get_viewport_rect().size
	var u := minf(vp.x/390.0,vp.y/640.0)
	if u<=0: return
	var pt: Vector2 = get_global_transform_with_canvas().affine_inverse()*me.get_global_transform_with_canvas().origin
	var p := SoloPaint.new(self,pt,u)
	var w := 82 if me.alive else 216
	var x := clampf(pt.x/u,w*0.5+5,vp.x/u-w*0.5-5)-pt.x/u-w*0.5
	var y := -87.0 if me.alive else -136.0
	if pt.y/u+y<72: y=49
	var ice := Color("80ffff")
	if me.alive:
		draw_arc(Vector2.ZERO,36,0,TAU,56,Color("24dfff44"),8,true)
		draw_arc(Vector2.ZERO,36,0,TAU,56,ice,3,true)
		p.box(x,y,w,40,14,Color("092969"),2,ice)
		p.text(("무적 %d초" if SoloPaint.ko() else "Safe %ds")%ceili(remaining),x+4,y+15,w-8,16,Color.WHITE)
		p.box(x+12,y+28,58,4,2,Color("334e94"))
		p.box(x+12,y+28,58*clampf(remaining/CoopRules.INVULN_TIME,0,1),4,2,ice)
	else:
		p.box(x,y,w,34,14,Color("081238ee"),2,Color.WHITE)
		p.text(Down.reason(self,key),x+8,y+17,w-16,16,Color.WHITE)
	p.finish()
