# 협동 모드 (같이 오르기)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-09 (1단계: 오프라인 판 — 나 + AI 동료 3명 · 로비 `멀티` 탭 협동 갈래 4절 · 협동 판 트로피(대전과 함께) 2절 · 협동 랭킹·주간 보상 8절) |
| 게임 버전 | 0.1.0 |
| 상태 | **1단계 끝**. 로비 입구: 아래 탭 `협동` → 협동 진입 화면(4절, 2026-12-09 탭 개편). 협동 랭킹(8절)은 서버 SQL 실행 대기. 온라인(2단계)은 설계만(6절) |
| 플랫폼 | 모바일 세로만. PC(가로)에는 없다 |
| 코드 | `mobile/coop/` (전부 class_name 없음 — preload) |
| 회귀 테스트 | `res://tests/test_coop.tscn` → `ALL TESTS PASSED` (7절) |
| 캡처 | `res://tests/test_coop.tscn -- --mobile --shots` (창 필요) → `.tmp_shots/coop/m_coop_play_0.png` · `m_coop_down_0.png` · `m_coop_result_0.png` |

원더 요청(2026-12-09): 대전이 아니다. 모든 유저가 같은 판에서 함께 살아남는다. 모두 쓰러지면 끝. 기록에 따라 보상. 쓰러진 유저는 x초 뒤 부활. 서버 없는 P2P.

**⚠ 표시가 붙은 값은 모두 제안값이다** (원더가 정하지 않았다). 고치기 쉬운 곳은 `mobile/coop/coop_rules.gd` 머리의 상수다.

## 1. 규칙

| 항목 | 값 |
|---|---|
| 판 | 무한의 계단 우물 하나를 모두가 같이 쓴다. 우물 폭·블록·용암 곡선·폭탄·무기 스킬·공중 동작은 혼자 하는 무한(모바일 규칙 판)과 같다. 방해 요소 셋(가시 블록·번개·불덩이, 2026-12-09 — [hazards.md](hazards.md))도 나온다. 폭탄·방해 요소는 살아 있는 냥이 중 하나를 노리고, **맞은 냥이는 쓰러진다**(12-09 원더 "폭탄이 터지면 즉시 사망" — 예전엔 튕김) — 휴대폰 판 규칙(`no_spin`: 블록은 무작위 열·방향에서 바로 떨어지고 유저는 냥이만 조작) |
| 인원 | 4명 ⚠ (`PLAYERS`). 빈자리는 AI 동료 |
| 우물 폭 | 혼자 판과 같은 10칸 ⚠ (넓히지 않았다 — 4마리가 서기에 좁지 않았다) |
| 선두 | 살아 있는 냥이 중 가장 높은 냥이. **판의 기준은 선두다**: 블록이 나오는 줄, 화면 위 넘침, 용암이 따라붙는 최대 거리(`LAVA_MAX_GAP`), 폭탄이 떨어지기 시작하는 높이, 층수 기록. 카메라만 내 냥이를 따라간다 |
| 쓰러짐 | 그 냥이만 빠진다 — 깔림·격자에 묻힘·용암. 판 전체가 넘치면(블록이 나올 자리가 막힘) 모두 쓰러진다 |
| 부활 | 쓰러진 뒤 8초 ⚠ (`REVIVE_TIME`) 뒤 선두 곁(선두 자리 바로 위)에서 살아나 위로 살짝 튀어 오른다(`REVIVE_POP`). 부활 직후 2초 ⚠ 무적(`INVULN_TIME`): 깔림·용암에 쓰러지지 않고, 용암에 닿으면 수면 위로 밀어 올린다. 깜빡여서 보인다 |
| 끝 | 살아 있는 냥이가 0이 되는 순간 판이 끝난다 (부활 대기 중인 냥이가 있어도) |
| 시작 | 3·2·1 카운트다운(`COUNTDOWN`) 동안 판이 멈춰 있고 "함께 버텨요!" |
| 기록 | 팀 층수 = 판의 층수(`best_height`, 선두 발 기준 + 줄로 얻은 층). 협동 최고 기록은 따로 둔다(`user://coop.cfg` ⚠ — 클라우드 세이브에 들어가지 않는다. 랭킹 보드도 아직 없다) |
| 하루 판 수 | 제한 없음 ⚠. 보상만 하루 5판 ⚠ (`DAILY_REWARD_RUNS`, 날짜는 한국 시각). 그 뒤 판은 경험치만 |
| 이어하기 | 없다 (`_can_suspend()` 거짓) |
| 리플레이 | 기록하지 않는다 |

