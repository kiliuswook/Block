# 스토어 출시 (구글 플레이 · App Store)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2027-01-02 (1.0.5 (26) 플레이 출시 준비 — 7.7절) · 2026-12-25 (스타터 팩 상품 내리기 할 일 — 8절) · 2026-12-20 (1.0.4 (25) 플레이 프로덕션 — 7.6절) · 2026-12-20 (1.0.3 (24) 플레이 프로덕션 — 7.5절) · 2026-12-19 (1.0.2 두 스토어 라이브 업데이트 — 7.4절) · 2026-12-18 (업데이트 알림 — 출시 뒤 서버 최신 버전 올리기, 7.3절) · 2026-12-16 (App Store 1.0.0 거절 2.1 정보 요청 대응 — 7.1절) · 2026-12-15 (정식 1.0.0 두 스토어 제출 — 7절) |
| 게임 버전 | 1.0.2 (플레이 23 · iOS 빌드 25 이후) — 출시: 플레이 1.0.1 (22) · iOS 1.0.0 (24) |
| 상태 | **2026-12-19 1.0.2 두 스토어 제출**: 플레이 1.0.2 (23) 프로덕션 검토 중 · iOS 1.0.2 (25) 심사 대기(7.4절). 이전: **2026-12-15 정식 1.0.0 제출**: 플레이 프로덕션 1.0.0 (21) 전 세계(174개국+기타) 전체 출시 → Google 검토 중. App Store 1.0.0 (24) + 인앱 상품 14개 심사 대기 중(자동 출시). 디스코드 출시 공지 올림 |

원더 요청(2026-12-05): 구글 플레이·앱스토어 업로드, 결제까지 넣어 **공개 테스트**로. 이름은 `캣트리스`.

## 1. 앱 정보

| 항목 | 값 |
|---|---|
| 패키지 이름 / 번들 ID | `com.wonderwheel.cattris` (2026-12-05 원더 확정, 바꿀 수 없음. 예전 임시값 `com.cattris.game`) |
| 플레이 앱 이름 | 캣트리스 (기본 언어 한국어 ko-KR, 게임, 무료) |
| 플레이 콘솔 앱 id | 4975087861294753026 (원더휠 개발자 계정) |
| 개인정보처리방침 | https://wonderwheel.co.kr/cattris/privacy.html (원본 `store/privacy.html`을 회사 사이트 저장소 `Homepage/company`(kiliuswook/wonderwheel-site)의 `cattris/privacy.html`로 복사. 예전 주소 kiliuswook.github.io/Block/privacy.html 도 남아 있다) |
| 업로드 키 | PC `%USERPROFILE%\keystores\cattris\upload-keystore.jks` (alias `upload`, 비밀번호는 같은 폴더 `key.properties`) · SHA-1 `60:18:7C:C9:BC:29:36:2C:65:A9:A4:65:A0:5A:F6:3D:30:BD:66:7F` · SHA-256 `95:58:25:F7:E7:88:71:78:23:1C:CE:A3:13:C5:45:AE:EE:C4:CD:B3:8D:96:FF:B3:7D:25:21:96:45:56:2F:28` |
| SDK | min **28**(안드로이드 9 이상) · target 36 · compile 36 (Godot 4.6.3 안드로이드 빌드 템플릿 `android/build`, git 제외). 최소 SDK 는 프리셋 Mobile·PlayStore 의 `gradle_build/min_sdk="28"` 로 정한다(템플릿 기본은 24). 2026-12-05 24→28: 대전 온라인용 webrtc-native 1.2.2 안드로이드 .so 가 NDK r28b·API 28 로 빌드됨(`.note.android.ident` = 28). 0.1.0 (2) 까지는 min 24 로 올라갔고, 다음 업로드(코드 3)부터 28 |

## 2. 빌드

