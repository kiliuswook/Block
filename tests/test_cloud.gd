extends Node

const DevRun := preload("res://platform/dev_run.gd")
## 모바일 백엔드(Supabase) 회귀 테스트 — 네트워크를 타지 않는 부분만 본다:
## 백엔드 선택, 보드 행/엔트리 변환, 세이브 rev 판정, 주차 기준이 서버 SQL과
## 맞는지. 실제 통신은 `docs/cloud_setup.md` ④ 이후 DEV 패널로 확인한다.

func _ready() -> void:
	# ⚠ 실기 세이브를 덮어쓰지 않도록 저장부터 끈다 (user:// 를 실기와 공유한다).
	GameState.save_enabled = false
	var fails := 0

	# --- 서버 설정이 있으면 SERVER, 비어 있으면 통째로 꺼진다 (2026-12-04 서버 켬) -----
	var configured := str(ProjectSettings.get_setting(Cloud.URL_SETTING, "")) != ""
	fails += _chk(Cloud.configured() == configured, "Cloud 설정 판정이 설정과 다름")
	# 이 테스트도 tests/ 시험 실행이라 운영 서버·jsonblob 보드를 쓰지 않아야 한다 (2026-12-06:
	# 캡처가 넣은 가짜 기록이 새 익명 계정으로 실제 주간 랭킹에 올라갔다).
	fails += _chk(DevRun.offline(), "tests/ 실행인데 시험 실행으로 안 잡힘")
	fails += _chk(not Cloud.enabled(), "시험 실행에서 Cloud 가 켜짐")
	fails += _chk(Ranks.backend() == Ranks.Backend.OFFLINE,
			"시험 실행인데 랭킹 백엔드가 OFFLINE 이 아님: %d" % Ranks.backend())
	# 꺼진 상태에서 부르는 것들이 조용히 넘어가야 한다 (요청이 나가면 안 된다).
	Cloud.mark_dirty()
	fails += _chk(not await Cloud.ensure_auth(), "꺼진 Cloud가 로그인을 시도함")
	# 시험 실행 판정: tests/ 씬 = 끔, 개발 플레이 런처·일반 실행·내보낸 빌드·--online = 켬
	var no := PackedStringArray()
	fails += _chk(DevRun.is_test_run(PackedStringArray(["res://tests/mobile_shots.tscn"]), no, false),
			"캡처 씬 실행을 시험으로 못 봄")
	fails += _chk(not DevRun.is_test_run(PackedStringArray(["res://tests/run_mobile.tscn"]), no, false),
			"개발 플레이 런처를 시험으로 봄")
	fails += _chk(not DevRun.is_test_run(PackedStringArray(["--path", "."]), no, false),
			"일반 실행을 시험으로 봄")
	fails += _chk(not DevRun.is_test_run(PackedStringArray(["res://tests/x.tscn"]), no, true),
			"내보낸 빌드를 시험으로 봄")
	fails += _chk(not DevRun.is_test_run(PackedStringArray(["res://tests/battle_net_peer.tscn"]),
			PackedStringArray(["--online"]), false), "--online 시험을 끔")
	# refresh 실패: 4xx 만 토큰을 버린다 — 연결 실패(0)·서버 오류(5xx)에 새 계정을 만들면 안 된다.
	fails += _chk(Cloud.refresh_rejected(400) and Cloud.refresh_rejected(401), "거절된 토큰을 못 알아봄")
	fails += _chk(not Cloud.refresh_rejected(0), "연결 실패를 토큰 거절로 봄")
	fails += _chk(not Cloud.refresh_rejected(503), "서버 오류를 토큰 거절로 봄")
	fails += _chk(not Cloud.refresh_rejected(200), "성공 응답을 토큰 거절로 봄")

	# --- 주차 기준이 서버 week_id() SQL 과 같은가 -----------------------------
	# WEEK_ANCHOR 는 "월요일 00:00 KST" 여야 한다 — schema.sql 의 313200 과 같은 값.
	var kst := Time.get_datetime_dict_from_unix_time(Ranks.WEEK_ANCHOR + 32400)
	fails += _chk(int(kst.weekday) == 1, "WEEK_ANCHOR 가 월요일이 아님: %s" % [kst])
	fails += _chk(int(kst.hour) == 0 and int(kst.minute) == 0,
			"WEEK_ANCHOR 가 00:00 KST 가 아님: %s" % [kst])
	fails += _chk(Ranks.WEEK_LEN == 604800, "WEEK_LEN 이 한 주가 아님")
	fails += _chk(Ranks.week_id() > 2900, "지금 주차가 말이 안 됨: %d" % Ranks.week_id())
	# 누적 보드는 주간과 절대 겹치지 않는 표식이어야 한다.
	fails += _chk(Cloud.ALL_TIME < 0, "누적 보드 표식이 음수가 아님")

	# --- 시즌 (docs/systems/ranking.md 5절) — 마이그레이션의 시즌 1 행과 같은 값 --------
	# 시즌 1 = 2026-12-01 00:00 KST(1796050800) ~ 2027-12-01 00:00 KST(1827586800).
	fails += _chk(Ranks.season_start_local(1) == 1796050800,
			"시즌 1 시작이 다름: %d" % Ranks.season_start_local(1))
	fails += _chk(Ranks.season_start_local(2) == 1827586800,
			"시즌 2 시작이 다름: %d" % Ranks.season_start_local(2))
	fails += _chk(Ranks.season_at(1796050800 - 100) == 1, "시즌 1 이전이 시즌 1 이 아님")
	fails += _chk(Ranks.season_at(1827586800 - 1) == 1 and Ranks.season_at(1827586800) == 2,
			"시즌 경계가 어긋남")
	# 시즌 1 보드 = 예전 누적 보드(-1) — 기존 기록이 그대로 시즌 1 이 된다.
	Ranks.season_info = {}
	fails += _chk(Ranks.season_board() == Cloud.ALL_TIME, "시즌 1 보드가 예전 누적(-1)이 아님")
	# 서버가 알려 준 기간이 로컬 계산보다 앞선다 (기간을 앱 업데이트 없이 바꿀 수 있어야 한다).
	var now := int(Time.get_unix_time_from_system())
	Ranks.season_info = {"id": 3, "starts_at": now - 10, "ends_at": now + 86400 * 2 + 3600}
	fails += _chk(Ranks.season_id() == 3 and Ranks.season_board() == -3, "서버 시즌을 안 씀")
	fails += _chk(Ranks.season_end() == now + 86400 * 2 + 3600, "서버 시즌 끝을 안 씀")
	Ranks.season_info = {"id": 3, "starts_at": now - 100, "ends_at": now - 10}
	fails += _chk(Ranks.season_id() >= 4, "끝난 서버 시즌 뒤가 다음 시즌이 아님")
	Ranks.season_info = {}
	# 시즌 이전 세이브는 시즌 1 에서 지금까지의 최고 기록을 이어받고, 새 시즌이면 0부터.
	var keep_best := GameState.best_height
	var keep_season := GameState.season
	GameState.best_height = 77
	GameState.season = {}
	fails += _chk(GameState.season_value("endless") == 77, "시즌 1 이 누적 기록을 안 이어받음")
	GameState.season = {"season": 0, "endless": 50, "classic": 9}
	fails += _chk(GameState.season_value("endless") == 0, "새 시즌인데 기록이 남음")
	GameState.best_height = keep_best
	GameState.season = keep_season

	# --- 보드 행 만들기 -------------------------------------------------------
	GameState.selected_cat = "cream"
	GameState.nickname = "테스트냥"
	var row := Cloud.score_row("endless", Cloud.ALL_TIME, 42)
	fails += _chk(int(row.week_id) == Cloud.ALL_TIME, "누적 행의 week_id 가 다름")
	fails += _chk(int(row.value) == 42 and str(row.mode) == "endless",
			"행의 값/모드가 다름: %s" % [row])
	fails += _chk(str(row.name) == "테스트냥" and str(row.cat) == "cream",
			"행에 이름/캐릭터가 안 실림: %s" % [row])
	fails += _chk(not row.has("replay"), "리플레이를 안 붙였는데 키가 들어감")
	var wrow := Cloud.score_row("classic", Ranks.week_id(), 1200)
	fails += _chk(int(wrow.week_id) == Ranks.week_id(), "주간 행의 주차가 다름")

	# --- 서버 응답 → 엔트리 변환 ----------------------------------------------
	var rows: Array = [
		{"user_id": "u1", "name": "일등냥", "value": 90, "cat": "black", "replay": null},
		{"user_id": "u2", "name": "이등냥", "value": 80, "cat": "cream", "replay": "AAA"},
		"쓰레기값",
	]
	var ents := Cloud.to_entries(rows)
	fails += _chk(ents.size() == 2, "엔트리 수가 2가 아님: %d" % ents.size())
	fails += _chk(str(ents[0].id) == "u1" and int(ents[0].v) == 90,
			"엔트리 id/값 변환이 틀림: %s" % [ents[0]])
	fails += _chk(str(ents[0].replay) == "", "null 리플레이가 빈 문자열이 아님")
	fails += _chk(str(ents[1].replay) == "AAA", "리플레이가 안 실림")
	fails += _chk(Cloud.to_entries(null).is_empty(), "배열이 아닌 응답이 안 걸러짐")

	# --- 세이브 rev: 서버가 앞설 때만 받아 온다 -------------------------------
	fails += _chk(Cloud.should_adopt(3, 4), "서버 rev 가 큰데 안 받아옴")
	fails += _chk(not Cloud.should_adopt(4, 4), "같은 rev 를 다시 받아옴")
	fails += _chk(not Cloud.should_adopt(5, 4), "오래된 서버 세이브를 받아옴")
	GameState.cloud_rev = 7
	fails += _chk(int(GameState.save_dict().get("cloud_rev", -1)) == 7,
			"save_dict 에 cloud_rev 가 안 들어감")

	# --- 계정 연결 (구글 · 애플) — docs/systems/account.md ------------------------
	var anon := Cloud.account_of({"id": "u9", "is_anonymous": true,
			"app_metadata": {"provider": "anonymous"}, "identities": []})
	fails += _chk(anon.uid == "u9" and anon.provider == "", "익명 계정이 게스트로 안 읽힘: %s" % [anon])
	# 익명 계정에 구글을 붙이면 app_metadata.provider 는 anonymous 로 남을 수 있다 → identities 를 본다.
	var g := Cloud.account_of({"id": "u9", "is_anonymous": false, "email": "cat@example.com",
			"app_metadata": {"provider": "anonymous"},
			"identities": [{"provider": "anonymous"}, {"provider": "google"}]})
	fails += _chk(g.provider == "google" and g.email == "cat@example.com",
			"연결된 구글 계정을 못 읽음: %s" % [g])
	var a := Cloud.account_of({"id": "u8", "app_metadata": {"provider": "apple"}, "email": null})
	fails += _chk(a.provider == "apple" and a.email == "", "애플 계정(메일 없음)을 못 읽음: %s" % [a])
	fails += _chk(Cloud.account_of("x").uid == "", "사전이 아닌 user 가 안 걸러짐")
	fails += _chk(Cloud.identity_taken({"code": 422, "error_code": "identity_already_exists"}),
			"이미 묶인 계정 오류를 못 알아봄")
	fails += _chk(Cloud.identity_taken({"error_description": "Identity is already linked to another user"}),
			"이미 묶인 계정(문구)을 못 알아봄")
	fails += _chk(not Cloud.identity_taken({"error_code": "bad_jwt"}), "다른 오류를 묶인 계정으로 봄")
	var q := Cloud.parse_params("#access_token=abc&expires_in=3600&refresh_token=r%2B1&token_type=bearer")
	fails += _chk(q.get("access_token") == "abc" and q.get("refresh_token") == "r+1"
			and q.get("expires_in") == "3600", "리디렉트 해시를 못 읽음: %s" % [q])
	var e := Cloud.parse_params("?error=server_error&error_code=identity_already_exists&error_description=Identity+is+already+linked")
	fails += _chk(Cloud.identity_taken(e), "리디렉트 오류 쿼리를 못 알아봄: %s" % [e])
	# 꺼진 Cloud(시험 실행)면 연결은 요청 없이 "off".
	fails += _chk(await Cloud.link_account("google") == "off", "꺼진 Cloud가 연결을 시도함")
	fails += _chk(Cloud.account_of({"id": "x", "is_anonymous": true}).provider == "",
			"게스트가 연결된 것으로 읽힘")

	print("ALL TESTS PASSED" if fails == 0 else "FAILED: %d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _chk(ok: bool, msg: String) -> int:
	if not ok:
		printerr("  ✗ ", msg)
	return 0 if ok else 1
