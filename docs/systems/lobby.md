# 모바일 로비 (탭 + 좌우 넘기기)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-13 (UI·아트 개선안 적용 — 탭 아이콘 다섯 장·로비 배경 새 그림, 플레이 탭 세로 배치 개편: [../art/ui_renewal_20261213.md](../art/ui_renewal_20261213.md)) · 2026-12-12 (**가운데 탭 이름 `멀티` → `플레이`** — 싱글 무한모드가 함께 있어서, 원더. 팝업 제목도 `서바이벌 보상`·`서바이벌 순위` · 원더 "하단메뉴에 '뽑기' 탭을 추가하고 캐릭터, 장비 뽑기를 합쳐줘" — 아래 탭 5개 `상점 · 뽑기 · 플레이 · 캐릭터 · 장비`, 갈래 줄 없앰, 12절 · 서바이벌 카드를 낮추고 그 아래 `싱글 무한모드` 카드, 10절) · 2026-12-10 (4차: 원더 "아이템 명칭은 장비로 변경" — 아래 탭 `장비`, 갈래 `[장비 관리 \| 장비 뽑기]`, 7절 · 3차: 플레이 탭 보상 버튼 하나 — 원더 "대전, 협동모드는 랭킹과 보상이 같아. 보상버튼을 하나로 합쳐줘", 10절 · 2차: 원더 "재화버튼은 가장 상단에 고정, + 버튼 제거, 설정은 하단탭 오른쪽 끝" — 코인·캔 알약은 프로필 카드와 같은 맨 윗줄, [+] 없음, 톱니는 아래 탭 바 오른쪽 끝, 1절 · 협동 시작 = 매칭) · 2026-12-09 (3차: 협동 카드 선물 아이콘도 대전과 같은 `서바이벌 보상` 팝업 · 아래 탭 = 상점 · 멀티 · 캐릭터 · 아이템 — 2차 원더 "멀티 플레이에 대전/협동을 탭으로 나누지 말고 하나로 합쳐줘": 플레이 탭은 갈래 줄 없는 한 화면, 모드 카드 두 장 + 설명·보상 아이콘 팝업, 순위 하나(트로피), 10·11·12절) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일 세로 타이틀만 (`mobile/ui/title_mobile.gd`). PC·가로(태블릿 웹)는 예전 메뉴 그대로 |
| 코드 | `mobile/ui/title_mobile.gd`(조립·흐름) · `mobile/ui/lobby_pager.gd`(넘기기) · `mobile/ui/lobby_tabs.gd`(탭 바) · `mobile/ui/multi_lobby.gd`(플레이 탭 한 화면 — 대전·협동 카드, 10절) · `mobile/ui/multi_mode_info.gd`(모드 설명 팝업) · `mobile/battle/battle_reward_info.gd`(멀티 보상 팝업 — 대전·협동 같은 보상) · `mobile/battle/battle_rank_view.gd`(서바이벌 순위 팝업) · `mobile/ui/weapon_panel.gd`(장비 탭, [weapons.md](weapons.md)) · `core/scripts/drag_scroll.gd`(`yield_horizontal`) · `mobile/ui/shop_page.gd`(`lobby_top`/`lobby_bottom`) |

2026-12-03 원더 지시: 모바일 대전 게임에서 흔한 로비 구조(위 프로필·재화 고정, 아래 페이지 탭, 좌우로 밀어서 페이지 이동)를 그대로 쓴다. 구조와 조작만 따르고 그림·아이콘은 캣트리스 UI 키트와 기존 에셋을 쓴다.

## 1. 화면 구조

```
┌──────────────────────────────┐
│ 위 고정 바 (안전 여백 + 176)  │ 프로필 카드(누르면 내 프로필) · 코인·캔 알약 (한 줄)
├──────────────────────────────┤
│                              │
│  페이지 5장이 가로로 나란히     │ 상점 | 뽑기 | 플레이(서바이벌·싱글) | 캐릭터 | 장비
│  (지금 보는 1장 + 넘기는 중 2장) │
│                              │
├──────────────────────────────┤
│ 아래 탭 바 (176 + 안전 여백)   │ 그림 + 이름, 지금 탭은 넓고 노란 판 위로 솟는다 · 오른쪽 끝 설정 톱니
└──────────────────────────────┘
```

**위 바 = 한 줄 (2026-12-10 원더 2차 "재화버튼은 가장 상단에 고정되어야해 / 재화의 + 버튼 제거해서 공간확보 / 설정은 하단탭 오른쪽 끝으로 이동해줘")**: 같은 날 1차에서 코인·캔 알약을 톱니 아래 둘째 줄로 내리고 바를 늘렸는데, 원더가 맨 윗줄 고정을 원했다. 그래서 ① 알약의 `[+]` 를 없앴고(`UserHud.SHOW_PLUS = false` — 알약이 [+] 몫 50씩 좁아진다, 인게임 결과창 지갑도 같다) ② 설정 톱니를 위 바에서 **아래 탭 바 오른쪽 끝**으로 옮겼다(`lobby_tabs.end_w` = 톱니 96 + 24 를 비우고 다섯 탭은 나머지 폭을 나눈다, 톱니는 넘기는 페이지가 아니라 누르면 설정이 열린다). 그러면 폭 900 로비에서도 프로필 카드와 알약이 **한 줄**에 서고 알약 오른쪽 끝이 화면 끝 24 에 붙는다. 그래도 안 들어가는 아주 좁은 화면만 예전처럼 알약이 둘째 줄로 내려가고 바가 그만큼 길어진다(`UserHud.row2_bottom()` → `title_mobile._lobby_top()`). PC용 Google Play Games 가로 로비(왼쪽 레일)는 톱니를 위 바 오른쪽 끝에 그대로 둔다.

