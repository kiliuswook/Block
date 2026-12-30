extends Node
## Supabase 백엔드 클라이언트 (모바일 서비스용) — 익명 로그인 · 클라우드 세이브 ·
## 리더보드 제출/조회 · 주간 시상 청구를 맡는다. 스팀 빌드는 Steamworks가 이 일을
## 대신하므로 여기서는 통째로 꺼진다(`enabled()`).
##
## **신뢰 모델(A안: 지갑은 클라이언트가 주인)** — 서버가 맡는 것은 셋뿐이다:
##   ① 랭킹 보드 (내 행만 쓸 수 있게 RLS로 막는다)
##   ② 주간 정산 (서버 cron이 지난 주 상위 3을 뽑아 rewards 행을 만든다 —
##      클라이언트는 `claim_rewards()`로 받기만 하고 순위를 스스로 읽지 않는다)
##   ③ 세이브 백업 (기기 이전·재설치 복구용. 값을 검증하지는 않는다)
## 골드·키캡·레벨은 계속 로컬 save.json이 주인이다. 결제를 붙일 때 B안(서버가
## 지갑의 주인)으로 올리려면 여기가 아니라 서버 함수부터 늘어난다.
##
## 설정은 `project.godot`의 `cattris/cloud/url`·`cattris/cloud/anon_key`.
## 비어 있으면 아무 요청도 나가지 않고 `Ranks`가 예전 백엔드로 떨어진다.
## 서버 스키마는 `server/supabase/schema.sql`, 대시보드 절차는 `docs/cloud_setup.md`.

signal auth_changed(ok: bool)
signal save_pulled  ## 서버 세이브가 더 최신이라 로컬을 갈아 끼웠다
signal account_changed  ## 로그인 계정(구글·애플)이 붙거나 떨어지거나 바뀌었다
signal mail_arrived  ## 서버가 이 계정에 우편을 새로 보냈다(쿠폰 등) — 로비가 우편함을 다시 받는다

const BmTest := preload("res://platform/bm_test.gd")
const DevRun := preload("res://platform/dev_run.gd")
const URL_SETTING := "cattris/cloud/url"
const KEY_SETTING := "cattris/cloud/anon_key"
## 로그인 토큰은 세이브와 따로 둔다 — 게임 초기화가 계정까지 날리면 안 된다.
const TOKEN_PATH := "user://cloud.json"
const TIMEOUT := 8.0
## 세이브 푸시 디바운스: save_game()이 자주 불리므로 마지막 호출 뒤 이만큼 기다린다.
const PUSH_DELAY := 5.0
## 보드 엔트리에 실어 보낼 base64 리플레이 상한 (누적 보드 상위권만 붙는다).
const REPLAY_MAX := 60000
## scores.week_id 의 누적 보드 표식 — 모바일 화면에서는 "시즌 랭킹"(docs/systems/ranking.md 5절).
## 주간 보드는 Ranks.week_id().
const ALL_TIME := -1
## 설정 화면에서 연결할 수 있는 로그인 수단. 어느 것을 보일지는 Platform.sign_in_providers().
const PROVIDERS: Array[String] = ["google", "apple"]
## 웹: OAuth 리디렉트로 페이지를 떠나기 전에 "무엇을 하러 갔나"를 적어 두는 localStorage 키.
const OAUTH_MARK := "cattris_oauth"

var uid := ""  ## 서버가 준 내 계정 id (auth.users.id) — 보드 엔트리의 "id"

var _url := ""
var _key := ""
var _token := ""
var _refresh := ""
var _expires := 0  # access token 만료 unix time
var _authing := false
var _pushing := false
var _dirty := false
var _push_at := 0.0
var _suppress := false  # 우리가 부른 save_game()이 다시 푸시를 예약하지 않게
var _events: Array = []  # 서버로 보낼 플레이·광고 기록 (운영툴 지표) — docs/systems/admin_tool.md 6절
var _log_at := 0.0  # 0보다 크면 이만큼 뒤에 보낸다
var _logging := false

## 계정 연결 상태 — docs/systems/account.md
var provider := ""  ## 연결된 로그인 수단 ("google"/"apple", "" = 게스트(익명 계정))
var email := ""  ## 연결된 계정의 메일 (애플 "메일 가리기"면 릴레이 주소)
## 고른 계정에 이미 다른 기록이 묶여 있다 — 그 기록으로 바꿀지 묻는 중인 수단.
## confirm_switch() / cancel_switch() 로 끝낸다.
var pending_conflict := ""
## 계정 일로 타이틀을 새로 열었다(웹 OAuth 리디렉트에서 돌아옴 · 다른 계정 기록으로 전환)
## — 타이틀이 설정 화면을 다시 열고 결과(notice)를 알린다.
var web_returned := false
## 설정 화면이 한 번 띄우고 지우는 결과 ("linked"/"switched"/"error"/...).
var notice := ""
var _pending_cred := {}  # 네이티브: 전환을 확정하면 다시 쓸 id_token 묶음
## 서버 시계 - 기기 시계(초). 서버 응답의 Date 머리글로 잰다 — 하루 플레이 횟수가
## 기기 시계를 앞당겨 되살아나지 않게 Bm.play_today()가 쓴다 (docs/systems/play_limit.md).
var server_offset := 0
var server_known := false


func _ready() -> void:
	set_process(false)
	_url = str(ProjectSettings.get_setting(URL_SETTING, "")).strip_edges()
	while _url.ends_with("/"):
		_url = _url.substr(0, _url.length() - 1)
	_key = str(ProjectSettings.get_setting(KEY_SETTING, "")).strip_edges()
	if not enabled():
		return
	_load_tokens()
	set_process(true)
	sync.call_deferred()


