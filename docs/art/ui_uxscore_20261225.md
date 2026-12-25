# UI/UX 점수 점검 (2026-12-25~)

| 최종 수정일 | 2026-12-25 3차 나 묶음 (상점 카드 3종 · 버튼 색 규칙 · 덤 줄 다 보임) · 다 묶음 1 (빈 상태 그림 · 작은 글자 · 설정 목록 판 · 업데이트 창 배경) · 3차 가 묶음 (연출: 보상 날기 · 딤 · 알림 글 · 목록 · 결과창 순서 · 화면 전환 · 누름) · 2차 확정 8.0 · 2차 개선 가 묶음 (글자 실제 크기 36 px · 한국어 줄바꿈 · 말 맞춤) · 1차 확정 7.6 |
|---|---|
| 게임 버전 | 1.0.4 |
| 요청 | 원더 2026-12-25 "UI/UX 개선 작업을 시작해줘. 10점 만점 기준으로 UI/UX 점수를 평가해줘(UI 연출 포함). 평가를 기초로 개선 방향을 잡고 진행. 개선 이후 다시 평가를 시작, 총점 9점 이상이 될 때까지 반복" |
| 증거 | Claude 아티팩트 "캣트리스 UI/UX 점검" (slug `109bb4b1-3f15-453e-9b6f-47fbdead8036`) — 라운드마다 r0/, r1/ … 캡처 시트·측정표·문제 목록 |

모바일 세로만 본다. 캡처는 PC 에서 휴대폰 화면(1080×1920, `-- --mobile`)을 흉내 낸 창으로 찍는다(실제 휴대폰 확인은 따로).

## 1. 채점

항목과 가중치: 화풍 일관성·첫인상 15 · 가독성·정보 위계 15 · 배치·간격·정렬 15 · 조작성·터치 10 · 흐름·이해도 15 · UI 연출·피드백 20 · 완성도 10.
통과: 총점 9.0 이상이고 모든 항목 8.5 이상. S1 이 남으면 7.0, S2 가 셋 이상이면 8.0, 하나라도 있으면 8.9 가 상한이다.
PC 쪽은 측정·문제 목록·제안 점수를 내고, 확정 점수는 프로젝트 쪽에서 캡처를 보고 매긴다.

| 라운드 | 화풍 | 가독성 | 배치 | 터치 | 흐름 | 연출 | 완성도 | 총점 |
|---|---|---|---|---|---|---|---|---|
| r0 제안 | 8.0 | 7.4 | 7.7 | 6.8 | 8.0 | 6.9 | 7.4 | 7.46 |
| r0 확정 | 7.5 | 7.0 | 7.0 | 6.5 | 7.5 | 6.9 | 7.0 | **7.1** |

## 2. 측정 도구

| 도구 | 무엇 |
|---|---|
| `tests/mobile_shots.gd -- --mobile --audit` | 겹침·테·화면 밖·간격 ([ui_spacing.md](ui_spacing.md)) |
| `tests/mobile_shots.gd -- --mobile --measure` | `tests/ui_measure.gd`: 화면마다 Label·Button 글자 크기 종류·최소·36 px 미만, 보이는 버튼 수·짧은 변 120 px 미만·16 px 미만 짝 → `measure_<크기>.txt`. 가장 위 딤 뒤 노드는 뺀다. 그려 쓰는 글자(`UiKit.text`)는 못 본다 |
| `tests/mobile_shots.gd -- --motion` | 팝업 열림 연출을 켠 채 찍는다(평소 시험은 끝 상태) |

## 3. 0차 측정 (r0, 지금 모바일에서 갈 수 있는 64화면)

간격 감사 20건 · 36 px 미만 글자 45곳 · 120 px 미만 누를 곳 296곳 · 16 px 미만 짝 84쌍 · 팝업 열림·닫힘 연출 없음.
문제 목록(1~32번)은 아티팩트 index.html 에 있다.

## 4. 1차 개선

