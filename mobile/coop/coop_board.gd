extends EscapeBoard
## 협동 판 — 한 무한의 계단 우물에 냥이 여럿 (docs/systems/coop.md).
## 판(블록·용암·폭탄)은 혼자 하는 무한과 같다. 다른 점:
##  - 냥이가 여럿이다(cats, 자리 순서). 내 냥이는 원래의 $Player 다(스크립트만 coop_cat.gd).
##  - 판의 기준은 "선두"(살아 있는 냥이 중 가장 높은 냥이)다 — 블록이 나오는 줄, 화면 위 넘침,
##    용암이 따라붙는 거리, 층수 기록. 카메라만 내 냥이(쓰러졌으면 보는 동료)를 따라간다.
##  - 쓰러지면 그 냥이만 빠지고 REVIVE_TIME 뒤 선두 곁에서 부활한다(INVULN_TIME 무적). 부활은 MAX_REVIVES 번까지 —
##    그다음 쓰러지면 탈락하고 그때 남은 인원이 그 냥이의 순위다(out_place). 탈락하지 않은 냥이가 1마리만
##    남거나, 살아 있는 냥이가 0이 되는 순간 판이 끝난다(EventBus.game_over). (2026-12-09 원더)
## 판 코드(escape_board)는 player 하나만 다루므로, 냥이마다 따로 봐야 하는 판정
## (깔림·격자에 묻힘·용암)은 player 를 그 냥이로 잠깐 바꿔 끼워 원래 함수를 그대로 돌린다(_swap).

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CAT := preload("res://mobile/coop/coop_cat.gd")

signal cat_down(seat: int)
signal cat_up(seat: int)
## 온라인 판에서 따라가는 기기의 내 냥이가 판을 건드렸다 (블록 깨기·밀기) — coop_online 이 방장에게 보낸다.
signal net_request(e: Dictionary)

## 온라인 판 역할 (2026-12-10, docs/systems/coop.md 6절): 0 혼자(오프라인) · 1 방장(판을 굴리고 기록을 보낸다) ·
## 2 따라감(판은 꼭두각시 — 방장 기록을 받아 그리고, 내 냥이 몸만 여기서 움직인다).
const NET_OFF := 0
const NET_HOST := 1
const NET_FOLLOW := 2
var net_role := NET_OFF

var cats: Array = []  # 자리 순서 (coop_cat)
var me: Player  # 내 냥이 ($Player) — player 는 판정 동안 다른 냥이로 바뀔 수 있다
var watch := -1  # 내가 쓰러졌을 때 보는 동료 자리 (-1 = 선두)
var downs := 0  # 이 판에서 쓰러진 횟수 (모두 합)
var revives: Array = []  # 자리마다 남은 부활 횟수
var out_place := {}  # 탈락한 자리 → 판 순위 (먼저 탈락할수록 아래)
var trace := false  # 시험: 쓰러질 때마다 한 줄 찍는다
var _swap := 0  # >0 = 지금 player 가 판정 대상 냥이로 바뀌어 있다
var _top_force := NAN  # 폭탄 예고를 선두 화면 위에서 떨어뜨릴 때 쓴다


## 판을 열기 전에 자리를 깐다. players[i] = {nick, cat, ai, me}.
func setup_team(players: Array) -> void:
	for c in cats:
		if c != player and is_instance_valid(c):
			c.queue_free()
	cats.clear()
	me = player
	var my_seat := 0
	for i in players.size():
		if bool((players[i] as Dictionary).get("me", false)):
			my_seat = i
	for i in players.size():
		var p: Dictionary = players[i]
		var c: Player
		if i == my_seat:
			c = player
		else:
			c = CAT.new()
			c.name = "Mate%d" % i
			add_child(c)
			move_child(c, player.get_index())  # 동료는 내 냥이 뒤에 그린다
		c.set("seat", i)
		c.set("nick", str(p.get("nick", "")))
		c.set("mine", i == my_seat)
		c.set("ai", bool(p.get("ai", false)))
		c.skin_override = str(p.get("cat", "")) if i != my_seat else ""
		cats.append(c)


func start_game() -> void:
	downs = 0
	watch = -1
	out_place.clear()
	revives.clear()
	for i in cats.size():
		revives.append(CoopRules.MAX_REVIVES)
	super()
	var base := _spawn_point()
	var n := cats.size()
	for i in n:
		var c: Player = cats[i]
		# 출발 바닥 위에 고르게 벌려 세운다 (가운데 자리는 내 냥이 몫)
		var x := (float(i) + 0.5) / float(n) * COLS * CELL
		if c == me:
			x = base.x
		c.respawn(Vector2(x, base.y))
		c.visible = true
		c.set("invuln", 0.0)
		c.set("revive_left", 0.0)
		c.set("out", false)


