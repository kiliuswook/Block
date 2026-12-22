# CrazyGames 웹 빌드 (기본 출시)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-22 14차 (친구와 하기·초대 링크·Instant Multiplayer·CrazyGames 이름, 14절) · 2026-12-21 13차 (진행 저장을 SDK Data Module 로, 13절) · 2026-12-21 12차 (게임 이름 부제·사이트 음소거, 2절) · 2026-12-21 11차 (처음 언어 = SDK locale 먼저·홍콩 중국어 번체, 2절) · 2026-12-21 10차 (PC 는 터치 버튼 숨김·키 안내, 2절) · 2026-12-21 9차 (첫 닉네임 필수·저장 위치 분리, 2절) · 2026-12-21 8차 (시험 주소 github.io/Block/cg/, 12절) · 2026-12-21 7차 (3D·안 쓰는 모듈을 뺀 웹 엔진 직접 빌드 → 17.42 MB, 11절) · 2026-12-21 6차 (영문 제목·소개·태그에 Tetris·Bricks 검색어 — 원더, 7.1·7.4절) · 2026-12-21 5차 (일본어·간체 네모 글자를 Noto Sans SC 로 메움, 19.98 MB — 4·9.1절) · 2026-12-21 4차 (CrazyGames 계정·앱 동기화 검토 — 10절) · 2026-12-21 3차 (용량 줄이기 — CrazyGames 판만 그림·글꼴·ICU·배경음악 교체, 31.1 → 19.96 MB — 4·9절) · 2026-12-21 2차 (제출용 글·커버 초안 3장·미리보기 영상 녹화 계획 — 7·8절, Esc·R 키가 판을 끝내지 않게 — 7.3절) · 2026-12-21 (원더 "CrazyGames 서비스 준비 해줘" — 첫 작성) |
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
| 게임 이름 | 포털 이름 "Cat-Tris: Tetris Block Escape"(35자 이하, 게임 안 제목과 같아야 함)에 맞춰 스플래시 로고 아래에 부제 `Tetris Block Escape`(언어와 상관없이 영어, 글자)를 달고, 브라우저 제목도 같은 이름(`project.godot` `config/name.crazygames`) | `core/scripts/title.gd` `_draw_cg_subtitle()` |
| 사이트 음소거 | SDK `game.settings.muteAudio`(처음 값 + `addSettingsChangeListener`, head include 가 `window.cgMute` 에 담는다)가 참이면 Master 버스 음소거. 게임 안 음량은 버스 음량이라 따로 남고, 사이트가 끈 동안 게임 안에서 올려도 들리지 않는다(사이트 설정이 먼저). 0.25초마다 다시 맞춘다. 로컬 확인 `?muteAudio=true` | `platform/crazy_games.gd` `_sync_mute()` |
| 처음 언어 | 설정에서 고른 언어가 늘 먼저. 고른 적이 없으면 **CrazyGames SDK 시스템 정보의 `locale`**(head include 가 init 뒤 `window.cgLocale` 에 담는다 — 실제 사이트 environment `crazygames` 일 때만, 로컬은 늘 가짜 `en-US` 라 안 쓴다) → 없거나 SDK 가 꺼졌거나 아직 init 전이면 브라우저 언어 → 13개 언어에 없으면 영어. 첫 화면 뒤에 언어를 바꾸지 않는다(깜빡임 없음). 언어 맞추기는 앱·`m/` 과 같은 `I18n.match_locale()` — 중국어는 TW·HK·MO·Hant 표기 = 번체, 그 밖 = 간체(2026-12-21, 회귀 `res://tests/test_locale_match.tscn`) | `core/autoload/i18n.gd` `detect()`·`match_locale()`, `platform/crazy_games.gd` `sdk_locale()` |
| PC 터치 버튼 | **숨김** — 이동 패드·점프(·회전·내리기) 버튼과 설정·일시정지의 `버튼 위치·크기 수정` 줄을 감추고, 덱(바닥판)에 키 안내 한 줄(`PC_KEYS_HINT`: ← → 이동 · ↑/Space 점프 · C 장비 · P 일시정지). ⏸ 과 장비 스킬 버튼(쿨타임)은 남는다. 우물 배치는 그대로. 판정 `CrazyGames.desktop()`: SDK `user.systemInfo.device.type == "desktop"`(init 뒤, head include 의 `window.cgReady`), SDK 가 없거나 꺼지면 브라우저 터치 지원(`navigator.maxTouchPoints`·`ontouchstart`)이 없을 때. 데스크톱으로 봤어도 실제 손가락이 닿으면 버튼을 다시 깐다 (2026-12-21 원더) | `platform/crazy_games.gd` `desktop()`, `core/scripts/main.gd` `_layout_touch_pc()`·`_input()`, `settings_panel.gd` |
| 첫 닉네임 | `건너뛰기` 없음 — 이름을 넣어야 로비로 (2026-12-21 원더) | `mobile/ui/title_mobile.gd._build_first_nick()`, `first_nick.md` |
| 진행 저장 | **CrazyGames SDK Data Module** 이 주 저장소다(제출 양식 "save progress" ②, 13절). 브라우저 파일은 대체·백업으로 같이 쓴다 | `platform/crazy_games.gd` "Data Module" 절 |
| 저장 위치 | `user://` = `/userfs/cattris_crazygames` — 같은 주소(github.io)의 m/ 저장과 섞이지 않는다. 실제 CrazyGames 사이트는 도메인이 달라 원래도 새 저장 (2026-12-21) | `project.godot` `config/use_custom_user_dir.crazygames`·`custom_user_dir_name.crazygames` |
| 광고 | 없음. 광고 버튼(행동력 충전·부활 광고 등)은 `Bm.ads_on()` 이 거짓이라 뜨지 않는다 | `mobile/mobile_platform.gd` — 모의(mock) 광고·결제를 끈다 |
| 결제 | 없음. VIP·패키지·캔 팩은 `Bm.iap_on()` 이 거짓이라 상점에 안 뜬다. 캔 → 골드 교환·무료 보상은 그대로 | 같은 곳 + `core/autoload/bm.gd` `web_mock()` |
| 출석 창 | **VIP 띠와 광고 보너스 주사위를 빼고** 창을 그만큼 줄인다(살 수 없는 VIP 안내, 굴린 적 없는데 `오늘 굴림` 으로 보이던 주사위). 출석 캔·7일 덤은 그대로 | `mobile/ui/attend_popup.gd` (`_vip_gap`·`_dice_gap` — 광고·결제가 꺼진 모든 판에 적용) |
| 행동력(판 수 제한) | **끔** — 판마다 행동력을 쓰지 않는다. ⚠ 제안값: 광고·결제 없이 행동력이 떨어지면 기다리는 것밖에 할 수 없어서. 7일 덤의 행동력 10 칸은 그대로 보인다 | `core/autoload/bm.gd` `plays_on()` |
| 로그인 | 구글·애플 버튼 없음(웹은 원래 없음). Supabase 익명 계정·멀티 매칭·순위는 그대로 운영 서버를 쓴다 | 바꾸지 않음 |
| 시작 화면 | 원더휠 CI 스플래시 영상·인트로 영상을 건너뛰고 바로 로비 | `core/scripts/wonderwheel_boot.gd`, `mobile/ui/title_mobile.gd` `_video_on()` |
| 판 중 Esc · R 키 | Esc = 일시정지(앱의 "타이틀로 나가기" 대신), R(다시 시작)은 무시 — 7.3절 | `core/scripts/main.gd` `_unhandled_input()` |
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

