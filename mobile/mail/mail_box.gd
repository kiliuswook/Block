extends RefCounted
## 우편함 (2026-12-14) — 서버 우편 목록·받기·첨부 지급. 화면은 mobile/ui/mail_popup.gd, 규칙은 docs/systems/mail.md.
## 서버(Supabase ops/mail.sql)가 우편과 받음 표시를 들고 있고, 받은 첨부는 이 기기 지갑(GameState·Bm)에 넣는다
## (A안 신뢰 모델 — 지갑 주인은 클라이언트, "한 번만 받기"는 서버가 지킨다). class_name 없음 — preload.

const Reward := preload("res://mobile/battle/battle_reward.gd")
const Wpn := preload("res://core/scripts/weapons.gd")

## 우편함을 다시 받는 간격 (초, 로비에 있을 때) — 제안값.
const POLL_SEC := 120.0
## 우편 기간 (일) — 서버 mail_reward_days() 와 같은 값. 기기가 만드는 등급 카드 우편에 쓴다.
const KEEP_DAYS := 30
## 첨부 한 줄에 그리는 칸 수 (넘으면 "+n").
const ATTACH_MAX := 4
## 쿠폰 보상 우편 — 서버 redeem_coupon() 이 이 제목·보낸 이로 보낸다(ops/coupon.sql). 화면에서는 번역 문구로 바꾼다.
const COUPON_TITLE := "쿠폰 보상"
const COUPON_SENDER := "쿠폰"
## 새 주 트로피 한 등급 내리기 안내 — 서버 battle_week_drop() 이 이 제목·보낸 이로 보낸다(ops/week_drop.sql).
## 본문 끝 "(전 → 후)" 를 읽어 번역 문구로 바꾼다(battle.md 4.2절).
const DROP_TITLE := "새 주 트로피 조정"
const DROP_SENDER := "트로피 등급"

## 마지막으로 받은 목록 · 상태 (idle · loading · ok · fail). 로비 버튼과 팝업이 같이 본다.
static var mails: Array = []
static var state := "idle"
static var stamp := 0  # 목록이 바뀔 때마다 +1 — 그리는 쪽이 비교한다
static var _busy := false
static var local := false  # set_local 로 채운 목록 (시험·캡처) — 서버에 묻지 않는다


## 서버 우편함을 쓸 수 있나 (스팀·서버 설정 없는 빌드·시험 실행은 아니다).
static func available() -> bool:
	return Cloud.enabled()


## 로비에 우편 버튼을 세우나 (서버를 쓸 수 있거나, 시험이 목록을 넣었다).
static func shown() -> bool:
	return available() or local


## 안 받은 우편 수 (빨간 점 숫자) — 받은 우편은 세지 않는다.
static func count() -> int:
	return unclaimed().size() if state == "ok" else 0


## 받은 우편인가 (2026-12-15 원더 "우편은 받으면 바로 사라지지 않게 남겨줘. 보관기간이 끝나면 사라져도 좋아( 30일? )"
## — 받은 우편도 기간 끝까지 목록에 남고 [받음]으로 보인다. 서버 mail_list() 의 claimed, 기기 등급 우편의 got).
static func is_claimed(m: Dictionary) -> bool:
	return bool(m.get("claimed", false))


## 안 받은 우편들.
static func unclaimed() -> Array:
	return mails.filter(func(m: Dictionary) -> bool: return not is_claimed(m))


## 화면 순서: 안 받은 것 먼저, 받은 것은 아래 (각각 들어온 순서 그대로).
static func ordered() -> Array:
	return unclaimed() + mails.filter(func(m: Dictionary) -> bool: return is_claimed(m))


## 목록을 서버에서 다시 받는다. 받는 중이면 그대로 둔다.
static func refresh() -> void:
	if _busy or local:
		return
	if not available():
		state = "fail"
		stamp += 1
		return
	_busy = true
	if state != "ok":
		state = "loading"
		stamp += 1
	var got: Variant = await Cloud.mail_list()
	_busy = false
	if got is Array:
		mails = (got as Array).filter(func(m: Variant) -> bool: return m is Dictionary)
		mails = tier_list() + mails
		state = "ok"
	elif state != "ok":
		state = "fail"
	stamp += 1


