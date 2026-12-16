extends RefCounted
## 대전 보상 냥이 카드 — 판 순위 카드(주 30장까지) + 주 끝 등급 카드 + 주간 최종 랭킹(50위까지,
## 서버 정산 — 카드와 캔). docs/systems/battle.md 10절.
## 카드 한 장 = 그 주 대전 냥이 한 마리(GameState.add_copy — 뽑기와 같은 합류·단계 흐름).
## 기록(주 판 수·받은 카드·정산한 주)은 trophy_store 의 [week] 절(user://battle.cfg)에, 냥이 마릿수는
## 세이브(save.json → 클라우드 세이브)에 들어간다. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")

## 판 순위별 카드 [1등, 2등, 3등, 4등].
const PLACE_CARDS: Array[int] = [2, 1, 0, 0]
## 판 순위별 골드·경험치 [1등, 2등, 3등, 4등] — 대전·협동 같다 (2026-12-10 원더 "대전, 협동 모두 결과시
## 일정 골드와 경험치를 획득하도록 해줘"). 값은 Claude 제안값. 판 도중 나가면(forfeit) 0.
## VIP 는 골드·경험치 모두 2배(같은 날 원더 "vip는 골드, 경험치 획득이 2배") — 레벨업 보상 골드도 2배(Bm.vip_levelup2x).
## 2026-12-16 원더 "멀티플레이 골드 보상 방식 변경 — 지금 지급 방식에서 반으로 줄이고, 대신 내가 올라간 최대층수
## 만큼 +골드" — 예전 [60, 40, 25, 15] 의 절반(0.5 는 올림) + 판에서 내가 오른 최고 층 1층당 FLOOR_GOLD.
const PLACE_GOLD: Array[int] = [30, 20, 13, 8]
## 최고 층 1층당 골드, 한 판 층 골드 상한(기기가 세는 값이라 터무니없는 값만 막는다 — 보통 판은 100층 안팎).
const FLOOR_GOLD := 1
const FLOOR_GOLD_MAX := 500
const PLACE_XP: Array[int] = [60, 45, 35, 25]
## 한 주에 판 순위로 받는 카드 상한.
const WEEK_CAP := 30
## 주 끝 등급 카드 — Rules.TIERS 순서(평민 · 중수 · 고수 · 초인 · 신).
## 2026-12-07 원더 "주간 등급 카드 보상을 좀더 크게" — 예전 [3, 6, 10, 15, 20] 의 2배.
const TIER_CARDS: Array[int] = [6, 12, 20, 30, 40]
## 주 끝 등급 카드를 받으려면 그 주에 끝까지 친 판 수.
const TIER_MIN_GAMES := 10

## 주간 최종 랭킹 보상 (2026-12-07 원더 "최종랭킹 1위~50위 까지는 조금더 큰보상") — [이 순위까지, 카드, 캔].
## 서버가 정산한다: server/supabase/schema.sql 의 battle_rank_prize() · battle_settle_week() 와 같은 값이어야
## 한다. 대상은 그 주에 서버 판(온라인, 과반 결과)을 RANK_MIN_GAMES 판 이상 친 사람, 순위는 그 주 마지막
## 판 뒤 트로피. 카드는 그 주 대전 냥이. 등급 카드와 따로 더 받는다.
## 2026-12-15 원더 "서바이벌 순위보상에 카드 보상은 제거 … 순위보상은 통조림만 유지" — 카드 칸은 0 (예전 50·40·30·20·15장).
const RANK_PRIZES: Array = [
	[1, 0, 20],
	[3, 0, 15],
	[10, 0, 10],
	[30, 0, 6],
	[50, 0, 3],
]
const RANK_TOP := 50
const RANK_MIN_GAMES := 5


## 주간 최종 순위 → [카드, 캔] (50위 밖은 [0, 0]).
static func rank_prize(rank: int) -> Array:
	if rank < 1:
		return [0, 0]
	for row: Array in RANK_PRIZES:
		if rank <= int(row[0]):
			return [int(row[1]), int(row[2])]
	return [0, 0]


