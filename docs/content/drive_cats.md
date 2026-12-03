# 드라이브 확정 냥이 (char17~char50 34종 + char07~16 새 그림)

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-03 |
| 게임 버전 | 0.1.0 |
| 데이터 | `core/autoload/game_state.gd` `CATS` · `core/scripts/custom_cat.gd` `CHARS` · 이름·소개 `shared/locale/content.csv` (`CAT_<KEY>`, `CAT_<KEY>_DESC`) |
| 그림 | `shared/assets/cats/charNN_t0~t3.png` + `gray/` (완성 렌더만, 파츠 레이어 없음) |
| 원본 | `리소스/drive_chars/NN_<Name>.png`, 07~16번 새 그림은 `리소스/drive_chars/alt/NN_<Name>.png` (`.gdignore` — 게임에 안 들어간다) |
| 변환 | `python tools/import_drive_cats.py [번호 ...]` → 점검 그림 `.tmp_shots/drive_cats_sheet.png` |

구글 드라이브 캐릭터 작업 폴더의 **"확정"** 폴더(01~50번)에서 가져왔다(2026-12-02). 01~16번은 이미 게임에 있는
냥이(크림~음메)와 같은 캐릭터라 빼고, **17~50번 34종**만 넣었다.

## 최종 선택 순위 (2026-12-03 원더)

선택 페이지(후보 50종 × 4단계)에서 원더가 고른 결과다. **50종 전부 남긴다**(미정 0). `*`는 드라이브 새 그림을 고른 냥이(07~16번 전부 새 그림을 골랐다).
**출시 계획 (2026-12-03 원더 결정)**: 첫 출시에는 **1순위 20종만** 넣고, 2순위(26종)·3순위(4종)는 **이후 업데이트**로 추가한다.
**게임 반영 (2026-12-03)**: 2·3순위 30종은 `core/scripts/custom_cat.gd`의 `LATER_CHARS`(그림 id 목록)에 올라 있고, 거기 있는 냥이는 캐릭터 목록(`all_cats()`)·키캡 뽑기 풀·선택 뽑기(`keycap_cats()`, `can_pick_gacha()`)·나만의 냥이 꾸미기 재료(`my_sources()`)·인트로 연출에서 빠진다. 판정은 `GameState.is_later_cat(id)`. 데이터(`CATS`·`CHARS`·번역·그림)와 세이브의 키캡·꾸미기 기록은 그대로 두고 `has_cat()`도 참이라 아무것도 지워지지 않는다. 미출시 냥이를 고르고 있던 세이브는 불러올 때 좌석이 크림으로, 대표 캐릭터는 비움으로 돌아간다. **업데이트 때는 `LATER_CHARS`에서 그 냥이의 그림 id를 지우기만 하면 다시 나온다.** 랭킹의 냥이 번호는 `CATS` 순서를 쓰므로 `CATS`에서 항목을 빼거나 순서를 바꾸지 않는다.
- 지금 뽑기에 나오는 골드 키캡 냥이는 18종(1순위 20종 − 유니크 마법사·회색)이고, 전원 만렙까지 18 × 104 − 26 = **1,846장**이다.

| 순위 | 수 | 냥이 |
|---|---|---|
| 1순위 | 20 | 01 크림, 02 까망, 03 치즈, 04 잠꾸러기, 05 마법사, 06 회색, 08 선장*, 10 그림자*, 11 팔레트*, 13 왕자*, 17 단서, 22 락스타, 24 붕대, 26 새싹, 27 삐빅, 28 드라큘, 33 온천, 34 기사, 38 매표, 44 도토리 |
| 2순위 | 26 | 07 제빵사*, 12 딸기*, 14 써니*, 15 보슬*, 18 우편, 19 붕붕, 20 소방, 23 퐁당, 25 생일, 29 찰칵, 30 탐험, 31 송이, 32 마에스트로, 35 카우보이, 36 아이스크림, 37 테니스, 39 버터, 40 캐러멜, 41 안내, 42 심야, 43 뚝딱, 45 레모네이드, 46 도예, 47 비행, 48 푸딩, 49 라떼 |
| 3순위 | 4 | 09 코스모*, 16 음메*, 21 버섯, 50 별지기 |

