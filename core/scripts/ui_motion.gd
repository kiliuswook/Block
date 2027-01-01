extends RefCounted
## UI 연출 공용 (2026-12-25 UI/UX 점검 1차, docs/art/ui_motion.md) — 길이·이징 표는 문서와 이 머리가 같다.
## (class_name 없음 — preload)
##
## | 이름        | 길이   | 이징                     | 무엇                               |
## |-------------|--------|--------------------------|------------------------------------|
## | POP_IN      | 0.20 s | TRANS_BACK · EASE_OUT    | 팝업 카드 0.90 → 1 배, 투명 → 불투명 |
## | DIM_IN      | 0.14 s | TRANS_SINE · EASE_OUT    | 팝업 딤 투명 → 불투명               |
## | POP_OUT     | 0.12 s | TRANS_SINE · EASE_IN     | 닫기: 카드 1 → 0.94 배 + 딤과 함께 사라짐 |
## 건너뛰기: 연출 중 입력은 그대로 받는다(카드 버튼은 첫 프레임부터 눌린다). 닫기 연출은 판정 없이 끝까지 간다.

const POP_IN := 0.20
const DIM_IN := 0.14
const POP_OUT := 0.12
const POP_FROM := 0.90
const POP_TO_OUT := 0.94
const LIST_STEP := 0.05  # 목록 줄이 차례로 들어오는 간격 (2026-12-25 UI/UX 2차, 3차에 0.04 → 0.05, ui_motion.md LIST_IN)
const LIST_IN := 0.20
const LIST_DELAY := 0.14  # 첫 줄은 팝업 카드가 다 떠오른 뒤(0.20 의 2/3) — 카드와 함께 떠서 차례가 안 보였다 (3차, r2 문제 37)
const LIST_FROM := 0.90
const LIST_MAX := 8  # 처음 8줄만 차례로 — 그 아래는 화면 밖이라 바로 보인다
## 켜면 연출 없이 바로 끝 상태. tests/ 씬 실행(DevRun)은 늘 켜진 셈이다 — 캡처 프레임이 연출 중간이 되지 않게.
## | PRESS       | 0.055 s 눌림 · 0.16 s 돌아옴 | CUBIC · QUAD · SINE | 버튼 면만 눌리고 반동 후 복원 |
## 연출 띠를 찍을 때만 `-- --motion` 을 붙인다.
static var instant := false
const DevRun := preload("res://platform/dev_run.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")


static func _skip() -> bool:
	return instant or (DevRun.offline() and not ("--motion" in OS.get_cmdline_user_args()))


## 팝업이 보이게 되는 순간 부른다. card 의 지금 scale 을 '제 크기'로 기억해 두고 거기까지 키운다.
static func pop_in(root: CanvasItem, card: Control, dim: CanvasItem = null) -> void:
	if root == null or card == null or not root.is_inside_tree() or _skip():
		return
	# 연출이 돌고 있지 않으면 지금 scale 이 제 크기다(배치 코드가 그사이 바꿨을 수 있다)
	var base: Vector2 = card.get_meta("ui_motion_base", card.scale) if _busy(root) else card.scale
	card.set_meta("ui_motion_base", base)
	_kill(root)
	if card.pivot_offset == Vector2.ZERO and base == Vector2.ONE:  # 배율이 1 일 때만 — 아니면 축을 옮기는 순간 자리가 뛴다
		card.pivot_offset = card.size / 2.0
	# 버튼 없이 저절로 뜬 팝업(출석 · 업데이트 · 레벨업 등)만 열림 소리 — 누른 버튼이 있으면 그 click 이 대신한다
	# (같은 순간 두 번 울리지 않게, 12-25 UI/UX 4차 53 · ui_motion.md 2-1)
	var sfx: Node = root.get_tree().root.get_node_or_null("Sfx")
	if sfx != null and not sfx.played_within("click", 250):
		sfx.play("puff", 1.15, -6.0)
	card.set_meta("ui_motion_k", POP_FROM)
	card.scale = base * POP_FROM
	card.modulate.a = 0.0
	root.modulate.a = 1.0
	if dim != null:
		dim.modulate.a = 0.0
	var tw := root.create_tween().set_parallel(true)
	# 배율은 '제 크기 × k' 로 민다 — 배치 코드(로비 위 바 아래 맞춤 등)가 연출 중에 제 크기를 바꿔도(set_base) 따라간다
	tw.tween_method(func(k: float) -> void: _apply(card, k), POP_FROM, 1.0, POP_IN) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, POP_IN * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if dim != null:
		tw.tween_property(dim, "modulate:a", 1.0, DIM_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	root.set_meta("ui_motion_tw", tw)


## 목록 등장 — 줄(rows)이 위에서부터 0.04 초 간격으로 옅게 → 진하게, 0.97 → 1 배로 들어온다.
## 컨테이너가 자리를 정하므로 자리는 건드리지 않고 투명도·배율만 민다.
static func list_in(rows: Array, delay := LIST_DELAY) -> void:
	if _skip():
		return
	var i := 0
	for r: Variant in rows:
		var c := r as Control
		if c == null or not c.is_inside_tree():
			continue
		if i >= LIST_MAX:
			break
		c.modulate.a = 0.0
		c.pivot_offset = c.custom_minimum_size / 2.0
		c.scale = Vector2.ONE * LIST_FROM
		var tw := c.create_tween().set_parallel(true)
		var t := delay + LIST_STEP * i
		tw.tween_property(c, "modulate:a", 1.0, LIST_IN).set_delay(t) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, LIST_IN).set_delay(t) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


