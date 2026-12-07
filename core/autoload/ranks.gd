extends Node
## Online leaderboards, one board per mode (endless / classic).
## Entries: {"id": String, "name": String, "v": int, "cat": String}.
##
## 백엔드는 셋 중 하나로 정해진다 (`backend()`):
##   STEAM — 스팀 빌드 + 스팀 클라이언트가 살아 있을 때. Steamworks 리더보드를
##           쓴다. 보드 하나 = 모드 하나(주간은 주마다 새 이름), 제출·조회는
##           `Platform`을 통해 나간다. 서버가 필요 없다.
##   SERVER — 스팀이 아니고 `Cloud`가 설정돼 있을 때 (모바일 서비스 빌드).
##           Supabase 한 테이블이 보드고, 보드 하나 = (모드, 주차) 한 쌍이라
##           주간 롤오버가 없다. **주간 시상은 서버 cron이 정산하고 클라이언트는
##           `Cloud.claim_rewards()`로 받기만 한다** — 순위를 스스로 읽지 않는다.
##   HTTP  — 그 외에 BOARD_URL이 채워져 있을 때. 공유 JSON blob 하나를 통째로
##           읽고 쓰는 프로토타입용 백엔드 (임시 웹 테스트 빌드가 이걸 쓴다).
##   OFFLINE — 셋 다 아닐 때, 또는 BM 확인 모드·tests/ 시험 실행(DevRun). 봇 크루 + 내 로컬 기록만 보여 준다.
## 어느 쪽이든 UI는 `entries()` / `my_rank()`만 보면 된다.

signal board_loaded(ok: bool)
signal weekly_reward(gold: int, cans: int)  # last week's payout landed

enum Backend { OFFLINE, HTTP, STEAM, SERVER }

## The shared board: a jsonblob.com blob (anonymous, CORS-enabled, extended
## on every access). Point this at any GET/PUT JSON endpoint to migrate.
const BmTest := preload("res://platform/bm_test.gd")
const DevRun := preload("res://platform/dev_run.gd")
const BOARD_URL := "https://jsonblob.com/api/jsonBlob/019f9dbf-29d9-7346-bf9d-32c674bfed1c"
const MODES := ["endless", "classic"]
## 지금 실제로 플레이할 수 있는 모드 — 스팀 리더보드는 여기 있는 것만 만든다.
const LIVE_MODES := MODES
const MAX_ENTRIES := 100  # kept per mode, sorted by value desc
## 스팀 보드에서 한 번에 받아 오는 상위 엔트리 수 (UI는 50줄까지 그린다).
const STEAM_FETCH := 50

# Weekly boards live beside the all-time ones under "wk_<mode>" keys, stamped
# with the week id. The first client of a new week rolls them into "lw_<mode>"
# (last week's final standings — kept so winners can claim their prize) and
# starts fresh. Weeks flip Monday 00:00 KST.
const WEEK_ANCHOR := 313200  # unix time of Monday 1970-01-05 00:00 KST
const WEEK_LEN := 604800
const WEEKLY_REWARDS := [500, 300, 200]  # rank 1..3 gold
## 통조림 캔 — 주간 랭킹 **100위까지** 차등 지급한다 (1위 10캔 ~ 100위 1캔).
## 골드와 달리 캔은 이 자리 말고는 들어올 곳이 없다 (유니크 냥이·유니크 파츠 전용).
## 줄 하나 = {그 순위까지, 캔}. weekly_cans()가 위에서부터 훑는다.
const WEEKLY_CANS := [
	{"to": 1, "cans": 10}, {"to": 3, "cans": 8}, {"to": 5, "cans": 7},
	{"to": 10, "cans": 6}, {"to": 20, "cans": 5}, {"to": 30, "cans": 4},
	{"to": 50, "cans": 3}, {"to": 75, "cans": 2}, {"to": 100, "cans": 1},
]
## 캔 시상을 확인하려면 보드 상위 이만큼을 받아 봐야 한다 (= 100위까지).
const CAN_RANKS := 100

