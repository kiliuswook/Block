extends RefCounted
## 2주 단위 캐릭터 서비스 (2026-12-14 원더) — 표·기간 계산만 담는다. class_name 없음, preload 로 쓴다.
## 규칙·근거: docs/systems/service_plan.md · 운영툴 서비스 탭(tools/admin_web/index.html SVC)과 값이 같아야 한다.
##
## 원더가 정한 것: 모든 로테이션은 2주 단위(멀티 순위 보상도) · 뽑기 냥이는 그룹 안에서 주기적으로 로테이션 ·
## 신규 냥이는 2주마다 하나 — 첫 2주 패키지 판매 → 다음 2주 멀티 보상 카드 → 그 뒤 뽑기 그룹.
## 나머지(시작 주·신규 순서·옛 냥이 정리·뽑기 8마리/4마리·장비 패키지 차례)는 작업자 제안값이다.
##
## "주 번호"(Ranks.week_id())는 START_WEEK 부터 **기간 첫 주 번호**가 된다(2972, 2974, 2976 …) —
## 랭킹·정산·보상 상한이 모두 이 번호를 열쇠로 쓰므로 그대로 2주 단위가 된다. 서버 public.week_id() 도 같은 계산.

const WEEK_ANCHOR := 313200  # 월요일 1970-01-05 00:00 KST (Ranks.WEEK_ANCHOR 와 같다)
const WEEK_LEN := 604800
## 이 주부터 2주 단위 (2026-12-14 월요일 — 원더 "월요일부터 바뀐걸로 치고 적용"). 그 전 주는 예전 1주 단위.
const START_WEEK := 2971
const PERIOD_WEEKS := 2

## 첫 기간(12/14~12/27, k=0)은 그 주에 이미 나와 있던 구성(음메 패키지·드라큘 보상·예전 뽑기 8마리)을 2주로 늘린 것이다.
## 파이프라인은 둘째 기간(12/28~, k=1)부터: j = k-1 번째로 NEW_CATS[j] 가 패키지, 다음 기간 멀티 보상, 그다음부터 뽑기.
const FIRST_PKG_CAT := "cow"
const FIRST_PKG_GEAR := "drill"
const FIRST_REWARD := "vampire"
const FIRST_GACHA: Array[String] = ["wizard", "ninja", "gray", "sleepy", "gardener", "pirate", "knight", "detective"]
## 신규 냥이 차례 — 2순위 26종, 번호 순서(제안값). 파이프라인 j번째 기간(0부터)에 NEW_CATS[j] 가 패키지,
## j+1 기간에 멀티 보상 카드, j+2 기간부터 뽑기 그룹. 그림이 빌드에 있어야 하므로 패키지 기간 전에
## CustomCat.LATER_CHARS 에서 빼고 tools/build_excludes.py 를 다시 돌린다(build_size.md 3절).
const NEW_CATS: Array[String] = ["baker", "strawberry", "summer", "rainy", "postal", "bee", "firefighter",
		"diver", "birthday", "photographer", "explorer", "snowman", "conductor", "cowboy", "icecream", "tennis",
		"butter_popcorn", "caramel_popcorn", "usher", "moviegoer", "carpenter", "lemonade", "potter", "aviator",
		"cherry_pudding", "barista"]
## 전환 정리: 첫 기간 패키지였던 음메는 흐름대로 첫 기간 멀티 보상 → 다음 기간 뽑기.
const CARRY_REWARD := "cow"
## 전환 정리: 남은 패키지 냥이 3종 + 예전 대전 보상 냥이 4종은 첫 기간부터 뽑기 그룹.
const CARRY_GACHA: Array[String] = ["space", "mushroom", "astronomer", "rockstar", "mummy", "vampire", "onsen"]
## 전환 전 뽑기 차례(GameState.pickup_rotation(2971), 씨앗 20261203으로 섞은 16종) — 그룹의 앞부분.
const GACHA_BASE: Array[String] = ["gardener", "pirate", "knight", "detective", "acorn_fairy", "cream", "black",
		"cheese", "cinema_clerk", "robot", "prince", "painter", "wizard", "ninja", "gray", "sleepy"]
## 한 기간에 뽑기에 나오는 수 · 기간마다 바뀌는 수.
const GACHA_SIZE := 8
const GACHA_STEP := 4
## 장비 패키지 차례 (예전 packages.gd GEARS 와 같다) — 기간마다 하나, 첫 기간은 수류탄(예전 차례를 잇는다).
const GEARS: Array[String] = ["hook", "drill", "nade"]
const GEAR_FIRST := 2

const STATUS_HIDDEN := "hidden"  # 아직 안 나온 신규 냥이
const STATUS_PACKAGE := "package"
const STATUS_REWARD := "reward"
const STATUS_GACHA := "gacha"


static func raw_week(unix: int) -> int:
	return int(floor(float(unix - WEEK_ANCHOR) / WEEK_LEN))


## 2주 단위가 켜진 주인가.
static func on(week: int) -> bool:
	return week >= START_WEEK


## 그 주가 속한 기간의 첫 주 번호 (전환 전 주는 그대로).
static func period_of(week: int) -> int:
	if week < START_WEEK:
		return week
	return week - posmod(week - START_WEEK, PERIOD_WEEKS)