## 2. 보상 ⚠

판이 끝날 때 팀 층수로 정한다 (`CoopRules.reward_for(floors)`). 모두 같은 보상을 받는다.

| 항목 | 값 |
|---|---|
| 골드 | 층수 × 3 (`GOLD_PER_FLOOR` — 혼자 무한의 계단 정산과 같은 비율) |
| 캔 | 도달한 가장 높은 구간 하나: 30층 1 · 60층 2 · 100층 3 · 150층 5 (`CAN_TIERS`) |
| 경험치 | 혼자 무한과 같은 식(`Account.run_xp(MODE_ENDLESS, 0, 층수, 0, 기록 갱신)`), 하루 보상 판 수와 상관없이 늘 준다 |
| 금 블록 | 판 중에 부순 금은 혼자 판처럼 그 자리에서 지갑에 들어간다 |
| 트로피 ⚠ | **대전과 같은 트로피**(등급도 같이 오른다, 2026-12-09 원더 "트로피는 함께 쓰고"). 팀 층수 ÷ 6(내림), 최대 25(`TROPHY_FLOORS` · `TROPHY_MAX`, `CoopRules.trophy_for()`). **오르기만 한다**(협동은 남을 이기는 판이 아니라 깎을 이유가 없다). 보상 판(하루 앞 5판)에서만 — AI 동료와 끝없이 돌려 트로피를 쌓는 것을 막는다. 결과창 획득 줄에 `트로피 +n`. 값은 Claude 제안(원더 확인 전) |

트로피 저장: 기기 값(`trophy_store.gd` `add()`)을 먼저 올리고, 서버가 켜져 있으면 `coop_submit` 이 서버 트로피(`battle_trophies`, 대전과 같은 표)를 같은 규칙으로 올려 돌려준 값으로 기기를 맞춘다(`Store.sync_server`). 서버 쪽 하루 5판 판정은 `coop_scores.trophy_day`·`trophy_runs`(한국 날짜). 오프라인에서 올린 기기 값은 다음 서버 동기화에서 서버 값으로 덮인다(오프라인 AI 대전과 같다).

AI 동료 셋(1단계)의 실험값: 20~30층, 50~80초 (`test_coop.tscn --runs=5`). 그래서 지금은 캔이 거의 나오지 않는다 — 사람끼리 하는 2단계에서 다시 맞춘다.

## 3. 화면

- **팀 줄**(`coop_hud.gd`): 우물 아래(터치 덱 바로 위)에 4칸 — 얼굴 · 이름(나는 `나`) · `생존`(초록) 또는 부활까지 남은 초 막대(주황). 내 칸은 노란 테. 칸을 누르면 그 동료를 본다(내가 쓰러져 있을 때).
- **동료 냥이**: 머리 위에 이름표. 동료의 소리·든 무기는 내지 않는다(효과음은 내 냥이 것만).
- **내가 쓰러지면**: 우물 가운데 "부활까지 n / 동료를 보는 중", 카메라는 선두(또는 고른 동료)를 따라간다.
- **결과창**: 제목 "모두 쓰러졌다!", 통계 세 열 = 팀 기록 · 최고 기록 · 쓰러짐(판 동안 쓰러진 횟수 합). 팀 줄은 결과창이 뜰 때 숨긴다.
- 계기판의 BEST·기록 갱신·우물의 금색 기록선은 **협동 최고 기록**을 쓴다(`main.gd._best_floor()` / `escape_board.gd._record_best()`를 협동 판이 덮는다).
- 문구는 `shared/locale/ui.csv`의 `COOP_*` 키.

## 4. 들어가는 길 (2026-12-09)

**아래 탭 `멀티` → 갈래 줄 `협동` → 협동 진입 화면 → `같이 오르기 시작`** (2026-12-09 원더 "대전, 협동은 각 멀티플레이 진입 화면으로 꾸며줘" → 같은 날 수정 "대전과 협동은 하나의 탭에서 관리"). 같은 날 오전의 플레이 탭 `냥이 협동` 카드 → 안내 창(`coop_pop.gd`) 흐름은 탭 개편으로 없앴다 — 안내 창의 내용이 진입 화면으로 옮겨 왔고 `coop_pop.gd` 는 파일만 남아 있다.

