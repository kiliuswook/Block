# 협동 모드 (같이 오르기)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-10 (**판 난이도 앞당김** — 대전과 같은 식, 1절 난이도 줄 · 협동 규칙 버전 2 · 판 순위 골드·경험치 — 대전과 같은 표, 원더 · **2단계: 온라인 매칭·판 동기화 6절** — 원더 "협동모드도 멀티플레이로 매칭되어야해", 운영 서버 SQL 적용 전) · 2026-12-09 (4차: 팀 줄 남은 부활 하트·탈락 알림 띠·쓰러짐 상자 정리 3절 · 1단계: 오프라인 판 — 나 + AI 동료 3명 · 로비 `멀티` 탭 한 화면 4절 · 멀티 순위 하나 8절 · **3차: 부활 2번(3초)·탈락 순위·마지막 1마리면 끝 1절, 순위별 트로피(대전과 같은 식) 2.1절, 보상 = 대전과 같음 2절**) |
| 게임 버전 | 0.1.0 |
| 상태 | **1단계 끝**. 로비 입구: 아래 탭 `멀티` → `냥이 협동` 카드(4절). 멀티 순위(8절)는 운영 서버에 적용 끝(2026-12-09). 온라인(2단계)은 설계만(6절) |
| 플랫폼 | 모바일 세로만. PC(가로)에는 없다 |
| 코드 | `mobile/coop/` (전부 class_name 없음 — preload) |
| 회귀 테스트 | `res://tests/test_coop.tscn` → `ALL TESTS PASSED` (7절) |
| 캡처 | 결과창: `res://tests/battle_shots.tscn -- --only=coop_result` · 판: `res://tests/test_coop.tscn -- --mobile --shots` (창 필요) → `.tmp_shots/coop/m_coop_play_0.png` · `m_coop_down_0.png` · `m_coop_result_0.png` |

원더 요청(2026-12-09): 대전이 아니다. 모든 유저가 같은 판에서 함께 살아남는다. 모두 쓰러지면 끝. 기록에 따라 보상. 쓰러진 유저는 x초 뒤 부활. 서버 없는 P2P.

**⚠ 표시가 붙은 값은 모두 제안값이다** (원더가 정하지 않았다). 고치기 쉬운 곳은 `mobile/coop/coop_rules.gd` 머리의 상수다.

## 1. 규칙

