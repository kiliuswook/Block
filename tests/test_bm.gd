extends Node
## 모바일 BM 회귀 테스트 (docs/systems/bm.md).
## Run: godot --headless --path . res://tests/test_bm.tscn → ALL TESTS PASSED
## 실기 세이브를 건드리지 않는다 (save_enabled = false, 왕복은 임시 파일로).

const TMP_SAVE := "user://test_bm_save.json"  # 실기 save.json은 건드리지 않는다
const MOBILE := "res://mobile/mobile_platform.gd"
const DEATH_POPUP := preload("res://core/scripts/death_popup.gd")
const USER_HUD := preload("res://core/scripts/user_hud.gd")
const CustomCat := preload("res://core/scripts/custom_cat.gd")

var _fails := 0
var _impl: PlatformBase


func _ready() -> void:
	GameState.save_enabled = false
	_impl = load(MOBILE).new()  # setup()은 창 크기를 건드리므로 부르지 않는다
	_impl.mock = true
	await _test_generic()
	await _test_release()
	await _test_showcase()
	await _test_admob()
	Platform.impl = _impl
	await _test_caps()
	await _test_fail()
	await _test_vip_auto()
	await _test_revive()
	await _test_packs()
	await _test_starter()
	await _test_vip_buy()
	_test_exchange()
	_test_reset()
	_test_roundtrip()
	_test_clock()
	await _test_run_award()
	await _test_popup()
	await _test_title()
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	await preload("res://tests/mobile_cleanup.gd").finish(get_tree(), 0 if _fails == 0 else 1)


func _reset() -> void:
	Bm.debug_day = "2026-12-01"
	Bm.debug_now = -1
	GameState.free_gacha_at = 0
	GameState.gold = 0
	GameState.cans = 0
	GameState.vip_until = ""
	GameState.vip_buys = 0
	GameState.ad_counts = {}
	GameState.iap_first = []
	GameState.starter_bought = false
	GameState.install_day = "2026-12-01"
	GameState.parts_owned = {}
	GameState.copies = {}
	_impl.mock = true
	_impl.mock_result = true
	_impl.mock_ready = true


## 스팀·웹 — 광고도 결제도 없다.
func _test_generic() -> void:
	Platform.impl = PlatformBase.new()
	_reset()
	GameState.vip_until = "2099-01-01"
	_chk(not Bm.charge_on() and not Bm.gold2x_ok(100) and not Bm.on_sale("cans_10"),
			"기본 플랫폼에서는 광고·결제가 꺼져 있다")
	_chk(Bm.vip_gold2x(100) == 0 and await Bm.claim_daily_can() == 0,
			"기본 플랫폼에서는 VIP 자동 적용도 없다")
	_chk(not await Bm.buy("cans_10") and GameState.cans == 0, "기본 플랫폼에서는 살 수 없다")


## 릴리스 빌드 흉내 — 플러그인이 없으면 모의 결제가 꺼진다.
func _test_release() -> void:
	Platform.impl = _impl
	_reset()
	_impl.mock = false
	_chk(not Platform.supports_ads() and not Platform.supports_iap(),
			"릴리스에서 플러그인이 없으면 supports_*()가 거짓")
	_chk(not await Platform.purchase("cans_700") and not await Platform.show_rewarded("gold2x"),
			"릴리스에서는 모의 결제·광고가 실패한다")
	_chk(not await Bm.buy("cans_700") and await Bm.claim_daily_can() == 0
			and GameState.cans == 0, "릴리스에서 공짜 캔이 나오지 않는다")
	_chk((await Platform.restore_purchases()).is_empty(), "릴리스에서는 복원할 것도 없다")
	_chk(Platform.price_text("vip") == "", "릴리스에서는 모의 가격이 안 나온다")


