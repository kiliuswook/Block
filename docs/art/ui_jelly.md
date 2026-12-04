# UI 젤리 스킨 (B안 '말랑 젤리', 2026-12-04)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-04 |
| 게임 버전 | 0.1.0 |
| 상태 | 모바일 세로에 적용됨(1차). PC 가로는 예전 평면 도형 그대로 |
| 고른 시안 | [ui_style_mockups.md](ui_style_mockups.md)의 B안 (원더 선택 2026-12-04) |

코드로 긋던 평면 버튼·흰 카드·탭 바를 **힉스필드로 그린 젤리 그림 한 벌**로 바꾼다. 통통하고 반투명한 젤리 사탕 같은 몸, 위쪽 반짝 띠, 아래쪽 진한 입술, 일정한 진갈색 외곽선(#2c1b17)이 특징이다.

## 1. 어디에 켜지나

- `UiKit.jelly_on()`이 참일 때만 그림을 쓴다. 참인 경우: 모바일 빌드(`mobile` 피처 — Android·WebMobile), `boot.gd`의 `dev_platform == "mobile"`, 실행 인자 `--mobile`.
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

**아직 안 바뀐 곳**(자기 `_draw()`로 직접 그리는 것): 캐릭터 격자 타일, 상점 탭의 VIP·상품 카드, 뽑기 기계 판, 인게임 계기판 카드·터치 버튼, 스테퍼 이음새(`btn_corners`는 `StyleBoxFlat`만 다뤄 젤리면 알약 세 개로 따로 선다). 다음 차례에 같은 그림으로 옮긴다.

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

원본: `E:\WonderWheel\Games\CatTris\art_src\ui_jelly_20261204\raw\` (같은 이름 png, `well.png`은 가운데가 비쳐서 안 씀). 다시 만들기: `python tools/jelly_ui.py` → `--import`. 이 스크립트는 반투명 찌꺼기(알파 < 40)를 지우고, 그림만 남게 자르고, 정한 높이로 줄인다. `panel`·`btn_white`는 원본이 분홍빛이라 밝고 옅은 칸을 따뜻한 흰색으로 돌린다(`NEUTRAL`).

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

프롬프트 틀(버튼): "One single empty game UI button asset, no text… Squishy glossy jelly candy style matching the reference: translucent &lt;색&gt; gummy jelly rounded rectangle (about 2.2:1), specular highlight band along top, darker lip along bottom, uniform thick dark-brown outline (#2c1b17)… Flat even middle area so it can be stretched as a nine-patch. Transparent background." 판·바도 같은 틀에 모양만 바꿨다.

## 6. 확인

- 캡처(세로): `res://tests/title_menu_shots.tscn -- --mobile` → `.tmp_shots/title_menu/*--mobile.png`, `res://tests/mobile_shots.tscn -- --mobile --sizes=1080x2400`, `res://tests/bm_shots.tscn -- --mobile --sizes=1080x2400 --only=shop`. 전후 비교는 같은 명령에 `--no-jelly`.
- 회귀: `test_flow`(PASS), `test_touch`·`test_mobile_layout -- --mobile`(ALL TESTS PASSED. `test_mobile_layout`의 "after resize JumpButton in deck"은 가끔 한 번씩 떨어지는 타이밍 문제로, 젤리를 꺼도 켜도 다시 돌리면 통과한다).
