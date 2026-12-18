# 음성 채팅 (냥이 서바이벌 판)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-18 (원더 "모든 음성작업은 빌드에 포함되지 않도록": 남아 있던 마이크 설정까지 뺌 — iOS 마이크 문구 빈칸, `project.godot` `[audio]` 마이크 입력·Play and Record 세션 제거, 0절) · 2026-12-15 (원더 "음성대화 잠시 막아줘" — 정식 출시에서 꺼 둠, 0절) · 2026-12-14 (원더 "인게임 플레이중 유저들끼리 음성대화 가능하도록 해줘" — 처음 만듦) |
| 게임 버전 | 1.0.0 |
| 적용 | 모바일(세로) 냥이 서바이벌 온라인 판(`mobile/coop/`). 대전은 로비에서 빠져 있어 넣지 않았다. PC 보류 |
| 상태 | 구현·시험 끝, 로컬 커밋(푸시·배포·스토어 빌드 전). ⚠ 표시는 원더가 아직 정하지 않은 제안값 |

## 0. ⚠ 지금은 꺼 둠 (2026-12-15, 정식 출시 1.0.0)

원더 "음성대화 잠시 막아줘". 신고·차단 기능 없이 모르는 사람끼리 음성이 열리면 스토어 심사(구글 UGC 정책·애플 1.2)와 등급(IARC '사용자 상호작용')에 걸리기 쉬워서, 정식 출시 빌드에서는 기능을 통째로 끈다. 코드는 그대로 두었다.

- 스위치: `GameState.VOICE_FEATURE := false` · 판정 `GameState.voice_feature()`(시험용으로 켜려면 실행 인자 `--voice-on`).
- 꺼져 있으면: 서바이벌 온라인 판이 음성 노드를 만들지 않는다(`coop_online.gd` — 마이크 버튼·말하는 중 표시·음소거·받기 모두 없음, 음성 묶음 "vo" 를 보내지도 받지도 않는다). 설정의 `음성 채팅` 줄도 숨는다(`settings_panel.gd`).
- 안드로이드 `RECORD_AUDIO` 권한을 뺐다(Mobile·PlayStore 프리셋 `permissions/record_audio=false`).
- **2026-12-18 (원더 "모든 음성작업은 빌드에 포함되지 않도록")**: 남아 있던 마이크 설정도 뺐다 — iOS 프리셋 `privacy/microphone_usage_description=""`(Info.plist 마이크 문구 빈칸), `project.godot` 의 `[audio]` 묶음(`driver/enable_input=true` · `general/ios/session_category=2` Play and Record · `mix_with_others=true`)을 지워 엔진 기본값(마이크 입력 끔 · iOS 세션 Ambient)으로 돌렸다. ⚠ iOS 는 이제 기기 무음 스위치를 따르고, 소리가 수화부로 갈 일이 없다. `--voice-on` 시험은 시험음 길이라 그대로 통과한다(실제 마이크는 열리지 않는다). 확인 `res://tests/test_cat_voice.tscn`.
- 스토어 신고: 데이터 보안(오디오 수집 없음)·등급(음성 대화 없음)·설명 글에서 음성 이야기를 뺐다.
- **다시 켤 때**: 스위치를 `true` 로, 프리셋 권한을 `true` 로, iOS 마이크 문구와 `project.godot` `[audio]` 세 줄(4절 표)을 되돌리고, 신고·차단(아래 5절)과 스토어 신고(데이터 보안 '오디오', 등급 '사용자 상호작용', 애플 연령 등급 messagingAndChat)를 함께 고친다.

## 1. 동작