## 기기가 들고 있는 대전 주 끝 등급 카드 우편 → 우편 모양 [{id 't<주>', kind 'tier', tier, week, attach, left}].
## 기간(주 끝 + KEEP_DAYS)이 지난 것은 지운다.
static func tier_list() -> Array:
	var out: Array = []
	var old: Array = []
	var now := int(Time.get_unix_time_from_system())
	for m: Variant in Reward.all_tier_mails():
		if not (m is Dictionary):
			continue
		var w := int(m.get("week", -1))
		var end := preload("res://core/scripts/service_plan.gd").end_unix(w) + KEEP_DAYS * 86400  # 2주 단위면 기간 끝
		if end <= now:
			old.append(w)
			continue
		out.append({"id": "t%d" % w, "kind": "tier", "tier": int(m.get("tier", 0)), "week": w,
				"attach": {"bcards": {"week": w, "n": int(m.get("n", 0))}}, "left": end - now,
				"claimed": bool(m.get("got", false))})
	if not old.is_empty():
		Reward.drop_tier_mails(old)
	return out


## 등급 카드 우편이 새로 생겼다(로비가 roll_week 뒤에 부른다) — 서버 목록은 그대로 두고 앞에 붙인다.
static func sync_tier() -> void:
	if local:
		return
	var rest := mails.filter(func(m: Dictionary) -> bool: return str(m.get("kind", "")) != "tier")
	mails = tier_list() + rest
	if state != "ok" and not mails.is_empty():
		state = "ok"
	stamp += 1


## 시험·캡처용: 서버 없이 목록을 넣는다.
static func set_local(list: Array) -> void:
	mails = list
	local = true
	state = "ok"
	stamp += 1


## 우편 ids 를 받는다 → 실제로 받은 것들의 지급 결과 [{id, items}] (실패하면 null). 받은 우편은 목록에 남고 받음 표시.
static func claim(ids: Array) -> Variant:
	# 기기가 들고 있는 대전 주 끝 등급 카드 우편(id 't<주>') — 서버에 묻지 않고 battle.cfg 에서 뺀다.
	var tier_rows: Array = []
	var weeks: Array = []
	var rest: Array = []
	for id: Variant in ids:
		if str(id).begins_with("t"):
			for m: Dictionary in tier_list():
				if str(m.id) == str(id) and not is_claimed(m):
					tier_rows.append(m)
					weeks.append(int(m.week))
		else:
			rest.append(id)
	if not weeks.is_empty():
		# 지갑에 넣기 전에 먼저 받음 표시 — 두 번 받을 길을 막는다. 표시가 실제로 된 주만 준다.
		var done := Reward.mark_tier_mails(weeks)
		tier_rows = tier_rows.filter(func(m: Dictionary) -> bool: return int(m.week) in done)
	if local or rest.is_empty():  # 시험: 목록에 있는 안 받은 것을 그대로 받은 셈 친다
		return take_claimed(tier_rows + unclaimed().filter(func(m: Dictionary) -> bool:
				return str(m.get("id", "")) in rest and not str(m.get("id", "")).begins_with("t")))
	var got: Variant = await Cloud.mail_claim(rest)
	if not (got is Array):
		return take_claimed(tier_rows) if not tier_rows.is_empty() else null
	return take_claimed(tier_rows + (got as Array))


## 서버가 내준 줄들을 지갑에 넣고 목록에서 받음으로 표시한다 (claim 의 뒷부분 — 시험이 서버 없이 부른다).
static func take_claimed(rows: Array) -> Array:
	var out: Array = []
	var done := {}
	for row: Variant in rows:
		if not (row is Dictionary):
			continue
		var a: Variant = row.get("attach", {})
		out.append({"id": str(row.get("id", "")), "items": apply(a if a is Dictionary else {})})
		done[str(row.get("id", ""))] = true
	if not out.is_empty():
		GameState.save_game()
		Achv.check()
	for m: Dictionary in mails:
		if done.has(str(m.get("id", ""))):
			m["claimed"] = true
	stamp += 1
	return out


