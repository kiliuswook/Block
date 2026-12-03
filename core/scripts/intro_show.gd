extends Control
## 인트로(30초) 애니매틱 — 크림이 구덩이에 빠졌다가 블록을 밟고 탈출하는 12컷.
## 영상 파일이 아니라 코드로 그린다(가로·세로 같은 코드). 아직 게임 흐름에는 연결하지 않았다 —
## `tests/intro_show_movie.tscn` 이 미리보기를 뽑는다. 컷·시각은 docs/systems/intro.md.
##
## 화면은 시각 `t` 하나로 정해지고, 우물이 나오는 컷(C3~C9 · C11)만 실제 보드(`escape_board.gd`)를
## SubViewport 에서 고정 시드 + 고정 스텝(1/60초)으로 돌린다. 냥이 입력은 컷마다 스크립트가 넣는다.
## 보드가 지갑·점수를 건드리므로 시작할 때 떠 두고 끝나면 되돌린다(저장은 그동안 막는다).
## class_name 없음 — preload 로 쓴다.

signal finished

const UiKit := preload("res://core/scripts/ui_kit.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const TitleLogo := preload("res://core/scripts/title_logo.gd")
const GachaMachine := preload("res://core/scripts/gacha_machine.gd")
const Fx := preload("res://core/scripts/gacha_show.gd")  # rays · ring · burst · oval
const BoardScript := preload("res://core/scripts/escape_board.gd")
const PlayerScript := preload("res://core/scripts/player.gd")

## 컷이 끝나는 시각 (초).
const C1 := 2.5
const C2 := 4.5
const C3 := 7.0
const C4 := 9.0
const C5 := 11.0
const C6 := 13.0
const C7 := 15.0
const C8 := 17.5
const C9 := 19.5
const C10 := 23.0
const C11 := 26.0
const LEN := 30.0
const HOLD := 29.0  # 마지막 1초는 멈춘 그림

const STEP := 1.0 / 60.0
const CELL := 64.0
const WELL_W := CELL * 10.0
const DEEP := 28  # C3 깊은 우물의 줄 수
const PREWARM := 0.2  # 보드 무대를 컷보다 이만큼 먼저 짓는다 (첫 프레임이 비지 않게)

## 자막 [시작, 끝, 문구]. 번역 키는 게임에 연결할 때 ui.csv 로 옮긴다.
const CAPTIONS := [
	[5.3, 6.45, "구덩이에 빠졌다옹…?"],
	[9.7, 10.95, "블록을 밟고 올라가자!"],
	[11.1, 12.95, "쌓고, 지우고"],
	[13.1, 14.95, "부수고, 부풀고"],
	[15.1, 17.4, "용암보다 빠르게!"],
	[21.0, 22.95, "16마리 냥이 친구들"],
]
const TAGLINE := "구덩이에 빠진 큐브 고양이의 탈출극"

const GRASS := Color("8fd65a")
const GRASS_DEEP := Color("5cae5c")
const EARTH := Color("b98556")
const PIT_OUT := Color("0d1424")  # 구덩이 컷에서 우물 바깥
const HOLE := Color("0a0d16")

## 크림 캔버스 기준 (cat_sprite.gd): 발 가운데.
const FEET := Vector2(125.0, 280.0)
const MUG_C := Vector2(130.0, 247.0)  # 배에 안은 머그잔 가운데

## C10 냥이 탑: [칸, 테트로미노 색] — 떨어지는 순서. 가로 3줄 / 세로 6줄.
const TOWER_H := [
	["O", [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]],
	["L", [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(2, 1)]],
	["J", [Vector2i(5, 0), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1)]],
	["I", [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]],
]
const TOWER_V := [
	["I", [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)]],
	["L", [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(1, 2)]],
	["J", [Vector2i(2, 1), Vector2i(2, 2), Vector2i(1, 3), Vector2i(2, 3)]],
	["T", [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(1, 5)]],
]
const TOWER_STEP := 0.125

var t := 0.0
var playing := false
var _stages := {}  # 이름 → Stage
var _skip: Button
var _keep := {}  # 시작할 때 떠 둔 GameState 값
var _sfx_mute := false


## 실제 보드 한 판을 담는 작은 무대.
class Stage extends RefCounted:
	var vp := SubViewport.new()
	var board: Node2D
	var player: Node2D
	var time := 0.0
	var acc := 0.0
	var mark := {}  # 이미 한 일
	var data := {}

	func _init(parent: Node, px: Vector2, mode: int, seed_i: int) -> void:
		vp.size = Vector2i(px)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		board = BoardScript.new()
		player = PlayerScript.new()
		player.name = "Player"
		player.skin_override = "cream"
		board.add_child(player)
		var cam := Camera2D.new()
		cam.name = "Cam"
		cam.enabled = false
		board.add_child(cam)
		vp.add_child(board)
		parent.add_child(vp)
		board.set_process(false)
		board.set_process_unhandled_key_input(false)
		player.set_physics_process(false)
		board.portrait_deck = 160.0
		seed(seed_i)
		var was := GameState.mode
		GameState.mode = mode
		board.start_game()
		GameState.mode = was
		board.fever_gauge = 0.0
		board.next_type = "L"
		board.piece_type = ""

	func first(key: String) -> bool:
		if mark.has(key):
			return false
		mark[key] = true
		return true

	## 고정 우물을 화면에 앉힌다 (가운데 x · 바닥 y · 배율).
	func fit(cx: float, floor_y: float, k: float) -> void:
		board.scale = Vector2(k, k)
		board.base_pos = Vector2(cx - WELL_W * k / 2.0, floor_y - board.rows * CELL * k)
		if board.shake_amt <= 0.01:
			board.position = board.base_pos

	func at(p: Vector2) -> Vector2:
		return board.position + p * board.scale.x

	func free_all() -> void:
		vp.queue_free()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_skip = Button.new()
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.text = tr("SHOP_GACHA_SKIP")
	UiKit.btn_normal(_skip, 28)
	_skip.pressed.connect(finish)
	add_child(_skip)


func play() -> void:
	t = 0.0
	playing = true
	visible = true
	_keep = {"gold": GameState.gold, "score": GameState.score, "save": GameState.save_enabled,
			"best": GameState.best_height, "mode": GameState.mode}
	GameState.save_enabled = false
	GameState.best_height = 0  # 기록선을 그리지 않는다
	var bus := AudioServer.get_bus_index("SFX")
	_sfx_mute = AudioServer.is_bus_mute(bus)
	AudioServer.set_bus_mute(bus, true)  # 소리는 다음 단계 — 보드 효과음이 새지 않게
	_skip.size = Vector2(200.0, 64.0)
	_skip.position = Vector2(size.x - 252.0, 60.0 if not _tall() else size.y * 0.085)
	queue_redraw()


func finish() -> void:
	if not playing:
		return
	playing = false
	visible = false
	for k: String in _stages:
		(_stages[k] as Stage).free_all()
	_stages.clear()
	GameState.gold = _keep.gold
	GameState.score = _keep.score
	GameState.best_height = _keep.best
	GameState.mode = _keep.mode
	GameState.save_enabled = _keep.save
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), _sfx_mute)
	randomize()
	finished.emit()


func _tall() -> bool:
	return size.y > size.x


func _process(delta: float) -> void:
	if not playing:
		return
	t += minf(delta, 0.05)
	if t >= LEN:
		finish()
		return
	_tick_stages(minf(delta, 0.05))
	queue_redraw()


