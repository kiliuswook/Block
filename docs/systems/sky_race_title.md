# Sky Race 타이틀 · 로딩 전환 · 냥이 동작

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-24 (로고 외곽선 두께를 웹 시안과 맞춤·편집기 미리보기 장면 — 1.2절. 처음 적용: 원더 드라이브 `캣트리스/05_Claude_Handoff` 인계 — 201_Cattris_ON.json · 000_Claude_Prompt.md 기준 적용) |
| 게임 버전 | 1.0.4 (`project.godot` `config/version`, 버전 올림 없음) |
| 브랜치 | 로컬 `sky-race-title` 에서 만들어 main 에 합침(`b6e6c1c3`, 원더 확인). main 원격 푸시·운영 `m/` 배포는 보류, 확인용 웹 `m-sky/` |
| 코드 | `core/scripts/sky_race.gd`(타이틀 루프·덮기 전환·판 불러오기) · `core/scripts/sky_cat.gd`(냥이 그림·몸짓) · `core/scripts/sky_eyes.gd`(눈 표정 상태) · `core/scripts/sky_data.gd`(인계 201 값 — 코스·타이틀·동작 표) · `core/scripts/sky_logo.gd`(로고를 외곽선 두께·색으로 그림) · 그림 `shared/sky_race/{e09,paw,print}.svg`, `outline.gdshader` |
| 붙는 곳 | 타이틀 스플래시(`title.gd._set_splash()` → `_sky_race`), 판 불러오기(`title.gd._load_game()` — `_start_new`·`_resume_run`, 모바일 싱글 무한 `_start_solo`), 판 위 냥이 그림(`player.gd._draw()` — char01~06) |
| 적용 | 공용 코드라 모바일 세로·PC 가로 둘 다. PC 세로 정책(`PLAY_PC_LANDSCAPE` 끔)은 그대로고, PC 가로 화면은 비교 확인용으로만 찍었다 |
| 점검 | 회귀 `res://tests/test_sky_motion.tscn`(헤드리스) → `ALL TESTS PASSED` · 캡처 `res://tests/sky_check.tscn -- [--mobile] --out=<폴더>`(창 모드) |
| 인계 출처 | 드라이브 `05_Claude_Handoff`: `000_Claude_Prompt.md`(지시서), `201_Cattris_ON.json`(설정, 이전본과 다른 값은 `title.cover` false→true 하나), `204_Godot.zip`(`CattrisEyes.gd` = `sky_eyes.gd` 와 같음), `301_Source.zip`(웹 시안 `title_view`·`motion_view`), `401_Landing_QA.csv`(착지 표정 576행), `Cattris_SkyRace.patch`(덮기 이전 로컬 패치, 기준 `0a2e459a`). 웹 시안·QA 표는 기준 자료라 게임에 넣지 않았다(시험 자료만 `tests/data/`) |

## 1. 타이틀 루프 (31초)

웹 시안 `title_view` 를 400 × 800 기준 캔버스 그대로 옮겼다. 화면이 다른 비율이면 높이·폭 중 좁은 쪽에 맞추고 남는 폭은 양옆으로 늘린다(`width = 화면 폭 / k`, 세로 9:16 은 기준 폭 450).

- 하늘 4색 `#0742E4 → #098FFC → #72DDFF → #E0FCFF`, 구름은 코스를 오른 만큼 `cloudStart 392 → cloudEnd 452`
- 코스(`sky_data.COURSE`, 12열)를 냥이 넷(`IDS` = char02·01·03·06)이 오른다. 새 블록은 떨어지기 시작할 때 투명에서 나타난다(웹 `place()` 의 `globalAlpha = ease(u*3)`, 2026-12-24 맞춤)
- 로고 E-09(332 × 332, x 34 · y 8, `sky_logo.gd` 가 그린다 — 1.2절) + 흐린 그림자(웹 `#00298b` 40% · 4 아래 · 흐림 4), 2.94~3.44초에 5 떠올랐다 돌아오는 동반 상승
- 아래 어둠 띠 + `터치하여 시작`(`MENU_PRESS_TO_PLAY`, y 742, 27 — 폭 374 넘으면 줄임), 밝기는 `tapLow 76 ~ tapHigh 100`%
- 30~31초는 **교차 꾹꾹이 덮기**(`wipe(t-30)`) — 0→0.5 아래에서 화면을 덮고 0.5→1 위로 걷히며, 그 사이 코스가 처음으로 감긴다

