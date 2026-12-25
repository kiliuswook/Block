# UI/UX 점수 점검 (2026-12-25~)

| 최종 수정일 | 2026-12-25 1차 개선 6묶음 (A 버튼 누름 몸짓) |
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