| 항목 | 값 |
|---|---|
| 판 | 무한의 계단 우물 하나를 모두가 같이 쓴다. 우물 폭·블록·용암 곡선·폭탄·무기 스킬·공중 동작은 혼자 하는 무한(모바일 규칙 판)과 같다. 방해 요소 셋(가시 블록·번개·불덩이, 2026-12-09 — [hazards.md](hazards.md))도 나온다. 폭탄·방해 요소는 살아 있는 냥이 중 하나를 노리고, **맞은 냥이는 쓰러진다**(12-09 원더 "폭탄이 터지면 즉시 사망" — 예전엔 튕김) — 휴대폰 판 규칙(`no_spin`: 블록은 무작위 열·방향에서 바로 떨어지고 유저는 냥이만 조작) |
| 난이도 앞당김 (2026-12-10 원더 "4인 유저들의 평균 점수를 기준으로 게임 난이도가 자동 조절") | 대전과 같은 식 — 판 4명의 평균 트로피로 판이 이미 몇 층 오른 것처럼 출발한다(1000 이하 0층, 60점마다 1층, 최대 25층). 혼자 판(AI 동료)은 평균 = 내 트로피, 온라인 판은 서버가 준 트로피. 용암·폭탄·방해 요소는 층수 + 앞당김, 블록 간격은 판 시간 + 앞당김 × 5초. 트로피 식(판 순위)과는 맞물리지 않는다. 협동 규칙 버전 `CoopRules.PROTO` 1 → 2 — [match_difficulty.md](match_difficulty.md) |
| 인원 | 4명 ⚠ (`PLAYERS`). 빈자리는 AI 동료 |
| 우물 폭 | 혼자 판과 같은 10칸 ⚠ (넓히지 않았다 — 4마리가 서기에 좁지 않았다) |
| 선두 | 살아 있는 냥이 중 가장 높은 냥이. **판의 기준은 선두다**: 블록이 나오는 줄, 화면 위 넘침, 용암이 따라붙는 최대 거리(`LAVA_MAX_GAP`), 폭탄이 떨어지기 시작하는 높이, 층수 기록. 카메라만 내 냥이를 따라간다 |
| 쓰러짐 | 그 냥이만 빠진다 — 깔림·격자에 묻힘·용암·폭탄·방해 요소. 판 전체가 넘치면(블록이 나올 자리가 막힘) 모두 쓰러진다 |
| 부활 | **한 판에 2번까지**(`MAX_REVIVES`, 2026-12-09 원더). 쓰러진 뒤 **3초**(`REVIVE_TIME`, 원더 — 예전 8초) 뒤 선두 곁(선두 자리 바로 위)에서 살아나 위로 살짝 튀어 오른다(`REVIVE_POP`). 부활 직후 2초 ⚠ 무적(`INVULN_TIME`): 깔림·용암에 쓰러지지 않고, 용암에 닿으면 수면 위로 밀어 올린다. 깜빡여서 보인다. 남은 부활 수는 `coop_board.revives[자리]` |
| 탈락 | 부활을 다 쓰고 또 쓰러지면 **탈락**(원더 "완전히 사망하면 마지막 순위로 기록"). 그 냥이의 판 순위 = 그때 탈락하지 않은 냥이 수(자기 포함) — 먼저 탈락할수록 아래(4위 → 3위 …). `coop_board.out_place[자리]`, 냥이에는 `out` |
| 끝 | **탈락하지 않은 냥이가 1마리만 남으면** 그때 기록으로 판이 끝난다(원더 "마지막 유저 1명이 남으면 현재 기록으로 게임 종료" — 그 냥이가 1위). 살아 있는 냥이가 한꺼번에 0이 돼도 끝난다(판 전체 넘침 — **블록 아웃**: 선두 화면 맨 윗줄에서 나온 새 블록이 막혔거나 한 칸도 못 내려오거나 쌓인 블록이 그 줄 위로 넘으면 즉시, 부활 없이, 2026-12-10 원더 [topout.md](topout.md), 또는 모두가 같은 순간 쓰러짐 — 부활할 선두가 없다). 그때 남은 냥이끼리는 높이 오른 순 |
| 시작 | 3·2·1 카운트다운(`COUNTDOWN`) 동안 판이 멈춰 있고 "함께 버텨요!" |
| 기록 | 팀 층수 = 판의 층수(`best_height`, 선두 발 기준 + 줄로 얻은 층). 협동 최고 기록은 따로 둔다(`user://coop.cfg` ⚠ — 클라우드 세이브에 들어가지 않는다. 랭킹 보드도 아직 없다) |
| 하루 판 수 | 제한 없음 ⚠ (보상 판 수 제한도 없앴다 — 2절) |
| 이어하기 | 없다 (`_can_suspend()` 거짓) |
| 리플레이 | 기록하지 않는다 |

## 2. 보상 — 대전과 같다 (2026-12-09 원더 "대전, 협동 모두 같은 보상을 받도록 수정. (캐릭터)")

판이 끝나면 **판 순위**(1절 탈락 순서)로 대전과 같은 보상을 준다 — `BattleReward.award_match(place, false)`(battle.md 10절).

| 항목 | 값 |
|---|---|
| 판 순위 카드 | 이번 주 대전 냥이 카드 1위 2장 · 2위 1장 · 3·4위 0장, 한 주 30장까지 — **대전과 함께 센다**. 단계가 오르면 로비에서 해금 팝업(대전과 같다) |
| 주 끝 등급·주간 랭킹 | 대전과 같다 — 판 수(10판·5판)와 순위가 대전+협동 하나(8절) |
| 트로피 | 2.1절. 결과창 트로피 칸(대전과 같은 결과창, 2026-12-10)에 전 → 후 · 증감 |
| 골드·경험치 | **대전과 같은 판 순위 표**(2026-12-10 원더 "대전, 협동 모두 결과시 일정 골드와 경험치") — 1위 60 G·60 · 2위 40·45 · 3위 25·35 · 4위 15·25 (제안값, [battle.md](battle.md) 3.5절 `pay_match`). VIP 는 골드·경험치 2배. 예전 층수 경험치(`Account.run_xp`)는 뺐다. 결과창 골드·경험치 줄에 숫자가 올라가며 보인다 |
| 금 블록 | 판 중에 부순 금은 혼자 판처럼 그 자리에서 지갑에 들어간다 |
| 없앤 것 | 팀 층수별 골드(층 × 3)·캔(30/60/100/150층)·하루 5판 한도(`reward_for`·`CAN_TIERS`·`DAILY_REWARD_RUNS`·`take_reward_run`), 협동 보상 팝업 `coop_reward_info.gd` — 선물 아이콘은 대전과 같은 `멀티 보상` 팝업(`battle_reward_info.gd`)을 연다 |

