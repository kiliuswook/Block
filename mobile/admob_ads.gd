extends RefCounted
## AdMob 보상형 광고 — Poing Studios `godot-admob-plugin` v5.1.0 애드온 API에 맞춘 어댑터.
## 명세·광고 ID 표는 docs/systems/bm.md 2·4절. 아는 쪽은 mobile_platform.gd 하나뿐이다.
##
## 애드온이 없어도 파싱되게 애드온 클래스(MobileAds, RewardedAdLoader …)를 이름으로 쓰지 않고
## 경로로 load() 한다. 애드온이 없거나 안드로이드가 아니면 available()이 거짓이고 아무 일도 안 한다.
## 광고 단위 ID는 project.godot의 `cattris/ads/android/<자리 id>`.

signal changed  # 준비 상태가 바뀌었다

const SETTING_ANDROID := "cattris/ads/android/"
const SETTING_IOS := "cattris/ads/ios/"
const FORCE_TEST := "cattris/ads/force_test"  # 릴리스 빌드에서도 테스트 광고 (CI 가 켠다)
## 무료 뽑기 free_gacha·free_gear 는 2026-12-13 다시 광고 (캐릭터 10장·장비 1장, 하루 한 번) — 단위는 project.godot 에서
## daily_can 단위를 같이 쓴다(more_plays 가 revive 단위를 쓰는 것처럼). 따로 보려면 AdMob 에 단위를 만들어 값만 바꾼다.
const PLACEMENTS: Array[String] = ["gold2x", "daily_can", "levelup2x", "revive", "more_plays", "free_gacha",
		"free_gear"]
## 구글 공개 테스트 단위(보상형) — 디버그 빌드는 늘 이것을 쓴다.
const TEST_UNIT := "ca-app-pub-3940256099942544/5224354917"
const TEST_UNIT_IOS := "ca-app-pub-3940256099942544/1712485313"

const SINGLETON := "PoingGodotAdMobRewardedAd"
const API := "res://addons/admob/gdscript/src/api/"
const SCRIPTS := {
	"mobile_ads": API + "MobileAds.gd",
	"init_listener": API + "listeners/OnInitializationCompleteListener.gd",
	"loader": API + "RewardedAdLoader.gd",
	"request": API + "core/AdRequest.gd",
	"load_callback": API + "listeners/RewardedAdLoadCallback.gd",
	"full_screen": API + "listeners/FullScreenContentCallback.gd",
	"reward_listener": API + "listeners/OnUserEarnedRewardListener.gd",
}

const EXPIRE_MSEC := 55 * 60 * 1000  # 불러 둔 광고는 1시간이면 만료된다
const RETRY_MIN := 30.0  # 불러오기 실패 뒤 다시 시도까지(초) — 실패할 때마다 두 배
const RETRY_MAX := 600.0

var show_wait := 10  # 광고 화면이 이만큼(초) 안에 안 뜨면 실패로 본다
var reward_grace := 0.5  # 닫힘 신호가 보상 신호보다 먼저 온 경우 기다려 주는 시간(초)
## 디버그 빌드, 또는 `cattris/ads/force_test` 가 켜진 빌드(Codemagic `ios-testflight-testads`)는
## 구글 공개 테스트 단위를 쓴다 — TestFlight 에서 광고·보상을 확인하는 용도. bm.md 2절.
var test_ads := OS.is_debug_build() or bool(ProjectSettings.get_setting(FORCE_TEST, false))  # 테스트가 릴리스를 흉내 낼 때 끈다
var _mods := {}  # SCRIPTS를 읽은 것 (테스트가 가짜를 끼운다)
var _ads := {}  # 자리 id -> {"ad", "at"}
var _loading := {}  # 자리 id -> true (재시도 대기 중에도 남는다)
var _retry := {}  # 자리 id -> 다음 재시도까지 초


func _ios() -> bool:
	return OS.get_name() == "iOS"


func _setting() -> String:
	return SETTING_IOS if _ios() else SETTING_ANDROID


func app_id() -> String:
	return str(ProjectSettings.get_setting(_setting() + "app_id", ""))


## 자리의 광고 단위 ID. 모르는 자리·빈 설정이면 빈 문자열.
func unit_id(placement: String) -> String:
	if not placement in PLACEMENTS:
		return ""
	var id := str(ProjectSettings.get_setting(_setting() + placement, ""))
	if test_ads and id != "":
		return TEST_UNIT_IOS if _ios() else TEST_UNIT
	return id


