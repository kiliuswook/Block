# CrazyGames 웹 빌드 (기본 출시)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-21 (원더 "CrazyGames 서비스 준비 해줘" — 첫 작성) |
| 게임 버전 | 1.0.4 (모바일 앱과 같은 코드) |
| 상태 | **빌드·로컬 확인까지**. CrazyGames 개발자 포털 업로드·제출은 아직 안 함 |

CrazyGames(https://www.crazygames.com) 에 **기본 출시(Basic launch)** 로 올리는 웹 빌드다. 모바일 세로 판(`mobile/`) 그대로이고, 광고·결제가 없는 판이다. 앱·`m/` 웹과 다른 점은 모두 `OS.has_feature("crazygames")` 한 곳(`platform/crazy_games.gd` 의 `on()`)에서 갈린다.

## 1. 내보내기 설정

| 항목 | 값 |
|---|---|
| 프리셋 | `export_presets.cfg` 의 **`CrazyGames`** (`WebMobile` 을 본뜸, `runnable=false`) |
| 기능 태그 | `mobile,crazygames` |
| 출력 | `build/crazygames/index.html` (파일 9개) |
| 스레드 | 단일 스레드 (`variant/thread_support=false`, SharedArrayBuffer 헤더 필요 없음) |
| 캔버스 | `html/canvas_resize_policy=0` + head include 의 맞춤 스크립트 — 창 높이에 맞춘 **9:16 세로 캔버스를 가운데**에 두고 좌우는 검정 |
| SDK | head include 가 `https://sdk.crazygames.com/crazygames-sdk-v3.js` 를 읽는다 (아래 3절) |
| 글자 선택 막기 | `body{user-select:none; -webkit-tap-highlight-color:transparent}` (CrazyGames 요구 사항) |

내보내기:

```
"<godot>" --headless --path . --export-release "CrazyGames" build/crazygames/index.html
```

이 폴더 안 파일을 그대로 zip 으로 묶어 올리면 된다(경로가 모두 상대 경로다).

### 1.1 빼는 파일 (`tools/build_excludes.py` 가 맞춘다)

`WebMobile` 의 제외 목록에 더해 아래를 뺀다. `python tools/build_excludes.py` 를 돌리면 필터 끝에 붙고, `--check` 로 확인한다.

| 뺀 것 | 이유 |
|---|---|
| `store/*` | 스토어 등록 그림·문구 (게임이 읽지 않는다 — 2026-12-21 모든 모바일 프리셋에서도 뺌) |
| `mobile/assets/video/*`, `shared/assets/video/*` | 인트로 영상·원더휠 CI 영상 — CrazyGames 판은 둘 다 건너뛴다(2절) |
| `mobile/icons/android_*`, `mobile/icons/ios_*`, `ios/*` | 앱 아이콘·iOS 파일 (`launch_blank.png` 는 boot_splash 라 남김) |
| `shared/assets/ui/toy/*`, `shared/assets/ui/jelly/*` | 쓰지 않는 UI 시안 스킨 (WebMobile 에도 들어 있지만 그쪽은 이번에 건드리지 않음) |

## 2. 앱과 다른 동작 (crazygames 판)

| 무엇 | crazygames 판 | 바꾼 곳 |
|---|---|---|
| 광고 | 없음. 광고 버튼(행동력 충전·부활 광고 등)은 `Bm.ads_on()` 이 거짓이라 뜨지 않는다 | `mobile/mobile_platform.gd` — 모의(mock) 광고·결제를 끈다 |
| 결제 | 없음. VIP·패키지·캔 팩은 `Bm.iap_on()` 이 거짓이라 상점에 안 뜬다. 캔 → 골드 교환·무료 보상은 그대로 | 같은 곳 + `core/autoload/bm.gd` `web_mock()` |
| 출석 창 | **VIP 띠와 광고 보너스 주사위를 빼고** 창을 그만큼 줄인다(살 수 없는 VIP 안내, 굴린 적 없는데 `오늘 굴림` 으로 보이던 주사위). 출석 캔·7일 덤은 그대로 | `mobile/ui/attend_popup.gd` (`_vip_gap`·`_dice_gap` — 광고·결제가 꺼진 모든 판에 적용) |
| 행동력(판 수 제한) | **끔** — 판마다 행동력을 쓰지 않는다. ⚠ 제안값: 광고·결제 없이 행동력이 떨어지면 기다리는 것밖에 할 수 없어서. 7일 덤의 행동력 10 칸은 그대로 보인다 | `core/autoload/bm.gd` `plays_on()` |
| 로그인 | 구글·애플 버튼 없음(웹은 원래 없음). Supabase 익명 계정·멀티 매칭·순위는 그대로 운영 서버를 쓴다 | 바꾸지 않음 |
| 시작 화면 | 원더휠 CI 스플래시 영상·인트로 영상을 건너뛰고 바로 로비 | `core/scripts/wonderwheel_boot.gd`, `mobile/ui/title_mobile.gd` `_video_on()` |
| 쿠폰 입력 | 숨김 | `core/scripts/coupon_popup.gd` `shown()` |
| 업데이트 알림·스토어 링크 | 없음 (웹은 원래 없음) | 바꾸지 않음 |
| 휴대폰 알림(푸시) | 없음 (안드로이드·iOS 만) | 바꾸지 않음 |

데스크톱에서 흉내 내기: `"<godot>" --path . -- --mobile --crazygames` (실행 인자 `--crazygames` 도 `on()` 을 켠다). 이 실행은 tests/ 씬이 아니라 **운영 서버에 붙는다**.

## 3. CrazyGames SDK (HTML5 SDK v3)

- head include 가 SDK 를 읽고, 문서 본문이 생긴 뒤(`DOMContentLoaded`) `CrazyGames.SDK.init()` 을 부른다(본문 전에 부르면 SDK 안에서 `appendChild` 오류가 났다).
- `window.cgCall(이름)` 은 init 이 끝날 때까지 줄을 세웠다가, 환경이 `local`·`crazygames` 일 때만 `SDK.game[이름]()` 을 부른다. SDK 가 없거나(다른 주소·차단) init 이 실패하면 아무것도 하지 않는다 — 게임은 그대로 돈다.
- 쓰는 것은 game 모듈뿐: 페이지가 열리면 `loadingStart`, 첫 로비가 서면 `loadingStop`, 판이 돌면 `gameplayStart`, 일시정지·결과창·로비면 `gameplayStop`. 광고·유저·데이터 모듈은 쓰지 않는다.
- 판 시작·끝은 씬마다 부르지 않고 autoload `CrazyGames`(`platform/crazy_games.gd`)가 0.25초마다 지금 씬의 `board` 를 본다(`playing` · `is_paused` · 트리 일시정지). 싱글 무한·서바이벌(멀티) 모두 같은 `board` 라 따로 고칠 곳이 없다.

## 4. 용량 (2026-12-21 측정)

CrazyGames 는 **처음 내려받는 크기(첫 gameplayStart 까지)** 를 본다: 50 MB 이하 필수, 20 MB 이하면 모바일 홈에도 노출. gzip 은 서버가 전송할 때의 크기다.

| 빌드 | `index.pck` | `index.pck` gzip | `index.wasm` gzip | 합(gzip) |
|---|---|---|---|---|
| 기존 `m/` (WebMobile, 12-20) | 62,985,820 | 58,959,672 | 약 9.4 MB | 약 68.4 MB |
| WebMobile + `store/*` 제외 (12-21) | 37,554,848 | 33,610,778 | 9,436,629 | 약 43.0 MB |
| **CrazyGames** | **25,160,592** | **21,621,083** | **9,436,629** | **약 31.1 MB** (파일 9개 합 31,149,289) |

- 50 MB 기준은 넘지 않는다. 20 MB 목표는 못 맞췄다(엔진 wasm 만 9.4 MB).
- CrazyGames pck 안 큰 몫: UI 그림 약 4.9 MB · 글꼴 5.4 MB(NotoSansKR 4.0, Paperlogy 5벌 × 0.29) · ICU 데이터 `icudt_godot.dat` 4.8 MB · 냥이 그림 3.5 MB · 배경음악 2.7 MB · 효과음 0.3 MB · 스크립트·번역 약 1.7 MB.

### 4.1 더 줄이는 방법 (이번에 하지 않음 — 원더 결정)

| 방법 | 예상 절감(압축 전) | 손해 |
|---|---|---|
| NotoSansKR 를 쓰는 글자만 남기기(서브셋) | 3~3.5 MB | 운영 우편·닉네임에 새 한자·기호가 오면 빈 칸 |
| ICU 데이터(`icudt_godot.dat`) 빼기 | 4.8 MB | 태국어 등 줄바꿈 규칙이 단순해진다 |
| 배경음악 다시 인코딩(비트레이트 낮춤) | 1~1.5 MB | 음질 |
| 3D 등 안 쓰는 엔진 기능을 뺀 엔진 직접 빌드 | wasm 30~40% | 빌드 준비 시간이 큼 |

## 5. 확인한 것 (2026-12-21, 로컬 `python -m http.server`)

크롬(Playwright) 1920×1080 창과 1080×1920 세로(터치) 창, 영어·한국어. 캡처는 `.tmp_crazygames/`(git 제외 아님 — 커밋하지 않는다).

| 확인 | 결과 |
|---|---|
| SDK init (`environment: local`) · loadingStart/Stop · gameplayStart/Stop | 됨 (콘솔에 `Requesting game … (local)`) |
| 스플래시·인트로 영상 건너뛰고 로비 | 됨 |
| 16:9 창에서 세로 화면이 가운데, 글자 읽힘 | 됨 (예전 `m/` 은 가로 창에서 가로로 늘어난다 — 6절) |
| 상점: VIP·패키지·캔 팩·광고 버튼 없음, 캔 → 골드 교환만 | 됨 |
| 설정: 계정·로그인·쿠폰 없음 | 됨 |
| 싱글 무한: 키보드(←→↑·스페이스) 조작, 일시정지 → 포기 → 결과창 | 됨 |
| 멀티(서바이벌): 대기룸 → AI 채움 → 판 시작 | 됨 |
| 시험 `test_attend`·`test_bm`·`test_coupon`(세로) · `test_flow`(가로) | 통과 |

## 6. 남은 일·알려진 문제

- **제출 전 체크리스트**
  - [ ] CrazyGames 개발자 포털에 게임 등록 (원더 계정)
  - [ ] `build/crazygames/` 를 zip 으로 올리고 포털 미리보기(QA 도구)에서 SDK 환경이 `crazygames` 인지, gameplayStart/Stop 이 잡히는지 본다
  - [ ] 표지 그림·설명·태그·조작 안내(키보드 ←→ 이동, ↑/스페이스 점프) 작성
  - [ ] 운영 Supabase 에 CrazyGames 출처를 허용하는지 확인 (지금은 익명 키 + 모든 출처 허용이라 됨)
- CrazyGames 판도 **운영 서버**(익명 계정·멀티·순위)를 쓴다. 로컬 확인 때 익명 계정과 짧은 싱글 기록 몇 개가 운영 서버에 생겼다.
- 운영 서버에 `rank_season()` RPC 가 없어 404 가 난다 (`server/supabase/ops/reset_season_ranking.sql` 를 아직 안 돌림 — 모든 판 공통).
- 기존 `m/` 웹은 가로 데스크톱 창에서 화면이 가로로 늘어나 그려진다(이번에 CrazyGames 판만 9:16 캔버스로 고침).
- 터치로 로비 → 싱글 시작을 누를 때 엔진 오류 한 줄(`!is_inside_tree()` at `can_process`)이 콘솔에 찍힌다. 동작에는 문제없음, 원인 미확인.
- 나중에 광고(CrazyGames 광고 모듈)·CrazyGames 계정 연동을 넣으려면 `crazy_games.gd` 에 모듈을 더한다(이번 기본 출시는 쓰지 않음).
