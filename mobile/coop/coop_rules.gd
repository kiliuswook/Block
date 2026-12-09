extends RefCounted
## 협동 모드 규칙 값 — docs/systems/coop.md.
## 원더가 정한 것: 모두 같은 우물에서 함께 버틴다 · 모두 쓰러지면 끝 · 기록에 따라 차등 보상 · 쓰러지면 x초 뒤 부활.
## 숫자는 모두 Claude 가 잡은 제안값(2026-12-09)이다 — 원더가 바꾸면 여기만 고친다.

const PLAYERS := 4  # 한 판 인원 (빈자리는 AI 동료)
const REVIVE_TIME := 8.0  # 쓰러진 뒤 부활까지 (초)
const INVULN_TIME := 2.0  # 부활 직후 무적 (초) — 용암·깔림에 쓰러지지 않는다
const REVIVE_POP := -520.0  # 부활할 때 위로 살짝 튀어 오르는 속도 (px/s)
const COUNTDOWN := 3.0  # 시작 전 3·2·1

## 보상 — 기록 = 팀이 오른 최고 층수 (모두 같은 보상)
const GOLD_PER_FLOOR := 3  # 골드 = 층수 × 3 (혼자 하던 무한의 계단 정산과 같은 비율)
const CAN_TIERS := [[150, 5], [100, 3], [60, 2], [30, 1]]  # [층 이상, 캔] — 도달한 가장 높은 구간 하나만
const DAILY_REWARD_RUNS := 5  # 보상은 하루 이만큼의 판까지 (판 수 제한은 없다)
const SAVE_PATH := "user://coop.cfg"

## 트로피 — 대전과 같은 트로피를 함께 쓴다 (2026-12-09 원더 "트로피는 함께 쓰고 랭크는 나눠져. 보상도 따로").
## 협동 판은 오르기만 한다: 팀 층수 ÷ TROPHY_FLOORS(내림), TROPHY_MAX 까지. 보상 판(하루 앞 5판)에서만.
## 서버 coop_trophy() · coop_submit() 와 같은 값이어야 한다 (server/supabase/ops/coop_rank.sql).
const TROPHY_FLOORS := 6
const TROPHY_MAX := 25

## 주간 협동 순위 보상 — 대전과 따로. [이 순위까지, 골드, 캔]. 서버 coop_rank_prize() 와 같은 값.
## 대상: 그 주 RANK_MIN_RUNS 판 이상 친 사람, 순위 = 그 주 팀 최고 층수. 월요일 0시 KST 정산.
const RANK_PRIZES: Array = [
	[1, 1000, 20],
	[3, 700, 15],
	[10, 500, 10],
	[30, 300, 6],
	[50, 200, 3],
]
const RANK_TOP := 50
const RANK_MIN_RUNS := 3


## 협동 한 판의 트로피 (층수 → 0 ~ TROPHY_MAX).
static func trophy_for(floors: int) -> int:
	return clampi(maxi(floors, 0) / TROPHY_FLOORS, 0, TROPHY_MAX)


## 주간 순위 → [골드, 캔] (50위 밖은 [0, 0]).
static func rank_prize(rank: int) -> Array:
	if rank < 1:
		return [0, 0]
	for row: Array in RANK_PRIZES:
		if rank <= int(row[0]):
			return [int(row[1]), int(row[2])]
	return [0, 0]


## 팀 기록(층수) → 보상 {gold, cans, tier}. tier = CAN_TIERS 의 구간 층수 (없으면 0).
static func reward_for(floors: int) -> Dictionary:
	var cans := 0
	var tier := 0
	for t: Array in CAN_TIERS:
		if floors >= int(t[0]):
			cans = int(t[1])
			tier = int(t[0])
			break
	return {"gold": maxi(floors, 0) * GOLD_PER_FLOOR, "cans": cans, "tier": tier}


## 오늘(한국 시간) 날짜 "YYYY-MM-DD" — 하루 보상 횟수의 기준.
static func today() -> String:
	var t := int(Time.get_unix_time_from_system()) + 9 * 3600
	return Time.get_date_string_from_unix_time(t)


## 오늘 보상을 받은 판 수.
static func rewarded_today() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	if str(cfg.get_value("daily", "day", "")) != today():
		return 0
	return int(cfg.get_value("daily", "runs", 0))


## 보상 한 판을 쓴다. 오늘 한도가 남아 있었으면 참.
static func take_reward_run() -> bool:
	var n := rewarded_today()
	if n >= DAILY_REWARD_RUNS:
		return false
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("daily", "day", today())
	cfg.set_value("daily", "runs", n + 1)
	cfg.save(SAVE_PATH)
	return true


## 내 협동 최고 기록 (층).
static func best() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("record", "best", 0))


## 기록을 적는다. 새 기록이면 참.
static func note_best(floors: int) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var old := int(cfg.get_value("record", "best", 0))
	cfg.set_value("record", "runs", int(cfg.get_value("record", "runs", 0)) + 1)
	var record := floors > old
	if record:
		cfg.set_value("record", "best", floors)
	cfg.save(SAVE_PATH)
	return record


## 혼자(오프라인) 판 설정 — 나 + AI 동료 셋. players[i] = {nick, cat, ai, me}.
static func offline_setup(seed_value := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var players: Array = [{"nick": GameState.nickname, "cat": GameState.selected_cat,
			"ai": false, "me": true}]
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if str(c.id) != GameState.selected_cat:
			pool.append(str(c.id))
	for i in range(1, PLAYERS):
		var cat := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		players.append({"nick": TranslationServer.translate("BATTLE_AI_NICK").format(
				{"n": rng.randi_range(10, 99)}), "cat": cat, "ai": true, "me": false})
	return {"seed": seed_value if seed_value >= 0 else rng.randi_range(1, 1 << 30), "players": players}
