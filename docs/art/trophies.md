# 업적 트로피 그림

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-08 |
| 쓰는 곳 | [systems/profile.md](../systems/profile.md) — 업적 진열장 · 프로필 대표 트로피 |
| 게임 파일 | `shared/assets/ui/trophy/tr_{play,height,climb,stage,score,lines,cats,grade,level,master}.png` (256px 투명 PNG, 50 KB 넘는 것은 `image_budget.py` 손실 WebP) |
| 원본 | `Games/CatTris/art_src/trophies_hf_20261208/raw_0..9.png` · 확인판 `sheet.png` |
| 변환 | `python make.py <dev 경로>` (흰 배경 지우기·정사각 맞춤, `cut_lib.py`) |

## 생성 기록 (힉스필드, 2026-12-08)

- 모델 `gpt_image_2_5`, 비율 1:1, quality medium, 참조 그림 1장(media `c1b617a3-a09b-495a-81b1-30c0a25c0ee1`, 지금 UI 블록 스킨 그림 — 톤 맞춤용).
- 프롬프트 틀: "trophy figurine (not a cup) … on a chunky square toy-block pedestal, <색> pedestal, blank golden plaque" + 평면 스티커 톤 꼬리말(굵은 잉크 외곽선·흰 배경·글자 없음). 컵 모양은 4인 대전 등급 그림과 겹쳐서 피했다.
- 10장 모두 한 번에 쓸 만했다(다시 뽑기 없음). 쓴 크레딧 약 6.5 (893.85 → 887.35).

| # | 파일 | 모티프 · 받침 색 | job id |
|---|---|---|---|
| 0 | tr_play | 게임기 든 냥이 · 빨강 | 45634f07-3c35-4037-9268-2cc42b5e5421 |
| 1 | tr_height | 블록 탑 위 구름 냥이 · 하늘 | 3514db51-1f04-46bb-9196-80fcb3db7c71 |
| 2 | tr_climb | 블록 계단 + 발자국 · 초록 | c6c515db-1bc3-41f3-ac02-66f14ca998b7 |
| 3 | tr_stage | 블록 성 · 주황 | 28363f49-8692-4d99-98f3-141b6489b0b4 |
| 4 | tr_score | 왕관 · 보라 | cf46e0dc-cbfe-4cbf-8ea2-a92fa3a2047f |
| 5 | tr_lines | 한 줄 블록 + 반짝임 · 청록 | 39feb6db-8747-417d-ad32-74f3d21a42eb |
| 6 | tr_cats | 냥이 앨범 · 분홍 | d0fb6665-905e-4343-9d9f-38f1cc2276f8 |
| 7 | tr_grade | 망토 왕관 냥이 · 남색 | 6540def2-e680-45ed-ad63-d9a868181022 |
| 8 | tr_level | 별 화환 · 청록 | 7b9dd195-f383-4859-a6d3-1f832c178a83 |
| 9 | tr_master | 날개 단 무지개 보석 · 무지개 | cc8027a6-8234-43c2-9671-a1394e245cef |
