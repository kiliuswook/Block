extends Node2D
## 판 방해 요소 셋 (2026-12-09 원더 "폭탄 블록 같은 방해요소 2~3가지 추가로 기획 후 적용") —
## docs/systems/hazards.md. 폭탄(escape_board "무한 폭탄")과 따로 돈다. 판(EscapeBoard)의 자식 노드로
## 붙어 판 좌표에 그린다. 대전(battle_board)·협동(coop_board)만 켠다(`board.hazards`) — PC·스테이지는 없음.
##   ① 가시 블록 (SPIKE "K") — 예고 뒤 혼자 떨어져 쌓인 블록 위에 앉는 테트로미노 모양(4칸) 가시 덩어리.
##      닿으면 즉사(떨어지는 중에도). 2026-12-11 원더 "1*1 이 아니라 실제 블록 모양으로".
##      SPIKE_LIFE 초 뒤 부서져 사라진다. 줄로 지우거나 무기·폭탄·번개로 부술 수 있다.
##   ② 번개 — 냥이 열에 예고 뒤 내리친다. 그 열의 맨 위 블록 윗면까지 있는 냥이는 즉사, 맨 위 블록 하나는 부서진다.
##      블록 지붕(처마) 밑에 있으면 산다.
##   ③ 불덩이 — 냥이 높이의 가로 줄에 예고 뒤 한쪽 벽에서 날아온다. 닿으면 즉사. 블록에 부딪히면 그 칸을 태워
##      부수고 사라진다(블록 뒤에 숨기 · 점프로 넘기).
## 수치는 모두 Claude 가 잡은 제안값이다 (hazards.md 2절).

const UiKit := preload("res://core/scripts/ui_kit.gd")
const SPIKE := "K"  # 2026-12-10: "S" 는 S 테트로미노와 겹쳐 놓은 S 블록이 가시로 바뀌었다 — 블록 종류에 없는 글자
## [층, 다음까지 초] 점 사이를 곧게 잇고, 마지막 점 뒤로는 마지막 값 (EscapeBoard.lava_curve_speed)
const SPIKE_FIRST_FLOOR := 15
const SPIKE_CURVE := [[15, 22.0], [60, 16.0], [120, 11.0], [200, 8.0]]
const SPIKE_WARN := 1.0
const SPIKE_HANG := 1.5  # 예고 동안 매달린 자리 — 화면 맨 위에서 칸 수 (2026-12-10)
const SPIKE_FALL := 7.0  # 칸/초
const SPIKE_LIFE := 8.0  # 앉은 뒤 이만큼 지나면 부서진다 (초)
const SPIKE_MAX := 2  # 판에 한꺼번에 있는 가시 덩어리 수 (떨어지는 것 포함)
const SPIKE_REACH := 2  # 덩어리의 가장 가까운 열이 냥이 열 ± 이 칸 안 (냥이가 선 열은 덮지 않는다)
const SPIKE_ART := 0.72  # art_spike.png 에서 몸통이 차지하는 폭 — 몸통이 칸에 딱 맞게 그린다
const BOLT_FIRST_FLOOR := 25
const BOLT_CURVE := [[25, 20.0], [80, 14.0], [150, 10.0], [200, 8.0]]
const BOLT_WARN := 1.2
const BOLT_SHOW := 0.35  # 번개 그림이 남는 시간
const FIRE_FIRST_FLOOR := 35
const FIRE_CURVE := [[35, 20.0], [100, 13.0], [200, 9.0]]
const FIRE_WARN := 1.2
const FIRE_SPEED := 8.0  # 칸/초
const FIRST_DELAY := 4.0  # 시작 층에 닿고 첫 것까지 (초)
const HAZ_GAP := 2.5  # 서로 다른 방해 요소의 예고가 이만큼보다 붙지 않게 (초)

var board: EscapeBoard
var spike_t := FIRST_DELAY
var bolt_t := FIRST_DELAY
var fire_t := FIRST_DELAY
var gap_t := 0.0
var spike_drops: Array = []  # [왼쪽 열, 윗변 y(px), 남은 예고 초, 블록 종류("I"…"L"), 회전]
var spike_life := {}  # Vector2i -> 남은 초
var bolts: Array = []  # [열, 남은 예고 초, 친 뒤 흐른 초(-1 = 아직), 멈춘 y(px)]
var fires: Array = []  # [줄, 방향(+1 = 왼쪽에서), 남은 예고 초, 가운데 x(px)]
var counts := {"spike": 0, "bolt": 0, "fire": 0}  # 시험·기록용


