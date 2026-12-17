# 휴대폰 알림 (행동력 가득 참 · 우편 도착)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-17 (랭킹 보상 알림은 밤(KST 21~8시)에 보류 → 09:00 발송 — 코드리뷰, 3.2절) · 2026-12-16 3단계 (원더 "직접 해줘"·"캣트리스 프로젝트만 정책 풀기"·"역할 주고 진행": Firebase·APNs·서버 키·서버 함수·push.sql, 안드로이드 에뮬레이터 우편 푸시 수신 확인) · 2026-12-16 2단계 (원더 "둘 다 설치": 플러그인 두 개 설치, 안드로이드 빌드·에뮬레이터 알림 확인) · 2026-12-15 (원더 "모바일 푸쉬알림 시스템 추가 — 행동력이 다 찼을때, 우편이 왔을때(멀티 보상, 이벤트 보상 우편 등)" — 1단계: 플러그인 없이 들어갈 수 있는 코드·문구·서버 초안) |
| 게임 버전 | 1.0.0 |
| 적용 | 모바일 **앱**(안드로이드·iOS)만. 모바일 웹 `m/`·PC용 구글 플레이 게임즈·스팀·PC 웹은 아무것도 하지 않는다 |
| 상태 | **3단계 (2026-12-16)** — **안드로이드 앱: 행동력 알림 + 우편 푸시 동작**(에뮬레이터, 7절). 우편 푸시는 안드로이드만 켬(`cattris/push/remote_android=true`, `remote=false` 그대로). **iOS 는 아직 꺼 둠**(행동력 알림 플러그인을 켠 Codemagic 시험 빌드 `ios-push-test` 는 2026-12-16 성공 — 실기기 확인 전이라 프리셋은 아직 false, 우편 푸시는 `GoogleService-Info.plist`·Push capability 필요) — 6절 |
| 코드 | `mobile/push/push_notify.gd`(알림 노드) · `mobile/mobile_platform.gd`(앱에서 노드를 붙임, `notify_supported()`) · `platform/platform_base.gd`·`platform.gd`(`notify_supported()`·`notify_set_enabled()`) · 설정 줄 `core/scripts/settings_panel.gd` `_build_notify_segments()` · 로비 훅 `mobile/ui/title_mobile.gd` `_push_on_lobby()` · 저장 `GameState.push_on`·`push_asked` · 토큰 올리기 `Cloud.push_register()` |
| 서버 | `server/supabase/ops/push.sql`(표·함수·트리거, 2026-12-16 운영 cattris 실행) · `ops/push_night.sql`(밤 보류, 2026-12-17 운영 cattris 실행·확인 — 00:05 KST 보류 판정 참, 09:00 거짓, cron `cattris-push-morning` `0 0 * * *`, 트리거 1개) · `server/supabase/functions/push-mail/index.ts`(Edge Function, 2026-12-16 배포) · Firebase 프로젝트 `cattris-wonderwheel` · 발송 서비스 계정 `fcm-sender@cattris-wonderwheel.iam.gserviceaccount.com`(역할 Firebase Cloud Messaging Admin, 키는 Supabase 시크릿 `FCM_SERVICE_ACCOUNT` 에만) |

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
| 주간 랭킹 보상(`rewards` 행, 2주마다 cron 정산 — 혼자 판·대전·협동 = 멀티 보상) | 받을 계정들(밤이면 아침 9시에, 아래 밤 시간 줄) | "주간 랭킹 보상이 왔다냥!" / "우편함에서 랭킹 보상을 받아 가라냥!" |
| 새 주 트로피 조정(보낸 이 `트로피 등급`, 첨부 없음) | **보내지 않는다** ⚠ | 매주 많은 계정에 한꺼번에 가는 안내라서 |
| 대전 냥이 주 끝 등급 카드(기기 안 우편 `t<주>`) | **보내지 않는다** | 서버를 거치지 않는 우편이고, 앱을 열어야 생긴다 |

