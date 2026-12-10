extends Node
## 대전 한 판의 진행 — 판 시계, 공격 보내기(상쇄 · 대상 고르기), 탈락 순위, 끝내기.
## 방해 = 뿌요뿌요식 방해 막대 (무한의 계단 우물, 2026-12-09 원더): 층을 오르면(ATK_FLOORS 층마다)
## 다른 **모든** 살아 있는 사람에게 막대가 간다. 받을 막대가 있으면 상쇄가 먼저다. 줄 지우기는 방해가 아니다.
## 대기열 묶음 [개수, 구멍 열] 의 "구멍 열"은 메시지 모양을 그대로 두려고 남긴 값이다(쓰지 않는다).
## 참가자 넷은 모두 상대 판 스트림(board_feed.gd)으로 본다: 0번은 내 판(battle_board 의 stream),
## 나머지는 AI(ai_player.gd) — 나중에 네트워크 상대는 net 이 받은 메시지를 그 feed 에 넣는다.
## docs/systems/battle.md 3·4절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Feed := preload("res://mobile/battle/board_feed.gd")
const AiPlayer := preload("res://mobile/battle/ai_player.gd")

signal garbage_sent(from: int, to: int, n: int)
signal player_out(index: int, rank: int)
signal finished()

var feeds: Array = []  # Feed — 0 = 나
var ais: Array = []  # 같은 순서, 사람 자리는 null
var pending: Array = []  # 자리마다 [[개수, 구멍 열], ...] — 아직 안 떨어진 방해 막대
var clock := 0.0
var running := false
var ended := false
var seed_value := 1
## 판 난이도 앞당김 (층) — 판 참가자 평균 트로피로 정한다(Rules.head_floors). 모든 판(나·AI·상대 기기)이 같은 값.
var head := 0
## 네트워크 판에서 내가 판 방장이 아니다 — 시간 끝·마지막 생존 판정과 순위는 방장이 정해 보낸다
## (battle_online.gd 가 finish_with() 로 넣는다). 방장이 사라져 늦어지면 FOLLOW_GRACE 뒤 스스로 끝낸다.
var follower := false
## AI 를 이 기기에서 굴린다 (오프라인 · 네트워크 판의 방장). 아니면 AI 판은 방장이 보낸 메시지로만 움직인다.
var run_ais := true
const FOLLOW_GRACE := 6.0
const ALL := "*"  # 공격 메시지의 받는 사람 = 보낸 사람 빼고 모두
var _rng := RandomNumberGenerator.new()


## setup = {"seed": int, "players": [{"id", "nick", "cat", "trophy", "ai": bool, "me": bool}, ...]}
func setup(s: Dictionary) -> void:
	seed_value = int(s.get("seed", 1))
	_rng.seed = seed_value * 31 + 7
	feeds.clear()
	ais.clear()
	pending.clear()
	var players: Array = s.get("players", [])
	var avg := Rules.avg_trophy(players)
	head = Rules.head_floors(avg)
	for i in players.size():
		var p: Dictionary = players[i]
		var f := Feed.new()
		f.id = str(p.get("id", "p%d" % i))
		f.nick = str(p.get("nick", ""))
		f.cat = str(p.get("cat", "cream"))
		f.trophy = int(p.get("trophy", Rules.TROPHY_START))
		f.is_ai = bool(p.get("ai", false))
		f.is_me = bool(p.get("me", false))
		feeds.append(f)
		pending.append([])
		var ai: RefCounted = null
		if f.is_ai:
			ai = AiPlayer.new()
			ai.feed = f
			var idx := i
			ai.take_garbage = func(mx: int) -> Array: return take(idx, mx)
			ai.on_clear = func(n: int) -> void: report_clear(idx, n)
			ai.on_climb = func(n: int) -> void: report_attack(idx, n)
			ai.pending_rows = func() -> int: return pending_rows(idx)
			ai.on_die = func(_why: String) -> void: report_death(idx)
			var skill := clampf(Rules.ai_skill(avg) + float(p.get("skill_jitter", 0.0)), 0.1, 0.97)
			ai.head = head
			ai.setup(seed_value, seed_value * 97 + i * 13, skill)
		ais.append(ai)


func start() -> void:
	running = true
	ended = false
	clock = 0.0


func me() -> Feed:
	return feeds[0]


func time_left() -> float:
	return maxf(Rules.TIME_LIMIT - clock, 0.0)


func alive_count() -> int:
	var n := 0
	for f: Feed in feeds:
		if f.alive:
			n += 1
	return n


## 매 프레임 (일시정지 중에는 부르지 않는다 — 오프라인 판만 멈출 수 있다).
func tick(delta: float) -> void:
	for f: Feed in feeds:
		f.tick(delta)
	if not running or ended:
		return
	clock += delta
	for i in ais.size():
		var ai: RefCounted = ais[i]
		if run_ais and ai != null and ai.alive():
			ai.clock = clock
			ai.tick(delta)
	if clock >= Rules.TIME_LIMIT + (FOLLOW_GRACE if follower else 0.0):
		_time_up()


func pending_rows(i: int) -> int:
	var n := 0
	for b: Array in pending[i]:
		n += int(b[0])
	return n


