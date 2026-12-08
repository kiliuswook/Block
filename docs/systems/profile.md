# 프로필 · 업적 트로피

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-08 |
| 게임 버전 | 0.1.0 |
| 적용 | 모바일 세로만 (PC·가로는 그대로) |
| 트로피 정의·판정 | `core/autoload/achievements.gd` (`Achv.TROPHIES`, `trophy_has`, `trophy_progress`, `set_shown`, `shown`) |
| 건 트로피 저장 | `GameState.trophy_shown` (save.json `trophy_shown`, 3칸) |
| 프로필 팝업 | `mobile/ui/profile_popup.gd` (bm_popup 틀, 카드 900×1400) |
| 트로피 진열장 | `mobile/ui/achievements_panel.gd` (`_make_shelf`, `_draw_trophy_info`) |
| 서버 | `server/supabase/ops/profile_trophies.sql` (운영 적용용), 같은 내용이 `server/supabase/schema.sql` 끝 절 · 클라이언트 `Cloud.push_profile()` / `Cloud.fetch_profile()` |
| 그림 | `shared/assets/ui/trophy/tr_<key>.png` 10장 — [../art/trophies.md](../art/trophies.md) |
| 캡처 | `res://tests/profile_shots.tscn -- --sizes=1080x2400 --out=...` → `trophy_shelf` · `trophy_info` · `trophy_locked` · `profile_mine` · `profile_pick` · `profile_user` |

2026-12-08 원더: "업적을 통해 업적 트로피를 얻게, 10개 정도, 뽐내기용이라 얻기 어렵게. 내 프로필에 3개 걸고, 랭킹에서 다른 유저 아이콘을 누르면 그 유저 프로필과 트로피, 주간 랭킹 역대 기록을 본다."

## 1. 업적 트로피

- 이름은 **업적 트로피**다. 4인 대전의 "트로피"(점수)·컵 등급과 헷갈리지 않게, 그림도 컵이 아니라 **블록 받침대 위 냥이 조각상**이다.
- 트로피는 업적 줄기의 **마지막 단계**를 채우면 생긴다(따로 받는 버튼 없음, 상태형 — 이미 채운 사람은 바로 갖는다). 업적 보상(캔·냥이 카드)과 별개다.
- 게임 초기화로 지우지 않는다(`trophy_shown`도 남긴다) — 업적 해금 기록(`GameState.achv`)과 같다.

| id | 이름 | 조건 (Claude 가 정한 제안값 — 원더 확인 대기) | 업적 단계 |
|---|---|---|---|
| TR_PLAY | 전설의 단골 | 게임 2,000판 하기 | PLAY_2000 |
| TR_HEIGHT | 구름 위 냥이 | 무한의 계단 200층 오르기 | HEIGHT_200 |
| TR_CLIMB | 계단 마라토너 | 무한의 계단 누적 10,000층 | CLIMB_10000 |
| TR_STAGE | 스테이지 정복자 | 스테이지 모드 LEVEL 20 도달 | STAGE_20 |
| TR_SCORE | 점수의 제왕 | 스테이지 모드 500,000점 | SCORE_500000 |
| TR_LINES | 줄 지우기 장인 | 줄 10,000개 지우기 | LINES_10000 |
| TR_CATS | 냥이 도감 완성 | 냥이 20종 모으기 | CATS_20 |
| TR_GRADE | 최고 단계 냥이 | 냥이 하나를 4단계까지 | GRADE_4 |
| TR_LEVEL | 전설의 고인물 | 계정 레벨 50 | LEVEL_50 |
| TR_MASTER | 업적 마스터 | 업적 단계 전부 채우기 (`done_count() >= total()`) | — |

- 목표 숫자는 업적 줄기 마지막 단계 값이라, 업적 수치를 바꾸면 트로피 조건도 같이 바뀐다(문구의 `{n}`도 그 값).
- 진행은 `trophy_progress(id)` = (지금 값, 목표). 얻은 트로피는 늘 가득으로 보인다.

## 2. 트로피 진열장 (업적 화면 맨 위)

