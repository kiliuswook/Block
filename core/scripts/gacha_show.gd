extends Control
## 뽑기 진행 연출 — 상점에서 뽑기를 누르면 화면 전체를 덮는 한 편짜리 연출.
## 그날 첫 뽑기는 앞부분(등장~손잡이)이 대표 냥이가 나오는 5초 시작 연출(INTRO)로 바뀐다.
## 기계 등장 → 재화 투입 → 손잡이 세 번 → 캡슐 배출 → (한 장) 캡슐 개봉·냥이 획득
##                                              → (여러 장) 캡슐이 날아올라 결과 트레이로.
## 코드로 그린다 — 가로·세로 같은 코드, 웹·모바일에서도 가볍다. 단 모바일 세로 로비는
## 일반 기계(하늘색) 뽑기의 앞부분(등장~캡슐 배출)을 영상으로 바꾼다(video_path, VIDEO 국면):
## 영상 끝의 흰 화면에서 한 장은 OPEN, 여러 장은 결과 트레이로 잇는다.
## class_name 없음 — title.gd 가 preload 로 쓴다.

signal finished

# Optional portrait presentation. The purchase and the pull belong to Title.
var classic: Control

const UiKit := preload("res://core/scripts/ui_kit.gd")
const Machine := preload("res://core/scripts/gacha_machine.gd")
const VideoCover := preload("res://core/scripts/video_cover.gd")
const Weapons := preload("res://core/scripts/weapons.gd")

enum { IN, COIN, CRANK, INTRO, DROP, LAUNCH, WAIT, SHAKE, OPEN, VIDEO }

## 국면별 길이 (초). DROP 은 장수에 따라 늘고, WAIT 는 저절로 열리기까지의 시간.
const T_IN := 0.42
const T_COIN := 0.42
const T_CRANK := 1.2
const T_DROP := 0.62
const DROP_STEP := 0.09
const T_LAUNCH := 0.46
const LAUNCH_STEP := 0.035
const T_WAIT := 1.1
const T_SHAKE := 0.72
const SHOW_LOCK := 0.45  # 열린 뒤 이만큼은 누르기를 받지 않는다 (실수로 넘김 방지)
const CRANKS := 3
const ZOOM_STEP := 0.045  # 손잡이 한 번에 다가가는 정도
const DROP_SQ := -0.05  # DROP 첫 프레임의 눌림

## 시작 연출(INTRO) 컷이 끝나는 시각 (초).
const G1 := 0.6  # 기계 확대
const G2 := 1.4  # 냥이 등장 · 동전 헤딩
const G3 := 2.8  # 손잡이 세 번
const G4 := 3.8  # 두근두근
const G5 := 4.6  # 덜컹
const G6 := 5.0  # 넘김 (DROP 첫 프레임과 같은 구도로 정지)
const HEAD_AT := 0.92  # 냥이가 동전을 머리로 받는 시각
const COIN_IN := 1.22  # 동전이 투입구에 들어가는 시각
const GRAB_AT := 1.16  # 손잡이로 뛰어오르기 시작
const GLOW_AT := 3.32  # 한 알이 빛나기 시작 (등급이 오르면 금빛도 여기서)
const SWIRL_T := 0.55
const ASIDE_AT := 4.12  # 냥이가 기계 옆으로 비켜나기 시작
const INTRO_DROP_ZOOM := 0.085  # 시작 연출이 넘겨줄 때의 다가감 (멈춰 있어도 기계 꼭지가 안 잘린다)
const SHAKE_LEN := 0.15  # 덜컹의 화면 흔들림

## 영상 연출 (VIDEO): 이 기계 뽑기에서만, 영상이 안 끝나면 VIDEO_MAX 초에 끊는다.
const VIDEO_MODE := 0  # GameState.GACHA_RANDOM
const VIDEO_MAX := 8.0
const VIDEO_WHITE := 0.45  # 영상 끝 흰 화면이 걷히는 시간
## 무음 영상에 얹는 효과음 [시각(초), 이름, 높이] — 동전 · 손잡이 · 덜컹 · 캡슐 · 이음매 빛.
const VIDEO_CUES := [[0.45, "gold", 1.0], [1.5, "crank", 1.0], [1.85, "impact", 1.0],
		[3.0, "lock", 1.1], [4.3, "crank", 1.4]]

## 기계별 배경 [바탕, 빛살] — 랜덤 하늘 · 선택 산호 · 캔 보라 · 장비 보라(캔 기계 그림을 쓴다),
## 등급이 오르면 금빛.
const BG := [[Color("4fc3f7"), Color("8bdcff")], [Color("ff7b7d"), Color("ffa9a6")],
		[Color("8a63e8"), Color("ab8bf6")], [Color("8a63e8"), Color("ab8bf6")]]
const BG_GOLD := [Color("ffbe2e"), Color("ffdf7a")]
const CONFETTI := [Color("ff5355"), Color("ffe040"), Color("a8e63a"), Color("5cc4ea"),
		Color("fd699e"), Color("ffffff")]

## 아래통 안쪽 테 색 (title.gd RESULT_CAP_COLORS 와 같은 피그마 값).
const CAP_RIM := {"red": Color("fb1e2c"), "orange": Color("fd831c"), "blue": Color("1cb5fc"),
		"navy": Color("4c5aca"), "purple": Color("a445f4"), "green": Color("51db69"),
		"yellow": Color("fdd020"), "mint": Color("a9fad2"), "pink": Color("fd699e"),
		"cream": Color("fcefc9")}

var machine: RefCounted
var pull: Array = []
var mode := 0
var phase := IN
var t := 0.0  # 이 국면에서 흐른 시간
var _clock := 0.0  # 연출 전체 시간 (빛살 회전용)
var _from := Rect2()
var _gold := 0.0  # 금빛으로 물든 정도 (등급이 오르는 뽑기의 예고)
var _cranked := 0
var _landed := 0
var _shook := 0
var _cat: Control  # 냥이만 따로 — 하얗게 번쩍이는 modulate 를 걸려고
var _front: Control  # 캡슐 앞쪽 · 글자 · 종이 조각 · 번쩍임
var _skip: Button
var _intro := false  # 이번 연출이 5초 시작 연출로 시작했나 (냥이가 LAUNCH 까지 남는다)
var _skin: Dictionary = {}  # 대표 냥이
var _clunked := 0
var _pick_from := Vector2.ZERO  # 빛나는 캡슐이 떠나는 자리 (기계 그림 좌표)
var _pick_rot := 0.0
var _cue := 0  # 이번 국면에서 이미 낸 소리·사건 번호
## 점검용: 1 = 시작 연출 강제, 0 = 짧은 연출 강제, -1 = 그날 첫 뽑기에만 (기본).
var force_intro := -1
## 일반 기계 뽑기 영상 경로 (모바일 세로 타이틀이 넣는다, 비면 코드 연출만).
var video_path := ""
var _vid: Control


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("ui_dim", true)  # 화면을 다 덮는 연출 판 — 간격 감사·측정이 뒤 로비를 보지 않게 (2026-12-25)
	visible = false
	_cat = _layer(_draw_cat)
	_front = _layer(_draw_front)
	_skip = Button.new()
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.text = tr("SHOP_GACHA_SKIP")
	UiKit.btn_normal(_skip, 28)
	_skip.pressed.connect(func() -> void:
		Sfx.play("click")
		skip())
	add_child(_skip)
	UiKit.grow_hit(_skip, 120.0, 40.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX)


