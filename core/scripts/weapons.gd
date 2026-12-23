extends RefCounted
## 냥이 무기 (2026-12-09 원더) — 표·수치만 담는다. class_name 없음, preload 로 쓴다.
## 규칙·근거: docs/systems/weapons.md
##
## 원더가 정한 것 (2026-12-09 세부안): 무기 3종 · 쿨타임 10초 · 스킬로 블록 파괴 · 뽑기로 얻고 업그레이드 ·
## 한 번에 1개만 장착 · 냥이가 무기를 들고 있다.
##   직선(총기): 냥이 위로 발사체, 한 발에 블록 1칸 — 업그레이드로 발사체 최대 4개
##   부채꼴(총기): 부채꼴로 퍼지는 발사체 — 업그레이드로 2발 ~ 5발
##   근접: 짧은 부채꼴 영역의 블록을 모두 — 업그레이드로 길어지고 각도가 넓어진다
## 그래서 단계는 4개다(직선 1~4발 · 부채꼴 2~5발과 맞춘다).
## 2026-12-09 원더 추가 3종 (프로젝트 채팅 제안 중 고름): 갈고리(이동) · 드릴(탈출) · 수류탄(범위).
##   갈고리: 위쪽 블록이나 벽에 걸어 단숨에 끌려 올라간다 — 업그레이드로 사거리가 늘고 2회까지 연속
##   드릴: 옆이나 아래로 블록을 뚫는다 — 업그레이드로 뚫는 칸 수가 는다
##   수류탄: 포물선으로 던져 닿은 곳 3×3 을 부순다 — 업그레이드로 범위가 넓어진다
## 나머지(이름·사거리·근접 길이·각도·모으는 수·뽑기 값·확률, 새 3종의 단계 수치)는 작업자 제안값이다 — 바꾸면 문서도 같이 고친다.

const UiKit := preload("res://core/scripts/ui_kit.gd")

## 무기 id 순서 = 화면 순서.
## 2026-12-20 원더 추가: 째깍 폭탄(bomb, 설치) — 맨 끝에 붙여 예전 저장·화면 순서를 흔들지 않는다.
const IDS: Array[String] = ["claw", "yarn", "paw", "hook", "drill", "nade", "spring", "gust", "bomb"]

## 모든 무기 같은 쿨타임 (초) — 원더 지정.
## 판이 시작될 때는 바로 쓸 수 없고 쿨타임이 가득 찬 채로 돌기 시작한다 (2026-12-20 원더 "모든 아이템은 게임시작시
## 바로 사용할수 없고 쿨타임이 돌면서 시작"). 예전(12-09~12-20)엔 판 시작 = 바로 쓸 수 있었다. AI 냥이도 같다.
const COOLDOWN := 10.0
const START_COOLDOWN := COOLDOWN
## 째깍 폭탄만 쿨타임이 단계마다 줄어든다 (2026-12-21 원더 "최대 폭파 범위를 3x3 9칸으로 하고, 대신 단계별로 스킬사용
## 쿨타임이 줄어들도록 · 초기 쿨타임은 다른 스킬보다 좀더 길어야"). 2026-12-22 원더 "1단계 5칸, 쿨타임 16초 · 2단계 5칸, 14초 ·
## 3단계 9칸, 14초 · 4단계 12칸, 14초" → 1~4단계 16 · 14 · 14 · 14초 (예전 16 · 14 · 12 · 10).
## 판 시작 쿨타임은 단계와 상관없이 BOMB_START_CD(16초) — 늘 다른 장비(10초)보다 늦게 처음 쓴다.
const BOMB_CD := [16.0, 14.0, 14.0, 14.0]
const BOMB_START_CD := 16.0


## 한 번 쓴 뒤 쿨타임 (초).
static func cooldown(id: String, lv: int) -> float:
	if id == "bomb":
		return BOMB_CD[clampi(lv, 1, 4) - 1]
	return COOLDOWN


## 판 시작 쿨타임 (초) — 모든 장비가 판 시작에는 쿨타임부터 돈다.
static func start_cooldown(id: String, _lv: int) -> float:
	if id == "bomb":
		return BOMB_START_CD
	return START_COOLDOWN

