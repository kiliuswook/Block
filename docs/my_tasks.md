# 내가(사용자가) 해야 할 작업

> 코드로 끝낼 수 없고 **사람이 외부 사이트에서 해야 하는 일**만 모은 목록.
> 각 항목의 자세한 절차는 링크된 체크리스트에 있다. 끝낸 항목은 `[x]`로 바꾸고,
> "📤 줄 것"에 적힌 값을 나한테 주면 내가 코드에 넣고 검증한다.
>
> 마지막 갱신: 2026-12-01

---

## 🟡 모바일 BM — 광고·결제 계정 (2026-12-01)

화면·지급·AdMob 코드 경로는 구현됐고, 광고 플러그인 설치와 결제가 비어 있다. 명세: [`docs/systems/bm.md`](systems/bm.md)

- [x] AdMob 앱 "캣트리스"(안드로이드)와 보상형 광고 단위 4개 만들기 (2026-12-01 완료, ID는 bm.md 2절)
- [ ] AdMob에 부활 보상형 광고 단위 `rewarded_revive` 만들기 (2026-12-04 부활 추가, bm.md 2.1절·5절). 말씀 주시면 내가 만든다
- [ ] 광고 플러그인 설치 승인 — Poing Studios `godot-admob-plugin` v5.1.0 (받을 파일·절차는 bm.md 5절). 승인하면 설치는 내가 한다
- [ ] 스토어 등록 뒤 AdMob 앱 설정에서 스토어 연결
- [ ] 플레이 개발자 웹사이트 루트에 `app-ads.txt` 확인 (AdMob 앱 확인에 필요)
- [ ] 유럽에 낼 경우 AdMob 개인정보 보호 및 메시지에서 동의 메시지(GDPR) 만들기
- [ ] 플레이 콘솔 결제 프로필 만들고 상품 7개(`cans_10`·`cans_55`·`cans_120`·`cans_260`·`cans_700`·`starter`·`vip`)를 bm.md 3절 가격대로 등록
- [ ] Supabase 켜기(아래 항목) — 구매 영수증을 서버에서 확인한 뒤 캔을 주는 데 필요하다
- [ ] 충전 팝업의 청약철회 안내 문구(`ui.csv`의 `BM_REFUND`) 확인

---

## 🟡 모바일 백엔드 — Supabase 세팅 · **대기 중 (사용자가 나중에 하기로)**

**왜 필요한가**: 모바일에는 스팀이 없어서 랭킹·클라우드 세이브를 대신할 곳이 필요하고,
특히 **주간 랭크 정산**은 서버가 해야 한다(클라이언트가 자기 순위를 읽고 상금을 챙기면 공짜 골드).

**코드는 끝났다** — `core/autoload/cloud.gd` + `Ranks`의 `Backend.SERVER` + 서버 스키마까지 붙어 있고,
지금은 설정이 비어 있어 **서버 기능이 꺼진 채** 예전대로(스팀=Steamworks, 그 외=jsonblob/오프라인) 돈다.
아래 4단계를 하고 값 두 개를 주면 그대로 켜진다.

- [ ] ① Supabase 프로젝트 생성 (무료, Northeast Asia/Seoul 권장)
- [ ] ② Authentication → **Anonymous sign-ins 켜기** (캡차는 켜지 말 것)
- [ ] ③ SQL Editor에 `server/supabase/schema.sql` 붙여넣고 Run
      (⚠ **이미 올린 적이 있어도 다시 Run 할 것** — 2026-09-01 통조림 캔 보상이 붙어
      `rewards.cans` 열과 `settle_week`/`claim_rewards`가 바뀌었다. 다시 돌려도 안전하다)
- [ ] ④ Project Settings → API 에서 **Project URL** + **anon public key** 확인

**📤 나한테 줄 것**: `Project URL`, `anon public key` 두 개
**⚠ 주지 말 것**: `service_role` 키 (RLS를 무시하는 키라 클라이언트에 들어가면 안 된다)
**⏱ 소요**: 30분쯤. 프로비저닝 2~3분 + 스키마 실행 1분

📄 상세: [`docs/cloud_setup.md`](cloud_setup.md)

> 그 뒤에 이어질 것(내가 코드를 붙일 때 알려 준다): **구글/애플 로그인** — 익명 계정은
> 앱을 지우면 사라져서 기기 이전이 안 된다. 출시 전에는 필요하다.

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

## 참고 — 이건 내가 한다 (사용자 작업 아님)

- 위 값들을 받아 `project.godot`(`cattris/steam/app_id`, `cattris/cloud/url`, `cattris/cloud/anon_key`)에 넣고 검증
- 구글/애플 로그인 연동, IAP 붙일 때의 서버 확장(B안 — 서버가 지갑의 주인)
- PC·모바일 두 빌드 익스포트와 배포