func _layer(painter: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: painter.call(c))
	add_child(c)
	return c


## 연출 시작. from = 상점에 서 있던 기계 그림의 자리 (이 컨트롤 좌표).
func play(hits: Array, m: int, from: Rect2) -> void:
	if is_instance_valid(classic):
		pull = hits
		mode = m
		get_viewport().gui_release_focus()
		show()
		classic.begin_draw(hits)
		return
	pull = hits
	mode = m
	machine = Machine.new(m)
	_from = from
	_clock = 0.0
	_gold = 0.0
	_cranked = 0
	_landed = 0
	_shook = 0
	_skip.size = Vector2(200.0, 64.0)
	# 세로 폰은 위쪽에 노치·펀치홀이 있다 — 안전 여백 상한(높이의 8%) 아래에 둔다.
	_skip.position = Vector2(size.x - 200.0 - 52.0, 60.0 if size.x > size.y else size.y * 0.085)
	_skip.visible = true
	get_viewport().gui_release_focus()
	visible = true
	_clunked = 0
	_cue = 0
	if video_path != "" and m == VIDEO_MODE and force_intro < 0 and _start_video():
		return  # 영상이 시작 연출(INTRO)과 짧은 연출(IN~LAUNCH)을 대신한다 — 그날 첫 뽑기 기록도 건드리지 않는다
	_intro = GameState.claim_gacha_intro() if force_intro < 0 else force_intro == 1
	_skin = GameState.cat_skin(GameState.featured_cat()) if _intro else {}
	_go(INTRO if _intro else IN)
	Sfx.play("dash", 0.8)


func single() -> bool:
	return pull.size() == 1


## 등급이 오르거나 이번 주 픽업 냥이가 나온 뽑기가 섞였나 (금빛 연출).
func lucky() -> bool:
	return pull.any(func(h: Dictionary) -> bool:
			return bool(h.grade_up) or bool(h.get("pickup", false)))


## 이번 주 픽업 냥이가 나왔나 (선택 뽑기).
func pickup() -> bool:
	return pull.any(func(h: Dictionary) -> bool: return bool(h.get("pickup", false)))


## 끝까지 건너뛰기 — 한 장은 열린 모습으로, 여러 장은 바로 결과 트레이로.
func skip() -> void:
	if is_instance_valid(classic):
		classic.skip_show()
		return
	if not visible:
		return
	if phase == VIDEO:
		_end_video()
		return
	if single() and phase < OPEN:
		_go(OPEN)
	else:
		finish()


## 화면을 누름 — 다음 장면으로.
func tap() -> void:
	if is_instance_valid(classic):
		classic.touch_draw()
		return
	if not visible:
		return
	if phase == VIDEO:
		_end_video()  # 영상 건너뛰기 = 곧바로 결과 공개
		return
	if phase == INTRO:
		if t < G5:
			_end_intro()  # 넘김 장면(G6)으로
		else:
			_go(DROP)
	elif phase < WAIT:
		if single():
			_go(WAIT)
		else:
			finish()
	elif phase == WAIT:
		_go(SHAKE)
	elif phase == SHAKE:
		_go(OPEN)
	elif t > SHOW_LOCK:
		Sfx.play("click")
		finish()


func finish() -> void:
	if _vid != null and phase == VIDEO:
		_vid.queue_free()
		_vid = null
		phase = OPEN
	if not visible:
		return
	visible = false
	finished.emit()


func _go(p: int) -> void:
	phase = p
	t = 0.0
	if p >= WAIT and lucky():
		_gold = 1.0
	match p:
		COIN:
			Sfx.play("gold")
		LAUNCH:
			Sfx.play("puff", 1.3)
		OPEN:
			_skip.visible = false
			Sfx.play("capsule")
			Sfx.play("record" if lucky() else "reveal")
			if pickup():
				Sfx.play("milestone")
				Sfx.play("fever")
			GameState.haptic(0.9 if pickup() else (0.5 if lucky() else 0.3), 0.35 if pickup() else 0.2)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tap()


func _process(delta: float) -> void:
	if is_instance_valid(classic):
		if visible:
			classic.tick_draw(delta)
		return
	if not visible:
		return
	var d := minf(delta, 0.05)
	t += d
	_clock += d
	if phase <= LAUNCH and not (phase == INTRO and t >= G5):
		machine.step(d)
	match phase:
		IN:
			if t >= T_IN:
				_go(COIN)
		COIN:
			if t >= T_COIN:
				_go(CRANK)
		CRANK:
			_tick_crank(d)
		INTRO:
			_tick_intro(d)
		DROP:
			var down := 0
			for i in pull.size():
				if t >= i * DROP_STEP + T_DROP * 0.55:
					down += 1
			if down > _landed:
				_landed = down
				Sfx.play("lock", 0.95 + 0.05 * down)
			if t >= (pull.size() - 1) * DROP_STEP + T_DROP + 0.2:
				_go(LAUNCH)
		LAUNCH:
			if t >= T_LAUNCH + (pull.size() - 1) * LAUNCH_STEP:
				if single():
					_go(WAIT)
				else:
					finish()
					return
		VIDEO:
			while _cue < VIDEO_CUES.size() and t >= float(VIDEO_CUES[_cue][0]):
				Sfx.play(str(VIDEO_CUES[_cue][1]), float(VIDEO_CUES[_cue][2]))
				_cue += 1
			return  # 그림은 영상이 맡는다
		WAIT:
			if t >= T_WAIT:
				_go(SHAKE)
		SHAKE:
			var n := int(t / (T_SHAKE / 3.0)) + 1
			if n > _shook and n <= 3:
				_shook = n
				Sfx.play("crank", 1.0 + 0.2 * n)
				GameState.haptic(0.1 * n, 0.05)
			if t >= T_SHAKE:
				_go(OPEN)
	queue_redraw()
	_cat.queue_redraw()
	_front.queue_redraw()


## 손잡이 — 한 칸(120도)씩 세 번 걸리며 돌고, 그때마다 캡슐이 들썩인다.
func _tick_crank(d: float) -> void:
	var n := _turn_dial()
	if n == CRANKS and lucky():
		if _cue == 0:
			_cue = 1
			Sfx.play("fever")  # 금빛 예고
		_gold = minf(1.0, _gold + d * 4.0)
	if t >= T_CRANK:
		machine.dial = 0.0
		_go(DROP)


