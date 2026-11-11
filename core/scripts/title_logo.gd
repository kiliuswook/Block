extends RefCounted
## 타이틀 로고 — 피그마 main(83:3213) 프로토타입을 그대로 옮긴 조각 로고.
## 고양이 판 + 9조각(CAT·TRIS·발바닥·별·블록)이 2초마다 통통 튀고(눌렸다 늘어나는 스쿼시),
## 한글 "캣트리스"는 흰 테 + 검은 바깥 테 두 겹으로 그린다. 데이터는 title_logo_data.gd(자동 생성).
## class_name 없음 — preload 로 쓴다.

const Data := preload("res://core/scripts/title_logo_data.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")


## 로고 묶음을 rect 안에 그린다 (비율은 Data.SIZE). t = 초 (반복 주기 Data.PERIOD).
static func paint(ci: CanvasItem, rect: Rect2, t: float, animate := true) -> void:
	var k := rect.size.x / Data.SIZE.x
	var ph := fposmod(t, Data.PERIOD) / Data.PERIOD if animate else 0.0
	for layer: Array in Data.BACK:
		_blit(ci, str(layer[0]), rect.position, k, layer[1])
	for p: Dictionary in Data.PIECES:
		var r: Rect2 = p.rect
		var tr: Dictionary = p.tracks
		var sx := _track(tr.get("scale_x", []), ph, 1.0)
		var sy := _track(tr.get("scale_y", []), ph, 1.0)
		var off := Vector2(_track(tr.get("translate_x", []), ph, 0.0),
				_track(tr.get("translate_y", []), ph, 0.0))
		# 피그마: 조각 가운데 기준으로 translate 뒤 scale.
		var c := r.get_center() + off
		var sz := Vector2(r.size.x * sx, r.size.y * sy)
		_blit(ci, str(p.tex), rect.position, k, Rect2(c - sz / 2.0, sz))
	for layer: Array in Data.FRONT:
		_blit(ci, str(layer[0]), rect.position, k, layer[1])


static func _blit(ci: CanvasItem, name: String, origin: Vector2, k: float, r: Rect2) -> void:
	var tex := UiKit.tex(name)
	if tex == null:
		return
	ci.draw_texture_rect(tex, Rect2(origin + r.position * k, r.size * k), false)


## 트랙 값 (키 = [시점 0~1, 값, 이징]). 키가 없으면 기본값.
static func _track(keys: Array, ph: float, def: float) -> float:
	if keys.is_empty():
		return def
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if ph <= float(b[0]):
			var span := float(b[0]) - float(a[0])
			var u := 0.0 if span <= 0.0 else (ph - float(a[0])) / span
			return lerpf(float(a[1]), float(b[1]), _ease(int(a[2]), u))
	return float(keys[-1][1])


## 0=직선 1=ease-in-out 2=피그마 스프링(넘쳤다 돌아옴) 3=ease-out.
static func _ease(kind: int, u: float) -> float:
	match kind:
		1:
			return _bezier(0.42, 0.0, 0.58, 1.0, u)
		2:
			var n := Data.SPRING.size() - 1
			var x := clampf(u, 0.0, 1.0) * n
			var i := mini(int(x), n - 1)
			return lerpf(float(Data.SPRING[i]), float(Data.SPRING[i + 1]), x - float(i))
		3:
			return _bezier(0.0, 0.0, 0.58, 1.0, u)
	return u


## CSS cubic-bezier(x1, y1, x2, y2) — x에서 y를 푼다 (이분법).
static func _bezier(x1: float, y1: float, x2: float, y2: float, x: float) -> float:
	var lo := 0.0
	var hi := 1.0
	var s := x
	for _i in 20:
		s = (lo + hi) / 2.0
		var bx := 3.0 * x1 * s * (1.0 - s) * (1.0 - s) + 3.0 * x2 * s * s * (1.0 - s) + s * s * s
		if bx < x:
			lo = s
		else:
			hi = s
	return 3.0 * y1 * s * (1.0 - s) * (1.0 - s) + 3.0 * y2 * s * s * (1.0 - s) + s * s * s