func reset() -> void:
	spike_t = FIRST_DELAY
	bolt_t = FIRST_DELAY
	fire_t = FIRST_DELAY
	gap_t = 0.0
	spike_drops.clear()
	spike_life.clear()
	bolts.clear()
	fires.clear()
	counts = {"spike": 0, "bolt": 0, "fire": 0}
	queue_redraw()


static func gap_of(curve: Array, f: int) -> float:
	return EscapeBoard.lava_curve_speed(curve, f) if f < int(curve[-1][0]) else float(curve[-1][1])


## 시계는 폭탄과 같다 — 냥이가 움직일 수 있을 때만 흐른다.
func _clock() -> bool:
	return board.playing and not board.fever_on() and (not board.block_turn() or board.aim)


func step(delta: float) -> void:
	if board == null or not _clock():
		queue_redraw()
		return
	var f := board.diff_floor()  # 판 난이도 앞당김 포함 (docs/systems/match_difficulty.md)
	gap_t = maxf(gap_t - delta, 0.0)
	spike_t = _tick(spike_t, delta, f, SPIKE_FIRST_FLOOR, SPIKE_CURVE, _spawn_spike)
	bolt_t = _tick(bolt_t, delta, f, BOLT_FIRST_FLOOR, BOLT_CURVE, _spawn_bolt)
	fire_t = _tick(fire_t, delta, f, FIRE_FIRST_FLOOR, FIRE_CURVE, _spawn_fire)
	_step_spikes(delta)
	if board.playing:
		_step_bolts(delta)
	if board.playing:
		_step_fires(delta)
	queue_redraw()


## 다음까지 남은 시간을 줄이고, 다 되면 낸다 (다른 예고와 붙으면 잠깐 미룬다).
func _tick(t: float, delta: float, f: int, first: int, curve: Array, spawn: Callable) -> float:
	if f < first:
		return FIRST_DELAY
	t -= delta
	if t > 0.0:
		return t
	if gap_t > 0.0:
		return gap_t
	if spawn.call():
		gap_t = HAZ_GAP
		return gap_of(curve, f)
	return 1.0  # 낼 자리가 없었다 — 1초 뒤 다시


func _target() -> Player:
	var alive := board.hazard_targets()
	return null if alive.is_empty() else alive[randi() % alive.size()]


func _col_of(p: Player) -> int:
	return clampi(int(floor(p.position.x / board.CELL)), 0, board.COLS - 1)


## 열 x 의 맨 위 쌓인 칸 줄 (없으면 rows).
func _top_row(x: int) -> int:
	var top := board.rows
	for c: Vector2i in board.grid:
		if c.x == x and c.y < top:
			top = c.y
	return top


## 칸 하나를 부순다 (폭발과 같은 연출). 암반은 그대로, 폭탄은 곧 터진다. 부쉈으면 true.
func _break(q: Vector2i) -> bool:
	if not board.grid.has(q) or board.anchor.has(q):
		return false
	if str(board.grid[q]) == EscapeBoard.BOMB:
		board.bomb_fuse[q] = minf(float(board.bomb_fuse.get(q, EscapeBoard.BOMB_FUSE)), EscapeBoard.BOMB_CHAIN)
		return true
	board._spawn_shards(board._cell_rect(q).get_center(), board._cell_color(board.grid[q]), 4, 1.3)
	board.break_fx.append([q, 0.0])
	if board.ore.has(q):
		board._bank_ore(q, EscapeBoard.ORE_VALUE)
	board.grid.erase(q)
	board.cracked.erase(q)
	board.ore.erase(q)
	spike_life.erase(q)
	return true


func _settle() -> void:
	if board.mode == EscapeBoard.Mode.ENDLESS and board.playing:
		board._settle_grid()


# --- ① 가시 블록 -----------------------------------------------------------------