### 2.1 협동 트로피 — 순위별 (2026-12-09 원더 "순위별 트로피 보상")

판 순위(1~4위)로 **대전과 같은 식**을 쓴다: `CoopRules.trophy_delta(mine, place)` → `BattleRules.trophy_delta(mine, place, opp)` = 기본 [+30, +10, −10, −25] + 보정 (동료 평균 − 내 점수)/25 (±10), **AI 동료 몫은 절반**, 브론즈(1200 미만)는 잃을 때 절반, 0 아래 없음. 1단계 동료는 모두 AI 라 opp = 내 트로피의 AI 셋 → 보정 0, 몫 절반.

| 내 트로피 | 1위 | 2위 | 3위 | 4위 |
|---|---|---|---|---|
| 1000 (브론즈) | +15 | +5 | −3 | −6 |
| 1600 | +15 | +5 | −5 | −13 |

- 판 순위: 탈락한 냥이는 탈락 때 순위(`out_place`), 끝까지 남은 냥이끼리는 판 동안 **가장 높이 오른 층** 순(같으면 덜 쓰러진 쪽, 그래도 같으면 나를 앞에) — `CoopRules.final_place(out_place, peaks, downs, seat)`. 높이는 `coop_main._track_peaks()` 가 매 프레임 잰다. 포기하기로 나가면 4위.
- 서버 `coop_delta(mine, f, place)` = `battle_delta(mine, place, [mine×3], [AI×3])` — `ops/coop_place_trophy.sql`, **운영 Supabase 에 2026-12-09 실행·확인**(Claude, SQL Editor): 1000·1위 15 · 1000·4위 −6 · 1600·2위 5 · 1600·4위 −13 (앱 테스트와 같음). `f`(층수)는 더 쓰지 않지만 `coop_submit` 인자를 바꾸지 않으려 남겼다.
- 예전(같은 날 2차) 팀 몫(목표 층수 대비 ±10) + 팀 안 순위 몫(+8/+3/−3/−8)은 없앴다.

트로피 저장: 기기 값(`trophy_store.gd` `add()`)을 먼저 바꾸고, 서버가 켜져 있으면 `coop_submit(p_floors, p_place, …)` 이 서버에서 같은 식으로 다시 계산해 `battle_trophies` 를 바꾸고 돌려준 값으로 기기를 맞춘다(`Store.sync_server`). 서버는 앞 판과 45초 안에 낸 판은 0 으로 친다(같은 판 두 번 내기 막기). 협동 판은 이번 주 멀티 판 수에도 들어간다(`award_match` 가 센다).

AI 동료 셋(1단계)의 실험값(부활 2번·3초): 10~20층, 20~50초 (`test_coop.tscn --runs=3`).

## 3. 화면

