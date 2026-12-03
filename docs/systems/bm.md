# 모바일 BM (보상형 광고 · 인앱결제 · VIP)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-01 |
| 게임 버전 | 0.1.0 |
| 상태 | 1단계 구현됨(모의 광고·모의 결제, 디버그 빌드 전용). AdMob 광고 ID와 실제 광고 코드 경로까지 들어갔고 **광고 플러그인은 아직 설치 안 함**(원더 승인 대기, 실기 미확인). 결제 SDK와 서버 영수증 확인은 미구현 — 그 전까지 릴리스 빌드에서는 BM 화면이 전부 숨는다 |

설계 원문: https://claude.ai/artifact/PtxBBQuGD4xyjHd4EUmXFN (2026-12-01 원더 확인).
모바일 빌드 전용이다. 스팀·웹은 `Platform.supports_ads()`/`supports_iap()`가 거짓이라 관련 버튼이 전부 숨는다(웹 확인 모드 `?bm=test` 만 예외 — 4.1절).

## 1. 원칙

- 유료 재화는 기존 **통조림 캔**이다. 새 재화를 만들지 않는다.
- 광고는 사용자가 버튼을 눌러 보는 **보상형뿐**이다. 전면 광고·배너는 없다(원더 결정).
- "광고제거" 대신 **VIP**: 보상형 광고의 보상을 광고 없이 받는다. 하루 상한은 무료 사용자와 같다.
- 랭킹 점수에 영향을 주는 이어하기·부스트는 넣지 않는다.

## 2. 보상형 광고 자리

| id | 위치 | 보상 | 하루 상한 | 조건 | VIP |
|---|---|---|---|---|---|
| `gold2x` | 결과창 `골드 2배 받기` | 이번 판 정산 골드를 한 번 더 지급(하루 첫 판 2배와 겹치면 3배) | 8 | 정산 골드 50 이상 | 정산 때 자동 적용 |
| `free_gacha` | 캡슐 뽑기 일반 열 `무료 뽑기` | 랜덤 뽑기 1장, 연출 그대로 | 3 | 랜덤 풀이 남아 있을 때 | 광고 없이 버튼만 |
| `daily_can` | 상점 `캔 1개 받기` | 캔 1 | 1 | 늘 | 그날 첫 접속(타이틀 진입) 때 자동 지급 |
| `levelup2x` | 레벨업 팝업 `보상 2배` | 그 레벨업 골드를 한 번 더 | 없음 | 레벨업 팝업이 뜰 때 | 자동 적용 |

규칙: 버튼에 광고 아이콘과 보상 숫자를 적는다 · 광고가 준비 안 됐으면 회색 "광고 준비 중" · 보상은 "보상 지급" 신호 뒤에만 준다 · 횟수는 기기 날짜(`claim_daily_bonus()`와 같은 방식)로 세이브에 센다.

### 광고 ID (AdMob, 안드로이드)

2026-12-01 AdMob에 앱 "캣트리스"(안드로이드, 스토어 미등록)와 보상형 광고 단위 4개를 만들었다. 값은 `project.godot`의 `cattris/ads/android/*`에만 둔다.

| 설정 키 (`cattris/ads/android/`) | AdMob 이름 | ID |
|---|---|---|
| `app_id` | 캣트리스 (앱 ID) | `ca-app-pub-8781487635021961~1063574615` |
| `gold2x` | `rewarded_gold2x` | `ca-app-pub-8781487635021961/4811247933` |
| `free_gacha` | `rewarded_free_gacha` | `ca-app-pub-8781487635021961/4111254837` |
| `daily_can` | `rewarded_daily_can` | `ca-app-pub-8781487635021961/7758468762` |
| `levelup2x` | `rewarded_levelup2x` | `ca-app-pub-8781487635021961/9680431230` |

**디버그 빌드는 늘 구글 공개 테스트 단위** `ca-app-pub-3940256099942544/5224354917`을 쓴다(`admob_ads.gd`의 `TEST_UNIT` — 자기 광고를 누르면 계정이 정지될 수 있다). 릴리스 빌드만 실제 단위를 쓴다. iOS 광고 ID는 없다(iOS 빌드는 AdMob이 꺼져 있다).

구현 세부:

