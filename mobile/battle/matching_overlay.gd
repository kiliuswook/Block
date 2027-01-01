extends Control
## 매칭 대기 화면 — 딤 + 흰 카드: "상대를 찾는 중" · 네 자리(들어온 냥이 얼굴 · 닉네임 · 트로피 · AI 표시)
## · 기다린 시간 · [취소]. matchmaker.gd 의 신호만 본다(오프라인이든 실매칭이든 같다).
## 네 자리가 차면 "대전 시작!" 을 잠깐 띄우고 대전 판(battle_main.tscn)으로 넘어간다.
## class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const ROOM := preload("res://mobile/coop/coop_room.gd")  # 서바이벌 대기룸 (2026-12-13, coop.md 6.6절)
const Weapons := preload("res://core/scripts/weapons.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const SCENE := "res://mobile/battle/battle_main.tscn"
const UiMotion := preload("res://core/scripts/ui_motion.gd")

signal closed()

const CARD_W := 900.0
const CARD_H := 1080.0  # 2026-12-05: 취소 버튼이 아래 자리 줄과 겹쳐 80 늘림

var go_scene := true  # 테스트·캡처는 끈다
var coop := false  # 협동 판 매칭 (2026-12-10) — 동료를 찾고 협동 판(coop_main.tscn)으로 간다
const COOP_SCENE := "res://mobile/coop/coop_main.tscn"
var mm: Node
var room: Node  # coop_room.gd — 서바이벌을 서버와 할 수 있으면 줄 대신 대기룸
var room_mode := false
var room_ok := -1  # 시험: 1 = 서버 없이도 대기룸(room.fake), 0 = 늘 예전 줄, -1 = 알아서
var _tick := -1  # 카운트다운 숫자가 바뀔 때마다 똑딱
var slots: Array = [{}, {}, {}, {}]
var _t := 0.0
var _done := -1.0  # 다 찬 뒤 흐른 시간 (< 0 = 아직)
var _cancel: Button
var _skins := {}
# 비공개 방 · 친구 초대 (2026-12-21, CrazyGames 판 — coop.md 6.9절, crazygames.md 14절)
var _invite: Button  # [초대 링크] — 링크를 복사한다
var _start: Button  # [시작] — 방장만
var _fail := ""  # 방을 못 만들었거나 못 들어간 까닭 ("" = 없음)
var _copied := 0.0  # "복사했다" 안내가 남은 초
var _pop := 1.0  # 열림 연출 0 → 1 (12-25 UI/UX 4차 48 — 다른 팝업과 같은 POP: 0.90배 → 1, 0.20 s)


var lobby_keys := false

func style_lobby_keys(style: Callable) -> void:
	lobby_keys = true
	var unit := card().size.x / 354.0
	for b: Button in [_cancel,_invite,_start]:
		style.call(b,b!=_cancel,unit)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	mm = MATCHMAKER.new()
	mm.name = "Matchmaker"
	add_child(mm)
	mm.slot_filled.connect(func(i: int, p: Dictionary) -> void:
		slots[i] = p
		if i > 0:
			Sfx.play("click", 1.1 + 0.1 * i))
	mm.matched.connect(_on_matched)
	room = ROOM.new()
	room.name = "Room"
	add_child(room)
	room.matched.connect(_on_matched)
	room.failed.connect(_on_room_failed)
	_cancel = Button.new()
	_cancel.text = tr("BATTLE_CANCEL")
	UiKit.btn_normal(_cancel, 36)
	_cancel.pressed.connect(func() -> void:
		Sfx.play("click")
		close())
	add_child(_cancel)
	room.join_failed.connect(_on_join_failed)
	_invite = Button.new()
	_invite.name = "Invite"
	_invite.text = tr("COOP_FRIEND_INVITE")
	UiKit.btn_normal(_invite, 34)  # 초대 = 흰 보조 (옆 [시작] 이 초록)# 12-25 3차 버튼 색 규칙 (docs/art/ui_buttons.md)
	_invite.pressed.connect(_copy_invite)
	add_child(_invite)
	_start = Button.new()
	_start.name = "HostStart"
	_start.text = tr("COOP_FRIEND_START")
	UiKit.btn_primary(_start, 36)
	_start.pressed.connect(func() -> void:
		Sfx.play("click")
		room.start())
	add_child(_start)
	_invite.visible = false
	_start.visible = false


## 친구 방 — code 가 비면 새 비공개 방을 만들고, 있으면 그 코드로 들어간다 (CrazyGames 판).
func open_friend(code := "") -> void:
	coop = true
	if not (room_ok == 1 or (room_ok < 0 and ROOM.can_use())):
		# 서버를 못 쓴다 — AI 판으로 바꾸지 않고 까닭만 보인다
		open_failed("server")
		return
	room.join_code = code
	room.make_private = code == ""
	open()


func open_failed(why: String) -> void:
	_public_room = false
	slots = [{}, {}, {}, {}]
	_t = 0.0
	_done = -1.0
	visible = true
	_cancel.visible = true
	room_mode = false
	_on_join_failed(why)


func _on_join_failed(why: String) -> void:
	_fail = why if why != "" else "server"
	_cancel.text = tr("COOP_FRIEND_CLOSE")
	Sfx.play("click", 0.8)


func _copy_invite() -> void:
	Sfx.play("click")
	var link := CrazyGames.invite_link(room.code)
	DisplayServer.clipboard_set(link)
	print("[Coop] invite link ", link)
	_copied = 2.5


func open(fake_time := Rules.MATCH_FAKE_TIME) -> void:
	slots = [{}, {}, {}, {}]
	_t = 0.0
	_done = -1.0
	visible = true
	_cancel.visible = true
	_tick = -1
	_fail = ""
	_copied = 0.0
	_pop = 1.0 if UiMotion._skip() else 0.0
	modulate.a = 1.0 if _pop >= 1.0 else 0.0
	_public_room = lobby_keys and coop and not room.make_private and room.join_code == "" and size.y>size.x
	_skins.clear()
	_people.fill("")
	_second = ""
	mm.coop = coop
	room_mode = coop and (room_ok == 1 or (room_ok < 0 and ROOM.can_use()))
	_cancel.text = tr("COOP_ROOM_LEAVE") if room_mode else tr("BATTLE_CANCEL")
	if room_mode:
		room.enter()
		return
	mm.start(fake_time)


## 대기룸 서버에 못 붙었다 — 예전처럼 AI 셋과 판 (안내 한 줄은 그대로)
func _on_room_failed() -> void:
	if not visible or not room_mode:
		return
	room_mode = false
	_cancel.text = tr("BATTLE_CANCEL")
	slots = [{}, {}, {}, {}]
	mm.force_offline = true
	mm.start()
	mm.force_offline = false
	mm.fell_back = true


func close() -> void:
	if _done>=0 and go_scene: return
	if _fail != "":
		_fail = ""
		room_mode = false
		visible = false
		closed.emit()
		return
	if room_mode:
		room.leave()  # 나가기 — 남은 사람의 AI 채우는 10초가 처음부터 (서버)
	else:
		mm.cancel()
	visible = false
	closed.emit()


func _on_matched(setup: Dictionary) -> void:
	if not visible or _done>=0: return
	if _public_room and room_mode and slots.has({}) and setup.get("players",[]).size()==4:
		slots = setup.players.duplicate(true)
	_done = 0.0
	_cancel.visible = false
	if coop:
		Bm.use_play(Bm.PLAY_MULTI)  # 서바이벌 하루 판 수 — 판이 잡힌 이 순간 한 판 (2026-12-13, play_limit.md)
	Sfx.play("record", 1.1)
	if not go_scene:
		return
	var tw := create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void:
		if coop:
			if _public_room: _hold_roster()
			Engine.set_meta("coop_setup", setup)
			preload("res://core/scripts/scene_fade.gd").go(get_tree(), COOP_SCENE)  # 짧은 페이드 (12-25 UI/UX 3차)
		else:
			Engine.set_meta("battle_setup", setup)
			preload("res://core/scripts/scene_fade.gd").go(get_tree(), SCENE))


