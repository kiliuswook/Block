extends RefCounted
## 싱글 무한모드의 소량 보상 (2026-12-12 원더 "싱글도 소량의 보상을 받도록 해줘") — docs/systems/solo_endless.md 3절.
## 오른 층만큼 골드·경험치를 조금 준다. 매칭도 하루 판 수 제한도 없는 판이라 하루 상한을 두어 서바이벌보다 늘 적게 준다.
## 트로피·냥이 카드·캔은 주지 않는다. 숫자는 모두 Claude 제안값. class_name 없음 — preload.

const GOLD_FLOORS := 5  # 이만큼 오를 때마다 1골드
const GOLD_MAX := 20  # 한 판 최대
const XP_FLOORS := 3  # 이만큼 오를 때마다 경험치 1
const XP_MAX := 30
const DAY_GOLD := 100  # 하루 최대 (VIP 2배를 곱하기 전)
const DAY_XP := 150

const K_GOLD := "solo_gold"  # GameState.play_counts 칸 — 날이 바뀌면 비고 클라우드와 합칠 때 큰 값을 쓴다
const K_XP := "solo_xp"


static func gold_for(floors: int) -> int:
	return clampi(floors / GOLD_FLOORS, 1, GOLD_MAX) if floors > 0 else 0


static func xp_for(floors: int) -> int:
	return clampi(floors / XP_FLOORS, 1, XP_MAX) if floors > 0 else 0


static func today_gold() -> int:
	return mini(int(Bm._play_roll().get(K_GOLD, 0)), DAY_GOLD)


## 지갑·계정에 넣고 저장한다. 돌려줌: death_popup.open() 의 reward 사전 + capped(오늘 골드를 다 받아 0).
static func pay(floors: int) -> Dictionary:
	var day: Dictionary = Bm._play_roll()
	var base := mini(gold_for(floors), maxi(DAY_GOLD - int(day.get(K_GOLD, 0)), 0))
	var xp := mini(xp_for(floors), maxi(DAY_XP - int(day.get(K_XP, 0)), 0))
	day[K_GOLD] = int(day.get(K_GOLD, 0)) + base
	day[K_XP] = int(day.get(K_XP, 0)) + xp
	var vip: bool = Bm.vip_on()
	var k := 2 if vip else 1  # VIP 는 골드·경험치 2배 — 서바이벌(battle_reward.pay_match)과 같다
	var out := {"gold": base * k, "gold_from": GameState.gold, "xp": xp * k, "xp_from": GameState.xp,
			"base": base, "vip2x": vip and base > 0, "lv2x": false, "capped": floors > 0 and base == 0}
	if base > 0:
		GameState.add_currency(base * k, false)
	var got := Account.add_xp(xp * k)
	out["lv2x"] = Bm.vip_levelup2x(int(got.get("gold", 0))) > 0
	out["vip"] = vip  # 결과창(서바이벌과 같은 battle_result) 골드 칸 ×2 알약 · 경험치 칸 레벨 오름 (2026-12-25 UI/UX 2차)
	out["levels"] = got.get("levels", [])
	out["level_gold"] = int(got.get("gold", 0))
	GameState.save_game()
	return out
