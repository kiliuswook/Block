# PC용 Google Play Games 대응

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-06 |
| 게임 버전 | 0.1.0 (3) — 2026-12-06 공개 테스트 출시(검토 중) |
| 상태 | 빌드 대응 끝(x86-64·터치스크린 선택·PC 감지) + **PC 에서는 가로 1920×1080 화면**(2026-12-06, 9절) + 시안대로 왼쪽 세로 탭 레일(10절). 콘솔 고급 설정 > 폼 팩터에 Google Play Games on PC 활성(모바일 트랙 공유, 2026-12-06 확인). PC 스크린샷·동영상(선택)은 남음 |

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

- **마우스**: 구글이 왼쪽 클릭을 터치로 바꿔 준다. 세로 화면의 패드·버튼·손짓은 이미 마우스 왼쪽 버튼을 손가락 하나로 받는다([touch_gesture.md](touch_gesture.md)).
- **키보드**: 판 안의 동작은 플랫폼과 상관없이 입력 맵 액션으로 읽는다(`board.gd`·`player.gd`). 기본 키는 `project.godot` 입력 맵 그대로다.

| 동작 | 키 |
|---|---|
| 좌우 이동 | ← → |
| 점프 | ↑, Space |
| 회전 (시계 / 반시계) | X / Z |
| 바로 내리기(턴 규칙 블록 차례) · 빨리 내리기(냥이 차례) | ↓ |
| 일시정지 / 다시 / 타이틀로 | P / R / Esc (판 안에서 Esc 는 바로 타이틀로 나간다) |

- **Esc**: 로비에서는 안드로이드 뒤로 버튼과 같다(플레이 탭 → 종료 확인).
- PC 가로 판 왼쪽 아래(대전은 오른쪽 아래)에 실제 키로 그린 **조작 안내 카드**가 뜬다(`main.gd._draw_key_hint()` — 턴·간편 규칙이면 이동·회전·점프·바로 내리기·일시정지 다섯 줄). Input SDK 는 아직 없다(optimized 때).
- 가로에서는 터치 덱·패드·버튼을 모두 끄고 오른쪽 위 ⏸ 하나만 남긴다(`main.gd._layout_touch_land()`). 마우스로 ⏸ 를 누르거나 P 키.

## 4. PC 감지

`Platform.is_play_pc()` (`platform/platform.gd`) — 안드로이드 `PackageManager.hasSystemFeature("com.google.android.play.feature.HPE_EXPERIENCE")` 로 판단한다(구글 공식 방법). Godot 의 `AndroidRuntime` 싱글톤으로 액티비티를 받아 부른다. 처음 한 번만 묻고 기억한다. 시작 로그에 `[Platform] mobile (Play PC)` 로 찍힌다. 참이면 `ScreenFit.landscape = true` 로 두고 화면을 가로로 돌린다(9절). 데스크톱에서 흉내 내려면 `-- --mobile --play-pc`(`_forced("--play-pc")`, 창 1280×720).

## 5. 확인

- 2026-12-06: `Mobile` 프리셋 서명 APK 를 x86_64 에뮬레이터(`nyam_voice`, API 34)에 깔았다. `primaryCpuAbi=x86_64` 로 번역 없이 돌고, 타이틀까지 오류 없이 떴다.
- PC 용 Google Play Games 개발자 에뮬레이터(Hyper-V 필요)로는 아직 돌려 보지 않았다.

## 6. 크기

x86_64 를 더하면 AAB 가 약 135MB → 164MB 로 커진다. 플레이는 기기 CPU 에 맞는 몫만 내려보내므로 휴대전화 다운로드 크기는 그대로다. 테스트용 단일 APK 는 278MB.

## 7. 남은 일 (원더 손이 필요한 것은 [my_tasks.md](../my_tasks.md))

1. 코드 3 AAB 를 올릴 때 이 대응이 함께 나간다.
2. 플레이 콘솔 > 테스트 및 출시 > 고급 설정 > 폼 팩터 > **PC용 Google Play Games** 추가(트랙은 휴대전화와 같은 트랙을 쓴다). PC 스크린샷 등록.
3. 등록 뒤에는 untested 로 PC 검색에 나온다. playable 검토는 구글 문의 양식(request_updated_label)으로 요청한다. 검토 기준: 20분 이상 비정상 종료 없음, 저사양 PC(4코어·내장 그래픽)에서 30fps.
4. (optimized 를 원하면) Input SDK, 16:9 가로 지원, 60Hz, PC·안드로이드·iOS 세이브 연동(Supabase 로 이미 있음).

