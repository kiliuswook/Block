extends RefCounted
## 싱글 무한모드 최고 층수와 순위 — docs/systems/solo_endless.md 2절.
## 기기 기록은 시즌 기록(GameState.season) 안 "single" 칸이라 클라우드 세이브·시즌 초기화를 그대로 따라간다.
## 서버는 scores 표의 mode = 'single', 시즌 보드(week_id = -1) 하나뿐이다. **주간 보드에는 올리지 않는다** —
## 주간 보드는 settle_week() 가 골드·캔 상금을 주므로 "소량 보상" 이 깨진다.
## class_name 없음 — preload.

const RankCache := preload("res://mobile/battle/rank_cache.gd")
const MODE := "single"
const SENT := "single_sent"  # 서버가 받은 값 — 못 올렸으면 다음에 로비·순위 창을 열 때 다시

static var _busy := false


static func best() -> int:
	return GameState.season_value(MODE)


## 판 기록을 적는다. 새 기록이면 참.
static func note(floors: int) -> bool:
	return GameState.record_season(MODE, floors)


static func available() -> bool:
	return Ranks.online() and Ranks.backend() == Ranks.Backend.SERVER


static func submit() -> void:
	if _busy or best() <= 0 or not available():
		return
	_busy = true
	await Ranks._sync_season()  # 서버 시즌이 넘어갔으면 예전 기록을 비운 뒤 올린다
	var v := best()
	if v > 0 and GameState.season_value(SENT) < v:
		if await Cloud.submit_score(MODE, Cloud.ALL_TIME, v):
			GameState.record_season(SENT, v)
	_busy = false


## 상위 top 명 + 내 위아래 near 명: {"total", "me": {rank, floors}, "rows": [{rank,id,name,cat,floors}]} · 실패면 {}.
static func board(top: int, near: int) -> Dictionary:
	if not available():
		return {}
	await submit()
	# 1분 안에 다시 열고 내 최고 층수가 그대로면 받아 둔 결과를 쓴다 (rank_cache.gd)
	var key := [Ranks.my_id(), best(), top, near]
	var kept := RankCache.take("single", key)
	if not kept.is_empty():
		return kept
	var d := await Cloud.fetch_solo_board(top, near)
	RankCache.keep("single", key, d)
	return d