CrazyGames 는 **처음 내려받는 크기(첫 gameplayStart 까지)** 를 본다: 50 MB 이하 필수, 20 MB 이하면 모바일 홈에도 노출. gzip 은 서버가 전송할 때의 크기다(아래는 gzip -9).

| 빌드 | `index.pck` | `index.pck` gzip | `index.wasm` gzip | pck+wasm (gzip) |
|---|---|---|---|---|
| 기존 `m/` (WebMobile, 12-20) | 62,985,820 | 58,959,672 | 약 9.4 MB | 약 68.4 MB |
| WebMobile + `store/*` 제외 (12-21) | 37,554,848 | 33,610,778 | 9,436,629 | 약 43.0 MB |
| CrazyGames 1차 (12-21) | 25,160,592 | 21,621,083 | 9,436,629 | 약 31.1 MB |
| CrazyGames 2차 — 9절 줄이기 (12-21) | 14,017,340 | 10,582,693 | 9,382,282 | 19,964,975 |
| CrazyGames 3차 — 간체·일본어 글자 메움 (12-21) | 14,035,276 | 10,593,829 | 9,382,282 | 19,976,111 |
| **CrazyGames 4차 — 직접 빌드한 엔진 (12-21, 11절)** | **14,035,276** | **10,593,829** | **6,824,608** | **17,418,437 (약 17.42 MB)** |
| (참고) 4차 + 그림 품질 0.8 — 적용 안 함 | 14,477,292 | 11,037,175 | 6,824,608 | 17,861,783 |

- 2차로 20 MB 목표를 맞췄고, 4차(엔진 직접 빌드, wasm −2.56 MB)로 여유가 약 2.6 MB 가 됐다. 그림 품질을 0.7 → 0.8 로 올리면 +0.44 MB(17.86 MB)라 여전히 20 MB 아래다 — 올릴지는 원더 결정(지금 0.7). html·js 등 나머지 파일 7개는 gzip 약 0.09 MB.
- 2차 pck 안 큰 몫(gzip): 그림 4.4 MB · Paperlogy 5벌 1.4 MB · 배경음악 1.25 MB · NotoSansKR 서브셋 1.2 MB · ICU 0.55 MB · 효과음 0.3 MB · 스크립트·번역 약 1.8 MB.

### 4.1 더 줄이는 방법 (하지 않은 것)

| 방법 | 예상 절감 | 하지 않은 이유 |
|---|---|---|
| ICU 데이터 통째로 빼기 | 0.55 MB 더 | 번역에 일본어·중국어가 있으면 엔진이 늘 넣는다(설정으로 못 끈다). 사전만 뺀 판을 쓴다(9절) |
| Paperlogy 5벌 줄이기 | 최대 1.1 MB | 한글 완성형 전체를 남겨야 해 서브셋 효과가 없고, 굵기를 합치면 화면이 바뀐다 |
| 상용 한자(9.1절)를 빼고 번역 글자만 남기기 | 약 1 MB | 일본어·중국어 닉네임에 쓰는 한자가 깨진다 |

## 5. 확인한 것 (2026-12-21, 로컬 `python -m http.server`)

크롬(Playwright) 1920×1080 창과 1080×1920 세로(터치) 창, 영어·한국어. 캡처는 `.tmp_crazygames/`(git 제외 아님 — 커밋하지 않는다).

| 확인 | 결과 |
|---|---|
| SDK init (`environment: local`) · loadingStart/Stop · gameplayStart/Stop | 됨 (콘솔에 `Requesting game … (local)`) |
| 스플래시·인트로 영상 건너뛰고 로비 | 됨 |
| 16:9 창에서 세로 화면이 가운데, 글자 읽힘 | 됨 (`m/` 도 2026-12-22 부터 같은 방식 — `mobile_layout.md` 1절) |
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
- ~~기존 `m/` 웹은 가로 데스크톱 창에서 화면이 가로로 늘어난다~~ → 2026-12-22 `m/` 도 PC(마우스) 브라우저에서 9:16 캔버스로 고침(`mobile_layout.md` 1절).
- 터치로 로비 → 싱글 시작을 누를 때 엔진 오류 한 줄(`!is_inside_tree()` at `can_process`)이 콘솔에 찍힌다. 동작에는 문제없음, 원인 미확인.
- 나중에 광고(CrazyGames 광고 모듈)·CrazyGames 계정 연동을 넣으려면 `crazy_games.gd` 에 모듈을 더한다(이번 기본 출시는 쓰지 않음).

