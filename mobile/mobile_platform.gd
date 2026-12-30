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
const PlayBilling := preload("res://mobile/play_billing.gd")
const IosBilling := preload("res://mobile/ios_billing.gd")
const BmTest := preload("res://platform/bm_test.gd")
const PushNotify := preload("res://mobile/push/push_notify.gd")

var push: Node = null  ## mobile/push/push_notify.gd (앱에서만)


## 화면이 눕거나(휴대폰 웹) 정사각형에 가까워지면(폴드) 세로 판을 가운데에 둔다.
func setup() -> void:
	super()
	var win := (Engine.get_main_loop() as SceneTree).root
	win.size_changed.connect(func() -> void: ScreenFit.fit_window(win))
	ScreenFit.fit_window(win)
	ads.changed.connect(_on_store_changed)
	ads.start()
	billing.changed.connect(_on_store_changed)
	billing.recovered.connect(func(sku: String) -> void: Bm.grant_recovered(sku))
	billing.start(PackedStringArray(Bm.PRODUCTS.keys()))
	# 휴대폰 알림 (2026-12-15, docs/systems/push.md) — 앱(안드로이드·iOS)에서만. 웹·PC용 플레이 게임즈는 없다.
	if OS.get_name() in ["Android", "iOS"] and not Platform.is_play_pc():
		push = PushNotify.new()
		win.add_child.call_deferred(push)


func _on_store_changed() -> void:
	store_state_changed.emit()


func platform_name() -> String:
	return "mobile"


func notify_supported() -> bool:
	return push != null and push.supported()


func notify_set_enabled(on: bool) -> void:
	if push != null:
		push.set_enabled(on)
	else:
		super(on)


## 앱이 뜰 때·포그라운드로 돌아올 때 부르면 서버 세이브를 확인한다.
## (Cloud는 부팅 시 스스로 한 번 돌므로 여기서는 재동기화용.)
func sync_cloud_save() -> void:
	Cloud.sync()


# --- 보상형 광고 · 인앱결제 -----------------------------------------------------------
# 광고는 AdMob 애드온이 들어 있으면 admob_ads.gd가, 결제는 구글 플레이 결제 애드온이 있으면
# play_billing.gd가, iOS 는 StoreKit 플러그인이 있으면 ios_billing.gd가 맡는다.
# 플러그인이 없으면 **디버그 빌드에서만** 모의 광고·모의 결제로 성공 처리하고, 릴리스 빌드는
# supports_*()가 거짓이라 버튼이 전부 숨는다(공짜 캔 방지).

const MOCK_AD_SEC := 0.5
const MOCK_BUY_SEC := 0.3

## 모의 광고·결제를 쓰는 빌드인가 (테스트가 릴리스를 흉내 낼 때 끈다).
## CrazyGames 빌드는 광고·결제가 없다 — 모의 지급도 하지 않는다(버튼이 전부 숨는다, docs/systems/crazygames.md).
var mock := not preload("res://platform/crazy_games.gd").on() and (OS.is_debug_build() or BmTest.on() \
		or (OS.has_feature("web") and preload("res://core/autoload/bm.gd").WEB_PREVIEW == "mock"))
var mock_result := true  # 모의 광고·결제의 결과 (테스트가 실패를 흉내 낼 때 끈다)
var mock_ready := true  # 모의 광고가 준비됐는가
var _mock_owned := PackedStringArray()
var ads := AdmobAds.new()
var billing = IosBilling.new() if OS.get_name() == "iOS" else PlayBilling.new()


func _ads_plugin_ready() -> bool:
	return ads.available()


## 구글 플레이 결제 애드온이 있는 안드로이드 빌드인가 (연결 전이라도 참 — 버튼은 보이고, 값은 연결 뒤 채워진다).
func _iap_plugin_ready() -> bool:
	return billing.available()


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
		var ok: bool = await ads.show(placement)
		_recover_sound()
		return ok
	if not mock or not mock_ready:
		return false
	await _wait(MOCK_AD_SEC)
	return mock_result


## 광고가 끝나면(닫힘·실패·보상만 받음 모두) 소리 상태를 설정값대로 되돌린다 — Sfx.recover(), sound.md 6절.
func _recover_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var sfx: Node = tree.root.get_node_or_null("Sfx") if tree else null
	if sfx and sfx.has_method("recover"):
		sfx.recover()


func purchase(sku: String) -> bool:
	if _iap_plugin_ready():
		# 결제 창 → 소모(consume) 성공 → true. 앱이 꺼져 지급을 못 한 구매는 다음 연결 때
		# play_billing.gd 가 찾아 recovered → Bm.grant_recovered() 로 이어서 지급한다.
		# TODO: 구매 토큰 서버 확인 (서비스 계정 키가 생기면)
		return await billing.buy(sku)
	if not mock:
		return false
	await _wait(MOCK_BUY_SEC)
	if mock_result and not sku in _mock_owned:
		_mock_owned.append(sku)
	return mock_result


func restore_purchases() -> PackedStringArray:
	if _iap_plugin_ready():
		return PackedStringArray()  # 상품이 전부 소모성이라 되살릴 것이 없다
	if not mock:
		return PackedStringArray()
	await _wait(MOCK_BUY_SEC)
	return _mock_owned


func price_text(sku: String) -> String:
	if _iap_plugin_ready():
		return billing.price(sku)  # 스토어가 준 formatted_price (연결 전에는 빈 글자 → Bm 가격표)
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
	# 2026-12-15 정식 출시: 로그인 플러그인(CatTrisAuth)이 없는 빌드는 버튼을 아예 숨긴다 — 눌러도 "아직 로그인할 수 없음"만 나오므로.
	# 시험용으로 보이게 하려면 실행 인자 `--auth-buttons`. docs/systems/account.md
	if not Engine.has_singleton(AUTH_SINGLETON) and not OS.get_cmdline_user_args().has("--auth-buttons"):
		return PackedStringArray()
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
