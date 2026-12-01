extends RefCounted
## BM 확인 모드 — 웹 주소에 `?bm=test` 가 있을 때만 켜진다 (docs/systems/bm.md 4.1절).
## 모의 광고·모의 결제로 BM 화면을 보되, 세이브·리플레이는 따로 쓰고 랭킹·클라우드는 끈다.
## 디버그 빌드에서는 `-- --bm-test` 로도 켠다. (class_name 없음 — preload)

const SAVE_PATH := "user://bmtest_save.json"

static var _known := false
static var _on := false


static func on() -> bool:
	if not _known:
		_known = true
		if OS.has_feature("web"):
			_on = str(JavaScriptBridge.eval(
					"new URLSearchParams(window.location.search).get('bm') || ''", true)) == "test"
		elif OS.is_debug_build():
			_on = "--bm-test" in OS.get_cmdline_user_args()
	return _on