- **어디서**: 사람이 둘 이상 이어진 서바이벌 판 안에서만. 혼자 판·싱글 무한모드·AI 만 있는 판에는 음성 노드를 만들지 않는다. 대기룸(6.6절)은 판이 시작돼야 WebRTC 가 이어지므로 **대기룸 음성은 없다**(아래 5절 남은 일).
- **기본값** ⚠: 듣기 켬 · 마이크 끔. 마이크 버튼(⏸ 아래 둥근 버튼)을 눌러야 마이크를 연다. 처음 켤 때 `마이크 켜짐 · 이어폰을 쓰면 울림이 줄어요` 알림.
- **말할 때만 보낸다**: 소리 세기 감지(바닥 소음의 3배 · 최소 0.012)를 넘는 동안 + 말이 멎은 뒤 0.35초. 말머리가 잘리지 않게 직전 묶음 하나를 같이 보낸다.
- **말하는 사람 표시**: 팀 줄(아래 냥이 칸) 오른쪽 위에 스피커 그림 — 말하는 중이면 진하게 출렁이고, 아니면 옅게. 내 칸은 마이크를 켰을 때 마이크 그림. 마이크 버튼은 내가 말하는 동안 초록 테가 출렁인다.
- **음소거** ⚠: 팀 줄에서 사람 칸의 스피커 그림(누르는 자리 72px)을 누르면 그 사람 소리만 내 기기에서 끈다(빨간 X 스피커). 다시 누르면 켠다. 알림 `{name} 님 소리를 껐어요` / `켰어요`. 판이 끝나면 풀린다.
- **AI 는 말하지 않는다**: AI 칸에는 스피커 그림이 없다.
- **탈락 뒤 관전**: 계속 듣는다. 마이크 버튼은 탈락·판 끝에서 숨기고 마이크도 닫는다(판을 떠날 때 `shut()`).
- **설정 `음성 채팅` [켜기|끄기]** ⚠ 기본 켜기(설정 > 소리, `GameState.voice_chat`, save.json `voice_chat`): 끄면 듣지도 말하지도 않고 마이크 버튼도 없다.
- **신고 버튼**: 넣지 않았다 ⚠ — 음성은 서버를 거치지 않아 남는 기록이 없다. 필요하면 Supabase 신고 표 + 프로필 팝업 버튼으로 따로 만든다.

## 2. 전송 — 따로 서버 없음

- 판의 WebRTC 그물(`mobile/battle/battle_net.gd`, 최대 4명 서로 직접, 막히면 Cloudflare TURN)에 메시지 `{"k":"vo","q":번호,"a":바이트}` 를 **잃어도 되는 길**(UNRELIABLE_ORDERED)로 보낸다. 늦은 말은 버린다.
- 옛 빌드는 모르는 `k` 를 무시하므로 규칙 버전(PROTO)을 올리지 않았다.
- 판에서 빠진 자리(`_gone`)의 소리는 받지 않는다.

## 3. 코덱 — 외부 플러그인 없이 (`mobile/coop/voice_codec.gd`)

| 항목 | 값 |
|---|---|
| 줄이기 | 마이크 표본율(보통 44.1·48 kHz) → 16 kHz 모노, 상자 평균 |
| 한 묶음 | 40 ms = 640 샘플 |
| 누르기 | IMA ADPCM 4비트, 묶음마다 새로 시작(잃어도 다음 묶음 멀쩡) — 머리 3바이트(첫 샘플·시작 단계) + 320바이트 = 323바이트 |
| 시작 단계 | 앞 16샘플의 기울기에 맞춘다 — 440 Hz 시험음 SNR 37 dB (0 에서 시작하면 20 dB) |
| 보내기 전 | 1.6배 키움(넘치면 자름) |
| 받기 | 사람마다 재생기 하나(AudioStreamGenerator 16 kHz, 버퍼 0.6초). 비었다 다시 오면 0.08초 조용한 몫을 앞에 깔고, 0.40초 넘게 밀리면 버린다. 번호가 거꾸로 온 묶음은 버린다 |
| 메아리 막기 | 남의 말이 나오는 동안 + 0.25초는 감지 문턱 3배(스피커 소리가 마이크로 다시 들어가는 것을 줄임). 기기 메아리 제거(AEC)는 Godot 에 없어 이어폰을 권한다 |

### 대역폭 (4명 그물, TURN 포함)

- 묶음 하나 ≈ 323 + Variant 포장·SCTP·DTLS·UDP/IP ≈ 440바이트, 초당 25개 → **연결 하나 ≈ 88 kbps**.
- 내가 말하면 3명에게 따로 → **올림 ≈ 264 kbps**. 셋이 한꺼번에 말하면 **받음 ≈ 264 kbps**. 말할 때만 보내므로 평균은 훨씬 적다. 휴대폰 망·TURN 모두 여유 있는 값.
- Opus(GDExtension `twovoip` 등)를 쓰면 16~24 kbps 로 1/3~1/4 이 되고 음질도 낫다. 외부 플러그인 내려받기·플랫폼별 바이너리(안드로이드·iOS·웹)가 필요해 넣지 않았다 — 데이터 요금이 문제되면 원더 결정 뒤 바꾼다.

## 4. 마이크·권한

