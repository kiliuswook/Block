# UI 연출 공용 규칙

| 최종 수정일 | 2026-12-25 UI/UX 점검 2차 (목록 등장 `LIST_IN` · 설정·업적 화면 `PAGE` · 출석 보상 날기 · 플레이 탭 재화 잠깐 보임 · 누름 어둡게·인게임 팝업 버튼 · `_make_overlay` 닫힘 · 탭 넘김 `TAB` · 알림 글 퇴장 `TOAST_OUT` · 보상 받기 `REWARD` · 위 바 어두워짐 `HUD_DIM`) · 1차 6묶음 (버튼 누름 `PRESS`) · 1차 5묶음 (로비 알림 글 `TOAST_IN` · 연출 띠 도구) · 2026-12-25 UI/UX 점검 1차 2묶음 (bm_popup 닫힘 연출 · 로비 팝업 맞춤 배율과 함께 돌기) · 2026-12-25 UI/UX 점검 1차 (원더 "UI/UX 개선 작업을 시작해줘", 점검 기록 [ui_uxscore_20261225.md](ui_uxscore_20261225.md)) |
|---|---|
| 게임 버전 | 1.0.4 |
| 코드 | `core/scripts/ui_motion.gd` (class_name 없음 — preload `UiMotion`) |

모바일 세로 화면의 UI 연출은 이 표 하나를 따른다. 새 연출을 만들기 전에 표에 있는 것을 먼저 쓴다. 판 안 연출(타격감·이펙트)은 [../systems/fx_sprites.md](../systems/fx_sprites.md) 몫이다.

## 1. 표

| 이름 | 길이 | 이징 | 무엇 | 쓰는 곳 |
|---|---|---|---|---|
| `POP_IN` | 0.20 s | `TRANS_BACK` · `EASE_OUT` | 팝업 카드가 0.90배에서 1배로 커지며(끝에 살짝 튕김) 0.12초 동안 불투명해진다 | `title.gd._make_overlay()`로 지은 팝업 전부(`UiMotion.auto_pop` — `visible`이 켜질 때 저절로), `bm_popup.gd._show()`를 쓰는 팝업 전부 |
| `DIM_IN` | 0.14 s | `TRANS_SINE` · `EASE_OUT` | 팝업 뒤 딤이 투명에서 불투명으로 | 같은 곳 |
| `POP_OUT` | 0.12 s | `TRANS_SINE` · `EASE_IN` | 닫기: 카드가 0.94배로 줄며 딤과 함께 사라진다 | `bm_popup.gd` 팝업 전부(`close()` — 상점 충전·쿠폰·확률·순위·보상 정보·출석·우편·모드 설명·프로필·업데이트). `_make_overlay()` 팝업은 세로에서 **✕·딤을 눌러 닫을 때** 이 연출 뒤에 닫힌다(`root.get_meta("user_close")`, 2026-12-25 2차). 코드가 `visible = false` 로 닫는 길은 그대로 바로 사라진다 |
| `HUD_DIM` | 어두워짐 0.14 s (`DIM_IN`) · 밝아짐 0.12 s (`POP_OUT`) | 직선 | 팝업이 뜨면 위 바(프로필·버튼)가 딤과 같은 시간에 어두워진다. 재화 알약은 어두워지지 않는다 | `user_hud.gd` `dimmed` (예전엔 한 프레임에 바뀌었다) |