- **협동 진입 화면** (`mobile/coop/coop_lobby.gd`, 960×1660 — 화면이 낮으면 통째로 줄여 두 바 사이 가운데): 위에서 아래로
  1. 그림 `coop_hero.png` · 제목 `냥이 협동`, 제목 왼쪽에 노란 `순위` 버튼(대전 탭과 같은 자리)
  2. **내 기록 카드** — 팀 그림 · `우리 팀 최고 기록` n층(`CoopRules.best()`) · 오른쪽 상자 위 = 트로피(등급 그림 + `트로피 n` + `대전과 함께 쓰는 트로피`) / 아래 = `이번 주 순위` n위(서버, 없으면 `-`)
  3. 주황 `같이 오르기 시작` → `coop_main.tscn` 으로 바로 간다(1단계는 매칭 없이 나 + AI 셋, `title_mobile._start_coop()`)
  4. 규칙 카드 세 줄 — 팀 그림 `4마리가 한 우물에서` / 천사 냥이 `쓰러져도 8초 뒤 부활 (2초 무적)` / 유령 냥이 `모두 쓰러지면 끝`
  5. 팀 보상 판 — 보상 그림 · 오른쪽 위 `오늘 남은 보상` n/5 · `1층마다 코인 3` · `6층마다 트로피 +1 (최대 25)` · 30/60/100/150층 캔 칸(내 최고 기록이 닿은 칸은 노랗게) · `보상은 하루 5판까지 · 경험치는 매 판`
  값은 전부 `coop_rules.gd` 상수에서 읽는다. 배치 규칙은 [lobby.md](lobby.md) 11절.
- 판이 끝나 `타이틀로` 하면 로비 **멀티 탭 협동 갈래**로 돌아온다.
- 2단계(온라인)에서는 `같이 오르기 시작`이 매칭 대기 화면을 열게 바꾼다.

**그림** (힉스필드 `gpt_image_2_5` · 1:1 · medium · 참고 그림 냥이 4장 media id c1b617a3-a09b-495a-81b1-30c0a25c0ee1, 공통 꼬리는 [lobby.md](lobby.md) 9.1절과 같다). 4장 × 0.5 = **2크레딧** (생성 전 잔량 760.03). 원본·자르기 스크립트 `E:\WonderWheel\Games\CatTris\art_src\coop_hf_20261209\`(`*_raw.png`, `cut.py` — 흰 배경을 테두리에서부터 지우고 4% 여백 정사각, 저장소 밖). 넣은 뒤 `--import` → `tools/image_budget.py` → `--import`.

| 파일 | 내용 | job id |
|---|---|---|
| `shared/assets/ui/coop_hero.png` (640) | 색 블록 더미 위에서 치즈 냥이가 아래 크림 냥이를 끌어 올리고, 까망(선글라스)·회색이 앞발을 든다 | 16b8a97b-0564-4b32-98f2-b23287749e7d |
| `shared/assets/ui/coop_team.png` (256) | 냥이 넷이 어깨를 붙이고 가운데서 앞발 하이파이브 | f6d3e300-7e84-4d6f-8673-ace240c6b814 |
| `shared/assets/ui/coop_revive.png` (256) | 천사 고리·날개를 단 크림 냥이 | 826cd3eb-76f0-49a9-a658-cfeed92c8490 |
| `shared/assets/ui/coop_reward.png` (256) | 생선 통조림 + 발바닥 금화 더미 | 53d1029c-22dd-49a5-8b10-eab72df73ee4 |

프롬프트 앞부분: 오르기 `four square cats from the reference standing together on top of a small stack of colorful tetris blocks … the orange striped square cat reaching down … to pull up the cream square cat` · 팀 `four square cats … hugging shoulder to shoulder … paws raised together in a high-five` · 부활 `one cream square cat … golden halo ring … two tiny white angel wings` · 보상 `a red cat-food tin can with a fish label … three gold coins each stamped with a cat paw print`. 유령 냥이는 원래 있던 `ghost_cat.png`.

캡처: `res://tests/title_menu_shots.tscn` → `.tmp_shots/title_menu/coop_<가로>x<세로>.png`, `res://tests/mobile_shots.tscn -- --sizes=1080x1920 --only=coop` → `.tmp_shots/mobile/coop@*.png`. 회귀: `res://tests/test_mobile_layout.tscn`의 `coop page between the bars` · `coop start / rank apart`.

## 5. 구조 (1단계)

