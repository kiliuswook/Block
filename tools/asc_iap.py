# App Store Connect 인앱 상품(캔 팩·스타터·VIP) 만들기 — 플레이 상품(tools/play_products.py)과 같은 id·값.
# 사용: python tools/asc_iap.py [--screenshot <심사용 그림, iPhone 크기 1290x2796>] [sku ...]
# 키는 appstore-connect 스킬의 appstore.py 가 %USERPROFILE%\keystores\appstore\asc.env 에서 읽는다(값은 출력하지 않음).
# 전부 소모성(CONSUMABLE). 2026-12-15 정식 출시: 모든 나라 판매(availableInNewTerritories 참), 가격은 KOR 기준 가격대(다른 나라는 애플 자동 환산).
# 한국어(ko) + 영어(en-US) 이름·설명.
import hashlib, os, sys
sys.path.insert(0, os.path.expandvars(r"%USERPROFILE%\.claude\skills\appstore-connect"))
sys.argv, ARGS = [sys.argv[0]], sys.argv[1:]
import appstore  # noqa: E402

appstore.API = "https://api.appstoreconnect.apple.com"  # 경로마다 /v1·/v2 를 붙인다

BUNDLE = "com.wonderwheel.cattris"
# id, 원, 이름(30자), 설명(55자)
P = [
    ("cans_10", 1200, "캔 한 줌", "통조림 캔 10개 (첫 구매 2배)"),
    ("cans_55", 5900, "캔 꾸러미", "통조림 캔 50개 + 보너스 5개 (첫 구매 기본 캔 2배)"),
    ("cans_120", 12000, "캔 상자", "통조림 캔 100개 + 보너스 20개 (첫 구매 기본 캔 2배)"),
    ("cans_260", 25000, "캔 창고", "통조림 캔 200개 + 보너스 60개 (첫 구매 기본 캔 2배)"),
    ("cans_700", 59000, "캔 트럭", "통조림 캔 500개 + 보너스 200개 (첫 구매 기본 캔 2배)"),
    ("starter", 3300, "스타터 팩", "캔 40개 + 골드 3,000 + 라면 꾸미기 세트 (한 번만)"),
    ("vip", 4900, "VIP 30일", "30일 광고 없이 보상, 매일 캔 10개, 바로 캔 50개"),
    ("vip_first", 2450, "VIP 30일 첫 결제", "VIP 30일 첫 결제 50% 할인 (자동 결제 없음)"),
    ("pkg_cat_1", 1200, "냥이 패키지 1차", "이번 기간 패키지 냥이 카드 11장 + 캔 5개 + 골드 600 (1번째 구매)"),
    ("pkg_cat_2", 3300, "냥이 패키지 2차", "이번 기간 패키지 냥이 카드 40장 + 캔 15개 + 골드 1,400 (2번째 구매)"),
    ("pkg_cat_3", 5900, "냥이 패키지 3차", "이번 기간 패키지 냥이 카드 100장 + 캔 30개 + 골드 2,000 (3번째 구매)"),
    ("pkg_gear_1", 2500, "장비 패키지 1차", "이번 기간 패키지 장비 카드 11장 + 캔 10개 + 골드 1,000 (1번째 구매)"),
    ("pkg_gear_2", 4900, "장비 패키지 2차", "이번 기간 패키지 장비 카드 40장 + 캔 20개 + 골드 2,000 (2번째 구매)"),
    ("pkg_gear_3", 9900, "장비 패키지 3차", "이번 기간 패키지 장비 카드 100장 + 캔 40개 + 골드 4,000 (3번째 구매)"),
]


EN = {
    "cans_10": ("Handful of Cans", "10 cat food cans (2x on first purchase)"),
    "cans_55": ("Can Bundle", "50 cans + 5 bonus (2x base cans on first buy)"),
    "cans_120": ("Can Box", "100 cans + 20 bonus (2x base cans on first buy)"),
    "cans_260": ("Can Warehouse", "200 cans + 60 bonus (2x base cans on first buy)"),
    "cans_700": ("Can Truck", "500 cans + 200 bonus (2x base cans on first buy)"),
    "starter": ("Starter Pack", "40 cans + 3,000 gold + ramen parts set (once)"),
    "vip": ("VIP 30 Days", "30 days ad-free rewards, 10 cans daily, 50 cans now"),
    "vip_first": ("VIP 30 Days (First)", "VIP 30 days, 50% off first purchase (no renewal)"),
    "pkg_cat_1": ("Cat Pack 1", "11 cards of this period's pack cat + 5 cans + 600 gold"),
    "pkg_cat_2": ("Cat Pack 2", "40 cards of this period's pack cat + 15 cans + 1,400 gold"),
    "pkg_cat_3": ("Cat Pack 3", "100 cards of this period's pack cat + 30 cans + 2,000 gold"),
    "pkg_gear_1": ("Gear Pack 1", "11 cards of this period's pack gear + 10 cans + 1,000 gold"),
    "pkg_gear_2": ("Gear Pack 2", "40 cards of this period's pack gear + 20 cans + 2,000 gold"),
    "pkg_gear_3": ("Gear Pack 3", "100 cards of this period's pack gear + 40 cans + 4,000 gold"),
}