## 서버가 정산해 둔 주간 랭킹 보상을 받는다 — rows = Cloud.claim_battle_rewards() 결과
## [{week, rank, cards, cans}, ...]. 카드는 그 주 대전 냥이로(만렙이면 남은 만큼만), 캔은 지갑에.
## 받은 것마다 grant() 사전 + week · rank · cans 를 돌려준다.
static func apply_rank_rewards(rows: Array) -> Array:
	var out: Array = []
	for row: Variant in rows:
		if not (row is Dictionary):
			continue
		var wk := int(row.get("week", -1))
		var cans := maxi(int(row.get("cans", 0)), 0)
		var got := grant(GameState.battle_cat_at(wk), int(row.get("cards", 0)))
		if cans > 0:
			GameState.add_cans(cans)
		got["week"] = wk
		got["rank"] = int(row.get("rank", 0))
		got["cans"] = cans
		out.append(got)
	return out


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
## 켜지면(우편함이 있는 모바일 — title_mobile 이 켠다) 주 끝 등급 카드를 바로 주지 않고 battle.cfg 의
## week/mails 에 우편으로 남긴다. 받기·기간은 mobile/mail/mail_box.gd (2026-12-14).
static var to_mail := false


## 우편으로 남은 주 끝 등급 카드 [{week, tier, n}] (받지 않은 것).
static func tier_mails() -> Array:
	return all_tier_mails().filter(func(m: Variant) -> bool: return m is Dictionary and not bool(m.get("got", false)))


## 받은 것까지 전부 (받은 것은 got = true — 2026-12-15 원더: 받은 우편도 기간 끝까지 남긴다).
static func all_tier_mails() -> Array:
	var v: Variant = Store.week_get("mails", [])
	return (v as Array).duplicate(true) if v is Array else []


## 등급 카드 우편을 받음으로 표시한다(지갑에 넣기 전에 — 두 번 받을 길을 막는다). 표시한 주를 돌려준다.
static func mark_tier_mails(weeks: Array) -> Array:
	var box := all_tier_mails()
	var done: Array = []
	for m: Variant in box:
		if m is Dictionary and int(m.get("week", -1)) in weeks and not bool(m.get("got", false)):
			m["got"] = true
			done.append(int(m.get("week", -1)))
	if not done.is_empty():
		Store.week_set({"mails": box})
	return done


## 기간이 지난 등급 카드 우편을 뺀다 (받은 것도).
static func drop_tier_mails(weeks: Array) -> void:
	var keep := all_tier_mails().filter(func(m: Variant) -> bool:
		return m is Dictionary and not (int(m.get("week", -1)) in weeks))
	Store.week_set({"mails": keep})


static func roll_week(week := -1) -> Dictionary:
	var now := _now(week)
	var id := int(Store.week_get("id", -1))
	if id == now:
		return {}
	var out := {}
	# 지난주 끝 트로피 — 주가 바뀐 뒤 서버에서 받은(이미 한 등급 내린) 값이 아니라 그 주 마지막 값 (battle.md 4.2절).
	var end_t := Store.week_end() if id >= 0 else Store.trophy()
	if id >= 0 and id < now and int(Store.week_get("games", 0)) >= TIER_MIN_GAMES \
			and int(Store.week_get("settled", -1)) < id:
		var tier := Rules.tier_index(end_t)
		if to_mail:  # 우편함이 있으면 바로 주지 않고 우편으로 (2026-12-14 원더, docs/systems/mail.md 3절)
			out = {"cat": GameState.battle_cat_at(id), "week": id, "tier": tier, "n": TIER_CARDS[tier],
					"mail": true}
			var box: Array = (Store.week_get("mails", []) as Array).duplicate()
			box.append({"week": id, "tier": tier, "n": TIER_CARDS[tier]})
			Store.week_set({"settled": id, "mails": box}, false)
		else:
			out = grant(GameState.battle_cat_at(id), TIER_CARDS[tier])
			out["week"] = id
			out["tier"] = tier
			Store.week_set({"settled": id, "pending": out}, false)
	# 주 끝 등급 보상을 정한 뒤 트로피를 한 등급 내린다 (2026-12-14 원더 승인 — 쉰 주도 한 번씩, 제안값).
	# 서버(battle_week_drop, 월 00:06 KST cron)도 같은 값으로 내리고, 로비가 서버 값을 받으면 그대로 맞춰진다.
	if id >= 0 and id < now:
		var to := Rules.week_drop_n(end_t, now - id)
		var before := Store.trophy()
		if to < before:
			Store.drop_to(to)
		if to < end_t:
			Store.week_set({"drop": {"from": end_t, "to": to, "week": now}}, false)
	Store.week_set({"id": now, "games": 0, "cards": 0, "end": Store.trophy()})
	return out


