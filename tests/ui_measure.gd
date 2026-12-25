extends RefCounted
## UI 측정 (2026-12-25 UI/UX 점검, docs/art/ui_uxscore_20261225.md) — mobile_shots `--measure` 가 화면마다 부른다.
## 화면 px 은 1080 폭 기준(로비 900 뷰포트 = ×1.2).
## - 글자: Label·Button 글자 크기 종류 수 · 가장 작은 크기 · 36 px 미만 글자 수 (그려 쓰는 글자 `UiKit.text` 는 못 본다)
## - 누를 곳: 보이는 BaseButton 수 · 짧은 변 120 px 미만 · 서로 16 px 미만으로 붙은 짝
## (class_name 없음 — preload)

const UiAudit := preload("res://tests/ui_audit.gd")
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
	for i in range(dim_at + 1, items.size()):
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
			if minf(r.size.x, r.size.y) < SMALL_HIT - 0.5:
				small_hit.append("%s %dx%d" % [btns[-1][1], int(r.size.x), int(r.size.y)])
	var near: Array = []
	for i in btns.size():
		for j in range(i + 1, btns.size()):
			var a: Rect2 = btns[i][0]
			var b: Rect2 = btns[j][0]
			if a.intersects(b):
				continue  # 겹침은 ui_audit 몫 (붙여 그린 묶음·겹친 투명 판)
			var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
			var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
			if maxf(dx, dy) < NEAR:
				near.append("%s|%s" % [btns[i][1], btns[j][1]])
	var keys := sizes.keys()
	keys.sort()
	return {"sizes": keys, "min": keys[0] if not keys.is_empty() else 0, "small_text": small_text,
			"buttons": btns.size(), "small_hit": small_hit, "near": near}


static func line(name: String, m: Dictionary) -> String:
	return "%s\tsizes=%d\tmin=%d\tsmall_text=%d\tbuttons=%d\tsmall_hit=%d\tnear=%d\t%s\t%s" % [
			name, (m.sizes as Array).size(), int(m.min), (m.small_text as Array).size(), int(m.buttons),
			(m.small_hit as Array).size(), (m.near as Array).size(),
			",".join(PackedStringArray((m.small_text as Array).slice(0, 6))),
			",".join(PackedStringArray((m.small_hit as Array).slice(0, 6)))]
