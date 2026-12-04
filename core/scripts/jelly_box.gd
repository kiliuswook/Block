extends StyleBox
## 젤리 UI 그림 스타일박스 (B안 '말랑 젤리', 2026-12-04) — class_name 없음, UiKit 이 preload 한다.
##
## 그림 한 장(`shared/assets/ui/jelly/<이름>.png`)을 9칸으로 잘라 그린다. Godot 의 StyleBoxTexture 는
## 모서리를 텍스처 픽셀 크기 그대로 그려서 71px 버튼과 340px 모드 카드를 한 그림으로 못 덮는다 —
## 그래서 모서리 배율 `s`를 직접 정한다:
##   - `fit_height` (버튼): 그리는 높이(rect + 아래 두께)에 그림 높이를 맞춘다. 단 `max_scale` 넘게 키우지 않는다.
##   - 아니면 (판): 화면에서 모서리가 `corner` px 이 되게.
## 어느 쪽이든 모서리끼리 겹치지 않게 rect 에 맞춰 더 줄인다. 가운데 칸만 늘어난다.

var tex: Texture2D
var margins := PackedFloat32Array([0, 0, 0, 0])  # 왼 · 위 · 오 · 아래 (텍스처 px)
var fit_height := true
var max_scale := 1.3
var corner := 40.0
var modulate := Color.WHITE
var bottom_extra := 0.0  # rect 아래 바깥으로 더 그리는 두께 (예전 베벨 자리)
var shift := 0.0  # 눌림 — 아래로 민다


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if tex == null:
		return
	var r := rect
	r.size.y += bottom_extra
	r.position.y += shift
	var ts := tex.get_size()
	var ml := margins[0]
	var mt := margins[1]
	var mr := margins[2]
	var mb := margins[3]
	var s := minf(r.size.y / ts.y, max_scale) if fit_height else corner / maxf(ml, 1.0)
	s = minf(s, r.size.x / maxf(ml + mr, 1.0))
	s = minf(s, r.size.y / maxf(mt + mb, 1.0))
	var xs := [0.0, ml, ts.x - mr, ts.x]
	var ys := [0.0, mt, ts.y - mb, ts.y]
	var dx := [r.position.x, r.position.x + ml * s, r.end.x - mr * s, r.end.x]
	var dy := [r.position.y, r.position.y + mt * s, r.end.y - mb * s, r.end.y]
	var rid := tex.get_rid()
	for j in 3:
		for i in 3:
			var src := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, dst, rid, src,
					modulate, false, true)
