# UI 블록 스킨 (D안 '장난감 블록', 2026-12-04)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-04 (돌기 2차 · 안쪽 면 맞춤) |
| 게임 버전 | 0.1.0 |
| 상태 | **지금 쓰는 스킨**(모바일 세로). 젤리 스킨([ui_jelly.md](ui_jelly.md))은 그대로 보관돼 있고 실행 인자로 바꿔 볼 수 있다. PC 가로는 예전 평면 도형 그대로 |
| 고른 시안 | [ui_style_mockups.md](ui_style_mockups.md)의 D안 (원더 2026-12-04: "젤리는 킵해두고 4번 블록 시안으로 다시") |

원색 플라스틱 블록 장난감 느낌이다: 두꺼운 플라스틱 블록 버튼과 그 위 돌기, 큰 카드 위 두 모서리의 고양이 귀, 노란 테 판, 연하늘 블록 바닥판 배경. 외곽선은 다른 스킨과 같은 진갈색(#2c1b17)이다.

## 1. 스킨 고르기

- 그림 스킨은 둘이다: `block`(D안, 기본값)과 `jelly`(B안, 보관). 그리는 코드는 하나이고, 두 스킨이 **같은 이름의 그림**을 각자 폴더 `shared/assets/ui/<스킨>/`에 둔다.
- 기본값은 `ui_kit.gd`의 `SKIN_DEFAULT`이다. 실행 인자 `--skin=jelly`로 그 판만 바꿀 수 있다(코드에서는 `UiKit.set_skin()`). 설정 화면에는 아직 넣지 않았다.
- 켜지는 조건은 젤리와 같다: `UiKit.jelly_on()`(모바일 피처·`--mobile`)일 때만 그림을 쓴다. `--no-jelly`면 두 스킨 다 끄고 예전 도형으로 그린다.
- 스킨마다 다른 값(바 밑 색, 탭 타일, HUD 카드, 재화 알약 색 등)은 `UiKit.SKINS`의 표에 있고 `UiKit.skin_opt(키)`로 읽는다.

| 키 | 젤리 | 블록 |
|---|---|---|
| 위 고정 바 | 민트 유리 바 | 없음(배경 위에 알약들만) |
| 아래 탭 바 | 라벤더 + 색 젤리 타일 | 하늘 + 파란 블록 위 탭마다 돌기 달린 파란 블록, 켜진 탭 노란 블록, 꺼진 탭 글자는 흰 글자 + 잉크 테 |
| 유저 HUD Lv 카드 | `tile_blue` | `btn_yellow`(돌기) |
| 재화 알약 (골드 / 캔) | 흰 젤리 / 흰 젤리 | 파란 블록 / 빨간 블록 + 흰 숫자 칸 |
| [+] | 분홍 동그라미 + 흰 십자 | 흰 동그라미 + 진갈색 십자 |
| 톱니 | 파란 동그라미 | 초록 블록 |
| 꺼진 탭 버튼(`btn_tab`) | 옅은 `btn_blue` + 파란 글자 | `btn_white` + 진한 글자 |
| 터치 덱 밑 색 | 라벤더 55% | 하늘(#7fc4f5) 60% |

- 업적 보상 팝업(`achievements_panel.gd._draw_fx()`)은 그림 스킨이면 판 그림(`glass_panel`) 한 장만 그린다. 예전 평면 카드용 잉크 테·아래 그림자를 그 뒤에 같이 깔았더니 판 둘레로 검은 띠가 비쳤다(원더 2026-12-04). 그림 스킨이 꺼지면(`--no-jelly`) 예전 잉크 테 카드 그대로다.

적용 자리(카드·버튼·타일·게이지·덱 등)는 젤리 2차와 같다: [ui_jelly.md](ui_jelly.md) 2·2-1절. 같은 이름 그림이 블록 모양으로 바뀔 뿐이다.

## 2. 돌기 (`core/scripts/jelly_box.gd`, 2026-12-04 2차)

돌기를 그림에 넣으면 9칸으로 늘릴 때 찌그러진다. 그래서 버튼 그림에는 돌기가 없고, 상자가 그릴 때 윗변에 **코드로 원통을 그려** 늘어놓는다(`_draw_studs()`).

- 1차는 `stud.png` 그림을 물들여 붙였는데 납작하고 테가 가늘어서 버튼과 따로 떠 보였다(원더 2026-12-04 "위쪽 블록에 튀어나온 모양이 따로 놀고 있다"). 2차에서 그림을 버리고 코드 원통으로 바꿨다.
- 원통 하나 = 잉크 테(버튼 그림 외곽선과 같은 색 #260c04 · 같은 굵기: 그림 높이 128 기준 5 px × 배율) → 옆면(몸 색 22% 어둡게) → 윗면 타원(몸 색 6% 밝게) → 왼쪽 위 흰 반짝임. **몸 뒤에 먼저 그려** 아랫단이 버튼 윗선에 묻힌다 — 시안 D 처럼 블록에 꽂힌 모양.
- 붙는 것: 여백 표(`BLOCK_MARGINS`)에 5번째 칸(몸 색)이 있는 `btn_*` 그림을 **높이에 맞춰**(`fit_height`) 그릴 때. 즉 버튼·탭·HUD 카드·재화 알약. 판(`glass_panel`)과 타일에는 안 붙는다. **그린 높이 72 px 미만**(판 안의 `랭킹 보기` 같은 작은 버튼)은 점처럼 보여서 달지 않는다(`STUD_MIN_H`).
- 지름 `d` = max(높이 × 0.30, 폭 ÷ 11, 26), 단 높이의 절반·60 px 을 넘지 않는다(줄여 그린 판 안의 넓적한 탭도 돌기가 잘아지지 않게). 윗면 타원 반높이 = d × 0.19, 버튼 윗선 위로 d × 0.30 솟는다. 간격 = d × 1.7 안팎으로 고르게, 양 끝은 버튼 모서리 둥근 곳(여백 × 0.55) 안쪽에서 시작한다. 좁은 버튼(톱니 등)은 폭이 d × 2.4 넘으면 30%·70% 자리에 두 알, 아니면 가운데 한 알.
- 고양이 귀(`ear.png`)를 모드 카드 위 모서리에 달던 것은 뺐다(자리가 어긋나 카드 밖에 조각만 보였다). `stud.png`·`ear.png` 파일도 지웠다.
- 블록 스킨의 흰 판(`glass_panel`)은 노란 테 + 크림 안쪽 + 고양이 귀가 그림에 들어 있다(이것은 그대로).

## 2-1. 내용은 안쪽 면에만 (2026-12-04)

원더 2026-12-04: "버튼 안쪽 영역은 흰 부분에서만 내용이 채워져야 한다", "블록 버튼에도 테두리 안쪽에만 — 전체 검수". 블록 그림은 외곽선 · 옆 테 · **아래 두께(입술)** 가 두꺼워서, 예전 평면 도형 자리에 맞춰 둔 글자·아이콘이 테나 입술 위에 올라앉았다.

- **안쪽 면 표** `UiKit.BLOCK_FACE` — 그림마다 글자가 앉아도 되는 자리를 [왼·위·오·아래] 텍스처 px 로 잰 값: 버튼 `btn_*`·`field_cream` 12·8·12·25(높이 128) · 흰 타일 10·8·10·24 · `tile_yellow` 22·33·22·27 · 동그라미 10·8·10·30 · 판 `glass_panel` 42·69·42·50(위는 귀 포함) · `tabbar_glass` 14·12·14·20.
- `UiKit.skin_face(이름, rect, fit_height, corner, bevel)` — 그 그림을 rect 에 그렸을 때의 안쪽 면(화면 좌표). `JellyBox` 와 같은 배율로 계산한다. 블록 스킨이 아니면 rect 그대로라 PC·젤리 화면은 안 바뀐다.
- **흰 판(카드)은 한 번에**: 흰 카드 자리에 판 그림을 까는 두 곳(`UiKit._jelly_card()` = `round_rect`/`round_rect_outline` 의 흰 큰 상자, `UiKit.card_box()` = 팝업·페이지 카드)이 `UiKit.skin_card()` 를 쓴다. 블록 스킨이면 판 모서리를 30 px 로 고정하고 `JellyBox.outset` 으로 **노란 테·귀·아래 두께를 rect 바깥으로 내민다** — 주어진 rect 가 곧 크림 면이 되므로 카드 안 글자를 화면마다 고치지 않아도 된다. 테가 밖으로 약 왼·오 21 · 위 34 · 아래 25 px 나간다(인게임 계기판 카드는 그래서 화면 가장자리에 걸려 보인다).
- 직접 그리는 블록 위 내용은 `skin_face()` 로 자리를 잡는다:
  - 아래 탭 바(`lobby_tabs.gd._tab_face()`): 아이콘·이름을 꺼진 파란 블록 면 ↔ 켜진 노란 블록 면 사이(지금 탭 정도로 섞음)에. 이름 24→28 px, 아이콘은 남는 높이(면 폭의 62% 이하).
  - 재화 알약(`user_hud.gd._pill_face()/_icon_rect()/_plus_rect()`): 아이콘·흰 숫자 칸·[+] 동그라미를 면 안에, [+]는 면 높이 − 4 크기.
  - Lv 카드(`user_hud.gd._draw_card()`): 아바타(면 높이 − 10)·이름·Lv·경험치 막대를 노란 블록 면 안에.
  - 캐릭터 단계 칸(`title.gd._draw_stage_btn()`): 냥이·`n단계`·자물쇠를 타일 면 안에.
  - 모은 냥이 게이지(`title.gd._draw_char_prog()`): 면이 세 줄엔 낮아 윗줄 `모은 냥이 3/10` + 오른쪽 안내, 아랫줄 막대 두 줄로.
- **돌기 틈**: 돌기는 버튼 윗선 위로 솟아서, 버튼을 위 줄에 바짝 붙이면 위 글자·버튼 입술에 박힌다. 블록 스킨에서만 틈을 더 뒀다 — 부활 창 시간 막대·버튼 사이(`revive_prompt.gd._stud_gap()` 14), 설정 계정 버튼·게임 초기화 앞(`settings_panel.gd` 줄 `"studs": true` → 16), 일시정지 `조작 방식` 버튼(+22), 파츠 구매 확인창 높이(+20), 뽑기 버튼(+12).
- 버튼 글자는 Godot 이 rect 가운데에 둔다 — 면 가운데보다 높이의 약 6% 아래라 그대로 두었다(눈에 띄지 않음).
- 확인 캡처 `art_src/ui_block_20261204/face_fit.png`(전·후). 모바일 캡처의 부활 창·결과창은 다 떠오른 뒤 찍도록 `tests/mobile_shots.gd` `_shot(..., frames)` 를 늘렸다(부활 150 프레임).

## 3. 그림 파일

게임에 쓰는 것: `shared/assets/ui/block/<이름>.png` + `block_margins.txt`. 여백은 `ui_kit.gd`의 `BLOCK_MARGINS`에도 같은 값이 있다(파일을 다시 만들면 둘 다 맞출 것).

| 이름 | 원본 | 크기 (px) | 9칸 여백 왼·위·오·아래 | 돌기 색 |
|---|---|---|---|---|
| btn_green · yellow · pink(주황) · blue · white · gray · red | 같은 이름 | 높이 128 | 46·46·46·51 | #82dc35 · #ffe90f · #ff9109 · #0187ff · #ffffff · #bbbabb · #ff2326 |
| field_cream | btn_yellow | 높이 128 | 46·46·46·51 | (없음) |
| glass_panel | glass_panel | 높이 360 | 61·97·61·61 | |
| tile_pink · blue · green · peach | tile_white (넷 다 같은 흰 타일) | 높이 200 | 44·44·44·48 | |
| tile_yellow | tile_yellow | 높이 200 | 44·60·44·48 | |
| tile_gray | tile_gray | 190×200 | 44·44·44·48 | |
| circle_white · blue · pink(빨강) | 같은 이름 | 약 182×192 | 88~90·96 | |
| tabbar_glass | tabbar_glass | 428×96 | 43·40·43·40 | |
| bar_track / bar_fill | 같은 이름 | 343×48 / 406×48 | 24·20·24·20 | |
| bg_lobby.jpg | bg_lobby | 1080×1920 | — | |

원본: `E:\WonderWheel\Games\CatTris\art_src\ui_block_20261204\raw\` (그림 한눈에 보기 `sheet.jpg`, 시안 대비 `mockup_vs_game.png`, 그 밖의 화면 `more_screens.png`). 다시 만들기: `python tools/block_ui.py` → `--import`. 이 스크립트는 반투명 찌꺼기(알파 < 100)를 지우고, 그림만 남게 자르고, 정한 높이로 줄이고, 버튼 몸 가운데 평균 색(6% 밝게)을 돌기 색으로 찍는다. (원본 `stud.png`·`card_ears.png`는 1차에 쓰고 지금은 안 쓴다 — 생성 기록 보존용)

## 4. 생성 기록 (힉스필드)

| 항목 | 값 |
|---|---|
| 모델 | `gpt_image_2_5`, quality high, 배경 투명(배경 그림만 불투명) |
| 비율 | 버튼 3:2 · 판·타일·동그라미·돌기·귀 카드 1:1 · 탭 바·게이지 21:9 · 배경 9:16 |
| 참조 그림 | D안 시안 결과 id: 뽑기 `fa735461-39b6-4c3c-a371-ef24587948c2`, 플레이 `6f1d401c-c6ce-43ae-a4d2-59a45266050d`, 캐릭터 `686b39c7-20c5-4984-baa9-b789f12769fe` |
| job id | btn_green 6cd71b61 · btn_yellow 125e9b0c · btn_pink 61e4724c · btn_blue 6b7f55db · btn_white cb3c9490 · btn_gray 4d28006c · btn_red b768df12 · glass_panel 919284a6 · tile_white d708a78d · tile_yellow 4b1a84d2 · tile_gray 07578b88 · circle_white f98f0623 · circle_blue bd0a141c · circle_pink a06b89f7 · tabbar_glass 7909639e · bar_track c31d7a4b · bar_fill 2174fd8a · bg_lobby c766f4f2 · stud dec1b534 · card_ears d31568e7 (20장) |
| 쓴 크레딧 | 25 크레딧 (장당 1.25, 잔량 2,277.95 → 2,252.95) |

프롬프트 틀(버튼): "One single empty mobile game UI button asset, no text, no letters, no icons. Glossy toy plastic building-brick style matching the reference image: a chunky &lt;색&gt; plastic brick, rounded rectangle about 2.4:1, smooth flat top face with NO studs, soft white highlight along the top, darker lip along the bottom edge for thickness, uniform thick dark-brown outline (#2c1b17). Front view, centered, flat even middle area so it can be stretched as a nine-patch. Transparent background." 판은 "thick bright YELLOW plastic rim, cream inner plate, two small rounded cat ears on the top corners", 돌기는 "single round white plastic toy-brick stud … neutral white so it can be tinted", 배경은 "light sky-blue plastic toy baseplate seen from above, grid of square plates, a few small studs, no UI".

## 5. 확인

- 캡처(세로): `res://tests/title_menu_shots.tscn -- --mobile`(로비 다섯 탭: shop·chars·play·battle·gacha), `res://tests/mobile_shots.tscn -- --mobile --sizes=1080x2400`(인게임·결과·업적·설정 등). 젤리로 보려면 `--skin=jelly`를 더한다(파일 이름 끝이 `--skin=jelly`).
- 회귀(2026-12-04): `test_flow` PASS, `test_mobile_layout`·`test_touch`·`test_reward_fx -- --mobile` ALL TESTS PASSED.
- Godot 창 테스트는 PowerShell 에서 `Start-Process -Wait` 로 돌려야 끝날 때까지 기다린다(그냥 부르면 바로 돌아와 예전 캡처를 보게 된다).

**아직 시안과 다른 곳**: 뽑기 판의 여러 색 블록 테(지금은 노란 테 하나), 뽑기 종류 탭(일반·선택)이 작다, 스테퍼 색(시안은 파랑·빨강·노랑, 지금은 초록·파랑·빨강), 모드 카드 ▶ 동그라미(시안 노랑, 지금 흰색), 인게임 덱은 파란 판 하나.