## 규칙

- 전부 **골드 키캡 뽑기 풀**(`unlock: keycap`)이다. 유니크(캔)는 없다. 해금·등급은 다른 냥이와 같다(키캡 A~Z 한 바퀴마다 등급 +1, 등급 1~4 = 그림 1~4단계).
- **나만의 냥이 꾸미기 재료가 아니다** — 파츠 레이어 그림이 없어서 `CHARS`의 파츠는 백지 몸통(`BLANK_CHAR`)에 몸·귀 색만 이 냥이 것이고 `tiers`는 비어 있다. 그래서 데려와도 꾸미기 목록에 새 파츠가 생기지 않는다. 드라이브에 단계별 파츠 묶음(zip)이 있어 나중에 레이어로 옮길 수 있다.
- 능력치·특성은 **가안**이다(특성마다 같은 값). 몸·귀 색(`body`/`ear`)은 키캡 바탕·잠금 실루엣에 쓰이며 그림에서 잰 값이다.

| 특성 | speed | jump | dash | weight | push |
|---|---|---|---|---|---|
| 밸런스 | 1.00 | 1.00 | 1.00 | 1.00 | 2 |
| 질주본능 | 1.12 | 1.00 | 1.06 | 0.92 | 2 |
| 헤비급 | 0.93 | 0.96 | 1.00 | 1.26 | 3 |
| 꿈나라 | 0.96 | 1.08 | 0.96 | 0.92 | 2 |
| 묵직점프 | 0.94 | 1.05 | 0.92 | 1.18 | 3 |
| 마법사 | 1.00 | 1.03 | 1.10 | 0.90 | 3 |

## 목록

