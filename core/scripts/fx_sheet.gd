## 인게임 이펙트 스프라이트 시트 (2026-12-19 UI/UX 2차 5단계, class_name 없음 — preload).
## 원더 "게임 플레이 중에 코드로 구현한 것으로 보이는 낮은 퀄리티의 이펙트를 개선한다."
## 그림은 `tools/make_fx_sheets.py` 가 굽는 `shared/assets/fx/fx_<이름>.png`(칸을 가로로 이은 한 장)이다.
## 칸은 진행도(0~1)로 고르고(약 12fps 가 되게 수명에 맞춰 칸 수를 정했다), 페이드는 마지막 두 칸에서만 건다.
## 흰 면 시트는 `col` 로 블록 색을 입힌다(modulate). 문서: docs/systems/fx_sprites.md
## PC 가로(보류)는 예전 코드 그림 그대로다 — 모바일 세로(글자 1.2배 = UiKit.text_k ≠ 1)에서만 시트를 쓴다.
extends RefCounted

const UiKit := preload("res://core/scripts/ui_kit.gd")

const DIR := "res://shared/assets/fx/"
## 이름 → 칸 수 (make_fx_sheets.py 와 같아야 한다)
const SHEETS := {
	"fx_puff": 6, "fx_shard": 4, "fx_ring": 6, "fx_row": 6, "fx_spark": 5, "fx_boom": 8,
	"fx_wind": 6, "fx_swirl": 6, "fx_debris": 4, "fx_bubble": 6, "fx_warn": 4, "fx_bolt": 4, "fx_rope": 1,
	"fx_land": 6,
}

static var _cache := {}


static func tex(name: String) -> Texture2D:
	if UiKit.text_k == 1.0:
		return null  # PC 가로: 예전 그림 (CLAUDE.md 모바일 전용 기간)
	if _cache.has(name):
		return _cache[name]
	var t: Texture2D = null
	var p := DIR + name + ".png"
	if ResourceLoader.exists(p):
		t = load(p)
	_cache[name] = t
	return t


static func count(name: String) -> int:
	return int(SHEETS.get(name, 1))


## 진행도 k(0~1) → 칸 번호.
static func frame_of(name: String, k: float) -> int:
	var n := count(name)
	return clampi(int(floorf(clampf(k, 0.0, 0.9999) * n)), 0, n - 1)


## 마지막 두 칸에서만 옅어진다 (그 앞은 1).
static func fade_of(name: String, k: float) -> float:
	var n := float(count(name))
	if n <= 2.0:
		return clampf(1.0 - k, 0.0, 1.0)
	return clampf((n - clampf(k, 0.0, 1.0) * n) / 2.0, 0.0, 1.0)


## 한 칸의 원본 영역.
static func src(name: String, i: int) -> Rect2:
	var t := tex(name)
	if t == null:
		return Rect2()
	var n := count(name)
	var fw := float(t.get_width()) / n
	return Rect2(fw * clampi(i, 0, n - 1), 0.0, fw, float(t.get_height()))


## 진행도 k 의 칸을 r 에 그린다. 그림이 없으면 거짓(부르는 쪽이 예전 코드 그림으로 떨어진다).
static func draw(ci: CanvasItem, name: String, k: float, r: Rect2, col := Color.WHITE, fade := true) -> bool:
	var t := tex(name)
	if t == null:
		return false
	var c := col
	if fade:
		c.a *= fade_of(name, k)
	if c.a <= 0.003:
		return true
	ci.draw_texture_rect_region(t, r, src(name, frame_of(name, k)), c)
	return true


## 칸 번호를 직접 골라 그린다 (돌아가는 파편·되풀이하는 배지처럼 진행도가 아닌 것).
static func draw_frame(ci: CanvasItem, name: String, i: int, r: Rect2, col := Color.WHITE) -> bool:
	var t := tex(name)
	if t == null:
		return false
	if col.a > 0.003:
		ci.draw_texture_rect_region(t, r, src(name, i), col)
	return true


## 되풀이 칸 (fps 기준 시각 t).
static func loop_frame(name: String, t: float, fps := 12.0) -> int:
	return int(floorf(t * fps)) % count(name)