## 이 빌드가 서버 백엔드를 쓰는가. 스팀 빌드는 Steamworks가 랭킹·클라우드를
## 맡으므로 설정이 있어도 끈다. BM 확인 모드와 tests/ 시험·캡처 실행(DevRun)도 끈다 —
## 시험이 만든 가짜 기록이 운영 랭킹에 올라가면 안 된다.
func enabled() -> bool:
	return configured() and not BmTest.on() and not DevRun.offline()


## 서버 설정이 들어 있는 빌드인가 (시험 실행으로 꺼졌는지와 상관없이).
func configured() -> bool:
	return _url != "" and _key != "" and not OS.has_feature("steam")


func authed() -> bool:
	return uid != "" and _token != ""


func _process(delta: float) -> void:
	if _log_at > 0.0:
		_log_at -= delta
		if _log_at <= 0.0:
			_log_at = 0.0
			_flush_events()
	if not _dirty or _pushing:
		return
	_push_at -= delta
	if _push_at <= 0.0:
		_dirty = false
		push_save()


## 세이브가 바뀌었다는 표시 — GameState.save_game()이 부른다. 실제 업로드는
## PUSH_DELAY 뒤에 한 번만 나간다.
func mark_dirty() -> void:
	if not enabled() or _suppress:
		return
	_dirty = true
	_push_at = PUSH_DELAY


# --- 플레이·광고 기록 (운영툴 유저별 지표) --------------------------------------
# 판이 끝날 때·보상형 광고를 볼 때 한 줄씩 모아 몇 초 뒤 log_events 로 한꺼번에 보낸다.
# 못 보내면 기기에 들고 있다가 30초 뒤 다시 (앱을 끄면 남은 줄은 버린다 — 지표용이라 괜찮다).
const LOG_MAX := 60
const LOG_SEND := 30


## 판 하나가 끝났다. mode = "single"/"multi", sec = 판 길이(초), place = 멀티 등수(싱글 0),
## humans = 판에 있던 사람 수(나 포함), cat = 고른 냥이 id, gear = "장비id:레벨"("" = 맨손).
func log_play(mode: String, sec: int, floors: int, place: int, humans: int,
		cat: String, gear: String) -> void:
	_log({"t": "play", "mode": mode, "sec": sec, "floors": floors, "place": place,
			"humans": humans, "cat": cat, "gear": gear,
			"ver": str(ProjectSettings.get_setting("application/config/version", ""))})


## 보상형 광고 하나. result = "watched"(끝까지 봄) / "failed"(못 봄) / "vip"(VIP라 광고 없이 받음).
func log_ad(placement: String, result: String) -> void:
	_log({"t": "ad", "placement": placement, "result": result})


func _log(e: Dictionary) -> void:
	if not enabled():
		return
	e["_t"] = int(Time.get_unix_time_from_system())
	_events.append(e)
	while _events.size() > LOG_MAX:
		_events.pop_front()
	if _log_at <= 0.0 and not _logging:
		_log_at = 3.0


func _flush_events() -> void:
	if _logging or _events.is_empty():
		return
	_logging = true
	if not await ensure_auth():
		_logging = false
		_log_at = 30.0
		return
	var now := int(Time.get_unix_time_from_system())
	var batch: Array = []
	for e: Dictionary in _events.slice(0, LOG_SEND):
		var row := e.duplicate()
		row["ago"] = maxi(0, now - int(row.get("_t", now)))
		row.erase("_t")
		batch.append(row)
	var sent := batch.size()
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/log_events",
			JSON.stringify({"p_events": batch}))
	_logging = false
	if int(res.get("code", 0)) == 200:
		_events = _events.slice(sent)
		if not _events.is_empty():
			_log_at = 1.0
	else:
		_log_at = 30.0


## 부팅 동기화: 로그인 → 서버 세이브가 더 최신이면 받아서 갈아 끼운다.
func sync() -> void:
	if not enabled():
		return
	await CrazyGames.wait_hydrated()  # CrazyGames 판: Data Module 의 계정·세이브를 먼저 받는다 (그 밖엔 바로 지나간다)
	if await _take_web_return():
		return
	await pull_save()


# --- 인증 ----------------------------------------------------------------------
# 처음에는 익명 로그인이라 가입 절차가 없다. 토큰은 user://cloud.json 에 남고, 앱을
# 지우면 게스트 계정도 사라진다 — 그래서 설정 > 계정에서 구글·애플 계정을 **이 익명
# 계정에 연결**(link identity)한다. uid가 그대로라 보드·세이브가 그대로 따라온다.
# 아래 "계정 연결" 절과 docs/systems/account.md 참고.


## create = 계정이 없으면 지금 만들어도 되나(멀티 매칭·계정 연결·쿠폰처럼 유저가 직접 하는 일).
## 그 밖(부팅 동기화·세이브 올리기·우편·순위 읽기)은 웹판에서 첫 판 전이면 계정을 만들지 않는다 — may_create().
func ensure_auth(create := false) -> bool:
	if not enabled():
		return false
	while _authing:
		await get_tree().process_frame
	if authed() and Time.get_unix_time_from_system() < _expires - 60:
		return true
	_authing = true
	var ok := false
	if _refresh != "":
		ok = await _refresh_session()
	# 새 익명 계정은 로그인 토큰이 아예 없거나 서버가 토큰을 거절했을 때만 만든다.
	# 네트워크가 잠깐 끊겨 갱신이 실패했는데 새 계정을 만들면, 기기의 최고 기록이
	# 새 이름으로 랭킹에 한 줄 더 올라간다(같은 사람이 여러 줄, 2026-12-06).
	if not ok and _refresh == "" and (create or may_create(OS.has_feature("web"), GameState.games_played)):
		ok = await _sign_in_anon()
	_authing = false
	auth_changed.emit(ok)
	return ok