| 파일 | 하는 일 |
|---|---|
| `coop_main.tscn` | `mobile/ui/main_mobile.tscn` 상속. Main 스크립트 = `coop_main.gd`, Board = `coop_board.gd`, Board/Player = `coop_cat.gd` |
| `coop_main.gd` (extends `main.gd`) | 판 규칙 고정(무한 + 휴대폰 판 규칙 전부, 피버 없음), 팀 줄·카운트다운, 결과 정산(`_finish_coop`), 다시 하기 = 씬 다시 열기 |
| `coop_board.gd` (extends `EscapeBoard`) | 냥이 여럿, 선두 기준 판 판정, 쓰러짐·부활, 카메라. 판 코드는 `player` 하나만 다루므로 냥이마다 따로 봐야 하는 판정(깔림·묻힘·용암)은 `player`를 그 냥이로 잠깐 바꿔 끼워 원래 함수를 그대로 돌린다(`_swap`) |
| `coop_cat.gd` (extends `player.gd`) | 자리·이름·내 냥이인지·AI인지, 무적, 이름표. AI 동료의 머리(`_brain`) |
| `coop_hud.gd` | 팀 줄 · 카운트다운 · 부활 대기 안내 |
| `coop_rules.gd` | 수치·보상·하루 판 수·기록·오프라인 자리 구성 |
| `coop_lobby.gd` | 로비 `협동` 탭 진입 화면 (4절) |
| `coop_server.gd` · `coop_rank_view.gd` | 협동 랭킹 서버 호출 · 순위 팝업 (8절) |
| `coop_pop.gd` | 예전 협동 안내 창 — 2026-12-09 탭 개편 뒤로는 열지 않는다 |

`core/scripts/player.gd`는 입력·소리를 함수 넷(`_pressed`·`_just`·`_axis`·`_sfx`)으로 감쌌다 — AI 동료와 (2단계의) 원격 냥이가 이걸 덮어 입력을 넣는다. 혼자 판의 동작은 그대로다.

**AI 동료**(`coop_cat.gd`의 `_brain`, 0.16~0.34초마다 다시 생각): 발 위아래 8줄 안에서 열마다 디딜 곳을 찾아 점수를 매긴다 — 오르는 높이(4칸까지 크게, 그 위는 벽 점프로 시도), 거리, 그 위로 떨어지는 블록(9줄 안이면 크게 감점, 지금 자리가 위험하면 바로 다시 생각), 용암 근처 감점, 동료와 같은 열 감점(한 블록에 다 같이 깔리지 않게). 점프는 막히거나 오를 곳 가까이에서, 공중에서는 꼭대기 근처에서 이단 점프, 벽에 붙으면 벽 점프.

## 6. 온라인 (2단계 계획 — 아직 안 만듦)

대전의 WebRTC 4인 메시(`mobile/battle/battle_net.gd`·`battle_signal.gd`, 매칭 신호는 Supabase RPC)를 그대로 쓴다. 게임 서버는 없다(P2P).

- **판(블록 순서·떨어지는 열·용암·폭탄·격자 파괴)은 방장이 정하고** 일정 간격으로 나머지에게 보낸다. 블록 무작위는 시드를 나눠 같은 순서로 돌리고, 방장은 사건(블록 놓임·부서짐·폭탄)만 보낸다.
- **냥이 위치는 각자 자기 것이 정답**이다(내 화면에서 바로 반응해야 해서). 쓰러짐도 자기가 판정해 알린다. 남의 냥이는 받은 위치를 부드럽게 따라간다(`coop_cat`의 입력 함수를 덮어 받은 값으로 움직인다).
- **방장이 나가면** 다음 자리가 받아 둔 판 상태로 이어서 방장이 된다(대전의 방장 이어받기와 같은 순서). 나간 사람 자리는 AI 동료가 이어받는다.
- 매칭: 협동 큐(SQL 함수·테이블)를 대전과 따로 만든다. **운영 Supabase 에 실행하는 것은 원더가 말할 때만.** 20초 안에 4명이 안 차면 빈자리는 AI.
- 보상·기록은 각자 로컬에서 정산(대전처럼 과반 결과를 서버에 올리지는 않는다 — 협동은 다른 사람 몫을 빼앗지 않는다). 협동 랭킹 보드는 1단계에서 먼저 만들었다(8절).

## 7. 점검

```
godot --headless --fixed-fps 60 --path . res://tests/test_coop.tscn -- [--runs=3] [--seed=1] [--shots] [--trace]
```

