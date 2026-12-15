extends RefCounted
## 상대 판 상태 스트림 — 대전의 상대 한 명(AI든 네트워크 상대든)을 이 모양으로 받는다.
## 미니 판(mini_board.gd)·관전 화면은 이것만 읽고 그린다. AI(ai_player.gd)는 이 스트림을
## 만들어 내고, 네트워크 상대는 받은 메시지를 그대로 push() 한다 (docs/systems/battle.md 7절).
##
## 메시지 (Dictionary, "k" = 종류). 좌표는 칸 단위, 줄은 escape_board 와 같다(출발 바닥 = 20줄, 위로 음수).
## 우물은 무한의 계단(위로 열린 10칸 폭, 아래에서 용암) — 규칙 버전 4(2026-12-09)부터. "f" = 층수.
##   {"k":"s", "x": 냥이 가운데 열(실수), "y": 냥이 발 줄(실수), "f": 층수, "lv": 용암 윗면 줄(실수),
##    "ph": 0 냥이 차례 · 1 블록 차례, "pt": 블록 종류 번호(-1 없음), "pr": 회전, "px": 열, "py": 줄,
##    "br": [떨어지는 칸의 윗줄(실수), 상태 0 경고 · 1 떨어짐, 떨어지지 않는 열 비트(빈 칸·부순 칸·쌓인 칸)]
##          — 받은 방해 막대가 있을 때만. 쌓인 칸은 "g" 의 종류 7(방해 블록)로 온다 (규칙 버전 6)}
##                                                                        — 초당 10번, 유실 허용
##   {"k":"g", "a": [x, y, 종류, ...], "d": [x, y, ...]}                     — 격자 바뀜 (확실하게)
##   {"k":"place", "n": 몇 번째 블록, "t": 종류, "r": 회전, "x": 열, "y": 줄, "c": 지운 줄, "g": 장비에 부서져 빠진 모양 칸 비트(없으면 0)} — 블록이 박힘
##   {"k":"brk", "x": 열, "y": 줄}                                          — 머리 받기로 깨짐
##   {"k":"atk", "to": "*", "n": 막대 수, "h": 0, "f": 층수, "y": 발 줄} — 방해 막대를 보냄 (보낸 사람 빼고 모두에게)
##   {"k":"gin", "n": 1}                           — 받은 방해 막대 하나가 경고를 시작함
##   {"k":"die", "f": 층수, "why": "lava"|"crush"|"bar"|"top"|"quit"}     — 탈락 (bar = 방해 막대에 깔림)
##   {"k":"down"} · {"k":"rv"}  — 쓰러졌지만 부활이 남았다 · 부활했다 (규칙 버전 7, Rules.REVIVES)
## 종류 번호: 0~6 = Board.PIECES, 7 = 방해 블록(받은 방해 막대 칸이 쌓인 것, 회색), 8 = 앉은 폭탄(EscapeBoard.BOMB).

signal pushed(e: Dictionary)

const GARBAGE_T := 7
const BOMB_T := 8
const BOMB_COLOR := Color("e2473b")  # 미니 판의 앉은 폭탄 (빨강)
const LERP := 12.0  # 냥이 위치를 두 상태 사이에서 부드럽게 이어 그린다

var id := ""
var nick := ""
var cat := "cream"
var trophy := 1000
var is_ai := false
var is_me := false

# 거울 상태
var grid := {}  # Vector2i -> 종류 번호
var cat_pos := Vector2(5.0, 20.0)  # 그리는 자리 (x 가운데 열, y 발 줄)
var cat_goal := Vector2(5.0, 20.0)
var floors := 0  # 층수 ("f")
var lava := 23.0  # 용암 윗면 줄 ("lv", 출발 바닥 20 + 3)
var bar: Array = []  # 받은 방해 막대 ("br") — [윗줄, 상태, 뚫린 열 비트], 없으면 빈 배열
var phase := 0
var piece := -1
var piece_rot := 0
var piece_at := Vector2i.ZERO
var alive := true
var down := false  # 쓰러져 부활을 기다린다 (아직 탈락 아님)
var revived := false  # 부활을 썼다
var rank := 0  # 0 = 아직
var placed := 0
var lines := 0
var sent := 0
var got := 0
var flash := 0.0  # 방해 줄을 보낸 순간의 빨간 번쩍임 (1 → 0)
var hit := 0.0  # 방해 줄이 올라온 순간 (1 → 0)
var _fresh := true


