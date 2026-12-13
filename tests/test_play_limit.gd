extends Node
## 하루 플레이 횟수 회귀 테스트 (docs/systems/play_limit.md).
## Run: godot --headless --path . res://tests/test_play_limit.tscn → ALL TESTS PASSED
## 실기 세이브를 건드리지 않는다 (save_enabled = false).

const MOBILE := "res://mobile/mobile_platform.gd"
const C := GameState.MODE_CLASSIC
const E := GameState.MODE_ENDLESS

var _fails := 0
var _impl: PlatformBase


func _ready() -> void:
	GameState.save_enabled = false
	_impl = load(MOBILE).new()
	_impl.mock = true
	Platform.impl = _impl
	_test_basic()
	await _test_ads()
	_test_vip()
	_test_days()
	_test_merge()
	_test_off()
	await _test_title()
	await _test_mobile_modes()
	Bm.plays_force = -1
	Bm.debug_day = ""
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _reset() -> void:
	Bm.plays_force = 1
	Bm.debug_day = "2026-12-07"
	Bm.debug_now = -1
	Bm.busy = false
	GameState.play_counts = {}
	GameState.vip_until = ""
	_impl.mock = true
	_impl.mock_result = true
	_impl.mock_ready = true


func _test_basic() -> void:
	_reset()
	_chk(Bm.plays_left(C) == 3 and Bm.plays_left(E) == 3, "처음엔 모드마다 3판")
	for i in 3:
		_chk(Bm.use_play(C), "스테이지 %d판째" % (i + 1))
	_chk(not Bm.play_ok(C) and not Bm.use_play(C), "스테이지 4판째는 막힌다")
	_chk(Bm.plays_used(C) == 3, "막힌 시도는 세지 않는다")
	_chk(Bm.plays_left(E) == 3, "무한은 따로 센다")
	_chk(Bm.plays_unlimited(99) and Bm.use_play(99) and Bm.plays_used(C) == 3,
			"대전 등 다른 모드는 무제한·세지 않는다")


func _test_ads() -> void:
	_reset()
	for i in 3:
		Bm.use_play(E)
	_chk(Bm.play_ad_offered(E), "다 쓰면 광고 충전 제안")
	_chk(await Bm.claim_more_plays(E) and Bm.plays_left(E) == 3 and Bm.plays_cap(E) == 6,
			"광고 한 번에 3판 더")
	_impl.mock_result = false
	_chk(not await Bm.claim_more_plays(E) and Bm.plays_cap(E) == 6, "광고 실패면 그대로")
	_impl.mock_result = true
	_chk(await Bm.claim_more_plays(E) and await Bm.claim_more_plays(E), "하루 세 번까지")
	_chk(not Bm.play_ad_offered(E) and not await Bm.claim_more_plays(E) and Bm.plays_cap(E) == 12,
			"네 번째 충전은 없다 (하루 최대 12판)")
	_chk(Bm.play_ads_left(C) == 3, "충전 횟수도 모드마다 따로")


func _test_vip() -> void:
	_reset()
	GameState.vip_until = "2099-01-01"
	for i in 10:
		Bm.use_play(C)
	_chk(Bm.plays_unlimited(C) and Bm.play_ok(C) and Bm.plays_left(C) > 100, "VIP는 무제한")
	GameState.vip_until = "2026-12-06"
	_chk(not Bm.play_ok(C), "VIP가 끝나면 그날 쓴 판이 다시 센다")


func _test_days() -> void:
	_reset()
	for i in 3:
		Bm.use_play(C)
	Bm.debug_day = "2026-12-08"
	_chk(Bm.plays_left(C) == 3, "다음 날 다시 3판")
	Bm.use_play(C)
	# 기기 시계를 앞당겼다 되돌림: 저장된 날(12-08)이 미래 — 서버 시계를 모르면 어제 몫이 되살아나지 않는다
	GameState.play_counts = {"day": "2026-12-09", "classic": 3}
	Bm.debug_day = ""
	Bm.debug_now = int(Time.get_unix_time_from_datetime_string("2026-12-08T12:00:00"))
	var cloud := get_node("/root/Cloud")
	var known: bool = cloud.server_known
	cloud.server_known = false
	_chk(not Bm.play_ok(C) and str(GameState.play_counts.day) == "2026-12-09",
			"시계를 되돌려도 횟수가 새로 생기지 않는다")
	cloud.server_known = true
	_chk(not Bm.play_ok(C) and str(GameState.play_counts.day) <= "2026-12-08",
			"서버 시계를 알면 날짜만 오늘로 — 쓴 횟수는 그대로")
	cloud.server_known = known
	Bm.debug_now = -1
	_chk(Cloud.parse_http_date("Mon, 07 Dec 2026 08:47:18 GMT")
			== int(Time.get_unix_time_from_datetime_string("2026-12-07T08:47:18")),
			"Date 머리글 읽기")
	_chk(Cloud.parse_http_date("garbage") == 0, "못 읽는 Date 는 0")


