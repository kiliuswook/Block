# 운영툴 (백오피스 웹)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-18 원더휠 통합 운영툴로 옮김 (1절). 처음 2026-12-14 (처음 만듦 — 원더 "백오피스 목적의 운영툴 제작 · 웹기반 · contact@wonderwheel.co.kr 인증해야 접속 · 유저 관리, 쿠폰 관리, 각종 지표") |
| 게임 버전 | 0.1.0 |
| 상태 | 1차 구현. 주소·인증 방식은 아래 값으로 정함(주소는 원더 선택, 나머지는 작업자 제안값) |

## 1. 어디에 있나

- **2026-12-18 원더휠 통합 운영툴로 옮김**(원더 "운영툴을 하나의 웹으로 합치기"): 주소 **`https://wonderwheel-ops.web.app/?game=cattris`**. 위에서 게임(캣트리스 · 냠냠미로)을 고른다.
  예전 주소 `https://kiliuswook.github.io/Block/admin/` 은 넘겨주기 페이지만 남겼다(gh-pages `admin/index.html`, `admin/img/` 지움).
- 원본: 허브 `E:\WonderWheel\tools\ops_hub\public\games\cattris\game.js`(화면, 예전 `tools/admin_web/index.html` 의 코드를 그대로 옮김)와 `games/cattris/img/`. 구조 · 배포는 허브 `tools/ops_hub/README.md`. 이 저장소의 `tools/admin_web/` 은 지웠다.
- 배포: 허브 `tools/ops_hub` 에서 `firebase deploy --only hosting --project nyamnyam-maze --account contact@wonderwheel.co.kr` (Firebase Hosting 사이트 `wonderwheel-ops`).
- 서버: `server/supabase/ops/admin_tool.sql` (운영 Supabase `cattris` 에 SQL Editor 로 실행, 여러 번 돌려도 된다. `mail.sql`·`coupon.sql` 뒤).

## 2. 잠금 (왜 공개 주소여도 되나)

- 페이지에는 anon 키(게임 빌드에도 들어 있는 공개 값)만 있다. **service_role 키는 어디에도 쓰지 않는다.**
- 로그인 = Supabase 구글 로그인(게임과 같은 OAuth 앱 `cattris-game`). 토큰은 그 브라우저 탭의 sessionStorage 에만 둔다(탭을 닫으면 끝).
- 모든 운영 함수 `adm_*` 가 맨 앞에서 `adm_guard()` 로 확인한다: 로그인한 계정에 **구글 신원**(`auth.identities` provider=google)이 있고, 그 구글 이메일이 `admin_emails` 표에 있고, 토큰 이메일도 같아야 한다. 아니면 `not admin` 오류. 이메일·비밀번호 가입으로 같은 주소를 흉내 내도 구글 신원이 없어 막힌다.
- 운영자 추가: SQL Editor 에서 `insert into public.admin_emails (email, memo) values ('주소', '이름');` (지금은 contact@wonderwheel.co.kr 하나).
- 구글 OAuth 앱이 아직 '테스트 중'이라 테스트 사용자만 로그인된다(운영자 추가 시 구글 클라우드 테스트 사용자에도 넣어야 함).
- Supabase **Authentication → URL Configuration → Redirect URLs** 에 운영툴 주소가 있어야 로그인 뒤 돌아온다(없으면 게임 웹으로 간다). 2026-12-18 `https://wonderwheel-ops.web.app/**` 를 넣었다(로그인 뒤 `?game=cattris` 로 돌아옴).
- 이 툴로 한 모든 쓰기는 `admin_log` 에 남는다(운영 기록 탭).

## 3. 화면