## 7. 제출용 글 초안 (원더 검토용 — 영문이 올릴 글, 한국어는 뜻)

### 7.1 제목·설명

| 항목 | English (올릴 글) | 한국어 (뜻) |
|---|---|---|
| 제목 | **Cat-Tris: Tetris Block Escape** | 캣트리스: 테트리스 블록 탈출 |
| 제목 다른 안 | Cat-Tris: Falling Bricks Climb (Tetris 없음) · Cat Tetris Survival | 떨어지는 벽돌 오르기 · 냥이 테트리스 서바이벌 |
| 한 줄 소개 | A Tetris-style falling block game where you play the cat: climb the bricks and stay above the rising lava. | 테트리스처럼 블록이 떨어지는 게임인데 내가 냥이다 — 벽돌을 밟고 올라 차오르는 용암을 피한다. |

설명 (English):

> Cat-Tris is a Tetris-style falling block game with a twist: you play the cat. Tetromino blocks and bricks keep falling from above, stacking up like a block puzzle, and lava rises from below. Move your cube cat, jump onto the blocks as they stack up and keep climbing. If a block lands on you or you touch the lava, your run ends.
>
> **Solo Endless** – Climb alone as high as you can. The higher you go, the faster the lava rises. Your best floor goes on the season ranking.
>
> **Cat Survival** – Four cats share one pit in a real-time match. Empty seats are filled by AI cats, so a match starts right away. The last cat standing wins and earns trophies.
>
> Wall cling, wall jump and double jump help you escape tight spots. Watch out for bombs, spike blocks and lightning. Equip gear such as the Claw Beam or Spring Pad to break blocks in your way.
>
> Collect cats from capsule draws with the gold you earn, and upgrade them as you gather copies.

설명 (한국어 뜻):

> 캣트리스는 테트리스처럼 블록이 떨어지는 게임인데, 내가 냥이다. 위에서는 테트리스 블록·벽돌이 블록 퍼즐처럼 쌓이며 계속 떨어지고 아래에서는 용암이 차오른다. 큐브 냥이를 움직여 쌓이는 블록 위로 뛰어 계속 올라간다. 블록에 깔리거나 용암에 닿으면 판이 끝난다.
>
> **싱글 무한** – 혼자서 최대한 높이 오른다. 높이 오를수록 용암이 빨라진다. 최고 층수는 시즌 순위에 오른다.
>
> **냥이 서바이벌** – 냥이 넷이 한 우물에서 실시간으로 겨룬다. 빈자리는 AI 냥이가 채워 바로 시작한다. 마지막까지 남은 냥이가 이기고 트로피를 받는다.
>
> 벽 붙기·벽 점프·이단 점프로 위기를 빠져나간다. 폭탄·가시 블록·번개를 조심하라. 발톱 빔·스프링 발판 같은 장비로 길을 막는 블록을 부순다.
>
> 번 골드로 캡슐 뽑기를 해 냥이를 모으고, 같은 냥이를 모아 업그레이드한다.

- **검색어 (2026-12-21 원더)**: "테트리스·브릭스처럼 관련 검색에 유리하게, 상표 신고 위험은 상관없다" — 제목·소개·태그에 Tetris · Tetromino · Falling Blocks · Bricks 를 넣었다. 위험: Tetris 는 The Tetris Company 의 등록 상표라 CrazyGames 심사에서 제목 수정을 요구하거나, 출시 뒤 권리자 신고로 내려갈 수 있다. 그때는 제목만 "Cat-Tris" 또는 "다른 안" 중 Tetris 가 없는 것으로 바꾸고, 설명의 "Tetris-style" 은 남기는 것을 먼저 시도한다. 설명에는 Tetris 말고도 falling blocks · block puzzle · bricks · stacking 같은 일반 검색어를 같이 넣어, Tetris 를 빼야 할 때도 검색어가 남게 했다.
- 과장 문구·"Play now" 류는 넣지 않았다. 앱 설명(`store/play/en-US.json`)에 있던 결제·VIP·광고·행동력·로그인·쿠폰 이야기는 CrazyGames 판에 없어 뺐다.

### 7.2 조작법 (코드에서 확인 — `project.godot` 입력 맵, 모바일 규칙 판)

| 동작 | 키보드 | 터치 |
|---|---|---|
| 좌우 이동 | ← → | 왼쪽 아래 ◀ ▶ 패드 |
| 점프 (공중에서 한 번 더 = 이단 점프, 벽에서 = 벽 점프) | ↑ 또는 Space | 오른쪽 아래 점프 버튼 |
| 장비 스킬 (장비를 낀 경우) | C | 장비 버튼 |
| 일시정지 | P 또는 Esc | 왼쪽 위 ⏸ |

- 블록은 스스로 떨어진다(회전·내리기 없음 — [no_spin](../../CLAUDE.md) 규칙). ↓·Shift·X·Z 는 이 판에서 아무 일도 하지 않으니 안내에 넣지 않는다.
- PC(터치 아닌 브라우저)에서는 터치 버튼을 숨기고 덱에 키 안내 한 줄을 띄운다(2절). 휴대폰·태블릿은 터치 버튼.

English (조작 안내 칸):

> ← → : Move · ↑ / Space : Jump (press again in the air to double jump, or next to a wall to wall jump) · C : Gear skill · P / Esc : Pause. On touch screens, use the on-screen buttons.

### 7.3 Esc · R 키 (2026-12-21)

