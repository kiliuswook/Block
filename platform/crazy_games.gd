extends Node
## CrazyGames 웹 빌드 (autoload `CrazyGames`, docs/systems/crazygames.md).
##
## "CrazyGames 빌드인가" 는 여기 `on()` 한 곳에서만 판단한다 — 다른 스크립트는
## `preload("res://platform/crazy_games.gd").on()` 으로 묻는다(autoload 순서와 상관없이 부를 수 있게 static).
##  - 내보내기 프리셋 "CrazyGames" 의 기능 태그 `crazygames`
##  - 데스크톱 시험 실행은 `-- --mobile --crazygames`
##
## SDK(HTML5 SDK v3)는 프리셋의 head include 가 불러와 init 하고, `window.cgCall(이름)` 이 init 이 끝날 때까지
## 줄을 세웠다가 환경이 local·crazygames 일 때만 부른다. SDK 가 없거나(다른 주소·차단) 실패해도 게임은 그대로 돈다.
## 쓰는 것: game 모듈 loadingStart/Stop · gameplayStart/Stop · settings.muteAudio, user.systemInfo, data 모듈(진행 저장 — 아래 "Data Module" 절).
## 광고·유저 계정 모듈은 안 쓴다.

static var _on := -1


static func on() -> bool:
	if _on < 0:
		var flag := "--crazygames" in OS.get_cmdline_user_args() or "--crazygames" in OS.get_cmdline_args()
		_on = 1 if OS.has_feature("crazygames") or flag else 0
	return _on == 1


## PC(터치 아닌 데스크톱 브라우저)에서는 인게임 터치 버튼을 숨긴다 (2026-12-21 원더 "PC에서는 터치버튼 가려줘").
## 판정은 화면 크기가 아니라 기기: SDK 의 `user.systemInfo.device.type`(desktop·tablet·mobile)이 먼저,
## SDK 가 없거나 꺼진 곳(시험 주소)·아직 init 전(`window.cgReady`, head include)은 브라우저의 터치 지원(navigator.maxTouchPoints · ontouchstart)으로 본다.
## 터치 노트북처럼 데스크톱인데 실제 터치가 들어오면 `touched` 를 켜 버튼을 다시 보인다(main.gd `_input`).
## 데스크톱 시험 실행은 `-- --mobile --crazygames --cg-desktop`.
static var touched := false
static var _desk := -1


static func desktop() -> bool:
	if not on() or touched:
		return false
	if _desk < 0:
		if OS.has_feature("web"):
			var t: Variant = JavaScriptBridge.eval("(function(){try{var s=window.CrazyGames&&window.CrazyGames.SDK;"
					+ "var d=s&&window.cgReady&&s.user&&s.user.systemInfo&&s.user.systemInfo.device;"
					+ "if(d&&d.type)return String(d.type);}catch(e){}"
					+ "return ((navigator.maxTouchPoints||0)>0||('ontouchstart' in window))?'touch':'desktop';})()", true)
			_desk = 1 if str(t) == "desktop" else 0
		else:
			_desk = 1 if "--cg-desktop" in OS.get_cmdline_user_args() else 0
	return _desk == 1


## SDK 시스템 정보의 locale (예 "de-DE") — head include 가 init 뒤 `window.cgLocale` 에 담아 둔다.
## 실제 CrazyGames 사이트(environment "crazygames")에서만 담는다: 로컬("local")은 늘 가짜 "en-US" 를 준다.
## init 전이거나 SDK 가 꺼지면 "" (I18n.detect 가 브라우저 언어로 떨어진다).
static func sdk_locale() -> String:
	if not on() or not OS.has_feature("web"):
		return ""
	var v: Variant = JavaScriptBridge.eval("String(window.cgLocale||'')", true)
	var loc := str(v) if v != null else ""
	print("[CrazyGames] sdk locale=", loc, " browser=", OS.get_locale())
	return loc