### 1.1 그리기 순서와 덮기(cover)

`201_Cattris_ON.json` 의 `title.cover = true`, `mode = 0`(교차 꾹꾹이), `foot = 4`(둥근 발). 덮기는 **mode 0 일 때만** 뜻이 있다(`covers()`).

| | 30~31초(덮는 동안) | 그 밖 |
|---|---|---|
| cover **켬** (지금) | 하늘·코스 → **로고·그림자** → 덮개(로고를 덮는다) | 하늘·코스 → 로고 |
| cover 끔 (예전) | 하늘·코스 → 덮개 → 로고(덮개 위) | 같음 |

- 로고는 한 프레임에 한 번만 그린다(사라지거나 두 번 겹치지 않게), 덮개를 그린 뒤 변환을 기준으로 되돌린 다음 어둠 띠·시작 문구를 그린다(웹 순서 — 문구는 덮개 위)
- 덮개 앞 거품(`foam`)은 cover 끔 + 앞면일 때만 로고 자리(|x−200| < 135, y < 335)를 비운다(웹과 같음)
- 확인 캡처용으로 `sky_race.cover`(−1 = 데이터 값, 0 = 끔, 1 = 켬)를 둔다. 게임은 늘 −1

### 1.2 로고 외곽선 (2026-12-24 원더 "로고 아웃라인 두께가 이상해")

- **웹 시안(`title_view` `paintLogo`, logoType 1)**: 흰 바탕 윤곽선을 테 색으로 두께 `2 × logoWidth × 627/332` 로 **먼저** 긋고 그 위에 흰 바탕·글자를 칠한다. 그래서 테의 안쪽 절반은 가려지고 **바깥 절반 = logoWidth(6.9)** 만 보인다.
- **고치기 전 게임**: `e09.svg` 의 흰 바탕 `path` 가 `fill` 다음에 `stroke` 를 그리는 SVG 기본 순서라 26.06 두께 테가 **통째로** 보였다 — 웹의 2배(13.8)이고, 늘어난 안쪽 절반이 흰 여백을 먹어 귀·발바닥·블록이 테에 거의 붙어 보였다. 그림자도 흐림 없이 진하게 붙어(4 아래, 20%) 아래쪽 테가 더 두꺼워 보였다.
- **지금**: `sky_logo.gd` 가 웹과 같은 순서(테 `path` → 흰 바탕 `path` → 나머지)로 SVG 를 만들어 1254 px 로 굽는다. 두께는 `sky_data.TITLE.logoWidth`(6.9), 색은 `chosen`(1 = 네이비 `#111C50`, 0~4 는 `RIMS`, 5 = `customRim`). 그림자는 로고 알파를 64 px 로 줄였다 늘린 흐린 그림(`shadow()`)을 4 아래에 깐다. `shared/sky_race/e09.svg` 도 같은 순서로 고쳐 원본 파일로 남겼다(게임은 `sky_logo.gd` 안의 같은 SVG 를 쓴다 — 하나를 고치면 다른 쪽도 고칠 것).
- **편집기 미리보기**: Godot 편집기에서 `res://tests/sky_logo_preview.tscn` 을 열고 `SkyLogoPreview` 노드를 고르면 인스펙터에 `Outline Width`(0~14, 기본 6.9) · `Outline Color` · `Logo Scale`(%) · `Shadow` · `Zoom Strip`(테 4배 확대) · `Reset To Game` 이 있다. 값을 바꾸면 편집기 화면이 바로 다시 그려진다(1080 × 1920 휴대폰 화면 기준). 마음에 드는 값은 `core/scripts/sky_data.gd` `TITLE` 의 `logoWidth`·`chosen`/`customRim` 에 넣으면 게임에 들어간다.

## 2. 시작 터치 → 메뉴

스플래시에서 아무 곳이나 누르면(`_dismiss_splash()` → `dismiss()`) 같은 덮개가 0→1 로 한 번 돈다. 0.5(화면을 다 덮은 순간)에 스플래시를 걷어 메뉴(모바일은 로비)로 바꾸고, 덮개가 위로 걷히며 메뉴가 드러난다. 덮는 동안 입력은 막는다(`_input`).

## 3. 판 불러오기 (로딩 반복)