## 탈락하지 않은 냥이 수 (쓰러져 부활을 기다리는 냥이 포함).
func standing_count() -> int:
	return cats.size() - out_place.size()


## 기록(리플레이)은 남기지 않는다 — 협동 판은 냥이가 여럿이라 혼자 판 기록 틀에 맞지 않는다.
func _record_best() -> int:
	return CoopRules.best()


func _rec_begin() -> void:
	if net_role == NET_HOST:
		super()  # 온라인 방장: 판 기록이 곧 동료에게 보내는 판 흐름이다 (coop_online._stream)
		return
	var was := puppet
	puppet = true
	super()
	puppet = was


# --- 냥이들 ----------------------------------------------------------------


func alive_count() -> int:
	var n := 0
	for c: Player in cats:
		if c.alive:
			n += 1
	return n


## 선두 — 살아 있는 냥이 중 가장 높은(발이 위인) 냥이. 모두 쓰러졌으면 null.
func leader() -> Player:
	var best: Player = null
	for c: Player in cats:
		if c.alive and (best == null or c.position.y < best.position.y):
			best = c
	return best


## 카메라가 따라갈 냥이: 내가 살아 있으면 나, 아니면 보는 동료(없으면 선두).
func view_cat() -> Player:
	if me != null and me.alive:
		return me
	if watch >= 0 and watch < cats.size() and (cats[watch] as Player).alive:
		return cats[watch]
	var lead := leader()
	return lead if lead != null else me


## 쓰러진 냥이를 그 자리에서 뺀다 (깔림·용암·폭탄). 모두 쓰러지면 판이 끝난다.
func _kill_cat(c: Player, force := false) -> void:
	if not c.alive or net_role == NET_FOLLOW:
		return  # 따라가는 기기는 쓰러짐을 정하지 않는다 — 방장의 "dn" 을 받아 net_down
	if float(c.get("invuln")) > 0.0 and not force:
		return
	c.die()
	downs += 1
	var seat := int(c.get("seat"))
	if seat >= 0 and seat < revives.size() and int(revives[seat]) > 0:
		revives[seat] = int(revives[seat]) - 1
		c.set("revive_left", CoopRules.REVIVE_TIME)
	else:
		# 부활을 다 썼다 — 탈락. 순위 = 그때 남아 있던 인원(자기 포함)
		out_place[seat] = standing_count()
		c.set("out", true)
		c.set("revive_left", INF)
	_spawn_dust(c.position, 12, 1.0)
	_spawn_shards(c.position, Color("f4e3c8"), 6, 1.0)
	_down_fx(c)
	cat_down.emit(int(c.get("seat")))
	if trace:
		print("   [coop] t=%.1f seat %d down at y=%.0f lava=%.0f floor=%d" % [run_time, int(c.get("seat")),
				c.position.y, lava_y, best_height])
	if alive_count() == 0 or standing_count() <= 1:
		_team_over()


func _team_over() -> void:
	if not playing:
		return
	playing = false
	EventBus.game_over.emit()
	queue_redraw()


func _revive_cat(c: Player) -> void:
	var lead := leader()
	if lead == null:
		return
	c.respawn(lead.position + Vector2(0.0, -CELL * 0.25))
	c.visible = true
	c.velocity.y = CoopRules.REVIVE_POP
	c.set("invuln", CoopRules.INVULN_TIME)
	c.set("revive_left", 0.0)
	var keep := player
	player = c
	_swap += 1
	_shove_player_out_of_grid()
	_swap -= 1
	player = keep
	_up_fx(c)
	cat_up.emit(int(c.get("seat")))


func _tick_revives(delta: float) -> void:
	if net_role == NET_FOLLOW:
		return
	for c: Player in cats:
		if not c.alive and not bool(c.get("out")):
			var left := float(c.get("revive_left")) - delta
			c.set("revive_left", left)
			if left <= 0.0:
				_revive_cat(c)


# --- 판정: player 하나짜리 원래 함수를 냥이마다 돌린다 ------------------------