- 프리셋 `PlayStore`(AAB, gradle 빌드) → `build/play/cattris.aab`. `Mobile`(APK)도 gradle 빌드로 바꿨다(플러그인은 미리 만든 APK 익스포트를 지원하지 않는다).
- 서명은 환경 변수로 넣는다(키 값을 프리셋 파일에 쓰지 않는다): `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER=upload`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
- 윈도우 gradle 루프백 오류를 피하려고 `JAVA_TOOL_OPTIONS=-Djava.io.tmpdir=E:/jtmp -Djdk.net.unixdomain.tmpdir=E:/jtmp`.
- 명령: `godot --headless --path dev --export-release "PlayStore" build/play/cattris.aab`
- 버전: `export_presets.cfg` 의 `version/code`·`version/name` (두 안드로이드 프리셋 모두). 올릴 때마다 `version/code` 를 1 올린다.
- 안드로이드 프리셋은 `addons/admob/ios/*` 를 뺀다(12MB, iOS 전용).
- CPU: `arm64-v8a` + `x86_64`(2026-12-06, PC용 Google Play Games 대응 — [play_pc.md](play_pc.md)). AAB 약 164MB, 휴대전화 다운로드 크기는 그대로. 매니페스트 보강(터치스크린 선택)은 편집기 플러그인 `addons/cattris_android/`.
- 출시(릴리스) 안드로이드·iOS 빌드에는 DEV 치트 패널이 없다(`title.gd._build_dev_panel()`). 웹 릴리스 빌드는 그대로다.
- 0.1.0 (5) (2026-12-07): 인트로·일반 뽑기 영상(ae6c020, 세로 9:16 Theora .ogv)이 들어간 빌드(132MB). 같은 커밋 APK 를 에뮬레이터 `nyam_voice`(x86_64)에 깔아 인트로 영상이 끝까지 재생되고 타이틀로 넘어가는 것을 확인했다(뽑기 영상은 같은 형식·APK 포함만 확인 — 닉네임을 운영 서버에 만들지 않으려고 뽑기까지 가지 않음). 결과 `../release/cattris-0.1.0+5.aab`, 공개 테스트 트랙에 출시(2026-12-07 원더 "출시해", 검토 중, 코드 4 를 대체). 다음 빌드는 코드 6. 같은 커밋(cf55207)으로 iOS Codemagic 빌드 6번 → TestFlight 0.1.0 (6) VALID, 내부 그룹 자동·외부 그룹 `외부 테스트`에 넣고 베타 심사 제출.
- 0.1.0 (6) (2026-12-07 원더 "구글플레이, 앱스토어 공개테스트 업로드"): 푸시된 main(f7b09f9 + 이 버전 코드 커밋) 기준 — 블록 스킨 복귀·인게임 리플레이·냥이 조준 규칙·하루 플레이 횟수·뽑기 연출·닉네임 건너뛰기·무한 난이도 재설계·iOS 광고·결제·용량 줄이기 포함. PC 로컬에만 있던 미푸시 커밋(조준 기본값·업적 재화 표시·일시정지 이어하기·시즌 랭킹)은 빠짐. AAB 는 저장소 사본(`git archive`)에서 빌드. 다음 빌드는 코드 7.
- 0.1.0 (7) (2026-12-08 원더 "푸쉬하고 구글플레이, 앱스토어 공개테스트 배포 진행해줘"): 로컬에 쌓인 커밋을 합쳐 푸시한 main 기준 — 냥이 조준 기본값·업적 재화 표시·일시정지 이어하기·시즌 랭킹·주간 랭킹 리플레이·업적 트로피·프로필·무한 폭탄 블록·버튼 배치 편집·대전 순위·테스트용 '다음 LEVEL' 버튼 제거. 운영 SQL `profile_trophies.sql`·`battle_rank_board.sql` 은 12-08 실행 끝. 다음 빌드는 코드 8.
- 0.1.0 (16) (2026-12-13 원더 "구글, 앱스토어 테스트 빌드 배포"): 0.1.0 (15) 뒤 커밋 — 싱글 무한모드(연습 모드를 바꿈, 최고 층수 순위·소량 보상·첫 허들 50층 안팎), 트로피 등급 이름·그림(평민·중수·고수·초인·신), 로비 아래 탭에 뽑기 추가·'멀티' 탭을 '플레이'로, 업그레이드 연출, 가시 블록을 일반 블록 순서·NEXT 에 표시, 서바이벌 온라인 3인 판 크래시 고침, 대전 판 로드 오류 고침. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+16.aab`. iOS 테스트 광고 워크플로 Codemagic (669c2c0) → TestFlight **0.1.0 (19)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 17.
- 0.1.0 (20) (2026-12-15 원더 "푸쉬, 테스트 빌드 배포"): 0.1.0 (19) 뒤 커밋 — 2주 단위 시작 12/14, 받은 우편 보관, 설정 라벨 잘림 고침, 캐릭터 카드 알약 정리, 순위 조회 1분 보관, 냥이 몸짓(착지·도약·대시), 냥이 단계 그림을 1단계 + 파츠 조립으로, 총 장비 연사·발사체당 1칸, 서바이벌·싱글 판 화면 넓히기(NEXT 왼쪽 띠·팀 줄 세로 아이콘), 서바이벌 카드 아래 줄(내 랭킹), 출석 주사위 3~10. 미커밋 shared/locale/ui.csv(다른 스레드 작업 중)는 빼고 커밋본(HEAD)으로 빌드. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+20.aab`. iOS 테스트 광고 워크플로 Codemagic (b9178e3) → TestFlight **0.1.0 (23)** VALID, 내부 + 외부 그룹 베타 심사 제출. 디스코드 테스트 빌드 공지 두 번(플레이·TestFlight). 다음 빌드는 코드 21.
- 0.1.0 (19) (2026-12-14 밤 원더 "푸쉬, 테스트 빌드 배포"): 0.1.0 (18) 뒤 커밋 — 행동력(판마다 1개·최대 10·30분 1개), 우편함, 출석체크, 서바이벌 음성 채팅, 다른 유저·AI 장비 모습과 AI 장비 사용, 갈고리 개선, 7번째 장비 스프링 발판, 쿠폰 입력, 로비 위 바 개선, 뽑기 결과 모은 수 게이지, 서바이벌 [보상] 버튼 복구, 멀티 주간 정산 뒤 트로피 한 등급 내리기, 2주 단위 캐릭터 서비스(12/21부터). 운영툴 스레드가 작업 중이던 미커밋 변경(2주 로테이션 시작일 등)은 빌드에 넣지 않고 커밋본(HEAD)으로 빌드. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+19.aab`. iOS 테스트 광고 워크플로 Codemagic (e4e2637) → TestFlight **0.1.0 (22)** VALID, 내부 + 외부 그룹 베타 심사 제출. 디스코드 테스트 빌드 공지 두 번(플레이·TestFlight). 빌드 뒤 커밋된 f47b054(2주 단위 시작 12/14)는 이 빌드에 없음. 다음 빌드는 코드 20.
- 0.1.0 (18) (2026-12-14 원더 "푸쉬, 테스트 배포"): 0.1.0 (17) 뒤 커밋 — 하루 판 수(싱글 3판·멀티 5판, 광고 볼 때마다 +3, VIP 무제한, 멀티 남은 판은 시작 버튼 배지), 뽑기 개편(선택 뽑기 뺌·캐릭터 뽑기 주간 8마리·매일 무료 뽑기), 상점 VIP 카드 자세히. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+18.aab`. iOS 테스트 광고 워크플로 Codemagic (d8061c1) → TestFlight **0.1.0 (21)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 19.
- 0.1.0 (17) (2026-12-13 원더 "푸쉬 구글, 앱스토어 테스트 배포"): 0.1.0 (16) 뒤 커밋 — UI·아트 개선안 적용(새 그림 21장·플레이 탭 서바이벌 큰 카드·상점 상품 그림·뽑기 1회/10회·장비 빈 화면·설정 정리·방해 경고)과 시안 2차 맞춤(아래 탭 띠·톱니 위 바·상점 분류 탭·캐릭터 3열 등), 서바이벌 대기룸, 깔림 판정 고침, 장비 스킬로 모든 블록 파괴. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+17.aab`(93MB). iOS 테스트 광고 워크플로 Codemagic #13 (214405e) → TestFlight **0.1.0 (20)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 18.
- 0.1.0 (15) (2026-12-11 저녁 원더 "푸쉬 테스트 빌드 배포"): 0.1.0 (14) 뒤 커밋 — 방해 막대 블록은 폭탄으로만 부서짐, 서바이벌 AI 실력을 판 평균 트로피에 맞춤, 플레이 화면 층수 표시 빼고 NEXT 만, 가시 블록을 테트로미노 4칸으로(규칙 버전 5), 모바일 글자 1.2배, 탈락 뒤 [결과 보기]. 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+15.aab`. iOS 테스트 광고 워크플로 Codemagic (5888e68) → TestFlight **0.1.0 (18)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 16.
- 0.1.0 (14) (2026-12-11 원더 "구글, 앱스토어 테스트 배포"): 0.1.0 (13) 뒤 커밋 — 협동을 생존 경쟁 '냥이 서바이벌'로(부활 없음·탈락 순서 등수·방해 막대, 협동 규칙 버전 3, 대전 로비 입구 잠시 닫음), 장비 뽑기를 캐릭터 뽑기 화면으로, 캐릭터·장비 화면 개편과 직접 업그레이드, '이번 주 보상 카드' 문구, 서바이벌 플레이 영역 넓힘, 네트워크 문제 대응(백그라운드·끊김·결과 재전송). 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+14.aab`. iOS 테스트 광고 워크플로 Codemagic (441e31a) → TestFlight **0.1.0 (17)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 15.
- 0.1.0 (13) (2026-12-10 밤 원더 "모든 작업이 끝나면 푸쉬하고, 구글/앱스토어 테스트빌드 배포까지"): 0.1.0 (12) 뒤 커밋 — 턴 표시 제거, 대전 부활 없앰(대전 규칙 버전 8), 앉은 블록 고정, 한 줄 탑 막기, 사망 판정 봐주기, 장비 뽑기에 모든 장비, 패키지 카드 장수 지급, 4인 평균 트로피로 판 난이도 앞당김(대전 규칙 9·협동 규칙 2, 옛 앱과 매칭 안 됨). 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+13.aab`. iOS 테스트 광고 워크플로 Codemagic #9 (2f71e34) → TestFlight **0.1.0 (16)** VALID, 내부 + 외부 그룹 베타 심사 제출(12-11). 다음 빌드는 코드 14.
- 0.1.0 (12) (2026-12-10 저녁 원더 "구글, 앱스토어 테스트 빌드 배포"): 0.1.0 (11) 뒤 커밋 — 가시 블록 칸 값 S→K(놓은 S 블록이 가시로 바뀌던 버그, 1b665d7), 블록 아웃(대전·협동에서 새 블록이 내려올 자리가 없으면 즉시 끝, a88ef81). 웹(m/) 배포는 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중), 결과 `../release/cattris-0.1.0+12.aab`. iOS 테스트 광고 워크플로 Codemagic #8 (40ed543) → TestFlight **0.1.0 (15)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 13.
- 0.1.0 (11) (2026-12-10 원더 "진행중인 작업들 완료되면 푸쉬하고 구글, 앱스토어 테스트 배포"): 0.1.0 (10) 뒤 커밋 — 협동 온라인 매칭·동기화(coop_match.sql 운영 적용 끝), 대전 부활 1번(판 규칙 바뀜, 옛 앱과 매칭 안 됨), 결과 화면 등장 연출(협동도 대전 결과창), 장비 개편, 상점 주간 패키지(pkg_cat·pkg_gear 스토어 상품 미등록이라 구매 불가), 대전·협동 VIP 골드·경험치 2배. 플레이 공개 테스트 출시(검토 중). iOS 테스트 광고 워크플로 Codemagic #7 (a6039fa) → TestFlight **0.1.0 (14)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 12.
- 0.1.0 (10) (2026-12-10 원더 "구글 앱스토어 테스트빌드 배포"): 0.1.0 (9) 뒤 커밋 — 멀티 탭 한 화면·협동 트로피 오르내림·순위 하나, 냥이 무기 3종 추가, 방해 요소 셋(가시 블록·번개·불덩이), 매칭 10초 뒤 AI, 협동 규칙 개선(부활 2번·탈락 순위), 협동 화면·UI 간격 지침, 설정 규칙 줄 제거·모바일 로비 1.2배. 웹(m/) 배포는 이번 요청에 없어 하지 않음. 플레이 공개 테스트 출시(검토 중). iOS 는 Codemagic 무료 맥 머신이 1시간 넘게 안 잡혀 #5 취소 → #6 (490cac7, 테스트 광고) → TestFlight **0.1.0 (13)** VALID, 내부 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 11.
- 0.1.0 (9) (2026-12-09 오후 원더 "공개테스트 배포"): 0.1.0 (8) 뒤 커밋 — 대전 방해 막대 개선(칸마다 떨어져 쌓임)·대전 폭탄·로비 아래 탭 개편(상점·멀티·캐릭터·아이템, 멀티 안에 대전·협동)·협동 순위(coop_rank.sql 운영 실행 끝). 플레이 공개 테스트 출시(검토 중). 같은 커밋(511354d) iOS 테스트 광고 워크플로 Codemagic #4 → TestFlight **0.1.0 (12)** VALID, 내부 그룹 자동 + 외부 그룹 베타 심사 제출. 다음 빌드는 코드 10.
- 0.1.0 (8) (2026-12-09 원더 "푸시, 배포, 구글과 앱스토어 테스트 업로드"): 12-09 로컬 커밋을 푸시한 main 기준 — 휴대폰 판 블록 회전·내리기 제거와 무작위 낙하, 냥이 공중 동작(벽 붙기·이단 점프), 냥이 무기, 대전 방해 막대, 모바일 스테이지·혼자 무한 제거, 협동 모드 1단계·로비 입구. 원더 "테스트광고 포함해서 출시해"로 공개 테스트 출시(검토 중). 같은 커밋 iOS 는 일반 워크플로 Codemagic #10 이 Publishing 단계에서 40분 멈춰 취소하고, 테스트 광고 워크플로 #3 → TestFlight **0.1.0 (11)** VALID, 내부 테스트 그룹 자동. 같은 날 원더 요청으로 (11)을 외부 그룹 `외부 테스트`에도 넣고 베타 심사 제출(테스트 광고판이 외부로 가는 첫 사례). 다음 빌드는 코드 9.
- 0.1.0 (4) (2026-12-06): 랭킹 중복 기록 막기(ac1945b, [ranking.md](ranking.md) 3절) + 장난감 블록 용암(a5f6223)이 들어간 빌드(124MB, 원본 그림 폴더를 뺀 뒤). 공개 테스트 트랙에 출시(검토 중, 코드 3 을 대체), 결과 `../release/cattris-0.1.0+4.aab`. 같은 커밋으로 iOS Codemagic 빌드 5번.
- 0.1.0 (3) (2026-12-06): PC 가로 화면·왼쪽 탭 레일이 들어간 첫 빌드(arm64 + x86_64, 164MB). 공개 테스트 트랙에 출시(검토 중, 코드 2 를 대체), 결과 `../release/cattris-0.1.0+3.aab`.
- 0.1.0 (2): 아이콘을 넣어 다시 빌드, 공개 테스트 초안을 코드 2 로 바꿈(결과 `../release/cattris-0.1.0+2.aab`).
- 첫 빌드(0.1.0, 코드 1): 134MB AAB. 실제 AdMob 앱 ID가 매니페스트에 들어가고, 디버그 빌드에서 구글 테스트 보상형 광고가 불러와지는 것을 에뮬레이터(`nyam_voice`)에서 확인했다.

