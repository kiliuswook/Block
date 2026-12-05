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
## 블록 스킨 판: 주어진 rect 가 그림의 "안쪽 면"(크림)이 되도록 테·귀·입술을 rect 바깥으로 내민다.
## [왼, 위, 오, 아래] 텍스처 px (UiKit.BLOCK_FACE). 비어 있으면 예전처럼 rect 에 그림 전체를 맞춘다.
var outset := PackedFloat32Array()
## D안 '장난감 블록' 스킨: 윗변에 돌기를 늘어놓는다(그림을 늘리면 돌기가 찌그러져서 따로 그린다).
## 돌기는 그림이 아니라 코드로 그린 원통이다 — 몸과 같은 색 · 같은 굵기 잉크 테 · 몸 뒤에 그려 아랫단이
## 몸 윗선에 묻힌다(시안 D 처럼 블록에 꽂힌 모양). 2026-12-04 2차: 납작한 그림 돌기가 따로 떠 보여서 바꿨다.
var studs := false
var stud_mod := Color.WHITE  # 돌기 몸 색
const STUD_INK := Color("260c04")  # 버튼 그림 외곽선 색 (btn_*.png 윗선에서 잰 값)
const OUTLINE_PX := 5.0  # 버튼 그림(높이 128)의 외곽선 굵기
var stud_k := 0.30  # 돌기 지름 = 그린 높이 × 이 값
const STUD_MIN_H := 72.0  # 이보다 낮은 버튼은 돌기를 달지 않는다

## UI 겹침 점검(tests/ui_audit.gd)용 기록 — 켜 두면 그린 판마다 {ci, outer, face, kind} 를 남긴다(그린 캔버스
## 아이템 좌표). outer = 테·귀·돌기까지 그림이 차지한 자리, face = 내용이 앉아도 되는 안쪽 면. 게임에서는 꺼져 있다.
static var audit_on := false
var face_px := PackedFloat32Array()  # 그림의 안쪽 면 [왼·위·오·아래] 텍스처 px (UiKit.BLOCK_FACE, 점검용)
var name := ""
static var audit: Array = []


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
	if outset.size() == 4:  # 2026-12-04: 내용이 테 위에 올라앉지 않게 판을 바깥으로 키운다
		r = r.grow_individual(outset[0] * s, outset[1] * s, outset[2] * s, outset[3] * s)
	var xs := [0.0, ml, ts.x - mr, ts.x]
	var ys := [0.0, mt, ts.y - mb, ts.y]
	var dx := [r.position.x, r.position.x + ml * s, r.end.x - mr * s, r.end.x]
	var dy := [r.position.y, r.position.y + mt * s, r.end.y - mb * s, r.end.y]
	var rid := tex.get_rid()
	if audit_on:
		var outer := r
		var face := rect
		if outset.size() != 4:
			var fp := face_px if face_px.size() == 4 else PackedFloat32Array([ml * 0.6, mt * 0.6, mr * 0.6, mb * 0.6])
			face = r.grow_individual(-fp[0] * s, -fp[1] * s, -fp[2] * s, -fp[3] * s)
		var kind := "card" if outset.size() == 4 else ("btn" if fit_height else "panel")
		if studs and r.size.y >= STUD_MIN_H:
			var d := minf(maxf(maxf(r.size.y * stud_k, r.size.x / 11.0), 26.0), minf(r.size.y * 0.5, 60.0))
			outer = outer.grow_side(SIDE_TOP, d * 0.5)
		audit.append({"ci": to_canvas_item, "outer": outer, "face": face, "kind": kind, "name": name})
	if studs:  # 몸 뒤에 먼저 — 아랫부분이 몸 윗선에 가려져 위에 꽂힌 것처럼 보인다
		_draw_studs(to_canvas_item, r, ml * s, mr * s, s * ts.y / 128.0)
	for j in 3:
		for i in 3:
			var src := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var dst := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, dst, rid, src,
					modulate, false, true)


func _draw_studs(ci: RID, r: Rect2, cl: float, cr: float, k: float) -> void:
	if r.size.y < STUD_MIN_H:  # 작은 버튼(판 안의 '랭킹 보기' 등)은 돌기 없이 — 점처럼 보인다
		return
	# 작은 버튼·축소된 판 안의 넓적한 탭도 돌기가 점처럼 잘아지지 않게 폭으로도 잡는다(한 줄 열 알 안팎)
	var d := minf(maxf(maxf(r.size.y * stud_k, r.size.x / 11.0), 26.0), minf(r.size.y * 0.5, 60.0))
	var rx := d / 2.0
	var ry := d * 0.19  # 윗면 타원 반높이
	var ow := maxf(2.0, OUTLINE_PX * k)  # 몸 외곽선과 같은 굵기
	var top := r.position.y
	var yc := top - d * 0.30  # 윗면 타원 가운데 (몸 윗선 위로 솟은 높이)
	var bot := top + ow * 1.6  # 몸 뒤로 묻히는 아랫단
	var x0 := r.position.x + cl * 0.55 + rx
	var x1 := r.end.x - cr * 0.55 - rx
	var gap := d * 1.7
	var n := maxi(1, int(floor((x1 - x0) / gap)) + 1)
	if n == 1 or x1 <= x0:  # 좁은 버튼: 들어가면 두 알(30% · 70%), 아니면 가운데 한 알
		n = 2 if r.size.x >= d * 2.4 else 1
		x0 = r.position.x + r.size.x * (0.3 if n == 2 else 0.5)
		gap = r.size.x * 0.4
	else:
		gap = (x1 - x0) / float(n - 1)
	var side := stud_mod.darkened(0.22)
	var face := stud_mod.lightened(0.06)
	var shine := Color(1, 1, 1, 0.55)
	for i in n:
		var cx := x0 + gap * i
		_poly(ci, _cyl(cx, yc, rx + ow, ry + ow, bot), STUD_INK)
		_poly(ci, _cyl(cx, yc, rx, ry, bot), side)
		_poly(ci, _ell(Vector2(cx, yc), rx, ry, 0.0, TAU), face)
		_poly(ci, _ell(Vector2(cx - rx * 0.38, yc - ry * 0.15), rx * 0.30, ry * 0.42, 0.0, TAU), shine)


## 원통 실루엣: 윗면 타원의 위쪽 반 + 아래로 곧게 bot 까지.
func _cyl(cx: float, yc: float, rx: float, ry: float, bot: float) -> PackedVector2Array:
	var pts := _ell(Vector2(cx, yc), rx, ry, PI, TAU)
	pts.append(Vector2(cx + rx, bot))
	pts.append(Vector2(cx - rx, bot))
	return pts


func _ell(c: Vector2, rx: float, ry: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 20
	for i in steps + 1:
		var a := lerpf(a0, a1, float(i) / steps)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _poly(ci: RID, pts: PackedVector2Array, col: Color) -> void:
	RenderingServer.canvas_item_add_polygon(ci, pts, PackedColorArray([col]))
