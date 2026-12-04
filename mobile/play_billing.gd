extends RefCounted
## 구글 플레이 결제 어댑터 (godot-google-play-billing v3.3.0, Billing Library 9.1).
## 주의: class_name 붙이지 말 것 — 스팀·웹 빌드에서 mobile/ 이 빠진다.
##
## 애드온 스크립트를 경로로 load() 해서, 애드온이 없는 빌드에서도 파싱된다.
## 안드로이드 + 네이티브 싱글턴 `GodotGooglePlayBilling` 이 있을 때만 켜진다(available()).
##
## 상품은 전부 소모성으로 등록한다(캔 팩·스타터·VIP 30일 이용권, docs/systems/bm.md 3절).
## 그래서 구매 확인 = consume 성공이고, 소모까지 끝나야 지급한다.
## 앱이 꺼져 소모·지급을 못 한 구매는 다음 연결 때 query_purchases 로 찾아 이어서 지급한다(recovered 신호).
##
## 서버 영수증 확인은 아직 없다(플레이 API 서비스 계정 키를 만들 수 없음 — 조직 정책).
## 구매 토큰·주문 번호는 세이브의 `iap_orders` 에 남겨 나중에 대조할 수 있게 한다.

signal changed  # 연결·상품 정보가 바뀌었다 (가격 글자 다시 그리기)
signal recovered(sku: String)  # 예전에 결제했지만 지급하지 못한 구매를 이제 지급하라

const SINGLETON := "GodotGooglePlayBilling"
const CLIENT_PATH := "res://addons/GodotGooglePlayBilling/BillingClient.gd"
const OK := 0
const USER_CANCELED := 1
const ITEM_ALREADY_OWNED := 7
const PURCHASED := 1
const PENDING := 2
const BUY_TIMEOUT := 600.0  # 결제 창이 이만큼 지나도 답이 없으면 실패로 본다

var skus: PackedStringArray = []
var _client: Object = null
var _prices := {}  # sku → formatted_price
var _consuming := {}  # purchase_token → sku (지금 소모 중)
var _waiting := ""  # 지금 결제 창이 떠 있는 상품
var _result := -1  # -1 진행 중 · 0 실패 · 1 성공
var _retry := 0.0


func available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton(SINGLETON) \
			and ResourceLoader.exists(CLIENT_PATH)


func start(product_ids: PackedStringArray) -> void:
	skus = product_ids
	if not available() or _client != null:
		return
	var script: GDScript = load(CLIENT_PATH)
	_client = script.new()
	# BillingClient 는 Node — 신호만 쓰지만 트리에 붙여 수명을 엔진에 맡긴다.
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_client)
	_client.connect("connected", _on_connected)
	_client.connect("disconnected", _on_disconnected)
	_client.connect("connect_error", func(_code: int, _msg: String) -> void: _on_disconnected())
	_client.connect("query_product_details_response", _on_details)
	_client.connect("query_purchases_response", _on_purchases)
	_client.connect("on_purchase_updated", _on_purchase_updated)
	_client.connect("consume_purchase_response", _on_consumed)
	_client.call("start_connection")


func ready() -> bool:
	return _client != null and bool(_client.call("is_ready")) and not _prices.is_empty()


func price(sku: String) -> String:
	return str(_prices.get(sku, ""))


## 결제 창을 띄우고, 결제·소모가 모두 끝나면 참. 취소·실패·대기(PENDING)는 거짓.
func buy(sku: String) -> bool:
	if not ready() or _waiting != "":
		return false
	_waiting = sku
	_result = -1
	var launch: Dictionary = _client.call("purchase", sku)
	if int(launch.get("response_code", OK)) != OK:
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


# --- 신호 처리 -----------------------------------------------------------------------

func _on_connected() -> void:
	_client.call("query_product_details", skus, 0)  # 0 = INAPP
	_client.call("query_purchases", 0)


func _on_disconnected() -> void:
	if _waiting != "":
		_result = 0
	_retry = minf(maxf(_retry * 2.0, 5.0), 300.0)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.create_timer(_retry).timeout
	if _client != null and not bool(_client.call("is_ready")):
		_client.call("start_connection")


func _on_details(res: Dictionary) -> void:
	if int(res.get("response_code", -1)) != OK:
		return
	_retry = 0.0
	for d: Dictionary in res.get("product_details", []):
		var offers: Array = d.get("one_time_purchase_offer_details_list", [])
		if not offers.is_empty() and offers[0] is Dictionary:
			_prices[str(d.get("product_id", ""))] = str(offers[0].get("formatted_price", ""))
	changed.emit()


## 시작할 때 찾은, 아직 소모하지 않은 구매 — 지급이 빠진 것이다.
func _on_purchases(res: Dictionary) -> void:
	if int(res.get("response_code", -1)) != OK:
		return
	for p: Dictionary in res.get("purchases", []):
		_handle(p, true)


func _on_purchase_updated(res: Dictionary) -> void:
	var code := int(res.get("response_code", -1))
	if code != OK:
		if _waiting != "":
			_result = 0
		if code == ITEM_ALREADY_OWNED:
			_client.call("query_purchases", 0)  # 소모 안 된 예전 구매 — 찾아서 이어 지급
		return
	var mine := false
	for p: Dictionary in res.get("purchases", []):
		if _waiting in _ids(p):
			mine = true
		_handle(p, not (_waiting in _ids(p)))
	if not mine and _waiting != "":
		_result = 0


func _handle(p: Dictionary, background: bool) -> void:
	var ids := _ids(p)
	if ids.is_empty():
		return
	var sku := ids[0]
	var token := str(p.get("purchase_token", ""))
	if int(p.get("purchase_state", 0)) != PURCHASED or token == "":
		if not background:
			_result = 0  # PENDING(편의점 결제 등) — 결제가 끝나면 다음 실행 때 query_purchases 가 지급한다
		return
	if _consuming.has(token):
		return
	_consuming[token] = {"sku": sku, "bg": background, "order": str(p.get("order_id", ""))}
	_client.call("consume_purchase", token)


func _on_consumed(res: Dictionary) -> void:
	var token := str(res.get("token", ""))
	var info: Dictionary = _consuming.get(token, {})
	_consuming.erase(token)
	var ok := int(res.get("response_code", -1)) == OK and not info.is_empty()
	if ok:
		_log_order(str(info.sku), str(info.order), token)
	if not info.is_empty() and not bool(info.bg) and str(info.sku) == _waiting:
		_result = 1 if ok else 0
	elif ok:
		recovered.emit(str(info.sku))


func _log_order(sku: String, order: String, token: String) -> void:
	GameState.iap_orders.append({"sku": sku, "order": order, "token": token,
			"at": int(Time.get_unix_time_from_system())})


func _ids(p: Dictionary) -> PackedStringArray:
	var v: Variant = p.get("product_ids", PackedStringArray())
	return PackedStringArray(v) if (v is Array or v is PackedStringArray) else PackedStringArray()