## 평소 모바일 웹 — 상품·광고 버튼은 보이지만 누르면 앱 안내만, 재화는 그대로.
func _test_showcase() -> void:
	Platform.impl = _impl
	_reset()
	_impl.mock = false
	Bm.web_force = 1
	_chk(Bm.showcase() == (Bm.WEB_PREVIEW == "show"), "평소 웹: 보여 주기 모드")
	if Bm.WEB_PREVIEW == "show":
		_chk(Bm.ads_on() and Bm.iap_on() and Bm.on_sale(Bm.VIP_FIRST) and Bm.on_sale("cans_10")
				and Bm.offered(Bm.DAILY_CAN) and Bm.ad_ready(Bm.FREE_GACHA),
				"평소 웹: 광고 보기·VIP·캔 팩이 보인다")
		_chk(Bm.price_text(Bm.VIP) == "₩4,900" and Bm.price_text(Bm.VIP_FIRST) == "₩2,450",
				"평소 웹: 가격표가 보인다")
		_chk(not await Bm.buy(Bm.VIP_FIRST) and not await Bm.buy("cans_10")
				and await Bm.claim_daily_can() == 0 and await Bm.claim_gold2x(100) == 0
				and (await Bm.claim_free_gacha()).is_empty(),
				"평소 웹: 눌러도 아무것도 받지 못한다")
		_chk(GameState.cans == 0 and GameState.gold == 0 and not Bm.vip_active()
				and GameState.ad_counts.is_empty(), "평소 웹: 재화·VIP·광고 횟수 그대로")
		_chk(Bm.fail_text(true) == tr("BM_APP_ONLY") and Bm.fail_text(false) == tr("BM_APP_ONLY"),
				"평소 웹: 앱 안내 문구")
	_chk(Bm.web_mock() == (Bm.WEB_PREVIEW == "mock"), "평소 웹: 모의 체험 표시 여부가 설정과 같다")
	if Bm.WEB_PREVIEW == "mock":
		# 웹 체험: 모의 플랫폼(mock)으로 실제처럼 — 첫 구매 2배·하루 횟수·VIP가 평소 규칙대로.
		_impl.mock = true
		_chk(not Bm.showcase(), "웹 체험: 보여 주기 아님")
		_chk(await Bm.buy("cans_10") and GameState.cans == 20, "웹 체험: 캔 팩 첫 구매 2배")
		_chk(await Bm.buy("cans_10") and GameState.cans == 30, "웹 체험: 두 번째는 1배")
		_chk(await Bm.claim_daily_can() == 1 and await Bm.claim_daily_can() == 0,
				"웹 체험: 하루 캔은 하루 1번")
		_chk(await Bm.buy(Bm.vip_sku()) and Bm.vip_active() and Bm.vip_on(), "웹 체험: VIP")
		_impl.mock = false
		_reset()
		_impl.mock = false
	_impl.mock = true  # ?bm=test (모의) — 보여 주기가 아니라 실제처럼
	_chk(not Bm.showcase() and Bm.fail_text(true) == tr("BM_AD_FAIL"), "?bm=test 는 예전 그대로")
	_impl.mock = false
	Bm.web_force = 0  # 안드로이드(웹 아님) — 플러그인이 없으면 예전처럼 숨는다
	_chk(not Bm.showcase() and not Bm.ads_on() and not Bm.iap_on(), "안드로이드는 그대로")
	Bm.web_force = 1
	Platform.impl = PlatformBase.new()  # 스팀·PC 웹 루트
	_chk(not Bm.showcase() and not Bm.iap_on(), "모바일이 아니면 보여 주기 없음")
	Platform.impl = _impl
	Bm.web_force = -1
	_reset()


## AdMob 단위 ID 매핑과 어댑터 (애드온 API를 흉내 낸 가짜로).
func _test_admob() -> void:
	var ads: RefCounted = _impl.ads
	_chk(not ads.available() and not ads.ready(), "애드온이 없으면 AdMob은 꺼져 있다")
	var want_ids := Bm.AD_CAPS.keys().duplicate()
	want_ids.sort()
	var have_ids := Array(ads.PLACEMENTS).duplicate()
	have_ids.sort()
	_chk(have_ids == want_ids, "광고 자리 id가 Bm과 같다 (무료 뽑기 둘도 광고, 2026-12-13)")
	var seen := {}
	for p: String in ads.PLACEMENTS:
		ads.test_ads = true
		_chk(ads.unit_id(p) == ads.TEST_UNIT, "디버그는 테스트 단위 " + p)
		ads.test_ads = false
		var id: String = ads.unit_id(p)
		_chk(id.begins_with("ca-app-pub-8781487635021961/"), "릴리스는 실제 단위 " + p)
		seen[id] = true
	_chk(seen.size() == 4 and ads.unit_id("none") == "", "단위 4개가 서로 다르다")
	_chk(ads.app_id() == "ca-app-pub-8781487635021961~1063574615", "앱 ID")
	# CI 가 cattris/ads/force_test 를 켜면 릴리스 빌드도 테스트 단위 (TestFlight 광고 확인용).
	ProjectSettings.set_setting(ads.FORCE_TEST, true)
	var forced: RefCounted = load("res://mobile/admob_ads.gd").new()
	_chk(forced.test_ads and forced.unit_id("gold2x") == ads.TEST_UNIT, "force_test 면 테스트 단위")
	ProjectSettings.set_setting(ads.FORCE_TEST, null)
	_chk(load("res://mobile/admob_ads.gd").new().test_ads == OS.is_debug_build(), "force_test 가 없으면 빌드 종류대로")
	# 가짜 애드온 — 불러오기 → 보기 → 보상/닫힘/실패 → 다시 불러오기.
	ads = load("res://mobile/admob_ads.gd").new()
	ads.reward_grace = 0.05
	ads.show_wait = 1
	ads._mods = {"mobile_ads": FakeMobileAds.new(), "init_listener": FakeCb, "loader": FakeLoader,
			"request": FakeCb, "load_callback": FakeCb, "full_screen": FakeCb,
			"reward_listener": FakeCb}
	ads.start()
	_chk(ads.ready("gold2x") and ads.ready("levelup2x"), "초기화 뒤 자리마다 불러온다")
	for c: Array in [["earn", true], ["earn_late", true], ["close", false], ["fail", false],
			["silent", false]]:
		FakeAd.act = c[0]
		_chk(await ads.show("gold2x") == c[1], "광고 결과 " + str(c[0]))
		_chk(ads.ready("gold2x"), "다음 광고를 다시 불러온다 " + str(c[0]))
	FakeLoader.fail = true
	FakeAd.act = "earn"
	_chk(await ads.show("gold2x") and not ads.ready("gold2x") and ads.ready("daily_can"),
			"다시 불러오기가 실패하면 그 자리만 준비 안 됨")
	_chk(not await ads.show("gold2x"), "준비 안 된 광고는 못 튼다")
	FakeLoader.fail = false
	# 모의 로더를 재시도까지 살려 두어 대기 중인 코루틴을 남기지 않는다.
	await get_tree().create_timer(ads.RETRY_MIN + 0.1).timeout
	_chk(ads.ready("gold2x"), "광고 재시도 뒤 다시 준비됨")