func card() -> Rect2:
	# PC 가로(2026-12-16): 위 지갑 줄(약 120px)을 피해 그 아래에 카드를 둔다 (play_pc.md 11절)
	var top := 130.0 if size.x > size.y else 0.0
	var s := minf(1.0, minf((size.x - 60.0) / CARD_W, (size.y - top - 120.0) / CARD_H))
	if _pop < 1.0:  # 가운데를 축으로 0.90 → 1 (TRANS_BACK 처럼 살짝 넘쳤다 돌아옴)
		var u := _pop - 1.0
		s *= lerpf(UiMotion.POP_FROM, 1.0, 1.0 + 2.70158 * u * u * u + 1.70158 * u * u)
	return Rect2((size.x - CARD_W * s) / 2.0, top + (size.y - top - CARD_H * s) / 2.0, CARD_W * s, CARD_H * s)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _pop < 1.0:
		_pop = minf(_pop + delta / UiMotion.POP_IN, 1.0)
		modulate.a = clampf(_pop / 0.6, 0.0, 1.0)
		queue_redraw()
	if _done >= 0.0:
		_done += delta
	var c := card()
	var s := c.size.x / CARD_W
	_copied = maxf(_copied - delta, 0.0)
	var friend: bool = room_mode and room.private and _done < 0.0 and _fail == ""
	_invite.visible = friend
	_start.visible = friend and room.is_host() and str(room.state) == "open"
	_cancel.size = Vector2(360.0, 120.0) * s
	_cancel.position = Vector2(c.get_center().x - _cancel.size.x / 2.0, c.end.y - 150.0 * s)
	if lobby_keys and not friend:
		var unit := c.size.x/354.0
		_cancel.size = Vector2(318,55)*unit
		_cancel.position = c.position+Vector2(18*unit,c.size.y-80*unit)
	if friend:  # [나가기][초대 링크]([시작]) 한 줄 — 카드 안 여백 40, 버튼 사이 24
		var n := 3 if _start.visible else 2
		var bw := (CARD_W - 80.0 - 24.0 * (n - 1)) / n
		var bs := Vector2(bw, 120.0) * s
		var y := c.end.y - 150.0 * s
		var row: Array = [_cancel, _invite, _start] if n == 3 else [_cancel, _invite]
		for k in n:
			var b: Button = row[k]
			b.size = bs
			b.position = Vector2(c.position.x + (40.0 + k * (bw + 24.0)) * s, y)
	if room_mode and _done < 0.0:
		_room_slots()
		if room.state == "count":
			var n := int(ceil(room.start_left))
			if n != _tick and n > 0:
				Sfx.play("click", 1.0 + 0.08 * (5 - n))
			_tick = n
	if _public_room:
		if room_mode and room.state=="" and _done<0:
			slots[0] = {"id":"preview","nick":GameState.nickname,"cat":GameState.selected_cat,"me":true,"preview":true}
		_update_room()
	queue_redraw()


