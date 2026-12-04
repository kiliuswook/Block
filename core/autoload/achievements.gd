extends Node
## 업적 정의·판정·보상 (docs/systems/achievements.md).
##
## 업적은 대부분 **연계**다 — 한 줄기(chain) 안에 목표가 여러 단계로 이어진다
## (게임 10판 → 50판 → 200판 …). 단계마다 보상(캔 또는 특정 냥이 카드)이 있고,
## 보상은 업적 화면에서 앞 단계부터 차례로 직접 받는다.
##
## 단계 하나가 스팀 업적 하나다 — 단계 id(`<줄기>_<목표>`, 예: `HEIGHT_50`)가 파트너 사이트의
## API Name이다. 스팀 빌드에는 게임 안 업적 화면이 없고(오버레이가 대신한다),
## 모바일은 `mobile/ui/achievements_panel.gd`가 여기 값을 읽어 그린다.
##
## 기록은 세이브에 두 벌이다:
##  · `GameState.achv` — 목표를 채운 단계 id (한 번 채우면 내려가지 않는다)
##  · `GameState.achv_claimed` — 보상을 받은 단계 id
##
## 판정은 두 갈래다:
##  · **상태형** — 세이브 값만 보면 알 수 있는 것. `check()` 하나가 전부 훑는다
##    (판 종료·뽑기·타이틀 진입·레벨업 때 호출). 소급 적용된다.
##  · **사건형**(`ev`) — 그 순간에만 알 수 있는 것. 그 지점에서 `unlock()`을 직접 부른다.

signal changed  # 단계를 채웠거나 보상을 받았다

const REPLAY_WATCH := "REPLAY_WATCH"
const CUSTOM_CAT := "CUSTOM_CAT"
const FEATURE_CAT := "FEATURE_CAT"

## 줄기 목록 — 순서가 곧 화면 순서(같은 상태끼리)다.
##  · goals: 단계별 목표 (오름차순). rewards: 단계별 보상 — {"cans": n} 또는 {"cat": 냥이 id, "n": 장수}
##  · single: 단계가 하나뿐이고 단계 id가 줄기 id 그대로다. ev: 사건형. mycat: 나만의 냥이가 숨겨져 있으면 뺀다.
## 값을 바꾸면 docs/systems/achievements.md 표와 docs/steam_setup.md ③ 표도 같이 고친다.
const CHAINS: Array[Dictionary] = [
	{"id": "PLAY", "goals": [10, 50, 200, 500, 1000, 2000],
		"rewards": [{"cat": "black", "n": 1}, {"cans": 2}, {"cat": "ninja", "n": 3}, {"cans": 5},
				{"cans": 8}, {"cans": 15}]},
	{"id": "HEIGHT", "goals": [25, 50, 100, 150, 200],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "acorn_fairy", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "CLIMB", "goals": [100, 500, 2000, 5000, 10000],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "knight", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "STAGE", "goals": [3, 5, 10, 15, 20],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "pirate", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "SCORE", "goals": [10000, 30000, 100000, 200000, 500000],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 10}]},
	{"id": "LINES", "goals": [100, 500, 2000, 5000, 10000],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "robot", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "GACHA", "goals": [10, 50, 200, 500, 1000],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "wizard", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "GOLD", "goals": [1000, 5000, 20000, 50000, 100000],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 10}]},
	{"id": "CATS", "goals": [3, 5, 10, 15, 20],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 15}]},
	{"id": "GRADE", "goals": [2, 3, 4],
		"rewards": [{"cans": 2}, {"cans": 5}, {"cans": 15}]},
	{"id": "LEVEL", "goals": [5, 10, 20, 30, 40, 50],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cat": "prince", "n": 3}, {"cans": 5},
				{"cans": 8}, {"cans": 15}]},
	{"id": "REVIVE", "goals": [1, 10, 50, 200],
		"rewards": [{"cans": 1}, {"cans": 2}, {"cans": 3}, {"cans": 5}]},
	{"id": FEATURE_CAT, "single": true, "goals": [1], "rewards": [{"cans": 1}]},
	{"id": REPLAY_WATCH, "single": true, "ev": true, "goals": [1], "rewards": [{"cans": 1}]},
	{"id": CUSTOM_CAT, "single": true, "ev": true, "mycat": true, "goals": [1],
		"rewards": [{"cans": 2}]},
]


func has(id: String) -> bool:
	return id in GameState.achv


func claimed(id: String) -> bool:
	return id in GameState.achv_claimed


## 지금 빌드에서 쓰는 줄기 — 나만의 냥이가 숨겨져 있으면 그 업적은 딸 수 없으니 뺀다.
func chains() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CHAINS:
		if bool(c.get("mycat", false)) and GameState.MYCAT_HIDDEN:
			continue
		out.append(c)
	return out


func chain(chain_id: String) -> Dictionary:
	for c in CHAINS:
		if str(c.id) == chain_id:
			return c
	return {}


func tier_count(c: Dictionary) -> int:
	return (c.goals as Array).size()


## 단계 id — 스팀 API Name. 한 단계짜리는 줄기 id 그대로, 연계는 `<줄기>_<목표>`.
func tier_id(c: Dictionary, i: int) -> String:
	if bool(c.get("single", false)):
		return str(c.id)
	return "%s_%d" % [c.id, int(c.goals[i])]


