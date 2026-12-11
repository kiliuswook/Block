# UI 블록 스킨 (D안 '장난감 블록', 2026-12-04)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-11 (캐릭터 업그레이드 아이콘 `art_upgrade.png` 추가) |
| 게임 버전 | 0.1.0 |
| 상태 | **지금 쓰는 스킨**(모바일 세로). 2026-12-07 E안 토이([ui_toy.md](ui_toy.md))를 잠깐 적용했다가 같은 날 원더 "UI 아트를 이전 아트(블록컨셉)로 다시, 버튼 위 블록 모양 홈은 제거" 로 되돌렸다 — **버튼 위 돌기는 그리지 않는다**(2절). 토이는 `--skin=toy` 로 보관. 젤리 스킨([ui_jelly.md](ui_jelly.md))은 그대로 보관돼 있고 실행 인자로 바꿔 볼 수 있다. PC 가로는 예전 평면 도형 그대로 |
| 고른 시안 | [ui_style_mockups.md](ui_style_mockups.md)의 D안 (원더 2026-12-04: "젤리는 킵해두고 4번 블록 시안으로 다시") |

원색 플라스틱 블록 장난감 느낌이다: 두꺼운 플라스틱 블록 버튼(2026-12-07부터 위 돌기 없음), 큰 카드 위 두 모서리의 고양이 귀, 노란 테 판, 연하늘 블록 바닥판 배경. 외곽선은 다른 스킨과 같은 진갈색(#2c1b17)이다.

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

## 2. 돌기 (`core/scripts/jelly_box.gd`, 2026-12-04 2차) — **2026-12-07 끔**

> 원더 2026-12-07: "버튼 위에 블록 모양으로 낸 홈 모양은 제거". `ui_kit.gd` 의 `STUD_BUMPS := false` 한 줄로 돌기를 그리지 않는다(다시 켜려면 true). 돌기 때문에 벌려 둔 버튼 사이 틈(아래 '돌기 틈'·3절 표)은 그대로 둔다 — 여유 간격으로 남는다. 아래는 켰을 때의 그리기 규칙 기록이다.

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
  - 아래 탭 바(`lobby_tabs.gd._tab_face()`): 아이콘·이름을 꺼진 파란 블록 면 ↔ 켜진 노란 블록 면 사이(지금 탭 정도로 섞음)에. 면에서 다시 옆 8 · 위 16 · 아래 7 px 들인다(`FACE_PAD`, 2026-12-06 원더 "상하좌우 여백 넉넉히" — 그림이 윗테에, 이름이 아래 두께에 붙어 보였다. 같은 날 "위쪽 여백 더" 로 위 7 → 16, 그만큼 그림이 작아졌다). 이름 24→28 px, 아이콘은 남는 높이(면 폭의 62% 이하).
  - 재화 알약(`user_hud.gd._pill_face()/_icon_rect()/_plus_rect()`): 아이콘·흰 숫자 칸·[+] 동그라미를 면에서 다시 옆 10 · 위 10 · 아래 5 px 들인 자리에(`PILL_PAD`·`PILL_PAD_TOP`), 아이콘·[+]는 그 높이 그대로. 그만큼 알약 높이 78 → 88(`PILL_H`), 폭은 28 더 넓다(2026-12-06 원더 "상하좌우 여백 넉넉히").
  - 설정 톱니(`title_mobile.gd._build_corner_buttons()`): 초록 블록 면 가운데에 둘레 12 px 여백(`GEAR_PAD`)을 두고 (2026-12-06). 예전엔 버튼 18 px 안쪽 고정이라 아래 두께에 걸쳤다.
  - Lv 카드(`user_hud.gd._draw_card()`): 아바타(면 높이 − 10)·이름·Lv·경험치 막대를 노란 블록 면 안에.
  - 캐릭터 단계 칸(`title.gd._draw_stage_btn()`): 냥이·`n단계`·자물쇠를 타일 면 안에.
  - 모은 냥이 게이지(`title.gd._draw_char_prog()`): 면이 세 줄엔 낮아 윗줄 `모은 냥이 3/10` + 오른쪽 안내, 아랫줄 막대 두 줄로.
- **돌기 틈**: 돌기는 버튼 윗선 위로 솟아서, 버튼을 위 줄에 바짝 붙이면 위 글자·버튼 입술에 박힌다. 블록 스킨에서만 틈을 더 뒀다 — 부활 창 시간 막대·버튼 사이(`revive_prompt.gd._stud_gap()` 14), 설정 계정 버튼·게임 초기화 앞(`settings_panel.gd` 줄 `"studs": true` → 16), 일시정지 `조작 방식` 버튼(+22), 파츠 구매 확인창 높이(+20), 뽑기 버튼(+12).
- 버튼 글자는 Godot 이 rect 가운데에 둔다 — 면 가운데보다 높이의 약 6% 아래라 그대로 두었다(눈에 띄지 않음).
- 확인 캡처 `art_src/ui_block_20261204/face_fit.png`(전·후). 모바일 캡처의 부활 창·결과창은 다 떠오른 뒤 찍도록 `tests/mobile_shots.gd` `_shot(..., frames)` 를 늘렸다(부활 150 프레임).

## 2-2. 겹침 정리 · 간격 넓힘 (2026-12-05)

원더 2026-12-05: "버튼과 테두리 박스가 전체적으로 겹치는 부분 개선, 간격을 여유롭게". 블록 판은 테·귀·입술이 rect 바깥으로 **왼·오 21 · 위 34 · 아래 25 px** 나가고(`skin_card` outset), 버튼 돌기는 윗선 위로 약 25~30 px 솟는다. 예전 평면 도형 간격(14~22 px)이 그대로 남은 곳에서 테끼리·테와 돌기가 겹쳤다. 모바일 세로만 바꿨고 PC 가로는 그대로다.

- **`UiKit.card_rim()`** — 흰 카드 테 두께 [왼·위·오·아래] 화면 px (블록 스킨 + 그림 UI 켜짐일 때만, 아니면 0). 카드를 화면 끝·다른 카드 옆에 둘 때 이만큼 더 띄운다.

| 화면 | 겹치던 것 | 바꾼 것 |
|---|---|---|
| 로비 대전 탭 (`battle_lobby.gd`) | `냥이 대전` 제목이 트로피 카드 귀에, `대전 시작` 돌기가 카드 입술에, 안내 카드가 등급 줄에 닿음 | 내용 높이 1500 → 1660: 그림 300 → 280, 제목 기준선 352(`TITLE_Y`), 트로피 카드 400 → 420, 버튼 672 → 752, 안내 카드 860 → 984(높이 400 → 390), 등급 줄 1290 → 1440. 화면이 낮으면 통째로 줄인다. **같은 날 대전 냥이 카드를 넣어 1770**: 그림 170, 제목 236, 대전 냥이 카드 290(높이 260), 트로피 카드 620, 버튼 952, 안내 카드 1184(높이 320), 등급 줄 1560 (카드 사이 간격은 그대로) |
| 대전 판 (`battle_main.gd`) | 위 바 테가 화면 위·옆 끝에 잘림, 미니 판 세 장의 귀·입술이 서로 겹치고 화면 오른쪽 끝에 닿음, 관전 판 테가 미니 판을 덮음 | 위 바를 테 두께만큼 안으로(`_bar_rect()`), 미니 판 폭 250 → 236 · 판 사이 = 아래 테 + 16 + 위 테, 오른쪽 끝 테만큼 띄움. 관전 판도 테 두께만큼 안으로 |
| 대전 결과창 (`battle_result.gd`) | 트로피 칸에 버튼 돌기가 닿음 | 카드 높이 1240 → 1300, 버튼 아래 여백 60 → 50 (칸 ↔ 돌기 약 70 px). 같은 날 대전 냥이 카드 칸(120, 트로피 칸 아래 20)을 넣어 1440 |
| 인게임 계기판 (`main.gd`) | NEXT·기록·큰 숫자 카드의 테가 화면 왼·오·위 끝에서 잘리고, 큰 숫자 카드 입술이 우물 틀을 덮음 | 세로에서는 계기판 카드의 테를 **카드 자리 안에** 그린다(outset 끔, 카드 여백 `HUD_CARD_PAD` 25·24 가 테 자리). strip 배치 줄 높이 196 → 232, 안쪽 글자 자리도 그만큼 내림 |
| 결과창·레벨업 (`death_popup.gd`) | 카드가 화면 폭을 다 써서 테가 화면 밖, 버튼 돌기가 `경험치 +n` 줄에 닿음 | 세로 배율 (화면 − 64) → (화면 − 140) ÷ 850, 버튼 위 틈 6 → 26, 카드 아래 안쪽 여백 30 → 44 |
| 일시정지 (`settings_panel.gd`) | `일시정지` 글자에 버튼 돌기가 닿음, `조작 방식` 버튼 돌기가 윗줄 버튼에 닿음 | 세로: 제목을 40 px 더 위로, `조작 방식` 틈 +18 |
| 플레이 탭 모드 카드 (`title_mobile.gd`) | 아래 카드 돌기가 윗카드 입술에, `랭킹 보기` 띠가 카드 입술에 닿음 | 카드 사이 `MODE_GAP` 22 → 40, 띠 아랫변 여백 `MODE_STRIP_B` 20 → 36 |
| 캐릭터 탭 (`title.gd`) | `대표 캐릭터` 돌기가 소개 글에, 단계 버튼 입술이 `전체 캐릭터` 머리줄에 닿음 | 소개 글 칸 −40, 대표 버튼 10 px 위로, 단계 줄 아래 24 → 46(`CHAR_STAGE_FOOT_V`) |
| 뽑기 탭 (`title.gd`) | 기계 판 귀가 `일반 뽑기·선택 뽑기` 탭에 닿음, 뽑기 버튼 돌기가 스테퍼에 닿음 | 탭 ↔ 판 = 50 + 위 테, 판 배율은 테 자리를 빼고 잰다, 뽑기 버튼 +12 → +30 |
| 업적 (`achievements_panel.gd`) | 줄 카드 입술과 다음 카드 귀가 맞닿음 | `ROW_GAP` 14 → 26 |
| 꾸미기 (`cat_customizer.gd`) | 부위 목록 버튼 돌기가 윗줄 입술에, 구매 확인창 버튼 돌기가 `가진 골드` 줄에 닿음 | 세로 줄 간격 `ROW_GAP_V` 30, 확인창 높이 +40(가로 +20 그대로) |

- 전후 캡처: `.tmp_shots/overlap/ba/`(화면별 전·후 나란히), 원본 `.tmp_shots/overlap/before|after/`. `tests/mobile_shots.tscn`·`battle_shots.tscn` 을 `--sizes=1080x1920,1080x2400` 로 찍은 것.
- 남겨 둔 것: 대전 매칭 카드(화면 양옆 40 px 남음), 인게임 side 배치의 NEXT·기록 카드는 화면 끝에서 5 px 안쪽(우물 폭을 줄이지 않으려고 자리는 그대로, 테만 안으로).

## 2-3. 카드 안쪽 여백 · 고른 카드 테 · 카드 칸 나누기 (2026-12-05 2차)

원더 2026-12-05 2차: "고양이 귀 노란 테 위쪽 안 여백이 좁다(NEXT 가 테에 닿음)", "대전 탭 등급 줄이 올라간 탭 돌기에 겹친다", "고른 캐릭터 카드는 블록처럼 두꺼운 테", "상점 카드가 겹치고 넘치고 절 제목을 덮는다". 모바일 세로만 바꿨고 PC 가로는 그대로다(아래 값은 전부 블록 스킨 + 그림 UI 켜짐에서만 붙는다 — 그림 UI 는 모바일 전용).

**값 (전 → 후, 화면 px)**

| 항목 | 전 | 후 | 어디 |
|---|---|---|---|
| 흰 카드 테 = 카드 둘레 바깥 자리 [왼·위·오·아래] | 21 · 34 · 21 · 25 | **29 · 49 · 29 · 30** | `UiKit.CARD_AIR` [16, 30, 16, 12](텍스처 px)를 블록 면 `BLOCK_FACE` 에 더함 → `_card_outset()`, `skin_card()`·`card_rim()` 이 같이 쓴다. 테 안쪽(크림 면 ↔ 노란 테) 틈이 위 15 · 옆 8 · 아래 6 px 늘었다 |
| 인게임 계기판 카드 위 여백 (테를 카드 안에 그림) | 24 | **46** (`HUD_P_AIR` 22 더함) | `main.gd._group_rect()` — 카드 자리는 그대로 두고 글자·NEXT 판·피버 게이지·기록 열을 22 내림 |
| strip 배치(긴 폰) 위 줄 높이 | 232 | **248** | `HUD_P_STRIP_H`, 안쪽 글자 16 내림 |
| 로비 탭 바 위로 솟는 고른 탭 + 돌기 | (자리 안 둠) | **34** | `lobby_tabs.gd` `RISE` — 탭 페이지 아래 끝은 `_page_bottom()` = 탭 바 윗선 − 34 (상점·대전·뽑기·캐릭터) |
| 카드 여러 장 한 줄 | 칸을 나눈 그대로 (테끼리 겹침) | 칸마다 테만큼 안으로, 칸 사이 `CARD_GAP` 14 | `UiKit.card_cells(area, n, gap)` · 한 줄 높이 `card_row_h(face_h)` = 면 + 위·아래 테 |
| 팝업(`_make_overlay`) 세로 배율 | 화면 폭 − 40 | 테까지 넣어 (폭 − 40) ÷ (카드 + 왼·오 테), 높이도 같이 | `title.gd` — 랭킹·대표 설정·해금·부활 팝업 테가 화면 끝에서 잘리던 것 |

**고른 카드 테** — `UiKit.select_rim_begin(ci, size, radius)` / `select_rim_end(ci)`: 칸 둘레에 잉크 외곽선 → 진한 파랑 `SELECT_DEEP` #1f6fc4 → 파랑 `SELECT_COL` #2f9bff 띠(두께 t = 칸 폭 × 0.045, 6~11 px, 아래는 t × 0.8 더)를 그리고, 카드 그림은 그 안쪽으로 줄여 그리도록 변환을 건다. 캐릭터 격자 카드(`title_mobile.gd._draw_tile`)와 1~4단계 카드(`title.gd._draw_stage_btn` — 고른 단계는 노란 바탕 대신 복숭아/회색 + 파란 테) 공용. 예전 가는 파란 선은 없앴다.

**카드 표시와 자동 검사** — 블록 테를 두르는 카드 Control 은 `UiKit.mark_card(c)`(메타 `ui_card`)로 표시한다. `tests/test_mobile_layout.tscn` 의 `_check_cards()` 가 같은 부모 안의 표시된 카드끼리 **테까지 넣어** 겹치지 않는지, 부모 폭 안에 있는지 본다(지금 표시한 곳: 상점 캔 팩·골드 교환 카드). 검사 화면 크기에 1080×1620(짧은 비율)을 더했다.

| 화면 | 문제 | 고침 |
|---|---|---|
| 인게임 계기판 (세로 side · strip) | `NEXT`·`LEVEL`·`TOP SCORE` 글자가 고양이 귀 테에 닿음 | 위 표 `HUD_P_AIR` · strip 높이 |
| 로비 대전 탭 | 등급 줄 카드가 올라간 `대전` 탭 돌기에 덮임 | `RISE` 만큼 페이지 아래 끝을 올림 |
| 상점 | 캔 팩 두 줄·골드 카드의 테끼리 겹치고 오른쪽 끝을 넘고 `통조림 캔`·`골드 교환` 절 제목을 덮음 | `card_cells`·`card_row_h`, 바깥 카드도 테만큼 안으로 |
| 캐릭터 탭 | 본문 카드 테를 rect 안에 그려(위 50 · 옆 30) 내용이 테에 붙고, 왼·오·위 여백이 서로 다름 | 세로 블록 스킨이면 `skin_card`(테 바깥) + 본문 자리를 `card_rim` 만큼 줄임, 격자 좌우 여백을 같게(`CHAR_RIGHT_PAD + 16`) |
| 대전 매칭 | `취소` 돌기가 아래 자리 카드에 닿음, 냥이가 작음 | 카드 높이 1000 → 1080, 버튼 아래 150, 얼굴 원 76 → 88 · 냥이 70 → 100 |
| 대전 결과 | 순위 줄·대전 냥이 칸 냥이가 작음 | 원 44 → 54 · 냥이 40 → 62, 대전 냥이 칸 46 → 54 · 42 → 62 |
| 팝업 | 랭킹 등 팝업 테가 화면 끝에 잘림 | 위 표 팝업 배율 |

- 전후 시트: `.tmp_shots/ui_audit2/sheet_00_shop.png` ~ `sheet_06_gacha.png`(1080×1920 · 2400 · 1620), `.tmp_shots/frame_pad/frame_pad_1920.png`·`_2400.png`(+ `_zoom` = 계기판 확대). 원본 `ui_audit2/before|after/{mobile,battle}/`.
- 남은 것: 판 안에서 숨긴 조작 버튼(턴 규칙에서 꺼진 `MovePad`·`JumpButton`)은 자리를 다시 잡지 않아 `test_mobile_layout` 의 "in deck" 검사가 긴 화면(2160 이상)에서 걸린다 — 이번 작업 전부터 있던 것이고 조작 담당 쪽 일이라 그대로 뒀다.

## 2-4. 화면 전체 자동 점검 · 3차 정리 (2026-12-05 3차)

원더 2026-12-05: "UI 사이즈 개선 — 비슷한 문제들이 너무 많아, 전체적으로 확인 필요". 화면을 하나씩 눈으로 보는 대신 **그린 상자·글자를 기록해서 겹침을 자동으로 찾는 도구**를 만들고, 모바일 세로 전 화면을 세 크기(1080×1920 · 2400 · 1620)로 찍어 걸린 것을 고쳤다. PC 가로는 그대로다(검사·수정 모두 세로 블록 스킨에서만 붙는다).

**점검 도구 `tests/ui_audit.gd`** — `mobile_shots`·`battle_shots` 에 `--audit` 를 붙이면 화면마다 찍은 뒤 검사한다.
- 기록: `JellyBox.audit_on` 이면 블록 판·버튼·카드를 그릴 때 `{그린 노드, 테 바깥(돌기 포함), 안쪽 면, 종류 card/btn/panel, 이름}` 을 남기고(`jelly_box.gd`, 안쪽 면은 `UiKit.BLOCK_FACE` 값 → `face_px`), `UiKit.text()`·`center_text()`·`center_text_outlined()` 가 글자 상자를 남긴다(`UiKit._audit_text`).
- 판정(화면 좌표): ① 판↔판 — 큰 판(200×150 이상)과 다른 판이 겹침 ② 판↔테 — 다른 판이 큰 판의 테(안쪽 면 밖 띠)에 걸침 ③ 글자↔테 — 글자가 판의 테를 밟음 ④ 화면 밖 — 판이 화면 끝에서 잘림. 딤(반투명 막, `ui_dim` 메타·검은 ColorRect 등) 뒤에 있는 것과 `clip_contents` 로 잘린 부분은 뺀다. 위 고정 바(`user_hud`)·탭 바(`lobby_tabs`·`lobby_head`)는 일부러 겹치는 자리라 뺀다. `draw_set_transform` 으로 줄여 그리는 화면(결과창·매칭·대전 HUD 등 `LOCAL_ONLY`)은 같은 노드 안끼리만 비교한다.
- 결과: `<out>/audit_<크기>.txt`(화면마다 건수와 줄), `<화면>@<크기>_audit.png`(빨강 판↔판 · 주황 판↔테 · 자홍 글자↔테 · 파랑 화면 밖 표시).
- 실행: `godot --path . res://tests/mobile_shots.tscn -- --mobile --sizes=1080x1920,1080x2400,1080x1620 --audit --out=<폴더>`(battle_shots 도 같다, `--only=이름,…` 로 일부만). 상점 화면은 `shop0`·`shop1`·`shop2`(맨 위·가운데·맨 아래로 굴린 것)로 새로 찍는다.

**건수 (세 크기 합)**: 모바일 150 → **36**, 대전 57 → **3**. 남은 줄은 대부분 연출 중간(업적 받기 팝업이 튀어나오는 중 · 대전 카운트다운 숫자)과 펼친 목록(설정 `조작 방식` 목록이 아래 줄을 덮음 — 목록이라 정상)이다.

| 화면 | 문제 | 고침 |
|---|---|---|
| 모드 고르기(세로) | 카드 테(위 49 · 아래 30)를 자리에 넣지 않아 첫 카드 테가 `뒤로가기`에, 두 카드 테끼리 닿음 | `title.gd._build_mode_select()` — `card_rim()` 만큼 위를 띄우고 카드 사이 = 30 + 위·아래 테, 카드 높이·폭도 테를 빼고 계산 |
| 뽑기 | 판 아래 테(안쪽에 그림)를 뽑기 버튼 돌기가 밟음 | 세로 블록 스킨이면 판을 `skin_card`(테 바깥)로 그림 — 자리는 이미 `card_rim` 만큼 비워 둠 |
| 인게임 계기판 큰 숫자(`30층`·LEVEL `5`) | 글자 아랫선이 카드 아래 테에 닿음 | `main.gd` `HUD_P_AIR_B` 10 — 세로 카드 아래 여백을 10 더하고 side 배치 큰 숫자 자리를 6 올림(76 → 70, 높이 90 → 86) |
| 인게임 `+n`(층 오를 때) | 숫자가 길면(130층) `+130` 이 카드 오른쪽 테 밖으로 나감 | `_spawn_floor_popup()` — 라벨 오른쪽 끝 − 30 안으로 당기고 숫자 오른쪽 위로 올림. 그 자리가 `HEIGHT` 제목과 겹치면(긴 폰 strip) 제목 줄 오른쪽에 24 크기로 |
| 대전 로비·매칭·결과 | 등급 메달이 코드 그림 | 등급 그림 A안(`docs/systems/battle.md` 4.1절) |

- 전후 시트: `.tmp_shots/ui_audit3/sheet_01_mode_select.png` · `sheet_02_gacha.png` · `sheet_03_ingame_hud.png` · `sheet_04_shop.png` · `sheet_05_battle.png`. 원본 `ui_audit3/before/`(고치기 전) · `after*/`(고친 뒤, `after` = 전체, `after2`·`after3` = 다시 찍은 화면).
- 남은 것(작음): 1080×1620 캐릭터 탭에서 고른 냥이 칸의 진행 막대가 노란 카드 아래 테에 조금 걸림 · 모드 고르기 두 카드 사이가 테 + 30 으로 빠듯함 · `test_mobile_layout` 의 "in deck"(2-3절 남은 것, 긴 화면 2160 이상 — 턴 규칙에서 숨긴 조작 버튼이 자리를 다시 잡지 않음) 그대로.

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

## 4-1. 코드 도형 → 그림 아이콘 (2026-12-06)

원더 2026-12-06: "코드에서 직접 그리고 있는 것들 정말 간단한 것을 제외하고 아트 리소스를 생성해서 사용해줘. 전반적으로 퀄리티가 떨어져 보이거든". 모바일(그림 UI, `UiKit.jelly_on()`)에서만 그림을 쓰고, 그림이 없거나 PC 면 예전 도형 그대로다.

| 그림 (`shared/assets/ui/`) | 쓰는 곳 | 예전 도형 |
|---|---|---|
| `art_block.png`(128, 흰 블록 — 블록 색으로 물들임) + `art_block_hi.png`(흰 윗빛 층, 물들이지 않음) | 우물 블록 칸 전부·대전 상대 미니 판(`EscapeBoard.paint_block`), NEXT 칸·줄 게이지(`UiKit.block`) — 공통 `UiKit.art_block()`. 그림 면이 230 이라 색을 1.1배 밝혀 곱한다 | 둥근 네모 + 진한 테 + 흰 반투명 띠 |
| `art_bedrock.png`(128) | 피버 암반 (`EscapeBoard._draw_bedrock`) | 회청 블록 + 줄눈 + 리벳 |
| `art_jump` · `art_rotate` · `art_drop` (256) | 조작 버튼 아이콘 (`touch_button._draw_icon`, 누를 때 솟기·내리꽂기·한 바퀴 흉내는 그대로) | 다각형 화살표 |
| `art_check` | 체크 뱃지 (`UiKit.check_badge`, 업적 완료·캐릭터 카드) | 검은 원 + 흰 선 |
| `art_lock` | 자물쇠 (`UiKit.lock_icon`) | 둥근 네모 + 호 |
| `art_pencil` | 닉네임 바꾸기 연필 (`user_hud._draw_pencil`) | 다각형 연필 |
| `art_play` | 모드 카드 ▶ 단추 (`title_mobile._draw_mode_face`) | 흰 동그라미 + 삼각형 |
| `art_crown` · `art_sparkle` | 상점 VIP 카드 왕관·반짝이 (`shop_page._crown/_spark`) | 다각형 |
| `art_trophy` | 인게임 TOP SCORE 트로피 (`main._draw_trophy`) | 호·다각형 컵 |
| (있던 그림) `star_big.png` | 캐릭터 카드 단계 별 중 채운 별 (`title_mobile._draw_star`) | 다각형 별 |
| (있던 그림) `bar_track`·`bar_fill` | 업적 진행 막대, 대전 냥이·트로피 막대 — 새 `UiKit.progress_bar()` | 둥근 네모 두 겹 |

남겨 둔 것(정말 간단한 것): 알림 빨간 점, 꺾쇠, [+] 십자, 종이 조각, 빛살·링 연출, 글자 테, 순위 줄 바탕 같은 판 도형.

생성: 힉스필드 `gpt_image_2_5` · 1:1 · medium, 아이콘은 탭 아이콘과 같은 냥이 참고 그림(media c1b617a3-…) + 같은 꼬리 프롬프트(납작한 색 · 굵은 검은 테), 블록·암반은 참고 없이. 14장(블록 1차는 가운데가 투명·얼룩이라 다시 뽑음), **9.5 크레딧**(1659.41 → 1649.91). 원본·job id·프롬프트: `E:\WonderWheel\Games\CatTris\art_src\ui_icons_hf_20261206\prompts.md`, 다시 만들기 `python make.py <dev>/shared/assets/ui` 뒤 `--import`.

### 무한 폭탄 그림 (2026-12-08)

| 파일 | 쓰는 곳 |
|---|---|
| `art_bomb.png`(192) | 무한 폭탄 — 떨어지는 것·앉은 것·경고 띠 위 아이콘 (`EscapeBoard._paint_bomb`, 뒤에 옅은 빛 동그라미를 깔아 남색 우물에서도 보이게) |
| `art_boom.png`(256) | 폭발 연출 — 3×3 자리에서 커지며 옅어진다 (`EscapeBoard._draw_booms`) |

냥이 귀 두 개가 달린 남색 폭탄 + 갈색 도화선 + 노란 불꽃, 폭발은 노랑·주황·빨강 별꼴 터짐 + 회색 연기 + 작은 블록 조각. 힉스필드 `gpt_image_2_5` · 1:1 · medium · 같은 냥이 참고 그림(media c1b617a3-…) + 같은 꼬리 프롬프트, 3장(폭탄 두 시안 중 A 를 씀), **1.5 크레딧**(888.85 → 887.35). 원본·job id·프롬프트: `E:\WonderWheel\Games\CatTris\art_src\bomb_hf_20261208\prompts.md`, 다시 만들기 `python make.py <dev>/shared/assets/ui` 뒤 `--import` → `tools/image_budget.py` → `--import`.

### 멀티 탭 설명 아이콘 (2026-12-09)

| 파일 | 쓰는 곳 |
|---|---|
| `art_info.png`(256) | 멀티 탭 모드 카드 왼쪽 위 ? 버튼 → 모드 설명 팝업 (`multi_lobby.gd` `_icon_btn`). 오른쪽 위 보상 버튼은 원래 있던 `gift.png` |

고양이 귀 달린 파란 둥근 배지 + 흰 물음표. 힉스필드 `gpt_image_2_5` · 1:1 · medium · 같은 냥이 참고 그림(media c1b617a3-…) + 같은 꼬리 프롬프트, 2장(책 시안은 안 씀), **1크레딧**. 원본·job id·프롬프트: `E:\WonderWheel\Games\CatTris\art_src\info_icon_hf_20261209\prompts.md`, 다시 만들기 `python make.py <dev>/shared/assets/ui` 뒤 `--import`. 기록은 [lobby.md](../systems/lobby.md) 10절에도.

### 캐릭터 업그레이드 아이콘 (2026-12-11)

| 파일 | 쓰는 곳 |
|---|---|
| `art_upgrade.png`(256) | 캐릭터 정보 창 `업그레이드` 버튼 · 업그레이드 기다리는 카드의 게이지 왼쪽 끝 · 대표 캐릭터 줄 오른쪽 (`title_mobile.gd`) |

고양이 귀 달린 초록 둥근 배지 + 흰 위 화살표. 힉스필드 `gpt_image_2_5` · 1:1 · medium · 같은 냥이 참고 그림(media c1b617a3-…) + 같은 꼬리 프롬프트, 2장(검은 발바닥 시안 B 는 안 씀), **1크레딧**(579.86 → 578.86). 원본·job id·프롬프트: `E:\WonderWheel\Games\CatTris\art_src\upgrade_icon_hf_20261211\prompts.md`, 다시 만들기 `python make.py <dev>/shared/assets/ui` 뒤 `--import` → `tools/image_budget.py` → `--import`. 기록은 [character_select.md](../systems/character_select.md)에도.

## 5. 확인

- 캡처(세로): `res://tests/title_menu_shots.tscn -- --mobile`(로비 다섯 탭: shop·chars·play·battle·gacha), `res://tests/mobile_shots.tscn -- --mobile --sizes=1080x2400`(인게임·결과·업적·설정 등). 젤리로 보려면 `--skin=jelly`를 더한다(파일 이름 끝이 `--skin=jelly`).
- 회귀(2026-12-04): `test_flow` PASS, `test_mobile_layout`·`test_touch`·`test_reward_fx -- --mobile` ALL TESTS PASSED.
- Godot 창 테스트는 PowerShell 에서 `Start-Process -Wait` 로 돌려야 끝날 때까지 기다린다(그냥 부르면 바로 돌아와 예전 캡처를 보게 된다).

**아직 시안과 다른 곳**: 뽑기 판의 여러 색 블록 테(지금은 노란 테 하나), 뽑기 종류 탭(일반·선택)이 작다, 스테퍼 색(시안은 파랑·빨강·노랑, 지금은 초록·파랑·빨강), 모드 카드 ▶ 동그라미(시안 노랑, 지금 흰색), 인게임 덱은 파란 판 하나.
