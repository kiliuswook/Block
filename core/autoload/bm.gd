extends Node
## 모바일 BM (autoload `Bm`) — 보상형 광고 · 인앱결제 · VIP의 판정과 지급을 한 곳에서 맡는다.
## 명세는 docs/systems/bm.md. 상태는 GameState(save.json), SDK는 Platform 뒤에 있다.
## 화면은 여기 함수만 부른다. 지급은 await 뒤에도 여기서 하므로 광고를 보는 사이
## 화면이 사라져도 보상이 새지 않는다.

signal changed  # 상한·지갑·구매 상태가 바뀌었다 — 버튼을 다시 그린다

const CustomCat := preload("res://core/scripts/custom_cat.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const BmTest := preload("res://platform/bm_test.gd")
const DevRun := preload("res://platform/dev_run.gd")
const Packages := preload("res://core/scripts/packages.gd")
const CrazyGames := preload("res://platform/crazy_games.gd")

# --- 보상형 광고 자리 ---
const GOLD2X := "gold2x"
const FREE_GACHA := "free_gacha"  # 캐릭터 뽑기 무료 10장 (하루 한 번)
const FREE_GEAR := "free_gear"  # 장비 뽑기 무료 1장 (하루 한 번)
const DAILY_CAN := "daily_can"
const LEVELUP2X := "levelup2x"
const REVIVE := "revive"  # 쓰러졌을 때 부활 — 판마다 한 번(보드가 센다), 하루 상한 없음
const MORE_PLAYS := "more_plays"  # 하루 플레이 횟수를 다 썼을 때 광고로 판 충전 (docs/systems/play_limit.md)
## 매일 무료 뽑기 (2026-12-13 원더 "캐릭터(10회), 장비(1회) 매일 무료뽑기 — 광고 보고 무료, VIP는 광고 없이"):
## 캐릭터 뽑기 FREE_GACHA_N 장 · 장비 뽑기 FREE_GEAR_N 장, 각각 하루 한 번(AD_CAPS). 날짜는 다른 광고 상한과 같은
## 기기 날짜(today()) — 자정에 다시 생긴다. 예전(12-04)의 광고 없는 1장 × 하루 3번 · 30분 텀은 없앴다.
const FREE_GACHA_N := 10
const FREE_GEAR_N := 1
## 자리별 하루 상한 (0 = 없음). VIP도 같다 — 골드 2배만 VIP는 상한 없이 매 판 자동(vip_gold2x).
## MORE_PLAYS 는 여기서 세지 않는다 — 횟수 제한 없음(2026-12-13 원더, play_counts 에 충전 수만 센다).
const AD_CAPS := {GOLD2X: 8, FREE_GACHA: 1, FREE_GEAR: 1, DAILY_CAN: 1, LEVELUP2X: 0, REVIVE: 0,
		MORE_PLAYS: 0}
const GOLD2X_MIN := 50  # 정산 골드(하루 첫 판 2배를 곱하기 전)가 이만큼은 돼야 한다
const DAILY_CANS := 1

# --- 상품 ---
const PACKS: Array[String] = ["cans_10", "cans_55", "cans_120", "cans_260", "cans_700"]
const STARTER := "starter"
const VIP := "vip"
const VIP_FIRST := "vip_first"  # 첫 결제 50% 할인 — 스토어에는 값이 다른 상품으로 따로 올린다
const VIP_DAYS := 30  # 산 날 다음 날부터 30일 (산 날은 덤)
const VIP_DAILY_CANS := 10  # 이용 중에는 상점 `매일 캔`이 광고 없이 이만큼 (보통은 DAILY_CANS)
## krw는 모의 결제의 가격표 — 실제 가격은 스토어(Platform.price_text)가 준다.
const PRODUCTS := {
	"cans_10": {"name": "BM_CANS_10", "krw": 1200, "cans": 10, "bonus": 0},
	"cans_55": {"name": "BM_CANS_55", "krw": 5900, "cans": 50, "bonus": 5},
	"cans_120": {"name": "BM_CANS_120", "krw": 12000, "cans": 100, "bonus": 20},
	"cans_260": {"name": "BM_CANS_260", "krw": 25000, "cans": 200, "bonus": 60},
	"cans_700": {"name": "BM_CANS_700", "krw": 59000, "cans": 500, "bonus": 200},
	STARTER: {"name": "BM_STARTER", "krw": 3300, "cans": 40, "gold": 3000},
	VIP: {"name": "BM_VIP", "krw": 4900, "cans": 50},
	VIP_FIRST: {"name": "BM_VIP", "krw": 2450, "cans": 50},
	# 기간 패키지 (docs/systems/package.md 2절) — 회차마다 카드 11·40·100장 + 덤, 대상마다 3번까지.
	# 2026-12-15 원더 "냥이보다 장비가 더 비싸야지, 전체적으로 가격도 내려줘" → 계단식 (값·덤은 제안값).
	# 냥이 패키지 골드 (2026-12-15 원더 "냥이 패키지에 골드 추가"): 3회 합 4,000 이 냥이 만렙 업그레이드 3,800
	# (GameState.UPGRADE_GOLD)을 덮는다. ⚠ 제안값.
	# 2026-12-18 캔 가격 점검(원더 "추천대로"): 냥이 3차 골드 2,800 → 2,000 (재화만으로 같은 값 캔 꾸러미 55캔을
	# 넘지 않게), 장비 패키지에 캔 10·20·40 (1차가 캔 한 줌과 가성비가 거의 같았다). 표: docs/systems/bm.md 3.1절.
	"pkg_cat_1": {"name": "BM_PKG_CAT", "krw": 1200, "cans": 5, "gold": 600},
	"pkg_cat_2": {"name": "BM_PKG_CAT", "krw": 3300, "cans": 15, "gold": 1400},
	"pkg_cat_3": {"name": "BM_PKG_CAT", "krw": 5900, "cans": 30, "gold": 2000},
	"pkg_gear_1": {"name": "BM_PKG_GEAR", "krw": 2500, "cans": 10, "gold": 1000},
	"pkg_gear_2": {"name": "BM_PKG_GEAR", "krw": 4900, "cans": 20, "gold": 2000},
	"pkg_gear_3": {"name": "BM_PKG_GEAR", "krw": 9900, "cans": 40, "gold": 4000},
}
const STARTER_DAYS := 7
## 스타터 팩 판매 스위치 — 2026-12-25 원더 결정 "스타터팩은 제거": 게임에서 판매를 끈다(상점 · 충전 창에 안 뜬다).
## 이미 산 사람의 지급 · 구매 확인 · 복원 경로는 그대로 둔다. 스토어 상품은 새 빌드 출시 뒤 내린다(docs/systems/bm.md).
const STARTER_ON := false
## 스타터 팩의 라면 세트 — 히든 파츠 A 줄(a01~a03) 전부.
const STARTER_SETS: Array[String] = ["hidden_a01", "hidden_a02", "hidden_a03"]
## 골드 교환 [캔, 골드].
const EXCHANGES := [[10, 800], [50, 4500]]

var debug_day := ""  # 테스트용 — 오늘 날짜를 바꿔 끼운다
var debug_now := -1  # 테스트용 — 지금 시각(유닉스 초)을 바꿔 끼운다
var busy := false  # 광고·결제가 진행 중 (겹쳐 누르기 방지)
var last_package := {}  # 마지막으로 준 패키지 {"id", "grade", "fresh"} — 상점이 결과 문구에 쓴다

# --- 하루 플레이 횟수 (2026-12-07 원더: "일반·무한 각 하루 3번, VIP 무제한, 광고 보면 3회 더, 랭크 무제한") ---
const PLAYS_PER_DAY := 3  # 하루 무료 판 수 (싱글 무한모드 · PC 스테이지·무한)
const PLAYS_PER_DAY_MULTI := 5  # 멀티(냥이 서바이벌) 하루 무료 판 수 (2026-12-13 원더 "멀티는 무료 하루 5판")
const PLAYS_PER_AD := 3  # 광고 한 번에 더해지는 판 수
const PLAY_ADS_PER_DAY := 0  # 하루 광고 충전 상한, 0 = 없음 (2026-12-13 원더 "광고 충전으로 플레이는 무제한으로") — 예전 3
## 모바일 지금 모드 (2026-12-13 원더 "싱글, 멀티 각각 하루에 3판, 모두 소진 후 보상형 광고 시청 후 충전(3판), vip는 무제한").
## GameState.MODE_* 와 겹치지 않는 횟수 전용 번호 — 싱글 무한모드 · 멀티(냥이 서바이벌).
const PLAY_SINGLE := 101
const PLAY_MULTI := 102
## 행동력 (2026-12-14 원더 "싱글, 멀티를 플레이할 수 있는 행동력 시스템") — 모바일 싱글·멀티는 하루 판 수 대신
## 행동력 1개로 한 판. 최대 10개까지 30분에 1개씩 저절로 차고, 그보다 많이 가질 수도 있다(보상·충전).
## 광고·구매는 한 번에 최대치(10)만큼 더한다. VIP 는 개념은 그대로, 차는 속도가 10배(3분에 1개) + 충전이 광고 없이 바로.
## PC 보류 모드(스테이지·무한)는 예전 하루 판 수 그대로. 명세 docs/systems/energy.md.
const ENERGY_MAX := 10  # 저절로 차는 한도
const ENERGY_REGEN_SEC := 1800  # 1개가 차는 시간 (30분)
const ENERGY_VIP_K := 10  # VIP 는 이만큼 빨리 (원더 "VIP는 행동력 충전이 10배 빠르다면") ⚠ 제안 채택
const ENERGY_COST := 1  # 한 판에 쓰는 양
const ENERGY_REFILL := 10  # 광고·구매 한 번에 더하는 양 (= 최대치)
const ENERGY_BUY_CANS := 3  # 캔으로 사는 값 ⚠ 제안값
const ENERGY_LEVELUP := 5  # 레벨이 오를 때마다 ⚠ 제안값
const ENERGY_ACHV := 10  # 업적 보상 {"energy": n} 의 기본 — 데이터는 achievements.gd CHAINS ⚠ 제안값
## 판을 다시 하려다 횟수가 없어 타이틀로 돌아왔다 — 타이틀이 이 모드의 충전 창을 연다 (-1 = 없음).
var out_mode := -1
## 테스트용: 1 = 횟수 제한이 있는 척, 0 = 없는 척, -1 = 실제 환경대로.
var plays_force := -1


func _ready() -> void:
	if Platform.impl != null:
		Platform.impl.store_state_changed.connect(func() -> void: changed.emit())


## 출석·주사위·광고 하루 횟수·무료 뽑기·VIP 기간이 쓰는 "오늘" (2026-12-17 코드리뷰 — 예전에는 기기 날짜라
## 기기 시계를 바꿔 출석·광고 보상을 되풀이하고 VIP 를 끝없이 쓸 수 있었다).
##  - 서버 시계를 알면(Cloud.server_known) 하루 플레이 횟수와 같은 서버 시계 날짜(play_today, 기기 시간대 0시).
##  - 모르면 기기 시계 날짜지만 **앞으로만 간다**: 지금까지 본 가장 늦은 날(GameState.day_mark)보다 이르면 그날로 친다
##    — 오프라인에서 시계를 되돌려 VIP 를 늘리거나 어제 몫을 다시 받지 못하게.
##  - 날짜를 쓰는 쪽(attend_done · ad_used)은 저장된 날이 오늘보다 늦으면(시계를 앞당겼던 흔적) "오늘 이미 함" 으로 본다.
func today() -> String:
	if debug_day != "":
		return debug_day
	var t := play_today()
	var cloud := get_node_or_null("/root/Cloud")
	var known: bool = cloud != null and cloud.server_known
	if not known and GameState.day_mark > t:
		t = GameState.day_mark
	if t > GameState.day_mark:
		GameState.day_mark = t
	return t


## 평소 모바일 웹(광고·결제 SDK가 없다)에서 상점·광고 버튼을 어떻게 다룰까 — 여기 한 곳만 바꾼다.
##   "show" = 전부 보여 주되 누르면 "앱에서 이용할 수 있어요" 안내만, 재화는 안 준다 (2026-12-03 기본)
##   "mock" = ?bm=test 처럼 모의 광고·결제로 실제처럼 동작 (mobile_platform.gd가 읽는다)
##   "hide" = 예전처럼 숨기고 "준비 중" 안내만
## 안드로이드·스팀·PC 웹 루트, ?bm=test 는 이 값과 상관없다.
const WEB_PREVIEW := "mock"  # 2026-12-03 원더 결정: 웹에서도 모의로 실제처럼 (보상이 평소 저장에 들어간다)

## 테스트용: 1 = 평소 모바일 웹인 척, 0 = 아닌 척, -1 = 실제 환경대로.
var web_force := -1


## 광고·결제가 없는 평소 모바일 웹인가.
func plain_web() -> bool:
	var web := OS.has_feature("web") if web_force < 0 else web_force == 1
	return web and Platform.platform_name() == "mobile" \
			and not Platform.supports_ads() and not Platform.supports_iap()


## 평소 모바일 웹을 모의 광고·결제로 실제처럼 돌리는 중인가 — 화면에 "웹 체험" 표시를 단다.
## (`?bm=test`는 따로 저장을 쓰는 확인 모드라 여기 들지 않는다.)
func web_mock() -> bool:
	var web := OS.has_feature("web") if web_force < 0 else web_force == 1
	return WEB_PREVIEW == "mock" and web and Platform.platform_name() == "mobile" and not CrazyGames.on() 			and not BmTest.on()


## 평소 모바일 웹에서 상품·광고 버튼을 보여만 주는 중인가 (누르면 앱 안내).
func showcase() -> bool:
	return WEB_PREVIEW == "show" and plain_web()


func ads_on() -> bool:
	return Platform.supports_ads() or showcase()


func iap_on() -> bool:
	return Platform.supports_iap() or showcase()


## 광고·구매가 안 됐을 때 띄울 한 줄 — 보여 주기만 하는 웹이면 앱 안내.
func fail_text(ad: bool) -> String:
	if showcase():
		return tr("BM_APP_ONLY")
	return tr("BM_AD_FAIL" if ad else "BM_BUY_FAIL")


## 가격 문구 — 스토어(또는 모의)가 주고, 보여 주기만 하는 웹은 가격표의 원화 값.
func price_text(sku: String) -> String:
	var s: String = Platform.price_text(sku)
	if s == "" and (showcase() or iap_on()) and PRODUCTS.has(sku):  # 스토어 연결 전에는 가격표 값
		return "₩" + UiKit.commas(int(PRODUCTS[sku].krw))
	return s


## 충전 팝업(PC 확인 모드)을 열 수 있는 빌드인가. 모바일은 늘 상점 페이지를 연다.
func charge_on() -> bool:
	return ads_on() or iap_on()


## 캔 → 골드 교환을 쓸 수 있는가 — 결제가 아니라서 모바일이면 늘 된다.
func exchange_on() -> bool:
	return charge_on() or Platform.platform_name() == "mobile"


## VIP 혜택이 통하는가 — 광고가 없는 플랫폼(스팀·웹)에는 자동 적용도 없다.
func vip_on() -> bool:
	return vip_active() and charge_on()


## date("YYYY-MM-DD")에서 days일 뒤 날짜.
func day_after(date: String, days: int) -> String:
	var t := int(Time.get_unix_time_from_datetime_string(date)) + days * 86400
	return Time.get_date_string_from_unix_time(t)


## VIP 이용 기간 안인가 (마지막 날 포함).
func vip_active() -> bool:
	return GameState.vip_until != "" and today() <= GameState.vip_until


## VIP 이용 기간을 days일 늘린다 (쿠폰 우편 첨부 vip_days, docs/systems/coupon.md).
## 이용 중이면 마지막 날 뒤로 더하고, 아니면 오늘부터 — 결제와 같은 셈(오늘 + days일째 날까지).
## 결제 횟수(vip_buys)는 건드리지 않는다 — 쿠폰으로 받아도 첫 결제 할인은 그대로다.
func add_vip_days(days: int) -> void:
	if days <= 0:
		return
	var base := GameState.vip_until if vip_active() else today()
	GameState.vip_until = day_after(base, days)
	changed.emit()


## VIP가 끝나기까지 남은 날 (마지막 날 = 0, 이용 중이 아니면 -1).
func vip_days_left() -> int:
	if not vip_active():
		return -1
	var a := Time.get_unix_time_from_datetime_string(today())
	var b := Time.get_unix_time_from_datetime_string(GameState.vip_until)
	return roundi((b - a) / 86400.0)


## VIP 한 번으로 받는 캔 — 바로 받는 캔 + 매일 캔(산 날부터 마지막 날까지 날마다 받았을 때).
func vip_total_cans() -> int:
	return int(PRODUCTS[VIP].cans) + VIP_DAILY_CANS * (VIP_DAYS + 1)


## 그 캔을 캔 상품으로 사면 드는 값(원) — 기준은 가장 작은 캔 팩의 캔 하나 값(보너스·첫 구매 2배 없이).
func vip_worth_krw() -> int:
	var p: Dictionary = PRODUCTS[PACKS[0]]
	return vip_total_cans() * int(p.krw) / int(p.cans)


## 가성비 배수 글자 — 캔 값 ÷ 상품 값, 소수 첫째 자리까지 버림 ("8.8", 딱 떨어지면 "9").
func vip_ratio_text(sku: String) -> String:
	var x := vip_worth_krw() * 10 / maxi(int(PRODUCTS[sku].krw), 1)
	return str(x / 10) if x % 10 == 0 else "%d.%d" % [x / 10, x % 10]


## 지금 파는 VIP 상품 — 한 번도 안 샀으면 반값 상품.
func vip_sku() -> String:
	return VIP_FIRST if GameState.vip_buys <= 0 else VIP


# --- 광고 횟수 -------------------------------------------------------------------


func ad_used(placement: String) -> int:
	if str(GameState.ad_counts.get("day", "")) < today():
		return 0  # 지난 날 몫 — 저장된 날이 오늘보다 늦으면(시계를 앞당겼던 흔적) 아직 그날 몫으로 센다
	return int(GameState.ad_counts.get(placement, 0))


func ad_cap(placement: String) -> int:
	return int(AD_CAPS[placement])


## 오늘 남은 횟수 (상한이 없으면 아주 큰 수).
func ad_left(placement: String) -> int:
	var cap := ad_cap(placement)
	return 9999 if cap <= 0 else maxi(cap - ad_used(placement), 0)


## 이 자리의 버튼을 보일 것인가 (광고가 준비됐는지는 ad_ready()).
func offered(placement: String) -> bool:
	return (ads_on() or vip_on()) and ad_left(placement) > 0


## 지금 누를 수 있는가 — VIP는 광고를 기다리지 않는다.
func ad_ready(placement := "") -> bool:
	return not busy and (vip_on() or showcase() or Platform.rewarded_ready(placement))


func _count(placement: String) -> void:
	if str(GameState.ad_counts.get("day", "")) < today():
		GameState.ad_counts = {"day": today()}
	GameState.ad_counts[placement] = int(GameState.ad_counts.get(placement, 0)) + 1


## 광고를 끝까지 봤으면(VIP는 바로) 횟수를 세고 참.
func _earn(placement: String) -> bool:
	if busy or not offered(placement) or showcase():
		return false  # 보여 주기만 하는 웹: 광고가 없다 — 앱 안내는 부른 쪽이 fail_text()로
	if not vip_on():
		if not Platform.rewarded_ready(placement):
			return false
		busy = true
		changed.emit()
		var ok: bool = await Platform.show_rewarded(placement)
		busy = false
		Cloud.log_ad(placement, "watched" if ok else "failed")
		if not ok:
			changed.emit()
			return false
	else:
		Cloud.log_ad(placement, "vip")
	_count(placement)
	return true


# --- 광고 보상 -------------------------------------------------------------------


## 이 판의 정산 골드로 2배를 걸 수 있는가.
func gold2x_ok(base: int) -> bool:
	return base >= GOLD2X_MIN and offered(GOLD2X)


## 결과창 `골드 2배 받기` — 정산 골드를 한 번 더. 준 골드를 돌려준다 (0 = 못 받음).
func claim_gold2x(base: int) -> int:
	if not gold2x_ok(base) or not await _earn(GOLD2X):
		return 0
	GameState.add_currency(base)
	Achv.check()
	changed.emit()
	return base


## VIP 자동 적용 — 정산 때 부른다. 더 준 골드 (0 = VIP가 아니다).
## 광고를 볼 때와 달리 하루 상한(8번)·정산 50 이상 조건이 없다 — 매 판 늘 2배 (2026-12-04 원더).
func vip_gold2x(base: int) -> int:
	if base <= 0 or not vip_on():
		return 0
	GameState.add_currency(base)
	changed.emit()
	return base


## 부활 창을 띄울 것인가 — 광고(또는 VIP)가 지금 바로 될 때만. 광고가 준비 안 됐으면 창 없이 결과로 간다.
func revive_ready() -> bool:
	return offered(REVIVE) and not showcase() and ad_ready(REVIVE)


## 부활 창 `부활하기` — 광고를 끝까지 봤으면(VIP는 바로) 참. 부활 자체는 보드가 한다.
func claim_revive() -> bool:
	var ok: bool = await _earn(REVIVE)
	changed.emit()
	return ok


## 레벨업 팝업 `보상 2배`.
func claim_levelup2x(gold: int) -> int:
	if gold <= 0 or not await _earn(LEVELUP2X):
		return 0
	GameState.add_currency(gold)
	Achv.check()
	changed.emit()
	return gold


func vip_levelup2x(gold: int) -> int:
	if gold <= 0 or not vip_on():
		return 0
	GameState.add_currency(gold)
	return gold


func now() -> int:
	return debug_now if debug_now >= 0 else int(Time.get_unix_time_from_system())


## 무료 뽑기 버튼을 보일 것인가 — 모바일이면 늘 (오늘 받았으면 회색 `오늘 무료 뽑기 끝`).
func free_gacha_on() -> bool:
	return exchange_on()


## 오늘 남은 무료 뽑기 수 — placement = FREE_GACHA(캐릭터) / FREE_GEAR(장비).
func free_gacha_left(placement := FREE_GACHA) -> int:
	return ad_left(placement)


## 이 무료 뽑기에서 나올 장수 (풀에 남은 자리보다 많이 주지 않는다).
func free_gacha_n(placement := FREE_GACHA) -> int:
	if placement == FREE_GEAR:
		return mini(FREE_GEAR_N, GameState.weapon_capacity())
	return mini(FREE_GACHA_N, GameState.gacha_capacity(GameState.GACHA_RANDOM))


## 오늘 받을 무료 뽑기가 남았는가 (광고 준비 여부는 ad_ready — 알림 점·버튼 상태가 쓴다).
func free_gacha_ready(placement := FREE_GACHA) -> bool:
	return free_gacha_on() and offered(placement) and free_gacha_n(placement) > 0


## 무료 뽑기 — 광고를 끝까지 보면(VIP는 바로) 캐릭터 10장 / 장비 1장. 결과는 draw_cats / draw_weapons 와
## 같은 꼴, 빈 배열 = 못 받음(광고 실패·이미 받음·보여 주기 웹 — 부른 쪽이 fail_text 로 알린다).
func claim_free_gacha(placement := FREE_GACHA) -> Array:
	if busy or not free_gacha_ready(placement):
		return []
	if not await _earn(placement):
		return []
	var n := free_gacha_n(placement)
	var pull: Array = GameState.draw_weapons(n, true) if placement == FREE_GEAR \
			else GameState.draw_cats(n, GameState.GACHA_RANDOM, true)
	changed.emit()
	return pull


## 상점 `매일 캔`으로 지금 받는 캔 수 — 보통 1(광고), VIP는 광고 없이 10.
func daily_cans() -> int:
	return VIP_DAILY_CANS if vip_on() else DAILY_CANS


## 상점 `매일 캔 받기` — 하루 한 번. VIP는 광고 없이 10개.
func claim_daily_can() -> int:
	var n := daily_cans()
	if not await _earn(DAILY_CAN):
		return 0
	GameState.add_cans(n)
	changed.emit()
	return n


# --- 출석체크 (2026-12-14 원더, docs/systems/attendance.md) -------------------------------
## 모바일은 상점 `매일 무료`(매일 캔 광고)를 없애고 출석체크로 바꿨다: 하루 첫 접속에 팝업이 뜨고
## 열면 바로 출석(캔 1, VIP 는 10 — 예전 VIP `매일 캔 10` 약속을 여기로 옮겼다). 광고를 보면(VIP 는 바로)
## 주사위를 굴려 캔 3~10개를 더 받는다(하루 한 번). 7일 연속 출석한 날은 덤(ATTEND_BONUS).
## 하루 기준은 다른 광고 상한과 같은 today() — 서버 시계 날짜, 앞으로만 감(2026-12-17). PC(보류)는 예전 매일 캔 그대로.
const ATTEND_CANS := 1  # 날마다 출석 캔 (원더)
const ATTEND_CYCLE := 7  # 연속 출석 한 바퀴 — 7일째에 덤, 다음 날은 1일째부터 (원더 7일 · 되풀이는 제안)
const ATTEND_BONUS := {"cans": 5, "energy": 10}  # 7일째 덤 ⚠ 제안값 (2026-12-18 캔 10 → 5, 무료 캔 줄이기)
## 주사위 광고 자리 — 예전 상점 매일 캔과 같은 자리(`daily_can`, AdMob `rewarded_daily_can`)를 그대로 쓴다.
## 하루 상한 1(AD_CAPS). 모바일에는 매일 캔 버튼이 없어 겹치지 않는다.
const ATTEND_DICE := DAILY_CAN
## 주사위 눈은 DICE_MIN 부터 (2026-12-15 원더 "보너스 통조림 3~10개로", 예전 1~10)
const DICE_MIN := 3
## 눈 3~10 의 무게(합 1000) — 낮은 눈이 잦다. 기댓값 4.095캔 ⚠ 제안값
## (2026-12-18 캔 가격 점검, 원더 "추천대로": 예전 [240, 200, 160, 130, 100, 80, 55, 35] 기댓값 5.285 는 광고 두 번이
## 캔 한 줌(₩1,200)과 같아 무료 캔이 너무 많았다 — 범위 3~10 은 그대로 두고 무게만 낮은 눈 쪽으로)
const DICE_WEIGHTS: Array[int] = [500, 230, 120, 60, 40, 25, 15, 10]
var dice_force := 0  # 테스트용 — 0 이 아니면 이 눈이 나온다


## 출석체크를 쓰는 빌드인가 — 모바일만 (PC 보류는 예전 매일 캔).
func attend_on() -> bool:
	return Platform.platform_name() == "mobile"


## 오늘 출석했는가.
func attend_done() -> bool:
	return GameState.attend_day != "" and GameState.attend_day >= today()  # 늦은 날 = 시계를 앞당겨 미리 받음


## 오늘이 연속 며칠째인가 (출석 전이면 오늘 출석하면 될 값). 어제를 건너뛰었으면 1, 7일째 다음 날도 1.
func attend_streak() -> int:
	if attend_done():
		return clampi(GameState.attend_streak, 1, ATTEND_CYCLE)
	if GameState.attend_day == day_after(today(), -1) and GameState.attend_streak < ATTEND_CYCLE:
		return maxi(GameState.attend_streak, 0) + 1
	return 1


## 날마다 받는 출석 캔 — VIP 는 10.
func attend_cans() -> int:
	return VIP_DAILY_CANS if vip_on() else ATTEND_CANS


## VIP 출석 캔이 보통의 몇 배인가 (상점 VIP 카드·출석 팝업 강조 문구, 2026-12-20).
func vip_attend_x() -> int:
	return VIP_DAILY_CANS / maxi(ATTEND_CANS, 1)


## 출석한다 — 오늘 처음이면 캔(+7일째 덤)을 주고 {"day", "cans", "bonus"}, 이미 했으면 {}.
func attend_check() -> Dictionary:
	if attend_done():
		return {}
	var day := attend_streak()
	var n := attend_cans()
	GameState.attend_day = today()
	GameState.attend_streak = day
	GameState.attend_total += 1
	GameState.add_cans(n, false)
	var bonus := day == ATTEND_CYCLE
	if bonus:
		GameState.add_cans(int(ATTEND_BONUS.get("cans", 0)), false)
		add_energy(int(ATTEND_BONUS.get("energy", 0)), false)
	GameState.save_game()
	changed.emit()
	return {"day": day, "cans": n, "bonus": bonus}


## 오늘 주사위를 굴릴 수 있는가 (출석 뒤, 하루 한 번). 광고 준비 여부는 ad_ready(ATTEND_DICE).
func dice_left() -> bool:
	return attend_done() and offered(ATTEND_DICE)


## 주사위 가장 큰 눈.
func dice_max() -> int:
	return DICE_MIN + DICE_WEIGHTS.size() - 1

## 주사위 눈 하나 (DICE_MIN~dice_max(), 무게 DICE_WEIGHTS).
func roll_dice() -> int:
	if dice_force > 0:
		return clampi(dice_force, DICE_MIN, dice_max())
	var r := randi() % 1000
	for i in DICE_WEIGHTS.size():
		r -= DICE_WEIGHTS[i]
		if r < 0:
			return DICE_MIN + i
	return DICE_MIN


## 주사위 — 광고를 끝까지 보면(VIP 는 바로) 굴려서 그 눈만큼 캔. 받은 캔 (0 = 못 받음).
func claim_dice() -> int:
	if not attend_done() or not await _earn(ATTEND_DICE):
		return 0
	var n := roll_dice()
	GameState.add_cans(n)
	changed.emit()
	return n


# --- 결제 -----------------------------------------------------------------------


func is_first_buy(sku: String) -> bool:
	return sku in PACKS and not sku in GameState.iap_first


## 지금 사면 들어오는 캔 — 첫 구매는 기본 캔만 2배 (보너스 몫은 그대로).
func pack_cans(sku: String) -> int:
	var p: Dictionary = PRODUCTS[sku]
	return int(p.cans) * (2 if is_first_buy(sku) else 1) + int(p.get("bonus", 0))


## 설치하고 지난 날 수.
func days_since_install() -> int:
	if GameState.install_day == "":
		return 0
	var a := Time.get_unix_time_from_datetime_string(GameState.install_day)
	var b := Time.get_unix_time_from_datetime_string(today())
	return floori((b - a) / 86400.0)


## 스타터 팩이 사라지기까지 남은 날 (0 = 끝났다).
func starter_days_left() -> int:
	return clampi(STARTER_DAYS - days_since_install(), 0, STARTER_DAYS)


## 이 상품을 지금 팔고 있는가.
func on_sale(sku: String) -> bool:
	if not iap_on() or not PRODUCTS.has(sku):
		return false
	if sku == VIP or sku == VIP_FIRST:
		return not vip_active() and sku == vip_sku()  # 이용 중에는 못 산다 (기간이 끝나면 다시)
	if sku == STARTER:
		return STARTER_ON and not GameState.starter_bought and starter_days_left() > 0
	var kind := Packages.kind_of(sku)
	if kind != "":  # 지금 차례 회차 상품만 판다
		return GameState.package_next_grade(kind) > 0 and Packages.step_of(sku) == GameState.package_tier(kind)
	return true


## 산다 — 결제가 확정됐을 때만 지급하고 참.
func buy(sku: String) -> bool:
	if showcase():
		return false  # 웹에는 결제가 없다 — 안내는 fail_text()
	if busy or not on_sale(sku):
		return false
	busy = true
	changed.emit()
	var ok: bool = await Platform.purchase(sku)
	busy = false
	if ok:
		_grant(sku)
	changed.emit()
	return ok


## 예전에 결제가 끝났지만 지급하지 못한 구매를 지금 지급한다 (앱이 결제 중에 꺼졌을 때 — 플랫폼이 부른다).
func grant_recovered(sku: String) -> void:
	if not PRODUCTS.has(sku):
		return
	_grant(sku)
	GameState.save_game()
	changed.emit()


func _grant(sku: String) -> void:
	var p: Dictionary = PRODUCTS[sku]
	if sku in PACKS:
		var n := pack_cans(sku)
		if is_first_buy(sku):
			GameState.iap_first.append(sku)
		GameState.add_cans(n)
		return
	if sku == VIP or sku == VIP_FIRST:
		GameState.vip_until = day_after(today(), VIP_DAYS)
		GameState.vip_buys += 1
	elif sku == STARTER:
		GameState.starter_bought = true
		GameState.gold += int(p.gold)  # 산 골드는 누적 획득(업적)에 넣지 않는다
		grant_starter_parts()
	elif Packages.kind_of(sku) != "":
		# 산 주가 지나 지급이 늦어져도(결제 중 앱이 꺼짐) 지금 주의 대상에 준다. 더 살 수 없는 대상이면 덤만.
		last_package = GameState.grant_package(Packages.kind_of(sku))
		GameState.gold += int(p.get("gold", 0))
	GameState.add_cans(int(p.cans))


## 클라우드 세이브 충돌로 서버(다른 기기) 세이브를 받았을 때 — 이 기기에만 있던 결제(orders)가 준 캔·골드를 다시
## 넣는다 (2026-12-17 코드리뷰, Cloud._take_newer_save). _grant 와 같은 몫: 캔 팩은 첫 구매 2배 + 보너스, 그 밖은
## 상품의 캔·골드, 라면 세트는 파츠도. VIP 기간·패키지 카드·산 표시는 GameState.load_game() 이 큰 값으로 합치므로
## 여기서 다시 주지 않는다. server_firsts = 받은 세이브의 iap_first (그 세이브에 첫 구매가 없던 상품이면 이 기기 첫 구매가 2배였다).
## 다시 넣은 몫 {"cans", "gold"}.
func regrant_orders(orders: Array, server_firsts: Array) -> Dictionary:
	var firsts := server_firsts.duplicate()
	var cans := 0
	var gold := 0
	for o: Variant in orders:
		if o is not Dictionary:
			continue
		var sku := str((o as Dictionary).get("sku", ""))
		if not PRODUCTS.has(sku):
			continue
		var p: Dictionary = PRODUCTS[sku]
		if sku in PACKS:
			var first := not sku in firsts
			cans += int(p.cans) * (2 if first else 1) + int(p.get("bonus", 0))
			if first:
				firsts.append(sku)
			continue
		cans += int(p.cans)
		gold += int(p.get("gold", 0))
		if sku == STARTER:
			grant_starter_parts()
	if cans > 0:
		GameState.add_cans(cans, false)
	if gold > 0:
		GameState.gold += gold  # 산 골드는 누적 획득(업적)에 넣지 않는다 (_grant 와 같다)
	changed.emit()
	return {"cans": cans, "gold": gold}


## 라면 세트 파츠를 연다 (이미 가진 것은 건너뛴다).
func grant_starter_parts() -> void:
	for part: Dictionary in CustomCat.PARTS:
		var opts: Array = part.get("opts", [])
		for i in opts.size():
			if opts[i] is Dictionary and str(opts[i].get("src", "")) in STARTER_SETS:
				var owned: Array = GameState.parts_owned.get(str(part.key), [])
				if not i in owned:
					owned.append(i)
				GameState.parts_owned[str(part.key)] = owned


## 골드 교환 (결제 아님) — 캔을 골드로. 준 골드 (0 = 캔이 모자란다).
func exchange(idx: int) -> int:
	var pair: Array = EXCHANGES[idx]
	if not exchange_on() or not GameState.spend_cans(int(pair[0])):
		return 0
	GameState.gold += int(pair[1])  # 바꾼 골드는 누적 획득(업적)에 넣지 않는다
	GameState.save_game()
	changed.emit()
	return int(pair[1])


# --- 하루 플레이 횟수 ---------------------------------------------------------------
## 모바일: 싱글 무한모드·멀티(냥이 서바이벌)는 모드마다 하루 3판(2026-12-13). PC(보류): 스테이지·무한의 계단.
## VIP는 무제한, 광고 한 번에 3판 더(모드마다 하루 3번). 옛 대전(트로피, 로비에서 빠짐)은 세지 않는다.
## 싱글은 판을 시작할 때, 멀티는 대기룸에서 판이 잡힐 때 한 판을 쓴다.
## 날짜는 서버 시계(Cloud.server_offset)를 기기 시간대로 읽고, 날짜는 앞으로만 넘어간다 — 명세 play_limit.md.


## 횟수 제한을 쓰는 빌드인가 — 모바일(앱·모바일 웹·PC용 구글 플레이 게임즈)만. 스팀·PC 웹은 없다.
func plays_on() -> bool:
	if plays_force >= 0:
		return plays_force == 1
	# CrazyGames 빌드는 광고 충전이 없어 행동력·판 수 제한을 끈다 (⚠ 제안값, docs/systems/crazygames.md)
	return Platform.platform_name() == "mobile" and not DevRun.offline() and not CrazyGames.on()  # tests/ 시험·캡처는 세지 않는다


## 행동력을 쓰는 모드인가 (모바일 싱글·멀티).
static func energy_mode(mode: int) -> bool:
	return mode == PLAY_SINGLE or mode == PLAY_MULTI


## 1개가 차는 초 (VIP 는 10배 빠르다).
func energy_regen_sec() -> int:
	return maxi(ENERGY_REGEN_SEC / (ENERGY_VIP_K if vip_on() else 1), 1)


## 지난 시간만큼 채운다. 최대 이상이면 시계를 지금에 붙여 둔다(쓰는 순간부터 다시 센다).
## 기기 시계를 되돌렸으면(기준이 미래) 기준만 지금으로 — 덜 차는 쪽으로만 틀린다.
func _energy_tick() -> void:
	var now := play_now()
	if GameState.energy >= ENERGY_MAX or GameState.energy_at <= 0 or GameState.energy_at > now:
		GameState.energy_at = now
		return
	var step := energy_regen_sec()
	var n := (now - GameState.energy_at) / step
	if n <= 0:
		return
	GameState.energy = mini(GameState.energy + n, ENERGY_MAX)
	GameState.energy_at = now if GameState.energy >= ENERGY_MAX else GameState.energy_at + n * step


## 지금 행동력.
func energy() -> int:
	_energy_tick()
	return GameState.energy


## 다음 1개까지 남은 초 (최대 이상이면 0).
func energy_next_sec() -> int:
	_energy_tick()
	if GameState.energy >= ENERGY_MAX:
		return 0
	return maxi(energy_regen_sec() - (play_now() - GameState.energy_at), 0)


## 최대까지 남은 초.
func energy_full_sec() -> int:
	var e := energy()
	if e >= ENERGY_MAX:
		return 0
	return energy_next_sec() + (ENERGY_MAX - e - 1) * energy_regen_sec()


## 행동력을 더한다 (최대를 넘어도 된다). 보상·광고·구매.
func add_energy(n: int, save := true) -> void:
	if n <= 0:
		return
	_energy_tick()
	GameState.energy += n
	if save:
		GameState.save_game()
	changed.emit()


## 한 판 몫을 쓴다. 모자라면 거짓(아무것도 안 바뀜).
func _spend_energy() -> bool:
	_energy_tick()
	if GameState.energy < ENERGY_COST:
		return false
	GameState.energy -= ENERGY_COST
	GameState.save_game()
	changed.emit()
	return true


## 캔으로 산다 (ENERGY_BUY_CANS 캔 → +10). 참 = 샀다.
func buy_energy() -> bool:
	if not GameState.spend_cans(ENERGY_BUY_CANS):
		return false
	add_energy(ENERGY_REFILL)
	return true


## VIP 는 광고 없이 바로 충전한다 (2026-12-14, 행동력 개념은 두고 '무제한 느낌').
func vip_refill_energy() -> bool:
	if not vip_on():
		return false
	add_energy(ENERGY_REFILL)
	return true


static func play_key(mode: int) -> String:
	match mode:
		PLAY_SINGLE:
			return "single"
		PLAY_MULTI:
			return "multi"
		GameState.MODE_ENDLESS:
			return "endless"
	return "classic"


## 횟수 제한을 받는 모드인가 (싱글 무한모드·멀티 서바이벌, PC 보류 중인 스테이지·무한).
static func limited_mode(mode: int) -> bool:
	return mode in [GameState.MODE_CLASSIC, GameState.MODE_ENDLESS, PLAY_SINGLE, PLAY_MULTI]


## 다 씀 창·토스트에 쓰는 모드 이름 (번역 키).
static func play_mode_key(mode: int) -> String:
	match mode:
		PLAY_SINGLE:
			return "SOLO_TITLE"
		PLAY_MULTI:
			return "COOP_TITLE"
		GameState.MODE_ENDLESS:
			return "MODE_ENDLESS"
	return "MODE_CLASSIC"


## 하루 횟수를 셀 지금 시각 — 서버 시계를 알면 서버 시계.
func play_now() -> int:
	if debug_now >= 0:
		return debug_now
	var cloud := get_node_or_null("/root/Cloud")
	var off: int = cloud.server_offset if cloud != null and cloud.server_known else 0
	return int(Time.get_unix_time_from_system()) + off


## 하루 횟수의 오늘 (기기 시간대의 0시에 바뀐다).
func play_today() -> String:
	if debug_day != "":
		return debug_day
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_date_string_from_unix_time(play_now() + bias)


## 날이 바뀌었으면 횟수를 새로 — 날짜는 앞으로만 간다(시계를 되돌려 어제 몫을 다시 받지 못하게).
## 서버 시계를 아는데 저장된 날이 미래면(기기 시계를 앞당겼던 흔적) 쓴 횟수는 그대로 두고 날만 오늘로 돌린다.
func _play_roll() -> Dictionary:
	var pc: Dictionary = GameState.play_counts
	var t := play_today()
	var d := str(pc.get("day", ""))
	if t > d:
		GameState.play_counts = {"day": t}
	elif t < d:
		var cloud := get_node_or_null("/root/Cloud")
		if debug_day != "" or (cloud != null and cloud.server_known):
			pc["day"] = t
	return GameState.play_counts


func plays_used(mode: int) -> int:
	return int(_play_roll().get(play_key(mode), 0))


## 오늘 광고로 충전한 횟수.
func play_ads_used(mode: int) -> int:
	return int(_play_roll().get(play_key(mode) + "_ad", 0))


## 오늘 할 수 있는 판 수 (기본 + 광고 충전).
func plays_cap(mode: int) -> int:
	return plays_free(mode) + PLAYS_PER_AD * play_ads_used(mode)


## 그 모드의 하루 무료 판 수.
static func plays_free(mode: int) -> int:
	return PLAYS_PER_DAY_MULTI if mode == PLAY_MULTI else PLAYS_PER_DAY


## 제한 없는 빌드·대전은 무제한. VIP 는 PC 보류 모드만 무제한 — 행동력 모드는 VIP 도 행동력을 쓴다(빨리 찰 뿐).
func plays_unlimited(mode: int) -> bool:
	return not plays_on() or not limited_mode(mode) or (vip_on() and not energy_mode(mode))


## 오늘 남은 판 (무제한이면 아주 큰 수). 행동력 모드는 지금 행동력 ÷ 한 판 몫.
func plays_left(mode: int) -> int:
	if plays_unlimited(mode):
		return 9999
	if energy_mode(mode):
		return energy() / ENERGY_COST
	return maxi(plays_cap(mode) - plays_used(mode), 0)


func play_ok(mode: int) -> bool:
	return plays_left(mode) > 0


## 판을 시작하며 한 판을 쓴다. 못 하면 거짓(아무것도 안 바뀜). VIP 판도 세기만 한다.
func use_play(mode: int) -> bool:
	if not plays_on() or not limited_mode(mode):
		return true
	if energy_mode(mode):
		return _spend_energy()
	if not play_ok(mode):
		return false
	var pc := _play_roll()
	pc[play_key(mode)] = int(pc.get(play_key(mode), 0)) + 1
	GameState.save_game()
	changed.emit()
	return true


## 광고 충전 버튼을 보일 것인가 (오늘 충전이 남았고 광고가 되는 빌드).
func play_ad_offered(mode: int) -> bool:
	return plays_on() and limited_mode(mode) and ads_on() and not showcase() 			and (PLAY_ADS_PER_DAY <= 0 or play_ads_used(mode) < PLAY_ADS_PER_DAY)


## 오늘 남은 광고 충전 수.
func play_ads_left(mode: int) -> int:
	if PLAY_ADS_PER_DAY <= 0:
		return 9999  # 상한 없음
	return maxi(PLAY_ADS_PER_DAY - play_ads_used(mode), 0)


## 광고를 끝까지 보면 그 모드에 3판을 더한다. 참 = 받았다.
func claim_more_plays(mode: int) -> bool:
	if busy or not play_ad_offered(mode) or not Platform.rewarded_ready(MORE_PLAYS):
		return false
	busy = true
	changed.emit()
	var ok: bool = await Platform.show_rewarded(MORE_PLAYS)
	busy = false
	Cloud.log_ad(MORE_PLAYS, "watched" if ok else "failed")
	if ok and energy_mode(mode):
		add_energy(ENERGY_REFILL)
	elif ok:
		var pc := _play_roll()
		var k := play_key(mode) + "_ad"
		pc[k] = int(pc.get(k, 0)) + 1
		GameState.save_game()
	changed.emit()
	return ok
