# 빌드 용량·실행 화면 (모바일)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-07 |
| 게임 버전 | 0.1.0 (Play 코드 5 · iOS 빌드 6 다음 빌드부터 적용) |

앱(안드로이드·iOS)과 모바일 웹(`m/`)의 용량을 무엇이 차지하는지, 화질을 건드리지 않고 줄인 방법, 앱을 켤 때 보이는 첫 화면을 적는다. PC(가로·스팀·웹 루트) 프리셋은 바꾸지 않았다.

## 1. 앱을 켤 때 보이는 화면 (엔진 표시 없음)

| 플랫폼 | 보이는 것 | 정하는 곳 |
|---|---|---|
| 안드로이드 | 앱 아이콘(냥이+블록) 시스템 스플래시 → 엔진 바탕색 → 원더휠 로고 | `export_presets.cfg` `launcher_icons/*`, `android/build/res/values/themes.xml`(내보낼 때 자동 생성) |
| iOS | **바탕색만**(#120F24) → 원더휠 로고 | `project.godot` `application/boot_splash/image` |
| 모바일 웹 | 바탕색 + 진행 막대 → 원더휠 로고 | `boot_splash/show_image=false` 라 로딩 그림을 숨긴다 |

- `boot_splash/show_image=false` 는 게임 안의 부트 그림만 끈다. iOS 내보내기는 `boot_splash/image` 가 비어 있으면 **Godot 기본 로고**를 실행 화면(`Launch Screen.storyboard` 의 SplashImage)에 넣는다. 그래서 0.1.0 (6) 까지 iOS 에서 Godot 로고가 보였다.
- 2026-12-07 부터 `boot_splash/image="res://mobile/icons/launch_blank.png"`(8×8 투명 PNG). iOS 실행 화면은 바탕색만 남고, 웹 `index.png` 도 투명이 된다(어차피 숨김). PC 는 `show_image=false` 라 그대로다.
- 확인 방법: iOS 프리셋을 임시 폴더로 내보내 `cattris/Images.xcassets/SplashImage.imageset/splash@2x.png` 가 투명인지 본다.

## 2. 용량 (2026-12-07 측정)

| 빌드 | 전 | 후 | 비고 |
|---|---|---|---|
| 모바일 웹 `index.pck` | 70.9 MB | **51.3 MB** | 여기에 `index.wasm` 37.7 MB(엔진)가 따로 있다 |
| iOS `cattris.pck` | 106.6 MB (12-05 빌드) | **54.1 MB** | |
| 안드로이드 APK 안 게임 파일(`assets/`) | 70.2 MB | **48.5 MB** | 압축 크기 |
| 안드로이드 APK 전체(두 CPU 묶음) | 246 MB | 224 MB | 엔진 `.so` 가 arm64·x86_64 각 75 MB(압축 안 함). 플레이 스토어는 폰에 맞는 하나만 내려준다 |

후 빌드의 게임 파일 구성(iOS pck 기준): 냥이 그림 11.3 MB · 회색(잠금) 냥이 6.1 MB · 영상 7.9 MB · UI 그림 9 MB · 글꼴 5.4 MB · ICU 데이터 4.8 MB · 배경음악 2.7 MB.

### 2.1 줄인 방법 (화질·음질 변화 없음)

1. **밉맵 끔** — `shared/assets/cats/**`(냥이 완성 렌더·회색·파츠)와 `shared/assets/ui/`(캡슐·물감 병·로고 조각·뽑기 기계) 753장의 `.import` 를 `mipmaps/generate=false` 로. 2D 기본 텍스처 필터(선형)는 밉맵을 읽지 않아 켜 둔 밉맵은 용량만 차지했다. 끄기 전후로 `tests/char_select_shots.tscn` 을 찍어 비교했고, 가로 화면의 냥이 그림은 픽셀까지 같았다(움직이는 배경 무늬만 다름).
   - 남겨 둔 것: `shared/assets/ui/tier_1~5.png`(대전 등급), `addons/wonderwheel_splash/textures/*`(원더휠 로고는 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` 로 실제로 밉맵을 쓴다).
   - 새 냥이 그림을 뽑은 뒤 `--import` 하면 `.import` 가 `mipmaps/generate=false` 인지 확인한다.
2. **게임이 읽지 않는 폴더를 빌드에서 뺌** — 모바일 프리셋(`WebMobile`·`Mobile`·`PlayStore`·`iOS`)의 `exclude_filter` 에 `리소스/*`(컨셉 시트·UI 시안 원본, 약 8.3 MB), `docs/*` 추가. 안드로이드·iOS 는 광고 플러그인의 예제·문서도 뺀다: `addons/admob/assets/*`, `addons/admob/gdscript/sample/*`, `addons/admob/csharp/*`, `addons/admob/docs/*`, `addons/admob/skills/*`(약 4 MB, 예제 음악·중국어 글꼴 포함. 광고 모의 화면은 에디터에서만 쓴다).
   - 코드가 `res://리소스/…` 나 `res://docs/…` 를 읽게 되면 이 필터를 먼저 고쳐야 한다.

### 2.2 더 줄일 수 있는 것 (원더 결정 대기)

| 방법 | 예상 절감 | 손해 |
|---|---|---|
| 아직 출시하지 않은 냥이 30종(`CustomCat.LATER_CHARS`) 그림을 빌드에서 빼고 업데이트 때 넣기 | 냥이 그림의 약 60% | 업데이트마다 필터를 고쳐야 함, 다른 유저 대표 냥이가 미출시 냥이면 코드 그림으로 보임 |
| 큰 그림(배경·뽑기 기계·냥이)을 손실 WebP(품질 90 안팎)로 | 그림 용량의 절반 안팎 | 미세한 화질 저하 |
| 인트로 영상(6.5 MB) 다시 인코딩 | 2~3 MB | 영상 화질 |
| 쓰지 않는 엔진 기능(3D 등)을 뺀 엔진 직접 빌드 | 엔진 `.so`·`wasm` 30~40% | 빌드 준비 시간이 큼 |
