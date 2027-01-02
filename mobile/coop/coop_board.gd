extends EscapeBoard

signal clear_reward(lines: int, chain: int)
var use_reward_hud := false

func _clear_floor_gain(cleared: int) -> void:
	super(cleared)
	clear_reward.emit(cleared, combo)

# Portrait owns the line/chain text. Keep other banners and landscape intact.
func _draw_banner(w: float, top: float) -> void:
	if use_reward_hud and (banner_key.is_empty() or banner_key.begins_with("FX_LINE_")):
		return
	super(w, top)

func _draw_floor_pop(w: float, top: float) -> void:
	if not use_reward_hud:
		super(w, top)

const AscentView := preload("res://mobile/coop/worlds/ascent.gd")
var ascent_view: AscentView

## The ascent shader paints the rim, so suppress the legacy stroke.
const ASCENT_WELL := {"grid": Color(1, 1, 1, 0.055), "rim": Color.TRANSPARENT}

func _well_skin() -> Dictionary:
	if ascent_view != null and ascent_view.visible:
		return ASCENT_WELL
	return super()

var _jelly_tide := preload("res://mobile/coop/worlds/jelly_tide.gd").new()

func _draw_lava(w: float) -> void:
	if ascent_view == null or not ascent_view.visible:
		super(w)
		return
	var bottom := _view_bottom_y()
	if lava_y > bottom + 1.2 * CELL:
		return
	var top := _view_top_y()
	var uv := clampf((lava_y - top) / maxf(bottom - top, 1.0), 0.0, 1.0)
	var row := AscentView.Route.row_at(ascent_view.rise, uv)
	_jelly_tide.paint(self, w, lava_y, row, lava_phase)

# Keep the off-screen gauge. Once the surface enters the well, signal only the last two cells.
func _draw_lava_gauge(w: float) -> void:
	var bottom := _view_bottom_y()
	if lava_y > bottom or me == null:
		super(w)
		return
	var gap := (lava_y - me.rect().end.y) / CELL
	if gap > 2.0 or gap < 0.0 or not me.alive:
		return
	var pulse := 0.5 + 0.5 * sin(lava_phase * 10.0)
	var heat := 1.0 - smoothstep(0.2, 2.0, gap)
	for x in [0.0, w]:
		var rim := Vector2(x, lava_y)
		for i in 5:
			var length := CELL * (1.25 + 0.12 * i)
			draw_line(rim, rim - Vector2(0, length), Color(1, 0.32, 0.15, (0.1 + 0.08 * pulse) * heat), 12 + 12 * i, true)
		draw_circle(rim, 7, Color(1, 0.9, 0.6, 0.7 + 0.3 * pulse))
	var pos := Vector2(w * 0.5, bottom - 35)
	var ink := Color("ffdf91") if gap > 1.0 else Color("fff4dc")
	var near_badge := jelly_hazards != null
	if near_badge:
		draw_set_transform(pos - Vector2(0, 8), 0, Vector2.ONE * 1.26)
		pos = Vector2.ZERO
		ink = Color("fff7c2") if gap > 1.0 else Color.WHITE
		draw_line(Vector2(-19, 0), Vector2(19, 0), Color("141830"), 52, true)
		for offset in [-19, 19]:
			draw_circle(Vector2(offset, 0), 26, Color("141830"))
	for radius in [22.5, 19.5]:
		var color := ink if radius > 20 else Color("861f18")
		draw_line(pos - Vector2(19, 0), pos + Vector2(19, 0), color, radius * 2.0, true)
		for offset in [-19, 19]:
			draw_circle(pos + Vector2(offset, 0), radius, color)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-26, -7), pos + Vector2(-7, -7), pos + Vector2(-16, 9)]), ink)
	draw_string(ThemeDB.fallback_font, pos + Vector2(3, 10), str(maxi(1, ceili(gap))), HORIZONTAL_ALIGNMENT_LEFT, -1, 31 if near_badge else 28, ink)
	if near_badge:
		draw_set_transform(Vector2.ZERO)


func _draw_pit_background(w: float, h: float, top: float) -> void:
	if ascent_view == null or not ascent_view.visible:
		super(w, h, top)

## 협동 판 — 한 무한의 계단 우물에 냥이 여럿 (docs/systems/coop.md).
## 판(블록·용암·폭탄)은 혼자 하는 무한과 같다. 다른 점:
##  - 냥이가 여럿이다(cats, 자리 순서). 내 냥이는 원래의 $Player 다(스크립트만 coop_cat.gd).
##  - 판의 기준은 "선두"(살아 있는 냥이 중 가장 높은 냥이)다 — 블록이 나오는 줄, 화면 위 넘침,
##    용암이 따라붙는 거리, 층수 기록. 카메라만 내 냥이(쓰러졌으면 보는 동료)를 따라간다.
##  - 쓰러지면 그 냥이는 탈락하고 그때 남은 인원이 그 냥이의 순위다(out_place). 탈락하지 않은 냥이가 1마리만
##    남거나, 살아 있는 냥이가 0이 되는 순간 판이 끝난다(EventBus.game_over). (2026-12-09 원더 · 2026-12-11 부활 없앰 —
##    MAX_REVIVES 가 1 이상이면 예전처럼 REVIVE_TIME 뒤 선두 곁에서 부활한다)
##  - 판 전체가 한꺼번에 끝나면(블록 아웃·넘침) 그때 남은 냥이는 탈락 순위를 받지 않는다 — 높이 오른 순(final_place).
##  - 뿌요뿌요식 방해 막대(2026-12-11 원더): 대전과 같은 막대가 이 우물에 한 번씩 떨어진다 — 아래 "방해 막대" 절.
## 판 코드(escape_board)는 player 하나만 다루므로, 냥이마다 따로 봐야 하는 판정
## (깔림·격자에 묻힘·용암)은 player 를 그 냥이로 잠깐 바꿔 끼워 원래 함수를 그대로 돌린다(_swap).

const CoopRules := preload("res://mobile/coop/coop_rules.gd")
const CAT := preload("res://mobile/coop/coop_cat.gd")

signal cat_down(seat: int)
signal cat_up(seat: int)
## 온라인 판에서 따라가는 기기의 내 냥이가 판을 건드렸다 (블록 깨기·밀기) — coop_online 이 방장에게 보낸다.
signal net_request(e: Dictionary)

## 온라인 판 역할 (2026-12-10, docs/systems/coop.md 6절): 0 혼자(오프라인) · 1 방장(판을 굴리고 기록을 보낸다) ·
## 2 따라감(판은 꼭두각시 — 방장 기록을 받아 그리고, 내 냥이 몸만 여기서 움직인다).
const NET_OFF := 0
const NET_HOST := 1
const NET_FOLLOW := 2
var net_role := NET_OFF

var cats: Array = []  # 자리 순서 (coop_cat)
var me: Player  # 내 냥이 ($Player) — player 는 판정 동안 다른 냥이로 바뀔 수 있다
var watch := -1  # 내가 쓰러졌을 때 보는 동료 자리 (-1 = 선두)
var downs := 0  # 이 판에서 쓰러진 횟수 (모두 합)
var revives: Array = []  # 자리마다 남은 부활 횟수
var out_place := {}  # 탈락한 자리 → 판 순위 (먼저 탈락할수록 아래)
var trace := false  # 시험: 쓰러질 때마다 한 줄 찍는다
var _swap := 0  # >0 = 지금 player 가 판정 대상 냥이로 바뀌어 있다
var _top_force := NAN  # 폭탄 예고를 선두 화면 위에서 떨어뜨릴 때 쓴다
var _wipe := false  # 판 전체 쓰러짐 처리 중 — 탈락 순위를 매기지 않는다
## 쓰러진 까닭 (시험·AI 시뮬레이션용, coop_ai.md): 자리 → crush·lava·jam·bomb·bolt·fire·spike·wipe.
## 쓰러뜨리는 쪽이 _kill_cat 바로 앞에 kill_why 를 적는다(안 적으면 crush = 떨어지는 블록에 깔림).
var down_why := {}
var kill_why := ""
var ai_skills: Array = []  # 자리마다 AI 실력 (set_ai_skill)
var ai_seed := 0
var ai_saved := 0  # 이 판에 AI 가 버틴 횟수 (시험)


## 싱글 무한모드 — 쉽게 시작해 오른 층만큼 빨라진다 (docs/systems/solo_endless.md). 판을 열기 전에 coop_main 이 부른다.
const SoloRules := preload("res://mobile/coop/solo_rules.gd")
var jam_on := true
var solo := false
const SPIKE_CELL := HAZARDS.SPIKE
var solo_n := 0  # 지금까지 낸 방해 요소 수
var solo_t := 0.0  # 다음 방해 요소까지 (초)
const JellyHazards := preload("res://mobile/coop/jelly_hazards.gd")

func _set_mobile_fx(enabled: bool) -> void:
	shard_budget = 56 if enabled else 0
	if enabled and not is_in_group(&"mobile_play_fx"):
		add_to_group(&"mobile_play_fx")
	elif not enabled and is_in_group(&"mobile_play_fx"):
		remove_from_group(&"mobile_play_fx")


func set_solo() -> void:
	_set_mobile_fx(true)
	jelly_hazards = JellyHazards.new()
	solo = true
	_enable_weapon_layers()
	haz_manual = true
	jam_on = false
	no_ore = true
	low_cols = true
	lava_curve_m = SoloRules.LAVA
	_solo_pace()


## 블록 간격·낙하는 시간이 아니라 오른 층으로 정한다.
func _solo_pace() -> void:
	fixed_gap = SoloRules.at(SoloRules.GAP, best_height)
	fixed_fall = SoloRules.at(SoloRules.FALL, best_height)


## 판을 열기 전에 자리를 깐다. players[i] = {nick, cat, ai, me}.
func setup_team(players: Array) -> void:
	jelly_hazards = JellyHazards.new() if players.size() == 4 or solo else null
	_set_mobile_fx(jelly_hazards != null)
	for c in cats:
		if c != player and is_instance_valid(c):
			c.queue_free()
	cats.clear()
	me = player
	var my_seat := 0
	for i in players.size():
		if bool((players[i] as Dictionary).get("me", false)):
			my_seat = i
	for i in players.size():
		var p: Dictionary = players[i]
		var c: Player
		if i == my_seat:
			c = player
		else:
			c = CAT.new()
			c.name = "Mate%d" % i
			add_child(c)
			move_child(c, player.get_index())  # 동료는 내 냥이 뒤에 그린다
		c.set("seat", i)
		c.set("nick", str(p.get("nick", "")))
		c.set("mine", i == my_seat)
		c.set("ai", bool(p.get("ai", false)))
		c.skin_override = str(p.get("cat", "")) if i != my_seat else ""
		# 든 장비 (2026-12-14) — 판 설정의 "gear". AI 인데 없으면(예전 설정·시험) 이름으로 정한다(Weapons.bot_gear).
		var gear: Variant = p.get("gear")
		if gear == null and bool(p.get("ai", false)):
			gear = CoopRules.bot_gear("%s/%d" % [str(p.get("nick", "")), i], int(p.get("trophy", 1000)))
		var g: Array = Weapons.parse_gear(gear)
		c.set("gear_id", g[0])
		c.set("gear_lv", g[1])
		cats.append(c)
	if jelly_hazards != null:
		_enable_weapon_layers()


