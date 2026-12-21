extends "res://core/scripts/bm_popup.gd"
## 쿠폰 입력 팝업 (2026-12-14, docs/systems/coupon.md) — 설정 > 계정 묶음의 [쿠폰 입력]이 연다(모바일 세로).
## 선물 그림 · 안내 · 코드 칸 · 결과 안내 · [확인]. 서버 redeem_coupon() 이 확인하고 보상은 우편함으로 보낸다.
## 화면 값(PC 기준 px, 세로에서는 bm_popup 이 통째로 키운다)은 아래 상수 — docs/art/ui_spacing.md 2절.
## class_name 없음 — preload.

## 쿠폰 입력을 보이는 곳 — 한 곳에서 켜고 끈다.
## iOS: 애플 심사지침 3.1.1(앱 안 수단으로 콘텐츠 잠금 해제)로 거절될 수 있다. 2026-12-14 원더가 "iOS도 앱 안에 표시"를 골랐다.
## 심사에서 거절되면 ENABLED_IOS 를 false 로 바꿔 다시 올리면 된다(서버는 계정 기준이라 그대로).
const ENABLED_ANDROID := true
const ENABLED_IOS := true
const ENABLED_WEB := true

const CODE_MAX := 20  # 입력 칸 글자 수 (하이픈·공백 포함, 서버가 빼고 4~16자로 본다)
const ICON_D := 132.0
const DESC_Y := 150.0
const DESC_H := 84.0
const EDIT_Y := 254.0
const EDIT_H := 104.0
const MSG_Y := 378.0
const MSG_H := 92.0
const BTN_Y := 494.0
const BTN_H := 104.0

## 결과 코드 → 안내 문구 키.
const MSG := {
	"ok": "COUPON_OK", "not_found": "COUPON_NOT_FOUND", "expired": "COUPON_EXPIRED",
	"not_started": "COUPON_NOT_STARTED", "used_up": "COUPON_USED_UP", "already_used": "COUPON_ALREADY_USED",
	"need_login": "COUPON_NEED_LOGIN", "too_many": "COUPON_TOO_MANY", "net": "COUPON_NET", "off": "COUPON_OFF",
	"bad_format": "COUPON_BAD_FORMAT",
}

var _edit: LineEdit
var _msg: Label
var _ok: Button
var _busy := false
var last_result := ""  # 시험·캡처가 본다


## 이 빌드·기기에서 쿠폰 입력을 보이나 (서버가 있어야 한다).
static func shown() -> bool:
	if not Cloud.configured() or preload("res://platform/crazy_games.gd").on():  # CrazyGames: 쿠폰 입력 숨김
		return false
	if OS.has_feature("ios"):
		return ENABLED_IOS
	if OS.has_feature("android"):
		return ENABLED_ANDROID
	if OS.has_feature("web"):
		return ENABLED_WEB
	return true  # 데스크톱 시험 실행(-- --mobile)


## 공백·하이픈을 빼고 대문자로 — 서버 coupon_norm() 과 같다.
static func norm(s: String) -> String:
	return s.to_upper().replace(" ", "").replace("-", "").replace("\t", "")


## 서버에 보낼 만한 꼴인가 (영문 대문자·숫자 4~16자).
static func well_formed(c: String) -> bool:
	if c.length() < 4 or c.length() > 16:
		return false
	for ch in c:
		if not ((ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")):
			return false
	return true


func _card_size() -> Vector2:
	return Vector2(900.0, 780.0)


func _ready() -> void:
	super()
	_set_title(tr("COUPON_TITLE"))
	var w := _body.size.x
	_plate(Rect2((w - ICON_D) / 2.0, 0.0, ICON_D, ICON_D), func(c: Control) -> void:
		UiKit.draw_tex(c, "gift.png", Rect2(Vector2.ZERO, c.size)))
	var desc := _text_label(Rect2(0.0, DESC_Y, w, DESC_H), tr("COUPON_DESC"), 26, UiKit.TEXT, false, true)
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_edit = LineEdit.new()
	_edit.position = Vector2(0.0, EDIT_Y)
	_edit.size = Vector2(w, EDIT_H)
	for st: String in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UiKit.WHITE
		sb.set_border_width_all(4)
		sb.border_color = Color("d6d6d6") if st != "focus" else UiKit.GREEN_DEEP
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 24.0
		sb.content_margin_right = 24.0
		_edit.add_theme_stylebox_override(st, sb)
	_edit.add_theme_color_override("font_color", UiKit.BTN_TEXT)
	_edit.add_theme_color_override("font_placeholder_color", Color("b5b5b5"))
	_edit.add_theme_color_override("caret_color", UiKit.BTN_TEXT)
	_edit.add_theme_font_override("font", UiKit.font_heavy())
	_edit.add_theme_font_size_override("font_size", UiKit.fs(40))
	_edit.max_length = CODE_MAX
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.placeholder_text = tr("COUPON_PLACEHOLDER")
	_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_edit.text_changed.connect(_on_text)
	_edit.text_submitted.connect(func(_t: String) -> void: _submit())
	_body.add_child(_edit)
	_msg = _text_label(Rect2(0.0, MSG_Y, w, MSG_H), "", 26, UiKit.TEXT, true, true)
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ok = Button.new()
	_ok.text = tr("COUPON_SUBMIT")
	_ok.position = Vector2(0.0, BTN_Y)
	_ok.size = Vector2(w, BTN_H)
	_ok.focus_mode = Control.FOCUS_NONE
	UiKit.btn_primary(_ok, 36)
	_ok.pressed.connect(_submit)
	_body.add_child(_ok)


## 연다 — 칸을 비우고 코드를 받는다.
func open() -> void:
	_edit.text = ""
	_set_msg("", true)
	_set_busy(false)
	last_result = ""
	_show()
	_edit.grab_focus()


## 소문자로 쳐도 대문자로 바로 보인다 (글자 칸 자리는 그대로).
func _on_text(t: String) -> void:
	var up := t.to_upper()
	if up != t:
		var at := _edit.caret_column
		_edit.text = up
		_edit.caret_column = at
	if not _busy:
		_set_msg("", true)


func _submit() -> void:
	if _busy:
		return
	Sfx.play("click")
	var c := norm(_edit.text)
	if not well_formed(c):
		_show_result("bad_format")
		return
	_set_busy(true)
	_set_msg(tr("COUPON_WORKING"), true)
	var r: String = await Cloud.redeem_coupon(c)
	if not is_inside_tree():
		return
	_set_busy(false)
	_show_result(r)


## 결과 안내 (시험·캡처도 부른다).
func _show_result(r: String) -> void:
	last_result = r
	_set_msg(tr(str(MSG.get(r, "COUPON_NET"))), r == "ok")
	if r == "ok":
		Sfx.play("record")
		_edit.text = ""
	else:
		Sfx.play("error")


func _set_msg(s: String, good: bool) -> void:
	_msg.text = s
	_msg.add_theme_color_override("font_color", UiKit.GREEN_DEEP if good else UiKit.RED_DEEP)


func _set_busy(on: bool) -> void:
	_busy = on
	_ok.disabled = on
	_edit.editable = not on
	_ok.modulate = Color(1, 1, 1, 0.55) if on else Color.WHITE