## 새 익명 계정을 만들어도 되나. 2026-12-21 원더 "웹판은 첫 판을 시작할 때 계정을 만들도록":
## 웹(m/·CrazyGames)은 페이지를 열기만 해도 계정이 생겨, 자동 확인 접속·구경만 한 방문이 운영툴
## "생성된 계정"에 하루 수십 개씩 잡혔다. 웹은 판을 하나라도 시작한 뒤(games_played > 0)에만 만든다.
## 앱은 예전처럼 처음 열 때 만든다.
static func may_create(web: bool, games_played: int) -> bool:
	return not web or games_played > 0


func _sign_in_anon() -> bool:
	var res := await _api(HTTPClient.METHOD_POST, "/auth/v1/signup", "{}")
	return _adopt_session(res.get("data"))


func _refresh_session() -> bool:
	var body := JSON.stringify({"refresh_token": _refresh})
	var res := await _api(HTTPClient.METHOD_POST,
			"/auth/v1/token?grant_type=refresh_token", body)
	if _adopt_session(res.get("data")):
		return true
	if refresh_rejected(int(res.get("code", 0))):
		_refresh = ""  # 서버가 거절한 refresh 토큰만 버린다 — 그때 새 익명 계정으로 간다
	return false


## refresh 응답 코드가 "이 토큰은 끝났다"인가. 4xx 만 그렇다 — 0(연결 실패·시간 초과)과
## 5xx(서버 문제)는 잠깐의 실패라 토큰을 지키고 다음에 다시 갱신한다.
static func refresh_rejected(code: int) -> bool:
	return code >= 400 and code < 500


func _adopt_session(data: Variant) -> bool:
	if data is not Dictionary:
		return false
	var d: Dictionary = data
	var tok := str(d.get("access_token", ""))
	if tok == "":
		return false
	_token = tok
	_refresh = str(d.get("refresh_token", _refresh))
	_expires = int(Time.get_unix_time_from_system()) + int(d.get("expires_in", 3600))
	var user: Variant = d.get("user")
	if user is Dictionary:
		var acc := account_of(user)
		uid = str(acc.uid) if str(acc.uid) != "" else uid
		provider = str(acc.provider)
		email = str(acc.email)
	_store_tokens()
	return uid != ""


