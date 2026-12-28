extends RefCounted
## 협동 모드 규칙 값 — docs/systems/coop.md.
## 원더가 정한 것: 모두 같은 우물에서 버티는 생존 경쟁 · 부활 없음(쓰러지면 바로 탈락, 2026-12-11) · 탈락 순서가 순위 ·
## 마지막 1마리가 남으면 끝 · 순위별 트로피 · 보상은 대전과 같다(2026-12-09) · 뿌요뿌요식 방해 막대가 한 번씩(2026-12-11).
## 숫자는 모두 Claude 가 잡은 제안값(2026-12-09)이다 — 원더가 바꾸면 여기만 고친다.

const PLAYERS := 4  # 한 판 인원 (빈자리는 AI 동료)
## 2026-12-09 원더 "부활은 2번만 가능 (3초 후 부활) · 완전히 사망하면 마지막 순위 · 마지막 1명이 남으면 현재 기록으로 끝"
const REVIVE_TIME := 3.0  # 쓰러진 뒤 부활까지 (초)
## 2026-12-11 원더 "협동모드에서 1회 부활은 제거하고 최후에 1인이 남으면 게임 종료. 탈락한 순서로 등수 결정"
## → 0번: 처음 쓰러지면 바로 탈락. 부활 코드는 스위치로 남긴다(1 이상이면 되살아난다).
const MAX_REVIVES := 0  # 한 판에 부활할 수 있는 횟수 — 다 쓰고 쓰러지면 탈락(그때 남은 인원이 내 순위)
const INVULN_TIME := 2.0  # 부활 직후 무적 (초) — 용암·깔림에 쓰러지지 않는다
const REVIVE_POP := -520.0  # 부활할 때 위로 살짝 튀어 오르는 속도 (px/s)
const COUNTDOWN := 3.0  # 시작 전 3·2·1

## --- 방해 막대 (2026-12-11 원더 "이전 대전모드처럼 뿌요뿌요식 방해가 한번씩 나오도록") ---
## 막대 모양·떨어지는 법·빈 칸이 줄어드는 곡선은 대전과 같다(BattleRules.BAR_* · GAP_STEPS, 판 난이도 앞당김 포함).
## 협동은 우물 하나를 같이 쓰므로 막대는 그 우물에 하나씩 떨어지고, 맞은 냥이만 탈락한다. 줄 지우기는 조건이 아니다.
## 나오는 때(Claude 제안값): 판 시작 JAM_FIRST 초부터, 앞 막대 뒤로 선두가 JAM_FLOORS 층 오르거나
## JAM_EVERY 초가 지나면(먼저 오는 쪽) 다음 막대. 한 번에 하나.
const JAM_FIRST := 20.0
const JAM_FLOORS := 8
const JAM_EVERY := 25.0
## 피할 빈 칸 수 — [판 시간(초)부터, 빈 칸 수] (판 난이도 앞당김 시간 포함). 대전(3→0)보다 한 칸 넉넉하게 출발한다 —
## 한 우물에 냥이 넷이 같이 숨어야 하므로. 마지막은 대전처럼 꽉 찬 막대(원더 "마지막엔 모두 채움"). Claude 제안값.
const JAM_GAP_STEPS := [[0.0, 4], [60.0, 3], [120.0, 2], [180.0, 1], [240.0, 0]]


static func jam_gaps(t: float) -> int:
	var n := 0
	for st: Array in JAM_GAP_STEPS:
		if t >= float(st[0]):
			n = int(st[1])
	return n

## 보상은 대전과 같다 — 판 순위별 이번 주 대전 냥이 카드(battle_reward.gd award_match, 2026-12-09 원더).
## 예전 팀 층수별 골드·캔(하루 5판)은 없앴다. 경험치는 판마다.
const SAVE_PATH := "user://coop.cfg"

## 트로피 — 대전과 같은 트로피, 순위도 하나 (2026-12-09 원더 "협동모드에서도 트로피 점수 개념으로 … 순위별 트로피
## 보상"). 판 순위(탈락 순서)로 대전과 같은 식을 쓴다: BattleRules.trophy_delta(mine, place, opp) — 같은 점수면
## 1~4위 [+30, +10, −10, −25], 상대 트로피가 높으면 더 오르고 덜 내려감(2026-12-16 엘로 배수), AI 동료 몫 절반·
## AI 는 나와 같은 점수로 침, 평민 감점 절반. 서버 coop_delta_match() 와 같아야 한다
## (server/supabase/ops/multi_trophy_elo.sql — 판 id 로 battle_matches.trophies 를 읽는다. 판 id 가 없으면 AI 셋).
const BattleRules := preload("res://mobile/battle/battle_rules.gd")
const Weapons := preload("res://core/scripts/weapons.gd")


