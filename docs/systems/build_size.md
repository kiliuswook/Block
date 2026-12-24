# 빌드 용량 지침·실행 화면 (모바일)

| 항목 | 값 |
|---|---|
| 최종 수정일 | **2026-12-21 (스토어 등록 그림 `store/*` 를 모든 모바일 프리셋에서 뺌 — WebMobile pck 63.0 → 37.6 MB · CrazyGames 웹 프리셋 추가, 첫 다운로드 gzip 약 31.1 MB — 2.3·3.1절, [crazygames.md](crazygames.md))** · **2026-12-20 (장비 사용 방법 영상 32편 앱 5.9 MB → 리플레이 기록 한 파일 0.05 MB, 코드로 다시 그림 — 3.1절, [weapons.md](weapons.md) 9.2절)** · **2026-12-19 (시작 스플래시 원더휠 CI 영상 `shared/assets/video/wonderwheel_*.ogv` 두 개 1.9 MB + 로고 그림 0.1 MB 추가 — 3.1절)** · 2026-12-18 3차 (원더: 냥이 목소리 기능 끔 · 음원 전체를 모든 빌드에서 뺌 — 2.1절, PlayStore pck 81.2 → 64.0 MB)** · 2026-12-18 2차 (냥이 목소리 일본어·중국어 1,200개 +13.2 MB, 모바일 빌드 +7.2 MB → 목소리 모바일 14.9 MB, 줄이는 법 시험 — 2.1절) · 2026-12-18 (냥이 장비 기합 목소리 200개 +1.59 MB, 모바일 빌드 +0.86 MB → 목소리 모바일 7.6 MB — 2.1절) · 2026-12-17 2차 (냥이 목소리 50종 × 한국어·영어 12.5 MB, 모바일 빌드에는 출시 냥이 몫 6.8 MB — 2.1절) · 2026-12-17 (냥이 목소리 약 2.3 MB, 미출시 냥이 목소리도 빌드 제외 — 2.1절) · 2026-12-15 (냥이 2~4단계 통그림 대신 단계 파츠 — [cat_stages.md](cat_stages.md), 출시 냥이 20종 원본 6.5 MB → 1.5 MB, 2차 나머지 30종 12.9 MB → 단계 파츠) · 2026-12-10 (미출시 26종) |
| 게임 버전 | 0.1.0 (Play 코드 5 · iOS 빌드 6 다음 빌드부터 적용) |

앱(안드로이드·iOS)과 모바일 웹(`m/`)의 용량을 관리하는 **지침**이다. 그림·냥이·폴더를 더하거나 빌드를 올리기 전에 2절 점검을 돌린다. 앱을 켤 때 보이는 첫 화면도 여기 적는다. PC(가로·스팀·웹 루트) 프리셋은 바꾸지 않았다.

## 1. 앱을 켤 때 보이는 화면 (엔진 표시 없음)