- `gold2x`의 정산 골드는 **하루 첫 판 2배를 곱하기 전 값**이다(조건 50 이상도 이 값). 골드 블록·피버 코인·레벨업 골드는 들어가지 않는다. 정산 연출이 끝나야 버튼이 열린다.
- `levelup2x`는 결과창의 레벨업 팝업에서만 받는다. 버튼으로 바로 나가 팝업을 건너뛰면 없다(VIP는 정산 때 받으므로 상관없다). 한 판에 여러 레벨이 오르면 합계를 한 번 더 준다.
- `daily_can`을 아직 안 받은 날 VIP를 사면 상점에서 광고 없이 받는다. VIP 자동 지급은 스플래시가 걷힐 때 한 줄로 알린다.
- VIP 자동 적용은 광고나 결제가 되는 빌드에서만 통한다(`Bm.vip_on()`).

## 3. 인앱결제 상품

| 상품 id | 이름 | 가격 | 내용 | 종류 |
|---|---|---|---|---|
| `cans_10` | 캔 한 줌 | ₩1,200 | 캔 10 | 소모성 |
| `cans_55` | 캔 꾸러미 | ₩5,900 | 캔 50 + 5 | 소모성 |
| `cans_120` | 캔 상자 | ₩12,000 | 캔 100 + 20 | 소모성 |
| `cans_260` | 캔 창고 | ₩25,000 | 캔 200 + 60 | 소모성 |
| `cans_700` | 캔 트럭 | ₩59,000 | 캔 500 + 200 | 소모성 |
| `starter` | 스타터 팩 | ₩3,300 | 캔 40 + 골드 3,000 + 히든 파츠 라면 세트(`hidden_a01`~`hidden_a03`, 파츠 12개) | 1회, 설치 후 7일만 노출(설치일 포함 7일) |
| `vip` | VIP | ₩9,900 | 2절의 VIP 열 + 즉시 캔 30 + 유저 HUD 아바타 VIP 테두리 | 비소모성(영구), 설정에 `구매 복원` |

- 캔 팩은 상품마다 **첫 구매 때 기본 캔 2배**(보너스 몫은 그대로).
- **골드 교환**(결제 아님, 캔 소비): 10캔 → 800골드, 50캔 → 4,500골드.
- 재화 알약 `[+]`는 상점 페이지(캔 팩·스타터·VIP·골드 교환·하루 캔, [shop.md](shop.md))를 연다. 골드 `[+]`는 골드 교환 절. PC 확인 모드(`?bm=test`)만 예전 충전 팝업을 쓴다.
- 골드 교환은 결제가 아니라서 결제가 없는 모바일 빌드에서도 된다(`Bm.exchange_on()`).
- **확률 표시**: 뽑기 열마다 "지금 나올 수 있는 냥이 n종, 각 1/n · 글자는 빈 글자 중 균등"을 볼 수 있어야 한다(게임산업법·구글 정책).
- 캔 수 = 기본 + 보너스, 첫 구매는 기본 × 2 + 보너스 (예: `cans_55` 첫 구매 105).
- 산 골드(스타터·골드 교환)는 누적 획득 골드(`gold_earned`, 업적)에 넣지 않는다. 광고로 받은 골드는 넣는다.
- `구매 복원`은 VIP만 되살린다. 즉시 캔 30은 다시 주지 않는다.
- 게임 초기화(`reset_all()`)는 광고 횟수만 지우고 **결제 기록(VIP·첫 구매·스타터·설치일)과 스타터 라면 세트는 남긴다** — 초기화로 첫 구매 2배를 되풀이하지 못하게.
- 세이브를 읽을 때 결제 기록은 합친다(클라우드에서 받은 세이브가 산 것을 지우지 않는다).
- 구매 창에 청약철회 안내 문구(`BM_REFUND` — 초안, 출시 전 문구 확인 필요).

## 4. 구현 구조