## 시즌 랭킹 (2026-12-07, docs/systems/ranking.md 5절) — 모바일(서버·오프라인 백엔드)의
## 예전 "누적 랭킹"이 시즌 랭킹이 됐다. 시즌 기간의 주인은 서버 seasons 표이고
## (`Cloud.fetch_season()`), 아래 값은 서버에 닿기 전·오프라인일 때 같은 규칙으로 계산하는 기본값이다
## (server/supabase/migrations/20261207_season_ranking.sql 의 시즌 1 행과 같아야 한다).
## 시즌 1 = 2026-12-01 00:00 KST 부터 SEASON_MONTHS 개월. 예전 누적 기록이 그대로 시즌 1 기록이다.
const SEASON_ANCHOR := {"year": 2026, "month": 12}  # KST 그 달 1일 00:00
const SEASON_MONTHS := 12
const KST := 9 * 3600

## Offline placeholder crowd: until the backend goes live, boards are filled
## with these bot entries (deterministic per mode) plus the real local record.
const MOCK_NAMES := ["츄르대장", "골골송장인", "캣타워폭격기", "우다다다", "식빵굽는냥",
		"까칠한젤리", "높이높이", "츄르에진심", "안자는고양이", "꾹꾹이달인", "그르렁",
		"수염봉봉", "방울이", "호랑무늬", "낮잠금지", "점프좀치는냥", "테트리스냥",
		"용암싫어", "골드사냥꾼", "계단오르미", "블록부수기", "살금살금", "야옹백작",
		"츄르한입만"]
const MOCK_CATS := ["cream", "black", "cheese", "sleepy", "wizard", "gray"]

var board := {}  # last fetched board: mode key -> Array of entries
## 서버가 알려 준 지금 시즌 {"id", "starts_at", "ends_at"} (unix 초). 비면 로컬 계산.
var season_info := {}
var busy := false
var _submitting := false  # serializes read-modify-write submits


func _ready() -> void:
	# Push any pre-existing local bests once at startup, so records earned
	# before the ranking update (or offline) still make it onto the board.
	submit_all.call_deferred()


## 지금 어느 백엔드로 도는가. 스팀 초기화가 실패하면(스팀 클라이언트가 꺼져
## 있거나 확장이 없거나) 자동으로 HTTP → 오프라인 순으로 내려간다.
func backend() -> int:
	if BmTest.on() or DevRun.offline():
		return Backend.OFFLINE  # 확인 모드·tests/ 시험 실행의 기록은 보드에 올리지 않는다
	if Platform.has_leaderboards():
		return Backend.STEAM
	if Cloud.enabled():
		return Backend.SERVER
	return Backend.HTTP if BOARD_URL != "" else Backend.OFFLINE


func online() -> bool:
	return backend() != Backend.OFFLINE


## 보드에서 나를 가리키는 id. 스팀에서는 SteamID, 서버 백엔드에서는 계정 id라
## 기기를 옮겨도 같은 사람이다 (오프라인/HTTP는 세이브의 player_id).
func my_id() -> String:
	var uid := ""
	match backend():
		Backend.STEAM:
			uid = Platform.user_id()
		Backend.SERVER:
			uid = Cloud.uid
	return uid if uid != "" else GameState.player_id


## 보드 이름. 주간 보드는 주마다 이름이 달라진다 — 스팀에는 자동 리셋이 없어서
## "새 주 = 새 보드"로 처리하고, 지난주 보드는 시상용으로 그대로 남는다.
func board_name(mode_key: String, weekly := false, week := -1) -> String:
	if not weekly:
		return mode_key
	return "%s_w%d" % [mode_key, week if week >= 0 else week_id()]


## 캐릭터 id ↔ 인덱스. 스팀 엔트리는 문자열을 못 실어서(int32 배열뿐)
## CATS 안의 자리 번호로 캐릭터를 실어 보낸다.
func cat_index(cat_id: String) -> int:
	for i in GameState.CATS.size():
		if GameState.CATS[i].id == cat_id:
			return i
	return -1