func _spawn_spike() -> bool:
	if spike_drops.size() + _spike_groups() >= SPIKE_MAX:
		return false
	var p := _target()
	if p == null:
		return false
	var col := _col_of(p)
	var busy := board._bomb_busy_cols()
	for e: Array in spike_drops:
		for d: Vector2i in _spike_shape(e):
			busy[int(e[0]) + d.x] = true
	for e: Array in board.bomb_drops:
		busy[int(e[0])] = true
	# 실제 블록(테트로미노) 모양 — 종류·회전은 무작위, 냥이가 선 열은 덮지 않고 가장 가까운 열이 ±REACH 안
	var types: Array = Board.PIECES.duplicate()
	types.shuffle()
	for t: String in types:
		var rot := randi() % 4
		var cells := _shape(t, rot)
		var w := 0
		for d: Vector2i in cells:
			w = maxi(w, d.x + 1)
		var spots: Array = []
		for ax in range(0, board.COLS - w + 1):
			var ok := true
			var near := 99
			for d: Vector2i in cells:
				var x := ax + d.x
				if x == col or busy.has(x):
					ok = false
					break
				near = mini(near, absi(x - col))
			if ok and near <= SPIKE_REACH:
				spots.append(ax)
		if spots.is_empty():
			continue
		spike_drops.append([int(spots[randi() % spots.size()]), _spike_hang_y(), SPIKE_WARN, t, rot])
		counts.spike += 1
		Sfx.play("fuse", 0.6)
		return true
	return false


## 판에 앉아 있는 가시 덩어리 수 (칸 수를 4로 나눠 어림한다 — 부서지거나 지워진 칸이 있어도 덩어리 하나로).
func _spike_groups() -> int:
	return (spike_life.size() + 3) / 4


## 블록 종류·회전의 네 칸을 왼쪽 위 (0, 0) 기준으로 당겨 놓는다.
static func _shape(t: String, rot: int) -> Array:
	var raw: Array = Board.SHAPES.get(t, Board.SHAPES["O"])[posmod(rot, 4)]
	var mx := 99
	var my := 99
	for d: Vector2i in raw:
		mx = mini(mx, d.x)
		my = mini(my, d.y)
	var out: Array = []
	for d: Vector2i in raw:
		out.append(Vector2i(d.x - mx, d.y - my))
	return out


func _spike_shape(e: Array) -> Array:
	if e.size() < 5:
		return [Vector2i.ZERO]  # 옛 판 흐름(한 칸)
	return _shape(str(e[3]), int(e[4]))


func _step_spikes(delta: float) -> void:
	var cell := float(board.CELL)
	var i := 0
	while i < spike_drops.size():
		var e: Array = spike_drops[i]
		var shape := _spike_shape(e)
		var ax := int(e[0])
		if float(e[2]) > 0.0:
			# 예고 동안 가시 블록 자체가 화면 맨 위 그 열에 매달려 있다가 그 자리에서 떨어진다
			# (2026-12-10 원더 "갑자기 바뀌니깐 대응을 못하겠어 — 생성부터 가시 상태로 내려오도록":
			# 예전엔 예고 그림이 화면 안쪽에서 깜빡이다 사라지고 화면 밖 위에서 새로 떨어졌다)
			e[2] = maxf(float(e[2]) - delta, 0.0)
			e[1] = _spike_hang_y()
			_spike_touch(ax, float(e[1]), shape)  # 매달린 가시도 닿으면 즉사 (떨어지는 것과 같다)
			if not board.playing:
				return
			i += 1
			continue
		var oy := float(e[1])
		# 덩어리째 떨어진다 — 네 칸 중 가장 먼저 닿는 칸에서 멈춘다(위에서 막 쌓인 칸 속이면 그 위로)
		var land_y := INF
		for d: Vector2i in shape:
			var x := ax + d.x
			var first := board.rows
			for c: Vector2i in board.grid:
				if c.x == x and c.y < first and float(c.y) * cell >= oy + d.y * cell - 0.5:
					first = c.y
			land_y = minf(land_y, float(first - 1 - d.y) * cell)
		e[1] = minf(oy + SPIKE_FALL * cell * delta, land_y)
		_spike_touch(ax, float(e[1]), shape)
		if not board.playing:
			return
		if float(e[1]) >= land_y:
			var row := int(round(land_y / cell))
			var put: Array = []
			for d: Vector2i in shape:
				put.append(Vector2i(ax + d.x, row + d.y))
			if board._cells_hit_loose(put, -1):
				i += 1
				continue  # 놓은 블록이 지나는 중 — 비킬 때까지
			spike_drops.remove_at(i)
			for c: Vector2i in put:
				board.grid[c] = SPIKE
				board.cracked.erase(c)
				board.ore.erase(c)
				spike_life[c] = SPIKE_LIFE
			var mid := Vector2((ax + 1.0) * cell, (row + 2.0) * cell)
			board.shake(4.0)
			board._spawn_dust(mid, 6, 0.7)
			Sfx.play("land", 0.8)
			continue
		i += 1
	# 앉은 가시: 칸이 옮겨졌으면(줄 지우기·내려앉음) 새 자리에서 시간을 다시 잰다
	for c: Vector2i in spike_life.keys():
		if not board.grid.has(c) or str(board.grid[c]) != SPIKE:
			spike_life.erase(c)
	var crumble: Array = []
	for c: Vector2i in board.grid:
		if str(board.grid[c]) != SPIKE:
			continue
		if not spike_life.has(c):
			spike_life[c] = SPIKE_LIFE
		spike_life[c] = float(spike_life[c]) - delta
		if float(spike_life[c]) <= 0.0:
			crumble.append(c)
		var hit := board._cell_rect(c).grow(2.0)
		for p: Player in board.hazard_targets():
			if hit.intersects(p.rect()):
				board.hazard_kill(p, "spike")
		if not board.playing:
			return
	if not crumble.is_empty():
		for c: Vector2i in crumble:
			_break(c)
		Sfx.play("break", 0.8)
		_settle()


