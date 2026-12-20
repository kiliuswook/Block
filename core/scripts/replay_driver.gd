extends Node
## 리플레이를 **실제 인게임 판**에서 다시 튼다 (docs/systems/replay.md).
## 보드는 `puppet` 으로 두어 시뮬레이션을 멈추고, 기록(v2, EscapeBoard.rec_export)의
## 상태 줄·격자 바뀜·연출·소리·HUD 신호를 시간에 맞춰 그대로 다시 넣는다 — 판·냥이·블록·
## 계기판·흔들림·파편·배너가 플레이할 때 그린 코드 그대로 그려진다.

signal finished

const RC := EscapeBoard.Rc
## 판이 끝난 뒤(마지막 줄) 쓰러진 모습을 보여 주는 시간
const END_HOLD := 1.2

var board: EscapeBoard
var data := {}
var frames := PackedInt32Array()
var stride := EscapeBoard.REC_STRIDE
var step := EscapeBoard.REC_STEP
var count := 0  # 줄 수
var t := 0.0  # 재생 시각 (초)
var speed := 1.0
var running := false
var done := false

var _next := 0  # 아직 들어가지 않은 첫 줄
var _ev_i := 0
var _fx_i := 0
var _lo_at := PackedInt32Array()  # 줄마다 덩어리(loose) 기록이 시작하는 자리
var _hold := 0.0
var _last_bonus := 0
var _loud := true  # 탐색(seek) 중에는 소리·연출을 내지 않는다
## 소리·계기판 신호를 내지 않는다 — 장비 정보 팝업의 사용 장면(gear_clip.gd)처럼 판 밖에서 틀 때.
var quiet := false
## 마지막 줄 뒤 멈춰 두는 시간 (초)
var end_hold := END_HOLD


func setup(b: EscapeBoard, replay: Dictionary) -> void:
	board = b
	data = replay
	frames = data.get("frames", PackedInt32Array())
	stride = int(data.get("stride", EscapeBoard.REC_STRIDE))
	step = float(data.get("step", EscapeBoard.REC_STEP))
	count = frames.size() / stride
	var ln: PackedByteArray = data.get("ln", PackedByteArray())
	_lo_at = PackedInt32Array()
	_lo_at.resize(count + 1)
	var acc := 0
	for i in count:
		_lo_at[i] = acc
		acc += int(ln[i]) * 7 if i < ln.size() else 0
	_lo_at[count] = acc
	if not quiet:
		Sfx.live_mute = true
	seek(0)
	running = true


func _exit_tree() -> void:
	if not quiet:
		Sfx.live_mute = false


func length() -> float:
	return maxf(float(count - 1) * step, 0.0)


func progress() -> float:
	return clampf(t / maxf(length(), 0.001), 0.0, 1.0)


func _f(i: int, c: int) -> int:
	return frames[clampi(i, 0, count - 1) * stride + c]


func _process(delta: float) -> void:
	if board == null or count == 0:
		return
	if not running:
		return  # 멈춤: 화면도 그대로 멎는다
	var dt := delta * speed
	if done:
		return
	t += dt
	if t >= length():
		t = length()
		_advance()
		_hold += dt
		if _hold >= end_hold:
			_finish()
	else:
		_advance()
	_flow(dt)


## 지금 시각까지의 줄을 차례로 넣고, 줄 사이 값은 이어 그린다.
func _advance() -> void:
	var k := mini(int(floor(t / step + 0.0001)), count - 1)
	while _next <= k:
		_enter(_next)
		_next += 1
	if _next >= count:
		_flush_tail()
	_blend(k, t / step - float(k))


