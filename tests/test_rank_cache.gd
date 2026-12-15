extends Node
## 순위 창 결과 잠시 보관 (mobile/battle/rank_cache.gd, docs/systems/ranking.md 7절).
## 실행: godot --headless --path . res://tests/test_rank_cache.tscn → ALL TESTS PASSED

const RankCache := preload("res://mobile/battle/rank_cache.gd")
const Server := preload("res://mobile/battle/battle_server.gd")  # 불러와지는지(컴파일)만 본다
const Record := preload("res://mobile/coop/solo_record.gd")

var failures := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok   ", what)
	else:
		failures += 1
		print("FAIL ", what)


func _ready() -> void:
	RankCache.clear()
	var d := {"rows": [{"rank": 1, "id": "a", "trophy": 1200}], "me": {"rank": 1}}
	_check(RankCache.take("multi", ["me", 1200]).is_empty(), "처음엔 비어 있다")
	RankCache.keep("multi", ["me", 1200], d)
	var got := RankCache.take("multi", ["me", 1200])
	_check(got == d, "같은 key 면 받아 둔 결과")
	got.rows[0].trophy = 1
	_check(RankCache.take("multi", ["me", 1200]).rows[0].trophy == 1200, "돌려준 값을 고쳐도 보관본은 그대로")
	_check(RankCache.take("single", ["me", 1200]).is_empty(), "보드가 다르면 따로")
	_check(RankCache.take("multi", ["me", 1230]).is_empty(), "내 트로피가 바뀌면 새로 받는다")
	_check(RankCache.take("multi", ["me", 1200]).is_empty(), "key 가 어긋난 보관본은 지워진다")
	RankCache.keep("multi", ["me", 1200], {})
	_check(RankCache.take("multi", ["me", 1200]).is_empty(), "실패 결과({})는 보관하지 않는다")
	RankCache.keep("multi", ["me", 1200], d)
	RankCache._boards.multi.at = Time.get_ticks_msec() - RankCache.KEEP_MSEC - 1
	_check(RankCache.take("multi", ["me", 1200]).is_empty(), "1분이 지나면 새로 받는다")
	_check(Server != null and Record != null, "battle_server · solo_record 불러옴")
	RankCache.clear()
	print("ALL TESTS PASSED" if failures == 0 else "%d FAILED" % failures)
	get_tree().quit(1 if failures else 0)