func _enable_weapon_layers() -> void:
	for c in cats:
		c.enable_tool_layer()
	if _shots == null:
		_shots = Node2D.new()
		_shots.z_index = 1
		add_child(_shots)
		# Each held tool is +2 relative to its cat. Keep warnings above both groups.
		if not solo and cats.size() == 4:
			me.z_index = 3
			_shots.draw.connect(_paint_weapon_fx.bind(_shots, FX_FRONT, _other_fx))
			_local_shots = Node2D.new()
			_local_shots.z_index = 4
			add_child(_local_shots)
			_local_shots.draw.connect(_paint_weapon_fx.bind(_local_shots, FX_FRONT, _mine_fx))
		else:
			_shots.draw.connect(_paint_weapon_fx.bind(_shots, FX_FRONT))
		_timers = Node2D.new()
		_timers.z_index = 6 if _local_shots else 3
		add_child(_timers)
		_timers.draw.connect(_paint_timers)


## AI 실력 (coop_ai.md) — coop_main 이 판 평균 트로피로 부른다. players[i].skill 이 있으면 그 값(시험).
## 모든 기기가 같은 씨앗으로 같은 값을 낸다(방장이 바뀌어도 AI 가 같게 움직인다).
func set_ai_skill(avg_trophy: float, seed_value: int, players: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 131 + 7
	var base := CoopRules.ai_skill(avg_trophy)
	ai_skills.clear()
	for i in cats.size():
		var s := clampf(base + rng.randf_range(-CoopRules.AI_SPREAD, CoopRules.AI_SPREAD), 0.0, 1.0)
		if i < players.size() and (players[i] as Dictionary).has("skill"):
			s = float(players[i].skill)
		ai_skills.append(s)
		cats[i].set("skill", s)
	ai_seed = seed_value


## 버팀 — 실력 높은 AI 가 쓰러질 일을 한 번 넘긴다 (CoopRules.AI_SAVES_*). 깔렸으면 비켜 세운다.
func _ai_save(c: Player) -> bool:
	if _wipe or not bool(c.get("ai")):
		return false
	if float(c.get("shield")) > 0.0:
		return true
	if int(c.get("saves")) <= 0:
		return false
	c.set("saves", int(c.get("saves")) - 1)
	c.set("shield", CoopRules.AI_SHIELD)
	as_cat(c, func() -> Variant: return _shove_player_out_of_grid())
	c.velocity.y = minf(c.velocity.y, CoopRules.REVIVE_POP * 0.6)
	ai_saved += 1
	kill_why = ""
	return true


func start_game() -> void:
	treats = preload("res://mobile/coop/fish_ice.gd").new() if solo else null
	_setup_match_audio()
	if ascent_view != null:
		ascent_view.reset_height()
	downs = 0
	down_why = {}
	ai_saved = 0
	var srng := RandomNumberGenerator.new()
	srng.seed = ai_seed * 977 + 3
	for c: Player in cats:
		c.set("saves", CoopRules.ai_saves(float(c.get("skill")), srng))
		c.set("shield", 0.0)
	watch = -1
	_wipe = false
	out_place.clear()
	_jam_reset()
	revives.clear()
	for i in cats.size():
		revives.append(CoopRules.MAX_REVIVES)
	super()
	var base := _spawn_point()
	var n := cats.size()
	for i in n:
		var c: Player = cats[i]
		# 출발 바닥 위에 고르게 벌려 세운다 (가운데 자리는 내 냥이 몫)
		var x := (float(i) + 0.5) / float(n) * COLS * CELL
		if c == me:
			x = base.x
		c.respawn(Vector2(x, base.y))
		c.visible = true
		c.set("invuln", 0.0)
		c.set("revive_left", 0.0)
		c.set("out", false)


## 탈락하지 않은 냥이 수 (쓰러져 부활을 기다리는 냥이 포함).
func standing_count() -> int:
	return cats.size() - out_place.size()


## 기록(리플레이)은 남기지 않는다 — 협동 판은 냥이가 여럿이라 혼자 판 기록 틀에 맞지 않는다.
func _record_best() -> int:
	return CoopRules.best()


## 우물 속 최고 층 점선 — 협동 판은 층수를 보이지 않는다 (원더 2026-12-11, docs/systems/mobile_layout.md 2.1절).
func _draw_record_line(_w: float) -> void:
	pass


func _rec_begin() -> void:
	if net_role == NET_HOST:
		super()  # 온라인 방장: 판 기록이 곧 동료에게 보내는 판 흐름이다 (coop_online._stream)
		return
	var was := puppet
	puppet = true
	super()
	puppet = was


# --- 냥이들 ----------------------------------------------------------------


func alive_count() -> int:
	var n := 0
	for c: Player in cats:
		if c.alive:
			n += 1
	return n


## 선두 — 살아 있는 냥이 중 가장 높은(발이 위인) 냥이. 모두 쓰러졌으면 null.
func leader() -> Player:
	var best: Player = null
	for c: Player in cats:
		if c.alive and (best == null or c.position.y < best.position.y):
			best = c
	return best


## 카메라가 따라갈 냥이: 내가 살아 있으면 나, 아니면 보는 동료(없으면 선두).
func view_cat() -> Player:
	if me != null and me.alive:
		return me
	if watch >= 0 and watch < cats.size() and (cats[watch] as Player).alive:
		return cats[watch]
	var lead := leader()
	return lead if lead != null else me


## 쓰러진 냥이를 그 자리에서 뺀다 (깔림·용암·폭탄). 모두 쓰러지면 판이 끝난다.
func _kill_cat(c: Player, force := false) -> void:
	if not c.alive or net_role == NET_FOLLOW:
		return  # 따라가는 기기는 쓰러짐을 정하지 않는다 — 방장의 "dn" 을 받아 net_down
	if not playing:
		return  # 판이 이미 끝났다(같은 순간 앞 냥이가 탈락해 1마리만 남았다) — 남은 냥이가 1위
	if float(c.get("invuln")) > 0.0 and not force:
		return
	if not force and _ai_save(c):
		return
	c.die()
	downs += 1
	var seat := int(c.get("seat"))
	down_why[seat] = "wipe" if _wipe else (kill_why if kill_why != "" else "crush")
	kill_why = ""
	if _wipe:
		# 판 전체가 한꺼번에 끝났다 — 남은 냥이끼리는 높이 오른 순(CoopRules.final_place)
		c.set("revive_left", INF)
	elif seat >= 0 and seat < revives.size() and int(revives[seat]) > 0:
		revives[seat] = int(revives[seat]) - 1
		c.set("revive_left", CoopRules.REVIVE_TIME)
	else:
		# 부활을 다 썼다 — 탈락. 순위 = 그때 남아 있던 인원(자기 포함)
		out_place[seat] = standing_count()
		c.set("out", true)
		c.set("revive_left", INF)
	_spawn_dust(c.position, 12, 1.0)
	_spawn_shards(c.position, Color("f4e3c8"), 6, 1.0)
	_down_fx(c)
	cat_down.emit(int(c.get("seat")))
	if trace:
		print("   [coop] t=%.1f seat %d down at y=%.0f lava=%.0f floor=%d" % [run_time, int(c.get("seat")),
				c.position.y, lava_y, best_height])
	if alive_count() == 0 or standing_count() <= 1:
		_team_over()


func _team_over() -> void:
	if not playing:
		return
	playing = false
	EventBus.game_over.emit()
	queue_redraw()


func _revive_cat(c: Player) -> void:
	var lead := leader()
	if lead == null:
		return
	c.respawn(lead.position + Vector2(0.0, -CELL * 0.25))
	c.visible = true
	c.velocity.y = CoopRules.REVIVE_POP
	c.set("invuln", CoopRules.INVULN_TIME)
	c.set("revive_left", 0.0)
	var keep := player
	player = c
	_swap += 1
	_shove_player_out_of_grid()
	_swap -= 1
	player = keep
	_up_fx(c)
	cat_up.emit(int(c.get("seat")))


func _tick_revives(delta: float) -> void:
	if net_role == NET_FOLLOW:
		return
	for c: Player in cats:
		if not c.alive and not bool(c.get("out")):
			var left := float(c.get("revive_left")) - delta
			c.set("revive_left", left)
			if left <= 0.0:
				_revive_cat(c)


# --- 판정: player 하나짜리 원래 함수를 냥이마다 돌린다 ------------------------


## 판 전체에 걸린 쓰러짐(블록이 나올 자리가 막힘·화면 위로 넘침)이면 모두,
## 냥이 하나를 보던 중(_swap)이면 그 냥이만.
func _kill_player() -> void:
	if _swap > 0:
		_kill_cat(player)
		return
	if trace:
		print("   [coop] 판 전체 쓰러짐 (블록 아웃·넘침)")
		print_stack()
		var tops := []
		for x in COLS:
			var top := rows
			for c: Vector2i in grid:
				if c.x == x:
					top = mini(top, c.y)
			tops.append(top)
		print("   piece %s pos=%s spawn_row=%d tops=%s loose=%d lead_y=%.0f" % [piece_type, piece_pos,
				_spawn_row(), tops, loose.size(), leader().position.y if leader() else -1.0])
	_wipe = true
	for c: Player in cats.duplicate():
		if c.alive:
			_kill_cat(c, true)
	_wipe = false


func _resolve_overlap_cells(piece_cells: Array) -> bool:
	if _swap > 0:
		return super(piece_cells)
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive and playing:
			player = c
			super(piece_cells)
	_swap -= 1
	player = keep
	return not playing


func _free_player_from_grid() -> bool:
	if _swap > 0:
		return super()
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive and playing:
			player = c
			super()
	_swap -= 1
	player = keep
	return playing


func _shove_player_out_of_grid() -> bool:
	if _swap > 0:
		return super()
	var keep := player
	_swap += 1
	for c: Player in cats:
		if c.alive:
			player = c
			super()
	_swap -= 1
	player = keep
	return true


# --- 선두 기준 ---------------------------------------------------------------


## 선두를 따라가는 카메라가 있다면 그 자리(y) — _follow_cam 과 같은 식, 스무딩 없이.
var rules_zoom := 0.0
var rules_top := 0.0
var rules_deck := 0.0
var rules_at := 0.0


# The gameplay camera remains independent of the portrait presentation.
func _rules_top_y() -> float:
	return _anchor_cam_y() + (rules_top - get_viewport_rect().size.y * 0.5) / rules_zoom


func _anchor_cam_y() -> float:
	var lead := leader()
	if lead == null or cam == null:
		return cam.position.y if cam else 0.0
	var vp := get_viewport_rect().size
	if rules_zoom > 0.0:
		var bottom := vp.y - rules_deck
		var offset := ((bottom + 30.0) * rules_at - vp.y / 2.0) / rules_zoom
		var cap := rows * CELL + LAVA_START_OFFSET + CELL * 0.6 - (bottom - vp.y / 2.0) / rules_zoom
		return minf(lead.position.y - offset, cap)
	var usable := vp.y - portrait_deck + 30.0 if fitted() else vp.y
	var cam_offset := (usable * (portrait_cat_at if fitted() else 1.0 / 1.5) - vp.y / 2.0) / view_zoom
	var cam_floor := rows * CELL + LAVA_START_OFFSET + CELL * 0.6 \
			- (_view_bottom_sy() - vp.y / 2.0) / view_zoom
	return minf(lead.position.y - cam_offset, cam_floor)


## 블록이 나오는 줄은 선두 화면의 맨 윗줄 — 블록 아웃(topout_rules)의 기준선도 같다.
func _endless_top_row() -> int:
	if rules_zoom > 0.0 and cam != null:
		return ceili(_rules_top_y() / CELL)
	if cam == null:
		return super()
	var keep := cam.position
	cam.position.y = _anchor_cam_y()
	var r := super()
	cam.position = keep
	return r


func _screen_top_y() -> float:
	if rules_zoom > 0.0 and cam != null:
		return _anchor_cam_y() - get_viewport_rect().size.y * 0.5 / rules_zoom
	if cam == null:
		return super()
	var keep := cam.position
	cam.position.y = _anchor_cam_y()
	var t := super()
	cam.position = keep
	return t


func _view_top_y() -> float:
	if not is_nan(_top_force):
		return _top_force
	return super()


## 폭탄은 살아 있는 냥이 중 하나를 노리고, 선두 화면 위에서 떨어진다.
func _bomb_spawn() -> void:
	var alive: Array = cats.filter(func(c: Player) -> bool: return c.alive)
	if alive.is_empty():
		return
	var keep := player
	player = alive[randi() % alive.size()]
	var vp := get_viewport_rect().size
	var sy := portrait_top if (portrait_top > 0.0 and fitted()) else 16.0
	_top_force = _rules_top_y() if rules_zoom > 0 else _anchor_cam_y() + (sy - vp.y * 0.5) / maxf(view_zoom, 0.05)
	super()
	_top_force = NAN
	player = keep


## 방해 요소(폭탄·가시·번개·불덩이)는 살아 있는 냥이 모두를 노린다 — 맞은 냥이만 쓰러진다
## (2026-12-09 원더 "폭탄이 터지면 즉시 사망처리" — 예전엔 동료도 튕기기만 했다). 부활 무적 중이면 버틴다.
func hazard_targets() -> Array:
	return cats.filter(func(c: Player) -> bool: return c.alive)


func hazard_kill(p: Player, why: String) -> void:
	kill_why = why
	_kill_cat(p)
	kill_why = ""


## 판 시작 용암 멈춤 (2026-12-17 원더 "초인 멀티에서 첫 블록이 바닥에 닿을 때 용암이 바닥 코앞") —
## 용암은 첫 블록이 바닥에 닿고 LAVA_HOLD_AFTER_LAND 초 뒤부터 오른다. 블록이 늦게 와도 LAVA_HOLD_MAX 초엔 오른다.
## 온라인 판은 방장 판의 용암을 받으므로(coop_online RC.LAVA) 모두 같은 때 오른다. docs/systems/coop.md 용암 절.
const LAVA_HOLD_AFTER_LAND := 3.0
const LAVA_HOLD_MAX := 12.0
var _first_land_t := -1.0  # 첫 블록이 닿은 판 시간 (-1 = 아직)


func _lava_holding() -> bool:
	if run_time < _first_land_t:  # 같은 판으로 새 판을 열었다
		_first_land_t = -1.0
	if _first_land_t < 0.0 and not grid.is_empty():
		_first_land_t = run_time
	if run_time >= LAVA_HOLD_MAX:
		return false
	return _first_land_t < 0.0 or run_time < _first_land_t + LAVA_HOLD_AFTER_LAND


## 용암·카메라·층수 — 혼자 판의 _update_endless 를 냥이 여럿으로.
func _update_endless(delta: float) -> void:
	if not playing or cam == null:
		return
	var keep := player
	player = view_cat()
	_follow_cam(delta)
	player = keep
	lava_phase += delta
	if not _lava_holding():
		var rate := _lava_block_rate() if block_turn() else 1.0
		lava_y -= _lava_speed() * rate * delta
	var lead := leader()
	if lead != null:
		lava_y = minf(lava_y, lead.position.y + LAVA_MAX_GAP)
	for c: Player in by_height(cats):
		if c.alive and c.rect().end.y > lava_y:
			if float(c.get("invuln")) <= 0.0 and float(c.get("shield")) <= 0.0:
				kill_why = "lava"
				_kill_cat(c)
				kill_why = ""
			if c.alive:
				# 갓 부활한 냥이·버틴 AI 는 용암 위로 밀어 올린다
				c.position.y = lava_y - Player.SIZE / 2.0 - 1.0
				c.velocity.y = minf(c.velocity.y, CoopRules.REVIVE_POP)
	if not playing:
		return
	lead = leader()
	if lead != null:
		_track_height(lead.rect().end.y)
	_tick_revives(delta)


# --- 온라인 판 (2026-12-10, docs/systems/coop.md 6절) ---------------------------


## 쓰러짐 연출 — 판 기록(동료에게 가는 소리)에는 넣지 않는다: 동료 기기는 "dn" 을 받아 저마다 낸다
## (자기 냥이면 크게, 남이면 작게).
func _down_fx(c: Player) -> void:
	var sink: Callable = Sfx.rec_sink
	Sfx.rec_sink = Callable()
	if c == me:
		shake(SHAKE_MAX)
		GameState.haptic(1.0, 0.18, 180)
		Sfx.play("jelly_death")
	else:
		shake(3.0)
		Sfx.play("death", 1.25, -9.0)
	Sfx.rec_sink = sink


func _up_fx(c: Player) -> void:
	var sink: Callable = Sfx.rec_sink
	Sfx.rec_sink = Callable()
	rings.append([c.position, 0.0, CELL * 1.4, Color(1.0, 0.92, 0.5), true])  # 끝 표시 = 기록하지 않음
	_spawn_dust(c.position, 10, 0.8)
	if not solo:  # Solo revive() already played the original cue.
		Sfx.play("record", 1.1, -4.0 if c == me else -10.0)
	Sfx.rec_sink = sink


## 따라가는 기기: 방장이 알린 쓰러짐. out = 탈락(그때 순위 place).
func net_down(seat: int, out: bool, place: int, left: int) -> void:
	if seat < 0 or seat >= cats.size():
		return
	var c: Player = cats[seat]
	if seat < revives.size():
		revives[seat] = left
	if out:
		out_place[seat] = place
		c.set("out", true)
		c.set("revive_left", INF)
	else:
		c.set("revive_left", CoopRules.REVIVE_TIME)
	if not c.alive:
		return
	c.die()
	downs += 1
	_spawn_dust(c.position, 12, 1.0)
	_spawn_shards(c.position, Color("f4e3c8"), 6, 1.0)
	_down_fx(c)
	cat_down.emit(seat)


## 따라가는 기기: 방장이 알린 부활 (자리 at 에서, 무적).
func net_up(seat: int, at: Vector2) -> void:
	if seat < 0 or seat >= cats.size():
		return
	var c: Player = cats[seat]
	c.respawn(at)
	c.visible = true
	c.velocity.y = CoopRules.REVIVE_POP
	c.set("invuln", CoopRules.INVULN_TIME)
	c.set("revive_left", 0.0)
	_up_fx(c)
	cat_up.emit(seat)


## 따라가는 기기: 방장 판에서 블록이 내 냥이 자리에 들어왔다 — 내 냥이를 비켜 세운다(쓰러짐은 방장이 정한다).
func net_unstick_me() -> void:
	if me == null or not me.alive:
		return
	var keep := player
	player = me
	_swap += 1
	_shove_player_out_of_grid()
	_swap -= 1
	player = keep


## 따라가는 기기의 내 냥이가 블록을 깼다 — 여기서 먼저 깨 보이고(예측) 방장에게 같은 일을 부탁한다.
func break_cell_in_rect(r: Rect2, one_hit := false) -> bool:
	var hit := super(r, one_hit)
	if hit and net_role == NET_FOLLOW and _swap == 0:
		net_request.emit({"k": "brk", "r": [r.position.x, r.position.y, r.size.x, r.size.y], "o": one_hit})
	return hit


func shove_piece(dir: int, max_cells: int = COLS) -> bool:
	var moved := super(dir, max_cells)
	if moved and net_role == NET_FOLLOW and _swap == 0:
		net_request.emit({"k": "shv", "d": dir, "m": max_cells})
	return moved


## 방장: 동료 냥이 c 를 판정 대상으로 잠깐 바꿔 끼우고 f 를 돌린다 (동료가 부탁한 블록 깨기·밀기·무기).
## 장비 기합은 내 냥이만 — as_cat 으로 바꿔 끼운 AI·다른 유저 냥이가 쏠 때는 조용히 (voice.md 3절).
func voice_mine() -> bool:
	return _swap == 0


func as_cat(c: Player, f: Callable) -> Variant:
	var keep := player
	player = c
	_swap += 1
	var r: Variant = f.call()
	_swap -= 1
	player = keep
	return r


# --- 방해 막대 (뿌요뿌요식, 2026-12-11 원더 "이전 대전모드처럼 뿌요뿌요식 방해가 한번씩") ----------------
# 대전 판(battle_board.gd)의 막대를 우물 하나·냥이 여럿으로 옮긴 것이다. 같은 점: 우물 폭 가로 한 줄이 경고(BAR_WARN)
# 뒤 하늘에서 떨어지고, 칸은 중간에 부서지지 않고 칸마다 따로 제 열의 블록·바닥까지 떨어져 방해 블록("G")으로
# 쌓인다(떨어지는 블록 위에 멈춘 칸은 ride 로 같이 내려간다). 피할 빈 칸은 판 시간이 갈수록 줄어 마지막엔 꽉 찬다
# (BattleRules.GAP_STEPS). 다른 점: 막대는 보내는 사람 없이 이 우물에 한 번씩(CoopRules.JAM_*) 나오고,
# 맞은 냥이만 탈락한다(막대는 계속 떨어진다). 판을 굴리는 쪽(혼자·방장)만 돌리고, 따라가는 기기는 "st" 의 "jb" 로 받는다.
# docs/systems/coop.md 1.1절.

const BR := CoopRules.BattleRules
const JAM_WARN_S := 0
const JAM_FALL_S := 1
const JAM_COLOR := EscapeBoard.GARBAGE_COLOR

## 지금 막대 — {} = 없음. {"y": 윗줄(칸, 실수), "v": 속도(칸/초), "s": 경고/떨어짐, "t": 그 상태로 흐른 초,
## "gaps": {열: true} 처음부터 빈 칸, "holes": {열: true} 지금 떨어지고 있지 않은 열}.
var bar := {}
## 떨어지는 블록 위에 멈춘 방해 칸 {"x", "y"(실수), "v"} — battle_board 의 ride 와 같다.
var ride: Array = []
var jam_t := 0.0  # 판 시간 (빈 칸 수 · 첫 막대)
var jam_count := 0  # 이 판에 나온 막대 수
var _jam_since := 0.0  # 앞 막대가 나온 뒤 흐른 초
var _jam_floor := 0  # 앞 막대가 나올 때의 선두 층수
var _gap_rng := RandomNumberGenerator.new()


# Only the offline simulation or room host may reschedule an unpublished warning.
const PRESSURE_RETRY := 0.5
const PRESSURE_LIMIT := 1.5
var _pressure_due := {}
var _pressure_check := {}


func _defer_new_hazard(kind: StringName) -> bool:
	if solo or cats.size() != 4 or net_role == NET_FOLLOW:
		return false
	if jam_t + 0.00001 < float(_pressure_check.get(kind, 0.0)):
		return true
	var active := int(not bar.is_empty()) + int(not bomb_drops.is_empty() or not bomb_fuse.is_empty())
	if haz != null:
		active += int(not haz.bolts.is_empty()) + int(not haz.fires.is_empty())
		active += int(haz.spike_pending or haz._spike_live() > 0)
	var deadline := float(_pressure_due.get(kind, jam_t + PRESSURE_LIMIT))
	if active >= 2 and jam_t + 0.00001 < deadline:
		_pressure_due[kind] = deadline
		_pressure_check[kind] = minf(deadline, jam_t + PRESSURE_RETRY)
		return true
	_pressure_due.erase(kind)
	_pressure_check.erase(kind)
	return false


func _jam_reset() -> void:
	_pressure_due.clear()
	_pressure_check.clear()
	bar = {}
	ride = []
	jam_t = 0.0
	jam_count = 0
	solo_n = 0
	solo_t = SoloRules.HAZ_FIRST
	_jam_since = 0.0
	_jam_floor = 0
	_gap_rng.randomize()


var _faces := preload("res://mobile/coop/hazard_faces.gd").new()
var _ore_clock := 0.0

func _process(delta: float) -> void:
	_break_wait = maxf(0.0, _break_wait - delta)
	_pulse_wait = maxf(0.0, _pulse_wait - delta)
	super(delta)
	if playing and not is_paused:
		_faces.tick(delta)
		if haz != null and not haz.spike_pops.is_empty():
			for c: Vector2i in haz.spike_pops.keys():
				haz.spike_pops[c] += delta
				if haz.spike_pops[c] >= _faces.POP_TIME:
					haz.spike_pops.erase(c)
			queue_redraw()
	if not solo and playing and not is_paused:
		_ore_clock = fmod(_ore_clock + delta, 2.8)
	if rules_zoom > 0.0 and ascent_view == null:
		ascent_view = AscentView.new()
		add_child(ascent_view)
		queue_redraw()
	if ascent_view != null:
		var was_visible := ascent_view.visible
		ascent_view.follow(self, delta)
		ascent_view.visible = ascent_view.visible and rules_zoom > 0.0
		if was_visible != ascent_view.visible:
			queue_redraw()
	if solo and not playing and not is_paused:
		_update_shake(delta)  # 쓰러진 뒤 창이 뜰 때까지 파편·먼지·흔들림은 마저 흐른다
		_age_fx(delta)
		queue_redraw()
	if not playing or is_paused or net_role == NET_FOLLOW:
		return
	jam_t += delta
	if hitstop <= 0.0:
		_ride_step(delta)
		_jam_step(delta)
		if solo and playing:
			_solo_step(delta)
			if treats != null:
				treats.tick(self,delta)
	if not bar.is_empty() or not ride.is_empty():
		queue_redraw()


## 싱글 무한모드: 방해 요소 첫 바퀴는 HAZ 순서대로, 그다음은 무작위. HAZ_OVERLAP_FLOOR 층 아래에서는 앞 것이
## 사라질 때까지 기다려 둘이 겹치지 않는다.
func _solo_step(delta: float) -> void:
	_solo_pace()
	solo_t = maxf(solo_t - delta, 0.0)
	if solo_t > 0.0 or (best_height < SoloRules.HAZ_OVERLAP_FLOOR and _hazard_busy()):
		return
	var kind: String = SoloRules.HAZ[solo_n if solo_n < SoloRules.HAZ.size() else _gap_rng.randi() % SoloRules.HAZ.size()]
	match kind:
		"jam":
			if not bar.is_empty():
				return
			_jam_begin()
		"bomb":
			_bomb_spawn()
			if bomb_drops.is_empty():
				return
		_:
			if not _haz_node().spawn_now(kind):
				return
	solo_n += 1
	solo_t = SoloRules.at(SoloRules.HAZ_EVERY, best_height)


## 싱글 무한모드 부활: 쓰러진 냥이를 가장 높이 쌓인 블록 위에 다시 세운다 — 블록 아웃이어도 (2026-12-20 원더
## "부활을 하면 가장높이있는 블록위에서 부활해"). 몇 번 되살리는지는 coop_main 이 센다(SoloRules.revives).
## 방해 요소는 모두 거두고, 용암은 혼자 판 부활(escape_board.revive)처럼 발밑 아래로 밀어낸다.
func solo_revive() -> bool:
	if not solo or playing or me == null or me.alive:
		return false
	bar = {}
	ride = []
	for c: Vector2i in grid.keys():
		if str(grid[c]) == BOMB or str(grid[c]) == SPIKE_CELL:
			grid.erase(c)
			cracked.erase(c)
	bomb_fuse.clear()
	_haz_node().reset()
	next_spike = false
	solo_t = maxf(solo_t, SoloRules.HAZ_REST)
	if treats != null:
		treats.rest = maxf(5,treats.rest)
		treats.fish.clear()
		treats.active = []
	revived = false
	topped_out = false
	_wipe = false
	out_place.clear()
	me.set("out", false)
	me.set("revive_left", 0.0)
	me.set("invuln", CoopRules.INVULN_TIME)
	me.position = solo_revive_spot()
	if not revive():
		return false
	me.visible = true
	me.velocity.y = CoopRules.REVIVE_POP
	_settle_grid()
	_up_fx(me)
	cat_up.emit(int(me.get("seat")))
	return playing


## 부활 자리 — 가장 높은 블록(쌓인 칸 중 맨 위 줄) 위. 맨 위 줄이 여러 칸이면 쓰러진 자리에서 가까운 칸.
## 그 위는 비어 있으니(맨 위 줄이다) escape_board.revive() 의 머리 위 치우기는 블록을 지우지 않는다.
## 쌓인 블록이 하나도 없으면 쓰러진 자리 그대로.
func solo_revive_spot() -> Vector2:
	var here := clampi(int(floor(me.position.x / CELL)), 0, COLS - 1)
	var top := Vector2i(-1, 0)
	for c: Vector2i in grid.keys():
		if top.x < 0 or c.y < top.y or (c.y == top.y and absi(c.x - here) < absi(top.x - here)):
			top = c
	if top.x < 0:
		return me.position
	return Vector2((float(top.x) + 0.5) * CELL, float(top.y) * CELL - Player.SIZE / 2.0 - 1.0)


## 방해 요소가 하나라도 판에 남아 있는가 (예고·낙하·앉은 가시·심지 포함).
func _hazard_busy() -> bool:
	if not bar.is_empty() or not bomb_drops.is_empty() or not bomb_fuse.is_empty():
		return true
	var h := _haz_node()
	return h.spike_pending or h._spike_live() > 0 or not h.bolts.is_empty() or not h.fires.is_empty()


## 다음 막대를 낼 때인가 — 판 시작 JAM_FIRST 초부터, 앞 막대 뒤 선두 JAM_FLOORS 층 또는 JAM_EVERY 초.
func jam_due() -> bool:
	if not jam_on or jam_t < CoopRules.JAM_FIRST:
		return false
	if jam_count == 0:
		return true
	return best_height - _jam_floor >= CoopRules.JAM_FLOORS or _jam_since >= CoopRules.JAM_EVERY


func _jam_step(delta: float) -> void:
	if bar.is_empty():
		_jam_since += delta
		if jam_due() and not _defer_new_hazard(&"jam"):
			_jam_begin()
		return
	bar.t = float(bar.t) + delta
	match int(bar.s):
		JAM_WARN_S:
			bar.y = _jam_top_row()  # 경고 동안은 선두 화면 맨 위(또는 가장 높은 블록 위)에 붙어 있다
			if float(bar.t) >= BR.BAR_WARN:
				bar.s = JAM_FALL_S
				bar.t = 0.0
				bar.v = BR.BAR_V0
				Sfx.play("harddrop", 0.8)
		JAM_FALL_S:
			_jam_fall(delta)


func _jam_begin() -> void:
	var gap_n := SoloRules.jam_gaps(best_height) if solo else CoopRules.jam_gaps(jam_t + BR.head_time(diff_head))
	var gaps := BR.bar_gap_cols(gap_n, _gap_rng)
	bar = {"y": _jam_top_row(), "s": JAM_WARN_S, "t": 0.0, "v": 0.0, "gaps": gaps, "holes": gaps.duplicate()}
	jam_count += 1
	_jam_since = 0.0
	_jam_floor = best_height
	Sfx.play("error", 0.7)
	GameState.haptic(0.35, 0.12)


## 막대가 나오는 줄 — 선두 화면 맨 위 한 칸 위, 그보다 높이 솟은 블록이 있으면 그 위.
func _jam_top_row() -> float:
	var vp := get_viewport_rect().size
	var sy := portrait_top if (portrait_top > 0.0 and fitted()) else 16.0
	var top_y := _rules_top_y() if rules_zoom > 0 else _anchor_cam_y() + (sy - vp.y * 0.5) / maxf(view_zoom, 0.05)
	var top := int(floor(top_y / CELL)) - 1
	for c: Vector2i in grid:
		top = mini(top, c.y - 1)
	return float(top)


## 칸마다 따로 떨어진다 — 열마다 받칠 것에 닿으면 방해 블록으로 쌓이고, 떨어지는 칸에 닿은 냥이는 깔려 탈락.
func _jam_fall(delta: float) -> void:
	var y0 := float(bar.y)
	bar.v = minf(float(bar.v) + BR.BAR_G * delta, BR.BAR_VMAX)
	var ny := y0 + float(bar.v) * delta
	var landed: Array = []
	var supports := _jam_supports(floori(y0))
	for x in jam_cells():
		var land := _jam_land_row(x, floori(y0), supports)
		if ny >= float(land) - 0.001:
			landed.append(Vector2i(x, land))
	bar.y = ny
	var stop := {}
	for c: Vector2i in landed:
		stop[c.x] = c.y
	var hit: Array = []
	for x in jam_cells():
		var y := float(stop[x]) if stop.has(x) else float(bar.y)
		var r := Rect2(x * CELL, y * CELL, CELL, CELL)
		jam_touch(r)  # 지나가며 닿은 째깍 폭탄은 곧바로 터진다 (2026-12-28)
		for c: Player in _jam_victims(r):
			if not hit.has(c):
				hit.append(c)
	for c: Player in by_height(hit):
		_jam_crush(c)
	if not landed.is_empty():
		for c: Vector2i in landed:
			bar.holes[c.x] = true
			var below := c + Vector2i(0, 1)
			if below.y < rows and not grid.has(below):
				ride.append({"x": c.x, "y": float(c.y), "v": 0.0})  # 떨어지는 블록·방해 칸 위 — 같이 내려간다
			else:
				grid[c] = GARBAGE
				jam_settled(c)  # 아래가 폭탄이면 곧바로 터진다 (2026-12-28 원더)
		_impact(landed, JAM_COLOR, 0.7)
		Sfx.play("land", 0.9)
		_jam_unstick()
	if jam_cells().is_empty():
		bar = {}


## 막대 칸 r 에 몸이 닿은 살아 있는 냥이들 (봐주기: 몸 가장자리만 걸치면 산다 — crush_margin).
func _jam_victims(r: Rect2) -> Array:
	var out: Array = []
	for c: Player in cats:
		if c.alive and float(c.get("invuln")) <= 0.0 and c.rect().grow(-crush_margin()).intersects(r):
			out.append(c)
	return out


func _jam_crush(c: Player) -> void:
	_spawn_shards(c.position, JAM_COLOR, 5, 1.0)
	shake(6.0)
	if trace:
		print("   [coop] seat %d 방해 막대에 깔림" % int(c.get("seat")))
	kill_why = "jam"
	_kill_cat(c)
	kill_why = ""


## 쌓인 칸에 몸이 걸친 냥이는 밀어낸다 (못 밀면 깔림).
func _jam_unstick() -> void:
	for c: Player in cats.duplicate():
		if c.alive and playing and rect_hits_solid(c.rect().grow(-CRUSH_MARGIN)):
			as_cat(c, func() -> Variant: return _free_player_from_grid())


# Index moving supports once per sweep. A fractional ride occupies both adjacent rows.
func _jam_supports(first: int, skip := -1) -> PackedInt32Array:
	var limits := PackedInt32Array()
	limits.resize(COLS)
	limits.fill(rows)
	for piece: Dictionary in loose:
		for c: Vector2i in _loose_cells(piece):
			if c.x >= 0 and c.x < COLS and c.y > first:
				limits[c.x] = mini(limits[c.x], c.y)
	for i in ride.size():
		if i == skip:
			continue
		var x := int(ride[i].x)
		var y := float(ride[i].y)
		var row := floori(y + 0.001)
		if row <= first:
			row = ceili(y - 0.001)
		if row > first:
			limits[x] = mini(limits[x], row)
	return limits


func _jam_land_row(x: int, first: int, limits: PackedInt32Array) -> int:
	var row := first
	while row + 1 < limits[x] and not grid.has(Vector2i(x, row + 1)):
		row += 1
	return row


## 지금 막대의 칸 (뚫린 칸 빼고).
func jam_cells() -> Array:
	var out: Array = []
	if bar.is_empty():
		return out
	for x in COLS:
		if not (bar.holes as Dictionary).has(x):
			out.append(x)
	return out


## AI 동료: x 열 row 줄에 서 있으면 지금 막대에 깔리나 (빈 칸 열이거나 머리 위에 블록이 있으면 안전).
func jam_threat(x: int, row: int) -> bool:
	if bar.is_empty() or (bar.holes as Dictionary).has(x):
		return false
	for y in range(int(floor(float(bar.y))) + 1, row):
		if grid.has(Vector2i(x, y)):
			return false
	return true


## c 칸을 차지한 방해 칸 번호 (-1 = 없음). 떨어지는 중이면 걸친 두 줄 다 차지한다.
func _ride_index(c: Vector2i, skip := -1) -> int:
	for i in ride.size():
		if i == skip or int(ride[i].x) != c.x:
			continue
		var y := float(ride[i].y)
		if c.y == int(floor(y + 0.001)) or c.y == int(ceil(y - 0.001)):
			return i
	return -1


## 받침(떨어지는 블록·방해 칸)이 내려가면 같이 내려가고, 없어지면 다시 떨어지고, 바닥·박힌 블록에 닿으면 "G".
func _ride_step(delta: float) -> void:
	if ride.is_empty():
		return
	ride.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.y) > float(b.y))
	var moved := false
	var to_grid: Array = []
	for i in ride.size():
		var r: Dictionary = ride[i]
		var x := int(r.x)
		if float(r.v) > 0.0:
			var first := floori(float(r.y) + 0.001)
			var land := _jam_land_row(x, first, _jam_supports(first, i))
			r.v = minf(float(r.v) + BR.BAR_G * delta, BR.BAR_VMAX)
			var ny := float(r.y) + float(r.v) * delta
			if ny >= float(land) - 0.001:
				r.y = float(land)
				r.v = 0.0
			else:
				r.y = ny
			moved = true
			continue
		var row := int(round(float(r.y)))
		var below := Vector2i(x, row + 1)
		if below.y >= rows or grid.has(below):
			to_grid.append(i)
		elif _cells_hit_loose([below], -1) or _ride_index(below, i) >= 0:
			pass  # 받침 위에 그대로
		elif _cells_hit_loose([below + Vector2i(0, 1)], -1) or _ride_index(below + Vector2i(0, 1), i) >= 0:
			r.y = float(row + 1)  # 받침이 한 칸 내려갔다 — 같이 내려간다
			moved = true
		else:
			r.v = BR.BAR_V0  # 받침이 없어졌다 — 다시 떨어진다
	if not to_grid.is_empty():
		var cells: Array = []
		for k in range(to_grid.size() - 1, -1, -1):
			var r: Dictionary = ride[to_grid[k]]
			var c := Vector2i(int(r.x), int(round(float(r.y))))
			grid[c] = GARBAGE
			jam_settled(c)
			cells.append(c)
			ride.remove_at(to_grid[k])
		_impact(cells, JAM_COLOR, 0.4)
		_jam_unstick()
	if moved:
		var hit: Array = []
		for r: Dictionary in ride:
			jam_touch(_ride_rect(r))
			for c: Player in _jam_victims(_ride_rect(r)):
				if not hit.has(c):
					hit.append(c)
		for c: Player in by_height(hit):
			_jam_crush(c)
		# 살짝 걸쳐 산 냥이는 떼어 놓는다 — 겹친 채로 두면 칸 아랫면에 매달린다
		var rects := ride.map(func(e: Dictionary) -> Rect2: return _ride_rect(e))
		for c: Player in cats:
			if c.alive:
				as_cat(c, _unstick_from_piece.bind(rects, KIND_CRUSH + 1.0))