## 줄 i 로 들어선다: 격자 바뀜 → 그 줄의 상태 → 그 사이에 난 연출·소리·신호.
func _enter(i: int) -> void:
	var events: Array = data.get("events", [])
	while _ev_i < events.size() and int(events[_ev_i].get("f", 0)) <= i:
		_apply_grid(events[_ev_i])
		_ev_i += 1
	_apply_state(i)
	var fx: Array = data.get("fx", [])
	while _fx_i < fx.size() and int(fx[_fx_i][0]) <= i:
		if _loud or str(fx[_fx_i][1]) == "bm":  # 폭탄은 연출이 아니라 판 상태 — 옮기기(seek) 중에도 넣는다
			_fire(fx[_fx_i])
		_fx_i += 1


## 마지막 줄 뒤에 적힌 것(판을 닫으며 남긴 격자 바뀜 · 쓰러지는 소리)까지.
func _flush_tail() -> void:
	var events: Array = data.get("events", [])
	while _ev_i < events.size():
		_apply_grid(events[_ev_i])
		_ev_i += 1
	var fx: Array = data.get("fx", [])
	while _fx_i < fx.size():
		if _loud:
			_fire(fx[_fx_i])
		_fx_i += 1


func _apply_grid(e: Dictionary) -> void:
	var b := board
	var dels: PackedInt32Array = e.get("d", PackedInt32Array())
	for j in range(0, dels.size(), 2):
		var c := Vector2i(dels[j], dels[j + 1])
		b.grid.erase(c)
		b.ore.erase(c)
		b.cracked.erase(c)
		b.anchor.erase(c)
	var adds: PackedInt32Array = e.get("a", PackedInt32Array())
	for j in range(0, adds.size(), 3):
		var c := Vector2i(adds[j], adds[j + 1])
		var v := adds[j + 2]
		b.grid[c] = EscapeBoard.rec_piece(v & 15)
		_flag(b.ore, c, v & 16)
		_flag(b.cracked, c, v & 32)
		_flag(b.anchor, c, v & 64)


func _flag(d: Dictionary, c: Vector2i, on: int) -> void:
	if on != 0:
		d[c] = true
	else:
		d.erase(c)


## 줄 하나의 끊어지는 값 (블록 종류·자리·차례·셔터·냥이 상태 …).
func _apply_state(i: int) -> void:
	var b := board
	var o := i * stride
	var pt := frames[o + RC.PT]
	b.piece_type = EscapeBoard.rec_piece(pt) if pt >= 0 else ""
	b.piece_rot = frames[o + RC.PR]
	b.piece_pos = Vector2i(frames[o + RC.PPX], frames[o + RC.PPY])
	b.piece_state = frames[o + RC.PS] as EscapeBoard.PieceState
	b.piece_ore = frames[o + RC.PO]
	var nx := frames[o + RC.NEXT]
	b.next_type = EscapeBoard.rec_piece(nx & 15) if nx >= 0 else ""
	b.next_rot = (nx >> 4) & 3 if nx >= 0 else 0  # 예전 기록은 0
	var sh := frames[o + RC.SHUT]
	b.shutter_phase = (sh & 15) as EscapeBoard.Shutter
	b.shutter_row = sh >> 4
	var bonus := frames[o + RC.SBON]
	if bonus > _last_bonus and _loud:
		b.shutter_pop = 1.0
	_last_bonus = bonus
	b.shutter_bonus = bonus
	b.combo = frames[o + RC.COMBO]
	b.best_height = frames[o + RC.BEST]
	b.floor_bonus = frames[o + RC.FBON]
	b.level = maxi(frames[o + RC.LEVEL], 1)
	b.run_score = frames[o + RC.SCORE]
	# 떨어지는 덩어리 (턴 규칙에서는 놓은 블록이 여기 있다)
	b.loose.clear()
	for j in range(_lo_at[i], _lo_at[i + 1], 7):
		var lo: PackedInt32Array = data["lo"]
		b.loose.append({"t": EscapeBoard.rec_piece(lo[j]), "r": lo[j + 1] & 3, "x": lo[j + 1] >> 4,
				"p": Vector2i(lo[j + 2], lo[j + 3]), "s": lo[j + 4] as EscapeBoard.PieceState,
				"ft": 0.0, "lt": float(lo[j + 6]) / 1000.0, "o": lo[j + 5], "f0": lo[j + 3]})
	# 냥이
	var p := b.player
	var cf := frames[o + RC.CF]
	var floor_now := cf & EscapeBoard.RCF_FLOOR != 0
	if floor_now and not p.on_floor and _loud and i > 0:
		p.squash_timer = Player.SQUASH_TIME  # 내려앉는 순간 눌림 (플레이 때와 같은 값)
	p.on_floor = floor_now
	var alive := cf & EscapeBoard.RCF_ALIVE != 0
	if p.alive != alive:
		p.alive = alive
	if cf & EscapeBoard.RCF_DASH != 0:
		p.dash_timer = maxf(p.dash_timer, Player.DASH_TIME * 0.6)
		p.dash_dir = 1 if cf & EscapeBoard.RCF_DASH_R != 0 else -1
	p.visible = cf & EscapeBoard.RCF_VISIBLE != 0
	p.floating = cf & EscapeBoard.RCF_FLOAT != 0
	p.cling_side = -1 if cf & EscapeBoard.RCF_CLING_L != 0 else (1 if cf & EscapeBoard.RCF_CLING_R != 0 else 0)
	p.scare = float((cf >> 8) & 255) / 255.0
	p.puff = float((cf >> 16) & 255) / 255.0
	# 냥이 조준 판: 막혀서 조준만 나아간 칸 — 플레이 때와 같은 ▶ 줄을 그린다.
	board.aim_off = ((cf >> EscapeBoard.RCF_AIM_SHIFT) & 127) - 64 if board.aim else 0


