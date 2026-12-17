# 플레이 콘솔 일회성 상품(캔 팩·스타터·VIP·패키지) 만들기·활성화, 모든 나라 값. 사용: python tools/play_products.py 2026/01 [sku ...]  (지역 버전은 convertRegionPrices 의 regionVersion)
# 인증은 PC 공통 play_auth(서비스 계정 대리, 키 파일 없음).
import sys, os, json
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\tools\play"))
from play_auth import session
PKG = "com.wonderwheel.cattris"
s = session()
VER = sys.argv[1]
only = sys.argv[2:] 
P = [
 ("cans_10", 1200, "캔 한 줌", "통조림 캔 10개 (첫 구매 2배)"),
 ("cans_55", 5900, "캔 꾸러미", "통조림 캔 50개 + 보너스 5개 (첫 구매 기본 캔 2배)"),
 ("cans_120", 12000, "캔 상자", "통조림 캔 100개 + 보너스 20개 (첫 구매 기본 캔 2배)"),
 ("cans_260", 25000, "캔 창고", "통조림 캔 200개 + 보너스 60개 (첫 구매 기본 캔 2배)"),
 ("cans_700", 59000, "캔 트럭", "통조림 캔 500개 + 보너스 200개 (첫 구매 기본 캔 2배)"),
 ("starter", 3300, "스타터 팩", "캔 40개 + 골드 3,000 + 히든 파츠 라면 세트 (한 번만)"),
 ("vip", 4900, "VIP 30일", "30일 동안 광고 없이 보상, 매일 캔 10개, 바로 캔 50개 (자동 결제 없음)"),
 ("vip_first", 2450, "VIP 30일 첫 결제", "VIP 30일 첫 결제 50% 할인 (자동 결제 없음)"),
 ("pkg_cat_1", 1200, "냥이 패키지 1차", "이번 기간 패키지 냥이 카드 11장 + 캔 5개 + 골드 600 (1번째 구매)"),
 ("pkg_cat_2", 3300, "냥이 패키지 2차", "이번 기간 패키지 냥이 카드 40장 + 캔 15개 + 골드 1,400 (2번째 구매)"),
 ("pkg_cat_3", 5900, "냥이 패키지 3차", "이번 기간 패키지 냥이 카드 100장 + 캔 30개 + 골드 2,000 (3번째 구매)"),
 ("pkg_gear_1", 2500, "장비 패키지 1차", "이번 기간 패키지 장비 카드 11장 + 캔 10개 + 골드 1,000 (1번째 구매)"),
 ("pkg_gear_2", 4900, "장비 패키지 2차", "이번 기간 패키지 장비 카드 40장 + 캔 20개 + 골드 2,000 (2번째 구매)"),
 ("pkg_gear_3", 9900, "장비 패키지 3차", "이번 기간 패키지 장비 카드 100장 + 캔 40개 + 골드 4,000 (3번째 구매)"),
]
# 영어 이름 (2026-12-15 글로벌 출시 — 한국어가 아닌 기기)
EN = {
 "cans_10": ("Handful of Cans", "10 cat food cans (2x on first purchase)"),
 "cans_55": ("Can Bundle", "50 cans + 5 bonus (base cans 2x on first purchase)"),
 "cans_120": ("Can Box", "100 cans + 20 bonus (base cans 2x on first purchase)"),
 "cans_260": ("Can Warehouse", "200 cans + 60 bonus (base cans 2x on first purchase)"),
 "cans_700": ("Can Truck", "500 cans + 200 bonus (base cans 2x on first purchase)"),
 "starter": ("Starter Pack", "40 cans + 3,000 gold + hidden ramen parts set (once only)"),
 "vip": ("VIP 30 Days", "30 days of ad-free rewards, 10 cans daily, 50 cans now (no auto-renewal)"),
 "vip_first": ("VIP 30 Days (First)", "VIP 30 days, 50% off your first purchase (no auto-renewal)"),
 "pkg_cat_1": ("Cat Pack 1", "11 cards of this period's pack cat + 5 cans + 600 gold (1st purchase)"),
 "pkg_cat_2": ("Cat Pack 2", "40 cards of this period's pack cat + 15 cans + 1,400 gold (2nd purchase)"),
 "pkg_cat_3": ("Cat Pack 3", "100 cards of this period's pack cat + 30 cans + 2,000 gold (3rd purchase)"),
 "pkg_gear_1": ("Gear Pack 1", "11 cards of this period's pack gear + 10 cans + 1,000 gold (1st purchase)"),
 "pkg_gear_2": ("Gear Pack 2", "40 cards of this period's pack gear + 20 cans + 2,000 gold (2nd purchase)"),
 "pkg_gear_3": ("Gear Pack 3", "100 cards of this period's pack gear + 40 cans + 4,000 gold (3rd purchase)"),
}
B = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
acts = []
for sku, krw, title, desc in P:
    if only and sku not in only: continue
    # 2026-12-15 정식 출시: 모든 나라에 판다 — 원화 값을 구글 환산표(convertRegionPrices)로 나라마다 바꿔 넣는다. KR 은 원화 그대로.
    cv = s.post(f"{B}/pricing:convertRegionPrices", json={"price": {"currencyCode": "KRW", "units": str(krw)}}).json()
    regions = [{"regionCode": rc, "price": v["price"], "availability": "AVAILABLE"}
               for rc, v in cv["convertedRegionPrices"].items() if rc != "KR"]
    regions.append({"regionCode": "KR", "price": {"currencyCode": "KRW", "units": str(krw)}, "availability": "AVAILABLE"})
    other = cv.get("convertedOtherRegionsPrice", {})
    usd = max(1, round(krw / 1300))
    body = {"packageName": PKG, "productId": sku,
      "listings": [{"languageCode": "ko-KR", "title": title, "description": desc}]
        + ([{"languageCode": "en-US", "title": EN[sku][0], "description": EN[sku][1]}] if sku in EN else []),
      "purchaseOptions": [{"purchaseOptionId": "default",
        "buyOption": {"legacyCompatible": True, "multiQuantityEnabled": False},
        "regionalPricingAndAvailabilityConfigs": regions,
        "newRegionsConfig": {"usdPrice": other.get("usdPrice", {"currencyCode": "USD", "units": str(usd)}),
                             "eurPrice": other.get("eurPrice", {"currencyCode": "EUR", "units": str(usd)}), "availability": "AVAILABLE"}}]}
    r = s.patch(f"{B}/onetimeproducts/{sku}", params={"allowMissing": "true", "updateMask": "listings,purchaseOptions", "regionsVersion.version": VER}, json=body)
    print(sku, r.status_code, r.text[:400].replace("\n", " "))
    if r.ok:
        acts.append({"activatePurchaseOptionRequest": {"packageName": PKG, "productId": sku, "purchaseOptionId": "default"}})
if acts:
    r = s.post(f"{B}/oneTimeProducts/-/purchaseOptions:batchUpdateStates", json={"requests": acts})
    print("activate", r.status_code, r.text[:300].replace("\n", " "))
