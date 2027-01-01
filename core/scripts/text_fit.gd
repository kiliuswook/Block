extends RefCounted
## 글자 자동 맞춤 (2026-12-17 원더 "언어 변경시 텍스트가 UI영역을 넘기는 경우가 있어 전체 검수해서 개선해줘").
## 모바일 세로 화면에서 Button·잘라 그리는 Label 의 글자가 칸 폭보다 길면 그 노드만 글자를 줄인다
## (최소 MIN_K 배까지 — 그래도 넘치면 Label 은 말줄임·잘림이 받는다).
## - 대상: 줄바꿈 없는 Button 전부, clip_text 또는 말줄임(text_overrun_behavior)을 켠 줄바꿈 없는 Label.
##   글자 폭만큼 커지는 보통 Label 은 칸을 넘기지 않으므로 대상이 아니다(담긴 판을 넘는 것은 화면마다 고친다).
## - 노드가 다시 그려질 때(draw)·크기가 바뀔 때(resized) 잰다 — 글자를 바꾸면 저절로 다시 맞춘다.
##   게임 코드가 글자 크기를 새로 정하면 그 값을 새 기준으로 삼는다(meta `tf_base`·`tf_set`).
## - 설치: 모바일 세로에서만 `TextFit.install(get_tree())` (title_mobile.gd · main.gd 세로 갈래). PC 가로는 그대로.
## 점검: tests/ui_audit.gd 의 "글자 넘침" (mobile_shots --audit --loc=<언어>), docs/art/ui_spacing.md 6절.
## class_name 없음 — preload.

const MIN_K := 0.85  # 원래 글자 크기의 85% 아래로는 줄이지 않는다 (2026-12-19 원더 UI/UX 검토 2차 — 그래도 넘치면 칸을 넓히거나 문구를 줄인다. 예전 0.6)
const MIN_K_LONG := 0.6  # 글이 긴 말(영어·유럽어·러시아어·터키어 …)은 예전 하한 — 단계 글자가 커져 번역이 칸을 넘었다 (2026-12-19 13개 언어 점검)


## 줄이기 하한: 한국어·일본어·중국어는 0.85, 나머지 언어는 0.6.
static func min_k() -> float:
	var loc := TranslationServer.get_locale()
	if loc.begins_with("ko") or loc.begins_with("ja") or loc.begins_with("zh"):
		return MIN_K
	return MIN_K_LONG


## 노드별 하한: meta `tf_min` 이 있으면 그 값(칸을 키울 수 없는 작은 안내 글), 없으면 min_k().
static func _min_of(c: Control) -> float:
	return float(c.get_meta("tf_min")) if c.has_meta("tf_min") else min_k()
const PAD := 4.0  # 칸 안쪽에 남길 여유 (px)
const BTN_SIDE := 12.0  # 버튼 글자 양옆 최소 여백 (px)

static var _installed := false


static func install(tree: SceneTree) -> void:
	if _installed:
		return
	_installed = true
	tree.node_added.connect(_on_added)
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		_on_added(n)
		stack.append_array(n.get_children())


static func _on_added(n: Node) -> void:
	if not (n is Button or n is Label) or n.has_meta("tf_on") or n.has_meta("no_text_fit"):
		return
	n.set_meta("tf_on", true)
	var c := n as Control
	c.draw.connect(_queue.bind(c))
	c.resized.connect(_queue.bind(c))


static func _queue(c: Control) -> void:
	if c.has_meta("tf_wait"):
		return
	c.set_meta("tf_wait", true)
	# 레이아웃 재생성 중 먼저 해제된 컨트롤을 형식 지정 인자로 넘기지 않는다.
	_fit.call_deferred(c.get_instance_id())


static func _fit(id: int) -> void:
	var c := instance_from_id(id) as Control
	if c == null or c.is_queued_for_deletion():
		return
	c.remove_meta("tf_wait")
	var s := ""
	var avail := c.size.x - PAD
	if c is Button:
		var b := c as Button
		if b.autowrap_mode != TextServer.AUTOWRAP_OFF:
			return
		s = b.text
		var sb := b.get_theme_stylebox("normal")
		var ml := sb.get_margin(SIDE_LEFT) if sb != null else 0.0
		var mr := sb.get_margin(SIDE_RIGHT) if sb != null else 0.0
		avail -= maxf(ml, BTN_SIDE) + maxf(mr, BTN_SIDE)  # 둥근 버튼은 글자가 테에 붙어 보이지 않게
		if b.icon != null and not b.expand_icon:
			avail -= b.icon.get_width() + b.get_theme_constant("h_separation")
	else:
		var l := c as Label
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			_fit_wrapped(l)  # 여러 줄 Label 은 높이로 맞춘다 (2026-12-19)
			return
		if not l.clip_text and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			return
		s = l.text
	if s.strip_edges() == "" or avail <= 8.0:
		return
	s = c.tr(s) if c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else s
	var f := c.get_theme_font("font")
	if f == null:
		return
	var cur := c.get_theme_font_size("font_size")
	var base := cur
	if c.has_meta("tf_set") and int(c.get_meta("tf_set")) == cur:
		base = int(c.get_meta("tf_base"))  # 지금 크기는 우리가 줄인 값
	var want := base
	var lo := maxi(8, int(round(base * _min_of(c))))
	while want > lo and _width(f, s, want) > avail:
		want -= 1
	if want == cur:
		return
	c.set_meta("tf_base", base)
	c.set_meta("tf_set", want)
	c.add_theme_font_size_override("font_size", want)


static func _width(f: Font, s: String, size: int) -> float:
	var w := 0.0
	for line in s.split("\n"):
		w = maxf(w, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return w


## 줄바꿈 Label 중 칸 높이가 정해진 것(잘라 그리거나 말줄임을 켠 것)은 줄 수 × 줄 높이가 칸 높이에 들어올 때까지 줄인다
## (2026-12-19 — 글자 단계로 커진 유럽어 번역이 두세 줄짜리 안내 칸 아래로 잘렸다. 하한은 min_k()).
static func _fit_wrapped(l: Label) -> void:
	if not l.clip_text and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		return
	var s := l.tr(l.text) if l.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else l.text
	if s.strip_edges() == "" or l.size.x <= 8.0 or l.size.y <= 8.0:
		return
	var f := l.get_theme_font("font")
	if f == null:
		return
	var cur := l.get_theme_font_size("font_size")
	var base := cur
	if l.has_meta("tf_set") and int(l.get_meta("tf_set")) == cur:
		base = int(l.get_meta("tf_base"))
	var want := base
	var lo := maxi(8, int(round(base * _min_of(l))))
	var w := l.size.x - PAD
	var ls := l.get_theme_constant("line_spacing")
	while want > lo and _wrapped_h(f, s, w, want, ls) > l.size.y + 1.0:
		want -= 1
	if want == cur:
		return
	l.set_meta("tf_base", base)
	l.set_meta("tf_set", want)
	l.add_theme_font_size_override("font_size", want)


## Label 이 실제로 쓰는 높이 — 줄 수 × 폰트 높이(폴백 글꼴 포함) + 줄 사이 (bm_popup._label_h 와 같은 셈).
static func _wrapped_h(f: Font, s: String, w: float, size: int, ls: int) -> float:
	var one := f.get_multiline_string_size("가", HORIZONTAL_ALIGNMENT_LEFT, -1, size).y
	var lines := 0
	for para in s.split("\n"):
		lines += maxi(1, roundi(f.get_multiline_string_size(para, HORIZONTAL_ALIGNMENT_LEFT, w, size).y / maxf(1.0, one)))
	return lines * f.get_height(size) + (lines - 1) * ls