| 탭 | 내용 |
|---|---|
| 지표 | 실제 플레이한 계정(1판 이상, 연동 수), 생성된 계정(집계 제외 수), 오늘·7일 신규(플레이까지 간 수), DAU·WAU·MAU, 세이브 올린 계정(1·7·30일), VIP 이용 중, 멀티 참가 계정·7일 판 기록, 쿠폰 사용 누적 · 일별 막대(신규 가입 = 실제 플레이한 계정, 생성된 계정, DAU, 멀티 판 기록, 멀티 참가 유저, 우편 수령, 쿠폰 사용) · 트로피 등급 분포 · 계정 레벨 분포 · 가입일별 D+1·D+7 재방문 · 기간 14/30/90일 |
| 유저 | 닉네임·이메일·유저 ID 앞자리 검색, 정렬(가입·최근 세이브·트로피·레벨). 상세: 계정(익명/연동), 세이브 요약(레벨·XP·골드·캔·행동력·누적 획득·VIP 만료·결제 기록 수·대표 냥이·보유 종수·장비·판 수·출석·설치일), 세이브 원본 JSON, 멀티 최근 판, 랭킹 기록, 받은 개인 우편(받음/안 받음/만료), 쿠폰 사용, 주간 랭킹 보상, 활동한 날, 이 유저 운영 기록, 플레이·광고(6절), 집계에서 빼기/다시 넣기 |
| 유저 — 고치기 | **보상 우편 보내기**(골드·캔·행동력·VIP 일수·냥이 카드·장비 카드), **트로피 고치기**(사유 기록), **랭킹 기록 한 줄 지우기**(부정 기록, 확인창·사유, 되돌릴 수 없음) |
| 쿠폰 | 쿠폰 하나 만들기(여러 명이 쓰는 코드, 최대 사용 수·기간·메모), 1회용 쿠폰 여러 개 만들기(최대 2000개, 접두어·길이, CSV 내려받기·복사), 목록(상태: 사용 가능·시작 전·기간 끝·다 씀·꺼짐), 끄기/다시 켜기, 사용자 목록 |
| 우편 | 전체 우편 보내기(보관 일수, 이후 가입자 포함 선택), 보낸 우편 목록(받은 수), 거두기(기간만 끝냄) |
| 운영 기록 | 이 툴로 한 작업 300개 |

## 4. 정한 값과 이유 (작업자 제안값 — 원더 확인 전)

- **재화·카드는 직접 고치지 않고 우편으로 준다.** 지갑의 주인은 기기 세이브(`save.json`, cloud_setup.md "A안")라 서버 세이브를 바꾸면 기기가 더 높은 rev 로 덮어쓴다. 빼앗기(차감)는 지금 방법이 없다.
- 닉네임 강제 변경·계정 정지는 넣지 않았다(서버에 정지 개념이 없고, 프로필 이름은 기기가 다시 올린다). 필요하면 서버 쪽 정지 표 + 앱 확인이 함께 필요하다.
- **DAU 는 `activity_day` 표로 센다**: 앱을 바꾸지 않고 서버 트리거(세이브 올림·점수 올림·서바이벌 판 기록·대전 결과)로 계정당 하루 한 줄(KST). `admin_tool.sql` 을 돌린 날부터 쌓인다. 그 전 기간은 "세이브 올린 계정"(마지막 세이브 시각 기준 근사치)으로 본다.
- 트로피 등급 구간: 평민 0~1199 · 중수 1200~1499 · 고수 1500~1799 · 초인 1800~2199 · 신 2200~ ([battle.md](battle.md) 4절과 같아야 한다).
- 결제 매출은 서버 기록이 없어 플레이 콘솔·App Store Connect 에서 본다.
- 운영툴 우편 보낸이는 `운영팀`.

## 5. 서버 함수 (`ops/admin_tool.sql`)

`adm_whoami` · `adm_users(q, sort, limit, offset)` · `adm_user(uid)` · `adm_set_trophy(uid, trophy, reason)` · `adm_delete_score(uid, mode, week, reason)` · `adm_send_mail` · `adm_broadcast_mail` · `adm_mails(kind, limit)` · `adm_recall_mail` · `adm_coupons(q, limit)` · `adm_coupon_create` · `adm_coupon_make` · `adm_coupon_set_active` · `adm_coupon_uses` · `adm_metrics(days)` · `adm_logs(limit)`. 쿠폰·우편 함수는 `coupon.sql`·`mail.sql` 의 `admin_*` 함수를 감싸고 기록을 남긴다. 표: `admin_emails`, `admin_log`, `activity_day` (모두 RLS, 정책 없음 — 함수로만).


## 6. 플레이·광고 기록과 집계 기준 (2026-12-14 원더 요청)

원더: "유저별 지표를 추가해줘. 하루 플레이 시간, 싱글/멀티 플레이 횟수. 플레이에 사용한 캐릭터, 장비. 광고(어떤 광고를 시청했는지)",
"총 가입을 실제 플레이한 계정(1판 이상) 기준으로 바꾸고, 지금 숫자는 생성된 계정으로 따로 표시", "12/4~6 시험 계정은 지우거나 집계에서 빼기".

