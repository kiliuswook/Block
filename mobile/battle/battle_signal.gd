extends RefCounted
## WebRTC 연결 정보(SDP 제안·답, ICE 후보)를 같은 판 사람에게 건네는 통로.
## battle_net.gd 는 send() / poll() 두 개만 부른다.
##   - 서버 통로(기본): Supabase battle_signal_send / battle_signal_poll (battle_server.gd).
##     보낸 순서가 섞이지 않게 한 번에 하나씩 보낸다(제안보다 ICE 가 먼저 닿으면 안 된다).
##   - 시험 통로 ①: hub(Dictionary)를 물리면 한 프로세스 안에서 바로 건넨다(tests/test_battle_net).
##   - 시험 통로 ②: dir(폴더 경로)를 주면 그 폴더의 파일로 건넨다 — PC 에서 Godot 창 여럿을 띄워
##     실제로 잇는 시험용(tests/battle_net_peer). 파일 하나 = 메시지 하나(<받는 자리>_<번호>_<보낸 자리>.sig).
## class_name 없음 — preload.

const Server := preload("res://mobile/battle/battle_server.gd")

var match_id := ""
var seat := 0
## 시험용: 같은 사전을 여러 통로에 물리면 그 안에서 주고받는다 {자리: [[from, kind, payload], ...]}
var hub: Variant = null
## 시험용: 같은 폴더를 쓰는 다른 프로세스와 주고받는다
var dir := ""
var _dir_n := 0

var _outbox: Array = []
var _sending := false
var _last_id := 0
var _polling := false


## kind = "offer" | "answer" | "ice" | "bye"
func send(to: int, kind: String, payload: String) -> void:
	if hub != null:
		var q: Array = hub.get(to, [])
		q.append([seat, kind, payload])
		hub[to] = q
		return
	if dir != "":
		_dir_n += 1
		var name := "%d_%06d_%d" % [to, _dir_n, seat]
		var f := FileAccess.open(dir.path_join(name + ".tmp"), FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify([seat, kind, payload]))
			f.close()
			DirAccess.rename_absolute(dir.path_join(name + ".tmp"), dir.path_join(name + ".sig"))
		return
	_outbox.append([to, kind, payload])
	if not _sending:
		_drain()


func _drain() -> void:
	_sending = true
	while not _outbox.is_empty():
		var m: Array = _outbox.pop_front()
		await Server.signal_send(match_id, int(m[0]), str(m[1]), str(m[2]))
	_sending = false


## 나에게 온 것 [[from, kind, payload], ...]. 서버 통로는 앞 요청이 아직 안 끝났으면 빈 배열.
func poll() -> Array:
	if hub != null:
		var q: Array = hub.get(seat, [])
		hub[seat] = []
		return q
	if dir != "":
		return _poll_dir()
	if _polling:
		return []
	_polling = true
	var rows: Array = await Server.signal_poll(match_id, _last_id)
	_polling = false
	var out: Array = []
	for r: Dictionary in rows:
		_last_id = maxi(_last_id, int(r.get("id", 0)))
		out.append([int(r.get("from_seat", -1)), str(r.get("kind", "")), str(r.get("payload", ""))])
	return out


func _poll_dir() -> Array:
	var out: Array = []
	var names: Array = []
	for n: String in DirAccess.get_files_at(dir):
		if n.begins_with("%d_" % seat) and n.ends_with(".sig"):
			names.append(n)
	names.sort_custom(func(a: String, b: String) -> bool:
		var pa := a.split("_")
		var pb := b.split("_")
		if pa[2] != pb[2]:
			return pa[2] < pb[2]
		return pa[1] < pb[1])
	for n: String in names:
		var path := dir.path_join(n)
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		DirAccess.remove_absolute(path)
		if v is Array and (v as Array).size() >= 3:
			out.append([int(v[0]), str(v[1]), str(v[2])])
	return out
