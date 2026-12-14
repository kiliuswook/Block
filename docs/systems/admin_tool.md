# 운영툴 (백오피스 웹)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-14 (처음 만듦 — 원더 "백오피스 목적의 운영툴 제작 · 웹기반 · contact@wonderwheel.co.kr 인증해야 접속 · 유저 관리, 쿠폰 관리, 각종 지표") |
| 게임 버전 | 0.1.0 |
| 상태 | 1차 구현. 주소·인증 방식은 아래 값으로 정함(주소는 원더 선택, 나머지는 작업자 제안값) |

## 1. 어디에 있나

- 주소: `https://kiliuswook.github.io/Block/admin/` (원더 선택 2026-12-14 — 게임 웹과 같은 gh-pages, 무료)
- 원본: `tools/admin_web/index.html` 한 파일(바닐라 JS, 외부 라이브러리 없음). gh-pages 의 `admin/index.html` 로 복사해 올린다.
- 서버: `server/supabase/ops/admin_tool.sql` (운영 Supabase `cattris` 에 SQL Editor 로 실행, 여러 번 돌려도 된다. `mail.sql`·`coupon.sql` 뒤).

## 2. 잠금 (왜 공개 주소여도 되나)

- 페이지에는 anon 키(게임 빌드에도 들어 있는 공개 값)만 있다. **service_role 키는 어디에도 쓰지 않는다.**
- 로그인 = Supabase 구글 로그인(게임과 같은 OAuth 앱 `cattris-game`). 토큰은 그 브라우저 탭의 sessionStorage 에만 둔다(탭을 닫으면 끝).
- 모든 운영 함수 `adm_*` 가 맨 앞에서 `adm_guard()` 로 확인한다: 로그인한 계정에 **구글 신원**(`auth.identities` provider=google)이 있고, 그 구글 이메일이 `admin_emails` 표에 있고, 토큰 이메일도 같아야 한다. 아니면 `not admin` 오류. 이메일·비밀번호 가입으로 같은 주소를 흉내 내도 구글 신원이 없어 막힌다.
- 운영자 추가: SQL Editor 에서 `insert into public.admin_emails (email, memo) values ('주소', '이름');` (지금은 contact@wonderwheel.co.kr 하나).
- 구글 OAuth 앱이 아직 '테스트 중'이라 테스트 사용자만 로그인된다(운영자 추가 시 구글 클라우드 테스트 사용자에도 넣어야 함).
- Supabase **Authentication → URL Configuration → Redirect URLs** 에 운영툴 주소가 있어야 로그인 뒤 돌아온다(없으면 게임 웹으로 간다).
- 이 툴로 한 모든 쓰기는 `admin_log` 에 남는다(운영 기록 탭).

## 3. 화면

| 탭 | 내용 |
|---|---|
| 지표 | 총 가입(연동·익명), 오늘·7일 신규, DAU·WAU·MAU, 세이브 올린 계정(1·7·30일), VIP 이용 중, 멀티 참가 계정·7일 판 기록, 쿠폰 사용 누적 · 일별 막대(신규 가입, DAU, 멀티 판 기록, 멀티 참가 유저, 우편 수령, 쿠폰 사용) · 트로피 등급 분포 · 계정 레벨 분포 · 가입일별 D+1·D+7 재방문 · 기간 14/30/90일 |
| 유저 | 닉네임·이메일·유저 ID 앞자리 검색, 정렬(가입·최근 세이브·트로피·레벨). 상세: 계정(익명/연동), 세이브 요약(레벨·XP·골드·캔·행동력·누적 획득·VIP 만료·결제 기록 수·대표 냥이·보유 종수·장비·판 수·출석·설치일), 세이브 원본 JSON, 멀티 최근 판, 랭킹 기록, 받은 개인 우편(받음/안 받음/만료), 쿠폰 사용, 주간 랭킹 보상, 활동한 날, 이 유저 운영 기록 |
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