# --- Data Module (진행 저장, 2026-12-21) -------------------------------------------------------
# CrazyGames 판의 진행은 SDK Data Module 에 둔다(제출 양식 "Does your game save progress?" ② — crazygames.md 13절).
#   키 cattris_save  = save.json 통째(GameState.save_game 이 쓴 글 그대로)
#   키 cattris_cloud = cloud.json 통째(Supabase 익명 계정 uid·토큰 — 기기·로그인이 바뀌어도 같은 랭킹 계정)
# 브라우저 파일(user://)은 계속 같이 쓴다 — SDK 가 없거나(시험 주소 cg/) Data Module 이 꺼져 있으면(dataModuleDisabled)
# 그것만으로 지금처럼 돈다. 시작할 때(boot.gd · Cloud.sync) wait_hydrated() 가 SDK init 을 최대 HYDRATE_WAIT 초 기다려:
#   ① Data Module 에 세이브가 있으면 그것이 이긴다 → 파일에 쓰고 GameState·Cloud 를 다시 읽는다
#   ② 비어 있으면(첫 실행·이 기기에 예전 브라우저 저장만 있음) 파일을 한 번 올린다(옮기기)
#   ③ 지난번에 올리다 실패했으면(user://cg_dm_pending) 파일이 더 최신이라 파일을 다시 올린다
# 저장은 save_game · Cloud 토큰 저장 때마다 setItem(SDK 가 1초 뒤 서버로 묶어 보낸다). 1 MB 한도(지금 약 5 KB).
const HYDRATE_WAIT := 4.0
const DM_SAVE := "cattris_save"
const DM_CLOUD := "cattris_cloud"
const DM_LIMIT := 1048576
const PENDING_PATH := "user://cg_dm_pending"
signal hydrated
var dm_on := false  # Data Module 을 쓰는 중
var _hydrate_state := 0  # 0 = 아직, 1 = 하는 중, 2 = 끝
var _dm_last := {}  # 키 → 마지막으로 올린 글 (같으면 다시 안 올린다)


## 시작할 때 한 번: SDK 를 기다려 Data Module 과 브라우저 파일을 맞춘다. CrazyGames 판이 아니면 바로 끝.
func wait_hydrated() -> void:
	if _hydrate_state == 2:
		return
	if _hydrate_state == 1:
		await hydrated
		return
	_hydrate_state = 1
	if on() and OS.has_feature("web"):
		var t := 0.0
		while t < HYDRATE_WAIT and str(JavaScriptBridge.eval("typeof window.cgReady", true)) == "undefined":
			await get_tree().process_frame
			t += get_process_delta_time()
		_hydrate()
	_hydrate_state = 2
	hydrated.emit()


func _hydrate() -> void:
	var raw := str(JavaScriptBridge.eval("(function(){try{if(!window.cgReady)return 'off';var d=window.CrazyGames.SDK.data;"
			+ "return JSON.stringify({s:d.getItem('" + DM_SAVE + "'),c:d.getItem('" + DM_CLOUD + "')})}"
			+ "catch(e){return 'err:'+((e&&(e.code||e.message))||e)}})()", true))
	if raw == "off" or raw.begins_with("err:") or raw == "null":
		print("[CrazyGames] data module off (", raw, ") — 브라우저 저장만")
		return
	var got: Variant = JSON.parse_string(raw)
	if got is not Dictionary:
		return
	dm_on = true
	var dm_save: Variant = got.get("s")
	var dm_cloud: Variant = got.get("c")
	var save_path: String = GameState.save_path()
	if FileAccess.file_exists(PENDING_PATH):
		print("[CrazyGames] data module: 지난번 올리기 실패 — 파일을 다시 올린다")
		_push_files(save_path)
		return
	if dm_save is String and JSON.parse_string(str(dm_save)) is Dictionary:
		print("[CrazyGames] data module: 세이브 받음 ", str(dm_save).length(), " B")
		GameState.write_save_text(save_path, str(dm_save))
		_dm_last[DM_SAVE] = str(dm_save)
		if dm_cloud is String and JSON.parse_string(str(dm_cloud)) is Dictionary:
			var f := FileAccess.open(Cloud.TOKEN_PATH, FileAccess.WRITE)
			if f:
				f.store_string(str(dm_cloud))
				f.close()
			_dm_last[DM_CLOUD] = str(dm_cloud)
			Cloud.reload_tokens()
		GameState.load_game()
		return
	print("[CrazyGames] data module: 비어 있음 — 이 기기 저장을 옮긴다")
	_push_files(save_path)


func _push_files(save_path: String) -> void:
	var sd: Variant = GameState.read_save_dict(save_path)
	if sd is Dictionary:
		push_item(DM_SAVE, JSON.stringify(sd))
	if FileAccess.file_exists(Cloud.TOKEN_PATH):
		push_item(DM_CLOUD, FileAccess.get_file_as_string(Cloud.TOKEN_PATH))


