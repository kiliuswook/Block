# PC용 Google Play Games 대응

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-16 |
| 게임 버전 | 1.0.0 (21) — 2026-12-15 정식 제출, PC 폼 팩터는 2026-12-06 부터 켜져 있음 |
| 상태 | **2026-12-16 원더: PC 도 휴대폰과 같은 세로 화면(12절)**. 가로 화면(9~11절)은 코드만 남기고 쓰지 않는다(`ScreenFit.PLAY_PC_LANDSCAPE = false`). 빌드 대응(x86-64·터치스크린 선택·PC 감지)은 그대로. 콘솔 폼 팩터 Google Play Games on PC 활성(2026-12-06) |

원더 요청(2026-12-06): "구글플레이 pc버전 준비", "Pc작업 진행해줘". 스팀·웹 PC 판이 아니라 **구글 플레이에 올린 안드로이드 앱(`com.wonderwheel.cattris`)을 윈도우 PC 의 Google Play Games 에서 받게 하는 작업**이다. 같은 AAB 하나로 휴대전화와 PC 에 함께 나간다. 원더 요청(같은 날): "Pc 가로화면 작업해줘" — PC 에서는 같은 앱이 **가로 화면**으로 뜬다(9절). 대전·랭킹·세이브를 휴대전화와 같이 쓰므로 규칙(턴 규칙 등)은 휴대전화와 같고 배치만 가로다. 스팀·웹의 가로 화면과는 다른 것이다(그쪽은 그대로).

## 1. 구글 요건과 지금 상태

기준: developer.android.com/games/playgames 의 pc-compatibility · start · input · graphics · checklist (2026-12-06 읽음).

등급은 셋이다. **untested**(검토 없음, 텍스트 검색에만 나옴) → **playable**(구글 검토 통과) → **optimized**(최적화 배지). 첫 목표는 playable 이다.

| 요건 | 구글 기준 | 캣트리스 |
|---|---|---|
| CPU | ARM 만 있어도 번역해서 돌지만 x86-64 권장 | **arm64 + x86_64 둘 다** 넣음(프리셋 `Mobile`·`PlayStore` 의 `architectures/x86_64=true`). 엔진·대전 webrtc 모두 x86_64 판이 들어간다 |
| 화면 | 세로 게임은 9:16 만 맞추면 됨, 전체 화면이면 좌우 검은 띠. optimized 는 16:9 가로 | 휴대전화는 세로 고정 그대로(`handheld/orientation=1`). **PC 로 감지되면 시작할 때 가로(센서 가로)로 돌리고 1920×1080 기준 화면을 쓴다**(9절) |
| 마우스 | 기본이 "입력 호환 모드": 왼쪽 클릭 = 터치 | 모든 화면이 터치로 동작하므로 그대로 된다. 목록 스크롤은 끌기·휠 둘 다 |
| 키보드 | playable 은 마우스나 키보드 중 하나, optimized 는 둘 다 + Input SDK | 게임 액션은 이미 키보드로도 된다(아래 3절). Input SDK 는 아직 없음 |
| 매니페스트 | 선언한 하드웨어 기능은 `required="false"`, 휴대전화 전용 권한 빼기 | 터치스크린 3종 `required="false"`(2절). 위치·카메라·블루투스·저장소 권한 없음 |
| 그래픽 | OpenGL ES 3.2 이하 또는 Vulkan 1.1 이하, 30fps 이상 | 모바일은 `gl_compatibility`(OpenGL ES 3.0) |
| 구글 서비스 | Firestore·Realtime DB·동적 링크·전화 인증은 PC 에서 안 됨 | 서버는 Supabase(HTTP)라 해당 없음. 플레이 결제·AdMob 은 PC 에서도 된다 |

## 2. 매니페스트 (편집기 플러그인 `addons/cattris_android/`)

`android/build` 는 git 밖이고 내보낼 때마다 다시 만들어지므로, 매니페스트에 넣을 줄은 편집기 내보내기 플러그인이 넣는다(`project.godot` `[editor_plugins]` 에 켜 둠).

- `export_plugin.gd` 의 `_get_android_manifest_element_contents()`:
  - `android.hardware.touchscreen` · `android.hardware.touchscreen.multitouch` · `android.hardware.faketouch` 를 모두 `required="false"` 로.
  - 안드로이드는 터치스크린을 선언하지 않으면 "필수"로 본다. 그러면 PC·크롬북이 설치 대상에서 빠진다.
