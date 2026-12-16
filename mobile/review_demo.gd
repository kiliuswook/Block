extends Node
## 앱 심사 녹화용 자동 진행 (App Store 2.1 "Information Needed" 답변 영상, 2026-12-16).
## 앱을 켠 그대로의 화면 흐름을 사람이 누르듯 차례로 지나간다:
## 스플래시 → 첫 닉네임 → 출석 → 플레이 탭 → 서바이벌 한 판(빈자리 AI) → 싱글 무한모드 한 판 →
## 뽑기 탭(확률 보기·뽑기 한 번) → 캐릭터 탭 → 장비 탭 → 상점 탭 → 설정.
## 판 안에서는 내 냥이를 AI 손(coop_cat.ai)으로 움직인다.
##
## 평소 빌드에서는 꺼져 있다. 켜는 길: project.godot 에 `cattris/review_demo=true`(Codemagic `ios-review-recording`
## 워크플로가 빌드 안에서만 넣는다) 또는 실행 인자 `-- --review-demo`. boot.gd 가 한 번만 띄운다.
## 개발 PC 시험: `godot --path . res://tests/review_demo.tscn -- --shots` → .tmp_shots/review/ 에 단계마다 캡처(오프라인).
## 문서: docs/systems/store_release.md 7.1절

const TITLE := "res://mobile/ui/title_mobile.tscn"
const COOP := "res://mobile/coop/coop_main.tscn"
const NICK := "Kitty"
const MATCH_AI_TIME := 40.0  # 서바이벌에서 AI 손으로 버티는 시간 — 지나면 손을 떼 자연스럽게 탈락한다
const SOLO_AI_TIME := 25.0
const OUT := "res://.tmp_shots/review/"
## 로비 탭 번호 (title_mobile.gd TAB_*)
# 0 상점 · 1 뽑기 · 2 플레이 · 3 캐릭터 · 4 장비

var _shots := false
var _n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shots = "--shots" in OS.get_cmdline_user_args()
	if _shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	print("[ReviewDemo] start")
	_run()


func _run() -> void:
	var t: Node = await _scene(TITLE)
	await _sec(4.0)
	await _shot("splash")
	if t.get("_splash"):
		t.call("_dismiss_splash")
	await _sec(2.0)
	# 첫 닉네임
	var pop: Control = t.get("_first_nick")
	if pop != null and pop.visible:
		await _shot("nick")
		var edit: LineEdit = t.get("_first_nick_edit")
		for i in NICK.length():
			edit.text = NICK.substr(0, i + 1)
			edit.caret_column = edit.text.length()
			await _sec(0.18)
		await _sec(0.8)
		t.call("_confirm_first_nick")
		await _sec(2.0)
	# 출석 팝업
	var att: Control = t.get("_attend_pop")
	if att != null and att.visible:
		await _sec(2.5)
		await _shot("attend")
		var ok: Button = att.get("_ok")
		if ok != null:
			ok.pressed.emit()
		await _sec(1.5)
	await _shot("lobby")
	await _sec(3.0)
	# 서바이벌 — 대기룸, 빈자리는 AI 가 채운다
	t.call("_start_coop")
	await _sec(3.0)
	await _shot("matching")
	var g: Node = await _scene(COOP, 40.0)
	if g != null:
		await _play(g, MATCH_AI_TIME, false)
	t = await _scene(TITLE)
	await _sec(3.0)
	await _close_popups(t)
	await _shot("lobby2")
	# 싱글 무한모드
	t.call("_start_solo")
	g = await _scene(COOP, 20.0)
	if g != null:
		await _play(g, SOLO_AI_TIME, true)
	t = await _scene(TITLE)
	await _sec(3.0)
	await _close_popups(t)
	# 뽑기 탭 — 확률 보기 + 뽑기 한 번(판에서 번 골드로)
	t.call("_lobby_goto", 1)
	await _sec(2.5)
	await _shot("gacha")
	var odds: Control = t.get("_odds")
	if odds != null:
		odds.call("open", GameState.GACHA_RANDOM)
		await _sec(4.0)
		await _shot("odds")
		odds.call("close")
		await _sec(1.5)
	if GameState.gold >= GameState.GACHA_PRICE:
		t.call("_set_gacha_count", GameState.GACHA_RANDOM, 1)
		await _sec(1.0)
		t.call("_on_gacha", GameState.GACHA_RANDOM)
		await _sec(7.0)
		await _shot("gacha_result")
		await _close_gacha_flow(t)
	# 캐릭터 탭
	t.call("_lobby_goto", 3)
	await _sec(3.0)
	await _shot("chars")
	# 장비 탭
	t.call("_lobby_goto", 4)
	await _sec(3.0)
	await _shot("items")
	# 상점 탭 — 출석·VIP·패키지·캔 상품(인앱 결제)
	t.call("_lobby_goto", 0)
	await _sec(3.0)
	await _shot("shop")
	await _scroll_shop(t)
	# 설정
	var st: Node = t.get("_settings")
	if st != null:
		st.call("open")
		await _sec(4.0)
		await _shot("settings")
		st.call("close")
		await _sec(1.5)
	t.call("_lobby_goto", 2)
	await _sec(3.0)
	await _shot("end")
	print("[ReviewDemo] done")
	if _shots:
		get_tree().quit()


