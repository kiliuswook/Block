# UI·아트 개선안 적용 (2026-12-13)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-13 2차 (시안과 다른 곳 고침, 맨 아래 절) · 2026-12-13 (원더 "모두 적용 진행해줘" — UI/UX 개선 제안 18개 + 아트 재생성 비교 시안을 게임에 넣음) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일 세로만 (`vh > vw` 갈래·`mobile/`). PC·가로(Play PC 포함)는 예전 그대로 |
| 제안 문서 | Claude 문서 "캣트리스 UI/UX 개선 제안" · 비교 시안 아티팩트(7화면 전후) |

## 1. 바뀐 화면

| 화면 | 지금 동작 | 코드 |
|---|---|---|
| 아래 탭 | 아이콘 다섯 장을 새 그림으로 바꿈(아래 3절). 자리·크기·배지는 그대로 | `shared/assets/ui/tab_*.png` |
| 로비 배경 | 하늘·구름 + 아래 블록 마을, 가운데 비움 | `shared/assets/ui/block/bg_lobby.jpg` (1080×1920) |
| 플레이 탭 | 위에서부터 **트로피 띠(높이 150)** → **서바이벌 큰 카드(640)**: 큰 이름 · `4마리 중 마지막까지 버티면 1등` · 그림 300 · `최고 기록 n층` | `보상: 트로피 · 캔 · 냥이 카드` · 큰 `버티기 시작`(높이 140) · 오른쪽 위 ⓘ → **이번 주 보상 카드(200)**: 냥이 · `이번 주 보상 카드 · 남은 시간` · 이름 · 막대 · `모은 냥이 n/m · 이번 주 카드 n/30` · 오른쪽 다음 주 얼굴 → **싱글 무한모드(170)**. 대전을 다시 켜면(`BATTLE_ON`) 예전 배치 | `mobile/ui/multi_lobby.gd` (`P_*` 상수, `_draw_mode_hero` · `_draw_trophy_strip` · `_draw_cat_low`) |
| 상점 | 통조림 캔 카드 높이 262 → 390, 캔 개수 위에 **상품 크기가 보이는 그림**(한 줌 → 묶음 → 상자 → 트럭 → 금고). 왼쪽 위 띠: 첫 구매면 `첫 구매 2배`, 아니면 셋째 팩 `인기` · 마지막 팩 `가장 이득`. 골드 교환 카드는 금화 더미 · 금화 자루 그림 | `core/scripts/charge_popup.gd` `_pack_art` · `_draw_pack_big` (카드 높이 320 이상일 때만 — 충전 팝업은 예전 그대로), `mobile/ui/shop_page.gd` |
| 뽑기 | 개수 스테퍼 자리에 **`나오는 냥이`(장비 열은 `나오는 장비`) 얼굴 줄**, 넘치면 `+n`. 뽑기 버튼 하나 → **[1회][n회] 두 버튼**(n = 남은 자리, 최대 10). 여러 장이 낱장보다 싸면 `17% 할인` 띠. 값·지급 규칙은 그대로(`_gacha_n` 을 맞추고 `_on_gacha`) | `core/scripts/title.gd` `_build_gacha_bulk` · `_draw_gacha_bulk_face` · `_draw_gacha_strip` |
| 장비 | 장비를 하나도 안 가졌으면 대표 칸이 **빈 화면 안내**: 빈 보물 상자 그림 · `아직 장비가 없어요` · `장비 뽑기에서 첫 장비를 얻어 보세요` · 초록 `장비 뽑기 가기` 모양. 누르면 뽑기 탭 장비 열로 간다 | `mobile/ui/weapon_panel.gd` `_draw_rep_empty` · `gacha_wanted` 신호 → `title_mobile.gd` `_wire_wpn` |
| 설정 | 뒤로 버튼이 **왼쪽 위 `[← 설정]`**(카드 테가 오른쪽 버튼을 밟던 겹침 해소), 카드는 그 아래(테 + 28)부터. 음량·진동 줄 앞에 그림 아이콘. 진동은 목록 대신 **`끄기·약·중·강` 네 칸**. 게임 초기화는 맨 아래 **작은 빨간 글자**(두 번 눌러 확정은 그대로) | `core/scripts/settings_panel.gd` `_tall()` 갈래 · `_build_vib_segments` · `ROW_ICONS` |
| 서바이벌 판 | 방해 막대 경고 동안 화면 위쪽이 붉게 물들고 알림 띠 자리에 흰 알약 `[경고 그림] 방해 블록이 떨어져요!`. 팀 줄은 머리 위 블록이 바짝 오면(`scare` > 0.55) 칸을 붉게 깔고 `위험!` (층수는 여전히 안 보인다 — 2026-12-11 규칙) | `mobile/coop/coop_hud.gd` `_draw_jam_warn` · `_draw_strip` |
| 문구 | 대전을 끈 동안 남아 있던 "대전·서바이벌" 문구를 서바이벌만으로 고침(`BATTLE_INFO_TROPHY_DESC` · `BATTLE_RW_TOP` · `BATTLE_RANK_RULE` · `BATTLE_RANK_EMPTY` · `MULTI_INFO_TROPHY_NOTE` · `COOP_INFO_PLACE_DESC`), 해금 안내 `CHAR_UNLOCK_HINT`(타이틀 무대 → 캐릭터 탭 대표 캐릭터) | `shared/locale/ui.csv` |

