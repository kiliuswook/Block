# 쿠폰

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-14 (원더 "설정에 쿠폰 시스템 추가 — VIP(1달)·캐릭터·장비·재화 보상, 보상은 우편으로" · 같은 날 "iOS도 앱 안에 표시" — 처음 만듦) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일 세로 설정 화면(안드로이드 · iOS · 모바일 웹 `m/`). 서버(Supabase `cattris`)가 설정된 빌드만 — 스팀·PC 가로에는 없다 |
| 상태 | 구현 · 운영 서버 적용 끝(2026-12-14). **아래 "제안값" 표는 원더 미확정** |

쿠폰 코드를 넣으면 서버가 확인하고, 보상은 바로 지갑에 들어가지 않고 **우편함으로 온다**. 플레이어는 우편함에서 [받기]를 눌러 쓴다([mail.md](mail.md)).

## 1. 화면

- **설정 > 오른쪽 위 `[🎁 쿠폰 입력]`** — 왼쪽 위 `[← 설정]` 과 같은 줄·같은 크기(250×84). 카드 안에 줄을 더하면 설정 카드가 화면 밖으로 넘쳐서 위 줄에 두었다(`settings_panel.gd` `_build_header()`). 타이틀 설정에서만 보이고 판 안 일시정지에는 없다.
- **쿠폰 팝업** (`core/scripts/coupon_popup.gd`, BM 팝업 틀 `bm_popup.gd`, 카드 900×780 — 세로에서 통째로 키운다):
  선물 그림(`shared/assets/ui/gift.png` 재사용) · `쿠폰 코드를 입력하세요. 보상은 우편함으로 보내 드려요.` · 코드 칸(가운데 정렬, 굵은 40, 소문자를 쳐도 대문자로 보임, 20자까지) · 결과 안내 한 줄 · 초록 `[확인]`(엔터도 같다).
- 확인 중에는 `쿠폰을 확인하는 중...`, 버튼·칸이 잠긴다. 성공은 초록 글자 + 효과음 `record` + 칸 비움, 실패는 빨간 글자 + `error`.
- 성공하면 서버가 우편을 보낸 것이므로 `Cloud.mail_arrived` 신호 → 로비가 우편함을 바로 다시 받아 **우편 버튼 빨간 점**이 곧 켜진다(`title_mobile._on_mail_arrived()`).
- 우편함의 쿠폰 우편: 제목 `쿠폰 보상` · 보낸 이 `쿠폰` · 본문 `쿠폰 <코드> 보상이에요` (서버가 한국어로 보내고 앱이 번역 문구 `MAIL_COUPON_*` 로 바꿔 보인다), 기간 30일. 첨부 칸은 VIP 를 맨 앞에(왕관 그림 + `30일`).

### 결과 안내

| 결과 코드 | 뜻 | 문구 |
|---|---|---|
| `ok` | 통과 — 우편 보냄 | 우편함으로 보상을 보냈어요! 우편함에서 받아 주세요. |
| `not_found` | 없는 코드 · 꺼진 쿠폰 | 없는 쿠폰 코드예요. 다시 확인해 주세요. |
| `expired` | 기간 끝 | 사용 기간이 끝난 쿠폰이에요. |
| `not_started` | 시작 전 | 아직 사용할 수 없는 쿠폰이에요. |
| `used_up` | 수량(max_uses) 소진 | 준비된 수량이 모두 사용된 쿠폰이에요. |
| `already_used` | 이 계정이 이미 씀 | 이미 사용한 쿠폰이에요. |
| `need_login` | 로그인 토큰 없음 | 로그인한 뒤 사용할 수 있어요. |
| `too_many` | 틀린 시도 한도 초과 | 너무 많이 시도했어요. 잠시 뒤 다시 해 주세요. |
| `net` (앱) | 서버에 닿지 못함 | 서버에 닿지 못했어요. 인터넷 연결을 확인해 주세요. |
| `off` (앱) | 서버를 못 쓰는 빌드 | 이 버전에서는 쿠폰을 쓸 수 없어요. |
| `bad_format` (앱) | 영문·숫자 4~16자가 아님 — 서버에 묻지 않는다 | 코드를 확인해 주세요. (영문·숫자 4~16자) |

- **로그인**: 앱은 처음부터 익명(게스트) 계정으로 서버에 로그인돼 있어 게스트도 쓸 수 있다. 다만 게스트 계정은 앱을 지우면 사라지므로, 쿠폰 보상을 받은 세이브도 계정 연결 전에는 그 기기에만 남는다(다른 보상과 같다).

## 2. 플랫폼 (애플 심사 주의)

