extends RefCounted
## 싱글 무한모드 난이도를 재는 봇 (tests/test_solo.gd --bot, docs/systems/solo_endless.md 1.3절).
## 판의 AI 동료(coop_cat._brain)는 웅덩이에 갇히면 못 나와 22층 위를 잴 수 없다. 이 봇은 사람이 하는 일을 흉내 낸다:
## 칸 길찾기로 오르고(한 번에 HOP 칸), 막히면 머리로 받아 위 칸을 부수고, 옆 칸은 대시 두 번으로 부순다.
## 냥이 몸을 길 따라 옮긴다 — 손놀림 실수는 없고, 빠르기·생각 간격·위험 알아채기·헛고르기로 실력을 나눈다.
## 판정(깔림·용암·방해 요소)은 판 그대로다. 무기 스킬과 벽 점프는 쓰지 않는다.

const LEVELS := {
	# speed = 걷는 칸/초, think = 다시 생각하는 간격(초), notice = 위험을 알아챌 확률, noise = 고르기의 흔들림
	"new": {"speed": 2.6, "think": 0.75, "notice": 0.55, "noise": 22.0, "margin": 0.0},
	"mid": {"speed": 4.0, "think": 0.40, "notice": 0.85, "noise": 9.0, "margin": 0.15},
	"pro": {"speed": 5.5, "think": 0.15, "notice": 1.0, "noise": 1.0, "margin": 0.3},
}
const CoopBar := preload("res://mobile/battle/battle_rules.gd")
const HOP := 4  # 점프 + 이단 점프로 오르는 칸
const VIEW_UP := 13
const VIEW_DOWN := 6

var b: Node
var cat: Player
var lv: Dictionary
var rng := RandomNumberGenerator.new()
var path: Array = []  # [[칸, 부수나]]
var think_t := 0.0
var dig_t := -1.0
var digs := 0
var _alarm_t := 0.0
var _see := true  # 이번 생각에서 방해 막대를 알아챘나


func _init(board: Node, level: String, seed_value: int) -> void:
	b = board
	cat = board.me
	lv = LEVELS[level]
	rng.seed = seed_value
	cat._notice = lv.notice
	cat._margin = lv.margin


func _cell() -> Vector2i:
	return Vector2i(clampi(int(floor(cat.position.x / b.CELL)), 0, b.COLS - 1), int(floor(cat.position.y / b.CELL)))


func _solid(c: Vector2i) -> bool:
	return c.x < 0 or c.x >= b.COLS or c.y >= b.rows or b.grid.has(c)


func _breakable(c: Vector2i) -> bool:
	if not b.grid.has(c):
		return false
	var v := str(b.grid[c])
	return not b.anchor.has(c) and v != EscapeBoard.BOMB and v != "K" and not b.jam_hard(c)


func step(dt: float) -> void:
	var here := _cell()
	think_t -= dt
	var stand := _solid(here + Vector2i.DOWN)
	# 지금 자리나 다음 칸이 곧 위험하면 하던 일을 멈추고 다시 생각한다 — 실력만큼 늦게 알아챈다
	_alarm_t -= dt
	if _alarm_t <= 0.0 and dig_t < 0.0:
		_alarm_t = float(lv.think) * 0.5
		if rng.randf() < float(lv.notice):
			cat._scan()
			_see = true
			var nx: Vector2i = path[0][0] if not path.is_empty() else here
			if _eta(here) < 1.2 + float(lv.margin) or _eta(nx) < 0.6 + float(lv.margin):
				think_t = 0.0
				if not stand:
					path = []
	if think_t <= 0.0 and dig_t < 0.0 and (stand or path.is_empty()):
		think_t = float(lv.think) * rng.randf_range(0.7, 1.3)
		cat._scan()
		_see = rng.randf() < float(lv.notice)
		path = _plan(here)
	if path.is_empty():
		return  # 서 있거나 떨어지는 중 — 물리에 맡긴다
	var to: Vector2i = path[0][0]
	if _solid(to):
		if not _breakable(to):
			path = []
			return
		if dig_t < 0.0:
			dig_t = (0.45 if to.y < here.y else 0.8) * 5.5 / float(lv.speed)
		dig_t -= dt
		if dig_t < 0.0:
			b.break_cell_in_rect(Rect2(Vector2(to) * b.CELL, Vector2.ONE * b.CELL).grow(-8.0), true)
			digs += 1
			dig_t = -1.0
		if stand:
			return
		cat.velocity = Vector2.ZERO
		return
	dig_t = -1.0
	# 들어갈 칸이 곧 깔리면 지금 자리가 안전한 동안 기다린다
	if stand and to.x != here.x and cat._danger_at(to.x, Vector2i(to.y, to.y)) < 0.35 + float(lv.margin) \
			and cat._danger_at(here.x, Vector2i(here.y, here.y)) > 0.8:
		return
	var want := Vector2((to.x + 0.5) * b.CELL, (to.y + 1) * b.CELL - Player.SIZE / 2.0 - 1.0)
	var sp: float = float(lv.speed) * b.CELL * (1.6 if to.x == here.x else 1.0)
	cat.position = cat.position.move_toward(want, sp * dt)
	cat.velocity = Vector2.ZERO
	if cat.position.distance_to(want) < 2.0:
		path.pop_front()