## 방 → 네 자리 그림값 (사람 · 빈자리 AI · 빈자리)
func _room_slots() -> void:
	for s in 4:
		var m: Dictionary = room.member_at(s)
		if not m.is_empty():
			var me: bool = s == room.seat
			slots[s] = {"id": str(m.get("id", "")), "nick": GameState.nickname if me else str(m.get("name", "")),
					"cat": GameState.selected_cat if me else str(m.get("cat", "cream")),
					"gear": Weapons.my_gear() if me else str(m.get("gear", "")) if m.get("gear") != null else "",
					"trophy": int(m.get("trophy", 0)), "ai": false, "me": me, "in_game": bool(m.get("in_game", false))}
		elif room.bots.has(s):
			slots[s] = room.bots[s]
		else:
			slots[s] = {}


## 대기룸 제목·부제
func _room_lines() -> Array:
	if _fail != "":
		var why := {"not_found": "COOP_FRIEND_NOT_FOUND", "full": "COOP_FRIEND_FULL",
				"version": "COOP_FRIEND_VERSION"}.get(_fail, "COOP_FRIEND_SERVER") as String
		return [tr("COOP_FRIEND_FAIL"), tr(why), UiKit.ORANGE_DEEP]
	if room.private and str(room.state) == "open":
		var sub := tr("COOP_FRIEND_HOST_SUB") if room.is_host() else tr("COOP_FRIEND_WAIT_HOST")
		if _copied > 0.0:
			sub = tr("COOP_FRIEND_COPIED")
		return [tr("COOP_FRIEND_TITLE") + "  ·  " + tr("COOP_FRIEND_CODE").format({"c": room.code}), sub, UiKit.BROWN]
	match str(room.state):
		"count":
			var n := maxi(int(ceil(room.start_left)), 1)
			return [tr("COOP_ROOM_COUNT").format({"n": n}),
					tr("COOP_ROOM_BOTS") if not room.bots.is_empty() else tr("COOP_ROOM_FULL"), UiKit.ORANGE_DEEP]
		"open":
			return [tr("COOP_ROOM_TITLE"),
					tr("COOP_ROOM_FILL").format({"n": maxi(int(ceil(room.fill_left)), 0)}), UiKit.BROWN]
		"play":
			return [tr("COOP_ROOM_TITLE"), tr("COOP_ROOM_WAIT_GAME"), UiKit.BROWN]
	return [tr("COOP_ROOM_TITLE"), tr("COOP_ROOM_ENTER"), UiKit.BROWN]


