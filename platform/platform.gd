extends Node
## Platform autoload — 실행 중인 빌드에 맞는 플랫폼 구현체를 선택.
## 게임 코드는 Platform.impl 또는 아래 위임 메서드만 호출하고,
## 스팀/모바일 구현체(steam/, mobile/)를 preload로 직접 참조하지 말 것
## (익스포트 필터로 반대 플랫폼 리소스가 빌드에서 제외되므로 파싱이 깨짐).

const BmTest := preload("res://platform/bm_test.gd")
const ScreenFit := preload("res://core/scripts/screen_fit.gd")

var impl: PlatformBase


func _ready() -> void:
	# autoload는 boot.gd보다 먼저 도므로 dev_platform을 못 본다 — 개발 중
	# 스팀/모바일 구현체를 쓰려면 커맨드라인 인자로 강제한다 (boot.gd와 같은 규칙).
	var path := ""
	if OS.has_feature("steam") or _forced("--steam"):
		path = "res://steam/steam_platform.gd"
	elif OS.has_feature("mobile") or _forced("--mobile"):
		path = "res://mobile/mobile_platform.gd"
	elif BmTest.on():
		path = "res://platform/mock_store_platform.gd"
	# 익스포트 필터로 빠진 구현체를 강제로 부르면 null이 오므로 존재를 확인한다.
	impl = load(path).new() if path != "" and ResourceLoader.exists(path) \
			else PlatformBase.new()
	# PC용 Google Play Games 가로 화면 (docs/systems/play_pc.md 9~11절) — 구현체 setup() 이
	# 창 맞춤(ScreenFit.fit_window)을 하기 전에 정한다. 2026-12-16 원더: PC 도 휴대폰과 같은 세로 화면으로
	# → `PLAY_PC_LANDSCAPE` 가 거짓이면 쓰지 않는다(가로 코드는 남겨 둠, 시험은 `-- --play-pc-land`).
	if path.ends_with("mobile_platform.gd") and is_play_pc() \
			and (ScreenFit.PLAY_PC_LANDSCAPE or _forced("--play-pc-land")):
		ScreenFit.landscape = true
		if OS.get_name() == "Android":
			DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	impl.setup()
	print("[Platform] ", impl.platform_name(), " (Play PC)" if is_play_pc() else "")
	# 스팀 페르소나 같은 계정 이름이 있으면 그걸 내 이름으로 삼는다
	# (autoload 순서상 GameState._ready 때는 아직 스팀이 안 떠 있다).
	GameState.adopt_platform_name()
	if BmTest.on():
		_show_test_banner()


## BM 확인 모드 — 실제 결제·광고가 아님을 화면 맨 위에 늘 띄운다 (누름은 통과).
func _show_test_banner() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var band := Label.new()
	band.text = tr("BM_TEST_BANNER")
	band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	band.offset_bottom = 40.0
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.clip_text = true
	band.add_theme_font_size_override("font_size", 32)
	band.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("c62828")
	band.add_theme_stylebox_override("normal", sb)
	layer.add_child(band)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if impl != null:
			impl.shutdown()


## `-- --steam`(사용자 인자)도 `--steam`(구분자 없이)도 허용 — boot.gd와 동일.
func _forced(flag: String) -> bool:
	return flag in OS.get_cmdline_user_args() or flag in OS.get_cmdline_args()


func platform_name() -> String:
	return impl.platform_name()


var _play_pc := -1

## PC용 Google Play Games(윈도우에서 돌아가는 안드로이드 앱)인가 — docs/systems/play_pc.md.
## 안드로이드 PackageManager 의 HPE_EXPERIENCE 기능으로 판단한다(구글 공식 방법).
func is_play_pc() -> bool:
	if _play_pc < 0:
		_play_pc = 1 if (_forced("--play-pc") or _forced("--play-pc-land")) else 0  # 데스크톱에서 흉내: -- --mobile --play-pc (가로는 --play-pc-land)
		if _play_pc == 0 and OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
			var act: Object = Engine.get_singleton("AndroidRuntime").getActivity()
			if act != null and act.getPackageManager().hasSystemFeature(
					"com.google.android.play.feature.HPE_EXPERIENCE"):
				_play_pc = 1
	return _play_pc == 1


func unlock_achievement(id: String) -> void:
	impl.unlock_achievement(id)


func sync_cloud_save() -> void:
	impl.sync_cloud_save()


func supports_iap() -> bool:
	return impl.supports_iap()


func supports_ads() -> bool:
	return impl.supports_ads()


## 휴대폰 알림을 쓸 수 있는가 (설정 '알림' 줄). 시험·캡처는 실행 인자 `--notify-row` 로 줄을 보인다.
func notify_supported() -> bool:
	return impl.notify_supported() or OS.get_cmdline_user_args().has("--notify-row")


func notify_set_enabled(on: bool) -> void:
	impl.notify_set_enabled(on)


func rewarded_ready(placement := "") -> bool:
	return impl.rewarded_ready(placement)


func show_rewarded(placement: String) -> bool:
	return await impl.show_rewarded(placement)


func purchase(sku: String) -> bool:
	return await impl.purchase(sku)


func restore_purchases() -> PackedStringArray:
	return await impl.restore_purchases()


func price_text(sku: String) -> String:
	return impl.price_text(sku)


# --- 리더보드 (계약 설명은 platform_base.gd 참고) --------------------------------

func has_leaderboards() -> bool:
	return impl != null and impl.has_leaderboards()


func user_id() -> String:
	return impl.user_id()


func user_name() -> String:
	return impl.user_name()


func submit_score(board_id: String, score: int, details := PackedInt32Array(),
		replay := PackedByteArray()) -> void:
	impl.submit_score(board_id, score, details, replay)


func fetch_board(board_id: String, count: int) -> Array:
	return await impl.fetch_board(board_id, count)


func fetch_replay(entry: Dictionary) -> PackedByteArray:
	return await impl.fetch_replay(entry)


func can_wipe_scores() -> bool:
	return impl.can_wipe_scores()


# --- 계정 로그인 (계약 설명은 platform_base.gd 참고) ------------------------------

func sign_in_providers() -> PackedStringArray:
	return impl.sign_in_providers() if impl != null else PackedStringArray()


func native_sign_in(provider: String, nonce_hash: String) -> Dictionary:
	return await impl.native_sign_in(provider, nonce_hash)
