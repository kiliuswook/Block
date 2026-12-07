# 냥이 그림 검토 · 재생성 방법

| 항목 | 값 |
|---|---|
| 최종 수정일 | 2026-12-07 |
| 게임 버전 | 0.1.0 |
| 검토 페이지 | 클로드 아티팩트 "캣트리스 냥이 그림 검토" https://claude.ai/artifact/7dh6atDbFF4GhdUqpjR3Hp (원더 전용, slug `35b65161-3be9-4bd1-91b4-35e0011ade57`) |
| 페이지 만들기 | `python tools/cat_review.py build` → `.tmp_shots/cat_review/` (index.html · data.json · img/*.webp 200장), 페이지 원본 `tools/cat_review_page.html` |
| 재생성 목록 | `python tools/cat_review.py regen docs/art/cat_review/marks.json` → `docs/art/cat_review/regen_plan.md` · `regen_jobs.json` |

## 1. 검토 페이지

게임이 쓰는 냥이 그림 **50종 × 4단계 = 200장**(`shared/assets/cats/charNN_t0~t3.png`)을 그대로 보여 준다. 잠금·사망용 회색 그림(`gray/`)은 이 그림에서 자동으로 만들어지므로 따로 검토하지 않는다. 냥이는 프레임 애니메이션이 없고(움직임은 코드 변형) 단계 그림 4장이 전부다.

- 거르기: 출시 순위(1순위 20 · 2순위 26 · 3순위 4 · 전체), 상태(안 본 것 · 잘못 · 괜찮음).
- 그림을 누르면 크게 열린다. 잘못된 자리를 누르면 번호 핀이 찍히고(그림 안 비율 좌표 x·y 0~1) 번호마다 메모를 적는다. 그림 전체 메모, `괜찮음`/`잘못됨`, `이전 단계 겹쳐 보기`(앞 단계를 색을 돌려 반투명하게 겹친다 — 단계 사이에 몸이 달라진 곳을 찾기 쉽다)가 있다.
- 저장: 아티팩트 데이터베이스 `marks/<charNN>-t<단계 0~3>` 문서 하나가 그림 하나다. `{char, stage(0~3), status: ok|bad, pins: [{x, y, note}], note, at}`. 저장소에 닿지 않으면 그 기기 브라우저에만 남고, 아래 `표시한 내용 전부 복사` 버튼으로 같은 JSON 을 얻는다.
- 체크 결과 읽기: 클로드가 아티팩트 db 의 `marks` 모음을 내려받아 `docs/art/cat_review/marks.json` 에 저장하고 `regen` 을 돌린다.

## 2. 냥이별로 그림이 만들어진 길

고치는 자리가 냥이마다 다르다. `regen_jobs.json` 의 `pipe`·`fix_target`·`rebuild` 가 이 표를 따른다.

| pipe | 냥이 | 그림의 원본 | 게임 그림 만들기 | 잘못을 고치는 곳 |
|---|---|---|---|---|
| `base` | 01~06 (크림·까망·치즈·잠꾸러기·마법사·회색) | 컨셉 시트 `리소스/CATTRIS_Char_Sheet.png` (원화가 손그림) | t0 = 시트 완성본, t1~t3 = t0 + 소품 레이어 `shared/assets/cats/parts/charNN/` → `python tools/base_stages.py` | 1단계면 t0 그림, 2~4단계면 그 단계 소품 레이어(`layout.json` 의 단계) |
| `parts` | 1순위 드라이브 14종 (08·10·11·13·17·22·24·26·27·28·33·34·38·44) | 드라이브 확정 그림 (07~16 은 `리소스/drive_chars/alt/`, 17~ 은 `리소스/drive_chars/`) | t0 = 원본 1단계, t1~t3 = t0 + `리소스/drive_chars/stage_parts/charNN_part1~3.png` → `python tools/stage_parts.py NN` | 1단계면 원본 1단계(→ `import_drive_cats.py NN` 뒤 `stage_parts.py NN`), 2~4단계면 그 단계 파츠 png |
| `drive` | 그 밖의 드라이브 30종 (2·3순위, 07~50 중) | 같은 드라이브 확정 그림, 한 장에 4단계 | `python tools/import_drive_cats.py NN` (배경 지우고 캔버스 맞춤) | 그 단계 그림 자체 (원본 시트의 그 칸) |

파츠를 오려 낸 방법·알려진 차이(앞발 덮기, 24 붕대, 34 기사 등)는 [../content/drive_cats.md](../content/drive_cats.md) "단계 파츠" 절.

## 3. 재생성 순서 (원더가 체크를 마치고 진행을 말한 뒤)

1. `marks.json` 저장 → `python tools/cat_review.py regen docs/art/cat_review/marks.json`. `regen_plan.md` 를 원더에게 보여 주고 장수·크레딧을 알린다.
2. 그림마다 힉스필드 편집(기본 `gpt_image_2_5`, quality medium, 1:1 — 단계 파츠를 만들 때와 같은 설정, 장당 0.5크레딧 기록)에 **참조 그림 두 장**을 넣는다: 잘못된 게임 그림(`game_image`)과 그 냥이 1단계 몸(`body_ref`, 몸·얼굴을 1단계와 맞추기 위해). 프롬프트는 `regen_jobs.json` 의 `prompt`(잘못된 곳 메모를 영어로 다듬어 넣는다). 생성 전에 `balance` 와 `get_cost` 로 총비용을 확인한다.
3. 결과를 내려받아 직접 열어 보고, pipe 에 맞게 넣는다:
   - `drive`: 고친 단계 그림을 원본 크기·자리에 맞춰 원본 시트의 그 칸에 넣거나(원본은 바꾸기 전 사본을 `리소스/drive_chars/_before_regen/` 에 둔다) 캔버스 422×437 그림으로 바로 `charNN_tT.png` 에 넣고 `gray/` 를 `import_gen_cats.grayscale` 로 다시 만든다.
   - `parts`: 2~4단계는 파츠만 남긴 그림(마젠타 지우기 프롬프트, drive_cats.md 의 틀)을 다시 뽑아 `stage_parts/charNN_partK.png` 를 바꾸고 `stage_parts.py NN`. 1단계를 고치면 2~4단계가 모두 그 몸을 쓰므로 4장 모두 다시 확인한다.
   - `base`: 소품 레이어 png 를 고치고 `base_stages.py`. 레이어 자리(`layout.json`·`cat_layouts.gd`)를 건드렸으면 두 곳 모두.
4. `--import` → `python tools/image_budget.py` → 다시 `--import`(밉맵 끔·큰 그림 손실 압축 — `docs/systems/build_size.md`), `python tools/cat_review.py build` 로 검토 페이지를 다시 올려 원더가 같은 자리를 다시 본다(고친 그림의 체크는 지우지 않고 `status` 를 다시 보게 둔다).
5. 이 문서와 drive_cats.md 에 생성 기록(모델·설정·프롬프트·쓴 크레딧·job id)을 남긴다.

## 4. 기록

- 2026-12-06: 검토 페이지 처음 만듦(200장). 체크 대기.
- 2026-12-06: 원더가 1순위 일부를 체크(22·26·33 소품 잘림·뭉개짐)한 뒤 Claude 가 나머지를 먼저 검수해 200장 모두 표시했다(메모 머리 `[Claude 검수]`). 잘못 19장 = 9종: 22·24·26·27·28·33·34·38 의 3·4단계(든 소품이 앞발 옆에서 외곽선 없이 잘리거나 번짐 — `part2` 를 오릴 때 앞발에 가려 있던 소품 옆선이 없고, 1단계 몸과 비슷한 색을 지운 자리가 번짐), 44 의 2~4단계(도토리 모자가 반투명해 머리 선이 비침 + 잎 주머니 가장자리). 나머지(드라이브 30종·기본 6종·08·10·11·13·17)는 이상 없음. 고칠 곳은 `stage_parts/charNN_part2.png` 9장 + `char44_part1.png` 1장 = 10장(소품을 앞발에 가리지 않은 온전한 모양으로 다시 뽑기).
- 2026-12-06: 원더가 "진행해줘" → 고칠 10장(`stage_parts/char22·24·26·27·28·33·34·38·44_part2.png`, `char44_part1.png`)을 힉스필드로 다시 그려 넣고 `stage_parts.py 22 24 26 27 28 33 34 38 44` → 19장(`charNN_t2·t3`, 44 는 `t1~t3`) + `gray/` 갱신, `--import`(밉맵 확인). 검토 페이지에 새 그림을 올리고 이 19장의 체크를 지워 다시 "안 본 것"으로 돌렸다.
  - 모델·설정: `gpt_image_2_5`, quality medium, 1k, 1:1, `background: transparent`, use_unlim 끔. 입력은 게임 4단계 그림(흰 바탕) 1장.
  - 프롬프트 틀: `Edit this image: keep ONLY <소품>, at exactly the same position and size. Draw it COMPLETE and solid: any part of it hidden behind the cat's round white front paws must be drawn in fully, with a clean continuous thick black outline all around it, solid flat cartoon colors, fully opaque, the same style and colors as now. Remove everything else - the cat's body, head, face, ears, front paws, tail, other accessories and the white background - leaving a fully transparent background. No shadow, no glow, no halo, no blur around it. Do not move, resize or redesign it.` 소품별 전문·job id 10개는 `cat_review/regen_2026-12-06.json`.
  - 크레딧: 채택한 투명 묶음 10장 = 10크레딧(1634.91 → 1624.91). 그 전에 마젠타 바탕으로 뽑은 10장은 소품 둘레 색 번짐·검은 바탕 3장으로 버렸다(그 묶음의 크레딧은 기록 없음, 같은 값이면 10).
  - 넣는 법: 결과 알파 128 이상으로 소품 범위를 자르고 `clip((a-128)*2)` 로 가장자리를 다시 세운 뒤, 게임 그림 위에서 배율·자리를 템플릿 정합(cv2 TM_SQDIFF + 마스크)으로 찾아 422×437 캔버스에 붙였다. 앞발 덮기는 `stage_parts.py` 그대로.
- 2026-12-07: 원더가 08 선장 3단계 소품 주변 뭉개짐을 지적 → 보물 상자(`char08_part2`)가 앞발 옆에서 노랗게 번지고, 2단계부터 모자(`char08_part1`) 양옆에 외곽선 없는 갈색 귀 조각이 흐리게 붙어 있었다. 원본 PNG(압축 전)에서 이미 보여 손실 압축(build_size.md 2.2절) 탓이 아니라 파츠를 오린 방식 탓이다. 12-06 과 같은 방법(투명 배경 재생성 → 정합)으로 두 장을 다시 그려 넣고 `stage_parts.py 08` → `char08_t1~t3` + `gray/` 갱신. 검토 페이지 08 의 2~4단계 체크를 지움. 새 모자는 귀를 덮지 않아 1단계 몸의 귀(외곽선 있음)가 모자 양옆에 보이고, 상자는 조금 좁다. 크레딧 2(장당 1). 요청·job id 는 `cat_review/regen_2026-12-07_char08.json`.
- 2026-12-07: 원더가 11 팔레트 3단계 뭉개짐 지적 → 팔레트·붓(`char11_part2`)이 앞발 옆에서 외곽선 없이 흐렸다. 같이 본 17 단서는 사냥 모자(`char17_part1`)가 반투명해 귀·무늬가 비쳤다. 두 장을 같은 방법으로 다시 그려 넣고 `stage_parts.py 11 17` → `char11_t2·t3`, `char17_t1~t3` + `gray/`. 검토 페이지 체크 지움. 크레딧 2. 새 단서 모자는 예전보다 조금 작아 머리 위 모서리가 보인다. 요청·job id 는 `cat_review/regen_2026-12-07_char11_17.json`. 남은 오려 낸 파츠는 10·13 뿐이고(그림자 칼·띠, 왕자 망토·왕관), 지금 보기엔 비침·번짐이 없다.
- 2026-12-07: 원더가 "완장 캐릭터 3단계" 뭉개짐 지적(완장 찬 냥이는 없어 13 왕자로 봄) → 흰 털 깃·망토(`char13_part2`)가 앞발 옆에서 회색으로 번지고 끊겨 있었다. 같은 방법으로 다시 그려 넣고 `stage_parts.py 13` → `char13_t2·t3` + `gray/`. 검토 페이지 13 의 3·4단계 체크를 지움. 첫 시도(망토를 통째로 그림)는 깃이 둘로 갈라지고 붉은 망토가 몸 가운데를 덮어 버렸고, 깃을 한 줄 띠로·망토는 양옆 좁은 띠로 적은 프롬프트로 두 장 다시 뽑아 첫 장을 썼다. 크레딧 3. 요청·job id 는 `cat_review/regen_2026-12-07_char13.json`. 남은 오려 낸 파츠는 10(그림자 칼·띠)과 13 의 왕관(part1)이다.
- 2026-12-07: 원더가 17 단서 3단계도 같은 문제라고 지적 → 돋보기(`char17_part2`)가 앞발 옆에서 테두리가 흐리고 손잡이 끝이 번져 있었다. 같은 방법으로 다시 그려 넣었다. 새 손잡이가 몸 아래로 8px 삐져나와 1단계 몸 실루엣(`char17_t0` 알파) 안쪽만 남기고 잘랐다(잘린 끝은 오른 앞발 밑). `stage_parts.py 17` → `char17_t2·t3` + `gray/`. 크레딧 2(두 장 뽑아 첫 장 사용). 요청·job id 는 `cat_review/regen_2026-12-07_char17_p2.json`.
- 2026-12-07: 원더가 28 드라큘 3단계 망토 위치 개선 요청 → 12-06 에 다시 그린 망토가 리본처럼 가슴 위로 올라가 앞발을 덮고 입 바로 밑까지 와 있었다(원본 `28_Vampire.png` 의 02 CAPE 는 어깨에 선 깃 + 몸 양옆으로 내려오는 망토, 가슴·앞발은 그대로 보인다). 힉스필드로 두 장 다시 뽑았지만 둘 다 리본 모양으로 바뀌고 자리도 흘러서 쓰지 않았다. 대신 원본 02 CAPE 판을 1단계 몸에 맞춰(배율 0.548, BASE 판 정합) 그 판의 진홍·검정 픽셀만 색으로 골라 망토를 잘랐다(입·송곳니 칸 제외, 진홍이 든 덩어리만, 원본 해상도에서 자른 뒤 줄임 — 그래서 예전 오리기처럼 번지지 않는다). 그 위에 1단계 앞발을 파츠 안에 얹어 앞발이 망토 위에 오게 했다. `stage_parts.py 28` → `char28_t2·t3` + `gray/`. 쓴 크레딧 2(못 쓴 시도), 요청·job id 는 `cat_review/regen_2026-12-07_char28.json`.
- 2026-12-07: 원더가 34 기사 2단계부터 파츠 확인 요청 → 투구(`char34_part1`)의 양옆 볼 가리개가 오려 낸 그대로라 외곽선이 흐리고 속이 비쳐 몸 무늬가 보였고, 오른쪽 가리개 끝이 네모나게 잘려 있었다. 방패(part2, 12-06 재생성)와 꼬리(part3)는 이상 없었다. 투구를 같은 방법(게임 2단계 그림 입력 → 투명 배경 재생성 → 정합)으로 다시 그려 넣고 `stage_parts.py 34` → `char34_t1~t3` + `gray/`. 두 장 뽑아 둘째 장(볼 가리개가 수염 줄까지 오는 것) 사용, 크레딧 2. 요청·job id 는 `cat_review/regen_2026-12-07_char34.json`.
- 2026-12-07: 28 망토를 바꾸며 `gray/char28_t2.png` 가 50 KB 를 넘어 `image_budget.py --check` 가 실패했다 → `image_budget.py` 로 .import 를 손실 WebP 0.9 로 맞추고 `--import`. **냥이 그림을 다시 만들면 `python tools/image_budget.py --check` 를 꼭 돌린다**(파일 크기가 50 KB 선을 넘나들면 .import 규칙이 바뀐다).
