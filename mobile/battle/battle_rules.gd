extends RefCounted
## 냥이 대전(4인) 규칙 수치와 계산 — docs/systems/battle.md.
## 화면·네트워크와 무관한 순수 계산만 둔다(테스트가 바로 부른다). class_name 없음 — preload.

const PLAYERS := 4
## 판 규칙 버전 — 판 규칙(층수 셈 등)이 바뀌면 올린다. 연결되면 서로 "hi" 로 확인하고,
## 다른 버전과는 판을 하지 않는다(battle_online). 1 = 2026-12-05 첫 운영, 2 = 줄 지우기 = 층 오르기,
## 3 = 2026-12-06 스테이지 우물(닫힌 10×20 · 방해 줄은 바닥에서 밀어 올림 · 스트림 "f" = 지운 줄 수),
## 4 = 2026-12-09 무한의 계단 우물(용암 · "f" = 층수),
## 5 = 2026-12-09 방해 = 뿌요뿌요식 방해 막대(층을 오르면 다른 모든 사람에게 가로 한 줄 막대가 떨어진다),
## 6 = 2026-12-09 막대 칸이 하나씩 떨어져 쌓인다 · 피할 빈 칸이 판 시간에 따라 줄어든다,
## 7 = 2026-12-10 부활 1번(스트림 "down"·"rv"),
## 8 = 2026-12-10 부활 없앰(REVIVES 0 — 7 과 섞이면 한쪽만 부활하므로 올렸다),
## 9 = 2026-12-10 판 평균 트로피로 난이도 앞당김(head_floors — 모두 같은 값을 써야 한다).
## 10 = 2026-12-20 장비가 판 시작에 쿨타임부터 · 째깍 폭탄 장비(9 와 섞이면 한쪽만 시작하자마자 장비를 쓴다).
## 11 = 2026-12-21 째깍 폭탄 밸런스(2~4단계 3×3 9칸 · 단계별 쿨타임 16~10초 · 판 시작 16초) — 10(1.0.4 (25))과 섞이면
##     폭탄을 쓰는 횟수가 기기마다 다르다.
## 12 = 2026-12-22 째깍 폭탄 쿨타임 16·14·14·14초 — 11(모바일 웹)과 섞이면 폭탄 쓰는 횟수가 다르다.
## 13 = 2026-12-28 방해 블록에 닿은 폭탄·장비에 맞은 폭탄은 곧바로 터진다(예전엔 장비가 폭탄을 부쉈다) — 12 와 섞이면
##     같은 공격에 한쪽 폭탄만 터진다.
## 14 = 2026-12-28 빔이 째깍 폭탄도 곧바로 터뜨리고, 폭탄(떨어지는 것·째깍)이 냥이를 막는다 — 13 과 섞이면
##     같은 판에서 한쪽 냥이만 폭탄을 뚫고 지나간다.
const PROTO := 14
## 부활 (2026-12-10 원더 "대전모드에 부활 1회 기회를 주도록 해줘") — 한 판에 REVIVES 번, 쓰러지면 REVIVE_WAIT 초 뒤
## 그 자리에서 저절로 일어난다(머리 위 블록·막대·방해 요소를 치우고 용암을 밀어낸다 — escape_board.revive()).
## 기다리는 동안은 탈락이 아니다. 부활을 쓴 뒤 또 쓰러지면 탈락. 2초는 Claude 제안값(협동은 3초).
## 2026-12-10 원더 "대전모드에서 1회 부활은 제거해줘" → 0번: 처음 쓰러지면 바로 탈락. 코드는 스위치로 남긴다(1 이면 되살아난다).
const REVIVES := 0
const REVIVE_WAIT := 2.0
const TIME_LIMIT := INF  # 시간 제한 없음 — 한 명이 남을 때까지 (2026-12-06 원더)
const COUNTDOWN := 3.0  # 판을 열고 3·2·1