func _draw() -> void:
	if _public_room:
		_draw_room()
		return
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.DIM)
	var c := card()
	var s := c.size.x / CARD_W
	draw_set_transform(c.position, 0.0, Vector2(s, s))
	if lobby_keys:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color.WHITE
		panel.border_color = Color("071043")
		panel.set_border_width_all(7)
		panel.set_corner_radius_all(65)
		draw_style_box(panel,Rect2(0,0,CARD_W,CARD_H))
	else:
		UiKit.round_rect(self, Rect2(0.0, 0.0, CARD_W, CARD_H), UiKit.WHITE, 44)
	var title := tr("BATTLE_MATCHED") if _done >= 0.0 else tr("BATTLE_SEARCHING")
	if coop:
		title = tr("COOP_MATCHED") if _done >= 0.0 else tr("COOP_SEARCHING")
	var title_col := Color("091445") if lobby_keys else UiKit.BROWN
	var sub := tr("BATTLE_SEARCH_SUB").format({"t": Rules.clock(_t)})
	if (room_mode or _fail != "") and _done < 0.0:
		var ln := _room_lines()
		title = ln[0]
		sub = ln[1]
		title_col = ln[2]
	UiKit.center_text(self, title, 110.0, CARD_W - 80.0, 50 if lobby_keys else 60, title_col, 40.0, true)
	var sub_col := UiKit.MUTED
	if mm.fell_back:
		# 서버에 못 붙어 AI 와 시작한다 (2026-12-11, coop.md 6.5절) — 같은 줄·같은 크기
		sub = tr("MATCH_OFFLINE_NOTE")
		sub_col = UiKit.ORANGE_DEEP
	UiKit.center_text(self, sub, 168.0, CARD_W - 80.0, 30, sub_col, 40.0, true)
	# 네 자리 — 2 × 2
	var sw := (CARD_W - 120.0) / 2.0
	var sh := 300.0
	for i in 4:
		var r := Rect2(40.0 + (i % 2) * (sw + 40.0), 220.0 + (i / 2) * (sh + 30.0), sw, sh)
		var p: Dictionary = slots[i]
		var mine := bool(p.get("me", false))
		UiKit.round_rect(self, r, (Color("fff3ad") if mine else Color("fff2e0")) if lobby_keys else (UiKit.TRAY if mine else UiKit.PANEL), 30)
		var fc := Vector2(r.get_center().x, r.position.y + 106.0)
		draw_circle(fc, 88.0, UiKit.INK)
		draw_circle(fc, 82.0, Color("959595") if not p.is_empty() else (Color("ffca9e") if lobby_keys else Color("d8d8d8")))
		if p.is_empty():
			# 찾는 중: 점 세 개가 돈다
			for k in 3:
				var a := _t * 4.0 + k * TAU / 3.0
				draw_circle(fc + Vector2(cos(a), sin(a)) * 34.0, 10.0, Color("091445") if lobby_keys else UiKit.WHITE)
			UiKit.center_text(self, tr("BATTLE_SLOT_WAIT"), r.position.y + 238.0, sw - 20.0, 30, UiKit.MUTED,
					r.position.x + 10.0, true)
			continue
		Player.paint_cat(self, fc + Vector2(0.0, 10.0), 100.0, 0.0, true, false, _skin(p))
		_paint_gear(p, i, fc + Vector2(0.0, 10.0), Transform2D(0.0, Vector2(s, s), 0.0, c.position))
		var nick := str(p.get("nick", ""))
		UiKit.center_text(self, nick, r.position.y + 230.0, sw - 30.0, 32, Color("091445") if lobby_keys else UiKit.TEXT, r.position.x + 15.0, true)
		var tr_n := int(p.get("trophy", 0))
		var tl := tr("BATTLE_TROPHY_N").format({"n": UiKit.commas(tr_n)})
		# 등급 그림(A안 트로피 컵, 2026-12-05) 40 px 을 점수 글자 왼쪽에 붙여 한 줄로 가운데 둔다
		var tex := UiKit.tex(Rules.tier_image(Rules.tier_index(tr_n)))
		var ic := 40.0 if tex != null else 0.0
		var tw := minf(UiKit.text_width(tl, 26, true),
				sw - 40.0 - ic)
		var lx := r.get_center().x - (tw + ic + 6.0) / 2.0
		if tex != null:
			draw_texture_rect(tex, Rect2(lx, r.position.y + 242.0, ic, ic), false)
		UiKit.text(self, tl, Vector2(lx + ic + 6.0, r.position.y + 274.0), 26, UiKit.MUTED, true, 0, tw + 2.0)
		if bool(p.get("ai", false)):
			UiKit.pill(self, "AI", r.position + Vector2(sw - 78.0, 16.0), 38.0, 24, UiKit.WHITE, UiKit.PURPLE,
					true, 12.0)
		if bool(p.get("in_game", false)) and not mine:
			UiKit.pill(self, tr("COOP_ROOM_INGAME"), r.position + Vector2(sw - 150.0, 16.0), 38.0, 24, UiKit.WHITE,
					UiKit.ORANGE_DEEP, true, 12.0)
		if mine:
			UiKit.pill(self, tr("BATTLE_ME"), r.position + Vector2(16.0, 16.0), 38.0, 24, UiKit.TEXT,
					UiKit.YELLOW, true, 12.0)
	draw_set_transform(Vector2.ZERO)