func cat_from_index(i: int) -> String:
	return str(GameState.CATS[i].id) if i >= 0 and i < GameState.CATS.size() else ""


func week_id() -> int:
	return (int(Time.get_unix_time_from_system()) - WEEK_ANCHOR) / WEEK_LEN


## 이 백엔드의 두 번째 보드가 시즌 보드인가. 모바일 서비스(서버)와 오프라인(봇 목업)은
## 시즌, 스팀(PC)·HTTP 프로토타입 보드는 예전 그대로 누적이다 — PC 는 보류 기간이라 손대지 않는다.
func seasonal() -> bool:
	var b := backend()
	return b == Backend.SERVER or b == Backend.OFFLINE


## 두 번째 탭 이름 번역 키 — 시즌 랭킹 / 누적 랭킹.
func long_key() -> String:
	return "RANK_SEASON" if seasonal() else "RANK_ALLTIME"


## 로컬 계산: 시즌 n(1부터)이 시작하는 unix 시각 (KST 그 달 1일 00:00).
static func season_start_local(n: int) -> int:
	var m0: int = int(SEASON_ANCHOR.month) - 1 + (n - 1) * SEASON_MONTHS
	var y: int = int(SEASON_ANCHOR.year) + floori(m0 / 12.0)
	var mo: int = posmod(m0, 12) + 1
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": mo, "day": 1,
			"hour": 0, "minute": 0, "second": 0})) - KST


## 로컬 계산: 이 시각의 시즌 번호 (시즌 1 이전은 1).
static func season_at(unix: int) -> int:
	var n := 1
	while season_start_local(n + 1) <= unix:
		n += 1
	return n


func _now() -> int:
	return int(Time.get_unix_time_from_system())


## 지금 시즌 번호 (1부터). 서버가 알려 준 값이 있으면 그 기간 안에서는 그것을 쓴다.
func season_id() -> int:
	var now := _now()
	if not season_info.is_empty() and now < int(season_info.get("ends_at", 0)):
		return int(season_info.get("id", 1))
	return maxi(season_at(now), int(season_info.get("id", 0)) + (1 if not season_info.is_empty() else 0))


## 지금 시즌이 끝나는 unix 시각.
func season_end() -> int:
	var now := _now()
	if not season_info.is_empty() and now < int(season_info.get("ends_at", 0)):
		return int(season_info.get("ends_at"))
	return season_start_local(season_at(now) + 1)


## 시즌 보드의 서버 week_id 표식 = -(시즌 번호). 시즌 1 = -1 = 예전 누적 보드.
func season_board() -> int:
	return -season_id()


## 서버에서 지금 시즌 기간을 받아 둔다 (랭킹을 받을 때 함께). 실패하면 로컬 계산 그대로.
func _sync_season() -> void:
	var info: Dictionary = await Cloud.fetch_season()
	if int(info.get("id", 0)) >= 1 and int(info.get("ends_at", 0)) > 0:
		season_info = info


## "3일 4시간" until the weekly boards reset (Monday 00:00 KST).
func week_remaining_text() -> String:
	var rem := WEEK_LEN - ((int(Time.get_unix_time_from_system()) - WEEK_ANCHOR) % WEEK_LEN)
	return duration_text(rem)


## 시즌 끝까지 남은 시간 ("358일 4시간").
func season_remaining_text() -> String:
	return duration_text(maxi(season_end() - _now(), 0))


func duration_text(rem: int) -> String:
	var d := rem / 86400
	var h := (rem % 86400) / 3600
	var m := (rem % 3600) / 60
	if d > 0:
		return tr("RANK_DUR_DH").format({"d": d, "h": h})
	if h > 0:
		return tr("RANK_DUR_HM").format({"h": h, "m": m})
	return tr("RANK_DUR_M").format({"m": m})