| 탭 | 번호 | 내용 | 그림 (탭 아이콘) | 알림 점 |
|---|---|---|---|---|
| 상점 | 0 | 상점 페이지(`shop_page.gd`) — 제목·뒤로가기 없이 위 바 아래 14 ~ 탭 바 위 24 | 빨간 쇼핑백에서 크림 냥이가 내다봄 (`tab_shop.png`) | 오늘 무료 캔을 아직 안 받았다 (`Bm.offered(DAILY_CAN)`) |
| 뽑기 | 1 | 위 바 아래 열 탭 한 줄 **[캐릭터 뽑기 \| 선택 뽑기 \| 장비 뽑기]** + 고른 뽑기 카드 한 장 — 12절, [gacha.md](gacha.md) | 빨간 냥이 뽑기 기계 (`tab_gacha.png`) | 지금 무료 뽑기를 할 수 있다 (`Bm.free_gacha_ready()`) |
| 플레이 | 2 | 갈래 없는 한 화면 — 트로피 · 이번 주 보상 냥이 · 모드 카드 (10절) | 트로피를 사이에 두고 마주 본 치즈·까망 냥이 (`tab_battle.png`) | 없음 |
| 캐릭터 | 3 | 캐릭터 화면만 (대표 캐릭터 줄 · 보유/못 만난 냥이 · 정보 팝업 · 업그레이드, [character_select.md](character_select.md)) | 치즈 냥이 + 뒤에 크림·까망 (`tab_chars.png`) | 업그레이드할 냥이가 있다 (`GameState.upgradable_cats()`) |
| 장비 (예전 아이템) | 4 | 장비 화면만 (장착 장비 줄 · 보유/못 얻은 장비 · 정보 팝업 · 업그레이드, [weapons.md](weapons.md) 7절) | 발바닥 무기들이 든 빨간 보물 상자 (`tab_items.png`) | 업그레이드할 장비가 있다 (`GameState.upgradable_weapons()`) |

알림 점은 탭 면의 오른쪽 위 구석에 찍는다(2026-12-12 — 다섯 탭이라 그림이 작아져 그림 위에 찍으면 덮었다).

- **처음 탭 = 플레이**(`TAB_HOME`). 스플래시를 넘기면 플레이 탭. **판을 마치고 돌아오면 그 판의 갈래** — 대전 판 → 플레이 탭 대전 갈래(`battle_main` 이 `set_return_kind("battle")`), 협동 판 → 플레이 탭 협동 갈래(`_start_coop()` 이 `set_return_kind("coop")` → `return_play_sub`). 판 중 저장(이어하기)도 갈래를 담는다(`play_sub`). 2026-12-09 플레이 탭을 없애며 대전을 첫 탭으로 정했다(Claude 제안, 원더 확인 전).
- **앱을 켜면 인트로 영상(30초, 터치로 건너뛰기) → 스플래시** (2026-12-06, [intro.md](intro.md) 0절). 영상도 앱을 켤 때 한 번뿐이다.
- **스플래시(로고 · Press to play)는 앱을 켜고 처음 한 번만.** 판을 마치고 타이틀로 돌아오면(결과 창 `타이틀로` · 일시정지 `타이틀로` · Esc) 스플래시 없이 곧바로 로비(그 판의 탭)가 뜬다(2026-12-03 원더 "게임이 종료되면 메인 화면으로 돌아오게"). `title_mobile.gd`의 `static var _splash_seen` — 씬이 다시 열려도 앱이 켜져 있는 동안 남는다. 예전에는 돌아올 때마다 스플래시가 다시 떠서 한 번 더 눌러야 로비였다. 결과 창 `다시 하기`는 그대로 타이틀을 거치지 않고 같은 모드를 바로 다시 시작한다.
- 위 바: 파란 띠(`#2f86bd`, 아래 16은 `#256f9f`, 맨 아래 잉크 5)를 깔고 그 위에 상단 유저 HUD(제 층 5)가 프로필·재화를 그린다. 재화 알약은 화면 오른쪽 끝(24)까지 — 톱니는 아래 탭 바로 갔다(2026-12-10, 가로 레일 로비만 `reserve_right`로 톱니 자리를 비운다). **모든 탭에서 같은 자리.**
- **재화 표시 갱신 (2026-12-07)**: 골드·캔·경험치가 바뀌면 `GameState.wallet_changed`가 프레임 끝에 한 번 나가고(`notify_wallet()` — `add_currency`·`spend_gold`·`add_cans`·`spend_cans`·`save_game`·`load_game`이 부른다), 유저 HUD(`user_hud.gd`)와 충전 팝업 잔액(`charge_popup.gd`)이 그걸 듣고 스스로 다시 그린다. 그래서 업적·뽑기·상점·광고·대전 보상 등 **어느 경로든 따로 `refresh()`를 부르지 않아도** 숫자가 바로 바뀐다(예전엔 경로마다 `_refresh_currency()`를 불러야 했고, 업적 `받기`·`모두 받기`가 빠져 있었다). 결과 화면 연출 중 `hold()`로 붙든 표시값은 그대로 지킨다. 점검: `res://tests/achv_wallet_shots.tscn -- --mobile --sizes=1080x2400`(받기 전·후 캡처, `PASS`).
- 탭 바: 높이 176 + 아래 안전 여백. 지금 탭 폭 1.45배, 노란 판이 16 솟고, 그림 86 → 112, 이름 26 → 32. 강조(폭·판)는 페이지 위치를 따라 연속으로 움직여 **넘기는 동안 손가락을 따라간다**. 탭 사이에 옅은 세로 줄.
- 페이지 본문은 위 바 아래(`PAGE_HEAD_H` 188 + 안전 여백 + 2)에서 시작해 탭 바 위에서 끝난다 — 캐릭터 본문은 `_char_body_rect()`가 탭 바만큼 줄이고, 뽑기는 짓는 동안 아래 여백에 탭 바 높이를 더한다(`_build_gacha`). 모드 선택 페이지는 예전 자리 그대로(`_core_drop`).
- 토스트는 탭 바 위로 올렸다.