앱에서 물려받은 PC 키 중 Esc(`to_title`)는 판을 바로 버리고 로비로, R(`restart`)은 판을 바로 다시 시작했다. CrazyGames 는 키보드로 노는 PC 웹이고 Esc 는 전체 화면을 나갈 때도 누르는 키라, crazygames 판에서는 **Esc = 판 중이면 일시정지**(⏸ 와 같은 길 — 멀티는 판을 멈추지 않고 메뉴만 연다), **R = 무시**로 바꿨다. 판 밖(결과창 등)의 Esc 도 아무 일도 하지 않는다. 앱·`m/` 은 그대로다.

### 7.4 분류·태그·방향·기기 (제안)

| 항목 | 제안 | 비고 |
|---|---|---|
| 분류 | Casual (다른 안: Action) | |
| 태그 | Tetris, Block, Bricks, Puzzle, Falling Blocks, Stacking, Cat, Survival, Multiplayer, Jumping | CrazyGames 태그 목록에서 가까운 것을 고른다 |
| 화면 방향 | 세로(Portrait) | PC 가로 창은 9:16 화면 + 좌우 검정 |
| 기기 | 데스크톱(키보드·마우스), 모바일·태블릿(터치) | 모바일 웹은 첫 다운로드 약 20 MB (4절) |
| 멀티플레이 | 있음 (실시간 4인, 빈자리 AI) | 운영 Supabase 서버 |
| 언어 | 13개 (SDK locale → 브라우저 언어 → 영어, 2절) | 일·독·중(HK·TW)·포·스·불·베트남(→영어) 확인함 |

## 8. 커버·미리보기 영상

### 8.1 커버 초안 3장 (2026-12-21)

| 파일 | 크기 |
|---|---|
| `store/crazygames/cover_1920x1080.png` | 가로 1920×1080 |
| `store/crazygames/cover_800x1200.png` | 세로 800×1200 |
| `store/crazygames/cover_800x800.png` | 정사각 800×800 |

- 만드는 법: `python tools/make_crazygames_covers.py` (dev 폴더에서). 게임에 든 그림만 조합한다 — 로비 배경 `bg_lobby.jpg`, 타이틀 로고 조각(한글 '캣트리스' 줄은 뺌 — 글자는 'CAT TRIS' 제목뿐), 서바이벌 그림 `coop_hero.png`(냥이 넷 + 블록). 외부 파일·유료 생성 도구는 쓰지 않았다.
- 테두리·스토어 로고·앱 아이콘·홍보 문구 없음. 그림은 원본보다 키우지 않았다(가로 배경은 1배로 두고 좌우를 뒤집어 이었다).
- 폴더에 `.gdignore` 를 둬 Godot 가 가져오지 않는다 → 어떤 빌드에도 들어가지 않는다(`store/*` 도 모바일·CrazyGames 프리셋에서 빠져 있다).
- 눈으로 본 상태: 잘린 곳 없음. 가로판은 오른쪽 위가 조금 비어 있고, 배경을 좌우로 뒤집어 이어 도시 블록이 대칭으로 보인다. 세로판은 로고와 냥이 사이가 조금 비어 있다. 판 위(용암·떨어지는 블록) 장면은 없어 "무슨 게임인지"는 그림만으로 약하다.

### 8.2 미리보기 영상 녹화 계획 (아직 만들지 않음)

CrazyGames 요건: 15~20초, 1080p 가로 16:9 와 세로 2:3 두 벌, 소리 없음, **첫 장면이 커버**, 로고 전환·검은 띠·홍보 문구 없음.

| 시간 | 장면 | 녹화 방법 |
|---|---|---|
| 0~1.5초 | 커버 그림 그대로 (가로판은 `cover_1920x1080`, 세로판은 `cover_800x1200` 을 1080×1620 으로) | 정지 그림, 컷으로 넘어간다(페이드·로고 애니메이션 없음) |
| 1.5~8초 | 싱글 무한: 냥이가 떨어지는 블록을 밟고 벽 점프·이단 점프로 올라가고 용암이 따라옴, 층수 마일스톤 | 게임 화면만 녹화 |
| 8~14초 | 냥이 서바이벌 4인: 블록·폭탄·장비 스킬(발톱 빔 등), 한 냥이가 깔려 탈락 | 같은 방식 |
| 14~18초 | 결과창(1등·트로피) → 캡슐 뽑기에서 냥이 등장 | 같은 방식 |

- **검은 띠 없이 찍기**: 게임은 9:16 세로라, CrazyGames 웹 빌드(9:16 캔버스 + 좌우 검정)를 그대로 녹화하면 띠가 생긴다. 대신 데스크톱 실행 `-- --mobile --crazygames --mobile-size=1080x1620`(2:3 창)으로 세로판을 찍는다(세로 화면은 `expand` 라 2:3 에서도 띠가 없다 — `docs/systems/mobile_layout.md`). 가로 16:9 판은 게임이 가로 화면을 갖고 있지 않으므로 **세로 영상을 두 조각 이상 나란히 놓거나, 로비 배경(`bg_lobby.jpg` 를 커버처럼 좌우로 이어 붙인 것) 위에 세로 화면을 가운데 놓는 합성**으로 만든다(검은 띠 대신 게임 배경).
- 녹화 도구: Godot `--write-movie <파일>.avi --fixed-fps 60` (소리를 빼고 내보낸다) 또는 Playwright 녹화. 장면은 자동 봇이 노는 판이 깔끔하다(서바이벌 AI, `tests/` 시험 장면은 운영 서버에 기록이 남지 않는다 — DevRun).
- 끝으로 ffmpeg 로 자르고 붙여 소리 트랙을 빼고(`-an`) 1920×1080·1080×1620 H.264 로 내보낸다.
- 화면 안 UI 글자(층수·버튼 이름)는 게임 화면이라 괜찮지만, 영상 위에 덧붙이는 자막·문구는 넣지 않는다.

### 8.3 원더가 정할 것

- 제목을 `Cat-Tris` 로 할지(앱 제목은 `Cat-Tris: Block Jump Survival`)
- 분류 Casual / Action
- 커버에 판 장면(용암·블록)을 넣을지 — 넣으려면 게임 캡처를 그림처럼 다듬거나 새 그림이 필요하다
- 미리보기 영상 가로판을 합성으로 만드는 방식(8.2절)