- **기록 보내기 (앱)**: `Cloud.log_play()` — 판 끝(`coop_main._finish_solo` 싱글, `_finish_coop` 멀티)에 모드·판 길이(초)·층·등수·사람 수·냥이 id·장비 "id:레벨"·앱 버전.
  `Cloud.log_ad()` — 보상형 광고(`Bm._earn` 모든 광고 자리, `Bm.claim_more_plays` 행동력 충전)마다 watched/failed/vip.
  몇 초 모아 `log_events` RPC 로 30줄씩 보낸다. 실패하면 30초 뒤 다시, 기기 큐는 60줄까지(앱을 끄면 버림 — 지표용).
  **새 빌드부터 쌓인다** (그 전 판·광고는 없다).
- **서버** `ops/play_log.sql`: 표 `play_log`, `ad_log`(RLS 정책 없음 = 함수로만), `log_events`(한 번 30줄, 계정당 하루 500줄, 시각은 최대 3일 전까지),
  운영 함수 `adm_user_play`(유저 상세: 날짜별 시간·싱글·멀티·광고, 쓴 냥이·장비, 광고 종류별, 최근 판·광고 40개), `adm_play_metrics`(지표 화면 "플레이 · 광고").
  실행 순서: admin_tool.sql 처음 한 번 → play_log.sql → admin_tool.sql 다시.
- **실제 플레이한 계정** = 세이브 판 수(games_played) > 0, 또는 멀티 트로피 기록·대전 정산·랭킹 기록·play_log 가 하나라도 있는 계정. **생성된 계정** = 앱을 열어 만들어진 계정 전부(익명 포함).
- **집계 제외** 표 `admin_excluded`: 12/4~6(한국 시간) 가입 계정 100개를 "12/4~6 시험 계정"으로 넣었다. **지우지 않고 빼기만** 한 이유: 그 기간에 원더 본인 구글 연동 계정도 들어 있어,
  지우면 운영툴 로그인 계정까지 사라진다. 제외 계정은 모든 지표·리텐션에서 빠지고, 유저 목록엔 "집계 제외" 표시. 유저 상세의 버튼(`adm_set_excluded`)으로 넣고 뺄 수 있다(운영 기록에 남음).

## 7. 서비스 화면 (2026-12-14 원더 요청)

원더: "이번주 패키지 상품, 다음주, 다다음주 예정도 표시 · 이번주, 다음주 뽑기 캐릭터 종류 · 서바이벌 보상 카드 · 이미지를 포함해서 보기좋게".

- 운영툴 `서비스` 탭. 서버 기록이 아니라 **게임 코드와 같은 계산**으로 주차별 차례를 보여 준다(앞뒤 주로 넘겨 볼 수 있음): 상점 주간 패키지(이번 주·다음 주·다다음 주, 냥이·장비, 값·덤·카드 11→40→100), 캐릭터 뽑기 냥이(이번 주·다음 주 8마리, "이번 주까지"·"새로 들어옴" 표시), 서바이벌 보상 냥이(이번 주 + 다음 두 주)와 판 순위 카드·주 끝 등급 카드·주간 순위 보상 표, 그리고 **주가 바뀔 때 트로피 한 등급 내리기 표**(2026-12-14, 등급별 새 주 트로피 — `SVC.WEEK_DROP_TO`, [battle.md](battle.md) 4.2절).
- 뽑기 차례는 Godot `RandomNumberGenerator`(PCG32, 씨앗 `PICKUP_SEED`)를 자바스크립트로 그대로 옮겼다. 2026-12-14 Godot 4.6.3 에서 섞은 결과와 같음을 확인.
- **게임 쪽 표를 바꾸면 허브 `tools/ops_hub/public/games/cattris/game.js` 의 `SVC` 값도 같이 고치고 통합 운영툴을 다시 배포한다**: packages.gd(CATS·GEARS·ANCHOR_WEEK·CARDS), package.md 값·덤, GameState(design_cats 순서·BATTLE_CATS·BATTLE_ANCHOR_WEEK·PICKUP_SEED·GACHA_WEEK_SIZE/STEP), battle_reward.gd(PLACE_CARDS·WEEK_CAP·TIER_CARDS·RANK_PRIZES), battle_rules.gd TIERS·week_drop().
- 그림은 허브 `tools/ops_hub/public/games/cattris/img/`(게임 그림을 webp 로 줄인 것: 냥이 t0·t3, 장비 1·4단계, 등급, 캔).