class FakeCb:
	var on_initialization_complete: Callable
	var on_ad_loaded: Callable
	var on_ad_failed_to_load: Callable
	var on_ad_showed_full_screen_content: Callable
	var on_ad_dismissed_full_screen_content: Callable
	var on_ad_failed_to_show_full_screen_content: Callable
	var on_user_earned_reward: Callable


class FakeMobileAds:
	func initialize(l: Object) -> void:
		l.on_initialization_complete.call(null)


class FakeLoader:
	static var fail := false

	func load(_unit: String, _req: Object, cb: Object) -> void:
		if fail:
			cb.on_ad_failed_to_load.call(null)
		else:
			cb.on_ad_loaded.call(FakeAd.new())


class FakeAd:
	static var act := ""
	var full_screen_content_callback: Object

	func show(l: Object) -> void:
		var f := full_screen_content_callback
		if act == "silent":
			return
		if act == "fail":
			f.on_ad_failed_to_show_full_screen_content.call_deferred(null)
			return
		f.on_ad_showed_full_screen_content.call_deferred()
		if act == "earn":
			l.on_user_earned_reward.call_deferred(null)
		f.on_ad_dismissed_full_screen_content.call_deferred()
		if act == "earn_late":
			l.on_user_earned_reward.call_deferred(null)

	func destroy() -> void:
		pass


func _test_caps() -> void:
	_reset()
	_chk(not Bm.gold2x_ok(49) and Bm.gold2x_ok(50), "골드 2배는 정산 50부터")
	for i in 8:
		_chk(await Bm.claim_gold2x(100) == 100, "골드 2배 %d번째" % (i + 1))
	_chk(await Bm.claim_gold2x(100) == 0 and GameState.gold == 800, "골드 2배는 하루 8번")
	# 매일 무료 뽑기 (2026-12-13) — 광고를 보면 캐릭터 10장 · 장비 1장, 각각 하루 한 번.
	_impl.mock_ready = false
	_chk(Bm.free_gacha_ready() and not Bm.ad_ready(Bm.FREE_GACHA)
			and (await Bm.claim_free_gacha()).is_empty() and Bm.free_gacha_left() == 1,
			"광고가 준비 안 되면 무료 뽑기를 못 받고 횟수도 그대로")
	_impl.mock_ready = true
	_impl.mock_result = false
	_chk((await Bm.claim_free_gacha()).is_empty() and Bm.free_gacha_left() == 1, "광고를 끝까지 안 보면 못 받는다")
	_impl.mock_result = true
	var cap := GameState.gacha_capacity(GameState.GACHA_RANDOM)
	_chk((await Bm.claim_free_gacha()).size() == mini(Bm.FREE_GACHA_N, cap), "캐릭터 무료 뽑기 10장 (광고)")
	_chk(not Bm.free_gacha_ready() and (await Bm.claim_free_gacha()).is_empty(), "캐릭터 무료 뽑기는 하루 한 번")
	_chk(Bm.free_gacha_ready(Bm.FREE_GEAR) and (await Bm.claim_free_gacha(Bm.FREE_GEAR)).size() == Bm.FREE_GEAR_N,
			"장비 무료 뽑기 1장 (광고)")
	_chk((await Bm.claim_free_gacha(Bm.FREE_GEAR)).is_empty(), "장비 무료 뽑기도 하루 한 번")
	Bm.debug_day = "2026-12-02"
	_chk(Bm.free_gacha_ready() and Bm.free_gacha_ready(Bm.FREE_GEAR), "다음 날 다시 무료 뽑기")
	Bm.debug_day = "2026-12-01"
	_chk(GameState.gold == 800 and GameState.cans == 0, "무료 뽑기는 골드·캔을 안 쓴다")
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = ""
	_chk(await Bm.claim_daily_can() == 1 and await Bm.claim_daily_can() == 0
			and GameState.cans == 1, "하루 캔은 하루 1번")
	for i in 12:
		await _noop_fast_levelup()
	_chk(GameState.gold == 800 + 12 * 10, "레벨업 2배는 상한이 없다")
	Bm.debug_day = "2026-12-02"
	_chk(Bm.ad_left(Bm.GOLD2X) == 8 and Bm.ad_left(Bm.DAILY_CAN) == 1, "날짜가 바뀌면 다시 찬다")
	# 겹쳐 누르기 — 광고가 도는 동안 두 번째 요청은 거절된다.
	Bm.claim_gold2x(100)
	_chk(Bm.busy and await Bm.claim_daily_can() == 0, "광고 중에는 다른 보상을 못 받는다")
	await get_tree().create_timer(0.8).timeout
	_chk(not Bm.busy and Bm.ad_used(Bm.GOLD2X) == 1, "첫 요청은 그대로 끝난다")


