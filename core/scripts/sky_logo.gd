@tool
extends RefCounted
## 타이틀 로고 — 시안 A 확정 그림 logo_A (docs/systems/sky_race_title.md 2절).
## 테(#111C50 6.9)·글자 색·S/O/T 조각 조정이 그림에 이미 들어 있다 — 테를 다시 긋지 않는다.
## 1254 x 1254 전체 여백을 그대로 두고 화면(400 기준) 중심 (200,174)에 332 x 332 로 그린다.
const DEFAULT_PATH := "res://shared/sky_race/logo_global.png"
const LOCALIZED := {
	"ko": "res://shared/sky_race/logo_A.png",
	"ja": "res://shared/sky_race/logo_ja.png",
	"zh_CN": "res://shared/sky_race/logo_zh_CN.png",
	"zh_TW": "res://shared/sky_race/logo_zh_TW.png",
	"ru": "res://shared/sky_race/logo_ru.png",
}
const DRAWN := 332.0  # 화면(400 기준)에 그리는 로고 폭
static var _cache := {}

## I18n.apply() resolves regional variants before setting the active locale.
static func texture() -> Texture2D:
	var path: String = LOCALIZED.get(TranslationServer.get_locale(), DEFAULT_PATH)
	if ResourceLoader.exists(path):
		var art := load(path) as Texture2D
		if art != null:
			return art
	return load(DEFAULT_PATH) as Texture2D

## 웹 그림자(shadowColor #00298b66 · 아래 12 · 흐림 12, 1200 폭 캔버스 = 400 기준의 3배)와 같은 흐린 그림자.
## 로고 알파를 작게 줄였다 늘리면(선형 필터) 흐려진다 — 64 px 이 흐림 12(400 기준 4)와 거의 같다.
## 그리는 쪽: 로고와 같은 사각형을 아래로 4 내려 그린다.
static func shadow(logo: Texture2D, color: Color = Color("00298b66")) -> ImageTexture:
	var key := "shadow|%s|%s" % [logo.resource_path if not logo.resource_path.is_empty() else str(logo.get_rid().get_id()),color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := logo.get_image()
	img.convert(Image.FORMAT_RGBA8)
	var small := 64
	var pad := 8  # 흐림이 사각형 밖으로 번지지 않게 가장자리 여백
	img.resize(small-2*pad,small-2*pad,Image.INTERPOLATE_BILINEAR)
	var out := Image.create(small,small,false,Image.FORMAT_RGBA8)
	for y in small-2*pad:
		for x in small-2*pad:
			out.set_pixel(x+pad,y+pad,Color(color.r,color.g,color.b,color.a*img.get_pixel(x,y).a))
	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex

## 그림자 사각형: 로고 사각형 at 에 여백(64 중 8)만큼 넓힌 것.
static func shadow_rect(at: Rect2) -> Rect2:
	var grow := at.size.x*8.0/48.0
	return at.grow(grow)