func _load_tokens() -> void:
	if not FileAccess.file_exists(TOKEN_PATH):
		return
	var f := FileAccess.open(TOKEN_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is not Dictionary:
		return
	var d: Dictionary = data
	uid = str(d.get("uid", ""))
	_token = str(d.get("token", ""))
	_refresh = str(d.get("refresh", ""))
	_expires = int(d.get("expires", 0))
	provider = str(d.get("provider", ""))
	email = str(d.get("email", ""))


func _store_tokens() -> void:
	var text := JSON.stringify({"uid": uid, "token": _token,
			"refresh": _refresh, "expires": _expires,
			"provider": provider, "email": email})
	var f := FileAccess.open(TOKEN_PATH, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()
	CrazyGames.push_item(CrazyGames.DM_CLOUD, text)  # CrazyGames 판: 같은 익명 계정을 기기끼리 잇는다(crazygames.md 13절)


## CrazyGames 판이 Data Module 의 토큰을 파일에 쓴 뒤 다시 읽는다 (platform/crazy_games.gd `_hydrate`).
func reload_tokens() -> void:
	_load_tokens()


# --- 클라우드 세이브 -------------------------------------------------------------
# save.json 통째로 한 행. 충돌은 rev(단조 증가) 하나로 정리한다 — 서버 rev가 더
# 크면 서버가 이긴다(다른 기기에서 더 논 것). 같거나 작으면 내 것을 올린다.


## 서버 rev가 로컬보다 앞서 있는가 = 서버 세이브를 받아야 하는가.
func should_adopt(local_rev: int, remote_rev: int) -> bool:
	return remote_rev > local_rev


## force: rev와 상관없이 서버 세이브로 갈아 끼운다 — 이미 기록이 있는 계정으로
## 바꿔 들어왔을 때 쓴다(그 계정의 기록을 이어 하는 것이 사용자가 고른 일이다).
func pull_save(force := false) -> bool:
	if not await ensure_auth():
		return false
	var res := await _api(HTTPClient.METHOD_GET, "/rest/v1/saves?select=data,rev&limit=1")
	var rows: Variant = res.get("data")
	if rows is not Array:
		return false
	if (rows as Array).is_empty():
		push_save()  # 서버에 아직 아무것도 없다 — 지금 세이브를 올려 둔다
		return false
	var row: Variant = (rows as Array)[0]
	if row is not Dictionary:
		return false
	var rev := int((row as Dictionary).get("rev", 0))
	var data: Variant = (row as Dictionary).get("data")
	if data is not Dictionary or not (force or should_adopt(GameState.cloud_rev, rev)):
		return false
	_adopt_save(data, rev)
	return true


## 받은 세이브로 로컬 save.json을 갈아 끼우고 다시 읽는다 — 마이그레이션 코드를
## 한 벌만 두려고 파일을 거쳐 간다(GameState.load_game()이 구버전 필드를 처리한다).
func _adopt_save(data: Dictionary, rev: int) -> void:
	if not GameState.save_enabled:
		return
	data["cloud_rev"] = rev
	if not GameState.write_save_text(GameState.SAVE_PATH, JSON.stringify(data)):
		return
	_suppress = true
	GameState.load_game()
	_suppress = false
	save_pulled.emit()


func push_save() -> void:
	if _pushing:
		return
	if not await ensure_auth():
		return
	_pushing = true
	var rev := GameState.cloud_rev + 1
	var body := JSON.stringify([{"user_id": uid, "data": GameState.save_dict(), "rev": rev}])
	# 올린 뒤 서버에 남은 행을 돌려받는다 (2026-12-17 코드리뷰): 서버 트리거(saves_guard)는 rev 가 서버 것보다
	# 크지 않으면 조용히 옛 행을 지키고 2xx 를 준다 — 예전 앱은 이것을 성공으로 보고 cloud_rev 를 올려, 다음
	# 올리기가 다른 기기의 더 새 세이브를 덮었다(기기 두 대에서 진행 손실).
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/saves", body,
			PackedStringArray(["Prefer: resolution=merge-duplicates,return=representation"]))
	var code := int(res.get("code", 0))
	if code >= 200 and code < 300:
		var kept := saved_rev(res.get("data"))
		if kept < 0 or kept == rev:
			GameState.cloud_rev = rev
			_suppress = true
			GameState.save_game()
			_suppress = false
		else:
			await _take_newer_save()  # 서버가 내 세이브를 받지 않았다 — 다른 기기에서 더 놀았다
	_pushing = false
	await push_profile()


## 올리기 응답(return=representation)의 rev — 행이 없으면 -1 (예전 서버·빈 응답이면 예전처럼 성공으로 본다).
static func saved_rev(data: Variant) -> int:
	if data is Array and not (data as Array).is_empty() and (data as Array)[0] is Dictionary:
		return int(((data as Array)[0] as Dictionary).get("rev", -1))
	return -1


## 서버에 더 새 세이브(다른 기기)가 있어 내 세이브가 거절됐다 — 서버 세이브로 갈아 끼우고(덮어쓰지 않는다),
## 이 기기에서만 산 결제의 캔·골드는 다시 넣는다(Bm.regrant_orders). VIP 기간·패키지 카드·첫 구매 표시 같은
## 결제 기록은 GameState.load_game() 이 큰 값으로 합친다. 이 기기에서 그 사이 번 골드·카드 등 다른 진행은 서버 쪽을 따른다.
func _take_newer_save() -> void:
	var local_orders: Array = (GameState.iap_orders as Array).duplicate(true)
	var res := await _api(HTTPClient.METHOD_GET, "/rest/v1/saves?select=data,rev&limit=1")
	var rows: Variant = res.get("data")
	if rows is not Array or (rows as Array).is_empty() or (rows as Array)[0] is not Dictionary:
		return
	var row: Dictionary = (rows as Array)[0]
	var data: Variant = row.get("data")
	if data is not Dictionary:
		return
	var srv: Dictionary = data
	var lost := lost_orders(local_orders, srv.get("iap_orders", []))
	var firsts: Array = (srv.get("iap_first", []) as Array).duplicate() if srv.get("iap_first") is Array else []
	_adopt_save(srv, int(row.get("rev", 0)))
	if not lost.is_empty():
		Bm.regrant_orders(lost, firsts)
		GameState.save_game()  # 다시 넣은 재화와 합친 결제 기록을 다음 올리기(서버 rev + 1)로 올린다


## local 결제 기록 중 server 세이브의 결제 기록에 없는 것 (GameState.order_key 로 비교).
static func lost_orders(local: Array, server: Variant) -> Array:
	var have := {}
	if server is Array:
		for o: Variant in server:
			if o is Dictionary:
				have[GameState.order_key(o)] = true
	var out: Array = []
	for o: Variant in local:
		if o is Dictionary and not have.has(GameState.order_key(o)):
			out.append(o)
	return out


# --- 프로필 (업적 트로피 · 주간 랭킹 기록, 2026-12-08) ---------------------------------
# 서버 profiles 표에 내 이름·대표 냥이·레벨·걸어 둔 트로피 3개·얻은 트로피를 한 행으로 둔다.
# 남이 랭킹에서 내 얼굴을 누르면 get_profile(id) 가 이 행과 주간 랭킹 기록(week_ranks)을 돌려준다.
# 표·함수: server/supabase/ops/profile_trophies.sql. 아직 없으면 조용히 실패한다(프로필 창은 "불러오지 못함").
var _profile_sent := ""  # 마지막으로 올린 프로필 행 (같으면 다시 안 올린다)


## 올릴 프로필 한 행. 네트워크를 타지 않아 테스트가 그대로 검사한다.
func profile_row() -> Dictionary:
	return {
		"user_id": uid,
		"name": GameState.display_name(),
		"cat": GameState.selected_cat,
		"level": Account.level(),
		"shown": Achv.shown(),
		"trophies": Achv.trophy_owned(),
	}


## 세이브를 올린 뒤 따라 부른다 — 바뀐 것이 있을 때만 upsert.
func push_profile() -> void:
	if not await ensure_auth():
		return
	var row := profile_row()
	var body := JSON.stringify([row])
	if body == _profile_sent:
		return
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/profiles", body,
			PackedStringArray(["Prefer: resolution=merge-duplicates"]))
	if int(res.get("code", 0)) >= 200 and int(res.get("code", 0)) < 300:
		_profile_sent = body


## 한 유저의 프로필 — {"name","cat","level","shown":[...],"trophies":[...],"weeks":[{week,mode,rank,value,players}]}.
## 실패하면 {} (서버에 함수가 아직 없거나 연결 실패).
func fetch_profile(user_id: String) -> Dictionary:
	if not await ensure_auth():
		return {}
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/get_profile",
			JSON.stringify({"p_user": user_id}))
	var code := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if code < 200 or code >= 300 or not (data is Dictionary):
		return {}
	return data


# --- 리더보드 --------------------------------------------------------------------
# 보드 하나 = (mode, week_id) 한 쌍. 누적(모바일 화면의 시즌)은 week_id = ALL_TIME(-1), 주간은 그 주차.
# 지난 주 보드는 밀어 옮기지 않고 그냥 그 주차 행으로 남는다 — 롤오버가 없다.


## 보드에 올릴 한 행. 네트워크를 타지 않아 테스트가 그대로 검사한다.
func score_row(mode_key: String, week: int, value: int, with_replay := false) -> Dictionary:
	var row := {
		"user_id": uid,
		"mode": mode_key,
		"week_id": week,
		"value": value,
		"name": GameState.display_name(),
		"cat": GameState.selected_cat,
	}
	if with_replay:  # 시즌 행엔 시즌 최고 판, 주간 행엔 이번 주 최고 판
		var rep := Replays.encode(Replays.load_for(mode_key, week != ALL_TIME), REPLAY_MAX)
		if rep != "":
			row["replay"] = rep
	return row


