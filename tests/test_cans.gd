extends Node
## 통조림 캔(두 번째 재화)의 헤드리스 스모크 테스트.
## Run: godot --headless --path . res://tests/test_cans.tscn
##
## 확인하는 규칙:
##  · 캔은 주간 랭킹 보상으로만 들어온다 (1위 10캔 ~ 100위 1캔, 그 밖 0).
##  · 유니크 냥이의 키캡은 일반(골드) 뽑기에는 없다 — 캔 뽑기(보류)나 자기 주 픽업으로만.
##  · 선택 뽑기는 이번 주 픽업 냥이가 PICKUP_RATE 확률로 나온다.
##  · 유니크 파츠는 캔으로만 산다 (골드 지갑은 건드리지 않는다).
## 세이브는 읽기만 한다 (save_enabled = false).

const CustomCat := preload("res://core/scripts/custom_cat.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	seed(3102)
	GameState.mobile_override = 1
	# --- 지갑 -----------------------------------------------------------------
	GameState.cans = 0
	GameState.cans_earned = 0
	GameState.add_cans(7)
	_check(GameState.cans == 7 and GameState.cans_earned == 7, "캔이 적립된다")
	_check(not GameState.spend_cans(8) and GameState.cans == 7,
			"모자라면 캔을 쓰지 못한다 (지갑은 그대로)")
	_check(GameState.spend_cans(3) and GameState.cans == 4, "캔을 쓴다")
	_check(GameState.cans_earned == 7, "쓴 것은 누적 획득에서 빠지지 않는다")

	# --- 주간 랭킹 보상 (캔의 유일한 출처) --------------------------------------
	_check(Ranks.weekly_cans(1) == 10, "1위는 10캔")
	_check(Ranks.weekly_cans(100) == 1, "100위는 1캔")
	_check(Ranks.weekly_cans(101) == 0, "100위 밖은 없다")
	var prev := 99
	for rank in range(1, 101):
		var v := Ranks.weekly_cans(rank)
		if v > prev:
			failures += 1
			print("  FAIL: 캔 보상이 순위와 함께 줄지 않는다 (%d위)" % rank)
			break
		prev = v
	if prev <= 99:
		_check(true, "캔 보상은 순위가 내려갈수록 줄기만 한다")
	_check(Ranks.weekly_gold(1) == Ranks.WEEKLY_REWARDS[0], "골드는 3위까지 그대로")
	_check(Ranks.weekly_gold(4) == 0, "골드는 4위부터 없다")

	# --- 유니크 냥이는 없앴다 (2026-12-03) — 마법사·회색도 보통 냥이 -----------------
	var gold_pool := GameState.gacha_pool(GameState.GACHA_RANDOM)
	for uid0: String in ["wizard", "gray"]:
		_check(str(GameState.get_cat(uid0).unlock.type) == "gacha"
				and not GameState.get_cat(uid0).has("unique"), "%s는 보통 뽑기 냥이다" % uid0)
		_check((uid0 in gold_pool) == (uid0 in GameState.gacha_week_cats() and GameState.copies_left(uid0) > 0),
				"%s의 기간별 골드 풀 일치" % uid0)
	GameState.gacha_can_pick = "wizard"
	_check(GameState.gacha_pool(GameState.GACHA_CAN).is_empty(),
			"캔 뽑기에는 나올 냥이가 없다")
	GameState.gacha_can_pick = ""
	# --- 선택 뽑기 = 이번 주 픽업 냥이 (2026-12-03) -------------------------------
	var rot := GameState.pickup_rotation()
	_check(rot == preload("res://core/scripts/service_plan.gd").GACHA_BASE, "픽업 순서에 나온 냥이가 다 있다")
	_check(rot == GameState.pickup_rotation(), "픽업 순서는 늘 같다 (모두에게 같은 주 같은 냥이)")
	var now_id := GameState.pickup_cat()
	_check(now_id != "" and now_id != GameState.pickup_cat(1), "다음 주 냥이는 이번 주와 다르다")
	_check(GameState.pickup_cat(rot.size()) == now_id, "한 바퀴 돌면 다시 같은 냥이")
	var caps_pick: Dictionary = GameState.copies.duplicate(true)
	GameState.copies = {}
	var ppool := GameState.gacha_pool(GameState.GACHA_PICK)
	_check(not ppool.is_empty() and ppool[0] == now_id, "선택 뽑기 풀 맨 앞은 픽업 냥이")
	var sum := 0.0
	for id: String in ppool:
		sum += GameState.gacha_odds(id, GameState.GACHA_PICK)
	_check(absf(sum - 1.0) < 0.0001, "선택 뽑기 확률의 합은 100%")
	_check(is_equal_approx(GameState.gacha_odds(now_id, GameState.GACHA_PICK),
			GameState.PICKUP_RATE), "픽업 냥이 확률 = PICKUP_RATE")
	var gold_keep := GameState.gold
	var hits := 0
	GameState.cans = 60
	for i in 60:
		var one := GameState.draw_cats(1, GameState.GACHA_PICK)
		if one.size() == 1 and str(one[0].cat) == now_id:
			hits += 1
	# 25% → 60장 중 평균 15장. 균등(약 5%)이면 3장 안팎이라 6장 이상이면 픽업이 걸린 것.
	_check(hits >= 6 and hits <= 30, "선택 뽑기 60장 중 픽업 냥이가 약 1/4 (%d장)" % hits)
	_check(GameState.gold == gold_keep and GameState.cans == 0,
			"선택 뽑기는 골드가 아니라 캔으로 산다 (60장 = 60캔)")
	GameState.cans = 0
	_check(GameState.draw_cats(1, GameState.GACHA_PICK).is_empty(), "캔이 없으면 선택 뽑기를 못 돌린다")
	GameState.copies = caps_pick

	# --- 뽑기 값 ---------------------------------------------------------------
	_check(GameState.gacha_price(1, GameState.GACHA_CAN)
			== GameState.GACHA_CAN_PRICE, "캔 뽑기 낱장 값")
	_check(GameState.gacha_price(GameState.GACHA_BULK,
			GameState.GACHA_CAN) == GameState.GACHA_CAN_BULK_PRICE,
			"캔 10연차는 묶음값")
	_check(GameState.gacha_uses_cans(GameState.GACHA_PICK)
			and not GameState.gacha_uses_cans(GameState.GACHA_RANDOM)
			and GameState.gacha_price(1, GameState.GACHA_PICK) == 1
			and GameState.gacha_price(10, GameState.GACHA_PICK) == 10,
			"선택 뽑기는 장당 1캔, 10장은 10캔")

	# --- 캔으로 뽑기 — 없앴다: 캔이 있어도 아무것도 안 나오고 캔도 안 빠진다 ----------
	GameState.cans = 3
	_check(GameState.draw_cats(2, GameState.GACHA_CAN).is_empty() and GameState.cans == 3,
			"캔 뽑기는 돌지 않는다")
	GameState.cans = 0

	# --- 유니크 파츠 ------------------------------------------------------------
	GameState.parts_owned = {}
	var star := _idx("eyes", "star")
	_check(star >= 0, "유니크 파츠 후보(별눈)가 카탈로그에 있다")
	_check(CustomCat.is_unique_option("eyes", star), "별눈은 유니크 파츠다")
	_check(GameState.part_can("eyes", star), "유니크 파츠 값의 단위는 캔이다")
	_check(not GameState.part_can("eyes", _idx("eyes", "iris")),
			"보통 파츠는 골드로 산다")
	# 유니크 파츠도 냥이의 파츠면 파는 물건이 아니다 — 그 냥이(마법사)를 데려오면 열린다.
	var caps_keep := GameState.copies
	GameState.copies = {}
	GameState.cans = 999
	_check(not GameState.part_buyable("eyes", star), "냥이 파츠는 캔으로도 못 산다")
	_check(not GameState.buy_part("eyes", star), "구매가 거절된다")
	_check(GameState.cans == 999, "거절된 구매는 캔을 건드리지 않는다")
	GameState.copies["wizard"] = 1
	_check(GameState.part_unlocked("eyes", star), "마법사를 데려오면 별눈이 열린다")
	GameState.copies = caps_keep

	# --- 냥이 모으기: 단계별 필요 수 (합류 1 · 2단계 10 · 3단계 40 · 4단계 100) ---------
	var keep_levels := GameState.cat_levels
	GameState.cat_levels = {}  # 별도 저장된 강화 단계가 없는 옛 세이브
	var keep2 := GameState.copies
	GameState.copies = {}
	var gid := "black"
	var steps := [[0, 0, 0, 1], [1, 1, 0, 10], [10, 1, 9, 10], [11, 2, 0, 40], [50, 2, 39, 40],
			[51, 3, 0, 100], [150, 3, 99, 100], [151, 4, 0, 0], [400, 4, 0, 0]]
	for st: Array in steps:
		GameState.copies[gid] = st[0]
		_check(GameState.cat_grade(gid) == st[1] and GameState.copies_have(gid) == st[2]
				and GameState.copies_need(gid) == st[3],
				"%d마리 = %d단계 %d/%d" % [st[0], st[1], st[2], st[3]])
	_check(GameState.copies_max() == 151, "한 마리 만렙 = 151마리")
	# 필요 수 2배 전 저장 옮기기 — 단계와 진행 비율이 그대로다
	var old_copies := {"black": 13, "cream": 12, "ninja": 1, "pirate": 76, "robot": 0}
	var moved: Dictionary = GameState._copies_doubled(old_copies)
	GameState.copies = moved
	_check(GameState.cat_grade("black") == 2 and GameState.copies_have("black") == 14
			and GameState.copies_need("black") == 40, "옛 2단계 7/20 → 2단계 14/40")
	_check(GameState.cat_grade("cream") == 2 and GameState.copies_have("cream") == 14,
			"공짜 한 마리가 있는 첫 냥이도 같다")
	_check(GameState.cat_grade("ninja") == 1 and GameState.copies_have("ninja") == 0, "막 합류한 냥이는 그대로")
	_check(GameState.cat_grade("pirate") == 4 and GameState.cat_grade("robot") == 0, "만렙·잠김은 그대로")
	GameState.copies = {}
	_check(GameState.cat_grade("cream") == 1 and GameState.copies_need("cream") == 10,
			"첫 냥이는 한 마리를 갖고 시작한다 (1단계, 2단계까지 10마리)")
	GameState.copies[gid] = 151
	_check(not gid in GameState.gacha_pool(GameState.GACHA_RANDOM), "만렙 냥이는 캡슐에서 빠진다")
	_check(GameState.copies_for(gid, 2, 3) == 14 and GameState.copies_for("cream", 2, 3) == 13,
			"copies_for 는 공짜 한 마리를 뺀 저장값")
	# 뽑기 결과: 처음 나온 냥이는 fresh + grade_up, 장수만큼 마릿수가 는다.
	GameState.copies = {}
	GameState.gold = 100000
	var before_total := GameState.cat_copies()
	var pull := GameState.draw_cats(10, GameState.GACHA_RANDOM)
	_check(pull.size() == 10 and GameState.cat_copies() == before_total + 10, "10장 = 10마리")
	_check(not pull[0].has("letter") and (bool(pull[0].fresh) == bool(pull[0].grade_up)
			or str(pull[0].cat) == "cream"), "첫 캡슐: 처음 나온 냥이는 합류한다")
	# 키캡 시절 저장 옮기기: 단계는 그대로, 돌던 바퀴는 같은 비율로.
	var old := {"black": {}, "cheese": {}, "cream": {}, "gray": {"A": 1}}
	for i in 26:
		old["black"][char(65 + i)] = 2 if i < 13 else 1  # 1바퀴 + 13/26
		old["cheese"][char(65 + i)] = 4  # 만렙
		if i < 13:
			old["cream"][char(65 + i)] = 1  # 공짜 1단계 + 13/26
	GameState.cat_levels = {}
	GameState.copies = GameState._copies_from_keycaps(old)
	_check(GameState.cat_grade("black") == 1 and GameState.copies_have("black") == 5,
			"옛 1등급 13/26 → 1단계 5/10")
	_check(GameState.cat_grade("cheese") == 4, "옛 만렙 → 4단계")
	_check(GameState.cat_grade("cream") == 1 and GameState.copies_have("cream") == 5,
			"옛 무료 냥이 13/26 → 1단계 5/10")
	_check(GameState.cat_grade("gray") == 1, "키캡이 한 장이라도 있던 잠긴 냥이는 합류한다")
	GameState.copies = keep2
	GameState.cat_levels = keep_levels

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		print("%d TEST(S) FAILED" % failures)
	get_tree().quit(failures)


## 부위 옵션 id -> index.
func _idx(key: String, id: String) -> int:
	var opts: Array = CustomCat.get_part(key).get("opts", [])
	for i in opts.size():
		if str(opts[i].id) == id:
			return i
	return -1


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS: %s" % label)
	else:
		failures += 1
		print("  FAIL: %s" % label)