- **팀 줄**(`coop_hud.gd`): 우물 아래(터치 덱 바로 위)에 4칸 — 얼굴 · 위 줄 이름(나는 `나`) · 아래 줄 상태: 살아 있으면 **남은 부활 하트**(`art_heart.png` × 2, 쓴 것은 흐리게, 다 쓰면 빨간 `마지막`), 쓰러졌으면 부활 막대 + 남은 초(한 줄에 나란히), 탈락이면 `탈락 · n위`(회색 칸). 내 칸은 노란 테. 칸 안 자리는 안쪽 여백 12 + 줄 높이([art/ui_spacing.md](../art/ui_spacing.md)). 칸을 누르면 그 동료를 본다(내가 쓰러져 있을 때).
- **탈락 알림 띠**: 동료가 탈락하면 우물 위쪽(계기판 아래)에 `<이름> 탈락 · n위` 띠가 2.4초 뜬다(여럿이면 아래로 쌓임, 최대 3). 내 탈락과 판이 끝나는 마지막 탈락은 띄우지 않는다 (2026-12-09 원더 "룰 변경으로 인한 UX 개선").
- **동료 냥이**: 머리 위에 이름표. 동료의 소리·든 무기는 내지 않는다(효과음은 내 냥이 것만).
- **내가 쓰러지면**: 우물 가운데 상자(600×300)에 위에서부터 `부활까지` · 큰 숫자 · `부활 n번 남음`(이번이 마지막 부활이면 노란 `마지막 목숨! 또 쓰러지면 탈락`) · `동료를 보는 중`. 탈락이면 `탈락` · `n위` · `내 순위가 정해졌어요`. 카메라는 선두(또는 고른 동료)를 따라간다.
- **결과창 (2026-12-10 대전 결과창으로 바꿈)**: 대전과 같은 `battle_result.gd` 를 협동 갈래(`coop: true`)로 연다 — 큰 글자 `n등`(팀 안 판 순위) · 둘째 줄 `팀 기록 n층`(신기록이면 금색 + `☆ 신기록 달성! ☆`) · 팀원 네 줄(판 순위 순, 오른 최고 층 · `탈락` · `AI` · `나`, `coop_main.result_rows()`) · 트로피 칸 · 대전 냥이 카드 칸 · 골드·경험치 줄 · [로비로] [다시 도전]. 칸들이 차례로 튀어나오는 등장 연출은 [result_fx.md](result_fx.md). 예전 결과 팝업(`death_popup.gd`, 쓰러짐 수 · 레벨업 팝업)은 협동에서 안 쓴다. 팀 줄은 결과창이 뜰 때 숨긴다.
- 계기판의 BEST·기록 갱신·우물의 금색 기록선은 **협동 최고 기록**을 쓴다(`main.gd._best_floor()` / `escape_board.gd._record_best()`를 협동 판이 덮는다).
- 문구는 `shared/locale/ui.csv`의 `COOP_*` 키.

## 4. 들어가는 길 (2026-12-09)

**아래 탭 `멀티` → `냥이 협동` 카드의 `같이 오르기 시작`** (2026-12-09 원더 2차 "멀티 플레이에 대전/협동을 탭으로 나누지 말고 하나로 합쳐줘" — 같은 날 오전의 협동 갈래·`coop_lobby.gd` 는 없앴다). 화면 배치는 [lobby.md](lobby.md) 10절.

- 카드: `coop_hero.png` · `냥이 협동` · `4마리가 함께 오르는 팀 승부` · `오늘 남은 보상 n / 5` · 초록 `같이 오르기 시작` → 매칭 대기 화면(대전과 같은 `matching_overlay.gd`, 제목 `COOP_SEARCHING`) → `coop_main.tscn`. 10초 안에 4명이 안 차면 빈자리는 AI(6절).
- 카드 왼쪽 위 **? 아이콘** → 협동 설명 팝업(`mobile/ui/multi_mode_info.gd`): 규칙 세 줄(팀 그림 `4마리가 한 우물에서` / 천사 냥이 `쓰러져도 3초 뒤 부활 (2번까지)` / 유령 냥이 `마지막 한 마리가 남으면 끝`) + `순위별 트로피` 1~4위 칸(지금 내 트로피로 계산한 값, 2.1절).
- 멀티 탭 위 줄 **`보상` 버튼**(대전·협동 하나, 2026-12-10 원더 — 예전 카드 오른쪽 위 선물 아이콘) → 대전과 같은 `멀티 보상` 팝업(`battle_reward_info.gd` — 판 순위 카드 · 주 끝 등급 · 주간 랭킹). 협동 카드 아래 줄은 `팀 최고 기록 n층`.
- 값은 전부 `coop_rules.gd` 상수에서 읽는다. 판이 끝나 `타이틀로` 하면 로비 멀티 탭으로 돌아온다.
- 결과창 `다시 하기`도 매칭부터 다시 한다(`coop_rematch` 메타 → 타이틀이 매칭 화면을 연다).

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
| `coop_hud.gd` | 팀 줄(남은 부활 하트) · 카운트다운 · 부활 대기·탈락 안내 · 탈락 알림 띠(`toast()`) |
| `coop_rules.gd` | 수치·보상·하루 판 수·기록·오프라인 자리 구성 |
| `coop_online.gd` | 온라인 판: 연결·방장·판 흐름 보내기/받기·이어받기 (6절) |
| `coop_server.gd` · `coop_rank_view.gd` | 협동 랭킹 서버 호출 · 순위 팝업 (8절) |
| `coop_pop.gd` | 예전 협동 안내 창 — 2026-12-09 탭 개편 뒤로는 열지 않는다 |