새 문구 키: `MULTI_HERO_REWARD` · `SHOP_TAG_HOT` · `SHOP_TAG_BEST` · `GACHA_N_TIMES` · `GACHA_SALE` · `GACHA_LAST_ONE` · `GACHA_STRIP_CATS` · `GACHA_STRIP_GEARS` · `SET_VIB_LOW/MID/HIGH` · `WPN_EMPTY_TITLE/HINT/GO` · `COOP_DANGER` · `COOP_JAM_WARN`.

## 2. 이번에 넣지 않은 제안

- 캐릭터 화면 카드 모양(등급 그라데이션·Lv 알약) — 지금 타일이 이미 단계 별·수량을 보여 줘서 그림만 바꾸는 큰 작업이라 뒤로 미룸
- 대기룸 카운트다운 고리, 결과창 다듬기, 일시정지·NEXT 크기 — 다른 스레드가 같은 파일을 고치는 중이라 건드리지 않음
- 공용 아이콘 `art_gear.png`(톱니) · `art_medal.png`(업적 메달)는 파일만 넣었다(아직 쓰는 곳 없음)

## 3. 그림 기록 (힉스필드)

- 모델 `gpt_image_2_5`, quality medium, background transparent, 1:1 (배경만 high · 9:16 · 불투명)
- 참고 그림: 아이콘류 `tab_shop.png`, 배경·빈 화면 `coop_hero.png`, 상점 상품 `can.png`
- 원본: `리소스/ui_renewal_1213/` (README 에 job id·프롬프트 요지), 바꾸기 전 그림은 `리소스/ui_renewal_1213/old/`
- 크레딧: 샘플 20장 24 (475.61 → 451.61) + 캔 금고 1장(`can_5`, job 80d428ed) — 쓴 뒤 남은 값은 작업 보고에 적음
- 넣는 법: 투명 여백을 잘라 정사각형 + 4% 여백 → 아이콘 256(공용 192), 빈 상자는 긴 변 420, 배경은 원래 크기(1080×1920) 그대로. 넣은 뒤 `--import` → `python tools/image_budget.py` → `--import`

