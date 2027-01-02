extends Node2D
## 판 방해 요소 셋 (2026-12-09 원더 "폭탄 블록 같은 방해요소 2~3가지 추가로 기획 후 적용") —
## docs/systems/hazards.md. 폭탄(escape_board "무한 폭탄")과 따로 돈다. 판(EscapeBoard)의 자식 노드로
## 붙어 판 좌표에 그린다. 대전(battle_board)·협동(coop_board)만 켠다(`board.hazards`) — PC·스테이지는 없음.
##   ① 가시 블록 (SPIKE "K") — 일반 블록 순서 안에 섞여 나오는 가시 테트로미노. 차례가 되면 다음에 뽑는 블록이
##      가시 블록이 되고(NEXT 판에도 가시 모습), 그 블록이 일반 블록처럼 떨어져 앉으면 네 칸이 가시 칸이 된다.
##      닿으면 즉사(떨어지는 중에도). 2026-12-11 원더 "1*1 이 아니라 실제 블록 모양으로" →
##      같은 날 "일반 블록 나오는 순서에 맞춰서 나오게, 다음 블록에도 보이게".
##      SPIKE_LIFE 초 뒤 부서져 사라진다. 줄로 지우거나 무기·폭탄·번개로 부술 수 있다.
##   ② 번개 — 냥이 열에 예고 뒤 내리친다. 그 열의 맨 위 블록 윗면까지 있는 냥이는 즉사, 맨 위 블록 하나는 부서진다.
##      블록 지붕(처마) 밑에 있으면 산다.
##   ③ 불덩이 — 가로 한 줄을 끝까지 가로지르며 닿은 칸을 부순다. 블록 뒤도 위험하다.
## 수치는 모두 Claude 가 잡은 제안값이다 (hazards.md 2절).

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Fx := preload("res://core/scripts/fx_sheet.gd")  # 이펙트 시트 (2026-12-19)
const SPIKE := "K"  # 2026-12-10: "S" 는 S 테트로미노와 겹쳐 놓은 S 블록이 가시로 바뀌었다 — 블록 종류에 없는 글자
## [층, 다음까지 초] 점 사이를 곧게 잇고, 마지막 점 뒤로는 마지막 값 (EscapeBoard.lava_curve_speed)
const SPIKE_FIRST_FLOOR := 15
const SPIKE_CURVE := [[15, 22.0], [60, 16.0], [120, 11.0], [200, 8.0]]
const SPIKE_LIFE := 8.0  # 앉은 뒤 이만큼 지나면 부서진다 (초)
const SPIKE_MAX := 2  # 판에 한꺼번에 있는 가시 블록 수 (NEXT·떨어지는 것 포함)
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
var spike_drops: Array = []  # 2026-12-11 부터 늘 비어 있다 (가시는 블록 순서로) — 협동 판 흐름 "sd" 자리만
var spike_pending := false  # 차례가 됐다 — 판이 다음에 뽑는 블록을 가시 블록으로 (take_spike)
var spike_pops := {}  # Expired cells only, purely visual.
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
	spike_pending = false
	spike_life.clear()
	spike_pops.clear()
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
	if not board.haz_manual:
		spike_t = _tick(spike_t, delta, f, SPIKE_FIRST_FLOOR, SPIKE_CURVE, _spawn_spike, &"spike")
		bolt_t = _tick(bolt_t, delta, f, BOLT_FIRST_FLOOR, BOLT_CURVE, _spawn_bolt, &"bolt")
		fire_t = _tick(fire_t, delta, f, FIRE_FIRST_FLOOR, FIRE_CURVE, _spawn_fire, &"fire")
	_step_spikes(delta)
	if board.playing:
		_step_bolts(delta)
	if board.playing:
		_step_fires(delta)
	queue_redraw()


## 종류를 골라 지금 하나 낸다 ("spike" · "bolt" · "fire", 싱글 무한모드). 낼 수 없으면 false.
func spawn_now(kind: String) -> bool:
	match kind:
		"spike": return _spawn_spike()
		"bolt": return _spawn_bolt()
		"fire": return _spawn_fire()
	return false


## 다음까지 남은 시간을 줄이고, 다 되면 낸다 (다른 예고와 붙으면 잠깐 미룬다).
func _tick(t: float, delta: float, f: int, first: int, curve: Array, spawn: Callable, kind: StringName) -> float:
	if f < first:
		return FIRST_DELAY
	t -= delta
	if t > 0.0:
		return t
	if gap_t > 0.0:
		return gap_t
	if board._defer_new_hazard(kind):
		return 0.0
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
func _break(q: Vector2i, fire := false) -> bool:
	if not board.grid.has(q) or board.anchor.has(q):
		return false
	if str(board.grid[q]) == EscapeBoard.BOMB:
		board.bomb_fuse[q] = minf(float(board.bomb_fuse.get(q, EscapeBoard.BOMB_FUSE)), EscapeBoard.BOMB_CHAIN)
		return true
	if fire:
		board.fire_break_fx(q, board.grid[q])
	else:
		board._spawn_shards(board._cell_rect(q).get_center(), board._cell_color(board.grid[q]), 4, 1.3)
		board.break_fx.append([q, 0.0])
	if board.ore.has(q):
		board._bank_ore(q, EscapeBoard.ORE_VALUE)
	if board.treats != null:
		board.treats.ice.erase(q)
		board.treats.fish.erase(q)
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
	if spike_pending or _spike_live() >= SPIKE_MAX:
		return false
	spike_pending = true  # 블록을 따로 내지 않는다 — 다음에 뽑는 블록이 가시 블록이 된다
	counts.spike += 1
	return true


