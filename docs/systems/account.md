# 계정 로그인 (구글 · 애플) · 기록 동기화

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-17 (세이브 파일 안전 쓰기·백업 읽기 · 올린 세이브가 거절되면 서버 세이브 받기 + 이 기기 결제 다시 넣기 — 코드리뷰, 3절) · 2026-12-15 (정식 출시: 로그인 플러그인이 없는 앱 빌드는 계정 줄을 숨김) · 2026-12-04 |
| 게임 버전 | 1.0.0 |
| 상태 | **2026-12-15 정식 출시 1.0.0 앱(Android·iOS)에는 로그인 플러그인(`CatTrisAuth`)이 없어 설정의 `계정` 묶음(제목·줄·버튼)을 통째로 숨긴다** — `mobile_platform.gd` `sign_in_providers()` 가 플러그인이 없으면 빈 목록(시험용 `--auth-buttons`), `settings_panel.gd` 가 계정 줄이 숨으면 묶음 제목도 숨김. 기록은 익명 계정으로 계속 서버에 남는다. 2026-12-04 서버 연결. **모바일 웹판 구글 로그인 켜짐**(구글 OAuth 앱이 '테스트 중'이라 등록한 테스트 사용자만). 애플·앱(Android·iOS) 로그인 플러그인은 아직 — 아래 6절 |
| 코드 | `core/autoload/cloud.gd`(계정 연결 절) · `core/scripts/settings_panel.gd`(계정 줄) · `platform/platform_base.gd`·`mobile/mobile_platform.gd`(`sign_in_providers`·`native_sign_in`) · `mobile/ui/title_mobile.gd`(돌아왔을 때 설정 다시 열기) · `server/supabase/schema.sql`(`delete_my_account`) |
| 테스트 | `res://tests/test_cloud.tscn` (계정 읽기·오류 판정·리디렉트 주소 읽기) · `res://tests/mobile_shots.tscn -- --mobile --only=settings,set_account*` |

원더 요청(2026-12-04): 설정 화면에 계정 인증을 넣고 게임 데이터가 그 계정에 동기화되게. 구글 로그인은 어디서나, 애플 로그인은 iOS 에서만.
"메일 인증"은 인증번호 메일이 아니라 구글·애플 계정 로그인으로 읽었다.

## 1. 한눈에

- 게임을 처음 켜면 가입 없이 **게스트(익명 계정)** 가 생긴다(전부터 있던 동작). 기록은 저장 5초 뒤 서버에 백업된다.
- 설정 > 계정에서 `구글로 계속하기`(iOS 는 `Apple로 계속하기`도)를 누르면 그 구글·애플 계정을 **지금 게스트 계정에 연결**한다.
  계정 id 가 그대로라 기록·랭킹이 그대로 이어지고, 이제 다른 기기·앱 재설치 뒤에도 같은 계정으로 불러올 수 있다.
- 다른 기기에서 같은 구글 계정으로 로그인하면 "저장된 기록을 불러올까요?"를 묻고, `불러오기`를 누르면 그 기기의 게스트 기록이 계정 기록으로 바뀐다.
- 모바일 세로 화면에만 보인다(PC·스팀 설정에는 없다).

## 2. 설정 화면 (세로)

`규칙` 줄 아래, 게임 초기화 위.

| 상태 | 계정 줄 글자 | 버튼 | 안내 문구 |
|---|---|---|---|
| 게스트 | `게스트 (이 기기에만 저장)` | `구글로 계속하기` (+ iOS 는 검정 `Apple로 계속하기`, 나란히) | 계정을 연결하면 폰을 바꾸거나 앱을 다시 깔아도 냥이와 기록을 이어서 할 수 있어요. |
| 연결됨 | `구글 · 메일` / `애플 · 메일` | `로그아웃` · `계정 삭제`(빨간 글자) | 기록이 이 계정에 저장돼요. 다른 기기에서 같은 계정으로 로그인하면 이어서 할 수 있어요. |

결과는 화면 아래 안내 줄에 한 번 뜬다: 연결함 / 기록을 불러옴 / 서버 준비 중(서버 설정 없음) / 이 버전에서는 아직 로그인할 수 없음(기기 로그인 플러그인 없음) / 연결 실패.
문구 키는 `shared/locale/ui.csv` 의 `SET_ACCOUNT_*`.

확인 팝업(딤 + 흰 카드 + [취소][확인]):

