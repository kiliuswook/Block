extends RefCounted
## 협동 랭킹 서버 호출 — Supabase 함수 coop_submit · coop_rank_board
## (server/supabase/ops/coop_rank.sql, docs/systems/coop.md 8절, 2026-12-09).
## 순위 = 이번 주(대전·주간 랭킹과 같은 월요일 0시 KST 주) 팀 최고 층수. 주간 보상은 대전과 따로(claim_rewards).
## 트로피는 대전과 함께 쓴다 — coop_submit 이 서버 트로피를 올리고 돌려준다.
## Cloud 가 꺼져 있거나(설정 비어 있음 · tests/ 실행 · 스팀) 서버에 함수가 없으면 호출이 실패하고
## 화면은 "순위를 불러오지 못했다"로 떨어진다. class_name 없음 — preload.


const Store := preload("res://mobile/battle/trophy_store.gd")


static func available() -> bool:
	return Cloud.enabled()


static func _call(fn: String, args: Dictionary) -> Dictionary:
	if not await Cloud.ensure_auth():
		return {"code": 0, "data": null}
	return await Cloud._api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, JSON.stringify(args))


static func _ok(res: Dictionary) -> bool:
	var c := int(res.get("code", 0))
	return c >= 200 and c < 300


## 판 끝 — 팀 기록(층)을 이번 주 보드에 올린다. 서버가 이번 주 최고만 남기고 판 수를 센다. 그날 앞 5판이면
## 서버가 트로피(대전과 함께 쓰는 battle_trophies)를 올리고 돌려준다 → 기기 트로피를 서버 값에 맞춘다.
static func submit(floors: int) -> void:
	if not available():
		return
	var res := await _call("coop_submit", {"p_floors": maxi(floors, 0), "p_name": GameState.display_name(),
			"p_cat": GameState.selected_cat})
	var d: Variant = res.get("data")
	if _ok(res) and d is Dictionary and (d as Dictionary).has("trophy"):
		Store.sync_server(int(d.trophy))


## 서버가 정산해 둔 지난 주(들) 협동 순위 보상을 받는다 — [{week, rank, gold, cans}, ...] (없으면 []).
## 골드·캔은 여기서 지갑에 넣는다.
static func claim_rewards() -> Array:
	if not available():
		return []
	var res := await _call("claim_coop_rewards", {})
	var d: Variant = res.get("data")
	if not _ok(res) or not (d is Array):
		return []
	var out: Array = []
	for row: Variant in d:
		if not (row is Dictionary):
			continue
		var g := maxi(int(row.get("gold", 0)), 0)
		var c := maxi(int(row.get("cans", 0)), 0)
		if g > 0:
			GameState.add_currency(g, false)
		if c > 0:
			GameState.add_cans(c, false)
		out.append({"week": int(row.get("week", -1)), "rank": int(row.get("rank", 0)), "gold": g, "cans": c})
	if not out.is_empty():
		GameState.save_game()
	return out


## 이번 주 협동 순위 — 상위 top 명 + 내 위아래 near 명만.
## {"week","total","me":{rank,floors,runs},"rows":[{rank,id,name,cat,floors,runs}, ...]} · 실패면 {}.
static func rank_board(top: int, near: int) -> Dictionary:
	if not available():
		return {}
	var res := await _call("coop_rank_board", {"p_top": top, "p_near": near})
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}