**고른 탭이 솟는 자리 (2026-12-05 2차)**: 고른 탭 판과 돌기는 탭 바 윗선 위로 약 27 px 솟는다. 탭 페이지(상점·캐릭터·대전·뽑기)의 아래 끝은 탭 바 윗선이 아니라 `LOBBY_TABS.RISE`(34)만큼 위(`title_mobile.gd._page_bottom()`)에서 멈춘다 — 대전 탭 등급 줄이 솟은 탭에 덮였다.

## 2. 넘기기 (`lobby_pager.gd`)

| 규칙 | 값 |
|---|---|
| 방향 판정 | 누른 뒤 처음 **12px** 움직인 축. 가로일 때만 넘긴다. 세로면 그 누름은 끝까지 목록 스크롤(`DragScroll`) 몫 |
| 목록 쪽 | `DragScroll.yield_horizontal = true` — 처음 8px 움직임이 가로 쪽이면 목록을 끌지 않고 놓아준다 |
| 따라오기 | 손가락만큼 띠가 움직인다. 양 끝(상점 왼쪽 · 장비 오른쪽)에서 더 끌면 0.3배만 따라온다 |
| 놓으면 | 가까운 페이지로 붙는다(0.24초, cubic ease-out). **650px/s** 넘게 튕기면 그 방향 이웃 페이지로. 놓기 전 0.12초 멈췄으면 튕김이 아니다 |
| 누른 버튼 | 넘기기가 시작되면 손가락 아래 버튼은 신호를 막아 눌린 것으로 치지 않는다 |
| 가로 요소 | 슬라이더·가로 스크롤바 위에서 시작한 누름은 넘기지 않는다 |
| 시작 자리 | 위 바·탭 바 위에서 시작한 누름은 넘기지 않는다(`swipe_rect` = 두 바 사이) |
| 멈춤 | 설정·업적·모드 선택·팝업(`_overlays`)·DEV 패널·리플레이가 떠 있으면 넘기지 않는다(`_covering_page()`) |
| 탭 누르기 | 그 페이지로 미끄러진다(0.24초). 클릭 소리 |
| 성능 | 화면에 걸치지 않은 페이지 슬롯은 숨긴다 → 그리기·흐르는 배경이 돌지 않는다. 설정·업적·모드 선택이 화면을 덮으면 로비 전체를 숨긴다 |

페이지에 들어설 때(넘기기 시작 = `page_changed`) 그 페이지를 다시 그린다: 상점 `open()`(맨 위로), 멀티는 보이는 갈래만 — 대전 갈래는 주간 보상·트로피, 협동 갈래는 협동 주간 보상(`claim_coop_rewards`)·이번 주 순위·서버 트로피를 다시 받고(`_refresh_play_sub()`). 갈래를 바꿀 때도 같다, 캐릭터는 대표 냥이를 펼치고, 뽑기는 `_refresh_gacha()`, 장비는 장비 카드(`weapon_panel.refresh()`).

## 3. 흐름 연결 (예전 "페이지 열기"가 탭 이동으로)

| 예전 | 로비 |
|---|---|
| 무대 냥이 누르기 → 캐릭터 페이지 열기 | 무대 냥이는 없어졌다(2026-12-09). `_open_chars()` = 캐릭터 탭 |
| 재화 [+] → 상점 페이지 | **없앴다**(2026-12-10 원더 "+ 버튼 제거") — 상점은 아래 탭 `상점` |
| 뽑기 열기 / 해금 팝업의 "캐릭터 선택으로" | 뽑기 탭(`_open_gacha()` → `TAB_GACHA`) / 캐릭터 탭 |
| 페이지의 `뒤로가기` | 없음 — 탭 페이지는 닫히지 않는다 |
| 오른쪽 위 톱니 | 아래 탭 바 오른쪽 끝(2026-12-10 원더). 설정은 전체 화면 페이지라 그동안 두 바가 숨는다 |
| 업적 | 플레이 탭 갈래 줄 아래 왼쪽 알약(두 갈래 모두) → 전체 화면 업적 페이지(뒤로가기 있음, 두 바 숨김) |
| 무기 | 예전 플레이 탭 `무기` 알약 → 덮는 무기 화면. 2026-12-09부터 `아이템` 탭 |
| 플레이 | 플레이 탭 대전 갈래 `대전 시작` → 매칭 대기(`_open_matching()`) · 협동 `같이 오르기 시작` → 협동 매칭 대기(`_start_coop()` → `_open_matching(true)`, 2026-12-10 — 10초 뒤 빈자리 AI, [coop.md](coop.md) 6절). 혼자 하는 판(스테이지·무한)은 2026-12-09 원더 지시로 입구를 없앴다 — 모드 선택 페이지·`_start()` 코드는 PC 용으로 남아 있다 |

## 4. 뒤로가기 (Esc · 안드로이드 뒤로)

1. 팝업·덮은 페이지(설정·업적·모드 선택·뽑기 연출·결과·확률·충전 등)가 있으면 **그것을 닫는다**(Esc 와 같다).
2. 아니면, 플레이 탭이 아니면 **플레이 탭으로**(`TAB_HOME`, 갈래는 그대로).
3. 플레이 탭이면 **종료 확인** 팝업(`게임을 종료할까요?` [취소][종료]). 웹 빌드는 끌 앱이 없어 아무 일도 하지 않는다.