## Data Module 에 한 항목을 쓴다. 쓰기 전에 표시 파일을 남기고 성공하면 지운다 — 실패하면 다음 시작 때 파일이 이긴다.
func push_item(key: String, text: String) -> void:
	if not dm_on:
		return
	if str(_dm_last.get(key, "")) == text:
		return
	if text.to_utf8_buffer().size() > DM_LIMIT - 65536:
		push_warning("[CrazyGames] data module: %s 가 너무 크다 (%d B)" % [key, text.length()])
	var mark := FileAccess.open(PENDING_PATH, FileAccess.WRITE)
	if mark:
		mark.store_string(key)
		mark.close()
	JavaScriptBridge.eval("window.__cgDataText=" + JSON.stringify(text), true)
	var r := str(JavaScriptBridge.eval("(function(){try{window.CrazyGames.SDK.data.setItem('" + key
			+ "',window.__cgDataText);return 'ok'}catch(e){return 'err:'+((e&&(e.code||e.message))||e)}"
			+ "finally{window.__cgDataText=null}})()", true))
	if r == "ok":
		_dm_last[key] = text
		DirAccess.remove_absolute(PENDING_PATH)
		return
	push_warning("[CrazyGames] data module setItem %s 실패: %s — 브라우저 파일에 남겨 둔다" % [key, r])
	if r.contains("dataModuleDisabled"):
		dm_on = false
		DirAccess.remove_absolute(PENDING_PATH)


# --- 친구 초대 · 비공개 방 (2026-12-21 원더 결정 "친구 초대 만들고 멀티 등록", crazygames.md 14절) -------------
# head include 가 SDK init 때 담아 두는 값: window.cgInvite(game.inviteParams — 초대 링크로 들어옴) ·
# window.cgInstant(game.isInstantMultiplayer) · window.cgJoin(addJoinRoomListener — 게임 중 친구 방 들어가기) ·
# window.cgUser(user.getUser().username, 로그인 안 했으면 "") · window.cgNoChat(game.settings.disableChat).
# SDK 가 없는 시험 주소(cg/)는 주소 뒤 `?room=코드` · `?cg_instant=1` 이 같은 길을 탄다.
signal invite_requested(code: String)  # 게임 중에 친구 방으로 들어가라는 요청 (addJoinRoomListener)
var _invite_taken := false
var _instant_taken := false
var _user_seen := ""


## 시작할 때 초대로 들어왔으면 그 방 코드 (한 번만 돌려준다).
func take_invite() -> String:
	if _invite_taken or not on() or not OS.has_feature("web"):
		return ""
	_invite_taken = true
	var c := str(JavaScriptBridge.eval("(function(){try{var p=window.cgInvite;if(p&&p.room)return String(p.room);"
			+ "return new URLSearchParams(location.search).get('room')||''}catch(e){return ''}})()", true))
	return c.strip_edges().to_upper().left(12)


## 시작할 때 Instant Multiplayer(파티의 첫 사람)면 참 — 곧장 새 비공개 방 (한 번만).
func take_instant() -> bool:
	if _instant_taken or not on() or not OS.has_feature("web"):
		return false
	_instant_taken = true
	return bool(JavaScriptBridge.eval("!!window.cgInstant||new URLSearchParams(location.search).get('cg_instant')==='1'",
			true))


## CrazyGames 에 로그인한 유저 이름 (손님·SDK 없음 = "").
static func user_name() -> String:
	if not on() or not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("String(window.cgUser||'')", true)).strip_edges()


## 채팅을 꺼야 하나 (game.settings.disableChat). 게임에 글 채팅은 없고 음성 채팅만 이 값을 본다.
static func chat_disabled() -> bool:
	if not on() or not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!window.cgNoChat", true))


## 지금 든 비공개 방을 CrazyGames 에 알린다 — 친구 목록·초대 알림에서 [참가]가 이 방으로 온다.
func update_room(code: String, joinable: bool) -> void:
	if not on() or not OS.has_feature("web") or code == "":
		return
	print("[CrazyGames] updateRoom ", code, " joinable=", joinable)
	JavaScriptBridge.eval("(function(){try{if(window.cgReady)window.CrazyGames.SDK.game.updateRoom({roomId:%s,"
			% JSON.stringify(code) + "isJoinable:%s,inviteParams:{room:%s}})}catch(e){console.warn('[CrazyGames] updateRoom',e)}})()"
			% ["true" if joinable else "false", JSON.stringify(code)], true)


## 방에서 나왔다.
func left_room() -> void:
	if not on() or not OS.has_feature("web"):
		return
	print("[CrazyGames] leftRoom")
	JavaScriptBridge.eval("(function(){try{if(window.cgReady)window.CrazyGames.SDK.game.leftRoom()}catch(e){}})()", true)


