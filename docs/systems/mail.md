# 우편함

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-14 (원더 "우편시스템 적용" — 처음 만듦) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일(세로) 로비 플레이 탭. 서버(Supabase `cattris`)가 켜진 빌드만 — 스팀·오프라인 빌드에는 버튼이 없다 |
| 상태 | 구현·운영 서버 적용 끝. **표의 "제안값"은 원더 결정 전 값**이다 |

모바일 게임에서 흔한 우편함이다. 운영자가 보내는 보상·공지와 주간 랭킹 정산 보상이 우편으로 오고, 플레이어가 직접 눌러 받는다.

## 1. 화면

- **우편 버튼**: 플레이 탭 위 줄 `[트로피 알약][업적][우편][순위]`의 셋째 칸(96×72, `title_mobile._build_mail()`, 자리 `multi_lobby._place()`의 `P_MAIL_W`). 그림은 고양이 귀 봉투 `shared/assets/ui/art_mail.png`. 안 받은 우편이 있으면 버튼 얼굴 안 오른쪽 위에 **빨간 점 + 개수**(99까지), 아래 탭 `플레이`에도 알림 점(`tab_badge("battle")`).
- **우편함 팝업** (`mobile/ui/mail_popup.gd`, 카드 900×1400, 다른 BM 팝업과 같은 틀 `bm_popup.gd`):
  - 위 안내 띠: `받지 않은 우편 n통` · `기간이 지나면 사라져요`
  - 우편 한 줄(236 높이): 그림(랭킹 보상 = 트로피, 그 밖 = 봉투) · 제목 · `보낸 이 · 남은 기간` · 한 줄 내용 · 첨부 칸(그림 + ×n, 4칸 넘으면 `+n`) · 오른쪽 아래 `[받기]`(첨부 없는 공지는 노란 `[확인]` — 누르면 목록에서 빠진다)
  - 맨 아래 `[모두 받기]`
  - 받으면 목록 위에 **받은 보상 판**: 반짝이 그림 · `보상을 받았어요!` · 같은 종류를 합친 칸들(골드·캔·행동력·냥이 카드·장비 카드) · `눌러서 닫기`, 효과음 `record`. 냥이 카드로 단계가 오르면 닫은 뒤 뽑기와 같은 해금 팝업이 뜬다.
  - 불러오는 중 `우편을 확인하는 중...`, 서버에 닿지 못하면 안내 + `[다시 시도]`, 받기 실패는 `받지 못했어요...`(목록은 그대로), 비면 `지금은 우편이 없어요.`
- 목록은 로비가 서면 한 번, 로비에 있는 동안 **120초마다**(`MailBox.POLL_SEC`, 제안값) 다시 받는다. 팝업을 열 때도 받는다.
- 남은 기간 글: 하루 넘으면 `n일 남음`, 아니면 `n시간 남음`, 1시간 안이면 `곧 사라짐`. 서버 시계로 잰다(기기 시간과 무관).

## 2. 우편 종류

| 종류 | 어디서 오나 | 제목·보낸 이 | 기간 |
|---|---|---|---|
| 운영 우편(개인) | `admin_send_mail` · `admin_send_mail_by_name` | 보낸 글 그대로, 보낸 이 기본 `운영팀` | 보낼 때 정함, 기본 30일 (제안값) |
| 운영 우편(전체) | `admin_broadcast_mail` | 같음 | 같음 |
| 주간 랭킹 보상 | 매주 cron 정산(`settle_week`·`battle_settle_week`)이 만드는 `rewards` 행 | `주간 랭킹 n위 보상`(대전·협동은 `주간 멀티 랭킹 n위 보상`) · 보낸 이 `랭킹` | 그 주가 끝난 뒤 30일 (`mail_reward_days()`, 제안값) |

**전체 우편 받는 사람**: 우편을 보낸 시각에 이미 가입해 있던 계정. `p_new_users = true`로 보내면 기간 안에 새로 가입한 계정도 받는다(가입 선물용). (제안값)

## 3. 주간 랭킹 보상이 우편으로 바뀜

- 예전: 로비에 들어오면 `Ranks._claim_rewards_server()`(혼자 판 주간 시상)와 `title_mobile._claim_battle_rank()`(멀티 주간 최종 랭킹)가 **저절로** 받고 한 줄 알림을 띄웠다.
- 지금(모바일, 서버가 켜진 빌드): 둘 다 멈추고(`Ranks.mail_claims = true`, `_battle_rewards()`에서 `MAIL_BOX.available()`이면 건너뜀) 같은 `rewards` 행이 우편함에 **랭킹 보상 우편**으로 보인다(id `r<주>_<모드>`). 우편함은 행을 복사하지 않고 받지 않은 행을 그대로 보여 주므로, 받음 표시는 예전과 같은 `rewards.claimed_at` 하나다 — 옛 앱이 자동으로 받았어도, 새 앱이 우편으로 받았어도 **한 번만** 받는다.
- 랭킹 보상 우편의 첨부: 골드·캔은 그대로, 멀티(`mode = 'battle'`) 카드는 그 주 대전 냥이 카드(`bcards {week, n}` → 앱이 `GameState.battle_cat_at(week)`로 냥이를 정해 `BattleReward.grant`).
- 그대로 둔 것(우편으로 옮길 후보, 원더 결정 대기): 판 결과창의 즉시 보상(골드·경험치·트로피) · 대전 냥이 주간 등급 카드(`BattleReward.roll_week()`, 기기가 계산) · 업적 보상 · 레벨업 보상 · 출석·무료 뽑기·광고 보상. 후보 1순위는 **주간 등급 카드**(지금도 다음 주 로비에서 한 줄 알림으로 들어온다 — 우편으로 오면 놓치지 않는다).

