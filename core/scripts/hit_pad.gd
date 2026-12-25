extends Button
## 누르는 칸만 넓힌 버튼 — 그림(rect)은 그대로 두고 _has_point 가 사방으로 넓혀 받는다.
## UiKit.grow_hit(b) 가 이 스크립트를 붙인다. 화면에서 짧은 변이 hit_min_px 보다 작을 때만,
## 모자란 축으로만, 한쪽 hit_pad_max(디자인 px)까지 넓힌다 (2026-12-25 UI/UX 점검: 누르는 칸 ≥ 120 px).
## 클래스 이름 없음 — preload 로 부른다.

var hit_min_px := 120.0
var hit_pad_max := 28.0


## 디자인 좌표로 사방에 더 받을 여백 (모자란 축만).
func hit_pad() -> Vector2:
	var k := get_global_transform_with_canvas().get_scale().y * _view_k()
	if k <= 0.0:
		return Vector2.ZERO
	var need := hit_min_px / k
	return Vector2(clampf((need - size.x) / 2.0, 0.0, hit_pad_max),
			clampf((need - size.y) / 2.0, 0.0, hit_pad_max))


func _view_k() -> float:  # UiKit.view_k (디자인 → 화면 1080 기준 배율) — 서로 preload 하지 않게 load 로 읽는다
	return float(load("res://core/scripts/ui_kit.gd").view_k)


func _has_point(point: Vector2) -> bool:
	var p := hit_pad()
	return Rect2(-p, size + p * 2.0).has_point(point)