- 켜고 끄는 값은 한 곳: `core/scripts/coupon_popup.gd` 머리의 `ENABLED_ANDROID` · `ENABLED_IOS` · `ENABLED_WEB` (지금 모두 `true`). 판정은 `coupon_popup.gd` `shown()`.
- **iOS 도 앱 안에 보인다 — 2026-12-14 원더 결정("iOS도 앱 안에 표시").** 애플 App Store 심사지침 **3.1.1**("앱 자체 수단으로 콘텐츠·기능을 잠금 해제하면 안 된다 — 프로모션 코드는 App Store 것을 써야 한다")에 걸려 **심사가 거절될 위험이 있다.**
- **거절되면**: `ENABLED_IOS := false` 한 줄로 바꿔 다시 빌드·제출한다. 서버 `redeem_coupon()` 은 플랫폼과 상관없이 **계정 기준**이라 그대로 두면 되고, 나중에 iOS 유저용 **웹 쿠폰 입력 페이지**(같은 Supabase 계정으로 로그인 → 같은 함수 호출)를 붙일 수 있다.

## 3. 보상 (우편 첨부 형식 그대로)

쿠폰의 `rewards` 는 우편 `attach` 와 같은 jsonb 다(서버 `mail_attach_ok` 가 발급 때 검사). 앱이 우편을 받을 때 `mobile/mail/mail_box.gd` `apply()` 가 지급한다.

| 열쇠 | 보상 | 지급 |
|---|---|---|
| `vip_days` | **VIP 이용 일수** 1~365 (1달 = 30) — 2026-12-14 새로 더함 | `Bm.add_vip_days(n)`: 이용 중이 아니면 오늘 + n일째 날까지(결제와 같은 셈), 이용 중이면 남은 마지막 날 뒤로 n일. **결제 횟수(`vip_buys`)는 그대로** — 쿠폰으로 받아도 첫 결제 50% 할인은 남는다. 바로 받는 캔 50 은 붙지 않는다(필요하면 `cans` 를 같이 넣는다) |
| `cats` | `{"냥이 id": 장수}` 냥이 카드 — **캐릭터 지급** | 처음 받는 냥이는 첫 카드로 바로 합류(해금)하고, 더 받으면 단계 장수로 쌓인다(`BattleReward.grant`). 단계는 캐릭터 정보 창의 업그레이드 버튼으로 올린다 |
| `gear` | `{"장비 id": 장수}` 장비 카드 (`claw`·`yarn`·`paw`·`hook`·`drill`·`nade`) | 만렙 장수까지, 장착 장비가 없으면 장착 |
| `gold` · `cans` · `energy` | 골드 · 통조림 캔 · 행동력 | 우편과 같다 |

## 4. 서버 (`server/supabase/ops/coupon.sql`, `schema.sql` 맨 끝 "쿠폰" 절)

- 표 (RLS 켜고 정책 없음 — 앱은 함수로만):
  - `coupon(code PK, rewards, max_uses(null = 무제한), used_count, starts_at, expires_at, active, memo, created_at)` — 코드는 정규화한 꼴(영문 대문자·숫자 4~16자, `check`).
  - `coupon_use(code, user_id, used_at, mail_id, unique(code, user_id))` — 한 계정은 한 쿠폰을 한 번만.
  - `coupon_try(user_id, at)` — 없는 코드를 넣은 기록(무차별 대입 막기). 2일 지난 기록은 쓸 때 지운다.
- `redeem_coupon(p_code)` (authenticated, security definer): `auth.uid()` 없으면 `need_login` → 틀린 시도 한도 → 코드 정규화(`coupon_norm`: 공백·하이픈 빼고 대문자) → **`select … for update` 로 쿠폰 행을 잠그고** 꺼짐/없음 → 시작 전 → 기간 끝 → 이미 씀 → 수량 소진 순으로 본다. 통과하면 `admin_send_mail(그 계정, '쿠폰 보상', '쿠폰 <코드> 보상이에요', rewards, 30, '쿠폰')` 로 우편을 보내고 `coupon_use` 를 남기고 `used_count` +1. 돌려주는 값 `{"result", "mail_id", "rewards"}`.
  - 틀린 시도로 세는 것은 `not_found` 뿐이다(이미 쓴 쿠폰을 다시 눌러도 잠기지 않게). 한도에 걸리면 맞는 코드도 잠시 `too_many`.
- 운영 함수 (SQL Editor 전용 — authenticated 에게 안 연다): `admin_create_coupon` · `admin_make_coupons` · `admin_disable_coupon` · `admin_coupon_stats`.

### 운영자 발급 (SQL Editor)

