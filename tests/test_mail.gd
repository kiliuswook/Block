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
	_check(MailBox.count() == 1, "받은 우편은 빨간 점 수에서 빠진다")
	_check(MailBox.mails.size() == 2 and MailBox.is_claimed(MailBox.mails[0]), "받은 우편은 목록에 [받음]으로 남는다")
	_check(str(MailBox.ordered()[0].id) == "m2", "받은 우편은 목록 아래로 간다")
	var again: Variant = await MailBox.claim(["m1"])
	_check(again is Array and (again as Array).is_empty(), "같은 우편은 두 번 받지 못한다")
	_check(GameState.gold == gold + 120, "두 번 눌러도 골드는 한 번만")
	var bad := MailBox.apply({"gold": -50, "cans": -3})
	_check(bad.is_empty(), "음수 첨부는 건너뛴다")
	_check(MailBox.left_text(3 * 86400 + 5) != MailBox.left_text(2 * 3600), "남은 기간 글이 일·시간으로 갈린다")
	# --- 대전 냥이 주 끝 등급 카드 → 기기 우편 (2026-12-14) ---------------------------------
	var Rw := preload("res://mobile/battle/battle_reward.gd")
	var St := preload("res://mobile/battle/trophy_store.gd")
	MailBox.local = false
	MailBox.mails = []
	Rw.to_mail = true
	var now_w := Ranks.week_id()
	St.week_set({"id": now_w - 1, "games": 20, "cards": 0, "settled": -1, "mails": []}, false)
	var bcat := GameState.battle_cat_at(now_w - 1)
	var before := GameState.cat_copies(bcat)
	var rolled := Rw.roll_week()
	_check(bool(rolled.get("mail", false)) and GameState.cat_copies(bcat) == before, "주 끝 등급 카드는 바로 주지 않고 우편으로 남는다")
	_check(Rw.roll_week().is_empty() and Rw.tier_mails().size() == 1, "같은 주는 두 번 우편이 생기지 않는다")
	MailBox.sync_tier()
	_check(MailBox.count() == 1 and str(MailBox.mails[0].id) == "t%d" % (now_w - 1), "우편함에 't<주>' 우편으로 보인다")
	_check(MailBox.title_of(MailBox.mails[0]) != "MAIL_TIER_TITLE", "등급 우편 제목")
	var tgot: Variant = await MailBox.claim(["t%d" % (now_w - 1)])
	_check(tgot is Array and (tgot as Array).size() == 1, "등급 카드 우편을 받는다")
	_check(GameState.cat_copies(bcat) > before or GameState.cat_grade(bcat) > 0 or GameState.copies_left(bcat) == 0,
			"그 주 대전 냥이 카드가 들어온다")
	_check(Rw.tier_mails().is_empty() and MailBox.count() == 0, "받은 등급 우편은 안 받은 수에서 빠진다")
	_check(Rw.all_tier_mails().size() == 1 and MailBox.tier_list().size() == 1 and MailBox.is_claimed(MailBox.tier_list()[0]),
			"받은 등급 우편도 기간 끝까지 [받음]으로 남는다")
	var copies_after := GameState.cat_copies(bcat)
	var tagain: Variant = await MailBox.claim(["t%d" % (now_w - 1)])
	_check(tagain is Array and (tagain as Array).is_empty() and GameState.cat_copies(bcat) == copies_after,
			"등급 우편도 두 번 받지 못한다")
	MailBox.sync_tier()
	var tagain2: Variant = await MailBox.claim(["t%d" % (now_w - 1)])
	_check(tagain2 is Array and (tagain2 as Array).is_empty() and GameState.cat_copies(bcat) == copies_after,
			"목록을 다시 받아도 받은 등급 우편은 다시 안 준다")
	St.week_set({"mails": [{"week": now_w - 10, "tier": 0, "n": 6}]}, false)
	_check(MailBox.tier_list().is_empty() and Rw.tier_mails().is_empty(), "30일 지난 등급 우편은 사라진다")
	Rw.to_mail = false
	print("ALL TESTS PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok: " + what)
	else:
		failures += 1
		print("  FAIL: " + what)