안드로이드는 로비가 있는 동안 `set_quit_on_go_back(false)`로 바로 꺼지지 않게 하고 `NOTIFICATION_WM_GO_BACK_REQUEST`를 받는다(타이틀을 떠나면 원래대로 `true`).

## 5. 업적 알약 · 없어진 플레이 탭

| 자리 | 값 |
|---|---|
| 업적 알약 | **플레이 탭** (52, 갈래 줄 아래 16), 220×72 — `채운 단계 / 전체 단계`, 받을 업적 보상이 있으면 오른쪽 위에 빨간 알림 점 ([achievements.md](achievements.md) 5절). 대전 본문 맨 위(그림)는 가운데라 1080×1920 · 1080×2400 에서 겹치지 않는다 |
| 무대 냥이 · 좌석 버튼 | 2026-12-09 플레이 탭과 함께 화면에서 뺐다. core 가 부르는 곳이 남아 있어 노드는 지우지 않고 숨긴 그릇(`RetiredStage`)에 둔다 |
| `냥이 협동` · `냥이 대전` 카드 (2026-12-09 오전) | 플레이 탭 카드 둘(`_make_coop_card` · `_make_battle_card`)과 협동 안내 창 입구(`_open_coop`)는 같은 날 탭 개편으로 없앴다 — 각 탭의 진입 화면이 대신한다. 무기 알약도 없앴다(아이템 탭) |
| 예전 모드 카드 (2026-12-04 ~ 12-08) | `스테이지 모드` · `무한의 계단` 두 장 + 주간 랭킹 바. 2026-12-09 원더 "스테이지 모드 제거 · 혼자하는 무한모드도 제거"로 없앴다 |
| DEV (개발용) | **모바일에서는 없다**(2026-12-06 원더). 실행 인자 `-- --dev` 로 켜면 대전 탭 오른쪽 위 |

## 6. 결정과 이유

| 항목 | 결정 | 이유 |
|---|---|---|
| 설정 톱니 | 아래 탭 바 오른쪽 끝에 고정 (2026-12-10 원더, 예전 위 바 오른쪽 끝) | 위 줄을 재화 알약에 내주려고. 설정은 자주 안 쓰는 전체 화면 기능이라 탭 넷보다 좁은 칸 |
| 업적 | 대전 탭 왼쪽 위 알약 | 위 바는 프로필·재화로 꽉 찬다. 플레이 탭이 없어져 첫 탭(대전)으로 옮겼다 |
| 닉네임 · 프로필 | 프로필 카드(카드 전체 누름)는 2026-12-08부터 **내 프로필 팝업**을 연다(대표 업적 트로피·주간 기록, [profile.md](profile.md)). 닉네임은 그 안 `이름 바꾸기` | 위 바에 고정이라 어느 탭에서나 바꿀 수 있다. 이름을 정한 적이 없으면 스플래시 다음에 입력 창이 먼저 뜬다 — [first_nick.md](first_nick.md) |
| 랭킹 | 이번에도 입구 없음 | 원더 확인 대기 — 넣는다면 플레이 탭 기록 카드를 누르면 랭킹이 뜨게 하는 것을 권한다(새 버튼 없이) |
| 스플래시 → 로비 | 앱을 켤 때만 스플래시, 넘기면 대전 탭. 판 뒤 복귀는 스플래시 없이 | 2026-12-03 원더 |
| 판 뒤 돌아오는 탭 | 플레이 탭의 그 판 갈래(대전 · 협동) | 다시 하기가 한 번에 |
| 탭 순서 | 상점 · 멀티 · 캐릭터 · 아이템 | 2026-12-09 원더 "하단 메뉴는 상점, 대전, 협동, 캐릭터, 아이템으로" → 같은 날 수정 "대전과 협동은 하나의 탭에서 관리" |
| 대전·협동 한 탭 | 갈래 줄 [대전 \| 협동], 탭 이름 `멀티`(2026-12-12부터 `플레이`), 그림은 대전 탭 그림 그대로 | 원더 수정.  |
| 트로피 · 순위 · 보상 | 트로피(등급)는 대전·협동이 함께, 순위표와 주간 보상은 모드마다 따로 | 원더 "트로피는 함께 쓰고 랭크는 나눠져. 보상도 따로" — 협동이 트로피를 얻는 규칙·보상 값은 [coop.md](coop.md) 4·8절 |
| 첫 탭 | 플레이 | 탭 순서상 가운데에 가장 가깝고 주 모드 — Claude 제안, 원더 확인 전 |
| 뽑기 · 캐릭터 내부 | 손대지 않음 (뒤로가기·제목만 숨김, 본문 높이만 맞춤) | 다른 작업이 캐릭터 그림을 고치는 중 |

## 7. 문구

| 키 | ko | en |
|---|---|---|
| `MENU_BTN_STORE` | 상점 (탭 이름) | Shop |
| `LOBBY_TAB_MULTI` | 플레이 (탭 이름, 2026-12-12 원더 "멀티를 게임하기 혹은 플레이 처럼 이름을 바꿔야 겠어" — 그전 멀티) | Play |
| `LOBBY_SUB_BATTLE` · `LOBBY_SUB_COOP` | 대전 · 협동 (플레이 탭 갈래) | Battle · Co-op |
| `LOBBY_TAB_BATTLE` · `LOBBY_TAB_COOP` | (탭 이름으로는 더 안 쓴다) | |
| `LOBBY_TAB_CHARS` · `LOBBY_TAB_ITEMS` | 캐릭터 · 장비 (2026-12-10, 예전 아이템) | Characters · Gear |
| `LOBBY_TAB_GACHA` | 뽑기 (탭 이름, 2026-12-12) | Gacha |
| `LOBBY_SUB_CHAR_GACHA` · `SHOP_GACHA_PICK` · `WPN_GACHA` | 캐릭터 뽑기 · 선택 뽑기 · 장비 뽑기 (뽑기 탭의 열 탭과 뽑기 버튼) | Character Draw · … |
| `MENU_PLAY` | (탭 이름으로는 더 안 쓴다) | |
| `LOBBY_QUIT_ASK` | 게임을 종료할까요? | Quit the game? |
| `MENU_QUIT` · `UI_CANCEL` | 종료 · 취소 | Quit · Cancel |