## 줄 k 와 k+1 사이(u = 0..1)의 이어지는 값 — 냥이 자리·속도, 타이머, 용암.
func _blend(k: int, u: float) -> void:
	var b := board
	var k2 := mini(k + 1, count - 1)
	u = clampf(u, 0.0, 1.0)
	var a := Vector2(_f(k, RC.PX), _f(k, RC.PY))
	var c := Vector2(_f(k2, RC.PX), _f(k2, RC.PY))
	var p := b.player
	if a.distance_to(c) > EscapeBoard.CELL * 4.0:
		p.position = a if u < 0.5 else c  # 다시 살아나기 같은 순간 이동은 미끄러지지 않게
	else:
		p.position = a.lerp(c, u)
	p.velocity = (c - a) / maxf(step, 0.001) if k2 != k else Vector2.ZERO
	b.track_timer = _timer(k, k2, u, RC.TT)
	b.drop_t = _timer(k, k2, u, RC.DT)
	b.hover_t = _timer(k, k2, u, RC.HT)
	b.land_timer = _timer(k, k2, u, RC.LT)
	b.turn_tag = _timer(k, k2, u, RC.TAG)
	b.run_time = _timer(k, k2, u, RC.RUN)
	b.creep_time = _timer(k, k2, u, RC.CREEP)
	b.fever_time = _timer(k, k2, u, RC.FEVER)
	if b.mode == EscapeBoard.Mode.ENDLESS:
		b.lava_y = lerpf(_f(k, RC.LAVA), _f(k2, RC.LAVA), u)


## 타이머 칸: 같은 흐름이면 이어 그리고, 다시 0 에서 시작했으면(새 블록 등) 앞 값을 쓴다.
func _timer(k: int, k2: int, u: float, col: int) -> float:
	var v0 := float(_f(k, col)) / 1000.0
	var v1 := float(_f(k2, col)) / 1000.0
	return lerpf(v0, v1, u) if v1 >= v0 else v0


## 줄과 상관없이 매 프레임 흐르는 것 — 연출 나이 · 흔들림 · 카메라 · 용암 일렁임.
func _flow(dt: float) -> void:
	var b := board
	b._age_fx(dt)
	b._update_shake(dt)
	b.shutter_pop = maxf(b.shutter_pop - dt / EscapeBoard.SHUTTER_POP_TIME, 0.0)
	if b.mode == EscapeBoard.Mode.ENDLESS:
		b.lava_phase += dt
		b._follow_cam(dt)
		b.bomb_look(dt)
	b.player.puppet_step(dt, b.block_turn() and not b.aim)  # 조준 판은 블록 차례에도 냥이가 밝다
	b.queue_redraw()


