# 휴대폰 알림 (행동력 가득 참 · 우편 도착)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-15 (원더 "모바일 푸쉬알림 시스템 추가 — 행동력이 다 찼을때, 우편이 왔을때(멀티 보상, 이벤트 보상 우편 등)" — 1단계: 플러그인 없이 들어갈 수 있는 코드·문구·서버 초안) |
| 게임 버전 | 1.0.0 |
| 적용 | 모바일 **앱**(안드로이드·iOS)만. 모바일 웹 `m/`·PC용 구글 플레이 게임즈·스팀·PC 웹은 아무것도 하지 않는다 |
| 상태 | **1단계 — 알림 플러그인이 아직 없다.** 코드는 플러그인을 찾아 쓰도록 들어가 있고, 플러그인이 없는 지금 빌드에서는 아무 동작도 없고 설정 줄도 숨는다. 플러그인 설치(원더 승인 필요)·Firebase 준비·서버 적용이 남았다 — 6절 |
| 코드 | `mobile/push/push_notify.gd`(알림 노드) · `mobile/mobile_platform.gd`(앱에서 노드를 붙임, `notify_supported()`) · `platform/platform_base.gd`·`platform.gd`(`notify_supported()`·`notify_set_enabled()`) · 설정 줄 `core/scripts/settings_panel.gd` `_build_notify_segments()` · 로비 훅 `mobile/ui/title_mobile.gd` `_push_on_lobby()` · 저장 `GameState.push_on`·`push_asked` · 토큰 올리기 `Cloud.push_register()` |
| 서버 | `server/supabase/ops/push.sql`(표·함수·트리거, **⚠ 미실행**) · `server/supabase/functions/push-mail/index.ts`(Edge Function, **⚠ 미배포**) |

⚠ = 원더가 정하지 않아 Claude 가 잡은 제안값.

## 1. 두 갈래

| 알림 | 방식 | 이유 |
|---|---|---|
| **행동력 가득 참** | 기기 안 **예약 알림(로컬)** — 앱이 뒤로 갈 때 가득 찰 시각에 하나 예약, 앞으로 오면 지운다 | 가득 찰 시각은 기기가 이미 안다(`Bm.energy_full_sec()`). 서버가 필요 없고 인터넷이 없어도 뜬다 |
| **우편 도착** | 서버가 보내는 **원격 푸시** — 안드로이드 FCM, iOS 는 FCM → APNs | 우편은 서버(운영자 SQL·주간 정산 cron·쿠폰)가 만든다. 앱이 꺼져 있어도 알려야 한다 |

## 2. 행동력 가득 참 (로컬)

- **예약**: 앱이 뒤로 갈 때(`NOTIFICATION_APPLICATION_PAUSED`·`FOCUS_OUT`) `schedule_energy()` — 지금 행동력이 10(최대) 아래면 가득 찰 때까지 남은 초(`Bm.energy_full_sec()`, VIP 는 3분에 1개라 그만큼 빨리)에 알림 하나(id 1001). 이미 가득이거나, 알림을 껐거나, 행동력을 쓰지 않는 빌드(`Bm.plays_on()` 거짓)면 예약하지 않는다.
- **지움**: 앱이 앞으로 오면(`RESUMED`·`FOCUS_IN`) 예약을 지운다 — 앱 안에서는 알림이 필요 없고, 다시 뒤로 갈 때 새 시각으로 다시 건다. 그래서 판에서 행동력을 써도, 광고·캔으로 채워도 따로 고칠 곳이 없다.
- **너무 가까우면 안 건다 ⚠**: 가득 찰 때까지 2분(`MIN_DELAY_SEC` 120) 안이면 예약하지 않는다.
- **밤 피하기 ⚠**: 가득 차는 시각이 기기 시간으로 **21시~8시**(`QUIET_FROM`·`QUIET_TO`)면 그날(또는 다음날) **아침 8시 정각**으로 미룬다. 정보통신망법 제50조 — 영리 목적 광고성 정보는 21시~8시에 따로 동의를 받아야 하는데, "행동력이 찼으니 하러 오라"가 광고성인지 애매해 보수적으로 피했다. 원더가 "밤에도 보내라"고 하면 두 상수만 바꾼다.
- 문구(13개 언어, `ui.csv`): 제목 `PUSH_ENERGY_TITLE` "행동력이 가득 찼다냥!" · 본문 `PUSH_ENERGY_BODY` "냥이들이 기다린다냥. 한 판 하러 오라냥!" (영어 "Energy is full!" / "Your cats are waiting. Come climb a round!"). 알림을 거는 순간의 앱 언어로 나간다.
- 안드로이드 채널: id `cattris_main`, 이름 `PUSH_CHANNEL_NAME` "게임 알림", 설명 `PUSH_CHANNEL_DESC` "행동력 가득 참·우편 도착 알림". 서버 푸시도 같은 채널로 보낸다.

