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


func _process(delta: float) -> void:
	for t in _toasts:
		t.t += delta
	_toasts = _toasts.filter(func(t: Dictionary) -> bool: return float(t.t) < TOAST_TIME)
	queue_redraw()


## 우물 위쪽 알림 띠 하나 (탈락 등).
func toast(text: String) -> void:
	_toasts.append({"text": text, "t": 0.0})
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
	if column:
		return Rect2(Vector2(r.end.x - CARD_PAD - CARD_VOICE + 4.0, r.position.y + CARD_PAD - 2.0), Vector2(CARD_VOICE, CARD_VOICE))
	return Rect2(Vector2(r.end.x - PAD - VOICE_ICON + 4.0, r.position.y + PAD - 4.0), Vector2(VOICE_ICON, VOICE_ICON))


func _voice_hit(i: int, n: int) -> Rect2:
	var r := slot_rect(i, n)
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


func _draw() -> void:
	if board == null:
		return
	_draw_strip()
	if floor_rect.size.x > 0.0:
		_draw_floor()
	if waiting:
		var dots := ".".repeat(1 + int(Time.get_ticks_msec() / 400) % 3)
		UiKit.text(self, tr("COOP_NET_WAIT").trim_suffix("...") + dots, center + Vector2(0.0, 40.0), 44,
				UiKit.WHITE, true, 1, size.x - 80.0)
		return
	if count > 0.0:
		var n := int(ceil(count))
		if count_word != "":
			UiKit.text(self, tr(count_word), center + Vector2(0.0, 50.0), 150, UiKit.WHITE, true, 1)
		else:
			UiKit.text(self, str(n), center + Vector2(0.0, 70.0), 220, UiKit.WHITE, true, 1)
		UiKit.text(self, tr(count_text), center + Vector2(0.0, 150.0), 44, UiKit.CREAM, true, 1)
		return
	_draw_jam_warn()
	_draw_toasts()
	var me: Player = board.me
	if me != null and not me.alive and board.playing and not board.solo:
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
	var bar = board.get("bar")
	if not (bar is Dictionary) or (bar as Dictionary).is_empty() or int(bar.s) != 0:
		return
	var vw := get_viewport_rect().size.x
	var blink := 0.5 + 0.5 * sin(float(bar.t) * TAU * 3.0)
	var top := maxf(toast_y - 140.0, 0.0)
	# 시안(2026-12-13 2차): 붉은 띠는 우물 폭 위쪽에만 — 화면 전체를 덮지 않는다
	var x0 := 0.0
	var x1 := vw
	if board is Node2D:
		var xf: Transform2D = (board as Node2D).get_global_transform_with_canvas()
		x0 = (xf * Vector2.ZERO).x
		x1 = (xf * Vector2(board.COLS * board.CELL, 0.0)).x
	for i in 12:  # 위에서 아래로 옅어지는 붉은 띠
		var a := (0.22 + 0.12 * blink) * (1.0 - float(i) / 12.0)
		draw_rect(Rect2(x0, top + i * 14.0, x1 - x0, 14.0), Color(1.0, 0.2, 0.15, a))
	var label := tr("COOP_JAM_WARN_N").format({"n": 1})  # 막대는 늘 한 줄씩 떨어진다 (coop_board._jam_start)
	var w := minf(UiKit.text_width(label, 30, true) + 110.0, vw - 80.0)
	var r := Rect2(Vector2(vw * 0.5 - w * 0.5, toast_y - 34.0), Vector2(w, 68.0))
	UiKit.round_rect(self, Rect2(r.position + Vector2(0.0, 6.0), r.size), UiKit.RED_DEEP, 34)
	UiKit.round_rect_outline(self, r, UiKit.WHITE, 34, 4, UiKit.RED.lerp(UiKit.WHITE, blink * 0.3))
	UiKit.draw_tex(self, "art_warn.png", Rect2(r.position + Vector2(16.0, 6.0), Vector2(56.0, 56.0)))
	UiKit.text(self, label, Vector2(r.position.x + 84.0, r.position.y + 45.0), 30, UiKit.RED_DEEP, true, 0, w - 100.0)


func _lives(seat: int) -> int:
	return int(board.revives[seat]) if seat >= 0 and seat < board.revives.size() else 0


func _draw_toasts() -> void:
	var rows: Array = _toasts.duplicate()
	if net_note != "":
		rows.append({"text": net_note, "t": 0.5, "stay": true})  # 사라지지 않는 띠 — 알림 띠 줄 맨 아래
	for i in rows.size():
		var t: Dictionary = rows[i]
		var a := clampf(minf(float(t.t) / 0.15, (TOAST_TIME - float(t.t)) / 0.4), 0.0, 1.0)
		if bool(t.get("stay", false)):
			a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 160.0)  # 천천히 깜빡여 '지금 상태' 임을 보인다
		# 폭은 화면 기준 — 이 Control 의 size 는 CanvasLayer 아래에서 0 으로 남을 때가 있어 띠가 왼쪽 밖으로 나갔다 (2026-12-11)
		var vw := get_viewport_rect().size.x
		var w := minf(UiKit.text_width(str(t.text), 32, true) + 64.0, vw - 80.0)
		var r := Rect2(Vector2(vw * 0.5 - w * 0.5, toast_y - 32.0 + i * 76.0), Vector2(w, 64.0))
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
		var skin_id: String = c.skin_override if c.skin_override != "" else GameState.selected_cat
		Player.paint_cat(self, face_c, face_s, 0.0, not down, false, GameState.cat_skin(skin_id))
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
	var skin_id: String = c.skin_override if c.skin_override != "" else GameState.selected_cat
	Player.paint_cat(self, face_c, CARD_FACE * 0.86, 0.0, not down, false, GameState.cat_skin(skin_id))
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