## 기록된 연출 하나를 그대로 다시 일으킨다 (EscapeBoard `_rec_fx` 의 종류).
func _fire(e: Array) -> void:
	var b := board
	match str(e[1]):
		"sh":
			b.shake(float(e[2]))
		"du":
			b._spawn_dust(e[2], int(e[3]), float(e[4]), e[5])
		"sd":
			b._spawn_shards(e[2], e[3], int(e[4]), float(e[5]))
		"ck":
			b.player.shock(float(e[2]))
		"sf":
			if not quiet and speed <= 2.0 or str(e[2]) != "click":
				Sfx.play_rec(str(e[2]), float(e[3]), float(e[4]))
		"bus":
			if not quiet:
				EventBus.callv("emit_signal", [StringName(str(e[2]))] + (e[3] as Array))
		"kv":
			b.set(str(e[2]), float(e[3]))
		"ar":
			var arr: Array = b.get(str(e[2]))
			var item: Array = (e[3] as Array).duplicate(true)
			item.resize(int(EscapeBoard.REC_FX_ARRAYS.get(str(e[2]), item.size())))
			arr.append(item)
		"bn":
			b.banner_key = str(e[2])
			b.banner_y = float(e[3])
			b.banner_age = float(e[4])
		"fp":
			b.floor_pop_n = int(e[2])
			b.floor_pop_age = float(e[3])
		"bm":
			b.bomb_load(e[2], e[3])


## 줄 i 로 바로 건너뛴다 (진행 막대). 격자는 처음부터 다시 쌓고, 연출·소리는 건너뛰며
## 계기판 신호는 종류마다 마지막 것만 다시 보낸다.
func seek(i: int) -> void:
	var b := board
	i = clampi(i, 0, maxi(count - 1, 0))
	b.grid.clear()
	b.ore.clear()
	b.cracked.clear()
	b.anchor.clear()
	b._fx_reset()
	b.break_fx.clear()
	b.ore_fx.clear()
	b.booms.clear()
	b.bomb_drops.clear()
	b.bomb_fuse.clear()
	b.wfx.clear()
	b.floor_pop_age = EscapeBoard.BANNER_TIME
	_ev_i = 0
	_fx_i = 0
	_next = 0
	_hold = 0.0
	done = false
	_last_bonus = 0
	_loud = false
	var last := {}  # 신호 이름 → [순서, 인자]
	var fx: Array = data.get("fx", [])
	for j in fx.size():
		var e: Array = fx[j]
		if int(e[0]) > i:
			break
		if str(e[1]) == "bus":
			last[str(e[2])] = [j, e[3]]
	while _next <= i:
		_enter(_next)
		_next += 1
	_loud = true
	var order := last.keys()
	order.sort_custom(func(x: String, y: String) -> bool: return last[x][0] < last[y][0])
	for sig: String in order:
		if not quiet:
			EventBus.callv("emit_signal", [StringName(sig)] + (last[sig][1] as Array))
	t = float(i) * step
	_blend(i, 0.0)
	if b.player:
		b.player.squash_timer = 0.0
		b.player.jolt = 0.0
	if b.mode == EscapeBoard.Mode.ENDLESS and b.cam:
		b._follow_cam(1.0)
		b.cam.reset_smoothing()
	b.queue_redraw()


func seek_ratio(r: float) -> void:
	seek(int(round(clampf(r, 0.0, 1.0) * float(maxi(count - 1, 0)))))


func _finish() -> void:
	done = true
	running = false
	finished.emit()


## 처음부터 다시.
func restart() -> void:
	seek(0)
	running = true