## --- 방해: 뿌요뿌요식 방해 막대 (2026-12-09 원더) ---
## 방해 이벤트가 나면 **다른 모든 사람에게** 우물 폭 가로 한 줄 막대가 하늘에서 떨어진다.
## 2026-12-09 원더 개선: 막대는 중간에 부서지지 않고 **칸마다 따로 중력을 받아** 제 열의 블록·바닥까지 떨어져
## 그 자리에 방해 블록(회색, 격자 "G")으로 쌓인다. 막대에는 피할 **빈 칸**(이어진 열)이 있고 판 시간이 갈수록
## 줄어 마지막에는 빈 칸 없이 꽉 찬다(GAP_STEPS). 떨어지는 칸에 냥이가 맞으면 깔려 탈락.
## 살아남는 법: 빈 칸 열로 숨기 · 머리 위에 블록이 있는 곳(처마 밑)에 서기 · 무기 스킬로 떨어지는 칸을 쳐서 부수기.
## 아래 값은 원더 결정("줄 지우기는 방해 이벤트가 아니다", "빈 칸이 점점 줄고 마지막은 꽉") 밖은 Claude 가 잡은 제안값 (battle.md 2절).
## 방해 이벤트 = 층 오르기 — ATK_FLOORS 층마다 막대 CLIMB_SEND 개 (줄로 얻은 층도 센다).
const ATK_FLOORS := 5
const CLIMB_SEND := 1
## 받을 막대가 있으면 내 방해 이벤트가 먼저 그만큼 지운다 (뿌요뿌요의 상쇄), 남는 것만 보낸다.
const BAR_WARN := 2.0  # 막대가 떨어지기 전 경고 (초) — 빈 칸 자리가 보이고 나머지 열이 붉게 깜빡인다
## 떨어지기: 모든 칸이 같은 높이에서 같이 출발해 같은 속도로 빨라지고, 열마다 받칠 것에 닿으면 멈춘다.
const BAR_V0 := 4.0  # 처음 속도 (칸/초)
const BAR_G := 30.0  # 중력 (칸/초²)
const BAR_VMAX := 20.0  # 최고 속도 (칸/초)
## 피할 빈 칸 수 — [판 시간(초)부터, 빈 칸 수]. 마지막 줄 = 0 (꽉 찬 막대).
const GAP_STEPS := [[0.0, 3], [60.0, 2], [120.0, 1], [180.0, 0]]
const BAR_GAP := 1.0  # 받을 막대가 여럿이면 앞 막대가 다 쌓인 뒤 이 간격으로 하나씩 (초)


## 판 시간 t 초에 받는 막대의 빈 칸 수 (판 난이도 앞당김은 부르는 쪽이 t 에 head_time 을 더한다).
static func bar_gaps(t: float) -> int:
	var n := 0
	for st: Array in GAP_STEPS:
		if t >= float(st[0]):
			n = int(st[1])
	return n