## 받을 방해 막대를 max_rows 개까지 꺼낸다.
func take(i: int, max_rows: int) -> Array:
	var out: Array = []
	var left := max_rows
	var q: Array = pending[i]
	while left > 0 and not q.is_empty():
		var b: Array = q[0]
		var n := mini(int(b[0]), left)
		out.append([n, int(b[1])])
		left -= n
		if n >= int(b[0]):
			q.pop_front()
		else:
			b[0] = int(b[0]) - n
	return out


## i 번 자리가 줄을 지웠다 — 줄 지우기는 방해 이벤트가 아니다 (2026-12-09 원더). 층은 오르므로
## 층 오르기 공격으로는 이어질 수 있다(보드·AI 가 층을 세어 report_attack 을 부른다).
func report_clear(_i: int, _cleared: int) -> void:
	pass


## i 번 자리의 방해 이벤트(층 오르기)로 막대 rows 개: 상쇄 먼저, 남으면 살아 있는 다른 모든 사람에게.
func report_attack(i: int, rows: int) -> void:
	if ended or rows <= 0:
		return
	var r := Rules.offset_rows(pending_rows(i), rows)
	var cut := pending_rows(i) - int(r[0])
	while cut > 0 and not pending[i].is_empty():
		var b: Array = pending[i].back()
		var n := mini(int(b[0]), cut)
		b[0] = int(b[0]) - n
		cut -= n
		if int(b[0]) <= 0:
			pending[i].pop_back()
	var send := int(r[1])
	if send <= 0:
		return
	var targets: Array = []
	for j in feeds.size():
		if j != i and feeds[j].alive:
			targets.append(j)
	if targets.is_empty():
		return
	# 보낸 사람의 스트림에 한 번 싣는다 (to = "*" 모두) — 네트워크 판이면 battle_online 이 그대로 보낸다.
	# 보낸 순간의 층수·발 높이도 싣는다 (받는 쪽 검사기가 상태(s) 없이도 몫을 셀 수 있게 — battle_verify).
	var fi: Feed = feeds[i]
	feeds[i].push({"k": "atk", "to": ALL, "n": send, "h": 0, "f": fi.floors, "y": snappedf(fi.cat_goal.y, 0.01)})
	for to: int in targets:
		pending[to].append([send, 0])
		garbage_sent.emit(i, to, send)


## i 번 자리가 탈락했다 — 남은 사람 수가 그 순위다.
func report_death(i: int) -> void:
	if ended or feeds[i].rank > 0:
		return
	var rank := alive_count() + (0 if feeds[i].alive else 1)
	feeds[i].alive = false
	feeds[i].rank = rank
	player_out.emit(i, rank)
	if alive_count() <= 1 and not follower:
		for f: Feed in feeds:
			if f.alive and f.rank == 0:
				f.rank = 1
		_end()


## 판을 지금 상태로 맺는다 (시간 제한은 없다 — 방장이 끊겨 혼자 맺을 때만) — 살아 있는 사람을
## 층수 순으로 (같으면 보낸 공격이 많은 쪽, 그것도 같으면 용암에서 먼 쪽). 무한의 계단 우물(battle.md 1절).
func _time_up() -> void:
	var alive: Array = []
	for f: Feed in feeds:
		if f.alive:
			alive.append(f)
	alive.sort_custom(func(a: Feed, b: Feed) -> bool:
		if a.floors != b.floors:
			return a.floors > b.floors
		if a.sent != b.sent:
			return a.sent > b.sent
		return a.lava_gap() > b.lava_gap())
	for k in alive.size():
		alive[k].rank = k + 1
	_end()


## 방장이 정한 순위로 판을 끝낸다 {Feed id: 순위}.
func finish_with(ranks: Dictionary) -> void:
	if ended:
		return
	for f: Feed in feeds:
		if ranks.has(f.id):
			f.rank = int(ranks[f.id])
			if f.rank > 1:
				f.alive = false
	_end()


## 방장 없이 끝내야 할 때 (이어받을 사람이 나 하나 · 방장 신호가 끊김) — 지금 상태로 순위를 매긴다.
func finish_local() -> void:
	if ended:
		return
	if alive_count() <= 1:
		for f: Feed in feeds:
			if f.alive and f.rank == 0:
				f.rank = 1
		_end()
	else:
		_time_up()


func _end() -> void:
	ended = true
	running = false
	finished.emit()


## 순위 순으로 [Feed, ...]
func standings() -> Array:
	var out := feeds.duplicate()
	out.sort_custom(func(a: Feed, b: Feed) -> bool:
		var ra := a.rank if a.rank > 0 else 99
		var rb := b.rank if b.rank > 0 else 99
		if ra != rb:
			return ra < rb
		return a.floors > b.floors)
	return out


## 내 트로피 증감 (rank_override > 0 이면 그 순위로 — 중간에 나가면 4위).
func my_delta(rank_override := 0) -> int:
	var opp: Array = []
	for k in range(1, feeds.size()):
		opp.append([feeds[k].trophy, feeds[k].is_ai])
	var rank := rank_override if rank_override > 0 else me().rank
	return Rules.trophy_delta(me().trophy, rank, opp)