## 첨부를 지갑에 넣는다 → 화면에 보일 칸 [{kind: gold|cans|energy|cat|gear, n, id?, grade_up?, grade?}].
## 모르는 열쇠·없는 냥이·없는 장비는 건너뛴다(서버 검사와 앱 버전이 어긋날 때).
static func apply(a: Dictionary) -> Array:
	var out: Array = []
	var gold := maxi(int(a.get("gold", 0)), 0)
	if gold > 0:
		GameState.add_currency(gold, false)
		out.append({"kind": "gold", "n": gold})
	var cans := maxi(int(a.get("cans", 0)), 0)
	if cans > 0:
		GameState.add_cans(cans, false)
		out.append({"kind": "cans", "n": cans})
	var en := maxi(int(a.get("energy", 0)), 0)
	if en > 0:
		Bm.add_energy(en, false)
		out.append({"kind": "energy", "n": en})
	var vip := clampi(int(a.get("vip_days", 0)), 0, 365)  # VIP 이용 일수 (쿠폰, docs/systems/coupon.md)
	if vip > 0:
		Bm.add_vip_days(vip)
		out.append({"kind": "vip", "n": vip})
	var cats: Dictionary = {}
	var c: Variant = a.get("cats", {})
	if c is Dictionary:
		for id: Variant in c:
			cats[str(id)] = int(cats.get(str(id), 0)) + maxi(int(c[id]), 0)
	var bc: Variant = a.get("bcards", {})  # 대전·멀티 주간 랭킹 = 그 주 대전 냥이 카드
	if bc is Dictionary and int(bc.get("n", 0)) > 0:
		var cat := GameState.battle_cat_at(int(bc.get("week", Ranks.prev_week_id())))
		if cat != "":
			cats[cat] = int(cats.get(cat, 0)) + int(bc.get("n", 0))
	for id: String in cats:
		if int(cats[id]) <= 0 or not GameState.has_cat(id):
			continue
		var g := Reward.grant(id, int(cats[id]))
		out.append({"kind": "cat", "id": id, "n": int(g.n), "want": int(cats[id]),
				"grade_up": bool(g.grade_up), "grade": int(g.grade)})
	var gear: Variant = a.get("gear", {})
	if gear is Dictionary:
		for id: Variant in gear:
			var wid := str(id)
			var n := maxi(int(gear[id]), 0)
			if n <= 0 or not (wid in Wpn.IDS):
				continue
			var give := mini(n, maxi(Wpn.copies_max() - int(GameState.weapon_copies.get(wid, 0)), 0))
			if give > 0:
				GameState._pin_weapon(wid)
				GameState.weapon_copies[wid] = int(GameState.weapon_copies.get(wid, 0)) + give
				if GameState.weapon_equipped == "" or GameState.weapon_level(GameState.weapon_equipped) <= 0:
					GameState.weapon_equipped = wid
			out.append({"kind": "gear", "id": wid, "n": give, "want": n})
	return out


## 화면에 그릴 첨부 칸 (지급 전 미리 보기) — apply 와 같은 모양, 단 지갑은 건드리지 않는다.
static func preview(a: Dictionary) -> Array:
	var out: Array = []
	if int(a.get("vip_days", 0)) > 0:  # VIP 를 맨 앞에 — 첨부가 많아 "+n" 으로 접혀도 보이게
		out.append({"kind": "vip", "n": int(a.get("vip_days", 0))})
	for k: String in ["gold", "cans", "energy"]:
		if int(a.get(k, 0)) > 0:
			out.append({"kind": k, "n": int(a.get(k, 0))})
	var c: Variant = a.get("cats", {})
	if c is Dictionary:
		for id: Variant in c:
			if GameState.has_cat(str(id)):
				out.append({"kind": "cat", "id": str(id), "n": int(c[id])})
	var bc: Variant = a.get("bcards", {})
	if bc is Dictionary and int(bc.get("n", 0)) > 0:
		var cat := GameState.battle_cat_at(int(bc.get("week", Ranks.prev_week_id())))
		if cat != "":
			out.append({"kind": "cat", "id": cat, "n": int(bc.get("n", 0))})
	var gear: Variant = a.get("gear", {})
	if gear is Dictionary:
		for id: Variant in gear:
			if str(id) in Wpn.IDS:
				out.append({"kind": "gear", "id": str(id), "n": int(gear[id])})
	return out


