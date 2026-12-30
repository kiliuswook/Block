extends RefCounted
## 세로 덱 기본 버튼 4개(이동 패드·회전·낙하·점프)의 자리와 크기 — 기본값 + 유저가 옮긴 값.
## main.gd(실제 덱)와 touch_layout_editor.gd(설정 > 조작 버튼 배치)가 같이 쓴다.
## docs/systems/touch_layout.md
##
## 저장(`GameState.touch_layout`)은 버튼마다 [가운데 x / 화면 폭, 덱 아랫변(안전 여백 위)에서
## 가운데까지 높이, 크기 배율]. 비율이 다른 화면(1080×1920 · 1080×2400 · 태블릿)에서도 덱 안에
## 같은 느낌으로 서고, 덱 밖(우물 쪽)으로는 절대 나가지 않게 `rect_of()`가 덱 안으로 밀어 넣는다.

const DESIGN := Vector2(1080.0, 1920.0)  # main.gd PORTRAIT_DESIGN
const DECK_H := 520.0  # main.gd PORTRAIT_DECK_H — 버튼이 설 수 있는 높이 (안전 여백 위)
## 회전·내리기 없는 판(GameState.no_spin_rules — 지금 모바일 판 전부)은 버튼이 이동 패드·점프·스킬 셋뿐이라
## 아래 한 줄에 다 서므로 덱을 낮춰 그만큼 우물을 넓힌다 (2026-12-11 원더 "플레이 영역을 최대한 확보").
const DECK_H_NO_SPIN := 350.0
const NODES := ["MovePad", "RotateButton", "DropButton", "JumpButton", "SkillButton"]
## 기본 버튼 방식의 설계 좌표 [x, y, 폭, 높이] — MovePad는 왼쪽, 나머지는 오른쪽 끝에 붙는다.
const DEFAULT := {
	"MovePad": [40, 1620, 480, 220],
	"RotateButton": [625, 1425, 190, 190],
	"DropButton": [545, 1655, 190, 190],
	"JumpButton": [790, 1595, 250, 250],
	"SkillButton": [590, 1440, 180, 180],  # 무기 스킬 (2026-12-09, docs/systems/weapons.md) — 점프 왼쪽 위
}
## 회전·내리기 없는 판: 스킬은 이동 패드와 점프 사이 아래 줄 (덱이 낮다 — DECK_H_NO_SPIN).
const DEFAULT_NO_SPIN := {"SkillButton": [578, 1652, 180, 180]}
## 회전·낙하 버튼이 있는 판에서는 그 자리가 차 있어 스킬을 점프 바로 위로 올린다.
const DEFAULT_SPIN := {"SkillButton": [835, 1405, 170, 170]}
## 편집 화면에 서는 버튼 — 회전·내리기 없음(GameState.no_spin_rules)이면 이동 패드·점프 둘뿐이다.
static func nodes() -> Array:
	if GameState.no_spin_rules:
		return ["MovePad", "JumpButton", "SkillButton"]
	return NODES


const SCALE_MIN := 0.7
const SCALE_MAX := 1.4
const EDGE := 8.0  # 덱 가장자리에서 띄우는 여백


## 덱 높이 (안전 여백 위) — 판 규칙에 따라 다르다.
static func deck_h() -> float:
	return DECK_H_NO_SPIN if GameState.no_spin_rules else DECK_H


## 버튼이 설 수 있는 칸 — 덱에서 아래 안전 여백(홈 인디케이터)을 뺀 곳.
static func deck_rect(vp: Vector2, safe: Vector2) -> Rect2:
	return Rect2(0.0, vp.y - safe.y - deck_h(), vp.x, deck_h())


static func _def(node: String) -> Array:
	if not GameState.no_spin_rules and DEFAULT_SPIN.has(node):
		return DEFAULT_SPIN[node]
	if GameState.no_spin_rules and DEFAULT_NO_SPIN.has(node):
		return DEFAULT_NO_SPIN[node]
	return DEFAULT[node]


static func default_rect(node: String, vp: Vector2, safe: Vector2) -> Rect2:
	var r: Array = _def(node)
	var dx := 0.0 if node == "MovePad" else vp.x - DESIGN.x
	var dy := vp.y - safe.y - DESIGN.y
	return Rect2(float(r[0]) + dx, float(r[1]) + dy, float(r[2]), float(r[3]))


static func base_size(node: String) -> Vector2:
	var r: Array = DEFAULT[node]
	return Vector2(float(r[2]), float(r[3]))


## 저장값이 있으면 그 자리, 없으면 기본 자리. 언제나 덱 안.
static func rect_of(node: String, vp: Vector2, safe: Vector2, lay: Dictionary) -> Rect2:
	var v: Variant = lay.get(node)
	if not (v is Array and (v as Array).size() >= 3):
		return default_rect(node, vp, safe)
	var a := v as Array
	var sz := base_size(node) * clampf(float(a[2]), SCALE_MIN, SCALE_MAX)
	var c := Vector2(float(a[0]) * vp.x, vp.y - safe.y - float(a[1]))
	return fit(Rect2(c - sz / 2.0, sz), deck_rect(vp, safe))


## 칸 안으로 밀어 넣는다 (크기는 그대로).
static func fit(r: Rect2, area: Rect2) -> Rect2:
	var lo := area.position + Vector2(EDGE, EDGE)
	var hi := area.end - r.size - Vector2(EDGE, EDGE)
	r.position = Vector2(clampf(r.position.x, lo.x, maxf(lo.x, hi.x)),
			clampf(r.position.y, lo.y, maxf(lo.y, hi.y)))
	return r


## 화면 위 자리 → 저장값.
static func encode(node: String, r: Rect2, vp: Vector2, safe: Vector2) -> Array:
	var c := r.get_center()
	return [snappedf(c.x / vp.x, 0.0001), snappedf(vp.y - safe.y - c.y, 0.1),
			snappedf(r.size.x / base_size(node).x, 0.01)]


## 저장 파일에서 읽은 값 다듬기 — 모르는 이름·깨진 값은 버린다.
static func sanitize(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for k in raw:
		var v: Variant = raw[k]
		if str(k) in NODES and v is Array and (v as Array).size() >= 3:
			out[str(k)] = [clampf(float(v[0]), 0.0, 1.0), clampf(float(v[1]), 0.0, DECK_H),
					clampf(float(v[2]), SCALE_MIN, SCALE_MAX)]
	if raw.get("portrait_v2",false) == true and out.size() == 3:
		out["portrait_v2"] = true
	return out