## 서버 행 → `Ranks` 엔트리 형식 {"id","name","v","cat","replay"}.
func to_entries(rows: Variant) -> Array:
	var out: Array = []
	if rows is not Array:
		return out
	for r: Variant in rows:
		if r is not Dictionary:
			continue
		var d: Dictionary = r
		var rep: Variant = d.get("replay")
		out.append({
			"id": str(d.get("user_id", "")),
			"name": str(d.get("name", "")),
			"v": int(d.get("value", 0)),
			"cat": str(d.get("cat", "")),
			"replay": str(rep) if rep != null else "",
		})
	return out


## 기록 제출 (upsert — 같은 (나, 모드, 주차) 행 하나를 갱신한다).
## 서버 트리거가 이전 값보다 낮은 제출을 무시하므로 keep-best는 서버가 지킨다.
func submit_score(mode_key: String, week: int, value: int, with_replay := false) -> bool:
	if value <= 0:
		return false
	if not await ensure_auth():
		return false
	var body := JSON.stringify([score_row(mode_key, week, value, with_replay)])
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/scores", body,
			PackedStringArray(["Prefer: resolution=merge-duplicates"]))
	var code := int(res.get("code", 0))
	return code >= 200 and code < 300


## 싱글 무한모드 최고 층수 순위 — 상위 top 명 + 내 위아래 near 명 (docs/systems/solo_endless.md). 실패면 {}.
func fetch_solo_board(top: int, near: int) -> Dictionary:
	if not await ensure_auth():
		return {}
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/solo_rank_board",
			JSON.stringify({"p_top": top, "p_near": near}))
	var code := int(res.get("code", 0))
	var d: Variant = res.get("data")
	return d if code >= 200 and code < 300 and d is Dictionary else {}


func fetch_board(mode_key: String, week: int, count: int) -> Array:
	if not await ensure_auth():
		return []
	var path := "/rest/v1/scores?select=user_id,name,value,cat,replay"
	path += "&mode=eq.%s&week_id=eq.%d&order=value.desc,updated_at.asc&limit=%d" % [
			mode_key, week, count]
	var res := await _api(HTTPClient.METHOD_GET, path)
	return to_entries(res.get("data"))


## 지금 시즌 번호 — 서버 rank_seasons 표(시즌 랭킹 초기화 스크립트
## server/supabase/ops/reset_season_ranking.sql 이 만들고 올린다). 초기화를 한 번도 안 해
## 표·함수가 없거나 실패하면 0 (Ranks 가 시즌 1 / 마지막으로 안 번호로 본다).
func fetch_season() -> int:
	if not await ensure_auth():
		return 0
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/rank_season", "{}")
	var code := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if code < 200 or code >= 300 or not (data is float or data is int):
		return 0
	return int(data)


## 서버가 정산해 둔 지난 주 상금을 받는다 — 순위 판정은 서버가 이미 끝냈고
## 여기서는 미청구분 합계를 돌려받을 뿐이다. {"gold": n, "cans": n}.
## 구버전 서버(캔 이전)는 숫자 하나만 돌려주므로 골드로 읽는다.
func claim_rewards() -> Dictionary:
	if not await ensure_auth():
		return {"gold": 0, "cans": 0}
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/claim_rewards", "{}")
	var data: Variant = res.get("data")
	if data is Dictionary:
		return {"gold": int(data.get("gold", 0)), "cans": int(data.get("cans", 0))}
	if data is float or data is int:
		return {"gold": int(data), "cans": 0}
	return {"gold": 0, "cans": 0}


## 4인 대전 주간 최종 랭킹 보상(서버 cron 이 정산, 50위까지)을 받는다 — [{week, rank, cards, cans}, ...].
## 카드는 그 주 대전 냥이라 주별로 나눠 돌려준다(claim_rewards 는 대전 행을 건드리지 않는다).
## 서버에 함수가 없거나(옛 스키마) 실패하면 빈 배열. docs/systems/battle.md 10.4절.
func claim_battle_rewards() -> Array:
	if not await ensure_auth():
		return []
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/claim_battle_rewards", "{}")
	var code := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if code < 200 or code >= 300 or not (data is Array):
		return []
	return data


## 우편함 목록 (docs/systems/mail.md) — [{id, kind, title, body, sender, attach, sent, left, mode, week, rank}].
## 서버에 닿지 못하면 null (빈 배열 = 우편 없음과 가른다).
func mail_list() -> Variant:
	if not await ensure_auth():
		return null
	# 받은 우편도 기간 끝까지 claimed 로 든 목록 (2026-12-15, ops/mail_keep.sql — 옛 앱은 mail_list 그대로)
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/mail_list_kept", "{}")
	var code := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if code < 200 or code >= 300 or not (data is Array):
		return null
	return data


## 푸시 토큰 올리기 (docs/systems/push.md, 서버 ops/push.sql) — 이 계정·이 기기의 FCM 토큰, 기기 종류, 언어, 켜짐.
## 끔(on=false)이면 서버가 이 토큰으로 우편 푸시를 보내지 않는다. 참 = 올렸다.
func push_register(token: String, platform: String, lang: String, on: bool) -> bool:
	if token == "" or not await ensure_auth():
		return false
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/push_register",
			JSON.stringify({"p_token": token, "p_platform": platform, "p_lang": lang, "p_on": on}))
	var code := int(res.get("code", 0))
	return code >= 200 and code < 300


## 우편 받기 — 이번에 받은 것만 [{id, kind, attach, mode, week, rank}]. 서버가 한 번만 내준다. 실패하면 null.
func mail_claim(ids: Array) -> Variant:
	if ids.is_empty() or not await ensure_auth():
		return null
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/mail_claim",
			JSON.stringify({"p_ids": ids}))
	var code := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if code < 200 or code >= 300 or not (data is Array):
		return null
	return data