# --- 보드 무대 ------------------------------------------------------------------


## [이름, 시작, 끝, 짓기, 한 스텝]
func _plan() -> Array:
	return [
		["pit", C2, C5, _make_pit, _step_pit],
		["clear", C5, C6, _make_clear, _step_clear],
		["dash", C6, C7, _make_dash, _step_dash],
		["puff", C6, C7, _make_puff, _step_puff],
		["lava", C7, C8, _make_lava, _step_lava],
		["fever", C8, C9, _make_fever, _step_fever],
		["escape", C10, C10 + 1.6, _make_escape, _step_escape],
	]


func _tick_stages(delta: float) -> void:
	for p: Array in _plan():
		var key: String = p[0]
		if t < float(p[1]) - PREWARM or t >= float(p[2]):
			if _stages.has(key):
				(_stages[key] as Stage).free_all()
				_stages.erase(key)
			continue
		if not _stages.has(key):
			_stages[key] = (p[3] as Callable).call()
			(p[4] as Callable).call(_stages[key], 0.0)
		if t < float(p[1]):
			continue
		var st: Stage = _stages[key]
		st.acc += delta
		while st.acc >= STEP:
			st.acc -= STEP
			st.time += STEP
			(p[4] as Callable).call(st, STEP)


func _stage_tex(key: String, r: Rect2) -> void:
	if _stages.has(key):
		draw_texture_rect((_stages[key] as Stage).vp.get_texture(), r, false)


func _wall(st: Stage, cells: Array) -> void:
	var types: Array = Board.COLORS.keys()
	for c: Vector2i in cells:
		st.board.grid[c] = types[_hi(c.x / 2 * 31 + c.y / 2 * 17, types.size())]


## 스크립트 입력으로 진짜 냥이 물리(`player.gd`의 이동·충돌)를 한 스텝 돌린다.
func _drive(st: Stage, dt: float, axis := 0.0, jump := false, dash := 0, flap := false) -> void:
	var p: Node2D = st.player
	p.squash_timer = maxf(p.squash_timer - dt, 0.0)
	p.flap_timer = maxf(p.flap_timer - dt, 0.0)
	if axis != 0.0:
		p.facing = int(signf(axis))
	if dash != 0:
		p.dash_timer = PlayerScript.DASH_TIME
		p.dash_dir = dash
		p.floating = false
	if p.knockback_timer > 0.0:
		p.knockback_timer -= dt
		p.velocity.x = p.knockback_vx
	elif p.dash_timer > 0.0:
		p.dash_timer -= dt
		p.velocity.x = p.dash_dir * PlayerScript.DASH_SPEED
	else:
		p.velocity.x = axis * PlayerScript.RUN_SPEED
	if jump and p.on_floor:
		p.velocity.y = PlayerScript.JUMP_VEL
	if flap:
		p._flap()
	if p.floating:
		p.velocity.y = minf(p.velocity.y + p.float_gravity * dt, p.float_max_fall)
	else:
		p.velocity.y = minf(p.velocity.y + PlayerScript.GRAVITY * dt, PlayerScript.MAX_FALL)
	p._apply_motion(dt)
	p.puff = move_toward(p.puff, 1.0 if p.floating else 0.0, dt / PlayerScript.PUFF_TIME)
	p.queue_redraw()


# C3~C5 — 구덩이. 냥이는 큰 그림으로 위에 따로 그리므로 보드의 냥이는 숨긴다.

func _pit_k() -> float:
	if t < C3 and not _tall():
		return size.y * 2.1 / 1080.0  # C3 은 크림을 더 가까이
	return size.x * 0.92 / WELL_W if _tall() else size.y * 1.5 / 1080.0


func _pit_floor() -> float:
	return size.y * (0.74 if _tall() else 0.80)


func _pit_rows() -> int:
	return int(floorf((_pit_floor() - (size.y * 0.10 if _tall() else 0.0)) / (CELL * _pit_k())))


func _make_pit() -> Stage:
	var st := Stage.new(self, size, GameState.MODE_CLASSIC, 3)
	st.player.visible = false
	st.board.rows = DEEP
	return st


func _step_pit(st: Stage, dt: float) -> void:
	var b: Node2D = st.board
	if st.time >= C3 - C2 and st.first("c4"):  # C4: 얕은 우물로 컷 전환, T 블록이 매달린다
		b.rows = _pit_rows()
		b.piece_type = "T"
		b.piece_rot = 0
		b.piece_ore = -1
		b.track_timer = 0.0
		b.piece_state = b.PieceState.TRACKING
		b.piece_pos = Vector2i(0, 0)
	var now := C2 + st.time
	var cat := _pit_cat(now)
	st.player.position = Vector2(cat.x, cat.y - 25.0)
	if b.piece_type != "":
		b.track_timer = minf(b.track_timer, 1.6)  # 스스로 놓지 않게 — 놓는 때는 아래가 정한다
	if st.mark.has("drop") or now >= 8.27:
		st.player.position.x = 8.0 * CELL  # 떨어지는 블록에 깔리지 않게 (그림은 _pit_cat 이 정한다)
	if now >= 8.27 and st.first("drop"):  # 냥이가 비킨 자리로 쿵
		b.loose.append({"t": "T", "r": 0, "p": b.piece_pos,
				"s": b.PieceState.FALLING, "ft": 0.0, "lt": 0.0, "o": -1, "f0": 0})
		st.data["col"] = b.piece_pos.x
		b.piece_type = ""
		b._hard_drop_loose()
		b.shake(22.0)
	if dt > 0.0:
		b._process(dt)
		if b.piece_type != "" and st.mark.has("drop"):
			b.piece_type = ""
	var fy := _pit_floor()
	if now < C3:
		fy = _pit_cam_floor(now)
	st.fit(size.x / 2.0, fy, _pit_k())
	b.queue_redraw()


## C3 카메라: 떨어지는 냥이를 따라 내려와 멈췄다가, 위로 틸트해 하늘 구멍을 본다.
func _pit_cam_floor(now: float) -> float:
	var deep := DEEP * CELL * _pit_k()
	var top := size.y * 0.22 + deep  # 하늘 구멍이 화면 위쪽에 걸리는 바닥 높이
	var base := _pit_floor()
	var y := maxf(base, size.y * 0.42 + (DEEP * CELL - _pit_cat(now).y) * _pit_k())  # 냥이를 따라
	return lerpf(y, top, smoothstep(6.2, 6.95, now))


