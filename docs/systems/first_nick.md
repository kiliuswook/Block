# 첫 닉네임 정하기

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-21 (CrazyGames 판은 건너뛰기 없음) |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일 앱 타이틀(`mobile/ui/title_mobile.gd`) — 세로 로비와 PC용 Google Play Games 가로 로비. 스팀·PC 웹(`core/scripts/title.gd`)은 그대로 |
| 코드 | `title_mobile.gd` 끝 "첫 닉네임" 구획(`_set_splash` · `_need_first_nick` · `_build_first_nick` · `_open_first_nick` · `_confirm_first_nick` · `_skip_first_nick`) |
| 확인 | `res://tests/first_nick_shots.tscn -- --mobile --nick-ask` (새 세이브로: `APPDATA` 를 빈 임시 폴더로) → `.tmp_shots/m_first_nick*.png`, 끝줄 `first_nick_shots PASS`. 건너뛰기는 `-- --mobile --nick-ask --skip` → `m_first_nick_skip.png`(이름 그대로 · `nick_custom` 참 확인) |

2026-12-06 원더 요청: 랭킹에 자동 이름 `냥이-1234` 가 줄줄이 보인다 — 게임을 처음 시작한 유저는 닉네임부터 입력하게.
2026-12-07 원더 요청: 닉네임 입력을 넘기면 기본 랜덤 이름을 쓰게 — `건너뛰기` 버튼을 더했다.

2026-12-21 원더 요청: **CrazyGames 판은 `건너뛰기`를 숨기고 `시작하기` 하나만 가운데에 둔다** — 2자 이상 이름을 넣어야 로비로 간다(`title_mobile.gd._build_first_nick()`, `CRAZY_GAMES.on()`). 출석 등 다른 창은 이름을 정한 뒤에 뜬다. 앱·m/ 웹은 그대로 건너뛰기가 있다.

## 1. 언제 뜨나

| 항목 | 값 |
|---|---|
| 조건 | `GameState.nick_custom` 이 거짓(이름을 직접 정한 적 없음 = 자동 이름 그대로)이고 플랫폼 계정 이름(`Platform.user_name()`, 스팀 페르소나)이 없을 때 |
| 시점 | 스플래시(로고 · Press to play)가 걷히는 순간(`_set_splash(false)`). 흐름은 **인트로 영상 → 스플래시 → 닉네임 창 → 로비 플레이 탭** — 영상·로고를 먼저 보여 주고, 첫 판·첫 대전 전에 이름이 정해진다 |
| 기존 유저 | 이미 플레이 중이어도 자동 이름 그대로면 **한 번 묻는다**(그 이름이 랭킹에 줄줄이 보이는 원인이라서). 연필로 이름을 바꾼 적이 있으면 묻지 않는다 |
| 다시 뜨나 | 정하거나 건너뛰면 `nick_custom` 이 참이 되어 다시 안 뜬다. 클라우드 세이브에도 같이 올라가 다른 기기·계정 불러오기 뒤에도 유지 |
| 시험 실행 | `res://tests/` 씬으로 띄운 실행(DevRun)은 띄우지 않는다 — 기존 캡처가 창에 덮이지 않게. `-- --nick-ask` 로 켜고 `-- --no-nick-ask` 는 늘 끈다 |

## 2. 창

| 항목 | 값 |
|---|---|
| 틀 | 공용 팝업 `_make_overlay()` (딤 + 블록 테 카드 + 갈색 제목), 800×470 을 화면 폭에 맞춰 키운다. **닫기 ✕ 없음, 딤 누르기·뒤로 키로 안 닫힘** — 이름을 정하거나 `건너뛰기`를 눌러야 로비로 간다 |
| 자리 | 세로 화면은 카드를 위쪽(안전 여백 + 200)에 둔다 — 글 칸을 누르면 화상 키보드가 아래를 덮어서 |
| 내용 | 제목 `닉네임 정하기`(`FIRST_NICK_TITLE`) · 안내 `랭킹과 대전에 보일 이름이다냥! (2~12자)`(`FIRST_NICK_RULE`) · 글 칸(비어 있음, 자리 글 `FIRST_NICK_PLACEHOLDER`, 테 초록) · 오류 줄(빨강) · 아래 버튼 두 개 나란히(각 300×80): 왼쪽 흰 `건너뛰기`(`FIRST_NICK_SKIP`) · 오른쪽 초록 `시작하기`(`FIRST_NICK_OK`) |
| 규칙 | 앞뒤 공백을 뺀 2자 이상(`FIRST_NICK_MIN`) ~ 12자(`FIRST_NICK_MAX`, 글 칸 `max_length` = `GameState.set_nickname` 상한). 짧으면 `error` 소리 + `2자 이상 입력해 주세요`(`FIRST_NICK_SHORT`). 글자 종류·금칙어·중복 검사는 없다(연필 변경 창과 같다) |
| 확인 | `시작하기` 또는 키보드 엔터 → `GameState.set_nickname()`(저장 + 랭킹 이름 바꿔 다시 올림) → 창 닫힘 · 위 바 이름 갱신 · 토스트 `반갑다냥, {name}!`(`FIRST_NICK_DONE`) |
| 건너뛰기 | 지금의 자동 이름(`냥이-XXXX`)을 그대로 `GameState.set_nickname()` 에 넣어 이름을 정한 것으로 친다(`nick_custom` 참 — 다시 묻지 않는다). 글 칸에 쓰던 글은 버린다. 창 닫힘 · 토스트 `반갑다냥, 냥이-XXXX!` |
| 그 동안 | 위 고정 바(유저 HUD)는 다른 팝업처럼 숨는다(`_sync_hud`). 화면 크기가 바뀌어도 창이 떠 있는 동안 타이틀을 새로 열지 않는다(`_busy`) |

자동 이름 `냥이-XXXX`(`NICKNAME_DEFAULT`)는 그대로 첫 실행 때 만들어 둔다 — 창을 거치기 전의 자리값이다. 이름은 나중에도 위 바 프로필의 연필로 바꿀 수 있다([lobby.md](lobby.md)).