func _noop_fast_levelup() -> void:
	await Bm.claim_levelup2x(10)


## 광고를 끝까지 안 봤거나 준비가 안 됐으면 보상도 횟수도 없다.
func _test_fail() -> void:
	_reset()
	_impl.mock_result = false
	_chk(await Bm.claim_gold2x(100) == 0 and GameState.gold == 0
			and Bm.ad_used(Bm.GOLD2X) == 0, "광고를 닫으면 보상도 횟수도 없다")
	_chk(not await Bm.buy("cans_10") and GameState.cans == 0 and Bm.is_first_buy("cans_10"),
			"결제 취소는 아무것도 주지 않는다")
	_impl.mock_result = true
	_impl.mock_ready = false
	_chk(not Bm.ad_ready() and Bm.gold2x_ok(100), "광고가 없으면 버튼은 보이되 못 누른다")
	_chk(await Bm.claim_gold2x(100) == 0, "광고가 준비 안 되면 못 받는다")


## 부활 — 광고를 보면(VIP는 바로) 참, 하루 상한 없음. 광고가 준비 안 됐으면 창을 띄우지 않는다.
func _test_revive() -> void:
	_reset()
	_chk(Bm.revive_ready() and await Bm.claim_revive() and await Bm.claim_revive(),
			"광고를 보면 부활 (하루 상한 없음)")
	_impl.mock_result = false
	_chk(not await Bm.claim_revive(), "광고를 끝까지 안 보면 부활 못 한다")
	_impl.mock_result = true
	_impl.mock_ready = false
	_chk(not Bm.revive_ready(), "광고가 준비 안 됐으면 부활 창이 없다")
	GameState.vip_until = "2099-01-01"
	_chk(Bm.revive_ready() and await Bm.claim_revive(), "VIP는 광고 없이 부활")
	_impl.mock_ready = true
	# 보드: 판마다 한 번, 머리 위 블록을 치우고 이어서 한다.
	for mode: int in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS]:
		GameState.mode = mode
		var m: Node = load("res://core/scenes/main.tscn").instantiate()
		add_child(m)
		await get_tree().process_frame
		var b: Node = m.get_node("Board")
		_chk(not b.can_revive(), "살아 있을 때는 부활이 없다")
		for y in range(-2, b.rows):
			for x in b.COLS:
				b.grid[Vector2i(x, y)] = "T"
		b._kill_player()
		_chk(m._revive_pending and not m.death_popup.visible and b.can_revive(),
				"쓰러지면 정산보다 부활 창이 먼저")
		var gold := GameState.gold
		await m._on_revive_yes()
		var row := int(floor(b.player.position.y / b.CELL))
		var above := 0
		for c: Vector2i in b.grid:
			if c.y < row - b.REVIVE_CLEAR_ABOVE or (c.y < b.REVIVE_CLASSIC_ROWS and mode == GameState.MODE_CLASSIC):
				above += 1
		_chk(b.playing and b.player.alive and b.revived and above == 0 and GameState.gold == gold,
				"부활: 이어서 하고 머리 위가 비었다 (정산 전)")
		b._kill_player()
		_chk(not b.can_revive() and not m._revive_pending, "두 번째는 부활이 없다 — 바로 정산")
		m.queue_free()
		await get_tree().process_frame
	GameState.mode = GameState.MODE_CLASSIC


