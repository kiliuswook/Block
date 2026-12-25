extends "res://tests/visual_capture.gd"
## 모바일 화면비 전수 점검: 기기별 뷰포트(expand 규칙 그대로)에서 모바일 화면을 전부 찍는다.
## 실행(저장 격리 권장 — APPDATA를 임시 폴더로): godot --path . res://tests/mobile_shots.tscn
##   -- --sizes=1080x1920,1080x2400  (화면 px 비율. 생략하면 SIZES)
##   -- --only=title,classic         (이름에 이 글자가 든 것만)
##   -- --safe=90,48                 (위·아래 안전 여백을 뷰포트 px로 흉내)
##   -- --loc=en_XA                  (로케일 강제)
##   -- --out=E:/.../dir
##   -- --plays                      (행동력 표시 켜기 — 시험 실행은 기본으로 꺼져 있다)
##   -- --audit                      (화면마다 UI 겹침 점검 → <out>/audit_<크기>.txt, 걸린 화면은 <화면>@<크기>_audit.png)
## → <out>/<화면>@<크기>.png

const ScreenFit := preload("res://core/scripts/screen_fit.gd")
const UiAudit := preload("res://tests/ui_audit.gd")
const UiMeasure := preload("res://tests/ui_measure.gd")
const UiMotion := preload("res://core/scripts/ui_motion.gd")  # --measure (2026-12-25 UI/UX 점검)
const UiKit := preload("res://core/scripts/ui_kit.gd")  # 4차 63 주 버튼 글자 표
const SIZES := ["1080x1920", "1080x2400", "1080x2640", "1440x1920", "1640x1920"]
const T := "res://mobile/ui/title_mobile.tscn"
const M := "res://mobile/ui/main_mobile.tscn"

var _out := OUT + "/mobile"
const MailBox := preload("res://mobile/mail/mail_box.gd")
var _only: PackedStringArray = []
var _xp := -1
var _tag := ""
var _audit := false
var _wallet := Vector2i(-1, -1)  # --wallet=
var _audit_log: PackedStringArray = []
var _measure := false
var _measure_log: PackedStringArray = []