`core/scripts/player.gd`는 입력·소리를 함수 넷(`_pressed`·`_just`·`_axis`·`_sfx`)으로 감쌌다 — AI 동료와 (2단계의) 원격 냥이가 이걸 덮어 입력을 넣는다. 혼자 판의 동작은 그대로다.

**AI 동료**(`coop_cat.gd`의 `_brain`, 0.16~0.34초마다 다시 생각): 발 위아래 8줄 안에서 열마다 디딜 곳을 찾아 점수를 매긴다 — 오르는 높이(4칸까지 크게, 그 위는 벽 점프로 시도), 거리, 그 위로 떨어지는 블록(9줄 안이면 크게 감점, 지금 자리가 위험하면 바로 다시 생각), 용암 근처 감점, 동료와 같은 열 감점(한 블록에 다 같이 깔리지 않게). 점프는 막히거나 오를 곳 가까이에서, 공중에서는 꼭대기 근처에서 이단 점프, 벽에 붙으면 벽 점프.

## 6. 온라인 (2단계, 2026-12-10)

원더 "협동모드도 멀티플레이로 매칭되어야해". 대전의 WebRTC 4인 메시(`mobile/battle/battle_net.gd`·`battle_signal.gd`, 연결 신호는 Supabase RPC)를 그대로 쓴다. 게임 서버는 없다(P2P). 프로토콜 번호 `CoopRules.PROTO` = 2(2026-12-10 판 난이도 앞당김, 1 = 첫 온라인 — 다르면 같은 판에 묶이지 않고, 연결 뒤 `hi` 에서도 끊는다).

### 6.1 매칭

| 항목 | 값 ⚠ (Claude 제안) |
|---|---|
| 줄 | `coop_queue`(대전 줄과 따로). 같은 `ver`(PROTO)끼리만, 트로피 범위 없음 |
| 판 만들기 | 4명이 모이거나 가장 오래 기다린 사람이 **10초**를 넘기면 — 빈자리는 AI(트로피 = 사람 평균 ±120, 이름·냥이는 판 시드로) |
| 판 기록 | `battle_matches` 에 `kind='coop'` 한 줄(연결 신호 표를 대전과 같이 쓴다) |
| 오래된 줄 | 판 없이 90초 · 판이 있어도 15분 지나면 지운다 |
| 서버 없음·로그인 없음·실패 | 바로 오프라인 판(나 + AI 셋) |

- 서버: `server/supabase/ops/coop_match.sql`(같은 내용이 `schema.sql` 맨 끝) — `coop_queue_join(p_name, p_cat, p_ver)` · `coop_queue_poll()` → `battle_match_info` 와 같은 모양 · `coop_queue_leave()`. ****2026-12-10 운영 Supabase `cattris` 에 실행함**(표 `coop_queue` · 함수 `coop_queue_join`·`coop_queue_poll`·`coop_queue_leave` 확인).** 실행 전에는 줄에 못 들어가 늘 오프라인 판이 된다.
- 클라: `matchmaker.gd` 의 `coop` 스위치(줄·RPC만 다르고 대기 화면·타임아웃은 대전과 같다), `CoopServer.join/poll/leave`, `CoopRules.online_setup(info)` → 자리 순서대로 사람 다음 AI.

### 6.2 판 동기화 — 방장이 판, 냥이는 각자

