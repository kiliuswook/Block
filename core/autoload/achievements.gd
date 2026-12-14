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
##    또는 {"energy": n} 행동력 (2026-12-14 원더 "업적 등 초반 자잘한 보상으로 행동력" — 예전 캔 1개 자리를 모두 행동력 10으로)
##  · single: 단계가 하나뿐이고 단계 id가 줄기 id 그대로다. ev: 사건형. mycat: 나만의 냥이가 숨겨져 있으면 뺀다.
## 값을 바꾸면 docs/systems/achievements.md 표와 docs/steam_setup.md ③ 표도 같이 고친다.
const CHAINS: Array[Dictionary] = [
	{"id": "PLAY", "goals": [10, 50, 200, 500, 1000, 2000],
		"rewards": [{"cat": "black", "n": 1}, {"cans": 2}, {"cat": "ninja", "n": 3}, {"cans": 5},
				{"cans": 8}, {"cans": 15}]},
	{"id": "HEIGHT", "goals": [25, 50, 100, 150, 200],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "acorn_fairy", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "CLIMB", "goals": [100, 500, 2000, 5000, 10000],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "knight", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "STAGE", "goals": [3, 5, 10, 15, 20],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "pirate", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "SCORE", "goals": [10000, 30000, 100000, 200000, 500000],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 10}]},
	{"id": "LINES", "goals": [100, 500, 2000, 5000, 10000],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "robot", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "GACHA", "goals": [10, 50, 200, 500, 1000],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "wizard", "n": 3}, {"cans": 5},
				{"cans": 10}]},
	{"id": "GOLD", "goals": [1000, 5000, 20000, 50000, 100000],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 10}]},
	{"id": "CATS", "goals": [3, 5, 10, 15, 20],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cans": 3}, {"cans": 5}, {"cans": 15}]},
	{"id": "GRADE", "goals": [2, 3, 4],
		"rewards": [{"cans": 2}, {"cans": 5}, {"cans": 15}]},
	{"id": "LEVEL", "goals": [5, 10, 20, 30, 40, 50],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cat": "prince", "n": 3}, {"cans": 5},
				{"cans": 8}, {"cans": 15}]},
	{"id": "REVIVE", "goals": [1, 10, 50, 200],
		"rewards": [{"energy": 10}, {"cans": 2}, {"cans": 3}, {"cans": 5}]},
	{"id": FEATURE_CAT, "single": true, "goals": [1], "rewards": [{"energy": 10}]},
	{"id": REPLAY_WATCH, "single": true, "ev": true, "goals": [1], "rewards": [{"energy": 10}]},
	{"id": CUSTOM_CAT, "single": true, "ev": true, "mycat": true, "goals": [1],
		"rewards": [{"cans": 2}]},
]


## 업적 트로피 (2026-12-08 원더: 업적으로 얻는 뽐내기용 트로피 10개, 얻기 어렵게) — docs/systems/achievements.md 7절.
## 보상(캔·카드)은 없고, 프로필에 3개까지 걸어 다른 유저에게 보인다(GameState.trophy_shown · 서버 profiles).
## 조건은 Claude 가 잡은 값: 줄기의 마지막 단계를 채우면(tier) 얻는다. MASTER 는 모든 업적 단계를 채우면.
## 그림: shared/assets/ui/trophy/tr_<key>.png (힉스필드, art_src/trophies_hf_20261208).
## 대전 "트로피"(점수)와 헷갈리지 않게 화면에서는 늘 "업적 트로피"라고 부른다.
const TROPHIES: Array[Dictionary] = [
	{"id": "TR_PLAY", "key": "play", "chain": "PLAY", "tier": "PLAY_2000"},
	{"id": "TR_HEIGHT", "key": "height", "chain": "HEIGHT", "tier": "HEIGHT_200"},
	{"id": "TR_CLIMB", "key": "climb", "chain": "CLIMB", "tier": "CLIMB_10000"},
	{"id": "TR_STAGE", "key": "stage", "chain": "STAGE", "tier": "STAGE_20"},
	{"id": "TR_SCORE", "key": "score", "chain": "SCORE", "tier": "SCORE_500000"},
	{"id": "TR_LINES", "key": "lines", "chain": "LINES", "tier": "LINES_10000"},
	{"id": "TR_CATS", "key": "cats", "chain": "CATS", "tier": "CATS_20"},
	{"id": "TR_GRADE", "key": "grade", "chain": "GRADE", "tier": "GRADE_4"},
	{"id": "TR_LEVEL", "key": "level", "chain": "LEVEL", "tier": "LEVEL_50"},
	{"id": "TR_MASTER", "key": "master", "chain": "", "tier": ""},
]
const TROPHY_SLOTS := 3