## 2.1 앱 아이콘

- 2026-12-05 원더 확정: 2차 시안 E안(냥이가 T·L·S·I 조각 더미 위에 앉음)을 블록 모양만 바로잡은 그림. 원본·만드는 스크립트는 `../art_src/app_icon_20261205_tetromino/`(`make_icon_E2.py` 가 힉스필드 E안에서 냥이와 블록 한 칸씩을 오려 정확한 테트로미노 격자로 다시 짠다, 프롬프트·job id 는 같은 폴더 `prompts.md`). 1차 시안 A~D 는 `../art_src/app_icon_20261205/`.
- 힉스필드 gpt_image_2_5(1:1, high, 1차 시안 A 를 참조 그림) — 1차 4장·2차 4장, 2차는 5 크레딧.
- 게임에 쓰는 것: `mobile/icons/android_192.png`·`android_fg_432.png`·`android_bg_432.png`·`android_mono_432.png`(안드로이드 프리셋 `launcher_icons/*`), `ios_1024.png`(iOS 프리셋 `icons/icon_1024x1024`), 플레이 512 아이콘 `../release/play-store/icon-512.png`. PC·웹 아이콘(`config/icon`)은 그대로다(모바일 전용 기간).

## 3. 플러그인

| 플러그인 | 버전 | 자리 | 비고 |
|---|---|---|---|
| Poing Studios godot-admob-plugin | 5.1.0 (MIT) | `addons/admob/` + `android/bin`(android-template-v4.6.3) + `ios/bin`(ios-template-v4.6.3) | iOS 는 `ios/bin/ads`·`package.gd` 만 커밋한다(Codemagic 이 저장소만 받는다, 미디에이션 폴더는 `addons/admob/ios/.gitignore` 로 뺌). sha256 은 bm.md 5절 값과 같다 |
| hrk4649/godot_ios_plugin_iap | 0.3.0 (MIT, StoreKit 2) | `ios/plugins/ios-in-app-purchase/` | iOS 프리셋 `plugins/IOSInAppPurchase=true`, 어댑터 `mobile/ios_billing.gd` |
| godot-google-play-billing | 3.3.0 (MIT, Billing Library 9.1.0) | `addons/GodotGooglePlayBilling/` | 어댑터 `mobile/play_billing.gd` |