- 여러 통이 한꺼번에 와도 알림은 한 줄로 합친다(안드로이드 `tag: mail`, iOS `apns-collapse-id: mail`).
- 서버 문구는 Edge Function 안 표(ko·en·ja·zh_CN·zh_TW, 나머지 언어는 영어). 앱 번역 키 `PUSH_MAIL_TITLE`·`PUSH_MAIL_BODY`(13개 언어)와 같은 글이다.
- 전체 우편은 **보낸 시각에 켜진 토큰 전부**에 간다(우편함의 "보낸 뒤 가입한 계정은 못 받음" 규칙까지 따지지 않는다 — 그 사이 가입한 기기에는 알림만 오고 우편은 없을 수 있다).
- **밤 시간 (2026-12-17 코드리뷰, `ops/push_night.sql`)**: **랭킹 보상 알림은 한국 시간 21시~8시에는 보내지 않는다** ⚠ — 정산 cron(월 00:05~ KST)이 넣은 보상 알림은 `push_pending` 에 받을 계정 목록만 적어 두고, 매일 **09:00 KST** cron `cattris-push-morning`(`push_send_pending()`)이 보낸다. 보낼 때 그 사이 보상을 이미 받은 계정은 뺀다(`rewards.claimed_at`), 3일 넘게 못 보낸 줄은 보내지 않고 닫는다(줄은 지우지 않고 `sent_at` 을 채운다). 밤 기준은 원더 브리프의 22~8시보다 넓게 앱 행동력 알림과 같은 21~8시(정보통신망법 제50조 야간)로 잡았다 — 바꾸려면 `push_quiet_now()` 한 곳. 운영 우편(개인·전체·쿠폰)은 운영자가 시각을 정하므로 그대로 바로 보낸다 — 광고성 이벤트 우편은 낮(8~21시)에 보내기를 권한다.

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
- **설정 > 게임 > 알림 `[켜기|끄기]`** (세로 설정, 음성 채팅 칸과 같은 모양, 기본 켜기): 끄면 행동력 예약을 지우고 서버에 `enabled = false` 를 올려 우편 푸시도 오지 않는다. **알림 플러그인의 네이티브 쪽이 든 앱에서만 보인다**(`Platform.notify_supported()`) — 2026-12-16 부터 안드로이드 앱에 보인다(iOS 는 아직). 캡처용 실행 인자 `--notify-row`.
- 저장: `GameState.push_on`(기본 true)·`push_asked`(기본 false), save.json.

## 5. 플러그인 (2026-12-16 설치, 원더 "둘 다 설치")

둘 다 MIT. **Godot 4.6 용 판을 골랐다** — 두 저장소 모두 최신판(v6.0 · 2.5.0~3.1.0)은 Godot 4.7 용이다.

| 쓰임 | 플러그인 · 판 | 넣은 곳 | 켜는 곳 |
|---|---|---|---|
| 로컬 예약 알림 | **Notification Scheduler v5.2** (godot-mobile-plugins/godot-notification-scheduler, `NotificationSchedulerPlugin-Multi-v5.2.zip` — "tested against Godot 4.6") | `addons/NotificationSchedulerPlugin/`(전역 클래스 `NotificationScheduler`·`NotificationChannel`·`NotificationData`·`CustomData`, 안드로이드 AAR `bin/`) · `assets/NotificationSchedulerPlugin/`(알림 작은 아이콘 — 내보낼 때 `android/build/res` 로 복사) · `ios/plugins/NotificationSchedulerPlugin.*`(xcframework·gdip) | `project.godot` 편집기 플러그인 · 안드로이드는 자동 · iOS 프리셋 `plugins/NotificationSchedulerPlugin` (**지금 false**) |
| 원격 푸시(FCM) | **Godotx Firebase 2.4.1** (godot-x/firebase, `godotx_firebase.zip` — "Godot 4.6-stable"), **core·messaging 만** | `addons/godotx_firebase/`(내보내기 플러그인) · `android/firebase_core/`·`android/firebase_messaging/`(AAR — `.gitignore` 의 `/android/*` 예외로 저장소에 둔다) · `ios/plugins/firebase_core/`·`firebase_messaging/` | 안드로이드 프리셋 Mobile·PlayStore `firebase/enable_core`·`enable_messaging` = true, `firebase/android_config_file` = `res://google-services.json` · iOS 프리셋 `plugins/GodotxFirebaseCore`·`GodotxFirebaseMessaging` (**지금 false**) · 앱 코드 `cattris/push/remote` (**지금 false**) |

