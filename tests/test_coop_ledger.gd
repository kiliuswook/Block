extends Node
## 서바이벌 결과 장부 회귀 (2026-12-11, docs/systems/coop.md 6.5절 — 네트워크 문제 대응).
##  - 끝을 못 본 온라인 판(앱 강제 종료) → 다음 flush 에서 4위 트로피를 깎고 올리기 줄에 넣는다(한 번만).
##  - 정상으로 끝난 판(end_match) → 깎지 않는다.
##  - 서버가 꺼져 있으면(tests/ 실행) 결과는 줄에 남는다 — 연결이 돌아오면 다시 올린다.
##  - answered(): 2xx·4xx 는 지우고, 0(연결 실패)·5xx 는 남긴다.
##   godot --headless --path . res://tests/test_coop_ledger.tscn → ALL TESTS PASSED

const Ledger := preload("res://mobile/coop/coop_ledger.gd")
const TrophyStore := preload("res://mobile/battle/trophy_store.gd")
const CoopRules := preload("res://mobile/coop/coop_rules.gd")

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fails += 1


func _ready() -> void:
	Ledger.dry = true
	TrophyStore.dry = true
	Ledger.reset()
	TrophyStore.debug_set(1000)
	# 1) 끝을 못 본 판
	var mates := [[1000, false], [1050, false], [1000, true]]
	Ledger.begin_match("m1", mates)
	_check(Ledger.open_match() == "m1", "판 시작이 적혔다")
	await Ledger.flush()
	var want := 1000 + CoopRules.trophy_delta(1000, 4, mates.duplicate(true))
	_check(TrophyStore.trophy() == want, "끝을 못 본 판 = 4위 트로피 (%d → %d)" % [1000, TrophyStore.trophy()])
	_check(Ledger.open_match() == "", "정산한 판은 지운다")
	var q := Ledger.queued()
	_check(q.size() == 1 and int(q[0].p) == 4, "4위 결과가 올리기 줄에 남는다 (서버 꺼짐)")
	await Ledger.flush()
	_check(TrophyStore.trophy() == want and Ledger.queued().size() == 1, "두 번 정산하지 않는다")
	# 2) 정상으로 끝난 판
	Ledger.reset()
	TrophyStore.debug_set(1000)
	Ledger.begin_match("m2", mates)
	Ledger.end_match()
	await Ledger.submit(12, 2)
	_check(TrophyStore.trophy() == 1000, "끝을 본 판은 장부가 트로피를 건드리지 않는다")
	q = Ledger.queued()
	_check(q.size() == 1 and int(q[0].p) == 2 and int(q[0].f) == 12, "결과는 서버가 돌아올 때까지 줄에 남는다")
	# 3) 다시 보낼지
	_check(Ledger.answered(200) and Ledger.answered(204) and Ledger.answered(400), "2xx·4xx = 답을 받았다")
	_check(not Ledger.answered(0) and not Ledger.answered(503), "0·5xx = 다시 보낸다")
	Ledger.reset()
	print("ALL TESTS PASSED" if _fails == 0 else "TESTS FAILED: %d" % _fails)
	get_tree().quit()