## 같은 순간 쓰러지는 냥이들의 차례 — 낮은 냥이부터(먼저 탈락 = 아래 순위). 2026-12-11 부활이 없어져
## 한 프레임에 여럿이 탈락할 수 있다(용암·막대): 자리 번호 순이면 순위가 제멋대로였다.
static func by_height(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.position.y > b.position.y)
	return out


func _ride_rect(r: Dictionary) -> Rect2:
	return Rect2(float(r.x) * CELL, float(r.y) * CELL, CELL, CELL)


## 떨어지는 블록이 방해 칸에 막힌다 (위에서 내려오는 블록이 그 위에 앉는다).
func _loose_blocked(i: int, dir: Vector2i) -> bool:
	if super(i, dir):
		return true
	if ride.is_empty():
		return false
	var e: Dictionary = loose[i]
	for c: Vector2i in _loose_cells_at(e, e.p + dir):
		if _ride_index(c) >= 0:
			return true
	return false


## 방해 칸은 떨어지는 블록을 막는다 (escape_board._rests_on_falling).
func _solid_for_loose(c: Vector2i) -> bool:
	return _ride_index(c) >= 0


## 냥이에게도 단단하다 — 밟고 설 수 있다.
func rect_hits_solid(r: Rect2) -> bool:
	if super(r):
		return true
	for e: Dictionary in ride:
		if r.intersects(_ride_rect(e)):
			return true
	return false