| 번호 | id | 이름 (ko / en) | 특성 | 1st → 2nd → 3rd (그림 단계) | 몸 / 귀 색 | 원본 파일 |
|---|---|---|---|---|---|---|
| char17 | detective | 단서 / Clue | 밸런스 | 사냥 모자 → 돋보기 → 꼬리 | `bba697` / `8a7464` | `17_Detective.png` |
| char18 | postal | 우편 / Post | 질주본능 | 우체부 모자 → 우편 가방 → 꼬리 | `aad4f5` / `7fb0dc` | `18_Postal.png` |
| char19 | bee | 붕붕 / Buzz | 꿈나라 | 더듬이 → 날개 → 꼬리 | `fdd180` / `754b2b` | `19_Bee.png` |
| char20 | firefighter | 소방 / Blaze | 헤비급 | 소방 헬멧 → 소방 호스 → 꼬리 | `c15f40` / `8a3e2a` | `20_Firefighter.png` |
| char21 | mushroom | 버섯 / Shroom | 꿈나라 | 버섯 갓 → 도토리 가방 → 꼬리 | `c2d3af` / `98ad86` | `21_Mushroom.png` |
| char22 | rockstar | 락스타 / Riff | 질주본능 | 분홍 모히칸 → 일렉 기타 → 꼬리 | `5c5c5c` / `3a3a3a` | `22_Rockstar.png` |
| char23 | diver | 퐁당 / Splash | 묵직점프 | 물안경·스노클 → 조개 → 꼬리 | `1d5872` / `123d52` | `23_Diver.png` |
| char24 | mummy | 붕대 / Wrap | 헤비급 | 머리 붕대 → 몸 붕대 → 꼬리 | `b7a6bf` / `8e7c9a` | `24_Mummy.png` |
| char25 | birthday | 생일 / Party | 밸런스 | 고깔모자 → 선물 상자 → 꼬리 | `faaea0` / `e88a7c` | `25_Birthday.png` |
| char26 | gardener | 새싹 / Sprout | 밸런스 | 밀짚모자 → 꽃 화분 → 꼬리 | `ebac60` / `c9823f` | `26_Gardener.png` |
| char27 | robot | 삐빅 / Bleep | 마법사 | 안테나 → 하트 화면 → 꼬리 | `b8c2cd` / `7d8b99` | `27_Robot.png` |
| char28 | vampire | 드라큘 / Fang | 마법사 | 박쥐 머리띠 → 망토 → 꼬리 | `6a2556` / `4a173c` | `28_Vampire.png` |
| char29 | photographer | 찰칵 / Snap | 질주본능 | 헌팅캡 → 카메라 → 꼬리 | `6a88a8` / `4e6a88` | `29_Photographer.png` |
| char30 | explorer | 탐험 / Trek | 묵직점프 | 탐험모 → 지도 → 꼬리 | `98613d` / `6e4227` | `30_Explorer.png` |
| char31 | snowman | 송이 / Flurry | 꿈나라 | 실크햇 → 목도리·단추 → 꼬리 | `fbfcfd` / `cbe0f4` | `31_Snowman.png` |
| char32 | conductor | 마에스트로 / Maestro | 밸런스 | 은빛 가발 → 나비넥타이·지휘봉 → 꼬리 | `2c2c2b` / `1c1c1c` | `32_Conductor.png` |
| char33 | onsen | 온천 / Steamy | 꿈나라 | 머리 수건 → 나무 바가지 → 꼬리 | `e3a875` / `c4864f` | `33_Onsen.png` |
| char34 | knight | 기사 / Sir Paw | 헤비급 | 투구 → 발바닥 방패 → 꼬리 | `6b7791` / `4f5a72` | `34_Knight.png` |
| char35 | cowboy | 카우보이 / Howdy | 질주본능 | 카우보이 모자 → 스카프·올가미 → 꼬리 | `d1986b` / `a8714a` | `35_Cowboy.png` |
| char36 | icecream | 아이스크림 / Scoop | 꿈나라 | 민트 아이스크림 → 아이스크림 컵 → 꼬리 | `fea0a5` / `e97a82` | `36_IceCream.png` |
| char37 | tennis | 테니스 / Ace | 질주본능 | 머리띠 → 라켓·공 → 꼬리 | `a6b88b` / `82956a` | `37_Tennis.png` |
| char38 | cinema_clerk | 매표 / Ticket | 밸런스 | 매표원 모자 → 팝콘 → 꼬리 | `fdf4e3` / `db813c` | `38_RetroCinemaClerk.png` |
| char39 | butter_popcorn | 버터 / Butter | 꿈나라 | 팝콘 머리 → 팝콘 통 → 꼬리 | `fdf6e0` / `fdcf5b` | `39_ButterPopcorn.png` |
| char40 | caramel_popcorn | 캐러멜 / Caramel | 헤비급 | 캐러멜 팝콘 머리 → 팝콘 통 → 꼬리 | `fdf2db` / `cd7934` | `40_CaramelPopcorn.png` |
| char41 | usher | 안내 / Usher | 밸런스 | 벨보이 모자 → 빨간 재킷 → 꼬리 | `f6efe4` / `4f4641` | `41_CinemaUsher.png` |
| char42 | moviegoer | 심야 / Midnight | 꿈나라 | 3D 안경 → 팝콘 → 꼬리 | `ede8e8` / `716376` | `42_NightMoviegoer.png` |
| char43 | carpenter | 뚝딱 / Hammer | 헤비급 | 작업 모자 → 공구 벨트 → 꼬리 | `fef5e2` / `bb6a31` | `43_Carpenter.png` |
| char44 | acorn_fairy | 도토리 / Acorn | 마법사 | 도토리 모자 → 나뭇잎 가방 → 꼬리 | `fdf4e5` / `c7875a` | `44_AcornForestFairy.png` |
| char45 | lemonade | 레모네이드 / Lemon | 질주본능 | 레몬 조각 → 레모네이드 → 꼬리 | `fdf5e4` / `fdd44d` | `45_Lemonade.png` |
| char46 | potter | 도예 / Clay | 밸런스 | 헌팅캡 → 앞치마·항아리 → 꼬리 | `fdfdfd` / `fd7944` | `46_Potter.png` |
| char47 | aviator | 비행 / Wings | 묵직점프 | 비행 고글 → 비행 재킷 → 꼬리 | `fefefe` / `5479af` | `47_Aviator.png` |
| char48 | cherry_pudding | 푸딩 / Pudding | 꿈나라 | 체리 푸딩 모자 → 푸딩 → 꼬리 | `fcfcfc` / `fbb701` | `48_CherryPudding.png` |
| char49 | barista | 라떼 / Latte | 밸런스 | 베레모 → 앞치마·라떼 → 꼬리 | `fefefe` / `bf8c64` | `49_Barista.png` |
| char50 | astronomer | 별지기 / Stargazer | 마법사 | 별 베레모 → 망원경 → 꼬리 | `fefefe` / `ccbae8` | `50_MoonAstronomer.png` |