- 확인한 결과(2026-12-06 서명 AAB): 병합된 릴리스 매니페스트에 세 줄이 들어갔고, `base/lib/` 에 `arm64-v8a` 와 `x86_64` 가 둘 다 있다.
- 남은 권한 중 `FOREGROUND_SERVICE` 는 광고 SDK 쪽(WorkManager) 라이브러리가 붙인 것이다. PC 에서는 쓰이지 않을 뿐 막히지 않으니 그대로 둔다(빼면 광고 라이브러리가 그 서비스를 쓸 때 앱이 죽을 수 있다).

## 3. 조작

- **2026-12-16 부터 PC 도 세로 화면**이라 덱의 터치 버튼을 마우스로 누르고, 버튼마다 키보드 키 칩이 붙는다(12절). 아래 키는 세로에서도 그대로 동작한다.
- **마우스**: 구글이 왼쪽 클릭을 터치로 바꿔 준다. 세로 화면의 패드·버튼·손짓은 이미 마우스 왼쪽 버튼을 손가락 하나로 받는다([touch_gesture.md](touch_gesture.md)).
- **키보드**: 판 안의 동작은 플랫폼과 상관없이 입력 맵 액션으로 읽는다(`board.gd`·`player.gd`). 기본 키는 `project.godot` 입력 맵 그대로다.

| 동작 | 키 |
|---|---|
| 좌우 이동 | ← → |
| 점프 | ↑, Space |
| 대시 | Shift (같은 쪽 두 번 누르기도 된다) |
| 무기(스킬) | C (무기를 낀 판에서만) |
| 일시정지 | P |

블록 회전·내리기 키는 2026-12-09 휴대폰 판에서 회전·낙하가 없어지면서 안내에서도 빠졌다([no_spin.md](no_spin.md) 규칙, 블록은 스스로 떨어진다).

- **Esc**: 로비에서는 안드로이드 뒤로 버튼과 같다(플레이 탭 → 종료 확인).
- PC 가로 판 오른쪽 아래에 실제 키로 그린 **조작 안내 카드**가 뜬다(`main.gd._draw_key_hint()` — 좌우 이동 · 점프 · 대시 · 스킬(무기가 있을 때) · 일시정지). `skill` 처럼 `KeyBinds` 표에 없는 액션은 `_key()` 가 입력 맵의 키를 읽는다. Input SDK 는 아직 없다(optimized 때).
- 가로에서는 터치 덱·패드·버튼을 모두 끄고 ⏸ 와 무기 버튼만 남긴다(`main.gd._layout_touch_land()`, 무기 버튼은 `skill_land` 자리가 있을 때만). 마우스로 누르거나 P·C 키.

## 4. PC 감지

`Platform.is_play_pc()` (`platform/platform.gd`) — 안드로이드 `PackageManager.hasSystemFeature("com.google.android.play.feature.HPE_EXPERIENCE")` 로 판단한다(구글 공식 방법). Godot 의 `AndroidRuntime` 싱글톤으로 액티비티를 받아 부른다. 처음 한 번만 묻고 기억한다. 시작 로그에 `[Platform] mobile (Play PC)` 로 찍힌다. 참이면 `ScreenFit.landscape = true` 로 두고 화면을 가로로 돌린다(9절). 데스크톱에서 흉내 내려면 `-- --mobile --play-pc`(`_forced("--play-pc")`, 창 1280×720).

## 5. 확인

- 2026-12-06: `Mobile` 프리셋 서명 APK 를 x86_64 에뮬레이터(`nyam_voice`, API 34)에 깔았다. `primaryCpuAbi=x86_64` 로 번역 없이 돌고, 타이틀까지 오류 없이 떴다.
- PC 용 Google Play Games 개발자 에뮬레이터(Hyper-V 필요)로는 아직 돌려 보지 않았다(2026-12-16 확인 결과는 11절 끝).

## 6. 크기

x86_64 를 더하면 AAB 가 약 135MB → 164MB 로 커진다. 플레이는 기기 CPU 에 맞는 몫만 내려보내므로 휴대전화 다운로드 크기는 그대로다. 테스트용 단일 APK 는 278MB.

## 7. 남은 일 (원더 손이 필요한 것은 [my_tasks.md](../my_tasks.md))