## 쿠폰 쓰기 (docs/systems/coupon.md) → 서버 결과 코드 하나:
## ok · not_found · expired · not_started · used_up · already_used · need_login · too_many,
## 서버를 못 쓰는 빌드면 "off", 서버에 닿지 못하면 "net". ok 면 보상은 우편으로 온다(mail_arrived).
func redeem_coupon(code: String) -> String:
	if not enabled():
		return "off"
	if not await ensure_auth(true):
		return "net"
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/redeem_coupon",
			JSON.stringify({"p_code": code}))
	var http := int(res.get("code", 0))
	var data: Variant = res.get("data")
	if http < 200 or http >= 300 or not (data is Dictionary):
		return "net"
	var r := str((data as Dictionary).get("result", "net"))
	if r == "ok":
		mail_arrived.emit()
	return r


## 스토어 새 버전 (2026-12-18, docs/systems/app_update.md) — 서버 `app_version` 표의 그 플랫폼 줄.
## {"latest", "min", "url"} (모두 글자, 빈 값 = 정하지 않음). 서버를 못 쓰거나 실패하면 빈 사전. 로그인은 필요 없다.
func app_version(platform: String) -> Dictionary:
	if not enabled():
		return {}
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/get_app_version",
			JSON.stringify({"p_platform": platform}), PackedStringArray(), false)
	var data: Variant = res.get("data")
	if int(res.get("code", 0)) != 200 or not (data is Dictionary):
		return {}
	return data


## App Store 에서 지금 판매 중인 버전 (iTunes 조회 — 공개 주소, 키 없음). {"version", "url"}, 못 읽으면 빈 사전.
## 심사 중·출시 전 버전은 안 보인다 → 없는 버전으로 업데이트하라고 하지 않는다.
func app_store_version(bundle_id: String) -> Dictionary:
	var res := await _http(HTTPClient.METHOD_GET,
			"https://itunes.apple.com/lookup?bundleId=%s&country=kr&t=%d" % [bundle_id, Time.get_unix_time_from_system()],
			"", PackedStringArray(["Accept: application/json"]))
	var data: Variant = res.get("data")
	if int(res.get("code", 0)) != 200 or not (data is Dictionary):
		return {}
	var rows: Variant = (data as Dictionary).get("results")
	if not (rows is Array) or (rows as Array).is_empty() or not ((rows as Array)[0] is Dictionary):
		return {}
	var row: Dictionary = (rows as Array)[0]
	return {"version": str(row.get("version", "")), "url": str(row.get("trackViewUrl", ""))}


## 설정 > 게임 초기화: 보드에서 내 행을 전부 지운다 (RLS가 내 것만 허용).
func wipe_scores() -> void:
	if not await ensure_auth():
		return
	await _api(HTTPClient.METHOD_DELETE, "/rest/v1/scores?user_id=eq." + uid)


# --- 계정 연결 (구글 · 애플) ------------------------------------------------------
# 흐름(docs/systems/account.md):
#   게스트(익명) → [구글/애플로 계속하기] → 그 계정을 지금 익명 계정에 **연결** → "linked"
#     (uid 그대로 — 세이브·보드가 그대로 이어지고 이제 다른 기기에서도 불러올 수 있다)
#   그 계정이 이미 다른 기록(다른 기기에서 연결한 것)에 묶여 있으면 → "conflict"
#     → 설정 화면이 "그 기록을 불러올까요?"를 묻고 confirm_switch() → 그 계정으로 로그인 +
#       서버 세이브로 이 기기 기록을 갈아 끼운다 → "switched"
# 네이티브(Android/iOS)는 플랫폼 플러그인이 받아 온 id_token 으로 Supabase 에 로그인하고
# (`Platform.native_sign_in()`), 웹은 Supabase OAuth 페이지로 갔다가 돌아온다(리디렉트).


## 구글·애플 계정이 붙어 있는가 (거짓이면 게스트).
func linked() -> bool:
	return provider != ""


## Supabase user 객체 → {"uid", "provider", "email"}. 네트워크 없이 테스트가 그대로 본다.
## 익명 계정에 연결하면 app_metadata.provider 는 "anonymous"로 남을 수 있어서
## identities 목록을 먼저 본다.
static func account_of(user: Variant) -> Dictionary:
	var out := {"uid": "", "provider": "", "email": ""}
	if user is not Dictionary:
		return out
	var u: Dictionary = user
	out.uid = str(u.get("id", ""))
	var idents: Variant = u.get("identities")
	if idents is Array:
		for i: Variant in idents:
			if i is Dictionary and str((i as Dictionary).get("provider", "")) in PROVIDERS:
				out.provider = str((i as Dictionary).provider)
				break
	if out.provider == "" and not bool(u.get("is_anonymous", false)):
		var meta: Variant = u.get("app_metadata")
		if meta is Dictionary and str((meta as Dictionary).get("provider", "")) in PROVIDERS:
			out.provider = str((meta as Dictionary).provider)
	if out.provider != "" and u.get("email") != null:
		out.email = str(u.get("email"))
	return out


## 서버 오류가 "이 계정은 이미 다른 사용자에게 묶여 있다"인가.
static func identity_taken(data: Variant) -> bool:
	if data is not Dictionary:
		return false
	var d: Dictionary = data
	for k: String in ["error_code", "code", "error"]:
		if str(d.get(k, "")) == "identity_already_exists":
			return true
	var msg := (str(d.get("msg", "")) + " " + str(d.get("message", "")) + " "
			+ str(d.get("error_description", ""))).to_lower()
	return "already" in msg and ("linked" in msg or "exists" in msg or "registered" in msg)