func push(e: Dictionary) -> void:
	match str(e.get("k", "")):
		"s":
			cat_goal = Vector2(float(e.get("x", 5.0)), float(e.get("y", 20.0)))
			if _fresh:
				cat_pos = cat_goal
				_fresh = false
			floors = int(e.get("f", floors))
			lava = float(e.get("lv", lava))
			bar = Array(e.get("br", []))
			phase = int(e.get("ph", 0))
			piece = int(e.get("pt", -1))
			piece_rot = int(e.get("pr", 0))
			piece_at = Vector2i(int(e.get("px", 0)), int(e.get("py", 0)))
		"g":
			var d: Array = Array(e.get("d", []))
			for i in range(0, d.size() - 1, 2):
				grid.erase(Vector2i(int(d[i]), int(d[i + 1])))
			var a: Array = Array(e.get("a", []))
			for i in range(0, a.size() - 2, 3):
				grid[Vector2i(int(a[i]), int(a[i + 1]))] = int(a[i + 2])
		"place":
			placed = maxi(placed, int(e.get("n", placed)))
			lines += int(e.get("c", 0))
		"brk":
			grid.erase(Vector2i(int(e.get("x", 0)), int(e.get("y", 0))))
		"atk":
			sent += int(e.get("n", 0))
			flash = 1.0
		"gin":
			got += int(e.get("n", 0))
			hit = 1.0
		"die":
			alive = false
			down = false
			floors = int(e.get("f", floors))
		"down":
			down = true
		"rv":
			down = false
			revived = true
	pushed.emit(e)


## 그리기 쪽이 매 프레임 부른다 (연출 시간만 흐른다 — 판 상태는 push 로만 바뀐다).
func tick(delta: float) -> void:
	cat_pos = cat_pos.lerp(cat_goal, clampf(delta * LERP, 0.0, 1.0))
	flash = maxf(flash - delta * 1.6, 0.0)
	hit = maxf(hit - delta * 2.0, 0.0)


## 냥이 발에서 용암까지 (줄) — 작을수록 위험하다.
func lava_gap() -> float:
	return lava - cat_goal.y


## 가장 높은 블록 줄.
func top_row() -> int:
	var top := 20
	for c: Vector2i in grid:
		top = mini(top, c.y)
	return top


## 격자 바뀜 메시지 하나를 만든다 (두 격자의 차이).
static func diff(before: Dictionary, after: Dictionary) -> Dictionary:
	var a: Array = []
	var d: Array = []
	for c: Vector2i in after:
		if not before.has(c) or before[c] != after[c]:
			a.append_array([c.x, c.y, int(after[c])])
	for c: Vector2i in before:
		if not after.has(c):
			d.append_array([c.x, c.y])
	if a.is_empty() and d.is_empty():
		return {}
	return {"k": "g", "a": a, "d": d}


## escape_board 의 격자 종류 문자열 → 번호.
static func type_index(t: String) -> int:
	if t == EscapeBoard.BOMB:
		return BOMB_T
	var i := Board.PIECES.find(t)
	return GARBAGE_T if i < 0 else i


static func type_color(i: int) -> Color:
	if i >= 0 and i < Board.PIECES.size():
		return Board.COLORS[Board.PIECES[i]]
	if i == BOMB_T:
		return BOMB_COLOR
	return EscapeBoard.GARBAGE_COLOR
