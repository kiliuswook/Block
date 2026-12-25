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
## 켜면 연출 없이 바로 끝 상태. tests/ 씬 실행(DevRun)은 늘 켜진 셈이다 — 캡처 프레임이 연출 중간이 되지 않게.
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


## 닫기 — 짧게 줄어들며 사라진 뒤 done 을 부른다(보통 visible = false).
static func pop_out(root: CanvasItem, card: Control, done: Callable) -> void:
	if root == null or card == null or not root.is_inside_tree() or not root.visible or _skip():
		done.call()
		return
	if not _busy(root):
		card.set_meta("ui_motion_base", card.scale)
	_kill(root)
	card.set_meta("ui_motion_k", 1.0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void: _apply(card, k), 1.0, POP_TO_OUT, POP_OUT) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "modulate:a", 0.0, POP_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		_apply(card, 1.0)
		card.modulate.a = 1.0
		root.modulate.a = 1.0
		done.call())
	root.set_meta("ui_motion_tw", tw)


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
	if root.has_meta("ui_motion_tw"):
		var old: Tween = root.get_meta("ui_motion_tw")
		if old != null and old.is_valid():
			old.kill()
		root.remove_meta("ui_motion_tw")
