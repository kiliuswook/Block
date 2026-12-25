extends Translation
## 한국어 줄바꿈 — 낱말 가운데에서 끊지 않기 (2026-12-25 UI/UX 2차, docs/art/ui_spacing.md 9절).
## Godot 의 줄 나누기(ICU)는 한글 음절 사이 어디서나 줄을 바꾼다("떨/어진다냥", 마지막 줄 "냥." 한 글자).
## 한국어 번역 세 벌(ui·content·flavor)을 이 번역 하나로 감싸, 돌려주는 문구의 같은 낱말 안 글자 사이에
## 보이지 않는 WORD JOINER(U+2060)를 넣는다 — 그러면 띄어쓰기에서만 줄이 바뀐다(Label·UiKit.text_wrap 모두).
## 마지막 낱말이 두 글자 이하면 그 앞 띄어쓰기를 줄바꿈 없는 공백(U+00A0)으로 바꿔 한두 글자만 남지 않게 한다.
## 글자 폭은 그대로다(U+2060 은 폭 0). 서버로 보내는 값(닉네임 등)은 I18n.plain() 으로 지운다.
## class_name 없음 — I18n 이 preload 한다.

const WJ := "\u2060"
const NBSP := "\u00a0"

var inner: Array[Translation] = []
var _cache := {}


static func keep(s: String) -> String:
	if s == "" or not _has_hangul(s):
		return s
	var out := ""
	var n := s.length()
	for i in n:
		var a := s.unicode_at(i)
		out += s[i]
		if i + 1 < n:
			var b := s.unicode_at(i + 1)
			if not _space(a) and not _space(b) and (_hangul(a) or _hangul(b)) and a != 0x5B and b != 0x5D:
				out += WJ  # [ ] 는 BBCode 태그 자리라 건드리지 않는다
	# 마지막 낱말이 짧으면(문단마다, 세 낱말 이상인 글만 — 두 낱말짜리는 split(" ") 로 나눠 쓰는 곳이 있다) 앞 공백을 붙는 공백으로
	var paras := out.split("\n")
	for p in paras.size():
		var t: String = paras[p]
		var sp := t.rfind(" ")
		if sp > 0 and t.count(" ") >= 2 and t.substr(sp + 1).replace(WJ, "").length() <= 2 and not t.substr(sp + 1).contains("{"):
			paras[p] = t.substr(0, sp) + NBSP + t.substr(sp + 1)
	return "\n".join(paras)


static func plain(s: String) -> String:
	return s.replace(WJ, "").replace(NBSP, " ")


static func _has_hangul(s: String) -> bool:
	for i in s.length():
		if _hangul(s.unicode_at(i)):
			return true
	return false


static func _hangul(c: int) -> bool:
	return (c >= 0xAC00 and c <= 0xD7A3) or (c >= 0x3131 and c <= 0x318E)


static func _space(c: int) -> bool:
	return c == 32 or c == 10 or c == 9 or c == 0xA0 or c == 0x3000


func _get_message(src_message: StringName, context: StringName) -> StringName:
	var key := str(src_message) + "\u0001" + str(context)
	if _cache.has(key):
		return _cache[key]
	var got := StringName()
	for t: Translation in inner:
		got = t.get_message(src_message, context)
		if got != StringName():
			break
	var v := StringName(keep(str(got))) if got != StringName() else StringName()
	_cache[key] = v
	return v


func _get_plural_message(src_message: StringName, src_plural_message: StringName, n: int,
		context: StringName) -> StringName:
	for t: Translation in inner:
		var got := t.get_plural_message(src_message, src_plural_message, n, context)
		if got != StringName():
			return StringName(keep(str(got)))
	return StringName()