## 구덩이 컷의 냥이 발 자리 (보드 좌표).
func _pit_cat(now: float) -> Vector2:
	var rows := float(DEEP) if now < C3 else float(_pit_rows())
	var ground := rows * CELL
	var mid := 4.5 * CELL
	if now < C3:
		var u := clampf((now - C2) / 0.72, 0.0, 1.0)
		return Vector2(WELL_W / 2.0, lerpf(CELL * 2.0, ground, u * u))
	if now < C4:
		var v := now - C3
		var x := WELL_W / 2.0
		x = lerpf(x, 2.5 * CELL, smoothstep(0.12, 0.38, v))
		x = lerpf(x, 7.2 * CELL, smoothstep(0.48, 0.76, v))
		x = lerpf(x, mid, smoothstep(0.80, 0.98, v))
		var y := ground
		# 깔리기 직전에 오른쪽으로 폴짝 피한다.
		var d := clampf((v - 1.24) / 0.20, 0.0, 1.0)
		if v >= 1.24:
			x = lerpf(x, 7.0 * CELL, d * (2.0 - d))
			y -= sin(d * PI) * CELL * 0.9
		return Vector2(x, y)
	# C5: 블록(바닥 줄 3칸 + 가운데 한 칸) 위로 두 번 폴짝.
	var w := now - C4
	var a := Vector2(7.0 * CELL, ground)
	var col := 3  # T 블록이 실제로 앉은 왼쪽 칸
	if _stages.has("pit"):
		col = int((_stages["pit"] as Stage).data.get("col", col))
	var b := Vector2((col + 2.5) * CELL, ground - CELL)
	var c := Vector2((col + 1.5) * CELL, ground - CELL * 2.0)
	if w < 0.35:
		return a
	if w < 0.65:
		return _arc(a, b, (w - 0.35) / 0.30, CELL * 1.2)
	if w < 0.80:
		return b
	if w < 1.10:
		return _arc(b, c, (w - 0.80) / 0.30, CELL * 0.8)
	return c


func _arc(a: Vector2, b: Vector2, u: float, h: float) -> Vector2:
	u = clampf(u, 0.0, 1.0)
	return a.lerp(b, u) - Vector2(0.0, sin(u * PI) * h)


# C6 — 스테이지 모드 4줄 클리어.

func _well_floor() -> float:
	return size.y * 0.76


func _make_clear() -> Stage:
	var st := Stage.new(self, size, GameState.MODE_CLASSIC, 11)
	var cells: Array = []
	for y in range(16, 20):
		for x in 9:
			cells.append(Vector2i(x, y))
	for c: Vector2i in [Vector2i(0, 15), Vector2i(1, 15), Vector2i(2, 15), Vector2i(0, 14),
			Vector2i(5, 15), Vector2i(6, 15)]:
		cells.append(c)
	_wall(st, cells)
	st.board.level_lines = -99  # 목표 줄 셔터가 내려오지 않게
	st.player.respawn(Vector2(3.5 * CELL, 16.0 * CELL - 25.0))
	st.board.loose.append({"t": "I", "r": 1, "p": Vector2i(7, 8), "s": st.board.PieceState.FALLING,
			"ft": 0.0, "lt": 0.0, "o": -1, "f0": 2})
	return st


func _step_clear(st: Stage, dt: float) -> void:
	var b: Node2D = st.board
	if dt > 0.0:
		if st.time >= 0.42 and st.first("drop"):
			b._hard_drop_loose()
			b.loose[0].lt = 0.34
		b._process(dt)
		b.banner_key = ""
		var ax := 0.0
		if st.time < 0.12:
			ax = 1.0
		elif st.time > 1.05 and st.time < 1.4:
			ax = -1.0
		_drive(st, dt, ax, st.time > 0.10 and st.first("jump")
				or st.time > 1.35 and st.first("jump2"))
		if not b.row_flash.is_empty():
			st.first("cleared")
			if not st.data.has("at"):
				st.data["at"] = st.time
	st.fit(size.x / 2.0, _well_floor(), _well_k())
	b.queue_redraw()


func _well_k() -> float:
	return size.x * 0.90 / WELL_W if _tall() else 1.05 * size.y / 1080.0


# C7 — 대시로 부수기 / 풍선 점프 (가로는 좌우, 세로는 위아래).

func _half(i: int) -> Rect2:
	if _tall():
		return Rect2(0.0, size.y * 0.5 * i, size.x, size.y * 0.5)
	return Rect2(size.x * 0.5 * i, 0.0, size.x * 0.5, size.y)


func _half_floor(i: int) -> float:
	if _tall():
		return size.y * 0.5 * (0.88 if i == 0 else 0.60)
	return size.y * 0.74


func _half_k() -> float:
	var h := _half(0).size
	return h.x * (0.66 if _tall() else 0.78) / WELL_W


func _make_dash() -> Stage:
	var st := Stage.new(self, _half(0).size, GameState.MODE_CLASSIC, 21)
	var cells: Array = []
	for y in range(17, 20):
		for x in range(6, 10):
			cells.append(Vector2i(x, y))
	cells.append(Vector2i(8, 16))
	cells.append(Vector2i(9, 16))
	_wall(st, cells)
	st.player.respawn(Vector2(2.0 * CELL, 20.0 * CELL - 25.0))
	return st


func _step_dash(st: Stage, dt: float) -> void:
	if dt > 0.0:
		st.board._process(dt)
		var ax := 1.0 if st.time > 0.15 and st.time < 0.5 else 0.0
		var dash := 0
		if st.time > 0.5 and st.first("d1"):
			dash = 1
		if st.time > 1.0 and st.time < 1.16:
			ax = 1.0
		if st.time > 1.16 and st.first("d2"):
			dash = 1
		if st.time > 1.6:
			ax = 1.0
		_drive(st, dt, ax, false, dash)
	st.fit(_half(0).size.x / 2.0, _half_floor(0), _half_k())
	st.board.queue_redraw()


func _make_puff() -> Stage:
	var st := Stage.new(self, _half(1).size, GameState.MODE_CLASSIC, 22)
	_wall(st, [Vector2i(0, 19), Vector2i(1, 19), Vector2i(0, 18), Vector2i(8, 19), Vector2i(9, 19),
			Vector2i(9, 18), Vector2i(9, 17), Vector2i(8, 18)])
	st.player.respawn(Vector2(4.0 * CELL, 20.0 * CELL - 25.0))
	return st


func _step_puff(st: Stage, dt: float) -> void:
	if dt > 0.0:
		st.board._process(dt)
		var flap := false
		for at: float in [0.62, 0.95, 1.30]:
			if st.time > at and st.first("f%.2f" % at):
				flap = true
		_drive(st, dt, 0.12 if st.time > 0.5 else 0.0, st.time > 0.35 and st.first("j"), 0, flap)
	st.fit(_half(1).size.x / 2.0, _half_floor(1), _half_k())
	st.board.queue_redraw()


# C8 — 무한의 계단: 블록 통로를 벽 점프로 오르고 용암이 쫓아온다.

func _make_lava() -> Stage:
	var st := Stage.new(self, size, GameState.MODE_ENDLESS, 31)
	var cells: Array = []
	for y in range(-40, 20):
		for x in [0, 1, 8, 9]:
			if x in [0, 9] or _hi(x * 7 + y * 13 + 900, 5) > 0:
				cells.append(Vector2i(x, y))
	_wall(st, cells)
	_zoom(st, 1.4 if _tall() else 1.15)
	st.data = {"hop": 0, "u": 0.0, "y": 12.0 * CELL}
	st.player.position = Vector2(2.0 * CELL + 25.0, 12.0 * CELL)
	st.board.lava_y = st.player.position.y + 315.0
	return st


func _zoom(st: Stage, k: float) -> void:
	var b: Node2D = st.board
	b.view_zoom = k * (size.x / 1080.0 if _tall() else size.y / 1080.0)
	b.view_below = maxf(620.0, size.y / 2.0 + 120.0) / b.view_zoom
	b.cam.zoom = Vector2.ONE * b.view_zoom