## 매달리거나 떨어지는 가시 덩어리의 칸에 닿은 냥이는 즉사.
func _spike_touch(ax: int, oy: float, shape: Array) -> void:
	var cell := float(board.CELL)
	for d: Vector2i in shape:
		var hr := Rect2(Vector2((ax + d.x) * cell, oy + d.y * cell), Vector2(cell, cell)).grow(-cell * 0.12)
		for p: Player in board.hazard_targets():
			if hr.intersects(p.rect()):
				board.hazard_kill(p, "spike")
		if not board.playing:
			return


# --- ② 번개 ----------------------------------------------------------------------


func _spawn_bolt() -> bool:
	if not bolts.is_empty():
		return false
	var p := _target()
	if p == null:
		return false
	bolts.append([_col_of(p), BOLT_WARN, -1.0, 0.0])
	counts.bolt += 1
	Sfx.play("fuse", 1.5, -4.0)
	return true


func _step_bolts(delta: float) -> void:
	var cell := float(board.CELL)
	var i := 0
	while i < bolts.size():
		var e: Array = bolts[i]
		if float(e[2]) >= 0.0:
			e[2] = float(e[2]) + delta
			if float(e[2]) >= BOLT_SHOW:
				bolts.remove_at(i)
				continue
			i += 1
			continue
		e[1] = float(e[1]) - delta
		if float(e[1]) > 0.0:
			i += 1
			continue
		# 친다
		var x := int(e[0])
		var top := _top_row(x)
		var stop_y := float(top) * cell
		e[2] = 0.0
		e[3] = stop_y
		var zone := Rect2(Vector2(x * cell + cell * 0.12, -1e7), Vector2(cell * 0.76, stop_y + 1e7))
		for p: Player in board.hazard_targets():
			if zone.intersects(p.rect()):
				board.hazard_kill(p, "bolt")
		var mid := Vector2((x + 0.5) * cell, stop_y)
		board.rings.append([mid, 0.0, cell * 1.6, Color(1.0, 0.95, 0.4)])
		board._spawn_dust(mid, 8, 1.0)
		board.shake(EscapeBoard.SHAKE_MAX * 0.5)
		GameState.haptic(0.7, 0.2)
		Sfx.play("impact", 1.3)
		Sfx.play("bomb", 1.6, -6.0)
		if board.playing and top < board.rows and _break(Vector2i(x, top)):
			_settle()
		if not board.playing:
			return
		i += 1


# --- ③ 불덩이 --------------------------------------------------------------------


func _spawn_fire() -> bool:
	if not fires.is_empty():
		return false
	var p := _target()
	if p == null:
		return false
	var cell := float(board.CELL)
	var row := int(floor(p.position.y / cell))
	var dir := 1 if randf() < 0.5 else -1
	var x0 := -cell * 0.6 if dir > 0 else board.COLS * cell + cell * 0.6
	fires.append([row, dir, FIRE_WARN, x0])
	counts.fire += 1
	Sfx.play("puff", 0.7)
	return true


