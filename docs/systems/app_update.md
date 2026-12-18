# 스토어 업데이트 알림·강제

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-18 (처음 만듦 — 원더 "구글, 앱스토어 업데이트가 있으면 자동으로(강제로) 업데이트 알림 혹은 진행 할수있게 해줘") |
| 게임 버전 | 1.0.1 (`project.godot` `application/config/version`) |
| 상태 | 구현·운영 서버 적용 끝. **이 기능이 든 빌드부터** 동작한다(지금 스토어의 1.0.1 (22)·iOS 1.0.0 (24)에는 없다) |
| 적용 | 모바일 앱(안드로이드 휴대폰·PC용 Google Play Games·iOS). 웹·스팀 PC 는 스토어 업데이트가 없어 띄우지 않는다 |

## 1. 동작

로비에 들어올 때(스플래시를 넘긴 순간, 판 뒤 로비 포함) 한 번 서버와 스토어를 보고 지금 앱 버전과 견준다.

| 경우 | 창 | 닫기 |
|---|---|---|
| 지금 버전 < **최소 버전** | **강제 창** — "이 버전으로는 더 이상 플레이할 수 없다냥…" + `[업데이트하기]` 하나 | 못 닫는다(✕ 없음, 딤·뒤로·Esc 무시). 스토어를 다녀와도 그대로 로비를 막는다 |
| 지금 버전 < **최신 버전** | **알림 창** — "새 버전이 나왔다냥!…" + `[나중에]` `[업데이트하기]` | 닫힌다. **앱을 켤 때 한 번만**(로비를 다시 열어도 또 안 뜬다) |
| 그 밖 · 서버를 못 읽음 | 없음 | — |

- `[업데이트하기]` = 스토어 앱의 캣트리스 페이지를 연다(안드로이드 `https://play.google.com/store/apps/details?id=com.wonderwheel.cattris`, iOS `itms-apps://apps.apple.com/app/id6843327708`). 앱 안에서 바로 내려받아 깔아 주는 "인앱 업데이트"는 아니다(7절).
- 알림 창을 닫으면 그다음에 첫 닉네임 창·출석 팝업이 이어서 뜬다. 업데이트 창이 떠 있는 동안 그 둘은 기다린다.
- 버전 견주기는 마디 숫자다: `1.0.2 < 1.0.10`, `1.0 = 1.0.0`. 빈 값은 "정하지 않음"(창 없음).
- 지금 버전 = `application/config/version`. **안드로이드 `version/name` 과 iOS `application/short_version`(export_presets.cfg)을 이 값과 같게 맞춰 내보낸다.** 2026-12-18 지금 iOS 프리셋은 1.0.0, config 는 1.0.1 로 어긋나 있다 — 다음 iOS 빌드 때 맞춘다(어긋나면 앱이 스스로를 config 버전으로 안다).

## 2. 최신·최소 버전은 어디서 오나

| | 최신 | 최소(강제) |
|---|---|---|
| 안드로이드 | 서버 `app_version.latest_version` | 서버 `min_version` |
| iOS | **App Store 조회(자동)** — `itunes.apple.com/lookup?bundleId=com.wonderwheel.cattris&country=kr` 의 판매 중 버전. 서버 값은 안 쓴다 | 서버 `min_version`, 단 판매 중 버전보다 높으면 판매 중 버전으로 낮춘다 |

- iOS 는 심사 중·출시 전 버전이 조회에 안 나오므로 **없는 버전으로 보내는 일이 없다**. 조회가 실패하면 iOS 는 창을 띄우지 않는다.
- 안드로이드는 플레이에 공개 조회 방법이 없어(키 없는 API 없음) **프로덕션 출시가 끝나면 서버 최신 값을 올린다** — 출시 순서는 [store_release.md](store_release.md). 단계별 출시 중에 올리면 아직 못 받는 사람이 스토어에서 "업데이트" 버튼을 못 본다.
- 강제는 서버 프로토콜(대전·협동 `PROTO`)이나 세이브 형식이 바뀌어 옛 앱이 깨질 때만 쓴다(작업자 제안). 평소에는 최신만 올린다.

## 3. 서버 (`server/supabase/ops/app_version.sql`, 운영 cattris 에 2026-12-18 적용)

- 표 `app_version(platform 'android'|'ios', latest_version, min_version, store_url, note, updated_at)` — RLS 정책 없음(함수로만).
- `get_app_version(p_platform)` → `{"latest","min","url"}`. anon·authenticated 실행 가능(로그인 없이 부른다).
- 운영 `adm_app_versions()` · `adm_set_app_version(platform, latest, min, store_url, note)` — `adm_guard()` 잠금, `admin_log` 에 `app_version` 으로 남김, 버전 글자 모양 검사(`app_version_ok`: 빈 값 또는 `1.0.2` 같은 숫자 1~4마디). anon 실행은 닫았다.
- 첫 값(2026-12-18): 안드로이드 최신 `1.0.1`·최소 없음, iOS 최신 없음(자동)·최소 없음.

## 4. 바꾸는 법

- 운영툴 `앱 버전` 탭(통합 운영툴 `https://wonderwheel-ops.web.app/?game=cattris`, 코드 허브 `tools/ops_hub/public/games/cattris/game.js`): 플랫폼마다 최신·최소·스토어 주소·메모, 최소를 넣으면 저장 전에 확인창.
- 또는 SQL Editor: `update public.app_version set latest_version = '1.0.2', updated_at = now() where platform = 'android';`

## 5. 코드

| 파일 | 내용 |
|---|---|
| `mobile/ui/update_popup.gd` | 창(`bm_popup.gd` 껍데기, 860×560) · `check()` 판정 · `ver_lt()` · 강제 창은 `close()`·입력을 막는다 |
| `mobile/ui/title_mobile.gd` | `_check_update()`(스플래시를 넘길 때), `_update_open()`, `_on_update_closed()` → 닉네임·출석 |
| `core/autoload/cloud.gd` | `app_version(platform)`(서버), `app_store_version(bundle_id)`(iTunes 조회) |
| `core/scripts/bm_popup.gd` | ✕ 버튼을 `_close_btn` 으로 들고 있음(강제 창이 숨긴다) |
| 번역 | `UPDATE_TITLE` · `UPDATE_SOFT_BODY` · `UPDATE_FORCE_BODY` · `UPDATE_NOW` · `UPDATE_LATER`(13개 언어). 본문은 `! `·`. ` 뒤에서 줄을 바꾼다 |

## 6. 점검

- `res://tests/update_shots.tscn -- --mobile --audit` → `ver_lt` 9가지 + 알림·강제 창 캡처(`.tmp_shots/mobile/update_soft@…`·`update_force@…`), 1080×1920·1080×2400 --audit 0건(2026-12-18, 한국어·독일어).
- 서버 창만 보기: `-- --update-ask=soft|force`(서버 없이 그 창을 연다).

## 7. 하지 않은 것 · 다음

- **구글 플레이 인앱 업데이트(Play Core In-App Updates)**: 앱 안에서 바로 받아 깔고 다시 켜는 방식. 안드로이드 플러그인을 새로 넣어야 해서 이번엔 넣지 않았다(새 플러그인은 원더 확인 뒤). 넣으면 안드로이드 최신 버전도 플레이가 직접 알려 주어 서버 값을 안 올려도 된다.
- 앱을 켠 채 백그라운드에서 오래 있다 돌아왔을 때 다시 보는 일은 없다(로비를 다시 열거나 앱을 다시 켤 때 본다).
