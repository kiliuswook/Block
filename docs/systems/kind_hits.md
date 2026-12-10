# 사망 판정 봐주기 — 살짝 걸친 깔림·폭탄은 산다

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-10 |
| 게임 버전 | 0.1.0 |
| 상태 | 적용 (원더 2026-12-10 "사망 판정을 너프 해줘. 폭탄이 터지거나 블록에 깔리는 경우 살짝 걸쳤을 때는 봐주도록") |
| 적용 | 모바일 규칙 판 = 대전 · 협동 (세로·Play PC). 대전 AI 도 폭탄은 같은 폭으로 본다. PC(스팀·웹 가로)는 예전 그대로 |
| 스위치 | 판 규칙 `kind_hits` (`main.gd` `_rules_now()` = 휴대폰 판, `battle_main.gd` 는 늘 켬) |

## 1. 규칙

냥이 몸은 50px 네모(`Player.SIZE`)다. 봐주기 판에서는 **몸 가장자리**가 걸친 것만으로는 죽지 않고, **몸 안쪽 네모**에 닿아야 죽는다.

| 사망 원인 | 예전 | 지금 (봐주기) | 값 |
|---|---|---|---|
| 폭탄 3×3 폭발 | 3×3 칸이 몸에 1px 만 걸쳐도 즉사 | 몸 가장자리 **14px** 를 뺀 안쪽(22px 네모)에 닿아야 즉사 | `EscapeBoard.KIND_BOMB` = 14 |
| 떨어지는 블록에 깔림 | 몸 가장자리 6px(`CRUSH_MARGIN`) 안으로 겹치고, 아래·옆으로 밀어낼 곳이 없으면 즉사 | 밀어낼 곳이 없어도 겹친 칸이 몸 안쪽(가장자리 **16px** 를 뺀 18px 네모)에 닿지 않았으면 산다. 블록은 그대로 스쳐 지나가고, 머리 위로 계속 내려와 깊이 파고들면 그때 깔린다 | `EscapeBoard.KIND_CRUSH` = 16 |
| 블록이 박힐 때 몸이 칸에 묻힘 | 8~128px 안에서 빈 자리로 못 옮기면 즉사 | 못 옮겨도 몸 안쪽이 칸에 닿지 않았으면 산다 | `KIND_CRUSH` |
| 대전 방해 막대 칸에 깔림 | 몸 가장자리 6px | 몸 가장자리 16px (`crush_margin()`) | `KIND_CRUSH` |

- 밀어내기(아래 우선, 옆은 한 칸까지)는 그대로 먼저 시도한다 — 봐주기는 밀어낼 곳이 없을 때 죽이기 전에 한 번 더 보는 것이다.
- 대전 AI(`ai_player.gd`)는 폭탄 거리 판정에서 같은 14px 를 뺀다. AI 깔림은 원래 위로 들어 올려 피하므로 그대로다.
- 용암·가시 블록·번개·불덩이·블록 아웃은 바꾸지 않았다.
- 14·16px 는 작업자 제안값이다.

## 2. 코드

| 파일 | 맡는 일 |
|---|---|
| `core/scripts/escape_board.gd` | `KIND_CRUSH`·`KIND_BOMB`·`kind_hits` · `_resolve_overlap_cells()` 끝의 봐주기(`_deep_overlap()`) · `_free_player_from_grid()` 봐주기 · `_bomb_explode()` 의 `grow(-KIND_BOMB)` · `crush_margin()` |
| `core/scripts/main.gd` | 판 규칙 `kind_hits` = 휴대폰 판 |
| `mobile/battle/battle_main.gd` | 대전은 늘 켠다 |
| `mobile/battle/battle_board.gd` | 방해 막대 깔림(`_ride_hits_cat`·`_bar_hits_cat`)이 `crush_margin()` 을 쓴다 |
| `mobile/battle/ai_player.gd` | AI 폭탄 거리에서 `KIND_BOMB` 를 뺀다 |

## 3. 점검

- `res://tests/test_kind_hits.tscn` → `ALL TESTS PASSED` (대전·협동 × 폭탄 8px 걸침 산다 / 24px 죽는다 · 밀어낼 곳 없는 깔림 10px 산다 / 30px 깔린다 · 봐주기를 끄면 같은 걸침에도 죽는다)