```sql
-- ① 한 코드를 여럿이 쓰기 (선착순 수량 없음, 30일) — 출시 기념
select public.admin_create_coupon('WELCOME2027',
  '{"cans": 30, "gold": 3000, "vip_days": 30}', null, now(), now() + interval '30 days', '출시 기념');

-- ② 한 코드, 선착순 500명, 시작 시각 지정 — 방송·SNS 이벤트
select public.admin_create_coupon('LIVE1225', '{"cats": {"detective": 10}, "gear": {"claw": 5}}',
  500, '2026-12-25 19:00+09', '2026-12-31 23:59+09', '크리스마스 방송');

-- ③ 1회용 코드 100개 (각 1명만, 접두어 EV + 무작위 8자 — 헷갈리는 0·O·1·I 는 안 씀) — 당첨자에게 하나씩
select unnest(public.admin_make_coupons(100, '{"vip_days": 30}', now() + interval '60 days', '이벤트 당첨', 'EV'));

-- 끄기 (지우지 않음 — 이미 받은 몫은 그대로, 이후 입력은 '없는 코드')
select public.admin_disable_coupon('WELCOME2027');
-- 현황
select public.admin_coupon_stats('WELCOME2027');
select code, used_count, max_uses, active, expires_at, memo from public.coupon order by created_at desc;
```

### 운영 적용 · 시험 (2026-12-14)

- Supabase `cattris` SQL Editor 에서 `ops/coupon.sql` 실행(내용 sha256 확인 뒤) — 확인 쿼리: 함수 7개, `vip_days 30` 통과 · `0` 거절, 정규화 `' ab-cd 12 '` → `ABCD12`.
- 시험 쿠폰 `TESTVIP`(골드 1000 · 캔 10 · 행동력 5 · VIP 30일 · 탐정 냥이 카드 3 · 발톱 빔 카드 2, 수량 3, 1일) 발급 → **롤백 블록**에서 실제 계정 넷으로 `redeem_coupon()` 호출: 첫 사용 `ok` · 쿠폰 우편 1통 생김 · `mail_list()` 에 보임 · `mail_claim()` 으로 받아짐 · 같은 계정 다시 `already_used` · 없는 코드 `not_found` · 지난 쿠폰 `expired` · 시작 전 `not_started` · 틀린 시도 5번 더 → `too_many` · 둘째·셋째 계정 `ok` · 넷째 `used_up` · 로그인 없음 `need_login` · `used_count` 3. 블록 끝에서 되돌려 흔적 없음(`coupon_use` 0 · `coupon_try` 0 · 쿠폰 우편 0).
- `TESTVIP` 는 `admin_disable_coupon` 으로 **꺼 둠(active = false, 지우지 않음)**.
- 앱(REST)에서 실제로 부르는 것은 아직 안 해 봤다 — 권한은 `mail_claim` 과 같은 방식(`grant execute … to authenticated`)이다.

## 5. 제안값 (원더 미확정)

| 값 | 지금 | 어디 |
|---|---|---|
| 코드 형식 | 영문 대문자·숫자 4~16자, 입력의 공백·하이픈은 무시 | `coupon_norm` · `coupon.code check` · `CouponPopup.well_formed()` |
| 무작위 코드 글자 | 0·O·1·I 뺀 32자, 기본 길이 10 | `admin_make_coupons` |
| 틀린 시도 한도 | 1분 5번 · 하루 30번 | `coupon_try_limits()` |
| 한 계정 한 쿠폰 | 1번 | `coupon_use unique` |
| 쿠폰 우편 기간 | 30일 (우편 기본과 같음) | `redeem_coupon` |
| 쿠폰 기본 기간 | 발급부터 30일 | `admin_create_coupon` |
| 버튼 자리 | 설정 오른쪽 위 (뒤로 버튼 줄) | `settings_panel._build_header()` |
| VIP 쿠폰에 바로 캔 50 | 안 붙음 | `Bm.add_vip_days` |

## 6. 점검

- 회귀: `res://tests/test_coupon.tscn` → `ALL TESTS PASSED` (정규화·형식 · VIP 일수 지급·연장·결제 횟수 그대로 · 쿠폰 우편 글 번역 · 결과 문구 11개). `test_mail` 도 그대로 통과.
- 캡처: `res://tests/mobile_shots.tscn -- --mobile --only=settings,coupon*,mail_coupon* --audit` → `settings` · `coupon` · `coupon_typed` · `coupon_ok` · `coupon_used` · `mail_coupon` · `mail_coupon_got`, 1080×1920·2400·1620 간격 검사 0건(설정 1620 의 카드 넘침 1건은 이 작업 전부터 있던 것). 모은 그림 `E:\WonderWheel\Games\CatTris\preview\coupon_20261214\`.
