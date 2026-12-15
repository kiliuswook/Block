extends RefCounted
## 상점 주간 패키지 (2026-12-10 원더) — 표·주 계산만 담는다. class_name 없음, preload 로 쓴다.
## 규칙·근거: docs/systems/package.md
## ⚠ 2026-12-21(주 2972)부터는 2주 단위 서비스 표(service_plan.gd)가 패키지 냥이·장비를 정한다 — 여기 CATS·GEARS·cat_at·gear_at 는
## 그 전 주(1주 단위)에만 쓴다. 값·카드 수·구매 횟수(BUY_MAX·CARDS)는 그대로 여기.
##
## 원더가 정한 것: 캐릭터·장비 패키지를 판다 · 패키지는 주 단위로 바뀐다 · 한 패키지는 최대 3번까지 사고,
## 3번 사면 최대 등급이 된다 · 패키지에서 파는 캐릭터·장비는 다른 경로(뽑기·보상·업적)로 얻을 수 없다.
## 나머지(대상·가격·덤·교체 시점·단계 오르는 법)는 작업자 제안값이다 — 바꾸면 문서도 같이 고친다.

## 패키지 전용 냥이 — 첫 출시에서 미뤄 둔 3순위 4종(코스모·음메·버섯·별지기). 주마다 하나씩 차례로.
## 이 냥이들은 CustomCat.PACKAGE_CHARS 로 미출시 목록에서 빠지고, 뽑기·픽업·선택 뽑기 풀에서 늘 빠진다.
const CATS: Array[String] = ["space", "cow", "mushroom", "astronomer"]
## 장비 패키지 대상 — 갈고리·드릴·수류탄.
const GEARS: Array[String] = ["hook", "drill", "nade"]
## 패키지 장비를 패키지로만 얻게 하는가. 2026-12-10 밤 원더 "장비뽑기에 모든 장비아이템이 포함되도록" →
## false: 장비 뽑기에 6종이 다 나오고, 장비 패키지는 이번 주 장비를 빨리 올리는 상품이 된다.
## (냥이 패키지는 그대로 패키지 전용이다.)
const GEAR_ONLY := false

## CATS[0]·GEARS[0] 이 패키지인 주 (Ranks.week_id(), 2026-12-07 월요일 주 — 패키지를 넣은 주).
const ANCHOR_WEEK := 2970

## 한 대상(냥이 하나·장비 하나)을 살 수 있는 횟수. 3번째에 최대 등급이 된다.
const BUY_MAX := 3

## 스토어 상품 id (소모성) — 회차마다 값이 달라 회차별 상품이다 (2026-12-15 원더 "냥이보다 장비가 더 비싸야지,
## 전체적으로 가격도 내려줘" → 계단식 값, Bm.PRODUCTS). 무엇을 주는지는 산 기간의 패키지가 정한다.
const SKUS_CAT: Array[String] = ["pkg_cat_1", "pkg_cat_2", "pkg_cat_3"]
const SKUS_GEAR: Array[String] = ["pkg_gear_1", "pkg_gear_2", "pkg_gear_3"]
## 예전 한 값 상품 id — 스토어에 올린 적 없지만 남은 결제 복구용으로 종류만 알아본다.
const SKU_CAT := "pkg_cat"
const SKU_GEAR := "pkg_gear"
const KIND_CAT := "cat"
const KIND_GEAR := "gear"


static func cat_at(week: int) -> String:
	return CATS[posmod(week - ANCHOR_WEEK, CATS.size())]


static func gear_at(week: int) -> String:
	return GEARS[posmod(week - ANCHOR_WEEK, GEARS.size())]


static func kind_of(sku: String) -> String:
	if sku == SKU_CAT or sku in SKUS_CAT:
		return KIND_CAT
	if sku == SKU_GEAR or sku in SKUS_GEAR:
		return KIND_GEAR
	return ""


## 상품의 회차 (1~3, 예전 한 값 상품은 0).
static func step_of(sku: String) -> int:
	var i := SKUS_CAT.find(sku)
	if i < 0:
		i = SKUS_GEAR.find(sku)
	return i + 1


## 그 종류 n회차(1~3) 상품 id.
static func sku_of(kind: String, step := 1) -> String:
	var list := SKUS_CAT if kind == KIND_CAT else SKUS_GEAR
	return list[clampi(step, 1, list.size()) - 1]


## 한 번 살 때 주는 카드 장수 — 1번째 11장, 2번째 40장, 3번째 100장 (2026-12-10 밤 원더 "카드를 몇 장 주는지
## 표시, 이미 모은 카드가 있을 수 있으니 단순히 2단계라고 하면 안 된다"). 합 151장 = 0장에서 최대 단계에 필요한 수
## (냥이 GRADE_COPIES·장비 LV_COPIES 모두 1·10·40·100) — 그래서 3번 사면 늘 최대 단계가 된다.
## 이미 모은 카드가 있으면 그만큼 일찍 최대에 닿고, 최대를 넘는 카드는 주지 않는다.
const CARDS: Array[int] = [11, 40, 100]


## 산 횟수 n(1~3)째에 주는 카드 장수.
static func cards_at(buys_after: int) -> int:
	return CARDS[clampi(buys_after, 1, CARDS.size()) - 1]


## 처음 n번 산 카드 합계 (게임 초기화 뒤 되돌려 줄 몫).
static func cards_total(buys: int) -> int:
	var t := 0
	for i in clampi(buys, 0, CARDS.size()):
		t += CARDS[i]
	return t