func _step_lava(st: Stage, dt: float) -> void:
	var p: Node2D = st.player
	var b: Node2D = st.board
	var d: Dictionary = st.data
	if dt > 0.0:
		var dur := lerpf(0.42, 0.22, clampf(st.time / 2.2, 0.0, 1.0))
		d.u += dt / dur
		p.squash_timer = maxf(p.squash_timer - dt, 0.0)
		if d.u >= 1.0:
			d.u -= 1.0
			d.hop += 1
			d.y -= CELL * 2.3
			p.squash_timer = 0.08
			b.land_dust(Vector2(p.position.x + (30.0 if d.hop % 2 == 1 else -30.0), p.position.y), 0.5)
	var left := 2.0 * CELL + 25.0
	var right := 8.0 * CELL - 25.0
	var u: float = d.u
	var odd: bool = int(d.hop) % 2 == 1
	p.position = Vector2(lerpf(right if odd else left, left if odd else right, u),
			float(d.y) - CELL * 2.3 * u - sin(u * PI) * 46.0)
	p.velocity = Vector2(-430.0 if odd else 430.0, -500.0 + 700.0 * u)
	p.facing = -1 if odd else 1
	p.on_floor = false
	p.queue_redraw()
	if dt > 0.0:
		b._process(dt)
	# 용암은 냥이 발밑을 바짝 쫓는다 — 거리가 줄었다가 마지막에 따돌린다.
	var gap := lerpf(290.0, 130.0, smoothstep(0.0, 1.5, st.time))
	b.lava_y = p.position.y + 25.0 + lerpf(gap, 240.0, smoothstep(1.7, 2.5, st.time))
	b.queue_redraw()


# C9 — 피버타임.

func _make_fever() -> Stage:
	var st := Stage.new(self, size, GameState.MODE_ENDLESS, 41)
	var cells: Array = []
	for y in range(-40, 20):
		for x in 10:
			if x not in [4, 5] and _hi(x * 53 + y * 97 + 4000, 100) < 14:
				cells.append(Vector2i(x, y))
	_wall(st, cells)
	_zoom(st, 1.4 if _tall() else 1.15)
	st.player.position = Vector2(WELL_W / 2.0, 11.0 * CELL)
	st.board.best_height = 8
	st.board.lava_y = 20.0 * CELL
	return st


func _step_fever(st: Stage, dt: float) -> void:
	var b: Node2D = st.board
	if dt > 0.0:
		if st.first("start"):
			b._fever_start()
			b.hitstop = 0.0
		st.player._fever_motion(dt)
		st.player.position.x = WELL_W / 2.0 + sin(st.time * 3.2) * CELL * 2.2
		st.player.queue_redraw()
		b._process(dt)
		b.hitstop = 0.0
	else:
		b._update_endless(0.0)
	b.queue_redraw()


# C11 — 마지막 블록에서 큰 점프. 우물은 보드, 냥이는 큰 그림.

func _make_escape() -> Stage:
	var st := Stage.new(self, size, GameState.MODE_CLASSIC, 51)
	st.player.visible = false
	st.board.rows = 30
	_wall(st, [Vector2i(4, 29), Vector2i(5, 29), Vector2i(3, 29), Vector2i(4, 28), Vector2i(5, 28),
			Vector2i(4, 27), Vector2i(6, 29), Vector2i(2, 29), Vector2i(0, 29), Vector2i(1, 29),
			Vector2i(0, 28), Vector2i(8, 29), Vector2i(9, 29), Vector2i(9, 28), Vector2i(9, 27)])
	return st


func _step_escape(st: Stage, dt: float) -> void:
	if dt > 0.0:
		st.board._process(dt)
	st.fit(size.x / 2.0, _escape_floor(C10 + st.time), _pit_k())
	st.board.queue_redraw()


## C11 냥이 발 자리 (보드 좌표): 웅크림 → 큰 점프.
func _escape_cat(now: float) -> Vector2:
	var u := maxf(0.0, now - C10 - 0.45)
	return Vector2(4.5 * CELL, 27.0 * CELL - 1600.0 * u * (1.0 + 0.35 * u))


func _escape_floor(now: float) -> float:
	var k := _pit_k()
	var cat_y := _escape_cat(now).y
	var follow := size.y * 0.60 + (30.0 * CELL - cat_y) * k
	return maxf(_pit_floor(), follow)


# --- 그리기 ---------------------------------------------------------------------


func _draw() -> void:
	if not playing:
		return
	if t < C2:
		_draw_meadow()
	elif t < C5:
		_draw_pit()
	elif t < C6:
		_draw_clear()
	elif t < C7:
		_draw_halves()
	elif t < C9:
		_backdrop()
		_stage_tex("lava" if t < C8 else "fever", Rect2(Vector2.ZERO, size))
		if t >= C8:
			_draw_milestone(t - C8 - 0.55)
	elif t < C10:
		_draw_friends()
	elif t < C11:
		_draw_escape()
	else:
		_draw_logo()
	_draw_captions()


## 타이틀과 같은 하늘 + 발바닥 배경 (흐름을 연출 시각으로 정한다 — 녹화가 흔들리지 않게).
func _backdrop(dy := 0.0) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.SKY)
	var paw := UiKit.tex("paw.svg")
	var star := UiKit.tex("star.svg")
	var mod := Color(1, 1, 1, 0.3)
	var pitch: float = UiKit.BACKDROP_PITCH
	var shift := fmod(minf(t, HOLD), UiKit.BACKDROP_FLOW_SEC) / UiKit.BACKDROP_FLOW_SEC * pitch
	var first := int(floorf(-dy / 160.0)) - 1
	for i in range(first, first + int(size.y / 160.0) + 4):
		var even := posmod(i, 2) == 0
		var y := -10.0 + i * 160.0 + dy
		var x := -10.0 + (0.0 if even else 95.0) + (-shift if even else shift) - pitch
		while x < size.x + 70.0:
			if paw != null:
				draw_texture_rect(paw, Rect2(x, y, 70.0, 70.0), false, mod)
			x += pitch
		var sx := (75.0 if even else -10.0) + shift - pitch
		while sx < size.x + 20.0:
			if star != null:
				draw_texture_rect(star, Rect2(sx, y + 80.0, 20.0, 20.0), false, mod)
			sx += pitch


# C1 · C2 — 풀밭.

func _ground_y() -> float:
	return size.y * (0.60 if _tall() else 0.66)


func _cream_s() -> float:
	return size.x * 0.28 if _tall() else size.y * 0.24