## 판 하나 — 시작하면 AI 손, 시간이 지나면 손을 떼고, 탈락하면 결과창 → 로비.
func _play(g: Node, ai_time: float, solo: bool) -> void:
	var board: Node = g.get("board")
	var wait := 0.0
	while not bool(board.get("playing")) and wait < 20.0:
		await _sec(0.25)
		wait += 0.25
	var me: Node = board.get("me")
	if me != null:
		me.set("ai", true)
	await _sec(ai_time * 0.5)
	await _shot("solo" if solo else "match")
	await _sec(ai_time * 0.5)
	if me != null:
		me.set("ai", false)  # 손을 뗀다 — 블록·용암에 곧 탈락
	wait = 0.0
	while wait < 60.0:
		await _sec(0.5)
		wait += 0.5
		if solo:
			# 싱글은 쓰러지면 곧 결과창(판이 멈춘다) — 그걸로 끝을 안다
			if not bool(board.get("playing")):
				await _sec(2.0)
				break
		elif g.call("can_see_result") or bool(g.get("_coop_done")):
			if not bool(g.get("_coop_done")):
				await _sec(2.0)
				g.call("_see_result")
			break
	await _sec(9.0)  # 결과창 보상 연출
	await _shot("solo_result" if solo else "match_result")
	g.call("_to_title")


## 뽑기 뒤 차례로 뜨는 것(기계 연출 → 새 냥이 안내 → 결과 트레이)을 하나씩 닫는다.
func _close_gacha_flow(t: Node) -> void:
	for i in 12:
		var show_: Variant = t.get("_gacha_show")
		var unlock: Variant = t.get("_unlock_pop")
		var result: Variant = t.get("_gacha_result")
		if show_ is CanvasItem and (show_ as CanvasItem).visible:
			show_.call("skip")
			await _sec(2.5)
		elif unlock is CanvasItem and (unlock as CanvasItem).visible:
			await _sec(2.0)
			await _shot("unlock")
			t.call("_next_unlock")
			await _sec(1.5)
		elif result is CanvasItem and (result as CanvasItem).visible:
			t.call("_close_gacha_result")
			await _sec(1.5)
		else:
			return


func _close_popups(t: Node) -> void:
	for i in 4:
		var top := _top_popup(t)
		if top == null:
			return
		await _sec(2.0)
		await _shot("popup")
		if top.has_method("close"):
			top.call("close")
		else:
			top.visible = false
		await _sec(1.0)


## 판 뒤 로비에 뜬 팝업(레벨업·보상 등) — 보이는 오버레이 하나.
func _top_popup(t: Node) -> Control:
	var list: Array = t.get("_overlays")
	for p: Variant in list:
		if p is Control and is_instance_valid(p) and (p as Control).visible:
			return p
	return null


func _scroll_shop(t: Node) -> void:
	var shop: Node = t.get("_shop")
	if shop == null:
		return
	var sc := _find_scroll(shop)
	if sc == null:
		await _sec(3.0)
		return
	var bar := sc.get_v_scroll_bar()
	var end := bar.max_value - bar.page
	var steps := 40
	for i in steps + 1:
		sc.scroll_vertical = int(end * float(i) / steps)
		await _sec(0.1)
	await _sec(2.0)
	await _shot("shop_bottom")
	for i in steps + 1:
		sc.scroll_vertical = int(end * (1.0 - float(i) / steps))
		await _sec(0.06)
	await _sec(1.0)


func _find_scroll(n: Node) -> ScrollContainer:
	if n is ScrollContainer:
		return n
	for c in n.get_children():
		var s := _find_scroll(c)
		if s != null:
			return s
	return null


## 지금 씬이 path 가 될 때까지 기다린다(시간이 넘으면 null).
func _scene(path: String, limit := 60.0) -> Node:
	var t := 0.0
	while t < limit:
		var s := get_tree().current_scene
		if s != null and s.scene_file_path == path and s.is_node_ready():
			await _sec(0.5)
			return get_tree().current_scene
		await _sec(0.25)
		t += 0.25
	print("[ReviewDemo] scene wait timeout ", path)
	return null


func _sec(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(tag: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	_n += 1
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + "%02d_%s.png" % [_n, tag]))
	print("[ReviewDemo] shot ", tag)