| 묶음 | 바꾼 것 | 코드 |
|---|---|---|
| 1 | 팝업 열림 연출(0.20 s 튕김 + 딤 0.14 s) — 공용 규칙 [ui_motion.md](ui_motion.md) | `core/scripts/ui_motion.gd`, `title.gd._make_overlay()`, `bm_popup.gd._show()` |
| 1 | 팝업 ✕ 그림은 그대로, 누르는 칸을 사방 22 넓힘(`_make_overlay` 64×69 → 108×113, `bm_popup` 64 → 108) | `title.gd` `CLOSE_HIT_PAD`, `bm_popup.gd` |
| 1 | 위 바 [우편][설정] 96 → 100 (화면 115 → 120 px) | `title_mobile.gd` `GEAR_SIZE` |
| 1 | 카드를 통째로 줄여 그리는 화면도 글자가 36 px 단계 아래로 안 내려가게: 상점 본문(`UiKit.parent_k`), 팝업 카드(`UiKit.lift_small`), `bm_popup._text_label`·제목 | `ui_kit.gd`, `shop_page.gd._rebuild()`, `bm_popup.gd` |
| 1 | 해금 창: 부제·냥이가 제목과 겹치던 것 — 창 높이 620 → 700, 부제 y 40 → 56, 냥이 가운데 200 → 235(`UNLOCK_CY`), 합류 냥이 190 → 172 | `title.gd._build_unlock_pop()`·`_draw_unlock()` |
| 1 | 출석 창 `VIP 보기` 버튼 폭 196 → 236 | `attend_popup.gd` `VIP_BTN_W` |
| 2 | 닫힘 연출 0.12 s (`bm_popup` 팝업), 로비 팝업 맞춤 배율과 연출이 함께 돌게 · 맞춤 뒤 작은 글자 다시 올림 | `bm_popup.gd`·`ui_motion.gd`(`set_base`)·`title_mobile.gd._fit_pop_cards()` |
| 2 | 팝업 제목 한 크기: 화면 56 px(`UiKit.POPUP_TITLE_PX`), 제목 칸 폭 0.36 → 0.62(✕ 와 겹치지 않는 가운데) | `ui_kit.gd` `popup_title_size()`, `bm_popup._set_title()`, `title.gd._make_overlay()`, `matching_overlay.gd`(86 → 56) |
| 2 | 위 바 재화(14번): 금액이 길어도 아랫줄로 내려가지 않고 숫자 글자를 28 → 25(화면 36 px)까지 줄여 한 줄에 둔다 | `user_hud.gd` `NUM_PX`·`NUM_PX_MIN` |
| 2 | 업적 받기 연출·뽑기 연출 판을 딤으로 표시(뒤 화면이 감사·측정에 잡히던 것 — 감사 18건 → 0) | `achievements_panel.gd`·`gacha_show.gd` `ui_dim` meta |
| 2 | 장비 확률(22번): 제목과 같은 '장비 뽑기' 줄을 빼고 안내 칸 96 → 180(잘리던 것) | `gacha_odds.gd._open_gears()` `GEAR_GRID_TOP`·`GEAR_NOTE_H` |
| 2 | 칸이 좁아 36 px 아래로 줄던 글자: 출석 `VIP 보기` 236 → 264, 프로필 `이름 바꾸기` 250 → 290·서버 안내 칸 120 → 170, 대표 캐릭터 확인 안내 두 줄(창 603 → 660), 서바이벌 보상 맨 위 줄 두 줄·같은 말 반복 줄(`BATTLE_RW_CARD_NOTE`) 뺌·아래 안내 칸 +30, 상점 스타터 팩 150 → 190·환불 안내 132 → 236 | 각 파일 |