## 판 전체에 걸린 쓰러짐(블록이 나올 자리가 막힘·화면 위로 넘침)이면 모두,
## 냥이 하나를 보던 중(_swap)이면 그 냥이만.
func _kill_player() -> void:
	if _swap > 0:
		_kill_cat(player)
		return
	if trace:
		print("   [coop] 판 전체 쓰러짐 (블록 아웃·넘침)")
		print_stack()
		var tops := []
		for x in COLS:
			var top := rows
			for c: Vector2i in grid:
				if c.x == x:
					top = mini(top, c.y)
			tops.append(top)
		print("   piece %s pos=%s spawn_row=%d tops=%s loose=%d lead_y=%.0f" % [piece_type, piece_pos,
				_spawn_row(), tops, loose.size(), leader().position.y if leader() else -1.0])
	for c: Player in cats.duplicate():
		if c.alive:
			_kill_cat(c, true)


func _resolve_overlap_cells(piece_cells: Array) -> bool:
	if _swap > 0:
		return super(piece_cells)
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive and playing:
			player = c
			super(piece_cells)
	_swap -= 1
	player = keep
	return not playing


func _free_player_from_grid() -> bool:
	if _swap > 0:
		return super()
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive and playing:
			player = c
			super()
	_swap -= 1
	player = keep
	return playing


func _shove_player_out_of_grid() -> bool:
	if _swap > 0:
		return super()
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive:
			player = c
			super()
	_swap -= 1
	player = keep
	return true


# --- 선두 기준 ---------------------------------------------------------------


## 선두를 따라가는 카메라가 있다면 그 자리(y) — _follow_cam 과 같은 식, 스무딩 없이.
func _anchor_cam_y() -> float:
	var lead := leader()
	if lead == null or cam == null:
		return cam.position.y if cam else 0.0
	var vp := get_viewport_rect().size
	var usable := vp.y - portrait_deck + 30.0 if vp.y > vp.x else vp.y
	var cam_offset := (usable / 1.5 - vp.y / 2.0) / view_zoom
	var cam_floor := rows * CELL + LAVA_START_OFFSET + CELL * 0.6 \
			- (_view_bottom_sy() - vp.y / 2.0) / view_zoom
	return minf(lead.position.y - cam_offset, cam_floor)


## 블록이 나오는 줄은 선두 화면의 맨 윗줄 — 블록 아웃(topout_rules)의 기준선도 같다.
func _endless_top_row() -> int:
	if cam == null:
		return super()
	var keep := cam.position
	cam.position.y = _anchor_cam_y()
	var r := super()
	cam.position = keep
	return r


func _screen_top_y() -> float:
	if cam == null:
		return super()
	var keep := cam.position
	cam.position.y = _anchor_cam_y()
	var t := super()
	cam.position = keep
	return t


func _view_top_y() -> float:
	if not is_nan(_top_force):
		return _top_force
	return super()


## 폭탄은 살아 있는 냥이 중 하나를 노리고, 선두 화면 위에서 떨어진다.
func _bomb_spawn() -> void:
	var alive: Array = cats.filter(func(c: Player) -> bool: return c.alive)
	if alive.is_empty():
		return
	var keep := player
	player = alive[randi() % alive.size()]
	var vp := get_viewport_rect().size
	var sy := portrait_top if (portrait_top > 0.0 and vp.y > vp.x) else 16.0
	_top_force = _anchor_cam_y() + (sy - vp.y * 0.5) / maxf(view_zoom, 0.05)
	super()
	_top_force = NAN
	player = keep


## 방해 요소(폭탄·가시·번개·불덩이)는 살아 있는 냥이 모두를 노린다 — 맞은 냥이만 쓰러진다
## (2026-12-09 원더 "폭탄이 터지면 즉시 사망처리" — 예전엔 동료도 튕기기만 했다). 부활 무적 중이면 버틴다.
func hazard_targets() -> Array:
	return cats.filter(func(c: Player) -> bool: return c.alive)


func hazard_kill(p: Player, _why: String) -> void:
	_kill_cat(p)


## 용암·카메라·층수 — 혼자 판의 _update_endless 를 냥이 여럿으로.
func _update_endless(delta: float) -> void:
	if not playing or cam == null:
		return
	var keep := player
	player = view_cat()
	_follow_cam(delta)
	player = keep
	lava_phase += delta
	var rate := _lava_block_rate() if block_turn() else 1.0
	lava_y -= _lava_speed() * rate * delta
	var lead := leader()
	if lead != null:
		lava_y = minf(lava_y, lead.position.y + LAVA_MAX_GAP)
	for c: Player in cats.duplicate():
		if c.alive and c.rect().end.y > lava_y:
			if float(c.get("invuln")) > 0.0:
				# 갓 부활한 냥이는 용암 위로 밀어 올린다
				c.position.y = lava_y - Player.SIZE / 2.0 - 1.0
				c.velocity.y = minf(c.velocity.y, CoopRules.REVIVE_POP)
			else:
				_kill_cat(c)
	if not playing:
		return
	lead = leader()
	if lead != null:
		_track_height(lead.rect().end.y)
	_tick_revives(delta)