func _draw_meadow() -> void:
	_backdrop()
	var gy := _ground_y()
	var s := _cream_s()
	var cx := size.x / 2.0
	draw_rect(Rect2(0.0, gy, size.x, size.y - gy), EARTH)
	_draw_tblock_hole(gy, s)
	_draw_grass(gy, s)
	var feet := Vector2(cx, gy + s * 0.05)
	var opt := {"mug": Vector2.ZERO, "mug_rot": 0.0}
	var xf := Transform2D.IDENTITY
	if t < 1.6:  # 통통 걸어 들어온다 (세로는 위에서 폴짝)
		var u := t / 1.6
		var hop := absf(sin(u * PI * 4.0))
		if _tall():
			var d := clampf(t / 0.75, 0.0, 1.0)
			var y := lerpf(-s, feet.y, d * d)
			if t > 0.75:
				y = feet.y - absf(sin((t - 0.75) / 0.85 * PI * 2.0)) * s * 0.35 * (1.6 - t) / 0.85
			xf = _at(Vector2(cx, y), _squash((t - 0.75) * 1.0, 0.22) if t > 0.75 else 1.08)
		else:
			feet.x = lerpf(-s, cx, u)
			xf = _at(feet - Vector2(0.0, hop * s * 0.22), 1.0 + 0.10 * hop - 0.05,
					sin(u * PI * 4.0) * 0.06)
	elif t < C1:  # 홀짝
		var v := clampf((t - 1.7) / 0.7, 0.0, 1.0)
		var sip := sin(v * PI)
		opt.mug = Vector2(0.0, -72.0 * smoothstep(0.0, 0.5, sip))
		opt.mug_rot = -0.35 * smoothstep(0.4, 1.0, sip)
		opt["shut"] = sip > 0.45
		xf = _at(feet, 1.0 + 0.03 * sip)
	elif t < 3.2:  # 발밑이 열린다 → 눈이 동그래져 0.3초 멈춤
		var big := smoothstep(2.62, 2.72, t)
		opt["eyes"] = 1.0 + 0.45 * big
		xf = _at(feet - Vector2(0.0, sin(clampf((t - 2.62) / 0.16, 0.0, 1.0) * PI) * s * 0.12),
				1.0 + 0.06 * big)
	else:  # 쏙 — 머그잔만 남는다
		var f := clampf((t - 3.2) / 0.26, 0.0, 1.0)
		if f < 1.0:
			opt.erase("mug")
			opt["eyes"] = 1.45
			xf = _at(feet + Vector2(0.0, s * 0.75 * f * f), 1.0 + 0.5 * f).scaled_local(
					Vector2.ONE * (1.0 - 0.8 * f))
			_cream(xf, s, opt)
		_draw_stray_mug(feet, s)
		_draw_hole_iris(Vector2(cx, gy + s * 0.5))
		return
	_shadow(feet, s)
	_cream(xf, s, opt)


## 땅에 뚫리는 T자 구멍 — 윗줄 세 칸이 땅 표면, 가운데 한 칸이 더 깊다.
func _draw_tblock_hole(gy: float, s: float) -> void:
	var o := _back(clampf((t - C1) / 0.25, 0.0, 1.0)) if t > C1 else 0.0
	if o <= 0.0:
		return
	var c := s * 0.62 * o
	var mid := Vector2(size.x / 2.0, gy)
	for q: Vector2 in [Vector2(-1.5, 0.0), Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(-0.5, 1.0)]:
		draw_rect(Rect2(mid + q * c, Vector2(c, c) + Vector2(1.0, 1.0)), HOLE)


func _draw_grass(gy: float, s: float) -> void:
	var c := s * 0.62 * (_back(clampf((t - C1) / 0.25, 0.0, 1.0)) if t > C1 else 0.0)
	var h := s * 0.20
	var gap0 := size.x / 2.0 - c * 1.5
	var gap1 := size.x / 2.0 + c * 1.5
	for seg: Vector2 in [Vector2(0.0, gap0), Vector2(gap1, size.x)]:
		draw_rect(Rect2(seg.x, gy, seg.y - seg.x, h), GRASS)
		draw_rect(Rect2(seg.x, gy + h * 0.72, seg.y - seg.x, h * 0.28), GRASS_DEEP)
		draw_line(Vector2(seg.x, gy), Vector2(seg.y, gy), UiKit.INK, 5.0)
	var step := s * 0.36
	var i := 0
	var x := step * 0.4
	while x < size.x:
		if c <= 0.0 or x < gap0 - step * 0.4 or x > gap1 + step * 0.4:
			var lean := sin(t * 2.2 + i * 1.3) * step * 0.06
			for k in 3:
				var bx := x + (k - 1) * step * 0.13
				draw_line(Vector2(bx, gy), Vector2(bx + (k - 1) * step * 0.10 + lean,
						gy - step * (0.30 if k == 1 else 0.20)), GRASS_DEEP, step * 0.07, true)
		x += step * (0.8 + 0.5 * _hf(i))
		i += 1


func _draw_stray_mug(feet: Vector2, s: float) -> void:
	var c := feet + (MUG_C - FEET) * s / 194.0
	var k := 1.0
	var rot := sin(t * 16.0) * 0.07
	if t > 3.95:
		var f := clampf((t - 3.95) / 0.3, 0.0, 1.0)
		c.y += s * 0.75 * f * f
		k = 1.0 - 0.85 * f
		rot += f * 2.0
		if f >= 1.0:
			return
	else:
		c.y += sin((t - 3.2) * 9.0) * s * 0.02
		if t > 3.45 and t < 3.9:
			_bang(c - Vector2(0.0, s * 0.62), s * 0.11, 1.0)
	_mug(c, s * k, rot)


## 구멍 속으로 카메라가 빨려 들어간다.
func _draw_hole_iris(c: Vector2) -> void:
	var f := smoothstep(4.15, C2, t)
	if f > 0.0:
		draw_circle(c, size.length() * 0.75 * f * f, PIT_OUT)


# C3~C5 — 구덩이.

func _draw_pit() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PIT_OUT)
	_stage_tex("pit", Rect2(Vector2.ZERO, size))
	if not _stages.has("pit"):
		return
	var st: Stage = _stages["pit"]
	var k := _pit_k()
	if t < C3:
		_draw_sky_hole(st, k)
	var feet := st.at(_pit_cat(t))
	var s := 50.0 * k * 1.25
	var opt := {}
	var sq := 1.0
	var rot := 0.0
	if t < C3:
		var land := t - C2 - 0.72
		if land < 0.0:
			sq = 1.18
			opt["eyes"] = 1.4
			opt["paws"] = 1.0
			rot = sin(t * 18.0) * 0.12
		else:
			sq = _squash(land, 0.55)
			opt["eyes"] = 1.0 if land > 0.3 and land < 0.48 else 1.3
			opt["shut"] = land < 0.3
			if land > 0.48:  # 머그잔이 머리에 통 → 위를 본다
				sq *= _squash(land - 0.48, 0.25)
				opt["look"] = Vector2(0.0, -9.0) * smoothstep(0.72, 0.9, land)
		_shadow(feet, s, clampf(land * 10.0, 0.0, 1.0))
		_cream(_at(feet, sq, rot), s, opt)
		_draw_bonk_mug(feet, s, t - C2 - 1.20)
		return
	if t < C4:
		var v := t - C3
		var walk := v < 1.24
		opt["eyes"] = 1.15 if walk else 1.4
		if walk:
			sq = 1.0 + 0.05 * sin(v * 30.0)
			opt["look"] = Vector2(0.0, -8.0)
		elif v > 1.44:
			sq = _squash(v - 1.44, 0.30)
		_shadow(feet, s)
		_cream(_at(feet, sq), s, opt)
		if v > 1.3 and v < 1.85:
			_bang(feet - Vector2(0.0, s * 1.45), s * 0.22, 1.0)
		return
	var w := t - C4
	if w >= 0.65 and w < 0.8:
		sq = _squash(w - 0.65, 0.2)
	elif w >= 1.10:
		sq = _squash(w - 1.10, 0.22)
	opt["paws"] = _back(clampf((w - 1.35) / 0.2, 0.0, 1.0)) if w > 1.35 else 0.0
	opt["look"] = Vector2(0.0, -9.0) * smoothstep(0.9, 1.2, w)
	if w > 1.2:
		var hop := absf(sin((w - 1.35) * 7.5)) * s * 0.12 if w > 1.35 else 0.0
		feet.y -= hop
		rays_behind(feet - Vector2(0.0, s * 0.5), s * 2.4, smoothstep(1.2, 1.4, w))
	_cream(_at(feet, sq), s, opt)
	if w > 1.15:
		var pop := _back(clampf((w - 1.15) / 0.2, 0.0, 1.0))
		_bang(feet - Vector2(0.0, s * 1.75), s * 0.34 * pop, 1.0)