| 3 | ✕ 한 규칙: 그림 64 → 88(화면 69 → 96 px), 누르는 칸 사방 16(화면 120 px), 모든 팝업 카드 오른쪽 30 · 위 18(예전 `_make_overlay` 와 `bm_popup` 이 10 px 달랐다), 일시정지 ✕ 도 같게 | `UiKit.CLOSE_PX`·`CLOSE_PAD`, `bm_popup.gd`, `title.gd`, `settings_panel.gd` |
| 3 | 팝업 주 버튼 화면 120 px: 맞춤 배율 뒤 넓은 글자 버튼을 자동으로 키움(우편 [모두 받기]·출석 [확인]·주사위·쿠폰·결과·해금 등), 확인 창 84 → 104, 닉네임 창 버튼 71 → 100(창 373 → 420) | `UiKit._lift_main_btn()`, `settings_panel._ask()`, `title.gd._build_nick_pop()` |
| 3 | 두 버튼 같은 폭(부정 38% → 50%) | `UiKit.PAIR_NO_K` |
| 3 | 작은 버튼 누르는 칸 120 px(그림은 그대로): 로비 [순위]·[보상]·[?]·싱글 [시작]·[순위]·업적·행동력 알약, 우편 [받기], 업적 [받기]·[모두 받기], 상점 분류 탭·[열기]·가격 버튼·VIP ⓘ, 뽑기 탭·[확률 보기]·무료 뽑기, 설정 줄(값 칸·진동 칩·버튼 위치·게임 초기화·[뒤로가기]·[쿠폰 입력]), 전체 화면 [뒤로가기] | `UiKit.grow_hit()`, `core/scripts/hit_pad.gd` |
| 3 | 설정 줄 간격 98 → 102(화면 120 px — 줄마다 누르는 칸이 이웃 줄을 덮지 않게) | `settings_panel.gd` `ROW_H` |
| 3 | 측정 도구가 넓힌 누르는 칸을 잰다 | `tests/ui_measure.gd` |

| 4 | 반쯤 빈 팝업(23번): 버튼 줄이 없는 상태(못 만난 냥이·아직 없는 장비)는 카드를 내용 끝까지만, 프로필은 2주 기록이 비면 카드를 빈 상태 안내 끝까지만 | `title_mobile._refresh_char_page()`, `weapon_panel.refresh()`, `profile_popup._rebuild()` |
| 4 | 빈 상태(27번): 글 한 줄 위에 이미 있는 그림(`ghost_cat.png`) — 우편함·서바이벌 순위·프로필 2주 기록 | `UiKit.empty_art()` |
| 4 | ✕ 위치 위 24 → 18(그림 끝이 본문 위 110 에 닿지 않게) | `UiKit.CLOSE_TOP` |
| 4 | 상점 패키지 3단계 표(15번): 줄 78 → 100, 덤 줄 18 → 22, 두 줄 사이를 띄우고 글 칸을 값 칸 앞까지(카드 560 → 626) | `shop_page.gd` `PKG_BIG_H`·`_build_package_big()` |

| 5 | 남은 작은 누르는 칸(화면 120 px 미만): 광고 버튼 전부(`BmUi.ad_button`), 캔→골드 바꾸기·결제 값 버튼, 출석 [VIP 보기], 뽑기 [건너뛰기], 인게임 리플레이 바, 결과창 위 바 ⚙, 레벨업 [확인]·[광고 2배], 결과 [타이틀로]·[다시 도전](70 → 110), 부활 [그만하기](70 → 110), 설정 펼친 목록 한 줄(62 → 100) — 보이는 크기는 그대로 두고 누르는 칸만 키운 곳이 대부분이다 | `UiKit.grow_hit()` 각 파일 |
| 5 | 랭킹 탭 버튼(옛 랭킹 화면)이 주 버튼 키우기에 걸려 커지던 것을 뺌 | `title.gd` `no_lift` |
| 5 | 로비 알림 글(토스트)이 로비 페이지 뒤에 깔려 안 보였다 → 맨 위로 올리고 진한 알약 + 떠오름(`TOAST_IN`) | `title_mobile.gd._build_toast()`·`_show_toast()` |
| 5 | 연출 띠 도구(8칸, 0.1배속) | `tests/motion_strip.gd` |
| 6 | 로비 버튼 누름 몸짓: 0.95배 눌림 → 튕겨 돌아옴(`PRESS`) | `UiMotion.press_squish()`, `title_mobile.gd._on_node_added()` |