## 폭탄 3×3 안의 방해 칸도 부서진다.
func _bomb_explode(c: Vector2i, airborne_top := INF) -> void:
	super(c, airborne_top)
	for i in range(ride.size() - 1, -1, -1):
		var q := Vector2i(int(ride[i].x), int(round(float(ride[i].y))))
		if absi(q.x - c.x) <= 1 and absi(q.y - c.y) <= 1:
			_spawn_shards(_cell_rect(q).get_center(), JAM_COLOR, 3, 1.4)
			ride.remove_at(i)


## AI 냥이가 든 장비를 쓴다 (2026-12-14 원더 "AI도 무기 사용", coop_cat._weapon_think). 판의 무기 칸(내 몫)을 잠깐
## 그 냥이 것으로 바꿔 쏘고 되돌린다 — 동료가 보낸 스킬을 방장이 대신 쏘는 길(coop_online._host_weapon)과 같다.
## 쿨타임·갈고리 이어 쓰기는 냥이가 든다(w_cd·w_chain). AI 몫의 진동은 울리지 않는다(내 폰이 떨리면 내가 쏜 줄 안다).
## 갈고리 줄 주인 = 이 갈고리(박힌 곳 hp)를 따라 끌려가는 냥이 (escape_board._hook_owner, 2026-12-15 원더 제보:
## 판의 내 냥이로 정해 AI 가 쓴 갈고리 줄이 내 냥이에서 나갔다). 없으면(동료 몸은 그 사람 기기에서 움직인다) 쏜 자리에서.
func _hook_owner(hp: Vector2) -> Player:
	for c: Player in cats:
		if c != null and c.alive and c.hook_on and c.hook_target.distance_to(hp) < CELL * 2.5:
			return c
	return null


