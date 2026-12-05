extends RefCounted
## 냥이 대전(4인) 규칙 수치와 계산 — docs/systems/battle.md.
## 화면·네트워크와 무관한 순수 계산만 둔다(테스트가 바로 부른다). class_name 없음 — preload.

const PLAYERS := 4
## 판 규칙 버전 — 판 규칙(층수 셈 등)이 바뀌면 올린다. 연결되면 서로 "hi" 로 확인하고,
## 다른 버전과는 판을 하지 않는다(battle_online). 1 = 2026-12-05 첫 운영, 2 = 줄 지우기 = 층 오르기.
const PROTO := 2
const TIME_LIMIT := 240.0  # 4분 — 끝나면 층수 순
const COUNTDOWN := 3.0  # 판을 열고 3·2·1

## 지운 줄 수 → 보내는 방해 줄 — 지운 만큼 그대로 ("1줄부터 공격", 원더 결정 2026-12-05).
## 받을 줄이 있으면 먼저 그만큼 지우고 남는 만큼 보낸다(offset).
const SEND := [0, 1, 2, 3, 4]
const RISE_MAX := 8  # 한 번에 올라오는 최대 줄 수 (나머지는 다음 블록 차례)
## 방해 줄이 냥이 발밑에서 이보다 멀리 아래에는 올라오지 않는다 — 높이 오른 냥이도
## 받은 줄이 화면 아래에서 차오르는 게 보이게 (무한의 계단 용암의 LAVA_MAX_GAP 자리).
const RISE_GAP := 7

## 트로피
const TROPHY_START := 1000
const RANK_DELTA := [0, 30, 10, -10, -25]  # 1~4위 기본 증감
const ADJ_DIV := 25.0  # 보정 = (상대 평균 − 내 점수) ÷ 25
const ADJ_MAX := 10
const AI_SHARE := 0.5  # AI 상대 몫은 절반
## 등급: [번역 키, 시작 점수, 메달 색]
const TIERS: Array = [
	["BATTLE_TIER_1", 0, Color("c98a55")],
	["BATTLE_TIER_2", 1200, Color("cfd8e3")],
	["BATTLE_TIER_3", 1600, Color("f5b400")],
	["BATTLE_TIER_4", 2000, Color("5cc4ea")],
	["BATTLE_TIER_5", 2400, Color("9b5de5")],
]

## 매칭 (실매칭이 붙으면 쓰는 값 — 지금은 연출만)
const MATCH_RANGE := [100, 200, 400]  # 0~5초 · 5~10초 · 10~20초
const MATCH_STEP := 5.0
const MATCH_AI_AFTER := 20.0
const MATCH_FAKE_TIME := 2.4  # 오프라인: 빈자리를 AI로 채우는 연출 시간


## 지운 줄 n → 보낼 줄.
static func lines_to_send(cleared: int) -> int:
	return int(SEND[clampi(cleared, 0, SEND.size() - 1)])


## 상쇄: 받을 줄 pending 이 있을 때 cleared 줄을 지웠다. [남는 대기 줄, 보낼 줄]
static func offset(pending: int, cleared: int) -> Array:
	if cleared <= 0:
		return [pending, 0]
	var send := lines_to_send(cleared)
	var cut := mini(pending, send)
	return [pending - cut, send - cut]


static func tier_index(trophy: int) -> int:
	var i := 0
	for k in TIERS.size():
		if trophy >= int(TIERS[k][1]):
			i = k
	return i


static func tier_key(trophy: int) -> String:
	return str(TIERS[tier_index(trophy)][0])


static func tier_color(trophy: int) -> Color:
	return TIERS[tier_index(trophy)][2]


## 등급 그림 파일 이름 (A안 트로피 컵, 원더 확정 2026-12-05 — shared/assets/ui/tier_1~5.png, UiKit.tex 로 읽는다).
static func tier_image(index: int) -> String:
	return "tier_%d.png" % (clampi(index, 0, TIERS.size() - 1) + 1)


## 다음 등급까지 [이번 등급 시작, 다음 등급 시작] (마지막 등급은 다음이 -1).
static func tier_span(trophy: int) -> Array:
	var i := tier_index(trophy)
	var nxt := int(TIERS[i + 1][1]) if i + 1 < TIERS.size() else -1
	return [int(TIERS[i][1]), nxt]


## 트로피 증감. rank 1~4, opp = 상대들의 [트로피, AI인가] 목록.
## 기본 + 보정(상대 평균 − 내 점수)/25 (±10) → AI 상대 몫은 절반 → 브론즈 감점 절반 → 0 아래 없음.
static func trophy_delta(mine: int, rank: int, opp: Array) -> int:
	var base := int(RANK_DELTA[clampi(rank, 1, 4)])
	var sum := 0.0
	var share := 0.0
	for o: Array in opp:
		sum += float(o[0])
		share += AI_SHARE if bool(o[1]) else 1.0
	var avg := sum / maxf(1.0, float(opp.size()))
	var adj := clampf((avg - float(mine)) / ADJ_DIV, -ADJ_MAX, ADJ_MAX)
	var d := (float(base) + adj) * share / maxf(1.0, float(opp.size()))
	if d < 0.0 and tier_index(mine) == 0:
		d /= 2.0
	var out := int(round(d))
	return maxi(out, -mine)


## AI 실력 0~1 — 판 평균 트로피에 맞춘다 (1000 → 0.35, 2000 → 0.75, 2400 → 0.91).
static func ai_skill(avg_trophy: float) -> float:
	return clampf(0.35 + (avg_trophy - 1000.0) / 2500.0, 0.15, 0.95)


## AI가 블록 차례에 생각하는 시간(초) — 실력이 높을수록 짧다. 턴 제한 시간은 넘지 않는다.
static func ai_think(skill: float, limit: float, r: float) -> float:
	return minf(lerpf(2.6, 0.7, skill) + r * 0.6, limit - 0.15)


## AI가 가장 좋은 자리를 고르는 확률.
static func ai_best_chance(skill: float) -> float:
	return lerpf(0.35, 0.95, skill)


## 블록 하나마다 큰 실수(냥이 머리 위로 블록을 떨어뜨림)를 할 확률.
static func ai_blunder(skill: float) -> float:
	return pow(1.0 - skill, 2.0) * 0.01


## "m:ss"
static func clock(sec: float) -> String:
	var s := maxi(int(ceil(sec)), 0)
	return "%d:%02d" % [s / 60, s % 60]