## 협동 한 판 트로피 증감 (mine = 판 전 트로피, place = 판 순위 1~4, opp = 동료들의 [트로피, AI인가]).
## opp 가 비면 1단계 기본 — 내 트로피의 AI 동료 셋.
static func trophy_delta(mine: int, place: int, opp: Array = []) -> int:
	if opp.is_empty():
		for i in PLAYERS - 1:
			opp.append([mine, true])
	return BattleRules.trophy_delta(mine, place, opp)


## 판 순위 — 탈락한 자리는 탈락할 때 정해진 순위(out_place[seat]), 끝까지 남은 자리끼리는
## 판 동안 가장 높이 오른 순(같으면 덜 쓰러진 쪽, 그것도 같으면 내가 앞).
static func final_place(out_place: Dictionary, peaks: Array, downs: Array, seat: int) -> int:
	if out_place.has(seat):
		return int(out_place[seat])
	var place := 1
	var mp := int(peaks[seat])
	for i in peaks.size():
		if i == seat or out_place.has(i):
			continue
		var p := int(peaks[i])
		if p > mp or (p == mp and int(downs[i]) < int(downs[seat])):
			place += 1
	return place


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
			"ai": false, "me": true, "gear": Weapons.my_gear()}]
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if str(c.id) != GameState.selected_cat:
			pool.append(str(c.id))
	for i in range(1, PLAYERS):
		var cat := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var nick := TranslationServer.translate("BATTLE_AI_NICK").format({"n": rng.randi_range(10, 99)})
		players.append({"nick": nick, "cat": cat, "ai": true, "me": false,
				"gear": bot_gear("%s/%d" % [nick, i], 1000)})
	return {"seed": seed_value if seed_value >= 0 else rng.randi_range(1, 1 << 30), "players": players}


## 온라인 협동 판 규칙 버전 (2026-12-10) — 매칭 줄(coop_queue_join p_ver)과 연결 인사("hi")에 실린다.
## 같은 버전끼리만 한 판에 잡힌다. 판 동기화 메시지·규칙을 바꾸면 올린다.
## 2 = 2026-12-10 판 평균 트로피로 난이도 앞당김(모두 같은 앞당김을 써야 한다).
## 3 = 2026-12-11 부활 없음 · 방해 막대("st" 의 "jb") — 2 와 섞이면 한쪽만 부활하고 막대가 안 보인다.
## 4 = 2026-12-11 AI 실력·버팀(coop_ai.md) — 방장이 바뀌면 이어받은 기기의 AI 가 같은 실력으로 움직여야 한다.
## 5 = 2026-12-11 가시 블록이 테트로미노 모양(4칸) — "st" 의 "hz.sd" 항목에 블록 종류·회전이 붙는다.
## 6 = 2026-12-11 가시 블록이 일반 블록 순서 안에 (NEXT 에도 보임) — "lo" 8번째 칸 "k" · "hz" 의 "ps"·"ns".
## 7 = 2026-12-19 방장 = 지연이 가장 짧은 사람 — "go" 의 "h"·"ho", 지연 재기 "pg"·"po"·"rt" (6 과 섞이면 방장이 둘이 된다).
## 8 = 2026-12-20 째깍 폭탄 장비(wfx 8번 · 방장 판에서 터져 누구든 쓰러짐) · 모든 장비가 판 시작에 쿨타임부터 — 7 과 섞이면
##     예전 방장은 폭탄을 모르고 예전 동료는 폭탄 그림을 빔으로 그린다.
## 9 = 2026-12-21 째깍 폭탄 밸런스(2~4단계 3×3 9칸 · 단계별 쿨타임 16~10초 · 판 시작 16초) — 8 과 섞이면 같은 폭탄의 터지는
##     칸이 기기마다 다르다(1.0.4 (25) 는 8).
## 10 = 2026-12-22 째깍 폭탄 쿨타임 16·14·14·14초 — 9(모바일 웹)와 섞이면 손님 쿨타임이 방장 값과 다르다.
## 11 = 2026-12-28 방해 블록에 닿은 폭탄·장비에 맞은 폭탄은 곧바로 터진다 — 10 과 섞이면 방장이 누구냐에 따라
##     폭탄이 부서지기도 터지기도 한다.
## 12 = 2026-12-28 빔이 째깍 폭탄도 곧바로 터뜨리고, 폭탄(떨어지는 것·째깍)이 냥이를 막는다 — 11 과 섞이면
##     방장과 손님이 폭탄 자리를 다르게 지나간다.
const PROTO := 12


