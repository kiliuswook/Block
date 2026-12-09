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

## 트로피 — 대전과 같은 트로피를 함께 쓰고, 순위도 하나다 (2026-12-09 원더: "협동모드에서도 트로피 점수 개념으로.
## 대전/협동을 하나의 순위(트로피점수)로"). 협동 한 판 = 팀 몫 + 팀 안 내 순위 몫 — 넷이 같은 등수가 되지 않게.
## 보상 판 수(하루 5판)와 상관없이 판마다 오르내린다. 값은 Claude 제안(원더 확인 전).
## 서버 coop_delta() 와 같은 식이어야 한다 (server/supabase/ops/multi_rank.sql).
const TROPHY_GOAL_BASE := 30  # 목표 층수 = 30 + (내 트로피 − 1000) ÷ 20 (1000 아래는 30)
const TROPHY_GOAL_DIV := 20
const TROPHY_TEAM_DIV := 3.0  # 팀 몫 = (팀 층수 − 목표) ÷ 3, ±TROPHY_TEAM_MAX
const TROPHY_TEAM_MAX := 10
const TROPHY_PLACE := [0, 8, 3, -3, -8]  # 팀 안 1~4위 (가장 높이 오른 순, 같으면 덜 쓰러진 쪽)
const TROPHY_LOW := 1200  # 이 아래(브론즈)는 잃을 때만 절반 — 대전과 같다


## 내 트로피에서 기대하는 팀 층수.
static func goal_floors(mine: int) -> int:
	return TROPHY_GOAL_BASE + maxi(0, mine - 1000) / TROPHY_GOAL_DIV


## 팀 몫 (−10 ~ +10).
static func team_part(mine: int, floors: int) -> int:
	return clampi(int(round(float(floors - goal_floors(mine)) / TROPHY_TEAM_DIV)), -TROPHY_TEAM_MAX,
			TROPHY_TEAM_MAX)


## 협동 한 판 트로피 증감 (mine = 판 전 트로피, floors = 팀 층수, place = 팀 안 내 순위 1~4).
static func trophy_delta(mine: int, floors: int, place: int) -> int:
	var d := team_part(mine, floors) + int(TROPHY_PLACE[clampi(place, 1, 4)])
	if d < 0 and mine < TROPHY_LOW:
		d = int(float(d) / 2.0)  # 0 쪽으로 자른다 (서버 trunc 와 같다)
	return maxi(d, -maxi(mine, 0))


## 팀 안 내 순위 — peaks[i] = 그 자리 냥이가 판 동안 가장 높이 오른 층, downs[i] = 쓰러진 횟수.
## 높이 오른 순, 같으면 덜 쓰러진 쪽, 그것도 같으면 내가 앞.
static func place_of(peaks: Array, downs: Array, seat: int) -> int:
	var place := 1
	var mp := int(peaks[seat])
	for i in peaks.size():
		if i == seat:
			continue
		var p := int(peaks[i])
		if p > mp or (p == mp and int(downs[i]) < int(downs[seat])):
			place += 1
	return place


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