## 빈 칸 열 고르기 — 이어진 n 열, 시작 열은 rng. 반환 {열: true}.
static func bar_gap_cols(n: int, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	if n <= 0:
		return out
	var x0 := rng.randi_range(0, 10 - n)
	for x in n:
		out[x0 + x] = true
	return out
## 용암 속도의 바닥 — 층수가 낮아도 판 시간 1초마다 이만큼 층을 오른 것처럼 빨라진다
## (낮은 곳에 머물러 판을 끌지 못하게). 혼자 하는 무한의 계단 곡선(LAVA_CURVE_M)을 그대로 쓴다.
const TIME_FLOORS := 0.2
## 대전 용암은 혼자 하는 곡선의 이 비율 — 블록이 무작위로 떨어지는 판(no_spin)이라 혼자 판보다 느리게
## 출발한다 (AI 판 시뮬레이션으로 잡은 제안값, battle.md 2절).
const LAVA_RATE := 0.6

## 트로피
const TROPHY_START := 1000
## 2026-12-16 2차 원더 "점수 변동량이 너무 커. 반으로 줄이자 +,- 모두 반값으로" — 이긴 몫·진 몫을 모두 절반으로.
const RANK_DELTA := [0, 15.0, 5.0, -5.0, -12.5]  # 1~4위 증감 — 상대 트로피가 나와 같을 때 (= RANK_WIN − RANK_LOSS)
## 상대 트로피 반영 (2026-12-16 원더 "매칭된 유저의 점수를 영향으로"): 순위 몫을 이긴 몫 · 진 몫으로 나눠
## 이긴 몫 × 2(1 − 기대 승률), 진 몫 × 2 × 기대 승률. 기대 승률 = 엘로 1 / (1 + 10^((상대 − 나) / ELO_D)).
## 같은 점수면 기대 0.5 → 배수 1 → RANK_DELTA 그대로. docs/systems/battle.md 4절.
const RANK_WIN := [0, 15.0, 10.0, 5.0, 0.0]  # 이긴 상대 셋 · 둘 · 하나 · 없음
const RANK_LOSS := [0, 0.0, 5.0, 10.0, 12.5]
const ELO_D := 800.0  # 제안값 — 400점 차 = 기대 승률 0.76
const FACTOR_MIN := 0.2  # 배수 하한·상한 (제안값) — 1위는 늘 오르고 4위는 늘 내려간다
const FACTOR_MAX := 1.8
const AI_SHARE := 0.5  # AI 상대 몫은 절반. AI 는 트로피를 보지 않고 나와 같은 점수로 친다(기대 0.5)
## 등급: [번역 키, 시작 점수, 색] — 평민 · 중수 · 고수 · 초인 · 신 (2026-12-12 원더)
const TIERS: Array = [
	["BATTLE_TIER_1", 0, Color("b98a5a")],
	["BATTLE_TIER_2", 1200, Color("4fb83a")],
	["BATTLE_TIER_3", 1600, Color("e0483e")],
	["BATTLE_TIER_4", 2000, Color("2f8bf0")],
	["BATTLE_TIER_5", 2400, Color("f5b400")],
]

## 매칭 (실매칭이 붙으면 쓰는 값 — 지금은 연출만)
const MATCH_RANGE := [100, 200, 400]  # 0~5초 · 5~10초 · (10초부터는 AI 로 채운다 — 마지막 값은 그 순간 한 번 본다)
const MATCH_STEP := 5.0
const MATCH_AI_AFTER := 10.0  # 2026-12-09 원더 "매칭 10초 안에 유저 잡히지 않으면 AI 대전으로 시작" (예전 20초)
const MATCH_FAKE_TIME := 2.4  # 오프라인: 빈자리를 AI로 채우는 연출 시간


## 상쇄 (개수로): 보낼 send 개로 받을 막대 pending 을 먼저 지운다. [남는 대기, 보낼 개수]
static func offset_rows(pending: int, send: int) -> Array:
	if send <= 0:
		return [pending, 0]
	var cut := mini(pending, send)
	return [pending - cut, send - cut]


## 층수 from → to 로 올랐을 때 보낼 막대 수 (ATK_FLOORS 층마다 CLIMB_SEND).
static func climb_send(from_floors: int, to_floors: int) -> int:
	var a := maxi(from_floors, 0) / ATK_FLOORS
	var b := maxi(to_floors, 0) / ATK_FLOORS
	return maxi(b - a, 0) * CLIMB_SEND


## 대전 용암 속도 (px/초) — 혼자 하는 무한의 계단 곡선을 max(층수, 판 시간 × TIME_FLOORS) + head 로 읽는다.
static func lava_speed(floors: int, clock: float, head := 0) -> float:
	var f := maxi(floors, int(clock * TIME_FLOORS)) + head
	return EscapeBoard.lava_curve_speed(EscapeBoard.LAVA_CURVE_M, f) * LAVA_RATE


## --- 판 난이도 앞당김 (2026-12-10 원더 "4인 유저들의 평균 점수를 기준으로 게임 난이도가 자동 조절") ---
## 판 참가자(사람·AI 모두, 대전·협동 같은 식)의 평균 트로피가 높을수록 판이 이미 몇 층 오른 것처럼 출발한다.
## 앞당긴 층(head)만큼 용암·폭탄·방해 요소(가시·번개·불덩이) 곡선을 더 높은 층으로 읽고, 판 시간 곡선(블록 간격·
## 방해 막대 빈 칸)은 head × HEAD_SEC 초 지난 것처럼 읽는다. 화면 층수·기록·트로피 계산은 그대로.
## 값은 Claude 제안값 — docs/systems/match_difficulty.md.
const HEAD_FROM := 1000.0  # 이 평균 이하는 앞당김 없음 (첫 트로피 TROPHY_START)
const HEAD_PER := 60.0  # 평균이 이만큼 오를 때마다 1층
const HEAD_MAX := 25  # 최대 앞당김 (평균 2500)
const HEAD_SEC := EscapeBoard.DIFF_HEAD_SEC  # 앞당긴 1층 = 판 시간 5초


## 판 참가자 평균 트로피. players = setup 의 players ([{"trophy"...}]); 트로피가 없는 자리는 fallback.
static func avg_trophy(players: Array, fallback := float(TROPHY_START)) -> float:
	if players.is_empty():
		return fallback
	var sum := 0.0
	for p: Dictionary in players:
		sum += float(p.get("trophy", fallback))
	return sum / float(players.size())


## 평균 트로피 → 앞당길 층 수 (1000 이하 0 · 1240 4 · 1600 10 · 2000 17 · 2400 23 · 2500↑ 25).
static func head_floors(avg: float) -> int:
	return clampi(int(round((avg - HEAD_FROM) / HEAD_PER)), 0, HEAD_MAX)


## 앞당긴 층 → 판 시간 (초).
static func head_time(head: int) -> float:
	return float(head) * HEAD_SEC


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


## 등급 그림 파일 이름 (B안 머리 장비, 원더 확정 2026-12-12 — shared/assets/ui/tier_1~5.png, UiKit.tex 로 읽는다).
static func tier_image(index: int) -> String:
	return "tier_%d.png" % (clampi(index, 0, TIERS.size() - 1) + 1)


## 주가 바뀔 때 트로피를 한 등급 내린다 (2026-12-14 원더 승인 — 주간 보상 정산 뒤, battle.md 4.2절).
## 신 → 초인 시작점 · 초인 → 고수 · 고수 → 중수 · 중수 → 평민 시작점(= 첫 트로피 TROPHY_START, 0 이 아니다) ·
## 평민은 그대로. 결과가 지금보다 높아지는 일은 없다(min). 서버 battle_week_drop_to() 와 같은 식이어야 한다.
static func tier_start(index: int) -> int:
	return TROPHY_START if index <= 0 else int(TIERS[clampi(index, 0, TIERS.size() - 1)][1])


static func week_drop(trophy: int) -> int:
	var i := tier_index(trophy)
	if i == 0:
		return trophy
	return mini(trophy, tier_start(i - 1))


## 주 k 번 넘긴 뒤 (쉰 주도 한 번씩 — 제안값). 등급 수만큼 내리면 평민이라 더 돌 필요가 없다.
static func week_drop_n(trophy: int, weeks: int) -> int:
	var t := trophy
	for i in clampi(weeks, 0, TIERS.size()):
		t = week_drop(t)
	return t


## 다음 등급까지 [이번 등급 시작, 다음 등급 시작] (마지막 등급은 다음이 -1).
static func tier_span(trophy: int) -> Array:
	var i := tier_index(trophy)
	var nxt := int(TIERS[i + 1][1]) if i + 1 < TIERS.size() else -1
	return [int(TIERS[i][1]), nxt]


## 트로피 증감. rank 1~4, opp = 상대들의 [트로피, AI인가] 목록. 서버 battle_delta() 와 같은 식.
## 평균 기대 승률 e(AI 는 0.5) → 이긴 몫 × clamp(2(1−e)) − 진 몫 × clamp(2e) → × AI 몫(사람 1 · AI 0.5 의 평균)
## → 평민 감점 절반 → 반올림(0 에서 먼 쪽) → 0 아래 없음.
static func trophy_delta(mine: int, rank: int, opp: Array) -> int:
	if opp.is_empty():
		return 0
	var r := clampi(rank, 1, 4)
	var e := 0.0
	var share := 0.0
	for o: Array in opp:
		var ai := bool(o[1])
		e += 0.5 if ai else expect(mine, int(o[0]))
		share += AI_SHARE if ai else 1.0
	e /= float(opp.size())
	var win_f := clampf(2.0 * (1.0 - e), FACTOR_MIN, FACTOR_MAX)
	var loss_f := clampf(2.0 * e, FACTOR_MIN, FACTOR_MAX)
	var d := (float(RANK_WIN[r]) * win_f - float(RANK_LOSS[r]) * loss_f) * share / float(opp.size())
	if d < 0.0 and tier_index(mine) == 0:
		d /= 2.0
	var out := int(round(d))
	return maxi(out, -mine)


## 엘로 기대 승률 — 트로피 mine 이 other 를 이길 확률 (같으면 0.5).
static func expect(mine: int, other: int) -> float:
	return 1.0 / (1.0 + pow(10.0, float(other - mine) / ELO_D))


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
