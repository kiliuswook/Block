extends Node
## 모바일 알림 (2026-12-15, docs/systems/push.md) — 안드로이드·iOS 앱에서만 돈다(mobile_platform.setup 이 루트에 붙인다).
##
## 두 갈래:
##   ① 행동력 가득 참 = 기기 안 예약 알림(로컬). 앱이 뒤로 갈 때 "가득 찰 시각"에 하나 예약하고, 앞으로 오면 지운다.
##      플러그인: Notification Scheduler (godot-mobile-plugins/godot-notification-scheduler, MIT) — 전역 클래스 NotificationScheduler.
##   ② 우편 도착 = 서버가 보내는 원격 푸시(FCM, iOS 는 FCM → APNs). 앱은 토큰을 서버 push_tokens 에 올리기만 한다.
##      플러그인: Godotx Firebase (godot-x/firebase, MIT) — 엔진 싱글턴 GodotxFirebaseCore · GodotxFirebaseMessaging.
##
## 2026-12-16 설치: Notification Scheduler v5.2 · Godotx Firebase 2.4.1(core·messaging) — 둘 다 Godot 4.6 용 판.
## 플러그인 네이티브 쪽(엔진 싱글턴)이 빌드에 없으면 아무것도 하지 않는다 — supported() 가 거짓이라 설정 줄도 숨는다.
## 원격 푸시는 프로젝트 설정 cattris/push/remote 가 참일 때만 켠다 — Firebase 설정 파일(google-services.json ·
## GoogleService-Info.plist)이 들어가기 전에 Firebase 를 초기화하면 iOS 는 앱이 죽는다.


## 알림 id (로컬 예약)
const ID_ENERGY := 1001
## 안드로이드 알림 채널
const CHANNEL_ID := "cattris_main"
## 가득 찰 때까지 이보다 짧으면 예약하지 않는다(곧 앱을 다시 열 시간) ⚠ 제안값
const MIN_DELAY_SEC := 120
## 밤 알림 피하기 ⚠ 제안값 — 가득 차는 시각이 이 사이(기기 시간대)면 아침 QUIET_TO 시로 미룬다.
## 정보통신망법 제50조: 영리 목적 광고성 알림은 21시~8시에 따로 동의를 받아야 한다. 행동력 알림이 광고성인지 애매해 보수적으로 피한다.
const QUIET_FROM := 21
const QUIET_TO := 8
## 로컬 알림 플러그인의 전역 클래스 이름 / 원격 푸시 플러그인 싱글턴
const LOCAL_CLASS := "NotificationScheduler"
const FB_CORE := "GodotxFirebaseCore"
const FB_MSG := "GodotxFirebaseMessaging"
## 로컬 알림 플러그인의 네이티브 싱글턴 (안드로이드 AAR · iOS xcframework)
const LOCAL_SINGLETON := "NotificationSchedulerPlugin"
## 원격 푸시 켜기 (Firebase 설정 파일을 넣은 뒤 true)
const REMOTE_SETTING := "cattris/push/remote"

## 시험용: 실제 플러그인 대신 예약 기록만 남긴다 (tests/test_push.gd)
var fake := false
var fake_log: Array = []  ## [["schedule", id, title, body, delay] | ["cancel", id]]
var fake_token := ""

var _local: Node = null  # NotificationScheduler 노드
var _local_ready := false
var _msg: Object = null  # GodotxFirebaseMessaging
var _token := ""
var _msg_started := false
var _sent_token := ""  # 마지막으로 서버에 올린 "토큰|켜짐|언어"
var _scheduled := false


func _ready() -> void:
	name = "PushNotify"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_local()
	_setup_remote()


# --- 밖에서 부르는 것 -------------------------------------------------------------------


## 알림을 쓸 수 있는 빌드인가 (로컬이나 원격 플러그인 중 하나라도 있으면).
func supported() -> bool:
	return fake or _local != null or _msg != null


## 설정에서 켜고 끌 때 — 끄면 예약을 지우고 서버에도 '끔'을 올린다(우편 푸시가 안 온다).
func set_enabled(on: bool) -> void:
	GameState.push_on = on
	GameState.save_game()
	if not on:
		cancel_energy()
	_upload_token()


## 로비가 섰을 때(title_mobile) — 한 판이라도 해 본 뒤 처음 로비에서 한 번만 권한을 묻는다.
## 첫 실행 화면에서 바로 묻지 않는 것은, 알림이 왜 필요한지(행동력이 줄었다) 본 뒤에 묻는 편이 허락을 더 받기 때문이다.
func on_lobby() -> void:
	if not supported() or not GameState.push_on:
		return
	if not GameState.push_asked and Bm.energy() < Bm.ENERGY_MAX:
		GameState.push_asked = true
		GameState.save_game()
		_ask_permission()
	elif GameState.push_asked:
		_remote_permission()  # 이미 정한 사람은 창 없이 바로 결과가 온다 — 토큰을 다시 받는다