## 손잡이를 지금 시각만큼 돌린다 (CRANK · INTRO 공용). 몇 번째 칸인지 돌려준다.
func _turn_dial() -> int:
	var step := _crank_len() / CRANKS
	var ct := _crank_t()
	var n := clampi(int(ct / step) + 1, 1, CRANKS)
	if n > _cranked:
		_cranked = n
		machine.kick(0.7 + 0.35 * n)
		Sfx.play("crank", 0.85 + 0.15 * n)
		GameState.haptic(0.15 * n, 0.06)
	var k := clampf((ct - (n - 1) * step) / (step * 0.6), 0.0, 1.0)
	machine.dial = TAU / CRANKS * ((n - 1) + _back(k))
	return n


func _cranking() -> bool:
	return phase == CRANK or (phase == INTRO and t >= G2 and t < G3)


func _crank_t() -> float:
	return t if phase == CRANK else t - G2


func _crank_len() -> float:
	return T_CRANK if phase == CRANK else G3 - G2


# --- 영상 연출 (일반 기계, 모바일 세로) -------------------------------------------


func _start_video() -> bool:
	_vid = VideoCover.new()
	add_child(_vid)
	move_child(_vid, _skip.get_index())  # 건너뛰기 버튼은 영상 위
	if not _vid.open(video_path):
		_vid.queue_free()
		_vid = null
		return false
	_vid.max_time = VIDEO_MAX
	_vid.ended.connect(_end_video)
	_intro = false
	_skin = {}
	phase = VIDEO
	t = 0.0
	Sfx.play("dash", 0.8)
	queue_redraw()
	_cat.queue_redraw()
	_front.queue_redraw()
	return true


## 영상이 끝났거나 건너뛰었다 — 흰 화면이 걷히며 결과 공개로.
func _end_video() -> void:
	if phase != VIDEO:
		return
	if _vid != null:
		_vid.queue_free()
		_vid = null
	if not visible:  # 연출이 바깥에서 닫혔다 (페이지를 떠남 등)
		phase = OPEN
		return
	if single():
		_go(OPEN)
	else:
		finish()  # 결과 트레이가 이 위로 올라온다 — 흰 막은 그다음에 얹는다
	_white_out()


## 화면 전체 흰 막이 VIDEO_WHITE 초에 걸쳐 걷힌다 (영상 마지막 흰 그림과 이어지게).
func _white_out() -> void:
	var host := get_parent()
	if host == null:
		return
	var w := ColorRect.new()
	w.color = Color.WHITE
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(w)
	w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := w.create_tween()
	tw.tween_property(w, "modulate:a", 0.0, VIDEO_WHITE).set_ease(Tween.EASE_IN)
	tw.tween_callback(w.queue_free)


# --- 시작 연출 (그날 첫 뽑기 5초) -------------------------------------------------


func _tick_intro(d: float) -> void:
	if _cue < 1 and t >= G1:
		_cue = 1
		Sfx.play("jump")
	if _cue < 2 and t >= HEAD_AT:
		_cue = 2
		Sfx.play("gold")
	if _cue < 3 and t >= COIN_IN:
		_cue = 3
		Sfx.play("lock", 1.3)
	if t >= G2 and t < G3:
		_turn_dial()
	if _cue < 4 and t >= G3:
		_cue = 4
		machine.dial = 0.0
		machine.start_swirl(SWIRL_T)
	if _cue < 5 and t >= GLOW_AT:
		_cue = 5
		var i: int = machine.pick_ball(cap_color(0))
		_pick_from = machine.balls[i].p
		_pick_rot = machine.balls[i].a
		if lucky():
			Sfx.play("fever")
	if t >= GLOW_AT and lucky():
		_gold = minf(1.0, _gold + d * 4.0)
	var n := 0
	for at: float in _clunks():
		if t >= at:
			n += 1
	if n > _clunked:
		_clunked = n
		machine.kick(0.45)
		Sfx.play("impact")
		GameState.haptic(0.6, 0.12)
	if t >= G6:
		_go(DROP)


## 넘김 장면으로 건너뛴다 — 컷을 다 본 것과 같은 상태로 맞춘다.
func _end_intro() -> void:
	t = G5
	machine.dial = 0.0
	machine.swirl = 0.0
	if machine.picked < 0:
		machine.pick_ball(cap_color(0))
	_cue = 5
	_cranked = CRANKS
	_clunked = _clunks().size()
	if lucky():
		_gold = 1.0
	queue_redraw()


## 덜컹하는 시각 — 여러 장이면 두 번.
func _clunks() -> Array:
	return [G4 + 0.02] if single() else [G4 + 0.02, G4 + 0.30]


## 마지막 덜컹에서 흐른 시간 (아직이면 -1).
func _since_clunk() -> float:
	var v := -1.0
	for at: float in _clunks():
		if t >= at:
			v = t - at
	return v


## 화면 흔들림 — 덜컹마다 SHAKE_LEN 동안.
func _shake_off() -> Vector2:
	if phase != INTRO:
		return Vector2.ZERO
	var u := _since_clunk() / SHAKE_LEN
	if u < 0.0 or u >= 1.0:
		return Vector2.ZERO
	return Vector2(sin(u * 23.0), cos(u * 31.0)) * minf(size.x, size.y) * 0.014 * (1.0 - u)


# --- 자리 ---------------------------------------------------------------------


## 무대 가운데 선 기계 자리.
func _stage_rect() -> Rect2:
	var ts: Vector2 = machine.tex_size()
	var w := minf(size.x * (0.65 if _intro else 0.77), size.y * 0.70 * ts.x / ts.y)
	var sz := Vector2(w, w * ts.y / ts.x)
	return Rect2(Vector2((size.x - sz.x) / 2.0, size.y * 0.47 - sz.y / 2.0), sz)


## 지금 기계가 그려질 자리 (등장·퇴장 포함).
func _machine_rect() -> Rect2:
	var r := _stage_rect()
	if phase == IN or phase == INTRO:
		var k := _back(_enter_k(), 1.1)
		return Rect2(_from.position.lerp(r.position, k), _from.size.lerp(r.size, k))
	if phase == LAUNCH:
		var k := clampf(t / T_LAUNCH, 0.0, 1.0)
		r.position.y += size.y * k * k
	return r


## 기계가 들어온 정도 0→1.
func _enter_k() -> float:
	if phase == INTRO:
		return clampf(t / G1, 0.0, 1.0)
	return clampf(t / T_IN, 0.0, 1.0) if phase == IN else 1.0


## 손잡이를 돌릴 때 기계가 눌렸다 펴지며 좌우로 기우뚱한다 (바닥 가운데 기준).
func _machine_xf(r: Rect2) -> Transform2D:
	var p := _pose()
	var pv := Vector2(r.get_center().x, r.end.y)
	return Transform2D(0.0, pv + _shake_off()) * Transform2D(p.x,
			Vector2(1.0 + p.y, 1.0 - p.y) * p.z, 0.0, Vector2.ZERO) * Transform2D(0.0, -pv)


## 카메라만 (기계의 눌림·기울임 없이) — 무대의 냥이가 쓴다.
func _cam_xf() -> Transform2D:
	var r := _stage_rect()
	var pv := Vector2(r.get_center().x, r.end.y)
	return Transform2D(0.0, pv + _shake_off()) * Transform2D(0.0, Vector2.ONE * _pose().z, 0.0,
			Vector2.ZERO) * Transform2D(0.0, -pv)