## URL 의 '#a=1&b=2' 나 '?a=1' 부분 → 사전. 웹 OAuth 리디렉트 결과를 읽는다.
static func parse_params(part: String) -> Dictionary:
	var out := {}
	var s := part
	if s.begins_with("#") or s.begins_with("?"):
		s = s.substr(1)
	for pair: String in s.split("&", false):
		var eq := pair.find("=")
		if eq < 0:
			out[pair.uri_decode()] = ""
		else:
			out[pair.substr(0, eq).uri_decode()] = pair.substr(eq + 1).replace("+", " ").uri_decode()
	return out


## 지금 계정에 로그인 수단을 붙인다. 결과:
##   "linked"   — 붙였다(기록 그대로)
##   "conflict" — 그 계정에 이미 다른 기록이 있다 (pending_conflict 에 남는다)
##   "redirect" — 웹: OAuth 페이지로 떠났다 (돌아오면 _take_web_return() 이 이어 간다)
##   "cancel" / "unsupported" / "off"(서버 설정 없음) / "error"
func link_account(p: String) -> String:
	if not enabled():
		return "off"
	if linked():
		return "linked"
	if not await ensure_auth(true):
		return "error"
	if OS.has_feature("web"):
		return await _web_oauth(p, true)
	var raw := _rand_hex(16)
	var cred: Dictionary = await Platform.native_sign_in(p, raw.sha256_text())
	if cred.has("error") or str(cred.get("id_token", "")) == "":
		var err := str(cred.get("error", "error"))
		return err if err in ["cancel", "unsupported"] else "error"
	cred["nonce"] = raw
	var body := _id_token_body(p, cred)
	body["link_identity"] = true
	var res := await _api(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=id_token",
			JSON.stringify(body))
	if int(res.get("code", 0)) < 300 and _adopt_session(res.get("data")) and linked():
		account_changed.emit()
		push_save()  # 이제 계정 기록 — 바로 한 번 올려 둔다
		return "linked"
	if identity_taken(res.get("data")):
		pending_conflict = p
		_pending_cred = cred
		return "conflict"
	return "error"


## pending_conflict 계정으로 바꿔 들어가고 그 계정의 서버 기록을 받는다.
## "switched" / "redirect"(웹) / "error". 이 기기의 게스트 기록은 버려진다.
func confirm_switch() -> String:
	var p := pending_conflict
	pending_conflict = ""
	if p == "" or not enabled():
		return "error"
	if OS.has_feature("web"):
		return await _web_oauth(p, false)
	var body := _id_token_body(p, _pending_cred)
	_pending_cred = {}
	var res := await _api(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=id_token",
			JSON.stringify(body), PackedStringArray(), false)
	if int(res.get("code", 0)) >= 300 or not _adopt_session(res.get("data")):
		return "error"
	await _after_switch()
	return "switched"


func cancel_switch() -> void:
	pending_conflict = ""
	_pending_cred = {}


## 바꿔 들어간 계정의 기록으로 갈아 끼운다. 서버에 아직 기록이 없으면(드물다) 지금 것을 올린다.
## 타이틀이 새로 열리며(save_pulled) 설정을 다시 띄워 결과를 알리도록 표시를 남긴다.
func _after_switch() -> void:
	notice = "switched"
	web_returned = true
	GameState.cloud_rev = 0
	await pull_save(true)
	account_changed.emit()


## 로그아웃 — 계정 기록은 서버에 남고, 이 기기는 처음 상태의 게스트로 돌아간다
## (기기 기록을 지우는 일은 부른 쪽이 한다: GameState.reset_all() + 씬 다시 열기).
func sign_out() -> void:
	if not enabled():
		return
	if _dirty or _pushing:
		_dirty = false
		while _pushing:
			await get_tree().process_frame
		await push_save()  # 마지막 판까지 올리고 나간다
	if _token != "":
		await _api(HTTPClient.METHOD_POST, "/auth/v1/logout", "{}")
	_forget_session()


## 계정 삭제 — 서버의 계정·세이브·랭킹·상금 행을 전부 지운다(App Store 5.1.1(v)).
## 성공하면 참. 기기 기록은 부른 쪽이 지운다.
func delete_account() -> bool:
	if not enabled() or not await ensure_auth():
		return false
	var res := await _api(HTTPClient.METHOD_POST, "/rest/v1/rpc/delete_my_account", "{}")
	if int(res.get("code", 0)) >= 300:
		return false
	_forget_session()
	return true


func _forget_session() -> void:
	_dirty = false
	uid = ""
	_token = ""
	_refresh = ""
	_expires = 0
	provider = ""
	email = ""
	_store_tokens()
	account_changed.emit()


func _id_token_body(p: String, cred: Dictionary) -> Dictionary:
	var body := {"provider": p, "id_token": str(cred.get("id_token", ""))}
	if str(cred.get("nonce", "")) != "":
		body["nonce"] = str(cred.nonce)
	if str(cred.get("access_token", "")) != "":
		body["access_token"] = str(cred.access_token)
	return body


func _rand_hex(n: int) -> String:
	var b := Crypto.new().generate_random_bytes(n)
	return b.hex_encode()


# --- 웹 OAuth (리디렉트) ---------------------------------------------------------
# 연결: GET /auth/v1/user/identities/authorize (지금 토큰 필요) → 받은 주소로 이동
# 전환: /auth/v1/authorize 로 이동 (그 계정으로 로그인)
# 돌아오면 주소 뒤 '#access_token=...' 또는 '#error_code=identity_already_exists' 를 읽는다.
# 돌아올 주소(지금 페이지)는 Supabase Authentication → URL Configuration 의
# Redirect URLs 에 들어 있어야 한다.


func _web_oauth(p: String, link: bool) -> String:
	var back := _page_url()
	if back == "":
		return "error"
	var url := ""
	if link:
		var res := await _api(HTTPClient.METHOD_GET,
				"/auth/v1/user/identities/authorize?provider=%s&redirect_to=%s&skip_http_redirect=true"
				% [p, back.uri_encode()])
		var data: Variant = res.get("data")
		if data is Dictionary:
			url = str((data as Dictionary).get("url", ""))
		if url == "":
			return "error"
	else:
		url = _url + "/auth/v1/authorize?provider=%s&redirect_to=%s" % [p, back.uri_encode()]
	GameState.save_game()
	_js("localStorage.setItem(%s, %s)" % [JSON.stringify(OAUTH_MARK),
			JSON.stringify(("link:" if link else "switch:") + p)])
	_js("window.location.assign(%s)" % JSON.stringify(url))
	return "redirect"