### 1차 2묶음 뒤 측정 (맞춘 화면 25개)

간격 감사 0건 · 36 px 미만 글자 0곳(그려 쓰는 글자 제외).
시험: test_flow PASS · test_touch ALL PASSED · test_sky_motion ALL PASSED · test_mobile_layout 실패 61 → 62(늘어난 1건은 실행마다 바뀌는 로비 넘기기 판정 — 1묶음 전에도 같은 줄이 4~8개 오간다).



## 5. 1차 확정 점수와 2차 개선

1차 확정 **7.6**(0차 7.1): 화풍 7.7 · 가독성 7.6 · 배치 7.8 · 터치 8.3 · 흐름 7.6 · 연출 7.2 · 완성도 7.3. 통과 기준은 총점 9.0 이상 · 항목마다 8.5 이상.

### 2차 가 묶음 (가독성 · 말 맞춤)

| 바꾼 것 | 코드 |
|---|---|
| 한국어 줄바꿈: 낱말 가운데에서 끊지 않고(낱말 안 글자 사이에 줄바꿈 금지 문자), 마지막 줄이 1~2글자면 앞 줄에서 한 낱말을 내린다 | `core/scripts/ko_keep.gd`, `i18n.gd._install_ko_keep()`, `UiKit.wrap_lines()` |
| 그려 쓰는 글자의 실제 화면 크기 측정(부모 배율·글자 단계 포함) — `--measure` 의 `drawn_small=`, 대비 `low_contrast=` | `tests/ui_measure.gd`, `UiKit._audit_text()`, `UiKit.fs_at()` |
| 화면 36 px 아래로 줄던 글자를 줄이지 않고 칸·줄바꿈으로: 출석 VIP 띠(96 → 176, 제목 한 줄 · 설명 두 줄 · 버튼은 아래 오른쪽), 우편 첨부 칸 170 → 204, 위 바 업적 알약 200 → 226, 장비 확률 NEW 알약(그리는 크기로 잼), 상점 패키지 '구매 완료' 줄(값 칸을 비워 글 칸을 넓힘), 서바이벌 설명 줄(두 줄로 줄면 세 줄), 트로피 안내 두 줄, 냥이·장비 칸 수량 막대(글자 높이에 맞춤), 해금 창 안내 줄 자리, 랭킹 '내 랭킹' 줄 78 → 104 · 닫기 60 → 100, 결과창 통계·코인·경험치 줄, 레벨업 [확인] 68 → 110 · 'LEVEL' 글자 겹침, 프로필 레벨 줄(버튼 밑으로 들어가던 것 · 길면 두 줄), 대표 리본 알약(긴 번역이 칸 밖) | 각 파일 |
| 결과창 · 레벨업 창(세로)도 로비와 같은 글자 단계(36/42/56…)로 그린다 | `death_popup.gd._scoped()` → `UiKit.tier_scope()` |
| 본문 회색 #6B5544(`UiKit.DESC_INK`, 4.5:1), 결과창 금색 글자 #8A5D00(4.5:1, 예전 3.0:1), 잠긴 냥이 이름 #565D70 | `ui_kit.gd`, `death_popup.gd`, `title_mobile.gd` |
| 말 맞춤: 세로 결과창 · 일시정지의 나가기 = '로비로'(`BATTLE_TO_LOBBY`) · '로비로 나가기'(`SET_EXIT_LOBBY`, 13개 언어 새 키), 결과창 돈 줄 = '골드'(`POP_REWARD_GOLD`) | `death_popup.gd`, `settings_panel.gd`, `shared/locale/ui.csv` |