## 닫기 — 짧게 줄어들며 사라진 뒤 done 을 부른다(보통 visible = false).
static func pop_out(root: CanvasItem, card: Control, done: Callable) -> void:
	if root == null or card == null or not root.is_inside_tree() or not root.visible or _skip():
		done.call()
		return
	if not _busy(root):
		card.set_meta("ui_motion_base", card.scale)
	_kill(root)
	card.set_meta("ui_motion_k", 1.0)
	root.set_meta("ui_closing", true)  # 닫히는 중 — 위 바 프로필 딤도 이때 같이 걷힌다 (2026-12-25 UI/UX 3차, r2 문제 35)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void: _apply(card, k), 1.0, POP_TO_OUT, POP_OUT) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "modulate:a", 0.0, POP_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		_apply(card, 1.0)
		card.modulate.a = 1.0
		root.modulate.a = 1.0
		root.remove_meta("ui_closing")
		done.call())
	root.set_meta("ui_motion_tw", tw)


## 닫힘 연출 중인가 — 화면에는 남아 있지만 이미 닫힌 팝업으로 친다.
static func closing(root: CanvasItem) -> bool:
	return root != null and root.has_meta("ui_closing")


## visible 이 켜질 때마다 저절로 pop_in — 팝업을 여는 곳이 여럿이어도 한 줄로 붙인다.
static func auto_pop(root: CanvasItem, card: Control, dim: CanvasItem = null) -> void:
	root.visibility_changed.connect(func() -> void:
		if root.visible:
			UiKit.lift_small(card)  # 카드 배율로 깎인 작은 글자를 36 px 로 (팝업 내용은 열기 직전에 채워진다)
			pop_in(root, card, dim)
		else:
			if _busy(root):
				_apply(card, 1.0)
			_kill(root)
			card.modulate.a = 1.0
			root.modulate.a = 1.0
			if dim != null:
				dim.modulate.a = 1.0)


## 배치 코드가 카드의 제 크기(배율)를 정할 때 쓴다 — 연출 중이면 연출 배율 k 를 곱해 둔다.
static func set_base(card: Control, base: Vector2) -> void:
	card.set_meta("ui_motion_base", base)
	card.scale = base * float(card.get_meta("ui_motion_k", 1.0))


## 연출이 돌지 않을 때의 제 크기 (연출 중이면 기억해 둔 값).
static func base_of(card: Control) -> Vector2:
	if float(card.get_meta("ui_motion_k", 1.0)) != 1.0:
		return card.get_meta("ui_motion_base", card.scale)
	return card.scale


static func _apply(card: Control, k: float) -> void:
	if not is_instance_valid(card):
		return
	card.set_meta("ui_motion_k", k)
	card.scale = card.get_meta("ui_motion_base", card.scale) * k


static func _busy(root: CanvasItem) -> bool:
	if not root.has_meta("ui_motion_tw"):
		return false
	var tw: Tween = root.get_meta("ui_motion_tw")
	return tw != null and tw.is_valid() and tw.is_running()


static func _kill(root: CanvasItem) -> void:
	if root.has_meta("ui_closing"):
		root.remove_meta("ui_closing")
	if root.has_meta("ui_motion_tw"):
		var old: Tween = root.get_meta("ui_motion_tw")
		if old != null and old.is_valid():
			old.kill()
		root.remove_meta("ui_motion_tw")