| 팝업 | 확인 버튼 | 하는 일 |
|---|---|---|
| 저장된 기록을 불러올까요? | `불러오기`(초록) | 그 계정으로 로그인 → 서버 기록으로 이 기기 기록을 바꾸고 타이틀을 새로 연 뒤 설정을 다시 띄운다. 취소하면 게스트 그대로 |
| 로그아웃 | `로그아웃`(초록) | 마지막 기록을 올리고 로그아웃 → **이 기기 기록을 지우고** 처음 상태의 게스트로 새로 시작(계정 기록은 서버에 남는다) |
| 계정 삭제 | `삭제하기`(빨강) | 서버의 계정·세이브·랭킹·보상을 지우고(`delete_my_account`) 이 기기 기록도 지운다. 되돌릴 수 없다 (App Store 심사 5.1.1(v) 요건) |

## 3. 동기화 규칙

- 세이브는 `save.json` 통째로 서버 `saves` 한 행, `rev` 가 큰 쪽이 최신(예전 그대로). 앱을 켤 때 서버 `rev` 가 더 크면 받아 온다.
- 연결(link)은 계정 id 가 바뀌지 않으므로 세이브를 옮길 일이 없다. 연결 직후 한 번 올린다.
- 이미 기록이 있는 계정으로 **바꿔 들어갈 때**는 `rev` 와 상관없이 서버 기록을 받는다(`pull_save(true)`) — 사용자가 `불러오기`로 고른 일이기 때문이다. 서버에 그 계정 기록이 아직 없으면 지금 기록을 올린다.
- 기록을 받아 오면(`Cloud.save_pulled`) 모바일 타이틀은 화면을 새로 연다(예전엔 받아도 화면이 옛 값이었다).
- 바꿔 들어가면 버려진 게스트 계정의 서버 행은 그대로 남는다(정리 안 함).
- **올린 세이브가 서버에 들어갔는지 확인 (2026-12-17 코드리뷰)**: 서버 트리거 `saves_guard` 는 올린 `rev` 가 서버 것보다 크지 않으면 조용히 옛 행을 지키고 2xx 를 준다. 예전 앱은 이것을 성공으로 보고 `cloud_rev` 를 올려, 다음 올리기가 다른 기기의 더 새 세이브를 덮었다(기기 두 대에서 진행 손실). 지금 `Cloud.push_save()` 는 `Prefer: return=representation` 으로 서버에 남은 행의 `rev` 를 돌려받아(`saved_rev()`) 내 `rev` 가 아니면 **서버 세이브로 갈아 끼운다**(`_take_newer_save()` — 덮어쓰지 않는다). 그때 이 기기에만 있던 결제 기록(`iap_orders`, 서버 세이브에 같은 토큰·거래 번호가 없는 것 — `lost_orders()`)의 캔·골드(라면 세트는 파츠도)는 `Bm.regrant_orders()` 가 다시 넣고, VIP 기간·패키지 카드·첫 구매 표시는 `load_game()` 이 큰 값으로 합친다. 그 뒤 합친 세이브를 서버 `rev`+1 로 올린다. **이 기기에서 그 사이 번 골드·카드 같은 다른 진행은 서버(다른 기기) 쪽을 따른다** — 두 기기를 동시에 쓸 때만 생긴다. 결제 기록 이름은 `GameState.order_key()`(플레이 = 구매 토큰, App Store = 거래 번호 — 예전에는 토큰만 봐서 App Store 기록끼리 합칠 때 빠졌다).
- **기기 세이브 파일 안전 쓰기 (2026-12-17 코드리뷰)**: `GameState.write_save_text()` 가 `save.json.tmp` 에 다 쓰고 길이를 확인한 뒤에야 본 파일을 갈아 끼운다(`DirAccess.rename_absolute`). 갈아 끼우기 전 본 파일은 `save.json.bak` 으로 남는다. 읽을 때(`read_save_dict()`)는 본 파일이 없거나 JSON 이 아니면 `.bak` → `.tmp` 순서로 읽는다. 쓰는 도중 앱이 꺼지거나 저장 공간이 모자라 세이브가 깨져 처음 상태로 돌아가던 위험을 막는다. 클라우드에서 받은 세이브를 쓸 때(`Cloud._adopt_save`)도 같은 함수를 쓴다.

## 4. 계정 연결 흐름 (구현)

