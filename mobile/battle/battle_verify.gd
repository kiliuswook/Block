extends RefCounted
## 상대가 보낸 판 메시지 검사 — 받는 쪽이 상대의 "블록 놓음"을 다시 맞춰 보고, 맞지 않는 방해 줄은 버린다.
## 상대 판의 거울(board_feed.gd 의 grid)은 상대가 보낸 격자 바뀜으로 채워지니, 여기서 보는 것은:
##   ① 블록 종류 — 판 씨앗으로 만든 같은 블록 순서의 i 번째와 같은가 (i 는 늘기만 한다)
##   ② 자리 — 우물 안인가, 거울 격자의 빈칸에 놓였는가
##   ③ 지운 줄 — 그 블록을 거울에 놓았을 때 꽉 찬 줄 수보다 많다고 하지 않는가
## 깎은 층수(층을 오르면 방해 막대, 2026-12-09 — 줄 지우기는 방해가 아니다)만 "보낼 수 있는 막대(credit)"를
## 쌓고, 공격(atk)은 그 안에서만 받아 준다. 맞은 블록 놓음이 지운 줄은 층수 상한(bonus)에만 쓴다.
## 거울이 조금 늦어도(머리 받기로 깨진 칸이 아직 안 지워짐) 칸이 남는 쪽이라 정직한 판을 틀렸다고 하지 않는다.
## docs/systems/battle.md 8.4절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")

const COLS := 10
const FLOOR := 20  # 출발 바닥 줄 (escape_board PIT_ROWS) — 이 줄과 그 아래에는 놓을 수 없다

var seq: Array = []  # 블록 순서 (종류 번호), 1번째 = seq[0]
var credit := {}  # 자리(Feed id) -> 아직 보낼 수 있는 줄
var last_i := {}  # 자리 -> 마지막으로 맞은 블록 번호
var climb := {}  # 자리 -> 상태(s)에서 본 냥이 발의 최고 높이 (줄)
var bonus := {}  # 자리 -> 맞은 블록 놓음이 지운 줄의 합 = 줄로 얻을 수 있는 층
var paid := {}  # 자리 -> 층 오르기 공격을 credit 에 넣은 층수 (깎은 층수 기준)
var rejected := 0  # 버린 메시지 수 (블록 놓음 + 방해 줄)
var log: Array = []  # 버린 까닭 (시험·로그용, 최근 20개)


var _seed := 1


func _init(seed_value := 1, n := 400) -> void:
	_seed = seed_value
	seq = sequence(seed_value, n)


## 판 씨앗의 블록 순서 — battle_board._draw_from_bag · ai_player._next_type 과 같은 7-bag.
static func sequence(seed_value: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var bag: Array = []
	while out.size() < n:
		if bag.is_empty():
			bag = range(Board.PIECES.size())
			for i in range(bag.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp: int = bag[i]
				bag[i] = bag[j]
				bag[j] = tmp
		out.append(bag.pop_back())
	return out


func _reject(id: String, why: String) -> void:
	rejected += 1
	log.append("%s: %s" % [id, why])
	if log.size() > 20:
		log.pop_front()


## 블록 놓음 e 를 상대 판 거울 grid(놓기 전)에 맞춰 본다. 맞으면 true 이고 보낼 수 있는 줄이 는다.
func check_place(id: String, grid: Dictionary, e: Dictionary) -> bool:
	var i := int(e.get("i", e.get("n", 0)))
	var t := int(e.get("t", -1))
	var r := int(e.get("r", 0))
	var at := Vector2i(int(e.get("x", 0)), int(e.get("y", 0)))
	var c := int(e.get("c", 0))
	if i <= int(last_i.get(id, 0)):
		_reject(id, "piece %d again" % i)
		return false
	if i > 5000:
		_reject(id, "piece %d too far" % i)
		return false
	if i > seq.size():
		seq = sequence(_seed, i + 200)
	if t != int(seq[i - 1]):
		_reject(id, "piece %d type %d != %d" % [i, t, int(seq[i - 1])])
		return false
	if t < 0 or t >= Board.PIECES.size() or r < 0 or r > 3:
		_reject(id, "bad piece")
		return false
	var after := grid.duplicate()
	var gone := int(e.get("g", 0))  # 장비에 부서져 빠진 모양 칸 (2026-12-15) — 그 칸은 놓이지 않는다
	var shape: Array = Board.SHAPES[Board.PIECES[t]][r]
	for k in shape.size():
		if gone & (1 << k) != 0:
			continue
		var cell: Vector2i = at + (shape[k] as Vector2i)
		if cell.x < 0 or cell.x >= COLS or cell.y >= FLOOR:
			_reject(id, "piece %d outside" % i)
			return false
		if grid.has(cell):
			_reject(id, "piece %d overlaps" % i)
			return false
		after[cell] = t
	if c < 0 or c > 4 or c > full_rows(after):
		_reject(id, "piece %d claims %d lines" % [i, c])
		return false
	last_i[id] = i
	bonus[id] = int(bonus.get(id, 0)) + c
	return true


## 층수 f 검사 (규칙 버전 4 — 무한의 계단, "f" = 층수) — 거울에서 본 발 높이 + 맞은 놓음이 지운 줄
## (+1 반올림 여유)을 넘으면 거기까지로 깎는다. "s"(냥이 상태)면 그 발 높이를 먼저 적는다.
## 깎은 층수로 층 오르기 공격 몫(Rules.climb_send)을 credit 에 더한다. 깎은 층수를 돌려준다 (battle.md 8.4절).
func check_floor(id: String, e: Dictionary) -> int:
	if e.has("y"):
		var h := int(round(float(FLOOR) - float(e.get("y", FLOOR))))
		climb[id] = maxi(int(climb.get(id, 0)), h)
	var f := int(e.get("f", 0))
	var cap := int(climb.get(id, 0)) + int(bonus.get(id, 0)) + 1
	if f > cap:
		_reject(id, "floors %d > %d" % [f, cap])
		f = cap
	var before := int(paid.get(id, 0))
	if f > before:
		credit[id] = int(credit.get(id, 0)) + Rules.climb_send(before, f)
		paid[id] = f
	return f


## 방해 보냄 — 깎은 층수가 쌓은 몫 안에서만. 공격에 실린 층수·발 높이("f"·"y", 보낸 순간의 상태)도
## 상태(s)와 똑같이 검사해 몫에 넣는다 — 상태(s)는 유실 허용 채널이라 공격보다 늦거나 빠질 수 있다.
func check_attack(id: String, e: Dictionary) -> bool:
	var n := int(e.get("n", 0))
	var h := int(e.get("h", -1))
	if n <= 0 or n > 4 or h < 0 or h >= COLS:
		_reject(id, "bad attack")
		return false
	if e.has("f"):
		check_floor(id, {"k": "s", "y": float(e.get("y", FLOOR)), "f": int(e.get("f", 0))})
	var have := int(credit.get(id, 0))
	if n > have:
		_reject(id, "attack %d > credit %d" % [n, have])
		return false
	credit[id] = have - n
	return true


static func full_rows(g: Dictionary) -> int:
	var count := {}
	for cell: Vector2i in g:
		count[cell.y] = int(count.get(cell.y, 0)) + 1
	var n := 0
	for y: int in count:
		if int(count[y]) >= COLS:
			n += 1
	return n