# --- 온라인 판 (2026-12-10, docs/systems/coop.md 6절) ---------------------------


## 쓰러짐 연출 — 판 기록(동료에게 가는 소리)에는 넣지 않는다: 동료 기기는 "dn" 을 받아 저마다 낸다
## (자기 냥이면 크게, 남이면 작게).
func _down_fx(c: Player) -> void:
	var sink: Callable = Sfx.rec_sink
	Sfx.rec_sink = Callable()
	if c == me:
		shake(SHAKE_MAX)
		GameState.haptic(1.0, 0.45)
		Sfx.play("death")
	else:
		shake(3.0)
		Sfx.play("death", 1.25, -9.0)
	Sfx.rec_sink = sink


func _up_fx(c: Player) -> void:
	var sink: Callable = Sfx.rec_sink
	Sfx.rec_sink = Callable()
	rings.append([c.position, 0.0, CELL * 1.4, Color(1.0, 0.92, 0.5), true])  # 끝 표시 = 기록하지 않음
	_spawn_dust(c.position, 10, 0.8)
	Sfx.play("record", 1.1, -4.0 if c == me else -10.0)
	Sfx.rec_sink = sink


## 따라가는 기기: 방장이 알린 쓰러짐. out = 탈락(그때 순위 place).
func net_down(seat: int, out: bool, place: int, left: int) -> void:
	if seat < 0 or seat >= cats.size():
		return
	var c: Player = cats[seat]
	if seat < revives.size():
		revives[seat] = left
	if out:
		out_place[seat] = place
		c.set("out", true)
		c.set("revive_left", INF)
	else:
		c.set("revive_left", CoopRules.REVIVE_TIME)
	if not c.alive:
		return
	c.die()
	downs += 1
	_spawn_dust(c.position, 12, 1.0)
	_spawn_shards(c.position, Color("f4e3c8"), 6, 1.0)
	_down_fx(c)
	cat_down.emit(seat)


## 따라가는 기기: 방장이 알린 부활 (자리 at 에서, 무적).
func net_up(seat: int, at: Vector2) -> void:
	if seat < 0 or seat >= cats.size():
		return
	var c: Player = cats[seat]
	c.respawn(at)
	c.visible = true
	c.velocity.y = CoopRules.REVIVE_POP
	c.set("invuln", CoopRules.INVULN_TIME)
	c.set("revive_left", 0.0)
	_up_fx(c)
	cat_up.emit(seat)


## 따라가는 기기: 방장 판에서 블록이 내 냥이 자리에 들어왔다 — 내 냥이를 비켜 세운다(쓰러짐은 방장이 정한다).
func net_unstick_me() -> void:
	if me == null or not me.alive:
		return
	var keep := player
	player = me
	_swap += 1
	_shove_player_out_of_grid()
	_swap -= 1
	player = keep


## 따라가는 기기의 내 냥이가 블록을 깼다 — 여기서 먼저 깨 보이고(예측) 방장에게 같은 일을 부탁한다.
func break_cell_in_rect(r: Rect2, one_hit := false) -> bool:
	var hit := super(r, one_hit)
	if hit and net_role == NET_FOLLOW and _swap == 0:
		net_request.emit({"k": "brk", "r": [r.position.x, r.position.y, r.size.x, r.size.y], "o": one_hit})
	return hit


func shove_piece(dir: int, max_cells: int = COLS) -> bool:
	var moved := super(dir, max_cells)
	if moved and net_role == NET_FOLLOW and _swap == 0:
		net_request.emit({"k": "shv", "d": dir, "m": max_cells})
	return moved


## 방장: 동료 냥이 c 를 판정 대상으로 잠깐 바꿔 끼우고 f 를 돌린다 (동료가 부탁한 블록 깨기·밀기·무기).
func as_cat(c: Player, f: Callable) -> Variant:
	var keep := player
	player = c
	_swap += 1
	var r: Variant = f.call()
	_swap -= 1
	player = keep
	return r