측정(2026-12-25, 1080×1920, 한국어): 다시 찍은 화면 모두 간격 감사 0건 · 36 px 미만 글자 0곳. 남은 것은 인게임 화면 위 유저 카드(결과창 때 뜨는 Lv · 재화, 화면 24~34 px) — 인게임 HUD 라 이번에는 고치지 않고 제안으로 둔다.
13개 언어 감사: 모두 0건(일시정지 화면 1건은 개발용 '다음 LEVEL (테스트)' 버튼 — 출시 빌드에 없다).
시험: test_flow PASS · test_touch · test_sky_motion · test_reward_fx ALL PASSED · test_mobile_layout 실패 61 → 54.

### 2차 나·다 묶음 (연출 · 누르는 칸)

| 바꾼 것 | 코드 |
|---|---|
| 목록 줄 차례 등장 `LIST_IN`(줄마다 0.18 s, 0.04 s 간격, 처음 8줄) — 우편함 · 업적 화면 · 순위 목록 | `UiMotion.list_in()`, `mail_popup` · `achievements_panel` · `rank_board` |
| 출석 보상 캔이 오늘 칸 · 주사위에서 위 바로 날아가고 숫자가 오른다. 플레이 탭은 위 바에 재화가 없어 받는 순간만 재화 알약을 1.8 초 보인다(우편 받기도 같다) | `attend_popup.got_cans`, `title_mobile._celebrate()` |
| 설정 화면 열기 0.15 s 떠오름, 설정 · 업적 화면을 닫으면 밑 탭 내용이 0.55 → 1 로 떠오름 (`PAGE`) | `settings_panel.open()`, `lobby_pager.content_in()` |
| 프로필 [이름 바꾸기] 를 머리 줄 아래로 — ✕ 누르는 칸과 겹쳤다 | `profile_popup.gd` |
| 설정 언어 · 진동 목록: 흰 카드 안에서만 펼치고(위 [쿠폰 입력] 을 덮지 않게, 줄 수를 줄인다), 뒤를 옅게 덮고, 블록 카드처럼 아래 두께 · 그림자, 지금 값에 체크 | `settings_panel._open_list()` |
| 겹침 측정: 누르는 칸끼리 2 px 넘게 겹치는 짝을 센다(`overlap=`). 잘라 그리는 부모(스크롤) 밖과, 펼친 목록의 바깥 받이 아래 줄은 눌리지 않으니 뺀다 | `tests/ui_measure.gd` |

측정(2026-12-25): 겹침 — 로비 · 팝업 화면 0곳(전에는 상점 3화면 · 프로필 · 순위 4화면 · 언어 목록이 남았다 — 대부분 스크롤 밖 줄이 센 것, 프로필 · 언어 목록은 실제 겹침이라 고쳤다). 남은 3곳은 모바일에서 갈 수 없는 옛 화면(모드 선택 `modes`). 연출 띠 `motion4`: 우편 받기 · 출석 도장에서 코인이 위 바로 날아가고, 설정 열기가 4칸에 걸쳐 떠오른다.
시험: test_flow PASS · test_sky_motion ALL PASSED · test_reward_fx 두 번 중 한 번 통과(다른 세션 Godot 여럿이 돌아 시간 재기가 흔들림 — 고치기 전 코드도 같다) · test_mobile_layout 62(고치기 전) → 63.

### 2차 라 묶음 (흐름 맞춤)

| 바꾼 것 | 코드 |
|---|---|
| 싱글 결과창을 서바이벌과 같은 틀로: 순위 도장 자리에 오른 층, 트로피 칸 자리에 버틴 시간, 내 줄 + 최고 기록 줄, 버튼 `로비로` · `다시 도전`(예전 death_popup 은 유령 그림 · 통계 판 · 버튼 이름이 달랐다) | `battle_result.gd`(`solo`), `coop_main._finish_solo()`, `solo_reward.pay()` 에 `vip` · `levels` · `level_gold` |
| 알림 글이 팝업 카드(블록 테 · 세로 배율 포함)를 덮을 자리면 카드 위로 올린다 — 뽑기 결과 `[확인]`을 가리던 일(전체 재측정에서 찾음, 캡처 `gacha_result_toast`) | `title_mobile._toast_y()` |
| 순위 창 아래 내 줄: 칸 왼쪽 테에 붙던 작은 `내 랭킹` 글자를 빼고 순위 칸은 위 줄과 같은 자리 `n위` 하나, 이름 옆에 `나` 알약(서바이벌 · 싱글 순위) | `battle_rank_view._mine_rank()` · `_mine_name()` |
| 업적 화면 머리 줄 = 설정 규칙: 위 바 그대로(누를 수 없게), `[← 업적]` 왼쪽 위 · `모두 받기` 오른쪽 위 · 그 사이 진행 글자 | `achievements_panel._portrait_head()`, `title_mobile._tick_lobby()` · `_sync_hud()` |

