extends RefCounted
## 냥이 무기 (2026-12-09 원더) — 표·수치만 담는다. class_name 없음, preload 로 쓴다.
## 규칙·근거: docs/systems/weapons.md
##
## 원더가 정한 것 (2026-12-09 세부안): 무기 3종 · 쿨타임 10초 · 스킬로 블록 파괴 · 뽑기로 얻고 업그레이드 ·
## 한 번에 1개만 장착 · 냥이가 무기를 들고 있다.
##   직선(총기): 냥이 위로 발사체, 한 발에 블록 1칸 — 업그레이드로 발사체 최대 4개
##   부채꼴(총기): 부채꼴로 퍼지는 발사체 — 업그레이드로 2발 ~ 5발
##   근접: 짧은 부채꼴 영역의 블록을 모두 — 업그레이드로 길어지고 각도가 넓어진다
## 그래서 단계는 4개다(직선 1~4발 · 부채꼴 2~5발과 맞춘다).
## 나머지(이름·사거리·근접 길이·각도·모으는 수·뽑기 값·확률)는 작업자 제안값이다 — 바꾸면 문서도 같이 고친다.

## 무기 id 순서 = 화면 순서.
const IDS: Array[String] = ["claw", "yarn", "paw"]

## 모든 무기 같은 쿨타임 (초) — 원더 지정. 판이 시작될 때는 바로 쓸 수 있다.
const COOLDOWN := 10.0

## 단계 1~4. 단계마다 새로 모아야 하는 개수 [얻음(1단계), 2, 3, 4단계] — 냥이 모으기처럼
## 같은 무기가 또 나오면 저절로 오른다. 만렙 = 1 + 4 + 10 + 25 = 40개.
const LV_COPIES: Array[int] = [1, 4, 10, 25]
const LV_MAX := 4

## 무기 뽑기 — 골드. 만렙 무기는 빠지고 남은 무기끼리 균등.
const GACHA_PRICE := 100
const GACHA_BULK := 10
const GACHA_BULK_PRICE := 900

## 단계별 수치 (index = 단계 - 1).
##   claw 직선: 냥이 위로 shots 발을 잇달아 쏜다. 한 발에 블록 1칸 — 앞 발이 부순 칸 다음 칸을
##        다음 발이 맞혀서 위로 shots 칸까지 뚫린다. range = 사거리(칸).
##   yarn 부채꼴: 바로 위를 가운데로 rays 발이 spread 도 안에 고르게 퍼진다. 한 발에 블록 1칸, range = 사거리(칸).
##   paw 근접: 바라보는 쪽에서 PAW_TILT 도 위를 가운데로, 반지름 reach(칸 × 10) · 펼친 각도 arc(도)의
##        부채꼴 안의 블록을 모두.
const STATS := {
	"claw": {"shots": [1, 2, 3, 4], "range": [10, 10, 10, 10]},
	"yarn": {"rays": [2, 3, 4, 5], "spread": [40, 60, 75, 90], "range": [5, 5, 6, 6]},
	"paw": {"reach": [17, 21, 25, 30], "arc": [70, 95, 120, 150]},
}
## 근접 부채꼴 가운데 = 바라보는 쪽에서 이만큼 위 (도). 넓어질수록 머리 위까지 덮는다.
const PAW_TILT := 30.0
## 직선 연사 간격 (초) — 한 발씩 잇달아 나가는 것이 보이게.
const SHOT_GAP := 0.07

## 이름·설명 번역 키, 그림 (shared/assets/ui/)
const NAME_KEY := {"claw": "WPN_CLAW", "yarn": "WPN_YARN", "paw": "WPN_PAW"}
const KIND_KEY := {"claw": "WPN_KIND_LINE", "yarn": "WPN_KIND_FAN", "paw": "WPN_KIND_MELEE"}
const ICON := {"claw": "wpn_claw.png", "yarn": "wpn_yarn.png", "paw": "wpn_paw.png"}
## 리플레이·연출 기록에 쓰는 번호
const CODE := {"claw": 0, "yarn": 1, "paw": 2}

## 발사체 속도 (px/s, 보드 좌표). 블록은 발사체가 닿는 시각에 부서진다.
const SHOT_SPEED := 1500.0


static func stat(id: String, key: String, lv: int) -> int:
	var row: Array = (STATS.get(id, {}) as Dictionary).get(key, [0])
	return int(row[clampi(lv - 1, 0, row.size() - 1)])


## 모은 개수 → 단계 (0 = 없음).
static func level_of(count: int) -> int:
	var left := count
	var lv := 0
	for need in LV_COPIES:
		if left < need:
			break
		left -= need
		lv += 1
	return lv


static func copies_max() -> int:
	var t := 0
	for n in LV_COPIES:
		t += n
	return t


## 이번 단계에서 모은 수 / 다음 단계에 필요한 수 (만렙이면 [0, 0]).
static func progress(count: int) -> Array:
	var lv := level_of(count)
	if lv >= LV_MAX:
		return [0, 0]
	var have := count
	for i in lv:
		have -= LV_COPIES[i]
	return [have, LV_COPIES[lv]]


## n장 값 — 10장 묶음은 묶음값, 나머지는 낱장값.
static func price(n: int) -> int:
	return (n / GACHA_BULK) * GACHA_BULK_PRICE + (n % GACHA_BULK) * GACHA_PRICE


## 단계 효과 한 줄 (설명 카드용) — 번역 키 WPN_FX_<id> 에 숫자를 넣는다.
static func effect_text(id: String, lv: int) -> String:
	lv = maxi(lv, 1)
	match id:
		"claw":
			return TranslationServer.translate("WPN_FX_CLAW") % [stat(id, "shots", lv)]
		"yarn":
			return TranslationServer.translate("WPN_FX_YARN") % [stat(id, "rays", lv)]
		"paw":
			return TranslationServer.translate("WPN_FX_PAW") % [snappedf(stat(id, "reach", lv) / 10.0, 0.1), stat(id, "arc", lv)]
	return ""