- `platform/platform_base.gd`: `show_rewarded(placement)`, `rewarded_ready(placement)`(비우면 아무 자리나), `purchase(sku)`, `restore_purchases()`, `price_text(sku)` + 결과 신호. 기본 구현은 no-op/실패.
- `mobile/mobile_platform.gd`: 실제 SDK 플러그인이 없으면 **디버그 빌드에서만** 모의 광고·모의 결제로 성공 처리한다. **릴리스 빌드에서 플러그인이 없으면 `supports_*()`가 거짓**이다(공짜 캔 방지).
- `mobile/admob_ads.gd`: AdMob 어댑터. Poing Studios `godot-admob-plugin` **v5.1.0**의 애드온 API에 맞췄고, 애드온이 없어도 파싱되게 스크립트를 경로로 `load()`한다. 안드로이드 + 네이티브 싱글턴 `PoingGodotAdMobRewardedAd` + 애드온 스크립트가 다 있을 때만 켜진다(`available()`).
  - 시작: `MobileAds.initialize()` 완료 → 네 자리 광고를 미리 불러온다(`RewardedAdLoader.load`).
  - 보기: 보상 신호(`on_user_earned_reward`)가 온 뒤에만 참. 닫힘이 먼저 오면 0.5초 더 기다린다. 10초 안에 광고 화면이 안 뜨거나 표시 실패면 거짓. 끝나면 `destroy()` 하고 그 자리를 다시 불러온다.
  - 불러오기 실패: 30초부터 두 배씩(최대 10분) 늘려 다시 시도. 불러온 지 55분 지난 광고는 버리고 다시 불러온다.
  - 준비 상태가 바뀌면 `store_state_changed` → `Bm.changed`로 버튼을 다시 그린다. 버튼은 자리별로 준비를 본다(`Bm.ad_ready(자리)`).
- `core/`는 `Platform`만 부른다. `core/ → mobile/` 참조 금지 규칙 유지.
- 상태는 `GameState`(save.json): `vip`, `ad_counts`(`{"day", 자리 id: 횟수}`), `iap_first`, `starter_bought`, `install_day`.
- 상한·보상·가격 판정과 지급은 `core/autoload/bm.gd`(autoload `Bm`) 한 곳. 화면은 `Bm.claim_*()`/`Bm.buy()`/`Bm.exchange()`만 부르고 `Bm.changed`로 다시 그린다.
- 화면: `mobile/ui/shop_page.gd`(상점) · `core/scripts/charge_popup.gd`(카드·구매, PC 확인 모드의 충전 팝업) · `gacha_odds.gd`(확률) · `bm_popup.gd`(껍데기) · `bm_ui.gd`(광고 버튼), 결과창·레벨업 버튼은 `death_popup.gd`, 무료 뽑기·확률 버튼은 `title.gd`, VIP 테두리는 `user_hud.gd`, 구매 복원은 `settings_panel.gd`(컨트롤러·키보드와 같은 줄).
- 확률 팝업은 광고·결제와 상관없이 **모든 플랫폼**에 뜬다.
- 모의 광고 0.5초, 모의 결제 0.3초(`mobile_platform.gd`의 `MOCK_*`). 데스크톱에서 보려면 `-- --mobile`.
- 테스트 `res://tests/test_bm.tscn` → `ALL TESTS PASSED`, 캡처 `res://tests/bm_shots.tscn` → `.tmp_shots/bm/<화면>@<크기>.png`.

### 4.0 평소 모바일 웹 (2026-12-03, 원더 지시 "웹에서도 광고보기, VIP 등 보이게" → 결정 "모의로 실제처럼")

평소 모바일 웹(`m/`, `?bm=test` 없음)에는 광고·결제 SDK가 없다. 지금은 **모의 광고·모의 결제로 실제처럼 동작**한다(`WEB_PREVIEW = "mock"`) — 상점의 매일 무료(캔 받기)·VIP·스타터 팩·캔 팩 5종·골드 교환, 결과창 `골드 2배 받기`, 레벨업 `보상 2배`, 캡슐 뽑기 `무료 뽑기`가 다 보이고, 누르면 0.5초(광고)·0.3초(결제) 뒤 보상이 **평소 저장에 들어간다**(첫 구매 2배·하루 횟수·VIP 효과도 평소 규칙대로). 공개 주소라 누구나 공짜로 재화를 얻고 랭킹에도 반영된다 — 원더가 알고 고른 것이다. 실제 결제로 오해하지 않게 상점 제목 아래에 `웹 체험판: 실제 결제·광고 없이 바로 받아요`(`BM_WEB_MOCK_NOTE`)를 늘 띄운다.
동작은 `core/autoload/bm.gd`의 `WEB_PREVIEW` 한 곳이 정한다: `"mock"`(지금 — `mobile_platform.gd`의 `mock`이 웹에서 켜진다) · `"show"`(보여만 주고 누르면 "안드로이드 앱에서 이용할 수 있어요"(`BM_APP_ONLY`), 재화 지급 없음, `구매 복원` 숨김) · `"hide"`(예전처럼 숨기고 "준비 중"). 안드로이드·스팀·PC 웹 루트·`?bm=test`(따로 저장)는 이 값과 상관없다. 회귀 `res://tests/test_bm.tscn`의 `_test_showcase`.

