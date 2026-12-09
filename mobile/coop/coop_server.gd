extends RefCounted
## 협동 랭킹 서버 호출 — Supabase 함수 coop_submit · coop_rank_board
## (server/supabase/ops/coop_rank.sql, docs/systems/coop.md 8절, 2026-12-09).
## 순위 = 이번 주(대전·주간 랭킹과 같은 월요일 0시 KST 주) 팀 최고 층수. 보상은 없다(제안).
## Cloud 가 꺼져 있거나(설정 비어 있음 · tests/ 실행 · 스팀) 서버에 함수가 없으면 호출이 실패하고
## 화면은 "순위를 불러오지 못했다"로 떨어진다. class_name 없음 — preload.


static func available() -> bool:
	return Cloud.enabled()


static func _call(fn: String, args: Dictionary) -> Dictionary:
	if not await Cloud.ensure_auth():
		return {"code": 0, "data": null}
	return await Cloud._api(HTTPClient.METHOD_POST, "/rest/v1/rpc/" + fn, JSON.stringify(args))


static func _ok(res: Dictionary) -> bool:
	var c := int(res.get("code", 0))
	return c >= 200 and c < 300


## 판 끝 — 팀 기록(층)을 이번 주 보드에 올린다. 서버가 이번 주 최고만 남긴다. 판 수도 센다.
static func submit(floors: int) -> void:
	if not available():
		return
	await _call("coop_submit", {"p_floors": maxi(floors, 0), "p_name": GameState.display_name(),
			"p_cat": GameState.selected_cat})


## 이번 주 협동 순위 — 상위 top 명 + 내 위아래 near 명만.
## {"week","total","me":{rank,floors,runs},"rows":[{rank,id,name,cat,floors,runs}, ...]} · 실패면 {}.
static func rank_board(top: int, near: int) -> Dictionary:
	if not available():
		return {}
	var res := await _call("coop_rank_board", {"p_top": top, "p_near": near})
	var d: Variant = res.get("data")
	return d if _ok(res) and d is Dictionary else {}