| 게임 파일 | 원본 | 내용 |
|---|---|---|
| `tab_shop.png` | tab_shop | 빨간 쇼핑백 + 흰 발바닥 |
| `tab_gacha.png` | tab_gacha | 고양이 귀 캡슐 |
| `tab_battle.png` (플레이 탭) | tab_play | 고양이 귀 금 트로피 |
| `tab_chars.png` | tab_chars | 삼색 큐브 냥이 얼굴 |
| `tab_items.png` (장비 탭) | tab_gear | 발바닥 총구 장난감 블래스터 |
| `shop_can_1~5.png` | can_1~5 | 캔 3개 / 리본 묶음 / 나무 상자 / 고양이 트럭 / 금고 산더미 |
| `shop_gold_1~2.png` | gold_1~2 | 금화 더미 / 금화 자루 |
| `art_sound` · `art_music` · `art_vibe` · `art_back` · `art_gear` · `art_medal` · `art_warn` | ic_* · warn | 스피커 / 음표 / 진동 폰 / 왼쪽 화살표 / 톱니 / 메달 / 경고 블록 |
| `art_empty_chest.png` | empty_chest | 빈 보물 상자를 들여다보는 냥이 |
| `block/bg_lobby.jpg` | bg_lobby | 로비 배경 |

## 4. 점검

- `res://tests/mobile_shots.tscn -- --mobile --sizes=1080x1920 --audit`: 이번에 바꾼 화면(플레이·상점·뽑기 셋·장비·설정) 0건. 남은 건 이번 작업 밖 화면(없앤 혼자 판 `modes`·`classic`·`touch*`·`pause`·`death`·`levelup`, `mycat`, 업적 받기 팝업 `achv_claim*`, 조작 목록 `set_touch`)
- `res://tests/test_coop.tscn -- --mobile --runs=1 --seed=3 --shots` → `ALL TESTS PASSED`, 경고 띠는 `.tmp_shots/coop/m_coop_jam_warn_0.png`


## 2차 — 시안과 다르게 들어간 곳 고침 (2026-12-13, 원더 "시안이랑 안맞는게 있어 다시 확인하고 수정해줘")

비교 시안 7화면(`.tmp_shots/mock1213/out/*.png`, 540×960 → 로비 900×1600 ≈ ×1.667)과 게임 캡처를 나란히 놓고 다른 곳을 고쳤다. 모두 세로(`vh > vw`·`mobile/`)만이다.