## 9. 용량 줄이기 — CrazyGames 판만 (2026-12-21, 원더 "20MB까지 더 줄여줘")

앱·`m/` 빌드의 원본 파일과 그림은 그대로 두고, **CrazyGames 프리셋으로 내보낼 때만** 에디터 내보내기 플러그인 `addons/crazygames_export/`(project.godot 의 editor_plugins 에 켜 둠)가 파일을 바꿔 넣는다. 피처 태그 `crazygames` 가 없는 프리셋에서는 아무것도 하지 않는다. 재료는 `tools/crazygames/`(`.gdignore` — 게임에 직접 들어가지 않는다).

| 항목 | 바꾼 것 | 줄어든 양 (gzip) |
|---|---|---|
| 그림 | 모든 2D 그림(`CompressedTexture2D`)을 손실 WebP 품질 0.7 의 `PortableCompressedTexture2D` 로 (`QUALITY`) | 약 8.4 → 4.4 MB (−4.0) |
| 글꼴 | `NotoSansKR-Regular.otf` 자리에 서브셋 `fonts/kr.otf` + 폴백 `latin.ttf`·`tc.ttf`·`sc.ttf` (9.1절) | 약 4.0 → 1.3 MB (−2.7) |
| ICU 데이터 | 엔진의 `icudt_godot.dat`(4.8 MB) 대신 단어 사전 5개를 뺀 `icudt_godot.dat`(1.8 MB, `make_icu.py`) | 약 2.8 → 0.55 MB (−2.3) |
| 배경음악 | `game.ogg`·`title.ogg` 를 Vorbis 품질 0(약 64 kbps, 스테레오 44.1 kHz)으로 다시 압축 → `audio/*.ogg` | 약 2.6 → 1.25 MB (−1.35) |
| 합 | | pck gzip 21.6 → 10.6 MB, pck+wasm 31.1 → 19.96 MB |

- ICU: 엔진은 프로젝트 루트에 `res://icudt_godot.dat` 가 있으면 그것을 넣는다. 플러그인이 내보내기 시작 때 그 자리에 복사하고 끝날 때 지운다(중간에 멈춰 남아도 다음 내보내기 시작 때 지운다 — 다른 빌드에 들어가지 않게, `.gitignore`). 뺀 사전(cjdict·thai·lao·khmer·burmese)은 태국·라오·크메르·미얀마 문자 줄바꿈과 중·일 '구 단위' 줄바꿈에만 쓰인다 — 이 게임 13개 언어의 줄바꿈 규칙(.brk)은 그대로 들어 있다. 같은 엔진(4.6.3, ICU 78)에서 뽑은 데이터라 버전이 맞는다. 엔진을 올리면 `make_icu.py` 로 다시 만든다.
- 그림 품질: 로비·상점·뽑기·캐릭터·인게임을 1:1·확대로 1차 빌드와 나란히 봤을 때 차이가 눈에 띄지 않았다(`.tmp_crazygames/cg2_*.png`).
- 배경음악: 귀로는 듣지 못했다(이 PC 시험은 소리 없이 돈다). 원더가 들어 보고 거슬리면 `tools/crazygames/audio/` 를 품질 1(약 80 kbps, +0.3 MB)로 바꾼다 — 그러면 20 MB 를 넘으므로 그림 품질을 0.65 로 낮춰 맞춘다.
- 다시 만들기: `python tools/crazygames/make_fonts.py`(글꼴) · `python tools/crazygames/make_icu.py <엔진이 넣은 icudt_godot.dat> tools/crazygames/icudt_godot.dat` · 배경음악은 `ffmpeg -i shared/assets/audio/bgm/<이름>.ogg -c:a libvorbis -q:a 0 tools/crazygames/audio/<이름>.ogg`.

### 9.1 글꼴 서브셋

| 파일 | 내용 | 출처 (모두 SIL OFL 1.1, `tools/crazygames/fonts/OFL.txt`) |
|---|---|---|
| `kr.otf` (1.45 MB) | NotoSansKR 에서 Paperlogy 가 덮는 한글 완성형을 뺀 나머지 중: 13개 언어 번역 글자 + 라틴·키릴·그리스·기호·전각 + 가나 + 상용 한자(GB2312 1급 · JIS 1수준 · Big5 상용자 중 이 글꼴에 있는 것) — 6,640자 | 원래 글꼴 |
| `latin.ttf` | 라틴 확장 28자(ą ę ł ś ż ğ ı ş İ 등 — 폴란드어·터키어) | Noto Sans (냠냠미로 `flutter/fonts/NotoSansVi-VF.ttf`, 굵기 400) |
| `tc.ttf` | 번역에 쓰였는데 위에 없는 번체 114자 | Noto Sans TC (냠냠미로 `.art/fonts_original/noto_dl`) |
| `sc.ttf` | 그래도 없는 간체·일본어 신자체 224자(显·历·敌·対·価·様·読 등) | Noto Sans SC (구글 폰트 `google/fonts` 의 `ofl/notosanssc/NotoSansSC[wght].ttf`, 굵기 400, 2026-12-21 원더 승인으로 받음) |