## 애드온과 네이티브 라이브러리가 둘 다 들어 있는 빌드인가.
func available() -> bool:
	if not _mods.is_empty():
		return true
	if not OS.get_name() in ["Android", "iOS"] or not Engine.has_singleton(SINGLETON):
		return false
	for path: String in SCRIPTS.values():
		if not ResourceLoader.exists(path):
			return false
	for key: String in SCRIPTS:
		_mods[key] = load(SCRIPTS[key])
	return true


## SDK 초기화 → 자리마다 광고를 미리 불러온다. 앱 시작 때 한 번.
## TODO(출시 전): 유럽 동의 창(UMP)을 먼저 띄우고 나서 초기화한다 — bm.md 5절.
func start() -> void:
	if not available():
		return
	if _ios():
		# 광고가 화면을 덮는 동안 Godot 를 멈춤(오디오 출력 정지) → 닫히면 다시 켬(오디오 출력 재시작).
		# 끄면(기본값) 게임이 광고 뒤에서 계속 돌고, 소리 있는 광고가 끝날 때 SDK 가 오디오 세션을
		# 바꾸거나 끄면 Godot 출력이 멈춘 채로 남는다 — 2026-12-16 아이폰 "광고 뒤 소리 꺼짐". sound.md 6절.
		_mods.mobile_ads.set_ios_app_pause_on_background(true)
	var l: Object = _mods.init_listener.new()
	l.on_initialization_complete = func(_status: Variant) -> void: load_all()
	_mods.mobile_ads.initialize(l)


func load_all() -> void:
	for p in PLACEMENTS:
		_load(p)


## 빈 문자열이면 아무 자리나 하나라도 준비됐는가.
func ready(placement := "") -> bool:
	if placement == "":
		return PLACEMENTS.any(func(p: String) -> bool: return ready(p))
	if not _ads.has(placement):
		return false
	if Time.get_ticks_msec() - int(_ads[placement].at) < EXPIRE_MSEC:
		return true
	_ads[placement].ad.destroy()
	_ads.erase(placement)
	_load(placement)
	return false


## 광고를 틀고 끝날 때까지 기다린다. **보상 지급 신호가 왔을 때만** 참.
func show(placement: String) -> bool:
	if placement == "" or not ready(placement):
		return false
	var ad: Object = _ads[placement].ad
	_ads.erase(placement)
	var st := {"shown": false, "closed": false, "earned": false}
	var full: Object = _mods.full_screen.new()
	full.on_ad_showed_full_screen_content = func() -> void: st.shown = true
	full.on_ad_dismissed_full_screen_content = func() -> void: st.closed = true
	full.on_ad_failed_to_show_full_screen_content = func(err: Object) -> void:
		_warn("표시 실패", placement, err)
		st.closed = true
	ad.full_screen_content_callback = full
	var listener: Object = _mods.reward_listener.new()
	listener.on_user_earned_reward = func(_item: Variant) -> void: st.earned = true
	ad.show(listener)
	# 네이티브 쪽에 광고가 없으면 신호가 하나도 안 온다 — 1초씩 나눠 세어, 앱이 멈췄다
	# 돌아온 첫 프레임의 큰 델타 때문에 한 번에 시간 초과가 나지 않게 한다.
	var left := show_wait
	while left > 0 and not (st.shown or st.closed or st.earned):
		await _wait(1.0)
		left -= 1
	if st.shown or st.earned:
		while not st.closed:
			await _tree().process_frame
		if not st.earned:
			await _wait(reward_grace)
	ad.destroy()
	_load(placement)
	changed.emit()
	return st.earned


func _load(placement: String) -> void:
	var unit := unit_id(placement)
	if unit == "" or _loading.has(placement) or _ads.has(placement):
		return
	_loading[placement] = true
	var cb: Object = _mods.load_callback.new()
	cb.on_ad_loaded = func(ad: Object) -> void:
		_loading.erase(placement)
		_retry.erase(placement)
		_ads[placement] = {"ad": ad, "at": Time.get_ticks_msec()}
		changed.emit()
	cb.on_ad_failed_to_load = func(err: Object) -> void:
		_warn("불러오기 실패", placement, err)
		var sec: float = _retry.get(placement, RETRY_MIN)
		_retry[placement] = minf(sec * 2.0, RETRY_MAX)
		await _wait(sec)
		_loading.erase(placement)
		_load(placement)
	_mods.loader.new().load(unit, _mods.request.new(), cb)


func _warn(what: String, placement: String, err: Object) -> void:
	push_warning("[AdMob] %s (%s): %s" % [what, placement,
			str(err.get("message")) if err != null else ""])


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _wait(sec: float) -> void:
	await _tree().create_timer(sec).timeout