- **iOS xcframework 는 기기용 `ios-arm64` 한 벌만 남겼다**: 원본 zip 은 macOS·Mac Catalyst·tvOS·watchOS·시뮬레이터 판을 다 담아 core 94MB + messaging 33MB 이고, macOS·Catalyst 판의 심볼릭 링크(108개)가 윈도우에서 풀리지 않는다. 기기용 판에는 링크가 없어 21MB 로 줄였고, 각 `Info.plist` 의 `AvailableLibraries` 도 `ios-arm64` 하나로 고쳤다. 그래서 **iOS 시뮬레이터 빌드에는 쓸 수 없다**(Codemagic 은 기기용만 만든다). analytics·crashlytics 모듈은 넣지 않았다 — 단 core 의 gdip 가 FirebaseAnalytics·GoogleAppMeasurement 프레임워크를 같이 싣는다(iOS 를 켤 때 App Store 개인정보 항목 확인).
- 플러그인 쓰는 이름(코드 `push_notify.gd`, 설치본에서 확인): `NotificationScheduler.initialize()`/`initialization_completed` · `NotificationChannel.set_id/set_name/set_description/set_importance/set_badge_enabled` → `create_notification_channel()` (**중요도를 안 넣으면 채널이 만들어지지 않는다** — 에뮬레이터에서 "Channel missing" 으로 확인, DEFAULT=3 을 넣음) · `NotificationData.set_id/set_channel_id/set_title/set_content/set_delay` → `schedule()` · `cancel(id)` · `has_/request_post_notifications_permission()` / Firebase 싱글턴 `GodotxFirebaseCore.initialize()` · `GodotxFirebaseMessaging.initialize()/request_permission()/get_token()` · 신호 `messaging_permission_granted`·`messaging_token_received(token)`·`messaging_message_received(title, body)`.
- 앱 코드의 문: 로컬은 엔진 싱글턴 `NotificationSchedulerPlugin` 이 있을 때만(웹·PC·iOS 지금 빌드는 없다), 원격은 `cattris/push/remote` 가 참일 때만 초기화한다 — **Firebase 설정 파일 없이 iOS 에서 Firebase 를 초기화하면 앱이 죽는다.** 안드로이드는 설정 파일이 없어도 죽지 않는다(로그 "Default FirebaseApp failed to initialize" 만, 2026-12-16 에뮬레이터).
- 내보내기 필터: Web·WebMobile·Steam 은 `addons/NotificationSchedulerPlugin/*`·`addons/godotx_firebase/*` 를 뺀다, iOS 는 `addons/godotx_firebase/*` 를 뺀다(편집기 전용).
- 안드로이드 매니페스트(플러그인이 넣는다): `POST_NOTIFICATIONS` 권한, 알림 받는 리시버·부팅 뒤 다시 거는 `BootReceiver`, FCM 서비스. 정확한 알람 권한(`SCHEDULE_EXACT_ALARM`)은 넣지 않았다 — **예약 알림은 "정확하지 않은 알람"이라 몇 분 늦게 뜰 수 있다**(행동력 알림에는 충분하다).
- 스토어 신고: 구글 플레이 데이터 보안에 "기기 또는 기타 ID(푸시 토큰) — 앱 기능" 추가는 **원격 푸시를 켤 때**, App Store 개인정보도 iOS 를 켤 때.

## 6. 남은 일

