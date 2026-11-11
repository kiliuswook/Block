extends RefCounted
## 컨셉 시트(`리소스/CATTRIS_Char_Sheet.png`) 스프라이트 렌더러.
##
## 시트에서 뽑은 에셋은 `tools/extract_cat_sheet.py`가 만든다:
##   shared/assets/cats/char0N_tT.png        캐릭터 6종 × 파츠 해금 4단계 완성 렌더
##   shared/assets/cats/gray/char0N_tT.png   같은 그림의 회청색 램프 (잠금 실루엣·사망)
##   shared/assets/cats/parts/char0N/*.png   캐릭터별 파츠 레이어 (틴트 대상은 단색 마스크)
##   core/scripts/cat_layouts.gd             그 레이어들의 배치 좌표·기본색·해금 단계
## 신규 10종(char07~16)은 `tools/import_gen_cats.py`가 완성 렌더(+gray)만 만든다 —
## 모자·꼬리가 캔버스 밖으로 나가서 사방에 여백을 둔 더 큰 텍스처다. 여백은
## (텍스처 크기 - CANVAS) / 2로 읽으므로 캔버스 좌표계는 그대로 공유한다.
##
## 부위 색을 갈아끼울 때만 배치표대로 레이어를 겹쳐 그리고, 그럴 필요가 없으면
## 완성 렌더 한 장을 그대로 쓴다 (훨씬 싸다).
## (class_name 없이 preload로 참조 — 전역 클래스 캐시 갱신 불필요)

const DIR := "res://shared/assets/cats/"
## 캐릭터별 파츠 레이어 배치표 — 시트에서 구워 낸 자동 생성 파일.
const CatLayouts := preload("res://core/scripts/cat_layouts.gd")
## 히든 파츠 세트(리소스/CATTRIS_Hidden_Sheet.png)의 배치표 — 같은 캔버스 좌표계라
## 디자인 냥이 레이어와 그대로 겹쳐진다. 세트 id(hidden_a01 …)를 캐릭터 id처럼 쓴다.
const HiddenLayouts := preload("res://core/scripts/hidden_layouts.gd")
## 신규 냥이 10종(char07~16)의 배치표 — Higgsfield로 부위를 떼어 내 완성 렌더에 정합한 것
## (tools/gen_cat_layers.py 자동 생성). 좌표계는 위 둘과 같다.
const GenLayouts := preload("res://core/scripts/gen_layouts.gd")

const CANVAS := CatLayouts.CANVAS  # 완성 렌더 한 장의 크기
## 캔버스 안에서 "고양이_몸통_아웃라인"이 차지하는 칸 — 코드 렌더의 몸통 사각형과 맞춘다.
const BODY := CatLayouts.BODY
const TIER_MAX := 3
## 앞발 흔들기(피그마 "선택" 116:4800 프로토타입) — 축 높이는 feet_pivot (지금은 발 아래).
## 앞발 레이어(Cat_Feet_*)는 캔버스 x 23~226 · y 211~285, 발 하나 폭 66px(피그마 76px).
const FEET_CENTER_L := Vector2(56.0, 248.0)   # 보는 쪽 왼발 가운데 (캔버스)
const FEET_CENTER_R := Vector2(193.5, 248.0)  # 보는 쪽 오른발 가운데
const FEET_FIGMA_K := 66.0 / 76.0  # 피그마 px → 캔버스 px (발 폭 비율)
## [최대 각도(rad, +는 시계 방향), 최대 좌우 이동(피그마 px, +는 오른쪽)] — 피그마 값 그대로.
## 오른발: rotate -0.244346 · x +5, 왼발: rotate +0.174533 · x -3 → 두 발이 바깥으로 벌어졌다 모인다.
const FEET_WAVE_L := Vector2(0.174533, -3.0)
const FEET_WAVE_R := Vector2(-0.244346, 5.0)
## 흔들기 세기 배율 (1.0 = 피그마 값 그대로). 원더 선택 A안 = 0.7 (2026-11-11).
static var feet_wave_gain := 0.7
## 회전 축 높이: 앞발 위(0) ~ 아래(1) 중 어디인가. 0.5 = 발 가운데(피그마), 원더 선택 A-2안 = 1.0(발 아래).
static var feet_pivot := 1.0
const FEET_TOP := 211.0     # 앞발 레이어 위 끝 (캔버스 y)
const FEET_BOTTOM := 285.0  # 앞발 레이어 아래 끝
## 완성 렌더에서 얼굴(귀 아래 ~ 입 언저리)만 오려 내는 영역 — 키캡 아트에 쓴다.
const FACE := Rect2(BODY.position.x + 18.0, BODY.position.y + 16.0, 194.0, 150.0)

static var _tex: Dictionary = {}  # 경로 → Texture2D (없으면 null 캐시)


