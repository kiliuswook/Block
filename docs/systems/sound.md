# 사운드 (배경음악·효과음)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2027-01-02 웹 BGM 준비 기다리기(QA30, 7절) · 2026-12-17 냥이 목소리 버스 `Voice` 추가 — [voice.md](voice.md) · 2026-12-17 (복귀 때 재생 중인 BGM 은 그대로 — 코드리뷰, 6절) · 2026-12-16 (6절 광고 뒤 소리 되살리기) |
| 게임 버전 | 0.1.0 |
| 코드 | `core/autoload/sfx.gd` (autoload `Sfx`) |
| 음원 | `shared/assets/audio/bgm/*.ogg`, `shared/assets/audio/sfx/*.ogg` |
| 만드는 도구 | `tools/make_bgm_loop.py` (배경음악 루프), `tools/make_sfx.py` (효과음) |
| 테스트 | `res://tests/test_sound.tscn` → `ALL TESTS PASSED` |
| 비교 페이지 | https://claude.ai/artifact/DGkciZLC6ivZLR2zfGFrsK (예전 소리 / 새 소리, 배경음악 후보와 이음새) |

## 1. 동작

- `Sfx.play(이름, pitch, vol_db)` 와 `Sfx.play_bgm("title" | "game")` 로 부르는 방식은 그대로다.
- 시작할 때 `SFX_FILES` 에 있는 이름마다 `shared/assets/audio/sfx/<이름>.ogg` 를 읽어 소리를 정한다. 파일이 없는 이름은 예전 코드 합성음(22,050Hz, `_build_sounds()`)으로 떨어진다.
- 배경음악은 처음 부를 때 `shared/assets/audio/bgm/<트랙>.ogg` 를 읽고 `loop = true` 로 돈다. 파일이 없으면 예전 합성곡(`_render_title_bgm()` / `_render_game_bgm()`).
- 파일 배경음악은 `BGM_FILE_DB` = **-9 dB** 로 깐다(생성곡은 평균 -16 dBFS 로 맞춰 두어 효과음보다 크다). 바꿀 때 0.8초 페이드 인은 예전과 같다.
- 버스(Master / BGM / SFX / Voice)와 음량 설정(`GameState.vol_*`)은 그대로다. `Voice` 버스·`vol_voice`(안 만졌으면 모든 UI 언어에서 켜짐)는 냥이 목소리 몫 — [voice.md](voice.md).
- PC(가로)와 모바일(세로)이 같은 소리를 쓴다(공용 `core/`).

## 2. 배경음악

| 트랙 | 쓰는 곳 | 지금 파일 | 원본 | 반복 구간 |
|---|---|---|---|---|
| `title` | 타이틀·로비(메뉴, 캐릭터, 뽑기) | `bgm/title.ogg` = 후보 A | 힉스필드 ElevenLabs Music v2.5, 90초 | 원본 1.09s ~ 88.36s (87.3초, 144박, 약 99 BPM) |
| `game` | 스테이지·무한의 계단 플레이 중 | `bgm/game.ogg` = 후보 A | 힉스필드 ElevenLabs Music v2.5, 120초 | 원본 30.70s ~ 105.00s (74.3초, 160박, 약 129 BPM) |

후보 B(로비: 토이 피아노·기타 96 BPM / 게임: 칩튠+어쿠스틱 132 BPM)도 같이 만들어 두었다. 원더 선택에 따라 바꾼다.

### 루프 만드는 법 (`tools/make_bgm_loop.py`)

1. 박자를 찾고 박 위치에 직선을 맞춰 정확한 박 격자를 얻는다(생성곡은 박이 고르다).
2. 앞 인트로·끝 페이드를 피해 4마디(16박) 배수 길이의 후보 구간 중, 시작 뒤 두 박과 끝 뒤 두 박의 멜 스펙트럼이 가장 닮은 곳을 고른다(최소 60초).
3. 끝 지점을 ±0.1박 안에서 온셋 곡선이 시작과 가장 잘 겹치는 자리로 미세 조정한다.
4. 맨 앞 한 박은 원본 끝 다음 한 박(페이드 아웃)과 원본 시작 한 박(페이드 인)을 같은 파워로 겹친다 → 끝에서 처음으로 넘어가는 순간이 원본의 이어지는 소리 그대로다.
5. 평균 -16 dBFS 로 맞추고(피크 -0.5 dBFS 넘지 않게) OGG Vorbis q4 44.1kHz 스테레오로 저장.

