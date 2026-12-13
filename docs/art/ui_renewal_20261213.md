# UI·아트 개선안 적용 (2026-12-13)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-13 (원더 "모두 적용 진행해줘" — UI/UX 개선 제안 18개 + 아트 재생성 비교 시안을 게임에 넣음) |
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
