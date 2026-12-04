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
## D안 '장난감 블록' 스킨: 윗변에 돌기를 늘어놓는다(그림을 늘리면 돌기가 찌그러져서 따로 그린다).
var stud_tex: Texture2D
var stud_mod := Color.WHITE
var ear_tex: Texture2D  # 높이 EAR_MIN 넘는 버튼의 위 두 모서리 (흰 그림을 stud_mod 로 물들인다)
const EAR_MIN := 150.0
var stud_k := 0.32  # 돌기 지름 = 그린 높이 × 이 값 (몸 뒤에 그려 윗선 위로 70%쯤 보인다)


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
	if stud_tex != null:  # 몸 뒤에 먼저 — 아랫부분이 몸 윗선에 가려져 위에 꽂힌 것처럼 보인다
		var inset := (ml + mr) * s * 0.5
		if ear_tex != null and r.size.y >= EAR_MIN:
			inset = _draw_ears(to_canvas_item, r) * 2.0
		_draw_studs(to_canvas_item, r, inset)
	for j in 3:
		for i in 3:
			var src := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, dst, rid, src,
					modulate, false, true)


func _draw_studs(ci: RID, r: Rect2, inset: float) -> void:
	var ss := stud_tex.get_size()
	var d := clampf(r.size.y * stud_k, 12.0, 46.0)
	var h := d * ss.y / ss.x
	var gap := d * 1.85
	var x0 := r.position.x + maxf(inset * 0.55, d * 0.6)
	var x1 := r.end.x - maxf(inset * 0.55, d * 0.6)
	var n := maxi(1, int(floor((x1 - x0) / gap)) + 1)
	if n == 1:
		x0 = (r.position.x + r.end.x) / 2.0
		gap = 0.0
	else:
		gap = (x1 - x0) / float(n - 1)
	var y := r.position.y - h * 0.72 + maxf(2.0, r.size.y * 0.03)
	for i in n:
		var cx := x0 + gap * i
		RenderingServer.canvas_item_add_texture_rect(ci, Rect2(cx - d / 2.0, y, d, h),
				stud_tex.get_rid(), false, stud_mod)


## 위 두 모서리에 고양이 귀 (몸 뒤). 귀 하나 폭을 돌려준다.
func _draw_ears(ci: RID, r: Rect2) -> float:
	var es := ear_tex.get_size()
	var w := clampf(r.size.y * 0.24, 36.0, 80.0)
	var h := w * es.y / es.x
	var y := r.position.y - h * 0.62
	var xl := r.position.x + w * 0.05
	var xr := r.end.x - w * 0.05
	var rid := ear_tex.get_rid()
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(xl, y, w, h), rid, false, stud_mod)
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(xr, y, -w, h), rid, false, stud_mod)
	return w
