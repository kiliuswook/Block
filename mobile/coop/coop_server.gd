extends RefCounted
## 협동 판 서버 호출 — Supabase 함수 coop_submit (server/supabase/ops/multi_rank.sql, docs/systems/coop.md 8절).
## 2026-12-09 원더 "대전/협동을 하나의 순위(트로피점수)로": 협동 따로 순위·주간 보상은 없앴다 — 순위·주간 보상은
## 대전과 하나(battle_rank_board · battle_settle_week 가 협동 판도 센다). 협동 판은 트로피를 올리거나 내린다.
## Cloud 가 꺼져 있으면(설정 비어 있음 · tests/ 실행 · 스팀) 아무것도 하지 않는다. class_name 없음 — preload.


const Store := preload("res://mobile/battle/trophy_store.gd")


static func available() -> bool:
	return Cloud.enabled()


static func _call(fn: String, args: Dictionary) -> Dictionary:
	if not await Cloud.ensure_auth(true):  # 매칭·방 = 판을 하려는 것 — 웹판 첫 판 전이어도 계정을 만든다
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
	var res := await _call("coop_submit", args)
	if int(res.get("code", 0)) == 404 and args.has("p_match"):
		# 서버에 p_match 를 받는 함수가 아직 없다(ops/multi_trophy_elo.sql 적용 전) — 예전 모양으로 한 번 더
		args.erase("p_match")
		res = await _call("coop_submit", args)
	var d: Variant = res.get("data")
	if _ok(res) and d is Dictionary and (d as Dictionary).has("trophy"):
		Store.sync_server(int(d.trophy))
	return int(res.get("code", 0))


# --- 실매칭 줄 (2026-12-10, server/supabase/ops/coop_match.sql) — 모양은 대전 줄(battle_server)과 같다 ---------


const CoopRules := preload("res://mobile/coop/coop_rules.gd")


static func join(nick: String, cat: String) -> bool:
	return _ok(await _call("coop_queue_join", {"p_name": nick, "p_cat": cat, "p_ver": CoopRules.PROTO}))


static func leave() -> void:
	await _call("coop_queue_leave", {})


## {"waiting", "near"} · 판 정보(battle_match_info) · {"gone": true} · 실패면 {}.
static func poll() -> Dictionary:
	var res := await _call("coop_queue_poll", {})
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}


# --- 대기룸 (2026-12-13, server/supabase/ops/coop_room.sql · coop.md 6.6절) ------------------------------


## 방에 들어가기 · 판을 마치고 돌아오기 → 방 모양({"room", "state", "members", …}) · 실패면 {}.
## gear = 든 장비 한 줄(Weapons.gear_code, 2026-12-14 — 다른 유저에게 보인다. ops/coop_gear.sql).
static func room_enter(nick: String, cat: String, gear := "") -> Dictionary:
	return _dict(await _call("coop_room_enter", {"p_name": nick, "p_cat": cat, "p_ver": CoopRules.PROTO,
			"p_gear": gear}))


## 방 모양 · 방에서 빠졌으면 {"gone": true} · 실패면 {}. 판 중에는 "아직 있다" 알림을 겸한다.
static func room_poll() -> Dictionary:
	return _dict(await _call("coop_room_poll", {}))


static func room_leave() -> void:
	await _call("coop_room_leave", {})


static func _dict(res: Dictionary) -> Dictionary:
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}
