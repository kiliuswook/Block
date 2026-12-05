extends RefCounted
## 대전 보상 냥이 카드 — 판 순위 카드(주 30장까지) + 주 끝 등급 카드. docs/systems/battle.md 10절.
## 카드 한 장 = 그 주 대전 냥이 한 마리(GameState.add_copy — 뽑기와 같은 합류·단계 흐름).
## 기록(주 판 수·받은 카드·정산한 주)은 trophy_store 의 [week] 절(user://battle.cfg)에, 냥이 마릿수는
## 세이브(save.json → 클라우드 세이브)에 들어간다. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")

## 판 순위별 카드 [1등, 2등, 3등, 4등].
const PLACE_CARDS: Array[int] = [2, 1, 0, 0]
## 한 주에 판 순위로 받는 카드 상한.
const WEEK_CAP := 30
## 주 끝 등급 카드 — Rules.TIERS 순서(브론즈 · 실버 · 골드 · 다이아 · 챔피언).
const TIER_CARDS: Array[int] = [3, 6, 10, 15, 20]
## 주 끝 등급 카드를 받으려면 그 주에 끝까지 친 판 수.
const TIER_MIN_GAMES := 10


static func place_cards(rank: int) -> int:
	return PLACE_CARDS[clampi(rank, 1, PLACE_CARDS.size()) - 1]


static func _now(week: int) -> int:
	return week if week >= 0 else Ranks.week_id()


## 이번 주 판 보상으로 받은 카드 수 (주가 바뀌었으면 0).
static func week_cards(week := -1) -> int:
	if int(Store.week_get("id", -1)) != _now(week):
		return 0
	return int(Store.week_get("cards", 0))


## 이번 주에 끝까지 친 판 수 (주가 바뀌었으면 0).
static func week_games(week := -1) -> int:
	if int(Store.week_get("id", -1)) != _now(week):
		return 0
	return int(Store.week_get("games", 0))


## 냥이 카드 n장을 준다 — 만렙까지 남은 만큼만(만렙이면 0장).
static func grant(cat: String, n: int) -> Dictionary:
	var before := GameState.cat_grade(cat)
	var give := mini(maxi(n, 0), GameState.copies_left(cat)) if cat != "" else 0
	for i in give:
		GameState.add_copy(cat, false)
	if give > 0:
		GameState.save_game()
		Achv.check()
	var grade := GameState.cat_grade(cat)
	return {"cat": cat, "want": n, "n": give, "before": before, "grade": grade,
			"fresh": before == 0 and grade > 0, "grade_up": grade > before,
			"maxed": give < n}


## 주가 바뀌었으면 지난 주를 닫는다: 그 주에 TIER_MIN_GAMES 판 이상 쳤으면 지금 트로피 등급(= 지난주 끝 등급,
## 판을 치지 않는 동안 트로피는 그대로다)만큼 그 주 대전 냥이 카드를 주고, 화면에 보일 몫을 pending 에 둔다.
## 받은 것을 돌려준다(없으면 빈 사전). 로비 대전 탭을 열 때와 판 결과를 적기 직전에 부른다.
static func roll_week(week := -1) -> Dictionary:
	var now := _now(week)
	var id := int(Store.week_get("id", -1))
	if id == now:
		return {}
	var out := {}
	if id >= 0 and id < now and int(Store.week_get("games", 0)) >= TIER_MIN_GAMES \
			and int(Store.week_get("settled", -1)) < id:
		var tier := Rules.tier_index(Store.trophy())
		out = grant(GameState.battle_cat_at(id), TIER_CARDS[tier])
		out["week"] = id
		out["tier"] = tier
		Store.week_set({"settled": id, "pending": out}, false)
	Store.week_set({"id": now, "games": 0, "cards": 0})
	return out


## 아직 화면에 안 보인 주 끝 보상을 꺼낸다(한 번만).
static func take_pending() -> Dictionary:
	var p: Variant = Store.week_get("pending", {})
	if not (p is Dictionary) or (p as Dictionary).is_empty():
		return {}
	Store.week_set({"pending": {}})
	return p


## 판 하나의 카드. forfeit(⏸ → 타이틀로 · 판 도중 나감)이면 0장이고 판 수에도 넣지 않는다.
## 돌려줌: grant() 사전 + rank · week_cards(받은 뒤 이번 주 합) · capped(주 상한에 걸려 덜 받음).
static func award_match(rank: int, forfeit: bool, week := -1) -> Dictionary:
	roll_week(week)
	var now := _now(week)
	var cat := GameState.battle_cat_at(now)
	var want := 0 if forfeit else place_cards(rank)
	var had := week_cards(now)
	var room := maxi(0, WEEK_CAP - had)
	var got := grant(cat, mini(want, room))
	got["want"] = want
	got["capped"] = want > room  # 주 상한에 걸림 ("maxed" = 냥이가 만렙이라 덜 받음은 grant 가 적는다)
	got["rank"] = rank
	got["week_cards"] = had + int(got.n)
	Store.week_set({"games": week_games(now) + (0 if forfeit else 1), "cards": had + int(got.n)})
	return got
