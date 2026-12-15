extends Node
## 출석체크(2026-12-14, docs/systems/attendance.md) 회귀 테스트 — 모의 광고 플랫폼으로.
## Run: godot --headless --path . res://tests/test_attend.tscn → ALL TESTS PASSED
##  · 하루 한 번 출석, 캔 1 (VIP 10) · 연속 일수 · 하루 건너뛰면 1일째 · 7일째 덤 뒤 다시 1일째
##  · 주사위는 출석 뒤 하루 한 번, 눈 3~10 만큼 캔 · 무게 합 1000 · 세이브 왕복
## 세이브는 쓰지 않는다 (save_enabled = false).

const MOBILE := "res://mobile/mobile_platform.gd"

var _fails := 0


func _chk(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)
	else:
		print("ok: ", what)


func _day(d: String) -> void:
	Bm.debug_day = d


func _ready() -> void:
	GameState.save_enabled = false
	var impl: PlatformBase = load(MOBILE).new()
	impl.mock = true
	Platform.impl = impl
	GameState.vip_until = ""
	GameState.attend_day = ""
	GameState.attend_streak = 0
	GameState.ad_counts = {}
	GameState.cans = 0
	var w := 0
	for x in Bm.DICE_WEIGHTS:
		w += x
	_chk(w == 1000 and Bm.DICE_WEIGHTS.size() == 8 and Bm.DICE_MIN == 3 and Bm.dice_max() == 10, "주사위 무게 합 1000 · 눈 3~10")
	for i in 300:
		var n := Bm.roll_dice()
		if n < 3 or n > 10:
			_chk(false, "주사위 눈 범위 %d" % n)
			break
	_day("2026-12-01")
	_chk(Bm.attend_streak() == 1 and not Bm.attend_done(), "처음은 1일째, 아직 안 함")
	_chk(await Bm.claim_dice() == 0, "출석 전에는 주사위 없음")
	var r := Bm.attend_check()
	_chk(r.get("day") == 1 and r.get("cans") == 1 and GameState.cans == 1, "출석 = 캔 1")
	_chk(Bm.attend_check().is_empty() and GameState.cans == 1, "같은 날 두 번은 안 된다")
	Bm.dice_force = 7
	_chk(Bm.dice_left() and await Bm.claim_dice() == 7 and GameState.cans == 8, "주사위 7 → 캔 +7")
	_chk(not Bm.dice_left() and await Bm.claim_dice() == 0 and GameState.cans == 8, "주사위는 하루 한 번")
	Bm.dice_force = 0
	for d in range(2, 8):
		_day("2026-12-%02d" % d)
		r = Bm.attend_check()
	_chk(r.get("day") == 7 and r.get("bonus") == true, "7일 연속 = 덤")
	_chk(GameState.cans == 8 + 6 + int(Bm.ATTEND_BONUS.cans), "7일 동안 캔 1씩 + 덤 캔 %d" % GameState.cans)
	_day("2026-12-08")
	_chk(Bm.attend_streak() == 1, "7일째 다음 날은 다시 1일째")
	Bm.attend_check()
	_day("2026-12-10")
	_chk(Bm.attend_streak() == 1, "하루 건너뛰면 1일째부터")
	GameState.vip_until = "2026-12-31"
	var c0 := GameState.cans
	r = Bm.attend_check()
	_chk(r.get("cans") == Bm.VIP_DAILY_CANS and GameState.cans == c0 + Bm.VIP_DAILY_CANS, "VIP 는 출석 캔 10")
	_chk(Bm.dice_left() and await Bm.claim_dice() > 0, "VIP 는 광고 없이 주사위")
	var data: Dictionary = GameState.save_dict()
	_chk(str(data.get("attend_day")) == "2026-12-10" and int(data.get("attend_streak")) == 1, "세이브에 담긴다")
	Bm.debug_day = ""
	print("ALL TESTS PASSED" if _fails == 0 else "FAILED: %d" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