`title._load_game(path)` 가 `GameLoading` 노드(같은 `sky_race.gd`, `loading_path` 를 준 것)를 띄운다. 이미 떠 있으면 다시 누르지 못한다(판 횟수·행동력을 두 번 쓰지 않게 — `_start_new`·`_start_solo` 머리에서도 막는다).

1. 덮기 0→0.5 를 `pawIn`(1) 속도로 — 발 여섯이 아래에서 위로 찍히며 화면을 덮는다
2. 다 덮으면 **꾹꾹이 반복**: 발 여섯이 아래→위로 하나씩 찍혔다(도착 1.08초 / `pawIn`) 위로 살짝 떠오르며 사라지고(0.78초 / `pawOut`) 잠깐 쉰다(`pawGap` 0.14초) — 한 바퀴 2.0초, 처음 위치 1.04(웹 `pawPhase29`). 뒤에서 발바닥 거품이 오르고, 가운데 `로딩 중` 알약(`SKY_LOADING`, 남색 `#0c2358f5` 둥근 알약 y 377 · 높이 46 · 폭 max(128, 글자 + 69), 점 셋이 0.96초 주기로 차례로 밝아짐)은 내내 그대로다
3. 스레드 불러오기(`ResourceLoader.load_threaded_request`)가 끝나면 이 노드를 루트로 옮기고 씬을 바꾼 뒤, **새 판 위에서** 덮개가 0.5→1 로 걷힌다(발은 위로 빠져나감)
- 시험·캡처는 `min_hold`(초)로 반복을 일부러 늘린다(게임은 0 — 불러오는 대로 넘어간다)
- 불러오는 도중 노드가 지워지면(앱 종료 등) `_exit_tree()` 가 불러오기를 끝까지 기다린다 — 예전엔 종료 때 `Parse Error ... main.tscn` 이 찍혔다
- 대전·협동 매칭 화면으로 가는 씬 바꿈은 매칭 오버레이가 따로 맡아서 이 전환을 쓰지 않는다(그대로 둠)

## 4. 냥이 그림 (판 위·타이틀, char01~06)

`player.gd._draw()` 는 **char01~06** 이 살아 있고 꼭두각시·피버·벽 붙기·풍선·회색이 아닐 때 `sky_cat.paint()` 로 그린다. 그 밖(char07 이후, 사망, 특수 상태)은 예전 `paint_cat()` 그대로다. 이 여섯 냥이에는 2026-12-15 용수철 몸짓([cat_motion.md](cat_motion.md))의 변환 대신 아래 Sky Race 몸짓이 붙는다(겁먹은 눌림 `scare`·떨림 `jitter` 는 그대로 얹는다).

- **파츠는 게임 원본 배치표 그대로** — 자리·층·단계·색·`recolor` 규칙을 `CatSprite.layers_of(id)`(`cat_layouts.gd`)에서 읽고 `CatSprite._paint_layers` 와 같은 색 규칙을 쓴다(투명 틴트 = 원본색, 부위 색은 recolor 레이어만). 인계 201 의 `parts` 는 당시 값이라 게임과 21군데 다르다(char01 꼬리 무늬 x 229/226, char02 눈 하이라이트·가슴 배지 층 45/35, char04 등 소품 단계, char05 입, char06 수염 등) — **게임 값을 따른다**(인계 README "cat_layouts 를 덮어쓰지 말 것")
- 부위 묶음(층 ÷ 10): 1 꼬리(흔들림) · 4 앞발(좌우 갈라 걷기) · 5·7·8 얼굴 장식(눈과 같이 `look` 만큼 움직임) · 6 눈(**눈만 크기가 바뀐다**, 가운데 `sky_data.EYES`) · 9 머리 소품(머리 출렁임). 앞발 층 위에 얹은 소품(char02 배지 45)은 몸을, 눈 층의 눈 아닌 것은 얼굴 장식을 따라간다
- 움직임·충돌·입력·중력·점프·대시·판정은 건드리지 않는다 — `player.gd` 에 더한 것은 그림용 값 읽기(`_sky.sample(...)` 값 인자)와 `_sky_drop`(빠른 낙하 중인가) 뿐이다(5절 시험)

### 4.1 착지 표정 (`sky_eyes.gd`, 60Hz 프레임 기준, `sky_data.MOTION`)