func _ready() -> void:
	var sizes: Array = SIZES
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--sizes="):
			sizes = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--only="):
			_only = a.get_slice("=", 1).split(",")
		elif a == "--audit":
			_audit = true
		elif a == "--measure":  # 글자 크기·누를 곳 크기 측정 → measure_<크기>.txt (tests/ui_measure.gd)
			_measure = true
		elif a == "--plays":  # 행동력·판 수 표시를 켜고 찍는다 (위 줄 행동력 알약 등, 2026-12-14)
			Bm.plays_force = 1
		elif a.begins_with("--xp="):  # 계정 경험치 (위 바 프로필 원 게이지 확인, 2026-12-14)
			_xp = a.get_slice("=", 1).to_int()
		elif a.begins_with("--wallet="):  # 골드,캔 — 재화 자릿수를 바꿔 위 바가 버튼을 덮는지 (12-25 UI/UX 5차 69·83)
			var wv := a.get_slice("=", 1).split(",")
			_wallet = Vector2i(wv[0].to_int(), wv[1].to_int() if wv.size() > 1 else wv[0].to_int())
		elif a.begins_with("--out="):
			_out = a.get_slice("=", 1)
		elif a.begins_with("--loc="):
			TranslationServer.set_locale(a.get_slice("=", 1))
		elif a.begins_with("--safe="):
			var v := a.get_slice("=", 1).split(",")
			ScreenFit.debug_safe = Vector2(v[0].to_float(), v[1].to_float())
	DirAccess.make_dir_recursive_absolute(_out)
	await get_tree().process_frame
	for s: String in sizes:
		_tag = s
		await _fit(Vector2i(s.get_slice("x", 0).to_int(), s.get_slice("x", 1).to_int()))
		_audit_log = []
		_measure_log = []
		await _run_all()
		if _measure:
			var fm := FileAccess.open("%s/measure_%s.txt" % [_out, s], FileAccess.WRITE)
			fm.store_string("\n".join(_measure_log) + "\n")
			fm.close()
		if _audit:
			var fa := FileAccess.open("%s/audit_%s.txt" % [_out, s], FileAccess.WRITE)
			fa.store_string("
".join(_audit_log) + "
")
			fa.close()
	print("mobile_shots done")
	get_tree().quit()


func _fit(sz: Vector2i) -> void:
	var w := get_window()
	w.borderless = true
	w.position = Vector2i.ZERO
	# PC 가로(-- --mobile --play-pc, docs/systems/play_pc.md)는 1920×1080 판
	w.content_scale_size = ScreenFit.LAND_BASE if ScreenFit.landscape else ScreenFit.BASE
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.size = Vector2i(Vector2(sz) * minf(1.0, 1300.0 / maxi(sz.x, sz.y)))
	for i in 3:
		await get_tree().process_frame


func _shot(path: String, name: String, setup: Callable = Callable(), frames := 40) -> void:
	if not _only.is_empty():
		var hit := false
		for o in _only:
			hit = hit or name == o or (o.ends_with("*") and name.begins_with(o.trim_suffix("*")))
		if not hit:
			return
	var inst: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(inst)
	if path == M:
		inst.get_node("TouchControls").visible = true
	if setup.is_valid():
		setup.call(inst)
	var wallet_keep := Vector2i(GameState.gold, GameState.cans)
	if _wallet.x >= 0:
		GameState.gold = _wallet.x
		GameState.cans = _wallet.y
		GameState.wallet_changed.emit()
	for i in range(frames):
		await get_tree().process_frame
	# 타이틀 → 로비 꾹꾹이 전환이 아직 걷히는 중이면 끝날 때까지 기다린다 (12-25 UI/UX 4차 47·67:
	# 40 프레임 안에 다 안 걷혀 출석·업데이트 캡처에 발바닥이 남았다 — 실제 화면에는 없는 가짜 상태)
	for k in 600:
		var sr: Variant = inst.get("_sky_race")
		if typeof(sr) != TYPE_OBJECT or not is_instance_valid(sr) or not (sr as Node).is_inside_tree() or float((sr as Node).get("transition")) < 0.0:
			break
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s@%s.png" % [_out, name, _tag])
	if _measure:
		_measure_log.append(UiMeasure.line(name, UiMeasure.measure(get_tree().root, get_viewport().get_visible_rect().size)))
		# 그려 쓰는 글자의 실제 크기 (2026-12-25 UI/UX 2차) — 다시 그려 기록을 받는다
		UiAudit.begin()
		UiAudit.redraw_all(get_tree().root)
		await get_tree().process_frame
		await get_tree().process_frame
		var dr := UiMeasure.drawn(get_viewport().get_visible_rect().size, get_tree().root)
		var lowc := UiMeasure.contrast(get_viewport().get_visible_rect().size, img, get_tree().root)
		UiAudit.end()
		_measure_log.append("%s\tlow_contrast=%d\t%s" % [name, lowc.size(), ",".join(PackedStringArray(lowc.slice(0, 14)))])
		_measure_log.append("%s\tdrawn_small=%d\t%s" % [name, dr.size(), ",".join(PackedStringArray(dr.slice(0, 14)))])
		_measure_log.append("%s\tmain_btn=%s" % [name, ",".join(PackedStringArray(_main_btn_px()))])  # 4차 63
	if _audit:
		UiAudit.begin()
		UiAudit.redraw_all(get_tree().root)
		await get_tree().process_frame
		await get_tree().process_frame
		var vp := get_viewport().get_visible_rect().size
		var found := UiAudit.analyze(get_tree().root, vp)
		UiAudit.end()
		_audit_log.append("## %s@%s — %d" % [name, _tag, found.size()])
		for f: Dictionary in found:
			_audit_log.append("- [%s] %s" % [f.kind, f.msg])
		if not found.is_empty():
			UiAudit.mark(img, found, vp).save_png("%s/%s@%s_audit.png" % [_out, name, _tag])
	if _wallet.x >= 0:
		GameState.gold = wallet_keep.x
		GameState.cans = wallet_keep.y
	inst.queue_free()
	await get_tree().process_frame


## 우편함 캡처용 우편 (2026-12-14, docs/systems/mail.md) — 랭킹 보상 · 운영 우편(첨부 여럿) · 글만 있는 공지.
const MAIL_SAMPLE := [
	{"id": "r2970_classic", "kind": "rank", "mode": "classic", "rank": 1, "left": 27 * 86400,
		"attach": {"gold": 500, "cans": 10}},
	{"id": "t2970", "kind": "tier", "tier": 2, "week": 2970, "left": 20 * 86400,
		"attach": {"bcards": {"week": 2970, "n": 20}}},
	{"id": "m3", "kind": "admin", "title": "점검 보상", "body": "12월 14일 서버 점검에 함께해 주셔서 고마워요.",
		"sender": "운영팀", "left": 6 * 86400 + 3600,
		"attach": {"cans": 30, "energy": 10, "cats": {"detective": 2}, "gear": {"claw": 1}, "gold": 1000}},
	{"id": "m2", "kind": "admin", "title": "캣트리스 오픈 안내", "body": "새 시즌이 시작됐어요. 친구와 함께 올라 보세요!",
		"sender": "운영팀", "left": 5 * 3600, "attach": {}},
	# 받은 우편 — 기간 끝까지 아래에 [받음]으로 남는다 (2026-12-15)
	{"id": "m1", "kind": "admin", "title": "출시 기념 선물", "body": "캣트리스를 찾아 주셔서 고마워요!",
		"sender": "운영팀", "left": 22 * 86400, "claimed": true, "attach": {"cans": 10, "gold": 500}},
	{"id": "r2968_battle", "kind": "rank", "mode": "battle", "rank": 12, "left": 13 * 86400, "claimed": true,
		"attach": {"cans": 3}},
]


## 쿠폰 보상 우편 — 서버가 보내는 제목·보낸 이·본문 그대로(앱이 번역 문구로 바꿔 보인다).
const COUPON_MAIL := {"id": "m90", "kind": "admin", "title": "쿠폰 보상", "body": "쿠폰 TESTVIP 보상이에요",
	"sender": "쿠폰", "left": 30 * 86400,
	"attach": {"vip_days": 30, "gold": 1000, "cans": 10, "energy": 5, "cats": {"detective": 3}, "gear": {"claw": 2}}}


func _run_all() -> void:
	if _xp >= 0:
		GameState.xp = _xp
	var caps: Dictionary = GameState.copies.duplicate(true)
	var gold := GameState.gold
	# 출석체크 (2026-12-14, docs/systems/attendance.md) — 3일째 막 출석 · 굴려서 7 · 7일째 선물 날 · 상점 카드
	for st: Array in [["attend", 2, 0], ["attend_roll", 2, 7], ["attend_day7", 6, 0]]:
		await _shot(T, st[0], func(i: Node) -> void:
				GameState.attend_day = Bm.day_after(Bm.today(), -1)
				GameState.attend_streak = st[1]
				GameState.ad_counts = {}
				Bm.dice_force = st[2]
				i._dismiss_splash()
				i._lobby_goto(i.TAB_BATTLE, false)
				i._open_attend()
				if st[2] > 0:
					i._attend_pop._on_dice(), 150 if st[2] > 0 else 40)
	Bm.dice_force = 0
	# VIP 이용 중 출석 — 보라 띠 `VIP라서 출석 보상 10배` + 칸 x10 (2026-12-20)
	var vip_was := GameState.vip_until
	await _shot(T, "attend_vip", func(i: Node) -> void:
			GameState.attend_day = Bm.day_after(Bm.today(), -1)
			GameState.attend_streak = 2
			GameState.ad_counts = {}
			GameState.vip_until = Bm.day_after(Bm.today(), 20)
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._open_attend(), 40)
	GameState.vip_until = vip_was
	# VIP 프로필 테두리 — 로비 위 얼굴 (2026-12-20)
	await _shot(T, "hud_vip", func(i: Node) -> void:
			GameState.vip_until = Bm.day_after(Bm.today(), 20)
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false), 30)
	GameState.vip_until = vip_was
	await _shot(T, "attend_shop", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_SHOP, false)
			await get_tree().process_frame
			var sc: ScrollContainer = i._shop._scroll
			for c in i._shop._body.get_children():
				if c is Button and (c as Button).text == tr("ATTEND_OPEN"):
					sc.scroll_vertical = int(maxf(0.0, (c as Button).position.y * i._shop._k - 300.0)))
	MailBox.set_local(MAIL_SAMPLE.duplicate(true))  # 플레이 탭 위 줄에 우편 버튼(빨간 점 3)이 선다
	await _shot(T, "mail", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true)))
	# 받은 우편이 [받음]으로 아래에 남은 모습 — 목록 끝까지 내려 찍는다 (2026-12-15)
	await _shot(T, "mail_kept", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true))
			var sc: ScrollContainer = i._mail_pop._scroll
			sc.get_tree().process_frame.connect(func() -> void: sc.scroll_vertical = 99999, CONNECT_ONE_SHOT)
			sc.get_tree().create_timer(0.2).timeout.connect(func() -> void: sc.scroll_vertical = 99999))
	await _shot(T, "mail_got", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with(MAIL_SAMPLE.duplicate(true))
			i._mail_pop.show_got([{"id": "m3", "items": MailBox.preview(MAIL_SAMPLE[1].attach)},
					{"id": "r", "items": MailBox.preview(MAIL_SAMPLE[0].attach)}]))
	# 쿠폰 보상 우편 (2026-12-14, docs/systems/coupon.md) — 서버 redeem_coupon() 이 보내는 꼴 그대로.
	await _shot(T, "mail_coupon", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with([COUPON_MAIL.duplicate(true)] + MAIL_SAMPLE.duplicate(true)))
	await _shot(T, "mail_coupon_got", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with([COUPON_MAIL.duplicate(true)])
			i._mail_pop.show_got([{"id": "m90", "items": MailBox.preview(COUPON_MAIL.attach)}]))
	await _shot(T, "mail_empty", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with([]))
	# 12-25 UI/UX 4차 54·56: 불러오는 중 · 실패([다시 시도]) — 우편 · 순위 · 프로필 · 결제 중 · 결제 실패
	await _shot(T, "mail_loading", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with([])
			MailBox.state = "loading"
			i._mail_pop._rebuild())
	await _shot(T, "mail_fail", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._mail_pop.open_with([])
			MailBox.state = "fail"
			i._mail_pop._rebuild())
	await _shot(T, "rank_loading", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			var v: Node = i.get_node("UI/BattleRankView")
			v.open_with({})
			v.state = "loading"
			v._rebuild())
	await _shot(T, "rank_fail", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			var v: Node = i.get_node("UI/BattleRankView")
			v.open_with({})
			v.state = "fail"
			v._rebuild())
	for st2 in ["loading", "fail"]:
		await _shot(T, "profile_" + st2, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_BATTLE, false)
				i.open_profile()
				await get_tree().process_frame
				i._profile.state = st2
				i._profile._rebuild())
	await _shot(T, "buy_wait", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_SHOP, false)
			i._shop._say(tr("BM_BUYING")))
	await _shot(T, "buy_fail", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_SHOP, false)
			i._shop._say(Bm.fail_text(false), true))
	MailBox.set_local(MAIL_SAMPLE.duplicate(true))
	await _shot(T, "splash")
	await _shot(T, "menu", func(i: Node) -> void: i._dismiss_splash())
	# 기록·주간 랭킹이 있는 플레이 탭 (모드 카드의 최고 기록 · 내 랭킹).
	await _shot(T, "menu_rank", func(i: Node) -> void:
			GameState.record_classic(128450)
			GameState.record_weekly("classic", 128450)
			GameState.record_height(87)
			GameState.record_weekly("endless", 87)
			i._dismiss_splash()
			i._on_lobby_page(i.TAB_BATTLE)
			i._battle.set_my_rank({"rank": 37, "trophy": 1420, "games": 12}))  # 서바이벌 카드 내 랭킹 (2026-12-15)
	await _shot(T, "modes", func(i: Node) -> void: i._open_modes())
	await _shot(T, "chars", func(i: Node) -> void: i._open_chars())
	await _shot(T, "char_locked", func(i: Node) -> void: _view_cat(i, "baker"))
	await _shot(T, "feature", func(i: Node) -> void:
			_view_cat(i, "cream")
			i._open_feature_ask())
	# 캐릭터 정보 팝업 · 프로필 팝업 — 위 바(프로필·재화)는 딤 아래 어둡게 남는다 (2026-12-17)
	await _shot(T, "char_pop", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_CHARS, false)
			i._char_view = "cheese"
			i._open_char_pop())
	# 12-25 UI/UX 4차 64 버튼 색: 업그레이드할 수 있는 냥이(노랑) · 대표로 정할 수 있는 냥이(초록)
	var keep64 := [GameState.copies.duplicate(), GameState.cat_levels.duplicate(), GameState.gold,
			GameState.weapon_copies.duplicate(), GameState.weapon_levels.duplicate(), GameState.weapon_equipped]
	await _shot(T, "char_pop_ready", func(i: Node) -> void:
			GameState.copies["cheese"] = GameState.copies_for("cheese", 2)
			GameState.cat_levels["cheese"] = 1
			GameState.gold = 99999
			i._dismiss_splash()
			i._lobby_goto(i.TAB_CHARS, false)
			i._char_view = "cheese"
			i._open_char_pop())
	await _shot(T, "gear_pop_ready", func(i: Node) -> void:
			GameState.weapon_copies["yarn"] = 11
			GameState.weapon_levels["yarn"] = 1
			GameState.weapon_equipped = "claw"
			GameState.gold = 99999
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("yarn"))
	GameState.copies = keep64[0]
	GameState.cat_levels = keep64[1]
	GameState.gold = keep64[2]
	GameState.weapon_copies = keep64[3]
	GameState.weapon_levels = keep64[4]
	GameState.weapon_equipped = keep64[5]
	await _shot(T, "profile_pop", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i.open_profile())
	await _shot(T, "mycat", func(i: Node) -> void: _view_cat(i, "mycat"))
	await _shot(T, "mycat_buy", func(i: Node) -> void:
			_view_cat(i, "mycat")
			i._customizer._cur = 5
			i._customizer._refresh()
			i._customizer._pick("eyes", 12))
	await _shot(T, "battle", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._battle.set_my_rank({"rank": 0, "trophy": 1006, "games": 2}))  # 아직 순위 없음 = `- 2/5판`
	for pop: Array in [["battle_info", "info", "battle"], ["coop_info", "info", "coop"],
			["battle_reward", "reward", "battle"], ["coop_reward", "reward", "coop"]]:
		await _shot(T, str(pop[0]), func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_BATTLE, false)
				if str(pop[1]) == "info":
					i._battle.info_pressed.emit(str(pop[2]))
				else:
					i._battle.reward_pressed.emit(str(pop[2])))
	await _shot(T, "items", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false))
	# 장비 정보 팝업 — 보유 장비 / 못 얻은 장비 (2026-12-11)
	await _shot(T, "gear_pop", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("claw"))
	await _shot(T, "gear_pop_locked", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("drill"))
	await _shot(T, "gear_pop_spring", func(i: Node) -> void:  # 2026-12-14 스프링 발판
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("spring"))
	await _shot(T, "gear_pop_gust", func(i: Node) -> void:  # 2026-12-17 냥냥 장풍
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("gust"))
	await _shot(T, "gear_pop_bomb", func(i: Node) -> void:  # 2026-12-20 째깍 폭탄
			i._dismiss_splash()
			i._lobby_goto(i.TAB_ITEMS, false)
			i._wpn._open_pop("bomb"))
	# 장비 뽑기 — 캐릭터 뽑기와 같은 카드 · 결과 트레이 (2026-12-11)
	var wcopies: Dictionary = GameState.weapon_copies.duplicate(true)
	await _shot(T, "gear_gacha", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_GACHA, false)
			i._set_gacha_tab(i._gacha_modes().find(GameState.GACHA_GEAR)))
	await _shot(T, "gear_odds", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_GACHA, false)
			i._set_gacha_tab(i._gacha_modes().find(GameState.GACHA_GEAR))
			i._odds.open(GameState.GACHA_GEAR))
	GameState.cans = 9999  # 2026-12-13: 장비 뽑기는 캔
	await _shot(T, "gear_gacha_result", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_GACHA, false)
			i._set_gacha_tab(i._gacha_modes().find(GameState.GACHA_GEAR))
			i._gacha_n[GameState.GACHA_GEAR] = 10
			i._on_gacha(GameState.GACHA_GEAR)
			i._pull_t = 99.0
			i._process(0.0)
			i._gacha_tray.queue_redraw())
	# 한 장 — 기계 연출 끝의 열린 캡슐 (장비 그림 · 이름 · 모은 카드 막대)
	await _shot(T, "gear_show_open", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_GACHA, false)
			i._set_gacha_tab(i._gacha_modes().find(GameState.GACHA_GEAR))
			i._gacha_n[GameState.GACHA_GEAR] = 1
			i._on_gacha(GameState.GACHA_GEAR)
			i._gacha_show.skip(), 110)
	await _shot(T, "gear_show_crank", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_GACHA, false)
			i._set_gacha_tab(i._gacha_modes().find(GameState.GACHA_GEAR))
			i._gacha_show.force_intro = 0
			i._gacha_n[GameState.GACHA_GEAR] = 1
			i._on_gacha(GameState.GACHA_GEAR), 70)
	GameState.gold = gold
	GameState.weapon_copies = wcopies
	# 12-25 UI/UX 4차 57: VIP 가 아닌 저장 — 상점 VIP 줄(값 · '첫 결제 50% 할인' 줄 · 사기 버튼) · 출석 광고 주사위 · 로비 행동력
	var vip_keep57 := GameState.vip_until
	GameState.vip_until = ""
	await _shot(T, "novip_shop", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_SHOP, false))
	await _shot(T, "novip_attend", func(i: Node) -> void:
			GameState.attend_day = Bm.day_after(Bm.today(), -1)
			GameState.attend_streak = 2
			GameState.ad_counts = {}
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._open_attend(), 40)
	await _shot(T, "novip_energy", func(i: Node) -> void:
			GameState.energy = 3
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false))
	Bm.plays_force = 1  # 휴대폰과 같이 행동력·광고 충전을 켠다 — 광고는 시험에서 안 불러와져 회색 + 이유 줄 (5차 74)
	await _shot(T, "energy_short", func(i: Node) -> void:  # 행동력이 없을 때 시작을 누름 (4차 54)
			GameState.energy = 0
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			await get_tree().process_frame
			i.open_energy_pop(), 40)
	Bm.plays_force = -1
	GameState.energy = 10
	GameState.vip_until = vip_keep57
	# 상점 탭 — 위 · 가운데 · 끝까지 내린 자리 (2026-12-05 카드 겹침 점검)
	for k in 3:
		await _shot(T, "shop%d" % k, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_SHOP, false)
				await get_tree().process_frame
				await get_tree().process_frame
				var sc: ScrollContainer = i._shop._scroll
				var vmax := sc.get_v_scroll_bar().max_value - sc.size.y
				sc.scroll_vertical = int(vmax * k / 2.0))
	# 스타터 팩 자리 (12-25 4차 44: 판매를 끈 전후) — 설치 첫날 · 안 산 계정, VIP 아님 · VIP
	var st_keep := [GameState.install_day, GameState.starter_bought, GameState.vip_until]
	GameState.install_day = Bm.today()
	GameState.starter_bought = false
	for k in 2:
		GameState.vip_until = Bm.day_after(Bm.today(), 20) if k == 1 else ""
		await _shot(T, "shop_starter%d" % k, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_SHOP, false)
				await get_tree().process_frame
				await get_tree().process_frame
				var sc: ScrollContainer = i._shop._scroll  # 골드 절 제목이 화면 아래쪽에 오게 = 그 위 스타터 팩 자리
				sc.scroll_vertical = int(float(i._shop._gold_y) * float(i._shop._k) - sc.size.y + 260.0))
	GameState.install_day = st_keep[0]
	GameState.starter_bought = st_keep[1]
	GameState.vip_until = st_keep[2]
	# VIP 인 상점 — 위 · 가운데 (12-25 UI/UX 3차 증거: VIP 아님 · VIP 두 상태)
	var vip_keep := GameState.vip_until
	GameState.vip_until = Bm.day_after(Bm.today(), 20)
	for k in 2:
		await _shot(T, "shop_vip%d" % k, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_SHOP, false)
				await get_tree().process_frame
				await get_tree().process_frame
				var sc: ScrollContainer = i._shop._scroll
				var vmax := sc.get_v_scroll_bar().max_value - sc.size.y
				sc.scroll_vertical = int(vmax * k / 2.0))
	GameState.vip_until = vip_keep
	# 패키지 큰 카드 — 장비 · 캐릭터 (2026-12-15, docs/systems/package.md 6절)
	for k in 2:
		await _shot(T, "shop_pkg%d" % k, func(i: Node) -> void:
				i._dismiss_splash()
				i._lobby_goto(i.TAB_SHOP, false)
				await get_tree().process_frame
				await get_tree().process_frame
				var sh: Node = i._shop
				sh._scroll.scroll_vertical = int((float(sh._sec_y.get(3, 0.0)) + k * (sh.PKG_BIG_H + 22.0)) * sh._k))
	# 뽑기로 장비 카드를 30장 모아 둔 경우 — 11·40·100장, 3차에서 넘친 30장은 캔 30개 (2026-12-15 원더 예시)
	var wc_keep: Dictionary = GameState.weapon_copies.duplicate()
	GameState.weapon_copies[GameState.package_item("gear")] = 30
	await _shot(T, "shop_pkg_owned", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_SHOP, false)
			await get_tree().process_frame
			await get_tree().process_frame
			var sh: Node = i._shop
			sh._scroll.scroll_vertical = int(float(sh._sec_y.get(3, 0.0)) * sh._k))
	GameState.weapon_copies = wc_keep
	await _shot(T, "gacha", func(i: Node) -> void: i._open_gacha())
	await _shot(T, "gacha_sel", func(i: Node) -> void:  # 2026-12-13: 둘째 열 = 장비 뽑기 (선택 뽑기 뺌)
			i._open_gacha()
			i._set_gacha_tab(1))
	await _shot(T, "gacha_pick", func(i: Node) -> void:
			i._open_gacha()
			i._open_gacha_pick())
	GameState.gold = 9999
	await _shot(T, "gacha_result", func(i: Node) -> void:
			i._open_gacha()
			i._gacha_n[0] = GameState.GACHA_MAX
			i._on_gacha(0)
			i._pull_t = 99.0
			i._process(0.0)
			i._gacha_tray.queue_redraw())
	GameState.gold = 9999
	# 픽업 알약 — 윗줄에서도 트레이 밖으로 잘리지 않고 아랫줄에서 윗줄 캡슐을 가리지 않는다
	await _shot(T, "gacha_result_pickup", func(i: Node) -> void:
			i._open_gacha()
			i._gacha_n[0] = GameState.GACHA_MAX
			i._on_gacha(0)
			for k: int in [2, 3, 6]:
				if k < i._last_pull.size():
					i._last_pull[k]["pickup"] = true
			i._unlock_queue.clear()  # 해금 팝업 없이 트레이만
			i._pull_t = 99.0
			i._process(0.0)
			i._gacha_tray.queue_redraw())
	# 뽑기 결과 위 알림 글 — 카드 아래 [확인]을 가리지 않고 카드 위에 뜬다 (2026-12-25 UI/UX 2차)
	# 로비(플레이 탭) 알림 글 — 아래 탭 위에 보여야 한다 (2026-12-25 UI/UX 3차, r2 문제 36)
	await _shot(T, "lobby_toast", func(i: Node) -> void:
			i._dismiss_splash()
			i._lobby_goto(i.TAB_BATTLE, false)
			i._show_toast(tr("RANK_REPLAY_FAIL"), Color(1.0, 0.55, 0.5))
			if i._toast_tween:
				i._toast_tween.kill())
	await _shot(T, "gacha_result_toast", func(i: Node) -> void:
			i._open_gacha()
			i._gacha_n[0] = GameState.GACHA_MAX
			i._on_gacha(0)
			i._unlock_queue.clear()
			i._pull_t = 99.0
			i._process(0.0)
			i._pull_toast = []
			i._show_toast(tr("SHOP_GACHA_GOT").format({"name": tr(str(GameState.get_cat("cream").get("name", "cream"))), "prog": "3/10"}), Color.WHITE)
			if i._toast_tween:
				i._toast_tween.kill()  # 캡처가 늦게 찍혀도 사라지지 않게
			i._gacha_tray.queue_redraw())
	GameState.gold = gold
	GameState.copies = caps
	await _shot(T, "unlock", func(i: Node) -> void:
			i._open_gacha()
			i._unlock_queue.assign([{"cat": "cheese", "grade": 3}])
			i._unlock_at = 0
			i._open_unlock())
	await _shot(T, "ranks", func(i: Node) -> void: i._open_ranks())
	# 랭킹 팝업 — 주간(내가 6위) · 누적(스테이지 모드, STAGE 줄) · 순위 없음
	# 주간 줄의 ▶(2026-12-08): 이번 주 최고 판 파일이 있어야 내 줄에 선다 — 시즌 판을 잠깐
	# 이번 주 판으로 적었다가 찍은 뒤 원래대로 되돌린다 (user:// 를 실기와 같이 쓴다).
	var wk_path := ProjectSettings.globalize_path(Replays._path(Replays.WEEKLY_PREFIX + "endless"))
	var wk_backup := FileAccess.get_file_as_bytes(wk_path) if FileAccess.file_exists(wk_path) 			else PackedByteArray()
	var season_rep := Replays.load_replay("endless")
	Replays.save_weekly("endless", season_rep if not season_rep.is_empty() 			else {"v": 2, "frames": PackedInt32Array([0])})
	await _shot(T, "ranks_weekly", func(i: Node) -> void:
		_seed_board("endless", true, 5, 61)
		i._rank_mode = "endless"
		i._rank_weekly = true
		i._open_ranks()
		_seed_board("endless", true, 5, 61))
	if wk_backup.is_empty():
		DirAccess.remove_absolute(wk_path)
	else:
		var wf := FileAccess.open(wk_path, FileAccess.WRITE)
		wf.store_buffer(wk_backup)
		wf.close()
	await _shot(T, "ranks_all", func(i: Node) -> void:
		_seed_board("classic", false, 11, 31200)
		i._rank_mode = "classic"
		i._rank_weekly = false
		i._open_ranks()
		_seed_board("classic", false, 11, 31200)
		i._refresh_rank_list())
	await _shot(T, "ranks_none", func(i: Node) -> void:
		_seed_board("classic", true, -1, 0)
		i._rank_mode = "classic"
		i._rank_weekly = true
		i._open_ranks()
		_seed_board("classic", true, -1, 0)
		i._refresh_rank_list())
	await _shot(T, "nick", func(i: Node) -> void: i._open_nick_pop())
	await _shot(T, "achv", func(i: Node) -> void: i._open_achv())
	# 연계 업적 — 받을 보상이 있는 줄기 · 진행 중 · 다 끝낸 줄기가 섞인 상태
	var keep := [GameState.achv.duplicate(), GameState.achv_claimed.duplicate(), GameState.best_height,
			GameState.games_played, GameState.gacha_drawn, GameState.gold_earned, GameState.lines_total]
	GameState.achv = []
	GameState.achv_claimed = ["HEIGHT_25", "GRADE_2", "GRADE_3", "GRADE_4", "GACHA_10"]
	GameState.best_height = 63
	GameState.games_played = 214
	GameState.gacha_drawn = 37
	GameState.gold_earned = 3420
	GameState.lines_total = 356
	await _shot(T, "achv_mid", func(i: Node) -> void: i._open_achv())
	# 같은 상태를 아래로 굴려 진행 중 · 다 끝낸 줄기(회색 판)가 보이게
	await _shot(T, "achv_mid_scrolled", func(i: Node) -> void:
		i._open_achv()
		var sc: ScrollContainer = i._achv._list.get_parent()
		await get_tree().process_frame
		sc.scroll_vertical = 100000)
	await _shot(T, "menu_achv_dot", func(i: Node) -> void: i._dismiss_splash())
	# 보상 획득 연출 — 하나 받기 · 모두 받기
	await _shot(T, "achv_claim", func(i: Node) -> void:
		i._open_achv()
		i._achv._play_fx([{"cat": "ninja", "n": 3, "cans": 0}], Vector2(900.0, 600.0))
		i._achv._fx_t = 0.75)
	await _shot(T, "achv_claim_cans", func(i: Node) -> void:
		i._open_achv()
		i._achv._play_fx([{"cans": 2}], Vector2(900.0, 600.0))
		i._achv._fx_t = 0.75)
	await _shot(T, "achv_claim_all", func(i: Node) -> void:
		i._open_achv()
		i._achv._play_fx([{"cat": "black", "n": 1, "cans": 0}, {"cans": 2},
				{"cat": "ninja", "n": 3, "cans": 0}, {"cans": 5}, {"cat": "robot", "n": 3, "cans": 0}],
				Vector2(170.0, 220.0))
		i._achv._fx_t = 0.95)
	GameState.achv = keep[0]
	GameState.achv_claimed = keep[1]
	GameState.best_height = keep[2]
	GameState.games_played = keep[3]
	GameState.gacha_drawn = keep[4]
	GameState.gold_earned = keep[5]
	GameState.lines_total = keep[6]
	await _shot(T, "settings", func(i: Node) -> void: i._settings.open())
	# 쿠폰 입력 (2026-12-14, docs/systems/coupon.md) — 빈 칸 · 코드 입력 · 성공 · 이미 쓴 쿠폰
	await _shot(T, "coupon", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_coupon())
	await _shot(T, "coupon_typed", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_coupon()
			i._settings._coupon_pop._edit.text = "TESTVIP")
	await _shot(T, "coupon_ok", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_coupon()
			i._settings._coupon_pop._show_result("ok"))
	await _shot(T, "coupon_used", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_coupon()
			i._settings._coupon_pop._edit.text = "TESTVIP"
			i._settings._coupon_pop._show_result("already_used"))
	# 계정 줄 — 연결된 상태와 "기록 불러오기" 확인 팝업 (docs/systems/account.md)
	await _shot(T, "set_account_linked", func(i: Node) -> void:
			Cloud.provider = "google"
			Cloud.email = "cattris.player@gmail.com"
			i._settings.open())
	Cloud.provider = ""
	Cloud.email = ""
	await _shot(T, "set_account_switch", func(i: Node) -> void:
			i._settings.open()
			i._settings._ask_switch())
	await _shot(T, "set_lang", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_lang_list())
	await _shot(T, "dev", func(i: Node) -> void:
			if i._dev:
				i._dev.open())
	await _shot(T, "replay", func(i: Node) -> void:
			i._replay_viewer.open({"v": 1, "mode": 1, "cat": "gray", "rows": 20, "level": 1,
				"frames": PackedInt32Array([320, 1216, 2, 0, 3, 14, 1, 1500,
					330, 1180, 2, 0, 3, 15, 1, 1498]),
				"events": [{"f": 0, "a": PackedInt32Array([0, 19, 0, 1, 19, 1, 2, 19, 2]),
					"d": PackedInt32Array()}]}, "테스트냥  ·  42층")
			i._replay_viewer.playing_back = false)
	GameState.mode = GameState.MODE_CLASSIC
	await _shot(M, "classic", func(i: Node) -> void:
			var b: Node = i.get_node("Board")
			b._classic_setup_level(5)
			b.level_lines = 4
			b._spawn_piece()
			EventBus.score_changed.emit(1234567)
			i._on_classic_level_started(5, Board.classic_quota(5), b.level_garbage)
			i._on_classic_level_progress(4, Board.classic_quota(5)))
	# 한 손가락 제스처: 처음 몇 판의 안내 · 안내가 끝난 뒤 밀면서 튕기는 순간 · 설정 목록
	for k: int in [GameState.TOUCH_PAD, GameState.TOUCH_COLUMN, GameState.TOUCH_HALVES]:
		GameState.touch_scheme = k
		GameState.touch_games = {}
		await _shot(M, "touch%d_hint" % k)
		GameState.touch_games = {str(k): 99}
		await _shot(M, "touch%d_play" % k, func(i: Node) -> void:
				var g: Control = i.get_node("TouchControls/GesturePad")
				var c: Vector2 = g.get_global_rect().get_center() + Vector2(120.0, 30.0)
				g._begin(0, c)
				g._move(0, c + Vector2(40.0, 0.0))
				g._fingers[0].start_t -= 1.0)
	GameState.touch_scheme = GameState.TOUCH_GESTURE
	await _shot(M, "pause_touch", func(i: Node) -> void:
			i.get_node("Board").is_paused = true
			i.settings_panel.open(false))
	GameState.touch_games = {}
	await _shot(M, "gesture_hint")
	GameState.touch_games = {"1": 99}
	await _shot(M, "gesture_play", func(i: Node) -> void:
			var g: Control = i.get_node("TouchControls/GesturePad")
			var c: Vector2 = g.get_global_rect().get_center() + Vector2(150.0, 60.0)
			g._begin(0, c)
			g._move(0, c + Vector2(60.0, -6.0))
			g._flash = "jump"
			g._flash_at = c + Vector2(60.0, -6.0)
			g._flash_t = 1.5)
	await _shot(T, "set_touch", func(i: Node) -> void:
			i._settings.open()
			i._settings._open_touch_list())
	GameState.touch_scheme = GameState.TOUCH_BUTTONS
	GameState.touch_games = {}
	await _shot(M, "pause", func(i: Node) -> void: i.settings_panel.open(false))
	GameState.mode = GameState.MODE_ENDLESS
	await _shot(M, "endless", func(i: Node) -> void:
			EventBus.score_changed.emit(1234567)
			_seed_far_lava(i))
	await _shot(M, "fever", func(i: Node) -> void: _seed_fever(i, true))
	await _shot(M, "milestone", func(i: Node) -> void:
			EventBus.height_changed.emit(130)
			i._show_milestone(130)
			i._show_new_record())
	# 부활 창 — 모의 광고가 되는 플랫폼에서만 뜬다 (docs/systems/bm.md 2.1절).
	var keep_impl: PlatformBase = Platform.impl
	Platform.impl = load("res://mobile/mobile_platform.gd").new()
	Platform.impl.mock = true
	await _shot(M, "revive", func(i: Node) -> void:
			i.get_node("Board")._kill_player()
			i.revive_prompt.open(), 150)  # 창이 다 떠오른 뒤 (2026-12-04 테 검수)
	Platform.impl = keep_impl
	await _shot(M, "death", func(i: Node) -> void:
			i.get_node("Board")._kill_player()
			i._revive_pending = false  # 부활 창이 0.7초 뒤 결과창 위에 떠오르던 것(찍는 시각에 따라 반쯤 보였다)
			i._reveal_user_hud()
			i.get_node("PopupLayer/DeathPopup").open("", true, "+76", "", "+55", {},
					[["SCORE", "1,520"], ["LEVEL", "2"], ["LINES", "3"]]))
	var xp_keep := GameState.xp
	await _shot(M, "levelup", func(i: Node) -> void:
			i.get_node("Board")._kill_player()
			i._revive_pending = false
			i._reveal_user_hud()
			var d: Node = i.get_node("PopupLayer/DeathPopup")
			d.open("", true, "+76", "", "+55", {}, [["SCORE", "1,520"], ["LEVEL", "2"], ["LINES", "3"]])
			# 실제 값으로 (12-25 4차 49·67: 예전 캡처는 레벨업을 거치지 않아 "LEVEL 00 · 골드 +0" 이었다)
			# 게이지도 실제처럼 그 레벨에 막 오른 값 (4차 67: Lv.1 0/120 게이지 위에 LEVEL 02 창이 떴다)
			if Account.level() < 2:
				GameState.xp = Account.xp_need(1) + 10
				i._reveal_user_hud()
			var lv := maxi(2, Account.level())
			d._lvup_level = lv
			d._lvup_gold = Account.level_reward(lv)
			d._xp_val = float(GameState.xp)  # 결과창 · 레벨업 창 게이지도 오른 뒤 값
			d._xp_to = GameState.xp
			if d.get("_xp_gauge") != null:
				d._xp_gauge.queue_redraw()
			d._open_levelup())
	GameState.copies = caps
	GameState.gold = gold
	GameState.xp = xp_keep