1. ~~플러그인 두 개 설치·4.6.3 빌드 확인~~ (2026-12-16) · ~~안드로이드 예약 알림 확인~~(에뮬레이터, 7절) · 실기기 안드로이드 확인은 다음 테스트 빌드 때.
2. **iOS 켜기**: Codemagic 워크플로 `ios-push-test`("캣트리스 iOS 알림 시험 빌드 (업로드 안 함)", 2026-12-16 원더 "지금 돌리기") — 빌드 안에서만 프리셋 `plugins/NotificationSchedulerPlugin` 을 true 로 바꿔 IPA 까지 만들고 App Store Connect 에는 올리지 않는다(publishing 은 메일만). **2026-12-16 결과(원더 "푸쉬" 뒤, 커밋 71c278b, Codemagic Block 빌드 #1, id 6b2235a450f74aa39577d722): 성공 2분 48초, `cattris.ipa` 85.8MB, IPA 안에 `NotificationSchedulerPlugin.xcframework` 서명이 들어간 것 확인.** 업로드하지 않았으니 기기에서 보려면 TestFlight 빌드가 필요하다 — 다음 테스트 배포 때 프리셋 true 로 바꿔 TestFlight 에서 행동력 알림 확인. (출시 심사 중이라 iOS 빌드를 깨지 않도록 꺼 둔 채로 넣었다.)
3. 원더 준비물(아래) → `google-services.json` 을 `res://` 에 두고(`.gitignore` 여부 결정), `android/build/build.gradle` 에 google-services Gradle 플러그인 줄 추가(`android/build` 는 저장소 밖이라 빌드 PC 마다), iOS 는 `GoogleService-Info.plist` + 프리셋 Firebase 두 줄 true + Push Notifications capability·`UIBackgroundModes remote-notification` → `cattris/push/remote=true`.
4. ~~Edge Function 배포~~ (2026-12-16: `push-mail` 을 대시보드 편집기로 배포, Verify JWT 끔 — 시크릿 없이 부르면 403 확인) · ~~`PUSH_HOOK_SECRET`·Vault `push_hook_secret`/`push_hook_url`~~ (같은 무작위 64자, 값은 어디에도 남기지 않았다) · `FCM_SERVICE_ACCOUNT` 대기(아래 서버 키) → `ops/push.sql` 실행(실행 전 보고) → 테스트 계정으로 개인 우편 1통 보내 알림 확인.
5. 스토어 데이터 보안·개인정보 신고 갱신 — 해야 할 항목은 6-1.

**원더가 할 일 (준비물)** — `docs/my_tasks.md` "휴대폰 알림" 절
- ~~Firebase 프로젝트 만들기~~ (2026-12-16 Claude, firebase CLI·contact@ 계정): 프로젝트 `cattris-wonderwheel`(표시 이름 CatTris, 번호 230654339264), 안드로이드 앱 `1:230654339264:android:6dc53d9680f4f5155c2525`, iOS 앱 `1:230654339264:ios:8f76ae3820c1d74c5c2525`(App Store ID 6843327708). FCM API 켜져 있음. 설정 파일 두 개는 dev 루트(`res://`)에 받아 두었고 **저장소가 공개라 `.gitignore` 로 뺐다** — 다시 받기: `firebase --account contact@wonderwheel.co.kr --project cattris-wonderwheel apps:sdkconfig ANDROID|IOS <앱 id> -o <파일>`. iOS 빌드(Codemagic)에는 나중에 파일을 Codemagic 비밀 환경변수로 넣어 빌드 안에서 풀어야 한다.
- Firebase 서비스 계정 키(JSON, "Firebase Cloud Messaging API Admin" 권한) — Supabase 시크릿 `FCM_SERVICE_ACCOUNT` 에 넣는다. ⚠ 2026-12-16 확인: 조직(wonderwheel.co.kr)의 `iam.disableServiceAccountKeyCreation` 이 켜져 있어 키를 만들 수 없다 — 원더 결정(2026-12-16): ① `cattris-wonderwheel` 프로젝트에만 정책 예외. **적용(2026-12-16 원더 "역할 주고 진행")**: contact@ 에 `roles/orgpolicy.policyAdmin` 을 조직 단위로 주고(이 역할은 프로젝트 단위로 줄 수 없다) `cattris-wonderwheel` 프로젝트에만 `iam.disableServiceAccountKeyCreation` 강제를 껐다(조직 전체·다른 프로젝트는 그대로, managed 버전은 원래 비어 있었다). 서비스 계정 `fcm-sender` 키를 만들어 Supabase 시크릿 `FCM_SERVICE_ACCOUNT` 에 넣고 파일은 지웠다. (다른 안:  ② 조직 밖 계정 프로젝트로 옮기기 ③ 키 없는 방식(Workload Identity 등, 손이 많이 든다).
- ~~APNs 인증 키~~ (2026-12-16 Claude, Chrome): 키 "CatTris Push APNs" Key ID `8AFKKL8FN3`(Sandbox & Production, 팀 `8Z97K9QV65`)를 Firebase 개발·프로덕션 두 칸에 올렸고 PC 사본은 지웠다(다시 받을 수 없다 — 필요하면 새로 만든다). 남은 것: 앱 ID 에 Push Notifications capability 켜기(iOS 원격 푸시 켤 때).


- **안드로이드 빌드에 Firebase 붙이기 (2026-12-16)**: `android/build/`(저장소 밖, 빌드 PC 마다) `settings.gradle` 의 plugins 에 `id 'com.google.gms.google-services' version '4.4.2'`, `build.gradle` 의 plugins 에 `id 'com.google.gms.google-services'` 를 넣고 dev 루트에 `google-services.json` 을 둔다(원래 파일은 `*.bak_20261216`). 이게 없으면 "Default FirebaseApp failed to initialize" 로 토큰이 안 온다. 안드로이드 빌드 템플릿을 다시 깔면 다시 넣어야 한다.
- **코드 고침 (2026-12-16)**: ① 메시징 `initialize` 를 코어 `core_initialized` 뒤로(먼저 부르면 토큰 신호가 오지 않았다, 5초 뒤 예비 시작) ② 기능 태그 덮어쓰기 `push/remote.android` 가 먹지 않아 `push/remote_android` 설정을 코드가 안드로이드에서만 읽는다 ③ 디버그 빌드에서 토큰 받음·올림 결과를 `[Push]` 로그로 찍는다.
- **알림 작은 아이콘 (2026-12-16, 코디네이터 브리프)**: 행동력·우편 알림 둘 다 앱 아이콘의 흰 실루엣(블록 위 고양이)이다. `assets/NotificationSchedulerPlugin/drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_default_notification.png`(24·36·48·72·96px, 흰색 + 투명)를 `mobile/icons/android_mono_432.png` 에서 잘라 만들었다(실루엣 둘레 6% 여백). 플러그인 기본 그림(벡터 `drawable-anydpi-v24`, 글자 모양)은 지웠다 — API 24 이상에서 PNG 보다 먼저 쓰여서다. 빌드 때 플러그인이 이 폴더를 `android/build/res` 로 **덮어쓰기만** 하므로 빌드 PC 의 `android/build/res/drawable-anydpi-v24/ic_default_notification.xml` 도 지워야 한다. 우편(FCM)은 `push-mail` 이 `android.notification.icon = "ic_default_notification"` 를 실어 보낸다(2026-12-16 재배포) — 안 실으면 컬러 앱 아이콘이 흰 원으로 나온다. 에뮬레이터 확인 캡처 `Games/CatTris/.tmp_push_icon_emulator_20261216.png`.
- 남은 것: 실기기 확인 · 스토어 데이터 보안 신고(아래 6-1).

### 6-1. 스토어 신고 — 해야 할 항목 (⚠ 원더 확인 전, 아직 안 함)

푸시 토큰(FCM 등록 토큰)을 서버 `push_tokens` 에 계정(user_id)과 함께 저장하므로 신고를 고쳐야 한다. 지금 신고 내용은 [store_release.md](store_release.md) 데이터 보안 표.

1. **구글 플레이 데이터 보안**: 이미 있는 '기기 또는 기타 ID' 행의 수집 목적에 **앱 기능** 을 더한다(지금은 애널리틱스·광고·사기 예방). 공유는 그대로(FCM 은 Google 이 처리 위탁으로 전달만 한다). 필수 여부는 그대로 '필수'(알림을 꺼도 토큰은 '끔' 상태로 올라간다 — 끈 사람의 토큰까지 안 올리려면 코드를 바꿔야 한다).
2. **App Store 앱 개인정보**: '식별자 > 기기 ID' 를 **신원에 연결됨 · 앱 기능** 으로 하나 더 넣는다(지금은 연결 안 됨 · 광고·분석만). iOS 우편 푸시를 켜는 빌드를 낼 때 고친다. Firebase core 가 FirebaseAnalytics·GoogleAppMeasurement 를 같이 싣는다 — Analytics 를 초기화하지 않아 수집은 없지만, 심사 전 Info.plist 에 `FIREBASE_ANALYTICS_COLLECTION_ENABLED=false` 를 넣을지 정한다. 개인정보 매니페스트(PrivacyInfo.xcprivacy)는 Firebase 프레임워크가 자기 것을 담고 있다.
3. **개인정보처리방침 `store/privacy.html`**: 수집 항목에 '푸시 알림 토큰(행동력·우편 알림을 보내는 데만 사용, Google Firebase Cloud Messaging·Apple 푸시 서비스로 전달, 계정 삭제 시 함께 삭제)' 한 문단을 넣고 회사 사이트(`Homepage/company` 의 `cattris/privacy.html`)에 다시 올린다. 계정 삭제 때 `push_tokens` 는 `auth.users` 연쇄 삭제로 지워진다(`ops/push.sql` 의 `on delete cascade`).
4. **안드로이드 권한**: `POST_NOTIFICATIONS`(Android 13+) 는 플레이 콘솔 신고 대상이 아니다. 정확한 알람 권한은 쓰지 않는다(부정확 알람으로 예약 — 몇 분 늦을 수 있음).

## 7. 시험

- **우편 푸시 에뮬레이터 확인 (2026-12-16)**: 디버그 APK(Android 14 google_apis 에뮬레이터, 저장의 `push_asked` 를 true 로) → `[Push] fcm token received`·`token upload ok=true` → `push_tokens` 1행 → 홈으로 보낸 뒤 운영 SQL 로 그 계정에만 첨부 없는 시험 우편 1통 insert(mail id 6, 하루 뒤 만료) → 몇 초 안에 알림 "You've got mail! / There's news in your mailbox."(에뮬레이터가 영어라 영어 문구, 채널 cattris_main, tag mail). 캡처 `Games/CatTris/.tmp_push_mail_emulator_20261216.png`.

- `res://tests/test_push.tscn` → `ALL TESTS PASSED` (2026-12-15): 2분 안이면 예약 안 함 · 낮은 그대로 · 22시 → 다음날 8시 · 새벽 2시 → 그날 8시 · 8시 정각 그대로 · 줄어든 행동력 → 알림 하나(시각 = 가득 찰 시각) · 제목 번역 · 앞으로 오면 지움 · 가득이면 없음 · 끄면 없음·저장 · 첫 판 뒤 로비에서 권한 한 번만.
- **에뮬레이터 (2026-12-16, Android 14 x86_64, 디버그 APK)**: 앱 실행 → 채널 `cattris_main`("Game alerts") 생성 → 홈으로 나가면 1001번 예약 → 20초 뒤 알림 "Energy is full! / Your cats are waiting. Come climb a round!" 이 뜸(dumpsys notification 으로 확인). 나갔다가 4초 만에 돌아오면 `cancel(1001)` 로 지워져 알림이 뜨지 않음. Firebase 는 설정 파일 없이 로드만 되고 앱은 정상.
  - 시험용 문(디버그 빌드에서만): 실행 인자 `--push-test=<초>` 나 파일 `user://push_test_sec` 가 있으면 행동력과 상관없이 그 초 뒤로 건다 — `adb shell "run-as com.wonderwheel.cattris sh -c 'echo 20 > files/push_test_sec'"` 후 앱을 열고 홈으로. 권한은 `adb shell pm grant com.wonderwheel.cattris android.permission.POST_NOTIFICATIONS`.
- 캡처: `res://tests/mobile_shots.tscn -- --mobile --only=settings --notify-row --audit --sizes=1080x1920,1080x2400,1080x1620` → 설정 게임 묶음 `알림 [켜기|끄기]`, 간격 검사 0건 (2026-12-15).
