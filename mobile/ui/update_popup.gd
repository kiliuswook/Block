extends "res://core/scripts/bm_popup.gd"
## 스토어 새 버전 업데이트 창 (2026-12-18 원더, docs/systems/app_update.md). class_name 없음 — preload.
## 로비가 `check()` 를 부르면 서버 `app_version`(+ iOS 는 App Store 조회)과 지금 버전을 견주어
##   지금 < 최소 버전 → 강제 창: ✕·딤·뒤로로 닫히지 않고 [업데이트]만 (스토어를 다녀와도 그대로 남는다)
##   지금 < 최신 버전 → 알림 창: [나중에]·[업데이트], 앱을 켤 때 한 번만
## [업데이트]는 스토어 앱의 캣트리스 페이지를 연다. 시험은 `-- --update-ask=soft|force`(서버 없이 창만).

signal finished  ## 알림 창을 닫았다 — 로비가 다음 창(닉네임·출석)을 띄운다

const BUNDLE_ID := "com.wonderwheel.cattris"
const PLAY_URL := "https://play.google.com/store/apps/details?id=com.wonderwheel.cattris"
const IOS_URL := "itms-apps://apps.apple.com/app/id6843327708"
const BTN_H := 92.0

static var _soft_shown := false  # 알림 창은 앱 한 번 켤 때 한 번 (로비를 다시 열어도 또 안 뜬다)

var forced := false
var _url := ""
var _msg: Label
var _later: Button
var _go: Button


func _card_size() -> Vector2:
	return Vector2(860.0, 560.0)


func _ready() -> void:
	super()
	_set_title(tr("UPDATE_TITLE"))
	var w := _body.size.x
	_msg = _text_label(Rect2(0.0, 10.0, w, 250.0), "", 30, UiKit.TEXT, false, true)
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_later = Button.new()
	_later.text = tr("UPDATE_LATER")
	_later.size = Vector2(320.0, BTN_H)
	UiKit.btn_normal(_later, 32)
	_later.pressed.connect(close)
	_body.add_child(_later)
	_go = Button.new()
	_go.name = "UpdateGo"
	_go.text = tr("UPDATE_NOW")
	_go.size = Vector2(320.0, BTN_H)
	UiKit.btn_primary(_go, 34)
	_go.pressed.connect(_open_store)
	_body.add_child(_go)


## 지금 앱 버전 (project.godot `application/config/version` — 안드로이드 version/name·iOS short_version 과 같아야 한다).
static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## "1.0.2" < "1.0.10" 처럼 마디 숫자로 견준다. 어느 쪽이든 비어 있으면 거짓(정하지 않음).
static func ver_lt(a: String, b: String) -> bool:
	if a.strip_edges() == "" or b.strip_edges() == "":
		return false
	var pa := a.strip_edges().split(".")
	var pb := b.strip_edges().split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x < y
	return false


## 서버·스토어를 보고 필요하면 연다. 연 창 종류: "force" · "soft" · "" (안 띄움).
func check() -> String:
	var ask := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--update-ask="):
			ask = a.get_slice("=", 1)
	if ask != "":
		_open(ask == "force", PLAY_URL)
		return "force" if forced else "soft"
	var ios := OS.get_name() == "iOS"
	if not ios and OS.get_name() != "Android":
		return ""  # 웹·PC 는 스토어 업데이트가 없다
	var info := await Cloud.app_version("ios" if ios else "android")
	var latest := str(info.get("latest", ""))
	var min_v := str(info.get("min", ""))
	var url := str(info.get("url", ""))
	if ios:
		# App Store 에 실제로 나와 있는 버전이 최신이다(심사 중인 버전으로 보내지 않게). 최소 버전도 그 위로는 못 간다.
		var store := await Cloud.app_store_version(BUNDLE_ID)
		var sv := str(store.get("version", ""))
		if sv == "":
			return ""  # 조회 실패 — 판매 중인 버전을 모르면 아무것도 띄우지 않는다
		latest = sv
		if ver_lt(sv, min_v):
			min_v = sv
	if url == "":
		url = IOS_URL if ios else PLAY_URL
	var cur := current_version()
	if ver_lt(cur, min_v):
		_open(true, url)
		return "force"
	if ver_lt(cur, latest) and not _soft_shown:
		_soft_shown = true
		_open(false, url)
		return "soft"
	return ""


func _open(force: bool, url: String) -> void:
	forced = force
	_url = url
	# 문장마다 줄을 바꾼다 — 말끝이 다음 줄로 한 글자만 넘어가지 않게(띄어 쓰지 않는 중·일은 그대로).
	_msg.text = tr("UPDATE_FORCE_BODY" if force else "UPDATE_SOFT_BODY") \
			.replace("! ", "!\n").replace(". ", ".\n")
	_msg.add_theme_font_size_override("font_size",
			UiKit.fs(_fit_lines(_msg.text, _msg.size, 30, false)))
	_close_btn.visible = not force
	_later.visible = not force
	var w := _body.size.x
	var y := _body.size.y - BTN_H - 10.0
	if force:
		_go.size.x = 480.0
		_go.position = Vector2((w - _go.size.x) / 2.0, y)
	else:
		_go.size.x = 320.0
		_later.position = Vector2(w / 2.0 - 320.0 - 12.0, y)
		_go.position = Vector2(w / 2.0 + 12.0, y)
		UiKit.pair_row(_later, _go, Vector2(0.0, y), w, BTN_H, 24.0, 32, false)  # 부정 왼쪽 · 긍정 오른쪽, 같은 폭 (2026-12-19 · 12-25)
	_show()


func _open_store() -> void:
	Sfx.play("click")
	OS.shell_open(_url)
	if not forced:
		visible = false
		finished.emit()


func close() -> void:
	if forced:
		return  # 강제 창은 닫히지 않는다
	if not visible:
		return
	super()
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and forced:
		get_viewport().set_input_as_handled()  # Esc·뒤로가 뒤 로비로 새지 않게 (닫지도 않는다)
		return
	super(event)
