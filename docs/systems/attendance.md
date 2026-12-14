# 출석체크

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-14 (원더 "출석체크 시스템 추가 — 기존 매일무료는 제거하고 출석체크로 변경" — 처음 만듦) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일(세로) 로비만. PC(보류)는 예전 충전 팝업의 `매일 캔` 그대로 |
| 상태 | 구현 끝(로컬 커밋). ⚠ 표시가 붙은 값은 **작업자 제안값** — 원더 확인 대기 |
| 코드 | 규칙·지급 `core/autoload/bm.gd` "출석체크" 절 · 저장 `GameState.attend_day`·`attend_streak`·`attend_total` · 팝업 `mobile/ui/attend_popup.gd` · 띄우기 `mobile/ui/title_mobile.gd` `_maybe_attend()` · 상점 카드 `mobile/ui/shop_page.gd` `_build_attend()` |

원더 요청(2026-12-14): 기존 매일 무료를 없애고 출석체크로 바꾼다. 하루 첫 접속에 출석체크 팝업이 뜨고, 매일 무료로 통조림 1개를 준다. 광고를 보면 통조림을 1~10개 더 준다(주사위를 굴려서). 7일 연속 출석하면 추가 보상.

## 1. 규칙

| 항목 | 값 | 출처 |
|---|---|---|
| 날마다 출석 보상 | 통조림 캔 **1** (`Bm.ATTEND_CANS`) | 원더 |
| VIP 출석 보상 | 캔 **10** (`VIP_DAILY_CANS`) — 예전 VIP 혜택 "매일 캔 10"(상점 매일 무료 버튼을 광고 없이 10개)이 매일 무료가 없어지면서 출석으로 옮겨 왔다. VIP 카드의 `캔 최대 360개`(바로 50 + 10 × 31일) 약속이 그대로 산다 | ⚠ 제안 |
| 출석 시각 | 팝업이 열리는 순간 자동으로 출석·지급(누를 버튼 없음). 오늘 칸에 체크 도장이 찍힌다 | ⚠ 제안 |
| 하루 기준 | **기기 날짜 0시** (`Bm.today()`) — 다른 광고 하루 상한·무료 뽑기와 같은 기준 | ⚠ 제안 |
| 보너스 주사위 | 출석한 날 하루 한 번. 보상형 광고를 끝까지 보면 주사위를 굴려 **나온 눈만큼 캔(1~10)** | 원더(1~10·주사위) |
| 주사위 모양 | 숫자 주사위 1개, 눈 1~10 (10면 주사위로 한 번에 1~10. 2개 합은 2~12라 범위가 안 맞아 쓰지 않음) | ⚠ 제안 |
| 주사위 확률 | 1: 20% · 2: 18% · 3: 15% · 4: 12% · 5: 10% · 6: 8% · 7: 6% · 8: 5% · 9: 3.5% · 10: 2.5% — 기댓값 **3.86캔/일** (`Bm.DICE_WEIGHTS`, 합 1000). 고르게(각 10%)면 기댓값 5.5 — 값 한 줄만 바꾸면 된다 | ⚠ 제안 |
| VIP 주사위 | 광고 없이 바로 굴린다 (bm.md "VIP는 광고 보상을 광고 없이" 규칙) | ⚠ 제안 |
| 7일 연속 덤 | 7일째 출석한 날 출석 캔에 더해 **캔 10 + 행동력 10** (`Bm.ATTEND_BONUS`) | 원더(7일), 내용 ⚠ 제안 |
| 연속이 끊기면 | 하루라도 건너뛰면 다음 출석은 **1일째부터** | ⚠ 제안 |
| 7일째 다음 날 | 다시 1일째 (7일 한 바퀴가 되풀이된다) | ⚠ 제안 |
| 게임 초기화 | 출석 기록은 지우지 않는다(초기화로 같은 날 다시 받지 못하게) | 작업자 |
| 클라우드 세이브 | 두 세이브 중 더 늦은 출석 날을 남긴다(`load_game`) — 받은 세이브가 오늘 출석을 지워 두 번 받지 못하게 | 작업자 |

판정 함수: `Bm.attend_on()`(모바일만) · `attend_done()`(오늘 했나) · `attend_streak()`(오늘이 연속 며칠째 — 출석 전이면 오늘 하면 될 값) · `attend_check()`(출석·지급, `{day, cans, bonus}`) · `dice_left()` · `claim_dice()`(광고 → 눈 → 캔) · `roll_dice()`. 테스트용 `Bm.dice_force`.

광고 자리: 주사위는 예전 상점 매일 캔과 같은 자리 `daily_can`(AdMob 단위 `rewarded_daily_can`, 안드로이드 `…/7758468762` · iOS `…/6069903994`)을 그대로 쓴다(`Bm.ATTEND_DICE := DAILY_CAN`, 하루 상한 1). 모바일에는 매일 캔 버튼이 없어 겹치지 않는다. 따로 집계하려면 AdMob 에 단위를 새로 만들어 자리 이름과 `project.godot` 값을 바꾼다.

## 2. 언제 뜨나

