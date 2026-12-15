# 냥이 단계 그림 = 1단계 통그림 + 단계 파츠 (게임이 조립)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-15 (원더 "캐릭터 단계가 넘어가면서 파츠 이미지가 덮어써져야 해. 이미지를 단계별로 4개를 따로 쓰면 너무 비효율적이야. 다만 현재 단계의 캐릭터를 조립된 통이미지로 관리하는 것까지는 좋아") |
| 게임 버전 | 0.1.0 |
| 코드 | `core/scripts/cat_sprite.gd` — `tier_texture()`(단계 그림 한 장), `_stage_image()`(조립), 캐시 `_stage_tex` |
| 배치표 | `core/scripts/stage_layouts.gd` (자동 생성 — 직접 고치지 말 것) |
| 그림 | `shared/assets/cats/charNN_t0.png`(+`gray/`) = 1단계 통그림 · `shared/assets/cats/stage/charNN/*.png` = 단계 파츠(+`_gray`) |
| 도구 | `python tools/stage_pack.py` (비교만) / `--delete` (예전 2~4단계 그림 지우기) |
| 점검 | `res://tests/test_cat_stages.tscn` → `ALL TESTS PASSED` · 캡처 `res://tests/sprite_check.tscn`·`new_cats_check.tscn` |

## 1. 규칙

- 냥이 단계(1~4단계 = tier 0~3)가 오르면 **1단계 그림 위에 그 단계 파츠를 덮어쓴다**. 2~4단계 완성 그림 파일은 두지 않는다.
- 게임은 단계 그림이 필요할 때 한 번 조립해 **통그림(ImageTexture)으로 캐시**하고, 그 뒤로는 통그림 한 장을 그린다. 캐시 열쇠는 `냥이/단계/색(컬러·회색)`, 상한 `STAGE_CACHE_MAX` = 48장(넘으면 먼저 만든 것부터 버린다).
- 1단계는 조립 없이 `charNN_t0.png` 그대로다.

## 2. 조립 순서

1. 몸 뒤 파츠 (z = −1: 꼬리·등 소품)
2. 1단계 통그림
3. 몸 위 파츠 (z = 0: 배·가슴 소품)
4. 3이 하나라도 있으면 1단계 앞발(`paws`)을 다시 덮는다 — 소품이 앞발을 가리지 않게
5. 맨 위 파츠 (z = 1: 머리·얼굴 소품)

같은 층 안에서는 `stage_layouts.gd` 목록 순서대로 얹는다. 파츠마다 보이는 단계(`tiers`)가 적혀 있다(예: 2단계에 붙는 모자 = `[1, 2, 3]`).
쓰러짐·잠금 실루엣은 회색 1단계 그림 + `_gray` 파츠로 같은 순서로 조립한다(회색 변환이 픽셀마다 일정한 식이라 조립 뒤 변환과 같다).

## 3. 대상 냥이 (20종 — 출시된 1순위 전부)

| 묶음 | 냥이 | 파츠 원본 | 층 |
|---|---|---|---|
| 기본 6종 | char01~06 | `shared/assets/cats/parts/charNN/` + `layout.json`의 tiers 가 `[0,1,2,3]` 이 아닌 레이어 | 레이어 < 20 뒤 · 20~39 가운데(+앞발) · 40 이상 맨 위 |
| 드라이브 14종 | 08·10·11·13·17·22·24·26·27·28·33·34·38·44 | `리소스/drive_chars/stage_parts/charNN_part1~3.png` | 1(머리)·2(든 것) 맨 위 · 3(꼬리) 뒤 |

- `stage_pack.py`는 파츠를 그림 둘레만 잘라 저장하고, 조립 결과를 예전 2~4단계 그림과 픽셀 단위로 비교한다(2026-12-15: 20종 × 3단계 전부 다른 픽셀 0). 게임 안 조립도 `test_cat_stages`가 예전 그림과 비교했다(손실 압축 가장자리 잡음만 다름, 120장 통과).
- 용량: 지운 2~4단계 그림(+회색) 원본 6.5 MB → 단계 파츠(+회색) 1.5 MB.

## 4. 아직 단계별 그림 4장을 쓰는 냥이

단계 파츠를 떼지 않은 냥이는 예전처럼 `charNN_t1~t3.png`를 읽는다(`tier_texture()`가 배치표에 없으면 그쪽으로 간다).

- 출시된 패키지 냥이 4종: 09 코스모 · 16 음메 · 21 버섯 · 50 별지기
- 미출시 26종(`CustomCat.LATER_CHARS`, 모바일 빌드에서 빠져 있다)

이 냥이들은 단계마다 따로 그린 그림이라 파츠를 새로 떼어야 한다(드라이브 14종과 같은 방법 — [../content/drive_cats.md](../content/drive_cats.md) "단계 파츠"). 떼면 `리소스/drive_chars/stage_parts/`에 넣고 `stage_pack.py --delete`를 돌린다.

## 5. 새 냥이·그림을 바꿀 때

1. 파츠 원본을 넣거나 고친다.
2. `python tools/stage_pack.py` — 배치표와 `stage/` 그림을 다시 만든다(예전 단계 그림이 있으면 비교도 한다).
3. 맞으면 `python tools/stage_pack.py --delete`.
4. Godot `--import` → `python tools/image_budget.py` → 다시 `--import`, 출시 전 냥이면 `python tools/build_excludes.py`(`stage/charNN/*`도 뺀다).
5. `res://tests/test_cat_stages.tscn`.

`tools/base_stages.py`·`tools/stage_parts.py`(2~4단계 통그림을 굽던 도구)는 더 쓰지 않는다 — 돌리면 지운 파일이 되살아난다.
