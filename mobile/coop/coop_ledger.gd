extends RefCounted
## 서버에 아직 못 올린 서바이벌 판 결과 · 끝을 못 본 온라인 판 — user://coop_ledger.cfg
## (2026-12-11 원더 "멀티 플레이 네트워크 이슈상황 대응", docs/systems/coop.md 6.5절).
##
##  - 결과 올리기(coop_submit)가 연결 문제로 실패하면 여기 남겨 두고, 로비에 들어올 때·매칭을 시작할 때 다시 올린다.
##    서버가 답을 했으면(2xx·4xx) 지운다 — 답이 없거나(연결 실패) 5xx 일 때만 남긴다.
##  - 온라인 판이 시작되면 "끝나지 않은 판" 을 적어 두고, 판이 정상으로 끝나면 지운다. 앱을 강제로 끄거나
##    튕겨서 끝을 못 보면 다음 정산 때 포기와 같이 4위로 친다(트로피만, 카드·골드 없음) — 판을 끄는 것으로
##    트로피를 지키지 못하게.
## class_name 없음 — preload.

const CoopServer := preload("res://mobile/coop/coop_server.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const TrophyStore := preload("res://mobile/battle/trophy_store.gd")

const PATH := "user://coop_ledger.cfg"
const KEEP_SEC := 3 * 24 * 3600  # 이보다 오래 못 올린 결과는 버린다 (주간 순위가 이미 넘어갔다)
const ABANDON_PLACE := 4  # 끝을 못 본 판 = 포기와 같은 꼴찌 (coop_main._give_up)

## 시험용: 참이면 파일에 쓰지 않는다
static var dry := false
static var _cache: ConfigFile = null
static var _busy := false


static func _cfg() -> ConfigFile:
	if _cache == null:
		_cache = ConfigFile.new()
		_cache.load(PATH)  # 없으면 빈 파일
	return _cache


static func _save() -> void:
	if not dry:
		_cfg().save(PATH)


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


## 온라인 판이 시작됐다 (방장의 시작 신호). mates = coop_main._mates() — 꼴찌 트로피 계산용.
static func begin_match(match_id: String, mates: Array) -> void:
	var c := _cfg()
	c.set_value("match", "id", match_id)
	c.set_value("match", "at", _now())
	c.set_value("match", "mates", mates)
	_save()


## 판이 정상으로 끝났다 (정산을 마쳤다).
static func end_match() -> void:
	var c := _cfg()
	if c.has_section("match"):
		c.erase_section("match")
		_save()


static func open_match() -> String:
	return str(_cfg().get_value("match", "id", ""))


static func queued() -> Array:
	return (_cfg().get_value("submit", "list", []) as Array).duplicate(true)


static func _set_queue(q: Array) -> void:
	_cfg().set_value("submit", "list", q)
	_save()


## 판 결과를 서버에 올린다. 못 올리면 남겨 두고 다음 flush 에서 다시.
## match = 온라인 판 id (서버가 동료 트로피를 읽는다, 2026-12-16). 혼자·오프라인 판은 "".
static func submit(floors: int, place: int, match := "") -> void:
	var q := queued()
	q.append({"f": maxi(floors, 0), "p": clampi(place, 1, 4), "m": match, "at": _now()})
	_set_queue(q)
	await flush()


## 끝을 못 본 판을 4위로 정산하고, 남은 결과를 차례로 올린다. 로비에 들어올 때 · 매칭 전에 부른다.
## 서버가 꺼져 있으면(시험·스팀) 판 정산만 하고 올리기는 건너뛴다.
static func flush() -> void:
	_settle_abandoned()
	if _busy:
		# A fast skip can return to the lobby while the previous scene is still submitting.
		while _busy:
			await (Engine.get_main_loop() as SceneTree).process_frame
		return
	if not CoopServer.available():
		return
	_busy = true
	while true:
		var q := queued()
		if q.is_empty():
			break
		var e: Dictionary = q[0]
		if _now() - int(e.get("at", 0)) > KEEP_SEC:
			q.pop_front()
			_set_queue(q)
			continue
		var code: int = await CoopServer.submit(int(e.get("f", 0)), int(e.get("p", 4)), str(e.get("m", "")))
		if not answered(code):
			break  # 아직 연결이 안 된다 — 다음에 다시
		q = queued()
		if not q.is_empty():
			q.pop_front()
			_set_queue(q)
	_busy = false


## 서버가 답을 했는가 (2xx 받음 · 4xx 거절) — 그러면 다시 보내지 않는다.
static func answered(code: int) -> bool:
	return code >= 200 and code < 500


## 끝을 못 본 판이 남아 있으면 꼴찌로 친다: 기기 트로피를 깎고 서버 올리기 줄에 넣는다.
static func _settle_abandoned() -> void:
	var c := _cfg()
	if not c.has_section("match"):
		return
	var mates: Array = c.get_value("match", "mates", [])
	var mid := str(c.get_value("match", "id", ""))
	c.erase_section("match")
	var d := CoopRules.trophy_delta(TrophyStore.trophy(), ABANDON_PLACE, mates)
	if d != 0:
		TrophyStore.add(d)
	var q := queued()
	q.append({"f": 0, "p": ABANDON_PLACE, "m": mid, "at": _now()})
	_set_queue(q)  # _save 도 여기서


## 시험용: 파일에서 다시 읽는다 / 비운다.
static func reset() -> void:
	_cache = ConfigFile.new()
	_busy = false
	_save()