## DROP 첫 프레임에 다가가 있는 정도.
func _drop_zoom() -> float:
	return INTRO_DROP_ZOOM if _intro else ZOOM_STEP * CRANKS


## 지금 기계의 [기울기, 눌림, 다가감 배율].
func _pose() -> Vector3:
	var tilt := 0.0
	var sq := 0.0
	var zoom := 1.0  # 손잡이가 걸릴 때마다 한 걸음씩 다가간다
	if _cranking():
		var step := _crank_len() / CRANKS
		var ct := _crank_t()
		var n := clampi(int(ct / step), 0, CRANKS - 1)
		var u := clampf(ct / step - n, 0.0, 1.0)
		var amp := exp(-u * 4.0) * (0.6 + 0.25 * (n + 1))
		tilt = sin(u * 26.0) * 0.03 * amp
		sq = cos(u * 20.0) * 0.035 * amp
		zoom = 1.0 + ZOOM_STEP * (n + clampf(u * 4.0, 0.0, 1.0))
	elif phase == INTRO and t >= G5:
		sq = DROP_SQ
		zoom = 1.0 + _drop_zoom()
	elif phase == INTRO and t >= G3:
		zoom = 1.0 + lerpf(ZOOM_STEP * CRANKS, _drop_zoom(), smoothstep(G4 + 0.15, G5 - 0.05, t))
		sq = DROP_SQ * smoothstep(G5 - 0.3, G5, t)
		var u := _since_clunk()
		if u >= 0.0:  # 덜컹 — 넘김 장면 전에 완전히 가라앉는다
			var amp := exp(-u * 7.0) * (1.0 - smoothstep(G5 - 0.25, G5, t))
			tilt = sin(u * 34.0) * 0.05 * amp
			sq += cos(u * 26.0) * 0.10 * amp
	elif phase == INTRO:
		if t > COIN_IN:
			sq = 0.03 * exp(-(t - COIN_IN) * 30.0)
	elif phase == DROP:
		sq = DROP_SQ * exp(-t * 7.0) * cos(t * 26.0)
		zoom = 1.0 + _drop_zoom() * exp(-t * 14.0)
	elif phase == COIN and t > 0.3:
		sq = 0.03 * exp(-(t - 0.3) * 30.0)
	return Vector3(tilt, sq, zoom)


## 열리는 캡슐의 가운데와 지름.
func _hero_c() -> Vector2:
	return Vector2(size.x / 2.0, size.y * 0.42)


func _hero_d() -> float:
	return minf(size.x * 0.46, size.y * 0.40)


func _floor_y() -> float:
	var r := _stage_rect()
	return r.end.y + r.size.y * 0.02


## 바닥에 놓인 i번째 캡슐의 자리 (폭이 모자라면 다섯 알씩 두 줄).
func _land_pos(i: int) -> Vector2:
	var n := pull.size()
	var d := _land_d()
	var per := n if d * 1.12 * n <= size.x - 60.0 else mini(n, 5)
	var row := i / per
	var in_row := mini(per, n - row * per)
	return Vector2(size.x / 2.0 + (i - row * per - (in_row - 1) / 2.0) * d * 1.12,
			_floor_y() + row * d * 1.05 + (d * 0.16 if i % 2 == 0 else -d * 0.06))


func _land_d() -> float:
	return minf(_stage_rect().size.x * 0.26, size.x / 5.8)


func cap_color(i: int) -> String:
	if single():  # 한 장은 뽑을 때마다 다른 색 — 등급이 오르면 금빛
		i = 6 if lucky() else absi(_hit_id(pull[0]).hash())
	return Machine.CAP_COLORS[i % Machine.CAP_COLORS.size()]


# --- 그리기: 뒤 (배경 · 기계 · 나온 캡슐) ----------------------------------------


func _draw() -> void:
	if is_instance_valid(classic):
		return
	if machine == null:
		return
	if phase == VIDEO:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		return
	var a := _enter_k()
	var bg: Array = BG[mode]
	var base := (bg[0] as Color).lerp(BG_GOLD[0], _gold)
	var ray := (bg[1] as Color).lerp(BG_GOLD[1], _gold)
	draw_rect(Rect2(Vector2.ZERO, size), Color(base, a))
	var c := _hero_c() if phase >= LAUNCH else _stage_rect().get_center() + _shake_off()
	rays(self, c, size.length(), _clock * 0.5, 14, Color(ray, 0.85 * a))
	var glow := 0.5
	if phase == SHAKE:
		glow = 0.5 + 0.5 * t / T_SHAKE
	for k in 4:
		draw_circle(c, _hero_d() * (1.25 - 0.22 * k) * (0.85 + 0.15 * glow),
				Color(1, 1, 1, 0.09 * a * (0.6 + glow)))
	if phase <= LAUNCH:
		_draw_stage()
	elif phase == OPEN:  # 열린 아래통 안쪽 (냥이 뒤)
		var k := _hero_d() / 200.0
		# 종이 조각은 냥이 뒤에서 터진다 — 얼굴을 가리지 않게 (앞쪽은 몇 장만).
		burst(self, c, t / 1.5, 40 if lucky() else 24, _hero_d() * (1.7 if lucky() else 1.35), 11)
		if lucky():
			burst(self, c, (t - 0.45) / 1.5, 30, _hero_d() * 1.5, 29)
		if pickup():
			# 픽업 — 무지개 빛살이 겹으로 돌고 종이 조각이 한 번 더 터진다.
			for j in 3:
				rays(self, c, size.length() * (0.6 - j * 0.12), _clock * (0.9 + j * 0.4) * (1.0 if j % 2 == 0 else -1.0),
						16, Color.from_hsv(fposmod(_clock * 0.4 + j * 0.33, 1.0), 0.5, 1.0, 0.45))
			burst(self, c, (t - 0.9) / 1.5, 36, _hero_d() * 1.8, 53)
		oval(self, Vector2(c.x, _bowl_y() + 12.0 * k), Vector2(96.0, 16.5) * k,
				CAP_RIM[cap_color(0)])


## 열린 아래통의 높이 — 열리는 순간 통통 튄다.
func _bowl_y() -> float:
	return _hero_c().y + _hero_d() * (0.10 + 0.06 * exp(-t * 6.0) * cos(t * 24.0))


func _draw_stage() -> void:
	var r := _machine_rect()
	if phase != LAUNCH:
		oval(self, Vector2(r.get_center().x, r.end.y - r.size.y * 0.012),
				Vector2(r.size.x * 0.56, r.size.x * 0.07), Color(UiKit.INK, 0.22))
	machine.draw(self, r, _machine_xf(r))
	var s := r.size.x / float(machine.tex_size().x)
	var slot: Vector2 = r.position + machine.slot_pos() * s
	if phase == COIN:
		_draw_coin(slot, s)
	elif _cranking():
		var ct := fmod(_crank_t(), _crank_len() / CRANKS)
		var at := _machine_xf(r) * slot
		ring(self, at, ct / 0.38, r.size.x * (0.55 + 0.15 * _cranked))
		burst(self, at, ct / 0.39, 8 + 3 * _cranked,
				r.size.x * (0.40 + 0.12 * _cranked), _cranked, true)
	if phase == INTRO:
		_draw_intro(r, s, slot)
	if _intro:
		_draw_buddy()
		if phase == INTRO:
			_draw_header_coin(slot, s)
	if phase == DROP or phase == LAUNCH:
		_draw_drops(_stage_rect())


