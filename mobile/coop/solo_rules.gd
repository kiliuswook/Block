extends RefCounted
## 싱글 무한모드 값 (2026-12-12 원더 "연습모드를 싱글모드 개념으로 변경 · 싱글 무한모드로 변경 · 최고 층수 랭크 적용") —
## docs/systems/solo_endless.md. 서바이벌 우물을 혼자 오르며, 층이 오를수록 빨라지고 쓰러지면 끝난다. 소량 보상은 solo_reward.gd.
## 숫자는 모두 Claude 제안값. class_name 없음 — preload.

## 쓰러진 뒤 [다시 살아나기] 를 여는가. 끄면 쓰러지는 순간 판이 끝난다. 켜도 순위에는 처음 쓰러질 때까지의 층만 올린다.
static var revive := false

## [층, 값] — 점 사이는 곧게 잇고 마지막 점 뒤로는 그 값 그대로 (용암만 마지막 기울기로 계속 오른다)
const GAP := [[0, 3.2], [30, 2.4], [60, 1.8], [100, 1.3], [150, 0.9], [200, 0.8]]  # 블록 간격 (초)
const FALL := [[0, 0.45], [50, 0.3], [100, 0.22], [150, 0.16], [200, 0.12]]  # 한 칸 낙하 (초)
const LAVA := [[0, 3.0], [30, 8.0], [60, 15.0], [100, 24.0], [150, 34.0], [200, 45.0]]  # 용암 (px/초)
const HAZ_EVERY := [[0, 22.0], [30, 18.0], [50, 13.0], [100, 9.0], [150, 5.0], [200, 4.0]]  # 방해 요소 간격 (초)
const JAM_GAPS := [[0, 6], [20, 5], [35, 4], [60, 3], [110, 2], [150, 1]]  # 방해 막대의 빈 칸 (이 층부터) — 꽉 찬 막대는 없다

## 방해 요소: 첫 바퀴는 이 순서로 하나씩 겪어 보고, 그다음부터는 무작위.
const HAZ := ["jam", "bomb", "spike", "bolt", "fire"]
const HAZ_FIRST := 25.0  # 첫 방해 요소까지 (초)
const HAZ_OVERLAP_FLOOR := 100  # 이 층 아래에서는 앞의 것이 사라져야 다음 것이 나온다
const HAZ_REST := 5.0  # 되살아난 뒤 다음 방해 요소까지 적어도 (초)
const DOWN_WAIT := 0.9  # 쓰러진 모습을 보여 준 뒤 창까지 (초)


static func at(curve: Array, f: int) -> float:
	for i in range(1, curve.size()):
		if f <= int(curve[i][0]):
			var a: Array = curve[i - 1]
			var b: Array = curve[i]
			return lerpf(float(a[1]), float(b[1]), clampf(float(f - int(a[0])) / float(int(b[0]) - int(a[0])), 0.0, 1.0))
	return float(curve[-1][1])


static func jam_gaps(f: int) -> int:
	var n := int(JAM_GAPS[0][1])
	for st: Array in JAM_GAPS:
		if f >= int(st[0]):
			n = int(st[1])
	return n


## 판 설정 — 나 하나 (Engine 메타 coop_setup).
static func setup() -> Dictionary:
	return {"solo": true, "seed": randi_range(1, 1 << 30), "players": [
			{"nick": GameState.nickname, "cat": GameState.selected_cat, "ai": false, "me": true}]}