| `PRESS` | 눌림 0.06 s · 돌아옴 0.16 s | `TRANS_SINE` · `EASE_OUT` / `TRANS_BACK` · `EASE_OUT` | 버튼을 누르면 0.95배로 눌리고 바탕이 0.86 밝기로 어두워진다(`PRESS_DARK`, `self_modulate` — 글자·아이콘 자식은 그대로). 떼면 살짝 튕기며 1배·원래 밝기로. 누르는 칸은 그대로. 배율을 따로 쓰는 버튼·딤처럼 큰 투명 버튼·`flat`·`no_squish` meta 는 뺀다 | 세로 로비(`title_mobile.gd`)와 세로 인게임(`main.gd` — 결과·일시정지·부활 팝업)에 생기는 버튼 전부: `UiMotion.watch_presses(root)` 가 `node_added` 로 `press_squish()` 를 붙인다. PC 는 그대로 |
| `TOAST_IN` | 0.18 s (투명도 0.12 s) | `TRANS_BACK` · `EASE_OUT` | 로비 알림 글이 24 px 아래에서 떠오르며 나타난다. 자리는 아래 탭 바로 위, 팝업 카드가 그 자리를 덮으면 카드 위(`_toast_y()`) | `title_mobile.gd._show_toast()` (세로 로비만 — PC 는 그대로) |
| `TOAST_OUT` | 1.6 s 머문 뒤 0.25 s | `TRANS_SINE` · `EASE_IN` | 알림 글이 12 px 가라앉으며 사라진다 (예전 0.5초 흐려짐) | 같은 곳 |
| `TAB` | 띠 `SNAP_TIME` 0.24 s · 내용 0.15 s · 아이콘 0.28 s | `TRANS_CUBIC` · `EASE_OUT` / 직선 / 사인 | 탭을 누르면 들어설 페이지를 먼저 새로 그리고 **다음 프레임에** 미끄러지기 시작한다(무거운 새로 그리기 프레임이 트윈 첫 칸을 먹어 띠가 78 ms 에 끝나던 문제). 새 페이지 내용은 0.55 → 1 투명도로 떠오르고(띠의 1/4 뒤 시작), 고른 탭 아이콘이 1 → 1.18 → 1 로 한 번 튄다. 손가락으로 끄는 넘김은 예전 그대로 | `lobby_pager.gd` `goto()` · `lobby_tabs.gd` `bounce()` |
| `REWARD` | 코인 한 닢 0.45 s, 0.07 s 간격, 최대 6닢 | `TRANS_SINE` · `EASE_IN_OUT` 호 | 받은 골드·캔이 보상 판 가운데에서 위 바 재화 알약으로 날아가고, 닿을 때마다 숫자가 올라가며(받기 전 값 → 받은 뒤 값) 알약이 1.08배로 한 번 통통 튄다. 첫 닢에 `coin` 소리, 마지막에 `+n G`. 플레이 탭은 위 바에 재화가 없어(12-14 원더) 받는 순간만 재화 알약을 1.8 초(`WALLET_PEEK`) 보였다가 행동력으로 되돌린다 | `title_mobile._celebrate()` → `user_hud.gd` `celebrate(from, 골드, 캔)` — 우편 받기 · 출석 캔(오늘 칸 · 주사위, `attend_popup.got_cans`/`got_from`). 업적 받기는 업적 화면 자체 연출(`achievements_panel._play_fx`) |
| `LIST_IN` | 줄마다 0.18 s, 0.04 s 간격(처음 8줄), 0.06 s 뒤 시작 | 투명도 `TRANS_SINE` · 배율 `TRANS_BACK` · `EASE_OUT` | 목록을 열면 줄이 위에서부터 차례로 옅게 → 진하게, 0.97 → 1 배로 들어온다(자리는 컨테이너가 정하므로 건드리지 않는다) | `UiMotion.list_in(rows)` — 우편함 열기 · 업적 화면 열기 · 순위 목록(`rank_board`) |
| `PAGE` | 0.15 s | `TRANS_SINE` · `EASE_OUT` | 세로 설정 화면이 열릴 때 0 → 1 투명도로 떠오르고, 설정·업적 화면이 닫히면 밑의 탭 내용이 0.55 → 1 로 떠오른다(`TAB` 내용과 같은 값) | `settings_panel.open()`(세로 타이틀만), `lobby_pager.content_in()` |

## 2. 규칙

- **입력을 막지 않는다.** 연출이 도는 동안에도 카드 버튼은 첫 프레임부터 눌린다. 닫기를 눌러 연출 중에 닫아도 된다(연출은 그 자리에서 멈추고 배율·투명도가 원래대로 돌아간다).
- `_make_overlay()` 팝업은 닫을 때 연출 없이 바로 사라진다. 여는 곳·닫는 곳이 수십 군데라 `visible = false`를 기다리는 코드(다음 팝업 열기, 시험)가 많기 때문이다. 닫기 연출은 `pop_out(root, card, done)`으로 한 곳씩 옮긴다.
- 카드 배율: 세로 팝업은 화면에 맞춰 통째로 키운 배율이 있다. 연출은 그 배율을 '제 크기'로 삼아 `제 크기 × k`(k 0.90 → 1)로 민다(`ui_motion_base`·`ui_motion_k` meta).
- 로비는 팝업이 뜬 뒤 매 프레임 카드를 위 바 아래로 맞춘다(`title_mobile.gd._fit_pop_cards()`). 제 크기는 `UiMotion.set_base(card, s)`로 바꾸고(연출 중이면 k 를 곱해 둔다), 제 크기가 바뀌면 `UiKit.lift_small(card)`를 다시 부른다 — 예전에는 맞춤이 연출 배율을 덮어 연출이 안 보였고, 맞춤으로 더 줄어든 글자는 36 px 아래로 남았다.
- **캡처·시험은 연출 없이 끝 상태로 찍는다.** `res://tests/` 씬을 직접 띄운 실행(`platform/dev_run.gd`)은 연출을 건너뛴다. 연출 띠를 찍을 때만 `-- --motion`을 붙인다. 코드에서 끄려면 `UiMotion.instant = true`.
- 팝업이 열릴 때 `UiKit.lift_small(card)`가 카드 배율 때문에 화면에서 36 px 아래로 깎인 Label·Button 글자를 36 px로 올린다([ui_spacing.md](ui_spacing.md) 글자 단계).

