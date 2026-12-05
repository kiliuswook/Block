extends Node
## 매칭 — 대기 화면(matching_overlay.gd)이 이 노드의 신호만 본다.
## 지금(1단계)은 오프라인: MATCH_FAKE_TIME 동안 빈자리를 하나씩 AI 로 채우는 연출만 한다.
## 실매칭(3단계)은 같은 신호를 내는 구현으로 바꾼다: Supabase `match_queue` 에 들어가 트로피
## ±100 → ±200(5초) → ±400(10초) 으로 넓혀 찾고, 20초가 지나면 빈자리를 AI 로 채운다
## (battle_rules.gd MATCH_*, docs/systems/battle.md 5절). class_name 없음 — preload.

const Rules := preload("res://mobile/battle/battle_rules.gd")
const Store := preload("res://mobile/battle/trophy_store.gd")

## 자리 i 가 찼다 (0 = 나). p = {"id", "nick", "cat", "trophy", "ai", "me"}
signal slot_filled(i: int, p: Dictionary)
## 네 자리가 다 찼다 — battle_main 이 받는 판 설정 {"seed", "players"}
signal matched(setup: Dictionary)

var waited := 0.0
var searching := false
var _setup := {}
var _next := 1
var _step := 0.0


func start(fake_time := Rules.MATCH_FAKE_TIME) -> void:
	_setup = offline_setup(Store.trophy())
	waited = 0.0
	_next = 1
	_step = fake_time / float(Rules.PLAYERS - 1)
	searching = true
	slot_filled.emit(0, _setup.players[0])


func cancel() -> void:
	searching = false


func _process(delta: float) -> void:
	if not searching:
		return
	waited += delta
	while searching and _next < Rules.PLAYERS and waited >= _step * _next:
		slot_filled.emit(_next, _setup.players[_next])
		_next += 1
	if _next >= Rules.PLAYERS and waited >= _step * (Rules.PLAYERS - 1) + 0.35:
		searching = false
		matched.emit(_setup)


## 나 + AI 셋. AI 트로피는 내 점수 둘레(±120), 냥이는 출시된 디자인 냥이 중에서.
static func offline_setup(my_trophy: int, seed_value := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var players: Array = [{"id": GameState.player_id if GameState.player_id != "" else "me",
			"nick": GameState.nickname, "cat": GameState.selected_cat, "trophy": my_trophy,
			"ai": false, "me": true}]
	var cats: Array = []
	for c: Dictionary in GameState.design_cats():
		if str(c.id) != GameState.selected_cat:
			cats.append(str(c.id))
	for i in range(1, Rules.PLAYERS):
		var cat := "cream" if cats.is_empty() else str(cats.pop_at(rng.randi_range(0, cats.size() - 1)))
		players.append({"id": "ai%d" % i,
				"nick": TranslationServer.translate("BATTLE_AI_NICK").format({"n": rng.randi_range(10, 99)}),
				"cat": cat, "trophy": maxi(my_trophy + rng.randi_range(-120, 120), 0), "ai": true,
				"me": false, "skill_jitter": rng.randf_range(-0.08, 0.08)})
	var sd := seed_value if seed_value >= 0 else rng.randi_range(1, 1 << 30)
	return {"seed": sd, "players": players}