```
python tools/make_bgm_loop.py <원본.mp3> shared/assets/audio/bgm/game.ogg
```

## 3. 효과음

`tools/make_sfx.py` 가 44.1kHz 모노로 합성해 OGG(q5)로 굽는다. 톤은 지금 UI 스킨(D안 장난감 블록)에 맞춘 **장난감 상자 재료**다: 나무 마림바·실로폰(모드 합성), 글로켄슈필·종, 나무 블록 '톡'(짧은 공명 + 딱 소리), 고무 '뽁', 대역이 움직이는 바람 소리, 짧은 잔향. 이름·길이감·기준 음은 예전 소리를 따라서 코드가 주는 pitch 변화(콤보·여러 줄·낙하 높이)가 그대로 먹는다.

| 묶음 | 이름 |
|---|---|
| 블록·냥이 | lock, impact, harddrop, rotate, clear, combo, crack, break, shove, jump, walljump, puff, dash, land, shutter, death |
| 보상·연출 | gold, **coin**, fever, milestone, record, escape |
| 무한 폭탄 (2026-12-08) | bomb(폭발 1.5초 — 쿵 + 터짐 + 나무 조각 + 잔향), fuse(도화선 째깍, 남은 초마다 높아진다) |
| 버튼·뽑기 | click, error, pause, buy, crank, capsule, reveal |

- **coin 은 새로 생겼다**: 피버 코인 비를 먹을 때(`escape_board.gd`) 코드가 부르지만 예전엔 정의가 없어 소리가 나지 않았다.
- bomb·fuse 는 무한 폭탄([endless_bomb.md](endless_bomb.md))용으로 같은 재료(나무 '톡'·바람·잔향)로 새로 구웠다(효과음 31종).
- 소리 하나를 고치려면 `make_sfx.py` 의 `s_<이름>()` 을 고치고 `python tools/make_sfx.py <이름>` → Godot `--import`.
- 피크(dBFS): 착지·파괴 -2 ~ -4, 보상 -4 ~ -7, 버튼 -9, 회전·풍선 -12.

## 4. 생성 기록 (힉스필드, 2026-12-06)

| 대상 | 모델 | 설정 | 결과 | 크레딧 |
|---|---|---|---|---|
| 배경음악 후보 4곡 | `elevenlabs_music_v2_5` | 연주곡(`force_instrumental`), 로비 90초 ×2, 게임 120초 ×2 | 로비 A·게임 A 채택 | 약 61 |
| 효과음 28종 시험 | `mirelo_text_to_audio` | 1~2초 | **쓰지 않음** — 절반쯤이 거의 무음(-35 ~ -54 dBFS)이거나 대역 전체 잡음이었고, 음이 있는 UI 소리는 엉뚱했다. 그래서 효과음은 3절처럼 직접 합성했다 | 약 7 |

합계 약 68 크레딧(2,110 → 2,042).

- 프롬프트 원문: `리소스/sound_gen/prompts.md`
- 원본: `리소스/sound_gen/bgm_raw/`(생성 mp3), `bgm_loop/`(루프 후보 4개), `raw/`(mirelo 시험분)
- job id: 로비 A `5c1a9d40-6104-4de3-aae5-3a0789f22cc8`, 로비 B `d5b26819-5ea9-459d-8746-6e00cd953618`, 게임 A `2d0088eb-6227-4cfb-b5ec-f843eb6283a6`, 게임 B `f449ee8e-d78a-4dbf-893d-033724e1c53e`

## 5. 남은 것

- 배경음악 A/B 최종 선택(원더 확인 대기). 대전 화면 전용 곡은 없다(대전도 `game`).
- 실제 폰 스피커에서 크기 균형 확인. 너무 크거나 작으면 `BGM_FILE_DB` 와 `make_sfx.py` 의 피크 값을 고친다.

## 6. 광고 뒤 소리 되살리기 (2026-12-16, 아이폰 "보상형 광고 본 뒤 가끔 소리가 꺼짐")

