extends RefCounted
## 상점 주간 패키지 (2026-12-10 원더) — 표·주 계산만 담는다. class_name 없음, preload 로 쓴다.
## 규칙·근거: docs/systems/package.md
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

## 스토어 상품 id (소모성). 무엇을 주는지는 산 주의 패키지가 정한다.
const SKU_CAT := "pkg_cat"
const SKU_GEAR := "pkg_gear"
const KIND_CAT := "cat"
const KIND_GEAR := "gear"


static func cat_at(week: int) -> String:
	return CATS[posmod(week - ANCHOR_WEEK, CATS.size())]


static func gear_at(week: int) -> String:
	return GEARS[posmod(week - ANCHOR_WEEK, GEARS.size())]


static func kind_of(sku: String) -> String:
	return KIND_CAT if sku == SKU_CAT else (KIND_GEAR if sku == SKU_GEAR else "")


static func sku_of(kind: String) -> String:
	return SKU_CAT if kind == KIND_CAT else SKU_GEAR


## 산 횟수 n(1~3)째에 도달하는 단계 — 1번째 2단계, 2번째 3단계, 3번째 4단계(최대).
## 이미 그 단계 이상이면 지금 단계 + 1 (뽑기로 먼저 모아 둔 장비도 살 때마다 한 단계는 오른다).
static func target_grade(buys_after: int, now_grade: int, top: int) -> int:
	return mini(maxi(buys_after + 1, now_grade + 1), top)
