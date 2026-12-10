extends RefCounted
## 협동 모드 규칙 값 — docs/systems/coop.md.
## 원더가 정한 것: 모두 같은 우물에서 함께 버틴다 · 부활 2번(3초 뒤) · 완전히 쓰러지면 꼴찌부터 순위 ·
## 마지막 1마리가 남으면 끝 · 순위별 트로피 · 보상은 대전과 같다(2026-12-09).
## 숫자는 모두 Claude 가 잡은 제안값(2026-12-09)이다 — 원더가 바꾸면 여기만 고친다.

const PLAYERS := 4  # 한 판 인원 (빈자리는 AI 동료)
## 2026-12-09 원더 "부활은 2번만 가능 (3초 후 부활) · 완전히 사망하면 마지막 순위 · 마지막 1명이 남으면 현재 기록으로 끝"
const REVIVE_TIME := 3.0  # 쓰러진 뒤 부활까지 (초)
const MAX_REVIVES := 2  # 한 판에 부활할 수 있는 횟수 — 그다음 쓰러지면 탈락(그때 남은 인원이 내 순위)
const INVULN_TIME := 2.0  # 부활 직후 무적 (초) — 용암·깔림에 쓰러지지 않는다
const REVIVE_POP := -520.0  # 부활할 때 위로 살짝 튀어 오르는 속도 (px/s)
const COUNTDOWN := 3.0  # 시작 전 3·2·1

## 보상은 대전과 같다 — 판 순위별 이번 주 대전 냥이 카드(battle_reward.gd award_match, 2026-12-09 원더).
## 예전 팀 층수별 골드·캔(하루 5판)은 없앴다. 경험치는 판마다.
const SAVE_PATH := "user://coop.cfg"

## 트로피 — 대전과 같은 트로피, 순위도 하나 (2026-12-09 원더 "협동모드에서도 트로피 점수 개념으로 … 순위별 트로피
## 보상"). 판 순위(탈락 순서)로 대전과 같은 식을 쓴다: BattleRules.trophy_delta(mine, place, opp) — 1~4위
## 기본 [+30, +10, −10, −25] + 보정, AI 동료 몫 절반, 브론즈 감점 절반. 서버 coop_delta() 와 같아야 한다
## (server/supabase/ops/multi_rank.sql — 1단계 동료는 모두 AI 라 서버는 opp = 내 트로피 AI 셋으로 계산).
const BattleRules := preload("res://mobile/battle/battle_rules.gd")


## 협동 한 판 트로피 증감 (mine = 판 전 트로피, place = 판 순위 1~4, opp = 동료들의 [트로피, AI인가]).
## opp 가 비면 1단계 기본 — 내 트로피의 AI 동료 셋.
static func trophy_delta(mine: int, place: int, opp: Array = []) -> int:
	if opp.is_empty():
		for i in PLAYERS - 1:
			opp.append([mine, true])
	return BattleRules.trophy_delta(mine, place, opp)


## 판 순위 — 탈락한 자리는 탈락할 때 정해진 순위(out_place[seat]), 끝까지 남은 자리끼리는
## 판 동안 가장 높이 오른 순(같으면 덜 쓰러진 쪽, 그것도 같으면 내가 앞).
static func final_place(out_place: Dictionary, peaks: Array, downs: Array, seat: int) -> int:
	if out_place.has(seat):
		return int(out_place[seat])
	var place := 1
	var mp := int(peaks[seat])
	for i in peaks.size():
		if i == seat or out_place.has(i):
			continue
		var p := int(peaks[i])
		if p > mp or (p == mp and int(downs[i]) < int(downs[seat])):
			place += 1
	return place


## 내 협동 최고 기록 (층).
static func best() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("record", "best", 0))


## 기록을 적는다. 새 기록이면 참.
static func note_best(floors: int) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var old := int(cfg.get_value("record", "best", 0))
	cfg.set_value("record", "runs", int(cfg.get_value("record", "runs", 0)) + 1)
	var record := floors > old
	if record:
		cfg.set_value("record", "best", floors)
	cfg.save(SAVE_PATH)
	return record


## 혼자(오프라인) 판 설정 — 나 + AI 동료 셋. players[i] = {nick, cat, ai, me}.
static func offline_setup(seed_value := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var players: Array = [{"nick": GameState.nickname, "cat": GameState.selected_cat,
			"ai": false, "me": true}]
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if str(c.id) != GameState.selected_cat:
			pool.append(str(c.id))
	for i in range(1, PLAYERS):
		var cat := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		players.append({"nick": TranslationServer.translate("BATTLE_AI_NICK").format(
				{"n": rng.randi_range(10, 99)}), "cat": cat, "ai": true, "me": false})
	return {"seed": seed_value if seed_value >= 0 else rng.randi_range(1, 1 << 30), "players": players}


## 온라인 협동 판 규칙 버전 (2026-12-10) — 매칭 줄(coop_queue_join p_ver)과 연결 인사("hi")에 실린다.
## 같은 버전끼리만 한 판에 잡힌다. 판 동기화 메시지·규칙을 바꾸면 올린다.
## 2 = 2026-12-10 판 평균 트로피로 난이도 앞당김(모두 같은 앞당김을 써야 한다).
const PROTO := 2


## 서버 판 정보 → 협동 판 설정 (2026-12-10). **자리 순서 그대로** — 사람은 서버가 준 자리 0..h-1, 빈자리는 그 뒤
## AI(이름·냥이는 판 씨앗으로 정해 모두가 같다). 판 동기화가 자리 번호로 냥이를 맞추므로 모두가 같은 순서여야 한다.
## info = {"match", "seed", "seat", "ids", "names", "cats", "trophies", "ai"}
static func online_setup(info: Dictionary) -> Dictionary:
	var seat := int(info.get("seat", 0))
	var ids: Array = Array(info.get("ids", []))
	var names: Array = Array(info.get("names", []))
	var cats: Array = Array(info.get("cats", []))
	var trs: Array = Array(info.get("trophies", []))
	var sd := int(info.get("seed", 1))
	var players: Array = []
	var taken: Array = []
	for s in ids.size():
		var c := str(cats[s]) if s < cats.size() else "cream"
		if s == seat:
			c = GameState.selected_cat
		elif not GameState.has_cat(c):
			c = "cream"
		taken.append(c)
		var nick := str(names[s]) if s < names.size() else ""
		if s == seat:
			nick = GameState.nickname
		players.append({"id": str(ids[s]), "nick": nick, "cat": c,
				"trophy": int(trs[s]) if s < trs.size() else 1000, "ai": false, "me": s == seat})
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7919 + 23
	var pool: Array = []
	for c: Dictionary in GameState.design_cats():
		if not (str(c.id) in taken):
			pool.append(str(c.id))
	var ai_t: Array = Array(info.get("ai", []))
	for k in range(ids.size(), PLAYERS):
		var c := "cream" if pool.is_empty() else str(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var t := int(ai_t[k - ids.size()]) if k - ids.size() < ai_t.size() else 1000
		players.append({"id": "ai%d" % k, "nick": TranslationServer.translate("BATTLE_AI_NICK").format(
				{"n": rng.randi_range(10, 99)}), "cat": c, "trophy": t, "ai": true, "me": false})
	return {"seed": sd, "players": players,
			"net": {"match": str(info.get("match", "")), "seat": seat, "ids": ids}}