## My current local best for a mode key.
func local_value(mode_key: String) -> int:
	match mode_key:
		"endless":
			return GameState.best_height
		"classic":
			return GameState.classic_best
	return 0


## 그 보드에 걸린 내 기록 — 주간 / 시즌(모바일) / 누적(PC).
func board_value(mode_key: String, weekly := false) -> int:
	if weekly:
		return GameState.weekly_value(mode_key)
	return GameState.season_value(mode_key) if seasonal() else local_value(mode_key)


func value_text(mode_key: String, v: int) -> String:
	match mode_key:
		"endless":
			return tr("HUD_FLOOR").format({"n": v})
	return tr("HUD_POINTS").format({"n": v})


func submit_all() -> void:
	for m: String in MODES:
		if local_value(m) > 0:
			submit(m, local_value(m))


## Fire-and-forget: 내 최고 기록(전체 + 이번 주)을 보드에 올린다.
## 백엔드에 따라 갈라진다 — 스팀은 보드별 업로드, HTTP는 blob 전체 RMW.
func submit(mode_key: String, value: int) -> void:
	if not online() or value <= 0:
		return
	if backend() == Backend.STEAM:
		await _submit_steam(mode_key, value)
		return
	if backend() == Backend.SERVER:
		await _submit_server(mode_key, value)
		return
	while _submitting:
		await get_tree().process_frame
	_submitting = true
	var data: Variant = await _http(HTTPClient.METHOD_GET)
	if data is not Dictionary:
		_submitting = false
		return
	_rollover(data)
	_merge_mine(data, mode_key, maxi(value, local_value(mode_key)), true)
	var wv: int = GameState.weekly_value(mode_key)
	if wv > 0:
		_merge_mine(data, "wk_" + mode_key, wv, false)
	board = data
	await _http(HTTPClient.METHOD_PUT, JSON.stringify(data))
	_submitting = false
	_claim_rewards()


## 스팀 제출: 전체 보드 + 이번 주 보드에 각각 올린다. 리플레이는 전체 보드
## 엔트리에만 UGC로 붙인다(주간 보드는 매주 버려지므로 붙일 이유가 없다).
## keep_best라 이전 기록보다 낮으면 스팀이 알아서 무시한다.
func _submit_steam(mode_key: String, value: int) -> void:
	if not LIVE_MODES.has(mode_key):
		return  # 내려둔 모드까지 스팀에 보드를 만들지 않는다
	var details := PackedInt32Array([cat_index(GameState.selected_cat)])
	await Platform.submit_score(board_name(mode_key), maxi(value, local_value(mode_key)),
			details, Replays.pack(mode_key))
	var wv: int = GameState.weekly_value(mode_key)
	if wv > 0:
		await Platform.submit_score(board_name(mode_key, true), wv, details)


## 서버 제출: 시즌 보드(week_id = -(시즌 번호)) + 이번 주 보드에 각각 upsert 한다.
## 시즌 보드에는 이번 시즌 최고 기록(`GameState.season_value`)을 올린다 — 새 시즌이면 0부터.
## 리플레이는 시즌 보드 행에만 붙인다 (주간 행은 매주 늘어나므로 무겁게 두지 않는다).
## 낮은 기록으로 덮어쓰는 일은 서버 트리거가 막는다.
func _submit_server(mode_key: String, _value: int) -> void:
	if not LIVE_MODES.has(mode_key):
		return
	var sv: int = GameState.season_value(mode_key)
	if sv > 0:
		await Cloud.submit_score(mode_key, season_board(), sv, true)
	var wv: int = GameState.weekly_value(mode_key)
	if wv > 0:
		await Cloud.submit_score(mode_key, week_id(), wv)


