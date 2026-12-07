# UI 말랑 토이 스킨 (E안 '말랑 3D 토이', 2026-12-07)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-07 (같은 날 보관으로) |
| 게임 버전 | 0.1.0 |
| 상태 | **보관**(`--skin=toy`). 2026-12-07 적용했다가 같은 날 원더 "UI 아트를 이전 아트(블록컨셉)로 다시" 로 블록 스킨([ui_block.md](ui_block.md))이 다시 지금 스킨이 됐다. 그림·코드는 그대로 남아 있다. 젤리 스킨([ui_jelly.md](ui_jelly.md), `--skin=jelly`)도 보관. PC 가로는 예전 평면 도형 그대로 |
| 고른 시안 | [art_renewal_20261207.md](art_renewal_20261207.md)의 E안 (원더 2026-12-07: "시안 변경 진행해줘. 캐릭터는 3d가 아닌 지금 캐릭터 2d 디자인을 유지해줘. 나머지 부분은 시안에 맞게 모두 적용해줘") |

말랑한 3D 장난감 느낌이다: 도톰하고 광택 있는 사탕색 버튼, 크림색 큰 판(위 두 모서리 고양이 귀), 연보라 아래 탭, 파란 하늘 우물, 말랑한 3D 아이콘. **냥이 그림은 지금 2D 그대로 둔다**(원더 지시).

## 1. 스킨 고르기와 구조

- 스킨 정의는 `core/scripts/ui_kit.gd` 의 `SKINS["toy"]`. 같은 이름 그림을 `shared/assets/ui/toy/` 에서 찾는다(`skin_dir()`).
- `UiKit.tex(name)` 은 모바일(`jelly_on()`)이면 먼저 `toy/<name>` 을 찾고, 없으면 공용 `shared/assets/ui/<name>` 을 쓴다. 그래서 `art_*` 아이콘·`tab_*` 탭 아이콘·`art_block` 도 토이 그림이 있으면 그것으로 바뀐다.
- 테 있는 스킨(블록·토이)은 `UiKit.rimmed()` 가 참이고, 안쪽 면 여백표는 `UiKit.face_table()`(토이 `TOY_FACE`, 블록 `BLOCK_FACE`)이다. 나인 패치 여백은 `TOY_MARGINS`.
- 토이로 켜 보기: 실행 인자 `--skin=toy` (기본은 `SKIN_DEFAULT = "block"`).

### 스킨 값 (SKINS["toy"])

| 키 | 값 | 쓰는 곳 |
|---|---|---|
| tab_tiles / tab_active / tab_off | btn_lilac ×5 / btn_yellow / btn_white | 아래 탭 |
| tab_text_on_tile, tab_off_text | #4a3d6e, #5b4636 | 탭 글자 |
| hud_card, pill_gold, pill_can | btn_yellow, btn_blue, btn_red | 위 프로필·재화 알약 |
| plus_circle, plus_ink, gear | circle_white, #3d7fd8, btn_green | 재화 + 버튼, 설정 |
| deck_fill | #8ec3ee | 조작판 바탕 |
| studs, topbar, block_hi | false | 블록 돌기·위 띠·블록 하이라이트 끔 |
| pad_ink | #3f7fd0 | 조작 패드 화살표 |
| well | top #5d93cf, bot #4b7fbe, pad #a8d4f6, rim #86bdec, grid 흰색 10% | 우물(escape_board), 다음 블록·모드 미리보기·대전 작은 판(`UiKit.well_color()`) |

무한 모드 우물은 최고 높이가 오를수록 #8cc4ee / #6aa6dc 쪽으로 밝아지고, 양 옆 벽은 rim 색 16px 이다. 위 테에는 흰 하이라이트 줄이 있다.

## 2. 그림 목록 (`shared/assets/ui/toy/`)