## 기간 번호를 n칸 옮긴다 (n<0 이면 앞으로). 전환 앞뒤를 넘나들어도 맞다.
static func shift(week: int, n: int) -> int:
	var w := period_of(week)
	for i in absi(n):
		if n > 0:
			w = w + 1 if w < START_WEEK else w + PERIOD_WEEKS
		else:
			w = w - 1 if w <= START_WEEK else w - PERIOD_WEEKS
	return w


static func prev(week: int) -> int:
	return shift(week, -1)


## 그 기간이 시작하는 유닉스 초 · 끝나는(다음 기간이 시작하는) 유닉스 초.
static func start_unix(week: int) -> int:
	return WEEK_ANCHOR + period_of(week) * WEEK_LEN


static func end_unix(week: int) -> int:
	var w := period_of(week)
	return WEEK_ANCHOR + (w + (PERIOD_WEEKS if on(w) else 1)) * WEEK_LEN


static func length(week: int) -> int:
	return end_unix(week) - start_unix(week)


## 2주 기간 순번 (START_WEEK 기간 = 0). 전환 전이면 -1.  파이프라인 순번은 _j() = index - 1.
static func index(week: int) -> int:
	if not on(week):
		return -1
	return (period_of(week) - START_WEEK) / PERIOD_WEEKS


static func _j(week: int) -> int:
	return index(week) - 1


static func package_cat(week: int) -> String:
	if index(week) == 0:
		return FIRST_PKG_CAT
	var k := _j(week)
	if k < 0:
		return ""
	return NEW_CATS[k] if k < NEW_CATS.size() else ""


static func reward_cat(week: int) -> String:
	if index(week) == 0:
		return FIRST_REWARD
	var k := _j(week)
	if k < 0:
		return ""
	if k == 0:
		return CARRY_REWARD
	if k - 1 < NEW_CATS.size():
		return NEW_CATS[k - 1]
	return NEW_CATS[posmod(k - 1, NEW_CATS.size())]  # 계획이 끝나면 예전 신규 냥이를 돌린다 (그 전에 표를 늘린다)


static func package_gear(week: int) -> String:
	if index(week) == 0:
		return FIRST_PKG_GEAR
	var k := _j(week)
	return GEARS[posmod(GEAR_FIRST + maxi(k, 0), GEARS.size())]


## 그 기간 뽑기 그룹 (차례 순서).
static func gacha_group(week: int) -> Array[String]:
	var k := _j(week)
	var out: Array[String] = []
	if index(week) == 0:
		out.append_array(GACHA_BASE)  # 첫 기간: 예전 뽑기 16종 그대로
		return out
	if k < 0:
		return out
	out.append_array(GACHA_BASE)
	out.append_array(CARRY_GACHA)
	if k >= 1:
		out.append(CARRY_REWARD)
	for i in mini(k - 1, NEW_CATS.size()):
		out.append(NEW_CATS[i])
	return out


## 그 기간에 뽑기 그룹에 막 들어온 냥이 — 첫 기간에는 꼭 뽑기에 나온다.
static func joined(week: int) -> Array[String]:
	var k := _j(week)
	var out: Array[String] = []
	if k == 1:
		out.append(CARRY_REWARD)
	elif k >= 2 and k - 2 < NEW_CATS.size():
		out.append(NEW_CATS[k - 2])
	return out


## 그 기간 캐릭터 뽑기에 나오는 냥이 GACHA_SIZE 마리 — 막 들어온 냥이 + 나머지 그룹을 창처럼 민 차례.
static func gacha_cats(week: int) -> Array[String]:
	var k := _j(week)
	var out: Array[String] = []
	if index(week) == 0:
		out.append_array(FIRST_GACHA)
		return out
	if k < 0:
		return out
	out.append_array(joined(week))
	var rest: Array[String] = []
	for id in gacha_group(week):
		if not id in out:
			rest.append(id)
	if rest.is_empty():
		return out
	var start := posmod(k * GACHA_STEP, rest.size())
	var i := 0
	while out.size() < GACHA_SIZE and i < rest.size():
		out.append(rest[(start + i) % rest.size()])
		i += 1
	return out


## 계획에 든 냥이의 그 기간 처지 ("" = 계획 밖 냥이, 또는 전환 전).
static func status(id: String, week: int) -> String:
	if index(week) < 0:
		return ""
	if index(week) == 0:  # 첫 기간: 예전 구성 그대로
		if id in NEW_CATS:
			return STATUS_HIDDEN
		# 예전 규칙 그대로: 패키지 냥이 4종은 패키지 전용, 대전 보상 냥이 4종은 보상 전용(뽑기에서 빠짐)
		if id in ["space", "cow", "mushroom", "astronomer"]:
			return STATUS_PACKAGE
		if id in ["rockstar", "mummy", "vampire", "onsen"]:
			return STATUS_REWARD
		return STATUS_GACHA if id in GACHA_BASE else ""
	var k := _j(week)
	var i := NEW_CATS.find(id)
	if i >= 0:
		if k < i:
			return STATUS_HIDDEN
		if k == i:
			return STATUS_PACKAGE
		if k == i + 1:
			return STATUS_REWARD
		return STATUS_GACHA
	if id == CARRY_REWARD:
		return STATUS_REWARD if k == 0 else STATUS_GACHA
	if id in CARRY_GACHA or id in GACHA_BASE:
		return STATUS_GACHA
	return ""


## 아직 안 나온 신규 냥이인가 (전환 전에는 신규 냥이 전부).
static func hidden(id: String, week: int) -> bool:
	if not id in NEW_CATS:
		return false
	return not on(week) or status(id, week) == STATUS_HIDDEN
