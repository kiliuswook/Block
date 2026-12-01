extends PlatformBase
## BM 확인 모드(`?bm=test`)의 PC 웹 구현 — 광고와 결제를 전부 모의로 성공시킨다.
## 모바일 웹은 mobile/mobile_platform.gd 의 모의 모드를 그대로 쓴다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const MOCK_AD_SEC := 0.5
const MOCK_BUY_SEC := 0.3

var _owned := PackedStringArray()


func platform_name() -> String:
	return "bm-test"


func supports_iap() -> bool:
	return true


func supports_ads() -> bool:
	return true


func rewarded_ready(_placement := "") -> bool:
	return true


func show_rewarded(_placement: String) -> bool:
	await _wait(MOCK_AD_SEC)
	return true


func purchase(sku: String) -> bool:
	await _wait(MOCK_BUY_SEC)
	if not sku in _owned:
		_owned.append(sku)
	return true


func restore_purchases() -> PackedStringArray:
	await _wait(MOCK_BUY_SEC)
	return _owned


func price_text(sku: String) -> String:
	var p: Dictionary = Bm.PRODUCTS.get(sku, {})
	return "₩" + UiKit.commas(int(p.krw)) if not p.is_empty() else ""


func _wait(sec: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(sec).timeout
