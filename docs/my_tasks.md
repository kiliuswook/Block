# 내가(사용자가) 해야 할 작업

> 코드로 끝낼 수 없고 **사람이 외부 사이트에서 해야 하는 일**만 모은 목록.
> 각 항목의 자세한 절차는 링크된 체크리스트에 있다. 끝낸 항목은 `[x]`로 바꾸고,
> "📤 줄 것"에 적힌 값을 나한테 주면 내가 코드에 넣고 검증한다.
>
> 마지막 갱신: 2026-12-07

---

## ⚪ 시즌 랭킹 초기화 (원할 때만, 2026-12-07)

지금 실행할 SQL 은 없다. 초기화하고 싶을 때 [`docs/systems/ranking.md`](systems/ranking.md) 5.1절 순서대로 `server/supabase/ops/reset_season_ranking.sql` 을 SQL Editor 에서 실행한다.

- [x] 시즌 종료 보상 여부 — 없음(2026-12-07 원더: 시즌은 기록이 유지되는 기간일 뿐)

---

## 🟡 PC용 Google Play Games (2026-12-06)

빌드 대응은 끝났다(x86-64, 터치스크린 선택). 명세: [`docs/systems/play_pc.md`](systems/play_pc.md)

- [ ] 코드 3 AAB 를 올린 뒤 플레이 콘솔 > 테스트 및 출시 > 고급 설정 > 폼 팩터에서 **PC용 Google Play Games** 추가
- [ ] PC 스크린샷 등록(만들기는 내가 한다)
- [ ] (선택) playable 배지 검토 요청

---

## 🟡 모바일 BM — 광고·결제 계정 (2026-12-01)

화면·지급·AdMob 코드 경로는 구현됐고, 광고 플러그인 설치와 결제가 비어 있다. 명세: [`docs/systems/bm.md`](systems/bm.md)

- [x] AdMob 앱 "캣트리스"(안드로이드)와 보상형 광고 단위 4개 만들기 (2026-12-01 완료, ID는 bm.md 2절)
- [ ] 광고 플러그인 설치 승인 — Poing Studios `godot-admob-plugin` v5.1.0 (받을 파일·절차는 bm.md 5절). 승인하면 설치는 내가 한다
- [ ] 스토어 등록 뒤 AdMob 앱 설정에서 스토어 연결
- [ ] 플레이 개발자 웹사이트 루트에 `app-ads.txt` 확인 (AdMob 앱 확인에 필요)
- [ ] 유럽에 낼 경우 AdMob 개인정보 보호 및 메시지에서 동의 메시지(GDPR) 만들기
- [x] 플레이 콘솔 결제 상품 등록 (2026-12-05, 8개 활성화 — `tools/play_products.py`, 한국 원화만)
- [x] Supabase 켜기 (2026-12-04) — 구매 영수증을 서버에서 확인한 뒤 캔을 주는 데 필요하다
- [ ] 충전 팝업의 청약철회 안내 문구(`ui.csv`의 `BM_REFUND`) 확인

---

## ✅ 모바일 백엔드 — Supabase · 구글 웹 로그인 (2026-12-04 완료)

Supabase 프로젝트 `cattris` 연결, 모바일 웹판(m/)에서 구글 계정 연결까지 확인했다. 상세: [`docs/cloud_setup.md`](cloud_setup.md), [`docs/systems/account.md`](systems/account.md)

## 🟡 스토어 출시 때 함께 할 것 — 구글 로그인 공개 (원더 요청 2026-12-04: 플레이 등록 때 챙기기)

- [ ] **구글 로그인 앱을 '테스트 중' → '프로덕션'으로 게시** (Google Cloud `cattris-game` → Google 인증 플랫폼 → 대상 → 앱 게시).
      지금은 테스트 사용자(원더휠 계정)만 로그인된다. 게시하려면 브랜딩에 **홈페이지 주소와 개인정보처리방침 주소**가 있어야 한다.
      이메일·프로필만 받아서 구글 별도 심사는 없다. 개인정보처리방침은 플레이 등록정보에도 같은 주소를 쓴다.
- [ ] Android 로그인: 패키지 이름 확정(2026-12-05 `com.wonderwheel.cattris`, 업로드 키 SHA-1 은 store_release.md) → 업로드·플레이 앱 서명 키 SHA-1 로 Android OAuth 클라이언트 → Supabase Google Client IDs 에 추가 → `CatTrisAuth` 플러그인
- [ ] 애플 로그인(iOS 낼 때): Sign in with Apple 켠 App ID, Services ID, 키(.p8) → Supabase Apple 공급자

---

## 🟡 스팀 출시 준비 — 파트너 사이트 · **대기 중**

**코드는 끝났고 실기 검증까지 마쳤다.** 지금은 테스트 앱 id 480(Valve "Spacewar")으로 돌고 있다.

- [ ] ① 파트너 등록 — **$100 결제 + 세금/은행 서류 + 30일 대기**. ⚠ **여기가 크리티컬 패스라 제일 먼저 시작할 것**
  - **📤 줄 것**: `App ID`
