extends RefCounted
## UI 겹침·잘림 점검 (2026-12-05 원더: "UI 사이즈 — 비슷한 문제가 너무 많다, 전체 확인").
## 화면을 그릴 때 JellyBox 가 남긴 기록(판 = 테·귀·돌기까지 그림 자리 + 내용이 앉을 안쪽 면, 글자 = 그린 자리)과
## 화면의 Label 노드를 화면 좌표로 모아 세 가지를 찾는다:
##   1. 판끼리 겹침 — 두 판의 그림 자리가 겹치는데 한쪽이 다른 쪽 안쪽 면에 쏙 들어가 있지도 않다
##      (카드 테끼리, 버튼 돌기가 카드 입술·귀에 닿음 등)
##   2. 글자가 테를 밟음 — 글자가 판의 그림 자리에 걸치는데 안쪽 면 안에 다 들어가 있지 않다
##   3. 화면 밖 — 판이 화면 끝에서 잘린다 (스크롤 영역 안에서 잘린 것은 빼고, 화면 폭을 다 덮는 바도 뺀다)
##   4. 간격 — 큰 카드 둘이 겹치진 않지만 테 바깥끼리 MIN_GAP 보다 붙어 있다 (2026-12-09, docs/art/ui_spacing.md)
## 딤(어두운 막)이 깔린 팝업이 떠 있으면 그 뒤 것은 보지 않는다.
## 쓰는 곳: tests/mobile_shots.gd 의 `--audit` (화면마다 audit.txt 한 줄 + 걸린 화면은 빨간 표시 그림).
## class_name 없음 — preload.

const JellyBox := preload("res://core/scripts/jelly_box.gd")
const TOL := 3.0  # 이만큼은 맞닿아도 겹침으로 치지 않는다 (붙여 그린 버튼 묶음 등)
## draw_set_transform 으로 통째로 옮기거나 줄여 그리는 스크립트 — 기록 좌표를 화면 좌표로 바꿀 수 없어
## 같은 아이템 안에서만 비교한다.
const LOCAL_ONLY := ["death_popup.gd", "battle_result.gd", "matching_overlay.gd", "gacha_show.gd",
		"intro_show.gd", "mode_demo.gd", "battle_hud.gd", "mini_board.gd", "multi_lobby.gd",
		"next_preview.gd", "player.gd", "cat_sprite.gd", "achievements_panel.gd"]
const DIM_SCRIPTS := ["battle_result.gd", "matching_overlay.gd"]
## 일부러 겹쳐 짠 부품(위 바 지갑 알약 + [+], 탭 바 위로 솟는 탭) — 통째로 뺀다. 눈으로 확인한 것.
const SKIP_SCRIPTS := ["user_hud.gd", "lobby_tabs.gd", "lobby_head.gd"]
## 큰 카드(블록 테까지 넣은 바깥)끼리 최소 틈 — 이보다 붙으면 "간격" 으로 적는다 (2026-12-09 원더 "UI 간격 지침")
const MIN_GAP := 14.0  # = UiKit.CARD_GAP
## 일부러 판 밖으로 내민 장식 그림 (정밀 점검 '그림↔테' 에서 뺀다 — 눈으로 확인한 것)
## art_dice 는 draw_set_transform 아래에서 그려 기록 좌표가 화면과 다르다.
const DECO_PICS := ["art_dice.png", "capsule_lid.png", "art_check.png"]
const TEXT_TEXT := 4.0  # 두 글자 줄이 위아래로 이만큼 넘게 겹치면 (아래 획 끝끼리 살짝 닿는 것은 뺀다)
const TEXT_AIR := 6.0  # 버튼 밖 글자와 버튼 사이 최소 틈 (5차 83)
const BIG := Vector2(200.0, 150.0)  # 이보다 큰 판(카드·패널)만 "테"로 본다 — 작은 알약·칩 속 겹침은 디자인


static func begin() -> void:
	JellyBox.audit.clear()
	JellyBox.audit_on = true


static func end() -> void:
	JellyBox.audit_on = false
	JellyBox.audit.clear()


## 모든 캔버스 아이템을 다시 그리게 한다 — 기록은 그리는 순간에만 남는다.
static func redraw_all(root: Node) -> void:
	JellyBox.audit.clear()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem:
			(n as CanvasItem).queue_redraw()
		for c in n.get_children():
			stack.append(c)


