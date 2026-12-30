extends RefCounted
## 협동 판 서버 호출 — Supabase 함수 coop_submit (server/supabase/ops/multi_rank.sql, docs/systems/coop.md 8절).
## 2026-12-09 원더 "대전/협동을 하나의 순위(트로피점수)로": 협동 따로 순위·주간 보상은 없앴다 — 순위·주간 보상은
## 대전과 하나(battle_rank_board · battle_settle_week 가 협동 판도 센다). 협동 판은 트로피를 올리거나 내린다.
## Cloud 가 꺼져 있으면(설정 비어 있음 · tests/ 실행 · 스팀) 아무것도 하지 않는다. class_name 없음 — preload.


const Store := preload("res://mobile/battle/trophy_store.gd")

# Only the active result reads this acknowledgement. Never infer the award from a cached board.
static var last_match := ""
static var receipt := {}


static func available() -> bool:
	return Cloud.enabled()


## create = 계정이 없으면 새로 만들어도 되나. 매칭·방·판 기록 올리기(= 판을 하려는 것)만 true — 웹판 첫 판 전이어도 만든다.
## 나가기 같은 나머지는 false: 계정이 없으면 할 일도 없다(cloud.gd ensure_auth · may_create).
static func _call(fn: String, args: Dictionary, create := false) -> Dictionary:
	if not await Cloud.ensure_auth(create):
		return {"code": 0, "data": null}
	return await Cloud._api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, JSON.stringify(args))


static func _ok(res: Dictionary) -> bool:
	var c := int(res.get("code", 0))
	return c >= 200 and c < 300


## 판 끝 — 팀 기록(층)과 팀 안 내 순위를 올린다. 서버가 트로피(대전과 함께 쓰는 battle_trophies)를 올리거나 내리고
## 돌려준다 → 기기 트로피를 서버 값에 맞춘다. 이번 주 협동 최고 층도 서버에 남는다(기록용).
## 돌려주는 값 = HTTP 코드(0 = 연결 실패) — coop_ledger.gd 가 보고 다시 보낼지 정한다 (2026-12-11).
## match = 온라인 판 id (2026-12-16) — 서버가 그 판 동료 트로피로 증감을 정한다(multi_trophy_elo.sql). 없으면 "".
static func submit(floors: int, place: int, match := "") -> int:
	if not available():
		return 0
	var args := {"p_floors": maxi(floors, 0), "p_place": clampi(place, 1, 4),
			"p_name": GameState.display_name(), "p_cat": GameState.selected_cat}
	if match.length() == 36 and not match.begins_with("test-"):
		args["p_match"] = match
	var res := await _call("coop_submit", args, true)
	if int(res.get("code", 0)) == 404 and args.has("p_match"):
		# 서버에 p_match 를 받는 함수가 아직 없다(ops/multi_trophy_elo.sql 적용 전) — 예전 모양으로 한 번 더
		args.erase("p_match")
		res = await _call("coop_submit", args, true)
	var d: Variant = res.get("data")
	if _ok(res) and d is Dictionary and (d as Dictionary).has("trophy"):
		Store.sync_server(int(d.trophy))
		last_match = match
		receipt = d.duplicate()
		preload("res://mobile/battle/battle_server.gd").invalidate_multi()
	return int(res.get("code", 0))


# --- 실매칭 줄 (2026-12-10, server/supabase/ops/coop_match.sql) — 모양은 대전 줄(battle_server)과 같다 ---------


const CoopRules := preload("res://mobile/coop/coop_rules.gd")


static func join(nick: String, cat: String) -> bool:
	return _ok(await _call("coop_queue_join", {"p_name": nick, "p_cat": cat, "p_ver": CoopRules.PROTO}, true))


static func leave() -> void:
	await _call("coop_queue_leave", {})


## {"waiting", "near"} · 판 정보(battle_match_info) · {"gone": true} · 실패면 {}.
static func poll() -> Dictionary:
	var res := await _call("coop_queue_poll", {}, true)
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}


# --- 대기룸 (2026-12-13, server/supabase/ops/coop_room.sql · coop.md 6.6절) ------------------------------


## 방에 들어가기 · 판을 마치고 돌아오기 → 방 모양({"room", "state", "members", …}) · 실패면 {}.
## gear = 든 장비 한 줄(Weapons.gear_code, 2026-12-14 — 다른 유저에게 보인다. ops/coop_gear.sql).
static func room_enter(nick: String, cat: String, gear := "") -> Dictionary:
	return _dict(await _call("coop_room_enter", {"p_name": nick, "p_cat": cat, "p_ver": CoopRules.PROTO,
			"p_gear": gear}, true))


## 방 모양 · 방에서 빠졌으면 {"gone": true} · 실패면 {}. 판 중에는 "아직 있다" 알림을 겸한다.
static func room_poll() -> Dictionary:
	return _dict(await _call("coop_room_poll", {}, true))


static func room_leave() -> void:
	await _call("coop_room_leave", {})


# --- 비공개 방 · 친구 초대 (2026-12-21, server/supabase/ops/coop_private.sql · coop.md 6.9절) ---------------------
# 지금은 CrazyGames 판만 쓴다. 서버에 함수가 없으면(SQL 적용 전) 404 → {} → 화면은 공개 매칭만 둔다.


## 비공개 방 만들기 → 방 모양(code 포함) · 실패면 {}.
static func room_private(nick: String, cat: String, gear := "") -> Dictionary:
	return _dict(await _call("coop_room_private", {"p_name": nick, "p_cat": cat, "p_ver": CoopRules.PROTO,
			"p_gear": gear}, true))


## 코드로 들어가기 → 방 모양 · {"error": "not_found" | "version" | "full"} · 실패면 {}.
static func room_join(code: String, nick: String, cat: String, gear := "") -> Dictionary:
	return _dict(await _call("coop_room_join", {"p_code": code, "p_name": nick, "p_cat": cat,
			"p_ver": CoopRules.PROTO, "p_gear": gear}, true))


## 방장 시작 → 방 모양 · {"error": ...} · 실패면 {}.
static func room_start() -> Dictionary:
	return _dict(await _call("coop_room_start", {}, true))


static var _private_ok := -1


## 서버에 비공개 방 함수가 있나 (한 번 물어 기억한다). 빈 코드로 coop_room_join 을 부르면 아무것도 안 바꾸고
## {"error": "not_found"} 를 돌려준다(함수가 없으면 404).
static func private_ok() -> bool:
	if _private_ok < 0:
		if not available():
			return false
		# 계정 없이(공개 키만) 묻는다 — 로비만 열어도 익명 계정이 생기면 안 된다(웹판은 첫 판 뒤에 만든다, cloud.gd ensure_auth).
		# 함수가 있으면 anon 실행 권한이 없어 401/403, 없으면 404(PGRST202).
		var res := await Cloud._api(HTTPClient.METHOD_POST, "/rest/v1/rpc/coop_room_join",
				JSON.stringify({"p_code": "", "p_name": "", "p_cat": "", "p_ver": CoopRules.PROTO, "p_gear": ""}),
				PackedStringArray(), false)
		var c := int(res.get("code", 0))
		if c == 0:
			return false  # 연결 실패 — 다음에 다시 묻는다
		_private_ok = 0 if c == 404 else 1
	return _private_ok == 1


static func _dict(res: Dictionary) -> Dictionary:
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}