- [ ] ② Auto-Cloud 경로 등록 (클라우드 세이브)
- [ ] ③ 업적 API Name 등록 — 코드 배선은 끝났고 목록의 id 그대로 등록만 하면 된다
- [ ] ④ 빌드 업로드(SteamPipe) 설정
  - **📤 줄 것**: `depot id`
- [ ] ⑤ 스토어 페이지 (코드와 무관, 별개 트랙)

📄 상세: [`docs/steam_setup.md`](steam_setup.md)

---

## 🟡 피그마 UI — 작업자에게 확인·요청할 것 (2026-09-28)

- [ ] `docs/figma_questions.md`의 질문 13개를 UI 작업자/기획과 결정 (재화 `+`의 뜻, 레벨업 보상, 커스텀 슬롯 값, 인게임 타이머, 홀드, 일시정지 안 음량, 랭킹 STAGE 열, 닉네임 규칙 등)
- [ ] 디자인 폰트 파일 받기 — **Paperlogy**(4 Regular / 6 SemiBold / 8 ExtraBold), **학교안심 둥근미소 OTF R** (상업용 라이선스 확인 포함)
  - **📤 줄 것**: `.ttf/.otf` 파일 → `shared/assets/fonts/`에 넣고 `ui_font.tres`·`UiKit.font_bold()`를 갈아 끼운다
- [ ] 모바일 세로(1080×1920) 화면 디자인 요청 — 피그마에는 가로 26장뿐이다 (노션 인벤토리의 세로 35장 기준)
- [ ] 피그마 MCP 계정은 `contact@wonderwheel.co.kr`로 인증해야 파일이 열린다 (재인증: 터미널 `claude` → `/mcp` → figma)

## 대전 주간 랭킹 보상 SQL (2026-12-07)

- [x] 운영 Supabase `cattris` 에 `server/supabase/schema.sql` 의 마지막 절 "4인 대전 주간 최종 랭킹 보상" + 고친 `claim_rewards()` 실행 — 2026-12-07 Claude (원더 "이렇게 적용하자").

## 프로필 · 업적 트로피 SQL (2026-12-08)

- [x] (2026-12-08 Claude 가 실행 — week_ranks 1주 29행, cron cattris-weekly-history) 운영 Supabase `cattris` SQL Editor 에서 `server/supabase/ops/profile_trophies.sql` 한 번 실행 (profiles · week_ranks · get_profile · 주간 기록 cron + 지난 주들 채우기). 끝의 확인 쿼리에 행 수가 나오면 끝 — [systems/profile.md](systems/profile.md) 4절

## 대전 순위 보기 SQL (2026-12-08)

- [x] (2026-12-08 Claude 가 실행 — rank_board_fn 1, 이름 채운 10/22명) 운영 Supabase `cattris` SQL Editor 에서 `server/supabase/ops/battle_rank_board.sql` 한 번 실행 (순위 함수 `battle_rank_board` · 대기열에 이름 저장 · 이미 친 사람 이름 채우기). 끝의 확인 쿼리에 `rank_board_fn` 1 이 나오면 끝 — [systems/battle.md](systems/battle.md) 11절

## 협동 랭킹 서버 (2026-12-09)

- [x] (2026-12-09 Claude 실행 끝) 운영 Supabase(cattris) SQL Editor 에서 `server/supabase/ops/coop_rank.sql` 실행 — 협동 갈래 `이번 주 순위`·`순위` 팝업, 협동 판 서버 트로피(대전과 함께), 협동 주간 보상 정산 cron·받기가 이것으로 돈다(`docs/systems/coop.md` 2·8절). 원더가 말하면 Claude 가 대신 실행해도 된다.

## 휴대폰 알림 (2026-12-15) — [systems/push.md](systems/push.md) 5·6절

- [x] 알림 플러그인 두 개 설치 승인 → 2026-12-16 설치 (Notification Scheduler v5.2 · Godotx Firebase 2.4.1)
- [ ] (Claude) iOS 알림 켜기 — Codemagic 시험 빌드 한 번 돌려도 되는지 알려 주기
- [ ] Firebase 프로젝트 만들기 → 안드로이드·iOS 앱 `com.wonderwheel.cattris` 등록 → `google-services.json` · `GoogleService-Info.plist` 받아 두기
- [ ] Firebase 서비스 계정 키(JSON, FCM 보내기 권한) — Supabase 시크릿 `FCM_SERVICE_ACCOUNT` 용 (조직 정책이 막으면 알려 주기)
- [ ] APNs 인증 키(.p8) 만들어 Firebase 콘솔 > 클라우드 메시징 > Apple 앱에 올리기, 앱 ID 에 Push Notifications 켜기
- [ ] (Claude) Edge Function `push-mail` 배포 · 시크릿 · `server/supabase/ops/push.sql` 실행 — 실행 전 보고

## 참고 — 이건 내가 한다 (사용자 작업 아님)

- 위 값들을 받아 `project.godot`(`cattris/steam/app_id`, `cattris/cloud/url`, `cattris/cloud/anon_key`)에 넣고 검증
- 구글/애플 로그인 연동, IAP 붙일 때의 서버 확장(B안 — 서버가 지갑의 주인)
- PC·모바일 두 빌드 익스포트와 배포