## 판이 다음 블록을 뽑을 때 부른다: 가시 차례였으면 true (한 번만).
func take_spike() -> bool:
	if not spike_pending:
		return false
	spike_pending = false
	return true


## 판에 있는 가시 블록 수 — 앉은 덩어리(칸 수 ÷ 4 올림) + NEXT·매달린·떨어지는 가시 블록.
func _spike_live() -> int:
	var n := (spike_life.size() + 3) / 4
	if board.next_spike:
		n += 1
	if board.piece_spike and board.piece_type != "":
		n += 1
	for e: Dictionary in board.loose:
		if e.get("k", false):
			n += 1
	return n


## 지금 판에 떠 있는(아직 격자에 박히지 않은) 가시 블록들의 칸 묶음.
func _spike_pieces() -> Array:
	var out: Array = []
	if board.piece_spike and board.piece_type != "":
		out.append(board._cells(board.piece_type, board.piece_rot, board.piece_pos))
	for e: Dictionary in board.loose:
		if e.get("k", false):
			out.append(board._loose_cells(e))
	return out


## 이 냥이가 가시에 닿았나 — 떠 있는 가시 블록(칸 안쪽 88%) · 앉은 가시 칸(칸 테두리 2px 까지).
## 앉은 칸은 격자 "K" 와 남은 시간표(spike_life)를 함께 본다: 서바이벌 온라인의 따라가는 기기는 격자가 판 흐름으로
## 와서 가시 칸이 방해 블록("G")으로 들어 있고, 가시 자리는 "hz.sl" 로 받은 spike_life 에만 있다 (2026-12-15).
func spike_hit(p: Player) -> bool:
	var cell := float(board.CELL)
	var r := p.rect()
	for cells: Array in _spike_pieces():
		for c: Vector2i in cells:
			if board._cell_rect(c).grow(-cell * 0.12).intersects(r):
				return true
	for c: Vector2i in spike_life:
		if board._cell_rect(c).grow(2.0).intersects(r):
			return true
	for c: Vector2i in board.grid:
		if str(board.grid[c]) == SPIKE and board._cell_rect(c).grow(2.0).intersects(r):
			return true
	return false


func _step_spikes(delta: float) -> void:
	var cell := float(board.CELL)
	# 떨어지는(매달린) 가시 블록도 닿으면 즉사 — 일반 블록처럼 깔리지 않아도
	for cells: Array in _spike_pieces():
		for c: Vector2i in cells:
			var hr := board._cell_rect(c).grow(-cell * 0.12)
			for p: Player in board.hazard_targets():
				if hr.intersects(p.rect()):
					board.hazard_kill(p, "spike")
			if not board.playing:
				return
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
			if _break(c) and board.has_method("paint_spike_face"):
				spike_pops[c] = 0.0
		Sfx.play("break", 0.8)
		_settle()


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
		var previous := float(e[3])
		var x := previous + dir * FIRE_SPEED * cell * delta
		e[3] = x
		var cy := (row + 0.5) * cell
		var r := cell * 0.38
		# Sweep every crossed column once, even when a slow frame spans multiple cells.
		var first := floori((previous + dir * r) / cell) + dir
		var last := floori((x + dir * r) / cell)
		var broken := false
		var settle := false
		for col in range(first, last + dir, dir):
			if col < 0 or col >= board.COLS:
				continue
			var q := Vector2i(col, row)
			if board.grid.has(q):
				var bomb := str(board.grid[q]) == EscapeBoard.BOMB
				if _break(q, true) and not bomb:
					broken = true
					settle = true
			elif board.burn_moving_cell(q):
				broken = true
		if broken:
			Sfx.play("break", 1.1, -7.0)
			if settle:
				_settle()
			board.queue_redraw()
			if not board.playing:
				return
		var hit := Rect2(minf(previous, x) - r, cy - r, absf(x - previous) + 2.0 * r, 2.0 * r)
		for p: Player in board.hazard_targets():
			if hit.intersects(p.rect()):
				board.hazard_kill(p, "fire")
		if not board.playing:
			return
		if x < -cell * 2.0 or x > (board.COLS + 2) * cell:
			fires.remove_at(i)
			continue
		i += 1


# --- 그림 --------------------------------------------------------------------------