| 값 | 내용 |
|---|---|
| 급강하 거리 | 정점 → 발의 실제 하강 거리(오름·카메라 제외), 칸 = 보드 `CELL` |
| `growFall` 1.8칸 | 빠른 낙하로 1.8칸 이상 내려오면 그때부터 눈이 5프레임에 걸쳐 115% (`eyes` [115, 5, 18, 6]) |
| `minFall` 3칸 | 3칸 이상 급강하 뒤 착지 + 부딪힌 속도 300 넘음(웹과 같은 추가 조건) → 18프레임 질끈 감고 6프레임에 걸쳐 다시 뜬다 |
| `rims` | 감은 눈 테 — char02 5, 나머지 0 |
| 정확히 1.8칸에서 착지 | 착지 프레임이라 확대 없음(1.8칸을 지나 내려오는 중이어야 커진다) |

## 5. 점검

- `res://tests/test_sky_motion.tscn`(헤드리스): ① `401_Landing_QA.csv` 576행 — 웹 `motion_view` 를 node 로 다시 돌린 정답(`tools/sky_web_trials.js` → `tests/data/sky_landing_qa.json`, "web reference rows 576 match 576")과 `sky_eyes` 결과 0건 차이(냥이마다 96행) ② 경계 1.8칸·3칸 직전/정확히/직후 ③ 감기 18 · 다시 뜨기 6 프레임, 확대 5프레임 115%, 테 char02 5 ④ 파츠가 게임 배치표를 쓰는지 ⑤ **물리 전후 비교** — 기준 커밋 `0a2e459a` 의 `player.gd`(`tests/data/player_base.gd.txt`)와 지금 `player.gd` 에 같은 입력 240프레임(이동·점프·빠른 낙하·턱 오르내림) → 위치·속도·바닥·생존 차이 0
- `res://tests/sky_check.tscn`(창 모드, `--mobile` = 세로 1080×1920 흉내 / 없으면 가로 1920×1080): 타이틀 29.9·30.4·30.5·30.85초·다음 바퀴 시작을 cover 켬/끔 둘 다, 0~29.5초 여러 시각, 시작 터치 → 메뉴(덮기 0.25·0.5·0.75·메뉴), 판 불러오기(덮기 0.25 → 꾹꾹이 2바퀴 × 0.3·0.9·1.5초 → 새 판 위 걷힘 0.75 → 판) — `<태그>_<장면>.png`
- 웹 시안 비교는 `title_view/index.html` 을 201 값으로 열어(주소 `#v1=` + `encode20(201.title)`) 같은 시각을 캔버스로 찍어 나란히 봤다(2026-12-24, 6절)

## 6. 웹 시안과 다른 점 (2026-12-24 확인)

- 같다: 그리기 순서(cover 켬/끔), 덮개 모양·발 위치·크기·타이밍, 로딩 발 반복·거품·알약, 코스·냥이 위치(0~31초)
- 일부러 다름: 화면 비율 — 폰 9:16 은 기준 폭이 450 이라 로고·발이 화면 폭에 비해 조금 작아 보인다(웹 400 × 800). 시작 문구·로딩 글자 글꼴은 게임 글꼴(Paperlogy Black·ExtraBold)이라 웹(system-ui)보다 조금 좁다. 메뉴·판 화면은 지금 게임 로비·판이다(웹은 가짜 메뉴)
- 2026-12-24 웹에 맞춰 고친 것: 사라지는 발이 회색으로 보이던 것(검은 원 위에 흰 원을 같은 투명도로 겹쳐서 — 웹처럼 흰 원 + 테 선으로), 새 블록 나타남 페이드

## 7. 미해결

- 실제 휴대폰(안드로이드·iOS) 확인은 아직 — 위 캡처는 PC 에서 띄운 세로 창(모바일 흉내)이다
- 종료 때 `RID ... leaked at exit` · `resources still in use at exit` 경고는 모바일 타이틀을 띄운 모든 시험에서 main 에도 똑같이 나온다(예: `test_mobile_layout`) — 이 작업에서 생긴 것이 아니다. 판 불러오기 도중 종료하면 나던 `Parse Error` 는 고쳤다(3절)
- 장면 교체 때 람다 참조 오류는 이번 캡처(모바일·PC, 메뉴 전환·로딩 2바퀴·판 진입)에서 나오지 않았다