## 3. 우편 도착 (원격)

### 3.1 앱

- 원격 플러그인이 있으면 앱을 켤 때 Firebase 를 초기화하고, 권한을 이미 물었으면 `request_permission()`(이미 정했으면 창 없이 결과만) → 토큰을 받아 서버 `push_register(token, 기기, 언어, 켜짐)`에 올린다. 같은 값이면 다시 올리지 않는다. 로그인 계정이 바뀌면(`Cloud.auth_changed`) 다시 올린다 — 서버가 토큰의 주인을 새 계정으로 바꾼다.
- 앱이 켜져 있을 때 온 푸시는 알림 대신 `Cloud.mail_arrived` → 로비가 우편함을 바로 다시 받아 빨간 점이 뜬다(쿠폰과 같은 길).
- 알림을 누르면 앱이 열린다(따로 화면을 옮기지 않는다 — 로비 위 바 우편 버튼에 빨간 점이 있다).

### 3.2 무엇이 알림을 보내나

| 우편 | 알림 | 문구(ko) |
|---|---|---|
| 운영 우편 — 개인(`admin_send_mail*`)·쿠폰 보상(`redeem_coupon`) | 그 계정의 켜진 기기 전부 | 첨부 있음: "우편이 도착했다냥!" / "우편함에 보상이 기다린다냥. 잊지 말고 받아 가라냥!" · 첨부 없음(공지): "우편이 도착했다냥!" / "새 소식이 우편함에 있다냥." |
| 운영 우편 — 전체(`admin_broadcast_mail`) | 켜진 기기 전부 | 같음 |
| 주간 랭킹 보상(`rewards` 행, 매주 cron 정산 — 혼자 판·대전·협동 = 멀티 보상) | 받을 계정들 | "주간 랭킹 보상이 왔다냥!" / "우편함에서 랭킹 보상을 받아 가라냥!" |
| 새 주 트로피 조정(보낸 이 `트로피 등급`, 첨부 없음) | **보내지 않는다** ⚠ | 매주 많은 계정에 한꺼번에 가는 안내라서 |
| 대전 냥이 주 끝 등급 카드(기기 안 우편 `t<주>`) | **보내지 않는다** | 서버를 거치지 않는 우편이고, 앱을 열어야 생긴다 |

- 여러 통이 한꺼번에 와도 알림은 한 줄로 합친다(안드로이드 `tag: mail`, iOS `apns-collapse-id: mail`).
- 서버 문구는 Edge Function 안 표(ko·en·ja·zh_CN·zh_TW, 나머지 언어는 영어). 앱 번역 키 `PUSH_MAIL_TITLE`·`PUSH_MAIL_BODY`(13개 언어)와 같은 글이다.
- 전체 우편은 **보낸 시각에 켜진 토큰 전부**에 간다(우편함의 "보낸 뒤 가입한 계정은 못 받음" 규칙까지 따지지 않는다 — 그 사이 가입한 기기에는 알림만 오고 우편은 없을 수 있다).
- **밤 시간**: 서버 푸시는 우편이 생기는 순간 보낸다. 주간 정산 cron·전체 우편은 운영자가 시각을 정하므로, 광고성 이벤트 우편은 낮(8~21시)에 보내기를 권한다.

### 3.3 서버 (`ops/push.sql`, `functions/push-mail`)