## 자리 냥이가 든 장비 (2026-12-14 원더 "대기실, 플레이 등에서 다른 유저의 장비 아이템도 모습에 보이도록") —
## 판 위 냥이와 같은 자세(Player.paint_held), 단계 그림 그대로. 대기룸 = 서버 members[].gear · AI = 판 씨앗으로 정한 값.
## 값이 없으면 나는 지금 장비, AI 는 이름으로 정한 값(coop_board 와 같은 key), 다른 사람은 맨손.
const HELD_UI := 1.1  # 몸 크기 대비 — 판(1.5)보다 줄여 자리 카드 안에 들게
func _seat_gear(p: Dictionary, seat: int) -> Array:
	var gear: Variant = p.get("gear")
	if gear == null:
		if bool(p.get("me", false)):
			gear = Weapons.my_gear()
		elif bool(p.get("ai", false)) and coop:
			gear = CoopRules.bot_gear("%s/%d" % [str(p.get("nick", "")), seat], int(p.get("trophy", 1000)))
	return Weapons.parse_gear(gear)

func _paint_gear(p: Dictionary, seat: int, at: Vector2, base: Transform2D) -> void:
	var g := _seat_gear(p,seat)
	if g[0] == "":
		return
	Player.paint_held(self, at, 50.0, g[0], g[1], 1.0, 0.0, base, HELD_UI)
	draw_set_transform_matrix(base)


func _skin(p: Dictionary) -> Dictionary:
	var id := str(p.get("id", ""))+":"+str(p.get("cat",""))+":"+str(p.get("me",false))
	if not _skins.has(id):
		var cat := str(p.get("cat", "cream"))
		_skins[id] = GameState.cat_skin(cat) if bool(p.get("me", false)) else GameState.cat_skin(cat, 0)
	return _skins[id]

const Meadow := preload("res://core/scripts/meadow_ui.gd")
const ISLAND := preload("res://mobile/ui/meadow_island.svg")
const INK := Color("091445")
const SUN := Color("ffe125")
const BLUE := Color("395c91")
var _public_room := false
var _people := ["","","",""]
var _arrival := [0.0,0.0,0.0,0.0]
var _joined_count := [0,0,0,0]
var _second := ""
var _beat := 0.0
var _copy_font: FontVariation = Meadow.FONT.duplicate()
var _button_unit := 0.0

func _ko() -> bool:
	return TranslationServer.get_locale().begins_with("ko")

func _unit_room() -> float:
	return minf(size.x/390.0,size.y/530.0)