## 랭킹 보드에 봇 줄을 채우고 내 줄을 at 번째(0부터, -1 = 없음)에 넣는다.
func _seed_board(mode_key: String, weekly: bool, at: int, my_v: int) -> void:
	var list: Array = Ranks._mock_entries(mode_key, weekly)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.v) > int(b.v))
	for n in list.size():
		list[n]["stage"] = maxi(1, 14 - n)
	if at >= 0:
		list.insert(at, {"id": Ranks.my_id(), "name": GameState.display_name(), "v": my_v,
				"cat": GameState.selected_cat, "stage": 6})
		for n in list.size():  # 내 줄이 그 자리에 서도록 위쪽 값을 올린다
			if n < at:
				list[n]["v"] = maxi(int(list[n].v), my_v + (at - n) * 3)
			elif n > at:
				list[n]["v"] = mini(int(list[n].v), my_v - (n - at))
	Ranks.board[("wk_" if weekly else "") + mode_key] = list
	if weekly:
		GameState.weekly[mode_key] = my_v
	elif mode_key == "classic":
		GameState.classic_best = my_v
	else:
		GameState.best_height = my_v


## 화면의 주 버튼(폭 화면 280 px↑ · 목록 밖 · 글자 있는 버튼) 글자 크기 — `글자@화면px` (12-25 UI/UX 4차 63 표).
func _main_btn_px() -> Array:
	var out: Array = []
	var vk := UiKit.view_k
	for n in get_tree().root.find_children("*", "Button", true, false):
		var b := n as Button
		if not b.is_visible_in_tree() or b.text.strip_edges() == "" or b.toggle_mode:
			continue
		var p := b.get_parent()
		var in_scroll := false
		while p != null:
			if p is ScrollContainer:
				in_scroll = true
				break
			p = p.get_parent()
		var k := b.get_global_transform_with_canvas().get_scale().y * vk
		if in_scroll or b.size.x * k < 280.0:
			continue
		out.append("%s@%d" % [b.text.replace("\u2060", "").left(10), int(round(b.get_theme_font_size("font_size") * k))])
	return out