```
mail / rewards insert ──(문장 단위 트리거, 받을 계정 모음)──▶ push_mail_notify()
   ──(pg_net 비동기 http_post, x-push-secret)──▶ Edge Function push-mail
   ──(push_tokens 읽기, 서비스 계정 OAuth)──▶ FCM HTTP v1 messages:send (기기마다 1번, 20개씩 동시에)
```

- 표 `push_tokens(token pk, user_id, platform, lang, enabled, updated_at)` — RLS 켜고 정책 없음, 앱은 `push_register()`로만 쓴다.
- 트리거는 기다리지 않고(pg_net 비동기), 실패해도 우편 insert 를 되돌리지 않는다. Vault 에 주소·비밀값이 없으면 조용히 건너뛴다 — 그래서 **SQL 을 먼저 실행해도 우편은 지금처럼 간다**.
- 죽은 토큰(FCM 404·UNREGISTERED — 앱을 지운 기기)은 `enabled = false` 로 끈다(지우지 않는다).
- 정산 cron 이 rewards 를 한 문장으로 넣으므로 주간 정산 한 번 = 함수 호출 한 번.
- **무료 플랜 한도 안**: Edge Function 무료 50만 호출/월 — 우편 발송·주간 정산 한 번에 1호출이라 월 수백 호출 수준. pg_net 은 무료 플랜에서 쓸 수 있다. FCM 은 무료(보내는 양 제한 없음, 프로젝트당 초당 한도 넉넉함). 전체 우편은 함수 한 번이 토큰 수만큼 FCM 을 부른다 — Edge Function 실행 시간 한도(무료 150초) 안에서 20개씩 동시에 보내면 대략 수만 대까지. 그보다 커지면 FCM 주제(topic) 발송으로 바꾼다(플러그인에 `subscribe_to_topic` 있음).

## 4. 권한·설정

- **권한 묻기**: 첫 실행에 바로 묻지 않는다. **한 판이라도 하고(행동력이 10 아래로 내려감) 로비에 처음 섰을 때 한 번**(`GameState.push_asked`) — 행동력이 준 걸 본 뒤라 알림이 왜 필요한지 안다. 안드로이드 13+ 는 `POST_NOTIFICATIONS`, iOS 는 한 번 물으면 로컬·원격 모두. 거절하면 다시 묻지 않는다(OS 가 막는다). 설정 앱에서 켜면 다음 실행부터 토큰이 올라간다.
- **설정 > 게임 > 알림 `[켜기|끄기]`** (세로 설정, 음성 채팅 칸과 같은 모양, 기본 켜기): 끄면 행동력 예약을 지우고 서버에 `enabled = false` 를 올려 우편 푸시도 오지 않는다. **알림 플러그인이 든 앱에서만 보인다**(`Platform.notify_supported()`) — 지금 빌드에는 없다. 캡처용 실행 인자 `--notify-row`.
- 저장: `GameState.push_on`(기본 true)·`push_asked`(기본 false), save.json.

## 5. 플러그인 (원더 승인 후 설치)

1단계 조사(2026-12-15). 둘 다 MIT. 아직 내려받지 않았다.

| 쓰임 | 추천 | 저장소 | 지원 | 쓰는 API(코드가 찾는 이름) |
|---|---|---|---|---|
| 로컬 예약 알림 | **Notification Scheduler** (Cengiz) | github.com/godot-mobile-plugins/godot-notification-scheduler (예전 cengiz-pz 저장소 둘은 2026-01 보관 처리) | 안드로이드·iOS 한 GDScript 인터페이스. 에셋 라이브러리 iOS 판 Godot 4.6 표기, 안드로이드 판은 4.3 표기 — 설치 때 4.6 동작 확인 필요 | 전역 클래스 `NotificationScheduler`(노드) · `initialize()`/`initialization_completed` · `NotificationChannel`·`create_notification_channel()` · `NotificationData.set_id/set_channel_id/set_title/set_content/set_delay` · `schedule()` · `cancel(id)` · `has_/request_post_notifications_permission()` |
| 원격 푸시(FCM) | **Godotx Firebase** (Messaging 모듈만) | github.com/godot-x/firebase | 안드로이드(minSdk 24)·iOS(13.0). **⚠ README 는 "Godot 4.7 이상"** — 에셋 라이브러리 2.4.1 은 4.6 표기. 4.6.3 에 맞는 판을 골라 시험해야 한다 | 싱글턴 `GodotxFirebaseCore`·`GodotxFirebaseMessaging` · `initialize()` · `request_permission()` · `get_token()` · 신호 `messaging_permission_granted`·`messaging_token_received(token)`·`messaging_message_received(title, body)` |