- 한글 닉네임은 Paperlogy(완성형 11,172자 전부)가 그린다. 웹은 시스템 글꼴을 쓰지 못하므로(SystemFont 폴백이 웹에서 안 돈다) 넣은 글꼴에 없는 글자는 네모로 나온다.
- **네모로 나오는 글자 없음 (2026-12-21 3차)**: 2차까지 남았던 일본어 신자체 약 25자·간체 약 30자를 구글 폰트 Noto Sans SC 로 메웠다(SC 글꼴에 신자체도 다 있어 Noto Sans JP 서브셋 `jp.ttf` 는 0자라 만들지 않는다 — JP 원본도 같이 받아 둠). `make_fonts.py` 가 13개 언어 번역 전체에서 넣은 글꼴에 없는 글자를 세면 13자가 남는데, 화면에 나오지 않는 것뿐이다: 의사 로케일 `en_XA` 전용 라틴 11자, `⚙`(`MENU_SETTINGS` — PC 타이틀만), `⟳`(`TUT_KEYS_MOBILE` — 세로 화면에서 안내 줄을 숨김). 원본 `tools/crazygames/fonts_src/`(NotoSansJP·SC 가변 글꼴 27 MB, git 제외 — 받는 주소는 `make_fonts.py` 머리, 라이선스 `OFL.txt`). 일본어·간체 화면 캡처 `.tmp_crazygames/cg3_*.png`.
- **앱 `m/` 웹(WebMobile)에도 같은 네모가 있다**: 거기는 NotoSansKR 전체가 들어가므로 `sc.ttf`(70 KB, gzip 약 60 KB)를 폴백에 하나 더 다는 것만으로 메울 수 있다(용량 영향 작음). 이번에는 바꾸지 않았다 — 원더 결정 대기. 안드로이드·iOS 앱은 시스템 글꼴로 메워져 문제없다.
- 닉네임 입력: 영문 입력은 브라우저에서 확인했다. 한·중·일 글자 입력은 자동 시험 브라우저에 입력기가 없어 직접 확인하지 못했다(글꼴에 글자가 있는지는 위 표로 확인).

### 9.2 영상 파일 (2026-12-21 확인)

CrazyGames `index.pck` 목록(1,987개)에 영상 파일(ogv·webm·mp4 등)과 Theora 스트림이 하나도 없다. 원더휠 스플래시(`addons/wonderwheel_splash/*`)·인트로 영상·장비 영상도 없다. 이름에 영상이 들어간 것은 코드뿐이다: `intro_video.gdc`·`video_cover.gdc`(영상이 없으면 건너뛰는 코드)·`gear_clip.gdc` + `wpn_clips.res`(장비 장면을 코드로 그리는 리플레이 기록 40 KB — 영상 아님).

## 10. CrazyGames 계정 ↔ 앱 기록 동기화 검토 (2026-12-21, 원더 질문 — 구현 안 함)

**결론: 둘 다 가능하다.** CrazyGames 로그인은 SDK 가 지원하고, 그 계정을 우리 Supabase 계정에 이어 붙이면 플레이·App Store 앱과 같은 save.json 을 쓸 수 있다. 다만 서버 함수 하나와 연결 화면이 새로 필요하고, 외부 로그인(구글·애플) 규칙이 까다롭다.

| SDK 기능 (HTML5 v3) | 쓰임 |
|---|---|
| `user.isUserAccountAvailable` · `getUser()` · `showAuthPrompt()` · `addAuthListener()` | CrazyGames 로그인 여부·창 (로그아웃은 페이지를 다시 연다) |
| `getUserToken()` | JWT(RS256, 1시간, 클라에 저장 금지). 서버가 `https://userportal.crazygames.com/.well-known/jwks.json` 으로 검증하고 `gameId` 가 우리 게임인지 확인, 식별자는 `userId`(이름 아님) |
| `showAccountLinkPrompt()` | 게임 계정과 CrazyGames 계정을 잇겠냐는 표준 창 |
| Data 모듈 | CrazyGames 쪽 세이브(1 MB, 게스트는 localStorage → 로그인하면 옮겨짐). 앱과는 공유되지 않는다 |

출처: docs.crazygames.com `/sdk/user/` · `/sdk/data/` · `/sdk/user-linking/user-linking-html5-v3.md` · `/requirements/account-integration.md` (2026-12-21 읽음)

**동기화 설계 안 (만든다면)**

1. 서버: Supabase Edge Function `crazygames-link` — 토큰 검증 → `crazygames_id` 열로 우리 계정을 찾고, 없으면 지금 익명 계정에 적어 둔다 → 그 계정 세션을 돌려준다. 그러면 CrazyGames 로그인 한 번으로 어느 기기에서든 같은 save.json·랭킹이다.
2. 앱과 잇기: CrazyGames 판에서 구글·애플 로그인을 여는 대신 **연결 코드** 를 권한다 — 앱(구글·애플 계정이 연결된 계정) 설정에서 6자리 코드를 받아 CrazyGames 판에 넣으면 서버가 두 계정을 하나로 묶는다(어느 기록을 남길지 묻는 창은 지금 계정 전환 팝업과 같게). CrazyGames 요건은 게스트에게 'CrazyGames 로그인' 말고 다른 로그인을 주지 말라고 하고, 구글 등은 계정 연결 방식일 때만 허용한다 — 코드 방식이면 그 문제를 피한다. 제출 전 CrazyGames 에 확인한다.
3. 세이브: 지금 규칙(save.json 한 행, `rev` 큰 쪽) 그대로. CrazyGames 판은 Data 모듈 대신 우리 서버를 쓴다(요건이 자체 백엔드를 허용). 우리 세이브는 약 2.5 KB.

**걸리는 것**

- 앱에서 산 것(VIP·캔·패키지)이 웹으로 넘어간다. CrazyGames 판은 결제가 없어 문제는 없지만, CrazyGames 규칙상 다른 곳 결제를 안내하거나 앱 설치로 유도하는 문구는 넣지 않는다.
- 행동력·광고 보상 같은 앱 전용 값이 웹에서는 안 쓰인다 — 웹에서 이 값을 건드리지 않게 막아야 한다.
- 버전 차이: 앱이 웹보다 새 세이브 필드를 가지면 웹이 덮어써 지울 수 있다 → 모르는 필드를 지우지 않게 하거나, 버전이 낮은 쪽은 읽기만.
- 예상 작업: 서버 함수 + 열 1일, 연결 코드 화면(앱·웹) 1~2일, 시험 1일.