- 2026-12-14 원더 "캐릭터 서비스 계획"(2주 단위 로테이션·신규 냥이 파이프라인)으로 서비스 탭을 고쳤다: 서비스 방향 · 신규 냥이 파이프라인 표(지금부터 10기간: ① 패키지 ② 멀티 보상 ③ 뽑기 합류 · 그룹 크기 · 장비 패키지) · 기간 상세(앞뒤 넘김) · 신규 냥이 26종 계획(기간 날짜·지금 처지·앱 그림 포함 여부, 패키지 4주 전인데 빌드에 없으면 빨간 표시) · 멀티 보상 규칙. 계산은 [service_plan.md](service_plan.md) 와 같다.
- 같은 날 원더 "월요일부터 바뀐걸로 치고 적용": 2주 단위 시작을 12/14(주 2971)로 당겼다. 첫 기간은 그 주 구성 그대로, 신규 냥이 흐름은 12/28부터.

## 8. 지표 점검 (2026-12-21 원더 "지표에 나오는 일별 신규가입, 생성된 계정, DAU등이 실제 플레이 유저가 맞는지 체크")

> 운영툴 화면은 통합 운영툴(wonderwheel-ops.web.app, 허브 저장소 `tools/ops_hub/public/games/cattris/game.js`)로 옮겨졌다. 서버 함수는 여전히 이 저장소 `ops/admin_tool.sql`.

- 점검 결과(12/21 운영 서버): 계정 368개 중 익명 366개. 12/21 하루에 79개가 생성됐지만 판을 친 계정은 10개였다 — 웹(m/·cg/ 시험판) 방문·시험 접속이 열기만 해도 익명 계정 + 세이브를 만들기 때문.
- 예전 DAU 는 `activity_day`(세이브 올림 포함)라 **앱·웹을 열기만 한 계정도 셌다**(12/21 DAU 83 중 판을 친 계정 10). → `adm_metrics` 의 DAU·WAU·MAU·리텐션을 **그날 판을 친 계정**(play_log · coop_trophy_log · battle_settled)으로 바꿨다. 연 계정은 `opened_dau`·`opened_wau`·일별 `opened` 로 따로 보여 준다.
- "실제 플레이한 계정"·"일별 신규 가입(플레이)"은 원래 1판 이상 기준이라 맞았다. "생성된 계정"·"오늘 신규(생성)"은 판 안 친 웹 방문까지 들어가는 숫자라 이름 옆에 그렇게 적었다.
- 봇은 계정이 아니라(서버 계정 없이 방장 기기에서 돈다) 어떤 지표에도 들어가지 않는다.
- 12/21 CrazyGames 웹 시험판 확인 중 생긴 시험 계정 4개(만든 직후 2~10초 한 판)를 `admin_excluded` 로 집계에서 뺐다(지우지 않음, 유저 상세에서 되돌릴 수 있음).
- 한계: 앱(안드로이드·iOS)과 웹(m/·CrazyGames)을 서버에서 가를 값이 없다(`play_log.ver` 는 같은 버전 번호). 가르려면 앱이 `log_events` 에 플랫폼을 같이 보내야 한다(앱 수정 필요, 아직 안 함).
- 같은 날 원더 "생성된 계정 77개가 진짜 접속이냐" → 생성 시각이 19~33초 간격으로 몰리고 판 0·생성 직후 세이브 한 번인 자동 확인 접속이었다. 원더 "진행해줘": 12/21 생성 계정 중 판 기록이 하나도 없는 76개를 `admin_excluded` 로 뺐다(남은 5개는 모두 판을 친 계정). 앞으로는 **웹판(m/·CrazyGames)은 첫 판을 시작한 뒤에만 익명 계정을 만든다**(`Cloud.may_create`, 매칭·계정 연결·쿠폰은 `ensure_auth(true)` 로 바로 만듦). 그래서 웹에서는 첫 판 전에 우편·순위·서버 세이브를 쓰지 않는다. 앱은 예전처럼 처음 열 때 만든다.