## 부팅 때 한 번: OAuth 에서 막 돌아왔으면 결과를 반영한다. 세이브까지 처리했으면 참.
## 끝나면 web_returned 를 세우고 account_changed 를 알린다 — 타이틀이 설정을 다시 연다.
func _take_web_return() -> bool:
	if not OS.has_feature("web"):
		return false
	var mark := str(_js("localStorage.getItem(%s) || ''" % JSON.stringify(OAUTH_MARK)))
	if mark == "" or mark == "<null>":
		return false
	var done := await _web_return(mark)
	web_returned = true
	account_changed.emit()
	return done


func _web_return(mark: String) -> bool:
	var q := parse_params(str(_js("window.location.search || ''")))
	q.merge(parse_params(str(_js("window.location.hash || ''"))), true)
	_js("localStorage.removeItem(%s); history.replaceState(null, '', window.location.pathname)"
			% JSON.stringify(OAUTH_MARK))
	var parts := mark.split(":")
	var link := parts[0] == "link"
	var p := parts[1] if parts.size() > 1 else ""
	if q.has("access_token"):
		var old_token := _token
		_token = str(q.access_token)
		var res := await _api(HTTPClient.METHOD_GET, "/auth/v1/user")
		var sess := {"access_token": q.access_token, "refresh_token": q.get("refresh_token", ""),
				"expires_in": int(str(q.get("expires_in", "3600"))), "user": res.get("data")}
		if int(res.get("code", 0)) < 300 and _adopt_session(sess) and linked():
			if link:
				notice = "linked"
				push_save()
			else:
				notice = "switched"
				GameState.cloud_rev = 0
				await pull_save(true)
			return true
		_token = old_token
		notice = "error"
		return false
	if link and identity_taken(q):
		pending_conflict = p
		return false  # 게스트 기록은 그대로 — 평소처럼 동기화한다
	notice = "cancel" if str(q.get("error", "")) == "access_denied" else "error"
	return false


func _page_url() -> String:
	return str(_js("window.location.origin + window.location.pathname"))


func _js(code: String) -> Variant:
	if not OS.has_feature("web"):
		return ""
	var v: Variant = JavaScriptBridge.eval(code, true)
	return "" if v == null else v


## 설정 화면이 한 번 읽고 지운다.
func take_notice() -> String:
	var n := notice
	notice = ""
	return n


# --- HTTP -----------------------------------------------------------------------


func _api(method: HTTPClient.Method, path: String, body := "",
		extra := PackedStringArray(), with_token := true) -> Dictionary:
	var headers := PackedStringArray(["apikey: " + _key,
			"Content-Type: application/json", "Accept: application/json"])
	if _token != "" and with_token:
		headers.append("Authorization: Bearer " + _token)
	for h: String in extra:
		headers.append(h)
	return await _http(method, _url + path, body, headers)


# 종료 시 진행 중인 요청의 await 체인도 일반 연결 실패 경로로 마무리한다.
func _finish_pending_request(req: HTTPRequest) -> void:
	req.cancel_request()
	req.request_completed.emit(HTTPRequest.RESULT_CONNECTION_ERROR, 0, PackedStringArray(), PackedByteArray())


func _http(method: HTTPClient.Method, url: String, body: String,
		headers: PackedStringArray) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = TIMEOUT
	# 웹은 브라우저가 이미 압축을 풀어 준다 — 엔진이 한 번 더 풀려다 실패해 응답이 비는 것을 막는다
	# (큰 응답만 gzip 으로 와서 대전 판 정보 등이 사라졌다, 2026-12-05).
	req.accept_gzip = not OS.has_feature("web")
	add_child(req)
	var err := req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		return {"code": 0, "data": null}
	var cancel := _finish_pending_request.bind(req)
	req.tree_exiting.connect(cancel, CONNECT_ONE_SHOT)
	var result: Array = await req.request_completed
	if req.tree_exiting.is_connected(cancel):
		req.tree_exiting.disconnect(cancel)
	req.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0, "data": null}
	_note_server_time(result[2])
	var text := (result[3] as PackedByteArray).get_string_from_utf8()
	# 204(내용 없음) 같은 빈 응답은 JSON으로 읽지 않는다 — 엔진이 오류 줄을 찍는다.
	var data: Variant = null if text.strip_edges() == "" else JSON.parse_string(text)
	return {"code": int(result[1]), "data": data}


## 응답 머리글의 Date 로 서버 시계를 잰다 (웹은 CORS 때문에 안 보일 수 있다 — 그러면 기기 시계).
func _note_server_time(headers: Variant) -> void:
	if not headers is PackedStringArray:
		return
	for h: String in headers:
		if h.to_lower().begins_with("date:"):
			var t := parse_http_date(h.substr(5).strip_edges())
			if t > 0:
				server_offset = t - int(Time.get_unix_time_from_system())
				server_known = true
			return


## "Sun, 07 Dec 2026 08:47:18 GMT" → 유닉스 초 (못 읽으면 0).
static func parse_http_date(s: String) -> int:
	const MONTHS := ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
	var p := s.split(" ", false)
	if p.size() < 5:
		return 0
	var mon := MONTHS.find(p[2].to_lower().substr(0, 3)) + 1
	var hms := p[4].split(":")
	if mon <= 0 or hms.size() != 3 or not p[1].is_valid_int() or not p[3].is_valid_int():
		return 0
	return int(Time.get_unix_time_from_datetime_dict({"year": int(p[3]), "month": mon,
			"day": int(p[1]), "hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))