func rays_behind(c: Vector2, r: float, a: float) -> void:
	Fx.rays(self, c, r, t * 0.8, 12, Color(1.0, 0.93, 0.6, 0.45 * a))


## 아득한 하늘 구멍 — 우물 맨 위에 T자 빛이 뚫려 있다.
func _draw_sky_hole(st: Stage, k: float) -> void:
	var c := CELL * k * 1.0
	var top := st.at(Vector2(WELL_W / 2.0, 0.0)) + Vector2(0.0, c * 0.6)
	for i in 4:
		draw_circle(top + Vector2(0.0, c * 0.6), c * (4.2 - i * 0.8), Color(0.75, 0.92, 1.0, 0.07))
	# 아래로 번지는 빛기둥.
	var beam := PackedVector2Array([top + Vector2(-c * 1.5, 0), top + Vector2(c * 1.5, 0),
			top + Vector2(c * 3.4, c * 12.0), top + Vector2(-c * 3.4, c * 12.0)])
	var lit := Color(0.8, 0.94, 1.0, 0.22)
	draw_polygon(beam, PackedColorArray([lit, lit, Color(lit, 0.0), Color(lit, 0.0)]))
	for q: Vector2 in [Vector2(-1.5, 0.0), Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(-0.5, 1.0)]:
		draw_rect(Rect2(top + q * c, Vector2(c, c) + Vector2(1.0, 1.0)), Color("dff4ff"))


func _draw_bonk_mug(feet: Vector2, s: float, u: float) -> void:
	var head := feet - Vector2(0.0, s * 1.28)
	if u < 0.0:
		var f := clampf(1.0 + u / 0.45, 0.0, 1.0)
		if f > 0.0:
			_mug(Vector2(head.x, lerpf(-s, head.y, f * f)), s, u * 9.0)
		return
	# 통 튕겨 옆에 떨어진다.
	var v := clampf(u / 0.55, 0.0, 1.0)
	var rest := feet + Vector2(s * 1.0, -s * 0.20)
	var p := _arc(head, rest, v, s * 0.9)
	Fx.burst(self, head, u / 0.35, 7, s * 0.8, 4, true)
	_mug(p, s, (1.0 - v) * -5.0)


# C6 — 4줄 클리어.

func _draw_clear() -> void:
	_backdrop()
	_stage_tex("clear", Rect2(Vector2.ZERO, size))
	if not _stages.has("clear"):
		return
	var st: Stage = _stages["clear"]
	if not st.data.has("at"):
		return
	var u := st.time - float(st.data.at)
	var c := st.at(Vector2(WELL_W / 2.0, 15.0 * CELL))
	var pop := _back(clampf(u / 0.22, 0.0, 1.0), 2.4)
	var a := 1.0 - smoothstep(0.85, 1.1, u)
	_text("+1200", c - Vector2(0.0, 90.0 * u), int(150.0 * _ui() * maxf(pop, 0.05)),
			Color(1.0, 0.82, 0.25, a))


# C7 — 반반 화면.

func _draw_halves() -> void:
	_backdrop()
	var v := t - C6
	for i in 2:
		var r := _half(i)
		# 오른쪽(아래) 칸은 0.2초 늦게 미끄러져 들어온다.
		var e := 1.0 - pow(1.0 - clampf((v - 0.2 * i) / 0.25, 0.0, 1.0), 3.0)
		var off := Vector2((1.0 - e) * size.x * (-1.0 if i == 0 else 1.0), 0.0)
		draw_rect(Rect2(r.position + off, r.size), Color("ffc9d6") if i == 0 else Color("c9f0d8"))
		_stage_tex("dash" if i == 0 else "puff", Rect2(r.position + off, r.size))
	var m := _half(1).position
	if _tall():
		draw_line(Vector2(0.0, m.y), Vector2(size.x, m.y), UiKit.WHITE, 14.0)
	else:
		draw_line(Vector2(m.x, 0.0), Vector2(m.x, size.y), UiKit.WHITE, 14.0)


# C9 — 10층 돌파 배너 (main.gd `_pop_milestone()` 과 같은 모양·타이밍).

func _draw_milestone(u: float) -> void:
	if u < 0.0:
		return
	var k := lerpf(2.2, 1.0, _back(clampf(u / 0.25, 0.0, 1.0)))
	var a := clampf(u / 0.12, 0.0, 1.0)
	var y := size.y * (0.30 if _tall() else 0.36)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.14 * maxf(0.0, 1.0 - u / 0.45)))
	_text(tr("HUD_MILESTONE").format({"n": 10}), Vector2(size.x / 2.0, y),
			int(100.0 * _ui() * k), Color(Color("fff3d0"), a), 16)


# C10 — 친구들.

func _draw_friends() -> void:
	_backdrop()
	var u := t - C9
	var tower: Array = TOWER_V if _tall() else TOWER_H
	var cell := size.x * 0.20 if _tall() else size.y * 0.175
	var cols := 3 if _tall() else 6
	var base := Vector2(size.x / 2.0 - cols * cell / 2.0, size.y * (0.75 if _tall() else 0.74))
	draw_rect(Rect2(0.0, base.y, size.x, size.y - base.y), GRASS)
	draw_rect(Rect2(0.0, base.y + cell * 0.14, size.x, size.y - base.y), EARTH)
	draw_line(Vector2(0.0, base.y), Vector2(size.x, base.y), UiKit.INK, 5.0)
	var i := 0
	for piece: Array in tower:
		for q: Vector2i in piece[1]:
			_draw_friend(i, q, base, cell, Board.COLORS[piece[0]], u - i * TOWER_STEP)
			i += 1
	# 다 쌓이면 한 줄이 반짝.
	var f := u - (16 * TOWER_STEP + 0.30)
	if f > 0.0 and f < 0.5:
		var x := lerpf(-0.3, 1.3, f / 0.5)
		var row := Rect2(base.x, base.y - cell * 1.0, cols * cell, cell)
		draw_rect(row, Color(1, 1, 1, 0.55 * (1.0 - f / 0.5)))
		var sx := row.position.x + row.size.x * x
		draw_line(Vector2(sx, row.position.y - 20.0), Vector2(sx - 60.0, row.end.y + 20.0),
				Color(1, 1, 1, 0.9 * (1.0 - f / 0.5)), 26.0, true)
	_draw_rolling_capsule(base, cell, cols, u - 2.35)