const SPIKE_SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func _spike_mask(c: Vector2i, moving: Array) -> int:
	var mask := 0
	for i in 4:
		var near: Vector2i = c + SPIKE_SIDES[i]
		if (moving.has(near) if not moving.is_empty() else board.grid.get(near) == SPIKE):
			mask |= 1 << i
	return mask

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
	var faces := board.has_method("paint_spike_face")
	var spike_tex := UiKit.tex("art_spike.png") if not faces else null
	# Separate CanvasItem: sample the current camera even if the board paints later.
	var window := board._block_draw_window()
	var clip_faces := window.has_area()
	var first := floori(window.position.y / cell)
	var last := floori(window.end.y / cell)
	for c: Vector2i in board.grid:
		if clip_faces and (c.y < first or c.y > last):
			continue
		if str(board.grid[c]) != SPIKE:
			continue
		var rr := board._cell_rect(c)
		var left := float(spike_life.get(c, SPIKE_LIFE))
		var a := 1.0 if left > 2.0 else 0.55 + 0.45 * blink  # 곧 부서진다 — 깜빡인다
		if faces:
			board.call("paint_spike_face", self, rr, 1.0, false, left, _spike_mask(c, []))
		else:
			_paint(spike_tex, _spike_rect(rr), a, Color(0.42, 0.24, 0.55), true)
	# 떨어지는 가시 블록 — 판이 블록 색으로 그린 칸 위에 가시 그림을 덮는다
	for cells: Array in _spike_pieces():
		for c: Vector2i in cells:
			if clip_faces and (c.y < first or c.y > last):
				continue
			if faces:
				board.call("paint_spike_face", self, board._cell_rect(c), 1.0, false, SPIKE_LIFE, _spike_mask(c, cells))
			else:
				_paint(spike_tex, _spike_rect(board._cell_rect(c)), 1.0, Color(0.42, 0.24, 0.55), true)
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
			if board.jelly_hazards != null:
				board.jelly_hazards.cloud(self, cloud_r.get_center(), float(e[1]), BOLT_WARN)
			else:
				_paint(cloud, cloud_r, 1.0, Color(0.35, 0.4, 0.5))
			_mark("!", cloud_r.get_center() + Vector2(0.0, cell * 1.3))
		else:
			var k := 1.0 - float(e[2]) / BOLT_SHOW
			var stop_y := float(e[3])
			if board.jelly_hazards != null:
				draw_rect(Rect2(Vector2(x-cell*.3,vt),Vector2(cell*1.6,stop_y-vt)),Color(1,1,.8,.25*k))
				board.jelly_hazards.bolt(self, Vector2(cx,vt+cell*1.2), stop_y, float(e[2]), k)
				continue
			var pts := PackedVector2Array()
			var y := vt + cell * 1.2
			var side := 1.0
			pts.append(Vector2(cx, y))
			while y < stop_y:
				y = minf(y + cell * 0.7, stop_y)
				side = -side
				pts.append(Vector2(cx + side * cell * 0.22 * (1.0 if y < stop_y else 0.0), y))
			draw_rect(Rect2(Vector2(x - cell * 0.3, vt), Vector2(cell * 1.6, stop_y - vt)), Color(1.0, 1.0, 0.8, 0.25 * k))
			if Fx.tex("fx_bolt") != null:  # 2026-12-19: 코드 지그재그 선 → 잉크 테 번개 마디 시트(fx_bolt), 마디마다 다른 갈래가 번쩍인다
				var bw := cell * 1.0
				var bh := bw * 2.0
				var by := vt + cell * 1.2
				var seg_i := 0
				var fr := Fx.loop_frame("fx_bolt", t, 16.0)
				while by < stop_y:
					var hh := minf(bh, stop_y - by)
					var tx := Fx.tex("fx_bolt")
					var sr := Fx.src("fx_bolt", (fr + seg_i) % 4)
					sr.size.y *= hh / bh
					draw_texture_rect_region(tx, Rect2(cx - bw * 0.5, by, bw, hh), sr, Color(1, 1, 1, clampf(k * 1.6, 0.0, 1.0)))
					by += bh
					seg_i += 1
			elif pts.size() >= 2:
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
	if board.jelly_hazards != null:
		board.jelly_hazards.fire(self, at, dir, a, Time.get_ticks_msec()/1000.0)
		return
	var s := float(board.CELL) * 1.5
	draw_set_transform(at, 0.0, Vector2(float(dir), 1.0))
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2(-s * 0.65, -s * 0.5), Vector2(s, s)), false, Color(1, 1, 1, a))
	else:
		draw_circle(Vector2.ZERO, s * 0.3, Color(1.0, 0.5, 0.1, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _mark(s: String, at: Vector2) -> void:
	# 2026-12-19: 위험 예고 "!" 는 잉크 테 노란 배지 시트(fx_warn 4칸, 12fps 로 통통 튄다)
	if s == "!" and Fx.tex("fx_warn") != null:
		var d := float(board.CELL) * 1.15
		var t := Time.get_ticks_msec() / 1000.0
		Fx.draw_frame(self, "fx_warn", Fx.loop_frame("fx_warn", t), Rect2(at - Vector2(d, d) * 0.5, Vector2(d, d)))
		return
	# 폭탄 예고(_bomb_digit)와 같은 모양 — 잉크 테를 두른 노란 글자
	for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3),
			Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		UiKit.text(self, s, at + o, 52, UiKit.INK, true, 1)
	UiKit.text(self, s, at, 52, Color(1.0, 0.92, 0.35), true, 1)