## 단계 1~4. 단계마다 새로 모아야 하는 카드 수 [얻음(1단계), 2, 3, 4단계] — 2026-12-10 원더 "장비도 캐릭터와
## 동일한 시스템": 냥이 모으기(GameState.GRADE_COPIES)와 같은 1 · 10 · 40 · 100. 같은 장비가 또 나오면 저절로 오른다.
## 만렙 = 151장. 예전 [1, 4, 10, 25] 저장은 GameState 가 불러올 때 단계·진행 비율 그대로 옮긴다(WPN_COPIES_VERSION).
const LV_COPIES: Array[int] = [1, 10, 40, 100]
const LV_OLD: Array[int] = [1, 4, 10, 25]  # 2026-12-10 전 저장 변환용
const LV_MAX := 4
## 장비 업그레이드 골드 [1→2, 2→3, 3→4단계] — 냥이(GameState.UPGRADE_GOLD 300·1000·2500)보다 조금 비싸게
## (2026-12-15 원더 "업그레이드를 할때도 골드 재화가 필요하도록"). ⚠ 제안값. 표: docs/systems/upgrade_gold.md
const LV_GOLD: Array[int] = [400, 1500, 3500]

## 장비 뽑기 — **통조림 캔으로만** (2026-12-13 원더 "장비 뽑기는 통조림으로만 뽑기 가능"). 만렙 장비는 빠지고
## 남은 장비끼리 균등. 값은 작업자 제안: 한 장 1캔 · 10장 9캔(없앤 선택 뽑기와 같은 장당 1캔, 10장은 한 캔 할인).
## 예전 골드 값은 30 / 10장 250 (2026-12-10). 하루 한 번 무료 1장은 Bm.FREE_GEAR.
const GACHA_PRICE := 1
const GACHA_BULK := 10
const GACHA_BULK_PRICE := 9

