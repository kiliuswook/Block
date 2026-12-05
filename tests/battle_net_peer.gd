extends Node
## 4인 대전 네트워크 실연결 시험 — PC 에서 Godot 를 여러 개 띄워 서로 WebRTC 로 잇는다.
## 서버(Supabase) 대신 폴더로 연결 정보를 건네고(battle_signal.gd 의 dir 통로), 판 정보는 직접 만든다
## (매칭 함수가 줄 모양 그대로 — match id 가 "test-" 로 시작하면 결과를 서버에 내지 않는다).
## 한 프로세스 = 한 사람. 진짜 대전 판(battle_main.tscn)을 그대로 띄운다. 판 상태를 1초마다 --out 파일에 JSON 으로 적는다.
## 손: 블록은 냥이 머리 위를 피해 양 끝으로 번갈아 밀어 바로 놓는다(_process).
## 실행: python tools/battle_net_test.py (사람 셋 + 중간에 하나 끊기 + 방장 끊기)
##   godot --headless --path . res://tests/battle_net_peer.tscn -- --seat=0 --humans=3 --ai=1
##       --dir=<빈 폴더> --seed=4242 --out=<파일> [--fake-attack=30] [--quit-at=60]
##   진짜 서버로: -- --online [--relay] --out=<파일>  (익명 계정을 새로 만든다 — 시험 뒤 지울 것)
## class_name 없음.

const MATCHMAKER := preload("res://mobile/battle/matchmaker.gd")
const SCENE := "res://mobile/battle/battle_main.tscn"

var seat := 0
var humans := 2
var n_ai := 2
var dir := ""
var seed_value := 4242
var out := ""
var fake_attack := -1.0  # 이 초에 가짜 방해 줄을 한 번 보낸다 (받는 쪽이 버려야 한다)
var online_real := false  # --online: 진짜 서버(Supabase)로 매칭·연결 (익명 계정을 새로 만든다)
var quit_at := -1.0  # 이 초에 프로세스를 그냥 끈다 (끊김 흉내 — "quit" 도 안 보낸다)
var _t := 0.0
var _w := 0.0
var _faked := false
var _end_t := -1.0
var _moved := -1


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--seat="):
			seat = v.to_int()
		elif a.begins_with("--humans="):
			humans = v.to_int()
		elif a.begins_with("--ai="):
			n_ai = v.to_int()
		elif a.begins_with("--dir="):
			dir = v
		elif a.begins_with("--seed="):
			seed_value = v.to_int()
		elif a.begins_with("--out="):
			out = v
		elif a.begins_with("--fake-attack="):
			fake_attack = v.to_float()
		elif a.begins_with("--quit-at="):
			quit_at = v.to_float()
		elif a == "--online":
			online_real = true
		elif a == "--relay":
			Engine.set_meta("battle_relay_only", true)  # TURN 길만 (battle_net relay_only)
	if online_real:
		_match_real.call_deferred()
		return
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
	for k in n_ai:
		ai.append(1000)
	var info := {"match": "test-%d" % seed_value, "seed": seed_value, "seat": seat, "ids": ids,
			"names": names, "cats": cats, "trophies": trs, "ai": ai}
	Engine.set_meta("battle_setup", MATCHMAKER.online_setup(info, "peer%d" % seat, "cream"))
	Engine.set_meta("battle_signal_dir", dir)
	# 대전 판을 따로 띄우고 지금 장면으로 삼는다 — 이 노드는 그대로 남아 판을 지켜본다
	# (change_scene_to_file 은 지금 장면인 이 노드를 지워 버린다).
	_open.call_deferred()


## 진짜 서버로 매칭 — 대기열에 들어가 판이 잡히면 그 판으로 간다.
func _match_real() -> void:
	if not await Cloud.ensure_auth():
		print("PEER no auth")
		get_tree().quit(2)
		return
	GameState.nickname = "test-peer"
	var mm: Node = MATCHMAKER.new()
	add_child(mm)
	mm.matched.connect(func(setup: Dictionary) -> void:
		print("PEER matched online=", setup.has("net"), " ", JSON.stringify(setup.get("net", {})))
		Engine.set_meta("battle_setup", setup)
		_open())
	mm.start()
	print("PEER uid=", Cloud.uid, " online=", mm.online)


func _open() -> void:
	var s: Node = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(s)
	get_tree().current_scene = s


func _process(delta: float) -> void:
	_t += delta
	var m: Node = get_tree().current_scene
	if m == null or not ("online" in m) or m.online == null:
		return
	var b: Node = m.battle
	if quit_at > 0.0 and b.clock >= quit_at:
		_write(m, "killed")
		get_tree().quit()  # "quit" 를 보내지 않고 사라진다 (앱이 죽은 것처럼)
		return
	# 아주 단순한 손: 블록 차례면 냥이 머리 위를 피해 양 끝으로 번갈아 밀고 바로 놓는다
	var bd: Node = m.board
	if bd.playing and bd.block_turn() and bd.piece_type != "" and bd.piece_no != _moved:
		_moved = bd.piece_no
		var dir := -1 if _moved % 2 == 0 else 1
		for k in 6:
			bd._turn_shift(dir)
		bd.track_timer = 999.0
	if fake_attack > 0.0 and not _faked and b.running and b.clock >= fake_attack:
		_faked = true
		# 블록 놓음 없이 방해 줄 4줄을 보낸 척 — 받는 쪽 검사기가 버려야 한다
		b.feeds[0].push({"k": "atk", "to": b.feeds[1].id, "n": 4, "h": 3})
	_w += delta
	if _w >= 1.0:
		_w = 0.0
		_write(m, "run")
	if b.ended:
		if _end_t < 0.0:
			_end_t = 0.0
		_end_t += delta
		if _end_t > (25.0 if online_real else 3.0):  # 진짜 서버면 결과가 정해질 시간을 준다
			_write(m, "done")
			get_tree().quit()
	if _t > 420.0:
		_write(m, "timeout")
		get_tree().quit()


func _write(m: Node, state: String) -> void:
	if out == "":
		return
	var b: Node = m.battle
	var o: Node = m.online
	var feeds: Array = []
	for f: RefCounted in b.feeds:
		feeds.append({"id": f.id, "ai": f.is_ai, "me": f.is_me, "alive": f.alive, "rank": f.rank,
				"floors": f.floors, "placed": f.placed, "sent": f.sent, "got": f.got, "cells": f.grid.size()})
	var up: Array = []
	for s in o.humans:
		if s != o.my_seat and o.net != null and o.net.is_up(s):
			up.append(s)
	var d := {"state": state, "seat": o.my_seat, "host": o.host_seat, "started": o.started,
			"clock": snappedf(b.clock, 0.1), "ended": b.ended, "rejected": o.verify.rejected,
			"why": o.verify.log, "up": up, "gone": o._gone.keys(), "pending": b.pending_rows(0),
			"garbage_got": m.board.garbage_got, "my_floors": m.board.best_height, "feeds": feeds,
			"votes": o.votes()}
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "  "))
		f.close()