## 앱이 뒤로 간다 → 행동력이 가득 찰 시각에 알림 하나.
func schedule_energy() -> void:
	cancel_energy()
	if not GameState.push_on or not supported() or not Bm.plays_on():
		return
	var sec := energy_delay(Bm.energy_full_sec(), int(Time.get_unix_time_from_system()))
	var test_sec := _debug_test_sec()
	if test_sec > 0:
		sec = test_sec  # 디버그 빌드 기기 시험: 행동력과 상관없이 n초 뒤 (docs/systems/push.md 7절)
	if sec <= 0:
		return
	_local_schedule(ID_ENERGY, tr("PUSH_ENERGY_TITLE"), tr("PUSH_ENERGY_BODY"), sec)
	_scheduled = true


## 앱이 앞으로 왔다 → 예약한 것을 지운다(앱 안에서는 알림이 필요 없다).
func cancel_energy() -> void:
	if _scheduled or fake:
		_local_cancel(ID_ENERGY)
	_scheduled = false


## 가득 찰 때까지 남은 초(full_sec)와 지금(now, 유닉스 초) → 실제 예약할 초. 0 = 예약 안 함.
## 밤(QUIET_FROM~QUIET_TO)에 떨어지면 아침 QUIET_TO 시 정각으로 미룬다.
static func energy_delay(full_sec: int, now: int) -> int:
	if full_sec < MIN_DELAY_SEC:
		return 0
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := now + full_sec
	var local := at + bias
	var hour := (local % 86400) / 3600
	if hour >= QUIET_FROM or hour < QUIET_TO:
		var day0 := local - local % 86400  # 그날 0시(현지)
		var morning := day0 + QUIET_TO * 3600
		if hour >= QUIET_FROM:
			morning += 86400
		at = morning - bias
	return at - now


## 디버그 빌드에서만: 실행 인자 --push-test=<초> 나 파일 user://push_test_sec(안에 초) 가 있으면
## 앱이 뒤로 갈 때 행동력과 상관없이 그 초 뒤에 행동력 알림을 예약한다.
## 안드로이드 디버그 APK: adb shell "echo 20 | run-as com.wonderwheel.cattris sh -c 'cat > files/push_test_sec'"
func _debug_test_sec() -> int:
	if not OS.is_debug_build():
		return 0
	for a: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--push-test="):
			return maxi(1, a.get_slice("=", 1).to_int())
	if FileAccess.file_exists("user://push_test_sec"):
		return maxi(1, FileAccess.get_file_as_string("user://push_test_sec").strip_edges().to_int())
	return 0


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile") or fake:
				schedule_energy()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			cancel_energy()


# --- 로컬 알림 (Notification Scheduler) --------------------------------------------------