- 업적 화면 목록 맨 위 카드: `업적 트로피 n/10` 알약 + "프로필에 3개까지 걸 수 있어요" + 5×2 칸.
- 얻은 칸은 노란 바탕 + 그림, 못 얻은 칸은 회색 실루엣 + 자물쇠.
- 칸을 누르면 상세 창: 큰 그림(못 얻었으면 어둡게 + 자물쇠) · 이름 · 조건 · 진행 바 · "얻었어요! 프로필에 걸어 뽐내 보세요." / "아직 얻지 못했어요". 아무 데나 누르면 닫힌다.

## 3. 프로필 팝업

여는 곳:
- **내 프로필**: 위 바 프로필 카드(예전에는 닉네임 창이 떴다). 이름 바꾸기는 프로필 안 `이름 바꾸기` 버튼 → 닉네임 창 → 닫히면 프로필로 돌아온다.
- **다른 유저**: 랭킹 팝업의 줄(얼굴·이름 어디든) 누르기. 줄의 ▶(리플레이)는 그대로 리플레이다. 내 줄을 누르면 내 프로필.

| 자리 | 내용 |
|---|---|
| 머리 | 아바타(대표 냥이 얼굴) · 이름 · `Lv.n   업적 트로피 n/10` (+ 내 프로필이면 `이름 바꾸기`) |
| 대표 트로피 | 3칸. 내 프로필은 칸을 눌러 고르기 화면으로(빈칸은 `+ 트로피 걸기`), 남의 프로필의 빈칸은 `비어 있음` |
| 고르기 화면 | 10개 격자, 얻은 것만 누를 수 있다. 다른 칸에 건 것을 고르면 그 칸은 비워진다. `빼기`(지금 칸 비우기) · `뒤로` |
| 주간 랭킹 기록 | 모드별 최고 순위 한 줄 + 지난 주들 목록(최근 40줄): `11월 30일 주` · 모드 알약 · (1~3위 메달) `24위 / 182명` · 기록 |

- 다른 유저 프로필은 서버 `get_profile`로 받는다(받는 중 `불러오는 중...`, 실패 `프로필을 불러오지 못했어요`). 오프라인·봇 보드·시험 실행에서는 같은 사람이면 늘 같은 가짜 프로필(`mock_profile`)을 보인다.
- 내 프로필은 이름·냥이·트로피를 기기 값 그대로 쓰고, 주간 기록만 서버에서 받는다. 서버가 없으면 "서버에 연결되면 주간 랭킹 기록이 보여요."

## 4. 서버 (Supabase `cattris`)

- `profiles` (user_id, name, cat, level, shown[3], trophies[], updated_at): 로그인한 누구나 읽기, 자기 행만 쓰기. 트리거가 user_id = auth.uid(), shown 3개·trophies 20개 상한, level 범위를 지킨다.
  - 클라이언트는 세이브를 올릴 때(`Cloud.push_save` 끝) `push_profile()`로 바뀐 경우에만 올린다. 트로피는 신뢰 모델 A(기기가 주인)라 서버가 다시 검증하지 않는다 — 뽐내기용이라 받아들인 위험.
- `week_ranks` (user_id, week_id, mode, rank, value, players): 주간 보드 **전체 순위**를 주마다 남긴다. `scores` 의 주간 행은 8주 뒤 지워지므로 따로 둔다.
  - `record_week_ranks(w)` 를 cron `cattris-weekly-history`(일요일 15:10 UTC = 월요일 0시 10분 KST)가 지난 주에 돌린다.
  - 처음 적용할 때 남아 있는 주간 행(약 8주)으로 채운다(backfill).
- `get_profile(p_user)` → JSON {id, name, cat, level, shown, trophies, weeks(최근 40)}. 프로필 행이 아직 없으면 랭킹 행의 이름·냥이로 채운다.
- **운영 적용**: 2026-12-08 Claude 가 Supabase SQL Editor 에서 `server/supabase/ops/profile_trophies.sql` 을 실행했다(week_ranks 1주 29행 채움, cron `cattris-weekly-history` 일 15:10 UTC). profiles 는 앱이 세이브 백업 뒤 올리므로 새 빌드 유저부터 찬다.

## 5. 남은 일

- 트로피 조건 수치 원더 확인.
- 트로피를 새로 얻은 순간의 알림 연출은 없다(진열장에서만 보인다).
- 랭킹 줄 말고 대전 결과 화면 등에서도 프로필을 열지는 정하지 않았다.