# Button B: custom painters use press_depth. Native buttons use the same
# curve on the rendered canvas item, leaving Control input geometry intact.
static func paint_button(b: Control,zoom: Vector2,offset: Vector2) -> void:
	var origin := b.size*(Vector2.ONE-zoom)*0.5+offset
	var visual := Transform2D(0,zoom,0,origin)
	RenderingServer.canvas_item_set_transform(b.get_canvas_item(),b.get_transform()*visual)

static func _bind_default(b: Button) -> void:
	if b.has_meta("no_squish"): return
	b.set_meta("standard_face",true)
	bind_press(b,b)
	b.draw.connect(_draw_default.bind(b))

static func _draw_default(b: Button) -> void:
	# Control updates its transform before drawing. Apply the visual offset last.
	var value := press_depth(b)
	if value==0.0: return
	var travel := minf(5.0,b.size.y*0.074)*value
	paint_button(b,Vector2(1.0,1.0-travel/maxf(1.0,b.size.y)),Vector2(0,travel*0.5))

static func bind_press(b: Button, painter: Control) -> void:
	if b.has_meta("no_squish"): return
	b.set_meta("no_squish",true)
	b.button_down.connect(_press.bind(b,painter,true))
	b.button_up.connect(_press.bind(b,painter,false))
	b.mouse_exited.connect(_cancel_press.bind(b,painter))
	b.visibility_changed.connect(_clear_hidden.bind(b,painter))

static func _clear_hidden(b: Button, painter: Control) -> void:
	if not b.is_visible_in_tree() and (b.has_meta("face_tween") or b.has_meta("face_down")):
		_stop_press(b)
		_set_depth(0.0,b,painter)

static func _cancel_press(b: Button, painter: Control) -> void:
	if b.has_meta("face_down"):
		_press(b,painter,false,true)

static func _stop_press(b: Button) -> void:
	if b.has_meta("face_tween"):
		var old: Tween = b.get_meta("face_tween")
		old.kill()
		b.remove_meta("face_tween")
	b.remove_meta("face_down")

static func _set_depth(value: float,b: Button,painter: Control) -> void:
	b.set_meta("face_depth",value)
	if b.has_meta("standard_face") and value==0.0:
		paint_button(b,Vector2.ONE,Vector2.ZERO)
	b.queue_redraw()
	if painter!=b and is_instance_valid(painter):
		painter.queue_redraw()

static func press_depth(b: Button) -> float:
	return 0.0 if b.disabled else float(b.get_meta("face_depth",0.0))

static func _press(b: Button,painter: Control,down: bool,cancel := false) -> void:
	if not down and not b.has_meta("face_down"):
		return
	_stop_press(b)
	if down:
		if b.has_meta("standard_face") and (b.size.x*b.size.y>300000 or b.scale!=Vector2.ONE):
			_set_depth(0.0,b,painter)
			return
		b.set_meta("face_down",true)
	if _skip() or not b.is_visible_in_tree() or b.disabled:
		_set_depth(1.0 if down and not b.disabled and b.is_visible_in_tree() else 0.0,b,painter)
		return
	var tw := b.create_tween()
	b.set_meta("face_tween",tw)
	var paint := _set_depth.bind(b,painter)
	var depth := press_depth(b)
	if down:
		tw.tween_method(paint,depth,1.0,0.055).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif cancel:
		tw.tween_method(paint,depth,0.0,0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		# A very short tap can release before the first draw.
		depth = maxf(depth,0.55)
		paint.call(depth)
		tw.tween_method(paint,depth,-0.25,0.093).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(paint,-0.25,0.0,0.067).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(b.remove_meta.bind("face_tween"))

## root 아래에 생기는 버튼마다 누름 몸짓을 붙인다 (로비·인게임 팝업 공용, root 가 나가면 저절로 끊는다).
static func watch_presses(root: Node) -> void:
	var tree := root.get_tree()
	if tree == null or root.has_meta("press_watch"):
		return
	var cb := func(n: Node) -> void:
		if n is Button and is_instance_valid(root) and root.is_ancestor_of(n):
			_bind_default(n as Button)
	root.set_meta("press_watch", true)
	tree.node_added.connect(cb)
	root.tree_exiting.connect(func() -> void:
		if tree.node_added.is_connected(cb):
			tree.node_added.disconnect(cb)
		root.remove_meta("press_watch"), CONNECT_ONE_SHOT)
	var st: Array[Node] = [root]  # 이미 있는 버튼
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is Button:
			_bind_default(n as Button)
