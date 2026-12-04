# UI 젤리 스킨 (B안 '말랑 젤리', 2026-12-04)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-04 |
| 게임 버전 | 0.1.0 |
| 상태 | **보관(2026-12-04)** — 원더가 D안 블록 스킨으로 바꾸며 젤리는 남겨 두라고 함. 실행 인자 `--skin=jelly`로 볼 수 있다. 지금 스킨은 [ui_block.md](ui_block.md). 그림 폴더 `shared/assets/ui/jelly/`, 여백 `UiKit.JELLY_MARGINS` |
| 고른 시안 | [ui_style_mockups.md](ui_style_mockups.md)의 B안 (원더 선택 2026-12-04) |

코드로 긋던 평면 버튼·흰 카드·탭 바를 **힉스필드로 그린 젤리 그림 한 벌**로 바꾼다. 통통하고 반투명한 젤리 사탕 같은 몸, 위쪽 반짝 띠, 아래쪽 진한 입술, 일정한 진갈색 외곽선(#2c1b17)이 특징이다.

## 1. 어디에 켜지나

- 스킨은 `UiKit.skin()`이 고른다(`block` 기본, `jelly`). 같은 이름 그림을 스킨 폴더에서 읽는다. `UiKit.jelly_on()`이 참일 때만 그림을 쓴다. 참인 경우: 모바일 빌드(`mobile` 피처 — Android·WebMobile), `boot.gd`의 `dev_platform == "mobile"`, 실행 인자 `--mobile`.
- PC 가로(Web·Steam)는 거짓 → 예전 `StyleBoxFlat` 그대로라 화면이 바뀌지 않는다.
- 끄기: `UiKit.jelly_enabled = false`(코드) 또는 실행 인자 `--no-jelly`(전후 비교 캡처·원인 가르기용).

## 2. 적용된 자리 (1차)

| 자리 | 코드 | 그림 |
|---|---|---|
| 모든 `style_button` 버튼 (주 버튼·CTA·카드 버튼·노랑·위험·모드 카드·톱니·알약) | `ui_kit.gd` `style_button` | 면 색에 가장 가까운 `btn_*` (`jelly_for()`), 비활성 = `btn_gray`, 누르면 아래로 반 베벨 내려앉고 살짝 어두워진다 |
| 탭 버튼 (`btn_tab`) | `ui_kit.gd` | 켜진 탭 = 그 색의 젤리, 꺼진 탭 = `btn_gray` |
| 흰 카드·팝업 판 (`card_box(WHITE)`) | `ui_kit.gd` `card_box` | `panel` (모서리 = radius × 1.5 px) |
| 아래 탭 바 + 지금 탭의 노란 판 | `mobile/ui/lobby_tabs.gd` `_draw` | `tabbar`(양 끝·아래는 화면 밖) + `btn_yellow` |
| 위 고정 바 | `mobile/ui/title_mobile.gd` `_draw_topbar` | `topbar` |
| 유저 HUD Lv 카드 · 재화 알약 | `core/scripts/user_hud.gd` `_draw_card`/`_draw_pill` | `btn_white` |

색 고르기(`jelly_for`): 채도 < 0.18 → 밝으면 `btn_white`, 아니면 `btn_gray` / 빨강(색상 <15° 또는 ≥340°) → 채도 > 0.6 이면 `btn_red`, 아니면 `btn_pink` / 주황(<40°) → `btn_pink` / 노랑(<66°) → `btn_yellow` / 초록(<165°) → `btn_green` / 파랑(<265°) → `btn_blue` / 그 밖 → `btn_pink`. 그래서 `무한의 계단` 카드(주황)는 분홍 젤리가 된다.

## 2-1. 적용된 자리 (2차, 2026-12-04 — "시안이랑 많이 다르다"는 원더 의견으로 시안 B에 맞춤)

1차는 버튼·판만 바꿔 하늘색 평면 배경·흰 카드가 그대로라 시안과 달라 보였다. 2차는 시안 B의 나머지 요소(무지개 하늘 배경, 반투명 유리 판, 색 젤리 타일, 젤리 동그라미, 젤리 게이지)를 그림으로 더 만들어 넣었다.

| 자리 | 코드 | 그림 |
|---|---|---|
| 화면 배경 (로비·페이지·인게임 우물 바깥) | `ui_kit.gd` `paint_backdrop` → `jelly_backdrop(ci, size, part)` | `bg_lobby.jpg`(화면을 덮게 늘림, 발바닥 무늬 없음) |
| 흰 카드 전부 (`card_box(WHITE)` + 100×100 이상의 흰 `round_rect`/`round_rect_outline`) | `ui_kit.gd` `card_box`·`_jelly_card` | `glass_panel` (모서리 = radius × 1.5, 30~60) |
| 뽑기 열 판 · 캐릭터 본문 판 | `title.gd` `_build_gacha_col`·`_build_character_page` | `glass_panel` (모서리 44) |
| 뽑기 개수 칸 / 스테퍼 | `title.gd` `_gacha_step_btn` | 개수 칸 `field_cream`, 최소 = 초록 · ◀▶ = 파랑(#5ab8ff) · 최대 = 빨강 젤리 알약(따로 떨어져 선다) |
| 캐릭터 격자 카드 | `title_mobile.gd` `_draw_tile_jelly` | 데리고 나갈 냥이 `tile_yellow`, 잠김 `tile_gray`, 나머지 `tile_pink`·`tile_blue` 번갈아, 보는 중이면 파란 테. 게이지 `bar_track`+`bar_fill` |
| 캐릭터 상세: 단계 판 · 단계 버튼 · 모은 냥이 게이지 | `title.gd` `_draw_char_detail`·`_draw_stage_btn`·`_draw_char_prog` | 단계 판 `tile_yellow`/`tile_gray`, 버튼 지금 `tile_yellow`·지난 `tile_peach`·남은 `tile_gray`, 게이지 `btn_white` 틀 + 젤리 바 |
| 위 고정 바 | `title_mobile.gd` `_draw_topbar` | 민트(#aceeef) 깔고 `topbar_glass` |
| 아래 탭 바 | `lobby_tabs.gd` `_draw` | 라벤더(#bbcbfa) 깔고 `tabbar_glass`, 꺼진 탭마다 색 타일(`TAB_TILES` 분홍·복숭아·초록·하늘·분홍), 켜진 탭 `tile_yellow`, 글자는 늘 진한 색 |
| 꺼진 탭 버튼 (`btn_tab`) | `ui_kit.gd` | 옅은 `btn_blue`(밝게 물들임) + 파란 글자(#3d6fa8) |
| 톱니 · 모드 카드 ▶ · 재화 `[+]` | `title_mobile.gd`·`user_hud.gd` | `circle_blue`(흰 톱니) · `circle_white` · `circle_pink`(흰 +). `UiKit.jelly_circle_button()` |
| 업적 알약 | `title_mobile.gd` | 노랑 젤리 |
| 유저 HUD Lv 카드 · XP 바 | `user_hud.gd` | `tile_blue` + 젤리 바 |
| 인게임 터치 덱 | `touch_deck.gd` | 화면 배경을 덱 자리만 잘라 깔고(`jelly_backdrop`의 `part`) 라벤더 + `tabbar_glass` |
| 인게임 둥근 버튼(점프·회전·낙하·⏸) | `touch_button.gd` | `circle_white`를 버튼 얼굴색으로 물들임(흰 버튼은 그대로), 사각 버튼은 `btn_white` |
| 인게임 ◀▶ 패드 | `touch_pad.gd` | `btn_white` 알약(블록 차례는 블록 색 3할), 눌린 쪽은 반투명 색 |

새 그리기 함수(`ui_kit.gd`): `jelly_backdrop(ci, size, part)`, `draw_jelly_circle(ci, 이름, 중심, 반지름, mod)`, `jelly_circle_button(b, 이름)`(보통 / 올리면 1.06배 / 누르면 내려앉음 / 끔 0.8), `draw_jelly_bar(ci, rect, 비율, mod)`.

**아직 안 바뀐 곳**: 재화 알약(흰 젤리 그대로), 인게임 우물 틀(남색 그대로), 상점 탭의 VIP·상품 카드 일부, 뽑기 기계 그림, 탭 바 글자·타일 크기(시안보다 조금 작다).

## 3. 그림 파일

게임에 쓰는 것: `shared/assets/ui/jelly/<이름>.png` + `jelly_margins.txt`. 여백 값은 `ui_kit.gd`의 `JELLY_MARGINS`에도 같은 값이 있다(파일을 다시 만들면 둘 다 맞출 것).

| 이름 | 크기 (px) | 9칸 여백 왼·위·오·아래 |
|---|---|---|
| btn_green | 395×128 | 64·54·64·54 |
| btn_yellow | 404×128 | 64·54·64·54 |
| btn_pink | 316×128 | 64·54·64·54 |
| btn_blue | 387×128 | 64·54·64·54 |
| btn_white | 325×128 | 64·54·64·54 |
| btn_gray | 371×128 | 64·54·64·54 |
| btn_red | 336×128 | 64·54·64·54 |
| panel | 398×360 | 61·61·61·61 |
| circle | 187×192 | 92·96·92·96 (아직 안 씀) |
| tabbar | 860×96 | 48·43·48·43 |
| topbar | 1253×96 | 48·43·48·43 |
| **2차** | | |
| bg_lobby.jpg | 1080×1920 | 늘려 덮는 배경 (원본을 흰색 25%로 옅게) |
| glass_panel | 367×360 | 61·61·61·61 |
| tile_pink·blue·yellow·gray·green·peach | 약 200 높이 | 48·48·48·48 |
| circle_blue·white·pink | 약 192×192 | 반지름 그대로(92~96) |
| topbar_glass | 536×96 | 48·43·48·43 |
| tabbar_glass | 520×96 | 48·43·48·43 |
| bar_track | 528×48 | 24·20·24·20 |
| bar_fill | 454×48 | 24·20·24·20 |
| field_cream | 319×128 | 46·46·46·46 |

원본: `E:\WonderWheel\Games\CatTris\art_src\ui_jelly_20261204\raw\`(1차) · `raw2\`(2차) (같은 이름 png, `well.png`은 가운데가 비쳐서 안 씀). 다시 만들기: `python tools/jelly_ui.py` → `--import`. 이 스크립트는 반투명 찌꺼기(알파 < 40)를 지우고, 그림만 남게 자르고, 정한 높이로 줄인다. `panel`·`btn_white`는 원본이 분홍빛이라 밝고 옅은 칸을 따뜻한 흰색으로 돌린다(`NEUTRAL`). 2차 그림은 `RAW2`/`SPEC2`(높이·여백 비율)로 같은 처리를 하고 알파 자르기 기준만 `CUT2`=110이다. 배경은 `backdrop()`이 만든다.

## 4. 그리는 방식 (`core/scripts/jelly_box.gd`)

Godot `StyleBoxTexture`는 모서리를 텍스처 픽셀 그대로 그려 71px 버튼과 340px 카드를 한 그림으로 못 덮는다. 그래서 `StyleBox`를 상속해 9칸을 직접 그린다.

- 버튼(`fit_height`): 그리는 높이(rect + 아래 베벨)에 그림 높이를 맞춘다. 단 1.3배(`max_scale`) 넘게 키우지 않는다.
- 판: 화면에서 모서리가 `corner` px이 되게.
- 어느 쪽이든 모서리끼리 겹치면 rect에 맞춰 더 줄인다. 가운데 칸만 늘어난다.
- 직접 그리는 곳은 `UiKit.draw_jelly(ci, 이름, rect, fit_height, corner, bevel, mod)`.

## 5. 생성 기록 (힉스필드)

| 항목 | 값 |
|---|---|
| 모델 | `gpt_image_2_5`, quality high, 1k, 배경 투명 |
| 비율 | 버튼 3:2 · panel/well/circle 1:1 · tabbar/topbar 21:9 |
| 참조 그림 | 버튼·판 = B안 뽑기 시안 job `2c160aab-0e6a-4516-987f-25935dc22a4a`, 두 바 = B안 플레이 시안 job `86ef1dc6` |
| job id | 26da6a77 · 44e407ca · 36b9de47 · dc630b8e · fb782794 · 614ed926 · c3e75fbe · 455a98be · 80b1f215 · a6543729 · c256c419 · b5989374 (12장) |
| 쓴 크레딧 | 이번 12장 약 14 크레딧 (잔량 2,313 → 2,298.95, 시안 단계는 [ui_style_mockups.md](ui_style_mockups.md)) |

**2차 (16장)**

| 항목 | 값 |
|---|---|
| 모델 | `gpt_image_2_5`, quality high, 배경 투명(배경 그림만 불투명) |
| 비율 | bg_lobby 9:16 · glass_panel·tile·circle 1:1 · topbar/tabbar·bar 21:9 · field 3:2 |
| 참조 그림 | 시안 B (플레이 `86ef1dc6`·뽑기 `2c160aab` 등) |
| 결과 id (hf_20261204_…) | bg_lobby ef6e393c · glass_panel 6e658345 · tile_pink f64fe6f4 · tile_blue 73123372 · tile_yellow 5776bc10 · tile_gray 15f3a55b · tile_green 44c78f79 · tile_peach eda2a76c · circle_blue 714a3b19 · circle_white 87d2eabf · circle_pink fcd0b84b · topbar_glass 01a6debb · tabbar_glass ffa3d35c · bar_track 165f8dfa · bar_fill 972d4298 · field_cream e1b8e1ff |
| 쓴 크레딧 | 21 크레딧 (잔량 2,298.95 → 2,277.95) |

프롬프트 틀은 1차와 같고(빈 UI 조각, 글자 없음, 시안과 같은 젤리 질감, 일정한 진갈색 외곽선, 가운데 평평), 유리 판·바는 반투명 파스텔 유리, 타일은 색만 바꿨다. 배경은 UI 없는 파스텔 무지개 하늘.

**1차 프롬프트 틀(버튼):** "One single empty game UI button asset, no text… Squishy glossy jelly candy style matching the reference: translucent &lt;색&gt; gummy jelly rounded rectangle (about 2.2:1), specular highlight band along top, darker lip along bottom, uniform thick dark-brown outline (#2c1b17)… Flat even middle area so it can be stretched as a nine-patch. Transparent background." 판·바도 같은 틀에 모양만 바꿨다.

## 6. 확인

- 캡처(세로): `res://tests/title_menu_shots.tscn -- --mobile` → `.tmp_shots/title_menu/*--mobile.png`, `res://tests/mobile_shots.tscn -- --mobile --sizes=1080x2400`, `res://tests/bm_shots.tscn -- --mobile --sizes=1080x2400 --only=shop`. 전후 비교는 같은 명령에 `--no-jelly`.
- 회귀: `test_flow`(PASS), `test_touch`·`test_mobile_layout -- --mobile`(ALL TESTS PASSED. `test_mobile_layout`의 "after resize JumpButton in deck"은 가끔 한 번씩 떨어지는 타이밍 문제로, 젤리를 꺼도 켜도 다시 돌리면 통과한다).