- **판(블록·떨어지는 덩어리·용암·폭탄·방해 요소·쓰러짐·부활·탈락·끝)은 방장 하나가 돌린다.** 방장 = 연결된 사람 중 가장 낮은 자리. 나머지는 판을 꼭두각시로 두고(`board.puppet`) 방장이 보낸 것을 그린다.
- 방장은 리플레이 기록 v2(`escape_board` 의 `rec_frames`·`rec_events`·`rec_fx`)를 그대로 흐름으로 쓴다: **0.1초마다 `st`** 한 통 = 판 상태 한 줄 + 격자 바뀐 칸 + 연출 + 떨어지는 덩어리 + 냥이마다 [살아 있음·쓴 목숨·부활 남은 시간·무적] + AI 냥이 위치 + 방해 요소. 받는 쪽은 `replay_driver` 와 같은 방식으로 적용한다(`coop_online._apply_st`).
- **냥이 위치는 각자 자기 것이 정답**(내 화면에서 바로 반응). 0.05초마다 `s`(위치·속도·상태 비트)를 모두에게 보내고, 남의 냥이는 받은 값을 0.25초 앞까지 내다보며 부드럽게 따라간다(160px 넘게 벌어지면 바로 옮김, `coop_cat._remote_step`).
- 쓰러짐 판정은 방장이 한다(깔림·용암·폭탄). 방장이 `dn`(자리·탈락·순위·남은 수) · `up`(부활 자리) · `end`(최종 순위)를 보낸다.
- 손님의 판 건드리기(격자 부수기·블록 밀기·무기)는 방장에게 `brk`·`shv`·`wf` 로 부탁하고, 방장이 그 냥이로 바꿔 끼워(`as_cat`) 실행한 결과가 흐름으로 돌아온다. 무기 쿨·결과는 `wr` 로 답한다.
- **방장이 나가면**(10초 동안 소식 없음 또는 연결 끊김) 남은 가장 낮은 자리가 받아 둔 판으로 이어서 방장이 된다. **나간 사람 자리는 AI 동료가 이어받는다**(`ai` 알림, 팀 줄에 탈락 띠 `COOP_NET_LEFT`).
- 시작: 모두 연결되면 방장이 `go` → 3·2·1. 10초 안에 다 안 붙으면 붙은 사람끼리(못 붙은 자리는 AI), 16초까지 `go` 가 없으면 혼자(오프라인) 시작. 기다리는 동안 팀 줄에 `COOP_NET_WAIT`.

### 6.3 정산·한계

- 보상·트로피는 각자 내 판 순위로 로컬 정산(`coop_submit`, 8절). 동료 트로피 몫은 사람·AI 구분 없이 `trophy_delta` 의 같은 식(대전과 같은 AI 절반은 AI 자리만).
- 한계(알고 둔 것): 서버 `coop_submit` 은 동료가 AI 라고 보고 트로피를 계산한다 · 판에서 캔 광석 골드는 방장 지갑에만 들어간다 · 손님이 무기를 쓸 때 진동이 방장 폰에서도 울린다.

### 6.4 시험

```
python tools/coop_net_test.py [--humans 2|3|4] [--time 45] [--kill-host 8] [--kill 2:8] [--window --shot 2,9]
```
Godot 를 사람 수만큼 띄워 WebRTC 로 잇는다(연결 정보는 빈 폴더로, `tests/coop_net_peer.tscn`, 저장은 임시 APPDATA, 결과를 서버에 안 올림). 따라가는 기기의 격자를 같은 판 시간(±0.25초)의 방장 격자와 견준다.

| 2026-12-10 결과 | |
|---|---|
| 사람 2 + AI 2 | 격자 178/178 일치, 쓰러짐·끝 같이 |
| 사람 3, 2번이 8초에 사라짐 | 남은 둘 192/192 일치, 2번 자리 AI |
| 사람 3, 방장(0번)이 8초에 사라짐 | 1번이 방장 이어받음, 2번 305/305 일치, 판 끝까지 |

## 7. 점검

```
godot --headless --fixed-fps 60 --path . res://tests/test_coop.tscn -- [--runs=3] [--seed=1] [--shots] [--trace]
```

- 규칙: 순위별 트로피(서버 확인 쿼리와 같은 값), 판 순위(`final_place`), 4자리 구성
- 판(내 냥이도 AI로 돌린다): 냥이 4마리 · 탈락하지 않은 냥이 1마리 이하(또는 한꺼번에 다 쓰러짐)로 끝 · 탈락 순위가 겹치지 않고 1위는 남은 냥이 · 탈락한 냥이는 부활을 다 썼다 · 부활 간격 약 3초 · 내 판 순위 1~4 · 층수 > 0 · 결과창이 뜸
- `--trace`: 쓰러짐마다 원인·위치를 찍는다. 시험 실행은 서버가 꺼진다(`platform/dev_run.gd`)