func _update_room() -> void:
	var u := _unit_room()
	if _button_unit != u:
		_button_unit = u
		_copy_font.variation_embolden = 0.24
		_cancel.add_theme_font_override("font", _copy_font)
		_cancel.add_theme_font_size_override("font_size",roundi(19*u))
		_cancel.add_theme_constant_override("outline_size",0)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var sb := StyleBoxFlat.new()
			var down: bool = state.contains("pressed")
			sb.bg_color = Color("e9f5ff") if down else Color.WHITE
			sb.border_color = INK
			sb.set_border_width_all(roundi(2*u))
			sb.set_corner_radius_all(roundi(15*u))
			sb.shadow_color = INK
			sb.shadow_size = 0
			sb.shadow_offset = Vector2(0,0 if down else 2)*u
			if not down:
				sb.border_width_bottom += roundi(3*u)
				sb.border_color = INK
				sb.border_blend = false
			_cancel.add_theme_stylebox_override(state,sb)
	_cancel.text = "매칭 취소" if _ko() else tr("BATTLE_CANCEL")
	_cancel.size = Vector2(318,55)*u
	_cancel.position = size*0.5 + Vector2(-159,173)*u
	var delay := 0.0
	var filled := 0
	for p: Dictionary in slots:
		if not p.is_empty():
			filled += 1
	var arrivals := []
	for i in 4:
		var p: Dictionary = slots[i]
		var key := "" if p.is_empty() else ("self" if p.get("me",false) else str(p.get("id",""))+"#"+str(p.get("nick","")))
		if key != _people[i]:
			_people[i] = key
			if key != "":
				_arrival[i] = _t+delay
				arrivals.append(i)
				delay += 0.075
	# Seats can fill out of order. The meter counts players, not seat indices.
	for j in arrivals.size():
		_joined_count[arrivals[j]] = filled-arrivals.size()+j+1
	var tick := str(room.state)+str(ceili(_remaining())) if room_mode else ""
	if tick != _second:
		_second = tick
		_beat = _t

func _remaining() -> float:
	if room_mode:
		if room.state == "open": return room.fill_left
		if room.state == "count": return room.start_left
	return -1.0

func _box(r: Rect2,col: Color,radius: int,border := 0,line := INK) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(radius)
	b.border_color = line
	b.set_border_width_all(border)
	draw_style_box(b,r)

func _label(t: String,x: float,y: float,w: float,px: float,col := INK) -> void:
	var xf := _xf
	draw_set_transform_matrix(xf.scaled_local(Vector2.ONE/3.0))
	Meadow.label(self,t,Rect2((x-w/2)*3,y*3-45,w*3,90),px*3,col,true,_copy_font)
	draw_set_transform_matrix(xf)