def opt(k):
    return ARGS[ARGS.index(k) + 1] if k in ARGS else None


def main():
    shot = opt("--screenshot")
    only = [a for a in ARGS if not a.startswith("--") and a != shot]
    asc = appstore.ASC()
    app = asc.get("/v1/apps", **{"filter[bundleId]": BUNDLE})["data"][0]
    terr = [t["id"] for t in asc.get("/v1/territories", limit=200)["data"]]
    have = {d["attributes"]["productId"]: d for d in asc.get(f"/v1/apps/{app['id']}/inAppPurchasesV2", limit=200)["data"]}
    for sku, krw, name, desc in P:
        if only and sku not in only:
            continue
        assert len(name) <= 30 and len(desc) <= 55, sku
        iap = have.get(sku)
        if not iap:
            iap = asc.req("POST", "/v2/inAppPurchases", {"data": {"type": "inAppPurchases", "attributes": {
                "name": sku, "productId": sku, "inAppPurchaseType": "CONSUMABLE",
                "reviewNote": "게임 안 상점에서 사는 소모성 재화입니다. 결제 즉시 캔(또는 기간 이용권)이 지급됩니다."},
                "relationships": {"app": {"data": {"type": "apps", "id": app["id"]}}}}})["data"]
            print(sku, "만듦")
        iid = iap["id"]
        locs = {d["attributes"]["locale"] for d in asc.get(f"/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations")["data"]}
        for loc, (n, d) in [("ko", (name, desc)), ("en-US", EN[sku])]:
            if loc in locs:
                continue
            assert len(n) <= 30 and len(d) <= 55, (sku, loc)
            asc.req("POST", "/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations",
                "attributes": {"locale": loc, "name": n, "description": d},
                "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iid}}}}})
            print(sku, "설명", loc)
        if asc.req("GET", f"/v2/inAppPurchases/{iid}/iapPriceSchedule", ok404=True) is None or \
                not asc.get(f"/v1/inAppPurchasePriceSchedules/{iid}/manualPrices")["data"]:
            pts = []
            url = f"/v2/inAppPurchases/{iid}/pricePoints"
            params = {"filter[territory]": "KOR", "limit": 200}
            while url:
                r = asc.req("GET", url, params=params)
                pts += r["data"]
                url, params = r.get("links", {}).get("next"), None
            pp = min(pts, key=lambda p: abs(float(p["attributes"]["customerPrice"]) - krw))
            asc.req("POST", "/v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules",
                "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
                                  "baseTerritory": {"data": {"type": "territories", "id": "KOR"}},
                                  "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${p0}"}]}}},
                "included": [{"type": "inAppPurchasePrices", "id": "${p0}", "attributes": {"startDate": None},
                              "relationships": {"inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": pp["id"]}}}}]})
            print(sku, "가격", pp["attributes"]["customerPrice"])
        av = asc.req("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseAvailability", ok404=True)
        n_have = 0
        if av is not None:
            n_have = len(asc.get(f"/v1/inAppPurchaseAvailabilities/{av['data']['id']}/availableTerritories", limit=200)["data"])
        if n_have < len(terr):
            asc.req("POST", "/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities",
                "attributes": {"availableInNewTerritories": True},
                "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
                                  "availableTerritories": {"data": [{"type": "territories", "id": t} for t in terr]}}}})
            print(sku, "판매 국가", len(terr))
        cur = (asc.req("GET", f"/v2/inAppPurchases/{iid}/appStoreReviewScreenshot", ok404=True) or {}).get("data")
        if shot and cur and (cur["attributes"].get("assetDeliveryState") or {}).get("state") == "FAILED":
            # 크기가 틀린 그림 등 처리에 실패한 것은 지우고 다시 올린다 (iPhone 1290x2796 이 안전)
            asc.req("DELETE", f"/v1/inAppPurchaseAppStoreReviewScreenshots/{cur['id']}")
            cur = None
        if shot and not cur:
            data = open(shot, "rb").read()
            s = asc.req("POST", "/v1/inAppPurchaseAppStoreReviewScreenshots", {"data": {
                "type": "inAppPurchaseAppStoreReviewScreenshots",
                "attributes": {"fileName": os.path.basename(shot), "fileSize": len(data)},
                "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iid}}}}})["data"]
            for op in s["attributes"]["uploadOperations"]:
                part = data[op["offset"]:op["offset"] + op["length"]]
                asc.http.request(op["method"], op["url"], data=part,
                                 headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])}).raise_for_status()
            asc.req("PATCH", f"/v1/inAppPurchaseAppStoreReviewScreenshots/{s['id']}", {"data": {
                "type": "inAppPurchaseAppStoreReviewScreenshots", "id": s["id"],
                "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
            print(sku, "심사용 그림")
        st = asc.get(f"/v2/inAppPurchases/{iid}")["data"]["attributes"].get("state")
        print(sku, "상태", st)


if __name__ == "__main__":
    main()