빈 상태 그림은 1차 4묶음(`ghost_cat.png` — 우편 · 순위 · 프로필)과 업적 트로피 자물쇠 그림으로 이미 들어가 있어 새로 넣지 않았다.
측정: `solo_result` · `solo_result_record` · `coop_result` · `achv` · `achv_mid` · `menu` · `settings` 간격 감사 0건 · 36 px 미만 0곳. 업적 받기 연출 세 화면(`achv_claim` · `_cans` · `_all`)에 남던 "판이 화면 밖" 1건씩은 판을 그리기 변환으로 키워 점검 도구가 (0,0) 둘레로 읽은 것이라, 배율을 칸에 바로 곱해 0건(`achievements_panel._draw_fx`).

## 6. 2차 확정 점수와 3차 개선

2차 확정 **8.0**(가중 7.98): 화풍 7.9 · 가독성 8.0 · 배치 8.1 · 터치 8.5 · 흐름 8.0 · 연출 7.8 · 완성도 7.7. 확정 때 새로 나온 문제 34~45, 다시 연 33.

### 3차 가 묶음 (연출)

| 문제 | 바꾼 것 | 코드 |
|---|---|---|
| 34 보상 알약이 먼저 사라짐 · 최종 값이 먼저 보였다가 이전 값 | 받는 그 프레임에 숫자를 받기 전 값으로 붙든다(`pre_hold`). 플레이 탭 재화 알약은 0.18 s 에 서서히 나타나 마지막 코인이 닿고 숫자가 다 오를 때까지 보이고(`celebrate()` 가 걸리는 시간을 돌려준다) 0.4 s 뒤 사라진다 — 예전 1.8 초 실제 시각은 느린 연출에서 먼저 꺼졌다. 업적 캔도 같은 함수로(보상 카드가 걷힌 순간 캔 자리에서) | `user_hud.pre_hold()`·`celebrate()`·`wallet_fade()`, `title_mobile._celebrate_hold()`·`_celebrate()`, `achievements_panel` `reward_hold`·`reward_fly` |
| 35 팝업이 닫힌 뒤에도 프로필이 어두움 | 닫힘 연출이 시작되는 순간 위 바 딤도 걷힌다(`ui_closing` meta) | `UiMotion.pop_out()`·`closing()`, `title_mobile._fit_pop_cards()` |
| 36 알림 띠에 알림 글이 없음 · 33 알림 글이 [확인]을 가림 | 알림 글 트윈이 머묾과 흐려짐을 같이 돌려 뜨자마자 사라지던 것을 차례로. 자리 규칙: 버튼 · 팝업 카드 · 위 바를 가리지 않는 줄을 아래에서 위로 12 px 씩 훑어 찾고, 뜬 동안 0.1 초마다 다시 잰다(뽑기 1회 · 10회 · 픽업 · 장비 · 해금 모두 [확인] 위) | `title_mobile._show_toast()`·`_toast_y()`·`_toast_blockers()`·`_toast_follow()` |
| 37 목록 차례 등장이 팝업 열림과 구분 안 됨 | 카드가 다 떠오른 뒤(0.14 s) 0.90 → 1 배로, 줄마다 0.20 s · 0.05 s 간격. 서버 목록이 늦게 와도 차례로. 서바이벌 · 싱글 순위 목록에도 | `UiMotion.list_in()`, `mail_popup`, `battle_rank_view` |
| 38 설정 닫힘 띠 첫 칸부터 설정 카드 없음 | 설정 화면도 닫을 때 0.12 s 흐려진 뒤 닫힌다(세로 타이틀만) | `settings_panel.close()` |
| 결과창 순서 | 서바이벌 · 싱글 결과창이 위에서 아래로: 층 · 순위 도장 → 칸 숫자 → 순위 줄(내 줄 마지막) → 버튼(3.55 s). 버튼은 보인 뒤 0.5 s 부터 눌린다 | `battle_result.gd` `FX_*` · `BTN_LIVE` |
| 화면 전환 | 매칭 → 대기룸 · 판, 판 → 로비, 결과 → 다시 도전 · 대기룸이 0.14 s 덮이고 0.20 s 걷히는 짧은 페이드. 타이틀 → 로비 꾹꾹이 전환 · 싱글 시작 로딩은 그대로 | `core/scripts/scene_fade.gd` |
| 누름 | 제 그림을 그리는 flat 버튼(업적 칸 · 장비 칸 · 프로필 칸)도 눌림 몸짓, 그림 없는 판정 칸(순위 줄)은 줄을 살짝 어둡게. ✕ 는 그림이 5 px 내려앉고 0.95 배. 아래 탭은 아이콘 0.94 배(그대로). 꺼진 버튼은 `style_button` 의 회색 젤리 하나 | `UiMotion._squish()`·`_squish_row()` |
| 소리 · 진동 표 | 코드에서 센 표를 [ui_motion.md](ui_motion.md) 2-1 절에 — 빈 곳은 앞 동작의 소리가 대신해 새로 넣지 않았다 | — |
| 39 한국어 화면에 영어 이름 | 캡처 도구가 넣던 "Cream" 을 냥이 이름 번역으로 | `tests/mobile_shots.gd` |