func _step_fires(delta: float) -> void:
	var cell := float(board.CELL)
	var i := 0
	while i < fires.size():
		var e: Array = fires[i]
		if float(e[2]) > 0.0:
			e[2] = maxf(float(e[2]) - delta, 0.0)
			if float(e[2]) <= 0.0:
				Sfx.play("dash", 0.7)
			i += 1
			continue
		var row := int(e[0])
		var dir := int(e[1])
		var x := float(e[3]) + dir * FIRE_SPEED * cell * delta
		e[3] = x
		var cy := (row + 0.5) * cell
		var r := cell * 0.38
		var gone := false
		var lead := Vector2i(int(floor((x + dir * r) / cell)), row)
		if lead.x >= 0 and lead.x < board.COLS and board.grid.has(lead):
			var mid := Vector2(x, cy)
			if _break(lead):
				_settle()
			board._spawn_dust(mid, 8, 1.0)
			board.rings.append([mid, 0.0, cell * 1.2, Color(1.0, 0.55, 0.15)])
			board.shake(4.0)
			Sfx.play("bomb", 1.3, -8.0)
			gone = true
		if not gone:
			var hit := Rect2(Vector2(x - r, cy - r), Vector2(r, r) * 2.0)
			for p: Player in board.hazard_targets():
				if hit.intersects(p.rect()):
					board.hazard_kill(p, "fire")
			if not board.playing:
				return
		if gone or x < -cell * 2.0 or x > (board.COLS + 2) * cell:
			fires.remove_at(i)
			continue
		i += 1


# --- 그림 --------------------------------------------------------------------------


func _draw() -> void:
	if board == null:
		return
	var cell := float(board.CELL)
	var t := Time.get_ticks_msec() / 1000.0
	var blink := 0.5 + 0.5 * sin(t * 16.0)
	var vt := board._view_top_y()
	var vb := board._view_bottom_y()
	if is_inf(vb):
		vb = board.rows * cell
	# 앉은 가시 블록 (격자 칸은 판이 회색으로 그려 두었다 — 위에 가시 그림을 덮는다)
	var spike_tex := UiKit.tex("art_spike.png")
	for c: Vector2i in board.grid:
		if str(board.grid[c]) != SPIKE:
			continue
		var rr := board._cell_rect(c)
		var left := float(spike_life.get(c, SPIKE_LIFE))
		var a := 1.0 if left > 2.0 else 0.55 + 0.45 * blink  # 곧 부서진다 — 깜빡인다
		_paint(spike_tex, _spike_rect(rr), a, Color(0.42, 0.24, 0.55), true)
	# 가시 예고·낙하
	for e: Array in spike_drops:
		var shape := _spike_shape(e)
		var ax := int(e[0])
		var oy := float(e[1])
		if float(e[2]) > 0.0:
			var cols := {}
			var low := 0
			for d: Vector2i in shape:
				cols[ax + d.x] = true
				low = maxi(low, d.y)
			for x: int in cols:
				var bottom := minf(vb, float(_top_row(x)) * cell)
				var band := Rect2(Vector2(x * cell, vt), Vector2(cell, maxf(bottom - vt, cell)))
				draw_rect(band, Color(0.75, 0.35, 1.0, 0.10 + 0.14 * blink))
				draw_rect(band, Color(0.8, 0.45, 1.0, 0.35 + 0.4 * blink), false, 3.0)
			var wob := Vector2(sin(t * 40.0) * cell * 0.04, 0.0)  # 곧 떨어진다 — 살짝 떤다
			for d: Vector2i in shape:
				var r := Rect2(Vector2((ax + d.x) * cell, oy + d.y * cell) + wob, Vector2(cell, cell))
				_paint(spike_tex, _spike_rect(r), 1.0, Color(0.42, 0.24, 0.55), true)
			var w := 0
			for d: Vector2i in shape:
				w = maxi(w, d.x + 1)
			_mark("!", Vector2((ax + w * 0.5) * cell, oy + (low + 1) * cell + cell * 0.8))
		else:
			for d: Vector2i in shape:
				var r := Rect2(Vector2((ax + d.x) * cell, oy + d.y * cell), Vector2(cell, cell))
				_paint(spike_tex, _spike_rect(r), 1.0, Color(0.42, 0.24, 0.55), true)
	# 번개
	var cloud := UiKit.tex("art_bolt.png")
	for e: Array in bolts:
		var x := float(e[0]) * cell
		var cx := x + cell * 0.5
		var cloud_r := Rect2(Vector2(cx - cell * 0.75, vt + cell * 0.1), Vector2(cell * 1.5, cell * 1.5))
		if float(e[2]) < 0.0:
			var bottom := minf(vb, float(_top_row(int(e[0]))) * cell)
			draw_rect(Rect2(Vector2(x, vt), Vector2(cell, maxf(bottom - vt, cell))), Color(1.0, 0.92, 0.3, 0.10 + 0.16 * blink))
			draw_rect(Rect2(Vector2(x, vt), Vector2(cell, maxf(bottom - vt, cell))), Color(1.0, 0.9, 0.3, 0.4 + 0.45 * blink), false, 3.0)
			_paint(cloud, cloud_r, 1.0, Color(0.35, 0.4, 0.5))
			_mark("!", cloud_r.get_center() + Vector2(0.0, cell * 1.3))
		else:
			var k := 1.0 - float(e[2]) / BOLT_SHOW
			var stop_y := float(e[3])
			var pts := PackedVector2Array()
			var y := vt + cell * 1.2
			var side := 1.0
			pts.append(Vector2(cx, y))
			while y < stop_y:
				y = minf(y + cell * 0.7, stop_y)
				side = -side
				pts.append(Vector2(cx + side * cell * 0.22 * (1.0 if y < stop_y else 0.0), y))
			draw_rect(Rect2(Vector2(x - cell * 0.3, vt), Vector2(cell * 1.6, stop_y - vt)), Color(1.0, 1.0, 0.8, 0.25 * k))
			if pts.size() >= 2:
				draw_polyline(pts, Color(1.0, 0.95, 0.45, k), 16.0)
				draw_polyline(pts, Color(1.0, 1.0, 1.0, k), 6.0)
			_paint(cloud, cloud_r, k, Color(0.35, 0.4, 0.5))
	# 불덩이
	var fire_tex := UiKit.tex("art_fireball.png")
	for e: Array in fires:
		var cy := (int(e[0]) + 0.5) * cell
		var dir := int(e[1])
		if float(e[2]) > 0.0:
			var band := Rect2(Vector2(0.0, int(e[0]) * cell), Vector2(board.COLS * cell, cell))
			draw_rect(band, Color(1.0, 0.45, 0.1, 0.10 + 0.14 * blink))
			draw_rect(band, Color(1.0, 0.5, 0.15, 0.35 + 0.4 * blink), false, 3.0)
			var edge := Vector2(cell * 0.6 if dir > 0 else board.COLS * cell - cell * 0.6, cy)
			_paint_fire(fire_tex, edge, dir, 0.6 + 0.4 * blink)
			_mark("!", edge + Vector2(dir * cell * 1.1, 0.0))
		else:
			_paint_fire(fire_tex, Vector2(float(e[3]), cy), dir, 1.0)