| 종류 | 파일 |
|---|---|
| 버튼 | btn_green, btn_yellow, btn_pink, btn_blue, btn_white, btn_gray, btn_red, btn_lilac |
| 판·칸 | glass_panel(크림 큰 판·고양이 귀), field_cream, tile_yellow, tile_gray, tile_pink/blue/green/peach(= tile_white 복사) |
| 원 | circle_white, circle_blue, circle_pink |
| 막대 | tabbar_glass, bar_track, bar_fill |
| 배경 | bg_lobby.jpg(로비), bg_game.jpg(게임 중·조작판), 1080×1920 |
| 블록 | art_block, art_bedrock (128px) |
| 아이콘 | art_jump, art_rotate, art_drop, art_check, art_lock, art_pencil, art_play, art_crown, art_sparkle, art_trophy (256px) |
| 탭 아이콘 | tab_shop, tab_play, tab_gacha |

바꾸지 않은 것: 냥이 그림 전부(2D 유지), 냥이가 들어간 탭 아이콘(냥이·대전), 뽑기 기계 그림, 업적 줄 색.

## 3. 다시 만들기

1. 원본: `E:\WonderWheel\Games\CatTris\art_src\ui_toy_20261207\raw\` (요청 `requests.json`, job id `jobs.json`).
2. `python tools/toy_ui.py` — 배경 투명 정리(알파 60 컷), 판 안쪽 크림 채우기, 아이콘 정사각 256, 배경 1080×1920 jpg(품질 88)로 `shared/assets/ui/toy/` 에 쓰고, 테 두께를 재서 `ui_kit.gd` 의 `TOY_MARGINS`·`TOY_FACE` 를 고친다(`toy_margins.txt` 에도 기록).
3. Godot `--import` → `python tools/image_budget.py` → 다시 `--import`. `image_budget.py --check`·`build_excludes.py --check` 통과 확인.

## 4. 생성 기록 (힉스필드)

| 항목 | 값 |
|---|---|
| 모델 | gpt_image_2_5 |
| 설정 | UI·버튼·판: quality high, background transparent / 아이콘: quality medium, transparent / 배경: 2k, 9:16, 불투명 |
| 스타일 참고 | E 시안 로비 job `ae2330f5-7f68-4df1-a911-82a08a269287`, 게임 중 job `f8d30a1a-70ae-4285-b28b-29c8fbaf5cf8` |
| 프롬프트 | `art_src/ui_toy_20261207/requests.json` (만든 스크립트 `make_requests.py`) |
| 생성 | 35장(index 0~34, `jobs.json`) + art_sparkle 다시 1장(job `1993a935-16f9-433a-a37c-0442016e34cc`, 첫 장 index 30 은 빈 그림) |
| 크레딧 | 약 44.5 |

## 5. 확인

- 전후 비교: `art_src/ui_toy_20261207/compare/before_after.jpg` (메뉴·클래식·무한·뽑기·냥이·게임 끝, 블록 / 토이 / E 시안).
- 테스트: test_flow PASS, test_mobile_layout ALL PASSED(첫 실행의 "in deck" 20건은 긴 화면에서 예전부터 나던 흔들림, 다시 돌려 통과), test_touch·test_reward_fx ALL PASSED. 블록 스킨(`--skin=block`)도 test_mobile_layout 통과.
- 화면 점검(`tests/mobile_shots.tscn --audit`) 지적 수: 토이 24(1080×1920)·25(1080×2400), 블록 19·19. 늘어난 것은 냥이 `0/10` 글자가 테에 닿음, 게임 끝·레벨업 깃발, 피버 `7층` 같은 작은 것으로 눈으로는 문제없다.

## 6. 남은 일

- 뽑기 기계 그림을 토이 톤으로 다시 그릴지(지금은 예전 그림).
- 냥이·대전 탭 아이콘, 업적 줄 색 맞추기.
- 위 점검 지적 몇 건(냥이 `0/10` 글자 위치 등) 손보기.