1. 코드 3 AAB 를 올릴 때 이 대응이 함께 나간다.
2. 플레이 콘솔 > 테스트 및 출시 > 고급 설정 > 폼 팩터 > **PC용 Google Play Games** 추가(트랙은 휴대전화와 같은 트랙을 쓴다). PC 스크린샷 등록.
3. 등록 뒤에는 untested 로 PC 검색에 나온다. playable 검토는 구글 문의 양식(request_updated_label)으로 요청한다. 검토 기준: 20분 이상 비정상 종료 없음, 저사양 PC(4코어·내장 그래픽)에서 30fps.
4. (optimized 를 원하면) Input SDK, 16:9 가로 지원, 60Hz, PC·안드로이드·iOS 세이브 연동(Supabase 로 이미 있음).

## 9. PC 가로 화면 (2026-12-06) — ⚠ 2026-12-16 부터 쓰지 않음(12절)

PC 에서만 켜지는 갈래이고, 휴대전화 세로와 스팀·웹 가로는 하나도 바뀌지 않는다. 스위치는 `ScreenFit.landscape`(`core/scripts/screen_fit.gd`) 하나다 — `Platform` 이 PC 를 감지하면 켠다.

- **화면 기준**: `ScreenFit.LAND_BASE` = 1920×1080, 늘이기는 `expand`(넓은 모니터는 옆이 넓어진다). 안드로이드에서는 `DisplayServer.screen_set_orientation(SCREEN_SENSOR_LANDSCAPE)`.
- **로비** (`mobile/ui/title_mobile.gd`): 휴대전화와 같은 5탭 로비(상점·뽑기·멀티·캐릭터·장비)를 가로로 편다. `_lobby`·`_portrait()` 가 가로 PC 에서도 참이고, 넓은 화면 배치는 `_wide()` 갈래다.
  - 플레이 탭: 냥이는 왼쪽 절반 가운데(`_cat_size` 최대 420), 모드 카드 두 장은 오른쪽 절반(폭 `min(화면 폭/2 − 60, 920)`, 세로 가운데).
  - 캐릭터 탭: 가로 본문에 맞춘 상세 칸(`title.gd._char_detail_layout()` 의 가로 PC 갈래 — 단계 칸 높이 118, 버튼 62, 미리보기 옆에 이름·소개). 격자는 오른쪽.
  - 뽑기: 가로 배율에서 아래 탭 바만큼 높이를 뺀다. 상점: 배율 `_k` 를 1 이하로.
  - 대전 탭 (`mobile/battle/battle_lobby.gd`): 두 열 — 왼쪽 냥이·트로피 카드 + `대전 시작`, 오른쪽 규칙 설명 + 등급 줄(`WIDE_GAP` 80).
  - 유저 HUD 는 가로 PC 에서도 휴대전화처럼 지갑·톱니를 위 오른쪽에 띄운다(`user_hud.gd`).
- **설정** (`settings_panel.gd`): 해상도 줄은 숨기고(창은 구글이 관리), 계정 줄은 휴대전화처럼 보인다(규칙 줄은 2026-12-09 휴대폰과 함께 없앰). 조작 방식(터치) 줄은 숨긴다. 한 열이면 화면 아래로 넘쳐서 **두 열**로 편다 — 왼쪽 언어·음량·진동·규칙, 오른쪽 컨트롤러·키보드·계정·게임 초기화(`_main_rows` 의 `col2`).
- **인게임** (`core/scripts/main.gd`): 규칙은 휴대전화와 같다 — `board.turn`·`simple`·`no_float`·`clear_floors` 를 세로 또는 `ScreenFit.landscape` 일 때 켠다. ~~화면은 스팀 가로 배치를 그대로 쓴다~~ → 2026-12-16 부터 서바이벌·싱글 판은 11절 배치.
- **대전 판** (2026-12-09 모바일에서 대전이 서바이벌로 바뀌어 지금은 안 쓰는 화면, `mobile/battle/battle_main.gd`, `_wide()`): 내 우물은 왼쪽(`WIDE_WELL_X` 110, 배율은 보드의 가로 규칙 `_fit_zoom()`), 받을 방해 줄 막대는 그 왼쪽. 오른쪽 위에 위 바(⏸·NEXT·남은 시간·층수·생존), 그 아래 상대 셋을 **나란히**, 오른쪽 아래 조작 안내 카드(`WIDE_HINT_H` 152). 3·2·1 과 연결 중 글은 내 우물 가운데에 뜬다(`battle_hud.gd` 의 `focus`). Lv 카드는 대전에서 숨긴다.
- **보류**: 나만의 냥이 탭은 출시에서 숨겨져 있어(`GameState.MYCAT_HIDDEN`) 가로 배치를 손대지 않았다. DEV 버튼(디버그 빌드 전용)은 가로 카드와 겹칠 수 있다.
- **확인**: `res://tests/mobile_shots.tscn -- --mobile --play-pc --sizes=1920x1080`(로비·설정·판), `res://tests/battle_shots.tscn` 같은 인자(대전). 세로(`--sizes=1080x1920`, `--play-pc` 없이)가 그대로인지도 같이 본다. 회귀 `test_battle`·`test_turn`·`test_flow`·`test_touch` 통과(`test_simple` 의 세로 블록 대기 자리 2건은 이 작업 전부터 실패).

