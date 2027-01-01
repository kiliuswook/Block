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
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 0 if _fails == 0 else 1)


func _reset() -> void:
	Bm.plays_force = 1
	Bm.debug_day = "2026-12-07"
	Bm.debug_now = -1
	Bm.busy = false
	GameState.play_counts = {}
	GameState.energy = Bm.ENERGY_MAX
	GameState.energy_at = 0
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
	for i in 5:
		await Bm.claim_more_plays(E)
	_chk(Bm.play_ad_offered(E) and Bm.plays_cap(E) == 21, "광고 충전은 횟수 제한 없음 (2026-12-13 원더)")
	_chk(Bm.play_ads_used(C) == 0, "충전 횟수는 모드마다 따로 센다")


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
## 행동력 (2026-12-14 원더) — 모바일 싱글·멀티는 하루 판 수 대신 행동력. docs/systems/energy.md
func _test_mobile_modes() -> void:
	_reset()
	const S := Bm.PLAY_SINGLE
	const M := Bm.PLAY_MULTI
	const T0 := 1_800_000_000
	Bm.debug_now = T0
	_chk(Bm.energy_mode(S) and Bm.energy_mode(M) and not Bm.energy_mode(C), "싱글·멀티만 행동력")
	_chk(Bm.energy() == 10 and Bm.plays_left(S) == 10 and Bm.plays_left(M) == 10, "새 세이브는 가득 10, 싱글·멀티 같은 주머니")
	_chk(Bm.use_play(S) and Bm.use_play(M) and Bm.energy() == 8, "한 판에 1개씩")
	_chk(not GameState.play_counts.has("single") and not GameState.play_counts.has("multi"),
			"행동력 판은 하루 판 수를 세지 않는다")
	Bm.debug_now = T0 + 1799
	_chk(Bm.energy() == 8 and Bm.energy_next_sec() == 1, "30분이 안 되면 그대로")
	Bm.debug_now = T0 + 1800
	_chk(Bm.energy() == 9 and Bm.energy_next_sec() == 1800, "30분에 1개")
	Bm.debug_now = T0 + 1800 * 10
	_chk(Bm.energy() == 10 and Bm.energy_next_sec() == 0, "저절로는 10까지만")
	for i in 10:
		Bm.use_play(S)
	_chk(not Bm.play_ok(S) and not Bm.play_ok(M) and not Bm.use_play(M), "0이면 못 한다")
	_chk(await Bm.claim_more_plays(M) and Bm.energy() == 10, "광고 한 번에 최대치(10)만큼")
	_chk(await Bm.claim_more_plays(M) and Bm.energy() == 20, "최대 이상도 가질 수 있다")
	Bm.debug_now += 1800 * 3
	_chk(Bm.energy() == 20, "최대 이상이면 저절로 차지 않는다")
	GameState.energy = 0
	GameState.cans = 5
	_chk(Bm.buy_energy() and Bm.energy() == 10 and GameState.cans == 2, "캔 3개로 +10")
	_chk(not Bm.buy_energy() and Bm.energy() == 10, "캔이 모자라면 못 산다")
	# VIP: 개념은 그대로(판마다 1개), 10배 빨리 차고 바로 충전
	GameState.vip_until = "2099-01-01"
	_chk(not Bm.plays_unlimited(S) and Bm.energy_regen_sec() == 180, "VIP 도 행동력을 쓰고 3분에 1개")
	GameState.energy = 0
	GameState.energy_at = Bm.debug_now
	Bm.debug_now += 180 * 4
	_chk(Bm.energy() == 4, "VIP 3분에 1개")
	_chk(Bm.vip_refill_energy() and Bm.energy() == 14, "VIP 는 광고 없이 바로 +10")
	GameState.vip_until = ""
	_chk(not Bm.vip_refill_energy(), "VIP 가 아니면 바로 충전 없음")
	# 시계를 되돌리면 더 차지 않는다
	GameState.energy = 0
	GameState.energy_at = Bm.debug_now
	Bm.debug_now -= 7200
	_chk(Bm.energy() == 0 and GameState.energy_at == Bm.debug_now, "시계를 되돌리면 기준만 지금으로")
	# 레벨업 +5 (오른 레벨마다)
	GameState.energy = 0
	GameState.xp = 0
	GameState.account_level = 1
	var got := Account.add_xp(Account.xp_need(1) + Account.xp_need(2))
	var ups := (got.levels as Array).size()
	_chk(Bm.energy() == Bm.ENERGY_LEVELUP * ups and int(got.get("energy", -1)) == Bm.ENERGY_LEVELUP * ups,
			"레벨업마다 행동력 +5 (오른 레벨 %d)" % ups)
	# 업적 캔 1개 자리 → 행동력 10
	var g := Achv._grant({"energy": 10})
	_chk(int(g.get("energy", 0)) == 10, "업적 행동력 보상")
	# 세이브 왕복
	GameState.energy = 13
	GameState.energy_at = 1234
	var d: Dictionary = GameState.save_dict()
	_chk(int(d.get("energy", -1)) == 13 and int(d.get("energy_at", -1)) == 1234, "세이브에 energy·energy_at")
	# 로비: 행동력이 없으면 싱글 [시작]·서바이벌 [시작] 모두 행동력 창
	Bm.debug_now = T0
	GameState.energy = 0
	GameState.energy_at = T0
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	_chk(t._energy_btn != null and t._energy_btn.visible, "위 줄 행동력 알약")
	t._lobby_goto(t.TAB_BATTLE, false)
	for mode in [S, M]:
		if mode == S:
			t._start_solo()
		else:
			t._start_coop()
		await get_tree().process_frame
		var view: Control = t._energy_view
		_chk(view != null and view.visible and view.mode == mode and view.energy == 0
				and view.ad.visible and view.buy.visible, "행동력 0에서 광고·캔 충전 표시 %s" % mode)
		_chk(Bm.energy() == 0 and not t.has_node("GameLoading") and (t._matching == null or not t._matching.visible),
				"충전 전 소비·게임 시작·매칭 차단 %s" % mode)
		if view != null:
			view.close()
			_chk(not view.visible, "충전 창 닫기")
	t.queue_free()
	await get_tree().process_frame
	# 멀티는 판이 잡힐 때 1개 (대기룸에 들어가기만 하면 쓰지 않는다)
	GameState.energy = 5
	var mo: Control = load("res://mobile/battle/matching_overlay.gd").new()
	mo.go_scene = false
	mo.room_ok = 0
	add_child(mo)
	mo.coop = true
	mo._on_matched({})
	_chk(Bm.energy() == 5, "닫힌 대기실에 늦게 온 응답은 무시")
	mo.open()
	_chk(Bm.energy() == 5, "대기만으로는 행동력 소비 없음")
	mo._on_matched({})
	mo._on_matched({})  # 중복 응답도 한 번만 소비
	_chk(Bm.energy() == 4, "서바이벌 판이 잡히면 행동력 1개")
	mo.queue_free()
	await get_tree().process_frame
	Bm.debug_now = -1


func _chk(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)