## 단계별 수치 (index = 단계 - 1).
##   claw 직선: 냥이 위로 shots 발을 잇달아 쏜다. 한 발에 블록 1칸 — 앞 발이 부순 칸 다음 칸을
##        다음 발이 맞혀서 위로 shots 칸까지 뚫린다. range = 사거리(칸).
##   yarn 부채꼴: 바로 위를 가운데로 rays 발이 spread 도 안에 고르게 퍼진다. 한 발에 블록 1칸, range = 사거리(칸).
##   paw 근접: 바라보는 쪽에서 PAW_TILT 도 위를 가운데로, 반지름 reach(칸 × 10) · 펼친 각도 arc(도)의
##        부채꼴 안의 블록을 모두.
const STATS := {
	"claw": {"shots": [1, 2, 3, 4], "range": [10, 10, 10, 10]},
	"yarn": {"rays": [2, 3, 4, 5], "spread": [40, 60, 75, 90], "range": [5, 5, 6, 6]},
	"paw": {"reach": [17, 21, 25, 30], "arc": [70, 95, 120, 150]},
	"hook": {"range": [6, 7, 8, 10], "charges": [1, 1, 2, 2]},
	"drill": {"cells": [2, 3, 4, 5]},
	"nade": {"size": [3, 5, 5, 5], "round": [0, 2, 1, 0]},
	"spring": {"height": [4, 5, 6, 7], "charges": [1, 1, 2, 2]},
	"gust": {"cells": [2, 3, 4, 5]},
	"bomb": {"size": [3, 3, 3, 3], "round": [2, 2, 0, 3]},  # 십자 5 → 십자 5 → 3×3 9 → 3×3 + 위·좌·우 한 칸 12칸 (2026-12-21 원더 2차)
}
##   hook 갈고리: 바라보는 쪽 위로(HOOK_ANGLES 차례로) 줄을 쏘아 블록·벽에 걸리면 그쪽으로 끌려간다.
##        걸린 블록 위가 비어 있으면 그 위에 올라선다(여러 각도 중 가장 높이 가는 곳). range = 사거리(칸), charges = 쿨타임 전에 이어 쓰는 횟수
##        (두 번째는 HOOK_CHAIN 초 안에). 걸 곳이 없으면 쓰지 않은 것으로 친다(쿨타임 안 듦).
##   drill 드릴: ◀▶ 를 누른 채 쓰면 그쪽 옆으로, 아니면 아래로 cells 칸을 차례로 뚫는다. 암반에서 멈춘다.
##   nade 수류탄: 바라보는 쪽으로 포물선을 그리며 던지고, 블록·벽·바닥에 닿은 칸을 가운데로 size×size 를 부순다
##        (round 1 = 네 모서리 칸은 빼고, 2 = 마름모 13칸 — 9 → 13 → 21 → 25칸).
##   spring 스프링 발판 (2026-12-14 원더 추가 — 프로젝트 채팅 제안 "발밑에 발판을 깔아 한 번 크게 튀어 오른다,
##        벽이 없는 가운데에서 쓸모"): 바닥에서도 공중에서도 발밑에 발판이 생겨 height 칸 높이로 튀어 오른다.
##        charges = 쿨타임 전에 이어 쓰는 횟수(갈고리와 같은 HOOK_CHAIN 초 안에). 블록은 부수지 않는다.
##   gust 냥냥 장풍 (2026-12-17 원더 "좌우 대시를 없애고, 내려오고 있는 블록을 위·좌·우로 보내는 장비"): 가장 가까이
##        떨어지는 블록을 서서 쓰면 위로, ◀▶ 를 누른 채 쓰면 그쪽 옆으로 cells 칸까지 밀어 보낸다(막히면 거기까지).
##        부수지 않는다. 떨어지는 블록이 없거나 한 칸도 못 움직이면 쓰지 않은 것(쿨타임 없음). 칸 수는 제안값.
##   bomb 째깍 폭탄 (2026-12-20 원더 "폭탄설치 아이템 · 설치 후 5초 후 폭파 · 블록도 파괴하고 나를 포함한 유저도 죽을 수
##        있다 · 폭파 범위는 단계별로 직접 결정, 너무 어려우면 안 된다"): 냥이가 선 칸에 폭탄을 놓는다. 놓은 자리에 붙어
##        있다가(아래 블록이 사라져도 떨어지지 않는다 — 늘 놓은 자리에서 터져 피할 곳이 한눈에 보인다) PLANT_FUSE 초 뒤
##        size·round 모양으로 터진다 — 원더 밸런스(2026-12-20 22:23 "1단계를 + 모양으로 좌우 한칸씩, 2단계를 ㅁ
##        모양으로 좌우대각선 한칸"): 1·2단계 십자 5칸 · 3단계 3×3 9칸 · 4단계 3×3 에 위·왼쪽·오른쪽 두 칸째를 더한 12칸(2026-12-21 원더 2차 "3단계에서
##        9칸으로 늘어나고, 4단계에서 12칸으로" — 쿨타임 BOMB_CD 16·14·14·14초(2026-12-22), 판 시작 BOMB_START_CD 16초). 범위 안 블록을 모두 부수고, 범위 안의 냥이는
##        나·동료·AI 누구든 쓰러진다(방해 폭탄과 같은 즉사, 봐주기 판정 KIND_BOMB). 놓는 순간부터 범위 칸과 남은 초가 보인다.
##        가장 큰 4단계도 가운데에서 3칸만 옆으로(또는 두 칸 옆 + 한 칸 위) 가면 벗어난다(달리기로 1초 안, 우물 폭 10칸).
## 모든 장비는 암반 말고 모든 블록을 부순다 — 폭탄(터지지 않고 부서진다)·가시·방해 블록도 (2026-12-13 원더).
## 갈고리: 시도할 각도 (바라보는 쪽 수평에서 위로, 도) — 다 재 보고 가장 높이 올라가는 곳(턱 위가 먼저)에 건다.
const HOOK_ANGLES: Array[float] = [0.0, 15.0, 30.0, 45.0, 60.0, 75.0, 88.0]  # 0·15° = 옆 벽으로 건너가기 (2026-12-14)
const HOOK_SHOT := 2600.0  # 갈고리가 날아가는 속도 (px/s)
const HOOK_PULL := 1500.0  # 끌려가는 속도 (px/s)
const HOOK_MIN_UP := 16.0  # 이만큼도 못 올라가면(벽으로 건너가는 것 말고) 쓰지 않은 것 — 제자리 깡충 막기 (2026-12-14, 예전 4)
const HOOK_CHAIN := 3.0  # 연속 사용: 앞 사용 뒤 이 초 안에 한 번 더 (지나면 쿨타임)
const PLANT_FUSE := 5.0  # 째깍 폭탄: 놓고 터지기까지 (초) — 원더 지정
const PLANT_CHAIN := 0.15  # 다른 째깍 폭탄 범위에 휘말리면 이만큼 뒤 따라 터진다 (초)
const SPRING_PAD_TIME := 0.55  # 발판 그림이 남는 시간 (초) — 발판은 그림뿐, 밟을 수 있는 칸이 아니다
const DRILL_GAP := 0.09  # 드릴이 한 칸을 뚫는 데 (초)
const NADE_VX := 352.0  # 수류탄 던지는 가로 속도 (px/s)
const NADE_VY := 576.0  # 던질 때 위로 (px/s)
const NADE_G := 1800.0  # 수류탄 중력 (px/s²)
const NADE_MAX_T := 1.4  # 이만큼 날아도 안 닿으면 그 자리에서 터진다 (초)
## 근접 부채꼴 가운데 = 바라보는 쪽에서 이만큼 위 (도). 넓어질수록 머리 위까지 덮는다.
const PAW_TILT := 30.0
## 빔 연사 간격 (초) — 한 발씩 끊어 나가는 것이 보이게 (2026-12-15 원더 "연속이 아닌 짧은 텀", 0.07 → 0.18 제안값).
const SHOT_GAP := 0.18