- 스플래시를 넘긴 뒤 로비가 서면 — 오늘 아직 출석하지 않았으면 팝업. 첫 닉네임 창이 떠 있으면 그 창을 닫은 다음.
- 판을 마치고 로비로 돌아왔을 때(자정을 넘겨 판을 끝낸 경우), 앱이 백그라운드에서 돌아왔을 때(`NOTIFICATION_APPLICATION_RESUMED`)도 같은 검사.
- 닫은 뒤 다시 보려면 상점 탭의 `출석체크` 카드 `열기`.
- `tests/` 시험·캡처 실행은 자동으로 띄우지 않는다(`-- --attend-ask` 로 켠다 — 다른 캡처를 가리지 않게).

## 3. 화면

출석체크 팝업 (`attend_popup.gd`, 카드 900×1420, 세로 화면은 통째로 키우고 블록 테까지 넣어 화면에 맞춘다 `_fit_rim()`):

1. **위 띠** (높이 120, 연노랑): 달력 그림 `art_attend.png` · `연속 출석 n일째` · `n일 더 오면 7일 선물!`(7일째면 `7일 연속 출석! 선물을 받았어요`).
2. **7일 칸** (4 + 3, 칸 높이 210, 사이 16): `n일` · 캔 그림 · `x1`(VIP `x10`). 받은 칸 = 연초록 + 오른쪽 위 체크 도장(`art_check.png` — 오늘 칸은 열 때 2.2배에서 찍혀 내려앉는다), 오늘 칸 = 노란 테, 7일째 = 두 칸 폭 분홍 칸에 선물 상자(`gift.png`) + 캔 x10 · 행동력 x10 + `+ 출석 캔 x1`.
3. **보너스 주사위 판** (높이 540, 회색): `보너스 주사위` · `하루 한 번 굴려서 통조림 1~10개` · 고양이 귀 주사위(`art_dice.png`, 236, 앞면에 눈 숫자 — 굴리기 전 `?`) · 노란 `▶ 굴리기 [캔] 1~10` 광고 버튼(VIP 는 광고 아이콘 없음). 굴리면 1.4초 동안 흔들리며 튀고 눈이 점점 느리게 바뀌다 멈추고(멈출 때 한 번 커졌다 돌아옴) 아래에 `[캔] 통조림 +n개`, 버튼은 회색 `오늘 주사위 끝`. 다시 열었을 때 이미 굴렸으면 앞면에 체크. 광고가 실패하면 안내 줄이 빨간 한 줄로 바뀐다.
4. **[확인]** (초록, 폭 전체).

간격: 안쪽 여백 18 · 칸 사이 16 · 판 사이 24 이상 (`docs/art/ui_spacing.md`). 흰색(`WHITE`) 바탕은 블록 스킨 카드(귀·테)로 그려져 다음 칸을 덮어서 앞으로 올 칸은 크림색(`fffaf0`)을 쓴다.

상점 탭(`shop_page.gd`): 예전 `매일 무료` 절(매일 캔 광고 버튼) 자리에 `출석체크` 절 — 회색 카드(132) 안 달력 그림 · `연속 출석 n일째` · `오늘 보너스 주사위가 남았어요`/`내일 또 만나요` · 노란 `열기`. 아래 탭 `상점`의 알림 점 = 오늘 주사위가 남았을 때(예전: 매일 캔을 안 받았을 때).

## 4. 그림

| 파일 | 생성 | 기록 |
|---|---|---|
| `shared/assets/ui/art_dice.png` (256 투명) | 힉스필드 `gpt_image_2_5` · 1:1 · medium · 참고 그림 media `c1b617a3-…`(아이콘 공통 냥이) + 아이콘 공통 꼬리 프롬프트 | job `ccec90fe-635e-4bd8-8a20-c2d465e10aae` 채택(안 쓴 시안 `b7b3d6ab-20e0-4dc6-94a1-61febce04985`). 앞부분 "Chunky plump rounded cube game dice icon, cream white body with two small cat ears on top, the front face is a large completely blank empty square … side faces show a few small pink paw-print pips". 앞면 자리 `FACE_C (0.41, 0.586)`·`FACE_K 0.56` — 숫자는 게임이 쓴다 |
| `shared/assets/ui/art_attend.png` (192 투명) | 같은 설정 | job `dd6502f7-9ca7-46b9-8f4e-5372cff12a98` 채택(안 쓴 시안 `37e2c5d7-0097-47c7-8cf5-69caaad1bee9`). 앞부분 "Chunky plump desk calendar icon for daily check-in, red top binding with two small cat ears, cream paper page with a big green check mark and a small pink paw print stamp" (채택본은 종이에 고양이 얼굴이 들어갔다) |

원본·처리: `E:\WonderWheel\Games\CatTris\art_src\attend_hf_20261214\`(`dice_a/b.png`·`cal_a/b.png`·`make.py`·`pair.png`), 다시 만들기 `python make.py <dev>/shared/assets/ui` → `--import` → `tools/image_budget.py` → `--import`. 4장, 크레딧 434.11 → 432.11 (2 사용).

## 5. 확인

- 회귀: `res://tests/test_attend.tscn` → `ALL TESTS PASSED` (하루 한 번 · 연속 · 건너뛰기 · 7일 덤 · 주사위 하루 한 번 · VIP · 세이브). `test_bm` 그대로 통과.
- 캡처: `res://tests/mobile_shots.tscn -- --mobile --only=attend* --audit` → `attend`(3일째 막 출석) · `attend_roll`(굴려서 7) · `attend_day7`(7일째) · `attend_shop`(상점 카드). 1080×1920 · 1080×2400 · 1440×1920 · 1080×1620 네 크기 모두 검사 0건 (2026-12-14).