## 코인(캔)이 위에서 포물선으로 날아와 손잡이에 쏙 들어간다.
func _draw_coin(slot: Vector2, s: float) -> void:
	var k := clampf(t / (T_COIN * 0.75), 0.0, 1.0)
	if k >= 1.0:
		burst(self, slot, (t - T_COIN * 0.75) / 0.4, 8, 110.0 * s, 3, true)
		return
	var from := slot + Vector2(size.x * 0.22, -size.y * 0.30)
	var p := from.lerp(slot, k) - Vector2(0.0, sin(k * PI) * size.y * 0.10)
	var h := lerpf(150.0, 60.0, k) * s
	draw_set_transform(p, k * TAU, Vector2.ONE)
	if GameState.gacha_uses_cans(mode):
		UiKit.can_icon(self, Vector2.ZERO, h)
	else:
		UiKit.coin_icon(self, Vector2.ZERO, h)
	draw_set_transform(Vector2.ZERO)


## 시작 연출의 기계 쪽 이펙트 — 투입구 반짝 · 빛나는 캡슐 · 출구 반짝.
func _draw_intro(r: Rect2, s: float, slot: Vector2) -> void:
	var xf := _machine_xf(r)
	burst(self, xf * slot, (t - COIN_IN) / 0.35, 8, r.size.x * 0.30, 3, true)
	ring(self, xf * slot, (t - COIN_IN) / 0.30, r.size.x * 0.22)
	var exit: Vector2 = xf * (r.position + machine.exit_pos() * s)
	var clunks := _clunks()
	for i in clunks.size():
		var cu: float = t - float(clunks[i])
		ring(self, exit, cu / 0.40, r.size.x * 0.5)
		burst(self, exit, cu / 0.45, 12, r.size.x * 0.55, 5 + i, true)
	if t < GLOW_AT or t >= G4 + 0.02 or machine.picked < 0:
		return
	# 빛나는 한 알: 제자리에서 빛나기 → 통 바닥 → 몸통 안으로 사라지고 빛만 출구로.
	var u := t - GLOW_AT
	var col := Color(1.0, 0.97, 0.7)
	var p := _pick_from.lerp(machine.floor_pos(), smoothstep(0.16, 0.28, u))
	var sink := smoothstep(0.27, 0.36, u)
	var at: Vector2 = xf * (r.position + (p + Vector2(0.0, 60.0 * sink)) * s)
	var lit: Vector2 = (xf * (r.position + p * s)).lerp(exit, smoothstep(0.27, G4 - GLOW_AT, u))
	var d := Machine.BALL_R * 2.0 * s
	var pulse := 1.0 + 0.12 * sin(u * 30.0)
	var on := smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(G4 - GLOW_AT, G4 - GLOW_AT + 0.02, u))
	rays(self, lit, d * 2.6 * pulse, _clock * 2.0, 10, Color(1.0, 0.92, 0.45, on))
	for k in 3:
		draw_circle(lit, d * (0.85 - 0.14 * k) * pulse, Color(col, 0.38 * on))
	if sink < 1.0:
		Machine.draw_capsule(self, Transform2D(_pick_rot * (1.0 - sink), at),
				d * (1.0 + 0.10 * smoothstep(0.0, 0.1, u)) * (1.0 - 0.45 * sink),
				str(machine.balls[machine.picked].c), Color(1, 1, 1, 1.0 - sink))
		draw_set_transform_matrix(Transform2D.IDENTITY)


## 위에서 떨어진 동전(캔)을 냥이가 머리로 받아 포물선으로 투입구에 넣는다.
func _draw_header_coin(slot: Vector2, s: float) -> void:
	if t < G1 or t >= COIN_IN:
		return
	var head := _buddy_spot() - Vector2(0.0, _hop_h() + _buddy_s() * 1.12)
	var h := 120.0 * s
	var p := Vector2(head.x, head.y - h * 0.42)
	var rot := PI
	if t < HEAD_AT:
		var k := (t - G1) / (HEAD_AT - G1)
		p.y = lerpf(-h, p.y, k * k)
		rot = k * PI
	else:
		var k := (t - HEAD_AT) / (COIN_IN - HEAD_AT)
		p = p.lerp(slot, k) - Vector2(0.0, sin(k * PI) * _stage_rect().size.y * 0.16)
		rot = PI + k * TAU
		h = lerpf(h, 56.0 * s, k)
		burst(self, head, (t - HEAD_AT) / 0.28, 6, _buddy_s() * 0.6, 9, true)
	draw_set_transform(p, rot, Vector2.ONE)
	if GameState.gacha_uses_cans(mode):
		UiKit.can_icon(self, Vector2.ZERO, h)
	else:
		UiKit.coin_icon(self, Vector2.ZERO, h)
	draw_set_transform(Vector2.ZERO)


# --- 시작 연출의 대표 냥이 --------------------------------------------------------


func _tall() -> bool:
	return size.y > size.x


func _buddy_s() -> float:
	return _stage_rect().size.x * (0.26 if _tall() else 0.36)


func _hop_h() -> float:
	return _buddy_s() * (0.75 if _tall() else 0.55)


## 냥이가 뛰고 두근거리는 자리 (발 위치) — 가로는 기계 왼쪽 아래, 세로는 기계 바로 아래.
func _buddy_spot() -> Vector2:
	var r := _stage_rect()
	if _tall():
		return Vector2(r.get_center().x, r.end.y + _buddy_s() * 0.95)
	return Vector2(r.position.x - _buddy_s() * 0.30, r.end.y + _buddy_s() * 0.22)


## 덜컹한 뒤 비켜난 자리 — 캡슐이 다 나올 때까지 여기서 본다.
func _buddy_aside() -> Vector2:
	var r := _stage_rect()
	if _tall():  # 세로는 옆 폭이 좁다 — 기계 왼쪽 아래 모서리 앞
		return Vector2(r.position.x + r.size.x * 0.14, r.end.y + _buddy_s() * 0.10)
	return Vector2(r.position.x - _buddy_s() * 0.72, r.end.y)


## 손잡이에 매달린 자세 — 머리를 손잡이에 대고 손잡이와 함께 한 바퀴 돈다.
func _hang_xf() -> Transform2D:
	var r := _stage_rect()
	var s := r.size.x / float(machine.tex_size().x)
	var hub: Vector2 = r.position + machine.slot_pos() * s
	var b := _buddy_s()
	var st := 1.0
	if _cranking():
		var step := _crank_len() / CRANKS
		var u := fmod(_crank_t(), step) / step
		if u < 0.55:
			st += 0.32 * sin(PI * u / 0.55)
		else:
			st -= 0.14 * sin((u - 0.55) * 22.0) * exp(-(u - 0.55) * 7.0)
	# 몸은 머리(손잡이 쪽)를 고정한 채 바깥으로 늘어난다.
	return _machine_xf(r) * Transform2D(machine.dial, hub) \
			* Transform2D(0.0, Vector2(1.0 / sqrt(st), st), 0.0,
			Vector2(0.0, machine.dial_r() * s * 0.55 + b * 1.06 * st))