## 장풍이 위로 보낼 때 막는 냥이들 = 판의 모든 냥이 (escape_board._gust_free).
func _board_cats() -> Array:
	return cats


signal local_shot_pose(seat: int, pose: Array)

func weapon_fire(side := 0) -> bool:
	var fired := super(side)
	# Client requests are acknowledged separately by _host_weapon.
	if fired and net_role == NET_HOST and not player.get("remote"):
		local_shot_pose.emit(player.get("seat"), [player.gear_pose.shot_face, player.gear_pose.extra_angle])
	return fired


func ai_weapon_fire(c: Player, side: int) -> bool:
	if not playing or not c.alive or str(c.get("gear_id")) == "":
		return false
	var keep := [weapon_id, weapon_lv, weapon_cd, weapon_chain, weapon_chain_t, weapon_uses]
	weapon_id = str(c.get("gear_id"))
	weapon_lv = maxi(int(c.get("gear_lv")), 1)
	weapon_cd = 0.0
	weapon_chain = int(c.get("w_chain"))
	weapon_chain_t = Weapons.HOOK_CHAIN if weapon_chain > 0 else 0.0
	var vib := GameState.vibration
	GameState.vibration = 0
	var ok: bool = bool(as_cat(c, func() -> Variant: return weapon_fire(side)))
	GameState.vibration = vib
	if ok:
		c.set("w_cd", weapon_cd)
		c.set("w_chain", weapon_chain)
		c.set("w_chain_t", weapon_chain_t)
		c.set("w_used", int(c.get("w_used")) + 1)
	weapon_id = keep[0]
	weapon_lv = keep[1]
	weapon_cd = keep[2]
	weapon_chain = keep[3]
	weapon_chain_t = keep[4]
	weapon_uses = keep[5]
	return ok


## 맨손이어도 남이 쏜 발사체는 닿아야 한다 — 판의 무기 걸음(escape_board._weapon_step)은 내 무기가 없으면
## 통째로 쉬어서, 내가 맨손인 판에서는 AI·동료가 쏜 타격이 영영 안 닿았다.
func _weapon_step(delta: float) -> void:
	if weapon_id != "" or (weapon_hits.is_empty() and weapon_shots.is_empty()):
		super(delta)
		return
	_weapon_shots_step(delta)  # AI·동료가 쏜 빔의 남은 발
	var due: Array = []
	for h: Array in weapon_hits:
		h[0] = float(h[0]) - delta
		if float(h[0]) <= 0.0:
			due.append(h)
	for h: Array in due:
		weapon_hits.erase(h)
		_weapon_land(h[1])
	if weapon_hits.is_empty() and _wpn_dirty:
		_wpn_dirty = false
		if mode == Mode.ENDLESS:
			_settle_grid()


func burn_moving_cell(c: Vector2i) -> bool:
	if not bar.is_empty() and int(bar.s) == JAM_FALL_S and not bar.holes.has(c.x) and roundi(float(bar.y)) == c.y:
		bar.holes[c.x] = true
		if jam_cells().is_empty():
			bar = {}
		fire_break_fx(c, GARBAGE)
		return true
	for i in ride.size():
		if int(ride[i].x) == c.x and roundi(float(ride[i].y)) == c.y:
			ride.remove_at(i)
			fire_break_fx(c, GARBAGE)
			return true
	return super(c)


# 무기 — 날아가는 막대(경고·떨어짐)도 맞는다. 맞은 칸은 뚫리고, 그 아래 냥이는 안전하다 (대전과 같다).
func _weapon_movers() -> Array:
	var out: Array = super()
	for x: int in jam_cells():
		out.append([Rect2(x * CELL, float(bar.y) * CELL, CELL, CELL), {"bar": x}])
	for r: Dictionary in ride:
		out.append([_ride_rect(r), {"ride": r}])
	return out