static func _load(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex[path] = t
	return t


## 이 캐릭터를 스프라이트로 그릴 수 있는가.
static func has(char_id: String) -> bool:
	return _load(DIR + "%s_t0.png" % char_id) != null


## 키캡 등 "이 캐릭터 얼굴"만 필요한 곳이 쓰는 기본 텍스처 (t0 완성 렌더).
static func face_texture(char_id: String) -> Texture2D:
	return _load(DIR + "%s_t0.png" % char_id)


## face_texture()에서 얼굴을 오려 낼 영역 — 여백이 있는 텍스처면 그만큼 민다.
static func face_rect(char_id: String) -> Rect2:
	var tex := face_texture(char_id)
	if tex == null:
		return FACE
	return Rect2(FACE.position + _pad(tex), FACE.size)


## 완성 렌더 텍스처가 캔버스 사방에 두른 여백 (시트에서 뽑은 6종은 0).
static func _pad(tex: Texture2D) -> Vector2:
	return (tex.get_size() - CANVAS) * 0.5


## 파츠 레이어가 준비된 캐릭터인가 (= 부위별 색을 갈아끼울 수 있는가).
static func is_layered(char_id: String) -> bool:
	return CatLayouts.LAYOUTS.has(char_id) or GenLayouts.LAYOUTS.has(char_id) 			or HiddenLayouts.LAYOUTS.has(char_id)


## 이 캐릭터(또는 히든 파츠 세트)의 레이어 배치표 (없으면 빈 배열).
static func layers_of(char_id: String) -> Array:
	if CatLayouts.LAYOUTS.has(char_id):
		return CatLayouts.LAYOUTS[char_id]
	if GenLayouts.LAYOUTS.has(char_id):
		return GenLayouts.LAYOUTS[char_id]
	return HiddenLayouts.LAYOUTS.get(char_id, [])


## 캔버스 좌표 → 화면 좌표 변환. 몸통 아웃라인의 가로폭이 s, 바닥이 코드 렌더의
## 몸통 사각형 아랫변과 맞도록 스케일·원점을 잡는다.
static func _place(center: Vector2, s: float) -> Transform2D:
	var k := s / BODY.size.x
	var org := Vector2(center.x - (BODY.position.x + BODY.size.x * 0.5) * k,
			center.y + s * 0.5 - (BODY.position.y + BODY.size.y) * k)
	return Transform2D(0.0, Vector2(k, k), 0.0, org)


## 스프라이트로 고양이를 그린다. 그릴 수 없으면 false (호출부가 코드 렌더로 폴백).
## tints: 레이어 이름 → 덮어쓸 색 (레이어 아트가 있는 캐릭터만 적용).
## wave: 0 이상이면 앞발을 흔든다(초 단위 시각 — 피그마 "선택" 프로토타입의 무대 냥이).
##       앞발이 따로 움직여야 해서 완성 렌더 대신 레이어로 그린다.
static func paint(ci: CanvasItem, center: Vector2, s: float, char_id: String,
		tier: int, alive := true, tints: Dictionary = {}, wave := -1.0) -> bool:
	tier = clampi(tier, 0, TIER_MAX)
	if is_layered(char_id) and alive and (not tints.is_empty() or wave >= 0.0):
		return _paint_layers(ci, center, s, char_id, tier, tints, wave)
	var sub := "gray/" if not alive else ""
	var tex := _load(DIR + "%s%s_t%d.png" % [sub, char_id, tier])
	if tex == null:
		return false
	var tf := _place(center, s)
	var k := tf.get_scale()
	ci.draw_texture_rect(tex, Rect2(tf.origin - _pad(tex) * k, tex.get_size() * k), false)
	return true


static func _paint_layers(ci: CanvasItem, center: Vector2, s: float, char_id: String,
		tier: int, tints: Dictionary, wave := -1.0) -> bool:
	var base := DIR + "parts/%s/" % char_id
	var tf := _place(center, s)
	var drawn := false
	for l: Dictionary in layers_of(char_id):
		if not (tier in (l.tiers as Array)):
			continue
		var tex := _load(base + "%s.png" % l.n)
		if tex == null:
			continue
		var col: Color = l.tint
		if bool(l.recolor) and tints.has(l.n):
			col = tints[l.n]
		if col.a <= 0.0:
			col = Color.WHITE  # 원본 색 그대로 (틴트 없음)
		_draw_layer(ci, tex, l, tf, col, wave)
		drawn = true
	return drawn


## 레이어 한 장. 앞발 레이어(Cat_Feet_*)는 wave가 있으면 왼발·오른발로 갈라 흔든다.
static func _draw_layer(ci: CanvasItem, tex: Texture2D, l: Dictionary, tf: Transform2D,
		col: Color, wave := -1.0) -> void:
	var k: Vector2 = tf.get_scale()
	var at: Vector2 = l.at
	if wave < 0.0 or not str(l.n).begins_with("Cat_Feet"):
		ci.draw_texture_rect(tex, Rect2(tf.origin + at * k, Vector2(tex.get_size()) * k),
				false, col)
		return
	# 피그마 "선택" 프로토타입: 2초 주기, 0 → 최대 → 0 → -최대 → 0 (각 구간 ease-in-out).
	var ph := _wave_phase(wave)
	var tsz := Vector2(tex.get_size())
	var split := clampf(BODY.position.x + BODY.size.x * 0.5 - at.x, 0.0, tsz.x)
	for side in 2:
		var src := Rect2(0.0, 0.0, split, tsz.y) if side == 0 				else Rect2(split, 0.0, tsz.x - split, tsz.y)
		if src.size.x <= 0.0:
			continue
		# 회전 중심 = 그 발의 가로 가운데 · 높이 feet_pivot (캔버스 좌표가 같아 세 레이어가 함께 움직인다).
		var pc: Vector2 = FEET_CENTER_L if side == 0 else FEET_CENTER_R
		pc.y = lerpf(FEET_TOP, FEET_BOTTOM, feet_pivot)
		var piv := tf.origin + pc * k
		var w: Vector2 = FEET_WAVE_L if side == 0 else FEET_WAVE_R
		var rot := w.x * ph * feet_wave_gain
		var dx := w.y * FEET_FIGMA_K * ph * feet_wave_gain * k.x
		var dst := Rect2(tf.origin + (at + src.position) * k - piv, src.size * k)
		ci.draw_set_transform(piv + Vector2(dx, 0.0), rot, Vector2.ONE)
		ci.draw_texture_rect_region(tex, dst, src, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 흔들기 위상 -1~1: 2초를 네 토막(0→1→0→-1→0)으로 나눠 토막마다 ease-in-out
## (피그마 키프레임 0%·25%·50%·75%·100%, 가운데에서 잠깐 멈췄다 간다).
static func _wave_phase(t: float) -> float:
	var q := fposmod(t, 2.0) / 0.5
	var seg := mini(int(q), 3)
	var u := q - float(seg)
	var e := u * u * (3.0 - 2.0 * u)  # ease-in-out 근사 (cubic-bezier .42,0,.58,1 과 거의 같다)
	var from: float = [0.0, 1.0, 0.0, -1.0][seg]
	var to: float = [1.0, 0.0, -1.0, 0.0][seg]
	return lerpf(from, to, e)


## 캐릭터 배치표에서 레이어 하나를 찾는다 (없으면 빈 사전).
static func find_layer(char_id: String, name: String) -> Dictionary:
	for l: Dictionary in layers_of(char_id):
		if str(l.n) == name:
			return l
	return {}


## 여러 냥이의 파츠 레이어를 섞어 한 마리를 그린다 — "나만의 캐릭터"가 쓴다.
## mix   : 레이어 이름 → 그 그림을 빌려올 캐릭터 id (없는 레이어는 그리지 않는다).
## tints : 레이어 이름 → 덮어쓸 색 (recolor 레이어만).
## 캔버스 좌표계가 6종 공통이라 서로 다른 냥이의 파츠도 그대로 겹쳐진다.
static func paint_mix(ci: CanvasItem, center: Vector2, s: float, mix: Dictionary,
		tints: Dictionary = {}, alive := true, wave := -1.0) -> bool:
	var tf := _place(center, s)
	var items: Array[Dictionary] = []
	for name: String in mix:
		var l := find_layer(str(mix[name]), name)
		if not l.is_empty():
			items.append({"l": l, "c": str(mix[name])})
	# 시트의 레이어 번호로 정렬 — 6종이 같은 번호 체계를 쓴다.
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int((a.l as Dictionary).layer) < int((b.l as Dictionary).layer))
	var drawn := false
	for it in items:
		var l: Dictionary = it.l
		var tex := _load(DIR + "parts/%s/%s.png" % [it.c, l.n])
		if tex == null:
			continue
		var col: Color = l.tint
		if bool(l.recolor) and tints.has(str(l.n)):
			col = tints[str(l.n)]
		if col.a <= 0.0:
			col = Color.WHITE  # 원본 색 그대로
		if not alive:
			col = _ashen(col)
		_draw_layer(ci, tex, l, tf, col, wave if alive else -1.0)
		drawn = true
	return drawn


## 사망·잠금용 회청색 램프 — gray/ 완성 렌더와 같은 톤으로 눌러 준다.
static func _ashen(col: Color) -> Color:
	var g := col.get_luminance()
	return Color(g * 0.70 + 0.10, g * 0.74 + 0.13, g * 0.79 + 0.17, col.a)
