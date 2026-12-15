extends Node
## 휴대폰 알림(2026-12-15, docs/systems/push.md) 헤드리스 테스트 — 플러그인 없이(fake) 예약·취소 규칙만.
## Run: godot --headless --path . res://tests/test_push.tscn
##  · 가득 찰 시각 계산: 2분 안이면 예약 안 함, 밤(21~8시)이면 아침 8시로 미룸.
##  · 앱이 뒤로 가면 행동력 가득 참 알림 하나, 앞으로 오면 지움. 가득이거나 알림을 끄면 예약 없음.
## 세이브는 쓰지 않는다 (save_enabled = false).

const PushNotify := preload("res://mobile/push/push_notify.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	_test_delay()
	_test_schedule()
	print("ALL TESTS PASSED" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(failures)


func _test_delay() -> void:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	# 현지 2026-12-15 12:00 을 유닉스 초로
	var noon := int(Time.get_unix_time_from_datetime_string("2026-12-15T12:00:00")) - bias
	_check(PushNotify.energy_delay(0, noon) == 0, "가득이면 예약 없음")
	_check(PushNotify.energy_delay(60, noon) == 0, "2분 안이면 예약 없음")
	_check(PushNotify.energy_delay(3600, noon) == 3600, "낮 13시는 그대로")
	# 12:00 + 10시간 = 22:00 → 다음날 08:00 (20시간 뒤)
	_check(PushNotify.energy_delay(36000, noon) == 20 * 3600, "밤 22시 → 다음날 8시 — %d" % PushNotify.energy_delay(36000, noon))
	# 현지 01:00 에 1시간 → 02:00 → 그날 08:00 (7시간 뒤)
	var one := noon - 11 * 3600
	_check(PushNotify.energy_delay(3600, one) == 7 * 3600, "새벽 2시 → 그날 8시")
	_check(PushNotify.energy_delay(7 * 3600, one) == 7 * 3600, "8시 정각은 그대로")


func _test_schedule() -> void:
	var p: Node = PushNotify.new()
	p.fake = true
	add_child(p)
	Bm.plays_force = 1
	GameState.push_on = true
	GameState.energy = 3
	GameState.energy_at = Bm.play_now()
	p.fake_log.clear()
	p.schedule_energy()
	var sch: Array = p.fake_log.filter(func(e: Array) -> bool: return e[0] == "schedule")
	_check(sch.size() == 1 and int(sch[0][1]) == PushNotify.ID_ENERGY, "줄어든 행동력 → 알림 하나 예약")
	if sch.size() == 1:
		var want := PushNotify.energy_delay(Bm.energy_full_sec(), int(Time.get_unix_time_from_system()))
		_check(absi(int(sch[0][4]) - want) <= 2, "예약 시각 = 가득 찰 시각(밤이면 아침) — %d / %d" % [sch[0][4], want])
		_check(str(sch[0][2]) == tr("PUSH_ENERGY_TITLE"), "제목은 번역 문구")
	p.fake_log.clear()
	p._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(p.fake_log.has(["cancel", PushNotify.ID_ENERGY]), "앞으로 오면 지운다")
	GameState.energy = Bm.ENERGY_MAX
	p.fake_log.clear()
	p.schedule_energy()
	_check(p.fake_log.filter(func(e: Array) -> bool: return e[0] == "schedule").is_empty(), "가득이면 예약 없음")
	GameState.energy = 2
	p.set_enabled(false)
	p.fake_log.clear()
	p.schedule_energy()
	_check(p.fake_log.filter(func(e: Array) -> bool: return e[0] == "schedule").is_empty(), "알림을 끄면 예약 없음")
	_check(not GameState.push_on, "끔이 저장값에 남는다")
	GameState.push_on = true
	GameState.push_asked = false
	p.fake_log.clear()
	p.on_lobby()
	_check(p.fake_log.has(["ask"]) and GameState.push_asked, "첫 판 뒤 로비에서 권한을 한 번 묻는다")
	p.fake_log.clear()
	p.on_lobby()
	_check(not p.fake_log.has(["ask"]), "두 번 묻지 않는다")
	Bm.plays_force = -1


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  ", what)
	else:
		failures += 1
		print("  FAIL ", what)