## 혼자 하는 판(스테이지 · 무한의 계단)에서만 오르는 줄기 — 모바일은 2026-12-09 원더 지시로 두 모드를 뺐으므로
## 화면·판정·트로피에서 함께 뺀다(이미 채운 단계·받은 보상은 세이브에 그대로 남는다). PC 는 그대로.
const SOLO_CHAINS: Array[String] = ["HEIGHT", "CLIMB", "STAGE", "SCORE", "LINES", "REVIVE"]


## 이 빌드에 혼자 하는 판이 없나 (모바일 플랫폼).
func solo_off() -> bool:
	return Platform.impl != null and Platform.impl.platform_name() == "mobile"


## 이 빌드에서 쓰는 트로피 — 빠진 줄기의 트로피는 뺀다.
func trophies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in TROPHIES:
		if solo_off() and str(t.chain) in SOLO_CHAINS:
			continue
		out.append(t)
	return out


func trophy(id: String) -> Dictionary:
	for t in TROPHIES:
		if str(t.id) == id:
			return t
	return {}


## 트로피를 얻었나 — 세이브의 업적 기록(achv)만 본다(소급, 게임 초기화로 사라지지 않는다).
func trophy_has(id: String) -> bool:
	var t := trophy(id)
	if t.is_empty():
		return false
	if str(t.id) == "TR_MASTER":
		return done_count() >= total()
	return has(str(t.tier))


func trophy_owned() -> Array[String]:
	var out: Array[String] = []
	for t in trophies():
		if trophy_has(str(t.id)):
			out.append(str(t.id))
	return out


## 트로피 진행 (지금, 목표) — 상세 창의 막대. MASTER 는 채운 업적 단계 수 / 전체.
func trophy_progress(id: String) -> Vector2i:
	var t := trophy(id)
	if t.is_empty():
		return Vector2i.ZERO
	if str(t.id) == "TR_MASTER":
		return Vector2i(done_count(), total())
	var c := chain(str(t.chain))
	var goal := int((c.goals as Array).back()) if not c.is_empty() else 1
	if has(str(t.tier)):  # 얻은 트로피는 늘 가득 (기록이 나중에 줄어도)
		return Vector2i(goal, goal)
	return Vector2i(mini(value(str(t.chain)), goal), goal)


## 프로필 칸 slot(0~2)에 트로피를 건다 ("" = 비우기). 다른 칸에 같은 것이 있으면 그 칸은 비운다.
## 얻지 않은 트로피는 걸 수 없다. 저장(→ 클라우드가 프로필도 올린다)까지.
signal shown_changed


func set_shown(slot: int, id: String) -> void:
	if slot < 0 or slot >= TROPHY_SLOTS:
		return
	if id != "" and not trophy_has(id):
		return
	var arr: Array = GameState.trophy_shown
	while arr.size() < TROPHY_SLOTS:
		arr.append("")
	for i in TROPHY_SLOTS:
		if i != slot and str(arr[i]) == id and id != "":
			arr[i] = ""
	arr[slot] = id
	GameState.trophy_shown = arr
	GameState.save_game()
	shown_changed.emit()


## 프로필에 보일 3칸 — 얻은 것만(세이브를 손대 남의 트로피를 걸 수 없게 화면에서도 거른다).
func shown() -> Array[String]:
	var out: Array[String] = []
	for i in TROPHY_SLOTS:
		var id := str(GameState.trophy_shown[i]) if i < GameState.trophy_shown.size() else ""
		out.append(id if trophy_has(id) else "")
	return out


## 그림 경로 (UiKit.draw_tex 이름 — shared/assets/ui/ 아래).
static func trophy_tex(id: String) -> String:
	return "trophy/tr_%s.png" % id.trim_prefix("TR_").to_lower()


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
		if solo_off() and str(c.id) in SOLO_CHAINS:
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
	if reward.has("energy"):
		Bm.add_energy(int(reward.energy), false)
		return {"energy": int(reward.energy)}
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
