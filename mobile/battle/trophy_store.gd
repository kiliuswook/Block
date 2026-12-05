extends RefCounted
## 대전 트로피 점수 — 이 기기의 user://battle.cfg. AI 대전(오프라인)은 여기에만 적고, 네트워크 대전은
## 서버(Supabase `submit_match_result`)가 주인이라 서버가 정한 값을 받아 맞춘다(sync_server).
## docs/systems/battle.md 6절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const PATH := "user://battle.cfg"

static var _cache: ConfigFile = null


static func _cfg() -> ConfigFile:
	if _cache == null:
		_cache = ConfigFile.new()
		_cache.load(PATH)  # 없으면 빈 파일
	return _cache


static func trophy() -> int:
	return int(_cfg().get_value("battle", "trophy", Rules.TROPHY_START))


static func best() -> int:
	return int(_cfg().get_value("battle", "best", trophy()))


static func games() -> int:
	return int(_cfg().get_value("battle", "games", 0))


static func wins() -> int:
	return int(_cfg().get_value("battle", "wins", 0))


## 판 결과를 적는다. 바뀐 뒤 점수를 돌려준다.
static func record(rank: int, delta: int) -> int:
	var c := _cfg()
	var t := maxi(trophy() + delta, 0)
	c.set_value("battle", "trophy", t)
	c.set_value("battle", "best", maxi(best(), t))
	c.set_value("battle", "games", games() + 1)
	if rank == 1:
		c.set_value("battle", "wins", wins() + 1)
	c.set_value("battle", "last", {"rank": rank, "delta": delta, "at": int(Time.get_unix_time_from_system())})
	c.save(PATH)
	return t


## 서버가 정한 값으로 맞춘다 (네트워크 대전 — 서버 트로피가 주인). 음수 인자는 그대로 둔다.
static func sync_server(t: int, best_v := -1, games_v := -1, wins_v := -1) -> void:
	var c := _cfg()
	c.set_value("battle", "trophy", maxi(t, 0))
	c.set_value("battle", "best", maxi(best_v if best_v >= 0 else best(), maxi(t, 0)))
	if games_v >= 0:
		c.set_value("battle", "games", games_v)
	if wins_v >= 0:
		c.set_value("battle", "wins", wins_v)
	c.save(PATH)


## 테스트·캡처용: 저장 파일을 건드리지 않고 값만 바꿔 본다.
static func debug_set(t: int) -> void:
	_cfg().set_value("battle", "trophy", t)


## 테스트용: 파일에서 다시 읽는다.
static func reload() -> void:
	_cache = null