## 8. 멀티 순위 하나 (2026-12-09 2차)

원더 "대전/협동을 하나의 순위(트로피점수)를 함께 표현할 수 있잖아" → 같은 날 오전에 만든 협동 따로 순위(이번 주 팀 최고 층수)·협동 주간 보상(코인 + 캔)을 없애고 **대전 순위 하나**로 합쳤다. 값은 Claude 제안(원더 확인 전).

| 항목 | 값 ⚠ |
|---|---|
| 기준 | 대전 순위와 같은 줄 세우기 — 이번 주 **대전 판(battle_settled) + 협동 판(coop_trophy_log) 합쳐 5판 이상** 친 사람을 그 주 마지막 판 뒤 트로피 순(같으면 먼저 끝낸 사람). battle.md 11절 |
| 주간 보상 | **대전 주간 최종 랭킹 보상 하나**(냥이 카드 + 캔, `battle_rank_prize`)를 이 순위로 준다. 협동 따로 보상은 없다. 주 끝 등급 보상의 판 수(10판)도 대전+협동 |
| 정산 | 기존 대전 cron(`battle_settle_week`)이 새 기준으로 돈다. 협동 cron `cattris-coop-weekly-settle` 은 내렸다 |
| 보기 | 멀티 탭 `순위` → `멀티 순위` 팝업(`battle_rank_view.gd`) |
| 올리기 | `coop_main._finish_coop()` → `CoopServer.submit(floors, place)` → 서버 `coop_submit` 이 트로피를 바꾸고 `coop_trophy_log` 에 한 줄 |

- 서버: `server/supabase/ops/multi_rank.sql`(같은 내용이 `schema.sql` 맨 끝 "멀티 순위" 절) — 표 `coop_trophy_log`(user_id, floors, place, delta, trophy, created_at; 내 줄만 읽기) · 함수 `coop_delta(mine, f, place)` · `coop_submit(p_floors, p_place, p_name, p_cat)` → `{trophy, delta}` · `multi_week_last(w)`(그 주 대전·협동 판을 합친 사람마다 마지막 트로피·판 수) · `battle_rank_board` · `battle_settle_week` 다시 정의(대전+협동). 없앤 것: `coop_settle_week` · `coop_rank_board` · `claim_coop_rewards` · `coop_rank_prize` · `coop_trophy` · 협동 cron. 행은 지우지 않았다(`coop_scores` 는 그대로 남아 이번 주 최고 층수 기록을 계속 쌓는다).
- **운영 Supabase(cattris)에 2026-12-09 실행했다**(Claude, SQL Editor, 원더 "슈퍼베이스 작업 직접 진행"). 확인: 함수 5개 · `coop_submit` 인자 4개 · 협동 cron 0 · 대전 cron 1. `coop_delta` 는 같은 날 3차에 순위별 식으로 바꿨다(2.1절, `ops/coop_place_trophy.sql`).
- 앞서 실행한 `ops/coop_rank.sql`(오전)은 이 스크립트가 대신한다.
- 클라: `mobile/coop/coop_server.gd`(`submit` 만), `mobile/coop/coop_rules.gd`(`trophy_delta` · `final_place`). 문구 `COOP_INFO_*` · `COOP_OUT*` · `COOP_LIVES` · `COOP_CARDS` · `COOP_TROPHY_LOSS` · `COOP_STAT_PLACE` · `MULTI_*`.

### 그림 기록 — 남은 부활 하트 (2026-12-09)

| 파일 | 만든 법 |
|---|---|
| `shared/assets/ui/art_heart.png` (128) | 힉스필드 `gpt_image_2_5` · 1:1 · medium, 참고 그림 media c1b617a3-…(아이콘 공통 냥이 4장) + 아이콘 공통 꼬리 프롬프트. "고양이 귀 달린 빨간 하트 + 작은 천사 고리". job `31c0205e-eb5c-42bb-8dbd-c7ca2497ab03`. 원본·처리 `E:\WonderWheel\Games\CatTris\art_src\coop_heart_hf_20261209\`(`heart_raw.png`, `make.py`). 크레딧 659.86 → 약 0.5 |