## 10. 가로 시안 적용 — 왼쪽 탭 레일 (2026-12-06) — ⚠ 2026-12-16 부터 쓰지 않음(12절)

시안: "캣트리스 PC 가로화면 시안" 캔버스(12장, https://claude.ai/artifact/C2mYeJ1nvqCD5EEiaHpXGD). 원칙은 ① 아래 탭 바 → 왼쪽 세로 레일 ② 본문 2~4열 ③ 글자 크게 ④ 팝업 960~1200 폭.

- **레일** (`mobile/ui/lobby_rail.gd`, 새 파일): 폭 `W` 168, 탭 블록 높이 148, 간격 34. 아래 탭 바(`lobby_tabs.gd`)와 쓰는 법이 같다(kinds·labels·at·badge·draw_icon·tab_pressed). 지금 탭은 노란 판이 덮고 오른쪽으로 10px 나오며, 넘기기 위치를 따라 미끄러진다. 스플래시 동안은 숨는다.
- **UI 층 밀기**: `ScreenFit.ui_left`(= 168, 가로 PC 로비일 때만 `title_mobile.gd._ready()` 가 넣고 나갈 때 0 으로) 만큼 타이틀 `$UI` CanvasLayer 의 `offset.x` 를 밀고 `vw` 에서 뺀다. 레일은 그 층 안의 x = −168 에 선다. 화면 크기를 재는 페이지는 `ScreenFit.ui_size(node)`(뷰포트 폭 − `ui_left`)를 쓴다 — bm_popup·settings_panel·cat_customizer·dev_panel·replay_viewer·achievements_panel·user_hud.
- **입력**: 층이 밀려 있어 `get_global_rect()` 로는 판정이 어긋난다. `drag_scroll.gd` 는 `_hit()`(`get_global_transform_with_canvas()`), `lobby_pager.gd` 는 `get_canvas_transform().affine_inverse()` 로 바꿨다.
- **페이지 아래 끝**: 레일이 있으면 아래 탭 바 자리가 없어 `_lobby_bottom()` = 화면 높이 − 36(`RAIL_FOOT`), `_bar_cut()` = 0.
- **팝업**: `_make_overlay()` 의 딤은 레일까지 덮고(`offset_left = −ui_left`), 카드는 `POPUP_SCALE_L` 1.2 까지 키운다(화면에 맞춰 0.5~1.2).
- **상점** (`shop_page.gd`): 두 열 — 왼쪽 VIP 카드(`_side`), 오른쪽 상품 목록, 사이 `SIDE_GAP` 56, 배율 `_k` 최대 1.1.
- **업적** (`achievements_panel.gd`): 가로에서는 두 열 격자(`GridContainer`, 줄 폭 절반). 세로는 예전 한 줄 목록.
- **레일에서 탭 이동**: 설정·업적·모드 선택이 열려 있으면 먼저 닫고 옮긴다.
- **시안과 아직 다른 곳**: 위 바의 페이지 제목, 플레이 탭 이름표, 뽑기 탭의 주간 픽업 판, 인게임 화면(9절 배치 그대로).
- **확인**: 가로 캡처(로비 5탭·상점·업적·랭킹·설정·모드·대전) + 세로 1080×1920 캡처가 예전과 같음. 회귀 `test_flow`·`test_touch`·`test_board`·`test_mycat`·`test_turn`·`test_mobile_layout` 통과.

## 11. 서바이벌·싱글 판 가로 배치와 화면 정리 (2026-12-16) — ⚠ 같은 날 쓰지 않기로 함(12절)

원더 결정(2026-12-16): "추천안대로 진행" — playable 을 목표로 판을 크게 가운데 두고 키 안내·결과창·상점·팝업을 가로에 맞춘다. 깨진 곳만 고치고, 격자 UI·글자 1.2배는 그대로, 플레이 콘솔 PC 노출은 그대로.

### 11.1 판 배치 (B안) — `mobile/coop/coop_main.gd` 의 `_layout_land()`·`_place_land()`

서바이벌(협동 씬)과 싱글 무한모드가 같은 코드를 쓴다. 휴대폰 세로는 손대지 않았다(`_land()` = `ScreenFit.landscape` 이고 가로 화면일 때만).

- **우물**: 화면 가운데, 높이는 화면 높이 − 위 20 − 아래 20(`LAND_TOP`·`LAND_BOTTOM`).
- **보이는 줄 수 = 휴대폰과 같다**: `_portrait_rows()` 가 1080×1920 휴대폰에서 보이는 줄 수를 세로 배율 식 그대로 다시 내고, 가로 배율은 그 줄 수가 화면 높이에 맞게 정한다(옆 열 자리가 모자라면 줄인다, 0.4~1.5). PC 가 위를 더 멀리 보는 이점이 없게.
- 보드는 `fit_land = true` 로 세로 배치 값(`portrait_top`·`portrait_zoom`·`portrait_deck`·`portrait_cat_at`)을 가로에서도 쓴다 — `escape_board.gd` 의 `fitted()` (예전 `vp.y > vp.x` 자리 7곳)·`coop_board.gd` 3곳.
- **왼쪽 열**(우물 왼쪽 40px, 폭 150 `LAND_COL_W`): NEXT 판, 그 아래 팀 넷(싱글은 층수 칸).
- **오른쪽 열**(우물 오른쪽 40px): ⏸ (104 `LAND_BTN`) → 마이크(음성 판) → 무기 버튼(140 `LAND_SKILL`), 오른쪽 아래 조작 안내 카드(최대 1.15배, 화면 폭에 맞춰 줄임).
- **뺀 것**: SCORE·LINES 등 스팀 계기판 줄, 판 안의 프로필(Lv) 카드 — 결과창·사망 창이 뜰 때만 유저 HUD 를 띄운다. 새 기록·층 알림 팝업은 세로와 같은 자리 규칙.

### 11.2 결과창 버튼 — `mobile/battle/battle_result.gd` `_fit_btn()`
`대기룸으로 (11)` 처럼 남은 초가 붙으면 글자가 버튼 밖으로 나갔다. 버튼 폭 − 40 에 맞춰 글자 크기를 40→20 사이에서 줄인다(세로도 넘칠 때만 줄어든다).

### 11.3 상점 — `mobile/ui/shop_page.gd`
가로 두 열의 왼쪽 열(`_side`)이 스크롤 안에 있어 목록을 내리면 비었다. 이제 스크롤 밖에 고정하고 **출석 → VIP** 순으로 담는다(세로 상점 순서와 같음). 오른쪽은 캔·패키지 목록만 스크롤한다. 왼쪽 열이 카드 높이를 넘으면 배율을 줄인다.

### 11.4 대기룸·매칭 — `mobile/battle/matching_overlay.gd` `card()`
가로에서 카드가 위 지갑 알약과 겹쳐서, 위 130px 를 비우고 그 아래 가운데에 둔다.

### 11.5 확인한 화면 (1920×1080)
로비 5탭·상점·출석·우편·대기룸(방 열기·4명 모임·판 기다림)·판·결과창. 우편 카드가 화면 위 끝에 붙는 것, 출석·우편 창의 딤이 레일을 덮지 않는 것은 그대로 두었다(쓰는 데 지장 없음).
세로 1080×1920 판·결과·상점 캡처와 회귀 `test_coop`·`test_touch`·`test_flow`·`test_kind_hits`·`test_pin_landed`·`test_air_moves`·`test_escape`·`test_mobile_layout` 로 휴대폰 화면이 그대로인지 본다.
캡처: `res://tests/room_shots.tscn -- --mobile --play-pc --no-nick-ask --sizes=1920x1080 "--only=room_ingame,room_result,room_count_full"`, 상점은 `mobile_shots.tscn` 같은 인자에 `"--only=shop*"`(이름 거르기는 정확히 같거나 `*` 앞부분).

### 11.6 남은 일
- 개발자 에뮬레이터 확인(Hyper-V 필요 — 아래).
- 플레이 콘솔 PC 스크린샷(1920×1080 가로) 등록, playable 검토 요청 — 원더 손([my_tasks.md](../my_tasks.md)).
- optimized 는 Input SDK·60fps 고사양 확인이 더 필요하다.

## 12. PC 도 휴대폰과 같은 세로 화면 (2026-12-16)

원더 지시(2026-12-16): "PC버전 해상도를 모바일과 동일한 세로 해상도로 변경해줘". PC용 Google Play Games 에서도 가로 전환·왼쪽 탭 레일을 쓰지 않고 휴대폰과 같은 세로 화면(같은 해상도·같은 UI)으로 뜬다.

- **스위치**: `core/scripts/screen_fit.gd` 의 `PLAY_PC_LANDSCAPE := false`. `platform/platform.gd` 는 PC 를 감지해도 이 값이 참일 때만 `ScreenFit.landscape` 를 켜고 화면을 눕힌다. 그래서 PC 에서도 앱은 프로젝트 설정대로 세로(`handheld/orientation=1`)로 뜨고, PC 창에서는 구글이 9:16 세로 창(옆은 띠)으로 보여 준다. 9~11절의 가로 코드는 지우지 않았다 — 값을 참으로 바꾸면 다시 켜진다.
- **PC 감지는 그대로**: `Platform.is_play_pc()` 는 계속 참이고, 휴대폰 알림(푸시)을 끄는 데와 아래 키 칩에 쓴다.
- **키보드 키 칩**: PC 에서만 터치 버튼 아래 가장자리에 그 동작의 키를 작은 키캡으로 그린다 — 이동 패드 ←/→, 점프 SPACE, 무기 C, ⏸ P (`touch_fx.gd` 의 `key_chips_on()`·`key_label()`·`draw_key_chip()`, `touch_button.gd._draw_key()`, `touch_pad.gd`). 키 이름은 입력 맵에서 읽는다. 대시(Shift)는 버튼이 없어 칩도 없다(키는 동작한다). 휴대폰에서는 그리지 않는다.
- **데스크톱 흉내**: `-- --mobile --play-pc` = 세로 PC(키 칩 보임), `-- --mobile --play-pc-land` = 예전 가로 판.
- **확인**: 세로 1080×1920 `--play-pc` 캡처(판·키 칩), `--play-pc` 없이 휴대폰 캡처가 그대로인지, 개발자 에뮬레이터 실행(13절).

## 13. 개발자 에뮬레이터 확인 (2026-12-16)

- 구글 공식 "Google Play Games on PC 개발자 에뮬레이터"(Stable, 구글 서명 확인)를 원더 PC 에 설치했다. Hyper-V 는 이미 켜져 있어 따로 설치하지 않았다. adb 는 에뮬레이터에 딸린 `C:\Program Files\Google\Play Games Developer Emulator\current\emulator\adb.exe` 로 `localhost:6520` 에 붙는다.
- 에뮬레이터: x86_64, `HPE_EXPERIENCE` 기능 있음 → 앱 로그 `[Platform] mobile (Play PC)`, `primaryCpuAbi=x86_64`(번역 없이 돈다).
- **가로 빌드(11절)**: 로비·판·결과창이 1920×1080 으로 떴고, 키보드 ←/→ 로 냥이가 움직였다. **22분 연속 실행**(탭 이동·싱글 판 반복)에서 앱이 한 번도 꺼지지 않았고(같은 pid) 메모리는 약 550MB 로 늘지 않았다. FATAL·ANR 없음.
- **세로 빌드(12절)**: 휴대폰과 같은 세로 화면이 가운데 9:16 으로 뜨고(옆은 검은 띠), 버튼 키 칩이 보이며, 키보드 →/← 로 냥이가 움직였다. 싱글 판 26층까지 정상.
- 시험 판은 운영 서버에 붙어 있어 이 에뮬레이터 계정(이름 wonder)의 싱글 기록 26층이 순위에 올라갔다.
- 콘솔용 스크린샷 후보: `E:\WonderWheel\Games\CatTris\release\play_pc_screens_20261216\` — `pc_1920x1080\`(PC 창 그대로, 16:9) · `portrait_608x1080\`(세로 부분만). 로비·판·결과·뽑기·캐릭터·상점·장비 7장.
- 알게 된 것: 에뮬레이터 창이 초점을 잃으면 판이 일시정지된다(기기 앱과 같은 동작).