func _test_merge() -> void:
	var a := {"day": "2026-12-07", "classic": 2, "endless": 0}
	var b := {"day": "2026-12-07", "classic": 1, "endless": 3, "endless_ad": 1}
	var m := GameState.merge_play_counts(a, b)
	_chk(int(m.classic) == 2 and int(m.endless) == 3 and int(m.endless_ad) == 1, "같은 날이면 큰 값")
	_chk(str(GameState.merge_play_counts(a, {"day": "2026-12-06", "classic": 9}).day) == "2026-12-07",
			"지난 날 세이브는 무시")
	_chk(int(GameState.merge_play_counts(a, {"day": "2026-12-08", "classic": 1}).classic) == 1,
			"더 늦은 날 세이브를 쓴다")
	# 저장·불러오기 왕복 + 초기화로 지워지지 않는다
	_reset()
	Bm.use_play(C)
	var d: Dictionary = GameState.save_dict()
	if not d.is_empty():
		_chk(d.has("play_counts"), "세이브에 들어간다")


func _test_off() -> void:
	_reset()
	Bm.plays_force = 0
	for i in 5:
		_chk(Bm.use_play(C), "제한 없는 빌드(스팀·PC 웹)는 세지 않는다 %d" % i)
	_chk(GameState.play_counts.is_empty() or int(GameState.play_counts.get("classic", 0)) == 0,
			"제한 없는 빌드는 기록도 안 남긴다")


func _test_title() -> void:
	_reset()
	GameState.play_counts = {"day": "2026-12-07", "classic": 3}
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate() \
			if ResourceLoader.exists("res://mobile/ui/title_mobile.tscn") \
			else load("res://core/scenes/title.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	t._start(C)
	await get_tree().process_frame
	_chk(t.is_inside_tree() and t._plays_pop != null and t._plays_pop.visible,
			"횟수가 없으면 시작 대신 충전 창")
	_chk(t._plays_ad.get_meta("state") == 0, "광고 버튼이 눌린다")
	t._on_plays_ad()
	await get_tree().create_timer(1.0).timeout
	_chk(not t._plays_pop.visible and Bm.plays_left(C) == 3, "광고를 보면 창이 닫히고 3판")
	t.queue_free()
	await get_tree().process_frame


## 2026-12-13 원더 "싱글, 멀티 각각 하루에 3판 · 광고 보면 3판 충전 · VIP 무제한" — 로비 플레이 탭의 두 카드.
func _test_mobile_modes() -> void:
	_reset()
	const S := Bm.PLAY_SINGLE
	const M := Bm.PLAY_MULTI
	_chk(Bm.limited_mode(S) and Bm.limited_mode(M), "싱글·멀티는 제한 모드")
	_chk(Bm.plays_left(S) == 3 and Bm.plays_left(M) == 3, "싱글·멀티 각 3판")
	for i in 3:
		Bm.use_play(S)
	_chk(not Bm.play_ok(S) and Bm.plays_left(M) == 3, "싱글을 다 써도 멀티는 따로")
	_chk(await Bm.claim_more_plays(S) and Bm.plays_left(S) == 3, "싱글 광고 충전 3판")
	_chk(int(GameState.play_counts.get("single", 0)) == 3 and int(GameState.play_counts.get("single_ad", 0)) == 1,
			"세이브 칸 single · single_ad")
	GameState.vip_until = "2099-01-01"
	_chk(Bm.plays_unlimited(S) and Bm.plays_unlimited(M), "VIP 는 싱글·멀티 무제한")
	GameState.vip_until = ""
	# 로비: 판이 없으면 싱글 [시작]·서바이벌 [시작] 모두 충전 창, 있으면 싱글은 시작할 때 한 판
	GameState.play_counts = {"day": "2026-12-07", "single": 3, "multi": 3}
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	t._start_solo()
	await get_tree().process_frame
	_chk(t._plays_pop != null and t._plays_pop.visible and t._plays_mode == S, "싱글 판이 없으면 충전 창")
	_chk(str(t._plays_msg.text).contains(tr("SOLO_TITLE")), "창 문구에 싱글 무한모드 이름")
	t._plays_pop.visible = false
	t._start_coop()
	await get_tree().process_frame
	_chk(t._plays_pop.visible and t._plays_mode == M and (t._matching == null or not t._matching.visible),
			"멀티 판이 없으면 대기룸 대신 충전 창")
	t.queue_free()
	await get_tree().process_frame
	# 멀티는 판이 잡힐 때 한 판 (대기룸에 들어가기만 하면 쓰지 않는다)
	GameState.play_counts = {"day": "2026-12-07"}
	var mo: Control = load("res://mobile/battle/matching_overlay.gd").new()
	mo.go_scene = false
	mo.room_ok = 0
	add_child(mo)
	mo.coop = true
	mo._on_matched({})
	_chk(Bm.plays_used(M) == 1 and Bm.plays_used(S) == 0, "서바이벌 판이 잡히면 멀티 한 판")
	mo.queue_free()
	await get_tree().process_frame


func _chk(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)