## 줄기가 세는 값 (지금). 판정과 화면이 같이 쓴다.
func value(chain_id: String) -> int:
	match chain_id:
		"PLAY":
			return GameState.games_played
		"HEIGHT":
			return GameState.best_height
		"CLIMB":
			return GameState.height_total
		"STAGE":
			return GameState.classic_level_best
		"SCORE":
			return GameState.classic_best
		"LINES":
			return GameState.lines_total
		"GACHA":
			return GameState.gacha_drawn
		"GOLD":
			return GameState.gold_earned
		"CATS":
			var n := 0
			for cat: Dictionary in GameState.design_cats():
				if GameState.cat_grade(str(cat.id)) >= 1:
					n += 1
			return n
		"GRADE":
			var best := 0
			for cat: Dictionary in GameState.design_cats():
				best = maxi(best, GameState.cat_grade(str(cat.id)))
			return best
		"LEVEL":
			return Account.level()
		"REVIVE":
			return GameState.revives
		FEATURE_CAT:
			return 1 if GameState.feature_cat != "" else 0
	return 1 if has(chain_id) else 0  # 사건형


## 단계 하나를 채운 것으로 적는다. 이미 채운 것이면 아무 일도 없다.
func unlock(id: String) -> void:
	if has(id):
		return
	GameState.achv.append(id)
	GameState.save_game()
	Platform.unlock_achievement(id)
	changed.emit()


func unlock_if(cond: bool, id: String) -> void:
	if cond:
		unlock(id)


## 세이브 값으로 판정되는 단계를 전부 훑는다. 소급 적용이라 아무 때나 불러도 된다.
func check() -> void:
	for c in chains():
		if bool(c.get("ev", false)):
			continue
		var v := value(str(c.id))
		for i in tier_count(c):
			unlock_if(v >= int(c.goals[i]), tier_id(c, i))


## 다음에 받을 단계 (0부터). 다 받았으면 단계 수.
func next_tier(c: Dictionary) -> int:
	for i in tier_count(c):
		if not claimed(tier_id(c, i)):
			return i
	return tier_count(c)


func chain_done(c: Dictionary) -> bool:
	return next_tier(c) >= tier_count(c)


## 지금 보상을 받을 수 있는가 — 다음 단계의 목표를 채웠다.
func claimable(c: Dictionary) -> bool:
	var i := next_tier(c)
	return i < tier_count(c) and has(tier_id(c, i))


func claimable_count() -> int:
	var n := 0
	for c in chains():
		for i in tier_count(c):
			var id := tier_id(c, i)
			if has(id) and not claimed(id):
				n += 1
	return n


## 전체 단계 수 / 채운 단계 수 (로비 알약·화면 머리말).
func total() -> int:
	var n := 0
	for c in chains():
		n += tier_count(c)
	return n


func done_count() -> int:
	var n := 0
	for c in chains():
		for i in tier_count(c):
			if has(tier_id(c, i)):
				n += 1
	return n


## 줄기의 다음 단계 보상을 받는다. 받은 보상을 돌려준다 (빈 사전 = 받을 것이 없다).
## 냥이 카드는 그 냥이가 이미 만렙이면 장당 캔 1개로 바꿔 준다 — {"cans": n, "from_cat": id}.
func claim(c: Dictionary, save := true) -> Dictionary:
	if not claimable(c):
		return {}
	var i := next_tier(c)
	var given := _grant(c.rewards[i])
	GameState.achv_claimed.append(tier_id(c, i))
	if save:
		GameState.save_game()
		check()  # 받은 카드로 냥이 모으기·단계 업적이 이어서 열릴 수 있다
		changed.emit()
	return given


## 받을 수 있는 보상을 전부 받는다 (여러 단계가 밀려 있으면 끝까지). 받은 보상 목록.
func claim_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var again := true
	while again:
		again = false
		for c in chains():
			while claimable(c):
				out.append(claim(c, false))
				again = true
		check()
	if not out.is_empty():
		GameState.save_game()
		changed.emit()
	return out


func _grant(reward: Dictionary) -> Dictionary:
	if reward.has("cat"):
		var cat := str(reward.cat)
		var n := int(reward.get("n", 1))
		var cards := mini(n, GameState.copies_left(cat)) if GameState.has_cat(cat) else 0
		for k in cards:
			GameState.add_copy(cat, false)
		var spill := (n - cards) * GameState.PICK_CAN_PRICE
		if spill > 0:
			GameState.add_cans(spill, false)
		if cards <= 0:
			return {"cans": spill, "from_cat": cat}
		return {"cat": cat, "n": cards, "cans": spill}
	var cans := int(reward.get("cans", 0))
	GameState.add_cans(cans, false)
	return {"cans": cans}


## 단계 전체 목록 — 스팀 등록표·개발 패널·테스트용. {"id", "chain", "goal", "ev", "reward"}
func defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in chains():
		for i in tier_count(c):
			out.append({"id": tier_id(c, i), "chain": str(c.id), "goal": int(c.goals[i]),
					"ev": bool(c.get("ev", false)), "reward": c.rewards[i]})
	return out


## 단계 하나의 진행 (지금, 목표) — 개발 패널용.
func progress(id: String) -> Vector2i:
	for d in defs():
		if str(d.id) == id:
			return Vector2i(value(str(d.chain)), int(d.goal))
	return Vector2i.ZERO