## Removes every entry of mine (all modes: all-time / weekly / last-week)
## from the shared board. Used by 설정 > 게임 초기화.
## 스팀 리더보드는 클라이언트가 자기 엔트리를 지울 수 없어서 그냥 넘어간다 —
## 로컬 기록만 지워지고 보드의 기록은 다음 플레이 때 덮어써진다.
func wipe_mine() -> void:
	if backend() == Backend.SERVER:
		await Cloud.wipe_scores()
		board = {}
		return
	if not online() or backend() == Backend.STEAM:
		return
	while _submitting:
		await get_tree().process_frame
	_submitting = true
	var data: Variant = await _http(HTTPClient.METHOD_GET)
	if data is Dictionary:
		for m: String in MODES:
			for key in [m, "wk_" + m, "lw_" + m]:
				if data.has(key) and data[key] is Array:
					data[key] = (data[key] as Array).filter(func(e: Variant) -> bool:
						return e is Dictionary and str(e.get("id")) != GameState.player_id)
		board = data
		await _http(HTTPClient.METHOD_PUT, JSON.stringify(data))
	_submitting = false


## Replaces my entry in one board list; replays ride only on the all-time
## boards (top 10 keep theirs — they are heavy).
func _merge_mine(data: Dictionary, key: String, value: int, with_replay: bool) -> void:
	var entries: Array = data.get(key, [])
	entries = entries.filter(func(e: Variant) -> bool:
		return e is Dictionary and str(e.get("id")) != GameState.player_id)
	var mine := {"id": GameState.player_id, "name": GameState.display_name(),
			"v": value, "cat": GameState.selected_cat}
	if with_replay:
		var rep := Replays.encode(Replays.load_replay(key))
		if rep != "":
			mine["replay"] = rep
	entries.append(mine)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("v", 0)) > int(b.get("v", 0)))
	entries = entries.slice(0, MAX_ENTRIES)
	for i in range(10, entries.size()):
		(entries[i] as Dictionary).erase("replay")
	data[key] = entries


## New week: current weekly boards become last week's final standings (kept
## for prize claims), fresh weekly boards start empty.
func _rollover(data: Dictionary) -> void:
	var wk := week_id()
	var stored := int(data.get("week", wk))
	if stored < wk:
		data["lw_week"] = stored
		for m: String in MODES:
			data["lw_" + m] = data.get("wk_" + m, [])
			data["wk_" + m] = []
	data["week"] = wk


## 이 순위(1-based)의 주간 캔 보상. 100위 밖이면 0.
static func weekly_cans(rank: int) -> int:
	for row: Dictionary in WEEKLY_CANS:
		if rank <= int(row.to):
			return int(row.cans)
	return 0


## 이 순위의 주간 골드 보상 (상위 3위까지). 밖이면 0.
static func weekly_gold(rank: int) -> int:
	return WEEKLY_REWARDS[rank - 1] if rank >= 1 and rank <= WEEKLY_REWARDS.size() else 0


## 지갑에 넣고 알린다 — 세 백엔드가 모두 이 한 곳으로 모인다.
func _pay(gold: int, cans: int) -> void:
	if gold <= 0 and cans <= 0:
		return
	if gold > 0:
		GameState.add_currency(gold)
	if cans > 0:
		GameState.add_cans(cans)
	weekly_reward.emit(gold, cans)


## Pays out last week's prizes for every mode I placed in (골드는 3위까지,
## 캔은 100위까지). Runs after any fetch; each finished week is checked
## exactly once per save.
func _claim_rewards() -> void:
	var lw := int(board.get("lw_week", -1))
	if lw < 0 or lw <= GameState.weekly_claimed:
		return
	var gold := 0
	var cans := 0
	for m: String in MODES:
		var list: Array = board.get("lw_" + m, [])
		list = list.filter(func(e: Variant) -> bool: return e is Dictionary)
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("v", 0)) > int(b.get("v", 0)))
		for i in mini(CAN_RANKS, list.size()):
			if str(list[i].get("id")) == GameState.player_id:
				gold += weekly_gold(i + 1)
				cans += weekly_cans(i + 1)
	GameState.weekly_claimed = lw
	GameState.save_game()
	_pay(gold, cans)


