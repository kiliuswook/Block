extends RefCounted
## UI 측정 (2026-12-25 UI/UX 점검, docs/art/ui_uxscore_20261225.md) — mobile_shots `--measure` 가 화면마다 부른다.
## 화면 px 은 1080 폭 기준(로비 900 뷰포트 = ×1.2).
## - 글자: Label·Button 글자 크기 종류 수 · 가장 작은 크기 · 36 px 미만 글자 수 (그려 쓰는 글자 `UiKit.text` 는 못 본다)
## - 누를 곳: 보이는 BaseButton 수 · 짧은 변 120 px 미만 · 서로 16 px 미만으로 붙은 짝
## (class_name 없음 — preload)

const UiAudit := preload("res://tests/ui_audit.gd")
const JellyBox := preload("res://core/scripts/jelly_box.gd")
const SMALL_TEXT := 36.0
const SMALL_HIT := 120.0
const NEAR := 16.0


static func measure(root: Node, vp: Vector2) -> Dictionary:
	var k := 1080.0 / vp.x
	var sizes := {}
	var small_text: Array = []
	var btns: Array = []  # [rect, name]
	var small_hit: Array = []
	# 그리는 순서(ui_audit.analyze 와 같은 규칙) — 가장 위 딤 뒤에 있는 것은 누를 수도 읽을 수도 없으니 뺀다
	var items: Array = []
	var order := 0
	var stack: Array = [[root, 0]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var nd: Node = top[0]
		var layer: int = top[1]
		if nd is CanvasLayer:
			if not (nd as CanvasLayer).visible:
				continue
			layer = (nd as CanvasLayer).layer
		if nd is CanvasItem:
			if not (nd as CanvasItem).visible:
				continue
			items.append([layer, order, nd])
			order += 1
		var kids := nd.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append([kids[i], layer])
	items.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var dim_at := -1
	for i in items.size():
		if UiAudit._is_dim(items[i][2], vp):
			dim_at = i
	# 화면을 다 덮고 입력을 받는 판(펼친 목록의 바깥 받이 등) 아래의 버튼은 눌리지 않는다 (2026-12-25 2차 — 겹침 측정)
	var catch_at := dim_at
	for i in range(dim_at + 1, items.size()):
		var cn: Node = items[i][2]
		if cn is Control and cn.get_meta("catcher", false):
			catch_at = i
	for i in range(catch_at + 1, items.size()):
		var n: Node = items[i][2]
		if not (n is Control):
			continue
		var c := n as Control
		if c.modulate.a < 0.05:
			continue
		var xf := c.get_global_transform_with_canvas()
		var sy := xf.get_scale().y * k
		var hp: Vector2 = c.call("hit_pad") if c.has_method("hit_pad") else Vector2.ZERO  # 누르는 칸만 넓힌 버튼 (hit_pad.gd)
		var r: Rect2 = xf * Rect2(-hp, c.size + hp * 2.0)
		r = Rect2(r.position * k, r.size * k)
		# 잘라 그리는 부모(스크롤 목록 등) 밖은 눌리지 않는다 — 그 칸으로 자른다 (2026-12-25 2차, 겹침 측정)
		var full := r  # 자르기 전 (스크롤 끝에 걸쳐 반만 보이는 버튼은 '작은 누를 곳'으로 세지 않는다 — 끌면 다 보인다)
		var anc := c.get_parent()
		while anc != null and r.size.x > 0.0:
			if anc is Control and (anc as Control).clip_contents:
				var ax := (anc as Control).get_global_transform_with_canvas()
				var ar: Rect2 = ax * Rect2(Vector2.ZERO, (anc as Control).size)
				r = r.intersection(Rect2(ar.position * k, ar.size * k))
			anc = anc.get_parent()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		if r.end.x < 0.0 or r.end.y < 0.0 or r.position.x > 1080.0 or r.position.y > vp.y * k:
			continue
		var txt := ""
		if c is Label:
			txt = (c as Label).text
		elif c is Button:
			txt = (c as Button).text
		if txt.strip_edges() != "":
			var fs := float(c.get_theme_font_size("font_size")) * sy
			var key := int(round(fs))
			sizes[key] = int(sizes.get(key, 0)) + 1
			if fs < SMALL_TEXT - 0.5:
				small_text.append("%s(%d)" % [txt.strip_edges().left(12), key])
				if OS.get_cmdline_user_args().has("--measure-why"):  # 왜 작아졌나 (칸·TextFit 기록)
					print("[small] %s fs=%d sy=%.3f size=%s base=%s set=%s min=%s" % [txt.strip_edges().left(16),
							c.get_theme_font_size("font_size"), sy, c.size, c.get_meta("tf_base", "-"),
							c.get_meta("tf_set", "-"), c.get_meta("tf_min", "-")])
		if c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE \
				and not (c as BaseButton).disabled and r.size.x > 4.0 and r.size.y > 4.0:
			btns.append([r, txt.strip_edges().left(10) if txt != "" else str(c.name).left(14)])
			if minf(full.size.x, full.size.y) < SMALL_HIT - 0.5:
				small_hit.append("%s %dx%d" % [btns[-1][1], int(r.size.x), int(r.size.y)])
	var near: Array = []
	var overlap: Array = []  # 누르는 칸끼리 겹침 (2026-12-25 2차 — 한 손가락이 두 버튼에 걸린다)
	for i in btns.size():
		for j in range(i + 1, btns.size()):
			var a: Rect2 = btns[i][0]
			var b: Rect2 = btns[j][0]
			if a.intersects(b):
				var ov := a.intersection(b)
				if ov.size.x > 2.0 and ov.size.y > 2.0 and not a.encloses(b) and not b.encloses(a):
					overlap.append("%s|%s" % [btns[i][1], btns[j][1]])
				continue
			var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
			var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
			if maxf(dx, dy) < NEAR:
				near.append("%s|%s" % [btns[i][1], btns[j][1]])
	var keys := sizes.keys()
	keys.sort()
	return {"sizes": keys, "min": keys[0] if not keys.is_empty() else 0, "small_text": small_text,
			"buttons": btns.size(), "small_hit": small_hit, "near": near, "overlap": overlap}


## 그려 쓰는 글자(UiKit.text·text_wrap·pill 등 _audit_text 를 거치는 것)의 실제 화면 크기 — 2026-12-25 UI/UX 2차.
## JellyBox.audit 이 켜진 채 한 번 다시 그린 뒤 부른다. 부모 배율(scale)·뷰포트 배율을 모두 곱한 값이다.
## 막대 안 숫자처럼 tier_hold 로 일부러 작게 둔 글자도 그대로 잡힌다 (목록으로 보고 판단).
## 가장 위 딤보다 앞(위)에 그려지는 캔버스 아이템 — 딤 뒤 글자는 읽을 수 없으니 재지 않는다 (measure 와 같은 규칙).
static func top_items(root: Node, vp: Vector2) -> Dictionary:
	var items: Array = []
	var order := 0
	var stack: Array = [[root, 0]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var nd: Node = top[0]
		var layer: int = top[1]
		if nd is CanvasLayer:
			if not (nd as CanvasLayer).visible:
				continue
			layer = (nd as CanvasLayer).layer
		if nd is CanvasItem:
			if not (nd as CanvasItem).visible:
				continue
			items.append([layer, order, nd])
			order += 1
		var kids := nd.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append([kids[i], layer])
	items.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var dim_at := -1
	for i in items.size():
		if UiAudit._is_dim(items[i][2], vp):
			dim_at = i
	var out := {}
	for i in range(dim_at + 1, items.size()):
		out[items[i][2]] = true
	return out


static func drawn(vp: Vector2, root: Node = null) -> Array:
	var k := 1080.0 / vp.x
	var top := top_items(root, vp) if root != null else {}
	var out: Array = []
	var seen := {}
	for e: Dictionary in JellyBox.audit:
		if str(e.get("kind", "")) != "text" or not e.has("node"):
			continue
		var n: Variant = e.node
		if not is_instance_valid(n) or not (n as CanvasItem).is_visible_in_tree():
			continue
		var ci := n as CanvasItem
		if ci.modulate.a < 0.05 or ci.self_modulate.a < 0.05:
			continue
		if root != null and not top.has(ci):
			continue
		var xf := ci.get_global_transform_with_canvas()
		var o: Rect2 = xf * (e.outer as Rect2)
		if o.end.x < 0.0 or o.end.y < 0.0 or o.position.x * k > 1080.0 or o.position.y > vp.y:
			continue
		var px := float(e.px) * xf.get_scale().y * k
		var key := "%s|%d" % [str(e.s).left(14), int(round(px))]
		if seen.has(key):
			continue
		seen[key] = true
		if px < SMALL_TEXT - 0.5:
			out.append("%s(%d)" % [str(e.s).strip_edges().left(12), int(round(px))])
	return out


## 그려 쓰는 글자의 대비 — 찍은 화면에서 글자 자리의 바탕색(글자색과 먼 픽셀의 가운데값)을 재서 WCAG 대비를 낸다.
## 4.5:1 미만(56 px 이상 큰 글자는 3:1 미만)만 돌려준다. 2026-12-25 UI/UX 2차.
static func contrast(vp: Vector2, img: Image, root: Node = null) -> Array:
	var k := 1080.0 / vp.x
	var top := top_items(root, vp) if root != null else {}
	var sx := float(img.get_width()) / vp.x
	var out: Array = []
	var seen := {}
	for e: Dictionary in JellyBox.audit:
		if str(e.get("kind", "")) != "text" or not e.has("node") or not e.has("col"):
			continue
		var n: Variant = e.node
		if not is_instance_valid(n) or not (n as CanvasItem).is_visible_in_tree():
			continue
		var col: Color = e.col
		if col.a < 0.5:
			continue
		var ci := n as CanvasItem
		if root != null and not top.has(ci):
			continue
		var xf := ci.get_global_transform_with_canvas()
		var o: Rect2 = xf * (e.outer as Rect2)
		var r := Rect2i(Vector2i(o.position * sx), Vector2i(o.size * sx)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
		if r.size.x < 4 or r.size.y < 4:
			continue
		var lum: Array = []
		for yy in range(r.position.y, r.end.y, maxi(1, r.size.y / 6)):
			for xx in range(r.position.x, r.end.x, maxi(1, r.size.x / 24)):
				var p := img.get_pixel(xx, yy)
				if absf(p.r - col.r) + absf(p.g - col.g) + absf(p.b - col.b) > 0.35:
					lum.append(_lum(p))
		if lum.size() < 6:
			continue
		lum.sort()
		var bg: float = lum[lum.size() / 2]
		var fg := _lum(col)
		var cr := (maxf(bg, fg) + 0.05) / (minf(bg, fg) + 0.05)
		var px := float(e.px) * xf.get_scale().y * k
		var need := 3.0 if px >= 56.0 else 4.5
		var key := str(e.s).left(14)
		if cr < need and not seen.has(key):
			seen[key] = true
			out.append("%s(%.1f:1 #%s)" % [str(e.s).strip_edges().left(12), cr, col.to_html(false)])
	return out


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


static func line(name: String, m: Dictionary) -> String:
	var ovl: Array = m.get("overlap", [])
	return "%s\tsizes=%d\tmin=%d\tsmall_text=%d\tbuttons=%d\tsmall_hit=%d\tnear=%d\toverlap=%d\t%s\t%s\tnear:%s\toverlap:%s" % [
			name, (m.sizes as Array).size(), int(m.min), (m.small_text as Array).size(), int(m.buttons),
			(m.small_hit as Array).size(), (m.near as Array).size(), ovl.size(),
			",".join(PackedStringArray((m.small_text as Array).slice(0, 6))),
			",".join(PackedStringArray((m.small_hit as Array).slice(0, 6))),
			",".join(PackedStringArray((m.near as Array).slice(0, 20))),
			",".join(PackedStringArray(ovl.slice(0, 20)))]
