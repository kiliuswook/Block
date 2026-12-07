extends RefCounted
## App Store 결제 어댑터 (StoreKit 2, hrk4649/godot_ios_plugin_iap 0.3.0 — ios/plugins/ios-in-app-purchase).
## 주의: class_name 붙이지 말 것 — 스팀·웹 빌드에서 mobile/ 이 빠진다.
##
## play_billing.gd 와 같은 꼴(available·start·ready·price·buy, 신호 changed·recovered)이라
## mobile_platform.gd 가 OS 만 보고 둘 중 하나를 고른다.
## iOS + 네이티브 싱글턴 `IOSInAppPurchase` 가 있을 때만 켜진다.
##
## 상품은 전부 소모성(ASC 에 같은 id 로 등록, tools/asc_iap.py). 플러그인이 거래를 검증한 뒤
## finish 까지 하고 "success" 를 알려 준다 — 그래서 success = 지급.
## 결제 창 밖에서 끝난 거래(승인 대기였던 구매, 앱이 꺼졌던 구매)는 Transaction.updates /
## proceedUnfinishedTransactions 로 "purchase" 응답이 따로 오고, 그건 recovered 로 지급한다.
##
## 서버 영수증 확인은 아직 없다. 거래 JWS 를 세이브의 `iap_orders` 에 남겨 나중에 대조할 수 있게 한다.

signal changed
signal recovered(sku: String)

const SINGLETON := "IOSInAppPurchase"
const BUY_TIMEOUT := 600.0

var skus: PackedStringArray = []
var _iap: Object = null
var _prices := {}
var _waiting := ""
var _result := -1  # -1 진행 중 · 0 실패 · 1 성공
var _seen := {}  # 이미 지급한 거래 jws (같은 알림이 두 번 와도 한 번만)


func available() -> bool:
	return OS.get_name() == "iOS" and Engine.has_singleton(SINGLETON)


func start(product_ids: PackedStringArray) -> void:
	skus = product_ids
	if not available() or _iap != null:
		return
	_iap = Engine.get_singleton(SINGLETON)
	# 플러그인이 Swift Task(다른 스레드)에서 신호를 쏠 수 있어 다음 프레임 메인 스레드로 미룬다.
	_iap.connect("response", _on_response, CONNECT_DEFERRED)
	_iap.call("request", "startUpdateTask", {})
	_iap.call("request", "products", {"productIDs": Array(skus)})
	_iap.call("request", "proceedUnfinishedTransactions", {})


func ready() -> bool:
	return _iap != null and not _prices.is_empty()


func price(sku: String) -> String:
	return str(_prices.get(sku, ""))


## 결제 창을 띄우고 결제가 확인되면 참. 취소·실패·승인 대기는 거짓.
func buy(sku: String) -> bool:
	if not ready() or _waiting != "":
		return false
	_waiting = sku
	_result = -1
	if int(_iap.call("request", "purchase", {"productID": sku})) != 0:
		_waiting = ""
		return false
	var tree := Engine.get_main_loop() as SceneTree
	var t := 0.0
	while _result < 0 and t < BUY_TIMEOUT:
		await tree.process_frame
		t += tree.root.get_process_delta_time()
	var ok := _result == 1
	_waiting = ""
	_result = -1
	return ok


func _on_response(res_name: String, data: Variant) -> void:
	var d: Dictionary = data if data is Dictionary else {}
	match res_name:
		"products":
			if str(d.get("result", "")) != "success":
				await (Engine.get_main_loop() as SceneTree).create_timer(10.0).timeout
				_iap.call("request", "products", {"productIDs": Array(skus)})
				return
			for p: Variant in d.get("products", []):
				if p is Dictionary:
					_prices[str(p.get("id", ""))] = str(p.get("displayPrice", ""))
			changed.emit()
		"purchase":
			_on_purchase(d)


func _on_purchase(d: Dictionary) -> void:
	var status := str(d.get("result", ""))
	var sku := str(d.get("productID", ""))
	if status != "success" or sku == "":
		if _waiting != "" and (sku == "" or sku == _waiting) and status != "":
			_result = 0  # 취소·대기·오류
		return
	var jws := str(d.get("jwsRepresentation", ""))
	if jws != "" and _seen.has(jws):
		return
	if jws != "":
		_seen[jws] = true
	GameState.iap_orders.append({"sku": sku, "order": _tx_id(d),
			"token": "", "store": "appstore",
			"at": int(Time.get_unix_time_from_system())})
	if sku == _waiting and _result < 0:
		_result = 1
	else:
		recovered.emit(sku)


func _tx_id(d: Dictionary) -> String:
	var j: Variant = JSON.parse_string(str(d.get("json", "")))
	return str(j.get("transactionId", "")) if j is Dictionary else ""