## 랭킹 화면이 지금 보고 있는 보드 하나를 불러온다. HTTP 백엔드는 blob이 통째로
## 오므로 그냥 refresh()와 같고, 스팀은 보드마다 따로 받아야 해서 탭을 옮길 때마다
## 이게 불린다. 끝나면 board_loaded(ok).
func view(mode_key: String, weekly := false) -> void:
	if backend() == Backend.SERVER:
		await _view_server(mode_key, weekly)
		return
	if backend() != Backend.STEAM:
		await refresh()
		return
	if busy:
		return
	busy = true
	var key := ("wk_" if weekly else "") + mode_key
	if LIVE_MODES.has(mode_key):
		board[key] = await Platform.fetch_board(board_name(mode_key, weekly), STEAM_FETCH)
	else:
		board[key] = []  # 내려둔 모드는 스팀 보드가 없다
	busy = false
	board_loaded.emit(true)
	await _claim_rewards_steam()


## 서버 보드는 (모드, 주차) 한 쌍이 보드 하나라 탭을 옮길 때마다 그 하나만 받는다.
func _view_server(mode_key: String, weekly: bool) -> void:
	if busy:
		return
	busy = true
	var key := ("wk_" if weekly else "") + mode_key
	if LIVE_MODES.has(mode_key):
		if not weekly:
			await _sync_season()
		board[key] = await Cloud.fetch_board(mode_key,
				week_id() if weekly else season_board(), STEAM_FETCH)
	else:
		board[key] = []
	busy = false
	board_loaded.emit(true)
	await _claim_rewards_server()


## 서버 백엔드의 전체 새로고침 — 살아 있는 모드의 누적·주간 보드를 모두 받는다.
func _refresh_server() -> void:
	if busy:
		board_loaded.emit(not board.is_empty())
		return
	busy = true
	await _sync_season()
	for m: String in LIVE_MODES:
		board[m] = await Cloud.fetch_board(m, season_board(), STEAM_FETCH)
		board["wk_" + m] = await Cloud.fetch_board(m, week_id(), STEAM_FETCH)
	busy = false
	board_loaded.emit(true)
	await _claim_rewards_server()


## 서버 주간 시상: 정산(지난 주 상위 3 뽑기)은 서버 cron이 이미 끝냈고, 여기서는
## 미청구 상금을 받아 지갑에 넣기만 한다 — 클라이언트가 순위를 읽지 않으므로
## 주차를 넘기거나 순위를 지어내서 상금을 타낼 자리가 없다.
func _claim_rewards_server() -> void:
	var due := await Cloud.claim_rewards()
	_pay(int(due.get("gold", 0)), int(due.get("cans", 0)))


## 스팀 주간 시상: 지난주 보드에서 내 순위를 찾아 골드(3위까지)와
## 캔(100위까지)을 준다. 한 주에 한 번, 랭킹 화면을 열었을 때만 확인한다.
func _claim_rewards_steam() -> void:
	var lw := week_id() - 1
	if lw <= GameState.weekly_claimed:
		return
	var gold := 0
	var cans := 0
	var mine := my_id()
	for m: String in LIVE_MODES:
		var list: Array = await Platform.fetch_board(board_name(m, true, lw),
				CAN_RANKS)
		for i in mini(CAN_RANKS, list.size()):
			if str(list[i].get("id")) == mine:
				gold += weekly_gold(i + 1)
				cans += weekly_cans(i + 1)
	GameState.weekly_claimed = lw
	GameState.save_game()
	_pay(gold, cans)


## Refreshes the whole board; listeners get board_loaded(ok). Viewing also
## performs the weekly rollover (so boards reset even if nobody submits) and
## collects any pending last-week prize. HTTP 백엔드 전용.
func refresh() -> void:
	if backend() == Backend.SERVER:
		await _refresh_server()
		return
	if not online() or busy or backend() == Backend.STEAM:
		board_loaded.emit(online() and not board.is_empty())
		return
	busy = true
	var data: Variant = await _http(HTTPClient.METHOD_GET)
	if data is Dictionary:
		var stored := int(data.get("week", -1))
		_rollover(data)
		board = data
		if stored != -1 and stored != int(data.get("week")) and not _submitting:
			_submitting = true
			await _http(HTTPClient.METHOD_PUT, JSON.stringify(data))
			_submitting = false
		_claim_rewards()
	busy = false
	board_loaded.emit(data is Dictionary)