- 다른 후보: kyoz/godot-local-notification(MIT, 로컬만, 한 플러그인), syntaxerror247/GodotFirebaseAndroid(MIT, 안드로이드만, 메시징 "준비 중"), somnigamestudios/godot-firebase-ios(iOS만).
- 설치 때 할 일: Godotx Firebase 는 안드로이드 Gradle 빌드(이미 켜져 있음)·`build.gradle` 에 google-services 플러그인 줄·내보내기 설정 "Firebase Core/Messaging" 켜기·`google-services.json`·`GoogleService-Info.plist`·iOS `UIBackgroundModes remote-notification`·Push Notifications capability(Codemagic). 내보내기 필터에 플러그인 폴더 제외 규칙. 플러그인 API 이름이 표와 다르면 `push_notify.gd` 의 `_local_*`·`_remote_*` 만 고친다.
- 스토어 신고: 구글 플레이 데이터 보안에 "기기 또는 기타 ID(푸시 토큰) — 앱 기능" 추가, App Store 개인정보에 같은 항목. 안드로이드 13+ 권한 `POST_NOTIFICATIONS`(플러그인이 매니페스트에 넣는다).

## 6. 남은 일

1. 원더 승인 → 플러그인 두 개 설치·4.6.3 빌드 확인·실기기(안드로이드·iOS)에서 예약 알림 확인.
2. 원더 준비물(아래) → Edge Function 배포·시크릿 → `ops/push.sql` 실행(실행 전 보고) → 테스트 계정으로 개인 우편 1통 보내 알림 확인.
3. 스토어 데이터 보안·개인정보 신고 갱신.

**원더가 할 일 (준비물)** — `docs/my_tasks.md` "휴대폰 알림" 절
- Firebase 프로젝트 만들기(원더휠 구글 계정) → 안드로이드 앱 `com.wonderwheel.cattris`·iOS 앱 `com.wonderwheel.cattris` 등록 → `google-services.json`·`GoogleService-Info.plist` 받기.
- Firebase 서비스 계정 키(JSON, "Firebase Cloud Messaging API Admin" 권한) — Supabase 시크릿 `FCM_SERVICE_ACCOUNT` 에 넣는다. ⚠ 조직 정책이 서비스 계정 키 만들기를 막을 수 있다(플레이 API 키를 못 만든 것과 같은 정책) — 막히면 Firebase 프로젝트를 조직 밖 계정으로 만들거나 정책 예외가 필요하다.
- APNs 인증 키(.p8, Apple Developer > Keys > Apple Push Notifications service) → Firebase 콘솔 > 프로젝트 설정 > 클라우드 메시징 > Apple 앱에 올리기. 앱 ID 에 Push Notifications capability 켜기.

## 7. 시험

- `res://tests/test_push.tscn` → `ALL TESTS PASSED` (2026-12-15): 2분 안이면 예약 안 함 · 낮은 그대로 · 22시 → 다음날 8시 · 새벽 2시 → 그날 8시 · 8시 정각 그대로 · 줄어든 행동력 → 알림 하나(시각 = 가득 찰 시각) · 제목 번역 · 앞으로 오면 지움 · 가득이면 없음 · 끄면 없음·저장 · 첫 판 뒤 로비에서 권한 한 번만.
- 캡처: `res://tests/mobile_shots.tscn -- --mobile --only=settings --notify-row --audit --sizes=1080x1920,1080x2400,1080x1620` → 설정 게임 묶음 `알림 [켜기|끄기]`, 간격 검사 0건 (2026-12-15).