**네이티브(Android·iOS)**: `Cloud.link_account(p)` → 임의 nonce 를 만들어 sha256 을 `Platform.native_sign_in(p, nonce_hash)` 에 넘김 → 플러그인이 기기 로그인 창에서 id_token 을 받아 옴 →
`POST /auth/v1/token?grant_type=id_token` 에 `link_identity: true` 와 지금 토큰을 실어 연결. 서버가 `identity_already_exists` 를 돌려주면 `pending_conflict` 로 두고 팝업 → `confirm_switch()` 가 같은 id_token 으로(연결 없이) 로그인한다.

**웹(모바일 웹판 `m/`)**: 리디렉트 방식.
- 연결: `GET /auth/v1/user/identities/authorize?provider=…&redirect_to=<지금 페이지>&skip_http_redirect=true` 로 받은 주소로 이동.
- 전환: `/auth/v1/authorize?provider=…&redirect_to=<지금 페이지>` 로 이동.
- 떠나기 전에 localStorage `cattris_oauth` 에 `link:google` / `switch:google` 을 적고, 돌아오면 `Cloud.sync()` 가 주소 뒤 `#access_token=…` 또는 `error_code=identity_already_exists` 를 읽어 처리한 뒤 주소를 깨끗이 지운다. 처리가 끝나면 타이틀이 설정을 다시 열어 결과를 보인다.

**플러그인 계약** (`mobile/mobile_platform.gd`): 엔진 싱글턴 `CatTrisAuth` 에 `signIn(provider, nonce_hash)` 와 시그널 `sign_in_finished(result: Dictionary)`.
result 는 `{"id_token", "access_token"(있으면)}` 또는 `{"error": "cancel"|…}`. 싱글턴이 없으면 `unsupported`.
**아직 플러그인은 없다** — Android 는 Credential Manager(구글 ID 토큰), iOS 는 AuthenticationServices(애플) + 구글 로그인 SDK 로 만들어야 하고, Android 는 내보내기를 gradle 빌드로 바꿔야 한다.

## 5. 보이는 수단

| 플랫폼 | 수단 |
|---|---|
| Android 앱 | 구글 (플러그인 전까지 누르면 "이 버전에서는 아직 로그인할 수 없어요") |
| iOS 앱 | 애플 · 구글 (iOS 내보내기 프리셋 아직 없음) |
| 모바일 웹판 | 구글 |
| PC·스팀 | 계정 줄 없음 |

## 6. 설정 현황 (2026-12-04)

| 할 일 | 상태 |
|---|---|
| Supabase 프로젝트 `cattris` (ref `snwhurmwwthfydtsvyaf`, 원더휠 조직, 무료) · `schema.sql` 실행 | 완료. `project.godot` 에 주소·anon 키(공개 값) 넣음 |
| Authentication: 익명 로그인 · Manual linking · Site URL/Redirect URL `https://kiliuswook.github.io/Block/m/**` | 완료 |
| Google Cloud 프로젝트 `cattris-game`: OAuth 동의 화면(외부, 테스트 중) · 웹 클라이언트 `CatTris Supabase Web`(JS 원본 `https://kiliuswook.github.io`, 리디렉션 `https://snwhurmwwthfydtsvyaf.supabase.co/auth/v1/callback`) | 완료. 테스트 사용자 1명(원더휠 계정) |
| Supabase Google 공급자 켜기(웹 클라이언트 ID·비밀번호) | 완료 |
| 구글 OAuth 앱 게시(테스트 중 → 프로덕션) | 남음. 브랜딩에 홈페이지·개인정보처리방침 주소가 있어야 게시 버튼이 켜진다. 게시 전엔 테스트 사용자만 로그인된다 |
| Android·iOS 구글 클라이언트, Apple Services ID·키 | 남음 (앱 플러그인과 함께) |

비밀값: DB 비밀번호는 허브 `.secrets/cattris_supabase_db_password.txt`(게임은 안 씀). 구글 웹 클라이언트 비밀번호는 Supabase 에만 있다(필요하면 GCP 에서 새로 발급).

남은 일:
1. 앱 패키지 이름 확정 (지금 내보내기 설정은 `com.cattris.game`) — Android 구글 로그인 클라이언트가 패키지 이름과 서명 키 SHA-1 에 묶인다.
2. Android·iOS 로그인 플러그인(`CatTrisAuth`)과 그 플랫폼용 구글 클라이언트 ID(Supabase Google 공급자의 Client IDs 에 쉼표로 더하기).
3. 애플: App ID 에 Sign in with Apple, Services ID·키(.p8) → Supabase Apple 공급자.
4. 구글 OAuth 앱 게시(브랜딩에 홈페이지·개인정보처리방침 주소).
