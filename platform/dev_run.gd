extends RefCounted
## 개발용 시험·캡처 실행 판정 (class_name 없음 — preload).
##
## `godot --path . res://tests/<씬>.tscn` 처럼 tests/ 씬을 직접 띄운 실행은 **운영 서버에
## 아무것도 쓰지 않는다** — 클라우드(Supabase)와 랭킹(jsonblob)을 통째로 끄고 오프라인으로 돈다.
## 캡처 스크립트가 화면을 채우려고 넣는 가짜 기록(예: mobile_shots 의 128450점·87층)이
## 실행마다 새 익명 계정으로 실제 주간 랭킹에 올라가던 문제(2026-12-06)를 막는다.
##
## 예외: 개발 플레이용 런처(`tests/run_mobile.tscn`·`run_steam.tscn`)는 시험이 아니라 그대로 둔다.
## 진짜 서버로 시험해야 하면 `-- --online` 을 붙인다(battle_net_peer 등).
## 내보낸 빌드(template)에서는 늘 거짓이다.

static var _known := false
static var _on := false


static func offline() -> bool:
	if not _known:
		_known = true
		_on = is_test_run(OS.get_cmdline_args(), OS.get_cmdline_user_args(),
				OS.has_feature("template"))
	return _on


## 판정 본체 — 인자만 보고 정하므로 테스트가 그대로 검사한다.
static func is_test_run(args: PackedStringArray, user_args: PackedStringArray,
		exported: bool) -> bool:
	if exported or "--online" in user_args:
		return false
	for a: String in args:
		if a.begins_with("res://tests/") and not a.begins_with("res://tests/run_"):
			return true
	return false
