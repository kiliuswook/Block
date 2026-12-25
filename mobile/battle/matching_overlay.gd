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
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.DIM)
	var c := card()
	var s := c.size.x / CARD_W
	draw_set_transform(c.position, 0.0, Vector2(s, s))
	UiKit.round_rect(self, Rect2(0.0, 0.0, CARD_W, CARD_H), UiKit.WHITE, 44)
	var title := tr("BATTLE_MATCHED") if _done >= 0.0 else tr("BATTLE_SEARCHING")
	if coop:
		title = tr("COOP_MATCHED") if _done >= 0.0 else tr("COOP_SEARCHING")
	var title_col := UiKit.BROWN
	var sub := tr("BATTLE_SEARCH_SUB").format({"t": Rules.clock(_t)})
	if (room_mode or _fail != "") and _done < 0.0:
		var ln := _room_lines()
		title = ln[0]
		sub = ln[1]
		title_col = ln[2]
	# 팝업 제목 한 크기 56 px (2026-12-25 UI/UX — 86 px 였다)
	UiKit.center_text(self, title, 110.0, CARD_W - 80.0, UiKit.tier(UiKit.POPUP_TITLE_PX), title_col, 40.0, true)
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
		UiKit.round_rect(self, r, UiKit.TRAY if mine else UiKit.PANEL, 30)
		var fc := Vector2(r.get_center().x, r.position.y + 106.0)
		draw_circle(fc, 88.0, UiKit.INK)
		draw_circle(fc, 82.0, Color("959595") if not p.is_empty() else Color("d8d8d8"))
		if p.is_empty():
			# 찾는 중: 점 세 개가 돈다
			for k in 3:
				var a := _t * 4.0 + k * TAU / 3.0
				draw_circle(fc + Vector2(cos(a), sin(a)) * 34.0, 10.0, UiKit.WHITE)
			UiKit.center_text(self, tr("BATTLE_SLOT_WAIT"), r.position.y + 238.0, sw - 20.0, 30, UiKit.MUTED,
					r.position.x + 10.0, true)
			continue
		Player.paint_cat(self, fc + Vector2(0.0, 10.0), 100.0, 0.0, true, false, _skin(p))
		_paint_gear(p, i, fc + Vector2(0.0, 10.0), Transform2D(0.0, Vector2(s, s), 0.0, c.position))
		var nick := str(p.get("nick", ""))
		UiKit.center_text(self, nick, r.position.y + 230.0, sw - 30.0, 32, UiKit.TEXT, r.position.x + 15.0, true)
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
func _paint_gear(p: Dictionary, seat: int, at: Vector2, base: Transform2D) -> void:
	var gear: Variant = p.get("gear")
	if gear == null:
		if bool(p.get("me", false)):
			gear = Weapons.my_gear()
		elif bool(p.get("ai", false)) and coop:
			gear = CoopRules.bot_gear("%s/%d" % [str(p.get("nick", "")), seat], int(p.get("trophy", 1000)))
	var g: Array = Weapons.parse_gear(gear)
	if g[0] == "":
		return
	Player.paint_held(self, at, 50.0, g[0], g[1], 1.0, 0.0, base, HELD_UI)
	draw_set_transform_matrix(base)


func _skin(p: Dictionary) -> Dictionary:
	var id := str(p.get("id", ""))
	if not _skins.has(id):
		var cat := str(p.get("cat", "cream"))
		_skins[id] = GameState.cat_skin(cat) if bool(p.get("me", false)) else GameState.cat_skin(cat, 0)
	return _skins[id]