둘 다 `project.godot` 의 `[editor_plugins]` 에 켜져 있고, 웹·스팀 프리셋에서 뺀다.

## 4. 결제 (구글 플레이)

- 상품 8개는 `tools/play_products.py` 로 만들고 활성화했다(구매 옵션 id `default`, 하위 호환 켬, 한국 원화만, 새 지역은 미화 기준 자동). 값·내용은 [bm.md](bm.md) 3절 표와 같다.
- 전부 **소모성**으로 다룬다: 결제 → `consume` 성공 → 지급(`Bm._grant`). 앱이 결제 중 꺼져 지급을 못 한 구매는 다음 연결 때 `query_purchases` 로 찾아 지급한다(`recovered` → `Bm.grant_recovered`).
- 대기(PENDING, 편의점 결제 등) 구매는 그 자리에서는 실패로 보고, 결제가 끝나면 다음 실행 때 지급된다.
- 결제 기록은 세이브 `iap_orders`(`[{sku, order, token, at}]`)에 남는다.
- **서버 영수증 확인 없음**: 플레이 API 서비스 계정 키를 만들 수 없어(조직 정책) 앱 안에서만 확인한다. 조작된 기기에서 가짜 결제로 캔을 얻을 위험이 남는다.
- 가격 글자는 스토어가 준 `formatted_price`, 연결 전에는 가격표 값.
- 지역: 이번에는 한국만 판매한다. 다른 나라에 내려면 상품마다 지역 가격을 더한다.

## 5. 스토어 등록정보 (구글 플레이)