## 예고 중인 가시 블록이 매달리는 높이 — 화면 맨 위 한 칸 아래(위 계기판에 덜 가리게).
func _spike_hang_y() -> float:
	return board._view_top_y() + float(board.CELL) * SPIKE_HANG


func _spike_rect(cell_rect: Rect2) -> Rect2:
	if UiKit.tex("art_spike.png") == null:
		return cell_rect
	var s := cell_rect.size / SPIKE_ART
	return Rect2(cell_rect.get_center() - s * 0.5, s)


func _paint(tex: Texture2D, r: Rect2, a: float, fallback: Color, block := false) -> void:
	if tex != null:
		draw_texture_rect(tex, r, false, Color(1, 1, 1, a))
		return
	if block:
		draw_rect(r, Color(fallback, a))
		var n := 4
		for k in n:
			var x0 := r.position.x + r.size.x * float(k) / n
			draw_colored_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x0 + r.size.x / n, r.position.y),
					Vector2(x0 + r.size.x / n * 0.5, r.position.y - r.size.y * 0.3)]), Color(0.85, 0.85, 0.9, a))
	else:
		draw_circle(r.get_center(), r.size.x * 0.45, Color(fallback, a))


## 불덩이 그림은 오른쪽을 보고 있다 — 왼쪽으로 가면 뒤집는다.
func _paint_fire(tex: Texture2D, at: Vector2, dir: int, a: float) -> void:
	var s := float(board.CELL) * 1.5
	draw_set_transform(at, 0.0, Vector2(float(dir), 1.0))
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2(-s * 0.65, -s * 0.5), Vector2(s, s)), false, Color(1, 1, 1, a))
	else:
		draw_circle(Vector2.ZERO, s * 0.3, Color(1.0, 0.5, 0.1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _mark(s: String, at: Vector2) -> void:
	# 폭탄 예고(_bomb_digit)와 같은 모양 — 잉크 테를 두른 노란 글자
	for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3),
			Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		UiKit.text(self, s, at + o, 52, UiKit.INK, true, 1)
	UiKit.text(self, s, at, 52, Color(1.0, 0.92, 0.35), true, 1)