## 8. 점검

- 회귀 `res://tests/test_mobile_layout.tscn`(창 필요)의 `_test_title_menu` — 1080×1920 · 1080×2400 · 1800×2160 · 1200×1920 × 안전 여백 0 / 위 110·아래 60: 처음 탭이 멀티(대전 갈래), 탭 종류 넷(`TAB_COOP == TAB_BATTLE`), 위 바는 노치 아래까지 덮고 탭 바는 화면 아래 끝, 프로필·재화·톱니는 위 바 안에서 서로 안 겹침, 업적 알약이 두 바 사이·멀티 갈래 줄과 대전·협동 버튼에 안 겹침, 무대 냥이·플레이 카드 없음, 갈래 1 = 협동 본문(갈래 줄 아래, 두 바 사이)·`같이 오르기 시작`과 `순위`가 안 겹침, 아이템 갈래 줄 아래로 두 갈래 본문, 상점 카드·캐릭터 본문(갈래 줄 아래)·캐릭터 뽑기 열(`_open_gacha()` = 캐릭터 탭 갈래 1)·대전 안내가 두 바 사이, 탭 넷을 누르면 그 페이지(보이는 슬롯은 하나), 가로로 끌면 이웃 페이지(캐릭터 ↔ 멀티, 끄는 동안 버튼이 눌리지 않음), 상점 목록을 세로로 끌면 페이지 그대로, 알림 점(상점 · 캐릭터), 뒤로(멀티로 → 종료 확인), 톱니 = 설정(두 바 숨김), 알약 = 업적. (인게임 `RotateButton/DropButton in deck` 20건 실패는 2026-12-09 개편 전부터 있던 것. 위 바 `wallet in the top bar` 4건은 2026-12-10 재화 알약을 바 안 둘째 줄로 옮겨 풀렸다)
- 같은 테스트 맨 앞: 처음 연 타이틀은 스플래시, 두 번째로 연 타이틀(판 뒤 복귀)은 스플래시 없이 대전 탭.
- `res://tests/weapon_shots.tscn -- --bm-test` — 아이템 탭에 무기 화면, 갈래 1 에서 10회 뽑기.
- `res://tests/test_bm.tscn` — [+]가 상점 탭으로.
- 캡처 `res://tests/title_menu_shots.tscn` → `.tmp_shots/title_menu/lobby_sheet_<가로>x<세로>.png`(상점 · 멀티 대전 · 멀티 협동 · 캐릭터 · 캐릭터 뽑기 · 아이템 관리 · 아이템 뽑기 + 넘기는 중간). PC 가로(왼쪽 레일)는 `res://tests/mobile_shots.tscn -- --mobile --play-pc --sizes=1920x1080` 의 `battle`·`coop`·`items`·`chars`·`gacha`, `settings_*` · `modes_*` · `quit_*`.

## 9. 탭 아이콘 그림 (힉스필드)

### 9.1 지금 그림 — 냥이 그림체 (2차, 2026-12-04)

원더 지시 "하단 상점, 캐릭터, 플레이, 뽑기 UI가 게임 톤이랑 맞지 않는다. 캐릭터 디자인을 참고해서 컨셉을 맞춰라". 1차 그림은 광택·그라데이션·갈색 선·둥근 얼굴이라 냥이(납작한 색, 굵은 검은 선, 네모 몸, 점 눈, 분홍 발바닥)와 달랐다. 냥이 그림 4장(치즈 1단계 · 선장 4단계 · 크림 1단계 · 까망 3단계)을 한 장에 모아 참고 그림으로 넣고 다시 뽑았다.

| 파일 | 내용 | job id |
|---|---|---|
| `shared/assets/ui/tab_shop.png` | 발바닥이 찍힌 빨간 쇼핑백에서 크림 냥이가 앞발을 걸치고 내다본다 | 49aecdd0-f6ec-48a7-92cf-19d67b3d7e37 |
| `shared/assets/ui/tab_chars.png` | 앞에 치즈 냥이, 뒤 양쪽에 크림·까망(선글라스) | 913a6aaa-c82e-4e61-be78-21435e810b13 |
| `shared/assets/ui/tab_play.png` | 냥이 몸 모양(귀 둘 · 분홍 발바닥 앞발 둘)의 초록 블록 가운데 크림색 ▶ | e74391b9-9809-466a-a65e-b05b23696b85 |
| `shared/assets/ui/tab_gacha.png` | 뚜껑에 고양이 귀가 달린 빨간 캡슐 기계, 통 안 캡슐 하나에 냥이 얼굴 (2026-12-09부터 탭에 안 씀) | bb3bf3ef-38a7-4d69-a662-42429a90837d |
| `shared/assets/ui/tab_coop.png` (2026-12-09) | 크림 냥이 가운데 치즈·까망(선글라스)이 양옆, 셋이 앞발로 하이파이브 + 노란 별 | 4f527990-ac24-4208-b8b9-0b8de503ed1c |
| `shared/assets/ui/tab_items.png` (2026-12-09) | 열린 빨간 보물 상자(발바닥 무늬) 안에 발바닥 블래스터 · 분홍 털실 · 발바닥 장갑 | 63c7b97d-b448-4eca-bb4f-84f053754ae6 |

