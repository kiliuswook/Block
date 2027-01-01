extends Node
## 온라인 협동 실연결 시험 (2026-12-10, docs/systems/coop.md 6절) — PC 에서 Godot 를 여러 개 띄워 WebRTC 로 잇는다.
## 연결 정보는 서버 대신 폴더로(battle_signal.gd dir 통로), 판 정보는 직접 만든다(match id "test-" — 결과를 내지 않는다).
## 한 프로세스 = 한 사람. 진짜 협동 판(coop_main.tscn)을 띄우고 내 냥이는 AI 손으로 움직인다.
## 판 모습(격자 해시)을 판 시간마다 적어 --out 에 JSON 으로 남긴다 — tools/coop_net_test.py 가 방장과 견준다.
##   godot --headless --path . res://tests/coop_net_peer.tscn -- --seat=0 --humans=2 --dir=<빈 폴더>
##       --seed=4242 --out=<파일> [--quit-at=20] [--time=45] [--after=lobby:3]
## --after = 판이 끝난 뒤 하는 일(2026-12-12 판 끝 크래시 시험): stay|lobby|again|see(탈락하면 [결과 보기]) : 끝난 뒤 초.
## class_name 없음.

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const SIGNAL := preload("res://mobile/battle/battle_signal.gd")
const SCENE := "res://mobile/coop/coop_main.tscn"

var seat := 0
var humans := 2
var dir := ""
var seed_value := 4242
var out := ""
var quit_at := -1.0
var run_for := 45.0
var pause_at := -1.0  # --pause=8:7 — 8초에 앱이 뒤로 간 것처럼 7초 동안 프로세스를 통째로 멈춘다 (2026-12-11)
var pause_for := 0.0
var after := ""  # 판 끝 뒤 하는 일 ("" = 바로 끈다)
var after_s := 3.0
var down_seat := -1  # --down=2:5 — 방장이 판 시간 5초에 2번 냥이를 탈락시킨다 (오래 관전하는 사람 시험, 2026-12-12)
var down_at := 0.0
var spike_seat := -1  # --spike=1:6 — 방장이 판 시간 6초 뒤 1번 냥이가 땅을 디딜 때 발밑 칸을 가시로 바꾼다 (2026-12-15)
var spike_at := 0.0
var _spiked := -1.0
var spike_lift := false  # --spike=1:6:lift — 방장 화면의 그 냥이를 늘 20px 들어 올려 둔다(늦게 따라가는 모습) → 방장 판정은 못 닿고 동료 기기 알림("ht")만 남는다
var _ended := -1.0
var _acted := false
var shots: Array = []  # 이 초들에 화면을 찍는다 (--shot=8,14 — 창을 띄운 시험만)
var _t := 0.0
var _w := 0.0
var _last_rt := -1
var _hist := {}  # 판 시간(ms) -> 격자 해시
var _main: Node
var motion_test := false
var seen := {}
var fired := false
var jumped := false
var ground_y := 0.0
const Weapons := preload("res://core/scripts/weapons.gd")
const GEAR := ["claw", "paw", "yarn", "nade"]

