class_name PlatformBase
extends RefCounted
## 플랫폼별 기능의 no-op 기본 구현. 웹/에디터 빌드는 이 클래스를 그대로 사용.
## 스팀/모바일 구현체는 이 클래스를 extends 하고 필요한 메서드만 오버라이드.
##
## 리더보드 계약: 게임 쪽(`Ranks`)은 여기 정의된 4개 메서드만 알면 되고,
## 스팀 리더보드인지 자체 HTTP 보드인지는 신경 쓰지 않는다.
## `has_leaderboards()`가 false면 `Ranks`가 기존 HTTP 백엔드로 떨어진다.

func platform_name() -> String:
	return "generic"


## 플랫폼 SDK 초기화. Platform autoload가 _ready에서 한 번 호출한다.
func setup() -> void:
	pass


## 종료 시 정리 (스팀: SteamAPI_Shutdown).
func shutdown() -> void:
	pass


## 도전과제/업적 해금 (스팀: Steamworks, 모바일: Play Games/Game Center)
func unlock_achievement(_id: String) -> void:
	pass


## 클라우드 세이브 동기화 요청. 미지원 플랫폼은 no-op (로컬 save.json만 사용)
func sync_cloud_save() -> void:
	pass


## 인앱 결제 지원 여부 (모바일 전용)
func supports_iap() -> bool:
	return false


## 광고 지원 여부 (모바일 전용)
func supports_ads() -> bool:
	return false


# --- 보상형 광고 · 인앱결제 (docs/systems/bm.md) -----------------------------------
# 게임 쪽은 `Bm` autoload만 이 메서드들을 부른다. 구현체는 SDK 콜백을 기다렸다가
# 결과를 돌려주면 된다 (await 가능).

## 광고가 준비됐거나 떨어졌을 때, 스토어 가격표를 받았을 때 — 버튼을 다시 그린다.
signal store_state_changed


## 지금 바로 틀 수 있는 보상형 광고가 있는가 (자리를 비우면 아무 자리나).
func rewarded_ready(_placement := "") -> bool:
	return false


## 보상형 광고를 튼다 (await 가능). **SDK가 "보상 지급"을 알렸을 때만** 참.
func show_rewarded(_placement: String) -> bool:
	return false


## 상품을 산다 (await 가능). 결제가 확정됐을 때만 참 — 취소·실패는 거짓.
func purchase(_sku: String) -> bool:
	return false


## 스토어에 남아 있는 비소모성 구매의 sku 목록 (await 가능).
func restore_purchases() -> PackedStringArray:
	return PackedStringArray()


## 스토어가 알려 주는 현지 가격 문구 ("₩1,200"). 모르면 빈 문자열.
func price_text(_sku: String) -> String:
	return ""


# --- 리더보드 ------------------------------------------------------------------
# board_id는 `Ranks`가 만드는 보드 이름 그대로다 ("endless", "endless_w2953" 등).

## 이 플랫폼이 리더보드를 제공하는가. 스팀은 초기화에 성공했을 때만 true —
## 스팀 클라이언트가 꺼져 있으면 false라 게임은 오프라인 보드로 돌아간다.
func has_leaderboards() -> bool:
	return false


## 보드에서 나를 식별하는 id (스팀: SteamID 문자열). 빈 문자열이면
## `Ranks`가 save.json의 player_id를 쓴다.
func user_id() -> String:
	return ""


## 플랫폼이 아는 내 표시 이름 (스팀: 페르소나 이름). 빈 문자열이면 닉네임 사용.
func user_name() -> String:
	return ""


## 점수 제출. details는 엔트리에 같이 싣는 작은 정수 배열(스팀은 int32 × 최대 64),
## replay는 첨부할 리플레이 바이트 — 빈 배열이면 첨부하지 않는다.
## 실패해도 조용히 넘어간다 (기록은 로컬에 남아 있고 다음에 다시 올라간다).
func submit_score(_board_id: String, _score: int, _details := PackedInt32Array(),
		_replay := PackedByteArray()) -> void:
	pass


## 보드 상위 엔트리 조회 (await 가능). 반환 형식은 `Ranks`의 엔트리와 같은
## [{"id": String, "name": String, "v": int, "cat": String, "ugc": int}] —
## "ugc"는 첨부 리플레이 핸들(0 = 없음). 실패하면 빈 배열.
func fetch_board(_board_id: String, _count: int) -> Array:
	return []


## 엔트리에 첨부된 리플레이 내려받기 (await 가능). 없으면 빈 배열.
func fetch_replay(_entry: Dictionary) -> PackedByteArray:
	return PackedByteArray()


## 보드에서 내 기록을 지울 수 있는가. 스팀 리더보드는 클라이언트가 자기 엔트리를
## 삭제할 수 없어서 false — 설정 > 게임 초기화가 그 사실을 안내한다.
func can_wipe_scores() -> bool:
	return false


# --- 계정 로그인 (설정 > 계정) — docs/systems/account.md --------------------------

## 설정 화면에 보일 로그인 수단 ("google", "apple"). 빈 배열이면 계정 줄이 숨는다.
func sign_in_providers() -> PackedStringArray:
	return PackedStringArray()


## 기기 로그인 창을 띄우고 id_token 을 받아 온다 (await 가능).
## nonce_hash 는 Cloud가 만든 임의 문자열의 sha256 — 구글·애플 요청에 그대로 넣는다.
## 반환: {"id_token": "...", "access_token": "..."(있으면)} 또는 {"error": "cancel"|"unsupported"|"..."}
func native_sign_in(_provider: String, _nonce_hash: String) -> Dictionary:
	return {"error": "unsupported"}


## 휴대폰 알림(행동력 가득 참 예약·우편 푸시)을 쓸 수 있는 빌드인가 — 설정 '알림' 줄이 이걸 본다.
## 모바일 앱에 알림 플러그인이 들어 있을 때만 참 (docs/systems/push.md).
func notify_supported() -> bool:
	return false


## 설정에서 알림을 켜고 끈다 (지원하지 않는 빌드는 값만 저장).
func notify_set_enabled(on: bool) -> void:
	GameState.push_on = on
	GameState.save_game()
