extends RefCounted
## 모바일 BM 화면의 공용 조각 (class_name 없이 preload로 참조) —
## 광고 보상 버튼: [광고 아이콘] 문구 (보상 아이콘) 보상 숫자.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const READY := 0  # 누를 수 있다
const WAIT := 1  # 광고 준비 중 · 처리 중 (회색)
const DONE := 2  # 이미 받았다 · 자동 적용됐다 (회색, 문구 그대로)


## 광고 아이콘 — 어두운 둥근 화면 + 흰 재생 삼각형. h = 높이.
static func ad_icon(ci: CanvasItem, c: Vector2, h: float) -> void:
	var sz := Vector2(h * 1.3, h)
	UiKit.round_rect(ci, Rect2(c - sz / 2.0, sz), UiKit.INK, int(h * 0.25))
	var t := h * 0.26
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-t * 0.75, -t),
			c + Vector2(t * 1.05, 0.0), c + Vector2(-t * 0.75, t)]), UiKit.WHITE)


## 광고 보상 버튼. 내용은 set_ad_button()이 채운다.
static func ad_button(font_size := 26) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("fs", font_size)
	var face := Control.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(func() -> void:
		# 인게임 위 팝업(레벨업 창 `보상 2배`)에서도 글자 5단계 — 판 위에서는 단계가 꺼져 화면 34 px 였다 (12-25 UI/UX 4차 59)
		UiKit.tier_scope(true)
		_draw_ad_button(face, b)
		UiKit.tier_scope(false))
	b.add_child(face)
	b.set_meta("face", face)
	set_ad_button(b, "", "", "", WAIT)
	UiKit.grow_hit(b, 120.0, 40.0)  # 누르는 칸 화면 120 px (2026-12-25 UI/UX) — 보이는 크기는 그대로
	return b


## label = 문구, reward = "gold" | "can" | "", amount = 보상 문구("+87").
## with_ad = 광고 아이콘을 붙일 것인가 (VIP는 없다).
static func set_ad_button(b: Button, label: String, reward: String, amount: String,
		state: int, with_ad := true) -> void:
	b.set_meta("label", label)
	b.set_meta("reward", reward)
	b.set_meta("amount", amount)
	b.set_meta("state", state)
	b.set_meta("ad", with_ad)
	b.disabled = state != READY
	if state == READY:
		UiKit.style_button(b, UiKit.YELLOW, UiKit.YELLOW_DEEP, UiKit.TEXT, 26, 16, true, 3, 7)
	else:
		UiKit.style_button(b, Color("e2e2e2"), Color("b4b4b4"), UiKit.TEXT, 26, 16, true, 3, 7)
	(b.get_meta("face") as Control).queue_redraw()


static func _draw_ad_button(ci: Control, b: Button) -> void:
	var state: int = b.get_meta("state")
	var size: int = b.get_meta("fs")
	var label := str(b.get_meta("label"))
	var amount := str(b.get_meta("amount"))
	var reward := str(b.get_meta("reward"))
	var col := UiKit.TEXT if state == READY else Color(UiKit.TEXT, 0.55)
	if state == WAIT:
		label = ci.tr("BM_AD_WAIT")
		amount = ""
		reward = ""
	var h := ci.size.y
	var show_ad: bool = bool(b.get_meta("ad")) and state == READY
	var ad_w := size * 1.3 + 10.0 if show_ad else 0.0
	var ic_w := size * 1.25 + 4.0 if reward != "" else 0.0
	var room := ci.size.x - 28.0 - ad_w - ic_w - (0.0 if UiKit.text_k == 1.0 else 6.0)
	var gap := (12.0 if UiKit.text_k == 1.0 else 20.0) if amount != "" or reward != "" else 0.0  # 세로: 글자 · 그림 · 값이 붙어 보였다 (3차 42번)
	var ic_air := 0.0 if UiKit.text_k == 1.0 else 6.0  # 그림과 값 사이
	# 잴 때도 그릴 때(UiKit.text → fs_at)와 같은 크기로 — 인게임 레벨업 창은 부모 배율로 글자 단계가 달라
	# 잰 폭보다 크게 그려져 독일어 'Belohnung x2' 가 테를 밟았다 (4차 67 언어 점검)
	var tw := func(s: String, sz: int) -> float:
		return UiKit.font_bold().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.fs_at(ci, sz)).x
	room -= ic_air
	while size > 11 and float(tw.call(label, size)) + gap + float(tw.call(amount, size)) > room:
		size -= 1
	var lw: float = tw.call(label, size)
	var aw: float = tw.call(amount, size)
	var x := (ci.size.x - (ad_w + lw + gap + ic_w + ic_air + aw)) / 2.0
	var base := h / 2.0 + size * 0.36
	if show_ad:
		ad_icon(ci, Vector2(x + (ad_w - 10.0) / 2.0, h / 2.0), (ad_w - 10.0) / 1.3)
	UiKit.text(ci, label, Vector2(x + ad_w, base), size, col, true)
	x += ad_w + lw + gap
	if reward != "":
		var c := Vector2(x + (ic_w - 4.0) / 2.0, h / 2.0)
		if reward == "can":
			UiKit.can_icon(ci, c, ic_w - 6.0)
		elif reward == "energy":  # 행동력 (2026-12-14)
			var d := ic_w + 4.0
			UiKit.draw_tex(ci, "art_energy.png", Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d)))
		else:
			UiKit.coin_icon(ci, c, ic_w - 6.0)
	UiKit.text(ci, amount, Vector2(x + ic_w + ic_air, base), size, col, true)