func _test_vip_auto() -> void:
	_reset()
	GameState.vip_until = "2099-01-01"
	_impl.mock_ready = false  # VIP는 광고를 기다리지 않는다
	_chk(Bm.vip_gold2x(0) == 0 and Bm.vip_gold2x(40) == 40, "VIP는 정산 50 미만도 2배")
	GameState.gold = 0
	for i in 8:
		Bm.vip_gold2x(100)
	_chk(GameState.gold == 800 and Bm.vip_gold2x(100) == 100 and Bm.ad_used(Bm.GOLD2X) == 0,
			"VIP 골드 2배는 하루 상한 없이 매 판")
	_chk(Bm.vip_total_cans() == 360 and Bm.vip_worth_krw() == 43200
			and Bm.vip_ratio_text(Bm.VIP) == "8.8" and Bm.vip_ratio_text(Bm.VIP_FIRST) == "17.6",
			"VIP 캔 합계 360 · 캔 값 ₩43,200 · 가성비 8.8배(첫 결제 17.6배)")
	_chk(Bm.vip_levelup2x(120) == 120, "VIP 레벨업 2배 자동")
	_chk(Bm.daily_cans() == 10 and await Bm.claim_daily_can() == 10
			and await Bm.claim_daily_can() == 0 and GameState.cans == 10,
			"VIP 매일 캔은 광고 없이 10, 하루 한 번")
	Bm.debug_day = "2026-12-02"
	_chk(await Bm.claim_daily_can() == 10 and GameState.cans == 20, "다음 날 다시 매일 캔 10")
	Bm.debug_day = "2026-12-01"
	GameState.cans = 0
	_impl.mock_ready = false  # VIP 는 광고를 기다리지 않는다
	_chk(Bm.ad_ready(Bm.FREE_GACHA) and (await Bm.claim_free_gacha()).size() > 0
			and (await Bm.claim_free_gacha()).is_empty(), "VIP 무료 뽑기는 광고 없이, 하루 한 번")
	_chk((await Bm.claim_free_gacha(Bm.FREE_GEAR)).size() == 1, "VIP 장비 무료 뽑기도 광고 없이")
	_impl.mock_ready = true
	GameState.weapon_copies = {}
	GameState.weapon_levels = {}
	GameState.weapon_equipped = ""


func _test_packs() -> void:
	_reset()
	var want := {"cans_10": [20, 10], "cans_55": [105, 55], "cans_120": [220, 120],
			"cans_260": [460, 260], "cans_700": [1200, 700]}
	for sku: String in want:
		for k in 2:
			var before := GameState.cans
			_chk(await Bm.buy(sku) and GameState.cans - before == want[sku][k],
					"%s %d번째 구매 = %d캔" % [sku, k + 1, want[sku][k]])
	_chk(Platform.price_text("cans_10") == "₩1,200", "모의 가격표")


func _test_starter() -> void:
	_reset()
	# 2026-12-25 원더 "스타터팩은 제거" — 판매는 꺼졌다(Bm.STARTER_ON). 지급 · 복원 경로는 그대로라 그 몫만 본다.
	Bm.debug_day = "2026-12-01"
	_chk(not Bm.STARTER_ON and not Bm.on_sale("starter") and not await Bm.buy("starter"), "스타터 팩은 안 판다 (설치 첫날도)")
	var earned := GameState.gold_earned
	Bm.grant_recovered("starter")  # 예전에 결제했지만 못 받은 구매 = 지금도 받는다
	_chk(GameState.starter_bought and GameState.cans == 40 and GameState.gold == 3000, "밀린 스타터 = 캔 40 + 골드 3,000")
	_chk(GameState.gold_earned == earned, "산 골드는 누적 획득에 안 들어간다")
	var ramen := _opt("hold", "ramen")
	_chk(GameState.part_unlocked("hold", ramen), "라면 세트가 열린다")
	var total := 0
	for key: String in GameState.parts_owned:
		total += (GameState.parts_owned[key] as Array).size()
	_chk(total == 12, "라면 세트는 파츠 12개 (%d)" % total)
	_chk(not Bm.on_sale("starter") and not await Bm.buy("starter") and GameState.cans == 40,
			"스타터는 한 번뿐")


func _test_vip_buy() -> void:
	_reset()
	_chk(Platform.price_text("vip") == "₩4,900" and Platform.price_text("vip_first") == "₩2,450",
			"VIP ₩4,900 · 첫 결제 반값 ₩2,450")
	_chk(Bm.vip_sku() == "vip_first" and Bm.on_sale("vip_first") and not Bm.on_sale("vip"),
			"첫 결제는 반값 상품만 판다")
	_chk(await Bm.buy("vip_first") and Bm.vip_active() and GameState.cans == 50,
			"VIP = 바로 캔 50")
	_chk(GameState.vip_until == "2026-12-31" and Bm.vip_days_left() == 30, "산 날부터 30일")
	_chk(not Bm.on_sale("vip") and not Bm.on_sale("vip_first") and not await Bm.buy("vip"),
			"이용 중에는 다시 못 산다")
	_chk(await Bm.claim_daily_can() == 10 and await Bm.claim_daily_can() == 0
			and GameState.cans == 60, "산 날부터 매일 캔이 광고 없이 10")
	Bm.debug_day = "2026-12-31"
	_chk(Bm.vip_active() and Bm.vip_days_left() == 0 and await Bm.claim_daily_can() == 10,
			"마지막 날까지 이용 · 매일 캔 10")
	Bm.debug_day = "2027-01-01"
	_chk(not Bm.vip_active() and not Bm.vip_on() and Bm.daily_cans() == 1
			and Bm.vip_gold2x(100) == 0, "30일이 지나면 혜택이 끝난다")
	_chk(Bm.vip_sku() == "vip" and Bm.on_sale("vip") and not Bm.on_sale("vip_first"),
			"두 번째부터는 제값 상품")
	GameState.cans = 0
	_chk(await Bm.buy("vip") and GameState.cans == 50 and GameState.vip_until == "2027-01-31"
			and GameState.vip_buys == 2, "기간이 끝나면 다시 살 수 있다")
	Bm.debug_day = "2026-12-01"