## 서버 판 정보 → 협동 판 설정 (2026-12-10). **자리 순서 그대로** — 사람은 서버가 준 자리 0..h-1, 빈자리는 그 뒤
## AI(이름·냥이는 판 씨앗으로 정해 모두가 같다). 판 동기화가 자리 번호로 냥이를 맞추므로 모두가 같은 순서여야 한다.
## info = {"match", "seed", "seat", "ids", "names", "cats", "trophies", "ai"}
static func online_setup(info: Dictionary) -> Dictionary:
	var seat := int(info.get("seat", 0))
	var ids: Array = Array(info.get("ids", []))
	var names: Array = Array(info.get("names", []))
	var cats: Array = Array(info.get("cats", []))
	var gears: Array = Array(info.get("gears", [])) if info.get("gears") is Array else []  # 예전 서버·앱 = 없음 → 맨손
	var trs: Array = Array(info.get("trophies", []))
	var sd := int(info.get("seed", 1))
	var players: Array = []
	var taken: Array = []
	for s in ids.size():
		var c := str(cats[s]) if s < cats.size() else "cream"
		if s == seat:
			c = GameState.selected_cat
		elif not GameState.has_cat(c):
			c = "cream"
		taken.append(c)
		var nick := str(names[s]) if s < names.size() else ""
		if s == seat:
			nick = GameState.nickname
		var gear := Weapons.my_gear() if s == seat else str(gears[s] if s < gears.size() and gears[s] != null else "")
		players.append({"id": str(ids[s]), "nick": nick, "cat": c, "gear": gear,
				"trophy": int(trs[s]) if s < trs.size() else 1000, "ai": false, "me": s == seat})
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919 + 23
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if not (str(c.id) in taken):
			pool.append(str(c.id))
	var ai_t: Array = Array(info.get("ai", []))
	for k in range(ids.size(), PLAYERS):
		var c := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var t := int(ai_t[k - ids.size()]) if k - ids.size() < ai_t.size() else 1000
		players.append({"id": "ai%d" % k, "nick": TranslationServer.translate("BATTLE_AI_NICK").format(
				{"n": rng.randi_range(10, 99)}), "cat": c, "trophy": t, "ai": true, "me": false,
				"gear": bot_gear("%d/%d" % [sd, k], t)})  # 이름·냥이 rng 를 건드리지 않게 따로 뽑는다
	return {"seed": sd, "players": players,
			"net": {"match": str(info.get("match", "")), "seat": seat, "ids": ids}}


## AI 장비 (2026-12-14, Weapons.bot_gear) — 판 rng 와 따로 key 로 씨앗을 만든다. 예전 앱과 같은 판에서도 AI 이름·
## 냥이 뽑기 순서가 그대로이고, 같은 key 면 모든 기기가 같은 장비를 본다.
static func bot_gear(key: String, trophy: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	return Weapons.bot_gear(rng, trophy)


# --- AI 실력 (2026-12-11 원더 "골드까지 왔는데 너무 쉽다 · 초반엔 AI 가 점수 밸런스를 잡아 줘야") — docs/systems/coop_ai.md ---
## 판 평균 트로피(혼자 판 = 내 트로피) → AI 실력 0~1. 점 사이는 곧게 잇는다 (제안값).
## 실력은 머리(coop_cat.gd _tune: 생각 간격·실수·위험 알아채기·오를 곳 고르기)와 버팀(AI_SAVES)을 함께 움직인다.
const AI_SKILL_CURVE := [[800, 0.15], [1000, 0.3], [1200, 0.45], [1600, 0.75], [2000, 0.9], [2400, 1.0]]
const AI_SPREAD := 0.06  # 자리마다 실력을 이만큼 흔든다 (넷이 똑같이 움직이지 않게)


static func ai_skill(avg_trophy: float) -> float:
	var c: Array = AI_SKILL_CURVE
	if avg_trophy <= float(c[0][0]):
		return float(c[0][1])
	for i in range(1, c.size()):
		if avg_trophy <= float(c[i][0]):
			var t := (avg_trophy - float(c[i - 1][0])) / (float(c[i][0]) - float(c[i - 1][0]))
			return lerpf(float(c[i - 1][1]), float(c[i][1]), t)
	return float(c[-1][1])


## 버팀 (숨은 목숨) — 우물은 운이 커서 머리만으로는 실력 차가 덜 난다. 실력이 높은 AI 는 쓰러질 일을
## 판마다 몇 번 버틴다: 깔리면 비켜 서고 용암에 닿으면 위로 튀어 오르며, 그 뒤 AI_SHIELD 초 동안 다시 쓰러지지 않는다
## (깜빡이지 않는다). 사람 냥이는 버팀이 없다. 끄려면 AI_SAVES_ON = false.
## 2026-12-18 원더 "AI 버팀있으면 안돼 수정해줘" → 끔. AI 도 깔리거나 용암에 닿으면 사람처럼 바로 쓰러진다.
const AI_SAVES_ON := false
const AI_SAVES_FROM := 0.35  # 이 실력부터 버팀이 생긴다
const AI_SAVES_PER := 5.0  # 실력 0.1 마다 버팀 0.5번 (끝수는 확률)
const AI_SHIELD := 1.0  # 버틴 뒤 다시 쓰러지지 않는 시간 (초)


static func ai_saves(skill: float, rng: RandomNumberGenerator) -> int:
	if not AI_SAVES_ON:
		return 0
	var x := maxf(skill - AI_SAVES_FROM, 0.0) * AI_SAVES_PER
	return int(x) + (1 if rng.randf() < x - floorf(x) else 0)