- **연출 띠**: `godot --path . res://tests/motion_strip.tscn -- --mobile --motion --sizes=1080x1920 --out=res://.tmp_shots/motion` → `strip_<이름>.png`(8칸, 칸 하나 = 화면 1/4)·`strips.txt`(칸마다 연출 시작 뒤 ms). 화면을 읽는 데 한 프레임보다 오래 걸려서 찍는 동안 `Engine.time_scale` 을 0.1 로 늦추고, 같은 장면을 한 번 데워 둔 뒤 찍는다(첫 장면은 셰이더·글꼴 준비로 프레임이 길어 연출이 한 칸에 끝난다). 장면: 우편함 열기·닫기, 닉네임 창 열기·닫기, 탭 넘김, 버튼 누름(누르기 전 두 칸 → 누르고 있는 칸 → 떼고 튕김), 알림 글 들어옴·나감, 우편 모두 받기(보상 날기)·우편 목록 등장·업적 화면 열기·출석 도장(캔 날기)·설정 열기·닫기·다섯 탭 각각. `strips.txt` 의 `worst_frame` 은 띠 동안 가장 긴 실제 프레임(찍는 시간은 뺐지만 0.1배속·캡처 부하가 섞여 끊김 비교용으로만 본다). 닫힘 띠는 `pre` 로 팝업을 열어 둔 뒤(열림 연출이 다 끝난 뒤) 닫기 시작부터 찍는다 — 설정 단계에서 연 팝업은 로비가 처음 그려지며 닫혀 첫 칸부터 비어 있었다(2026-12-25 2차).

## 2-1. 소리 (2026-12-25 2차 점검 — 있는 것만, 새 소리 없음)

| 순간 | 소리 | 어디서 |
|---|---|---|
| 버튼 누름 | `click` (누른 버튼의 `pressed` 처리 안, 83곳) | 로비 버튼 거의 전부. 누름 몸짓(`PRESS`) 자체에는 소리가 없다 |
| 팝업 열림 | 없음 — 여는 버튼의 `click` 이 대신한다 | — |
| 팝업 닫힘 | `click` | `bm_popup.close()` · `_make_overlay()` ✕·딤(`on_close` 쪽) |
| 보상 받기 | `record`(우편 받은 판) · `coin`(위 바로 날아간 첫 닢) · `gold`/`milestone`(업적) · `buy`(결제) | `mail_popup.show_got` · `user_hud.celebrate` · `achievements_panel._play_fx` · `shop_page` |
| 안 됨 | `error` (16곳) | 재화 모자람·실패 |

## 3. 이미 있던 연출 (그대로 둔다)

| 연출 | 길이 | 코드 |
|---|---|---|
| 아래 탭 넘기기 | `SNAP_TIME` · `TRANS_CUBIC` · `EASE_OUT` | `mobile/ui/lobby_pager.gd` `goto()` |
| 판 결과창 차례 등장 | [../systems/result_fx.md](../systems/result_fx.md) | `mobile/battle/battle_result.gd` |
| 뽑기 기계·캡슐 | [../systems/gacha.md](../systems/gacha.md) | `gacha_show.gd`·`gacha_machine.gd` |
| 해금 창 냥이 실루엣 → 번쩍 | 0.45 s 실루엣 · 0.35 s 밝아짐 · 0.25 s `_ease_out_back` | `title.gd._draw_unlock_cat()` |
| 버튼 눌림 | 눌린 동안 4~5 px 내려앉음 | `UiKit` 버튼 스타일·각 버튼 `is_pressed()` |
