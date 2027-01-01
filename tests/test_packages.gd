extends Node
## 상점 주간 패키지 회귀 테스트 — docs/systems/package.md
## 실행: godot --headless --path . res://tests/test_packages.tscn -- --mobile → ALL TESTS PASSED

const Plan := preload("res://core/scripts/service_plan.gd")
const Packages := preload("res://core/scripts/packages.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	GameState.reset_all()
	GameState.mobile_override = 1
	seed(3101)
	GameState.pkg_buys = {}
	_test_rotation()
	_test_pools()
	_test_buy(Packages.KIND_CAT)
	_test_buy(Packages.KIND_GEAR)
	_test_bm()
	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("FAILED: %d" % failures)
	get_tree().quit(failures)


func _test_rotation() -> void:
	var w := Packages.ANCHOR_WEEK
	# 기준 주 = 2026-12-07(월) 0시 KST 가 든 주 (Ranks.week_id 와 같은 셈)
	var mon := Time.get_unix_time_from_datetime_string("2026-12-07T00:00:00") - 9 * 3600
	_check((mon - Ranks.WEEK_ANCHOR) / Ranks.WEEK_LEN == w, "rotation: anchor = 2026-12-07 week")
	_check(Packages.cat_at(w) == Packages.CATS[0] and Packages.cat_at(w + 1) == Packages.CATS[1]
			and Packages.cat_at(w + Packages.CATS.size()) == Packages.CATS[0], "rotation: cats weekly")
	_check(Packages.gear_at(w + 1) == Packages.GEARS[1] and Packages.gear_at(w + 3) == Packages.GEARS[0],
			"rotation: gears weekly")
	_check(GameState.package_item(Packages.KIND_CAT) != GameState.package_item(Packages.KIND_CAT, 1),
			"rotation: next week differs")
	# 전환 직후부터 패키지 → 다음 기간 보상 → 그 다음 기간 뽑기.
	for i in Plan.NEW_CATS.size():
		var week := Plan.shift(Plan.START_WEEK, i + 1)
		var id := Plan.NEW_CATS[i]
		_check(Plan.package_cat(week) == id and Plan.package_cat(week+1) == id, id + ": 2주 패키지")
		_check(GameState.battle_cat_at(week+2) == id, id + ": 다음 기간 보상")
		_check(not id in GameState.gacha_week_cats_at(week) and not id in GameState.gacha_week_cats_at(week+2)
				and id in GameState.gacha_week_cats_at(week+4), id + ": 뽑기 편입 시점")


func _test_pools() -> void:
	var week := Ranks.week_id()
	var current := GameState.package_item(Packages.KIND_CAT)
	_check(current == Plan.package_cat(week) and GameState.is_package_cat(current), "현재 판매 냥이")
	for id in [current, GameState.battle_cat()]:
		_check(not id in GameState.gacha_pool(GameState.GACHA_RANDOM) and not id in GameState.gacha_pool(GameState.GACHA_PICK)
				and not GameState.can_pick_gacha(id), "%s: 판매·보상 전용 제외" % id)
	for id in Packages.CATS:
		var status := Plan.status(id, week)
		_check(GameState.has_cat(id) and not GameState.is_later_cat(id), id + ": 출시됨")
		_check(GameState.is_package_cat(id) == (status == Plan.STATUS_PACKAGE)
				and GameState.can_pick_gacha(id) == (status == Plan.STATUS_GACHA), id + ": 전환 후 획득 경로")
		_check(not id in GameState.pickup_rotation(), id + ": 기존 픽업 차례 유지")
	for r: Dictionary in Achv.CHAINS:
		for rw: Dictionary in r.rewards:
			_check(not str(rw.get("cat", "")) in Packages.CATS, "achv %s: no package cat reward" % r.id)
	# 장비 뽑기에는 모든 장비가 나온다 (2026-12-10 원더, Packages.GEAR_ONLY = false)
	_check(GameState.gacha_gears().size() == Weapons.IDS.size(), "gear gacha: every gear listed")
	for id in Packages.GEARS:
		_check(id in GameState.weapon_pool() and not GameState.is_package_gear(id), "%s: in gear gacha" % id)
	GameState.cans = 10000000  # 2026-12-13: 장비 뽑기는 캔
	GameState.weapon_copies = {}
	var got := {}
	for i in 30:
		for g in GameState.draw_weapons(10):
			got[str(g.id)] = true
	for id in Weapons.IDS:
		_check(got.has(id), "gear gacha gives %s" % id)
	GameState.weapon_copies = {}
	_check(GameState.pickup_rotation() == Plan.GACHA_BASE, "기존 픽업 순서 유지")


func _test_buy(kind: String) -> void:
	var id := GameState.package_item(kind)
	var top: int = GameState.package_grade(kind, id)[1]
	_check(int(GameState.package_grade(kind, id)[0]) == 0, "%s: starts locked" % kind)
	var grades: Array = []
	for i in Packages.BUY_MAX:
		# 0장에서 사면 11·40·100장 → 2·3·4단계
		_check(GameState.package_next_cards(kind) == Packages.CARDS[i], "%s: buy %d gives %d cards" % [kind, i + 1, Packages.CARDS[i]])
		_check(GameState.package_next_grade(kind) == i + 2, "%s: buy %d → grade %d" % [kind, i + 1, i + 2])
		var got := GameState.grant_package(kind)
		grades.append(int(GameState.package_grade(kind, id)[0]))
		_check(int(got.get("cards", 0)) == Packages.CARDS[i] and int(got.get("grade", 0)) == i + 2
				and bool(got.get("fresh", false)) == (i == 0), "%s: grant %d" % [kind, i + 1])
		_check(int(GameState.package_cards(kind, id)[0]) == Packages.cards_total(i + 1), "%s: cards after %d" % [kind, i + 1])
	_check(grades == [2, 3, top] and top == 4, "%s: 3 buys = max grade (%s)" % [kind, grades])
	_check(GameState.package_next_grade(kind) == -1 and GameState.grant_package(kind).is_empty()
			and GameState.package_buys(id) == Packages.BUY_MAX, "%s: no 4th buy" % kind)
	if kind == Packages.KIND_GEAR:
		_check(GameState.equipped_weapon() == id, "gear: first package gear equipped when bare-handed")
	# 게임 초기화로도 산 단계는 남는다
	GameState.reset_all()
	GameState.mobile_override = 1
	seed(3101)
	_check(int(GameState.package_grade(kind, id)[0]) == top and GameState.package_buys(id) == Packages.BUY_MAX,
			"%s: kept after reset" % kind)
	# 세이브로 옮겨도(클라우드) 산 횟수·단계가 남는다
	var d := GameState.save_dict()
	_check(int((d.pkg_buys as Dictionary).get(id, 0)) == Packages.BUY_MAX, "%s: saved" % kind)


func _test_bm() -> void:
	GameState.pkg_buys = {}
	GameState.reset_all()
	GameState.mobile_override = 1
	seed(3101)
	var gear := GameState.package_item(Packages.KIND_GEAR)
	# 뽑기로 먼저 모은 장비: 회차 목표까지 모자란 장수만 준다 (넘치는 카드 없음)
	var lv3 := 0
	for i in 3:
		lv3 += Weapons.LV_COPIES[i]
	GameState.weapon_copies = {gear: lv3}  # 51장 = 3단계 시작
	# 장비 = 고정 장수 + 넘친 카드는 캔 (2026-12-15 원더): 51장이면 11 → 40 → 100장, 마지막에 51장이 넘쳐 캔 51개
	_check(GameState.package_tier(Packages.KIND_GEAR) == 1 and GameState.package_next_cards(Packages.KIND_GEAR) == 11
			and GameState.package_next_refund(Packages.KIND_GEAR) == 0 and GameState.package_next_grade(Packages.KIND_GEAR) == 3,
			"pre-owned 51 cards: buy 1 = 11 cards, no refund, grade 3")
	var st: Array = GameState.package_steps(Packages.KIND_GEAR)
	_check(st.size() == 3 and st[0].state == "now" and int(st[0].cards) == 11 and int(st[1].cards) == 40
			and int(st[1].refund) == 0 and int(st[2].cards) == 100 and int(st[2].refund) == 51 and int(st[2].grade) == 4,
			"steps: 51 owned -> 11, 40, 100 (51 back as cans)")
	_check(Bm.on_sale(Packages.sku_of(Packages.KIND_GEAR, 1)) == Bm.iap_on()
			and not Bm.on_sale(Packages.sku_of(Packages.KIND_GEAR, 2)), "bm: only the current tier sku is on sale")
	GameState.weapon_copies = {gear: 30}  # 원더 예시: 30장 → 3번 다 사면 181장, 30장은 캔 30개
	var cans0 := GameState.cans
	var added := 0
	for i in 3:
		var g: Dictionary = GameState.grant_package(Packages.KIND_GEAR)
		added += int(g.cards)
	_check(int(GameState.weapon_copies[gear]) == Weapons.copies_max() and added == 121 and GameState.cans == cans0 + 30
			and GameState.package_next_cards(Packages.KIND_GEAR) == -1, "30 owned + 3 buys = max, 30 cards back as 30 cans")
	GameState.pkg_buys = {}
	GameState.weapon_copies = {gear: 145}
	st = GameState.package_steps(Packages.KIND_GEAR)
	_check(int(st[0].cards) == 11 and int(st[0].refund) == 5 and int(st[1].refund) == 40 and int(st[2].refund) == 100,
			"steps: near max -> 6 cards + 5 back, then all back as cans")
	_check(GameState.package_next_grade(Packages.KIND_GEAR) == 4, "near max: grade 4")
	GameState.weapon_copies = {gear: lv3}
	GameState.pkg_buys = {}
	# 냥이는 목표 단계 그대로: 20장이면 1차 이미 달성, 2차 31장
	var pc0 := GameState.package_item(Packages.KIND_CAT)
	GameState.copies[pc0] = 20
	st = GameState.package_steps(Packages.KIND_CAT)
	_check(st[0].state == "have" and st[1].state == "now" and int(st[1].cards) == 31 and int(st[1].refund) == 0,
			"cat steps: 20 owned -> have, now 31")
	GameState.copies.erase(pc0)
	_check(Bm.PRODUCTS.has(Packages.sku_of(Packages.KIND_CAT, 3)) and Bm.PRODUCTS.has(Packages.sku_of(Packages.KIND_GEAR, 3)),
			"bm: products listed")
	# 계단식 값 (2026-12-15): 회차마다 오르고, 같은 회차는 장비가 냥이보다 비싸다
	for n in range(1, 4):
		var kc := int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_CAT, n)].krw)
		var kg := int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_GEAR, n)].krw)
		_check(kg > kc, "price: gear > cat at step %d" % n)
		if n > 1:
			_check(kc > int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_CAT, n - 1)].krw), "price: cat step %d rises" % n)
	_check(Packages.step_of("pkg_gear_2") == 2 and Packages.kind_of("pkg_cat_3") == Packages.KIND_CAT, "sku: step/kind")
	GameState.weapon_copies = {gear: 145}
	var gold := GameState.gold
	var cans_g := GameState.cans
	Bm._grant(Packages.sku_of(Packages.KIND_GEAR, 1))
	_check(GameState.weapon_level_ready(gear) == 4 and int(GameState.weapon_copies[gear]) == Weapons.copies_max()
			and GameState.gold == gold + int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_GEAR, 1)].gold)
			and GameState.cans == cans_g + 5 + int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_GEAR, 1)].cans)
			and int(Bm.last_package.get("refund", 0)) == 5,
			"bm grant: gear 145 + 11 -> max, 5 cards back as cans + pack cans + gold bonus")
	var cans := GameState.cans
	var gold_c := GameState.gold
	Bm._grant(Packages.sku_of(Packages.KIND_CAT, 1))
	_check(GameState.gold == gold_c + 600, "bm grant: cat pack 1 gives 600 gold (2026-12-15)")
	var pkg_gold := 0
	for step_i in 3:
		pkg_gold += int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_CAT, step_i + 1)].get("gold", 0))
	var max_cost := 0
	for c: int in GameState.UPGRADE_GOLD:
		max_cost += c
	_check(pkg_gold >= max_cost, "cat packs 1~3 gold covers max-upgrade gold")
	# 냥이 단계는 캐릭터 화면에서 직접 올린다(2026-12-11) — 카드는 2단계 몫, 지금 단계는 합류한 1단계
	var pc := GameState.package_item(Packages.KIND_CAT)
	_check(GameState.cat_grade_ready(pc) == 2 and GameState.cat_grade(pc) == 1 and GameState.cat_cards_ready(pc)
			and GameState.cans == cans + int(Bm.PRODUCTS[Packages.sku_of(Packages.KIND_CAT, 1)].cans), "bm grant: cat cards for grade 2 (manual upgrade) + cans")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