- 모델 `gpt_image_2_5`, `aspect_ratio` 1:1, `quality` medium, 참고 그림 1장(`image_references`, media id c1b617a3-a09b-495a-81b1-30c0a25c0ee1). 4장, 장당 0.5크레딧 = **2크레딧** (생성 전 잔량 2384.7).
- 공통 프롬프트 꼬리: `Drawn in exactly the same art style as the reference cats: completely flat solid colors, no gradients, no gloss, no highlights, no 3D shading, one uniform thick pure black outline. Centered, fills most of the frame, entire object inside the frame with margin, plain pure white background, no text, no shadow.` 앞부분은 위 표의 내용을 영어로 적었다(전문은 원본 폴더의 이 문서 기록으로 대신한다).
- 원본 1024 PNG 와 자르기 스크립트: `E:\WonderWheel\Games\CatTris\art_src\tab_icons_hf\v2\`(`*_raw.png`, `cut.py`, 저장소 밖). 상점·플레이는 투명 배경으로 나와 둘레의 옅은 빛 번짐(알파 120 이하)을 지웠고, 캐릭터·뽑기는 흰 배경을 테두리에서부터 지웠다. 256×256 투명 PNG, 여백 4%.
- 2026-12-09 협동·아이템 두 장: 같은 모델·설정·참고 그림, 2장 × 0.5 = **1크레딧**(생성 전 잔량 729.28). 원본 `coop_raw.png` · `items_raw.png`(같은 폴더), 같은 `cut()` 으로 잘랐다. 프롬프트 앞부분 — 협동 `three square cats from the reference (cream in the middle, orange striped on the left, black-and-white with sunglasses on the right) doing a joyful high-five together with raised round white paws, a small yellow star burst above the paws` · 아이템 `an open red treasure chest with gold trim and a white paw print on the front, holding a yellow paw-shaped blaster, a pink yarn ball and a red boxing glove shaped like a cat paw`. 그림이 없으면 `coop_team.png` · `wpn_claw.png` 로 그린다.
- 그리기: `_draw_tab_icon()`이 아이콘 칸 크기 그대로 그린다(1차는 6% 키웠는데, 2차 그림은 칸을 꽉 채워 키우면 탭 이름을 덮는다).
- 탭 바의 색·노란 판·글자는 그대로다.

### 9.2 예전 그림 (1차, 2026-12-03 — 지금은 쓰지 않음)

원더 지시 "하단 탭 아이콘은 아트 컨셉에 맞게 힉스필드로 생성해서 적용". 기존 UI 그림(`can.png` · `gift.png`)과 같은 결 — 납작한 만화 아이콘, 굵은 짙은 갈색 외곽선(`#2c1b17` = `UiKit.INK`), 밝은 색, 단순한 명암 + 흰 하이라이트.

| 파일 | 내용 | job id |
|---|---|---|
| `shared/assets/ui/tab_shop.png` | 빨간 쇼핑백, 크림 손잡이, 앞에 발바닥, 코인이 삐죽 | 65f22b59-c49c-4229-bff0-95530d6563ec |
| `shared/assets/ui/tab_chars.png` | 주황 줄무늬 냥이 얼굴(정면) | cd1c3511-9896-49e8-84e0-9123ebe0ff0f |
| `shared/assets/ui/tab_play.png` | 고양이 귀 달린 둥근 초록 ▶ 버튼 + 노란 반짝 | f5f477c1-d573-4970-90a5-b021b88af4a1 |
| `shared/assets/ui/tab_gacha.png` | 빨간 받침 + 유리 통 속 색색 캡슐의 뽑기 기계 | 437e6e0c-9519-4c5f-9589-929ed3401dad |

- 모델 `gpt_image_2_5`, `aspect_ratio` 1:1, `quality` medium, 흰 배경으로 뽑고 테두리에 닿은 흰 바탕만 지워(가장자리 0.8px 흐림) 그림 둘레로 잘라 4% 여백을 두고 **256×256 투명 PNG**로 줄였다. 스크립트 `E:\WonderWheel\Games\CatTris\art_src\tab_icons_hf\cut.py`, 원본 1024 PNG(`*_raw.png`)도 같은 폴더(저장소 밖).
- 5장 생성, 장당 0.5크레딧 = **2.5크레딧** (남은 크레딧 2391.2). 플레이는 첫 장(블록 더미를 밟는 냥이 앞발, job 98f9af2c-1f39-44a5-b9a5-b568898ad375)이 팔이 그림 밖으로 잘려 작게 보면 무엇인지 흐려서 ▶ 버튼으로 다시 뽑았다.
- 공통 프롬프트 꼬리: `Flat cartoon game icon style, thick dark brown outline (#2c1b17), bright saturated colors, simple soft cel shading with a small white highlight, chunky readable silhouette, centered, fills most of the frame, plain pure white background, no text.` 앞부분: 상점 `a cute red shopping bag with cream handles and a small cream cat paw print on the front, one gold coin peeking out` · 캐릭터 `a cute round orange tabby cat face, front view, big friendly eyes, pink nose, small smile, triangular ears with pink insides` (+ `no body`) · 플레이 `a chunky round bright green play button with a big cream-white play triangle in the middle, two small orange cat ears on top of the circle, a tiny yellow sparkle. Entire object fully inside the frame with margin.` · 뽑기 `a cute small capsule toy vending machine (gacha machine), red base with a round coin knob, clear glass dome filled with colorful round capsules (yellow, blue, pink, green)`.
- 그리기: `title_mobile.gd` `_draw_tab_icon()`이 `UiKit.tex("tab_<kind>.png")`를 아이콘 칸보다 6% 크게 그린다(86 → 지금 탭 112). 그림이 없으면 예전 조합 그림. **캐릭터 탭은 이제 데리고 나갈 냥이 얼굴이 아니라 고정 그림**이다.