연출 띠 도구: 연출 시작 2칸 전부터 찍고(칸 ms 가 음수), 칸 폭 270 px(`tests/motion_strip.gd` `PRE`).
측정: `lobby_toast` · `gacha_result_toast` · `gacha_result_pickup` · `gear_gacha_result` · `mail` · `achv` · `settings` · `solo_result` · `solo_result_record` · `coop_result` · `battle_result` · `battle_rank` · `solo_rank` 간격 감사 0건.

### 3차 나 묶음 (상점 · 버튼 색)

| 문제 | 바꾼 것 | 코드 |
|---|---|---|
| 16 상점 카드 모양 제각각 | 세 가지로: ① 줄 카드(출석 · 스타터 팩 — 왼쪽 그림, 제목 + 알약, 한 줄 설명, 오른쪽 212×84 버튼) ② 큰 상품 카드(VIP · 기간 패키지, 그대로 — 구매 버튼만 아래 폭 가득 84) ③ 격자 카드(캔 · 골드 — 값 버튼이 칸 아래 같은 자리 · 같은 크기). 순서 · 상품 · 값 · VIP 상세는 그대로, 그림은 있는 것만(gift.png · art_attend.png) | `shop_page._build_attend()`·`_build_starter()`·`_row_card()`, `charge_popup` `GRID_BTN_*` |
| 40 장비 패키지 3단계 내용 줄 말줄임 | 줄임표를 없앴다. 덤 줄이 넘치면 환급(`캔 30개 환급`)을 카드 줄 끝으로 옮기고, 두 줄 모두 글자 맞춤(26 → 20, 22 → 18) | `shop_page` 패키지 카드 |
| 41 화면마다 버튼 색이 다름 | 규칙: 초록 = 시작 · 긍정(받기 · 모두 받기 · 열기 · 굴리기 · 확인), 노랑 = 값이 붙은 것(₩ · 캔 · 골드), 흰색 = 보조 · 부정, 회색 = 꺼짐 · 가짐. 아이콘만 있는 네모 버튼은 뺀다. 화면별 표와 애매해서 그대로 둔 것은 [ui_buttons.md](ui_buttons.md) | `UiKit.btn_price()` + 화면 7곳 |

