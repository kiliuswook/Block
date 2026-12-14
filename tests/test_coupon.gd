extends Node
## 쿠폰(2026-12-14, docs/systems/coupon.md)의 헤드리스 스모크 테스트 — 서버 없이 앱 쪽 규칙만.
## Run: godot --headless --path . res://tests/test_coupon.tscn
##  · 코드 정규화(대문자·공백·하이픈) · 형식 검사(영문·숫자 4~16자).
##  · 우편 첨부 vip_days: 이용 중이 아니면 오늘부터, 이용 중이면 마지막 날 뒤로 더한다. 결제 횟수는 그대로.
##  · 쿠폰 보상 우편의 제목·보낸 이·본문이 번역 문구로 보인다.
##  · 쿠폰 팝업의 결과 코드가 모두 안내 문구를 가진다.
## 세이브는 쓰지 않는다 (save_enabled = false).

const MailBox := preload("res://mobile/mail/mail_box.gd")
const Coupon := preload("res://core/scripts/coupon_popup.gd")

var failures := 0


func _ready() -> void:
	GameState.save_enabled = false
	_check(Coupon.norm(" ab-cd 12 ") == "ABCD12", "공백·하이픈 빼고 대문자")
	_check(Coupon.well_formed("TESTVIP") and Coupon.well_formed("A1B2"), "영문·숫자 4~16자는 통과")
	_check(not Coupon.well_formed("AB1") and not Coupon.well_formed("ABCDEFGHJKLMNPQRS")
			and not Coupon.well_formed("쿠폰1234") and not Coupon.well_formed("AB_12"), "짧거나 길거나 다른 글자는 막는다")
	# VIP 일수 첨부
	var buys := GameState.vip_buys
	GameState.vip_until = ""
	var pv := MailBox.preview({"vip_days": 30, "gold": 10})
	_check(pv.size() == 2 and str(pv[0].kind) == "vip" and int(pv[0].n) == 30, "미리 보기에 VIP 칸 (맨 앞)")
	var items := MailBox.apply({"vip_days": 30})
	_check(items.size() == 1 and str(items[0].kind) == "vip", "VIP 칸이 지급된다")
	_check(GameState.vip_until == Bm.day_after(Bm.today(), 30) and Bm.vip_active(), "이용 중이 아니면 오늘 + 30일")
	MailBox.apply({"vip_days": 30})
	_check(GameState.vip_until == Bm.day_after(Bm.today(), 60), "이용 중이면 남은 기간에 더한다")
	_check(GameState.vip_buys == buys, "결제 횟수는 그대로(첫 결제 할인 유지)")
	_check(MailBox.apply({"vip_days": -5}).is_empty(), "음수 VIP 일수는 건너뛴다")
	GameState.vip_until = ""
	# 쿠폰 우편 글
	var m := {"id": "m9", "kind": "admin", "title": MailBox.COUPON_TITLE, "body": "쿠폰 TESTVIP 보상이에요",
			"sender": MailBox.COUPON_SENDER, "attach": {}}
	TranslationServer.set_locale("en")
	_check(MailBox.title_of(m) == "Coupon reward", "쿠폰 우편 제목 번역 — " + MailBox.title_of(m))
	_check(MailBox.body_of(m).contains("TESTVIP"), "쿠폰 우편 본문에 코드 — " + MailBox.body_of(m))
	_check(MailBox.sender_of(m) == "Coupon", "쿠폰 우편 보낸 이 번역")
	TranslationServer.set_locale("ko")
	for r: String in ["ok", "not_found", "expired", "not_started", "used_up", "already_used", "need_login",
			"too_many", "net", "off", "bad_format"]:
		var key := str(Coupon.MSG.get(r, ""))
		_check(key != "" and tr(key) != key, "결과 문구 " + r)
	print("ALL TESTS PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(failures)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok: " + what)
	else:
		failures += 1
		print("  FAIL: " + what)