var _xf := Transform2D.IDENTITY
func _draw_room() -> void:
	var u := _unit_room()
	draw_rect(Rect2(Vector2.ZERO,size),Color("05133bad"))
	_xf = Transform2D(0,Vector2.ONE*u,0,size/2-Vector2(177,251)*u)
	draw_set_transform_matrix(_xf)
	_box(Rect2(0,5,354,502),INK,28)
	_box(Rect2(0,0,354,502),Color("bbe3ff"),28,3)
	_box(Rect2(3,3,348,489),Color.WHITE,25)
	_box(Rect2(18,20,318,88),Color("057aff"),17)
	for j in 88:
		var dy := maxf(0,absf(j-43.5)-27)
		var dx := 17-sqrt(289-dy*dy)
		draw_line(Vector2(18+dx,20.5+j),Vector2(336-dx,20.5+j),Color("005aff").lerp(Color("21cfff"),j/88.0),1.1)
	for x in [18,336]:
		for j in 33:
			var d := maxf(0,j-16)
			var a := 17-sqrt(289-d*d)
			var width := sqrt(43*43-(43-j)*(43-j))
			var side := 1 if x==18 else -1
			draw_line(Vector2(x+side*a,75.5+j),Vector2(x+side*width,75.5+j),Color("e7f8ff"),1.1)
	_box(Rect2(96,31,229,65),Color.WHITE,15)
	var filled := 0
	var bots := 0
	for p in slots:
		if not p.is_empty(): filled += 1
		if p.get("ai",false): bots += 1
	var done := _done>=0
	var sec := _remaining()
	var count: bool = room_mode and room.state=="count"
	var msg := "대기실 입장 중"
	var detail := "내 냥이를 확인하고 있어요"
	if done:
		msg = "모두 모였다냥!"
		detail = "잠시 후 게임이 시작돼요"
	elif not room_mode:
		msg = "AI 냥이 합류 중" if mm.fell_back or mm.force_offline else "매칭 중"
		detail = "AI 냥이와 함께해요" if mm.fell_back or mm.force_offline else "함께할 냥이를 찾고 있어요"
	elif count:
		msg = "게임 시작까지"
		detail = "AI 냥이 %d마리와 함께해요"%bots if bots>0 else "네 마리 모두 준비됐어요"
	elif room.state=="open":
		msg = "AI 합류까지"
		detail = "빈자리는 AI 냥이가 채워요"
	elif room.state=="play":
		msg = "이전 경기 진행 중"
		detail = tr("COOP_ROOM_WAIT_GAME")
	if not _ko():
		var lines := _room_lines() if room_mode else [tr("COOP_SEARCHING"),tr("MATCH_OFFLINE_NOTE")]
		msg = tr("COOP_MATCHED") if done else lines[0]
		detail = "" if done else lines[1]
	_label(msg,210,53,218,22)
	_label(detail,210,79,218,15,BLUE)
	var at := Vector2(58,63)
	var pulse := 1.0+0.055*sin(PI*clampf((_t-_beat)/0.22,0,1))
	var check := 0.0
	if done and not UiMotion._skip():
		check = sin(PI*clampf(_done/0.24,0,1))
		pulse = 1.0+0.12*check
	draw_circle(at+Vector2(0,3),29.5*pulse,INK)
	draw_circle(at,29.5*pulse,INK)
	draw_circle(at,27*pulse,Color("cce9ff"))
	var frac := 1.0 if done or sec<0 else clampf(sec/(5 if count else 10),0,1)
	if frac>0: draw_arc(at,24*pulse,-PI/2,TAU*frac-PI/2,64,SUN,6*pulse,true)
	draw_circle(at,22*pulse,INK)
	draw_circle(at,20.5*pulse,Color.WHITE)
	if done:
		draw_polyline([at+Vector2(-10,0)*pulse,at+Vector2(-3,7)*pulse,at+Vector2(11,-8)*pulse],INK,4*pulse,true)
		if check>0:
			draw_circle(at,32*pulse,Color("fff79c",check),false,2,true)
	else:
		_label("···" if sec<0 else str(maxi(0,ceili(sec)))+("초" if _ko() else "s"),58,63,39,19*pulse)
	_label("참가 인원" if _ko() else "Players",52,133,68,17)
	_label("%d / 4"%filled,121,133,62,18,Color("005aff"))
	for i in 4:
		_box(Rect2(223+i*29,127,25,11), (SUN if i==0 else Color("39dfff")) if i<filled else Color("e7f3ff"),6,1,INK if i<filled else Color("aac7e2"))
	var base := _xf
	for i in 4:
		var origin := Vector2(18+164*(i%2),154+130*floori(i/2.0))
		var f := clampf((_t-float(_arrival[i]))/0.27,0,1)
		var z := 1.0 if slots[i].is_empty() else 1.0-0.17*pow(1-f,2)*cos(PI*1.6*f)
		_xf = base.translated_local(origin+Vector2(77,60)*(1-z)).scaled_local(Vector2.ONE*z)
		draw_set_transform_matrix(_xf)
		_draw_seat(i,slots[i] if f>0 else {})
	_xf = base
	draw_set_transform_matrix(base)
	if not done and not UiMotion._skip():
		_join_effects(filled)
	if not done and not _cancel.button_pressed:
		_box(Rect2(18,428,318,54),INK,15)
	if done:
		_box(Rect2(18,424,318,55),Color("e3f5ff"),15)
		_label("게임으로 이동 중" if _ko() else tr("COOP_MATCHED"),177,452,300,20,BLUE)
	draw_set_transform(Vector2.ZERO)

func _join_effects(filled: int) -> void:
	var peak := 0.0
	for i in 4:
		var age := _t-float(_arrival[i])
		if age<=0 or age>=0.32 or slots[i].is_empty() or slots[i].get("me",false):
			continue
		var strength := sin(PI*age/0.32)
		peak = maxf(peak,strength)
		var meter := mini(filled,int(_joined_count[i]))-1
		_box(Rect2(222+meter*29,125,27,15),Color.TRANSPARENT,7,2,Color("ffab0a",strength))
		var center := Vector2(95+164*(i%2),214+130*floori(i/2.0))
		var k := 1.0-pow(1.0-minf(age/0.185,1.0),3)
		var half := Vector2(77,60)*k
		_box(Rect2(center-half,half*2),Color.TRANSPARENT,16,3,Color("00bdd8",strength))
		for j in 5:
			var ray := Vector2.RIGHT.rotated(TAU*j/5+0.22)
			var pos := center+Vector2(0,-26)+ray*Vector2(42,32)*k
			var points := PackedVector2Array()
			for v in 8:
				points.append(pos+Vector2.RIGHT.rotated(v*PI/4)*strength*(6 if v%2==0 else 2))
			draw_colored_polygon(points,SUN if j%2 else Color("69edff"))
			points.append(points[0])
			draw_polyline(points,INK,1.0,true)
	if peak>0:
		_box(Rect2(96,120,50,26),Color.TRANSPARENT,12,2,Color("00bdd8",peak))

