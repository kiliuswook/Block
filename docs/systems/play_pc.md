# PC용 Google Play Games 대응

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-06 |
| 게임 버전 | 0.1.0 (다음 업로드 코드 3부터 적용) |
| 상태 | 빌드 대응 끝(x86-64·터치스크린 선택·PC 감지). 플레이 콘솔에서 PC 폼 팩터 켜기·PC 스크린샷은 남음 |

원더 요청(2026-12-06): "구글플레이 pc버전 준비", "Pc작업 진행해줘". 스팀·웹 PC 판이 아니라 **구글 플레이에 올린 안드로이드 앱(`com.wonderwheel.cattris`)을 윈도우 PC 의 Google Play Games 에서 받게 하는 작업**이다. 같은 AAB 하나로 휴대전화와 PC 에 함께 나간다. 화면은 모바일 세로 그대로다.

## 1. 구글 요건과 지금 상태

기준: developer.android.com/games/playgames 의 pc-compatibility · start · input · graphics · checklist (2026-12-06 읽음).

등급은 셋이다. **untested**(검토 없음, 텍스트 검색에만 나옴) → **playable**(구글 검토 통과) → **optimized**(최적화 배지). 첫 목표는 playable 이다.

| 요건 | 구글 기준 | 캣트리스 |
|---|---|---|
| CPU | ARM 만 있어도 번역해서 돌지만 x86-64 권장 | **arm64 + x86_64 둘 다** 넣음(프리셋 `Mobile`·`PlayStore` 의 `architectures/x86_64=true`). 엔진·대전 webrtc 모두 x86_64 판이 들어간다 |
| 화면 | 세로 게임은 9:16 만 맞추면 됨, 전체 화면이면 좌우 검은 띠 | 세로 고정 그대로(`handheld/orientation=1`). 창 크기 조절은 구글이 비율을 지켜 처리 |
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
| 빨리 내리기 | ↓ |
| 하드 드롭 | Space (`hard_drop` 액션, 점프와 같은 키) |
| 일시정지 / 다시 / 타이틀로 | P / R / Esc (판 안에서 Esc 는 바로 타이틀로 나간다) |

- **Esc**: 로비에서는 안드로이드 뒤로 버튼과 같다(플레이 탭 → 종료 확인).
- 키 안내 화면은 아직 없다. optimized 를 노릴 때 Input SDK 와 함께 넣는다.

## 4. PC 감지

`Platform.is_play_pc()` (`platform/platform.gd`) — 안드로이드 `PackageManager.hasSystemFeature("com.google.android.play.feature.HPE_EXPERIENCE")` 로 판단한다(구글 공식 방법). Godot 의 `AndroidRuntime` 싱글톤으로 액티비티를 받아 부른다. 처음 한 번만 묻고 기억한다. 시작 로그에 `[Platform] mobile (Play PC)` 로 찍힌다. 지금은 로그에만 쓰고 화면은 바꾸지 않는다.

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