static func _script_name(n: Node) -> String:
	var s: Script = n.get_script()
	return s.resource_path.get_file() if s != null else ""


static func _is_dim(n: CanvasItem, vp: Vector2) -> bool:
	if not (n is Control):
		return false
	var c := n as Control
	var r := c.get_global_rect()
	if r.size.x < vp.x * 0.95 or r.size.y < vp.y * 0.95:
		return false
	if c.has_meta("ui_dim"):
		return true
	if c is ColorRect:
		return (c as ColorRect).color.a >= 0.3
	if _script_name(c) in DIM_SCRIPTS:
		return true
	if c is Button or c is Panel:
		var sb := c.get_theme_stylebox("normal" if c is Button else "panel")
		if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a >= 0.3:
			return true
	return false


## 화면을 점검해 찾은 것들을 돌려준다: [{kind, msg, rects: [Rect2...]}].
static func analyze(root: Node, vp: Vector2) -> Array:
	# 그리는 순서대로 아이템 목록 (캔버스 레이어 → 트리 순서)
	var items: Array = []  # [layer, order, node]
	var order := 0
	var stack: Array = [[root, 0]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		var layer: int = top[1]
		if n is CanvasLayer:
			if not (n as CanvasLayer).visible:
				continue
			layer = (n as CanvasLayer).layer
		if n is CanvasItem:
			if not (n as CanvasItem).visible:
				continue
			items.append([layer, order, n])
			order += 1
		var kids := n.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append([kids[i], layer])
	items.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var rank := {}  # rid -> 그리는 순번
	var node_of := {}
	var dim_at := -1
	for i in items.size():
		var ci: CanvasItem = items[i][2]
		rank[ci.get_canvas_item()] = i
		node_of[ci.get_canvas_item()] = ci
		if _is_dim(ci, vp):
			dim_at = i
	# 기록 → 화면 좌표
	var recs: Array = []
	var hud_recs: Array = []  # 위 바(user_hud) 그림 자리 — 화면 버튼·글자를 덮는지 (5차 83)
	var seq := -1
	for e: Dictionary in JellyBox.audit:
		seq += 1
		var ci: CanvasItem = node_of.get(e.ci)
		if ci == null or not ci.is_visible_in_tree():
			continue
		var at: int = rank[e.ci]
		if at < dim_at:
			continue  # 딤 뒤
		var xf := ci.get_global_transform_with_canvas()
		if _script_name(ci) in SKIP_SCRIPTS or _under_skip(ci):
			if (_script_name(ci) == "user_hud.gd" or _under(ci, "user_hud.gd")) and e.kind != "text":
				hud_recs.append({"outer": xf * (e.outer as Rect2), "node": ci})
			continue
		var local_only := _script_name(ci) in LOCAL_ONLY
		var clip := _clip_of(ci, vp)
		var outer: Rect2 = xf * (e.outer as Rect2)
		var face: Rect2 = xf * (e.face as Rect2) if e.kind != "text" else Rect2()
		var vis := outer.intersection(clip)
		if vis.size.x <= 1.0 or vis.size.y <= 1.0:
			continue
		var full: Rect2 = xf * (e.get("full", e.outer) as Rect2)
		recs.append({"kind": e.kind, "outer": outer, "face": face, "vis": vis, "clip": clip,
				"ci": e.ci, "local": local_only, "node": ci, "s": e.get("s", ""),
				"lo": e.outer, "lf": e.face, "full": full, "lfull": e.get("full", e.outer),
				"name": e.get("name", ""), "ord": Vector2i(at, seq)})
	# Label 노드 글자
	for it: Array in items:
		var l = it[2]
		if not (l is Label) or (it[1] as int) < 0:
			continue
		if rank[(l as Label).get_canvas_item()] < dim_at or _under_skip(l):
			continue
		var tr := _label_rect(l)
		if tr.size.x <= 0.0:
			continue
		var clip := _clip_of(l, vp)
		var vis := tr.intersection(clip)
		if vis.size.x <= 1.0 or vis.size.y <= 1.0:
			continue
		var tf := _label_rect(l, true)
		recs.append({"kind": "text", "outer": tr, "face": Rect2(), "vis": vis, "clip": clip,
				"ci": (l as Label).get_canvas_item(), "local": false, "node": l, "s": (l as Label).text,
				"full": tf, "lfull": tf, "ord": Vector2i(rank[(l as Label).get_canvas_item()], 1 << 30)})
	var found: Array = []
	var seen := {}
	# 5. 글자 넘침 — Label·Button 글자가 제 칸이나 담긴 판 밖으로 나가거나 잘림 (2026-12-17 언어 전수 점검)
	for it: Array in items:
		var c = it[2]
		if not (c is Label or c is Button) or rank[(c as CanvasItem).get_canvas_item()] < dim_at:
			continue
		_overflow(c as Control, vp, found, seen)
	for i in recs.size():
		var a: Dictionary = recs[i]
		if a.kind == "pic":
			continue  # 그림은 아래 정밀 점검(_strict)이 본다 (날아가는 코인 등은 화면 밖에서 출발한다)
		# 3. 화면 밖
		if a.kind != "text" and not a.local and a.clip.size.x >= vp.x - 1.0 \
				and a.outer.size.x < vp.x * 0.97:
			var screen := Rect2(Vector2.ZERO, vp).grow(1.0)
			if not screen.encloses(a.outer):
				_add(found, seen, "화면 밖", "%s %s 가 화면 끝에서 잘림 %s" % [_who(a), a.kind, _r(a.outer)],
						[a.outer])
		for j in range(i + 1, recs.size()):
			var b: Dictionary = recs[j]
			if (a.kind == "text" and b.kind == "text") or b.kind == "pic":
				continue
			var same: bool = a.ci == b.ci
			if (a.local or b.local) and not same:
				continue
			var ao: Rect2 = a.lo if same and a.local else a.vis
			var bo: Rect2 = b.lo if same and b.local else b.vis
			var af: Rect2 = a.lf if same and a.local else a.face
			var bf: Rect2 = b.lf if same and b.local else b.face
			if a.kind == "text" or b.kind == "text":
				var t: Rect2 = ao if a.kind == "text" else bo
				var box: Dictionary = b if a.kind == "text" else a
				var bx_o: Rect2 = bo if a.kind == "text" else ao
				var bx_f: Rect2 = bf if a.kind == "text" else af
				if not t.grow(-TOL).intersects(bx_o):
					continue
				if bx_f.grow(TOL).encloses(t):
					continue
				# 판보다 큰 글자 줄(판 위에 올린 큰 제목 등)은 판 안에 있다고 볼 수 없다 — 그래도 걸친 것은 표시
				_add(found, seen, "글자↔테",
						"'%s' 글자가 %s %s 테를 밟음" % [_short(str((a if a.kind == "text" else b).s)),
						_who(box), box.kind], [t, bx_o])
				continue
			if not ao.grow(-TOL).intersects(bo.grow(-TOL)):
				# 4. 간격 부족 — 큰 판 둘이 겹치진 않아도 테 바깥끼리 MIN_GAP 보다 붙어 있음 (docs/art/ui_spacing.md)
				if _big(a) and _big(b) and a.kind == "card" and b.kind == "card":
					var g := _gap(ao, bo)
					if g >= 0.0 and g < MIN_GAP:
						_add(found, seen, "간격", "%s card 와 %s card 사이 %d px (최소 %d)" % [_who(a), _who(b),
								int(g), int(MIN_GAP)], [ao, bo])
				continue
			if not (_big(a) or _big(b)):
				continue
			if af.grow(TOL).encloses(bo) or bf.grow(TOL).encloses(ao):
				continue
			if ao.grow(TOL).encloses(bo) and bo.grow(TOL).encloses(ao):
				continue  # 같은 판을 두 번 (그림자·겹쳐 그리기)
			if ao.encloses(bo) or bo.encloses(ao):
				var outer_box: Dictionary = a if ao.encloses(bo) else b
				if not _big(outer_box):
					continue
				# 한쪽이 다른 쪽 그림 자리 안에 있지만 안쪽 면을 넘어 테에 걸침
				_add(found, seen, "판↔테", "%s %s 가 %s %s 의 테에 걸침" % [_who(b), b.kind, _who(a), a.kind],
						[ao, bo])
			else:
				_add(found, seen, "판↔판", "%s %s 와 %s %s 겹침" % [_who(a), a.kind, _who(b), b.kind],
						[ao, bo])
	_strict(recs, hud_recs, items, rank, dim_at, vp, found, seen)
	return found


## 정밀 겹침 (12-25 UI/UX 5차 83 — 감사 0건인데 재화 알약이 [쿠폰 입력]을 덮고, 레벨업 두 버튼이 붙고,
## 보상 그림이 카드 테를 밟고, NEW 딱지가 이름을 가린 것을 못 잡았다). 실제 그린 사각형끼리 잰다:
##   글자↔글자 · 글자↔버튼(아래 획까지) · 버튼↔버튼 · 그림↔카드 테 · 위 바↔화면 버튼·글자
static func _strict(recs0: Array, hud_recs: Array, items: Array, rank: Dictionary, dim_at: int, vp: Vector2,
		found: Array, seen: Dictionary) -> void:
	var recs := recs0.duplicate()
	var jelly_ci := {}  # 젤리 그림 기록이 있는 버튼 — 노드 자리(누르는 칸까지 큰)는 쓰지 않는다
	for r0: Dictionary in recs0:
		if r0.kind == "btn":
			jelly_ci[r0.ci] = true
	# 그림 버튼(StyleBox 로 그리는 Button 노드)도 버튼으로 — 젤리 그림 기록이 없는 회색·납작 버튼 (73 [오늘 주사위 끝])
	for it: Array in items:
		var n = it[2]
		if not (n is Button) or rank[(n as CanvasItem).get_canvas_item()] < dim_at:
			continue
		if not _visible_button(n as Button, vp) or _script_name(n) in SKIP_SCRIPTS or _under_skip(n):
			continue
		if jelly_ci.has((n as CanvasItem).get_canvas_item()):
			continue
		var c := n as Control
		var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		var clip := _clip_of(c, vp)
		var vis := r.intersection(clip)
		if vis.size.x <= 1.0 or vis.size.y <= 1.0:
			continue
		recs.append({"kind": "btn", "outer": r, "face": r, "vis": vis, "clip": clip, "ci": c.get_canvas_item(),
				"local": false, "node": c, "s": "", "full": vis, "ord": Vector2i(rank[c.get_canvas_item()], -1)})
	for i in recs.size():
		var a: Dictionary = recs[i]
		for j in range(i + 1, recs.size()):
			var b: Dictionary = recs[j]
			var same: bool = a.ci == b.ci
			if (a.local or b.local) and not same:
				continue
			var key := "local" if same and (a.local or b.local) else ""
			var af: Rect2 = a.lfull if key != "" and a.has("lfull") else a.get("full", a.vis)
			var bf: Rect2 = b.lfull if key != "" and b.has("lfull") else b.get("full", b.vis)
			var ao: Rect2 = a.lo if key != "" else a.vis
			var bo: Rect2 = b.lo if key != "" else b.vis
			var bface: Rect2 = b.lf if key != "" else b.face
			var aface: Rect2 = a.lf if key != "" else a.face
			if a.kind == "text" and b.kind == "text":
				if str(a.s) == str(b.s):
					continue  # 그림자·외곽선으로 같은 글자를 겹쳐 그림
				var x := af.grow(-2.0).intersection(bf.grow(-2.0))
				if x.size.x > 2.0 and x.size.y > TEXT_TEXT:
					_add(found, seen, "글자↔글자", "'%s' 와 '%s' 글자가 겹침" % [_short(str(a.s)), _short(str(b.s))],
							[af, bf])
				continue
			if a.kind == "text" or b.kind == "text":
				var t: Dictionary = a if a.kind == "text" else b
				var o: Dictionary = b if a.kind == "text" else a
				var tf: Rect2 = af if a.kind == "text" else bf
				var oo: Rect2 = bo if a.kind == "text" else ao
				if o.kind != "btn" and o.kind != "pic":
					continue
				# 버튼·그림 바깥에 있는 글자인데 아래 획까지 넣은 자리가 버튼·그림에 덮임 (글자 가운데가 그 밖)
				var of: Rect2 = (bface if a.kind == "text" else aface) if o.kind == "btn" else oo
				if of.has_point(tf.get_center()) or str(t.s).begins_with(" "):
					continue  # 버튼 위 글자 · 앞 여백에 아이콘을 얹은 줄
				if not _after(o, t):
					continue  # 버튼·그림이 글자보다 먼저 그려졌다 — 글자가 위에 있어 가려지지 않는다 (딱지·리본)
				if o.kind == "pic" and tf.grow(TOL).encloses(oo):
					continue  # 글자 칸 안 앞 여백에 얹은 아이콘 (설정 줄 등)
				# 버튼은 틈 TEXT_AIR 안으로 붙어도 가려진 것처럼 보인다 (73 '캔 +7개' 아래가 버튼 돌기에 닿음)
				var x := tf.grow(TEXT_AIR if o.kind == "btn" else 0.0).intersection(oo.grow(0.0 if o.kind == "btn" else -TOL))
				if x.size.x > 4.0 and x.size.y > 2.0:
					_add(found, seen, "글자↔" + ("버튼" if o.kind == "btn" else "그림"),
							"'%s' 글자가 %s %s 에 가려짐" % [_short(str(t.s)), _who(o), o.kind], [tf, oo])
				continue
			if a.kind == "btn" and b.kind == "btn" and not same:
				if ao.grow(-TOL).intersects(bo.grow(-TOL)) and not ao.encloses(bo) and not bo.encloses(ao):
					_add(found, seen, "버튼↔버튼", "%s 와 %s 버튼이 겹침" % [_who(a), _who(b)], [ao, bo])
				continue
			if (a.kind == "pic") != (b.kind == "pic"):
				var p: Dictionary = a if a.kind == "pic" else b
				var c: Dictionary = b if a.kind == "pic" else a
				var po: Rect2 = ao if a.kind == "pic" else bo
				var co: Rect2 = bo if a.kind == "pic" else ao
				var cf: Rect2 = bface if a.kind == "pic" else aface
				if c.kind != "card" and not _big(c):
					continue
				if str(p.get("name", "")) in DECO_PICS:
					continue
				if po.size.x > co.size.x * 0.6 or not co.has_point(po.get_center()):
					continue  # 카드만 한 그림(배경)·카드 밖 그림은 뺀다
				if cf.grow(TOL).encloses(po):
					continue
				if po.intersects(co.grow(-TOL)):
					_add(found, seen, "그림↔테", "%s 그림(%s)이 %s %s 테를 밟음" % [str(p.node.name), str(p.get("name", "")), _who(c), c.kind],
							[po, co])
	# 위 바 ↔ 화면 버튼·글자 (위 바는 늘 맨 위 층이라 덮인 것은 못 누르거나 못 읽는다)
	if hud_recs.is_empty():
		return
	for it: Array in items:
		var n = it[2]
		if not (n is Button) or rank[(n as CanvasItem).get_canvas_item()] < dim_at:
			continue
		if _script_name(n) in SKIP_SCRIPTS or _under_skip(n) or not (n as Control).is_visible_in_tree():
			continue
		var c := n as Control
		if c.mouse_filter == Control.MOUSE_FILTER_IGNORE or c.size.x < 8.0:
			continue
		var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		r = r.intersection(_clip_of(c, vp))
		if r.size.x >= vp.x * 0.9 and r.size.y >= vp.y * 0.6:
			continue  # 화면을 덮는 '바깥 누르면 닫기' 막
		for h: Dictionary in hud_recs:
			var x: Rect2 = (h.outer as Rect2).grow(-TOL).intersection(r)
			if x.size.x > 2.0 and x.size.y > 2.0:
				_add(found, seen, "위 바↔버튼", "위 바 %s 가 %s 버튼을 덮음 %s" % [str(h.node.name), _who({"node": c}), _r(r)],
						[h.outer, r])
	for t: Dictionary in recs:
		if t.kind != "text":
			continue
		for h: Dictionary in hud_recs:
			var x: Rect2 = (h.outer as Rect2).grow(-TOL).intersection(t.get("full", t.vis))
			if x.size.x > 2.0 and x.size.y > 2.0:
				_add(found, seen, "위 바↔글자", "위 바 %s 가 '%s' 글자를 덮음" % [str(h.node.name), _short(str(t.s))],
						[h.outer, t.get("full", t.vis)])


## 그림 버튼인가 — 투명한 누름 칸(hit_pad·납작 버튼)·화면을 덮는 막은 빼고, 보이는 판을 그리는 Button 만.
static func _visible_button(b: Button, vp: Vector2) -> bool:
	if not b.is_visible_in_tree() or b.size.x < 40.0 or b.size.y < 30.0 or _script_name(b) == "hit_pad.gd":
		return false
	if b.size.x >= vp.x * 0.9 and b.size.y >= vp.y * 0.6:
		return false
	if b.flat:
		return false
	var sb := b.get_theme_stylebox("disabled" if b.disabled else "normal")
	if sb == null or sb is StyleBoxEmpty:
		return false
	if sb is StyleBoxFlat:
		var f := sb as StyleBoxFlat
		return f.bg_color.a > 0.1 or (f.border_width_bottom > 0 and f.border_color.a > 0.1)
	return true


## a 가 b 보다 나중에(위에) 그려졌나.
static func _after(a: Dictionary, b: Dictionary) -> bool:
	var x: Vector2i = a.get("ord", Vector2i.ZERO)
	var y: Vector2i = b.get("ord", Vector2i.ZERO)
	return x.x > y.x or (x.x == y.x and x.y > y.y)


static func _under(n: Node, script: String) -> bool:
	var p := n.get_parent()
	while p != null:
		if _script_name(p) == script:
			return true
		p = p.get_parent()
	return false


## 글자 넘침 (2026-12-17 원더 "언어 변경시 텍스트가 UI영역을 넘기는 경우" — docs/art/ui_spacing.md 6절).
##   - 잘림: clip_text·말줄임·max_lines 로 글자 일부가 안 보인다
##   - 넘침: 글자가 담긴 판(Button·Panel·카드 표시 Control) 밖으로 나간다
static func _overflow(c: Control, vp: Vector2, found: Array, seen: Dictionary) -> void:
	var s: String = (c as Label).text if c is Label else (c as Button).text
	if s.strip_edges() == "" or c.size.x <= 2.0 or c.size.y <= 2.0:
		return
	if c is Label and (c as Label).visible_ratio < 1.0:
		return  # 글자가 한 자씩 나오는 연출 중
	var f := c.get_theme_font("font")
	var fsz := c.get_theme_font_size("font_size")
	if f == null:
		return
	var who := "%s(%s)" % [c.name, _script_name(c)] if _script_name(c) != "" else str(c.name)
	var xf := c.get_global_transform_with_canvas()
	var g := Rect2(xf.origin, c.size * xf.get_scale())
	if not Rect2(Vector2.ZERO, vp).intersects(g):
		return
	var cut := false
	if c is Label:
		var l := c as Label
		var lw := 0.0
		for line in s.split("\n"):
			lw = maxf(lw, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			cut = lw > l.size.x + 2.0
		else:
			var lh := f.get_height(fsz) + l.get_theme_constant("line_spacing")
			var lines := l.get_line_count()
			if l.max_lines_visible >= 0 and lines > l.max_lines_visible:
				cut = true
			elif l.clip_text and lines * lh > l.size.y + lh * 0.5:
				cut = true
	else:
		var b := c as Button
		var sb := b.get_theme_stylebox("normal")
		var pad := sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) if sb != null else 0.0
		var icon_w := 0.0
		if b.icon != null:
			icon_w = b.icon.get_width() + b.get_theme_constant("h_separation")
		var need := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x + pad + icon_w
		if b.autowrap_mode == TextServer.AUTOWRAP_OFF:
			cut = need > b.size.x + 2.0
	if cut:
		_add(found, seen, "글자 넘침", "'%s' 글자가 %s 칸에서 잘림 (%s)" % [_short(s), who, _r(g)], [g])
		return
	# 담긴 판 밖으로
	var tr := _label_rect(c as Label) if c is Label else g
	if tr.size.x <= 0.0 or _under_skip(c):
		return
	if not _clip_of(c, vp).encloses(tr):
		return  # 스크롤 영역에 반쯤 가린 줄 — 판도 같이 가려 있어 비교하지 않는다
	var p := c.get_parent()
	while p != null and p is Control:
		var pc := p as Control
		if pc is Button or pc is Panel or pc is PanelContainer or pc.has_meta("ui_card"):
			var pr := Rect2(pc.get_global_transform_with_canvas().origin, pc.size * pc.get_global_transform_with_canvas().get_scale())
			if pr.size.x > 2.0 and not pr.grow(2.0).encloses(tr):
				_add(found, seen, "글자 넘침", "'%s' 글자가 %s 판 밖으로 나감 (%s)" % [_short(s), str(pc.name), _r(tr)],
						[tr, pr])
			return
		p = p.get_parent()


## 마주 보는 두 상자 사이 틈 (한 축으로 겹쳐 마주 볼 때만, 아니면 -1).
static func _gap(a: Rect2, b: Rect2) -> float:
	var ox := minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
	var oy := minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
	if ox > 0.0:
		return maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	if oy > 0.0:
		return maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	return -1.0


static func _big(r: Dictionary) -> bool:
	if r.kind == "card":
		return true
	var o: Rect2 = r.outer
	return r.kind == "panel" and o.size.x >= BIG.x and o.size.y >= BIG.y


static func _under_skip(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if _script_name(p) in SKIP_SCRIPTS:
			return true
		p = p.get_parent()
	return false


static func _add(found: Array, seen: Dictionary, kind: String, msg: String, rects: Array) -> void:
	if seen.has(msg):
		return
	seen[msg] = true
	found.append({"kind": kind, "msg": msg, "rects": rects})


static func _who(r: Dictionary) -> String:
	var n: Node = r.node
	var sn := _script_name(n)
	return "%s(%s)" % [n.name, sn] if sn != "" else str(n.name)


static func _short(s: String) -> String:
	s = s.replace("\n", " ")
	return s.substr(0, 14) + ("…" if s.length() > 14 else "")


static func _r(r: Rect2) -> String:
	return "[%d,%d %dx%d]" % [r.position.x, r.position.y, r.size.x, r.size.y]


## 스크롤·잘라 그리기 조상이 있으면 그 화면 자리, 없으면 화면 전체.
static func _clip_of(n: Node, vp: Vector2) -> Rect2:
	var clip := Rect2(Vector2(-100000, -100000), Vector2(200000, 200000))
	var p := n.get_parent()
	while p != null:
		if p is Control and (p as Control).clip_contents:
			clip = clip.intersection((p as Control).get_global_rect())
		p = p.get_parent()
	if clip.size.x > 100000.0:
		return Rect2(Vector2(-100000, -100000), Vector2(200000, 200000))
	return clip


## Label 이 실제로 글자를 그리는 자리 (화면 좌표, 대략).
static func _label_rect(l: Label, full := false) -> Rect2:
	if l.text.strip_edges() == "" or l.visible_ratio <= 0.0:
		return Rect2()
	var f := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lines := maxi(1, l.get_line_count())
	var vis_lines := lines if l.max_lines_visible < 0 else mini(lines, l.max_lines_visible)
	var lh := f.get_height(fs) + l.get_theme_constant("line_spacing")
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if lines > 1 or w > l.size.x:
		w = minf(w, l.size.x)
	var h := lh * vis_lines
	var x := 0.0
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = (l.size.x - w) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = l.size.x - w
	var y := 0.0
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = (l.size.y - h) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			y = l.size.y - h
	# 글자 윗선·아랫선만 (줄 높이의 위아래 여백은 뺀다)
	var asc := f.get_ascent(fs)
	var top := y + (lh - f.get_height(fs)) * 0.5 + asc * 0.22
	var bottom := y + h - f.get_descent(fs) * (0.15 if full else 0.6)
	var local := Rect2(x, top, w, maxf(bottom - top, 1.0))
	return l.get_global_transform_with_canvas() * local


## 찾은 곳을 빨간 테로 표시한 그림.
static func mark(img: Image, found: Array, vp: Vector2) -> Image:
	var out := img.duplicate() as Image
	var k := out.get_width() / vp.x
	var cols := {"판↔판": Color(1, 0, 0), "판↔테": Color(1, 0.4, 0), "글자↔테": Color(0.9, 0, 0.9), "간격": Color(0, 0.75, 0.2),
			"화면 밖": Color(0, 0.4, 1), "글자 넘침": Color(1, 0.8, 0)}
	for f: Dictionary in found:
		for r: Rect2 in f.rects:
			var rr := Rect2(r.position * k, r.size * k)
			_box(out, rr, cols.get(f.kind, Color.RED))
	return out


static func _box(img: Image, r: Rect2, c: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for t in 3:
		var x0 := clampi(int(r.position.x) + t, 0, w - 1)
		var x1 := clampi(int(r.end.x) - t, 0, w - 1)
		var y0 := clampi(int(r.position.y) + t, 0, h - 1)
		var y1 := clampi(int(r.end.y) - t, 0, h - 1)
		for x in range(x0, x1 + 1):
			img.set_pixel(x, y0, c)
			img.set_pixel(x, y1, c)
		for y in range(y0, y1 + 1):
			img.set_pixel(x0, y, c)
			img.set_pixel(x1, y, c)