## 4. 첨부

`attach` jsonb, 아는 열쇠만 받는다(`mail_attach_ok`가 보낼 때 막는다):

| 열쇠 | 뜻 | 앱이 넣는 곳 |
|---|---|---|
| `gold` | 골드 | `GameState.add_currency` |
| `cans` | 통조림 캔 | `GameState.add_cans` |
| `energy` | 행동력 (최대치 넘어 쌓인다) | `Bm.add_energy` |
| `cats` | `{"냥이 id": 장수}` 냥이 카드 | `BattleReward.grant` (만렙에서 멈춤, 첫 카드면 합류) |
| `gear` | `{"장비 id": 장수}` 장비 카드 (`claw`·`yarn`·`paw`·`hook`·`drill`·`nade`) | `GameState.weapon_copies` (만렙 장수까지, 장착 장비가 없으면 장착) |
| `bcards` | `{week, n}` 그 주 대전 냥이 카드 (랭킹 보상 전용) | 위 `cats` 와 같음 |

모르는 냥이·장비(앱 버전이 낮을 때)는 건너뛴다. 지급은 `mobile/mail/mail_box.gd` `apply()`, 받은 뒤 한 번 저장 + 업적 다시 판정.

## 5. 서버 (`server/supabase/ops/mail.sql`, `schema.sql` 맨 끝 "우편함" 절)

- 표: `mail`(운영 우편 — `user_id` null = 전체) · `mail_box`(누가 어떤 운영 우편을 받았나). RLS 켜고 정책 없음 — 앱은 아래 함수로만 읽고 받는다.
- 앱이 부르는 함수(로그인 계정): `mail_list()` → 최근 100통 `[{id, kind, title, body, sender, attach, sent, left, mode, week, rank}]`, `mail_claim(text[])` → **이번에 받은 것만**(조건부 insert/update — 두 기기에서 동시에 눌러도 한 번).
- 신뢰 모델은 A안 그대로: 지갑 주인은 앱(save.json), 서버는 "한 번만 받기"만 지킨다.
- 운영 적용: 2026-12-14 Supabase `cattris` SQL Editor 에서 실행. 확인 쿼리로 함수 8개 · 첨부 검사 · 미수령 랭킹 보상 35행을 봤고, 테스트 계정으로 목록·받기·두 번 받기 막힘을 **롤백 트랜잭션**으로 확인했다(남은 흔적은 `mail` id 순번 1 소비뿐).

### 우편 보내는 법 (SQL Editor 에서, 운영자 전용)

```sql
-- 전체 우편: 캔 5 · 행동력 10, 14일
select public.admin_broadcast_mail('점검 보상', '불편을 드려 죄송합니다', '{"cans": 5, "energy": 10}', 14);
-- 가입 선물(보낸 뒤 가입한 계정도 받음)
select public.admin_broadcast_mail('환영 선물', '캣트리스에 온 걸 환영해요', '{"gold": 1000}', 30, true);
-- 닉네임으로 개인 우편 (같은 이름이 둘 이상이면 오류 → uuid 로)
select public.admin_send_mail_by_name('냥이-7594', '문의 보상', '', '{"cats": {"detective": 10}}');
-- uuid 로 개인 우편 (보낸 이 바꾸기)
select public.admin_send_mail('<user uuid>', '대회 1등', '축하해요', '{"gear": {"claw": 5}}', 30, '대회 운영');
-- 잘못 보낸 우편 거두기 (지우지 않고 기간만 끝냄 — 이미 받은 몫은 그대로)
select public.admin_recall_mail(12);
-- 몇 명이 받았나
select public.admin_mail_stats(12);
```

## 6. 아트

| 파일 | 도구 | 설정 | 비고 |
|---|---|---|---|
| `shared/assets/ui/art_mail.png` (192×192 투명) | 힉스필드 `gpt_image_2_5` | 1:1 · medium · 2장(1 크레딧) · 참조 그림 `c1b617a3-…` | job `81b8b041-36d9-4518-ad56-574f6445d619` 채택(나머지 `4c7f0220-…` 안 씀). 원본·자르기 스크립트 `art_src/mail_hf_20261214/`(`make.py`). 프롬프트: 통통한 닫힌 봉투, 크림 종이 + 연분홍 덮개, 가운데 빨간 발바닥 밀랍 도장, 위 가장자리에 고양이 귀 둘 + UI 아이콘 공통 꼬리 문구 |

## 7. 점검

- 회귀: `res://tests/test_mail.tscn` → `ALL TESTS PASSED` (미리 보기는 지갑 그대로 · 다섯 종 지급 · 받은 우편 빠짐 · 두 번 못 받음 · 음수 건너뜀).
- 캡처: `res://tests/mobile_shots.tscn -- --only=mail*,battle --audit` → `mail` · `mail_got` · `mail_empty` · `battle`(우편 버튼 · 빨간 점), 1080×1620·1920·2400 간격 검사 0건 (2026-12-14).
- 시험 실행은 서버가 꺼지므로 `MailBox.set_local()`로 우편을 넣는다(받기도 서버 없이 처리).
