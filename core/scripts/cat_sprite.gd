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
## 단계 파츠 (2026-12-15 원더 "단계가 넘어가면서 파츠 이미지가 덮어써져야 해, 단계별 그림 4장은 비효율"):
## 여기 있는 냥이는 2~4단계 완성 그림이 없다 — 1단계 그림(charNN_t0) 위에 단계 파츠(stage/<id>/)를
## 얹어 조립하고, 조립한 통그림은 _stage_tex 에 둔다 (tools/stage_pack.py 자동 생성, docs/systems/cat_stages.md).
const StageLayouts := preload("res://core/scripts/stage_layouts.gd")
const STAGE_CACHE_MAX := 48  # 조립해 둔 통그림 수 상한 — 넘으면 오래된 것부터 버린다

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
static var _stage_tex: Dictionary = {}  # "id/단계/회색" → 조립한 통그림 (ImageTexture)
static var _stage_order: Array[String] = []  # 조립한 순서 (상한 넘으면 앞에서 버린다)


static func _load(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex[path] = t
	return t


## 이 캐릭터를 스프라이트로 그릴 수 있는가.
const Approved = preload("res://core/scripts/pieces235.gd")

static func has(char_id: String) -> bool:
	return Approved.has(char_id) or _load(DIR + "%s_t0.png" % char_id) != null


## 키캡 등 "이 캐릭터 얼굴"만 필요한 곳이 쓰는 기본 텍스처 (t0 완성 렌더).
static func face_texture(char_id: String) -> Texture2D:
	if Approved.has(char_id): return tier_texture(char_id,0)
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
	var tex := tier_texture(char_id, tier, not alive)
	if tex == null:
		return false
	var tf := _place(center, s)
	var k := tf.get_scale()
	ci.draw_texture_rect(tex, Rect2(tf.origin - _pad(tex) * k, tex.get_size() * k), false)
	return true


## 이 단계의 완성 그림 한 장. 단계 파츠가 있는 냥이는 1단계 그림 + 파츠를 조립해 캐시하고,
## 없는 냥이(아직 파츠를 못 뗀 냥이)는 예전처럼 단계별 완성 그림(charNN_tT.png)을 읽는다.
static func tier_texture(char_id: String, tier: int, gray := false) -> Texture2D:
	tier = clampi(tier, 0, TIER_MAX)
	var sub := "gray/" if gray else ""
	if not Approved.has(char_id) and (tier == 0 or not StageLayouts.STAGES.has(char_id)):
		return _load(DIR + "%s%s_t%d.png" % [sub, char_id, tier])
	var key := "%s/%d/%s" % [char_id, tier, "g" if gray else "c"]
	if _stage_tex.has(key):
		return _stage_tex[key]
	var img := _stage_image(char_id, tier, gray)
	var tex: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	_stage_tex[key] = tex
	_stage_order.append(key)
	while _stage_order.size() > STAGE_CACHE_MAX:
		_stage_tex.erase(_stage_order.pop_front())
	return tex


## 단계 그림 조립: 몸 뒤 파츠 → 1단계 그림 → 몸 위 파츠 → (있으면) 1단계 앞발 → 맨 위 파츠.
## 파츠는 stage_layouts.gd 목록 순서대로 얹는다 (tools/stage_pack.py 가 예전 단계 그림과 픽셀까지 같음을 확인).
static func _stage_image(char_id: String, tier: int, gray: bool) -> Image:
	if Approved.has(char_id): return Approved.image(char_id,tier,gray)
	var base := _image(DIR + ("gray/" if gray else "") + "%s_t0.png" % char_id)
	if base == null:
		return null
	var st: Dictionary = StageLayouts.STAGES[char_id]
	var dir := DIR + "stage/%s/" % char_id
	var suf := "_gray" if gray else ""
	var out := Image.create_empty(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
	var mid := false
	for z in [-1, 0, 1]:
		if z == 0:
			_blend(out, base, Vector2.ZERO)
		for p: Dictionary in st.parts:
			if int(p.z) != z or not (tier in (p.tiers as Array)):
				continue
			var im := _image(dir + str(p.n) + suf + ".png")
			if im != null:
				_blend(out, im, p.at)
				mid = mid or z == 0
		if z == 0 and mid and st.paws != null:
			var paws := _image(dir + "paws" + suf + ".png")
			if paws != null:
				_blend(out, paws, st.paws)
	return out


static func _image(path: String) -> Image:
	var t := _load(path)
	if t == null:
		return null
	var im := t.get_image()
	if im == null:
		return null
	if im.is_compressed():
		im.decompress()
	if im.get_format() != Image.FORMAT_RGBA8:
		im.convert(Image.FORMAT_RGBA8)
	return im


static func _blend(dst: Image, src: Image, at: Vector2) -> void:
	dst.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(at))


static func _paint_layers(ci: CanvasItem, center: Vector2, s: float, char_id: String,
		tier: int, tints: Dictionary, wave := -1.0) -> bool:
	var base := DIR + "parts/%s/" % char_id
	var tf := _place(center, s)
	var drawn := false
	for l: Dictionary in layers_of(char_id):
		if not (tier in (l.tiers as Array)):
			continue
		if Approved.has(char_id):
			var visual := Approved.piece(char_id,l,tier,tints)
			if visual.is_empty():continue
			if Approved.guarded(char_id,tier) and str(l.n).begins_with("Cat_Tail") and visual.texture is AtlasTexture:
				visual.texture=Approved.mask(char_id,visual.texture,visual.at,Transform2D.IDENTITY)
			_draw_layer(ci,visual.texture,visual,tf,visual.tint,wave)
			drawn=true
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


## 플레이와 꾸미기에서 같은 파츠 순서를 사용한다.
static func mixed_layers(mix: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for n: String in mix:
		var layer := find_layer(str(mix[n]), n)
		if not layer.is_empty():
			items.append(layer)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.layer) < int(b.layer))
	return items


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
	var drawn := false
	for l: Dictionary in mixed_layers(mix):
		if Approved.has(mix[l.n]):
			var visual := Approved.piece(mix[l.n],l,3,tints)
			if visual.is_empty():continue
			if Approved.guarded(mix[l.n],3) and mix.get("Prop_Back")==mix[l.n] and str(l.n).begins_with("Cat_Tail") and visual.texture is AtlasTexture:
				visual.texture=Approved.mask(mix[l.n],visual.texture,visual.at,Transform2D.IDENTITY)
			_draw_layer(ci,visual.texture,visual,tf,visual.tint if alive else _ashen(visual.tint),wave if alive else -1.0)
			drawn=true
			continue
		var tex := _load(DIR + "parts/%s/%s.png" % [mix[l.n], l.n])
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
