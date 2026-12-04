extends PlatformBase
## 모바일(Android/iOS) 빌드 전용 구현. IAP/광고/플랫폼 게임 서비스 연동 지점.
## 주의: class_name 붙이지 말 것 — 스팀 빌드에서 이 파일은 제외됨.
##
## 랭킹·클라우드 세이브는 스팀처럼 플랫폼 SDK가 아니라 자체 서버(Supabase)를
## 쓴다 — 구현은 core 쪽 `Cloud` autoload이고, `Ranks`가 Backend.SERVER 로
## 직접 부른다. 그래서 여기서는 has_leaderboards()를 거짓으로 두고(그게 참이면
## `Ranks`가 스팀 리더보드 경로로 간다) 클라우드 동기화만 넘겨 준다.


const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const AdmobAds := preload("res://mobile/admob_ads.gd")
const BmTest := preload("res://platform/bm_test.gd")


## 화면이 눕거나(휴대폰 웹) 정사각형에 가까워지면(폴드) 세로 판을 가운데에 둔다.
func setup() -> void:
	super()
	var win := (Engine.get_main_loop() as SceneTree).root
	win.size_changed.connect(func() -> void: ScreenFit.fit_window(win))
	ScreenFit.fit_window(win)
	ads.changed.connect(func() -> void: store_state_changed.emit())
	ads.start()


func platform_name() -> String:
	return "mobile"


## 앱이 뜰 때·포그라운드로 돌아올 때 부르면 서버 세이브를 확인한다.
## (Cloud는 부팅 시 스스로 한 번 돌므로 여기서는 재동기화용.)
func sync_cloud_save() -> void:
	Cloud.sync()


# --- 보상형 광고 · 인앱결제 -----------------------------------------------------------
# 광고는 AdMob 애드온이 들어 있으면 admob_ads.gd가 맡고, 결제 플러그인은 아직 없다.
# 플러그인이 없으면 **디버그 빌드에서만** 모의 광고·모의 결제로 성공 처리하고, 릴리스 빌드는
# supports_*()가 거짓이라 버튼이 전부 숨는다(공짜 캔 방지).

const MOCK_AD_SEC := 0.5
const MOCK_BUY_SEC := 0.3

## 모의 광고·결제를 쓰는 빌드인가 (테스트가 릴리스를 흉내 낼 때 끈다).
var mock := OS.is_debug_build() or BmTest.on() \
		or (OS.has_feature("web") and preload("res://core/autoload/bm.gd").WEB_PREVIEW == "mock")
var mock_result := true  # 모의 광고·결제의 결과 (테스트가 실패를 흉내 낼 때 끈다)
var mock_ready := true  # 모의 광고가 준비됐는가
var _mock_owned := PackedStringArray()
var ads := AdmobAds.new()


func _ads_plugin_ready() -> bool:
	return ads.available()


## TODO: 구글 플레이 결제(/StoreKit) 플러그인 연결 여부로 바꾼다.
func _iap_plugin_ready() -> bool:
	return false


func supports_ads() -> bool:
	return _ads_plugin_ready() or mock


func supports_iap() -> bool:
	return _iap_plugin_ready() or mock


func rewarded_ready(placement := "") -> bool:
	if _ads_plugin_ready():
		return ads.ready(placement)
	return mock and mock_ready


func show_rewarded(placement: String) -> bool:
	if _ads_plugin_ready():
		return await ads.show(placement)
	if not mock or not mock_ready:
		return false
	await _wait(MOCK_AD_SEC)
	return mock_result


func purchase(sku: String) -> bool:
	if _iap_plugin_ready():
		# TODO: 결제 창 → 구매 토큰을 서버(Supabase)에서 확인 → 소모(consume)/승인(acknowledge)
		# → true. 앱이 꺼져 지급을 못 한 구매는 다음 실행 때 조회해 이어서 지급한다.
		return false
	if not mock:
		return false
	await _wait(MOCK_BUY_SEC)
	if mock_result and not sku in _mock_owned:
		_mock_owned.append(sku)
	return mock_result


func restore_purchases() -> PackedStringArray:
	if _iap_plugin_ready():
		return PackedStringArray()  # TODO: 스토어의 비소모성 구매 조회
	if not mock:
		return PackedStringArray()
	await _wait(MOCK_BUY_SEC)
	return _mock_owned


func price_text(sku: String) -> String:
	if _iap_plugin_ready():
		return ""  # TODO: 스토어가 준 formattedPrice
	var p: Dictionary = Bm.PRODUCTS.get(sku, {})
	return "₩" + UiKit.commas(int(p.krw)) if mock and not p.is_empty() else ""


func _wait(sec: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(sec).timeout

# TODO: unlock_achievement(Play Games/Game Center)


# --- 계정 로그인 (구글 · 애플) — docs/systems/account.md ----------------------------
# 구글은 어디서나, 애플은 iOS 에서만 보인다(원더 2026-12-04).
# 웹은 Cloud가 Supabase OAuth 리디렉트로 직접 처리하므로 여기를 거치지 않는다.
# Android/iOS 는 아래 이름의 엔진 싱글턴(플러그인)이 로그인 창을 띄우고 id_token 을
# 돌려준다. 플러그인이 없는 빌드는 "unsupported" — 설정 화면이 "준비 중"을 알린다.
#   AUTH_SINGLETON.signIn(provider: String, nonce_hash: String) -> void
#   signal sign_in_finished(result: Dictionary)  # native_sign_in() 반환 형식과 같다

const AUTH_SINGLETON := "CatTrisAuth"


func sign_in_providers() -> PackedStringArray:
	var out := PackedStringArray(["google"])
	if OS.get_name() == "iOS":
		out.append("apple")
	return out


func native_sign_in(provider: String, nonce_hash: String) -> Dictionary:
	if not Engine.has_singleton(AUTH_SINGLETON):
		return {"error": "unsupported"}
	var plugin: Object = Engine.get_singleton(AUTH_SINGLETON)
	plugin.call("signIn", provider, nonce_hash)
	var result: Variant = await Signal(plugin, "sign_in_finished")
	return result if result is Dictionary else {"error": "error"}