## 아직 알리지 않은 한 등급 내리기 {from, to, week} 를 꺼낸다(한 번만). 서버 우편함이 있는 빌드는 서버가
## 우편으로 알리므로 로비가 꺼내 버리기만 한다.
static func take_drop() -> Dictionary:
	var d: Variant = Store.week_get("drop", {})
	if not (d is Dictionary) or (d as Dictionary).is_empty():
		return {}
	Store.week_set({"drop": {}})
	return d


## 아직 화면에 안 보인 주 끝 보상을 꺼낸다(한 번만).
static func take_pending() -> Dictionary:
	var p: Variant = Store.week_get("pending", {})
	if not (p is Dictionary) or (p as Dictionary).is_empty():
		return {}
	Store.week_set({"pending": {}})
	return p


## 판 하나의 카드. forfeit(⏸ → 타이틀로 · 판 도중 나감)이면 0장이고 판 수에도 넣지 않는다.
## 돌려줌: grant() 사전 + rank · week_cards(받은 뒤 이번 주 합) · capped(주 상한에 걸려 덜 받음).
## 판 순위 골드·경험치를 지갑·계정에 넣는다. 돌려주는 값: {gold, xp, gold_from, xp_from, levels, level_gold,
## vip, base, place_gold, floor_gold, floors} — gold·xp 는 VIP 2배를 넣은 값, base = 2배 전 골드(순위 몫 + 층 몫).
## floors = 이 판에서 내가 오른 최고 층 — 층 몫 = floors × FLOOR_GOLD (상한 FLOOR_GOLD_MAX). VIP 2배는 합 전체에.
## 레벨이 오르면 레벨 보상 골드는 Account 가 따로 넣는다(level_gold). 저장까지 한다.
static func pay_match(rank: int, forfeit: bool, floors := 0) -> Dictionary:
	var i := clampi(rank, 1, 4) - 1
	var pg := 0 if forfeit else PLACE_GOLD[i]
	var fg := 0 if forfeit else floor_gold(floors)
	var g := pg + fg
	var x := 0 if forfeit else PLACE_XP[i]
	var base := g
	var vip: bool = Bm.vip_on() and not forfeit
	if vip:
		g *= 2
		x *= 2
	var out := {"gold": g, "xp": x, "gold_from": GameState.gold, "xp_from": GameState.xp,
			"levels": [], "level_gold": 0, "vip": vip, "base": base,
			"place_gold": pg, "floor_gold": fg, "floors": maxi(0, floors)}
	if g > 0:
		GameState.add_currency(g, false)
	var got := Account.add_xp(x)  # 안에서 저장한다 (x 가 0 이면 저장 안 함)
	out["levels"] = got.get("levels", [])
	out["level_gold"] = int(got.get("gold", 0))
	if vip:
		out["level_gold"] = int(out.level_gold) + Bm.vip_levelup2x(int(out.level_gold))
	GameState.save_game()
	return out


## 최고 층 골드 (2026-12-16 원더) — 1층당 FLOOR_GOLD, 0 ~ FLOOR_GOLD_MAX.
static func floor_gold(floors: int) -> int:
	return clampi(floors * FLOOR_GOLD, 0, FLOOR_GOLD_MAX)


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
