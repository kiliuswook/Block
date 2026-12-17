extends "res://tests/mobile_shots.gd"
## 스토어 업데이트 창 점검 (2026-12-18, docs/systems/app_update.md) — 버전 견주기 + 알림·강제 창 캡처.
## 실행: godot --path . res://tests/update_shots.tscn -- --mobile --audit [--sizes=…]
## → .tmp_shots/mobile/update_soft@<크기>.png · update_force@<크기>.png, 끝에 "update_shots ok"

const UPD := preload("res://mobile/ui/update_popup.gd")


func _run_all() -> void:
	var fails := 0
	for c: Array in [["1.0.1", "1.0.2", true], ["1.0.2", "1.0.10", true], ["1.0.10", "1.0.2", false],
			["1.0.1", "1.0.1", false], ["1.0", "1.0.0", false], ["1.0", "1.0.1", true],
			["1.0.1", "", false], ["", "1.0.1", false], ["2.0.0", "1.9.9", false]]:
		if UPD.ver_lt(c[0], c[1]) != c[2]:
			fails += 1
			push_error("ver_lt(%s, %s) != %s" % c)
	print("update_shots ver_lt %s" % ("ok" if fails == 0 else "FAIL %d" % fails))
	for kind: String in ["soft", "force"]:
		await _shot(T, "update_" + kind, func(i: Node) -> void:
			i._check_update()
			i._update_pop._open(kind == "force", UPD.PLAY_URL)
			i._raise(i._update_pop)
			i._sync_hud())
	print("update_shots ok" if fails == 0 else "update_shots FAIL")
