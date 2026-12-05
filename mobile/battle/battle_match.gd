extends Node
## 대전 한 판의 진행 — 4분 시계, 방해 줄 보내기(상쇄 · 대상 고르기 · 구멍 열), 탈락 순위, 끝내기.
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
var pending: Array = []  # 자리마다 [[줄 수, 구멍 열], ...] — 아직 안 올라온 방해 줄
var clock := 0.0
var running := false
var ended := false
var seed_value := 1
## 네트워크 연결 (battle_net.gd 모양). null = 오프라인(AI 판)
var net: RefCounted = null
var _rng := RandomNumberGenerator.new()


## setup = {"seed": int, "players": [{"id", "nick", "cat", "trophy", "ai": bool, "me": bool}, ...]}
func setup(s: Dictionary) -> void:
	seed_value = int(s.get("seed", 1))
	_rng.seed = seed_value * 31 + 7
	feeds.clear()
	ais.clear()
	pending.clear()
	var players: Array = s.get("players", [])
	var avg := 0.0
	for p: Dictionary in players:
		avg += float(p.get("trophy", Rules.TROPHY_START))
	avg /= maxf(1.0, float(players.size()))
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
			ai.on_die = func(_why: String) -> void: report_death(idx)
			var skill := clampf(Rules.ai_skill(avg) + float(p.get("skill_jitter", 0.0)), 0.1, 0.97)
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
		if ai != null and ai.alive():
			ai.clock = clock
			ai.tick(delta)
	if clock >= Rules.TIME_LIMIT:
		_time_up()


func pending_rows(i: int) -> int:
	var n := 0
	for b: Array in pending[i]:
		n += int(b[0])
	return n


## 받을 방해 줄을 max_rows 까지 꺼낸다 (묶음을 쪼개도 구멍 열은 그대로).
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


## i 번 자리가 줄을 지웠다: 상쇄 먼저, 남으면 살아 있는 상대 중 무작위 한 명에게.
func report_clear(i: int, cleared: int) -> void:
	if ended:
		return
	var r := Rules.offset(pending_rows(i), cleared)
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
	var to: int = targets[_rng.randi_range(0, targets.size() - 1)]
	var hole := _rng.randi_range(0, 9)
	pending[to].append([send, hole])
	var e := {"k": "atk", "to": feeds[to].id, "n": send, "h": hole}
	if i == 0:
		feeds[0].push(e)  # 내 판의 보냄 (AI 는 스스로 feed 에 넣지 않으니 여기서)
		if net != null:
			net.send(e)
	else:
		feeds[i].push(e)
	garbage_sent.emit(i, to, send)


## i 번 자리가 탈락했다 — 남은 사람 수가 그 순위다.
func report_death(i: int) -> void:
	if ended or feeds[i].rank > 0:
		return
	var rank := alive_count() + (0 if feeds[i].alive else 1)
	feeds[i].alive = false
	feeds[i].rank = rank
	player_out.emit(i, rank)
	if alive_count() <= 1:
		for f: Feed in feeds:
			if f.alive and f.rank == 0:
				f.rank = 1
		_end()


## 4분이 지났다 — 살아 있는 사람을 층수 순으로 (같으면 지운 줄이 많은 쪽).
func _time_up() -> void:
	var alive: Array = []
	for f: Feed in feeds:
		if f.alive:
			alive.append(f)
	alive.sort_custom(func(a: Feed, b: Feed) -> bool:
		if a.floors != b.floors:
			return a.floors > b.floors
		return a.lines > b.lines)
	for k in alive.size():
		alive[k].rank = k + 1
	_end()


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
