extends Node
## 냥이 능력치 통일 · 대전 보상 냥이 회귀 테스트 (2026-12-05) — docs/systems/battle.md 10절, GDD 4.4.
##  · 모바일 규칙이면 모든 냥이 능력치가 같고, PC 는 냥이별 값 그대로
##  · 모바일: 현재 보상 전용 냥이는 제외하고 이전 보상 냥이는 기간별 편입
##  · 이번 주(대전 냥이를 나눈 주) 픽업 냥이는 예전 순서 그대로
##  · PC: 풀·픽업 순서 모두 예전 그대로 (대전이 없어 빼면 못 얻는다)
##  · 주간 대전 냥이 로테이션 · 판 순위 카드 · 주 30장 상한 · 중간에 나간 판 0장 · 주 끝 등급 카드 · 만렙
## 세이브·battle.cfg 는 건드리지 않는다 (save_enabled = false, trophy_store.dry).
## 실행: godot --headless --path . res://tests/test_battle_cats.tscn → ALL TESTS PASSED

const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const Plan := preload("res://core/scripts/service_plan.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	Store.dry = true
	var keep_copies: Dictionary = GameState.copies.duplicate(true)
	_test_stats()
	_test_pool()
	_test_pickup()
	_test_rotation()
	_test_rewards()
	_test_match_gold()
	GameState.copies = keep_copies
	GameState.mobile_override = -1
	print("ALL TESTS PASSED" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit()


func _test_stats() -> void:
	GameState.mobile_override = 1
	var base := GameState.BASE_STATS
	var same := true
	for cat in GameState.design_cats():
		if GameState.cat_stats(str(cat.id)) != base:
			same = false
	_check(same, "stats: 모바일은 모든 냥이가 같은 능력치")
	GameState.mobile_override = 0
	var differ := false
	for cat in GameState.design_cats():
		if cat.has("stats") and GameState.cat_stats(str(cat.id)) != base:
			differ = true
	_check(differ, "stats: PC 는 냥이별 능력치 그대로")


func _test_pool() -> void:
	GameState.copies = {}
	GameState.mobile_override = 1
	var pool := GameState.gacha_pool(GameState.GACHA_RANDOM)
	var reward := GameState.battle_cat()
	_check(not reward in pool and not GameState.can_pick_gacha(reward)
			and GameState.gacha_odds(reward, GameState.GACHA_RANDOM) == 0.0, "현재 대전 보상 제외")
	for id: String in GameState.BATTLE_CATS:
		var eligible := Plan.status(id, Ranks.week_id()) == Plan.STATUS_GACHA
		_check(GameState.can_pick_gacha(id) == eligible, id + ": 이전 보상의 뽑기 편입")
		_check((id in pool) == (id in Plan.gacha_cats(Ranks.week_id())), id + ": 기간별 일반 풀")
	var rot := GameState.pickup_rotation()
	_check(pool == GameState.gacha_week_cats() and pool.size() == mini(GameState.GACHA_WEEK_SIZE, rot.size()),
			"pool: 모바일 풀 = 이번 주 냥이 %d마리" % pool.size())
	# 2026-12-14 원더: 2주 단위(service_plan.gd)부터는 뽑기 그룹 안에서 돈다 — 몇 기간 돌면 첫 그룹이 전부 나온다.
	var seen := {}
	var pw := Plan.START_WEEK
	var group := Plan.gacha_group(pw)
	for k in group.size():
		for id in GameState.gacha_week_cats_at(pw):
			seen[id] = true
		pw = Plan.shift(pw, 1)
	var missing := group.filter(func(id: String) -> bool: return not seen.has(id))
	_check(missing.is_empty(), "pool: 기간이 돌면 첫 뽑기 그룹 전부(%d)가 나온다 %s" % [group.size(), missing])
	var next := GameState.gacha_week_cats(1)
	var kept := pool.filter(func(id: String) -> bool: return id in next).size()
	_check(rot.size() <= GameState.GACHA_WEEK_SIZE or kept == GameState.GACHA_WEEK_SIZE - GameState.GACHA_WEEK_STEP,
			"pool: 다음 주에는 %d마리가 바뀐다" % GameState.GACHA_WEEK_STEP)
	var sum := 0.0
	for id: String in pool:
		sum += GameState.gacha_odds(id, GameState.GACHA_RANDOM)
	_check(absf(sum - 1.0) < 0.0001, "odds: 모바일 일반 뽑기 확률 합 100%")
	GameState.mobile_override = 0
	var pc := GameState.gacha_pool(GameState.GACHA_RANDOM)
	_check(pc.size() == _gacha_design().size(), "pool: PC 풀은 출시 냥이 전부")
	for id: String in GameState.BATTLE_CATS:
		_check(id in pc, "pool: PC 풀에 %s 그대로" % id)


## 예전(대전 냥이를 나누기 전) 픽업 순서 — game_state.gd 의 옛 pickup_rotation() 그대로.
func _old_rotation() -> Array[String]:
	var ids: Array[String] = []
	for cat in GameState.design_cats():
		if str(cat.id) in Plan.GACHA_BASE or str(cat.id) in GameState.BATTLE_CATS:
			ids.append(str(cat.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.PICKUP_SEED
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	return ids


func _test_pickup() -> void:
	var old := _old_rotation()
	var split := GameState.BATTLE_SPLIT_WEEK
	for rules in [1, 0]:
		GameState.mobile_override = rules
		var tag := "모바일" if rules == 1 else "PC"
		for w in [split - 3, split - 2, split - 1]:
			_check(GameState.pickup_cat_at(w) == old[posmod(w, old.size())],
					"pickup: %s %d 주(나누기 전)는 예전 픽업 그대로 (%s)" % [tag, w, GameState.pickup_cat_at(w)])
	GameState.mobile_override = 1
	var seen := {}
	for w in range(split, split + 60):
		var id := GameState.pickup_cat_at(w)
		seen[id] = true
		if id in GameState.BATTLE_CATS:
			_check(false, "pickup: 모바일 %d 주 픽업이 대전 냥이 %s" % [w, id])
	_check(seen.size() == Plan.GACHA_BASE.size() and seen.has_all(Plan.GACHA_BASE),
			"pickup: 모바일 새 순서는 뽑기 냥이 %d종을 다 돈다" % seen.size())
	print("  info: 이번 주(%d) 픽업 %s → 다음 주 %s" % [split - 1,
			GameState.pickup_cat_at(split - 1), GameState.pickup_cat_at(split)])
	_check(GameState.pickup_cat_at(split) != GameState.pickup_cat_at(split - 1),
			"pickup: 나눈 다음 주 픽업은 이번 주와 다르다")
	for w in range(split, split + 40):
		if GameState.pickup_cat_at(w) == GameState.pickup_cat_at(w + 1):
			_check(false, "pickup: %d 주와 다음 주 픽업이 같다" % w)
	GameState.mobile_override = 0
	var pc_ok := true
	for w in range(split, split + 40):
		if GameState.pickup_cat_at(w) != old[posmod(w, old.size())]:
			pc_ok = false
	_check(pc_ok, "pickup: PC 는 나눈 뒤에도 예전 순서 그대로")
	# 선택 뽑기 풀: 이번 주 픽업 + 일반 풀
	GameState.mobile_override = 1
	GameState.copies = {}
	var pp := GameState.gacha_pool(GameState.GACHA_PICK)
	_check(not pp.is_empty() and pp[0] == GameState.pickup_cat(), "pickup: 선택 뽑기 풀 맨 앞 = 이번 주 픽업")
	var expected := GameState.gacha_pool(GameState.GACHA_RANDOM)
	expected.erase(GameState.pickup_cat())
	expected.push_front(GameState.pickup_cat())
	_check(pp == expected, "픽업 1종과 현재 일반 풀, 중복 없음")


func _test_rotation() -> void:
	GameState.mobile_override = 1
	var a := GameState.BATTLE_ANCHOR_WEEK
	for w in range(a, Plan.START_WEEK):  # 2주 단위 전: 예전 1주 차례
		var i := w - a
		_check(GameState.battle_cat_at(w) == GameState.BATTLE_CATS[i % 4],
				"rotation: %d 주 대전 냥이 %s" % [w, GameState.BATTLE_CATS[i % 4]])
	# 2주 단위(2971~, 12/14): 첫 기간 = 그 주 구성(드라큘), 다음 기간 음메, 그 뒤 지난 기간 신규 냥이
	var want := {2971: "vampire", 2972: "vampire", 2973: "cow", 2974: "cow", 2975: "baker", 2977: "strawberry"}
	for w: int in want:
		_check(GameState.battle_cat_at(w) == want[w], "rotation: %d 주 멀티 보상 냥이 %s (%s)" % [w, want[w], GameState.battle_cat_at(w)])
	_check(GameState.battle_cat(1) == GameState.battle_cat_at(Plan.shift(Ranks.week_id(), 1)), "rotation: 다음 기간")
	var now_cat := GameState.battle_cat()
	_check(now_cat in GameState.BATTLE_CATS or now_cat == Plan.reward_cat(Ranks.week_id()), "rotation: 이번 주 대전 냥이 " + now_cat)


func _test_rewards() -> void:
	GameState.mobile_override = 1
	GameState.copies = {}
	var w := 3000  # 아무 주
	var cat := GameState.battle_cat_at(w)
	Store.week_set({"id": w, "games": 0, "cards": 0, "settled": -1, "pending": {}})
	_check(Reward.place_cards(1) == 2 and Reward.place_cards(2) == 1 and Reward.place_cards(3) == 0
			and Reward.place_cards(4) == 0, "reward: 1등 2 · 2등 1 · 3·4등 0")
	var r := Reward.award_match(1, false, w)
	_check(int(r.n) == 2 and GameState.cat_copies(cat) == 2, "reward: 1등 = 그 주 대전 냥이 2장")
	_check(bool(r.grade_up) and int(r.grade) == 1, "reward: 첫 카드로 합류 (grade_up)")
	r = Reward.award_match(2, false, w)
	_check(int(r.n) == 1 and int(r.week_cards) == 3, "reward: 2등 1장, 이번 주 3장")
	r = Reward.award_match(3, false, w)
	_check(int(r.n) == 0, "reward: 3등 0장")
	r = Reward.award_match(1, true, w)
	_check(int(r.n) == 0 and Reward.week_games(w) == 3, "reward: 중간에 나간 판 0장 · 판 수에 안 셈")
	for i in 20:
		Reward.award_match(1, false, w)
	_check(Reward.week_cards(w) == Reward.WEEK_CAP, "reward: 한 주 판 카드 30장에서 멈춤 (%d)" % Reward.week_cards(w))
	r = Reward.award_match(1, false, w)
	_check(int(r.n) == 0 and bool(r.capped), "reward: 상한 뒤 1등도 0장 (capped)")
	_check(GameState.cat_copies(cat) == Reward.WEEK_CAP, "reward: 냥이 마릿수 = 받은 카드 수")
	# 주 끝 등급 보상: 이 주 판 수 24 (≥10) → 다음 주 첫 roll 에 지난주 냥이로
	var games := Reward.week_games(w)
	_check(games >= Reward.TIER_MIN_GAMES, "settle: 이 주 판 수 %d" % games)
	Store.debug_set(1650)  # 고수 등급
	var before := GameState.cat_copies(cat)
	var p := Reward.roll_week(w + 1)
	_check(not p.is_empty() and str(p.cat) == cat and int(p.n) == 20 and int(p.tier) == 2,
			"settle: 골드 등급 = 지난주 냥이 20장")
	_check(GameState.cat_copies(cat) == before + 20, "settle: 마릿수에 더해짐")
	_check(Reward.roll_week(w + 1).is_empty(), "settle: 같은 주는 한 번만")
	var shown := Reward.take_pending()
	_check(int(shown.get("n", 0)) == 20 and Reward.take_pending().is_empty(), "settle: 보일 몫은 한 번만 꺼낸다")
	_check(Reward.week_cards(w + 1) == 0 and Reward.week_games(w + 1) == 0, "settle: 새 주는 0부터")
	# 10판 미만이면 없음
	for i in 9:
		Reward.award_match(3, false, w + 1)
	_check(Reward.roll_week(w + 2).is_empty(), "settle: 9판이면 주 끝 보상 없음")
	# 등급별 장수
	var expect := [6, 12, 20, 30, 40]
	for t in Rules.TIERS.size():
		GameState.copies = {}
		var wk := 4000 + t * 2
		Store.week_set({"id": wk, "games": 12, "cards": 0})
		Store.debug_set(int(Rules.TIERS[t][1]))
		var q := Reward.roll_week(wk + 1)
		_check(int(q.get("n", -1)) == expect[t], "settle: %s %d장" % [str(Rules.TIERS[t][0]), expect[t]])
	# 만렙이면 지급 없음
	GameState.copies = {}
	var w2 := 5000
	var c2 := GameState.battle_cat_at(w2)
	GameState.copies[c2] = GameState.copies_for(c2, GameState.GRADE_MAX)
	Store.week_set({"id": w2, "games": 0, "cards": 0})
	r = Reward.award_match(1, false, w2)
	_check(int(r.n) == 0 and bool(r.maxed) and Reward.week_cards(w2) == 0, "reward: 만렙 냥이는 0장 (maxed)")
	# 거의 만렙이면 남은 만큼만
	GameState.copies[c2] = GameState.copies_for(c2, GameState.GRADE_MAX) - 1
	r = Reward.award_match(1, false, w2)
	_check(int(r.n) == 1 and bool(r.maxed), "reward: 만렙까지 1마리 남으면 1장만")
	# 주간 최종 랭킹 (50위까지, 서버 정산 — 값은 schema.sql battle_rank_prize 와 같아야 한다)
	# 2026-12-15 원더: 순위 보상은 통조림만 (카드 0)
	var prizes := {1: [0, 20], 2: [0, 15], 3: [0, 15], 4: [0, 10], 10: [0, 10], 11: [0, 6],
			30: [0, 6], 31: [0, 3], 50: [0, 3], 51: [0, 0], 0: [0, 0]}
	for rk: int in prizes:
		_check(Reward.rank_prize(rk) == prizes[rk], "rank: %d위 = 카드 %d · 캔 %d" % [rk, prizes[rk][0], prizes[rk][1]])
	GameState.copies = {}
	var cans0 := GameState.cans
	var w3 := 6000
	var c3 := GameState.battle_cat_at(w3)
	var got: Array = Reward.apply_rank_rewards([{"week": w3, "rank": 1, "cards": 50, "cans": 20}, "junk"])
	_check(got.size() == 1 and int(got[0].n) == 50 and str(got[0].cat) == c3 and int(got[0].rank) == 1,
			"rank: 받은 주의 대전 냥이 카드 50장")
	_check(GameState.cat_copies(c3) == 50 and GameState.cans == cans0 + 20, "rank: 마릿수 +50 · 캔 +20")
	_check(bool(got[0].grade_up), "rank: 단계가 오르면 grade_up (해금 팝업)")
	GameState.cans = cans0
	Store.debug_set(Rules.TROPHY_START)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS: %s" % label)
	else:
		failures += 1
		print("  FAIL: %s" % label)


## 출시 디자인 냥이 중 패키지 전용 냥이를 뺀 것 — 뽑기·픽업이 쓰는 냥이 (패키지 냥이는 예전에도 미출시라 빠져 있었다).
func _gacha_design() -> Array:
	var out: Array = []
	for cat in GameState.design_cats():
		if not GameState.is_package_cat(str(cat.id)):
			out.append(cat)
	return out


## 판 골드 (2026-12-16 원더 "반으로 줄이고 최고 층수만큼 +골드") — 순위 몫 [30, 20, 13, 8] + 층 × 1 (상한 100).
func _test_match_gold() -> void:
	_check(Reward.PLACE_GOLD == [30, 20, 13, 8], "gold: 순위 골드는 예전 [60, 40, 25, 15] 의 절반")
	_check(Reward.floor_gold(0) == 0 and Reward.floor_gold(37) == 37 and Reward.floor_gold(-5) == 0,
			"gold: 층 골드 = 층수")
	_check(Reward.floor_gold(9999) == 100 and Reward.floor_gold(150) == 100, "gold: 층 골드 상한 100")
	var keep_gold: int = GameState.gold
	var keep_xp: int = GameState.xp
	var keep_lv: int = GameState.account_level
	var vip: bool = Bm.vip_on()
	var p1 := Reward.pay_match(1, false, 40)
	_check(int(p1.place_gold) == 30 and int(p1.floor_gold) == 40 and int(p1.base) == 70
			and int(p1.gold) == (140 if vip else 70), "gold: 1위 40층 = 30 + 40")
	var p4 := Reward.pay_match(4, false, 12)
	_check(int(p4.base) == 20, "gold: 4위 12층 = 8 + 12")
	var pf := Reward.pay_match(2, true, 50)
	_check(int(pf.gold) == 0, "gold: 판 도중 나가면 0")
	GameState.gold = keep_gold
	GameState.xp = keep_xp
	GameState.account_level = keep_lv