func _setup_local() -> void:
	if not Engine.has_singleton(LOCAL_SINGLETON):
		return
	var path := ""
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == LOCAL_CLASS:
			path = str(c.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var script: Variant = load(path)
	if not (script is Script):
		return
	_local = (script as Script).new()
	add_child(_local)
	if _local.has_signal("initialization_completed"):
		_local.connect("initialization_completed", _on_local_init)
	if _local.has_method("initialize"):
		_local.call("initialize")
	else:
		_on_local_init()


func _on_local_init() -> void:
	_local_ready = true
	# 안드로이드 8+ 는 채널이 있어야 뜬다 (iOS 는 무시)
	var nc_path := _class_path("NotificationChannel")
	if nc_path != "" and _local.has_method("create_notification_channel"):
		var ch: Object = (load(nc_path) as Script).new()
		ch.call("set_id", CHANNEL_ID)
		ch.call("set_name", tr("PUSH_CHANNEL_NAME"))
		ch.call("set_description", tr("PUSH_CHANNEL_DESC"))
		ch.call("set_importance", 3)  # NotificationChannel.Importance.DEFAULT — 빼면 채널이 안 만들어진다(2026-12-16 에뮬레이터)
		ch.call("set_badge_enabled", true)
		var err: int = _local.call("create_notification_channel", ch)
		print("[Push] channel %s err=%d" % [CHANNEL_ID, err])


func _local_schedule(id: int, title: String, body: String, delay: int) -> void:
	if fake:
		fake_log.append(["schedule", id, title, body, delay])
		return
	if _local == null or not _local_ready:
		return
	var nd_path := _class_path("NotificationData")
	if nd_path == "":
		return
	var d: Object = (load(nd_path) as Script).new()
	d.call("set_id", id)
	d.call("set_channel_id", CHANNEL_ID)
	d.call("set_title", title)
	d.call("set_content", body)
	d.call("set_delay", delay)
	_local.call("schedule", d)


func _local_cancel(id: int) -> void:
	if fake:
		fake_log.append(["cancel", id])
		return
	if _local != null and _local_ready:
		_local.call("cancel", id)


func _class_path(cls: String) -> String:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == cls:
			return str(c.get("path", ""))
	return ""


# --- 권한 ------------------------------------------------------------------------------


func _ask_permission() -> void:
	if fake:
		fake_log.append(["ask"])
		return
	# iOS 는 한 번 물으면 로컬·원격 모두 풀린다. 원격 플러그인이 있으면 그쪽이 묻고(APNs 등록까지), 없으면 로컬 플러그인이 묻는다.
	if _msg != null:
		_remote_permission()
	elif _local != null and _local.has_method("request_post_notifications_permission"):
		if not bool(_local.call("has_post_notifications_permission")):
			_local.call("request_post_notifications_permission")


# --- 원격 푸시 (Godotx Firebase Messaging) -------------------------------------------------


func _setup_remote() -> void:
	var on := bool(ProjectSettings.get_setting(REMOTE_SETTING, false))
	# 안드로이드만 따로 켠다 — iOS 는 GoogleService-Info.plist 없이 켜면 앱이 꺼진다 (기능 태그 덮어쓰기 .android 는 이 설정에 먹지 않았다)
	if OS.get_name() == "Android" and bool(ProjectSettings.get_setting(REMOTE_SETTING + "_android", false)):
		on = true
	if OS.is_debug_build():
		print("[Push] remote setting=%s msg=%s" % [on, Engine.has_singleton(FB_MSG)])
	if not on:
		return
	if not Engine.has_singleton(FB_MSG):
		return
	_msg = Engine.get_singleton(FB_MSG)
	_msg.connect("messaging_permission_granted", func() -> void: _msg.call("get_token"))
	_msg.connect("messaging_permission_denied", func() -> void: print("[Push] fcm permission denied"))
	_msg.connect("messaging_token_received", _on_token)
	_msg.connect("messaging_message_received", _on_message)
	_msg.connect("messaging_error", func(e: Variant = null) -> void: print("[Push] fcm error ", e))
	if Cloud.has_signal("auth_changed"):
		Cloud.auth_changed.connect(func(_ok: bool) -> void: _upload_token())
	# 코어가 다 뜬 뒤에 메시징을 켠다 — 먼저 켜면 firebase_not_initialized 로 토큰이 안 온다
	if Engine.has_singleton(FB_CORE):
		var core: Object = Engine.get_singleton(FB_CORE)
		core.connect("core_initialized", func(_ok: Variant = null) -> void: _start_messaging())
		core.call("initialize")
		get_tree().create_timer(5.0).timeout.connect(_start_messaging)  # 신호를 못 받아도 5초 뒤엔 켠다
	else:
		_start_messaging()


func _start_messaging() -> void:
	if _msg_started:
		return
	_msg_started = true
	_msg.call("initialize")
	if GameState.push_asked:
		_remote_permission()


## 권한을 묻는다 — 이미 정했으면 창 없이 결과 신호만 온다(README: 앱을 열 때마다 불러도 된다).
func _remote_permission() -> void:
	if _msg != null:
		_msg.call("request_permission")


func _on_token(token: String) -> void:
	print("[Push] fcm token received (%d chars)" % token.length())
	_token = token
	_upload_token()


## 앱이 켜져 있을 때 온 푸시 — 알림 대신 우편함을 바로 다시 받는다(빨간 점).
func _on_message(_title: String, _body: String) -> void:
	Cloud.mail_arrived.emit()


## 토큰 · 켜짐 · 언어를 서버 push_tokens 에 올린다 (같은 값이면 다시 안 올린다).
func _upload_token() -> void:
	var token := fake_token if fake else _token
	if token == "":
		return
	var lang := TranslationServer.get_locale()
	var key := "%s|%s|%s" % [token, GameState.push_on, lang]
	if key == _sent_token:
		return
	var plat := "ios" if OS.get_name() == "iOS" else "android"
	var ok: bool = await Cloud.push_register(token, plat, lang, GameState.push_on)
	print("[Push] token upload ok=%s" % ok)
	if ok:
		_sent_token = key