## 11. 웹 엔진 직접 빌드 (2026-12-21, 원더 "엔진 직접 빌드")

CrazyGames 프리셋만 공식 웹 템플릿 대신 이 PC 에서 직접 빌드한 엔진을 쓴다(`export_presets.cfg` CrazyGames 의 `custom_template/release` = `res://tools/crazygames/engine/web_nothreads_release.zip`). 다른 프리셋(Web·WebMobile·Mobile·Steam)은 공식 템플릿 그대로다.

- **결과**: `index.wasm` 26.6 MB → gzip **9,382,282 → 6,824,608 B (−2.56 MB)**, 합계 19.98 → **17.42 MB**.
- **설정**: `tools/crazygames/engine/custom.py` (SCons profile). 단일 스레드 release, `optimize=size`, `lto=full`, `disable_3d=yes`, 모듈은 기본 끄고 쓰는 것만 켠다.
  - 남긴 모듈: gdscript · text_server_adv · freetype · svg · ogg · vorbis · webp · webrtc · websocket · regex(`mail_box.gd`) · mbedtls(`cloud.gd` 의 `Crypto`) · godot_physics_2d. JavaScriptBridge(`javascript_eval`)도 남긴다.
  - 뺀 것: 3D 전부 · theora(이 판엔 영상 없음 — 영상 코드는 파일이 없으면 건너뛴다) · mp3 · jpg · multiplayer(SceneMultiplayer — 멀티는 `WebRTCMultiplayerPeer` 를 `put_packet` 으로 직접 쓴다) · msdfgen · 네비게이션·gltf·csg·noise·enet·upnp·zip 등.
  - **되돌린 것**: `deprecated=no` — 옛 API(`Image.create` 등)가 사라져 `settings_panel.gd` 컴파일이 깨지고 타이틀이 안 떴다. 켜 두었다(이 옵션만으로 wasm gzip +0.1 MB).
- **도구 (이 PC, 저장소 밖)**: Godot 4.6.3-stable 소스 `E:\GodotBuild\godot`(공식 GitHub) · Emscripten **4.0.20** `E:\GodotBuild\emsdk`(1.9 GB — 공식 4.6.3 웹 템플릿과 같은 판) · SCons 4.11.1(시스템 Python 3.12).
- **빌드**: `powershell -ExecutionPolicy Bypass -File tools\crazygames\engine\build_web.ps1` → 약 8분(12코어) → `tools/crazygames/engine/web_nothreads_release.zip`(6.8 MB, git 제외 — 다른 PC 는 다시 빌드한다). 로그 `E:\GodotBuild\web_cg_build.log`. 스크립트 함정: `platform`·`target` 은 profile 에 써도 무시돼 명령줄로 준다, 한국어 주석 때문에 `PYTHONUTF8=1`.
- **Godot 버전을 올리면 반드시 다시 빌드한다** — 템플릿과 에디터 판이 다르면 내보내기가 거절되거나 실행이 깨진다. 소스를 새 태그로 바꾸고(`git checkout <판>-stable`), 그 판의 공식 웹 템플릿이 쓴 Emscripten 판(엔진 시작 로그 "Build configuration: Emscripten …")으로 emsdk 를 맞춘 뒤 빌드한다. 새 노드·API 를 쓰기 시작하면 그 모듈이 켜져 있는지 `custom.py` 를 본다(꺼진 모듈의 클래스는 스크립트 파싱 오류로 나온다).
- **확인 (12-21, 로컬 서버 1920×1080)**: 콘솔 오류 없음. 출석 팝업 · 로비 · 설정(버전 v1.0.4 표시) · 싱글 무한 한 판(점프·블록·결과창) · 멀티 대기룸 → AI 대전 시작·탈락·결과 · 6개 언어(한·영·일·간·번·러) 닉네임 창과 상점 화면 정상.


## 12. 시험 주소 — GitHub Pages `cg/` (2026-12-21, 원더 "웹 빌드 올려줘")

- **주소: https://kiliuswook.github.io/Block/cg/** — CrazyGames 판(직접 빌드 엔진)을 원더가 PC·휴대폰 브라우저로 열어 보는 곳. CrazyGames 제출본과 같은 빌드다.
- 검색에 안 걸리게 `index.html` 머리에 `<meta name="robots" content="noindex, nofollow">` 를 넣는다(게임 동작과 무관).
- CrazyGames 사이트 밖이라 SDK 는 `environment = "disabled"` 로 뜨고, 게임은 그대로 돈다(스플래시 → 닉네임 → 출석 → 로비 확인, 콘솔 오류 없음).
- 실제 전송 크기(Pages 가 gzip 으로 보냄): wasm 6.96 MB · pck 10.64 MB · 합 약 17.6 MB.
- **올리는 법** (`CLAUDE.md` 배포 절차와 같다, 다른 경로는 그대로 둔다):
  1. `--export-release "CrazyGames" build/crazygames/index.html` (엔진 zip 이 없으면 11절로 먼저 빌드) → `build/cg_pages/` 로 복사
  2. `index.html` 에 noindex 메타, `index.js?v=<시각>`, GODOT_CONFIG 에 `"mainPack":"index.pck?v=<시각>"` 를 넣는다
  3. `gh-pages` 를 worktree 로 받아 `cg/` 만 비우고 복사 → 커밋 → 일반 푸시(강제 푸시 금지) → worktree 정리

## 13. 진행 저장 — SDK Data Module (2026-12-21, 제출 양식 "Does your game save progress?" ②)

CrazyGames 판의 진행은 SDK Data Module(`window.CrazyGames.SDK.data`, localStorage 같은 getItem·setItem, 1 MB)에 둔다. 로그인한 유저는 CrazyGames 계정에 저장돼 기기끼리 맞고, 손님은 SDK 가 그 브라우저에 둔다(로그인하면 SDK 가 계정으로 옮기고 페이지를 다시 연다). 앱·`m/` 은 그대로(파일 + Supabase 백업). 서버 변경 없음.