## 이름·설명 번역 키, 그림 (shared/assets/ui/)
const NAME_KEY := {"claw": "WPN_CLAW", "yarn": "WPN_YARN", "paw": "WPN_PAW",
		"hook": "WPN_HOOK", "drill": "WPN_DRILL", "nade": "WPN_NADE", "spring": "WPN_SPRING", "gust": "WPN_GUST",
		"bomb": "WPN_BOMB"}
const KIND_KEY := {"claw": "WPN_KIND_LINE", "yarn": "WPN_KIND_FAN", "paw": "WPN_KIND_MELEE",
		"hook": "WPN_KIND_MOVE", "drill": "WPN_KIND_ESCAPE", "nade": "WPN_KIND_AREA", "spring": "WPN_KIND_MOVE",
		"gust": "WPN_KIND_PUSH", "bomb": "WPN_KIND_PLANT"}
const ICON := {"claw": "wpn_claw.png", "yarn": "wpn_yarn.png", "paw": "wpn_paw.png",
		"hook": "wpn_hook.png", "drill": "wpn_drill.png", "nade": "wpn_nade.png", "spring": "wpn_spring.png",
		"gust": "wpn_gust.png", "bomb": "wpn_bomb.png"}
## 단계마다 모습이 바뀐다 (2026-12-10 원더 "등급이 올라가면 모습도 함께 업그레이드") — 1단계 = ICON,
## 2~4단계 = wpn_<id>_<단계>.png (shared/assets/ui/, 힉스필드 — weapons.md 9절). 그림이 없으면 1단계 그림.
static func icon(id: String, lv: int) -> String:
	if lv >= 2:
		return "wpn_%s_%d.png" % [id, clampi(lv, 2, LV_MAX)]
	return str(ICON.get(id, ""))


## 장비 설명 (2026-12-10 원더 "간단한 말과 실제 사용 영상") — 한 줄 쓰는 법 번역 키 + 실제 게임 장면.
## 장면은 영상이 아니라 리플레이 기록이다 (2026-12-20 원더 "영상이 아닌 코드로 렌더링" — B안):
## CLIP_FILE 하나에 `<id>_<단계>` 마다 리플레이(v2)를 담고, 팝업이 작은 판에서 게임 그리기 코드 그대로 다시 그린다
## (core/scripts/gear_clip.gd, 기록은 tests/weapon_clips.gd, 문서 docs/systems/weapons.md 9.2절).
const HOWTO_KEY := {"claw": "WPN_HOWTO_CLAW", "yarn": "WPN_HOWTO_YARN", "paw": "WPN_HOWTO_PAW",
		"hook": "WPN_HOWTO_HOOK", "drill": "WPN_HOWTO_DRILL", "nade": "WPN_HOWTO_NADE", "spring": "WPN_HOWTO_SPRING",
		"gust": "WPN_HOWTO_GUST", "bomb": "WPN_HOWTO_BOMB"}
const CLIP_FILE := "res://shared/assets/ui/clips/wpn_clips.res"
## 단계 그림 텍스처 — 단계 그림이 아직 없으면 1단계 그림.
static func icon_tex(id: String, lv: int) -> Texture2D:
	var t: Texture2D = UiKit.tex(icon(id, lv))
	return t if t != null else UiKit.tex(str(ICON.get(id, "")))