## 10. 플레이 탭 — 대전·협동 한 화면 (2026-12-09 2차)

> **2026-12-13 세로 배치 개편 (원더 "모두 적용")**: 트로피 띠(150) → 서바이벌 큰 카드(640, 그림 300 · 큰 `버티기 시작` 140 · `보상: 트로피 · 캔 · 냥이 카드`) → 이번 주 보상 카드(200) → 싱글 무한모드(170). 아래 표의 카드 높이·순서는 대전을 다시 켤 때(`BATTLE_ON`)의 예전 배치다. 자세히는 [../art/ui_renewal_20261213.md](../art/ui_renewal_20261213.md). 탭 아이콘 그림도 이날 바뀌었다(9절 표는 예전 그림 기록).


> **⚠ 2026-12-11 원더 "기존 대전 모드는 잠시 제거하고 협동 모드만 플레이 가능하도록"**: 지금은 **`냥이 서바이벌`(옛 협동, 원더 12-11 이름 결정) 카드 한 장**이 내용 폭(960)을 다 쓰고, 대전 카드·`대전 시작`은 없다(`multi_lobby.gd` `BATTLE_ON := false` — true 로 돌리면 아래 표대로 두 장이 돌아온다. 대전 코드·서버는 그대로). 트로피 카드의 `대전·협동이 함께 써요` 줄도 대전을 끈 동안 숨긴다. 협동 카드 한 줄은 `4마리 중 마지막까지 버티면 1등`, 버튼은 `버티기 시작`(생존 경쟁으로 바뀐 협동 — [coop.md](coop.md) 1절). 설명 팝업 협동 둘째 줄은 부활 대신 방해 막대(`art_bedrock` · `COOP_RULE_JAM`). 이름 `냥이 협동` 은 원더가 새 이름을 고를 때까지 그대로(`COOP_TITLE`). 아래 표는 두 장일 때의 기록이다.

원더(2026-12-09 오후): "멀티 플레이에 대전/협동을 탭으로 나누지 말고 하나로 합쳐줘. 각 모드의 설명과, 보상정보는 아이콘버튼으로 빼서 팝업으로 정보 표시해줘. … 대전/협동을 하나의 순위(트로피점수)를 함께 표현". 그래서 같은 날 오전의 갈래 줄 `[대전 | 협동]`과 두 진입 화면(`battle_lobby.gd` · `coop_lobby.gd`)을 한 화면 `mobile/ui/multi_lobby.gd` 로 합쳤다(`battle_lobby.gd` 를 옮겨 고침, `coop_lobby.gd` · `coop_rank_view.gd` · `coop_pop.gd` 는 지움).

| 항목 | 값 |
|---|---|
| 탭 | 두 번째 탭(`TAB_BATTLE` = 1, `TAB_COOP` 도 같은 값)이자 **처음 탭**. 대전·협동 어느 판을 마쳐도 이 탭으로 돌아온다(`set_return_kind("battle"/"coop")`). 갈래 줄이 없어 위 바 바로 아래(`_play_top()` = 위 바 + 24)부터 화면이다 |
| 화면 (폭 960 — 2026-12-09 4차 간격 정리, [../art/ui_spacing.md](../art/ui_spacing.md)) | **위 줄** = 왼쪽 업적 알약 · 오른쪽 노란 `[🎁 보상]`(200×72) + 16 + `순위`(240×72, 오른쪽 끝 52) — 같은 y, 화면 좌표. 보상은 대전·협동이 같아 버튼 하나다(2026-12-10 원더 "보상버튼을 하나로 합쳐줘", 예전엔 모드 카드마다 선물 아이콘). 그 아래 20 부터 카드: 카드 사이 = 아래 테 + 28 + 위 테(`card_rim()`), 모드 카드 두 장 사이 = 오·왼 테 + 28(폭 437). 남는 높이는 위로 최대 80 만 주고 나머지는 아래. 낮으면 통째로 줄인다(가로 Play PC 는 예전 값 `WIDE_*`). 예전 설명:  위에서 아래로: **맨 위 줄** — 왼쪽 업적 알약(`_achv_btn`), 오른쪽 노란 `순위` 버튼(240×72, `MULTI_RANK_BTN`) · **트로피 카드**(y 150, 높이 240 — 등급 그림 · 등급 · `트로피 n` · 다음 등급까지 막대 · 오른쪽 아래 `대전·협동이 함께 써요`) · **이번 주 대전 냥이 카드**(y 470, 높이 270 — battle.md 10절) · **모드 카드 두 장 나란히**(y 820, 높이 560, 사이 30) |
| 모드 카드 | 그림(대전 `battle_hero.png` · 협동 `coop_hero.png`, 190) · 이름(`냥이 대전`/`냥이 협동`) · 한 줄(`4마리가 겨루는 트로피 승부` / `4마리가 함께 오르는 팀 승부`) · 아래 줄(대전 = `n판 · 1등 n번`, 협동 = `오늘 남은 보상 n / 5`) · 초록 시작 버튼(`대전 시작` / `같이 오르기 시작`, 높이 116). **왼쪽 위 ? 아이콘 = 모드 설명 팝업**(아이콘 84, 흰 버튼 위 그림). 카드의 선물 아이콘은 2026-12-10 위 줄 `보상` 버튼 하나로 합쳤다 |
| 설명 팝업 (`multi_mode_info.gd`, 900×1020) | 대전: 안내 세 줄(그림 `battle_hero` · `art_bedrock` · `art_trophy` + `BATTLE_INFO_*`) + 트로피 등급 줄(메달 다섯, 지금 등급 크게 + 노란 테, 시작 점수). 협동: 규칙 세 줄(`coop_team` · `coop_revive` · `ghost_cat` + `COOP_RULE_*`) + `순위별 트로피` 1~4위 칸(지금 트로피로 계산, 대전과 같은 식 — [coop.md](coop.md) 2.1절) |
| 보상 팝업 | 위 줄 `보상` 버튼 → `서바이벌 보상` 팝업(`battle_reward_info.gd`, battle.md 3.1절) — 2026-12-09 3차 원더 "대전, 협동 모두 같은 보상". 협동 보상 팝업 `coop_reward_info.gd` 는 지웠다 |
| `순위` | **서바이벌 순위 팝업 하나**(`battle_rank_view.gd`, 제목 `서바이벌 순위`) — 대전·협동 트로피, 이번 주 대전+협동 5판 이상, 상위 10 + 내 위아래 10, 줄 → 프로필. 기준은 battle.md 11절 |
| 시작 | `대전 시작` → 매칭 대기 화면(`matching_overlay.gd`) → 대전 판. `같이 오르기 시작` → 바로 협동 판(`_start_coop()`) |
| 탭에 들어설 때 | 지난 주 정산 보상 받기(`_battle_rewards()`) · 화면 새로 그리기 · 서버 트로피로 맞추기(`_pull_battle_trophy()`) |
| 아이콘 그림 | `art_info.png`(새로 만듦, 아래) · `gift.png`(피그마 원래 그림) |

