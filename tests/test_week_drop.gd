extends Node
## 멀티 주간 보상 뒤 트로피 한 등급 내리기 (docs/systems/battle.md 4.2절).
## battle.cfg 는 건드리지 않는다 (trophy_store.dry).
## 실행: godot --headless --path . res://tests/test_week_drop.tscn → ALL TESTS PASSED

const Store := preload("res://mobile/battle/trophy_store.gd")
const Reward := preload("res://mobile/battle/battle_reward.gd")
const Rules := preload("res://mobile/battle/battle_rules.gd")
const MailBox := preload("res://mobile/mail/mail_box.gd")

var failures := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok   ", what)
	else:
		failures += 1
		print("FAIL ", what)


func _ready() -> void:
	Store.dry = true
	Reward.to_mail = true
	# 식: 서버 battle_week_drop_to() 와 같은 표
	var table := [[2600, 2000], [2400, 2000], [2399, 1600], [2000, 1600], [1999, 1200], [1600, 1200],
			[1599, 1000], [1200, 1000], [1199, 1199], [1000, 1000], [300, 300], [0, 0]]
	for row: Array in table:
		_check(Rules.week_drop(int(row[0])) == int(row[1]), "drop %d -> %d (got %d)" % [row[0], row[1], Rules.week_drop(int(row[0]))])
	_check(Rules.week_drop_n(2600, 2) == 1600, "2주 쉼: 신 -> 고수 시작점")
	_check(Rules.week_drop_n(2600, 9) == 1000, "오래 쉼: 평민 시작점에서 멈춤")
	_check(Rules.week_drop_n(1500, 0) == 1500, "주 안 바뀜: 그대로")
	for t in [0, 500, 1000, 1199, 1200, 1700, 2100, 2500, 3000]:
		_check(Rules.week_drop(t) <= t, "높아지지 않음 %d" % t)

	# 기기 roll_week: 지난주 끝 등급으로 등급 카드, 그다음 한 등급 내림
	var w := 900
	Store.week_set({"id": w, "games": 12, "cards": 0, "settled": -1, "pending": {}, "mails": [], "drop": {}})
	Store.debug_set(2450)  # 신
	Reward.roll_week(w + 1)
	var mails := Reward.tier_mails()
	_check(mails.size() == 1 and int(mails[0].tier) == 4, "등급 카드는 내리기 전 신 등급")
	_check(Store.trophy() == 2000, "신 -> 초인 시작점 2000 (got %d)" % Store.trophy())
	var d := Reward.take_drop()
	_check(int(d.get("from", 0)) == 2450 and int(d.get("to", 0)) == 2000, "안내 값 2450 -> 2000")
	_check(Reward.take_drop().is_empty(), "안내는 한 번만")
	_check(Reward.roll_week(w + 1).is_empty() and Store.trophy() == 2000, "같은 주 두 번 안 내림")

	# 서버가 먼저 내린 값을 받아도(주가 바뀐 뒤 sync) 지난주 끝 값으로 등급을 보고, 두 번 내리지 않는다
	Store.week_set({"id": w + 1, "games": 12, "cards": 0, "mails": []})
	Store.debug_set(2100)  # 초인으로 주를 마침
	Store.sync_server(1600)  # 새 주(w+2)에 서버가 이미 내린 값 — id 가 아직 w+1 이라 end 는 그대로 (Ranks.week_id 와 다름)
	Reward.roll_week(w + 2)
	mails = Reward.tier_mails()
	_check(mails.size() == 1 and int(mails[0].tier) == 3, "서버 값을 먼저 받아도 등급 카드는 초인")
	_check(Store.trophy() == 1600, "두 번 내리지 않음 (got %d)" % Store.trophy())

	# 쉰 주: 3주 뒤에 오면 세 번 (고수 1700 -> 1200 -> 1000 -> 1000)
	Store.week_set({"id": w + 2, "games": 0, "cards": 0, "mails": []})
	Store.debug_set(1700)
	Reward.roll_week(w + 5)
	_check(Store.trophy() == 1000, "3주 쉼: 고수 -> 평민 시작점 (got %d)" % Store.trophy())
	_check(Reward.tier_mails().is_empty(), "판을 안 쳤으면 등급 카드 없음")

	# 평민은 그대로, 안내 없음
	Reward.take_drop()
	Store.week_set({"id": w + 5, "games": 0, "cards": 0})
	Store.debug_set(1150)
	Reward.roll_week(w + 6)
	_check(Store.trophy() == 1150 and Reward.take_drop().is_empty(), "평민 그대로·안내 없음")

	# 서버 안내 우편 읽기
	var m := {"kind": "admin", "title": MailBox.DROP_TITLE, "sender": MailBox.DROP_SENDER,
			"body": "새 주가 시작돼 트로피가 초인 시작점 2000(으)로 조정됐어요. (2450 → 2000)"}
	_check(MailBox.is_drop(m), "서버 조정 우편 알아봄")
	_check(MailBox.drop_values(str(m.body)) == [2450, 2000], "본문 값 읽기")
	_check(MailBox.body_of(m).contains("2000"), "번역 본문에 2000")
	print("ALL TESTS PASSED" if failures == 0 else "FAILED: %d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