## 바닥에 선 자세 (발 위치 · 위아래 배율 · 기울기).
func _stand_xf(feet: Vector2, st := 1.0, rot := 0.0) -> Transform2D:
	return _cam_xf() * Transform2D(rot, Vector2(1.0 / sqrt(st), st), 0.0, feet)


## 지금 냥이의 변환 (원점 = 발 가운데).
func _buddy_xf() -> Transform2D:
	var spot := _buddy_spot()
	var aside := _buddy_aside()
	var b := _buddy_s()
	if phase != INTRO:
		var hop := 0.0
		if phase == DROP and t > 0.25:  # 캡슐이 나오면 신나서 폴짝폴짝
			hop = absf(sin((t - 0.25) * 9.0)) * b * 0.16
		var xf := _stand_xf(aside - Vector2(0.0, hop))
		if phase == LAUNCH:
			xf.origin.y += size.y * pow(clampf(t / T_LAUNCH, 0.0, 1.0), 2.0)
		return xf
	if t < HEAD_AT:  # 화면 아래에서 튀어나와 동전으로
		var up := clampf((t - G1) / (HEAD_AT - G1), 0.0, 1.0)
		var y := lerpf(size.y + b * 1.6, spot.y - _hop_h(), 1.0 - pow(1.0 - up, 2.0))
		return _stand_xf(Vector2(spot.x, y), 1.0 + 0.22 * (1.0 - up))
	if t < GRAB_AT:  # 머리로 받고 내려선다
		var dn := (t - HEAD_AT) / (GRAB_AT - HEAD_AT)
		var st := 1.0 - 0.22 * exp(-dn * 6.0) * (1.0 - dn)  # 동전에 눌린다
		st -= 0.18 * smoothstep(0.7, 1.0, dn)  # 착지 · 다시 뛰려고 움츠림
		return _stand_xf(spot - Vector2(0.0, _hop_h() * (1.0 - dn * dn)), st)
	if t < G2:  # 손잡이로 폴짝
		return _leap(_stand_xf(spot, 0.82), _hang_xf(), (t - GRAB_AT) / (G2 - GRAB_AT), b * 0.35)
	if t < G3:
		return _hang_xf()
	if t < G3 + 0.26:  # 손잡이에서 뛰어내린다
		return _leap(_hang_xf(), _stand_xf(spot, 0.80), (t - G3) / 0.26, b * 0.30)
	if t < ASIDE_AT:  # 두근두근 — 웅크려 떨고, 심장이 두 번 뛴다
		var u := t - G3 - 0.26
		var st := 0.94 - 0.14 * exp(-u * 10.0)
		for at: float in [0.14, 0.52]:
			if u > at:
				st += 0.16 * exp(-(u - at) * 11.0) * sin(minf((u - at) * 22.0, PI))
		var off := Vector2(sin(t * 88.0) * b * 0.014, 0.0)
		var cu := _since_clunk()
		if cu >= 0.0:  # 덜컹에 깜짝 놀라 튄다
			off.y -= b * 0.14 * sin(minf(cu / 0.18, 1.0) * PI)
		return _stand_xf(spot + off, st, sin(t * 71.0) * 0.012)
	var go := clampf((t - ASIDE_AT) / 0.32, 0.0, 1.0)
	var land := 1.0
	if go >= 1.0 and t < G5:
		var v := t - ASIDE_AT - 0.32
		land -= 0.16 * exp(-v * 12.0) * cos(v * 26.0) * (1.0 - smoothstep(G5 - 0.1, G5, t))
	return _leap(_stand_xf(spot, 0.94), _stand_xf(aside, land), go, b * 0.55)


## 두 자세 사이를 포물선으로 뛴다 — 가운데에서 몸이 늘어난다.
func _leap(a: Transform2D, z: Transform2D, k: float, h: float) -> Transform2D:
	var arc := sin(k * PI)
	var sc := a.get_scale().lerp(z.get_scale(), k) * Vector2(1.0 - 0.08 * arc, 1.0 + 0.16 * arc)
	return Transform2D(lerp_angle(a.get_rotation(), z.get_rotation(), k), sc, 0.0,
			a.origin.lerp(z.origin, k) - Vector2(0.0, arc * h))


func _draw_buddy() -> void:
	if phase == INTRO and t < G1:
		return
	var xf := _buddy_xf()
	var b := _buddy_s()
	# 바닥 그림자 — 뛰어오르면 작아지고, 손잡이에 매달린 동안에는 없다.
	if phase != LAUNCH and not _cranking():
		var late := phase != INTRO or t >= ASIDE_AT + 0.16
		var gy: float = (_cam_xf() * (_buddy_aside() if late else _buddy_spot())).y
		var lift := clampf((gy - xf.origin.y) / (b * 0.9), 0.0, 1.0)
		if lift < 1.0 and xf.origin.y < gy + b * 0.1:
			oval(self, Vector2(xf.origin.x, gy - b * 0.02),
					Vector2(b * 0.52, b * 0.09) * (1.0 - lift * 0.6),
					Color(UiKit.INK, 0.22 * (1.0 - lift)))
	draw_set_transform_matrix(xf)
	Player.paint_cat(self, Vector2(0.0, -b * 0.5), b, 0.0, true, true, _skin)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## 출구에서 튀어나와 바닥에 한 번 통 튀는 캡슐들, 그리고 날아오르기.
