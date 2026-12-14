extends RefCounted
## 대전 트로피 점수 — 이 기기의 user://battle.cfg. AI 대전(오프라인)은 여기에만 적고, 네트워크 대전은
## 서버(Supabase `submit_match_result`)가 주인이라 서버가 정한 값을 받아 맞춘다(sync_server).
## docs/systems/battle.md 6절. class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const PATH := "user://battle.cfg"

static var _cache: ConfigFile = null
## 테스트용: 참이면 값은 바꾸되 파일에 쓰지 않는다.
static var dry := false


static func _cfg() -> ConfigFile:
	if _cache == null:
		_cache = ConfigFile.new()
		_cache.load(PATH)  # 없으면 빈 파일
	return _cache


static func _save(c: ConfigFile) -> void:
	if not dry:
		c.save(PATH)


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
	_mark_end(c, t)
	_save(c)
	return t


## 협동 판 트로피 (2026-12-09 — 대전과 함께 쓴다). 판 수·1등 수는 대전 것이라 건드리지 않는다. 바뀐 뒤 점수.
static func add(delta: int) -> int:
	var c := _cfg()
	var t := maxi(trophy() + delta, 0)
	c.set_value("battle", "trophy", t)
	c.set_value("battle", "best", maxi(best(), t))
	_mark_end(c, t)
	_save(c)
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
	_mark_end(c, maxi(t, 0))
	_save(c)


## 주 끝 트로피 (2026-12-14, battle.md 4.2절) — [week] end = 지금 세는 주(id)의 마지막 트로피.
## 주가 바뀐 뒤 roll_week() 가 돌기 전에 들어온 값(서버가 이미 한 등급 내린 값 등)은 지난주 끝 값을 덮지 않게
## id 가 이번 주일 때만 적는다. roll_week() 가 이 값으로 등급 카드와 한 등급 내리기를 정한다.
static func _mark_end(c: ConfigFile, t: int) -> void:
	if int(c.get_value("week", "id", -1)) == Ranks.week_id():
		c.set_value("week", "end", t)


## 주 끝 트로피 (없으면 지금 트로피 — 이 값을 적기 전 판으로 끝난 주).
static func week_end() -> int:
	return int(_cfg().get_value("week", "end", trophy()))


## 한 등급 내리기를 기기에 적는다 (최고 기록은 그대로). 지금보다 높아지지 않는다.
static func drop_to(t: int) -> void:
	var c := _cfg()
	c.set_value("battle", "trophy", mini(trophy(), maxi(t, 0)))
	_save(c)


# --- 주간 대전 냥이 카드 (battle_reward.gd 가 쓴다, docs/systems/battle.md 10절) ----------------
## [week] 절: id = 지금 세는 주, games = 그 주에 끝까지 친 판 수, cards = 그 주 판 보상으로 받은 카드 수,
## settled = 마지막으로 주 끝 등급 보상을 정산한 주, pending = 아직 화면에 안 보인 주 끝 보상.


static func week_get(key: String, def: Variant) -> Variant:
	return _cfg().get_value("week", key, def)


static func week_set(values: Dictionary, save := true) -> void:
	var c := _cfg()
	for k: String in values:
		c.set_value("week", k, values[k])
	if save:
		_save(c)


## 테스트·캡처용: 저장 파일을 건드리지 않고 값만 바꿔 본다.
static func debug_set(t: int) -> void:
	_cfg().set_value("battle", "trophy", t)
	_cfg().set_value("week", "end", t)  # 주 끝 값도 같이 (roll_week 가 이 값으로 등급을 본다)


## 테스트용: 파일에서 다시 읽는다.
static func reload() -> void:
	_cache = null