| 플랫폼 | 보이는 것 | 정하는 곳 |
|---|---|---|
| 안드로이드 | 앱 아이콘(냥이+블록) 시스템 스플래시 → 엔진 바탕색 → 원더휠 로고 | `export_presets.cfg` `launcher_icons/*`, `android/build/res/values/themes.xml`(내보낼 때 자동 생성) |
| iOS | **바탕색만**(#120F24) → 원더휠 로고 | `project.godot` `application/boot_splash/image` |
| 모바일 웹 | 바탕색 + 진행 막대 → 원더휠 로고 | `boot_splash/show_image=false` 라 로딩 그림을 숨긴다 |

- `boot_splash/show_image=false` 는 게임 안의 부트 그림만 끈다. iOS 내보내기는 `boot_splash/image` 가 비어 있으면 **Godot 기본 로고**를 실행 화면(`Launch Screen.storyboard` 의 SplashImage)에 넣는다. 그래서 0.1.0 (6) 까지 iOS 에서 Godot 로고가 보였다.
- 2026-12-07 부터 `boot_splash/image="res://mobile/icons/launch_blank.png"`(8×8 투명 PNG). iOS 실행 화면은 바탕색만 남고, 웹 `index.png` 도 투명이 된다(어차피 숨김). PC 는 `show_image=false` 라 그대로다.
- 확인 방법: iOS 프리셋을 임시 폴더로 내보내 `cattris/Images.xcassets/SplashImage.imageset/splash@2x.png` 가 투명인지 본다.

## 2. 지침 (그림·냥이·폴더를 더할 때, 빌드 전에)

빌드(스토어 업로드·`m/` 배포) 전에 두 점검이 모두 `OK` 여야 한다.

```
python tools/build_excludes.py --check   # 출시 전 냥이가 모바일 빌드에서 빠져 있는가
python tools/image_budget.py --check     # 그림 .import 가 용량 규칙대로인가
```

어긋나면 `--check` 없이 돌려 고치고, `image_budget.py` 로 고쳤으면 Godot `--import` 를 한 번 돌린 뒤 커밋한다.

| 상황 | 할 일 |
|---|---|
| 새 그림(png·jpg)을 넣었다 | `--import` → `python tools/image_budget.py` → 다시 `--import` |
| 냥이를 출시한다(`LATER_CHARS` 에서 뺀다) | `python tools/build_excludes.py` (그 냥이 그림이 빌드에 다시 들어간다) |
| 냥이를 미출시로 돌린다·새 냥이를 미출시로 넣는다 | `LATER_CHARS` 에 넣고 `python tools/build_excludes.py` |
| 게임이 읽지 않는 큰 폴더를 만들었다(원본·시안·녹화) | 모바일 프리셋 4개의 `exclude_filter` 에 추가하거나 폴더에 `.gdignore` |
| 냥이 단계 그림을 새로 넣었다 | 2~4단계 통그림을 두지 말고 단계 파츠로 — `python tools/stage_pack.py --delete` ([cat_stages.md](cat_stages.md)) |
| 영상·음악을 넣었다 | 3절 표의 크기와 비교해 알린다(영상은 지금 압축 규칙이 없다) |

### 2.1 출시 전 냥이는 업로드하지 않는다 (2026-12-07 원더)

- `CustomCat.LATER_CHARS`(지금 26종 — 2026-12-10 3순위 4종이 패키지 냥이로 출시돼 빠졌다) 의 그림 — 완성 렌더 `shared/assets/cats/charNN_*`, 회색 `cats/gray/charNN_*`, 파츠 `cats/parts/charNN/*` — 은 모바일 프리셋(`WebMobile`·`Mobile`·`PlayStore`·`iOS`)의 `exclude_filter` 로 빌드에서 뺀다. 필터 줄은 `tools/build_excludes.py` 가 `LATER_CHARS` 를 읽어 만든다. 손으로 고치지 않는다.
- 게임 쪽은 이미 미출시 냥이를 목록·뽑기·꾸미기 재료·대표 냥이에서 빼므로 그림이 없어도 화면에 나오지 않는다. 그림을 읽는 `CatSprite._load()` 는 파일이 없으면 null 을 돌려준다.
- 업적 보상 냥이(`Achv` 의 `{"cat": …}`)와 대전 냥이(`GameState.BATTLE_CATS`)는 출시 냥이여야 한다. 미출시 냥이를 넣으면 그림 없이 보상이 나간다.
- 데이터(CATS·CHARS·번역)와 원본(`리소스/`)은 그대로 두므로 출시는 `LATER_CHARS` 에서 지우고 스크립트를 돌리는 것으로 끝난다.

- **냥이 목소리**(2026-12-17, [voice.md](voice.md))도 같은 스크립트가 `shared/assets/audio/voice/*/charNN/*` 로 뺀다. 2026-12-17 2차부터 냥이 50종 모두 한국어·영어 두 벌(1,000개, 전체 12.5 MB)이 있고, 모바일 빌드에는 출시 냥이 27종 몫 **6.8 MB**(한국어 3.12 · 영어 3.66)만 들어간다 — 1차(2.3 MB)보다 +4.5 MB. 2026-12-18 장비 기합 2줄(50종 × 한/영 200개, 1.59 MB)을 더해 전체 14.1 MB · 모바일 빌드 **7.6 MB**(+0.86 MB). 미출시 23종 몫 5.7 MB(+기합 0.73 MB)는 출시할 때 `LATER_CHARS` 에서 빼고 `build_excludes.py` 를 다시 돌리면 함께 들어간다.
- **⚠ 2026-12-18 3차 — 목소리 전체 빌드 제외** (원더 "냥이 목소리를 포함한 모든 음성작업은 빌드에 포함되지 않도록 수정해줘. 빌드에 리소스도 들어가지 않도록."): `build_excludes.py` 의 `VOICE_IN_BUILD = False` → 모든 내보내기 설정에 `shared/assets/audio/voice/*`. 게임 스위치 `Voice.ENABLED = false`([voice.md](voice.md) 0절). PlayStore 프리셋 pck 측정 **81,229,768 → 64,041,048 바이트(−17.2 MB, −21%)**. 아래 두 줄은 켰을 때의 기록이다.
- **2026-12-18 2차 — 일본어·중국어 목소리**(50종 × 12줄 × 2 = 1,200개, 13.2 MB): 목소리 전체 27.3 MB, 모바일 빌드 **14.9 MB**(한국어 3.54 · 영어 4.10 · 일본어 3.59 · 중국어 3.63, +7.2 MB). 줄이는 법을 원본 24줄로 견줬다: 지금 모노 24 kHz · Vorbis q0 = 약 24 kbps(이미 낮다). q−1 은 libvorbis 가 오히려 +40% 크게 만들고, 16 kHz q0 은 −15%(모바일 약 −2.2 MB)지만 고음이 잘려 전화 소리처럼 들려 쓰지 않았다. 더 줄이려면 기기 언어가 아닌 목소리 세 벌을 플레이 애셋 팩·내려받기로 미루는 길이 있다(약 −11 MB, 아직 안 함).

### 2.2 그림 용량 규칙 (`tools/image_budget.py`)

| 규칙 | 값 | 까닭 |
|---|---|---|
| 밉맵 | 모든 그림 끔 (`mipmaps/generate=false`) | 2D 선형 필터는 밉맵을 읽지 않는다. 켜 두면 용량만 ~25% 는다 |
| 큰 그림 압축 | 원본 파일 **50 KB 이상**이면 손실 WebP, 품질 **0.9** (`compress/mode=1`, `compress/lossy_quality=0.9`) | 2배 확대로 나란히 봐도 차이가 안 보였다(냥이·뽑기 기계·물감 병·배경, 2026-12-07) |
| 작은 그림 | 무손실 그대로 | 줄어드는 양이 적다 |
| 대상 | `shared/assets`·`mobile/assets`·`mobile/ui`·`mobile/battle`·`core` 의 png·jpg·webp | 앱 아이콘(`mobile/icons`)·`addons/`(원더휠 로고는 밉맵을 실제로 쓴다)는 뺀다 |

- `.import` 설정은 플랫폼마다 나눌 수 없어 PC 빌드에도 같이 적용된다(PC 는 2026-12-01 배포본에 멈춰 있어 다시 내보낼 때만 영향).
- 화질이 문제 되는 그림이 생기면 스크립트에 예외 목록을 만들고 여기 적는다.

### 2.3 게임이 읽지 않는 폴더는 빌드에서 뺀다

- 모바일 프리셋 `exclude_filter`: `리소스/*`(컨셉 시트·UI 시안 원본, 약 8.3 MB), `docs/*`, 테스트·스팀·웹RTC 등. 안드로이드·iOS 는 광고 플러그인 예제·문서(`addons/admob/assets/*`, `gdscript/sample/*`, `csharp/*`, `docs/*`, `skills/*`, 약 4 MB)도 뺀다.
- 코드가 `res://리소스/…` 나 `res://docs/…` 를 읽게 되면 이 필터를 먼저 고쳐야 한다.
- 2026-12-21: `store/*`(스토어 등록 그림·문구, 게임이 읽지 않음)를 `WebMobile`·`Mobile`·`PlayStore`·`iOS`·`CrazyGames` 에서 뺀다. `tools/build_excludes.py` 의 `FIXED` 표가 필터 끝에 붙인다(손으로 지우면 다음 실행 때 되돌아온다).
- `CrazyGames` 프리셋은 영상·앱 아이콘·iOS 파일·안 쓰는 UI 스킨(`ui/toy`·`ui/jelly`)도 뺀다 — 목록과 이유는 [crazygames.md](crazygames.md) 1.1절.

## 3. 용량 (2026-12-07 측정)

| 빌드 | 전 | 후 | 비고 |
|---|---|---|---|
| 모바일 웹 `index.pck` | 70.9 MB | 51.3 MB(1차) → **30.4 MB**(2차) | 여기에 `index.wasm` 37.7 MB(엔진)가 따로 있다 |
| iOS `cattris.pck` | 106.6 MB (12-05 빌드) | 54.1 MB(1차) | 2차는 웹과 같은 파일이 빠지므로 약 21 MB 더 준다(재측정 전) |
| 안드로이드 APK 안 게임 파일(`assets/`) | 70.2 MB | **48.5 MB** | 압축 크기 |
| 안드로이드 APK 전체(두 CPU 묶음) | 246 MB | 224 MB | 엔진 `.so` 가 arm64·x86_64 각 75 MB(압축 안 함). 플레이 스토어는 폰에 맞는 하나만 내려준다 |

2차 후 게임 파일 구성(모바일 웹 pck 30.2 MB): 영상 7.9 MB · 글꼴 5.4 MB · ICU 데이터 4.8 MB · 배경음악 2.7 MB · UI 그림 3.7 MB · 냥이 그림 2.4 MB(회색 1.3 포함) · 스크립트 0.8 MB. 이제 그림보다 영상·글꼴이 크다.

### 3.1 줄여 온 기록

- 1차(2026-12-07): **밉맵 끔** — `shared/assets/cats/**`(냥이 완성 렌더·회색·파츠)와 `shared/assets/ui/`(캡슐·물감 병·로고 조각·뽑기 기계) 753장의 `.import` 를 `mipmaps/generate=false` 로. 2D 기본 텍스처 필터(선형)는 밉맵을 읽지 않아 켜 둔 밉맵은 용량만 차지했다. 끄기 전후로 `tests/char_select_shots.tscn` 을 찍어 비교했고, 가로 화면의 냥이 그림은 픽셀까지 같았다(움직이는 배경 무늬만 다름).
   - 남겨 둔 것: `addons/wonderwheel_splash/textures/*`(원더휠 로고는 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` 로 실제로 밉맵을 쓴다).
   - 지금은 `tools/image_budget.py` 가 이 규칙을 맞춘다(2.2절).
- 1차: **게임이 읽지 않는 폴더를 빌드에서 뺌**(2.3절) — 모바일 프리셋(`WebMobile`·`Mobile`·`PlayStore`·`iOS`)의 `exclude_filter` 에 `리소스/*`(컨셉 시트·UI 시안 원본, 약 8.3 MB), `docs/*` 추가. 안드로이드·iOS 는 광고 플러그인의 예제·문서도 뺀다: `addons/admob/assets/*`, `addons/admob/gdscript/sample/*`, `addons/admob/csharp/*`, `addons/admob/docs/*`, `addons/admob/skills/*`(약 4 MB, 예제 음악·중국어 글꼴 포함. 광고 모의 화면은 에디터에서만 쓴다).
   - 코드가 `res://리소스/…` 나 `res://docs/…` 를 읽게 되면 이 필터를 먼저 고쳐야 한다.
- 2차(2026-12-07): 출시 전 냥이 30종 그림을 모바일 빌드에서 뺌(2.1절, 51.3 → 39.1 MB) · 50 KB 넘는 그림 315장을 손실 WebP 0.9 로(2.2절, 39.1 → 30.4 MB).

- 2026-12-19 (늘어남): 시작 스플래시를 '내 아이의 MBTI' 앱과 같은 원더휠 CI 영상으로 — `wonderwheel_portrait.ogv` 0.89 MB(720×1280) 하나와 `wonderwheel_logo.png` 0.1 MB(약 +1.0 MB, 태블릿 영상은 빼고 폰 영상 하나로 씀). 대신 예전 스플래시 애드온 `addons/wonderwheel_splash/`(2.7 MB, 효과음 포함)는 모든 내보내기에서 제외해 전체로는 약 1.7 MB 줄어든다.

- 2026-12-20 (줄어듦): 장비 정보 팝업의 사용 방법 **영상 32편**(`shared/assets/ui/clips/wpn_clip_<id>_<단계>.webp`, 원본 4.2 MB · Godot 가 화질 0.9 로 다시 압축해 앱에는 **5.9 MB**)을 지우고 **리플레이 기록 한 파일** `wpn_clips.res`(49 KB)로 바꿨다 — 팝업 안 작은 판이 게임 그리기 코드로 다시 그린다([weapons.md](weapons.md) 9.2절). 약 **−5.8 MB**. 비교한 다른 방법: 같은 영상을 WebP 화질만 낮추기(약 3.0 MB, 흐려짐) · Theora/VP9 영상(2.3~2.5 MB, 영상 재생기 필요).

- 2026-12-21 (줄어듦): `store/*` 를 모바일 프리셋에서 뺐다 — 모바일 웹 `index.pck` 62,985,820 → 37,554,848 바이트(약 −25.4 MB, gzip 58.96 → 33.61 MB). 같은 날 만든 CrazyGames 판은 영상·아이콘 등까지 빼 25,160,592 바이트(gzip 21.62 MB) + 엔진 wasm gzip 9.44 MB = 첫 다운로드 약 31.1 MB([crazygames.md](crazygames.md) 4절).

### 3.2 더 줄일 수 있는 것 (원더 결정 대기)

| 방법 | 예상 절감 | 손해 |
|---|---|---|
| ~~인트로 영상(8.8 MB) 다시 인코딩~~ — 2026-12-24 인트로를 끄고 모바일·웹 빌드에서 뺐다(`build_excludes.py` `INTRO`) | 2~3 MB(900×1600 0.25 면 1.1 MB) | 영상 화질 |
| 쓰지 않는 엔진 기능(3D 등)을 뺀 엔진 직접 빌드 | 엔진 `.so`·`wasm` 30~40% | 빌드 준비 시간이 큼 |