## 걸리는 시간으로 펼쳐 보고 (칸, 발판에서 뜬 칸 수), 가장 값나가는 설 자리로 가는 길을 돌려준다.
func _plan(from: Vector2i) -> Array:
	var sp := float(lv.speed)
	var start := Vector3i(from.x, from.y, 0)
	var cost := {start: 0.0}
	var prev := {}
	var open: Array = [[0.0, start]]
	var best := -INF
	var best_s := start
	var lava_row := int(floor(b.lava_y / b.CELL))
	var done := {}
	while not open.is_empty():
		var k := 0
		for i in open.size():
			if float(open[i][0]) < float(open[k][0]):
				k = i
		var cur: Array = open[k]
		open[k] = open[-1]
		open.pop_back()
		var s: Vector3i = cur[1]
		if done.has(s):
			continue
		done[s] = true
		var t := float(cur[0])
		var c := Vector2i(s.x, s.y)
		var ground := _solid(c + Vector2i.DOWN)
		if ground:
			var v := _value(c, t, from, lava_row)
			if v > best:
				best = v
				best_s = s
		if t > 20.0:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n := c + d
			if n.x < 0 or n.x >= b.COLS or n.y < from.y - VIEW_UP or n.y > from.y + VIEW_DOWN or n.y >= lava_row:
				continue
			var hop := 0 if ground else s.z
			var dt := 1.0 / sp
			if d == Vector2i.UP:
				if hop >= HOP:
					continue
				hop += 1
				dt = 0.63 / sp
			elif d == Vector2i.DOWN:
				dt = 0.63 / sp
			if _solid(n):
				if d == Vector2i.DOWN or not _breakable(n):
					continue
				dt += (0.45 if d == Vector2i.UP else 0.8) * 5.5 / sp
				if d != Vector2i.UP and not ground:
					continue
			if _solid(n + Vector2i.DOWN):
				hop = 0
			if _spiky(n):
				dt += 25.0
			# 지나가는 순간 블록·막대가 그 칸을 쓸면 비싸다 (들어가기 조금 전 ~ 나간 뒤까지)
			var e := _eta(n)
			if e > t - 0.35 and e < t + dt + 1.0 / sp + 0.25:
				dt += 12.0
			var ns := Vector3i(n.x, n.y, hop)
			if not cost.has(ns) or t + dt < float(cost[ns]):
				cost[ns] = t + dt
				prev[ns] = s
				open.append([t + dt, ns])
	var out: Array = []
	var s := best_s
	while prev.has(s) and s != start:
		out.push_front([Vector2i(s.x, s.y)])
		s = prev[s]
	return out


## 이 칸이 깔리기까지 (초) — 떨어지는 블록 · 방해 막대 · 폭탄 · 번개. 안전하면 INF.
func _eta(c: Vector2i) -> float:
	var e: float = cat._hit_eta(c.x, c.y, c.y)
	if _see and b.jam_threat(c.x, c.y + 1):
		var d := maxf(float(c.y) - float(b.bar.y) - 1.0, 0.0)
		var v := maxf(float(b.bar.v), CoopBar.BAR_V0)
		var wait := maxf(CoopBar.BAR_WARN - float(b.bar.t), 0.0) if int(b.bar.s) == 0 else 0.0
		e = minf(e, wait + d / (v * 1.3))
	var since: float = b.run_time - cat._snap_t
	for k: Array in cat._bombs:
		var q: Vector2i = k[0]
		if absi(q.x - c.x) <= 1 and absi(q.y - c.y) <= 1:
			e = minf(e, maxf(float(k[1]) - since, 0.0))
	# 번개: 예고 열의 하늘이 뚫린 칸 · 불덩이: 예고 줄 · 가시: 닿는 칸
	if cat._bolts.has(c.x) and cat._top_row(c.x) > c.y:
		for k: Array in b.haz.bolts:
			if int(k[0]) == c.x:
				e = minf(e, maxf(float(k[1]), 0.0))
	if cat._fires.has(c.y):
		for k: Array in b.haz.fires:
			if int(k[0]) == c.y:
				var fx: float = float(k[3]) / float(b.CELL)
				var ahead: float = (float(c.x) + 0.5 - fx) * float(k[1])
				if ahead > -1.0:
					e = minf(e, maxf(float(k[2]), 0.0) + maxf(ahead - 1.0, 0.0) / 8.0)
	return e


## 가시에 닿는 칸인가 (옆·위·아래로 붙은 칸).
func _spiky(c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
		if str(b.grid.get(c + d, "")) == "K":
			return true
	# 떨어지는 가시 블록의 열 — 그 아래는 쓸리고 그 위에 서면 찔린다
	for cells: Array in b._haz_node()._spike_pieces():
		for k: Vector2i in cells:
			if k.x == c.x:
				return true
	return false


func _value(c: Vector2i, t: float, from: Vector2i, lava_row: int) -> float:
	var v := float(from.y - c.y) * 10.0 - t * 5.0 + rng.randf_range(0.0, float(lv.noise))
	var eta := _eta(c)
	if _spiky(c):
		v -= 130.0
	if eta < INF:
		v -= 90.0 if eta < t + 2.0 + float(lv.margin) else 25.0
	if _see and b.jam_threat(c.x, c.y + 1):
		v -= 60.0
	v -= cat._haz_penalty(c.x, c.y, t)
	if c.y >= lava_row - 4:
		v -= float(c.y - (lava_row - 5)) * 12.0
	return v