func _draw_seat(i: int,p: Dictionary) -> void:
	var r := Rect2(0,0,154,119)
	if p.is_empty():
		_box(r,Color("f2f8ff"),16)
		var prev := Vector2.ZERO
		for j in 4:
			var c: Vector2 = [Vector2(138,16),Vector2(138,103),Vector2(16,103),Vector2(16,16)][j]
			for k in 9:
				var pt := c+Vector2.from_angle((j-1+k/8.0)*PI/2)*15
				if k>0 and k%4 in [1,2]: draw_line(prev,pt,Color("9cbbdb"),1.8,true)
				prev = pt
		for x in [1,153]: draw_dashed_line(Vector2(x,16),Vector2(x,103),Color("9cbbdb"),1.8,5)
		for y in [1,118]: draw_dashed_line(Vector2(16,y),Vector2(138,y),Color("9cbbdb"),1.8,5)
		var wave := sin(_t*4+i*1.4)
		var paw := Color("a3c8f1")
		paw.a = 0.6+0.2*wave
		var foot := Vector2(77,43+3*wave)
		_box(Rect2(foot-Vector2(11,8),Vector2(22,16)),paw,8)
		for v in [Vector2(-15,-9),Vector2(-6,-17),Vector2(6,-17),Vector2(15,-9)]:
			_box(Rect2(foot+v-Vector2(4,5),Vector2(8,10)),paw,4)
		_label("찾는 중" if _ko() else tr("BATTLE_SEARCHING"),77,79,135,16,BLUE)
		return
	var mine := bool(p.get("me",false))
	var ai := bool(p.get("ai",false))
	_box(Rect2(0,3,154,119),Color("ffd65b" if mine else "bad8ff"),16)
	_box(r,Color("fff5bb" if mine else "edf7ff"),16,2)
	if mine or ai:
		_box(Rect2(9,9,27,20),SUN if mine else Color("8051df"),10)
		_label(tr("BATTLE_ME") if mine else "AI",22,19,25,14,INK if mine else Color.WHITE)
	elif p.get("in_game",false):
		_label(tr("COOP_ROOM_INGAME"),28,19,50,12,BLUE)
	draw_texture_rect(ISLAND,Rect2(50,46,54,27),false)
	var jump := 5*sin(PI*clampf(_done/0.38,0,1))
	Player.paint_cat(self,Vector2(77,31-jump),34,0,true,false,_skin(p))
	draw_set_transform_matrix(_xf)
	var g := _seat_gear(p,i)
	if g[0]!="":
		var tex := Weapons.icon_tex(g[0],g[1])
		if tex:
			_box(Rect2(110,31,35,35),Color.WHITE,11,1,Color("99c6ff"))
			draw_texture_rect(tex,Rect2(114,35,27,27),false)
	_label(str(p.get("nick","")),77,84,140,17)
	if p.get("preview",false):
		_label("선택한 냥이" if _ko() else tr("BATTLE_ME"),77,103,136,14,BLUE)
	else:
		var score := int(p.get("trophy",0))
		var title := "평점 "+UiKit.commas(score) if _ko() else tr("BATTLE_TROPHY_N").format({"n":UiKit.commas(score)})
		var w := minf(109,Meadow.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,42).x/3.0+2)
		var tier := UiKit.tex(Rules.tier_image(Rules.tier_index(score)))
		if tier: draw_texture_rect(tier,Rect2(67-w/2,95,16,16),false)
		_label(title,87,103,w,14,BLUE)

func _hold_roster() -> void:
	var tree := get_tree()
	var still := get_viewport().get_texture().get_image()
	if still == null or still.is_empty(): return
	var layer := CanvasLayer.new()
	layer.layer = 100
	tree.root.add_child(layer)
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(still)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tree.scene_changed.connect(layer.queue_free,CONNECT_ONE_SHOT)
	tree.create_timer(3).timeout.connect(layer.queue_free,CONNECT_ONE_SHOT)