| 화면 | 바꾼 것 | 코드 |
|---|---|---|
| 아래 탭 바 | 블록 스킨이면 상자 없는 평평한 파란 띠(위 `#2a8cff` → 아래 `#1066e0`) + 고른 탭만 노란 판이 미끄러진다, 다섯 탭 같은 폭, 그림 112, 고른 탭 글자 갈색 | `lobby_tabs.gd` `_draw_flat()`·`_flat_rect()` |
| 설정 톱니 | **아래 탭 바 오른쪽 끝 → 위 바 오른쪽 끝**(시안대로. 2026-12-10 원더 결정 "설정은 하단탭 오른쪽 끝"을 되돌린 것 — 원더 확인 필요) | `title_mobile.gd` `_build_user_hud`·`_build_lobby` |
| 플레이 탭 | 맨 위 한 줄 = 흰 알약 `평민 1,006 · 다음 n` + 업적 알약(`art_medal`) + `순위`(트로피 그림). 서바이벌 카드 위 주황 리본(한 줄 설명) + 파란 큰 제목 + 그림 360, 아래 줄 왼쪽 최고 기록·오른쪽 보상 글자(누르면 보상 팝업 — 투명 버튼이라 안 보여 2026-12-14 노란 `[🎁 보상]` 버튼으로 바꿈, [../systems/lobby.md](../systems/lobby.md)). 이번 주 보상 카드 다음 주 냥이 상자 없앰. 싱글 카드 노란 면·한 줄 설명 (`순위`는 기능이라 남김) | `multi_lobby.gd` `_draw_trophy_row`·`_draw_mode_hero` |
| 상점 | 위 분류 탭 `[추천|캔|골드|패키지]`(누르면 그 절로 굴린다) · VIP 짧은 카드 200(복숭아 판·`shop_can_4` 그림·노란 값 버튼·`첫 결제 50% 할인` 리본) · 캔 2열 격자(그림 160 → 이름 → `n개` → 초록 값 버튼, 리본 인기 > 가장 이득 > 첫 구매 2배) · 이번 주 패키지는 캔 아래로 | `shop_page.gd` `_build_vip_compact`·`_build_pack_row2`·`_jump`, `charge_popup.gd` `_draw_pack_big` |
| 뽑기 | 열 맨 위 `캐릭터 뽑기` 제목 + 오른쪽 `확률 보기` → `이 뽑기에서 나오는 냥이` 칸 줄 → 기계 판 0.8배(무료 뽑기 알약은 판 왼쪽 위) → 큰 두 버튼 132(1회 초록 · 10회 노랑, 위 `n회` 36 · 아래 재화 그림 + 값, `n% 할인` 띠) | `title.gd` `_lay_gacha_mock`·`_draw_gacha_strip`·`_draw_gacha_bulk_face` |
| 캐릭터 | 세로 격자 최소 3열(칸 260 이상, 예전 4열·210) · 칸 왼쪽 위 `Lv n` 알약 · 대표 냥이 `대표 캐릭터` 리본 · 위 대표 카드 오른쪽 `업그레이드` 버튼(채우면 초록, 아니면 노랑, 만렙 회색 `최고 단계`. 누르면 정보 팝업) | `title_mobile.gd` `_draw_tile_jelly`·`_draw_char_rep`, `title.gd` `CHAR_GRID_COLS_V` |
| 장비(빈) | 장비가 하나도 없으면 대표 칸이 420 높이 빈 화면 안내(파란 칸·큰 빈 상자·제목·안내·초록 `장비 뽑기 가기`), 아래 못 얻은 장비 3열 | `weapon_panel.gd` `_fit_rep`·`_draw_rep_empty` |
| 설정 | 묶음 제목 `소리`(음량 셋·진동) → `게임`(언어·버튼 배치·규칙) → `계정`, 맨 아래 작은 빨간 초기화 | `settings_panel.gd` `_order_tall` |
| 서바이벌 경고 | 글자 `방해 1줄 온다!`(막대는 늘 한 줄, `COOP_JAM_WARN_N`) · 붉은 띠는 우물 폭 위쪽만 | `coop_hud.gd` `_draw_jam_warn` |

새 번역 키: `MULTI_TIER_NEXT_SHORT`, `SHOP_CAT_PICK/CANS/GOLD/PKG`, `SHOP_VIP_LINE`, `SHOP_CANS_N`, `ODDS_BTN_SEE`, `SET_SEC_SOUND/GAME/ACCOUNT`, `COOP_JAM_WARN_N` (+ `GACHA_STRIP_CATS/GEARS` 문구를 `이 뽑기에서 나오는 냥이/장비`로).

확인: `mobile_shots --audit` battle·shop0·shop1·gacha·chars·items·gear_pop·settings 0건, `test_coop --mobile --runs=1 --seed=3` ALL TESTS PASSED.

### 3차 — 상점 VIP 카드 자세히 (2026-12-13, 원더 "상점에 vip는 가장 주력이 되는 상품이야. 설명을 좀더 자세히 해줘")

2차의 짧은 VIP 카드(200)를 640 혜택 카드로 늘렸다: 가성비 칩 · `30일 이용권 · 자동 결제 없음` · 받는 캔 합계와 나눠 받는 식 · 혜택 넷(골드 2배·레벨업 2배·광고 없이 부활·VIP 테두리, 그림 `art_check`·`art_heart`·`art_crown`·코인) · `₩X어치를 ₩Y에` · 폭 전체 값 버튼. 새 번역 키 `SHOP_VIP_TERM`, `SHOP_VIP_B_GOLD/LV/REVIVE/FRAME`, `SHOP_VIP_VALUE`. 간격 검사 shop0·shop1 0건.