func _draw_drops(r: Rect2) -> void:
	var s := r.size.x / float(machine.tex_size().x)
	var exit: Vector2 = r.position + machine.exit_pos() * s
	for i in pull.size():
		var d := _land_d()
		var p := _land_pos(i)
		var rot := 0.0
		if phase == DROP:
			var u := (t - i * DROP_STEP) / T_DROP
			if u <= 0.0:
				continue
			var k := minf(u / 0.55, 1.0)
			d = lerpf(108.0 * s, d, k)
			p = exit.lerp(p, k)
			if u < 0.55:
				p.y -= sin(k * PI) * r.size.y * 0.10
			else:
				p.y -= absf(sin((minf(u, 1.0) - 0.55) / 0.45 * PI)) * r.size.y * 0.035
			rot = (1.0 - minf(u, 1.0)) * (-4.0 if i % 2 == 0 else 4.0)
			if (bool(pull[i].grade_up) or bool(pull[i].get("pickup", false))) and u > 0.5:
				rays(self, p, d * 0.95, _clock * 1.5, 9, Color(1.0, 0.96, 0.7, 0.85))
		elif single():
			var k := clampf(t / T_LAUNCH, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			p = p.lerp(_hero_c(), e)
			d = lerpf(d, _hero_d(), e)
			rot = sin(k * PI) * 0.5
		else:
			var k := clampf((t - i * LAUNCH_STEP) / T_LAUNCH, 0.0, 1.0)
			p.y -= (k * k * k * 1.15 - sin(k * PI) * 0.06) * (size.y + d)
			rot = k * (2.0 if i % 2 == 0 else -2.0)
		Machine.draw_capsule(self, Transform2D(rot, p), d, cap_color(i))
	draw_set_transform_matrix(Transform2D.IDENTITY)


# --- 그리기: 냥이와 앞쪽 --------------------------------------------------------


## 열린 뒤 흐른 시간에 따른 냥이 — 하얀 빛 덩어리로 튀어 올라 제 색을 찾는다.
func _draw_cat(ci: Control) -> void:
	if is_instance_valid(classic):
		return
	if phase != OPEN or pull.is_empty():
		return
	var d := _hero_d()
	var k := clampf(t / 0.42, 0.0, 1.0)
	var hop := sin(minf(t / 0.5, 1.0) * PI) * d * 0.34
	var squash := 0.0
	if t > 0.5:
		squash = 0.10 * exp(-(t - 0.5) * 8.0) * cos((t - 0.5) * 24.0)
	var body := d * 0.60 * _back(k)
	if body < 2.0:
		return
	var lum := lerpf(16.0, 1.0, clampf((t - 0.34) / 0.12, 0.0, 1.0))
	ci.modulate = Color(lum, lum, lum)
	var c := _hero_c() + Vector2(0.0, -d * 0.06 - hop)
	ci.draw_set_transform(c + Vector2(0.0, body * 0.5), 0.0,
			Vector2(1.0 + squash, 1.0 - squash))
	if pull[0].has("gear"):  # 장비 뽑기 — 냥이 자리에 그 장비의 단계 그림
		var tex := Weapons.icon_tex(str(pull[0].gear), int(pull[0].lv))
		var side := body * 1.5
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(-side / 2.0, -side * 0.92, side, side), false)
		ci.draw_set_transform(Vector2.ZERO)
		return
	Player.paint_cat(ci, Vector2(0.0, -body * 0.5), body, 0.0, true, t < 0.9,
			GameState.cat_skin(str(pull[0].cat)))
	ci.draw_set_transform(Vector2.ZERO)


func _draw_front(ci: Control) -> void:
	if is_instance_valid(classic):
		return
	if pull.is_empty():
		return
	if phase == WAIT or phase == SHAKE:
		_draw_hero_closed(ci)
	elif phase == OPEN:
		_draw_hero_open(ci)
	# 여러 장이 날아오른 끝 · 캡슐이 열리는 순간의 번쩍임.
	var fl := 0.0
	if phase == LAUNCH and not single():
		fl = clampf((t - T_LAUNCH * 0.7) / 0.25, 0.0, 1.0) * 0.85
	elif phase == OPEN:
		fl = maxf(0.0, 1.0 - t / 0.28) * 0.85
	elif phase == CRANK and _cranked == CRANKS and lucky():
		fl = maxf(0.0, 1.0 - (t - T_CRANK * 2.0 / 3.0) / 0.3) * 0.7
	elif phase == INTRO and t >= GLOW_AT and lucky():
		fl = maxf(0.0, 1.0 - (t - GLOW_AT) / 0.3) * 0.7
	if fl > 0.0:
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, fl))


func _draw_hero_closed(ci: Control) -> void:
	var d := _hero_d()
	var c := _hero_c()
	var rot := 0.0
	var k := 1.0
	if phase == WAIT:
		c.y += sin(t * 4.0) * d * 0.02
		k = 1.0 + 0.08 * exp(-t * 7.0) * cos(t * 22.0)
		_title(ci, tr("SHOP_GACHA_TAP"), c.y + d * 0.86, 44,
				Color(1, 1, 1, 0.55 + 0.45 * sin(_clock * 6.0)))
	else:
		var g := t / T_SHAKE
		var u := fmod(t, T_SHAKE / 3.0) / (T_SHAKE / 3.0)
		rot = sin(u * 18.0) * 0.16 * exp(-u * 3.0) * (0.6 + 0.4 * _shook)
		k = 1.0 + 0.05 * g
		rays(ci, c, d * (0.8 + 0.9 * g), -_clock * 1.4, 10,
				Color(1.0, 0.98, 0.8, 0.25 + 0.55 * g))
	Machine.draw_capsule(ci, Transform2D(rot, c), d * k, cap_color(0))
	# 안이 안 보이게 — 유리 너머 물음표.
	var fs := int(d * 0.26 * k)
	var f := UiKit.font_extra()
	var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(f, Vector2(-w / 2.0, -d * 0.10), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(UiKit.INK, 0.55))
	if phase == SHAKE:  # 이음매에서 새는 빛
		var g := t / T_SHAKE
		ci.draw_line(Vector2(-d * 0.47, d * 0.065), Vector2(d * 0.47, d * 0.065),
				Color(1.0, 0.98, 0.75, g), 4.0 + 12.0 * g, true)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_hero_open(ci: Control) -> void:
	var d := _hero_d()
	var c := _hero_c()
	var k := d / 200.0
	var lid := UiKit.tex("capsule_lid.png")
	var bot := UiKit.tex("capsule_bot_%s.png" % cap_color(0))
	# 뚜껑은 빙글 돌며 날아가 사라지고, 아래통은 냥이를 받쳐 준다.
	var lu := clampf(t / 0.7, 0.0, 1.0)
	if lu < 1.0 and lid != null:
		var lp := c + Vector2(d * 0.55 * lu, -d * 0.18 - d * 1.1 * (1.0 - pow(1.0 - lu, 2.0)))
		ci.draw_set_transform(lp, lu * 2.4, Vector2.ONE)
		ci.draw_texture_rect(lid, Rect2(-100.0 * k, -66.0 * k, 200.0 * k, 132.0 * k), false,
				Color(1, 1, 1, 1.0 - lu * lu))
	if bot != null:
		ci.draw_set_transform(Vector2(c.x, _bowl_y()), 0.0, Vector2.ONE)
		ci.draw_texture_rect(bot, Rect2(-100.0 * k, 0, 200.0 * k, 100.0 * k), false)
	ci.draw_set_transform(Vector2.ZERO)
	ring(ci, c, t / 0.55, d * 1.1)
	burst(ci, c, t / 1.3, 9, d * 1.2, 41)
	_draw_caption(ci, c, d)


