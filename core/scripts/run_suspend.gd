extends RefCounted
## 판 이어하기 저장 (docs/systems/run_suspend.md) — class_name 없음, preload 로 쓴다.
##
## 일시정지 > `타이틀로 나가기`(세로 화면, 스테이지·무한)와 앱이 뒤로 갈 때 지금 판을 통째로 적어 두고,
## 타이틀에서 같은 모드를 누르면 `이어하기`로 그 자리에서 다시 연다.
##   - 모드마다 저장 한 칸(`user://suspend_<모드>.dat`). save.json 밖이라 클라우드로 옮겨 가지 않는다.
##   - 이어서 시작하는 순간 파일을 지운다(`take()`) — 같은 저장으로 되돌려 다시 하기를 막는다.
##     다시 나가면 그때의 판을 새로 적는다.
##   - 보드·냥이는 스크립트 변수를 통째로 적는다(속성 목록을 훑는다 — 새 상태 변수가 생겨도
##     따로 손댈 필요가 없다). 화면 배치에 딸린 값(카메라 배율·우물 자리)은 새 화면에서 다시 낸다.
##   - 리플레이 기록(rec_*)도 같이 적어 이어서 한 판도 처음부터 끝까지 한 기록이 된다.

const BmTest := preload("res://platform/bm_test.gd")

const VERSION := 1

## 보드에서 적지 않는 변수 — 화면 배치(새 화면에서 다시 낸다) · 노드에 딸린 값 · 재생 전용.
const BOARD_SKIP := ["puppet", "_rec_hooked", "base_pos", "portrait_top", "portrait_deck",
	"portrait_zoom", "view_zoom", "view_below", "is_paused", "lava_curve_m", "lava_block_rate",
	"seed_value", "_rec_opening", "_aging", "_rec_dying", "bomb_gap_scale", "weapon_hits"]
## 판 규칙 — 판을 열기 전에(main._ready) 따로 넣는다. 판 도중 설정을 바꿔도 이 판은 처음 규칙 그대로.
const RULE_KEYS := ["simple", "turn", "aim", "no_float", "no_fever", "clear_floors", "bombs", "no_spin", "air_moves", "weapons"]
const PLAYER_SKIP := ["skin_override"]


static func path(mode: int) -> String:
	# BM 확인 모드(`?bm=test`, `-- --bm-test`)는 세이브처럼 따로 쓴다
	return ("user://bmtest_suspend_%d.dat" if BmTest.on() else "user://suspend_%d.dat") % mode


static func has(mode: int) -> bool:
	return FileAccess.file_exists(path(mode))


static func discard(mode: int) -> void:
	if has(mode):
		DirAccess.remove_absolute(path(mode))


## 저장을 읽고 곧바로 지운다 (이어하기 = 저장을 쓴다). 못 읽거나 판이 다르면 빈 사전.
static func take(mode: int) -> Dictionary:
	if not has(mode):
		return {}
	var f := FileAccess.open(path(mode), FileAccess.READ)
	var d: Variant = f.get_var() if f != null else null
	if f != null:
		f.close()
	discard(mode)
	if not d is Dictionary:
		return {}
	var data := d as Dictionary
	if int(data.get("v", 0)) != VERSION or int(data.get("mode", -1)) != mode:
		return {}
	return data


static func write(data: Dictionary) -> bool:
	var mode := int(data.get("mode", -1))
	var f := FileAccess.open(path(mode), FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(data)
	f.close()
	return true


## 노드의 스크립트 변수를 사전으로 (노드·함수 참조는 뺀다).
static func _vars_of(o: Object, skip: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in o.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var n := str(p.name)
		if n in skip:
			continue
		var v: Variant = o.get(n)
		match typeof(v):
			TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID:
				continue
			TYPE_ARRAY, TYPE_DICTIONARY:
				v = v.duplicate(true)
		out[n] = v
	return out


## 적어 둔 값을 되돌린다 — 지금 값과 형이 같은 것만 (판이 바뀐 업데이트 뒤에도 깨지지 않게).
static func _put_vars(o: Object, vars: Dictionary) -> void:
	for n: String in vars:
		var cur: Variant = o.get(n)
		var v: Variant = vars[n]
		if cur == null or typeof(cur) != typeof(v):
			continue
		if cur is Array and (cur as Array).is_typed():
			(cur as Array).assign(v)  # 형 있는 배열은 통째로 갈면 형이 풀린다
			continue
		o.set(n, v)


## 지금 판을 사전으로. extra = main.gd 몫(큰 숫자·기록 갱신 등).
static func capture(board: Node, extra: Dictionary) -> Dictionary:
	var player: Node2D = board.get("player")
	var cam: Camera2D = board.get("cam")
	var rules := {}
	for k: String in RULE_KEYS:
		rules[k] = board.get(k)
	return {
		"v": VERSION,
		"mode": int(board.get("mode")),
		"ver": str(ProjectSettings.get_setting("application/config/version", "")),
		"time": Time.get_unix_time_from_system(),
		"cat": GameState.selected_cat,
		"rules": rules,
		"board": _vars_of(board, BOARD_SKIP + RULE_KEYS),
		"player": _vars_of(player, PLAYER_SKIP) if player else {},
		"player_pos": player.position if player else Vector2.ZERO,
		"player_visible": player.visible if player else true,
		"cam_pos": cam.position if cam else Vector2.ZERO,
		"main": extra,
	}


## 판 규칙만 먼저 (main._ready 가 판을 열기 전에).
static func apply_rules(board: Node, data: Dictionary) -> void:
	var rules: Dictionary = data.get("rules", {})
	for k: String in rules:
		if typeof(board.get(k)) == typeof(rules[k]):
			board.set(k, rules[k])


## 막 연 판(board.start_game() 뒤)에 저장한 판을 덮는다. 기록은 다 넣은 뒤에 다시 켠다.
static func apply(board: Node, data: Dictionary) -> void:
	var bv: Dictionary = (data.get("board", {}) as Dictionary).duplicate()
	var rec_on: Variant = bv.get("_rec_on", true)
	bv.erase("_rec_on")
	board.set("_rec_on", false)  # 덮는 동안 연출 값 setter 가 기록에 적지 않게
	_put_vars(board, bv)
	board.set("_rec_on", bool(rec_on))
	board.set("is_paused", false)
	var player: Node2D = board.get("player")
	if player:
		_put_vars(player, data.get("player", {}))
		player.position = data.get("player_pos", player.position)
		player.visible = bool(data.get("player_visible", true))
		player.queue_redraw()
	var cam: Camera2D = board.get("cam")
	if cam and cam.enabled:
		cam.position = data.get("cam_pos", cam.position)
		cam.reset_smoothing()
	GameState.score = int(board.get("run_score"))
	board.queue_redraw()