func _test_exchange() -> void:
	_reset()
	GameState.cans = 60
	var earned := GameState.gold_earned
	_chk(Bm.exchange(0) == 800 and GameState.cans == 50 and GameState.gold == 800, "10캔 → 800")
	_chk(Bm.exchange(1) == 4500 and GameState.cans == 0 and GameState.gold == 5300, "50캔 → 4,500")
	_chk(Bm.exchange(0) == 0 and GameState.gold == 5300, "캔이 모자라면 못 바꾼다")
	_chk(GameState.gold_earned == earned, "바꾼 골드는 누적 획득에 안 들어간다")


## 게임 초기화 — 지갑·광고 횟수는 지우고 결제 기록은 남긴다.
func _test_reset() -> void:
	_reset()
	GameState.vip_until = "2099-01-01"
	GameState.starter_bought = true
	GameState.iap_first = ["cans_10"]
	GameState.cans = 5
	GameState.ad_counts = {"day": "2026-12-01", "gold2x": 3}
	GameState.reset_all()
	_chk(GameState.cans == 0 and GameState.ad_counts.is_empty(), "초기화가 지갑·횟수를 지운다")
	_chk(Bm.vip_active() and GameState.starter_bought and "cans_10" in GameState.iap_first
			and GameState.install_day == "2026-12-01", "결제 기록은 초기화에도 남는다")
	_chk(GameState.part_owned("hold", _opt("hold", "ramen")), "산 라면 세트도 남는다")


