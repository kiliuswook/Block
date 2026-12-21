extends Node
## I18n.match_locale 회귀 (2026-12-21): 예전 규칙(정확히 → 언어 부분 → 영어)과 비교해
## 바뀌는 것은 번체 중국어 지역(HK·MO·Hant)뿐이어야 한다. 실행: --headless res://tests/test_locale_match.tscn

const CASES := ["en", "en_US", "en-GB", "ko", "ko_KR", "ja_JP", "de_DE", "de_AT", "fr_FR", "fr_CA",
	"es_ES", "es_MX", "es_AR", "es_419", "pt_PT", "pt_BR", "pt", "it_IT", "ru_RU", "ru_UA", "tr_TR", "pl_PL",
	"vi_VN", "ar_SA", "th_TH", "id_ID", "nl_NL", "uk_UA", "hi_IN", "",
	"zh", "zh_CN", "zh_SG", "zh_TW", "zh-Hans", "zh-Hans-CN", "zh_Hans_HK"]
const CHANGED := {"zh_HK": "zh_TW", "zh_MO": "zh_TW", "zh-HK": "zh_TW", "zh-Hant": "zh_TW",
	"zh-Hant-HK": "zh_TW", "zh_Hant_TW": "zh_TW", "zh-Hant-MO": "zh_TW"}


func _old(raw: String) -> String:
	var full := TranslationServer.standardize_locale(raw)
	for l: Dictionary in I18n.LOCALES:
		if l.code == full:
			return str(l.code)
	var lang := full.split("_")[0]
	for l: Dictionary in I18n.LOCALES:
		if str(l.code).split("_")[0] == lang:
			return str(l.code)
	return I18n.FALLBACK


func _ready() -> void:
	var fails := 0
	for raw: String in CASES:
		var got := I18n.match_locale(raw)
		var want := _old(raw.replace("-", "_"))
		print("%-12s -> %s" % [raw, got])
		if got != want:
			fails += 1
			print("  FAIL: was ", want)
	for raw: String in CHANGED:
		var got := I18n.match_locale(raw)
		print("%-12s -> %s (old %s)" % [raw, got, _old(raw.replace("-", "_"))])
		if got != CHANGED[raw]:
			fails += 1
			print("  FAIL: want ", CHANGED[raw])
	print("ALL TESTS PASSED" if fails == 0 else "FAILED %d" % fails)
	get_tree().quit(fails)