func _draw_friend(i: int, q: Vector2i, base: Vector2, cell: float, col: Color, u: float) -> void:
	if u < 0.0:
		return
	var f := clampf(u / 0.20, 0.0, 1.0)
	var feet := base + Vector2((q.x + 0.5) * cell, -q.y * cell)
	feet.y = lerpf(-cell, feet.y, f * f)
	var sq := _squash(u - 0.20, 0.30) if u > 0.20 else 1.10
	var xf := _at(feet, sq)
	draw_set_transform_matrix(xf)
	UiKit.block(self, Rect2(-cell / 2.0 + 2.0, -cell + 2.0, cell - 4.0, cell - 4.0), col, 5.0)
	var cats := GameState.keycap_cats()  # 출시한 디자인 냥이만 (미출시 냥이는 빠진다)
	var cat: Dictionary = cats[i % cats.size()]
	Player.paint_cat(self, Vector2(0.0, -cell * 0.40), cell * 0.62, 0.0, true, false,
			GameState.cat_skin(str(cat.id), 2))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_rolling_capsule(base: Vector2, cell: float, cols: int, u: float) -> void:
	if u < 0.0:
		return
	var d := cell * 0.62
	var f := clampf(u / 0.60, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - f, 2.0)
	var from := Vector2(size.x + d, 0.0)
	var to := Vector2(base.x + cols * cell + d * 0.75, 0.0)
	if _tall():
		to.x = minf(to.x, size.x - d * 0.6)
	var c := Vector2(lerpf(from.x, to.x, e), base.y - d / 2.0)
	var o := u - 0.72
	if o < 0.0:
		GachaMachine.draw_capsule(self, Transform2D(-(to.x - c.x) / (d * 0.5) + sin(u * 40.0) * 0.06 * f, c),
				d, "yellow")
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var k := d / 200.0
	Fx.rays(self, c, d * 2.2, t, 12, Color(1.0, 0.95, 0.6, 0.8))
	Fx.burst(self, c, o / 0.8, 16, d * 1.6, 7)
	var bot := UiKit.tex("capsule_bot_yellow.png")
	var lid := UiKit.tex("capsule_lid.png")
	_text("!", c - Vector2(0.0, d * 0.30), int(d * 0.8 * _back(clampf(o / 0.15, 0.0, 1.0))),
			Color(1.0, 0.86, 0.32))
	if bot != null:
		draw_texture_rect(bot, Rect2(c.x - 100.0 * k, c.y + 5.7 * k, 200.0 * k, 95.7 * k), false)
	var lu := clampf(o / 0.5, 0.0, 1.0)
	if lid != null and lu < 1.0:
		draw_set_transform(c + Vector2(d * 0.5 * lu, -d * 1.2 * lu), lu * 2.2, Vector2.ONE)
		draw_texture_rect(lid, Rect2(-100.0 * k, -101.5 * k, 200.0 * k, 132.2 * k), false,
				Color(1, 1, 1, 1.0 - lu * lu))
		draw_set_transform(Vector2.ZERO)


# C11 — 탈출.

const OUT_AT := 1.30  # C11 안에서 입구를 지나는 시각

func _draw_escape() -> void:
	var u := t - C10
	var s := 50.0 * _pit_k() * 1.25
	if u < OUT_AT:
		draw_rect(Rect2(Vector2.ZERO, size), PIT_OUT)
		_stage_tex("escape", Rect2(Vector2.ZERO, size))
		if _stages.has("escape"):
			var st: Stage = _stages["escape"]
			_draw_sky_hole(st, _pit_k())
			var feet := st.at(_escape_cat(t))
			var crouch := smoothstep(0.1, 0.4, u)
			var air := u > 0.45
			if air:  # 속도선
				for i in 22:
					var x := _hf(i * 3) * size.x
					var y := fposmod(_hf(i * 5) * size.y + t * 3200.0, size.y * 1.3) - size.y * 0.15
					draw_line(Vector2(x, y), Vector2(x, y + size.y * 0.14), Color(1, 1, 1, 0.22), 5.0)
			_cream(_at(feet, 1.28 if air else 1.0 - 0.28 * crouch), s,
					{"paws": 1.0 if air else 0.0, "look": Vector2(0.0, -9.0)})
		var w := smoothstep(OUT_AT - 0.18, OUT_AT, u)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, w))
		return
	# 하늘 — 놓쳤던 머그잔을 다시 잡는다.
	var v := u - OUT_AT
	_backdrop(v * 260.0)
	var big := _cream_s()
	var top := Vector2(size.x / 2.0, size.y * 0.66)
	var rise := 1.0 - pow(1.0 - clampf(v / 0.8, 0.0, 1.0), 3.0)
	var feet := Vector2(top.x, lerpf(size.y + big * 1.4, top.y, rise) + sin(v * 4.0) * big * 0.03)
	var hold := v > 0.85
	var reach := smoothstep(0.35, 0.7, v) * (1.0 - smoothstep(0.85, 1.05, v))
	if hold:
		Fx.rays(self, feet - Vector2(0.0, big * 0.5), big * 2.6, t * 0.7, 14, Color(1, 1, 1, 0.55))
		Fx.burst(self, feet - Vector2(0.0, big * 0.5), (v - 0.85) / 0.9, 26, big * 1.9, 13)
	var opt := {"paws": maxf(reach, 1.0 - smoothstep(0.0, 0.4, v))}
	if hold:
		opt["mug"] = Vector2(0.0, -8.0)
		opt["shut"] = v > 1.0
	_cream(_at(feet, _squash(v - 0.85, 0.16) if hold else 1.0 + 0.12 * (1.0 - rise), sin(v * 5.0) * 0.05),
			big, opt)
	if not hold:
		var m := clampf(v / 0.85, 0.0, 1.0)
		var head := feet + (MUG_C - FEET) * big / 194.0
		_mug(Vector2(head.x + (1.0 - m) * big * 0.8, lerpf(-big, head.y, m * m)), big, (1.0 - m) * 7.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 1.0 - smoothstep(0.0, 0.35, v)))


# C12 — 로고.

func _draw_logo() -> void:
	_backdrop()
	var u := minf(t, HOLD) - C11
	var sz: Vector2 = TitleLogo.Data.SIZE
	var w := minf(size.x * 0.50, size.y * 0.80 * sz.x / sz.y)
	var at := Vector2(size.x * 0.46 - w / 2.0, size.y * 0.10)
	if _tall():
		w = size.x * 0.86
		at = Vector2((size.x - w) / 2.0, size.y * 0.14)
	var h := w * sz.y / sz.x
	var k := _back(clampf(u / 0.55, 0.0, 1.0), 1.9)
	var c := at + Vector2(w, h) / 2.0
	if k > 0.02:
		draw_set_transform(c, 0.0, Vector2(k, k))
		# 멈추는 1초에 조각이 제자리에 있도록 튀는 위상을 맞춘다.
		TitleLogo.paint(self, Rect2(-Vector2(w, h) / 2.0, Vector2(w, h)), maxf(0.0, u - 1.0),
				u > 1.0 and u < 3.0)
		draw_set_transform(Vector2.ZERO)
	var a := smoothstep(1.2, 1.8, u)
	var ty := size.y * (0.62 if _tall() else 0.84)
	_text(TAGLINE, Vector2(size.x / 2.0, ty + (1.0 - a) * 24.0), int(64.0 * _ui()), Color(1, 1, 1, a))
	# 크림이 로고 옆(세로는 아래)에 폴짝 앉아 홀짝.
	var s := _cream_s() * (1.0 if _tall() else 1.05)
	var seat := Vector2(size.x * 0.5, size.y * 0.86) if _tall() \
			else Vector2(at.x + w + s * 0.72, at.y + h)
	var f := clampf((u - 0.5) / 0.4, 0.0, 1.0)
	if f <= 0.0:
		return
	var feet := _arc(seat + Vector2(0.0, size.y * 0.5), seat, f, size.y * 0.16)
	var sip := sin(clampf((u - 1.9) / 0.9, 0.0, 1.0) * PI)
	var opt := {"mug": Vector2(0.0, -72.0 * smoothstep(0.0, 0.5, sip)),
			"mug_rot": -0.35 * smoothstep(0.4, 1.0, sip), "shut": sip > 0.45}
	_shadow(seat, s, f)
	_cream(_at(feet, _squash(u - 0.9, 0.2) if f >= 1.0 else 1.06), s, opt)