- 글: `store/play/ko-KR.json`(앱 이름·간단한 설명·자세한 설명) → `python tools/play_listing.py` 가 올린다(연락처 이메일 contact@wonderwheel.co.kr, 웹사이트 https://wonderwheel.co.kr 도 같이).
- 그림: `python tools/store_shots.py <캡처 폴더> ../release/play-store` 가 휴대전화 스크린샷 6장(1080x1920, 위에 두 줄 문구)과 그래픽 이미지(1024x500, 스플래시 로고 + 게임 화면 두 장)를 만들고, `python tools/play_images.py ../release/play-store [icon]` 이 올린다. 캡처는 `tests/mobile_shots.tscn -- --sizes=1080x1920`(창 크기 때문에 731x1300 으로 찍힌다). 디버그 캡처의 '다음 LEVEL (테스트)' 버튼은 store_shots.py 가 덮는다.
- 카테고리: 게임 > 퍼즐.
- 앱 콘텐츠(2026-12-05 입력): 광고 있음 · 로그인 제한 없음 · 타겟층 16~17세·18세 이상(방침이 만 14세 미만을 대상으로 하지 않아서) · 광고 ID 사용(광고·분석) · 정부 앱 아님 · 금융 기능 없음 · 건강 기능 없음.
- 개인정보처리방침: https://wonderwheel.co.kr/cattris/privacy.html (2026-12-05 콘솔 입력, 데이터 보안의 계정 삭제 주소도 같은 페이지 `#delete`).
- 데이터 보안(2026-12-05 저장): 수집함, 전송 암호화, 계정 만들기 OAuth, 계정 삭제 주소 `https://wonderwheel.co.kr/cattris/privacy.html#delete`, 계정 없이 데이터만 지우기 없음. 유형별 답(전부 '임시 처리 아님'):

| 유형 | 수집 | 공유 | 필수 | 목적 |
|---|---|---|---|---|
| 이름(닉네임) | O | - | 필수 | 앱 기능, 계정 관리 |
| 이메일 주소(구글·애플 연결) | O | - | 선택 | 계정 관리 |
| 사용자 ID(Supabase 익명 계정) | O | - | 필수 | 앱 기능, 계정 관리 |
| 구매 내역(세이브 `iap_orders`) | O | - | 필수 | 앱 기능 |
| 대략적인 위치(AdMob) | O | O | 필수 | 수집·공유 모두 애널리틱스, 광고 |
| 앱 상호작용(랭킹·리플레이, AdMob) | O | O | 필수 | 수집: 앱 기능·애널리틱스·광고 / 공유: 애널리틱스·광고 |
| 비정상 종료 로그·진단(AdMob) | O | O | 필수 | 애널리틱스 |
| 기기 또는 기타 ID(광고 ID) | O | O | 필수 | 수집: 애널리틱스·광고·사기 예방 / 공유: 애널리틱스·광고 |

  Supabase 는 처리 위탁이라 '공유' 가 아니다. 결제·로그인 기능이 바뀌면 이 표부터 고친다.
- 콘텐츠 등급(2026-12-05 IARC 저장, 메일 contact@wonderwheel.co.kr, 카테고리 게임): 폭력 예 — 사람 이외 대상(판타지 생명체), 판타지·픽셀/어린이다운 표현·비현실적 반응·확대 묘사 거의 없음·선혈 없음, 사람처럼 행동하는 생명체·실제 동물 폭력·위협적 음조 아니요. 공포·선정성·도박·비속어·규제 약물·거친 유머 아니요. 디지털 구매 예(디지털 재화 구매, **확률형 구매 예** — 캔은 결제 상품이고 선택 뽑기가 캔을 쓴다, 플레이어 간 거래 아니요). 사용자 상호작용·콘텐츠 교환 아니요(채팅 없음, 랭킹에 닉네임만 보임), 위치 공유·나치 기호·국가 정체성·테러·범죄 묘사 아니요.
  - 결과: 한국 GRAC 전체이용가(확률형 아이템), PEGI 3, ESRB 만 10세 이상(판타지 폭력), USK 12, 호주 M, 브라질 18. 호주·브라질은 확률형 구매 때문이다.
- 공개 테스트 국가: 대한민국 1개. 공개 테스트 국가는 프로덕션 트랙의 국가 설정과 같이 간다(프로덕션에 국가만 넣고 출시는 없다).
- 출시 노트(ko-KR): "캣트리스 첫 공개 테스트 버전이에요. 블록을 밟고 구덩이를 탈출하는 큐브 냥이를 만나 보세요!"
- 2026-12-05 게시 개요에서 변경사항 11개를 검토 제출했고 같은 날 게시됐다. 그런데 공개 테스트 트랙이 '일시중지' 상태라 테스터가 받을 수 없었다 → 같은 날 트랙 재개 + 의견 채널 contact@wonderwheel.co.kr 로 두 번째 검토 제출. 통과하면 참여 링크 https://play.google.com/apps/testing/com.wonderwheel.cattris (테스터 수 무제한).
- 첫 제출(11개)도 고급 설정의 PC용 Google Play Games 폼 팩터는 기본값(선택) 그대로. PC 대응 빌드는 코드 3 부터 — [play_pc.md](play_pc.md).

## 6. iOS (App Store)

| 항목 | 값 |
|---|---|
| 번들 ID | `com.wonderwheel.cattris` (2026-12-05 API 로 등록, 이름 CatTris) |
| 배포 프로파일 | `CatTris App Store` (팀 배포 인증서 wonderwheel_distribution) |
| ASC 앱 | `캣트리스` (Apple ID 6843327708, SKU `cattris-ios`, 기본 언어 한국어, 2026-12-05 크롬으로 만듦) |
| Codemagic 앱 | `Block` (kiliuswook/Block, 개인 계정), 워크플로 `ios-testflight`, 프로파일 참조 이름 `cattris_app_store` |
| 빌드 | `codemagic.yaml` 의 `ios-testflight`: Mac 에서 Godot 4.6.3 과 iOS 템플릿을 받아 프리셋 `iOS`(export_project_only)로 Xcode 프로젝트를 내보내고 `xcode-project build-ipa` 로 IPA → TestFlight. 빌드 번호는 TestFlight 마지막 번호 + 1(조회 실패면 Codemagic 값, 2026-12-08 — 워크플로마다 Codemagic 번호가 따로 세어져서) |
| 최소 iOS | 15.0 (Xcode 27 은 15 미만 배포 대상을 거절한다, 2026-12-05) |
| 표시 이름 | 지금 `Cat-Tris`(프로젝트 이름). 한국어 이름을 쓰려면 `config/name_localized` 를 넣어야 하는데 PC 창 제목도 바뀌어 보류 |

- 광고·결제(2026-12-07): AdMob iOS 켬(단위는 bm.md 2절), StoreKit 2 결제 플러그인. ASC 결제 상품 8개(소모성, 같은 id)를 `tools/asc_iap.py` 로 만들었다. 심사용 그림은 iPhone 크기(1290x2796)여야 한다 — 플레이 1080x1920 은 `IMAGE_INCORRECT_DIMENSIONS` 로 실패해 상품이 `MISSING_METADATA` 에 머문다.
- **테스트 광고 빌드 (2026-12-08)**: Codemagic 워크플로 `ios-testflight-testads`(캣트리스 iOS -> TestFlight (테스트 광고))는 `ios-testflight`와 같고, 내보내기 전에 `project.godot`에 `cattris/ads/force_test=true`를 넣어 광고만 구글 테스트 단위로 나오게 한다(bm.md 2절). 첫 빌드: 2026-12-08 Codemagic 테스트 광고 #2(커밋 b80c5f1) → TestFlight **0.1.0 (10)** VALID, 내부 테스트 그룹 자동 배포. TestFlight 에서 광고·보상 확인용이며 **이 빌드는 App Store 심사에 내지 않는다**. 실제 광고가 제대로 나오려면 App Store 출시 뒤 AdMob 의 iOS 앱을 스토어에 연결해야 한다(그 전에는 광고 게재 제한).
- AdMob 내보내기 플러그인은 헤드리스 내보내기에서 GoogleMobileAds SPM 패키지(`admob_spm`)를 Xcode 프로젝트에 잇지 못한다. Codemagic 내보내기 단계 뒤에 `tools/ios_spm_patch.gd` 를 돌려 잇는다. 플러그인 둘의 초기화는 AdMob 의 `dummy.cpp` 매크로로 같이 불린다(PC 내보내기로 확인).
- 계정 화면의 구글·애플 버튼은 네이티브 로그인 플러그인(`CatTrisAuth`)이 없어 누르면 "준비 중"이다(안드로이드도 같다).
- 첫 TestFlight 업로드: 2026-12-05 Codemagic 빌드 4번(커밋 aeaaac7) → 0.1.0 (4) 처리 완료(VALID), 내부 테스트 그룹 `내부 테스트`(모든 빌드 자동, 팀 사용자 원더 계정) 만듦. 외부 테스트 그룹 `외부 테스트`에 kilius@naver.com 넣고 빌드 4 베타 심사 제출(2026-12-06, 통과 뒤 초대 메일). IPA 는 `build/ios/ipa/cattris.ipa`(yaml artifacts 경로). 빌드 1~3 실패 원인: Xcode 27 최소 iOS 15, artifacts 경로 오타.
- iOS 프리셋 exclude 의 `addons/admob/ios/*` 는 pck 에서만 뺀다 — 내보내기 플러그인은 파일을 직접 읽어 Xcode 프로젝트에 넣는다. Godot 가 Info.plist 에 `ITSAppUsesNonExemptEncryption=false` 를 스스로 넣으므로 따로 넣지 않는다(넣으면 키가 겹친다).
- PC(윈도우)에서도 iOS 템플릿으로 Xcode 프로젝트 내보내기가 된다(`--export-release "iOS" build/ios/cattris.xcodeproj`, 2026-12-05 확인). IPA 는 Mac 에서만.

## 7. 정식 출시 준비 (2026-12-15 원더 "구글플레이, 앱스토어 정식 출시 진행. 게임 설명, 스크린샷 등 다시 준비. 상점 판매 상품 처리")

**지금 상태 (2026-12-15 API 로 확인)**: 플레이 프로덕션 트랙 비어 있음(국가 한국 1개만 지정), 공개 테스트 0.1.0 (20) · 등록정보 언어 ko-KR 하나 · 결제 상품 8개 ACTIVE(패키지 6개 없음). ASC 버전 `1.0` PREPARE_FOR_SUBMISSION · 상품 8개 READY_TO_SUBMIT(패키지 6개 없음) · 판매 지역(appAvailability) 없음 · TestFlight 마지막 (23).

**새로 준비한 것 (아직 스토어에 안 올림)**

- 설명 글: `store/play/ko-KR.json` 을 지금 게임(냥이 서바이벌 4인·싱글 무한모드·냥이 모으기·장비 7종·트로피 등급·출석)으로 다시 썼다. 예전 글은 없어진 스테이지·무한의 계단·피버·나만의 냥이 기준이었다. 간단한 설명 40자, 자세한 설명 898자.
- 스크린샷 8장 + 그래픽 이미지: `tools/store_shots.py .tmp_shots ../release/play-store`. 판 화면 3장은 새 캡처 `tests/store_ingame_cap.tscn`(냥이 넷 AI 서바이벌, 닉네임 치즈냥·Mango·구름빵·Tofu, 1초마다 찍음 — seed 11 의 18초·24초, seed 7 의 14초), 로비 4장은 `tests/mobile_shots.tscn --only=menu,gacha,gacha_result,gear_gacha_result`, 순위 1장은 `tests/battle_shots.tscn` 의 `battle_rank`. 문구는 SHOTS 표.
- App Store 등록정보: `store/appstore/`(app.json 버전 1.0.0 · 이름 캣트리스 · 부제 · 키워드 · 홍보 문구 · 설명 = 플레이 글 · 지원/개인정보 주소 · 카테고리 게임 > 액션·퍼즐, 보조 엔터테인먼트 · 연령 등급 설문(만화 폭력 가벼움·뽑기·음성 대화·광고) · 심사 메모 · 스크린샷 iPhone 1290x2796 8장·iPad 2048x2732 8장). 도구 `tools/appstore.py`·`appstore_screens.py` 는 스킬 폴더에서 복사. `python tools/appstore.py check` 오류 0.

**원더 결정 (2026-12-15)**: "추천대로 진행 / 국가는 글로벌 서비스로 모든국가로 / 음성대화 잠시 막아줘 / 슈퍼베이스 무료로 진행".

**한 것 (2026-12-15)**

| 일 | 결과 |
|---|---|
| 패키지 상품 6개 등록 (`pkg_cat_1~3` ₩1,200·3,300·5,900, `pkg_gear_1~3` ₩2,500·4,900·9,900) | 플레이 ACTIVE · ASC READY_TO_SUBMIT(심사용 그림 `release/appstore/iap_review_pkg_1290x2796.png` = 상점 패키지 카드). 첫 상품이라 앱 버전과 함께 심사에 낸다 · 2026-12-15 냥이 패키지에 골드(600·1,400·2,800)를 넣어 `tools/play_products.py`·`asc_iap.py` 설명 글을 고쳤지만 **두 스토어 상품 설명은 아직 예전 글(캔만)** — 원더가 말하면 올린다 |
| 모든 나라 판매 | 플레이: 상품 14개 모두 174개 지역(원화 값을 구글 환산표로, `tools/play_products.py 2026/01`), 프로덕션 트랙 국가 = 전부 선택·저장(게시 개요에서 검토 제출 대기). ASC: 앱 판매 지역 175개 중 중국 본토 뺌(게임 판호 없음), 새 나라 자동 포함, 가격 무료, 상품 14개 175개 나라 |
| 언어 | 한국어 + 영어(en-US) 등록정보·상품 이름. 영어 글 `store/play/en-US.json`·`store/appstore/metadata/en-US/`, 영어 스크린샷은 게임을 영어로 찍은 `.tmp_shots_en`(`--loc=en`)로 `python tools/store_shots.py .tmp_shots_en ../release/play-store/en-US --en`, 올리기 `tools/play_images.py ../release/play-store/en-US --lang=en-US`. 다른 11개 언어 등록정보는 아직 없음(게임 안 글은 13개 언어) |
| 음성 대화 | 꺼 둠(`GameState.VOICE_FEATURE`, [voice_chat.md](voice_chat.md) 0절), 안드로이드 마이크 권한 뺌, 설명 글·심사 메모·ASC 연령 등급(messagingAndChat 거짓)에서 뺌. 그래서 IARC 다시 답하기·데이터 보안 오디오·방침 음성 문단은 필요 없어짐 |
| 계정 로그인 버튼 | 앱 빌드에서 숨김([account.md](account.md)). 구글 OAuth 프로덕션 게시는 로그인을 실제로 붙일 때로 미룸 |
| 버전 | 1.0.0, 안드로이드 코드 21 (`export_presets.cfg`, `project.godot`) |
| 등록정보 올림 | 플레이 ko·en 글·스크린샷·그래픽(검토 중), ASC `appstore.py push`(버전 1.0 → 1.0.0, ko·en 글·스크린샷·연령 등급·심사 정보), 콘텐츠 권한 = 제3자 콘텐츠 없음 |
| Supabase | 무료 플랜 유지 (원더) |
| AAB | `../release/cattris-1.0.0+21.aab`(119MB, 커밋 59bd7ba, 마이크 권한 없음 확인) → 플레이 프로덕션 초안 `1.0.0 (21)`, 출시 노트 `store/release_notes/1.0.0/`(ko·en) — `python tools/play_upload.py <aab> production 1.0.0 store/release_notes/1.0.0` |
| ASC 앱 개인정보(웹, 게시함) | 신원에 연결됨: 사용자 ID·게임 플레이 콘텐츠·구입 내역(앱 기능), 제품 상호 작용(분석·앱 기능·타사 광고). 연결 안 됨: 대략적인 위치·기기 ID(타사 광고·분석), 광고 데이터(타사 광고), 충돌·실적 데이터(분석). 추적 = 모두 아니요(ATT 창을 띄우지 않으므로). 플레이 데이터 보안 표와 같은 범위 |

**남은 일**

| 일 | 상태 |
|---|---|
| 푸시(4870204) → Codemagic `ios-testflight` #11 → 1.0.0 (24) 를 ASC 버전에 붙이고 상품 14개와 함께 심사 제출 | 2026-12-15 끝 (원더 "모두 진행"), 심사 대기 중 |
| 플레이 프로덕션 1.0.0 (21) draft → 전체 출시(completed) + 게시 개요 검토 제출 | 2026-12-15 끝, Google 검토 중 |
| 디스코드 출시 공지(`--store both`, 출시 노트 ko-KR) | 2026-12-15 끝 |
| 두 스토어 승인 뒤 스토어 페이지 확인 | 대기 |
| 웹(m/) BM 모의 모드(`bm.gd` `WEB_PREVIEW="mock"`) | 출시 직전에 정함 (앱 빌드와 무관) |
| 출시 뒤: AdMob 앱을 두 스토어에 연결, `app-ads.txt` 확인 | 출시 뒤 |
| 쿠폰 칸 iOS 표시(`coupon_popup.gd` `ENABLED_IOS`) — 3.1.1 로 거절되면 끄고 다시 낸다 | 그대로 냄 |

> 함정(2026-12-15): 첫 인앱 상품은 앱 버전과 함께 내야 해서 API `inAppPurchaseSubmissions` 가 409 로 막힌다. ASC 상품 페이지마다 **[심사에 추가] → [iOS 제출 초안]** 을 눌러 버전 제출 묶음에 넣고 **[심사를 위해 제출]** 한 번으로 냈다.

## 7.2 1.0.1 (22) 플레이 프로덕션 — PC 세로 화면 (2026-12-16 원더 "PC 배포 진행해줘")

- PC용 Google Play Games 는 휴대폰과 같은 트랙을 쓰므로 PC 배포 = 프로덕션 새 출시다(휴대폰도 함께 업데이트).
- 커밋 0c1cce4(8efb37d + 버전 1.0.1·코드 22), AAB `../release/cattris-1.0.1+22.aab`(122MB, arm64 + x86_64) — `git archive` 사본(E:/jtmp/ctbuild)에서 빌드. 출시 노트 `store/release_notes/1.0.1/`(ko·en).
- 들어간 것: PC 세로 화면·버튼 키 칩([play_pc.md](play_pc.md) 12절), 멀티 트로피 상대 반영(엘로)·반값, 멀티 판 골드(순위 반 + 오른 층), iOS 광고 뒤 소리(안드로이드 무관).
- 프로덕션 전체 출시(completed)로 커밋 → 게시 개요에서 Google 검토 중(관리형 게시 꺼짐이라 통과하면 바로 게시).
- 등록정보 'PC용 Google Play Games 스크린샷'에 `../release/play_pc_screens_20261216/pc_1920x1080/` 7장(ko-KR 기본 등록정보)을 넣고, 원더 결정(12-16 "AI 생성 라벨 지정")대로 AI 애셋 선언을 'AI 생성·수정 라벨'로 해 7장에 라벨을 달아 저장 → 검토 제출(앱 1.0.1 (22) 검토가 다시 시작되며 함께 묶임). 휴대폰 스크린샷·아이콘·그래픽에는 라벨을 달지 않았다. PC 로고(600×400)·그래픽 이미지(16:9)는 아직 없다.
- 디스코드 스토어 업데이트 공지 올림(`--store play --version 1.0.1`). 다음 빌드는 코드 23.

## 7.3 출시 뒤 업데이트 알림 값 (2026-12-18, [app_update.md](app_update.md))

- **플레이 프로덕션 출시가 Google 검토를 지나 게시되면** 서버 `app_version` 안드로이드 `latest_version` 을 그 버전으로 올린다(운영툴 `앱 버전` 탭 또는 SQL). 그러면 옛 버전 앱이 로비에서 알림 창을 띄운다. 단계별 출시면 100% 가 된 뒤에 올린다.
- iOS 는 앱이 App Store 판매 버전을 직접 읽으므로 할 일이 없다.
- 옛 앱을 막아야 할 때(서버·세이브 형식이 바뀜)만 `min_version` 을 올린다 — 그 버전 아래는 업데이트 전까지 게임을 못 한다.
- **iOS 프리셋 `application/short_version` 을 `config/version` 과 같게** 맞춰 내보낸다(앱이 제 버전을 config 로 안다). 12-19 1.0.2 로 셋(config·안드로이드·iOS)을 맞췄다.

## 7.4 1.0.2 라이브 업데이트 (2026-12-19 원더 "지금까지 수정한 내용들 푸쉬하고, 구글플레이, 앱스토어 라이브 업데이트 진행해줘")

- 버전: 세 곳 모두 **1.0.2** — `config/version`, 안드로이드 `version/name`·`version/code=23`, iOS `short_version`. ASC 에 만들어 둔 1.0.1(제출 준비 중, 빌드 없음)은 1.0.2 로 번호만 바꿨다(1.0.1 iOS 는 낸 적 없다). 플레이는 1.0.1 (22) 다음이라 이름도 올렸다.
- 들어간 것(플레이 1.0.1 뒤): 서바이벌 결과창 개선, 냥냥 장풍(8번째 장비)·모바일 대시 없앰, 서바이벌 판 시작 용암 멈춤, 팝업 때 위 바 남김, 13개 언어 글자 넘침 정리, 업데이트 알림 창, 시작 스플래시(원더휠 CI 영상), 출석 주사위·패키지 값 조정, 서바이벌 AI 버팀 끔, 코드리뷰 1~8(세이브·서버 시계 등). 냥이 목소리는 빌드에서 빠져 있다(`Voice.ENABLED` 끔). iOS 는 1.0.0 뒤라 1.0.1 의 멀티 트로피·골드 변경과 광고 뒤 소리 고침도 함께 들어간다.
- 출시 노트: 플레이 `store/release_notes/1.0.2/`, App Store `store/appstore/metadata/<언어>/release_notes.txt`(1.0.1 몫 세 줄을 더 담았다).
- 플레이: AAB `../release/cattris-1.0.2+23.aab`(123MB) — 커밋 1f1ff2b9 의 `git archive` 사본(E:/jtmp/ctbuild)에서 빌드(사본에는 `android/build` 와 `android/.build_version` 을 dev 에서 복사해 넣어야 한다 — 없으면 "버전 정보가 없습니다" 로 실패). 프로덕션 전체 출시(completed) 커밋 → Google 검토 중. 다음 빌드는 코드 24.
- iOS: Codemagic `ios-testflight`(실제 광고) #12 (1f1ff2b) → **1.0.2 (25)** VALID → `appstore.py push --attach-build --submit --version 1.0.2` 로 붙여 심사 제출(WAITING_FOR_REVIEW, 승인 뒤 자동 출시).
- 디스코드 스토어 업데이트 공지 올림(`--store both --version 1.0.2`).
- 남은 일: 플레이 게시 뒤 서버 `app_version` 안드로이드 `latest_version` 을 1.0.2 로(7.3절). iOS 1.0.2 출시 뒤 AdMob iOS 앱 '업데이트 확인'.

## 7.6 1.0.4 (25) 플레이 프로덕션 (2026-12-20 원더 "모든 작업이 완료되면 구글플레이에 서비스 배포 진행해줘")

- 플레이만. `config/version`·안드로이드 `version/name` 1.0.4, `version/code=25`. iOS 프리셋 `short_version` 은 심사 중인 1.0.2 그대로.
- 들어간 것(1.0.3 뒤): 째깍 폭탄 장비·모든 장비 판 시작 쿨타임 10초, 싱글 무한모드 부활 한 번(광고·VIP 무료), 장비 그림 퀄리티업·단계별 그림, 블록 착지 이펙트, VIP 프로필 테두리, VIP 출석 보상 강조. 멀티 규칙 버전이 올라가 예전 앱과는 매칭되지 않는다.
- 출시 노트 `store/release_notes/1.0.4/`. AAB `../release/cattris-1.0.4+25.aab`(git archive 사본에서 빌드). 다음 빌드는 코드 26.
- 커밋 e776c7c1 에서 빌드, 프로덕션 전체 출시(completed) → Google 검토 중. 디스코드 공지 올림. 같은 때 1.0.3 게시를 확인해 서버 `app_version` 안드로이드 `latest_version` = 1.0.3 으로 올림. **1.0.4 게시되면 1.0.4 로.**

## 7.5 1.0.3 (24) 플레이 프로덕션 (2026-12-20 원더 "구글플레이 라이브 배포")

- 플레이만. `config/version`·안드로이드 `version/name` 1.0.3, `version/code=24`. iOS 프리셋 `short_version` 은 심사 중인 1.0.2 그대로 — 다음 iOS 제출 때 config 와 맞춘다.
- 들어간 것(1.0.2 뒤): 블록 공중 멈춤 고침, 서바이벌 방장 = 지연 가장 짧은 사람(규칙 버전 7), 장비 사용 장면(코드 렌더)·장비 그림 8종×4단계 새로, UI/UX 2차(글자 크기 단계·두 버튼 줄·상점·우편·결과창 정리·인게임 이펙트), 13개 언어 글자 넘침 추가 고침, 갈고리 줄 굵기.
- 출시 노트 `store/release_notes/1.0.3/`. AAB `../release/cattris-1.0.3+24.aab`(git archive 사본에서 빌드). 다음 빌드는 코드 25.
- 커밋 e616a7d6 에서 빌드, 프로덕션 전체 출시(completed) → Google 검토 중. 디스코드 공지 올림.
- 1.0.2 게시 확인(12-20 스토어 페이지 새로운 기능) → 서버 `app_version` 안드로이드 `latest_version` = 1.0.2 로 올림(SQL Editor). **1.0.3 게시되면 1.0.3 으로 올린다.**

## 7.1 App Store 1.0.0 거절 대응 (2026-12-16 원더 "앱스토어 리젝 대응", "직접 영상 찍어서 전달해줘")

- 거절 사유: **Guideline 2.1 - Information Needed** (버그가 아니라 정보 요청). 실제 기기 화면 녹화(앱 실행부터, 계정·UGC·유료 기능 포함) + 앱 목적·대상, 사용법, 외부 서비스, 지역 차이, 규제 자료, 인앱 결제 품목을 회신과 심사 메모(Notes)에 달라는 것. 상품 14개는 "심사 준비됨"으로 돌아왔다.
- 영어 답변문: `store/appstore/review_reply_2026-12-16.txt` — 같은 내용을 심사 메모(`review_information/notes.txt`)에도 넣는다.
- 녹화: 원더가 손으로 찍지 않고 **Codemagic `ios-review-recording` 워크플로**가 찍는다. 심사에 낸 코드 그대로를 iOS 시뮬레이터용으로 빌드해 켜고(영어, iPhone Pro), 빌드 안에서만 `cattris/review_demo=true` 를 넣어 앱이 스스로 화면을 지나가게 한다(`mobile/review_demo.gd`, `boot.gd` 가 한 번 띄운다). 흐름: 스플래시 → 첫 닉네임(Kitty) → 출석 → 플레이 탭 → 서바이벌 한 판(대기룸 → 빈자리 AI, 내 냥이도 AI 손으로 40초 뒤 손을 뗀다) → 결과 → 싱글 무한모드 한 판 → 뽑기 탭·확률 보기(골드 30 이상이면 한 번 뽑기) → 캐릭터 → 장비 → 상점(끝까지 넘겨 상품 보이기) → 설정. 테스트 광고(`ads/force_test`)도 켠다. WebRTC 확장은 iOS 기기용(arm64)만 있어 시뮬레이터에 링크되지 않으므로 녹화 빌드에서는 `webrtc_native.gdextension` 의 `ios.*` 줄을 지워 뺀다(프리셋 `no-webrtc` 태그로는 iOS 내보내기에서 빠지지 않았다). Godot 4.6.3 공식 템플릿의 시뮬레이터 `libgodot.a` 는 x86_64 만 들어 있어 `ARCHS=x86_64` 로 빌드하고 Apple Silicon 맥의 Rosetta 로 돌린다(iOS 26 시뮬레이터는 x86_64 앱 설치를 거절해 Xcode 16.4 · iOS 18 시뮬레이터를 쓴다). CI 시뮬레이터에는 소리 장치가 없어 CoreAudio 초기화에서 앱이 죽으므로 녹화 빌드는 `audio/driver/driver="Dummy"` 로 소리를 끈다(영상에 소리 없음) — 그러면 `Matchmaker.can_go_online()` 이 거짓이라 서바이벌은 AI 셋과 하는 판으로 진행된다(실제 출시 빌드는 그대로). 결과는 아티팩트 `recording/review-demo.mp4`.
- 개발 PC 시험: `godot --path . res://tests/review_demo.tscn -- --mobile --review-demo --shots --nick-ask --attend-ask` → `.tmp_shots/review/` 단계별 캡처(오프라인).
- 시뮬레이터는 실제 결제창을 띄우지 않으므로 녹화는 상점 상품 목록까지 보여 주고, 결제 품목은 답변문 7항에 적었다.
- 뽑기 결과 뒤에는 새 냥이 안내 창이 떠서 자동 진행이 거기서 멈췄다(7차) — `_close_gacha_flow()` 가 기계 연출·안내 창·결과 트레이를 차례로 닫는다. 싱글 판 끝은 `board.playing` 이 꺼지는 것으로 안다. 개발 PC 시험에서 뽑기까지 보려면 `--demo-gold`.
- **2026-12-16 회신·재제출 끝**: 8차 녹화(태그 `review-demo-20261216h`)를 앞 452초로 자르고 720 폭으로 줄여(`../release/cattris-1.0.0-24-review-recording.mp4`, 9.4MB) App Store Connect 회신에 답변문과 함께 첨부해 보냈다. 심사 메모(Notes)는 `appstore.py push --no-screenshots` 로 올렸고, 버전 화면 [심사 업데이트] → 제출 화면 [앱 심사에 다시 제출]로 앱 1.0.0 (24) + 인앱 상품 14개가 "심사 대기 중"이 됐다. 회신 칸은 4,000자 제한이다. 영상에서는 골드가 모자라 실제 뽑기 장면은 없고 뽑기 화면·확률 목록까지 보인다.
- 빌드 경고 ITMS-90176(`en_XA.lproj` 잘못된 로케일): 개발용 의사 로케일 번역을 iOS 내보내기 전에 project.godot 에서 뺀다(`codemagic.yaml` 내보내기 단계, 5ce7f2c).

## 7.7 1.0.5 (26) 플레이 출시 준비 (2027-01-02 원더 "캣트리스 구글플레이 배포 작업 준비")

- **준비만, 제출 안 함.** `config/version`·안드로이드 `version/name` 1.0.5, `version/code=26`. iOS 프리셋 `short_version` 은 1.0.2 그대로.
- 상태: 플레이 프로덕션 1.0.4 (25) 게시됨(12-20 제출, 스토어 '새로운 기능' 확인). 1.0.4 뒤 커밋 92개, 모두 main 에 푸시된 상태에서 준비.
- 들어가는 것(1.0.4 뒤): 새 타이틀(Sky Race 시안 A·언어별 로고)·인트로 영상 뺌, 처음 실행 선물 발톱 빔, 캐릭터 리그·냥이 움직임·로비 인사·쓰러짐 유령, 째깍 폭탄 범위·쿨타임 조정과 즉시 폭발·충돌, UI/UX 1~5차(팝업·버튼·보상·결과·상점), 설정 맨 아래 게임 버전, 스타터 팩 판매 끔, 사운드·진동 피드백, 불덩이·떨어지는 방해 요소 정리. 멀티 규칙 버전이 올라 1.0.4 앱과는 매칭되지 않는다(PROTO 10→14, 8→12).
- 출시 노트 `store/release_notes/1.0.5/`(ko·en). AAB `../release/cattris-1.0.5+26.aab`(git archive 사본에서 빌드).
- 제출 전 남은 일: 플레이 API 로그인 만료(원더 `gcloud auth login`), 이미지 예산 어긋남 7장(`shared/sky_race/logo_*`·`reward_parts/vip-crown*` — 무손실로 둔 것인지 확인), 실기기 확인, 게시 뒤 서버 `app_version` latest 1.0.5(강제 여부는 원더), 그 뒤 플레이 `starter` 상품 비활성(8절).

## 8. 남은 일 (예전)

- **스타터 팩 상품 내리기 (2026-12-25 원더 "스타터팩은 제거")**: 게임은 판매를 껐다(`Bm.STARTER_ON = false`, [bm.md](bm.md) 2절). 이 코드가 든 새 빌드가 두 스토어에 나간 뒤 플레이 콘솔·App Store Connect 의 `starter` 인앱 상품을 비활성(삭제 아님 — 예전 구매 기록·복원)으로 바꾼다. 그 전에 내리면 옛 빌드 사용자가 상점에서 결제 실패를 본다.

- 플레이 공개 테스트 트랙 재개 검토 결과 확인(제출 2026-12-05), 통과 뒤 스토어 페이지·참여 링크 확인
- AdMob 앱을 스토어에 연결, `app-ads.txt`
- 구글 로그인 OAuth 앱 프로덕션 게시, 안드로이드 OAuth 클라이언트(업로드 키·앱 서명 키 SHA-1)
- iOS: TestFlight 에서 샌드박스 결제·광고 확인, Apple 로그인, 표시 이름 한국어, 심사용 등록정보(store/appstore/)