## Sorted entries for a board — the fetched data online, or the mock crowd
## merged with my real local record while the backend isn't wired up.
func entries(mode_key: String, weekly := false) -> Array:
	var list: Array
	var my_v := board_value(mode_key, weekly)
	if online():
		list = board.get(("wk_" if weekly else "") + mode_key, [])
		list = list.filter(func(e: Variant) -> bool: return e is Dictionary)
	else:
		list = _mock_entries(mode_key, weekly)
		if my_v > 0:
			list.append({"id": GameState.player_id, "name": GameState.display_name(),
					"v": my_v, "cat": GameState.selected_cat})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("v", 0)) > int(b.get("v", 0)))
	return list


## Deterministic bot board per mode: same names, same scores, every visit —
## so climbing past "골골송장인" actually feels earned. Weekly mocks reshuffle
## each week with smaller scores.
func _mock_entries(mode_key: String, weekly := false) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cattris-" + mode_key + ("-w%d" % week_id() if weekly else ""))
	var out: Array = []
	var s := 0.5 if weekly else 1.0  # a week's grind runs lower than a lifetime's
	for i in MOCK_NAMES.size():
		var v := 0
		match mode_key:
			"endless":
				v = maxi(int(130.0 * s * pow(0.83, i)) + rng.randi_range(0, 4), 2)
			"classic":
				v = maxi(int(240000.0 * s * pow(0.72, i)) + rng.randi_range(0, 900), 400)
		out.append({"id": "bot-%d" % i, "name": MOCK_NAMES[i], "v": v,
				"cat": MOCK_CATS[rng.randi_range(0, MOCK_CATS.size() - 1)]})
	return out


## Replay for a board entry: my own comes from disk (always freshest),
## other players' ride inside their entry (HTTP) 또는 스팀 UGC로 내려받는다.
## {} when there is none. 스팀 경로는 네트워크를 타므로 await 할 것.
func replay_for(mode_key: String, e: Dictionary) -> Dictionary:
	if str(e.get("id")) == my_id():
		return Replays.load_replay(mode_key)
	if backend() == Backend.STEAM:
		return Replays.unpack(await Platform.fetch_replay(e))
	return Replays.decode(str(e.get("replay", "")))


func has_replay_for(mode_key: String, e: Dictionary) -> bool:
	if str(e.get("id")) == my_id():
		return Replays.has_replay(mode_key)
	if backend() == Backend.STEAM:
		return int(e.get("ugc", 0)) > 0
	return str(e.get("replay", "")) != ""


## My 1-based rank on a board (0 = not on it yet).
func my_rank(mode_key: String, weekly := false) -> int:
	var list := entries(mode_key, weekly)
	var mine := my_id()
	for i in list.size():
		if str(list[i].get("id")) == mine:
			return i + 1
	return 0


## Renaming updates every board entry I own (fire-and-forget).
## 스팀은 이름을 페르소나에서 가져오므로 다시 올릴 게 없다.
func rename_and_resubmit() -> void:
	if backend() == Backend.STEAM:
		return
	for m: String in MODES:
		if local_value(m) > 0:
			submit(m, local_value(m))


func _http(method: HTTPClient.Method, body := "") -> Variant:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	var headers := PackedStringArray(["Content-Type: application/json",
			"Accept: application/json"])
	var err := req.request(BOARD_URL, headers, method, body)
	if err != OK:
		req.queue_free()
		return null
	var result: Array = await req.request_completed
	req.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS or int(result[1]) >= 400:
		return null
	if method == HTTPClient.METHOD_PUT:
		return {}
	return JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