## save_dict → JSON 파일 → load_game() 왕복 (임시 파일).
func _test_roundtrip() -> void:
	_reset()
	GameState.vip_until = "2099-01-01"
	GameState.ad_counts = {"day": "2026-12-01", "gold2x": 3, "daily_can": 1}
	GameState.iap_first = ["cans_10", "cans_700"]
	GameState.starter_bought = true
	GameState.install_day = "2026-11-20"
	var text := JSON.stringify(GameState.save_dict())
	_write(text)
	_reset()
	GameState.install_day = ""
	GameState.load_game(TMP_SAVE)
	_chk(Bm.vip_active() and GameState.vip_until == "2099-01-01" and GameState.starter_bought,
			"vip·스타터 왕복")
	_chk(Bm.ad_used("gold2x") == 3 and Bm.ad_left("daily_can") == 0, "광고 횟수 왕복")
	_chk(GameState.iap_first == ["cans_10", "cans_700"], "첫 구매 기록 왕복")
	_chk(GameState.install_day == "2026-11-20", "설치일 왕복")
	# 클라우드에서 산 적 없는 세이브가 내려와도 구매는 남는다.
	var other: Dictionary = JSON.parse_string(text)
	other["vip_until"] = ""
	other["iap_first"] = []
	other["install_day"] = "2026-12-01"
	_write(JSON.stringify(other))
	GameState.load_game(TMP_SAVE)
	_chk(Bm.vip_active() and GameState.iap_first.size() == 2
			and GameState.install_day == "2026-11-20", "내려받은 세이브가 구매를 지우지 않는다")
	# 예전 영구 VIP 세이브 → 오늘부터 30일.
	_reset()
	_write(JSON.stringify({"vip": true}))
	GameState.load_game(TMP_SAVE)
	_chk(GameState.vip_until == "2026-12-31" and GameState.vip_buys == 1, "예전 VIP는 30일로 바뀐다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))


func _write(text: String) -> void:
	var f := FileAccess.open(TMP_SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## main.gd 정산 — VIP 자동 2배가 하루 첫 판 2배와 겹치면 3배, 레벨업도 2배.
## 기기 시계를 바꿔도 하루 보상·VIP 가 되풀이되지 않는다 (2026-12-17 코드리뷰). 시험 실행은 서버 시계를 모른다.
func _test_clock() -> void:
	_reset()
	Bm.debug_day = ""
	GameState.day_mark = ""
	var noon := int(Time.get_unix_time_from_datetime_string("2026-12-20T12:00:00"))
	Bm.debug_now = noon
	var d20 := Bm.today()
	_chk(d20 == Bm.play_today() and GameState.day_mark == d20, "오늘 = 시계 날짜, 본 날로 남는다: %s" % d20)
	Bm.debug_now = noon - 2 * 86400  # 시계를 이틀 되돌림
	_chk(Bm.today() == d20, "서버 시계를 모르면 날짜가 뒤로 가지 않는다: %s" % Bm.today())
	GameState.vip_until = Bm.day_after(d20, -1)
	_chk(not Bm.vip_active(), "시계를 되돌려도 끝난 VIP 가 다시 켜지지 않는다")
	# 저장된 날이 오늘보다 늦으면(시계를 앞당겨 미리 받음) 오늘 이미 한 것으로
	Bm.debug_day = "2026-12-20"
	GameState.attend_day = "2026-12-22"
	_chk(Bm.attend_done() and Bm.attend_check().is_empty(), "앞당겨 출석한 날까지는 다시 출석 못 함")
	GameState.ad_counts = {"day": "2026-12-22", Bm.DAILY_CAN: 1}
	_chk(Bm.ad_used(Bm.DAILY_CAN) == 1, "앞당겨 본 광고 횟수가 오늘도 남는다")
	GameState.ad_counts = {"day": "2026-12-19", Bm.DAILY_CAN: 1}
	_chk(Bm.ad_used(Bm.DAILY_CAN) == 0, "지난 날 광고 횟수는 새로")
	Bm._count(Bm.DAILY_CAN)
	_chk(str(GameState.ad_counts.day) == "2026-12-20" and Bm.ad_used(Bm.DAILY_CAN) == 1, "새 날 횟수 세기")
	GameState.attend_day = ""
	GameState.day_mark = ""
	_reset()
	# 클라우드 충돌로 서버 세이브를 받았을 때 이 기기 결제 다시 넣기 (Cloud._take_newer_save)
	var got := Bm.regrant_orders([{"sku": "cans_10"}, {"sku": "cans_10"}, {"sku": "vip"}, {"sku": "starter"}], [])
	_chk(int(got.cans) == 20 + 10 + 50 + 40 and int(got.gold) == 3000 and GameState.cans == 120
			and GameState.gold == 3000, "다시 넣는 캔·골드(첫 구매 2배는 한 번): %s" % [got])
	_reset()
	got = Bm.regrant_orders([{"sku": "cans_10"}, {"sku": "nope"}], ["cans_10"])
	_chk(int(got.cans) == 10 and GameState.cans == 10, "받은 세이브에 첫 구매가 있으면 2배 없음: %s" % [got])
	_reset()


func _test_run_award() -> void:
	_reset()
	GameState.mode = GameState.MODE_CLASSIC
	var m: Node = load("res://core/scenes/main.tscn").instantiate()
	add_child(m)
	await get_tree().process_frame
	GameState.gold = 0
	GameState.score = 4000
	m.gold_awarded = 0
	GameState.last_daily = ""
	var a: Dictionary = m._award_run_rewards()
	_chk(int(a.base) == 100 and int(a.gold) == 200 and not a.vip2x and GameState.gold == 200,
			"하루 첫 판 2배 (VIP 아님)")
	GameState.vip_until = "2099-01-01"
	GameState.gold = 0
	GameState.last_daily = ""
	m.gold_awarded = 0
	a = m._award_run_rewards()
	_chk(int(a.gold) == 300 and a.vip2x and GameState.gold == 300, "하루 첫 판 + VIP = 3배")
	GameState.gold = 0
	m.gold_awarded = 0
	a = m._award_run_rewards()
	_chk(int(a.gold) == 200 and GameState.gold == 200, "VIP = 2배")
	GameState.xp = Account.xp_need(1) - 1
	GameState.account_level = 1
	GameState.gold = 0
	m.xp_awarded = 0
	var x: Dictionary = m._award_run_xp(false)
	_chk(x.lv2x and GameState.gold == Account.level_reward(2) * 2, "VIP 레벨업 보상 2배")
	GameState.score = 0
	m.queue_free()
	await get_tree().process_frame


## 결과창 — 골드 2배 버튼과 레벨업 2배 버튼.
func _test_popup() -> void:
	_reset()
	GameState.xp = 0
	GameState.account_level = 1
	GameState.add_currency(87)
	var lv: Dictionary = Account.add_xp(Account.xp_need(1) + 5)
	var layer := CanvasLayer.new()
	add_child(layer)
	var pop: Control = DEATH_POPUP.new()
	pop.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(pop)
	var hud: CanvasLayer = USER_HUD.new()
	add_child(hud)
	pop.hud = hud
	var reward := {"gold": 87, "gold_from": 0, "xp": GameState.xp, "xp_from": 0, "base": 87}
	pop.open("S", false, "g", "", "x", reward)
	await get_tree().process_frame
	_chk(pop._gold2x_btn.visible and pop._gold2x_btn.disabled, "정산 중에는 2배 버튼이 잠긴다")
	pop.skip()
	pop.skip()
	_chk(not pop._gold2x_btn.disabled, "정산이 끝나면 2배 버튼이 열린다")
	_chk(pop._lvup.visible and pop._lv2x_btn.visible, "레벨업 팝업에 2배 버튼")
	var g0 := GameState.gold
	await pop._on_levelup2x()
	_chk(GameState.gold == g0 + int(lv.gold) and pop._lvup_gold == int(lv.gold) * 2,
			"레벨업 보상이 한 번 더")
	_chk(pop._lv2x_btn.disabled, "레벨업 2배는 한 번뿐")
	await pop._on_gold2x()
	_chk(GameState.gold == g0 + int(lv.gold) + 87 and pop._gold2x_got, "정산 골드가 한 번 더")
	_chk(pop._gold2x_btn.disabled, "골드 2배는 한 판에 한 번")
	_chk(hud.gold_shown() == GameState.gold, "HUD가 실제 값을 보인다")
	# 정산 50 미만이면 버튼이 없다 · VIP는 자동 적용 표시.
	pop.close()
	pop.open("S", false, "g", "", "x", {"gold": 30, "gold_from": 0, "xp": 0, "xp_from": 0, "base": 30})
	_chk(not pop._gold2x_btn.visible, "정산 50 미만은 버튼이 없다")
	GameState.vip_until = "2099-01-01"
	pop.open("S", false, "g", "", "x", {"gold": 200, "gold_from": 0, "xp": 0, "xp_from": 0,
			"base": 100, "vip2x": true})
	_chk(pop._gold2x_btn.visible and pop._gold2x_btn.disabled, "VIP는 자동 적용 표시만")
	pop.close()
	layer.queue_free()
	hud.queue_free()
	await get_tree().process_frame


## 모바일 타이틀 — [+]는 늘 상점 페이지를 연다. 결제가 없는 빌드도 골드 교환은 가능하다.
func _test_mobile_shop() -> void:
	_reset()
	GameState.attend_day = Bm.today()
	var t: Node = load("res://mobile/ui/title_mobile.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	t._dismiss_splash()
	for _f in 240:  # 타이틀 → 로비 전환(연출)이 끝나야 스플래시가 걷힌다 — 그 전 [+] 는 무시된다
		if not t._splash:
			break
		await get_tree().process_frame
	# 현재 모바일 상점은 겹치는 창이 아니라 독립된 로비 탭이다.
	for kind in ["cans", "gold", "cans"]:
		t._lobby_goto(t.TAB_GACHA, false)
		await get_tree().process_frame
		var target := 2 if kind == "gold" else 1
		t._user_hud.plus_pressed.emit(kind)
		for frame in 90:
			if t._settled_tab == t.TAB_SHOP:
				break
			await get_tree().process_frame
		_chk(t._pager.page == t.TAB_SHOP and t._settled_tab == t.TAB_SHOP
				and t._store.page == target and not t._charge.visible, "모바일 상점 이동 %s, 모의 결제 %s" % [kind, _impl.mock])
		if kind == "gold":
			_impl.mock = false
	_chk(not Bm.iap_on(), "결제 미지원 환경에서 유료 결제 비활성")
	GameState.cans = 10
	GameState.gold = 0
	_chk(Bm.exchange(0) == 800 and GameState.gold == 800, "결제가 없는 모바일도 골드 교환은 된다")
	t._lobby_goto(t.TAB_GACHA, false)
	await get_tree().process_frame
	_chk(t._pager.page == t.TAB_GACHA and not t._covering_page(), "상점에서 뽑기로 복귀")
	t.queue_free()
	await get_tree().process_frame
	_reset()
	Platform.impl = PlatformBase.new()
	GameState.cans = 10
	_chk(Bm.exchange(0) == 0 and GameState.cans == 10, "PC는 골드 교환이 없다")
	Platform.impl = _impl


## 타이틀 — [+]가 충전 팝업을 열고, 결제가 없는 플랫폼에서는 상점을 연다.
func _test_title() -> void:
	_reset()
	var t: Node = load("res://core/scenes/title.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	t._user_hud.plus_pressed.emit("cans")
	_chk(t._charge.visible and t._charge._tab == 0, "캔 [+] = 충전 팝업 캔 탭")
	t._charge.close()
	t._user_hud.plus_pressed.emit("gold")
	_chk(t._charge.visible and t._charge._tab == 1, "골드 [+] = 골드 교환 탭")
	t._charge.close()
	t._open_gacha()
	_chk(t._free_btn.visible, "모바일 상점에 무료 뽑기")
	_chk(t._gacha_cols.all(func(c: Dictionary) -> bool: return int(c.mode) != GameState.GACHA_PICK)
			or not t.has_method("_lobby_goto"), "로비 뽑기 탭에 선택 뽑기가 없다")
	for m in 3:
		t._odds.open(m)
		_chk(t._odds.visible, "확률 팝업 %d" % m)
		t._odds.close()
	t._close_gacha()
	_impl.mock = false
	t._user_hud.plus_pressed.emit("cans")
	_chk(not t._charge.visible and t._gacha.visible, "결제가 없으면 [+]는 상점")
	t._refresh_gacha()
	_chk(not t._free_btn.visible, "광고가 없으면 무료 뽑기 버튼이 숨는다 (광고 보고 받는다)")
	t.queue_free()
	await _test_mobile_shop()
	# VIP — 타이틀에 들어오는 것만으로는 캔이 생기지 않는다 (상점 매일 캔으로 받는다).
	_reset()
	GameState.vip_until = "2099-01-01"
	var t2: Node = load("res://core/scenes/title.tscn").instantiate()
	add_child(t2)
	_chk(GameState.cans == 0, "VIP도 타이틀 진입 자동 캔은 없다")
	t2.queue_free()
	await get_tree().process_frame


func _opt(key: String, id: String) -> int:
	var opts: Array = CustomCat.get_part(key).get("opts", [])
	for i in opts.size():
		if str(opts[i].id) == id:
			return i
	return -1


func _chk(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		print("  FAIL: ", msg)