## 이름 · 새 키캡 · 이번 바퀴 진행 (등급이 오르면 그 문구).
func _draw_caption(ci: Control, c: Vector2, d: float) -> void:
	var u := clampf((t - 0.5) / 0.3, 0.0, 1.0)
	if u <= 0.0:
		return
	var hit: Dictionary = pull[0]
	var gear := hit.has("gear")
	var id := _hit_id(hit)
	var nm := tr(str(Weapons.NAME_KEY[id])) if gear else tr(str(GameState.get_cat(id).name))
	var y := c.y + d * 0.60 + 118.0
	_title(ci, nm, y - (1.0 - _back(u)) * 30.0, 64, Color(1, 1, 1, u))
	if bool(hit.get("pickup", false)):
		# 픽업 냥이 — 머리 위에 노란 `픽업!` 알약이 통통 뛴다.
		var ps := _back(u) * (1.0 + 0.06 * sin(_clock * 8.0))
		var txt := tr("SHOP_PICKUP_HIT")
		var tw := UiKit.font_extra().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x + 56.0
		var pc := Vector2(c.x, c.y - d * 0.78)
		var pill := Rect2(pc - Vector2(tw, 68.0) * ps / 2.0, Vector2(tw, 68.0) * ps)
		if ps > 0.2:
			UiKit.round_rect_outline(ci, pill, Color("ffcd03"), 34.0 * ps, 5, UiKit.INK)
			ci.draw_string(UiKit.font_extra(), Vector2(pill.position.x, pill.get_center().y + 15.0 * ps),
					txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, int(44 * ps), UiKit.INK)
	var a := clampf((t - 0.85) / 0.25, 0.0, 1.0)
	if bool(hit.grade_up):
		var g := int(hit.lv) if gear else GameState.cat_grade(id)
		var line := tr("GEAR_GOT_NEW" if gear else "CHAR_RECRUITED").format({"name": nm}) if g <= 1 \
				else tr("CHAR_STAGE_UP").format({"name": nm, "grade": g})
		_title(ci, line, y + 84.0, 38, Color(1.0, 0.97, 0.75, a))
	else:
		# 다음 단계까지 모은 수 — 방금 한 마리가 막대에 차오른다. (만렙이 되면 grade_up 쪽으로 간다.)
		var n := GameState.copies_have(id)
		var need := maxi(1, GameState.copies_need(id))
		if gear:
			var pr := GameState.weapon_progress(id)
			n = int(pr[0])
			need = maxi(1, int(pr[1]))
		var bw := minf(460.0, size.x - 200.0)
		var bar := Rect2(c.x - bw / 2.0, y + 50.0, bw, 42.0)  # 글자 배율 1.2 뒤 숫자가 막대 안에 (2026-12-11)
		UiKit.round_rect_outline(ci, bar, Color(1, 1, 1, a), 21, 4, Color(UiKit.INK, a))
		var fill := bar.grow(-6.0)
		fill.size.x = maxf(22.0, fill.size.x * lerpf(maxf(0.0, n - 1), n, a) / need)
		UiKit.round_rect(ci, fill, Color(UiKit.GREEN, a), 15)
		UiKit.text(ci, "%d / %d" % [n, need], Vector2(c.x, bar.get_center().y + 9.0), 22,
				Color(UiKit.INK, a), true, 1)
	if t > 1.4:
		UiKit.text(ci, tr("SHOP_GACHA_CONTINUE"), Vector2(c.x, minf(y + 152.0, size.y - 30.0)),
				24, Color(1, 1, 1, 0.65 + 0.35 * sin(_clock * 5.0)), true, 1)


## 캡슐 속 id — 냥이 뽑기는 냥이 id, 장비 뽑기는 장비 id.
static func _hit_id(hit: Dictionary) -> String:
	return str(hit.gear) if hit.has("gear") else str(hit.cat)


## 잉크 테를 두른 흰 글자 한 줄 (화면 폭을 넘으면 줄인다).
func _title(ci: CanvasItem, s: String, y: float, fs: int, col: Color) -> void:
	var f := UiKit.font_extra()
	fs = UiKit.fs(UiKit.fit_size(f, s, size.x - 120.0, fs))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2((size.x - w) / 2.0, y)
	ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.28),
			Color(UiKit.INK, col.a))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


# --- 공용 이펙트 (상태 없음 — 시간만 넣으면 그려진다. title.gd 도 쓴다) --------------


## 중심에서 퍼지는 빛살.
static func rays(ci: CanvasItem, c: Vector2, reach: float, rot: float, n: int,
		col: Color) -> void:
	var w := TAU / n * 0.5
	var edge := Color(col, 0.0)
	for i in n:
		var a := rot + TAU * i / n
		ci.draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * reach,
				c + Vector2.from_angle(a + w) * reach]), PackedColorArray([col, edge, edge]))


## 매끈한 타원 (UiKit.ellipse 는 20각형이라 크게 그리면 각이 보인다).
static func oval(ci: CanvasItem, c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 56:
		pts.append(c + Vector2.from_angle(TAU * i / 56.0) * r)
	ci.draw_colored_polygon(pts, col)


## 퍼지는 흰 링 (u 0→1).
static func ring(ci: CanvasItem, c: Vector2, u: float, r: float) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var e := 1.0 - pow(1.0 - u, 3.0)
	ci.draw_arc(c, r * e, 0.0, TAU, 48, Color(1, 1, 1, 0.9 * (1.0 - u)),
			maxf(1.0, r * 0.12 * (1.0 - u)), true)


## 종이 조각·별·발바닥이 터져 흩날린다 (u 0→1). stars = 별만.
## base = 부모가 걸어 둔 바탕 변환 (결과 트레이는 통째로 줄여 그린다).
static func burst(ci: CanvasItem, c: Vector2, u: float, n: int, r: float, seed_i: int,
		stars := false, base := Transform2D.IDENTITY) -> void:
	if u <= 0.0 or u >= 1.0:
		return
	var star := UiKit.tex("star_big.png")
	var paw := UiKit.tex("paw.svg")
	var e := 1.0 - pow(1.0 - u, 3.0)
	for i in n:
		var h := _hash(seed_i * 97 + i)
		var h2 := _hash(seed_i * 53 + i * 7 + 1)
		var ang := TAU * (i + h * 0.7) / n
		var p := c + Vector2.from_angle(ang) * r * (0.45 + 0.55 * h2) * e
		if not stars:
			p.y += r * 0.75 * u * u
		var sz := r * (0.07 + 0.06 * h) * (1.0 - u * 0.5)
		var col: Color = CONFETTI[i % CONFETTI.size()]
		col.a = clampf((1.0 - u) * 2.5, 0.0, 1.0)
		ci.draw_set_transform_matrix(base * Transform2D(h * TAU + u * (4.0 + 5.0 * h2), p))
		var kind := 1 if stars else i % 3
		if kind == 1 and star != null:
			ci.draw_texture_rect(star, Rect2(-sz, -sz, sz * 2.0, sz * 2.0), false,
					Color(1, 1, 1, col.a))
		elif kind == 2 and paw != null:
			ci.draw_texture_rect(paw, Rect2(-sz, -sz, sz * 2.0, sz * 2.0), false,
					Color(1, 1, 1, col.a))
		else:
			var flip := absf(cos(u * 14.0 + h * 6.0))
			ci.draw_rect(Rect2(-sz * 0.5, -sz * 0.8 * flip, sz, sz * 1.6 * flip + 1.0), col)
	ci.draw_set_transform_matrix(base)


static func _hash(i: int) -> float:
	var v := sin(float(i) * 127.1 + 11.7) * 43758.5453
	return v - floorf(v)


static func _back(x: float, c1 := 1.70158) -> float:
	return 1.0 + (c1 + 1.0) * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