### 4.1 웹 확인 모드 (`?bm=test`, 2026-12-01)

배포된 웹에서 BM 화면을 눈으로 보기 위한 모드. 주소에 `?bm=test` 가 있을 때만 켜지고, 없으면 전부 숨는다.

- 주소: PC https://kiliuswook.github.io/Block/?bm=test · 모바일 https://kiliuswook.github.io/Block/m/?bm=test (PC 주소를 폰으로 열면 쿼리째 `m/` 로 넘어간다)
- 판정은 `platform/bm_test.gd` `on()`. 모바일 웹은 `mobile_platform.gd` 의 모의 모드, PC 웹은 `platform/mock_store_platform.gd` 를 쓴다. 모의 광고 0.5초, 모의 결제 0.3초로 늘 성공한다.
- 화면 맨 위에 빨간 띠 `테스트 모드: 실제 결제·광고가 아닙니다`(`BM_TEST_BANNER`)가 늘 떠 있다.
- 세이브는 `user://bmtest_save.json`, 리플레이는 `user://bmtest_replay_*.dat` 로 따로 쓴다. 실제 세이브는 읽지도 쓰지도 않는다. 랭킹은 오프라인(목업), 클라우드는 꺼진다.
- 디버그 빌드는 `-- --bm-test` 로도 켠다. 안드로이드·스팀 출시 빌드에서는 켤 수 없다.

## 5. 남은 것 (계정·외부 작업 필요, `docs/my_tasks.md`)

- **광고 플러그인 설치**(원더 승인 대기): `godot-admob-plugin` v5.1.0 (MIT, https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0). Godot 4.6.3용 파일이 따로 있다.
  - `poing-godot-admob-v5.1.0.zip`(2,918,625바이트, sha256 `8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f`) → `addons/admob/`, 프로젝트 설정 플러그인 `AdMob` 켜기(켜면 안드로이드·iOS 라이브러리를 스스로 내려받는다)
  - `android-template-v4.6.3.zip`(359,197바이트, sha256 `f7fdf644d50c0e231d8f02ae044057e489d0bcafcf50e908a4858477e7ee05ee`) → `addons/admob/android/bin/`
  - 에디터에서 안드로이드 빌드 템플릿 설치(`android/build`, git 제외) + `Mobile` 프리셋 `gradle_build/use_gradle_build=true`(미리 만든 APK 익스포트는 지원 안 함). minSdk 24 이상, compileSdk 35 이상(Godot 4.6.3 템플릿 기본값 24/36이라 충족)
  - 앱 ID는 애드온이 매니페스트에 넣는다: `admob/general/android/app_id`에 위 앱 ID를 **꼭** 적는다(기본값은 구글 테스트 앱 ID). 광고 식별자 권한 `AD_ID`도 애드온이 넣는다 → 플레이 데이터 보안에 표시
  - `Web`·`WebMobile`·`Steam` 프리셋의 제외 목록에 `addons/admob/*` 추가, iOS를 안 하면 `admob/general/ios/enabled=false`
  - 빌드 때 gradle이 `com.google.android.libraries.ads.mobile.sdk:ads-mobile-sdk:1.4.0` 등을 추가로 내려받는다
  - 설치 뒤 실기에서 디버그 빌드(테스트 단위)로 네 자리 확인
- 유럽 동의 창(UMP) — `admob_ads.gd`의 `start()`는 아직 동의 없이 초기화한다. 유럽에 내기 전에 동의를 먼저 받게 한다
- 스토어 등록 뒤 AdMob에 스토어 연결, 개발자 웹사이트에 `app-ads.txt`
- 플레이 콘솔 결제 프로필·상품 등록, 구글 플레이 결제 플러그인 연동
- Supabase 켜기 + 구매 토큰 서버 확인 뒤 캔 지급
- 출시 빌드에서 DEV 패널(골드·캔 치트) 제거

## 6. 2단계 이후 (미구현)

냥이 정기 배달(30일 ₩5,500), 캔 전용 꾸미기 세트, 나만의 냥이 슬롯 유료화(캔 30/60, 원더 결정 필요), 광고 이어하기 시험(원더 결정 필요), 시즌 패스.