- 43(목수)·44(도토리 요정)·45(레모네이드)는 "확정" 폴더에 한 장짜리 컨셉 그림만 있어서, 같은 날 만든 옆 폴더의 단계+파츠 시트(`Stages_Parts`)에서 단계 줄을 썼다. 원본의 컨셉 그림은 `리소스/drive_chars/concept/`.
- 38~45번 원본은 단계와 파츠가 한 장에 있는 시트라 변환 도구가 위쪽 단계 줄만 잘라 쓴다(`CROP_TOP`).

## 변환 방법

흰 배경 시트라 테두리에 닿은 밝은 영역을 배경으로 지우고(외곽선이 닫혀 있어 몸 안의 흰색은 남는다), 가장 큰 연결 성분 네 개를 단계 1~4로, 그 세로 범위 안의 작은 조각(장식)은 가까운 판에 붙이고, 제목·라벨 글자는 버린다. 몸통 폭·발 위치를 `import_gen_cats.py`와 같은 방식(`body_fit`)으로 재서 기존 캔버스(278×293 + 사방 72px)에 맞춘다. 34종 × 4단계 모두 캔버스 안에 들어온다(잘림 없음). 새로 뽑은 뒤엔 `--import` → `.import`의 `mipmaps/generate=true` 확인.

## 겹쳐서 뺀 것 / 남은 일

- 01~16번(크림·까망·치즈·잠꾸러기·마법사·회색·제빵사·선장·코스모·그림자·팔레트·딸기·왕자·써니·보슬·음메)은 이미 게임에 있어 새 냥이로 넣지 않았다. 01~06번은 드라이브 확정 폴더에 그림이 없어 지금 그림 그대로다.
- **07~16번 그림 교체 (2026-12-03)**: 원더가 10종 모두 드라이브 새 그림을 골라, 완성 렌더 `char07~16_t0~3.png`(+`gray/`)를 드라이브 그림으로 바꿨다(`import_drive_cats.py`가 `alt/`도 읽는다, 잘림 없음). id·이름·능력치·단계별 소품 순서는 그대로다. **파츠 레이어(`parts/char07~16/`, `gen_layouts.gd`)는 예전 Higgsfield 그림에서 뽑은 것 그대로**라, 나만의 냥이 꾸미기 재료와 `원본 냥이` 프리셋은 예전 모습이다. 디자인 냥이는 색을 바꾸지 않으므로 게임 화면에는 새 그림만 나온다. 예전 그림 원본은 `리소스/new_chars/`에 남아 있다.
- 뽑기 경제: 골드 뽑기 냥이가 14종 → 48종이 되어 전원 만렙까지 약 1,430장 → **약 4,966장**(48 × 104 − 크림 첫 바퀴 26)이 필요하다. 가격·확률은 그대로 두었다.
- 확인 캡처: 캐릭터 변경 화면 세로 `.tmp_shots/char_select/m_drive_*.png`.
