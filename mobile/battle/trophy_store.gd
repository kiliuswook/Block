extends RefCounted
## 대전 트로피 점수 — 지금은 이 기기에만 저장한다(user://battle.cfg). 서버 저장(Supabase
## `submit_match_result`)이 붙으면 서버 값이 주인이 되고 이 파일은 마지막으로 받은 값을 들고 있는다.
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


## 테스트·캡처용: 저장 파일을 건드리지 않고 값만 바꿔 본다.
static func debug_set(t: int) -> void:
	_cfg().set_value("battle", "trophy", t)


## 테스트용: 파일에서 다시 읽는다.
static func reload() -> void:
	_cache = null