### 3차 다 묶음 1 (배치 · 가독성)

| 문제 | 바꾼 것 | 코드 |
|---|---|---|
| 33 알림 글이 뽑기 결과 [확인]을 가림 (다시 엶) | 가 묶음 자리 규칙 뒤 다시 찍어 [확인] 위 · 카드 위에 뜨는 것을 확인(gacha_result_toast) | — |
| 42 내 순위 줄 등급 글자가 테를 밟음 | 내 줄 110 → 126, 등급 이름 16 → 19 px 를 테 안쪽으로, 안내 줄(`이번 기간 2/5판 …`) 17 → 20 px | `battle_rank_view` `MINE_H`·`_draw_mine()`·`_mine_name()` |
| 42 결과 `탈락` 알약 · 칸 아래 글자(평민 · 골드 · Lv) 작음 | 탈락 22 → 26 px, 칸 아래 글자 26 → 30 px | `battle_result` |
| 42 출석 `굴리기 3~10` 붙어 보임 | 세로 광고 버튼은 글자 · 그림 · 값 사이 20 · 6 px (가로 PC 는 그대로) | `bm_ui._draw_ad_button()` |
| 42 프로필 `2주 랭킹 기록` 제목이 트로피 칸에 붙음 | 제목 줄 524 → 552 (틈 10 → 38) | `profile_popup` `WEEK_Y` |
| 43 빈 상태 그림이 쓰러진 유령 냥이 | 화면에 맞는 있는 그림으로: 우편 `art_mail` · 순위 `art_trophy` · 프로필 `art_medal`. 유령 냥이는 판에서 쓰러졌을 때만 | `UiKit.empty_art()` 부르는 세 곳 |
| 26 설정 목록이 흰 기본 드롭다운 | 세로는 팝업 카드 면과 같은 크림(#fff8e4) + 노란 테(`YELLOW_DEEP`) · 아래 두께 그대로 | `settings_panel._open_list()` |
| 장비 대표 칸이 캐릭터 대표 칸과 다름 | 캐릭터 대표 칸과 같은 틀: 오른쪽 200 폭 [업그레이드] 모양(준비되면 초록 · 아니면 노랑 · 만렙 회색), 누르면 정보 팝업 | `weapon_panel._draw_rep()` |
| 45 '대전' 말 · 냥체 아닌 설명 | 지금 모드 이름으로 13개 언어: `FIRST_NICK_RULE` · `BATTLE_MATCHED` · `BATTLE_RANK_PRIZE` · `BATTLE_RW_NOTE`(대전 언급 뺌) · `CHAR_BATTLE_TAG` · `CHAR_COPIES_BATTLE`. 대전이 꺼져 안 보이는 `MULTI_TROPHY_SHARED`(BATTLE_ON 거짓) · 다른 문구로 덮이는 `BATTLE_AGAIN` 은 그대로. 업적 설명 15줄 · 냥이 설명 50줄의 한국어를 냥체(…다냥)로 | `shared/locale/ui.csv` · `content.csv` |
| 31 업데이트 창 뒤가 옛 타이틀 | 실제로는 스플래시를 넘겨 로비에 들어올 때 뜬다(`_set_splash(false)` → `_check_update()`) — 캡처도 로비 뒤로 | `tests/update_shots.gd` |

완성도: `test_mobile_layout` 54건(모바일에서 뺀 회전 · 낙하 버튼 46, 톱니가 위 바로 옮겨 간 8 — 모두 옛 화면 기대값)을 지금 화면 기준으로 고쳐 0건. `test_solo` 가 멈춘 것처럼 보이던 것은 5분 × 3 시뮬레이션이 초당 60 프레임 실시간으로 돌아서였다 — `--fixed-fps 60` 으로 돌린다.

