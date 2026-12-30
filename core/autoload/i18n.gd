extends Node
## Localization service: the supported locale list, locale selection/persistence
## and the fallback-aware lookup helper.
##
## Translations live in shared/locale/*.csv (imported as .translation and
## registered in project.godot). See .claude/skills/i18n/SKILL.md for the rules —
## the short version: no user-facing string literals in code, and text drawn with
## draw_string() must be wrapped in tr() by hand (Godot only auto-translates
## Control.text).

## Steam release target: 13 locales. Order is the order shown in the language
## picker. "native" is the language's own name — never translate these.
const LOCALES: Array[Dictionary] = [
	{"code": "en", "native": "English"},
	{"code": "ko", "native": "한국어"},
	{"code": "zh_CN", "native": "简体中文"},
	{"code": "ja", "native": "日本語"},
	{"code": "ru", "native": "Русский"},
	{"code": "es_MX", "native": "Español (LatAm)"},
	{"code": "de", "native": "Deutsch"},
	{"code": "fr", "native": "Français"},
	{"code": "pt_BR", "native": "Português (BR)"},
	{"code": "tr", "native": "Türkçe"},
	{"code": "pl", "native": "Polski"},
	{"code": "it", "native": "Italiano"},
	{"code": "zh_TW", "native": "繁體中文"},
]

const FALLBACK := "en"
## Pseudo-locale for layout testing (~1.8x length + accents). Not shipped —
## hidden from the picker unless the build is a debug build.
const PSEUDO := "en_XA"

signal locale_changed


const KoKeep := preload("res://core/scripts/ko_keep.gd")


func _ready() -> void:
	_install_ko_keep()
	# Dev override: `--locale=de` / `--locale=en_XA` (pseudo). Not persisted, so
	# a layout-test run does not overwrite the player's real choice.
	var forced := _locale_arg()
	if forced != "":
		TranslationServer.set_locale(forced)
		locale_changed.emit()
		return
	apply(GameState.locale)


## 한국어 줄바꿈: 한국어 번역 세 벌을 KoKeep 하나로 감싼다 — 낱말 가운데에서 줄이 바뀌지 않게 (2026-12-25 UI/UX 2차).
## `--no-ko-keep` 이면 끈다(비교 캡처용).
func _install_ko_keep() -> void:
	if (OS.get_cmdline_args() + OS.get_cmdline_user_args()).has("--no-ko-keep"):
		return
	var wrap: Translation = KoKeep.new()
	wrap.locale = "ko"
	for path: String in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()):
		if not path.get_file().contains(".ko."):
			continue
		var t := load(path) as Translation
		if t == null:
			continue
		TranslationServer.remove_translation(t)
		wrap.inner.append(t)
	if not wrap.inner.is_empty():
		TranslationServer.add_translation(wrap)
		# GDScript 종료 전에 전역 번역 서버에서 스크립트 번역을 해제한다.
		tree_exiting.connect(TranslationServer.remove_translation.bind(wrap), CONNECT_ONE_SHOT)


## 서버·저장으로 보내는 글에서 줄바꿈용 보이지 않는 글자를 지운다 (KoKeep).
static func plain(s: String) -> String:
	return KoKeep.plain(s)


func _locale_arg() -> String:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with("--locale="):
			return arg.split("=", true, 1)[1]
	return ""


## Locale codes offered in the settings picker.
func codes() -> PackedStringArray:
	var out := PackedStringArray()
	for l: Dictionary in LOCALES:
		out.append(str(l.code))
	if OS.is_debug_build():
		out.append(PSEUDO)
	return out


func native_name(code: String) -> String:
	for l: Dictionary in LOCALES:
		if l.code == code:
			return str(l.native)
	return "Pseudo (layout test)" if code == PSEUDO else code


func is_supported(code: String) -> bool:
	return code in codes()


## Best supported locale for the player's system, e.g. "zh" -> "zh_CN".
## Falls back to English for the 180-odd languages we do not ship.
## CrazyGames 판은 SDK 시스템 정보의 locale 이 있으면 그것이 먼저다(없거나 SDK 가 꺼지면 브라우저 언어) —
## docs/systems/crazygames.md 2절. SDK 가 아직 init 전이면 브라우저 언어로 정하고 나중에 바꾸지 않는다(첫 화면 깜빡임 없음).
func detect() -> String:
	var raw := OS.get_locale()
	var cg := preload("res://platform/crazy_games.gd")
	if cg.on():
		var sdk: String = cg.sdk_locale()
		if sdk != "":
			raw = sdk
	return match_locale(raw)


## 시스템 언어 문자열 → 지원 언어 코드. 중국어는 번체를 쓰는 곳(TW·HK·MO, Hant 표기)을 번체로,
## 그 밖(CN·SG·Hans 표기·지역 없음)은 간체로 (2026-12-21). 회귀 res://tests/test_locale_match.tscn
func match_locale(raw: String) -> String:
	var full := TranslationServer.standardize_locale(raw.replace("-", "_"))
	for l: Dictionary in LOCALES:
		if l.code == full:
			return str(l.code)
	var parts := full.split("_")
	var lang := parts[0].to_lower()
	if lang == "zh":
		if "Hans" in parts:  # 간체 표기가 있으면 지역과 상관없이 간체
			return "zh_CN"
		for p: String in parts.slice(1):
			if p in ["Hant", "TW", "HK", "MO"]:
				return "zh_TW"
		return "zh_CN"
	# No exact match: fall back to the language part ("pt_PT" -> "pt_BR").
	for l: Dictionary in LOCALES:
		if str(l.code).split("_")[0] == lang:
			return str(l.code)
	return FALLBACK


## Applies a locale (empty string = auto-detect) and persists the choice.
func apply(code: String) -> void:
	var target := code if is_supported(code) else detect()
	TranslationServer.set_locale(target)
	if GameState.locale != code:
		GameState.locale = code
		GameState.save_game()
	locale_changed.emit()


## tr() with an explicit fallback for keys that are not in the CSVs yet.
## Godot returns the key itself when nothing matches, which would put
## "CAT_EYES_ROUND" on screen — this returns the supplied text instead.
## Only for content mid-migration; new strings belong in a CSV.
func t(key: String, fallback: String) -> String:
	var out := tr(key)
	return fallback if out == key else out
