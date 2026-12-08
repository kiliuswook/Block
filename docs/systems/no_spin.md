# 회전·내리기 없음 (블록은 무작위 방향으로 나온다)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-09 |
| 게임 버전 | 0.1.0 |
| 상태 | 적용 (원더 2026-12-09 "블록 회전, 블록내리기를 제거하고 블록 생성시 회전방향을 랜덤하게 나오도록") |
| 적용 | 휴대폰 규칙 판 = 모바일 세로 · PC용 Google Play Games 가로 · 대전. **스테이지·무한·대전 모두**, 냥이 조준·턴·간편·기존 규칙 모두. PC(스팀·웹 가로)는 그대로 회전·낙하가 있다 |
| 스위치 | `GameState.no_spin_rules`(지금 `true`, 저장하지 않음). `false`면 예전 조작이 그대로 돌아온다 |

## 1. 바뀐 것

| | 예전 | 지금 |
|---|---|---|
| 회전 | 회전 버튼 · 키보드 Z/X · 패드 LB/RB (표준 SRS) | **없음**. 회전 키를 눌러도 아무 일도 없다 |
| 블록 방향 | 늘 기본 방향(0)으로 나온다 | **나올 때 네 방향 중 하나를 무작위로** 정한다(O는 늘 0). 정해진 방향은 바뀌지 않는다 |
| NEXT 카드 | 기본 방향으로 그림 | **나올 방향 그대로** 그린다. NEXT 에서 우물로 날아가는 조각(`piece_flyer`)도 그 방향 |
| 블록 차례 끝내기 | `바로 내리기` 버튼 또는 제한 시간 | **제한 시간(`turn_time()`, 6초 → 최소 3초)으로만** 끝난다 |
| 냥이 차례 | `빨리 내리기`를 누르는 동안 4배 낙하 | 없음. 놓은 블록은 정해진 속도(`_fall_interval()`)로 떨어진다 |
| 기존 규칙 두 번 누르기 하드드롭·착지 즉시 고정 | 낙하 키 | 없음 |
| 아래 덱 | ◀▶ 패드 + 회전 + 낙하 + 점프 | **◀▶ 패드 + 점프 둘뿐** (턴 규칙의 블록 차례는 패드 하나) |
| 버튼 배치 화면 | 버튼 4개 | **패드 · 점프 2개** (`TouchLayout.nodes()`) |
| Play PC 가로 조작 안내 카드 | 회전·낙하 줄 포함 | 회전·낙하 줄을 뺀다 |

무작위는 판마다 다르다(`randi()`, 7-bag 순서와 따로). 블록 종류 순서는 그대로 7-bag 이다.

## 2. 코드

| 파일 | 맡는 일 |
|---|---|
| `core/autoload/game_state.gd` | 스위치 `no_spin_rules` |
| `core/scripts/main.gd` `_rules_now()` | 판 규칙 `no_spin` = 스위치 && 휴대폰 판. `_layout_touch()`가 `RotateButton`·`DropButton`을 빼고 입력도 끈다. NEXT 카드에 판을 물린다 |
| `core/scripts/escape_board.gd` | `no_spin` · `next_rot` · `_roll_rot()`(무작위 방향) · `_spawn_piece()`(NEXT 방향 그대로 낸다) · `_try_rotate()` 막기 · 낙하 키는 모두 `_drop_tap()`/`_drop_held()`를 거쳐 `no_spin`이면 거짓 |
| `core/scripts/player.gd` | 낙하 키로 풍선 바람 빼기(`fast_fall`)도 막는다 |
| `core/scripts/next_preview.gd` · `piece_flyer.gd` | 회전판을 받아 그린다 |
| `core/scripts/touch_layout.gd` · `touch_layout_editor.gd` | 편집 화면 버튼 목록 `nodes()` |
| `mobile/battle/battle_main.gd` · `ai_player.gd` | 대전도 켠다. AI 도 나온 무작위 방향 그대로 자리만 고르고(돌리지 않는다), 사람처럼 제한 시간이 다 돼야 놓는다 |
| `core/scripts/run_suspend.gd` | 이어하기 규칙 키에 `no_spin` (예전 저장은 지금 설정을 따른다) |

## 3. 리플레이·대전 검증

- 리플레이: 프레임마다 지금 블록의 회전판(`Rc.PR`)이 원래 기록돼 다시 보기는 그대로 맞는다. NEXT 칸(`Rc.NEXT`)의 4비트 위에 다음 회전판을 더 적는다(`종류 | 회전 << 4`) — 예전 기록은 0 이라 그대로 열린다. 기록의 `rules`에 `no_spin`.
- 대전 검증(`battle_verify.gd`)은 블록 종류·자리·지운 줄만 보고 회전판은 보지 않아 무작위 방향과 부딪히지 않는다.

## 4. 영향 (관찰)

- 회전이 없어 줄을 맞추기가 크게 어려워졌다. 대전 AI 4명 한 판 시뮬레이션(`test_battle` 판, 씨앗 4242): 예전 조작은 누군가 5줄 이상 지우는데, 회전 없음에서는 한 판 최고 2줄 · 전체 3줄로 공격(방해 줄)이 거의 오가지 않았다.
- 블록 차례마다 제한 시간을 다 기다려야 한다(지금 6초에서 시작, 20초마다 줄어 최소 3초).
- 수치(제한 시간·대전 공격 규칙)는 그대로 두었다 — 조정은 원더 결정 대기.

## 5. 점검

- `res://tests/test_no_spin.tscn` → `ALL TESTS PASSED` (냥이 조준·턴 × 스테이지·무한: 덱에 회전·낙하 없음 · 회전 키·낙하 키 무시 · 제한 시간으로 차례 끝 · NEXT 방향 그대로 · 네 방향 무작위 · O 는 0 · 편집 화면 2개 · 대전 AI 방향 유지)
- 예전 조작 시험(`test_turn`·`test_aim`·`test_simple`·`test_touch`·`test_battle`·`touch_layout_shots`)은 첫 줄에서 `no_spin_rules = false`로 끄고 돈다.
- 캡처 `res://tests/aim_shots.tscn` → `.tmp_shots/aim/aim_sheet.png` (덱에 패드·점프만, NEXT 가 돌아간 방향)