| 플랫폼 | 설정 |
|---|---|
| 공통 | `project.godot` `[audio] driver/enable_input=true` |
| 안드로이드 | 내보내기 `permissions/record_audio=true`(Mobile·PlayStore 프리셋). Godot 는 시작할 때 권한을 묻지 않고, **마이크 버튼을 처음 켤 때** 엔진이 RECORD_AUDIO 를 묻는다 → 답이 오면 다시 연다(`_on_permission`) |
| iOS | `privacy/microphone_usage_description` = "같은 판 냥이들과 음성으로 대화하려면 마이크가 필요해요. 마이크 버튼을 켰을 때만 씁니다." · 오디오 세션 `general/ios/session_category=2`(Play and Record) + `mix_with_others=true`. ⚠ Play and Record 는 무음 스위치를 따르지 않고, 소리가 수화부로 갈 수 있다 — 실기기 확인 필요 |
| 웹(m/) | 브라우저가 마이크 허락을 묻는다(https 필요 — github.io 는 됨) |
| 실패 | 4초 동안 마이크 소리 조각이 하나도 안 오면(거절·마이크 없음) 버튼을 끄고 `마이크를 쓸 수 없어요 · 권한을 확인해 주세요` |

- 스토어: 플레이 콘솔 **데이터 보안**에 "오디오 — 음성 녹음" 수집 여부를 고쳐야 한다(서버에 저장하지 않고 상대 기기로 실시간 전송만). 권한이 바뀌어 **새 AAB·IPA** 가 있어야 기기에서 동작한다.

## 5. 남은 일 · 한계

- 대기룸 음성: 대기룸은 Supabase 폴링이라 WebRTC 가 없다. 넣으려면 대기룸에서 그물을 먼저 잇는 작업이 필요하다.
- 실기기(안드로이드·iOS) 마이크·권한·스피커 경로 확인은 아직 — PC 헤드리스 시험음으로만 확인했다.
- 신고·차단(계정 단위) 없음 — 음소거는 그 판, 그 기기에서만.

## 6. 파일

- `mobile/coop/voice_codec.gd` 코덱 · `voice_chat.gd` 말하기·듣기 노드 · `voice_button.gd` 마이크 버튼
- `mobile/coop/coop_online.gd` 음성 노드 만들기·`vo` 받기 · `coop_hud.gd` 팀 줄 그림·음소거 누르기 · `coop_main.gd` 마이크 버튼 자리·알림
- `core/autoload/game_state.gd` `voice_chat` · `core/scripts/settings_panel.gd` 설정 줄 · `shared/locale/ui.csv` `SET_VOICE_*`·`VOICE_*`
- `project.godot` `[audio]` · `export_presets.cfg` 권한

## 7. 그림 기록 (힉스필드, 2026-12-14)

| 파일 | 내용 | job id |
|---|---|---|
| `shared/assets/ui/art_mic.png` | 고양이 귀 마이크 + 소리 물결 | 63794e26-b55f-4cf1-863e-c33799eca634 |
| `shared/assets/ui/art_mic_off.png` | 회색 마이크 + 빨간 사선 | add61dee-64a9-46be-943c-e6e64fb50410 |
| `shared/assets/ui/art_sound_off.png` | 고양이 귀 스피커 + 빨간 X | d707fa06-f86c-43f1-ae84-e81c40d501e7 |

- 모델 `gpt_image_2_5`, 1:1, medium, 투명 배경, 참고 그림 `리소스/ui_renewal_1213/ic_sound.png`(말하는 중 표시는 기존 `art_sound.png` 그대로). 프롬프트 끝: "Same sticker art style as the reference (thick dark brown outline, flat cute cartoon colors), centered, no text, transparent background."
- 원본·변환: `art_src/voice_hf_20261214/`(`make.py` — 192px 정사각, 알파 120 이하 지움). 쓴 크레딧 약 1.5 (435.61 → 434.11).

## 8. 시험

- `res://tests/test_voice.tscn` → `ALL TESTS PASSED`: 코덱 크기·SNR(> 30 dB)·망가진 묶음, 48→16 kHz, 두 기기 흉내(시험음 → 받기 · 말할 때만 보냄 · 말하는 중 표시), 음소거, 판 떠난 뒤 안 받음.
- 실연결: `python tools/coop_net_test.py --humans 3 --time 20 --voice` — 모두 마이크 대신 시험음(`--voice-tone`, 0.6초 말·0.6초 쉼 440 Hz)을 보낸다. 2026-12-14: 2명·3명 모두 보낸 묶음을 상대가 다 받음(예 379/379), 격자 동기화 100% 그대로.
- 화면: `--window --shot=8,12` → `.tmp_shots/voice/m_voice_ingame_*.png`(마이크 버튼·팀 줄 스피커), 설정 `mobile_shots --only=settings --audit` 0건.