# --- 자막 ------------------------------------------------------------------------


func _ui() -> float:
	return size.x / 1080.0 if _tall() else size.y / 1080.0


func _draw_captions() -> void:
	for c: Array in CAPTIONS:
		if t < float(c[0]) or t > float(c[1]):
			continue
		var u := t - float(c[0])
		var k := _back(clampf(u / 0.18, 0.0, 1.0))
		var a := 1.0 - smoothstep(float(c[1]) - 0.15, float(c[1]), t)
		_text(str(c[2]), Vector2(size.x / 2.0, size.y * 0.84), int(76.0 * _ui() * maxf(k, 0.05)),
				Color(1, 1, 1, a))


## 잉크 테를 두른 글자 한 줄 (가운데 = at).
func _text(s: String, at: Vector2, fs: int, col: Color, outline := 0) -> void:
	if fs < 2 or col.a <= 0.01:
		return
	var f := UiKit.font_extra()
	fs = UiKit.fit_size(f, s, size.x - 120.0 * _ui(), fs)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w / 2.0, fs * 0.35)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			outline if outline > 0 else int(fs * 0.26), Color(0.06, 0.04, 0.04, col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


# --- 크림 -------------------------------------------------------------------------


## 발 자리 · 위아래 배율 · 기울기 → 변환.
func _at(feet: Vector2, st := 1.0, rot := 0.0) -> Transform2D:
	return Transform2D(rot, Vector2(1.0 / sqrt(maxf(st, 0.2)), st), 0.0, feet)


## 착지 눌림: 0초에 amp 만큼 눌렸다 출렁이며 펴진다.
func _squash(u: float, amp: float) -> float:
	if u < 0.0:
		return 1.0
	return 1.0 - amp * exp(-u * 8.0) * cos(u * 24.0)


func _shadow(feet: Vector2, s: float, a := 1.0) -> void:
	Fx.oval(self, feet, Vector2(s * 0.52, s * 0.08), Color(0.06, 0.05, 0.08, 0.22 * a))


## 크림을 파츠 레이어로 그린다 (폭 s = 몸통 폭). opt:
##   mug(Vector2 오프셋)·mug_rot = 머그잔을 안는다 / eyes = 눈 배율 / shut = 눈 감기
##   look = 눈이 쏠리는 방향(캔버스 px) / paws = 앞발을 치켜든 정도 0~1
func _cream(xf: Transform2D, s: float, opt := {}) -> void:
	var k := s / 194.0
	var base: String = CatSprite.DIR + "parts/char01/"
	var paws := clampf(float(opt.get("paws", 0.0)), 0.0, 1.15)
	var look: Vector2 = opt.get("look", Vector2.ZERO)
	for l: Dictionary in CatSprite.layers_of("char01"):
		if not 0 in (l.tiers as Array):
			continue
		var n := str(l.n)
		var tex: Texture2D = CatSprite._load(base + n + ".png")
		if tex == null:
			continue
		var col: Color = l.tint
		if col.a <= 0.0:
			col = Color.WHITE
		var r := Rect2((l.at as Vector2) - FEET, tex.get_size())
		if n.begins_with("Cat_Feet"):
			if n == "Cat_Feet_SkinFill" and opt.has("mug"):  # 머그잔은 배와 앞발 사이
				_mug_local(xf, k, opt)
			_draw_paws(xf, k, tex, r, col, paws)
			continue
		if n.begins_with("Cat_Eyes"):
			if n == "Cat_Eyes_Highlight" and bool(opt.get("shut", false)):
				continue
			var e := float(opt.get("eyes", 1.0))
			var sc := Vector2(1.0 + (e - 1.0) * 0.25, e) if not bool(opt.get("shut", false)) \
					else Vector2(1.0, 0.22)
			var c := r.get_center()
			r = Rect2(c - r.size * sc / 2.0, r.size * sc)
		if n.begins_with("Cat_Eyes") or n in ["Cat_Mouse", "Cat_Whiskers", "Cat_Cheek"]:
			r.position += look
		draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
		draw_texture_rect(tex, r, false, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 앞발 레이어를 왼발·오른발로 갈라 치켜든다.
func _draw_paws(xf: Transform2D, k: float, tex: Texture2D, r: Rect2, col: Color, up: float) -> void:
	var split := clampf(-r.position.x, 0.0, r.size.x)
	for side in 2:
		var src := Rect2(0.0, 0.0, split, r.size.y) if side == 0 \
				else Rect2(split, 0.0, r.size.x - split, r.size.y)
		if src.size.x <= 0.0:
			continue
		var dir := -1.0 if side == 0 else 1.0
		var off := Vector2(dir * 26.0, -128.0) * up
		draw_set_transform_matrix(xf * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO))
		draw_texture_rect_region(tex, Rect2(r.position + src.position + off, src.size), src, col)


func _mug_local(xf: Transform2D, k: float, opt: Dictionary) -> void:
	var tex: Texture2D = CatSprite._load(CatSprite.DIR + "parts/char01/Cat_Prop_Belly.png")
	if tex == null:
		return
	var c: Vector2 = MUG_C - FEET + (opt.mug as Vector2)
	draw_set_transform_matrix(xf * Transform2D(float(opt.get("mug_rot", 0.0)), Vector2(k, k), 0.0, c * k))
	draw_texture_rect(tex, Rect2(-tex.get_size() / 2.0, tex.get_size()), false)


## 손을 떠난 머그잔 (가운데 c, s = 크림 몸통 폭).
func _mug(c: Vector2, s: float, rot: float) -> void:
	var tex: Texture2D = CatSprite._load(CatSprite.DIR + "parts/char01/Cat_Prop_Belly.png")
	if tex == null:
		return
	var k := s / 194.0
	draw_set_transform(c, rot, Vector2(k, k))
	draw_texture_rect(tex, Rect2(-tex.get_size() / 2.0, tex.get_size()), false)
	draw_set_transform(Vector2.ZERO)


## 느낌표 (player.gd `_draw_scare()` 와 같은 색·모양). at = 가운데, w = 폭.
func _bang(at: Vector2, w: float, a: float) -> void:
	var bar := Rect2(at - Vector2(w / 2.0, w * 1.5), Vector2(w, w * 2.0))
	var dot := Rect2(at + Vector2(-w / 2.0, w * 0.9), Vector2(w, w))
	for r: Rect2 in [bar, dot]:
		draw_rect(r.grow(w * 0.35), Color(0.17, 0.16, 0.20, a))
	for r: Rect2 in [bar, dot]:
		draw_rect(r, Color(1.0, 0.86, 0.32, a))


# --- 작은 도구 ---------------------------------------------------------------------


static func _hf(i: int) -> float:
	var v := sin(float(i) * 127.1 + 11.7) * 43758.5453
	return v - floorf(v)


static func _hi(i: int, n: int) -> int:
	return mini(int(_hf(i) * n), n - 1)


static func _back(x: float, c1 := 1.70158) -> float:
	return 1.0 + (c1 + 1.0) * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
