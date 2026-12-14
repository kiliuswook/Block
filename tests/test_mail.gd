extends Node
## 우편함(2026-12-14, docs/systems/mail.md)의 헤드리스 스모크 테스트 — 서버 없이 지급 규칙만.
## Run: godot --headless --path . res://tests/test_mail.tscn
##  · 첨부(골드·캔·행동력·냥이 카드·장비 카드)가 지갑에 들어간다.
##  · 받은 우편은 목록에서 빠지고, 같은 우편을 두 번 받을 수 없다(시험 목록 기준).
##  · 모르는 냥이·장비·음수는 건너뛴다. 미리 보기는 지갑을 건드리지 않는다.
## 세이브는 쓰지 않는다 (save_enabled = false).

const MailBox := preload("res://mobile/mail/mail_box.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	var gold := GameState.gold
	var cans := GameState.cans
	var en := Bm.energy() if Bm.has_method("energy") else -1
	var cat := "detective"
	var copies := GameState.cat_copies(cat)
	var claw := int(GameState.weapon_copies.get("claw", 0))
	var a := {"gold": 120, "cans": 7, "energy": 3, "cats": {cat: 2, "nope_cat": 5}, "gear": {"claw": 1, "bad": 2},
			"bogus": 9}
	var pv := MailBox.preview(a)
	_check(GameState.gold == gold and GameState.cans == cans, "미리 보기는 지갑을 건드리지 않는다")
	_check(pv.size() == 5, "미리 보기 칸 = 골드·캔·행동력·냥이·장비 (모르는 것 뺌) — %d" % pv.size())
	MailBox.set_local([{"id": "m1", "kind": "admin", "title": "t", "attach": a},
			{"id": "m2", "kind": "admin", "title": "notice", "attach": {}}])
	_check(MailBox.count() == 2, "안 받은 우편 수")
	var got: Variant = await MailBox.claim(["m1"])
	_check(got is Array and (got as Array).size() == 1, "한 통을 받는다")
	_check(GameState.gold == gold + 120, "골드가 들어온다")
	_check(GameState.cans == cans + 7, "캔이 들어온다")
	if en >= 0:
		_check(Bm.energy() >= mini(en + 3, en + 3), "행동력이 들어온다")
	_check(GameState.cat_copies(cat) > copies or GameState.cat_grade(cat) > 0, "냥이 카드가 들어온다")
	_check(int(GameState.weapon_copies.get("claw", 0)) >= mini(claw + 1, preload("res://core/scripts/weapons.gd").copies_max()),
			"장비 카드가 들어온다")
	_check(MailBox.count() == 1, "받은 우편은 목록에서 빠진다")
	var again: Variant = await MailBox.claim(["m1"])
	_check(again is Array and (again as Array).is_empty(), "같은 우편은 두 번 받지 못한다")
	var bad := MailBox.apply({"gold": -50, "cans": -3})
	_check(bad.is_empty(), "음수 첨부는 건너뛴다")
	_check(MailBox.left_text(3 * 86400 + 5) != MailBox.left_text(2 * 3600), "남은 기간 글이 일·시간으로 갈린다")
	print("ALL TESTS PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok: " + what)
	else:
		failures += 1
		print("  FAIL: " + what)
