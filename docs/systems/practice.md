# 연습 모드

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-12 |
| 게임 버전 | 0.1.0 |
| 상태 | 적용 (원더 2026-12-12 "난이도 엄청 쉬운 연습모드를 추가해줘 · 연습모드는 1인으로 혼자 해. 보상은 없어") |
| 적용 | 모바일 규칙 판만 (`mobile/coop/`). PC(스팀·웹 가로)에는 없다 |
| 들어가는 길 | 로비 `멀티` 탭 → 냥이 서바이벌 카드의 흰 버튼 `연습 모드` ([lobby.md](lobby.md) 10절) |
| 회귀·난이도 시험 | `res://tests/test_practice.tscn` → `ALL TESTS PASSED` (`--runs= --cap= --skill= --shots`) |

원더가 정한 것은 **아주 쉬움 · 혼자 · 보상 없음** 셋이다. ⚠ 는 Claude 가 잡은 제안값이다.

## 1. 규칙

냥이 서바이벌([coop.md](coop.md))과 같은 우물·조작·무기 스킬을 쓰고 아래만 다르다. 쓰러지면 그 자리에서 끝난다(부활 없음).

| 항목 | 연습 모드 | 서바이벌 |
|---|---|---|
| 인원 | 나 혼자 (AI·매칭 없음) | 4명 |
| 블록 간격 ⚠ | 4.0초 고정 (`PRACTICE_GAP`) | 2.0초 → 0.8초로 짧아짐 |
| 블록 낙하 ⚠ | 한 칸 0.45초 고정 (`PRACTICE_FALL`) | 0.26초 → 0.12초 |
| 용암 ⚠ | 0층 3 · 50층 5 · 100층 7 px/초 (`PRACTICE_LAVA`, 사이는 곧게 이음) | 0층 12 · 50층 38 · 200층 80 |
| 블록이 떨어지는 자리 ⚠ | 낮은 쪽 절반 자리 중 무작위 (`low_cols`) — 바닥이 고르게 차오른다 | 모든 자리 중 무작위 |
| 방해 막대·폭탄·가시·번개·불덩이 ⚠ | 없음 | 있음 |
| 트로피에 따른 난이도 앞당김 | 없음 (누구나 같은 판) | 최대 25층 |
| 하루 판 수 제한 ⚠ | 없음 | 없음 |

깔림·용암·블록 아웃([topout.md](topout.md))은 서바이벌과 같다.

**난이도 확인 (2026-12-12)**: 같은 AI 냥이 하나를 12판씩 돌린 버틴 시간 중앙값 — 서투른 AI(실력 0.2) 연습 201초 · 서바이벌 규칙 32초, 중간 AI(0.6) 연습 197초 · 서바이벌 규칙 53초. 사람이 아닌 AI 로 잰 값이다.

## 2. 보상·기록 없음

골드(금 블록도 안 나옴)·캔·경험치·트로피·냥이 카드·최고 기록·순위·주간 판 수·업적 누적(플레이 횟수·지운 줄)에 아무것도 남지 않고 서버에도 올리지 않는다. `test_practice` 가 판 전후 저장 값을 견준다.

## 3. 화면

- 시작 3·2·1 아래 글: `보상 없이 편하게 연습해요!`
- 혼자라 팀 줄이 없고, 그만큼 우물이 아래로 넓다.
- 포기하기 확인 글: `연습이 여기서 끝나요. 기록과 보상은 남지 않아요.`
- 결과창(`death_popup.gd`): `연습 끝!` + 오른 층 · 버틴 시간 · 지운 줄. `다시 도전` = 바로 새 연습 판, `타이틀로` = 로비 멀티 탭.

## 4. 코드

| 파일 | 맡는 일 |
|---|---|
| `mobile/coop/coop_rules.gd` | `PRACTICE_*` 값 · `practice_setup()` (Engine 메타 `coop_setup` 의 `practice: true`) |
| `mobile/coop/coop_main.gd` | `practice` 갈래 — 규칙 끄기 · 팀 줄 없음 · `_finish_practice()` · `_restart()` |
| `mobile/coop/coop_board.gd` | `set_practice()` · `jam_on` |
| `core/scripts/escape_board.gd` | 스위치 `fixed_gap` · `fixed_fall` · `low_cols` · `no_ore` (기본은 꺼짐 — 다른 판은 그대로) |
| `mobile/ui/multi_lobby.gd` · `title_mobile.gd` | `practice_btn` → `_start_practice()` |
| `shared/locale/ui.csv` | `PRACTICE_*` |

캡처: `res://tests/test_practice.tscn -- --mobile --runs=0 --shots` (창 필요) → `.tmp_shots/practice/`.