## 우편 제목 — 운영 우편은 서버 글 그대로, 랭킹 보상은 번역 문구.
static func title_of(m: Dictionary) -> String:
	if str(m.get("kind", "")) == "tier":
		return TranslationServer.translate("MAIL_TIER_TITLE").format({"tier": _tier_name(m)})
	if str(m.get("kind", "")) == "rank":
		var key := "MAIL_RANK_TITLE_MULTI" if str(m.get("mode", "")) in ["battle", "coop"] else "MAIL_RANK_TITLE"
		return TranslationServer.translate(key).format({"rank": int(m.get("rank", 0))})
	if str(m.get("sender", "")) == COUPON_SENDER and str(m.get("title", "")) == COUPON_TITLE:
		return TranslationServer.translate("MAIL_COUPON_TITLE")
	if is_drop(m):
		return TranslationServer.translate("MAIL_DROP_TITLE")
	return str(m.get("title", ""))


## 새 주 트로피 조정 우편인가.
static func is_drop(m: Dictionary) -> bool:
	return str(m.get("sender", "")) == DROP_SENDER and str(m.get("title", "")) == DROP_TITLE


## 조정 우편 본문의 "(전 → 후)" → [전, 후] (못 읽으면 빈 배열).
static func drop_values(body: String) -> Array:
	var re := RegEx.create_from_string("\\((\\d+)\\s*→\\s*(\\d+)\\)")
	var hit := re.search(body)
	if hit == null:
		return []
	return [int(hit.get_string(1)), int(hit.get_string(2))]


static func body_of(m: Dictionary) -> String:
	if str(m.get("kind", "")) == "tier":
		return TranslationServer.translate("MAIL_TIER_BODY").format({"tier": _tier_name(m)})
	if str(m.get("kind", "")) == "rank":
		return TranslationServer.translate("MAIL_RANK_BODY").format({"rank": int(m.get("rank", 0))})
	var body := str(m.get("body", ""))
	if is_drop(m):
		var v := drop_values(body)
		if v.size() == 2:
			var tier: String = preload("res://mobile/battle/battle_rules.gd").tier_key(int(v[1]))
			return TranslationServer.translate("MAIL_DROP_BODY").format({"tier": TranslationServer.translate(tier),
					"n": int(v[1]), "from": int(v[0])})
	if str(m.get("sender", "")) == COUPON_SENDER and body.begins_with("쿠폰 "):  # "쿠폰 <코드> 보상이에요"
		return TranslationServer.translate("MAIL_COUPON_BODY").format({"code": body.split(" ")[1]})
	return body


static func sender_of(m: Dictionary) -> String:
	if str(m.get("kind", "")) == "tier":
		return TranslationServer.translate("MAIL_SENDER_TIER")
	if str(m.get("kind", "")) == "rank":
		return TranslationServer.translate("MAIL_SENDER_RANK")
	var s := str(m.get("sender", ""))
	if s == DROP_SENDER:
		return TranslationServer.translate("MAIL_SENDER_TIER")
	if s == COUPON_SENDER:
		return TranslationServer.translate("MAIL_SENDER_COUPON")
	return TranslationServer.translate("MAIL_SENDER_OPS") if s == "" or s == "운영팀" else s


## 남은 기간 글 — 1일 넘으면 "n일", 아니면 "n시간", 1시간 안이면 "곧 사라짐".
static func left_text(sec: int) -> String:
	if sec >= 86400:
		return TranslationServer.translate("MAIL_LEFT_DAYS").format({"n": sec / 86400})
	if sec >= 3600:
		return TranslationServer.translate("MAIL_LEFT_HOURS").format({"n": sec / 3600})
	return TranslationServer.translate("MAIL_LEFT_SOON")


static func _tier_name(m: Dictionary) -> String:
	var tiers: Array = preload("res://mobile/battle/battle_rules.gd").TIERS
	var i := clampi(int(m.get("tier", 0)), 0, tiers.size() - 1)
	return TranslationServer.translate(str(tiers[i][0]))