# Feed only our own actor. All three observers must reconstruct the poses
# through normal snapshots and the reliable weapon request/reply path.
func _motion_test(b: Node, o: Node) -> void:
	var c: Node = b.me
	var t: float = b.run_time
	if ground_y == 0.0:
		ground_y = c.position.y
	c.position.x = 70 + seat * 150 + 55 * minf(1.2, t)
	c.position.y = ground_y - 160 * smoothstep(1.2, 1.95, t) * (1.0 - smoothstep(2.45, 3.1, t))
	c.ai = false
	c.set_physics_process(false)
	c.on_floor = t < 1.2 or t > 3.1
	c.velocity = Vector2(55 if t < 1.2 else 0, 0)
	c.cling_side = 0
	c.cling_t = 0.0
	if t >= 1.2 and t < 2.0:
		c.velocity.y = -250
		if not jumped:
			jumped = true
			c.air_jumps_left = 1
			c._air_move_jump()
		c.dj_ring = maxf(0.0, c.DJ_RING_TIME - (t - 1.2))
	elif t >= 2.0 and t <= 3.1:
		c.cling_side = 1 if seat % 2 else -1
		c.cling_t = t - 2.0
		c.velocity.y = c.CLING_SLIDE if c.cling_t > c.CLING_HOLD else 0.0
	if not fired and t > 3.5 + seat * 0.35:
		fired = true
		b.weapon_id = GEAR[seat]
		b.held_weapon = b.weapon_id
		b.weapon_lv = 2
		b.weapon_cd = 0.0
		if o.is_host():
			b.weapon_fire(0)
		else:
			o._send({"k":"wf", "w":b.weapon_id, "l":2, "d":0, "ch":0})
	for actor in b.cats:
		if not actor.alive or actor._squeeze == null or (actor != c and not actor.remote):
			continue
		var rig = actor._squeeze
		var grip: bool = actor.cling_side != 0 and rig.wall_paws[0] != rig.wall_paws[1]
		var checks := {"run":rig.run_lift > 0, "double":actor.dj_ring > 0 and rig.paw_pose.size() == 2,
				"hold":grip and actor.cling_t < actor.CLING_HOLD,
				"slide":grip and actor.cling_t > actor.CLING_HOLD and actor.velocity.y > 0,
				"gear":actor.gear_pose.active_id == GEAR[actor.seat] and actor.gear_pose.age < 0.23}
		for k in checks:
			var key := "%d/%s" % [actor.seat, k]
			if checks[k] and not seen.has(key):
				seen[key] = t
				print("MOTION ", key, " ", t)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--seat="):
			seat = v.to_int()
		elif a.begins_with("--humans="):
			humans = v.to_int()
		elif a.begins_with("--dir="):
			dir = v
		elif a.begins_with("--seed="):
			seed_value = v.to_int()
		elif a.begins_with("--out="):
			out = v
		elif a.begins_with("--quit-at="):
			quit_at = v.to_float()
		elif a.begins_with("--time="):
			run_for = v.to_float()
		elif a.begins_with("--pause="):
			pause_at = v.get_slice(":", 0).to_float()
			pause_for = v.get_slice(":", 1).to_float()
		elif a.begins_with("--down="):
			down_seat = v.get_slice(":", 0).to_int()
			down_at = v.get_slice(":", 1).to_float()
		elif a.begins_with("--spike="):
			spike_seat = v.get_slice(":", 0).to_int()
			spike_at = v.get_slice(":", 1).to_float()
			spike_lift = v.get_slice(":", 2) == "lift"
		elif a.begins_with("--after="):
			after = v.get_slice(":", 0)
			after_s = v.get_slice(":", 1).to_float()
		elif a.begins_with("--shot="):
			for x in v.split(","):
				shots.append(x.to_float())
	GameState.nickname = "peer%d" % seat
	var ids: Array = []
	var names: Array = []
	var cats: Array = []
	var trs: Array = []
	for s in humans:
		ids.append("00000000-0000-0000-0000-00000000000%d" % (s + 1))
		names.append("peer%d" % s)
		cats.append("cream")
		trs.append(1000 + s * 50)
	var ai: Array = []
	for k in CoopRules.PLAYERS - humans:
		ai.append(1000)
	var info := {"match": "test-%d" % seed_value, "seed": seed_value, "seat": seat, "ids": ids,
			"names": names, "cats": cats, "trophies": trs, "ai": ai}
	var setup := CoopRules.online_setup(info)
	motion_test = "--check-motion" in OS.get_cmdline_user_args()
	if motion_test:
		for i in setup.players.size():
			setup.players[i].gear = Weapons.gear_code(GEAR[i], 2)
	Engine.set_meta("coop_setup", setup)
	var sig: RefCounted = SIGNAL.new()
	sig.dir = dir
	sig.match_id = "test-%d" % seed_value
	Engine.set_meta("coop_test_signal", sig)
	_open.call_deferred()


func _open() -> void:
	_main = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_main)
	# The match now owns the signaler. Avoid retaining its script past shutdown.
	Engine.remove_meta("coop_test_signal")
	get_tree().current_scene = _main
	var b: Node = _main.board
	b.me.set("ai", true)  # 손 = AI (내 기기에서 내 냥이를 모는 것은 그대로)
	b.trace = true


func _process(delta: float) -> void:
	_t += delta
	if _ended >= 0.0:
		_tick_after(delta)
		return
	if _main == null or not is_instance_valid(_main):
		return
	var b: Node = _main.board
	var o: Node = _main.online
	if o == null:
		return
	if motion_test and o.started and b.playing and b.run_time > 0:
		_motion_test(b, o)
	if down_seat >= 0 and o.started and b.playing and o.is_host() and b.run_time >= down_at:
		b._kill_cat(b.cats[down_seat], true)
		down_seat = -1
	if spike_seat >= 0 and o.started and b.playing and o.is_host() and b.run_time >= spike_at:
		_plant_spike(b)
	if o.voice != null and o.voice.tone and o.started and not o.voice.mic_on and not o.out:
		o.voice.set_mic(true)  # --voice-tone: 마이크 대신 시험음 (음성 채팅 실연결 시험, 2026-12-14)
	var rt := int(round(b.run_time * 1000.0))
	if rt != _last_rt and o.started:
		_last_rt = rt
		_hist[rt] = _grid_hash(b)
	if pause_at > 0.0 and _t >= pause_at:
		pause_at = -1.0
		o._notification(NOTIFICATION_APPLICATION_PAUSED)
		OS.delay_msec(int(pause_for * 1000.0))  # 휴대폰이 앱을 멈춘 것처럼 — 아무것도 돌지 않는다
		o._notification(NOTIFICATION_APPLICATION_RESUMED)
	if quit_at > 0.0 and _t >= quit_at:
		_write("killed")
		get_tree().quit()  # "quit" 를 보내지 않고 사라진다 (앱이 죽은 것처럼)
		return
	if not shots.is_empty() and _t >= float(shots[0]):
		var at := float(shots.pop_front())
		var img := get_viewport().get_texture().get_image()
		if img != null and out != "":
			img.save_png(out.replace(".json", "_%d.png" % int(at)))
	_w += delta
	if _w >= 1.0:
		_w = 0.0
		_write("run")
	if after == "see" and o.started and _main.can_see_result():
		_write("done")
		_ended = 0.0
		_acted = true
		print("[peer %d] see result" % seat)
		_main.see_btn.pressed.emit()
		return
	if after != "" and o.started and not b.playing:
		_write("done")
		_ended = 0.0
		print("[peer %d] match over" % seat)
		return
	if (motion_test and b.run_time >= 6.0) or _t >= run_for or (o.started and not b.playing and _t > 8.0):
		_write("done")
		set_process(false)
		if motion_test:
			_main.process_mode = Node.PROCESS_MODE_DISABLED
			await get_tree().create_timer(0.45).timeout
		o.leave()
		await get_tree().create_timer(1.0).timeout
		_main.queue_free()
		await get_tree().create_timer(1.0).timeout
		await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 0)