- 규칙: 보상 구간, 트로피(6층마다 1 · 최대 25), 주간 순위 보상 표, 하루 보상 판 수, 4자리 구성
- 판(내 냥이도 AI로 돌린다): 냥이 4마리 · 끝까지 가서 살아 있는 냥이 0 · 쓰러짐 4번 이상 · 부활 간격 약 8초 · 층수 > 0 · 결과창이 뜸
- `--trace`: 쓰러짐마다 원인·위치를 찍는다. 시험 실행은 서버가 꺼진다(`platform/dev_run.gd`)

## 8. 협동 랭킹 (2026-12-09)

원더 "각 모드별로 랭킹을 관리해줘" → 대전 순위와 따로 협동 순위를 둔다. 같은 날 수정 "트로피는 함께 쓰고 랭크는 나눠져. 보상도 따로" → 순위표와 주간 보상은 대전과 따로(트로피만 함께, 2절). **순위 기준·보상 값은 Claude 제안(원더 확인 전)**.

| 항목 | 값 ⚠ |
|---|---|
| 기준 | **이번 주 팀 최고 층수**(판이 끝날 때 `board.best_height`). 같은 층이면 먼저 올린 사람이 위 |
| 주 | 대전·주간 랭킹과 같은 주(월요일 0시 KST, `week_id()`) — 주가 바뀌면 새 보드 |
| 주간 보상 | 대전(냥이 카드 + 캔)과 따로 **코인 + 캔**: 1위 1,000 · 20캔 / 2~3위 700 · 15 / 4~10위 500 · 10 / 11~30위 300 · 6 / 31~50위 200 · 3 (`CoopRules.RANK_PRIZES` = 서버 `coop_rank_prize()`). 대상 = 그 주 협동 판 3판 이상(`RANK_MIN_RUNS`) · 1층 이상 · 50위까지 |
| 정산 · 받기 | 월요일 0시 7분 KST cron `cattris-coop-weekly-settle` 이 `coop_settle_week(지난 주)` → `rewards` 행(mode `coop`). 멀티 탭 협동 갈래에 들어서면 `claim_coop_rewards()` 로 받아 지갑에 넣고 알림(`COOP_RANK_PRIZE`). 혼자 판 `claim_rewards()` 는 `battle`·`coop` 행을 건너뛴다 |
| 보기 | 협동 갈래 `순위` → 상위 10 + 내 위아래 10, 줄마다 그 순위의 주간 보상(코인 · 캔), 줄을 누르면 프로필 |
| 올리기 | `coop_main._finish_coop()` 이 `CoopServer.submit(floors)`(서버가 꺼져 있으면 아무것도 안 한다) |

- 서버: `server/supabase/ops/coop_rank.sql` — 표 `coop_scores`(user_id, week_id, floors, runs, name, cat, updated_at; RLS 켜고 정책 없음 = 함수로만) (+ 트로피 하루 판 수 `trophy_day`·`trophy_runs`) + 함수 `coop_trophy(f)` · `coop_submit(p_floors, p_name, p_cat)`(이번 주 최고만 남기고 판 수 +1, 하루 앞 5판이면 `battle_trophies` 를 올리고 `{trophy, delta}` 를 돌려준다) · `coop_rank_prize(rank)` · `coop_settle_week(w)` · `claim_coop_rewards()` · `claim_rewards()` 다시 정의(`coop` 제외) · cron · `coop_rank_board(p_top, p_near)`(이번 주 순위 jsonb). 같은 내용이 `server/supabase/schema.sql` 끝에도 있다. 혼자 판 `scores` 표는 모드 검사(`endless`·`classic`)와 주간 정산(골드·캔)이 묶여 있어 쓰지 않았다.
- **운영 Supabase(cattris)에 2026-12-09 실행했다**(원더 지시) — 함수 7개(`coop_submit`(jsonb) · `coop_rank_board` · `coop_trophy` · `coop_rank_prize` · `coop_settle_week` · `claim_coop_rewards` · `claim_rewards`(`coop` 제외)), `coop_scores` 트로피 열 2개, cron `cattris-coop-weekly-settle`(`7 15 * * 0`)를 확인했다.
- 클라: `mobile/coop/coop_server.gd`(`submit` — 서버 트로피로 맞춤 · `rank_board` · `claim_rewards`), `mobile/coop/coop_rank_view.gd`(대전 순위 팝업 `battle_rank_view.gd` 를 이어받아 값 칸은 층수, 상금 칸은 코인 · 캔). 문구 `COOP_RANK_*` · `COOP_LOBBY_*`.