# A volley can hit many cells. Never merge the hits themselves or skip their RNG.
const BREAK_WINDOW := 0.070
var _break_wait := 0.0
var _pulse_wait := 0.0
# Time-based gates also cover sound events delivered in different network frames.
var _remote_shots := {}
var _remote_next_ms := 0
var _blast_next_ms := 0
var _impact_next_ms := 0
var _mix_guard: AudioEffectHardLimiter


func _release_mix_guard() -> void:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _mix_guard:
			AudioServer.remove_bus_effect(0, i)
			break
	_mix_guard = null


func _setup_match_audio() -> void:
	_remote_shots.clear()
	_remote_next_ms = 0
	_blast_next_ms = 0
	_impact_next_ms = 0
	_break_wait = 0.0
	_pulse_wait = 0.0
	if solo or _mix_guard != null or DisplayServer.get_name() == "headless":
		return
	# Protect the combined music, voice and SFX output without raising quiet sounds.
	_mix_guard = AudioEffectHardLimiter.new()
	_mix_guard.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, _mix_guard)
	tree_exiting.connect(_release_mix_guard, CONNECT_ONE_SHOT)


func _break_pulse() -> void:
	if _pulse_wait <= 0.0:
		_pulse_wait = BREAK_WINDOW
		GameState.haptic(0.35, 0.015, 15)

func _break_sound(pitch: float) -> void:
	if _break_wait > 0.0:
		return
	var db := linear_to_db(0.8 if solo else 0.48)
	if net_role == NET_HOST:
		_rec_fx(["sf", "break", pitch, db, "weapon_break"])
	play_break_for_match(pitch, db)


func play_break_for_match(pitch: float, db: float) -> void:
	if _break_wait > 0.0:
		return
	_break_wait = BREAK_WINDOW if solo else 0.095
	Sfx.play_local("break", pitch, db if solo else minf(db, linear_to_db(0.48)))


func _shot_pulse() -> void:
	if player == me:
		GameState.haptic(0.5, 0.04, 40)

func _shot_sound(sound: String, pitch: float) -> void:
	var seat := int(player.get("seat"))
	if net_role == NET_HOST:
		# Optional fifth field on a cosmetic sound event. Older peers read the first four.
		_rec_fx(["sf", sound, pitch, 0.0, seat])
	play_shot_for(seat, sound, pitch)

func play_shot_for(seat: int, sound: String, pitch: float) -> void:
	if solo or (me != null and int(me.get("seat")) == seat):
		Sfx.play_local(sound, pitch, 0.0 if solo else -2.0)
		return
	var now := Time.get_ticks_msec()
	if now < _remote_next_ms or now < int(_remote_shots.get(sound, 0)):
		return
	_remote_next_ms = now + 55
	_remote_shots[sound] = now + 115
	Sfx.play_local(sound, pitch, -10.0)


func _blast_sound(pitch: float, power: float, _duration: float) -> void:
	var now := Time.get_ticks_msec()
	if not solo and now < _blast_next_ms:
		return
	_blast_next_ms = now + 100
	Sfx.play("jelly_bomb", pitch, 0.0 if solo else -4.0)
	GameState.haptic(power, 0.125, 125)


func _break_feedback(art: int) -> void:
	if solo or art != HitArt.WEAPON:
		super(art)
		return
	# Keep the shared simulation running during a volley.
	var now := Time.get_ticks_msec()
	if now >= _impact_next_ms:
		_impact_next_ms = now + 95
		shake(3.0)


func _draw_shot_trail(ci: CanvasItem, tail: Vector2, head: Vector2, width: float, tint: Color, fade_length: float) -> void:
	if ci == _shots and _local_shots != null and wfx.size() >= 6:
		if tint.a > 0.0 and tail.distance_squared_to(head) > 0.36:
			ci.draw_line(tail, head, Color(tint, tint.a * 0.72), width)
		return
	# Same 14-segment round cap and alpha falloff. Build the unit arc once.
	var span := tail.distance_to(head)
	if span < 0.6 or tint.a <= 0.0:
		return
	if _trail_cap.is_empty():
		for i in 15:
			var angle := PI * i / 14.0
			_trail_cap.append(Vector2(1.0 - sin(angle), -cos(angle)))
	var radius := minf(width, span) * 0.5
	var axis := (head - tail) / span
	var side := axis.orthogonal() * radius
	var body := fade_length > radius and span > fade_length
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	points.resize(19 if body else 17)
	colors.resize(points.size())
	colors.fill(tint)
	for i in 15:
		var unit := _trail_cap[i]
		var along := radius * unit.x
		points[i] = tail + axis * along + side * unit.y
		colors[i] = Color(tint, tint.a * smoothstep(0.0, fade_length, along))
	if body:
		points[15] = tail + axis * fade_length + side
		points[18] = tail + axis * fade_length - side
	points[16 if body else 15] = head + side
	points[17 if body else 16] = head - side
	ci.draw_polygon(points, colors)


func _weapon_land(target: Variant) -> void:
	if target is Dictionary and (target as Dictionary).has("bar"):
		if bar.is_empty():
			return
		var col := int(target.bar)
		if (bar.holes as Dictionary).has(col):
			return
		bar.holes[col] = true
		var c := Vector2i(col, int(floor(float(bar.y))))
		_spawn_shards(_cell_rect(c).get_center() + Vector2(0.0, fposmod(float(bar.y), 1.0) * CELL), JAM_COLOR, 4, 1.2, HitArt.WEAPON)
		weapon_breaks += 1
		_break_sound(1.1)
		if jam_cells().is_empty():
			bar = {}
		return
	if target is Dictionary and (target as Dictionary).has("ride"):
		var r: Dictionary = target["ride"]
		var c := Vector2i(int(r.x), int(round(float(r.y))))
		for i in ride.size():
			if is_same(ride[i], r):
				ride.remove_at(i)
				_spawn_shards(_cell_rect(c).get_center(), JAM_COLOR, 4, 1.2, HitArt.WEAPON)
				_add_score(BREAK_SCORE)
				weapon_breaks += 1
				_break_sound(1.1)
				return
		if str(grid.get(c, "")) == GARBAGE:
			super(c)  # 발사체가 날아가는 사이 앉았다
		return
	super(target)



var _local_shots: Node2D
var _shots: Node2D
var _timers: Node2D
var _mine_fx: Array = []
var _other_fx: Array = []

var _draw_ports := {}
var _trail_cap := PackedVector2Array()

func _draw_weapon_fx() -> void:
	_draw_ports.clear()
	if _shots == null:
		super()
		return
	var ground := false
	var timers := false
	if _local_shots:
		_mine_fx.clear()
		_other_fx.clear()
		for effect: Array in wfx:
			var code := int(effect[0])
			if code == 6 or code == 8:
				ground = true
				timers = timers or code == 8
				continue
			var binding := _shot_binding(effect)
			if not binding.is_empty() and binding[2] == me:
				_mine_fx.append(effect)
			else:
				_other_fx.append(effect)
		if ground:
			_paint_weapon_fx(self, FX_GROUND)
		# Redraw once after the last effect to clear retained draw commands.
		var active := (1 if not _mine_fx.is_empty() else 0) | (2 if not _other_fx.is_empty() else 0) | (4 if timers else 0)
		var dirty := active | _previous_layers
		_previous_layers = active
		if dirty & 1: _local_shots.queue_redraw()
		if dirty & 2: _shots.queue_redraw()
		if dirty & 4: _timers.queue_redraw()
	else:
		_paint_weapon_fx(self, FX_GROUND)
		_shots.queue_redraw()
		_timers.queue_redraw()


var _previous_layers := 7


func _paint_timers() -> void:
	for e: Array in wfx:
		if int(e[0]) == 8:
			var left := _plant_left(e[1], e[2], e[3])
			if left > 0:
				if _local_shots:
					jelly_hazards.warning(_timers, e[1], Weapons.area("bomb", int(e[2].x)), COLS * CELL, 0, true, rows * CELL)
				jelly_hazards.plant_timer(_timers, e[1], left, UiKit.font_extra())


func _shot_binding(effect: Array) -> Array:
	for entry: Array in _gear_fx_levels:
		if is_same(entry[0], effect):
			return entry
	return []


func _rec_array_fx(key: String, effect: Array) -> void:
	# Optional seat on the network event only. Keep the four-field effect intact.
	if key == "wfx" and net_role == NET_HOST and _local_shots:
		var binding := _shot_binding(effect)
		if not binding.is_empty() and is_instance_valid(binding[2]):
			_rec_fx(["ar", key, effect.duplicate(true), cats.find(binding[2])])
			return
	super(key, effect)


func bind_remote_shot(effect: Array, seat: int) -> void:
	if _local_shots and seat >= 0 and seat < cats.size():
		var cat: Player = cats[seat]
		_gear_fx_levels.append([effect, cat._held_lv(), cat])


func _shot_socket(e: Array, fallback: Vector2) -> Vector2:
	var owner: Player
	var binding := _shot_binding(e)
	if binding.size() > 3:
		return binding[3]
	if not binding.is_empty() and is_instance_valid(binding[2]):
		owner = binding[2]
	# Older hosts omit the seat. Only use an unambiguous active tool.
	if owner == null and puppet:
		for c: Player in cats:
			if c.alive and Weapons.CODE.get(c._held_id(), -1) == int(e[0]) and c.gear_pose.age < c.gear_pose.hold + 0.23:
				if owner != null:
					return fallback
				owner = c
	if owner == null or not owner.alive or owner.visual_width <= 0 or Weapons.CODE.get(owner._held_id(), -1) != int(e[0]):
		return fallback
	if not _draw_ports.has(owner):
		_draw_ports[owner] = owner.tool_socket()
	var port: Vector2 = _draw_ports[owner]
	if int(e[0]) not in [3, 7] and port.distance_to(fallback) > CELL * 1.5:
		return fallback
	# Released shots must not follow a moving cat. The hook stays attached.
	if int(e[0]) != 3 and not binding.is_empty() and float(e[3]) >= 0.063:
		binding.append(port)
	return port


# 방해 칸의 실제 위치는 ride가 관리하고, 그릴 때만 받침과 같은 변환을 쓴다.
var _jam_poses := {}


func _loose_draw_pose(cells: Array, gone: int, pose: Transform2D) -> void:
	if _jam_poses.is_empty():
		return
	for i in cells.size():
		if gone & (1 << i):
			continue
		var above: Vector2i = cells[i] + Vector2i.UP
		while _jam_poses.has(above):
			_jam_poses[above] = pose
			above += Vector2i.UP


func _block_draw_window() -> Rect2:
	if mode != Mode.ENDLESS or cam == null or jelly_hazards == null or not (solo or cats.size() == 4):
		return Rect2()
	# Recompute on every paint, with one extra cell beyond the full viewport.
	var view := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	return view.grow(CELL)