## 단계별 장면 (2026-12-19 원더 "단계별로 효과가 다르기때문에 단계별 영상을 따로찍고 각각 단계에 맞게 보여주도록"):
## 그 단계의 리플레이 기록(Replays.normalize 를 거친 v2 사전). 없으면 1단계 → 빈 사전.
static var _clips: Dictionary = {}
static func clip_data(id: String, lv := 1) -> Dictionary:
	if _clips.is_empty() and ResourceLoader.exists(CLIP_FILE):
		var r: Resource = load(CLIP_FILE)
		if r != null and r.has_meta("clips"):
			_clips = r.get_meta("clips")
	for k in ["%s_%d" % [id, clampi(lv, 1, LV_MAX)], "%s_1" % id]:
		if _clips.has(k):
			var bytes: PackedByteArray = _clips[k]
			var raw := bytes.decompress_dynamic(4 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
			var d: Variant = bytes_to_var(raw) if not raw.is_empty() else null
			if d is Dictionary:
				return (load("res://core/autoload/replays.gd") as GDScript).normalize(d)
	return {}


## 리플레이·연출 기록에 쓰는 번호 (wfx 의 첫 칸)
const CODE := {"claw": 0, "yarn": 1, "paw": 2, "hook": 3, "drill": 4, "nade": 5, "spring": 6, "gust": 7, "bomb": 8}
## 장풍 그림이 남는 시간 (초)
const GUST_FX_TIME := 0.45

## 발사체 속도 (px/s, 보드 좌표). 블록은 발사체가 닿는 시각에 부서진다.
const SHOT_SPEED := 1500.0


static func stat(id: String, key: String, lv: int) -> int:
	var row: Array = (STATS.get(id, {}) as Dictionary).get(key, [0])
	return int(row[clampi(lv - 1, 0, row.size() - 1)])


## 모은 개수 → 단계 (0 = 없음).
static func level_of(count: int) -> int:
	var left := count
	var lv := 0
	for need in LV_COPIES:
		if left < need:
			break
		left -= need
		lv += 1
	return lv


## 예전 단계표(LV_OLD)로 모은 수 → 지금 표에서 같은 단계 · 같은 진행 비율이 되는 수.
static func convert_old(count: int) -> int:
	var left := count
	var lv := 0
	for need in LV_OLD:
		if left < need:
			break
		left -= need
		lv += 1
	var out := 0
	for i in lv:
		out += LV_COPIES[i]
	if lv < LV_MAX and left > 0:
		out += int(floor(float(left) / LV_OLD[lv] * LV_COPIES[lv]))
	return out


## lv 단계에서 다음 단계로 올리는 골드 (0·만렙이면 0).
static func upgrade_gold(lv: int) -> int:
	return LV_GOLD[lv - 1] if lv >= 1 and lv < LV_MAX else 0


static func copies_max() -> int:
	var t := 0
	for n in LV_COPIES:
		t += n
	return t


## 이번 단계에서 모은 수 / 다음 단계에 필요한 수 (만렙이면 [0, 0]).
static func progress(count: int) -> Array:
	var lv := level_of(count)
	if lv >= LV_MAX:
		return [0, 0]
	var have := count
	for i in lv:
		have -= LV_COPIES[i]
	return [have, LV_COPIES[lv]]


## n장 값 — 10장 묶음은 묶음값, 나머지는 낱장값.
static func price(n: int) -> int:
	return (n / GACHA_BULK) * GACHA_BULK_PRICE + (n % GACHA_BULK) * GACHA_PRICE


## 단계 효과 한 줄 (설명 카드용) — 번역 키 WPN_FX_<id> 에 숫자를 넣는다.
static func effect_text(id: String, lv: int) -> String:
	lv = maxi(lv, 1)
	match id:
		"claw":
			return TranslationServer.translate("WPN_FX_CLAW") % [stat(id, "shots", lv)]
		"yarn":
			return TranslationServer.translate("WPN_FX_YARN") % [stat(id, "rays", lv)]
		"paw":
			return TranslationServer.translate("WPN_FX_PAW") % [snappedf(stat(id, "reach", lv) / 10.0, 0.1), stat(id, "arc", lv)]
		"hook":
			var t := TranslationServer.translate("WPN_FX_HOOK") % [stat(id, "range", lv)]
			if stat(id, "charges", lv) > 1:
				t += " · " + TranslationServer.translate("WPN_FX_HOOK2")
			return t
		"drill":
			return TranslationServer.translate("WPN_FX_DRILL") % [stat(id, "cells", lv)]
		"nade":
			var n := stat(id, "size", lv)
			var key: String = ["WPN_FX_NADE", "WPN_FX_NADE_ROUND", "WPN_FX_NADE_DIA"][stat(id, "round", lv)]
			return TranslationServer.translate(key) % [n, n]
		"spring":
			var t2 := TranslationServer.translate("WPN_FX_SPRING") % [stat(id, "height", lv)]
			if stat(id, "charges", lv) > 1:
				t2 += " · " + TranslationServer.translate("WPN_FX_SPRING2")
			return t2
		"gust":
			return TranslationServer.translate("WPN_FX_GUST") % [stat(id, "cells", lv)]
		"bomb":
			return (TranslationServer.translate("WPN_FX_BOMB") % [int(PLANT_FUSE), area(id, lv).size()]
					+ " · " + TranslationServer.translate("WPN_FX_CD") % [int(cooldown(id, lv))])
	return ""


## 수류탄·째깍 폭탄이 터지는 칸 (가운데 기준 오프셋) — size×size, round 1 = 네 모서리 빼고, 2 = 마름모,
## 3 = 정사각형 + 위·왼쪽·오른쪽 한 칸 더(째깍 폭탄 4단계 12칸 — 아래는 늘리지 않는다: 폭탄은 대개 발밑 블록 위에 놓인다).
static func area(id: String, lv: int) -> Array[Vector2i]:
	var n := stat(id, "size", lv)
	var h := n / 2
	var rnd := stat(id, "round", lv)
	var out: Array[Vector2i] = []
	for dy in range(-h, h + 1):
		for dx in range(-h, h + 1):
			if rnd == 1 and absi(dx) == h and absi(dy) == h:
				continue
			if rnd == 2 and absi(dx) + absi(dy) > h:
				continue
			out.append(Vector2i(dx, dy))
	if rnd == 3:
		out.append_array([Vector2i(0, -h - 1), Vector2i(-h - 1, 0), Vector2i(h + 1, 0)])
	return out


## 쿨타임 전에 이어 쓰는 장비인가 (갈고리·스프링 발판) — 단계 표의 charges.
static func chains(id: String) -> bool:
	return (STATS.get(id, {}) as Dictionary).has("charges")


# --- 다른 유저에게 보이는 장비 (2026-12-14 원더 "대기실, 플레이 등에서 다른 유저의 장비 아이템도 모습에 보이도록") ---
## 대기룸·판 정보에 실려 가는 한 줄 "<id>:<단계>" ("" = 맨손). 서버 coop_room_members.gear · battle_matches.gears.
## 모르는 id·깨진 값은 맨손으로 읽는다 — 장비를 안 보내는 예전 앱·새 장비를 모르는 앱도 깨지지 않는다.
static func gear_code(id: String, lv: int) -> String:
	if id == "" or not (id in IDS) or lv <= 0:
		return ""
	return "%s:%d" % [id, clampi(lv, 1, LV_MAX)]


## 내 장비 한 줄 — 판에 들고 나가는 무기와 같다(GameState.equipped_weapon()).
static func my_gear() -> String:
	var id: String = GameState.equipped_weapon()
	return gear_code(id, GameState.weapon_level(id)) if id != "" else ""


## "<id>:<단계>" → [id, 단계]. 맨손이면 ["", 0].
static func parse_gear(code: Variant) -> Array:
	var s := str(code) if code != null else ""
	var at := s.find(":")
	var id := s if at < 0 else s.substr(0, at)
	if id == "" or not (id in IDS):
		return ["", 0]
	var lv := 1 if at < 0 else clampi(s.substr(at + 1).to_int(), 1, LV_MAX)
	return [id, lv]


## AI(봇) 냥이 장비 (원더가 정하지 않음 — 작업자 제안): 모두 장비 하나를 든다. 종류는 무작위, 단계는 트로피가
## 높을수록 높게(1000 미만 1~2 · 1600 이상이면 3~4 가 잦다). 판 씨앗 rng 로 뽑아 모든 기기가 같은 모습을 본다.
## 들고 있는 모습은 coop.md 6.8절, AI 가 스킬을 쓰는 때는 coop_ai.md 6절(2026-12-14부터 AI 도 스킬을 쓴다).
const BOT_LV_WEIGHTS := [[0, [6, 3, 1, 0]], [1000, [4, 4, 2, 0]], [1300, [2, 4, 3, 1]], [1600, [1, 3, 4, 2]]]
static func bot_gear(rng: RandomNumberGenerator, trophy: int) -> String:
	var id: String = IDS[rng.randi_range(0, IDS.size() - 1)]
	var w: Array = BOT_LV_WEIGHTS[0][1]
	for row: Array in BOT_LV_WEIGHTS:
		if trophy >= int(row[0]):
			w = row[1]
	var total := 0
	for x in w:
		total += int(x)
	var pick := rng.randi_range(1, total)
	var lv := 1
	for i in w.size():
		pick -= int(w[i])
		if pick <= 0:
			lv = i + 1
			break
	return gear_code(id, lv)