- 게임 코드는 광고 동안 버스를 끄거나 `get_tree().paused` 를 켜거나 BGM 을 멈추지 않는다(확인함). 꺼지는 쪽은 iOS 네이티브다.
- 원인(추정): iOS AdMob SDK 는 기본으로 오디오 세션(AVAudioSession)을 직접 다룬다 — 소리 있는 광고를 틀 때 카테고리를 Ambient/SoloAmbient 로 바꾸고, 끝나면 세션을 끌 수 있다. 게임은 광고 뒤에서 계속 돌고 있어(플러그인 기본값) Godot 의 CoreAudio 출력 장치가 멈춘 채로 다시 켜지지 않는다. 소리 없는 광고에서는 안 생겨 "가끔"이다.
- 고침:
  - `mobile/admob_ads.gd` `start()`: iOS 에서 `MobileAds.set_ios_app_pause_on_background(true)`. Poing 플러그인이 광고가 뜰 때 Godot 를 포커스 아웃(화면·오디오 출력 정지), 닫힐 때 포커스 인(오디오 출력 다시 시작 → 세션도 다시 켜짐)시킨다. 광고 동안 게임 루프는 멈춘다(광고는 로비·결과창에서만 나온다).
  - `Sfx.recover()`: 0.3초(`RECOVER_DELAY`) 뒤 Master·BGM 버스 음소거를 풀고 볼륨을 설정값(`GameState.vol_*`)으로 다시 넣는다. **BGM 은 멈췄거나 일시정지된 채일 때만** 다시 튼다(일시정지면 풀기, 멈췄으면 처음부터 — `bgm_needs_restart()`). 이미 재생 중이면 건드리지 않는다(2026-12-17 코드리뷰: 예전에는 복귀할 때마다 `play(at)` 로 다시 틀어 소리가 한 번 끊기고, 페이드 인 중이면 바로 최대 볼륨이 됐다). 광고가 끝날 때마다(닫힘·표시 실패·보상만 받음 모두, `mobile_platform.show_rewarded()`)와 모바일에서 앱이 다시 앞으로 올 때(`NOTIFICATION_APPLICATION_RESUMED`·`FOCUS_IN`) 부른다.
- 남은 위험: SDK 가 바꾼 카테고리(Ambient/SoloAmbient)는 게임 스크립트로 되돌릴 수 없다. 그 카테고리는 무음 스위치를 따르므로, **무음 모드 아이폰에서 광고 뒤에만 소리가 안 나면** 네이티브에서 `GADMobileAds.sharedInstance.audioVideoManager.audioSessionIsApplicationManaged = YES` 를 켜거나 광고 뒤 카테고리를 PlayAndRecord(프로젝트 설정 `audio/general/ios/session_category=2`)로 되돌리는 작은 iOS 플러그인이 필요하다(지금 Poing 플러그인은 이 설정을 내주지 않는다).
- 테스트: `tests/test_sound.tscn` 이 Master 음소거·BGM 볼륨 틀어짐·BGM 정지 상태에서 `recover()` 로 되돌아오는지 본다. 재생 중인 BGM 은 `recover()` 뒤에도 볼륨·재생 위치가 그대로인지도 본다(2026-12-17).

## 7. 웹 BGM 준비 기다리기 (2027-01-02, QA30 병합)

- 웹 빌드에서 페이지가 `catAudio30` 객체(웹 믹서 디코딩 상태, `done`)를 주면 `Sfx.play_bgm()` 은 엔진 재생을 바로 켜지 않고 40ms 마다 웹 믹서 재생을 다시 시도하며 최대 1.6초 기다린다(`_bank_wait`). 그 안에 웹 믹서가 받으면 웹 재생, 시간이 지나거나 디코딩이 끝났는데도 못 받으면 엔진 재생(`_start_engine_track()`)으로 넘어간다. 그 뒤로도 20초까지 웹 복귀를 시도하는 것은 예전과 같다.
- 지금 본 프로젝트의 웹 셸(`tools/mobile_web/`)은 `catAudio30` 을 만들지 않으므로 이 대기는 꺼져 있고 예전 동작 그대로다. 안드로이드·iOS 앱에서는 웹 갈래 자체가 없다. QA31 웹 믹서 변경(`gen31.py` 의 MIX_NEW)은 웹 셸 쪽 일이라 아직 옮기지 않았다.