## 9. PC 가로 화면 (2026-12-06)

PC 에서만 켜지는 갈래이고, 휴대전화 세로와 스팀·웹 가로는 하나도 바뀌지 않는다. 스위치는 `ScreenFit.landscape`(`core/scripts/screen_fit.gd`) 하나다 — `Platform` 이 PC 를 감지하면 켠다.

- **화면 기준**: `ScreenFit.LAND_BASE` = 1920×1080, 늘이기는 `expand`(넓은 모니터는 옆이 넓어진다). 안드로이드에서는 `DisplayServer.screen_set_orientation(SCREEN_SENSOR_LANDSCAPE)`.
- **로비** (`mobile/ui/title_mobile.gd`): 휴대전화와 같은 5탭 로비(상점·캐릭터·플레이·대전·뽑기)를 가로로 편다. `_lobby`·`_portrait()` 가 가로 PC 에서도 참이고, 넓은 화면 배치는 `_wide()` 갈래다.
  - 플레이 탭: 냥이는 왼쪽 절반 가운데(`_cat_size` 최대 420), 모드 카드 두 장은 오른쪽 절반(폭 `min(화면 폭/2 − 60, 920)`, 세로 가운데).
  - 캐릭터 탭: 가로 본문에 맞춘 상세 칸(`title.gd._char_detail_layout()` 의 가로 PC 갈래 — 단계 칸 높이 118, 버튼 62, 미리보기 옆에 이름·소개). 격자는 오른쪽.
  - 뽑기: 가로 배율에서 아래 탭 바만큼 높이를 뺀다. 상점: 배율 `_k` 를 1 이하로.
  - 대전 탭 (`mobile/battle/battle_lobby.gd`): 두 열 — 왼쪽 냥이·트로피 카드 + `대전 시작`, 오른쪽 규칙 설명 + 등급 줄(`WIDE_GAP` 80).
  - 유저 HUD 는 가로 PC 에서도 휴대전화처럼 지갑·톱니를 위 오른쪽에 띄운다(`user_hud.gd`).
- **설정** (`settings_panel.gd`): 해상도 줄은 숨기고(창은 구글이 관리), 계정 줄은 휴대전화처럼 보인다(규칙 줄은 2026-12-09 휴대폰과 함께 없앰). 조작 방식(터치) 줄은 숨긴다. 한 열이면 화면 아래로 넘쳐서 **두 열**로 편다 — 왼쪽 언어·음량·진동·규칙, 오른쪽 컨트롤러·키보드·계정·게임 초기화(`_main_rows` 의 `col2`).
- **인게임** (`core/scripts/main.gd`): 규칙은 휴대전화와 같다 — `board.turn`·`simple`·`no_float`·`clear_floors` 를 세로 또는 `ScreenFit.landscape` 일 때 켠다. 화면은 스팀 가로 배치(가운데 우물 + 오른쪽 계기판 카드 + 왼쪽 위 Lv 카드)를 그대로 쓰고, 터치 덱은 끈다.
- **대전 판** (`mobile/battle/battle_main.gd`, `_wide()`): 내 우물은 왼쪽(`WIDE_WELL_X` 110, 배율은 보드의 가로 규칙 `_fit_zoom()`), 받을 방해 줄 막대는 그 왼쪽. 오른쪽 위에 위 바(⏸·NEXT·남은 시간·층수·생존), 그 아래 상대 셋을 **나란히**, 오른쪽 아래 조작 안내 카드(`WIDE_HINT_H` 152). 3·2·1 과 연결 중 글은 내 우물 가운데에 뜬다(`battle_hud.gd` 의 `focus`). Lv 카드는 대전에서 숨긴다.
- **보류**: 나만의 냥이 탭은 출시에서 숨겨져 있어(`GameState.MYCAT_HIDDEN`) 가로 배치를 손대지 않았다. DEV 버튼(디버그 빌드 전용)은 가로 카드와 겹칠 수 있다.
- **확인**: `res://tests/mobile_shots.tscn -- --mobile --play-pc --sizes=1920x1080`(로비·설정·판), `res://tests/battle_shots.tscn` 같은 인자(대전). 세로(`--sizes=1080x1920`, `--play-pc` 없이)가 그대로인지도 같이 본다. 회귀 `test_battle`·`test_turn`·`test_flow`·`test_touch` 통과(`test_simple` 의 세로 블록 대기 자리 2건은 이 작업 전부터 실패).

## 10. 가로 시안 적용 — 왼쪽 탭 레일 (2026-12-06)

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