func _draw() -> void:
	_jam_poses.clear()
	for r: Dictionary in ride:
		# 온라인 수신 시에도 자유 낙하 중인 소수점 위치는 받침에 붙이지 않는다.
		if float(r.v) == 0.0 and float(r.y) == roundf(float(r.y)):
			_jam_poses[Vector2i(int(r.x), int(r.y))] = Transform2D.IDENTITY
	super()
	if haz != null:
		for cell: Vector2i in haz.spike_pops:
			if _block_window.has_area() and not _block_window.intersects(_cell_rect(cell).grow(CELL * 2.0)):
				continue
			_faces.burst(self, _cell_rect(cell), haz.spike_pops[cell])
	for r: Dictionary in ride:
		var cell := Vector2(float(r.x), float(r.y))
		var pose: Transform2D = _jam_poses.get(Vector2i(cell), Transform2D.IDENTITY)
		if _block_window.has_area() and not _block_window.intersects(pose * Rect2(cell * CELL, Vector2.ONE * CELL)):
			continue
		draw_set_transform_matrix(pose)
		_paint_jam(cell * CELL)
	if not ride.is_empty():
		draw_set_transform(Vector2.ZERO)
	if treats != null:
		treats.draw(self)
	var shown: Dictionary = bar
	if shown.is_empty():
		return
	var y := float(shown.y) * CELL
	# Study 135. Only the preview is pinned to the visible well. shown.y stays authoritative.
	var top := _view_top_y()
	var shown_y := maxf(y, top)
	var supports := _jam_supports(floori(float(shown.y)))
	var crowded: bool = jelly_hazards != null and (not bomb_fuse.is_empty() or not bomb_drops.is_empty() or (haz != null and not haz.spike_life.is_empty()))
	var seam := _jam_blend_weight()
	if int(shown.s) == JAM_WARN_S:
		var age := float(shown.t)
		var left := BR.BAR_WARN - age
		var unit := jam_ui_scale() / maxf(get_global_transform_with_canvas().x.length(), 0.001)
		var row := lerpf(top + 64.0 * unit, shown_y, smoothstep(0.0, 0.12, 0.12 - left))
		var bottom := _view_bottom_y()
		var blink := 0.5 + 0.5 * sin(age * TAU * 3.0)
		var pulse := fposmod(age * 1.9, 1.0)
		var alpha := (0.42 + 0.58 * sin(PI * pulse)) * clampf(left * 10.0, 0.0, 1.0)
		for x in COLS:
			if shown.holes.has(x):
				continue
			if jelly_hazards != null:
				var support := _jam_land_row(x, floori(float(shown.y)), supports)
				_draw_danger_column(x, top, minf(bottom, (support + 1) * CELL), blink, crowded, seam)
			else:
				draw_rect(Rect2(x * CELL, top, CELL, bottom - top), Color(1.0,0.25,0.2,0.08 + 0.08 * blink))
			_paint_jam(Vector2(x * CELL, row))
			var center := Vector2((x + 0.5) * CELL, row + CELL + (10.0 + 25.0 * pulse) * unit)
			var half := CELL * (0.21 if crowded else 0.18)
			var points := PackedVector2Array([center + Vector2(-half,-0.35*half),
					center + Vector2(0,0.38*half), center + Vector2(half,-0.35*half)])
			for pass_id in 2:
				var width := (9.0 if pass_id == 0 else 4.6) * unit
				var col := Color("111840") if pass_id == 0 else Color("ff9878")
				if crowded and pass_id == 1:
					col = Color("ffe9aa")
				col.a = lerpf(alpha, clampf(left * 10.0, 0.0, 1.0), 0.45) if crowded else alpha
				draw_polyline(points,col,width,true)
				draw_circle(points[0],width*0.5,col,true,-1,true)
				draw_circle(points[2],width*0.5,col,true,-1,true)
		return
	# During descent use a steady wash only, stopping at each column's own support.
	var start := shown_y + CELL
	var bottom_y := _view_bottom_y()
	var below_view := ceili(bottom_y / CELL) + 1
	# Coalesce adjacent warnings only when the visible lower edge is identical.
	var begin := 0
	var end_y := start
	var first := floori(float(shown.y))
	for x in range(COLS + 1):
		var stop := start
		if x < COLS and not shown.holes.has(x):
			supports[x] = mini(supports[x], below_view)
			stop = minf(bottom_y, (_jam_land_row(x, first, supports) + 1) * CELL)
		if stop == end_y and seam <= 0.0:
			continue
		if end_y > start:
			var width := (x - begin) * CELL
			if jelly_hazards != null:
				_draw_danger_column(begin, start, end_y, 0.5, crowded, seam, width)
			else:
				draw_rect(Rect2(begin * CELL, start, width, end_y - start), Color(1, 0.24, 0.22, 0.115))
		begin = x
		end_y = stop
	# Paint the atlas together after all warning rectangles.
	for x in COLS:
		if not shown.holes.has(x):
			_paint_jam(Vector2(x * CELL, shown_y))


# The background shader spans 18 rows, with a half-blend on each side of a seam.
func _jam_blend_weight() -> float:
	if jelly_hazards == null or ascent_view == null or not ascent_view.visible:
		return 0.0
	var height := ascent_view.rise
	var zone := AscentView.Route.zone(height)
	var local := fposmod(height, AscentView.Route.CYCLE) - float(AscentView.Route.START[zone])
	var distance := AscentView.Route.span(zone) - local
	if zone != 0 or height >= AscentView.Route.CYCLE:
		distance = minf(local, distance)
	return 1.0 - smoothstep(9.0, 9.0 + AscentView.Route.BLEND * 0.5, distance)


func _draw_danger_column(x: int, top: float, bottom: float, blink: float, crowded: bool, seam: float, width := CELL) -> void:
	if bottom <= top:
		return
	draw_rect(Rect2(x * CELL, top, width, bottom - top), Color(1, 0.22, 0.14, 0.035 + 0.07 * blink))
	# Crossfade instead of stacking two red washes. Keep the line inside the unsafe cell.
	var zone := Rect2(x * CELL, top, width, bottom - top)
	if crowded and seam < 1.0:
		draw_rect(zone, Color(1, 0.13, 0.06, (0.052 + 0.034 * blink) * (1.0 - seam)))
	if seam > 0.0:
		draw_rect(zone, Color("750e38", (0.13 + 0.03 * blink) * seam))
		for dx in [-1, 1]:
			if bar.holes.has(x + dx):
				var at := Vector2((x + 0.5) * CELL + dx * (CELL * 0.5 - 3), top)
				draw_line(at, at + Vector2(0, bottom - top), Color("ff806d", (0.38 + 0.25 * blink) * seam), 4, true)
	draw_rect(Rect2(x * CELL, top, width, minf(150, bottom - top)), Color(1, 0.32, 0.23, 0.1))


func jam_ui_scale() -> float:
	var vp := get_viewport_rect().size
	return minf(minf(vp.x,vp.y) / 591.0, get_global_transform_with_canvas().x.length() * CELL / 40.0)


## 온라인 방장 → 따라가는 기기 (coop_online "st" 의 "jb").
func jam_pack() -> Dictionary:
	var hb := 0
	if not bar.is_empty():
		for x: int in bar.holes:
			hb |= 1 << x
	var rd: Array = []
	for r: Dictionary in ride:
		rd.append_array([int(r.x), snappedf(float(r.y), 0.01)])
	return {"b": [] if bar.is_empty() else [snappedf(float(bar.y), 0.01), int(bar.s), snappedf(float(bar.t), 0.01), hb],
			"r": rd}


func jam_apply(jb: Dictionary) -> void:
	var b: Array = jb.get("b", [])
	if b.size() >= 4:
		var holes := {}
		for x in COLS:
			if int(b[3]) & (1 << x):
				holes[x] = true
		if bar.is_empty():
			GameState.haptic(0.35, 0.12)  # 소리는 방장 판 흐름(fx "sf")으로 온다
		bar = {"y": float(b[0]), "s": int(b[1]), "t": float(b[2]), "v": 0.0, "gaps": {}, "holes": holes}
	else:
		bar = {}
	ride = []
	var rd: Array = jb.get("r", [])
	for j in range(0, rd.size() - 1, 2):
		ride.append({"x": int(rd[j]), "y": float(rd[j + 1]), "v": 0.0})
	queue_redraw()


const PlayArt := preload("res://mobile/coop/play_art.gd")

func _draw_block(p: Vector2, color: Color, kind: String = "") -> void:
	if kind == GARBAGE:
		_paint_jam(p, Color(1,1,1,color.a))
		return
	if kind == SPIKE_CELL and haz != null:
		return  # hazards draws the face and its rising heat.
	var tile: Texture2D = PlayArt.TILES.get(kind)
	if tile == null:
		super(p, color, kind)
		return
	# Only carry the relative warning/landing flash and opacity onto the pre-coloured tile.
	var base: Color = Board.COLORS[kind]
	var tint := Color(color.r / base.r, color.g / base.g, color.b / base.b, color.a)
	draw_texture_rect(tile, Rect2(p, Vector2.ONE * CELL), false, tint)


# 멀티플레이 광석 B안. 광석 추첨·보상 및 네트워크 상태와 무관한 표시 전용 효과.
func _draw_ore(center: Vector2, alpha := 1.0) -> void:
	if solo:
		return
	var ink := Color("101643")
	var edge := PackedVector2Array([Vector2(-25,-6), Vector2(-13,-18), Vector2(13,-18),
			Vector2(25,-6), Vector2(0,21), Vector2(-25,-6)])
	# Keep the current piece transform for both the gem and all cells after it.
	var local := Transform2D(0.0, center)
	edge = local * edge
	draw_colored_polygon(edge.slice(0,5), Color("ff9722", alpha))
	draw_colored_polygon(edge.slice(0,4), Color("fff38e", alpha))
	draw_colored_polygon(local * PackedVector2Array([Vector2(-12,-6),Vector2(0,-17),Vector2(12,-6),Vector2(0,18)]), Color("ffcf21", alpha))
	draw_colored_polygon(local * PackedVector2Array([Vector2(-16,-6),Vector2(-5,-17),Vector2(2,-17),Vector2(-9,-6)]), Color(1,1,1,alpha))
	ink.a = alpha
	draw_polyline(edge, ink, 4.0, true)
	var phase := fposmod(_ore_clock + floorf(center.x / CELL) * 0.31, 2.8)
	if phase < 0.44:
		var shine := sin(PI * phase / 0.44)
		if shine <= 0.06: return
		local = Transform2D(0.0, Vector2.ONE * shine, 0.0, center + Vector2(15,-16))
		draw_colored_polygon(local * PackedVector2Array([Vector2(0,-13),Vector2(3,-3),Vector2(11,0),Vector2(3,3),
				Vector2(0,13),Vector2(-3,3),Vector2(-11,0),Vector2(-3,-3)]), Color(1,1,1,alpha * shine))


# 시작 발판 ②. 같은 그리기 경로를 쓰는 피버 암반은 기존 그림을 유지한다.
var _floor_layers: Array[StyleBoxFlat] = []

func _draw_bedrock(c: Vector2i) -> void:
	if c.y != rows:
		super(c)
		return
	if _floor_layers.is_empty():
		for i in 3:
			var layer := StyleBoxFlat.new()
			layer.bg_color = [Color("465983"), Color("7189b4"), Color("c2e8ff")][i]
			layer.set_corner_radius_all(3 if i == 2 else 5)
			_floor_layers.append(layer)
	var cell := _cell_rect(c)
	draw_rect(cell, Color("10153e"))
	draw_style_box(_floor_layers[0], Rect2(cell.position + Vector2(2,4), Vector2(CELL - 4, CELL - 8)))
	draw_style_box(_floor_layers[1], Rect2(cell.position + Vector2(2,4), Vector2(CELL - 4, 44)))
	draw_style_box(_floor_layers[2], Rect2(cell.position + Vector2(1,3), Vector2(CELL - 2, 9)))