## 판이 끝난 뒤: 결과창을 두고 보다가 단추를 누르고, 로비에서 조금 더 돈 뒤 끈다.
func _tick_after(delta: float) -> void:
	_ended += delta
	if not _acted and _ended >= after_s:
		_acted = true
		print("[peer %d] after: %s" % [seat, after])
		match after:
			"lobby":
				_main._to_title()
			"again":
				_main._restart()
	if _ended >= after_s + 8.0:
		print("[peer %d] clean exit" % seat)
		get_tree().quit()


## 가시 밟기 시험: 냥이가 디딘 칸(발밑 가운데)을 가시 칸으로 바꾸고, 쓰러질 때까지 걸린 시간을 찍는다.
func _plant_spike(b: Node) -> void:
	var c: Player = b.cats[spike_seat]
	if _spiked < 0.0:
		if not c.alive or not c.on_floor:
			return
		var r := c.rect()
		var cell := Vector2i(int(floor(r.get_center().x / b.CELL)), int(floor((r.end.y + 1.0) / b.CELL)))
		if not b.grid.has(cell):
			cell.y += 1  # 방장 화면의 동료 냥이는 받은 자리를 따라가는 중이라 반 칸쯤 떠 있을 수 있다
		if not b.grid.has(cell) or float(cell.y * b.CELL) - r.end.y > b.CELL:
			return
		b.grid[cell] = EscapeBoard.HAZARDS.SPIKE
		_spiked = b.run_time
		print("[peer %d] spike planted under seat %d at %s (rect %s) t=%.2f" % [seat, spike_seat, cell, r, b.run_time])
		if spike_lift:
			c.position.y = float(c.get("_net_pos").y) - 20.0
		return
	if spike_lift and c.alive:
		c.position.y = float(c.get("_net_pos").y) - 20.0
	if not c.alive:
		print("[peer %d] SPIKE KILL seat %d after %.2fs why=%s" % [seat, spike_seat, b.run_time - _spiked,
				b.down_why.get(spike_seat, "?")])
		spike_seat = -1
	elif b.run_time - _spiked > 6.0:
		print("[peer %d] SPIKE NO KILL seat %d (6s) rect=%s" % [seat, spike_seat, c.rect()])
		spike_seat = -1


func _grid_hash(b: Node) -> int:
	var keys: Array = b.grid.keys()
	keys.sort()
	var s := ""
	for c: Vector2i in keys:
		var t := str(b.grid[c])
		s += "%d,%d,%s;" % [c.x, c.y, "G" if t == "K" else t]  # 가시 블록은 판 흐름에서 방해 블록 칸 값으로 온다
	return s.hash()


func _write(state: String) -> void:
	if out == "" or _main == null:
		return
	var b: Node = _main.board
	var o: Node = _main.online
	var cats: Array = []
	for c: Player in b.cats:
		cats.append({"seat": c.get("seat"), "ai": c.get("ai"), "remote": c.get("remote"), "alive": c.alive,
				"out": c.get("out"), "life": c.get("life"), "x": int(c.position.x), "y": int(c.position.y)})
	var up: Array = []
	for s in o.humans:
		if s != o.my_seat and o.net != null and o.net.is_up(s):
			up.append(s)
	var d := {"state": state, "seat": o.my_seat, "host": o.host_seat, "role": b.net_role, "started": o.started,
			"playing": b.playing, "t": snappedf(_t, 0.1), "run_time": snappedf(b.run_time, 0.1),
			"cells": b.grid.size(), "best": b.best_height, "lava": int(b.lava_y), "downs": b.downs,
			"out_place": b.out_place, "net_out": o.out, "my_place": _main.my_place() if not b.playing else 0, "up": up, "gone": o._gone.keys(), "cats": cats, "hist": _hist}
	if o.voice != null:
		d["voice"] = {"sent": o.voice.sent_frames, "got": o.voice.got_frames, "rms": o.voice.got_rms}
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()
