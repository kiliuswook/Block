extends RefCounted
## 대전 서버 호출 — Supabase(`Cloud` autoload)의 대전 함수들 (server/supabase/schema.sql
## "4인 대전 트로피" · "실매칭 + WebRTC 연결 중개" 절, docs/systems/battle.md 7·8절).
## 게임 데이터는 여기로 오가지 않는다(P2P). 매칭 대기열 · 연결 정보(SDP·ICE) · 트로피만.
## Cloud 가 꺼져 있거나(설정 비어 있음 · 스팀) 서버에 표가 없으면 호출이 실패하고,
## 부르는 쪽은 오프라인(AI 판)으로 떨어진다. class_name 없음 — preload.


const Store := preload("res://mobile/battle/trophy_store.gd")
const RankCache := preload("res://mobile/battle/rank_cache.gd")

static var _generation := 0

static func invalidate_multi() -> void:
	_generation += 1
	RankCache.clear()


static func available() -> bool:
	return Cloud.enabled()


## create = 계정이 없으면 새로 만들어도 되나. 매칭·연결·판 결과(= 판을 하려는 것)만 true — 웹판 첫 판 전이어도 만든다.
## 순위·트로피 읽기는 false: 로비만 열어도 익명 계정이 생기면 안 된다(cloud.gd ensure_auth · may_create).
static func _call(fn: String, args: Dictionary, create := false) -> Dictionary:
	if not await Cloud.ensure_auth(create):
		return {"code": 0, "data": null}
	return await Cloud._api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, JSON.stringify(args))


static func _ok(res: Dictionary) -> bool:
	var c := int(res.get("code", 0))
	return c >= 200 and c < 300


## 내 트로피 {trophy, best, games, wins} — 실패하면 빈 사전.
static func my_trophy() -> Dictionary:
	var res := await _call("battle_my_trophy", {})
	var d: Variant = res.get("data")
	if _ok(res) and d is Array and not (d as Array).is_empty():
		return d[0]
	return {}


## 이번 주 대전 순위 — 상위 top 명 + 내 위아래 near 명만 (server battle_rank_board, battle.md 11절).
## {"week","total","min_games","me":{rank,trophy,games},"rows":[{rank,id,name,cat,trophy,games}, ...]} · 실패면 {}.
## 1분 안에 다시 열고 내 트로피가 그대로면 받아 둔 결과를 쓴다 (rank_cache.gd).
static func rank_board(top: int, near: int) -> Dictionary:
	var generation := _generation
	var key := [Ranks.my_id(), Store.trophy(), top, near, generation]
	var kept := RankCache.take("multi", key)
	if not kept.is_empty():
		return kept
	var res := await _call("battle_rank_board", {"p_top": top, "p_near": near})
	if generation != _generation:
		return await rank_board(top, near)
	var d: Variant = res.get("data")
	if not (_ok(res) and d is Dictionary):
		return {}
	RankCache.keep("multi", key, d)
	return d


static func join(nick: String, cat: String) -> bool:
	return _ok(await _call("battle_queue_join", {"p_name": nick, "p_cat": cat}, true))


static func leave() -> void:
	await _call("battle_queue_leave", {})


## {"waiting": 초, "near": n} · 판 정보 {"match", "seed", "seat", "ids", "names", "cats", "trophies", "ai"}
## · {"gone": true} · 실패면 {}.
static func poll() -> Dictionary:
	var res := await _call("battle_queue_poll", {}, true)
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}


static func signal_send(match_id: String, to: int, kind: String, payload: String) -> bool:
	return _ok(await _call("battle_signal_send",
			{"p_match": match_id, "p_to": to, "p_kind": kind, "p_payload": payload}, true))


## 이번 판에 쓸 TURN(·STUN) 목록 — 서버 함수 turn-credentials(Cloudflare TURN, 10분짜리 계정).
## WebRTC iceServers 모양 [{"urls": [...], "username", "credential"}, ...]. 실패면 [] (STUN 만으로).
static func ice_servers() -> Array:
	if not await Cloud.ensure_auth(true):
		return []
	var res := await Cloud._api(HTTPClient.METHOD_POST, "/functions/v1/turn-credentials", "{}")
	var d: Variant = res.get("data")
	if not _ok(res) or not (d is Dictionary) or not ((d as Dictionary).get("iceServers") is Array):
		return []
	var out: Array = []
	for v: Variant in d.iceServers:
		if not (v is Dictionary) or not v.has("urls"):
			continue
		var urls: Variant = v.urls
		var e := {"urls": urls if urls is Array else [str(urls)]}
		if v.has("username"):
			e["username"] = str(v.username)
			e["credential"] = str(v.get("credential", ""))
		out.append(e)
	return out


## [{id, from_seat, kind, payload}, ...]
static func signal_poll(match_id: String, after: int) -> Array:
	var res := await _call("battle_signal_poll", {"p_match": match_id, "p_after": after}, true)
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Array else []


## 결과 내기 — 내 순위 · 층수 + 내가 본 사람들의 순위 표 {user_id: 순위}.
## {trophy, delta, settled} — settled 가 거짓이면 아직 과반이 안 모였다(트로피 그대로). 실패하면 빈 사전.
static func submit(match_id: String, rank: int, floors: int, votes: Dictionary) -> Dictionary:
	var res := await _call("submit_match_result", {"p_match": match_id, "p_rank": rank,
			"p_floors": floors, "p_votes": votes}, true)
	return _row(res)


## 판 결과가 정해졌는지 다시 본다 (늦게 낸 사람 · 기다린 시간이 지나 정하기). 모양은 submit 과 같다.
static func result(match_id: String) -> Dictionary:
	return _row(await _call("battle_result_poll", {"p_match": match_id}, true))


static func _row(res: Dictionary) -> Dictionary:
	var d: Variant = res.get("data")
	if _ok(res) and d is Array and not (d as Array).is_empty():
		return d[0]
	return {}


const SETTLE_TRIES := 12  # 결과가 정해질 때까지 다시 보는 횟수
const SETTLE_STEP := 5.0  # 그 간격(초) — 다 합쳐 1분. 서버는 첫 결과 뒤 3분이면 모인 것만으로 정한다


## 결과를 내고, 트로피가 정해지면 기기 트로피(trophy_store)를 서버 값으로 맞춘다.
## 판 화면을 떠나도 계속 돈다(정적 함수 — 노드에 매이지 않는다). 끝내 안 정해지면 다음에 로비가
## battle_my_trophy 로 맞춘다.
static func submit_and_settle(match_id: String, rank: int, floors: int, votes: Dictionary) -> void:
	var r := await submit(match_id, rank, floors, votes)
	var tries := 0
	while not bool(r.get("settled", false)) and tries < SETTLE_TRIES:
		tries += 1
		await Cloud.get_tree().create_timer(SETTLE_STEP).timeout
		r = await result(match_id)
	if bool(r.get("settled", false)):
		Store.sync_server(int(r.get("trophy", Store.trophy())))


## 로비에 들어올 때 — 서버 트로피를 기기에 맞춘다 (로그인 · 서버 표가 있을 때만).
static func pull_trophy() -> void:
	if not available():
		return
	var generation := _generation
	var t := await my_trophy()
	if generation == _generation and not t.is_empty():
		Store.sync_server(int(t.get("trophy", Store.trophy())), int(t.get("best", -1)),
				int(t.get("games", -1)), int(t.get("wins", -1)))