**`art_info.png` (256)** — 고양이 귀 달린 파란 둥근 배지 + 흰 물음표. 힉스필드 `gpt_image_2_5` · 1:1 · medium · 같은 냥이 참고 그림(media c1b617a3-a09b-495a-81b1-30c0a25c0ee1) + 9.1 의 공통 꼬리. 2장(물음표 4da0b169-777e-47b9-acd2-be42bc81dba5 를 씀, 책 시안 ab11f0f8-7171-438b-a30a-93b34641b25c 는 안 씀), 장당 0.5 = **1크레딧**(그때 다른 스레드도 생성 중이라 잔량은 692.86 → 679.36 로 섞여 줄었다). 원본·프롬프트·자르기: `E:\WonderWheel\Games\CatTris\art_src\info_icon_hf_20261209\`(`question_raw.png` · `book_raw.png` · `make.py` · `prompts.md`).

캡처: `res://tests/mobile_shots.tscn -- --mobile --only=battle,battle_info,coop_info,battle_reward,coop_reward` → `.tmp_shots/mobile/<이름>@<가로>x<세로>.png`. 회귀: `res://tests/test_mobile_layout.tscn`의 `multi page between the bars` · `multi button … between the bars, clear of achv` · `… apart`.

**싱글 무한모드 카드 (2026-12-12 원더)**: 서바이벌 카드 아래 높이 190 카드 — 내 냥이 · 이름 · `최고 기록 n층`(없으면 `아직 기록이 없어요`) · `오늘 골드 n/100` · 노란 `순위` · 초록 `시작`(각 190×104). `시작`은 매칭 없이 바로 판을 열고, `순위`는 최고 층수 순위 창이다 — [solo_endless.md](solo_endless.md). 자리를 내려고 서바이벌 카드는 560 → 390 으로 낮추고 그림을 왼쪽, 글을 오른쪽, `?`를 오른쪽 위에 둔다(대전 카드를 다시 열면 예전 세로 카드). 크기는 제안값.

## 11. (없앰) 플레이 탭 협동 갈래

2026-12-09 오전에 만든 협동 갈래(`coop_lobby.gd` — 내 기록 카드 · 협동 순위 · 협동 주간 보상 받기)는 같은 날 오후 10절 한 화면으로 합쳐 없앴다. 협동 따로 순위·주간 보상도 없앴다([coop.md](coop.md) 8절).

## 12. 뽑기 탭 (2026-12-12)

원더 "하단메뉴에 '뽑기' 탭을 추가하고 캐릭터, 장비 뽑기를 합쳐줘". 2026-12-09 에 만든 캐릭터·장비 탭의 갈래 줄(`sub_tabs.gd`)은 파일째 없앴다. 탭 순서와 안쪽 나눔은 Claude 제안이다.

| 항목 | 값 |
|---|---|
| 탭 순서 | 상점 · 뽑기 · **플레이**(가운데 = 처음 탭) · 캐릭터 · 장비 (`TAB_SHOP` 0 ~ `TAB_ITEMS` 4) |
| 열 탭 | `[캐릭터 뽑기 \| 선택 뽑기 \| 장비 뽑기]` 한 줄. 열 목록은 `title.gd._gacha_modes()` 를 `title_mobile.gd` 가 덮어써 장비(`GACHA_GEAR`)를 더한다. `_set_gacha_tab(i)` 의 i = 그 목록에서의 자리(0·1·2) |
| 자리 | 열 탭 = 위 바 아래 `PAGE_AIR` 24. 남는 높이의 0.45 만큼 내려 세우되 최대 80(`_build_gacha`) |
| 카드 | 세 열 모두 같은 카드 · 같은 연출 · 같은 자리([gacha.md](gacha.md) 5절). 값·확률·무료 뽑기 규칙은 그대로 |
| 캐릭터 · 장비 탭 | 뽑기 없이 목록 · 정보 · 업그레이드만. 갈래 줄 자리만큼 본문이 위로 올라와 길어졌다(위 바 아래 24 + 테) |
| PC용 Play 게임즈 가로 | 열 탭 없이 세 카드가 나란히 선다 |