| 키 | 무엇 | 크기(2026-12-21) |
|---|---|---|
| `cattris_save` | `save.json` 통째(재화·냥이·장비·트로피·설정 등 — `GameState.save_dict()`) | 약 1.3~3 KB |
| `cattris_cloud` | `cloud.json` 통째 — Supabase **익명 계정** uid · 접근 토큰 · 갱신 토큰 · 연결 공급자 | 약 0.8 KB |

- **시작** (`CrazyGames.wait_hydrated()`, `boot.gd` 가 타이틀 전에, `Cloud.sync()` 가 로그인 전에 기다린다): SDK init 을 최대 4초 기다린 뒤
  1. 지난번 올리기가 실패했으면(`user://cg_dm_pending` 이 남음) 파일이 더 최신이라 파일을 다시 올린다
  2. Data Module 에 세이브가 있으면 **그것이 이긴다** — 파일에 쓰고 GameState·Cloud 토큰을 다시 읽는다
  3. 비어 있으면(첫 실행, 또는 이 기기에 예전 브라우저 저장만 있음) 파일을 한 번 올린다(옮기기)
  - SDK 가 없거나(시험 주소 `cg/` — environment disabled), 4초 안에 init 이 안 끝났거나, Data Module 이 꺼져 있으면(`dataModuleDisabled` — 양식의 Progress Save 를 안 켬) 브라우저 파일만으로 예전처럼 돈다.
- **저장**: `GameState.save_game()` · Cloud 토큰 저장마다 파일을 먼저 쓰고 `setItem`(같은 글이면 건너뜀, SDK 가 1초 묶어 서버로). 쓰기 전에 `cg_dm_pending` 표시를 남기고 성공하면 지운다 — 실패해도 진행은 파일에 남고 다음 시작 때 파일이 이긴다. 크기가 1 MB − 64 KB 를 넘으면 경고를 찍는다.
- **위험 · 판단**
  - 익명 계정 토큰이 유저 자신의 CrazyGames 계정 데이터에 들어간다. 이 토큰으로 할 수 있는 것은 그 유저 한 명의 Supabase 행(랭킹·세이브 백업·트로피)뿐이라(RLS) 남의 것을 건드릴 수 없다. 빼면 기기·로그인이 바뀔 때마다 새 익명 계정이 생겨 트로피·순위가 끊긴다 — 그래서 넣었다.
  - 세이브는 클라이언트가 주인(A안, `CLAUDE.md`)이라 Data Module 값을 고쳐 재화를 늘리는 것은 지금 브라우저 저장과 같은 수준으로 막지 못한다.
  - 다른 기기에서 동시에 하면 마지막으로 저장한 쪽이 이긴다(SDK 규칙).
- **시험** (2026-12-21, 로컬 `python -m http.server` = SDK environment local, Data Module 은 localStorage `SDK_DATA_local`):
  - 새 프로필 첫 실행 → "비어 있음 — 옮긴다", 닉네임 입력 → `cattris_save`(nickname 들어감)·`cattris_cloud` 저장
  - 새로고침 → "세이브 받음", 닉네임 창 없이 로비
  - 브라우저 파일(IndexedDB `/userfs`)을 지우고 다시 열기 → Data Module 에서 복원, 닉네임 창 없이 로비
  - SDK 를 막은 새 프로필 → "data module off — 브라우저 저장만", 닉네임 입력 → 새로고침해도 유지


## 14. 멀티플레이 등록 — 친구와 하기 (2026-12-22, 원더 "친구 초대 만들고 멀티 등록")

게임 규칙은 [coop.md](coop.md) 6.9절. 여기는 CrazyGames 쪽 연결만.

| SDK | 게임 |
| --- | --- |
| `game.inviteParams` · `?room=` | 켜자마자(스플래시·첫 닉네임 뒤, 출석 창보다 먼저) 그 코드 방으로 들어간다 (`CrazyGames.take_invite()` → `title_mobile._cg_room_entry()`) |
| `game.isInstantMultiplayer` · `?cg_instant=1` | 첫 사람이 곧장 새 비공개 방을 연다 |
| `addJoinRoomListener` | 로비에 있으면 지금 대기실을 닫고 그 방으로 (`invite_requested`) |
| `game.updateRoom({roomId, isJoinable, inviteParams:{room}})` | 방 코드가 생기거나 판 시작·끝으로 들어갈 수 있는지가 바뀔 때만 보낸다 |
| `game.leftRoom()` | 친구 방에서 나갈 때 |
| `game.inviteLink({room})` | [초대 링크] — 클립보드로 복사 |
| `user.getUser()` · `addAuthListener` | 로그인한 유저는 CrazyGames 이름(20자까지)을 닉네임으로 쓰고 첫 닉네임 창을 건너뛴다. 손님은 지금처럼 입력 |
| `settings.disableChat` | 음성 대화는 지금 모든 판에서 꺼져 있다(`GameState.VOICE_FEATURE` 거짓). CrazyGames 판은 켜더라도 `chat_disabled()` 를 따른다 |

- [친구와] 버튼(로비 플레이 탭 시작 띠 오른쪽)은 서버에 비공개 방 함수가 있을 때만 보인다. 확인은 계정 없이(공개 키) 한다 — 로비만 열어서 익명 계정이 생기지 않게(웹판은 첫 판 뒤에 계정, `cloud.gd ensure_auth`). 방을 만들거나 들어갈 때는 `ensure_auth(true)` 라 초대로 온 첫 방문자도 그때 계정이 생긴다.
- 제출 양식: 멀티플레이 = 예, 로비 크기 최소 1 · 최대 4, 초대 = 예, Instant Multiplayer = 예.
- 시험 주소에서 SDK 없이 흐름 보기: `…/cg/index.html?room=코드`, `?cg_instant=1`. 로컬 SDK 는 `?user_response=user1|user2|logged_out` 로 유저를 바꾼다.
