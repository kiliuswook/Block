extends Node
## 업적 회귀 테스트 — 연계 단계가 세이브 값으로 정확히 걸리는지, 보상(캔·냥이 카드)이
## 차례대로 한 번씩만 들어오는지 본다. (스팀 없이도 돈다 — Platform이 no-op)

var _fails := 0


func _ready() -> void:
	# ⚠ 실기 세이브를 덮어쓰지 않도록 저장부터 끈다 (user:// 를 실기와 공유한다).
	GameState.save_enabled = false
	_reset()
	if Achv.solo_off():  # 모바일(-- --mobile): 혼자 판 줄기·트로피는 빠진다 (2026-12-09) — 그것만 본다
		for c in Achv.chains():
			_chk(str(c.id) not in Achv.SOLO_CHAINS, "모바일에 혼자 판 줄기 %s 없음" % c.id)
		_chk(Achv.chains().size() == Achv.CHAINS.size() - Achv.SOLO_CHAINS.size()
				- (1 if GameState.MYCAT_HIDDEN else 0), "모바일 줄기 수")
		_chk(Achv.trophies().size() == 5, "모바일 트로피 5개 (PLAY·CATS·GRADE·LEVEL·MASTER)")
		GameState.best_height = 999
		GameState.classic_level_best = 99
		Achv.check()
		_chk(not Achv.has("HEIGHT_25") and not Achv.has("STAGE_3"), "모바일은 혼자 판 단계를 채우지 않는다")
		print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
		get_tree().quit(0 if _fails == 0 else 1)
		return
	Achv.check()
	_chk(GameState.achv.is_empty(), "빈 세이브에는 채운 단계가 없다")
	_chk(Achv.claimable_count() == 0 and Achv.done_count() == 0, "받을 보상도 없다")

	# 정의표 — 단계 id 중복 없음, 목표 오름차순, 보상 개수 = 단계 수, 보상 냥이는 출시 냥이
	var ids := {}
	var cans_total := 0
	var energy_total := 0
	var cards_total := 0
	var open_ids: Array = []
	for cat: Dictionary in GameState.design_cats():
		open_ids.append(str(cat.id))
	for c in Achv.CHAINS:
		_chk((c.goals as Array).size() == (c.rewards as Array).size(), "%s 보상 수 = 단계 수" % c.id)
		for i in Achv.tier_count(c):
			ids[Achv.tier_id(c, i)] = true
			_chk(i == 0 or int(c.goals[i]) > int(c.goals[i - 1]), "%s 목표는 오름차순" % c.id)
			var r: Dictionary = c.rewards[i]
			if r.has("cat"):
				_chk(str(r.cat) in open_ids, "%s 보상 냥이 %s 는 출시 냥이" % [c.id, r.cat])
				cards_total += int(r.n)
			elif r.has("energy"):  # 2026-12-14 행동력 — 예전 캔 1개 자리
				_chk(int(r.energy) == Bm.ENERGY_ACHV, "%s 행동력 보상은 %d" % [c.id, Bm.ENERGY_ACHV])
				energy_total += int(r.energy)
			else:
				_chk(int(r.get("cans", 0)) > 0, "%s 보상은 캔·행동력 또는 냥이 카드" % c.id)
				cans_total += int(r.cans)
		if not bool(c.get("single", false)):
			_chk(TranslationServer.translate("ACHV_%s_DESC" % c.id).contains("{n}"),
					"%s 설명에 목표 자리 {n}" % c.id)
		_chk(tr("ACHV_%s_NAME" % c.id) != "ACHV_%s_NAME" % c.id, "%s 이름 번역" % c.id)
	_chk(ids.size() == 62, "단계는 모두 62개 (숨긴 나만의 냥이 1개 포함) (지금 %d)" % ids.size())
	_chk(cans_total == 244 and cards_total == 22 and energy_total == 120,
			"보상 합계 캔 244(숨긴 2 포함) · 카드 22 · 행동력 120 (지금 %d · %d · %d)"
			% [cans_total, cards_total, energy_total])
	_chk(GameState.MYCAT_HIDDEN == (Achv.chain(Achv.CUSTOM_CAT) not in Achv.chains()),
			"나만의 냥이가 숨겨져 있으면 그 업적은 목록에 없다")
	_chk(int(Achv.chain("CATS").goals[-1]) <= GameState.design_cats().size(),
			"냥이 모으기 마지막 목표는 출시 냥이 수를 넘지 않는다")

	# 연계 판정 — 값이 넘은 단계까지만 채워진다
	GameState.best_height = 60
	GameState.classic_level_best = 10
	GameState.classic_best = 120000
	GameState.gacha_drawn = 100
	GameState.gold_earned = 10000
	Achv.check()
	for id in ["HEIGHT_25", "HEIGHT_50", "STAGE_3", "STAGE_5", "STAGE_10", "SCORE_100000",
			"GACHA_10", "GACHA_50", "GOLD_1000", "GOLD_5000"]:
		_chk(Achv.has(id), "조건을 채운 %s" % id)
	for id in ["HEIGHT_100", "STAGE_15", "SCORE_200000", "GACHA_200", "GOLD_20000"]:
		_chk(not Achv.has(id), "아직 못 채운 %s" % id)

	# 보상은 앞 단계부터 차례로, 한 번씩만
	var height := Achv.chain("HEIGHT")
	_chk(Achv.claimable(height) and Achv.next_tier(height) == 0, "높이 1단계 보상을 받을 수 있다")
	var cans := GameState.cans
	var en := GameState.energy
	_chk(Achv.claim(height) == {"energy": 10} and GameState.energy == en + 10 and GameState.cans == cans,
			"1단계 행동력 10")
	_chk(Achv.next_tier(height) == 1 and Achv.claim(height) == {"cans": 2}
			and GameState.cans == cans + 2, "2단계 캔 2")
	_chk(not Achv.claimable(height) and Achv.claim(height).is_empty()
			and GameState.cans == cans + 2, "3단계는 100층 전에는 못 받는다")
	GameState.best_height = 100
	Achv.check()
	var fairy := GameState.cat_copies("acorn_fairy")
	var got := Achv.claim(height)
	_chk(got.get("cat", "") == "acorn_fairy" and int(got.n) == 3
			and GameState.cat_copies("acorn_fairy") == fairy + 3, "3단계는 도토리 요정 카드 3장")
	_chk(Achv.has("CATS_3") == (Achv.value("CATS") >= 3), "받은 카드가 냥이 모으기에 바로 반영된다")

	# 만렙 냥이의 카드는 캔으로 바뀐다
	GameState.copies["pirate"] = GameState.copies_max()
	cans = GameState.cans
	var stage := Achv.chain("STAGE")
	Achv.claim(stage)
	Achv.claim(stage)
	got = Achv.claim(stage)
	_chk(got.get("from_cat", "") == "pirate" and GameState.cans == cans + 2 + 3,
			"만렙 냥이 카드 3장은 캔 3개")

	# 모두 받기 — 밀린 단계를 끝까지
	var before := Achv.claimable_count()
	var all := Achv.claim_all()
	_chk(before > 0 and all.size() >= before and Achv.claimable_count() == 0, "모두 받기")
	_chk(Achv.claim_all().is_empty(), "두 번 받지 못한다")

	# 누적 카운터 · 대표 캐릭터 · 사건형
	GameState.height_total = 500
	GameState.lines_total = 100
	GameState.revives = 1
	GameState.games_played = 10
	GameState.feature_cat = "cream"
	Achv.check()
	for id in ["CLIMB_100", "CLIMB_500", "LINES_100", "REVIVE_1", "PLAY_10", Achv.FEATURE_CAT]:
		_chk(Achv.has(id), "누적 값으로 %s" % id)
	Achv.unlock(Achv.REPLAY_WATCH)
	Achv.unlock(Achv.REPLAY_WATCH)
	_chk(GameState.achv.count(Achv.REPLAY_WATCH) == 1, "같은 단계가 두 번 쌓이지 않는다")
	_chk(Achv.claimable(Achv.chain(Achv.REPLAY_WATCH)), "사건형도 보상을 받는다")
	var black := GameState.cat_copies("black")
	got = Achv.claim(Achv.chain("PLAY"))
	_chk(got.get("cat", "") == "black" and GameState.cat_copies("black") == black + 1,
			"10판 보상은 검은 냥이 카드 1장")

	# 게임 초기화는 업적 기록(채운 단계·받은 보상)을 지우지 않는다 — 보상을 되풀이해 받을 수 없다
	var done := GameState.achv.duplicate()
	var claimed := GameState.achv_claimed.duplicate()
	GameState.reset_all()
	_chk(GameState.achv == done and GameState.achv_claimed == claimed
			and GameState.height_total == 0 and GameState.lines_total == 0, "초기화 뒤에도 기록 유지")

	# 저장·불러오기
	var d := GameState.save_dict()
	_chk(d.achv_claimed == claimed and d.has("height_total") and d.has("lines_total")
			and d.has("revives"), "세이브에 들어간다")

	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _reset() -> void:
	GameState.achv = []
	GameState.achv_claimed = []
	GameState.best_height = 0
	GameState.classic_level_best = 0
	GameState.classic_best = 0
	GameState.gacha_drawn = 0
	GameState.gold_earned = 0
	GameState.games_played = 0
	GameState.height_total = 0
	GameState.lines_total = 0
	GameState.revives = 0
	GameState.xp = 0
	GameState.account_level = 1
	GameState.feature_cat = ""
	GameState.copies = {}
	GameState.cans = 0


func _chk(ok: bool, msg: String) -> void:
	if ok:
		return
	_fails += 1
	print("  FAIL: ", msg)