func _paint_jam(p: Vector2, tint := Color.WHITE) -> void:
	var rect := Rect2(p, Vector2.ONE * CELL)
	_faces.paint(self, rect, true, _nearest_cat_gaze(rect.get_center()), tint)


func _nearest_cat_gaze(origin: Vector2) -> Vector2:
	var nearest := INF
	var target := Vector2.ZERO
	for cat: Player in cats:
		if not is_instance_valid(cat) or not cat.alive:
			continue
		var offset := cat.position - origin
		var distance_sq := offset.length_squared()
		if distance_sq < nearest:
			nearest = distance_sq
			target = offset
	return target.normalized()


func paint_spike_face(node: CanvasItem, rect: Rect2, _alpha: float, preview := false, left := 8.0, mask := 0) -> void:
	var gaze := Vector2.ZERO if preview else _nearest_cat_gaze(rect.get_center())
	_faces.spike(node, rect, gaze, preview, left, mask)


var _dynamite := preload("res://mobile/coop/dynamite_art.gd").new()

func _draw_armed_drop(center: Vector2, left: float) -> void:
	_dynamite.draw(self, center, CELL, left, 1.0, rows * CELL)


func _draw_bombs() -> void:
	for c: Vector2i in bomb_fuse:
		_dynamite.draw(self, _cell_rect(c).get_center(), CELL, maxf(0.0, bomb_fuse[c]), 1.0, rows * CELL)

func _paint_bomb(_tex: Texture2D, r: Rect2, a: float, _tint := Color.WHITE) -> void:
	_dynamite.draw(self, r.get_center(), CELL, -1.0, a)

# The dynamite already displays the warning in its timer window.
func _bomb_digit(s: String, at: Vector2, size := 46) -> void:
	if s != "!":
		super(s, at, size)


# Study 130. Both modes use the original gameplay events and their clocks.
const SUPPORT_SHEET := preload("res://mobile/coop/support_fx.png")

func _support_frame(origin: Vector2, size: Vector2, columns: int, frame: int, at: Vector2, scale_px: float, opacity := 1.0, canvas: CanvasItem = self) -> void:
	var src := Rect2(origin + Vector2(frame % columns, floori(float(frame) / columns)) * size, size)
	var extent := size * (CELL / scale_px)
	canvas.draw_texture_rect_region(SUPPORT_SHEET, Rect2(at - extent * 0.5, extent), src, Color(1,1,1,opacity))

func _draw_star(at: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.UP.rotated(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.29))
	if radius > 5.0:
		draw_polyline(points + PackedVector2Array([points[0]]), Color("172345", tint.a * 0.95), 4.0 * tint.a, true)
	draw_colored_polygon(points, tint)


func _draw_hit_art(at: Vector2, t: float, art: int) -> void:
	if not solo and art == HitArt.WEAPON and sparks.size() > 6:
		if t < 0.75:
			draw_circle(at, 12.0 * (1.0 - t), Color(1.0, 0.93, 0.65, 1.0 - t))
		return
	if t >= 1.0:
		return
	var out := 1.0 - pow(1.0 - t, 3.0)
	var alpha := 1.0 - smoothstep(0.22, 1.0, t)
	var ivory := Color("fffbe1", alpha)
	if art == HitArt.WEAPON:
		for i in 6:
			var dir := Vector2.UP.rotated(i * TAU / 6)
			draw_line(at + dir * (12 + out * 32), at + dir * (18 + out * 46), Color("62eaff", alpha), 5 * alpha + 0.1, true)
		_draw_star(at, 43 * (1.0 - t) + 0.3, ivory)
	else:
		for i in 4:
			var dir := Vector2.UP.rotated(PI * 0.25 + i * PI * 0.5)
			var p := at + dir * (16 + out * 29)
			var h := 19 * (1.0 - t) + 0.2
			draw_circle(p, h * 0.55, Color("202453", alpha), true, -1, true)
			draw_circle(p, h * 0.42, Color("ffce4b", alpha), true, -1, true)
			draw_circle(p - Vector2.ONE * h * 0.14, h * 0.12, ivory, true, -1, true)
		_draw_star(at, 32 * (1.0 - t) + 0.3, ivory)


const CHAIN_COLORS := [Color("ffda52"), Color("55f5ec"), Color("ff92db")]

func _draw_row_flash(w: float) -> void:
	if jelly_hazards == null:
		super(w)
		return
	for e: Array in row_flash:
		var stage := clampi(int(e[2]), 1, 3) if e.size() > 2 and e[2] is int else 1
		var t := clampf(float(e[1]) / ROW_FLASH_TIME, 0.0, 1.0)
		var mid := Vector2(w * 0.5, (float(e[0]) + 0.5) * CELL)
		var out := 1.0 - pow(1.0 - t, 2.0)
		var alpha := 1.0 - smoothstep(0.32, 1.0, t)
		var tint := Color(CHAIN_COLORS[stage - 1], alpha)
		var cream := Color("fffbe3", alpha)
		var edge := Vector2(w * 0.5 - 7, 0)
		var h := 24 * (1.0 - out) + 1
		if not booms.is_empty():
			h *= 0.54
			cream.a *= 0.78
			tint.a *= 0.82
			alpha *= 0.84
		draw_line(mid - edge, mid + edge, Color("172345", alpha), h * 1.8 + 5 * alpha, true)
		draw_line(mid - edge, mid + edge, tint, h * 1.8, true)
		draw_line(mid - edge, mid + edge, cream, h, true)
		for side in [-1, 1]:
			draw_circle(mid + side * edge, minf(8, h * 0.9), tint, true, -1, true)
			_draw_star(mid + Vector2(side * (8 + 295 * out), 0), 32 * alpha + 1, cream)
		for i in stage:
			_draw_star(mid + Vector2((i - (stage - 1) * 0.5) * 33, -52 - 18 * out), 18 * alpha + 0.1, tint)


func _draw_shards() -> void:
	if jelly_hazards == null:
		super()
		return
	if shards.is_empty():
		return
	var low := _view_top_y() - CELL
	var high := _view_bottom_y() + CELL
	for sh in shards:
		if sh[0].y < low or sh[0].y > high:
			continue
		var t := clampf(float(sh[2])/SHARD_TIME, 0.0, 1.0)
		var tint: Color = sh[3]
		tint.a = clampf((1.0-t)/0.3, 0.0, 1.0)
		var size := Vector2.ONE * float(sh[4]) * 2.6 * (1.0-0.35*t)
		if sh.size() > 6:
			size *= 0.78
			tint.a *= 1.0 - smoothstep(0.28, 0.94, t)
		if not booms.is_empty() and sh.size() > 6 and sh[6] == HitArt.ROW:
			size *= 0.8
			tint.a *= 0.77
		var rect := Rect2(-size*0.5, size)
		draw_set_transform(sh[0], sh[5])
		draw_texture_rect_region(SUPPORT_SHEET, rect, Rect2(0,1536,96,96), tint)
		draw_texture_rect_region(SUPPORT_SHEET, rect, Rect2(96,1536,96,96), Color(1,1,1,tint.a))
	draw_set_transform(Vector2.ZERO)

func _draw_gust_fx(a: Vector2, b: Vector2, age: float, gear_level: int, ci: CanvasItem, port: Vector2) -> void:
	if jelly_hazards == null:
		super(a,b,age,gear_level,ci,port)
		return
	var k := clampf(age/Weapons.GUST_FX_TIME,0.0,1.0)
	var frame := mini(17,int(k*18))
	var dir := (b-a).normalized() if a != b else Vector2.UP
	# Two independent axes: the muzzle jet and the target's actual displacement.
	var source := port if port != a else a - dir * CELL * 1.2
	var reach := maxf(CELL, (b-source).dot(dir))
	var along := reach * smoothstep(0.018,0.14,age)
	var tip := source + dir * along
	if along > 0.5:
		ci.draw_set_transform(tip, dir.angle(), Vector2(along/(6.2*CELL),0.86))
		_support_frame(Vector2(0,768),Vector2(320,100),3,frame,Vector2(-3.1*CELL,0),48.0,1.0,ci)
	if absf(dir.x)>0.5:
		ci.draw_set_transform(b,dir.angle(),Vector2(a.distance_to(b)/(6.2*CELL),0.62))
		_support_frame(Vector2(0,768),Vector2(320,100),3,frame,Vector2(-3.1*CELL,0),48.0,0.62,ci)
	ci.draw_set_transform(b,dir.angle())
	_support_frame(Vector2(960,768),Vector2(144,144),4,frame,Vector2.ZERO,43.0,1.0,ci)
	ci.draw_set_transform(Vector2.ZERO)

func _draw_drill_fx(a: Vector2, b: Vector2, age: float, gear_level: int, ci: CanvasItem, port: Vector2) -> void:
	if jelly_hazards == null:
		super(a,b,age,gear_level,ci,port)
		return
	var travel := maxf(a.distance_to(b)*Weapons.DRILL_GAP/CELL,0.001)
	var fade := clampf(1.0-(age-travel)/WFX_HOLD,0.0,1.0)
	var dir := (b-a).normalized() if a != b else Vector2.DOWN
	var t := clampf((age-0.035)/maxf(0.001,travel-0.035),0.0,1.0)
	var head := port.lerp(b,t)
	var alpha := fade*smoothstep(0.035,0.086,age)
	ci.draw_set_transform(head,dir.angle())
	var tex := Weapons.icon_tex("drill",gear_level)
	if tex != null and alpha > 0:
		var radius := 13.0+sin(age*92.0)*1.6
		ci.draw_texture_rect_region(tex,Rect2(-30,-radius,32,2*radius),Rect2(113,44,76,73),Color(1,1,1,alpha))
		ci.draw_line(Vector2(-30,-radius),Vector2(-30,radius),Color("171933",alpha),3.0,true)
		for i in 2:
			var u := fposmod(age*10.0+i*0.5,1.0)
			ci.draw_line(Vector2(-26+18*u,-7+6*u),Vector2(-22+18*u,-3+4*u),Color(1,1,1,alpha*sin(PI*u)),2.7,true)
	_support_frame(Vector2(0,1368),Vector2(120,80),8,int(age*3.9*16)%16,Vector2(-0.55*CELL,0),47.0,alpha,ci)
	ci.draw_set_transform(Vector2.ZERO)

# 상단 HUD 뒤에서 진입한다. 생성 행, 낙하 시계와 충돌 좌표는 그대로 둔다.
const TOP_ENTRY_TIME := 0.14

func _uses_jelly_fall() -> bool:
	return (solo or cats.size() == 4) and no_spin and entry_style == DEFAULT_ENTRY and portrait_top > 0


func _piece_entry_transform(age: float, cells: Array) -> Transform2D:
	if not _uses_jelly_fall():
		return super(age, cells)
	# 분리 프레임에는 loose 쪽 시계가 한 번 더 진행된다.
	var elapsed := age if puppet else minf(age, entry_age)
	if elapsed >= TOP_ENTRY_TIME or cells.is_empty():
		return Transform2D.IDENTITY
	var top := (get_global_transform_with_canvas().affine_inverse() * Vector2(0, portrait_top)).y
	var bottom := top
	for cell: Vector2i in cells:
		bottom = maxf(bottom, (cell.y + 1) * CELL)
	var remaining := 1.0 - elapsed / TOP_ENTRY_TIME
	return Transform2D(0.0, Vector2.UP * (bottom - top) * remaining * remaining)