## 방 초대 링크 — SDK inviteLink({room}), SDK 가 없으면 이 주소 + `?room=코드`.
func invite_link(code: String) -> String:
	if not OS.has_feature("web"):
		return "?room=" + code
	return str(JavaScriptBridge.eval("(function(){var c=%s;try{if(window.cgReady){var l=window.CrazyGames.SDK.game.inviteLink({room:c});"
			% JSON.stringify(code) + "if(typeof l==='string'&&l)return l}}catch(e){}return location.origin+location.pathname+'?room='+c})()", true))


func _poll_social() -> void:
	if not OS.has_feature("web"):
		return
	var j := str(JavaScriptBridge.eval("(function(){var p=window.cgJoin;window.cgJoin=null;return p&&p.room?String(p.room):''})()",
			true))
	if j != "":
		print("[CrazyGames] join room ", j)
		invite_requested.emit(j.strip_edges().to_upper())
	var u := user_name()
	if u != _user_seen:
		_user_seen = u
		if u != "" and GameState.nickname != u.left(20):
			# CrazyGames 유저 이름을 게임 이름으로 (요건: 친구가 알아보게). 손님은 직접 정한 이름 그대로.
			print("[CrazyGames] user ", u)
			GameState.nickname = u.left(20)
			GameState.nick_custom = true
			GameState.save_game()
			Ranks.rename_and_resubmit()


var _playing := false
var _loaded := false


var _poll := 0.0


func _ready() -> void:
	if not on():
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("[CrazyGames] on  user dir=", OS.get_user_data_dir())


## 판 시작·끝을 씬마다 따로 부르지 않고 여기서 본다(0.25초마다): 지금 씬의 `board` 가 판을 돌리는 중이고
## 멈춰 있지 않으면 gameplayStart, 판이 끝나거나(결과창) 일시정지·카운트다운·로비면 gameplayStop.
## 첫 로비(타이틀 씬)가 서면 loadingStop.
func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.25
	_sync_mute()
	_poll_social()
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.scene_file_path.contains("title"):
		loading_done()
	if live(scene):
		gameplay_start()
	else:
		gameplay_stop()


## CrazyGames 가 소리를 끄라고 하면(SDK game.settings.muteAudio, 바뀌면 addSettingsChangeListener — head include 가
## `window.cgMute` 에 담는다) Master 버스를 음소거한다. 게임 안 음량 설정은 버스 음량이라 따로 남고,
## 사이트가 끈 동안은 게임 안에서 올려도 들리지 않는다(사이트 설정이 먼저 — SDK 문서). 0.25초마다 다시 맞춰
## Sfx.recover() 같은 곳이 음소거를 풀어도 되돌린다 (2026-12-21, crazygames.md 2절).
var _muted := false


func _sync_mute() -> void:
	if not OS.has_feature("web"):
		return
	var m := bool(JavaScriptBridge.eval("!!window.cgMute", true))
	var master := AudioServer.get_bus_index("Master")
	if master < 0:
		return
	if m != _muted or (m and not AudioServer.is_bus_mute(master)):
		_muted = m
		AudioServer.set_bus_mute(master, m)
		print("[CrazyGames] muteAudio=", m)


## 이 씬에서 지금 판이 돌고 있는가 (main.gd·coop_main.gd·battle_main.gd 의 `board`).
static func live(scene: Node) -> bool:
	var b: Variant = scene.get("board")
	if not (b is Object) or not is_instance_valid(b):
		return false
	return bool((b as Object).get("playing")) and not bool((b as Object).get("is_paused")) \
			and not scene.get_tree().paused


## 로비가 처음 섰다 — 로딩 끝 (한 번만).
func loading_done() -> void:
	if _loaded:
		return
	_loaded = true
	_call("loadingStop")


## 판 시작·이어하기·부활 (겹쳐 불러도 한 번).
func gameplay_start() -> void:
	if _playing:
		return
	_playing = true
	_call("gameplayStart")


## 판 끝·일시정지·메뉴 (겹쳐 불러도 한 번).
func gameplay_stop() -> void:
	if not _playing:
		return
	_playing = false
	_call("gameplayStop")


func playing() -> bool:
	return _playing


func _call(fn: String) -> void:
	if not on():
		return
	print("[CrazyGames] ", fn)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.cgCall && window.cgCall(%s)" % JSON.stringify(fn), true)
