class_name EscapeBoard
extends Node2D
## 우물 보드: 테트로미노가 화면 위에서 플레이어의 열을 따라다니다가, 카운트다운이
## 끝나면 자유낙하해 격자에 박힌다. 플레이어는 쌓인 블록을 밟고 오른다. 떨어지는
## 블록에 깔리면 사망. SHAPES/KICKS/COLORS는 Board에서 재사용한다.
## 모드는 둘뿐이다 — 스테이지 모드(밀폐 우물 + 레벨 클리어 셔터)와 무한의 계단
## (카메라 추적 + 상승하는 용암). 둘 다 우물이 사방으로 막혀 있어서, 예전
## 스토리 모드가 쓰던 옆벽 출구(문)는 함께 걷어 냈다.

enum PieceState { TRACKING, FALLING, LANDED }
# 값은 GameState.MODE_* 와 1:1 — 내린 모드(0 스토리 · 2 2P 대전 · 4 피크닉)
# 자리는 남은 모드의 번호가 흔들리지 않게 비워 둔다.
enum Mode { ENDLESS = 1, CLASSIC = 3 }

const CatSprite := preload("res://core/scripts/cat_sprite.gd")
const UiKit := preload("res://core/scripts/ui_kit.gd")
const Weapons := preload("res://core/scripts/weapons.gd")
const Fx := preload("res://core/scripts/fx_sheet.gd")  # 이펙트 스프라이트 시트 (2026-12-19, docs/systems/fx_sprites.md)

const COLS := 10
const PIT_ROWS := 20  # actual well height, every mode — standard tetris
const CELL := 64.0
## 가로 화면 우물 틀 (피그마): 안쪽 여백 10(우물 색) + 테 8(#121a2e), 모서리 20.
## 화면 픽셀 기준 — 보드 배율로 나눠 그린다.
const FRAME_PAD := 10.0
const FRAME_W := 8.0
const FRAME_OUT := FRAME_PAD + FRAME_W
const TRACK_TIME_BASE := 5.0
const TRACK_TIME_MIN := 2.0
## 새 블록이 나온 뒤 이 시간 동안은 낙하 키로 놓을 수 없다 — 급하게 연타하다
## 다음 블록까지 줄줄이 떨어뜨리는 사고를 막는다.
const DROP_LOCK_TIME := 1.0
## --- 간편 규칙 (모바일, `simple`) — docs/systems/simple_rules.md ---
## 따라오던 블록이 냥이 머리 위에 서서 이만큼 머물면 스스로 떨어진다 (초).
const HOVER_DROP_TIME := 1.0
## 냥이가 움직여 블록이 다시 따라가야 하면 머문 시간을 처음부터 다시 센다.
const HOVER_RESET_ON_MOVE := true
## 떨어지기로 정해지면 블록이 그 자리에 멈춰 이만큼 경고한 뒤 떨어진다 (초) — 냥이가 피할 시간.
const DROP_DELAY := 1.0
## 경고 연출 중 머무는 단계가 차지하는 몫 (나머지는 피할 시간 동안 차오른다)
const HOVER_FX_SHARE := 0.3
## 머리로 받아 한 칸 깨뜨린 뒤 다음 칸까지 (초) — 위로 줄줄이 뚫리지 않게.
const HEAD_BREAK_COOLDOWN := 0.35
## --- 턴 규칙 (모바일 기본, `turn`) — docs/systems/turn_rules.md ---
## 블록 차례(냥이 멈춤, 좌우 = 블록 한 칸, 점프 = 놓기) → 냥이 차례(놓은 블록이 닿을 때까지).
## 턴 규칙의 난이도 = 플레이 시간 하나 (2026-12-04 원더: 스테이지·무한 같은 규칙, 체감되게).
## 플레이 PACE_STEP_TIME초마다 한 단계(pace), PACE_MAX에서 멈춘다. 단계마다
##   블록 차례 제한 시간 = TURN_TIME_BASE × TURN_TIME_RATE^pace (바닥 TURN_TIME_MIN, BASE 0 = 제한 없음)
##   한 칸 낙하 간격     = FALL_INTERVAL_BASE × TURN_FALL_RATE^pace (바닥 TURN_FALL_MIN)
## 단계가 오르는 순간 "속도 UP!" 배너·소리·흔들림으로 알린다. 높이·LEVEL은 여기에 끼지 않는다.
const PACE_STEP_TIME := 20.0
const PACE_MAX := 10
const TURN_TIME_BASE := 6.0
const TURN_TIME_RATE := 0.88
const TURN_TIME_MIN := 3.0  # 2026-12-06 원더: 블록 옮길 시간은 최소 3초 (예전 1.8)
const TURN_FALL_RATE := 0.86
const TURN_FALL_MIN := 0.12  # 2026-12-04 원더: 0.07 → 0.12 (고속 단계에도 냥이가 움직일 시간)
## 턴 규칙: 놓은 블록이 박히고(줄 지우기까지) 다음 블록이 나오기 전 냥이가 더 움직이는 시간 (초).
## 깔릴 위험이 없는 시간이라 자리 잡기·머리 받기에 쓴다 (2026-12-04 원더, 0 = 없음).
const TURN_LAND_GRACE := 0.6
## 블록 차례에 좌우를 누르고 있으면 이만큼 뒤부터 TURN_MOVE_REPEAT마다 한 칸씩 (초).
## 냥이만 조작하는 판(no_spin): 블록은 앞 블록이 닿기를 기다리지 않고 이 간격마다 새로 나온다 (2026-12-09 원더).
## 간격 = 처음 값 × 비율^pace(플레이 20초마다 한 단계, 최대 10단계), 바닥 아래로는 줄지 않는다. 값은 작업자 제안값.
const SPAWN_GAP_BASE := 2.0
const SPAWN_GAP_RATE := 0.9
const SPAWN_GAP_MIN := 0.8
## 한 줄 탑 막기 (2026-12-10 원더 "한라인으로 너무 길게 올라오는 경우에만 다른 위치로 블록이 생성"):
## 무작위로 고른 열에 떨어지면 그 블록 꼭대기가 바로 옆 열(낮은 쪽, 벽 쪽은 한쪽만) 쌓인 높이보다
## 이 칸 수를 넘게 솟는 자리면, 그렇지 않은 열 중에서 다시 무작위로 고른다. 그런 열이 없으면 처음 고른 그대로.
## 값은 작업자 제안값 (I 세로 한 개 = 4칸은 허용, 그 위에 또 쌓이면 막힘). docs/systems/no_spin.md 5절
const TOWER_MAX := 4
const TURN_MOVE_DELAY := 0.2
const TURN_MOVE_REPEAT := 0.08
## 차례가 바뀔 때 뜨는 작은 띠의 길이 (초).
const TURN_TAG_TIME := 0.9
## 무입력 자동 낙하(0.5초)는 뺐다 (2026-12-03 원더 2차). 블록 차례는 `바로 내리기`
## (낙하 키 soft_drop — 화면 DropButton · 키보드 S·↓) 또는 제한 시간(turn_time)으로 끝난다.
const TRACK_STEP := 0.07
const FALL_INTERVAL_BASE := 0.26
const FALL_INTERVAL_MIN := 0.1
const LINE_SCORES := [0, 100, 300, 500, 800]
const CRUSH_MARGIN := 6.0
## 사망 판정 봐주기 (2026-12-10 원더 "사망 판정을 너프 — 폭탄이 터지거나 블록에 깔리는 경우 살짝 걸쳤을 때는
## 봐주도록", docs/systems/kind_hits.md). 모바일 규칙 판(kind_hits)만. 냥이 몸 50px 의 가장자리 이만큼은
## 걸쳐도 죽지 않는다 — 몸 안쪽(가운데 18px·22px 네모)에 닿아야 죽는다. 값은 제안값.
const KIND_CRUSH := 16.0  # 블록·방해 칸에 깔림 — 밀어낼 곳이 없어도 이만큼 덜 겹쳤으면 산다
const SIDE_ESCAPE := 25.0  # 봐주기 판: 위에서 내려온 블록이 몸을 이만큼(반)까지 덮었을 때만 옆으로 밀려나 산다
const KIND_BOMB := 14.0  # 폭탄 3×3 — 예전엔 한 픽셀만 걸쳐도 즉사
const SOFT_DROP_FACTOR := 4.0
const DROP_DOUBLE_TAP := 0.3
const BREAK_SCORE := 20
const BREAK_FX_TIME := 0.3
# 골드 블록: 떨어지는 블록 네 칸 중 하나에 금이 박혀 나온다. 직접 부딪혀 깨거나
# 줄로 지우면 제값(ORE_VALUE)을, 레벨 클리어 셔터가 쓸어 가면 절반만 준다 —
# "제때 먹어라"가 낮게 쌓기(빈 줄 보너스)와 같은 방향을 보게 하는 값이다.
const ORE_CHANCE := 0.10  # 이 확률로 블록 하나에 금이 박힌다
const ORE_GARBAGE_CHANCE := 0.35  # 스테이지 방해 블록 줄마다 금 한 칸이 섞일 확률
const ORE_VALUE := 20  # 직접 깨기 · 줄 클리어
const ORE_SWEEP_VALUE := 10  # 셔터가 쓸어 간 몫 (절반)
const ORE_FX_TIME := 0.6  # 금이 사방으로 튀는 연출 길이
const ORE_SPARKS := 9
const LOCK_GRACE := 0.7  # landed piece stays shovable this long before locking
const HEIGHT_SCORE := 10
const VIEW_BELOW := 620.0  # how far below the camera center the pit stays drawn
const ENDLESS_SPAWN_AHEAD := 9  # piece spawns this many cells above the camera cell
const SPAWN_CLEARANCE := 4  # next piece hovers at least a box height above loose pieces
const LAVA_START_OFFSET := CELL * 3.0
const LAVA_SPEED_BASE := 8.0
const LAVA_SPEED_STEP := 2.0
const LAVA_SPEED_MAX := 45.0
# 모바일(세로·Play PC 가로 — clear_floors 가 켜진 판) 용암은 조금 더 빠르다 (2026-12-06 원더
# "난이도 조금 더 어렵게"): 시작 8→10, 단계 2→2.4, 상한 45→48 px/s. 스팀·웹 PC 는 위 값 그대로.
const LAVA_SPEED_BASE_M := 10.0  # (2026-12-07 전 값 — 지금 모바일은 아래 LAVA_CURVE_M)
const LAVA_SPEED_STEP_M := 2.4
const LAVA_SPEED_MAX_M := 48.0
## 모바일 무한 난이도 곡선 (2026-12-07 원더 "200층도 무난 — 첫 허들 50층, 100층부터 고수 대결").
## [층, 용암 px/s] 점 사이를 곧게 잇고 마지막 점 뒤로는 마지막 기울기로 계속 오른다(상한 없음).
## 층 = 화면의 층수(best_height, 줄로 얻은 층 포함) — 예전처럼 실제로 오른 높이만 세면 바닥에서
## 줄만 지워 층을 버는 판은 난이도가 영영 1단계였다. docs/systems/endless_difficulty.md
## 시뮬레이션(tests/endless_sim) 기준: 보통 봇 51~60층(가운데 57), 고수 봇 94~103층(가운데 100)에서 끝난다.
const LAVA_CURVE_M := [[0, 12.0], [20, 20.0], [40, 30.0], [50, 38.0], [100, 48.0], [150, 64.0], [200, 80.0]]
## 블록 차례에도 용암이 냥이 차례의 이 비율로 오른다 (2026-12-07 — 예전엔 블록 차례에 용암이
## 멈춰 생각할 시간이 공짜였다). 턴·냥이 조준 같은 값. 1.0 이면 보통 봇이 34층에서 끝나 너무 세다.
const LAVA_BLOCK_RATE := 0.6
var lava_curve_m: Array = LAVA_CURVE_M  # 시뮬레이션(tests/endless_sim)이 바꿔 끼운다
var lava_block_rate := -1.0  # -1 = 규칙에서 정한다 (_lava_block_rate)
## --- 무한 폭탄 (2026-12-08 원더: "무한모드에 방해 요소로 폭탄 블록") — docs/systems/endless_bomb.md ---
## 무한의 계단 고유 규칙(스테이지·대전에는 없다). 모바일 규칙 판(`bombs`, main.gd 가 세로·Play PC 에서 켠다)만.
## 주기마다 화면 위에서 예고 → 떨어져 쌓인 블록 위에 앉고(격자 칸 BOMB) → BOMB_FUSE초 뒤 3×3을 부순다.
## 시계(주기·낙하·심지)는 냥이가 움직일 수 있을 때만 흐른다 — 턴 규칙의 블록 차례(냥이가 멈춤)에는 멎는다.
const BOMB := "B"
const BOMB_FIRST_FLOOR := 10  # 이 층부터 떨어진다 (몸풀기 구간은 없음)
const BOMB_FIRST_DELAY := 4.0  # BOMB_FIRST_FLOOR에 닿고 첫 폭탄까지 (초)
## [층, 다음 폭탄까지 초] 점 사이를 곧게 잇고 마지막 점 뒤로는 마지막 값 (작업자 제안값)
## 2026-12-09 원더 "폭탄 블록의 생성 시간은 지금보다 더 짧게" — 24·18·13·9초 → 14·11·8·6초 (약 0.6배)
const BOMB_CURVE := [[10, 14.0], [50, 11.0], [100, 8.0], [200, 6.0]]
const BOMB_WARN := 1.0  # 떨어지기 전 그 열 위에서 깜빡이는 예고 (초)
const BOMB_FALL := 7.0 * CELL  # 낙하 속도 (px/s)
const BOMB_FUSE := 3.0  # 앉은 뒤 터지기까지 (초, 원더 지정)
const BOMB_MAX := 3  # (2026-12-09 간격을 줄이며 2 → 3) 판 위에 한꺼번에 있을 수 있는 폭탄 수 (떨어지는 것 포함)
const BOMB_REACH := 2  # 떨어질 열 = 냥이 열 ± 이 칸 안에서 무작위
const BOMB_CHAIN := 0.12  # 폭발에 휘말린 다른 폭탄은 이만큼 뒤 따라 터진다
## 폭발(3×3)에 냥이가 휘말리면: "knock" = 튕겨 날아감(쓰러지지 않음) / "kill" = 쓰러짐.
## 2026-12-09 원더 "폭탄이 터지면 즉시 사망처리" (12-08 의 튕김을 뒤집음).
const BOMB_CAT := "kill"
const BOMB_KNOCK := Vector2(520.0, -760.0)  # 튕김 속도 (가로는 폭탄 반대쪽)
const BOOM_TIME := 0.5  # 폭발 그림이 부풀었다 사라지는 시간
var bombs := false  # 판 규칙 (main.gd `_rules_now`)
var bomb_gap_scale := 1.0  # 시뮬레이션(tests/endless_sim --bomb-gap=)이 주기를 늘이고 줄인다. 0 = 폭탄 없음
var bomb_t := BOMB_FIRST_DELAY  # 다음 폭탄까지 남은 시간
var bomb_drops: Array = []  # [열, 윗변 y(px), 남은 예고 초, 머리에 닿은 뒤에만 남은 심지 초] — 예고 중·떨어지는 중
var bomb_fuse := {}  # Vector2i(격자의 BOMB 칸) -> 남은 심지 초
var jelly_hazards = null  # Optional mobile renderer. Legacy effects keep their two-field format.
var booms: Array = []  # [중심, 경과] — 폭발 그림 (REC_FX_ARRAYS 로 리플레이에도 남는다)
var bomb_count := 0  # 이 판에 터진 폭탄 수 (시험·기록용)
## 판 방해 요소 셋(가시 블록·번개·불덩이, 2026-12-09) — core/scripts/hazards.gd, docs/systems/hazards.md.
## 판 규칙: 대전(battle_board)·협동(coop_main)만 켠다.
const HAZARDS := preload("res://core/scripts/hazards.gd")
var hazards := false
var haz: Node2D  # hazards.gd (켜질 때 자식으로 붙는다)
# --- 냥이 무기 (2026-12-09 원더, docs/systems/weapons.md) ---------------------
## 판 규칙 (main.gd `_rules_now` — 휴대폰 판. 대전·협동도 켠다)
var weapons := false
var weapon_id := ""  # 이 판에 들고 나온 무기 ("" = 맨손 — 버튼도 없다)
var held_weapon := ""  # 냥이가 들고 있는 그림 — 판은 weapon_id, 리플레이는 기록 규칙의 무기
var weapon_lv := 0
var weapon_cd := 0.0  # 남은 쿨타임 (초). 판 시작 = 쿨타임 가득에서 돈다 (Weapons.start_cooldown, 2026-12-20 원더)
var plants: Array = []  # 째깍 폭탄 [칸(Vector2i), 남은 초, 단계] — 놓은 자리에 붙어 있다가 터진다 (2026-12-20)
var weapon_hits: Array = []  # 발사체가 닿을 차례를 기다리는 타격 [남은 초, 칸(Vector2i) 또는 떨어지는 블록 한 칸({"lp": 블록, "i": 모양 칸 번호})]
var weapon_shots: Array = []  # 빔 연사: 아직 안 나간 발 [남은 초, 사거리(px), 쏜 냥이] (2026-12-15)
var _gear_fx_levels: Array = []  # Art only. Preserve the four-field replay format.
var wfx: Array = []  # [무기 번호, 시작점, 끝점, 경과] — 발사체·타격 그림 (REC_FX_ARRAYS 로 리플레이에도 남는다)
var weapon_breaks := 0  # 이 판에 무기로 부순 칸 수 (시험·기록용)
var weapon_uses := 0  # 이 판에 쓴 횟수
var weapon_chain := 0  # 갈고리: 쿨타임 전에 이어 쓸 수 있는 남은 횟수
var weapon_chain_t := 0.0  # 갈고리: 이어 쓰기 남은 시간 (지나면 쿨타임)
var _wpn_dirty := false  # 무한: 이번 사격으로 부서진 칸이 있다 — 타격이 다 끝나면 위가 내려앉는다
const WFX_HOLD := 0.22  # 발사체가 닿은 뒤 그림이 남는 시간
const PAW_FX_TIME := 0.32  # 근접 타격 그림 시간
const PAW_WINDUP := 0.06  # 근접: 휘두르고 닿기까지
const HOOK_FX_HOLD := 0.32  # 갈고리: 박힌 뒤 줄이 남는 시간 (끌려가는 동안)
const REVIVE_CLEAR_ABOVE := 3  # 부활: 냥이 머리 위 이 줄부터 위쪽 블록을 모두 지운다
const REVIVE_CLASSIC_ROWS := 8  # 부활(스테이지): 우물 위쪽 이만큼은 늘 비운다
const REVIVE_LAVA_GAP := 0.8  # 부활(무한): 용암을 발밑 LAVA_MAX_GAP 의 이 비율만큼 밀어낸다
const LAVA_MAX_GAP := 980.0  # lava never trails the player by more than this
const LAVA_PUSH := [0, 2, 5, 9, 15]  # endless: lava shoved down this many cells per clear size
# --- 피버타임 (무한의 계단 전용 스파이크) --------------------------------------
# 무한의 계단은 처음부터 끝까지 같은 리듬으로 조여 오기만 해서 "판이 뒤집히는
# 순간"이 없었다. 피버타임이 그 자리다. 게이지는 **시간으로는 절대 차지 않고**
# 무한에서 실제로 하는 짓 — 올라가기·블록 부수기·용암 발끝 세이브, 그리고
# (드물지만) 줄 클리어로만 찬다: 운이 아니라 실력이 터뜨린다.
#
# 발동하면 고양이가 중력도 블록도 무시하고 **저 혼자 솟구친다**. 짧고, 안전하고,
# 화려하다 — 조여 오던 판이 잠깐 통째로 사라지는 기분 전환이 이 연출의 전부다.
# 상승 경로에는 별이 지그재그로 깔려서, 좌우로 잘 훑으면 조금 더 높이 간다
# (`FEVER_BOOST_MAX`만큼 = 최대 3할 남짓. 가만히 있어도 대부분은 비슷하게 오른다).
# 끝나는 순간 발밑에 착지 발판을 깔아 준다 — 안 그러면 오른 만큼 도로 떨어져
# 용암에 빠지므로, "안전하게 벌었다"는 약속이 깨진다.
const FEVER_MAX := 100.0
const FEVER_CLIMB_GAIN := 3.0  # 최고 높이를 새로 갱신한 칸마다 (주 수입원)
const FEVER_BREAK_GAIN := 3.0  # 일반 블록을 직접 부쉈다 (대시·머리 박기)
const FEVER_LINE_GAIN := [0.0, 8.0, 20.0, 36.0, 60.0]  # 한 번에 지운 줄 수만큼
const FEVER_COMBO_GAIN := 5.0  # 콤보 한 단계마다 얹는다
const FEVER_ORE_GAIN := 6.0  # 금 한 칸을 직접 깨서 캤다
const FEVER_NEAR_GAIN := 18.0  # 발끝 세이브: 용암에 붙어 있는 동안 초당
const FEVER_NEAR_DIST := CELL * 2.2  # 발과 용암이 이보다 가까우면 "발끝"
const FEVER_TIME := 3.4  # 발동 지속 (초) — 짧게 끊어야 기분 전환으로 남는다
const FEVER_RISE := 560.0  # 최고 상승 속도 (px/s) ≈ 8.75칸/초
const FEVER_ACCEL_TIME := 0.5  # 이만큼에 걸쳐 최고 속도까지 붙는다 (가속이 있어야 빠르게 느낀다)
const FEVER_ZOOM := 0.94  # 발동 중 카메라를 살짝 당긴다 — 시야가 좁아지면 더 빨라 보인다
const FEVER_STEER := 1.35  # 상승 중 좌우 조작 배율 (별을 훑으러 다닐 만큼)
const FEVER_COIN_RATE := 16.0  # 하늘에서 쏟아지는 코인 수 (초당)
const FEVER_COIN_SEED := 14  # 발동 순간 하늘에 미리 깔아 두는 코인 수 (첫 프레임부터 비가 온다)
const FEVER_COIN_FALL := 300.0  # 코인 낙하 속도 (px/s) — 솟는 고양이와 마주 달려 더 빨라 보인다
const FEVER_COIN_SPREAD := 0.36  # 소나기 줄기가 좌우로 흔들리는 폭 (우물 폭 대비)
const FEVER_COIN_R := 22.0  # 먹는 판정 반지름
const FEVER_COIN_BOOST := 0.02  # 코인 하나마다 붙는 상승 속도 (비율)
const FEVER_BOOST_MAX := 0.35  # 다 주워도 여기까지 — "대부분 비슷하게" 오른다
const FEVER_COIN_GOLD := 8  # 코인 하나의 골드
const FEVER_LAVA_PUSH := 6  # 발동 순간 용암을 이만큼(칸) 밀어낸다
const FEVER_FLASH_TIME := 0.5  # 발동 순간의 섬광
# Classic level-clear shutter (Atari B-type): a steel curtain rolls down over
# the well, paying a bonus for every empty row it passes at the top, holds shut
# while the next level's board is dealt behind it, then rolls back up.
const SHUTTER_CLOSE_STEP := 0.075  # seconds per row on the way down
const SHUTTER_OPEN_STEP := 0.028  # the curtain snaps back up faster
const SHUTTER_HOLD := 0.4  # beat with the well fully covered
const SHUTTER_POP_TIME := 0.18  # the tally flares each time it ticks up
# Marathon creep (classic / endless): every stretch of survived play adds a
# gravity step on top of the mode's own ramp, so a long run keeps tightening.
const SPEED_CREEP_TIME := 45.0  # seconds of play per extra step
const SPEED_CREEP_MAX := 8  # the creep alone never exceeds this many steps

# --- 타격감(임팩트 연출) 상수 -------------------------------------------------
# 블록이 "무겁게" 느껴지도록 이동·회전·낙하·착지·줄 클리어마다 화면을 흔들고
# 잔상·먼지·파편·배너를 얹는다. 전부 보드 로컬 좌표로 그리므로 가로·세로 화면이
# 같은 코드를 쓴다 — 흔들림만 고정 우물은 노드 자리를, 무한은 카메라를 민다.
const SHAKE_MAX := 30.0  # 흔들림 진폭 상한 (화면 px)
const SHAKE_DECAY := 9.0  # 초당 감쇠 계수
const HITSTOP_MAX := 0.12  # 임팩트 프레임 상한 (초)
const SLIDE_TIME := 0.07  # 가로 한 칸 이동을 눈이 따라잡는 시간
const SPIN_SPEED := 16.0  # 회전 잔여 각도가 풀리는 속도 (rad/s)
const LAND_SQUASH_TIME := 0.22  # 착지 눌림이 펴지는 시간
const TRAIL_TIME := 0.22  # 낙하 잔상이 남는 시간
const DUST_TIME := 0.45
const SHARD_TIME := 0.7
const RING_TIME := 0.35
## 블록 착지 먼지 (모바일 세로, 2026-12-20 원더 "블록이 바닥에 닿을 때 이펙트가 어색해") — docs/systems/fx_sprites.md 4절.
## 떠 있는 충격 링 + 흩날리는 먼지 대신, 블록 양쪽 아래 모서리에서 바닥을 따라 굴러 나가는 먼지 시트(fx_land 6칸).
const LAND_FX_TIME := 0.42  # 6칸 ≈ 14fps
const LAND_FX_AX := 26.0  # 시트 한 칸(192×128) 안의 모서리 자리 x
const LAND_FX_GY := 108.0  # 시트 한 칸 안의 바닥선 y
const LAND_FX_H := 1.25  # 그릴 높이 = CELL × 이 값 × 세기 배율
const LAND_BOUNCE_TIME := 0.24  # 앉은 블록이 눌렸다 펴지는 시간 (떨어져 나간 블록 = loose 의 lt 로 잰다)
const ROW_FLASH_TIME := 0.3
const LOCK_FLASH_TIME := 0.16
const BANNER_TIME := 1.0
const FX_MAX := 200  # 먼지·파편 총량 상한 (웹 빌드 프레임 보호)

## 대전의 방해 줄 칸 종류 (mobile/battle/battle_board.gd). Board.COLORS 에 없어서 회색으로 그린다.
const GARBAGE := "G"
const GARBAGE_COLOR := Color("8a8f9c")
var treats: RefCounted = null
var grid := {}  # Vector2i -> piece type
var cracked := {}  # Vector2i -> true; first break hit cracks, second destroys
var ore := {}  # Vector2i -> true; 금이 박힌 칸 (grid와 나란히 간다)
# 피버가 공중에 깔아 준 바닥. `_unsupported_cells()`가 이 칸을 품은 덩어리를
# "받쳐져 있다"고 쳐 준다 — 우물 바닥에 닿지 않는 섬이라, 앵커가 없으면 다음
# `_settle_grid()`에 통째로 떨어져 애써 벌어 준 높이가 날아간다.
var anchor := {}  # Vector2i -> true (grid·cracked·ore와 나란히 옮겨 다닌다)
var piece_ore := -1  # 지금 떨어지는 블록에서 금이 박힌 칸 번호 (-1 = 없음)
## 가시 블록 (docs/systems/hazards.md ①, 2026-12-11) — 일반 블록 순서 안에 섞여 나오는 가시 테트로미노.
## next_spike = NEXT 판의 블록이 가시, piece_spike = 지금 매달린 블록이 가시. 놓으면 loose 항목 "k".
var piece_spike := false
var next_spike := false
var ore_gold := 0  # 이 판에 골드 블록으로 번 골드
var ore_fx: Array = []  # [중심 좌표, 경과 시간, 값] — 금이 튀는 연출
var bag: Array = []
var piece_type := ""
var next_type := ""
var piece_rot := 0
## 회전·내리기 없음 (GameState.no_spin_rules, docs/systems/no_spin.md) — 휴대폰 규칙 판에서 main.gd가 켠다.
## 회전·바로 내리기·빨리 내리기 입력을 받지 않고, 블록은 next_rot 방향으로 돌아 나온다.
var no_spin := false
## 다음 블록이 나올 회전판 (no_spin 판만 무작위, 아니면 늘 0). NEXT 카드도 이 방향으로 그린다.
var next_rot := 0
var piece_pos := Vector2i.ZERO
var piece_state := PieceState.TRACKING
var track_timer := 0.0
## 간편 규칙: 낙하 키·대시가 없고, 머리 위에 머문 블록이 1초 뒤 떨어지며, 머리로 받으면
## 쌓인 칸이 한 번에 깨진다. 모바일 세로에서만 main.gd가 켠다 (PC 규칙은 그대로).
var simple := false
var hover_t := 0.0  # 블록이 머리 위에 머문 시간 (간편 규칙)
var drop_t := 0.0  # 떨어지기로 정해진 뒤 남은 피할 시간 (0 = 아직 정해지지 않음)
## 모바일(세로)에서는 풍선 점프가 없다 — 공중 점프는 벽 점프뿐. main.gd가 켠다 (PC는 그대로).
var no_float := false
## 냥이 공중 동작 (2026-12-09 원더, docs/systems/air_moves.md): 벽 붙기 · 반대편 벽 점프(같은 벽은
## 착지 전 한 번) · 공중 이단 점프. 모바일 규칙 판(세로·Play PC·대전)에서 main.gd가 켠다 — PC는 예전 그대로.
var air_moves := false
## 좌우 대시 없음 (2026-12-17 원더 "좌우 대쉬기능을 제거") — 더블탭·대시 키·옆으로 휙 모두 대시가 나가지 않는다.
## 모바일 규칙 판(서바이벌·싱글·대전)에서 켠다. PC(보류)는 예전 그대로. docs/systems/weapons.md 2.5절
var no_dash := false
## 사망 판정 봐주기 (KIND_CRUSH·KIND_BOMB) — 모바일 규칙 판(세로·Play PC·대전·협동)에서 main.gd가 켠다. PC는 예전 그대로.
var kind_hits := false
var _shoving := false  # 블록을 옆으로 미는 중 — 부딪힌 냥이는 깔리지 않고 같이 밀린다
## 단단한 방해 블록 (2026-12-11 원더 "뿌요뿌요식 방해로 떨어진 블록은 고양이가 부딪혀서 파괴되지 않아, 단 폭탄으로 부셔져"):
## 켜면 방해 막대가 쌓인 칸(`GARBAGE`)은 냥이의 머리 받기·대시로 부서지지 않는다. 장비 스킬(2026-12-13 원더 "장비 스킬로는 모든 블록을 파괴")·폭탄·번개·불덩이·줄 지우기로는 사라진다.
## 서바이벌·대전 판(coop_main·battle_main)이 켠다 — PC 스테이지 방해 줄은 예전 그대로. docs/systems/coop.md 1.1절
var hard_jam := false
## 앉은 블록 고정 (2026-12-10 원더 "이미 바닥에 닿은 블록들은 아래 블록이 부셔져도 내려오지 않게"):
## 한 번 바닥·쌓인 블록에 닿아 앉은 블록은 아래 칸이 무기·폭탄·번개·줄 지우기로 사라져도 그 자리에 떠 있다 —
## `_unsupported_cells()`가 늘 비고, 앉은(LANDED) 덩어리도 다시 떨어지지 않는다(대시로 밀려 난 것만 떨어진다).
## 아직 떨어지는 블록·그 위에 얹힌 방해 칸은 그대로 함께 내려온다. 모바일 규칙 판(세로·Play PC·대전·협동)에서
## main.gd가 켠다 — PC는 예전 그대로. docs/systems/pin_landed.md
var pin_landed := false
## 피버타임 없음 (2026-12-07 원더 "무한모드에 피버타임을 제거"). 모바일 규칙 판(세로·Play PC)에서
## main.gd가 켠다 — 게이지가 차지 않으니 발동도 코인 비도 암반도 없다. PC(스팀·웹 가로)는 그대로.
var no_fever := false
## 간편 규칙: 놓인 블록이 바닥(또는 쌓인 블록)에 닿을 때까지 다음 블록을 내지 않는다 —
## 한 번에 한 블록. 그래서 블록 하나의 박자 = 머리 위 1초 + 그 블록이 떨어지는 시간이고,
## 낙하 속도(_fall_interval)가 시간·높이·LEVEL로 빨라지는 만큼 박자도 줄어든다.
var await_spawn := false
var land_grace_t := 0.0  # 턴 규칙: 블록이 박힌 뒤 흐른 냥이 여유 시간 (TURN_LAND_GRACE까지)
## 턴 규칙: 블록 차례 ↔ 냥이 차례 (main.gd가 세로 화면 + GameState.RULES_TURN일 때 켠다).
## 턴 규칙은 간편 규칙(simple) 위에 선다 — 낙하 키 없음, 머리 받기 한 번에 깨기는 같다 (대시는 12-06부터 있다).
var turn := false
## 냥이 조준 규칙 (GameState.RULES_AIM, docs/systems/aim_rules.md) — 턴 규칙 위에 선다(turn 도 켜진다).
## 블록 차례에도 냥이를 움직이고, 블록은 냥이가 선 칸 위를 따라온다(착지 자리 = 냥이 자리).
## 냥이가 벽·용암 턱에 막혀 더 못 가면 같은 방향을 누르는 동안 조준(aim_off)만 그쪽으로 더 나아간다.
var aim := false
var aim_off := 0  # 냥이 칸에서 더 나아간 조준 칸 수 (- 왼쪽 / + 오른쪽)
var aim_push := 0  # 이번 프레임 냥이가 누르는데 못 나아간 방향 (player.gd 가 넣는다, 0 = 없음)
var _aim_push_t := 0.0
var _aim_back_t := 0.0
var _aim_move_t := 0.0
const AIM_PUSH_DELAY := 0.15  # 막힌 뒤 첫 칸까지
const AIM_PUSH_REPEAT := 0.1  # 그다음 한 칸마다
var spawn_wait := 0.0  # no_spin: 다음 블록까지 남은 시간 (spawn_gap())
const AIM_HOLD := 0.4  # 손을 뗀 뒤 조준이 그 자리에 머무는 시간 (바로 내리기를 누를 틈)
const AIM_BACK_STEP := 0.07  # 냥이 쪽으로 돌아오는 한 칸
const AIM_FOLLOW_STEP := 0.035  # 블록이 조준 칸을 따라가는 한 칸
const AIM_MAX := 3  # 막혔을 때 조준이 냥이보다 앞설 수 있는 칸 수 (2026-12-07 원더)
var _turn_hold := {-1: -1.0, 1: -1.0}  # 블록 차례에 방향별로 누르고 있던 시간 (-1 = 안 셈)
var turn_tag := 0.0  # 차례가 바뀐 뒤 흐른 시간 (TURN_TAG_TIME 동안 띠를 띄운다)
var turn_count := 0  # 이 판에서 시작한 블록 차례 수 (테스트·기록용)
var turn_kick_y := 0  # 블록 차례의 벽 차기로 생긴 위아래 칸 수 (대기 줄 기준)
## 난이도 시계 (빨라지기, _speed_creep) — 턴 규칙의 블록 차례에는 흐르지 않는다.
var creep_time := 0.0
var pace_seen := 0  # 턴 규칙: 지금까지 알린 난이도 단계 (pace)
## 세로 화면에서 우물이 보이기 시작하는 화면 y (계기판 카드 아래) — 무한의 블록은 이 줄 바로
## 아래에서 기다린다. 0 = 예전 규칙(카메라 가운데에서 ENDLESS_SPAWN_AHEAD칸 위). main.gd가 넣는다.
var portrait_top := 0.0
## 세로 화면에서 우물을 화면 가운데에서 오른쪽으로 미는 거리(화면 px). 판 쪽이 왼쪽 띠에 ⏸·NEXT 를 두고
## 우물을 넓힐 때 쓴다(mobile/coop/coop_main.gd, docs/systems/mobile_layout.md 2.1절). 0 = 가운데.
var portrait_shift_x := 0.0
## PC용 Google Play Games 가로(ScreenFit.landscape)의 서바이벌·싱글 판 — 가로 화면에서도 위의 세로
## 배치 값(portrait_top · portrait_zoom · portrait_deck · portrait_cat_at · portrait_shift_x)을 쓴다.
## 휴대폰 세로와 같은 줄 수가 보이게 우물을 키운다 (mobile/coop/coop_main.gd `_layout_land()`,
## docs/systems/play_pc.md 11절). 스팀·웹 가로는 거짓 그대로.
var fit_land := false
var track_move_timer := 0.0
var fall_timer := 0.0
var land_timer := 0.0
var level := 1
var total_lines := 0
var run_time := 0.0  # seconds of active play this run — drives the speed creep
## 판 난이도 앞당김 (2026-12-10 원더 "4인 평균 점수로 난이도 자동 조절") — 대전·협동이 판 참가자 평균 트로피로
## 정한다(BattleRules.head_floors, docs/systems/match_difficulty.md). 난이도 곡선(용암·폭탄·방해 요소)은 층수를
## diff_floor() = 화면 층수 + diff_head 로 읽고, 시간 곡선(블록 간격 pace)은 판 시간 + diff_head × DIFF_HEAD_SEC 로 읽는다.
## 화면 층수·기록·공격(층 오르기)은 그대로다. 0 = 앞당김 없음 (PC·혼자 판).
var diff_head := 0
## 싱글 무한모드(2026-12-12 원더, docs/systems/solo_endless.md) 스위치 — 0/거짓이면 예전 그대로.
var fixed_gap := 0.0  # > 0 이면 블록 간격이 시간이 지나도 이 값(초)
var fixed_fall := 0.0  # > 0 이면 한 칸 낙하 간격이 늘 이 값(초)
var low_cols := false  # 블록이 낮은 쪽에만 떨어져 바닥이 고르게 차오른다 (한쪽 탑·블록 아웃이 드물다)
var haz_manual := false  # 폭탄·가시·번개·불덩이가 층수로 저절로 나오지 않는다 — 판이 직접 낸다 (싱글 무한모드)
var no_ore := false  # 금 블록이 나오지 않는다 (보상 없는 판)
const DIFF_HEAD_SEC := 5.0  # 앞당긴 1층 = 판 시간 5초 (대전 용암의 시간 바닥 TIME_FLOORS 0.2층/초와 같은 비율)
# Classic (arcade B-type): `level` is the board number. These track its line
# goal and the shutter sequence that closes it out.
enum Shutter { NONE, CLOSING, HOLD, OPENING }
var level_lines := 0  # lines banked toward this level's quota
var level_garbage := 0  # garbage rows this level started with (spawn sits above)
var shutter_phase: Shutter = Shutter.NONE
var shutter_row := 0  # rows of the well the curtain currently covers
var shutter_timer := 0.0
var shutter_bonus := 0  # empty-row payout tallied by the closing curtain
var shutter_bonus_done := false  # curtain reached the stack: no more empty rows
var shutter_pop := 0.0  # flare left on the tally after its latest tick
var playing := false
var is_paused := false
const DEFAULT_ROW := 4
var row_style := DEFAULT_ROW
const DEFAULT_CRACK := 4
const CRACK_B := preload("res://shared/sky_race/crack_b.svg")
var crack_style := DEFAULT_CRACK
const ENTRY_TIME := 0.22
const DEFAULT_ENTRY := 2
var entry_style := DEFAULT_ENTRY
const DEFAULT_DESCENT := 4 # B with occupied surfaces excluded
var descent_style := DEFAULT_DESCENT
const DEFAULT_RECONTACT := 2
var recontact_style := DEFAULT_RECONTACT
const DEFAULT_PIVOT := 2
var pivot_style := DEFAULT_PIVOT
const DEFAULT_BRAKE := 2
var brake_style := DEFAULT_BRAKE
const DEFAULT_LAUNCH := 2
var launch_style := DEFAULT_LAUNCH
const DEFAULT_LEDGE := 2
var ledge_style := DEFAULT_LEDGE
const DEFAULT_BUMP := 2
var bump_style := DEFAULT_BUMP
const DEFAULT_APEX := 2
var apex_style := DEFAULT_APEX
const DEFAULT_BONK := 2
var bonk_style := DEFAULT_BONK
const DEFAULT_TAIL := 2
var tail_style := DEFAULT_TAIL
const DEFAULT_PRESSURE := 2
var pressure_style := DEFAULT_PRESSURE
const DEFAULT_RECOVER := 2
var recover_style := DEFAULT_RECOVER
const DEFAULT_GAZE := 2
var gaze_style := DEFAULT_GAZE
const DEFAULT_ALERT := 2
var alert_style := DEFAULT_ALERT
const DEFAULT_RELIEF := 2
var relief_style := DEFAULT_RELIEF
const DEFAULT_BALANCE := 2
var balance_style := DEFAULT_BALANCE
const DEFAULT_SLIDE := 2
var slide_style := DEFAULT_SLIDE
var two_paws := true
const DEFAULT_FRICTION := 2
var friction_style := DEFAULT_FRICTION
const DEFAULT_KICK := 2
var kick_style := DEFAULT_KICK
const DEFAULT_DOUBLE := 2
var double_style := DEFAULT_DOUBLE
const DEFAULT_PLUNGE := 1
var plunge_style := DEFAULT_PLUNGE
const DEFAULT_BRACE := 2
var brace_style := DEFAULT_BRACE
var elastic_landing := true
const DEFAULT_CHAIN := 2
var chain_style := DEFAULT_CHAIN
const DEFAULT_STRIDE := 2
var stride_style := DEFAULT_STRIDE
const DEFAULT_VAULT := 2
var vault_style := DEFAULT_VAULT
const DEFAULT_AIRTURN := 2
var airturn_style := DEFAULT_AIRTURN
const DEFAULT_COAST := 2
var coast_style := DEFAULT_COAST
const DEFAULT_RESUME := 2
var resume_style := DEFAULT_RESUME
const DEFAULT_DRIFT := 2
var drift_style := DEFAULT_DRIFT
const DEFAULT_CATCH := 2
var catch_style := DEFAULT_CATCH
var motion_polish := true
var sweat_preview := true
var sweat_adjust := Vector2.ZERO
var sweat_fit := true
var _rider_cells := {}
# Visual state only. Online snapshots rebuild loose dictionaries each packet.
var _jelly_contacts := {}
var entry_age := ENTRY_TIME
var crack_age := {}
var break_fx: Array = []  # [cell: Vector2i, age: float]
var mode := Mode.CLASSIC
var rows := PIT_ROWS  # pit height in cells
## 무한의 계단 카메라 배율과, 그 배율에서 화면을 덮는 "카메라 아래로 더 그리는
## 거리". 스테이지 모드와 같은 크기의 우물을 쓰려고 start_game에서 정해진다.
var view_zoom := 1.0
var view_below := VIEW_BELOW
var best_height := 0
## 줄 지우기 = 층 오르기 (모바일 무한의 계단·대전, 2026-12-05 원더). 켜면 지운 줄 수만큼
## 층수(best_height)가 오른다: best_height = climb_height(실제로 오른 최고 높이) + floor_bonus.
## 난이도(용암 속도·낙하 속도)는 실제 높이 climb_height 로만 오른다. main.gd 가 세로 화면에서 켠다.
var clear_floors := false
var climb_height := 0
var floor_bonus := 0
var floor_pop_n := 0  # "+N층" 연출 (지운 줄 자리)
var floor_pop_age := BANNER_TIME
## 이 보드가 이번 판에 번 점수. 분할 화면은 보드마다 따로 세고(지갑 하나 원칙에
## 걸리는 GameState.score와 달리 좌석별 기록이 필요하다), 1인 플레이에서는
## GameState.score와 같은 값을 따라간다.
var run_score := 0
var drop_tap_time := -1e9
var lava_y := 0.0
var revived := false  # 이 판에서 부활을 썼다
## 블록 아웃으로 쓰러졌다 — 새 블록이 내려올 자리가 없음 (topout_rules). 부활 없이 바로 끝난다.
var topped_out := false
var lava_phase := 0.0
# Endless: once its countdown ends a piece detaches and falls on its own (no
# more rotation), so the next piece starts tracking immediately. Each entry:
# {t: type, r: rot, p: pos, s: PieceState, ft: fall timer, lt: land timer}.
var loose: Array = []
# 리플레이 기록 (v2, docs/systems/replay.md): 10Hz 상태 줄(냥이·블록·타이머·점수 …) +
# 격자 바뀜 + 연출·소리·HUD 신호 기록. 재생은 같은 보드를 `puppet` 으로 두고
# replay_driver.gd 가 이 기록을 그대로 다시 넣는다 — 실제 플레이 화면 그대로.
const REC_STEP := 0.1
const REC_MAX_FRAMES := 6000  # ~10 minutes, then the recording just stops
## 한 줄(프레임)의 칸 — 순서를 바꾸면 예전 기록을 못 읽는다. 끝에만 더한다.
enum Rc { PX, PY, CF, PT, PR, PPX, PPY, PS, PO, TT, DT, HT, LT, LAVA, SCORE, NEXT,
		SHUT, SBON, TAG, RUN, CREEP, COMBO, BEST, FBON, LEVEL, FEVER }
const REC_STRIDE := 26
## 냥이 상태 비트 (Rc.CF). 8~15비트 = 놀람(scare) 0~255, 16~23비트 = 부풂(puff) 0~255.
const RCF_FLOOR := 1
const RCF_ALIVE := 2
const RCF_DASH := 4
const RCF_DASH_R := 8
const RCF_VISIBLE := 16
const RCF_FLOAT := 32
## 벽에 붙은 쪽 (공중 동작 판 — 둘 다 0 = 안 붙음). 예전 기록은 0이라 그대로 읽힌다.
const RCF_CLING_L := 64
const RCF_CLING_R := 128
## 24~30비트 = 냥이 조준 칸(aim_off + 64) — 조준 판(rules.aim)만 쓴다. 리플레이의 ▶ 줄(_draw_aim_link)용.
const RCF_AIM_SHIFT := 24
## HUD 가 듣는 신호 중 리플레이가 다시 내보낼 것 (game_started·game_over 는 정산이 붙어 빼다).
const REC_BUS := ["score_changed", "lines_changed", "level_changed", "height_changed",
		"next_piece_changed", "classic_level_started", "classic_level_progress",
		"classic_level_cleared", "fever_changed", "ore_collected"]
## 새로 생긴 항목을 기록하는 연출 배열 (이름 → 항목 길이). 기록한 항목은 끝에 표시를 하나 붙인다.
const REC_FX_ARRAYS := {"rings": 4, "row_flash": 2, "lock_flash": 3, "trails": 4,
		"break_fx": 2, "ore_fx": 3, "booms": 2, "wfx": 4, "lands": 4}
var rec_frames := PackedInt32Array()
var rec_events: Array = []
var rec_fx: Array = []  # [frame, kind, ...] — replay_driver.gd `_fire()`
var rec_ln := PackedByteArray()  # 프레임마다 떨어지는 덩어리(loose) 수
var rec_lo := PackedInt32Array()  # 덩어리마다 t, r, x, y, s, o, lt(ms)
var _rec_shadow := {}
var _rec_timer := 0.0
var _rec_on := false
var _rec_dying := false  # 쓰러지는 그 순간의 소리까지는 기록한다
var _rec_opening := false  # 판을 여는 중 (첫 줄을 적기 전) — 첫 NEXT·레벨 신호도 받아 적는다
var _rec_hooked := false
var _rec_banner := BANNER_TIME
var _rec_floor_pop := BANNER_TIME
var _aging := false  # _age_fx 가 연출 값을 줄이는 중 (기록하지 않는다)
## 리플레이 재생용 — 시뮬레이션은 멈추고 replay_driver.gd 가 상태를 넣어 그린다.
var puppet := false

# --- 타격감 연출 상태 (`_fx_reset()`이 전부 비운다) ---------------------------
## 세로 화면 배치 — main.gd `_layout_portrait()`가 판을 열기 전에 물려 준다
## (터치 덱 높이 · 스테이지 우물과 같은 배율. 0이면 `_fit_zoom()`의 기본 규칙).
var portrait_deck := 520.0
var portrait_zoom := 0.0
## 세로 화면에서 냥이가 서는 높이 = 쓸 수 있는 높이(덱 윗선까지)의 이 비율. 협동은 우물을 키운 만큼
## 냥이를 조금 아래에 세워 머리 위 줄 수를 예전만큼 남긴다 (2026-12-11, coop_main.gd COOP_CAT_AT).
var portrait_cat_at := 1.0 / 1.5
var base_pos := Vector2.ZERO  # 흔들림의 기준 자리 — main.gd `_fit_board()`가 물려 준다
# Presentation-only shift, applied after Camera2D has updated. Keep bomb physics
# on the unshifted camera, including while manually looking around.
var follow_y := 0.0

var peek_y := 0.0:
	set(value):
		if cam != null and value != peek_y:
			cam.offset.y += value - peek_y
		peek_y = value

var shake_amt := 0.0
var shake_t := 0.0
var hitstop := 0.0  # 이 시간 동안 판이 멎는다 (임팩트가 눈에 박히게)
# 아래 다섯은 바뀌는 순간(줄어드는 것 말고)을 리플레이에 남긴다 — `_rec_kick()`.
var slide_off := 0.0:  # 떨어지는 블록의 가로 잔여 오프셋 (칸 단위, 0으로 수렴)
	set(v):
		_rec_kick("slide_off", slide_off, v)
		slide_off = v
var rise_off := 0.0:  # 회전 월킥의 세로 잔여 오프셋 (칸 단위, 0으로 수렴)
	set(v):
		_rec_kick("rise_off", rise_off, v)
		rise_off = v
var spin_off := 0.0:  # 회전 잔여 각도 (rad, 0으로 수렴)
	set(v):
		_rec_kick("spin_off", spin_off, v)
		spin_off = v
var spin_pop := 0.0:  # 회전 직후의 테두리 섬광 (0..1)
	set(v):
		_rec_kick("spin_pop", spin_pop, v)
		spin_pop = v
var land_squash := 0.0:  # 착지 눌림 (0..1)
	set(v):
		_rec_kick("land_squash", land_squash, v)
		land_squash = v
var fall_from := 0  # 낙하를 시작한 줄 — 착지 세기 계산용
var hard_drop_rows := 0  # 이번 하드드롭이 훑고 내려온 줄 수
var trails: Array = []  # [cells, swept, color, age] — 낙하 잔상
var dust: Array = []  # [pos, vel, age, life, size, color]
# Keep the original FX_MAX gate and RNG sequence even when a mobile burst is thinned.
var shard_budget := 0
var _omitted_shards: Array[Array] = [] # age, count per burst
var _omitted_count := 0
var shards: Array = []  # [pos, vel, age, color, size, spin]
var sparks: Array = []  # [pos, age, size, color] — 부서진 자리의 타격 별 (2026-12-19, 파편과 같이 생겨 리플레이에도 보인다)
const SPARK_TIME := 0.42  # 5칸 ≈ 12fps
var rings: Array = []  # [pos, age, radius, color] — 착지 충격 링
var row_flash: Array = []  # [row_y, age] — 지워지는 줄의 섬광
const DEFAULT_LOCK := 4  # B1
var lock_style := DEFAULT_LOCK
var lock_flash: Array = []  # [cells, age, color] — 격자에 박히는 순간
var lands: Array = []  # [모서리(바닥선), age, Vector2(방향 ±1, 크기 배율), color] — 착지 먼지 (LAND_FX_*)
var banner_key := ""  # 멀티 라인 배너 번역 키
var banner_age := BANNER_TIME
var banner_y := 0.0
var combo := 0  # 연속 줄 클리어 — 못 지운 락에서 끊긴다

# --- 피버타임 상태 (`_fx_reset()`이 전부 비운다) -------------------------------
var fever_gauge := 0.0  # 0 ~ FEVER_MAX
var fever_time := 0.0  # 남은 발동 시간 (0 = 꺼짐)
var fever_near := 0.0  # 발끝 세이브 근접도 0..1 — 용암 위 열기 연출에 쓴다
var fever_boost := 0.0  # 이번 피버에 별로 벌어들인 상승 속도 (비율, 0~FEVER_BOOST_MAX)
var fever_coins: Array = []  # [pos, age, taken, vel, spin] — 하늘에서 쏟아지는 골드 코인
var fever_coin_acc := 0.0  # 코인 생성 누적기 (FEVER_COIN_RATE)
var fever_streaks: Array = []  # [x, y, len, speed] — 아래로 흐르는 속도선
var fever_phase := 0.0  # 연출용 누적 시간
var fever_flash := 0.0  # 발동 순간의 섬광 (초)

@onready var player: Player = $Player
@onready var cam: Camera2D = get_node_or_null("Cam")


## 부활 — 이 판에서 한 번만. 쓰러진 원인(깔림·블록이 꼭대기까지 참·용암)을 치우고 이어서 한다.
func can_revive() -> bool:
	return not playing and not revived and not topped_out and player != null and not player.alive 			and not _shutter_on()


func revive() -> bool:
	if not can_revive():
		return false
	revived = true
	var col := clampi(int(floor(player.position.x / CELL)), 0, COLS - 1)
	var row := int(floor(player.position.y / CELL))
	var cut := row - REVIVE_CLEAR_ABOVE
	if mode == Mode.CLASSIC:
		cut = maxi(cut, REVIVE_CLASSIC_ROWS)
	var gone: Array = []
	for c: Vector2i in grid.keys():
		# 냥이 머리 위 줄부터 위쪽 전부 + 냥이가 선 칸과 양옆 칸의 머리 위
		if c.y < cut or (absi(c.x - col) <= 1 and c.y <= row):
			gone.append(c)
	for c: Vector2i in gone:
		if treats != null:
			treats.stones.erase(c)
			treats.ice.erase(c)
			treats.fish.erase(c)
		grid.erase(c)
		cracked.erase(c)
		ore.erase(c)
		bomb_fuse.erase(c)
	if not gone.is_empty():
		_impact(gone, Color.WHITE, 0.6)
	loose.clear()
	weapon_hits.clear()
	weapon_shots.clear()
	bomb_drops.clear()  # 떨어지던 폭탄도 치운다 — 다시 시작하자마자 맞지 않게
	bomb_t = maxf(bomb_t, BOMB_FIRST_DELAY)
	_bomb_rec()
	if mode == Mode.ENDLESS:
		lava_y = maxf(lava_y, player.position.y + Player.SIZE / 2.0 + LAVA_MAX_GAP * REVIVE_LAVA_GAP)
	player.respawn(player.position)
	_shove_player_out_of_grid()
	is_paused = false
	playing = true
	_spawn_piece()
	Sfx.play("record")
	queue_redraw()
	return playing


func start_game() -> void:
	_rec_begin()
	revived = false
	topped_out = false
	drop_t = 0.0
	await_spawn = false
	land_grace_t = 0.0
	mode = GameState.mode as Mode
	rows = PIT_ROWS
	grid.clear()
	cracked.clear()
	ore.clear()
	anchor.clear()
	ore_fx.clear()
	ore_gold = 0
	piece_ore = -1
	piece_spike = false
	next_spike = false
	bag.clear()
	next_type = ""
	level = 1
	total_lines = 0
	run_time = 0.0
	creep_time = 0.0
	pace_seen = 0
	spawn_wait = 0.0
	turn_tag = TURN_TAG_TIME
	turn_count = 0
	level_lines = 0
	level_garbage = 0
	shutter_phase = Shutter.NONE
	shutter_bonus = 0
	shutter_pop = 0.0
	best_height = 0
	climb_height = 0
	floor_bonus = 0
	floor_pop_n = 0
	floor_pop_age = BANNER_TIME
	run_score = 0
	lava_y = rows * CELL + LAVA_START_OFFSET
	lava_phase = 0.0
	loose.clear()
	bomb_drops.clear()
	bomb_fuse.clear()
	booms.clear()
	bomb_t = BOMB_FIRST_DELAY
	bomb_count = 0
	if haz != null:
		haz.reset()
	weapon_id = GameState.equipped_weapon() if weapons else ""
	weapon_lv = GameState.weapon_level(weapon_id) if weapon_id != "" else 0
	held_weapon = weapon_id
	weapon_cd = Weapons.start_cooldown(weapon_id, weapon_lv) if weapon_id != "" else 0.0  # 판 시작에는 못 쓴다 — 쿨타임부터 (2026-12-20 원더, 째깍 폭탄은 16초)
	plants.clear()
	weapon_hits.clear()
	weapon_shots.clear()
	wfx.clear()
	_gear_fx_levels.clear()
	weapon_breaks = 0
	weapon_uses = 0
	weapon_chain = 0
	weapon_chain_t = 0.0
	_wpn_dirty = false
	is_paused = false
	_fx_reset()
	GameState.reset()
	view_zoom = _fit_zoom() if mode == Mode.ENDLESS else 1.0
	view_below = _view_reach() / view_zoom
	if cam:
		cam.enabled = mode == Mode.ENDLESS
		cam.zoom = Vector2(view_zoom, view_zoom)
		cam.position = Vector2(COLS * CELL / 2.0, rows * CELL / 2.0)
		cam.reset_smoothing()
	if mode == Mode.CLASSIC:
		# Arcade pit: clear the level's 10 lines and survive with the usual cat
		# controls. Each level is a fresh, harder board.
		_classic_setup_level(1)
	player.respawn(_spawn_point())
	player.visible = true  # a restart mid-shutter must not leave the cat hidden
	_spawn_piece()
	playing = true
	EventBus.game_started.emit()
	EventBus.lines_changed.emit(0)
	EventBus.level_changed.emit(level)
	EventBus.height_changed.emit(0)
	EventBus.fever_changed.emit(fever_gauge / FEVER_MAX, 0.0)
	if mode == Mode.CLASSIC:
		_classic_announce_level()
	_rec_frame()  # 첫 줄 = 판을 연 순간
	_rec_opening = false
	queue_redraw()


## 리플레이 재생용으로 판을 연다 (replay_driver.gd 가 이어서 상태를 넣는다). 시뮬레이션·
## 기록·정산·GameState 는 건드리지 않는다 — 화면 배치(카메라 배율·우물)만 start_game 과 같다.
func start_replay(rep: Dictionary) -> void:
	puppet = true
	_rec_on = false
	revived = false
	mode = int(rep.get("mode", Mode.CLASSIC)) as Mode
	rows = int(rep.get("rows", PIT_ROWS))
	grid.clear()
	cracked.clear()
	ore.clear()
	anchor.clear()
	ore_fx.clear()
	break_fx.clear()
	crack_age.clear()
	_rider_cells.clear()
	loose.clear()
	bomb_drops.clear()
	bomb_fuse.clear()
	booms.clear()
	wfx.clear()
	_gear_fx_levels.clear()
	plants.clear()
	piece_type = ""
	next_type = ""
	level = int(rep.get("level", 1))
	run_time = 0.0
	creep_time = 0.0
	turn_tag = TURN_TAG_TIME
	shutter_phase = Shutter.NONE
	shutter_row = 0
	shutter_bonus = 0
	shutter_pop = 0.0
	best_height = 0
	climb_height = 0
	floor_bonus = 0
	floor_pop_n = 0
	floor_pop_age = BANNER_TIME
	run_score = 0
	lava_y = rows * CELL + LAVA_START_OFFSET
	lava_phase = 0.0
	is_paused = false
	_fx_reset()
	view_zoom = _fit_zoom() if mode == Mode.ENDLESS else 1.0
	view_below = _view_reach() / view_zoom
	if cam:
		cam.enabled = mode == Mode.ENDLESS
		cam.zoom = Vector2(view_zoom, view_zoom)
		cam.position = Vector2(COLS * CELL / 2.0, rows * CELL / 2.0)
		cam.reset_smoothing()
	var cat := str(rep.get("cat", ""))
	player.skin_override = cat if GameState.has_cat(cat) else ""
	var f: PackedInt32Array = rep.get("frames", PackedInt32Array())
	player.respawn(Vector2(f[Rc.PX], f[Rc.PY]) if f.size() >= REC_STRIDE else _spawn_point())
	player.visible = true
	playing = true
	queue_redraw()


## 점수 한 곳: 보드 자기 몫(run_score)에 쌓고, HUD·지갑이 읽는
## GameState.score에도 그대로 반영한다.
func _add_score(n: int) -> void:
	run_score += n
	GameState.score += n


## 골드 블록 한 칸이 사라졌다: 그 자리에서 금을 사방으로 튀기고 지갑에 바로 넣는다.
## 세이브는 판이 끝날 때 보상과 함께 한 번만 쓴다 — 깰 때마다 저장하면 디스크를
## 두드리게 된다(중간에 죽어도 지급은 결과 화면의 저장으로 확정된다).
func _bank_ore(c: Vector2i, value: int) -> void:
	if not ore.has(c):
		return
	ore.erase(c)
	ore_gold += value
	GameState.add_currency(value, false)
	var at := _cell_rect(c).get_center()
	ore_fx.append([at, 0.0, value])
	Sfx.play("gold", 1.05 + randf() * 0.15)
	EventBus.ore_collected.emit(value, at)


func _process(delta: float) -> void:
	if puppet:
		return  # 리플레이: replay_driver.gd 가 상태를 넣는다
	if not playing or is_paused:
		return
	_rec_tick(delta)  # 임팩트 프레임·셔터 연출 동안도 기록한다 (재생 시간 = 실제 시간)
	_update_shake(delta)
	_age_fx(delta)
	if hitstop > 0.0:
		# 임팩트 프레임: 판은 멎고 연출만 흐른다 — 한 방이 눈에 박히는 자리다.
		hitstop -= delta
		queue_redraw()
		return
	if _shutter_on():
		# Classic 레벨 클리어 연출: 셔터가 내려오는 동안 조작·낙하·판정 정지.
		_update_shutter(delta)
		shutter_pop = maxf(shutter_pop - delta / SHUTTER_POP_TIME, 0.0)
		queue_redraw()
		return
	run_time += delta  # only ticks while the board is actually being played
	if turn and pace() > pace_seen:
		pace_seen = pace()
		_pace_up_fx()
	if not block_turn():
		creep_time += delta  # 턴 규칙: 냥이가 멈춘 블록 차례에는 난이도 시계도 멈춘다
	turn_tag = minf(turn_tag + delta, TURN_TAG_TIME)
	# 피버타임 동안은 판이 통째로 멎는다 — 조각도, 굴러다니는 덩어리도. 조여 오던
	# 것이 잠깐 사라지는 것이 이 6초의 전부라, 위에서 뭐가 내려오면 안 된다.
	if not fever_on():
		# 세로(모바일)는 회전 버튼·톡 한 번이 반시계 방향이다 (원더 결정 2026-12-04).
		# 입력 이름은 그대로 두고 방향만 뒤집는다 — 가로(PC)는 Z 반시계 / X 시계 그대로.
		var tap_dir := -1 if _portrait() else 1
		if Input.is_action_just_pressed("rotate_cw"):
			_try_rotate(tap_dir)
		if Input.is_action_just_pressed("rotate_ccw"):
			_try_rotate(-tap_dir)
		if piece_type != "":
			match piece_state:
				PieceState.TRACKING:
					_track(delta)
				PieceState.FALLING:
					_fall(delta)
				PieceState.LANDED:
					_landed(delta)
		if playing:
			_step_loose(delta)
		if simple or no_spin:
			_await_landing(delta)
	elif piece_type != "" and piece_state == PieceState.TRACKING:
		# 매달린 블록은 화면 위 제자리를 지킨다 — 카메라가 솟는 만큼 같이 올라간다.
		# (그대로 두면 판에 박힌 채 화면 아래로 흘러내려 "같이 내려오는" 것처럼 보인다.)
		piece_pos.y = _spawn_row() + turn_kick_y
	if mode == Mode.ENDLESS and playing:
		_bomb_step(delta)
	if hazards and mode == Mode.ENDLESS and playing:
		_haz_node().step(delta)
	if weapons and playing:
		_plant_step(delta)
	if weapons and playing:
		_weapon_step(delta)
	if mode == Mode.ENDLESS:
		_update_endless(delta)
	queue_redraw()


## 무한의 계단도 스테이지 모드와 같은 크기의 우물에서 논다. 고정 우물 모드는
## 보드 노드를 화면에 맞춰 줄이지만(main.gd `_fit_board()`), 무한은 카메라가
## 그리므로 같은 배율을 카메라 줌으로 준다.
# --- 타격감 엔진 ---------------------------------------------------------------


## 판을 새로 깔 때 연출 상태를 전부 비운다 — 흔들려 있던 자리도 제자리로.
func _fx_reset() -> void:
	_aging = true  # 판을 새로 까는 것은 "튄" 것이 아니다
	shake_amt = 0.0
	shake_t = 0.0
	hitstop = 0.0
	slide_off = 0.0
	rise_off = 0.0
	spin_off = 0.0
	spin_pop = 0.0
	land_squash = 0.0
	fall_from = 0
	hard_drop_rows = 0
	combo = 0
	fever_gauge = 0.0
	fever_time = 0.0
	fever_near = 0.0
	fever_boost = 0.0
	fever_phase = 0.0
	fever_coins.clear()
	fever_coin_acc = 0.0
	fever_streaks.clear()
	fever_flash = 0.0
	banner_key = ""
	banner_age = BANNER_TIME
	trails.clear()
	dust.clear()
	shards.clear()
	_omitted_shards.clear()
	_omitted_count = 0
	sparks.clear()
	rings.clear()
	lands.clear()
	_jelly_contacts.clear()
	row_flash.clear()
	lock_flash.clear()
	peek_y = 0.0
	if cam:
		cam.offset = Vector2.ZERO
	if base_pos != Vector2.ZERO:
		position = base_pos
	_aging = false


## 연출 타이머 한 곳. 임팩트 프레임·셔터 연출 중에도 계속 돌아간다.
func _age_fx(delta: float) -> void:
	entry_age = minf(ENTRY_TIME,entry_age + delta)
	_aging = true
	_plant_fx_sync()
	for pos in crack_age.keys():
		crack_age[pos] += delta
		if crack_age[pos] > 0.24 or not cracked.has(pos):
			crack_age.erase(pos)
	for fx in break_fx:
		fx[1] += delta
	break_fx = break_fx.filter(func(fx: Array) -> bool: return fx[1] < BREAK_FX_TIME)
	_age_ore_fx(delta)
	slide_off = move_toward(slide_off, 0.0, delta / SLIDE_TIME)
	rise_off = move_toward(rise_off, 0.0, delta / SLIDE_TIME)
	spin_off = move_toward(spin_off, 0.0, delta * SPIN_SPEED)
	spin_pop = maxf(spin_pop - delta * 7.0, 0.0)
	land_squash = maxf(land_squash - delta / LAND_SQUASH_TIME, 0.0)
	for e in trails:
		e[3] += delta
	trails = trails.filter(func(e: Array) -> bool: return e[3] < TRAIL_TIME)
	for e in lock_flash:
		e[1] += delta
	lock_flash = lock_flash.filter(func(e: Array) -> bool: return e[1] < LOCK_FLASH_TIME)
	for e in rings:
		e[1] += delta
	rings = rings.filter(func(e: Array) -> bool: return e[1] < RING_TIME)
	for contact: Dictionary in _jelly_contacts.values():
		contact.age += delta
	for e in lands:
		e[1] += delta
	lands = lands.filter(func(e: Array) -> bool: return e[1] < LAND_FX_TIME)
	for e in row_flash:
		e[1] += delta
	row_flash = row_flash.filter(func(e: Array) -> bool: return e[1] < ROW_FLASH_TIME)
	for d in dust:
		d[2] += delta
		d[1] = (d[1] as Vector2) * maxf(1.0 - delta * 3.2, 0.0) + Vector2(0.0, 220.0 * delta)
		d[0] = (d[0] as Vector2) + (d[1] as Vector2) * delta
	dust = dust.filter(func(d: Array) -> bool: return d[2] < d[3])
	for i in range(_omitted_shards.size() - 1, -1, -1):
		var burst := _omitted_shards[i]
		burst[0] += delta
		if burst[0] >= SHARD_TIME:
			_omitted_count -= int(burst[1])
			_omitted_shards.remove_at(i)
	for sh in shards:
		sh[2] += delta
		sh[1] = (sh[1] as Vector2) + Vector2(0.0, 1500.0 * delta)
		sh[0] = (sh[0] as Vector2) + (sh[1] as Vector2) * delta
		sh[5] += delta * 9.0
	shards = shards.filter(func(sh: Array) -> bool: return sh[2] < SHARD_TIME)
	for e in sparks:
		e[1] += delta
	sparks = sparks.filter(func(e: Array) -> bool: return e[1] < SPARK_TIME)
	banner_age = minf(banner_age + delta, BANNER_TIME)
	if banner_age >= BANNER_TIME:
		banner_key = ""
	floor_pop_age = minf(floor_pop_age + delta, BANNER_TIME)
	for e in booms:
		e[1] += delta
	booms = booms.filter(func(e: Array) -> bool: return e[1] < BOOM_TIME)
	for e in wfx:
		# A planted charge uses its live fuse. Network/replay-only FX still age normally.
		if int(e[0]) == 8 and float(e[3]) < wfx_life(e):
			var left := _live_fuse(e[1])
			if left > 0.0:
				e[3] = maxf(0.0, wfx_life(e) - left)
				continue
		e[3] += delta
	wfx = wfx.filter(func(e: Array) -> bool: return e[3] < wfx_life(e))
	if not _gear_fx_levels.is_empty():
		_gear_fx_levels = _gear_fx_levels.filter(func(entry: Array) -> bool: return float(entry[0][3]) < wfx_life(entry[0]))
	_aging = false


## 화면 흔들림 한 곳. 고정 우물은 보드 노드를 base_pos 기준으로 흔들고, 무한의
## 계단은 카메라 오프셋을 민다 — 카메라 줌으로 나눠 화면 픽셀 진폭을 맞춘다.
func _update_shake(delta: float) -> void:
	if shake_amt <= 0.01:
		if shake_amt != 0.0:
			shake_amt = 0.0
			if cam and cam.enabled:
				cam.offset = Vector2(0.0, peek_y)
			elif base_pos != Vector2.ZERO:
				position = base_pos
		return
	shake_t += delta
	var off := Vector2(
			sin(shake_t * 61.0) + 0.5 * sin(shake_t * 113.0),
			cos(shake_t * 47.0) + 0.5 * sin(shake_t * 89.0)) * shake_amt * 0.55
	if cam and cam.enabled:
		cam.offset = off / maxf(view_zoom, 0.05) + Vector2(0.0, peek_y)
	elif base_pos != Vector2.ZERO:
		position = base_pos + off
	shake_amt = maxf(shake_amt - shake_amt * SHAKE_DECAY * delta - 14.0 * delta, 0.0)


## 흔들림을 얹는다 — 겹치면 큰 쪽이 이긴다(연달아 터져도 화면이 폭주하지 않게).
func shake(amount: float) -> void:
	_rec_fx(["sh", amount])
	shake_amt = minf(maxf(shake_amt, amount), SHAKE_MAX)


## 임팩트 프레임(히트스톱). 같은 이유로 겹치면 긴 쪽이 이긴다.
func _freeze(t: float) -> void:
	hitstop = minf(maxf(hitstop, t), HITSTOP_MAX)


## 착지·파괴 자리에서 먼지가 좌우로 퍼진다.
func _spawn_dust(at: Vector2, n: int, power: float,
		col := Color(1.0, 0.96, 0.86)) -> void:
	_rec_fx(["du", at, n, power, col])
	if dust.size() > FX_MAX:
		return
	for i in n:
		var ang := -PI * (0.15 + 0.7 * randf())
		var sp := (140.0 + 300.0 * randf()) * power
		dust.append([
			at + Vector2(randf_range(-CELL * 0.4, CELL * 0.4), 0.0),
			Vector2(cos(ang) * sp * 1.7, sin(ang) * sp * 0.55),
			0.0, DUST_TIME * (0.6 + 0.6 * randf()),
			CELL * (0.05 + 0.10 * randf()), col])


## 부서진 블록 파편: 제 색을 물고 사방으로 튄 뒤 중력에 진다.
enum HitArt { DEFAULT, BLOCK, ROW, WEAPON }

func _spawn_shards(at: Vector2, col: Color, n: int, power := 1.0, art := HitArt.DEFAULT) -> void:
	var styled := jelly_hazards != null and art != HitArt.DEFAULT
	_rec_fx(["sd", at, col, n, power, art] if styled else ["sd", at, col, n, power])
	if shards.size() + _omitted_count > FX_MAX:
		return
	if styled and art != HitArt.ROW:
		sparks.append([at, 0.0, CELL, col, art])
	elif not styled and sparks.size() < 12:  # 부서진 자리에 타격 별 하나 (블록 색을 살짝 섞은 흰 별)
		sparks.append([at, 0.0, CELL * (1.3 + 0.5 * clampf(power, 0.0, 1.5)), col.lerp(Color.WHITE, 0.65)])
	var keep := n
	if shard_budget > 0:
		# Leave small hits intact, then distribute the remaining budget across sources.
		if shards.size() + n > shard_budget * 0.5:
			keep = mini(ceili(n * 0.4), maxi(0, shard_budget - shards.size()))
		if keep < n:
			_omitted_shards.append([0.0, n - keep])
			_omitted_count += n - keep
	for i in n:
		if i >= keep:
			# Shared random stream also drives future pieces and target selection.
			for unused in 4:
				randf()
			continue
		var ang := randf() * TAU
		var sp := (180.0 + 400.0 * randf()) * power
		shards.append([at, Vector2(cos(ang) * sp * 1.3, sin(ang) * sp - 260.0), 0.0,
				col, CELL * (0.09 + 0.13 * randf()), randf() * TAU])
		if styled:
			shards.back().append(art)


## 블록이 스택/바닥에 닿았다: 눌림 + 흔들림 + 충격 링 + 먼지. 세기(power)는
## 얼마나 멀리서 떨어졌는가로, 하드드롭이 가장 세다.
func _impact(cells: Array, col: Color, power: float, contact_dust := false) -> void:
	land_squash = clampf(power, 0.2, 1.0)
	shake(4.0 + 15.0 * power)
	# 턴 규칙은 착지 = 냥이→블록 차례가 넘어가는 순간이라, 판이 멎으면 매번 끊겨 보인다
	# (2026-12-05 원더 "턴이 넘어갈 때 짧은 순간 렉") — 눌림·흔들림만 남기고 멈춤은 뺀다.
	if not turn:
		_freeze(0.015 + 0.05 * power)
	if not contact_dust:
		GameState.haptic(0.22 + 0.55 * power, 0.05 + 0.09 * power)
		Sfx.play("impact", 1.15 - 0.3 * power, -9.0 + 8.0 * power)
	# 블록의 아랫변마다 먼지가 일고, 그 가운데에 납작한 충격 링이 퍼진다.
	var low := {}
	for c: Vector2i in cells:
		if not low.has(c.x) or c.y > low[c.x]:
			low[c.x] = c.y
	if low.is_empty():
		return
	if Fx.tex("fx_land") != null:
		_land_fx(low, col, power, contact_dust)
		return
	var mid := Vector2.ZERO
	for cx in low:
		var at := _cell_rect(Vector2i(cx, low[cx])).get_center() + Vector2(0.0, CELL * 0.5)
		_spawn_dust(at, 3 + int(4.0 * power), 0.5 + power)
		mid += at
	mid /= float(low.size())
	rings.append([mid, 0.0, CELL * (0.6 + 1.5 * power), col.lerp(Color.WHITE, 0.6)])
	# 가까이서 박히면 고양이도 함께 튄다 — 멀면 화면 흔들림만 남는다.
	if player and player.alive:
		var near := clampf(1.0 - player.position.distance_to(mid) / (CELL * 5.0), 0.0, 1.0)
		if near > 0.0:
			player.shock(power * near)


## 모바일 착지: 블록의 맨 왼쪽·맨 오른쪽 열 아래 모서리에서 먼지가 바닥을 따라 바깥으로 굴러 나간다.
## 링은 블록 한가운데 공중에 떠 보였고, 흩날리는 작은 구름은 블록 앞을 어지럽혔다 (2026-12-20).
## low = {열: 그 열의 가장 아래 칸 y}
func _land_fx(low: Dictionary, col: Color, power: float, contact_dust: bool) -> void:
	# 바닥에 닿은 줄 = 블록의 가장 아랫줄. 그 줄의 양 끝에서만 먼지가 난다 (위 칸 끝에서 나면 공중에 뜬다).
	var low_row := -1000000
	for cx: int in low:
		low_row = maxi(low_row, int(low[cx]))
	var xs: Array = []
	for cx: int in low:
		if int(low[cx]) == low_row:
			xs.append(cx)
	xs.sort()
	var dust_col := Color(1.0, 0.96, 0.86).lerp(col, 0.12)
	var sc := 0.7 + 0.5 * power
	var lx: int = xs[0]
	var rx: int = xs[xs.size() - 1]
	var lr := _cell_rect(Vector2i(lx, low_row))
	var rr := _cell_rect(Vector2i(rx, low_row))
	# 옆이 벽이거나 블록이면 그쪽으로는 굴러 나갈 자리가 없다
	if not contact_dust and lx > 0 and not grid.has(Vector2i(lx - 1, low_row)):
		lands.append([Vector2(lr.position.x, lr.end.y), 0.0, Vector2(-1.0, sc), dust_col])
	if not contact_dust and rx < COLS - 1 and not grid.has(Vector2i(rx + 1, low_row)):
		lands.append([Vector2(rr.end.x, rr.end.y), 0.0, Vector2(1.0, sc), dust_col])
	# 가까이서 박히면 고양이도 함께 튄다 — 멀면 화면 흔들림만 남는다.
	if player and player.alive:
		var mid := (lr.get_center() + rr.get_center()) * 0.5 + Vector2(0.0, CELL * 0.5)
		var near := clampf(1.0 - player.position.distance_to(mid) / (CELL * 5.0), 0.0, 1.0)
		if near > 0.0:
			player.shock(power * near)


func _draw_lands() -> void:
	for e in lands:
		var lifetime: float = e[4] if e.size() > 4 else LAND_FX_TIME
		if e[1] >= lifetime:
			continue
		var k: float = clampf(float(e[1]) / lifetime, 0.0, 1.0)
		var ds: Vector2 = e[2]
		var u := CELL * LAND_FX_H * ds.y / 128.0  # 시트 1px → 판 px
		draw_set_transform(e[0], 0.0, Vector2(ds.x, 1.0))
		# 시트 기본 페이드(마지막 두 칸)는 크림 먼지가 남색 우물 위에서 잿빛 연기로 보여서, 끝 1.8할에서만 빠르게 걷는다
		var dc: Color = e[3]
		dc.a = clampf((1.0 - k) / 0.18, 0.0, 1.0)
		Fx.draw(self, "fx_land", k, Rect2(-LAND_FX_AX * u, -LAND_FX_GY * u, 192.0 * u, 128.0 * u), dc, false)
	draw_set_transform(Vector2.ZERO)


## 낙하 잔상: 지나온 자리에 블록 색 띠를 남긴다 (swept = 훑고 온 줄 수).
func _push_trail(swept: int, strength: float) -> void:
	if piece_type == "":
		return
	_push_trail_cells(_cells(piece_type, piece_rot, piece_pos), swept,
			Board.COLORS[piece_type], strength)


func _push_trail_cells(cells: Array, swept: int, col: Color, strength: float) -> void:
	if swept <= 0 or trails.size() > 24:
		return
	trails.append([cells, swept, Color(col, strength), 0.0])


## 대시로 블록을 밀어냈다 — 미끄러진 만큼 잔상을 남기고 짧게 멎는다.
func _shove_impact() -> void:
	slide_off = clampf(slide_off, -2.5, 2.5)
	shake(7.0)
	_freeze(0.035)
	GameState.haptic(0.4, 0.06)
	var cells := _cells(piece_type, piece_rot, piece_pos) if piece_type != "" else []
	if not cells.is_empty():
		_spawn_dust(_cell_rect(cells[0]).get_center(), 5, 0.8)


## 줄이 지워진 순간의 타격 — 지운 줄 수만큼 크게 흔들리고 잠깐 멎는다.
func _line_clear_fx(cleared: int) -> void:
	shake(9.0 + 6.0 * cleared)
	_freeze(0.05 + 0.03 * cleared)
	GameState.haptic(clampf(0.45 + 0.16 * cleared, 0.0, 1.0), 0.1 + 0.05 * cleared)
	banner_age = 0.0
	banner_key = "FX_LINE_%d" % cleared if cleared >= 2 else ""
	if combo >= 2:
		Sfx.play("combo", clampf(0.85 + 0.09 * combo, 0.85, 1.9))


## 고양이 머리 바로 위에서 내려오는 블록이 얼마나 가까운가 (0 = 없음, 1 = 코앞).
## player.gd가 이 값으로 움츠린 자세와 놀란 표정을 고른다. 추적 중(TRACKING)인
## 블록은 아직 매달려 있을 뿐이라 절반만 세고, 떨어지는 중이면 제값을 센다.
func overhead_threat(r: Rect2) -> float:
	var worst := 0.0
	var groups: Array = []
	if piece_type != "" and piece_state != PieceState.LANDED:
		groups.append([_cells(piece_type, piece_rot, piece_pos),
				1.0 if drop_pending() or piece_state != PieceState.TRACKING else 0.5])
	for e: Dictionary in loose:
		if e.s != PieceState.LANDED:
			groups.append([_loose_cells(e), 1.0])
	for g: Array in groups:
		for c: Vector2i in g[0]:
			var cr := _cell_rect(c)
			if cr.end.x <= r.position.x or cr.position.x >= r.end.x:
				continue  # 머리 위가 아니다
			var gap := r.position.y - cr.end.y
			if gap < 0.0:
				continue  # 이미 옆·아래다
			worst = maxf(worst, (1.0 - clampf(gap / (CELL * 5.0), 0.0, 1.0)) * g[1])
	return worst


## 플레이어가 쿵 하고 내려앉은 자리에 먼지가 인다 (player.gd가 부른다).
func land_dust(at: Vector2, power: float) -> void:
	_spawn_dust(at, 3 + int(5.0 * power), 0.4 + 0.7 * power)
	if power > 0.7:
		shake(3.0 * power)


## 카메라 가운데에서 위아래로 그리는 거리(화면 px) — 세로 화면은 반 높이가 620을 넘어서,
## 그대로 두면 우물 윗부분이 화면 중간에서 끊긴다.
func _view_reach() -> float:
	var vp := get_viewport_rect().size
	return maxf(VIEW_BELOW, vp.y / 2.0 + 120.0) if fitted() else VIEW_BELOW


## 화면 크기가 바뀌었다(폴드 펼침 · 웹 창) — 무한의 카메라 배율을 다시 맞춘다.
func refit() -> void:
	if mode != Mode.ENDLESS:
		return
	view_zoom = _fit_zoom()
	view_below = _view_reach() / view_zoom
	if cam:
		cam.zoom = Vector2(view_zoom, view_zoom)
		cam.position.x = _cam_x()
	queue_redraw()


## 카메라 가로 자리 — 우물 가운데, 세로 화면은 portrait_shift_x 만큼 우물이 오른쪽으로 가게.
func _cam_x() -> float:
	var vp := get_viewport_rect().size
	var shift := portrait_shift_x if fitted() else 0.0
	return COLS * CELL / 2.0 - shift / maxf(view_zoom, 0.05)


func _fit_zoom() -> float:
	var vp := get_viewport_rect().size
	var portrait := vp.y > vp.x
	if fitted() and portrait_zoom > 0.0:
		return portrait_zoom
	var top := 200.0 if portrait else 40.0
	# 세로는 터치 덱 윗선까지 — 긴 폰·태블릿도 같은 규칙.
	var bottom := vp.y - portrait_deck + 10.0 if portrait else vp.y - 56.0
	return minf(1.0, (bottom - top) / (PIT_ROWS * CELL))


func _update_endless(delta: float) -> void:
	if not playing or cam == null:
		return
	_follow_cam(delta)
	# Lava creeps up from below; it also keeps pace with the player so a
	# fast climber can never leave it arbitrarily far behind.
	lava_phase += delta
	# 골드러시가 도는 동안 용암은 멎는다 — 10초짜리 숨통이자, 낮게 파고들어 금을
	# 캘 수 있는 유일한 창이다. (낙하 속도는 건드리지 않는다: 느려지면 긴장이
	# 죽고, 빨라지면 벌 수가 없다.)
	if not fever_on():
		# 턴 규칙의 블록 차례: 모바일 규칙 판은 비율만큼 오르고, 그 밖(PC)은 기다린다.
		var rate := _lava_block_rate() if block_turn() else 1.0
		lava_y -= _lava_speed() * rate * delta
	lava_y = minf(lava_y, player.position.y + LAVA_MAX_GAP)
	var feet := player.position.y + Player.SIZE / 2.0
	if feet > lava_y:
		_kill_player()
		return
	_fever_step(delta, feet)
	_track_height(feet)


## 무한의 계단 카메라 — 냥이를 따라 오르내린다 (리플레이도 같은 함수로 따라간다).
func _follow_cam(delta: float) -> void:
	# Camera follows the player both ways: rises with the climb, and scrolls
	# back down when they drop into a hole. Never sinks past the start view.
	# The player sits at ~1/3 from the bottom of the *usable* area — portrait
	# screens reserve the bottom ~490px for the touch controls, so the cat
	# rides higher there instead of hiding under the buttons.
	var vp := get_viewport_rect().size
	var usable := vp.y - portrait_deck + 30.0 if fitted() else vp.y
	# 화면 픽셀 거리를 카메라 줌으로 나눠 월드 거리로 바꾼다 — 줌이 1이 아니다.
	var at := portrait_cat_at if fitted() else 1.0 / 1.5
	var cam_offset := (usable * at - vp.y / 2.0) / view_zoom  # cat screen y = usable * 2/3 (세로는 portrait_cat_at)
	# Camera floor: at run start the bedrock floor *and the lava under it* sit
	# just above the screen bottom (landscape) / the touch zone (portrait) —
	# the lava has to be on screen from the first second.
	var cam_floor := rows * CELL + LAVA_START_OFFSET + CELL * 0.6 \
			- (_view_bottom_sy() - vp.y / 2.0) / view_zoom
	cam.position.y = minf(player.position.y - cam_offset, cam_floor)
	cam.position.x = _cam_x()
	# 피버 동안 카메라를 살짝 당긴다 — 시야가 좁아지면 같은 속도도 더 빨라 보인다.
	var want_zoom := view_zoom / (FEVER_ZOOM if fever_on() else 1.0)
	cam.zoom = cam.zoom.lerp(Vector2(want_zoom, want_zoom), clampf(delta * 6.0, 0.0, 1.0))


## 발 높이를 층수로 재서 이 판의 기록을 갱신한다. 새로 오른 칸만큼 점수와
## 골드러시 게이지를 준다 — 내려갔다 다시 올라오는 구간은 값을 치르지 않으니
## 파밍도, 시간 충전도 되지 않는다.
func _track_height(feet: float) -> void:
	var h := int(round((rows * CELL - feet) / CELL))
	if h <= climb_height:
		return
	var gained := h - climb_height
	_add_score(gained * HEIGHT_SCORE)
	_fever_gain(FEVER_CLIMB_GAIN * float(gained))
	climb_height = h
	best_height = climb_height + floor_bonus
	EventBus.height_changed.emit(best_height)


## 줄을 지웠다 — 지운 줄 수만큼 층이 오른다 (clear_floors). 층당 점수도 같이 준다.
func _clear_floor_gain(cleared: int) -> void:
	floor_bonus += cleared
	best_height = climb_height + floor_bonus
	_add_score(cleared * HEIGHT_SCORE)
	floor_pop_n = cleared
	floor_pop_age = 0.0
	EventBus.height_changed.emit(best_height)


func rect_hits_solid(r: Rect2) -> bool:
	if _rect_hits_bounds(r):
		return true
	var x0 := int(floor(r.position.x / CELL))
	var x1 := int(floor((r.end.x - 0.01) / CELL))
	var y0 := int(floor(r.position.y / CELL))
	var y1 := int(floor((r.end.y - 0.01) / CELL))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if grid.has(Vector2i(x, y)):
				return true
	return false


## Walls, floor and (outside endless) ceiling — the pit boundary alone.
func _rect_hits_bounds(r: Rect2) -> bool:
	if r.position.x < 0.0 or r.end.x > COLS * CELL:
		return true
	if r.end.y > rows * CELL:
		return true
	if mode != Mode.ENDLESS and r.position.y < 0.0:
		return true
	return false


## What the player collides with: locked grid, walls, and the falling piece.
## The falling piece is a solid body — the player can never pass through it.
func rect_blocked_for_player(r: Rect2) -> bool:
	return rect_hits_solid(r) or piece_hits_rect(r) or bomb_blocks_rect(r)


## 폭탄 몸 (2026-12-28 원더 "폭탄 블록에도 충돌 처리가 되게 해서 캐릭터가 뚫고 지나가지 않게") — 격자에 앉은 폭탄("B")은
## 원래 블록처럼 막고, 떨어지는 폭탄과 째깍 폭탄(장비, 격자 칸이 아니다)도 냥이를 막는다(옆으로 못 지나가고 위에 선다).
## 지금 어느 냥이든 몸이 걸쳐 있는 폭탄은 빼고 본다 — 놓은 칸에 서 있는 냥이·머리 위로 내려온 폭탄에 끼지 않고,
## 몸이 그 칸을 벗어난 뒤부터 막는다. docs/systems/endless_bomb.md 1.2절.
func bomb_blocks_rect(r: Rect2) -> bool:
	if bomb_drops.is_empty() and plants.is_empty() and wfx.is_empty():
		return false
	for q: Rect2 in bomb_bodies():
		if q.intersects(r) and not _body_in_cat(q):
			return true
	return false


## 냥이를 막는 폭탄 몸들 — 떨어지는 폭탄(예고 끝난 것) + 째깍 폭탄 칸. 째깍 폭탄은 판을 굴리는 쪽은 plants, 동료 화면·리플레이는
## 받은 그림(wfx 8번, 아직 안 터진 것)으로 안다.
func bomb_bodies() -> Array:
	var out: Array = []
	for e: Array in bomb_drops:
		if float(e[2]) <= 0.0:
			out.append(Rect2(float(e[0]) * CELL, float(e[1]), CELL, CELL))
	var cells := {}
	for e: Array in plants:
		cells[e[0]] = true
	for e: Array in wfx:
		if int(e[0]) == 8 and float(e[3]) < wfx_life(e):
			var at: Vector2 = e[1]
			cells[Vector2i(int(floor(at.x / CELL)), int(floor(at.y / CELL)))] = true
	for c: Vector2i in cells:
		out.append(_cell_rect(c))
	return out


func _body_in_cat(q: Rect2) -> bool:
	for c: Player in _board_cats():
		if c != null and c.alive and c.rect().intersects(q.grow(-1.0)):
			return true
	return false


func piece_hits_rect(r: Rect2) -> bool:
	if piece_state != PieceState.TRACKING and piece_type != "":
		for c in _cells(piece_type, piece_rot, piece_pos):
			if _cell_rect(c).intersects(r):
				return true
	for e: Dictionary in loose:
		for c: Vector2i in _loose_cells(e):
			if _cell_rect(c).intersects(r):
				return true
	return false


func _track(delta: float) -> void:
	if no_spin:
		# 유저는 냥이만 조작한다 (2026-12-09 원더) — 블록은 나온 자리에서 기다림 없이 바로 떨어진다.
		# 앞 블록이 아직 그 줄을 지나는 중이면 _detach_piece 가 다음 프레임으로 미룬다.
		_release_piece()
		return
	if turn:
		_turn_track(delta)
		return
	if not simple and _drop_tap():
		# 두 번 누르기 = 방금 놓은 블록을 하드드롭. 한 번 = 지금 블록을 놓는다.
		var now := Time.get_ticks_msec() / 1000.0
		if now - drop_tap_time <= DROP_DOUBLE_TAP and _hard_drop_loose():
			drop_tap_time = -1e9
			return
		if not _drop_locked():
			drop_tap_time = now
			_release_piece()
			return
	track_timer += delta
	track_move_timer += delta
	piece_pos.y = _spawn_row()
	if simple and drop_t > 0.0:
		# 자리가 정해졌다 — 더 따라가지 않고 그 자리에서 경고하다 떨어진다.
		drop_t -= delta
		if drop_t <= 0.0:
			drop_t = 0.0
			_drop_fx()
			_release_piece()
		return
	var moved := false
	while track_move_timer >= TRACK_STEP:
		track_move_timer -= TRACK_STEP
		var target := _track_target()
		var dir := signi(target - piece_pos.x)
		if dir != 0 and not _piece_collides(piece_rot, piece_pos + Vector2i(dir, 0), true):
			piece_pos.x += dir
			moved = true
			# 눈은 한 박자 늦게 따라온다 — 칸 단위 이동이 미끄러지듯 보이게.
			slide_off = clampf(slide_off - float(dir), -1.5, 1.5)
	if simple:
		_hover(delta, moved)
		if not playing or piece_state != PieceState.TRACKING:
			return
	if track_timer >= _track_time():
		if simple:
			_lock_in()  # 상한에 걸려도 피할 시간은 준다
			return
		_release_piece()


## 턴 규칙: 지금 블록 차례인가 — 블록이 맨 위에서 자리를 고르는 중(냥이는 멈춘다).
## 피버타임 중에는 피버가 먼저다 (판이 멎고 냥이 혼자 솟는다).
func block_turn() -> bool:
	return turn and playing and piece_type != "" and piece_state == PieceState.TRACKING \
			and not fever_on()


## 차례 표시를 쓰는 판인가 — 냥이 머리 위 화살표·"블록/냥이 차례" 띠·테두리 게이지·차례 소리,
## 아래 패드의 차례 배지(main.gd)와 상대 미니 우물의 블록 깜빡임(대전).
## 냥이만 조작하는 판(no_spin)은 블록 차례가 없어 차례 표시도 없다 (2026-12-10 원더:
## "예전 시스템인 블록턴, 냥이턴 UI 가 남아 있다"). 표시만 끈다 — 규칙 쪽 turn 값은 그대로.
func turn_ui() -> bool:
	return turn and not no_spin


## 턴 규칙: 냥이 차례인가 — 놓은 블록이 떨어지는 동안(닿을 때까지).
func cat_turn() -> bool:
	return turn and playing and not block_turn()


## 턴 규칙의 난이도 단계: 플레이 시간 PACE_STEP_TIME초마다 +1 (스테이지·무한 공통).
func pace() -> int:
	return mini(int((run_time + diff_head * DIFF_HEAD_SEC) / PACE_STEP_TIME), PACE_MAX)


## 난이도 곡선이 읽는 층 — 화면 층수 + 판 난이도 앞당김(diff_head).
func diff_floor() -> int:
	return best_height + diff_head


## 블록 차례 제한 시간 (0 = 제한 없음). 스테이지·무한 모두 플레이 시간(pace)으로만 줄어든다.
func turn_time() -> float:
	if TURN_TIME_BASE <= 0.0:
		return 0.0
	return maxf(TURN_TIME_BASE * pow(TURN_TIME_RATE, pace()), TURN_TIME_MIN)


## 난이도 단계가 오른 순간 — 배너 "속도 UP!" + 소리 + 살짝 흔들림.
func _pace_up_fx() -> void:
	shake(10.0)
	GameState.haptic(0.6, 0.15)
	banner_key = "FX_SPEED_UP"
	banner_age = 0.0
	banner_y = player.position.y - CELL * 1.6 if player else rows * CELL * 0.4
	Sfx.play("milestone")


## 블록 차례: 블록은 냥이를 따라가지 않는다. 좌우 = 한 칸(누르고 있으면 반복), 회전은
## _process가 받는다. 낙하 키(`바로 내리기`)를 누르거나 제한 시간 turn_time()이 지나면
## 그 자리에 놓인다. 점프는 블록 차례에 아무 일도 하지 않는다.
## 높이는 대기 줄(화면 맨 윗줄)을 따라가되, 표준(SRS) 벽 차기로 생긴 위아래 이동은 그대로 남는다.
func _turn_track(delta: float) -> void:
	track_timer += delta
	# 대기 줄은 화면(카메라)을 따라가고, 벽 차기로 생긴 위아래 이동은 그 위에 남긴다.
	var y := _spawn_row() + turn_kick_y
	if y != piece_pos.y and not _piece_collides(piece_rot, Vector2i(piece_pos.x, y), false):
		piece_pos.y = y
	if _drop_tap():
		_turn_place()  # "바로 내리기" 버튼 · 키보드 낙하 키
		return
	if aim:
		_aim_track(delta)
		var lim0 := turn_time()
		if lim0 > 0.0 and track_timer >= lim0:
			_turn_place()
		return
	for dir: int in [-1, 1]:
		var act := "move_left" if dir == -1 else "move_right"
		if not Input.is_action_pressed(act):
			_turn_hold[dir] = -1.0
		elif Input.is_action_just_pressed(act):
			_turn_hold[dir] = 0.0
			_turn_shift(dir)
		elif float(_turn_hold[dir]) >= 0.0:
			# 차례가 시작되기 전부터 누르고 있던 손가락은 한 번 떼야 센다 (-1 그대로).
			_turn_hold[dir] = float(_turn_hold[dir]) + delta
			while float(_turn_hold[dir]) >= TURN_MOVE_DELAY:
				_turn_hold[dir] = float(_turn_hold[dir]) - TURN_MOVE_REPEAT
				if not _turn_shift(dir):
					break
	var lim := turn_time()
	if lim > 0.0 and track_timer >= lim:
		_turn_place()  # 상한 — 누르고만 있어도 언젠가는 놓인다


## 블록 차례에 블록을 한 칸 옮긴다. 벽이나 쌓인 칸에 막히면 false.
func _turn_shift(dir: int) -> bool:
	if _piece_collides(piece_rot, piece_pos + Vector2i(dir, 0), false):
		return false
	piece_pos.x += dir
	slide_off = clampf(slide_off - float(dir), -1.5, 1.5)
	Sfx.play("click", 1.6, -12.0)
	return true


## 냥이 조준의 블록 차례: 블록은 냥이 칸(+ 조준 칸 aim_off) 위를 따라간다.
## 조준은 냥이가 막혀(aim_push) 같은 방향을 누르는 동안만 늘고, 반대로 누르면 곧바로,
## 손을 떼면 AIM_HOLD 뒤에 한 칸씩 냥이 쪽으로 돌아온다. 냥이가 움직이는 쪽과 조준이 같으면 그대로.
func _aim_track(delta: float) -> void:
	var held := int(signf(Input.get_axis("move_left", "move_right")))
	var base := _track_target()
	var rng := _aim_range()
	var back := false
	if aim_push != 0 and signi(aim_off) != -aim_push:
		# 막혔다 — 조준만 그쪽으로 더 간다.
		_aim_back_t = 0.0
		_aim_push_t += delta
		while _aim_push_t >= AIM_PUSH_DELAY:
			_aim_push_t -= AIM_PUSH_REPEAT
			var nx := base + aim_off + aim_push
			if nx < rng.x or nx > rng.y or absi(aim_off + aim_push) > AIM_MAX:
				break
			aim_off += aim_push
			Sfx.play("click", 1.9, -14.0)
	else:
		_aim_push_t = 0.0
		if aim_off != 0 and (held == -signi(aim_off) or aim_push == -signi(aim_off)):
			back = true  # 반대로 누르면 기다리지 않고 돌아온다
			_aim_back_t = maxf(_aim_back_t, AIM_HOLD)
		elif aim_off != 0 and held == 0:
			back = true
		if back:
			_aim_back_t += delta
			while aim_off != 0 and _aim_back_t >= AIM_HOLD + AIM_BACK_STEP:
				_aim_back_t -= AIM_BACK_STEP
				aim_off -= signi(aim_off)
		else:
			_aim_back_t = 0.0
	# 벽 밖으로 나간 조준은 냥이가 벽에서 멀어진 만큼 줄여 둔다 (갑자기 튀어나오지 않게).
	aim_off = clampi(aim_off, -AIM_MAX, AIM_MAX)
	var target := clampi(base + aim_off, rng.x, rng.y)
	aim_off = target - base
	_aim_move_t += delta
	while _aim_move_t >= AIM_FOLLOW_STEP:
		_aim_move_t -= AIM_FOLLOW_STEP
		var dir := signi(target - piece_pos.x)
		if dir == 0 or _piece_collides(piece_rot, piece_pos + Vector2i(dir, 0), false):
			_aim_move_t = 0.0
			break
		piece_pos.x += dir
		slide_off = clampf(slide_off - float(dir), -1.5, 1.5)


## 지금 블록 모양으로 블록 원점이 설 수 있는 가로 범위 (x = 왼쪽 끝, y = 오른쪽 끝).
func _aim_range() -> Vector2i:
	var min_dx := 3
	var max_dx := 0
	for c: Vector2i in Board.SHAPES[piece_type][piece_rot]:
		min_dx = mini(min_dx, c.x)
		max_dx = maxi(max_dx, c.x)
	return Vector2i(-min_dx, COLS - 1 - max_dx)


## 냥이 조준: 이 칸으로 걸어 나가면 발밑에 디딜 곳 없이 용암으로 떨어지는가 (무한의 계단만 —
## 규칙 차이: 스테이지는 우물 바닥이 늘 있다). 조준 차례에 냥이가 용암 턱에서 멈추는 데 쓴다.
func aim_lava_col(col: int, feet_y: float) -> bool:
	if mode != Mode.ENDLESS or col < 0 or col >= COLS:
		return false
	var y := int(floor((feet_y + 1.0) / CELL))
	while float(y) * CELL < lava_y:
		if y >= rows or grid.has(Vector2i(col, y)):
			return false
		y += 1
	return true


## 놓기 — 블록이 떨어지기 시작하고 냥이 차례가 된다. 놓는 데 쓴 점프는 냥이가 먹지 않는다.
func _turn_place() -> void:
	_turn_hold = {-1: -1.0, 1: -1.0}
	_drop_fx()
	land_squash = 0.35
	if player:
		player.eat_jump = true
	_release_piece()
	if piece_type == "":
		turn_tag = 0.0


## 블록 차례에 블록이 "서 있는" 칸의 한가운데 (칸 단위, 3안 손가락 칸 조작이 냥이 대신 본다).
## 늘 칸 한가운데(n + 0.5)를 돌려준다 — 폭이 짝수인 블록도 한 칸 기준이 있어야 왔다 갔다 하지 않는다.
func piece_center_col() -> float:
	var lo := COLS
	var hi := -1
	for c: Vector2i in _cells(piece_type, piece_rot, piece_pos):
		lo = mini(lo, c.x)
		hi = maxi(hi, c.x)
	return float(lo + (hi - lo + 1) / 2) + 0.5


## 간편 규칙: 블록이 냥이를 따라잡아(또는 막혀 더 못 가고) 제자리에 선 동안 시간을 센다.
## 냥이가 움직여 블록이 다시 따라가면 처음부터. 우물 밖에서 기다리는 동안은 세지 않는다.
## 다 차면 스스로 놓는다 — 새 블록 직후의 놓기 잠금(DROP_LOCK_TIME)은 그대로 지킨다.
func _hover(delta: float, moved: bool) -> void:
	if moved and HOVER_RESET_ON_MOVE:
		hover_t = 0.0
		return
	if mode != Mode.ENDLESS and piece_pos.y < 0:
		return
	hover_t += delta
	if hover_t >= HOVER_DROP_TIME and not _drop_locked():
		_lock_in()


## 자리 확정 — "철컥": 블록이 그 칸에 박히듯 멈추고(작은 반동·소리), 이제 DROP_DELAY 뒤에 떨어진다.
func _lock_in() -> void:
	drop_t = DROP_DELAY
	land_squash = 0.45
	shake(1.5)
	Sfx.play("crack", 1.5, -6.0)


## 스스로 떨어지는 순간: 움츠렸던 블록이 툭 놓인다 (먼지 몇 점 · 작은 흔들림 · 소리).
func _drop_fx() -> void:
	var cells := _cells(piece_type, piece_rot, piece_pos)
	var low := -1e9
	for c: Vector2i in cells:
		low = maxf(low, _cell_rect(c).end.y)
	for c: Vector2i in cells:
		var r := _cell_rect(c)
		if r.end.y >= low - 1.0:
			_spawn_dust(Vector2(r.get_center().x, r.end.y), 2, 0.3)
	shake(2.0)
	Sfx.play("shove", 1.25, -4.0)


## 간편 규칙의 "곧 떨어진다" 정도 (0..1). 놓기 잠금 중이면 1 직전에서 기다린다.
func hover_k() -> float:
	if not simple or turn or piece_state != PieceState.TRACKING or HOVER_DROP_TIME <= 0.0:
		return 0.0
	if drop_t > 0.0 and DROP_DELAY > 0.0:
		return HOVER_FX_SHARE + (1.0 - HOVER_FX_SHARE) * (1.0 - drop_t / DROP_DELAY)
	return HOVER_FX_SHARE * clampf(hover_t / HOVER_DROP_TIME, 0.0, 1.0)


## 자리가 정해져 피할 시간을 세는 중인가.
func drop_pending() -> bool:
	return simple and drop_t > 0.0 and piece_state == PieceState.TRACKING


## 막 나온 블록은 잠깐 낙하 키를 받지 않는다 (두 번 누르기 하드드롭은 방금 놓은
## 블록 몫이라 그대로 통한다). 추적 시간이 더 짧으면 그 시간까지만 잠근다.
func _drop_locked() -> bool:
	return track_timer < minf(DROP_LOCK_TIME, _track_time())


## Origin column the tracking piece steers toward. The default "-2" centers
## the 4-wide spawn box on the cat, but shapes/rotations whose occupied cells
## sit inside the box (vertical I = one column, rotated T/S/O = two) would
## then stop short of a wall-hugging cat. Clamp the target so the piece keeps
## sliding until its real footprint covers the cat's column.
func _track_target() -> int:
	var min_dx := 3
	var max_dx := 0
	for c: Vector2i in Board.SHAPES[piece_type][piece_rot]:
		min_dx = mini(min_dx, c.x)
		max_dx = maxi(max_dx, c.x)
	var pcol := int(player.position.x / CELL)
	return clampi(pcol - 2, pcol - max_dx, pcol - min_dx)


## The countdown ended (or the drop key sent the piece down). Both modes detach
## the piece into [member loose] so the next one starts tracking immediately.
func _release_piece() -> void:
	_detach_piece()


## The tracked piece lets go and free-falls on its own — locked out of
## rotation from here — while the next piece appears at the top right away.
func _detach_piece() -> void:
	if _piece_collides(piece_rot, piece_pos, false):
		if topout_rules():
			_top_out()
		else:
			_kill_player()  # true block out: the locked stack reached the spawn row
		return
	if _cells_hit_loose(_cells(piece_type, piece_rot, piece_pos), -1):
		return  # the previous piece still fills this lane — try again next frame
	loose.append({"t": piece_type, "r": piece_rot, "p": piece_pos,
			"s": PieceState.FALLING, "ft": 0.0, "lt": 0.0, "o": piece_ore,
			"f0": piece_pos.y, "k": piece_spike})
	if treats != null and not treats.active.is_empty():
		loose.back()["coat"] = treats.active
	if entry_style > 0 and no_spin and not piece_spike:
		loose.back()["entry_age"] = entry_age
	piece_spike = false
	if _resolve_loose_overlap(loose.size() - 1) or not playing:
		return
	if simple or no_spin:
		piece_type = ""  # 다음 블록은 이 블록이 닿은 뒤에 (_await_landing) — no_spin 은 spawn_gap() 뒤에
		await_spawn = true
		land_grace_t = 0.0
		spawn_wait = spawn_gap()
		return
	_spawn_piece()


## 간편 규칙: 떨어지는 블록이 하나도 없으면(전부 닿았으면) 곧바로 다음 블록을 낸다.
func _await_landing(delta: float = 0.0) -> void:
	if not await_spawn or not playing or _shutter_on():
		return
	if no_spin:
		# 냥이만 조작하는 판: 앞 블록이 닿기 전이라도 간격이 차면 다음 블록이 나온다
		spawn_wait -= delta
		if spawn_wait > 0.0:
			return
		await_spawn = false
		_spawn_piece()
		return
	if turn and not loose.is_empty():
		return  # 턴 규칙: 닿은 블록이 박히고 줄 지우기까지 끝난 뒤에 블록 차례
	if turn and land_grace_t < TURN_LAND_GRACE:
		land_grace_t += delta  # 턴 규칙: 박힌 뒤에도 TURN_LAND_GRACE초 더 냥이 차례
		return
	for e: Dictionary in loose:
		if e.s == PieceState.FALLING:
			return
	await_spawn = false
	_spawn_piece()


func _loose_cells(e: Dictionary) -> Array:
	return _loose_cells_at(e, e.p)


## 떨어지는 블록이 pos 에 있을 때 남은 칸 — 장비에 맞아 부서진 칸("x", 모양 칸 번호 비트)은 뺀다
## (2026-12-15 원더 "각각의 발사체가 블록 1×1 영역을 파괴, 블록 전체가 아닌 한 칸").
func _loose_cells_at(e: Dictionary, pos: Vector2i) -> Array:
	var all := _cells(e.t, e.r, pos)
	var gone := int(e.get("x", 0))
	if gone == 0:
		return all
	var out: Array = []
	for i in all.size():
		if gone & (1 << i) == 0:
			out.append(all[i])
	return out


## Any of the given cells occupied by a loose piece (other than #exclude)?
func _cells_hit_loose(cells: Array, exclude: int) -> bool:
	for i in loose.size():
		if i == exclude:
			continue
		for c: Vector2i in _loose_cells(loose[i]):
			if c in cells:
				return true
	return false


## Cells one step in the given direction hit a wall, the grid or another
## loose piece. dir (0,1) = falling, (±1,0) = shove.
func _loose_blocked(i: int, dir: Vector2i) -> bool:
	var e: Dictionary = loose[i]
	var moved: Array = _loose_cells_at(e, e.p + dir)
	for c: Vector2i in moved:
		if c.x < 0 or c.x >= COLS or c.y >= rows or grid.has(c):
			return true
	return _cells_hit_loose(moved, i)


## Steps every detached piece: fall, land into the shovable grace, lock.
## Oldest (lowest) pieces step first so mid-air stacks settle bottom-up.
func _step_loose(delta: float) -> void:
	var interval := _fall_interval()
	if _drop_held():
		interval /= SOFT_DROP_FACTOR
	var i := 0
	while i < loose.size():
		var e: Dictionary = loose[i]
		if e.s == PieceState.FALLING:
			if e.has("entry_age"):
				e.entry_age += delta
				if e.entry_age >= ENTRY_TIME:
					e.erase("entry_age")
			e.ft += delta
			while e.ft >= interval and playing:
				e.ft -= interval
				if _loose_blocked(i, Vector2i(0, 1)):
					if _rests_on_falling(i):
						e.ft = 0.0  # 아래 블록도 떨어지는 중 — 앉지 않고 그 블록을 따라 내려간다
						break
					_land_loose(e, 0)
					break
				e.p += Vector2i(0, 1)
				if _drop_held():
					_push_trail_cells(_loose_cells(e), 1, Board.COLORS[e.t], 0.5)
				if _resolve_loose_overlap(i) or not playing:
					return
		elif e.s == PieceState.LANDED:
			if not _loose_blocked(i, Vector2i(0, 1)) and (not pin_landed or e.get("shoved", false)):
				# Shoved off a ledge (or the floor cleared): fall again.
				# 앉은 블록 고정 판은 아래가 사라져도 그대로 — 대시로 밀려 난 것만 다시 떨어진다.
				e.s = PieceState.FALLING
				e.ft = 0.0
				e.f0 = e.p.y
			else:
				e.lt += delta
				# 턴 규칙은 밀 수단(대시)이 없어 닿는 즉시 박는다 — 냥이 차례가 곧바로 끝난다.
				if e.lt >= (0.0 if turn else LOCK_GRACE):
					loose.remove_at(i)
					if treats != null:
						treats.merging = e.get("coat",[])
					_merge_piece(e.t, e.r, e.p, int(e.get("o", -1)), bool(e.get("k", false)), int(e.get("x", 0)))
					if treats != null:
						treats.merging = []
					if not playing:
						return
					continue
		i += 1


## 바로 아래를 막는 것이 떨어지는 중인 다른 블록뿐인가 — 그러면 앉지 않는다 (2026-12-19 원더 제보 "멀티에서 블록이 공중에서 멈춤").
## 먼저 나온 블록이 먼저 걷는데, 냥냥 장풍(위·옆으로 보내기)으로 먼저 나온 블록이 나중 블록 위로 가면 아래 블록에 막혀 '앉고',
## 앉은 블록 고정(pin_landed)에 걸려 아래 블록이 떠난 뒤에도 공중에 멈춰 박혔다.
func _rests_on_falling(i: int) -> bool:
	var e: Dictionary = loose[i]
	var own := _loose_cells(e)
	var on_falling := false
	for c: Vector2i in _loose_cells_at(e, e.p + Vector2i(0, 1)):
		if c in own:
			continue
		if c.x < 0 or c.x >= COLS or c.y >= rows or grid.has(c) or _solid_for_loose(c):
			return false
		for j in loose.size():
			if j != i and c in _loose_cells(loose[j]):
				if loose[j].s != PieceState.FALLING:
					return false
				on_falling = true
	return on_falling


## 떨어지는 블록을 막는 판 고유의 칸 (대전·서바이벌의 방해 칸) — 기본 판에는 없다.
func _solid_for_loose(_c: Vector2i) -> bool:
	return false


## 떨어져 나간 블록이 스택/바닥에 닿았다: 낙하 거리만큼 세게, 하드드롭이면 더 세게.
func _land_loose(e: Dictionary, dropped: int) -> void:
	e.s = PieceState.LANDED
	e.lt = 0.0
	e.ft = 0.0
	var fallen := maxi(dropped, (e.p as Vector2i).y - int(e.get("f0", (e.p as Vector2i).y)))
	var power := clampf(0.25 + fallen / 16.0, 0.25, 1.0)
	if dropped > 0:
		power = minf(power * 1.5, 1.0)
	var sq := land_squash
	# A skipped draw or a hard drop can reach the simulation landing first.
	var soft: bool = _uses_jelly_fall() and not e.get("k", false)
	if soft and not _jelly_contacts.has([e.t, e.r, e.p]):
		_jelly_touch()
	_impact(_loose_cells(e), Board.COLORS[e.t], power, soft)
	if Fx.tex("fx_land") != null:
		land_squash = sq  # 모바일: 눌림은 위에 매달린 다음 블록이 아니라 닿은 블록이 받는다 (_draw_loose)


## 두 번 누르기: 가장 최근에 놓은 블록이 아직 떨어지는 중이면 바닥까지 꽂는다.
## 놓은 블록이 이미 앉았으면 false — 호출부가 평소처럼 지금 블록을 놓는다.
func _hard_drop_loose() -> bool:
	if loose.is_empty():
		return false
	var i := loose.size() - 1
	var e: Dictionary = loose[i]
	if e.s != PieceState.FALLING:
		return false
	var from_y: int = (e.p as Vector2i).y
	while playing and not _loose_blocked(i, Vector2i(0, 1)):
		e.p += Vector2i(0, 1)
		if _resolve_loose_overlap(i) or not playing:
			return true
	var swept: int = (e.p as Vector2i).y - from_y
	if swept > 0:
		_push_trail_cells(_loose_cells(e), swept, Board.COLORS[e.t], 0.6)
		Sfx.play("harddrop")
	_land_loose(e, swept)
	return true


## Dash: shoves whichever detached piece the cat slammed into.
func _shove_loose(dir: int, max_cells: int) -> bool:
	var probe := player.rect()
	probe.position.x += dir * CELL * 0.75
	var target := -1
	for i in loose.size():
		for c: Vector2i in _loose_cells(loose[i]):
			if _cell_rect(c).intersects(probe):
				target = i
				break
		if target >= 0:
			break
	if target < 0:
		return false
	var e: Dictionary = loose[target]
	var moved := false
	var cells := 0
	while cells < max_cells and not _loose_blocked(target, Vector2i(dir, 0)):
		e.p += Vector2i(dir, 0)
		e["shoved"] = true  # 밀려 난 블록은 앉은 블록 고정을 벗어난다 (_step_loose)
		moved = true
		cells += 1
		_shoving = true
		var hit := _resolve_loose_overlap(target)
		_shoving = false
		if hit or not playing:
			break
	if moved:
		Sfx.play("shove")
	return moved


func _start_fall() -> void:
	piece_state = PieceState.FALLING
	fall_timer = 0.0
	fall_from = piece_pos.y
	hard_drop_rows = 0
	# Classic Tetris block out: the stack reaches the spawn area and the
	# piece has nowhere to start falling.
	if _piece_collides(piece_rot, piece_pos, false):
		_kill_player()
		return
	_resolve_piece_overlap()


func _fall(delta: float) -> void:
	# Double-tap soft drop slams the piece all the way down.
	if _drop_tap():
		var now := Time.get_ticks_msec() / 1000.0
		if now - drop_tap_time <= DROP_DOUBLE_TAP:
			drop_tap_time = -1e9
			_hard_drop()
			return
		drop_tap_time = now
	fall_timer += delta
	var interval := _fall_interval()
	if _drop_held():
		interval /= SOFT_DROP_FACTOR
	while fall_timer >= interval and playing:
		fall_timer -= interval
		if _piece_collides(piece_rot, piece_pos + Vector2i(0, 1), false):
			_land()
			return
		piece_pos.y += 1
		if _drop_held():
			_push_trail(1, 0.5)  # 빠르게 내려올 때만 자국이 남는다
		if _resolve_piece_overlap():
			return


## Touched down: hold briefly in a shovable state before locking for real.
func _land() -> void:
	var was := piece_state
	piece_state = PieceState.LANDED
	land_timer = 0.0
	if was == PieceState.LANDED or piece_type == "":
		return
	# 멀리서 떨어질수록, 하드드롭일수록 세게 박힌다.
	var fallen := maxi(hard_drop_rows, piece_pos.y - fall_from)
	var power := clampf(0.25 + fallen / 16.0, 0.25, 1.0)
	if hard_drop_rows > 0:
		power = minf(power * 1.5, 1.0)
	_impact(_cells(piece_type, piece_rot, piece_pos), Board.COLORS[piece_type], power)
	hard_drop_rows = 0


func _landed(delta: float) -> void:
	# Shoved off a ledge (or the ground cleared): resume falling.
	if not _piece_collides(piece_rot, piece_pos + Vector2i(0, 1), false):
		piece_state = PieceState.FALLING
		fall_timer = 0.0
		fall_from = piece_pos.y
		return
	# Tapping down locks it in place immediately.
	if _drop_tap():
		_lock_piece()
		return
	land_timer += delta
	if land_timer >= LOCK_GRACE:
		_lock_piece()


## Dash impact from the player shoves the piece sideways up to max_cells
## (the cat's push stat; default slams to the wall or the nearest locked
## block). Works while falling and during the landed grace window.
func shove_piece(dir: int, max_cells: int = COLS) -> bool:
	if not loose.is_empty() and _shove_loose(dir, max_cells):
		return true
	if piece_state == PieceState.TRACKING or piece_type == "":
		return false
	var moved := false
	var cells := 0
	while cells < max_cells \
			and not _piece_collides(piece_rot, piece_pos + Vector2i(dir, 0), false):
		piece_pos.x += dir
		moved = true
		cells += 1
		slide_off = clampf(slide_off - float(dir), -2.5, 2.5)
		_shoving = true
		var hit := _resolve_piece_overlap()
		_shoving = false
		if hit or not playing:
			Sfx.play("shove")
			_shove_impact()
			return true
	if moved:
		Sfx.play("shove")
		_shove_impact()
	return moved


func _hard_drop() -> void:
	var from_y := piece_pos.y
	while playing and not _piece_collides(piece_rot, piece_pos + Vector2i(0, 1), false):
		piece_pos.y += 1
		if _resolve_piece_overlap():
			return
	if playing:
		hard_drop_rows = piece_pos.y - from_y
		if hard_drop_rows > 0:
			_push_trail(hard_drop_rows, 0.6)
			Sfx.play("harddrop")
		_land()


## The falling piece overlaps the player: drive them straight down with it,
## sideways only as a last resort. Death only when truly pinned — crushed.
func _resolve_piece_overlap() -> bool:
	return _resolve_overlap_cells(_cells(piece_type, piece_rot, piece_pos))


func _resolve_loose_overlap(i: int) -> bool:
	return _resolve_overlap_cells(_loose_cells(loose[i]))


func _resolve_overlap_cells(piece_cells: Array) -> bool:
	var pr := player.rect().grow(-CRUSH_MARGIN)
	var cell_rects: Array = []
	var overlapping: Array = []
	for c in piece_cells:
		var r := _cell_rect(c)
		cell_rects.append(r)
		if r.intersects(pr):
			overlapping.append(r)
	if overlapping.is_empty():
		if kind_hits:
			_unstick_from_piece(cell_rects)
		return false
	var full := player.rect()
	var d_down := 0.0
	var d_left := 0.0
	var d_right := 0.0
	for r in overlapping:
		d_down = maxf(d_down, r.end.y - full.position.y)
		d_left = maxf(d_left, full.end.x - r.position.x)
		d_right = maxf(d_right, r.end.x - full.position.x)
	var sides := [
		[Vector2(-(d_left + 1.0), 0.0), d_left],
		[Vector2(d_right + 1.0, 0.0), d_right],
	]
	sides.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	# Down always wins: a descending block shoves the player beneath it.
	var candidates := [[Vector2(0.0, d_down + 1.0), d_down, CELL * 1.6]]
	# 봐주기 판: 위에서 내려온 블록이 몸을 반 넘게 덮었으면 옆으로 빠져나가지 못한다 — 깔린다.
	# 옆에서 밀려온 블록(대시·밀기)은 예전처럼 한 칸까지 같이 밀린다.
	var side_max := SIDE_ESCAPE if kind_hits and not _shoving else CELL
	for s in sides:
		candidates.append([s[0], s[1], side_max])
	# 한 칸 입구에 발끝만 걸린 경우. 기존 경로를 먼저 시도하고 같은 열 안에서만 보정한다.
	if kind_hits and not _shoving and d_down <= CELL:
		var col_x := floorf(full.get_center().x / CELL) * CELL
		var dx := clampf(full.position.x, col_x, col_x + CELL - full.size.x) - full.position.x
		if absf(dx) > 0.0 and absf(dx) <= CRUSH_MARGIN:
			var shift := Vector2(dx, d_down + 1.0)
			var slot := Rect2(full.position + shift, full.size)
			var aligned := Rect2(slot.position.x, full.position.y, full.size.x, full.size.y)
			if not rect_hits_solid(aligned.merge(slot)) and not rect_blocked_for_player(slot):
				candidates.append([shift, d_down, CELL])
	for cand in candidates:
		if cand[1] > cand[2]:
			continue
		var moved := Rect2(full.position + cand[0], full.size)
		if rect_hits_solid(moved) or (kind_hits and _landed_loose_hits(moved.grow(-CRUSH_MARGIN))):
			continue
		var still_overlaps := false
		for r in cell_rects:
			if r.intersects(moved.grow(-CRUSH_MARGIN)):
				still_overlaps = true
				break
		if still_overlaps:
			continue
		player.position += cand[0]
		if cand[0].y > 0.0:
			# Carry the piece's fall speed so the player is driven downward.
			player.velocity.y = maxf(player.velocity.y, CELL / _fall_interval())
			player.on_floor = false
		return false
	if kind_hits and not _deep_overlap(overlapping, full):
		return false  # 살짝 걸쳤다 — 봐준다. 깊이 파고들면(머리 위로 내려오는 블록) 그때 깔린다
	_kill_player()
	return true


## 앉아서 박히기 직전(LANDED)인 블록 — 바닥과 같다. 그 속으로 밀어 넣으면 겹친 채로 살아남는다.
func _landed_loose_hits(r: Rect2) -> bool:
	for e: Dictionary in loose:
		if e.s == PieceState.LANDED:
			for c: Vector2i in _loose_cells(e):
				if _cell_rect(c).intersects(r):
					return true
	return false


## 떨어지는 블록이 몸 가장자리에 살짝(CRUSH_MARGIN 안) 파고들었다 — 깔림은 아니지만 겹친 채로 두면
## 어느 쪽으로도 못 움직여 블록 아랫면에 매달린다. 가장 조금 움직이는 쪽으로 떼어 놓는다.
func _unstick_from_piece(cell_rects: Array, max_move := CRUSH_MARGIN + 1.0) -> void:
	var full := player.rect()
	var d_down := 0.0
	var d_left := 0.0
	var d_right := 0.0
	for r: Rect2 in cell_rects:
		if r.intersects(full):
			d_down = maxf(d_down, r.end.y - full.position.y)
			d_left = maxf(d_left, full.end.x - r.position.x)
			d_right = maxf(d_right, r.end.x - full.position.x)
	if d_down <= 0.0:
		return
	var moves := [Vector2(0.0, d_down + 0.1), Vector2(-d_left - 0.1, 0.0), Vector2(d_right + 0.1, 0.0)]
	moves.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length() < b.length())
	for m: Vector2 in moves:
		if m.length() > max_move:
			return
		if rect_blocked_for_player(Rect2(full.position + m, full.size)):
			continue
		player.position += m
		if m.y > 0.0:
			player.velocity.y = maxf(player.velocity.y, CELL / _fall_interval())
			player.on_floor = false
		return


## 겹친 칸이 냥이 몸 안쪽(가장자리 KIND_CRUSH 를 뺀 네모)까지 들어왔나.
func _deep_overlap(rects: Array, body: Rect2) -> bool:
	var core := body.grow(-KIND_CRUSH)
	for r: Rect2 in rects:
		if r.intersects(core):
			return true
	return false


## 깔림 판정에 쓰는 몸 여백 — 봐주기 판은 KIND_CRUSH (대전 방해 칸 등이 쓴다).
func crush_margin() -> float:
	return KIND_CRUSH if kind_hits else CRUSH_MARGIN


func _lock_piece() -> void:
	var spike := piece_spike
	piece_spike = false
	if _merge_piece(piece_type, piece_rot, piece_pos, piece_ore, spike):
		_spawn_piece()


## Locks a piece's cells into the grid: overflow, line clears and scoring.
## Serves both the active piece and detached (loose) endless pieces. Returns
## false when the game ended — or a rescue already spawned the next piece —
## and the caller must not spawn another.
func _merge_piece(t: String, r: int, pos: Vector2i, ore_idx := -1, spike := false, gone := 0) -> bool:
	var coating: Array = treats.merging if treats != null else []
	var overflow := false
	var cells := _cells(t, r, pos)
	for i in cells.size():
		if gone & (1 << i) != 0:
			continue  # 장비에 맞아 부서진 칸
		var c: Vector2i = cells[i]
		if treats != null and not coating.is_empty():
			treats.ice[c] = coating[i]
		grid[c] = HAZARDS.SPIKE if spike else t  # 가시 블록은 앉으면 네 칸 모두 가시 칸 (hazards.gd 가 시간을 잰다)
		cracked.erase(c)
		if i == ore_idx:
			ore[c] = true
		else:
			ore.erase(c)
		if mode == Mode.ENDLESS:
			# 무한의 계단: 우물에 천장은 없지만 화면 위 가장자리가 천장이다.
			# 떨어지던 블록이 스폰 줄을 위로 밀어 올려 스택이 화면 밖으로 계속
			# 자라는 일이 없게, 락되는 칸이 카메라 위 끝에 닿으면 끝낸다.
			if float(c.y) * CELL <= _screen_top_y():
				overflow = true
			elif topout_rules() and c.y < _endless_top_row():
				overflow = true  # 블록이 나오는 줄 위로 넘었다 — 블록 아웃
		elif c.y < 0:
			overflow = true
	if overflow:
		# Stack spilled over the top: the cat is buried.
		if topout_rules():
			_top_out()
		else:
			_kill_player()
		return false
	if not _free_player_from_grid():
		return false
	Sfx.play("lock")
	lock_flash.append([cells, 0.0, Board.COLORS[t]])
	shake(2.5)
	_add_score(10 * level)
	var cleared := _clear_lines()
	if cleared == 0:
		combo = 0
	else:
		combo += 1
		_line_clear_fx(cleared)
	if cleared > 0:
		total_lines += cleared
		# Classic pays the arcade table (40/100/300/1200 × stage, pre-level-up).
		var table: Array = Board.CLASSIC_SCORES if mode == Mode.CLASSIC else LINE_SCORES
		_add_score(table[cleared] * level)
		Sfx.play("clear", 1.0 + 0.07 * (cleared - 1))
		if mode == Mode.ENDLESS:
			if clear_floors:
				_clear_floor_gain(cleared)
			_endless_line_reward(cleared)
		elif mode == Mode.CLASSIC:
			_classic_line_progress(cleared)
		EventBus.lines_changed.emit(total_lines)
		if _shutter_on():
			return true  # 레벨 클리어 연출 중: 깔림 판정 없이 셔터가 내려온다
		if not _free_player_from_grid():
			return false
	return true


# --- 피버타임 -------------------------------------------------------------------


## 지금 피버타임이 돌고 있는가 (플레이어 상승·블록 정지·연출이 이 값을 본다).
func fever_on() -> bool:
	return fever_time > 0.0


## 지금 프레임의 상승 속도 (px/s). 별을 훑은 만큼 붙는다 — player.gd가 읽는다.
## 발동 직후 FEVER_ACCEL_TIME에 걸쳐 최고 속도까지 붙는다: 처음부터 등속으로
## 올라가면 아무리 빨라도 "빠르다"가 아니라 "그냥 그런 속도"로 읽힌다.
func fever_rise() -> float:
	var t := clampf((FEVER_TIME - fever_time) / FEVER_ACCEL_TIME, 0.0, 1.0)
	return FEVER_RISE * (1.0 + fever_boost) * (t * t * (3.0 - 2.0 * t))


## 게이지 충전. 무한의 계단에서, 피버가 돌고 있지 않을 때만 찬다 — 가만히 있어서
## 차는 길은 어디에도 없다. (피버 중 솟구쳐 오른 높이가 다음 피버를 채우면
## 무한 연쇄가 되므로, 발동 중에는 문이 닫혀 있는 것이 중요하다.)
func _fever_gain(amount: float) -> void:
	if no_fever or mode != Mode.ENDLESS or not playing or fever_on() or amount <= 0.0:
		return
	fever_gauge = minf(fever_gauge + amount, FEVER_MAX)
	EventBus.fever_changed.emit(fever_gauge / FEVER_MAX, 0.0)
	if fever_gauge >= FEVER_MAX:
		_fever_start()


## 발동: 용암을 한 번 크게 밀어내고, 고양이가 솟구칠 별길을 깐다.
func _fever_start() -> void:
	fever_gauge = 0.0
	fever_time = FEVER_TIME
	fever_flash = FEVER_FLASH_TIME
	fever_boost = 0.0
	fever_phase = 0.0
	lava_y += FEVER_LAVA_PUSH * CELL
	_fever_seed_coins()
	fever_streaks.clear()
	shake(16.0)
	_freeze(0.08)
	GameState.haptic(0.9, 0.25)
	banner_key = "FX_FEVER"
	banner_age = 0.0
	banner_y = player.position.y - CELL * 1.6 if player else rows * CELL * 0.4
	Sfx.play("fever")
	EventBus.fever_changed.emit(0.0, fever_time)


## 하늘에서 골드가 쏟아진다. 발동 순간 화면 위쪽에 미리 한 움큼 깔아 두어
## 첫 프레임부터 비가 오고, 그 뒤로는 `_fever_rain()`이 초당 FEVER_COIN_RATE개씩
## 흘려 보낸다.
func _fever_seed_coins() -> void:
	fever_coins.clear()
	fever_coin_acc = 0.0
	var top := _fever_sky_top()
	var bottom := player.position.y - CELL * 2.0
	for i in FEVER_COIN_SEED:
		var y := lerpf(bottom, top, (float(i) + randf()) / float(FEVER_COIN_SEED))
		_fever_drop_coin(y)


## 카메라 위쪽 가장자리(월드 y) — 코인이 태어나는 하늘. 카메라가 없으면(테스트)
## 아래로 그리는 거리만큼 위로 잡는다.
func _fever_sky_top() -> float:
	if cam:
		return _screen_top_y() - CELL
	return player.position.y - view_below


## 화면에서 우물이 실제로 보이는 아래 끝(화면 y). 세로는 터치 덱(y 1400~)이 불투명하게
## 덮으므로 그 윗선이다.
func _view_bottom_sy() -> float:
	var vp := get_viewport_rect().size
	return vp.y - portrait_deck if fitted() else vp.y - 16.0


## 카메라가 보여 주는 아래 끝(월드 y) — 용암이 이보다 아래면 화면 밖이다.
func _view_bottom_y() -> float:
	if cam == null:
		return INF
	var vp := get_viewport_rect().size
	# 카메라는 스무딩으로 position을 뒤따라가므로 실제로 보이는 중심을 쓴다.
	# (전역 좌표로 나오므로 보드 로컬로 옮긴다.)
	return follow_y + to_local(cam.get_screen_center_position()).y 			+ (_view_bottom_sy() - vp.y * 0.5) / maxf(cam.zoom.y, 0.05)


## 화면에 우물이 실제로 보이는 위 끝(보드 y) — 세로는 계기판 카드 아래(portrait_top).
## 카메라 스무딩을 따라 실제로 보이는 중심을 쓴다(화면에 붙어 있는 표시용).
func _view_top_y() -> float:
	return follow_y + _tracking_top_y()


func _tracking_top_y() -> float:
	if cam == null:
		return 0.0
	var vp := get_viewport_rect().size
	var sy := portrait_top if (portrait_top > 0.0 and fitted()) else 16.0
	return to_local(cam.get_screen_center_position()).y + (sy - vp.y * 0.5) / maxf(cam.zoom.y, 0.05)


## 카메라가 보여 주는 위쪽 끝(월드 y). 무한의 계단에서 스택이 여기 닿으면 끝이다.
## 카메라가 없으면(테스트) 닿을 수 없는 높이를 돌려준다.
func _screen_top_y() -> float:
	if cam == null:
		return -INF
	return cam.position.y - get_viewport_rect().size.y * 0.5 / maxf(cam.zoom.y, 0.05)


## 코인 하나를 y 높이에 떨어뜨린다. 셋 중 둘은 좌우로 흔들리는 소나기 줄기를
## 따르고(훑으러 움직일 이유), 하나는 우물 폭 어디에나 — 가만히 있어도 몇 개는 온다.
func _fever_drop_coin(y: float) -> void:
	var w := COLS * CELL
	var x: float
	if randf() < 0.66:
		var mid := w * 0.5 + sin(fever_phase * 1.7) * w * FEVER_COIN_SPREAD
		x = clampf(mid + randfn(0.0, CELL * 0.8), CELL * 0.4, w - CELL * 0.4)
	else:
		x = CELL * 0.4 + randf() * (w - CELL * 0.8)
	var vel := Vector2(randfn(0.0, 30.0), FEVER_COIN_FALL * (0.8 + randf() * 0.5))
	fever_coins.append([Vector2(x, y), 0.0, false, vel, randf() * TAU])


## 매 프레임: 새 코인을 하늘에 흘리고, 있는 코인을 떨어뜨리고, 화면 아래로
## 지나간 것은 치운다.
func _fever_rain(delta: float) -> void:
	fever_coin_acc += FEVER_COIN_RATE * delta
	var top := _fever_sky_top()
	while fever_coin_acc >= 1.0:
		fever_coin_acc -= 1.0
		_fever_drop_coin(top - randf() * CELL * 2.0)
	var floor_y := player.position.y + view_below
	var kept: Array = []
	for st in fever_coins:
		st[1] += delta
		if st[2]:
			if st[1] < 0.35:
				kept.append(st)
			continue
		var vel := st[3] as Vector2
		st[0] = (st[0] as Vector2) + vel * delta
		st[4] = (st[4] as float) + delta * 7.0
		if (st[0] as Vector2).y < floor_y:
			kept.append(st)
	fever_coins = kept


## 매 프레임: 남은 시간을 깎고, 발끝 세이브를 재고, 별을 줍고, 연출을 흘린다.
func _fever_step(delta: float, feet: float) -> void:
	fever_flash = maxf(fever_flash - delta, 0.0)
	fever_phase += delta
	# 발끝 세이브 — 용암에 바짝 붙어 있는 동안만 게이지가 찬다. 안전하게만
	# 올라가면 피버는 영영 안 터진다: 위험을 감수할 이유를 만드는 자리다.
	var gap := lava_y - feet
	fever_near = clampf(1.0 - gap / FEVER_NEAR_DIST, 0.0, 1.0) if gap > 0.0 else 0.0
	if fever_near > 0.0 and not block_turn():  # 멈춰 있는 동안 공짜로 차지 않게
		_fever_gain(FEVER_NEAR_GAIN * delta)
	if not fever_on():
		return
	fever_time = maxf(fever_time - delta, 0.0)
	EventBus.fever_changed.emit(0.0, fever_time)
	_fever_rain(delta)
	_fever_collect()
	_fever_streak_step(delta)
	if fever_time <= 0.0:
		_fever_end()


## 몸이 닿은 코인을 줍는다: 상승 속도가 조금 붙고 골드가 지갑으로 날아간다.
func _fever_collect() -> void:
	var c := player.position
	var got := 0
	for st in fever_coins:
		if st[2]:
			continue
		if c.distance_to(st[0] as Vector2) > FEVER_COIN_R + Player.SIZE * 0.5:
			continue
		st[2] = true
		st[1] = 0.0
		got += 1
		fever_boost = minf(fever_boost + FEVER_COIN_BOOST, FEVER_BOOST_MAX)
		ore_gold += FEVER_COIN_GOLD
		GameState.add_currency(FEVER_COIN_GOLD, false)
		EventBus.ore_collected.emit(FEVER_COIN_GOLD, st[0] as Vector2)  # 보드 로컬 좌표
		_add_score(FEVER_COIN_GOLD)
	if got > 0:
		GameState.haptic(0.3, 0.08)
		# 주울수록 음이 올라간다 — 연속으로 주워 담는 리듬이 들린다.
		Sfx.play("coin", 1.0 + 0.03 * float(mini(ore_gold / FEVER_COIN_GOLD, 24)))


## 아래로 흐르는 속도선을 흘려 보낸다 — "빠르게 오르고 있다"를 말하는 연출.
func _fever_streak_step(delta: float) -> void:
	for st in fever_streaks:
		st[1] += st[3] * delta
	fever_streaks = fever_streaks.filter(
			func(st: Array) -> bool: return st[1] < player.position.y + view_below)
	if fever_streaks.size() < 64:
		for _i in 7:
			var x := randf() * COLS * CELL
			var y := player.position.y - view_below - randf() * CELL * 8.0
			# 길이·속도를 넓게 흩어 놓으면 층이 생겨 깊이감이 난다.
			fever_streaks.append([x, y, CELL * (1.4 + randf() * 3.4), 1700.0 + randf() * 1500.0])


## 종료: 발밑에 착지 발판을 깔고 판을 돌려준다. 발판이 없으면 오른 만큼 도로
## 떨어져 용암에 빠지므로 "안전하게 벌었다"는 약속이 깨진다.
func _fever_end() -> void:
	fever_time = 0.0
	fever_near = 0.0
	fever_coins.clear()
	fever_streaks.clear()
	_fever_lay_floor()
	shake(6.0)
	GameState.haptic(0.5, 0.15)
	EventBus.fever_changed.emit(0.0, 0.0)


## 착지 바닥: 고양이 발밑에 **우물 폭 전체를 막은 암반**을 깐다. 3칸짜리
## 발판은 수십 칸 상공에 뜬 작은 섬이라 한 발만 헛디디면 그대로 추락이었다 —
## 피버가 벌어 준 높이가 통째로 날아가면 "안전하게 벌었다"는 약속이 깨진다.
## 구멍 없이 꽉 채우고, 대신 `anchor`에 올려 **지워지지도 부서지지도 않게** 한다
## (`_clear_lines()`는 앵커가 낀 줄을 건너뛰고, `break_cell_in_rect()`는 거절한다).
func _fever_lay_floor() -> void:
	var feet := player.position.y + Player.SIZE / 2.0
	# 발끝이 걸친 줄이 아니라 그 **바로 아래** 줄이다 — 발끝 줄에 깔면 몸이 바닥에
	# 파묻힌 채 깨어나 그대로 깔림 판정이 난다.
	var row := int(ceil(feet / CELL))
	var body := player.rect()
	var laid: Array = []
	for x in COLS:
		var c := Vector2i(x, row)
		if grid.has(c) or _cell_rect(c).intersects(body):
			continue
		grid[c] = Board.PIECES[randi() % Board.PIECES.size()]
		anchor[c] = true
		laid.append(c)
	if not laid.is_empty():
		lock_flash.append([laid, 0.0, Color(1.0, 0.95, 0.7)])
		_spawn_dust(Vector2((COLS * CELL) * 0.5, float(row) * CELL), 14, 1.0)


## Endless: line clears fight the lava — every clear shoves it back down,
## scaling steeply with multi-line clears.
func _endless_line_reward(cleared: int) -> void:
	lava_y += LAVA_PUSH[cleared] * CELL
	# 줄 클리어가 골드러시 게이지의 주 수입원이다 — 4줄 한 방이면 절반이 넘는다.
	_fever_gain(FEVER_LINE_GAIN[cleared] + FEVER_COMBO_GAIN * float(maxi(combo - 1, 0)))


# --- Classic level (arcade B-type) ------------------------------------------------


# --- 무한 폭탄 (2026-12-08) — docs/systems/endless_bomb.md ----------------------


## 지금 층에서 다음 폭탄까지의 시간 (BOMB_CURVE).
func bomb_gap(f: int) -> float:
	return lava_curve_speed(BOMB_CURVE, f) if f < int(BOMB_CURVE[-1][0]) else float(BOMB_CURVE[-1][1])


## 폭탄 시계가 흐르는가 — 냥이가 움직일 수 있을 때만 (블록 차례에 냥이가 멈추는 턴 규칙은 그동안 멎는다).
func _bomb_clock() -> bool:
	return bombs and bomb_gap_scale > 0.0 and not fever_on() and (not block_turn() or aim)


## 매 프레임: 다음 폭탄 시계 → 예고·낙하 → 심지.
func _defer_new_hazard(_kind: StringName) -> bool:
	return false


func _bomb_step(delta: float) -> void:
	if not _bomb_clock():
		return
	if haz_manual:
		pass
	elif diff_floor() < BOMB_FIRST_FLOOR:
		bomb_t = BOMB_FIRST_DELAY
	else:
		bomb_t -= delta
		if bomb_t <= 0.0 and not _defer_new_hazard(&"bomb"):
			bomb_t = bomb_gap(diff_floor()) * bomb_gap_scale
			if bomb_drops.size() + bomb_fuse.size() < BOMB_MAX:
				_bomb_spawn()
	var i := 0
	while i < bomb_drops.size():
		var e: Array = bomb_drops[i]
		if float(e[2]) > 0.0:
			e[2] = maxf(float(e[2]) - delta, 0.0)
			if float(e[2]) <= 0.0:
				e[1] = _tracking_top_y() - peek_y - CELL  # 예고가 끝나면 보이는 우물 바로 위에서 떨어지기 시작
				_bomb_rec()
			i += 1
			continue
		var c := _bomb_fall(e, delta, false)
		if c.y > -100000:
			bomb_drops.remove_at(i)
			_bomb_land(c, float(e[3]) if e.size() > 3 else BOMB_FUSE)
			if not playing:
				return
			continue
		if e.size() > 3:
			e[3] = _tick_fuse(float(e[3]), delta)
			if float(e[3]) <= 0.0:
				bomb_drops.remove_at(i)
				var top := float(e[1])
				_bomb_explode(Vector2i(int(e[0]), roundi(top / CELL)), top)
				if not playing:
					return
				continue
		i += 1
	var due: Array = []
	for c: Vector2i in bomb_fuse.keys():
		if not grid.has(c) or str(grid[c]) != BOMB:
			bomb_fuse.erase(c)  # 다른 길로 사라졌다
			continue
		var left := _tick_fuse(bomb_fuse[c], delta)
		bomb_fuse[c] = left
		if left <= 0.0:
			due.append(c)
	for c: Vector2i in due:
		if playing and bomb_fuse.has(c):
			_bomb_explode(c)


func _tick_fuse(before: float, delta: float) -> float:
	var left := before - delta
	if ceili(left) < ceili(before) and left > 0.0:
		Sfx.play("fuse", maxf(1.0 + 0.12 * float(3 - ceili(left)), 0.5))  # 째깍 — 남은 초가 줄 때마다 높아진다
	return left


## 폭탄이 떨어지면 안 되는 열: 이미 폭탄이 떨어지는 열 + 지금 매달린 블록·떨어지는 블록이 걸친 열.
## 폭탄은 블록과 따로, 혼자 떨어져야 한다 (2026-12-08 원더: "블록과 함께 붙어서 내려오는 게 아니고 폭탄만").
func _bomb_busy_cols() -> Dictionary:
	var busy := {}
	for e: Array in bomb_drops:
		busy[int(e[0])] = true
	if piece_type != "" and piece_state != PieceState.LANDED:
		for c: Vector2i in _cells(piece_type, piece_rot, piece_pos):
			for x in range(c.x - 1, c.x + 2):  # 매달린 블록 옆 한 칸도 비워 둔다 — 붙어 보이지 않게
				busy[x] = true
	for e: Dictionary in loose:
		for c: Vector2i in _loose_cells(e):
			busy[c.x] = true
	return busy


## 냥이 열 ± BOMB_REACH 안 빈 열에 예고를 띄운다. 그 안이 블록에 다 가려 있으면 냥이에게 가장 가까운
## 빈 열, 그것도 없으면 1초 뒤 다시 본다.
func _bomb_spawn() -> void:
	var col := clampi(int(floor(player.position.x / CELL)), 0, COLS - 1)
	var busy := _bomb_busy_cols()
	var cols: Array = []
	for x in range(maxi(col - BOMB_REACH, 0), mini(col + BOMB_REACH, COLS - 1) + 1):
		if not busy.has(x):
			cols.append(x)
	if cols.is_empty():
		for d in range(BOMB_REACH + 1, COLS):
			for x: int in [col - d, col + d]:
				if x >= 0 and x < COLS and not busy.has(x):
					cols.append(x)
			if not cols.is_empty():
				break
	if cols.is_empty():
		bomb_t = minf(bomb_t, 1.0)
		return
	bomb_drops.append([int(cols[randi() % cols.size()]), _view_top_y() - CELL, BOMB_WARN])
	Sfx.play("fuse", 0.8)
	_bomb_rec()


## 떨어지는 폭탄 한 칸 내리기. 앉을 칸에 닿으면 그 칸을, 아니면 y < -100000 을 돌려준다.
## look = 리플레이 그림용 (앉히지 않고 그 자리에서 멈추기만 한다).
func _bomb_fall(e: Array, delta: float, look: bool) -> Vector2i:
	var none := Vector2i(0, -1000000)
	var x := int(e[0])
	var y := float(e[1]) + BOMB_FALL * delta
	var touched_head := false
	# 냥이 머리 위로 내려오면 그 위에 얹힌다 — 냥이를 뚫고 지나가지 않는다 (2026-12-28 원더). 이미 몸이 걸친 냥이는 뺀다.
	var col := Rect2(float(x) * CELL, float(e[1]), CELL, CELL)
	for p: Player in _board_cats():
		if p == null or not p.alive:
			continue
		var pr := p.rect()
		if pr.intersects(col.grow(-1.0)) or pr.end.x <= col.position.x or pr.position.x >= col.end.x:
			continue
		if pr.position.y >= col.end.y - 0.5 and y + CELL >= pr.position.y:
			y = maxf(pr.position.y - CELL, float(e[1]))
			touched_head = true
	var cy := int(floor(y / CELL))
	while grid.has(Vector2i(x, cy)):
		cy -= 1  # 쌓인 칸 속으로 들어가지 않는다 (위에서 막 생긴 칸)
		y = minf(y, float(cy) * CELL)
	var below := Vector2i(x, cy + 1)
	if below.y >= rows or grid.has(below):
		e[1] = float(cy) * CELL if y >= float(cy) * CELL else y
		if look or y < float(cy) * CELL:
			return none
		var c := Vector2i(x, cy)
		if _cells_hit_loose([c], -1):
			return none  # 놓은 블록이 그 자리를 지나는 중 — 비킬 때까지 기다린다
		return c
	e[1] = y
	if touched_head and not look and e.size() == 3:
		e.append(BOMB_FUSE)
		_bomb_rec()
	return none


## 쌓인 블록(또는 바닥) 위에 앉았다 — 격자 칸이 되고 심지가 탄다.
func _bomb_land(c: Vector2i, remaining := BOMB_FUSE) -> void:
	grid[c] = BOMB
	cracked.erase(c)
	ore.erase(c)
	bomb_fuse[c] = remaining
	shake(4.0)
	_spawn_dust(Vector2(_cell_rect(c).get_center().x, _cell_rect(c).end.y), 4, 0.5)
	Sfx.play("land")
	if player and rect_hits_solid(player.rect()):
		_shove_player_out_of_grid()  # 냥이 자리에 앉으면 냥이를 위로 밀어 올린다 (깔리지 않는다)
	if str(grid.get(c + Vector2i(0, 1), "")) == GARBAGE:
		bomb_fuse[c] = 0.0  # 방해 블록 위에 앉았다 — 심지 없이 곧바로 터진다 (2026-12-28 원더)
	_bomb_rec()


## 폭탄을 남은 심지와 상관없이 곧바로 터뜨린다 — 다음 걸음(_bomb_step)에서 터진다. 방해 블록에 닿거나(jam_settled)
## 장비 스킬에 맞을 때(_weapon_land) 쓴다 (2026-12-28 원더, docs/systems/endless_bomb.md 1.1절).
func bomb_ignite(c: Vector2i) -> void:
	if str(grid.get(c, "")) != BOMB:
		return
	bomb_fuse[c] = 0.0
	_bomb_rec()


## 째깍 폭탄(장비)을 곧바로(또는 at 초 뒤) 터뜨린다 — 다음 걸음(_plant_step)에서 터진다.
func plant_ignite(e: Array, at := 0.0) -> void:
	e[1] = minf(float(e[1]), at)


## 방해 블록(대전·협동·싱글의 뿌요뿌요식 막대)이 c 칸에 쌓였다 — 바로 아래 앉은 폭탄과 그 칸·아래 칸의 째깍 폭탄이
## 곧바로 터진다 (2026-12-28 원더 "방해 블록에 폭탄이 맞으면 바로 폭발"). 터지면 3×3 안의 이 방해 칸도 부서진다.
func jam_settled(c: Vector2i) -> void:
	var below := c + Vector2i(0, 1)
	bomb_ignite(below)
	for e: Array in plants:
		if e[0] == c or e[0] == below:
			plant_ignite(e)


## 떨어지는 방해 칸 r 이 지나가며 닿은 째깍 폭탄도 곧바로 터진다 (공중에 놓인 폭탄).
func jam_touch(r: Rect2) -> void:
	for e: Array in plants:
		if _cell_rect(e[0]).grow(-2.0).intersects(r):
			plant_ignite(e)


## 터진다: 3×3 안의 블록을 부수고(암반은 그대로, 다른 폭탄은 따라 터진다) 냥이가 휘말리면 튕긴다.
func _bomb_explode(c: Vector2i, airborne_top := INF) -> void:
	var center := _cell_rect(c).get_center()
	if airborne_top == INF:
		if treats != null:
			treats.stones.erase(c)
			treats.ice.erase(c)
			treats.fish.erase(c)
		grid.erase(c)
		bomb_fuse.erase(c)
	else:
		center.y = airborne_top + CELL * 0.5
	bomb_count += 1
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := c + Vector2i(dx, dy)
			if q == c or not grid.has(q) or anchor.has(q):
				continue
			if str(grid[q]) == BOMB:
				bomb_fuse[q] = minf(float(bomb_fuse.get(q, BOMB_FUSE)), BOMB_CHAIN)
				continue
			_spawn_shards(_cell_rect(q).get_center(), _cell_color(grid[q]), 3, 1.4)
			break_fx.append([q, 0.0])
			if ore.has(q):
				_bank_ore(q, ORE_VALUE)  # 금은 폭발로 터져도 제값 — 잃는 것은 발판뿐이다
			if treats != null:
				treats.stones.erase(q)
				treats.ice.erase(q)
				treats.fish.erase(q)
			grid.erase(q)
			cracked.erase(q)
			ore.erase(q)
	for e: Array in plants:  # 휘말린 째깍 폭탄도 따라 터진다 (2026-12-28)
		if absi(e[0].x - c.x) <= 1 and absi(e[0].y - c.y) <= 1:
			plant_ignite(e, Weapons.PLANT_CHAIN)
	if jelly_hazards != null:
		booms.append([center, 0.0, 0])
	else:
		booms.append([center, 0.0])
		rings.append([center, 0.0, CELL * 2.2, Color(1.0, 0.55, 0.15)])
	_spawn_dust(center, 10, 1.2)
	shake(SHAKE_MAX * 0.7)
	_freeze(0.08)
	_blast_sound(1.0, 0.9, 0.3)
	var area := Rect2(center - Vector2.ONE * (1.5 * CELL), Vector2.ONE * (3.0 * CELL))
	if BOMB_CAT == "kill":
		for p: Player in hazard_targets():
			if area.intersects(p.rect().grow(-KIND_BOMB if kind_hits else 0.0)):
				hazard_kill(p, "bomb")  # 봐주기 판은 몸 가장자리만 걸치면 산다
		if not playing:
			_bomb_rec()
			return
	elif player and player.alive and area.intersects(player.rect()):
		var dir := signf(player.position.x - center.x)
		if dir == 0.0:
			dir = 1.0 if randf() < 0.5 else -1.0
		player.velocity = Vector2(dir * BOMB_KNOCK.x, BOMB_KNOCK.y)
		player.knockback_timer = 0.3
		player.knockback_vx = dir * BOMB_KNOCK.x
		player.on_floor = false
		player.shock(1.0)
	if mode == Mode.ENDLESS:
		_settle_grid()  # 부서진 자리 위 덩어리가 내려앉는다 (블록 깨기와 같은 규칙)
	_bomb_rec()
	queue_redraw()


## 방해 요소(폭탄·가시·번개·불덩이)에 휘말릴 수 있는 냥이들 — 협동 판은 살아 있는 냥이 모두.
func hazard_targets() -> Array:
	return [player] if player != null and player.alive else []


## 방해 요소에 맞아 즉사 (why: "bomb" · "spike" · "bolt" · "fire"). 대전·협동 판이 덮어쓴다.
func hazard_kill(_p: Player, _why: String) -> void:
	_kill_player()


func _haz_node() -> Node2D:
	if haz == null:
		haz = HAZARDS.new()
		haz.board = self
		haz.name = "Hazards"
		add_child(haz)
	return haz


## 폭탄 상태를 리플레이에 적는다 (바뀔 때마다 통째로) — replay_driver `_fire("bm")`.
func _bomb_rec() -> void:
	var drops: Array = []
	for e: Array in bomb_drops:
		# Preserve the three-value wire format. Negative means an armed falling bomb.
		var clock := -maxi(1, _ms(float(e[3]))) if e.size() > 3 else _ms(float(e[2]))
		drops.append_array([int(e[0]), int(round(float(e[1]))), clock])
	var fuses: Array = []
	for c: Vector2i in bomb_fuse:
		fuses.append_array([c.x, c.y, _ms(float(bomb_fuse[c]))])
	_rec_fx(["bm", drops, fuses])


## 리플레이: 적어 둔 폭탄 상태를 넣는다.
func bomb_load(drops: Array, fuses: Array) -> void:
	bomb_drops.clear()
	for j in range(0, drops.size() - 2, 3):
		var clock := float(drops[j + 2]) / 1000.0
		var drop := [int(drops[j]), float(drops[j + 1]), maxf(clock, 0.0)]
		if clock < 0.0:
			drop.append(-clock)
		bomb_drops.append(drop)
	bomb_fuse.clear()
	for j in range(0, fuses.size() - 2, 3):
		bomb_fuse[Vector2i(int(fuses[j]), int(fuses[j + 1]))] = float(fuses[j + 2]) / 1000.0


## 리플레이: 다음 기록까지 그림만 흐르게 (예고 → 낙하 → 심지).
func bomb_look(delta: float) -> void:
	if not (not block_turn() or aim):
		return
	for e: Array in bomb_drops:
		if float(e[2]) > 0.0:
			e[2] = maxf(float(e[2]) - delta, 0.0)
			if float(e[2]) <= 0.0:
				e[1] = _tracking_top_y() - peek_y - CELL
		else:
			_bomb_fall(e, delta, true)
			if e.size() > 3:
				e[3] = maxf(0.0, float(e[3]) - delta)
	for c: Vector2i in bomb_fuse:
		bomb_fuse[c] = maxf(float(bomb_fuse[c]) - delta, 0.0)


## 앉은 폭탄 그림: 3×3 위험 범위(빨리 깜빡일수록 곧 터진다) + 폭탄 + 남은 초.
func _draw_bombs() -> void:
	if bomb_fuse.is_empty():
		return
	var tex := UiKit.tex("art_bomb.png")
	var t := Time.get_ticks_msec() / 1000.0
	for c: Vector2i in bomb_fuse:
		var left: float = bomb_fuse[c]
		var urgent := 1.0 - clampf(left / BOMB_FUSE, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * (6.0 + urgent * 16.0))
		var area := Rect2(Vector2(c - Vector2i(1, 1)) * CELL, Vector2(3.0, 3.0) * CELL)
		draw_rect(area.grow(-3.0), Color(1.0, 0.2, 0.15, 0.10 + 0.16 * pulse * (0.4 + urgent)))
		draw_rect(area.grow(-3.0), Color(1.0, 0.3, 0.2, 0.55 + 0.4 * pulse), false, 4.0)
		var swell := 1.0 + 0.1 * pulse * urgent
		var r := _cell_rect(c)
		var s := CELL * 1.12 * swell
		_paint_bomb(tex, Rect2(r.get_center() - Vector2(s, s) * 0.5, Vector2(s, s)), 1.0,
				Color(1.0, 1.0 - 0.5 * pulse * urgent, 1.0 - 0.5 * pulse * urgent))
		_bomb_digit(str(maxi(ceili(left), 1)), r.get_center() + Vector2(CELL * 0.42, -CELL * 0.3))


## 예고(그 열 전체가 붉게 깜빡이고 보이는 우물 맨 위에 폭탄 + !)와 떨어지는 폭탄 — 블록보다 위에 그린다.
func _draw_bomb_drops() -> void:
	if bomb_drops.is_empty():
		return
	var tex := UiKit.tex("art_bomb.png")
	var t := Time.get_ticks_msec() / 1000.0
	for e: Array in bomb_drops:
		var x := float(e[0]) * CELL
		if float(e[2]) > 0.0:
			var vt := _view_top_y()
			var vb := minf(_view_bottom_y(), lava_y) if mode == Mode.ENDLESS else rows * CELL
			for c: Vector2i in grid:  # 붉은 줄은 그 열의 쌓인 블록 윗면(= 떨어질 자리)까지
				if c.x == int(e[0]) and float(c.y) * CELL > vt:
					vb = minf(vb, float(c.y) * CELL)
			var blink := 0.5 + 0.5 * sin(t * 16.0)
			draw_rect(Rect2(Vector2(x, vt), Vector2(CELL, maxf(vb - vt, CELL))),
					Color(1.0, 0.25, 0.2, 0.10 + 0.14 * blink))
			draw_rect(Rect2(Vector2(x, vt), Vector2(CELL, maxf(vb - vt, CELL))),
					Color(1.0, 0.35, 0.25, 0.35 + 0.4 * blink), false, 3.0)
			# 경고 폭탄은 붉은 띠 가운데쯤 (맨 위는 매달린 블록 자리라 붙어 보인다)
			var at := Vector2(x + CELL * 0.5, clampf(vt + (vb - vt) * 0.4, vt + CELL * 2.6, maxf(vb - CELL * 2.0, vt + CELL * 2.6)))
			_paint_bomb(tex, Rect2(at - Vector2(CELL, CELL) * 0.6, Vector2(CELL, CELL) * 1.2), 0.6 + 0.4 * blink)
			_bomb_digit("!", at + Vector2(0.0, CELL * 1.25), 52)
		elif e.size() > 3:
			_draw_armed_drop(Vector2(x, float(e[1])) + Vector2.ONE * CELL * 0.5, float(e[3]))
		else:
			var wob := sin(t * 14.0 + x) * 0.12
			draw_set_transform(Vector2(x + CELL * 0.5, float(e[1]) + CELL * 0.5), wob, Vector2.ONE)
			_paint_bomb(tex, Rect2(Vector2(-CELL * 0.6, -CELL * 0.6), Vector2(CELL * 1.2, CELL * 1.2)), 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_armed_drop(center: Vector2, left: float) -> void:
	_paint_bomb(UiKit.tex("art_bomb.png"), Rect2(center - Vector2.ONE * CELL * 0.5, Vector2.ONE * CELL), 1.0)
	_bomb_digit(str(maxi(1, ceili(left))), center + Vector2(CELL * 0.42, -CELL * 0.3))


## 폭탄 옆 큰 글자 (남은 초 · 예고 !): 잉크 테를 두른 흰 숫자 — 어두운 우물·블록 위 어디서나 읽힌다.
func _bomb_digit(s: String, at: Vector2, size := 46) -> void:
	for o: Vector2 in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3),
			Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		UiKit.text(self, s, at + o, size, UiKit.INK, true, 1)
	UiKit.text(self, s, at, size, Color(1.0, 0.92, 0.35), true, 1)


func _paint_bomb(tex: Texture2D, r: Rect2, a: float, tint := Color.WHITE) -> void:
	# 남색 폭탄이 어두운 우물에 묻히지 않게 뒤에 옅은 빛을 깐다.
	draw_circle(r.get_center() + Vector2(0.0, r.size.y * 0.06), r.size.x * 0.5, Color(1.0, 0.85, 0.6, 0.38 * a))
	if tex != null:
		draw_texture_rect(tex, r, false, Color(tint.r, tint.g, tint.b, a))
		return
	var c := r.get_center()
	draw_circle(c + Vector2(0.0, r.size.y * 0.06), r.size.x * 0.38, Color(0.12, 0.13, 0.2, a))
	draw_circle(c + Vector2(r.size.x * 0.22, -r.size.y * 0.38), r.size.x * 0.1, Color(1.0, 0.75, 0.2, a))


## 폭발 그림 (art_boom.png): 빠르게 부풀었다가 뒤 4할에서 옅어진다.
func _draw_booms() -> void:
	if booms.is_empty():
		return
	var tex := UiKit.tex("art_boom.png")
	for e: Array in booms:
		var k := clampf(float(e[1]) / BOOM_TIME, 0.0, 1.0)
		# 2026-12-19: 그림 한 장 부풀리기 → 8칸 폭발 시트(번쩍 → 별 → 불 구름 → 연기)
		if jelly_hazards != null and e.size() >= 3 and typeof(e[2]) != TYPE_BOOL:
			jelly_hazards.burst(self, e[0], int(e[2]), k, COLS * CELL)
			continue
		var bd := CELL * 3.8
		if Fx.draw(self, "fx_boom", k, Rect2((e[0] as Vector2) - Vector2(bd, bd) * 0.5, Vector2(bd, bd))):
			continue
		var grow := 0.55 + 0.6 * (1.0 - pow(1.0 - minf(k / 0.35, 1.0), 3.0))
		var a := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		var d := CELL * 3.4 * grow
		var at: Vector2 = e[0]
		if tex != null:
			draw_texture_rect(tex, Rect2(at - Vector2(d, d) * 0.5, Vector2(d, d)), false, Color(1, 1, 1, a))
		else:
			draw_circle(at, d * 0.4, Color(1.0, 0.6, 0.15, a))



## Deals the board for level `n`: bare field plus its garbage floor. Does not
## touch the player or the piece — callers follow with respawn/_spawn_piece.
func _classic_setup_level(n: int) -> void:
	level = n
	level_lines = 0
	level_garbage = Board.classic_garbage(n)
	grid.clear()
	cracked.clear()
	ore.clear()
	loose.clear()
	piece_type = ""
	_fill_garbage(level_garbage)


## Tells the HUD which board is up (start of run and every new level).
func _classic_announce_level() -> void:
	EventBus.classic_level_started.emit(level, Board.classic_quota(level), level_garbage)
	EventBus.classic_level_progress.emit(level_lines, Board.classic_quota(level))
	EventBus.level_changed.emit(level)


## Game Boy Type-B style garbage: `count` rows of debris on the floor, each
## with a hole or two so no row is already complete and the holes never stack
## into one free column.
func _fill_garbage(count: int) -> void:
	if count <= 0:
		return
	var hole := randi() % COLS
	for i in range(count):
		var y := rows - 1 - i
		# Walk the hole sideways every row: no straight chimney, no full line.
		hole = (hole + 1 + randi() % (COLS - 1)) % COLS
		var holes := {hole: true}
		if i % 3 == 2:  # deeper rows occasionally get a second gap to dig into
			holes[(hole + 2 + randi() % (COLS - 3)) % COLS] = true
		var solid: Array = []
		for x in range(COLS):
			if holes.has(x):
				continue
			grid[Vector2i(x, y)] = Board.PIECES[randi() % Board.PIECES.size()]
			solid.append(x)
		# 파묻힌 금: 방해 블록을 파고들 이유를 하나 준다.
		if not solid.is_empty() and randf() < ORE_GARBAGE_CHANCE:
			ore[Vector2i(solid[randi() % solid.size()], y)] = true


## A clear landed in classic: bank it toward this level's 10 lines. Meeting the
## quota rolls the shutter down and closes the board out.
func _classic_line_progress(cleared: int) -> void:
	level_lines += cleared
	var quota := Board.classic_quota(level)
	EventBus.classic_level_progress.emit(mini(level_lines, quota), quota)
	if level_lines >= quota:
		_classic_start_shutter()


## True while the level-clear curtain owns the board: no input, no gravity,
## no crush checks.
func _shutter_on() -> bool:
	return shutter_phase != Shutter.NONE


## Test affordance: clear the current level on the spot. The shutter runs its
## normal course, so the empty-row bonus still reflects how the board stands.
func classic_skip_level() -> bool:
	if mode != Mode.CLASSIC or not playing or is_paused or _shutter_on():
		return false
	level_lines = Board.classic_quota(level)
	EventBus.classic_level_progress.emit(level_lines, level_lines)
	_classic_start_shutter()
	return true


## Quota met: freeze play and start rolling the shutter down.
func _classic_start_shutter() -> void:
	shutter_phase = Shutter.CLOSING
	shutter_row = 0
	shutter_timer = 0.0
	shutter_bonus = 0
	shutter_bonus_done = false
	piece_type = ""  # the tracking piece bows out
	await_spawn = false
	loose.clear()
	Sfx.play("shutter")
	queue_redraw()


## Shutter tick. CLOSING pays the empty-row bonus row by row on the way down,
## HOLD deals the next board behind the curtain, OPENING reveals it and hands
## control back to the player.
func _update_shutter(delta: float) -> void:
	if player:
		# The cat disappears behind the curtain as it passes, and is revealed
		# again on the way up.
		player.visible = shutter_row * CELL < player.position.y - Player.SIZE / 2.0
	shutter_timer -= delta
	if shutter_timer > 0.0:
		return
	match shutter_phase:
		Shutter.CLOSING:
			# The curtain only comes down as far as the stack: it stops on the
			# first row holding a block, so how far it travels is exactly what
			# the level pays out.
			if not _shutter_pay_row(shutter_row):
				_classic_shutter_landed()
				queue_redraw()
				return
			shutter_timer = SHUTTER_CLOSE_STEP
			shutter_row += 1
			if shutter_row > rows:  # swept a bare well, ceiling to floor
				_classic_shutter_landed()
		Shutter.HOLD:
			shutter_phase = Shutter.OPENING
			shutter_timer = SHUTTER_OPEN_STEP
			Sfx.play("shutter", 1.3)
		Shutter.OPENING:
			shutter_timer = SHUTTER_OPEN_STEP
			shutter_row -= 1
			if shutter_row <= 0:
				shutter_row = 0
				shutter_phase = Shutter.NONE
				if player:
					player.visible = true
	queue_redraw()


## Atari B-type payout: every empty row at the top of the well is worth
## CLASSIC_EMPTY_ROW_BONUS × level as the curtain passes it. Returns false when
## the row is blocked (or the well is exhausted) — that's where the curtain
## stops, so a low stack pays more and closes faster.
func _shutter_pay_row(y: int) -> bool:
	if y >= rows:
		return false
	for x in range(COLS):
		if grid.has(Vector2i(x, y)):
			shutter_bonus_done = true
			return false
	var pay := Board.CLASSIC_EMPTY_ROW_BONUS * level
	shutter_bonus += pay
	_add_score(pay)
	shutter_pop = 1.0
	Sfx.play("gold", 1.0 + 0.04 * y)
	return true


## The curtain has come to rest on the stack: it flattens whatever is left
## and the next board is dealt.
func _classic_shutter_landed() -> void:
	# 커튼이 스택에 부딪히는 이 순간이 레벨의 마지막 한 방이다 — 남은 블록이
	# 통째로 파편이 되어 흩어지고, 부딪힌 자리를 따라 먼지와 충격 링이 퍼진다.
	for c: Vector2i in grid:
		break_fx.append([c, 0.0])
		_spawn_shards(_cell_rect(c).get_center(), _cell_color(grid[c]), 4, 1.2)
		# 셔터가 쓸어 간 금은 절반값이다 — 직접 깨서 먹는 쪽이 늘 이득이도록.
		_bank_ore(c, ORE_SWEEP_VALUE)
	if not grid.is_empty():
		Sfx.play("break", 0.75)
		Sfx.play("impact", 0.7, 0.0)
		shake(SHAKE_MAX)
		_freeze(HITSTOP_MAX)
		GameState.haptic(1.0, 0.3)
		var hit_y := float(shutter_row) * CELL
		for i in range(6):
			_spawn_dust(Vector2(COLS * CELL * (i + 0.5) / 6.0, hit_y), 6, 1.3)
		rings.append([Vector2(COLS * CELL * 0.5, hit_y), 0.0, COLS * CELL * 0.3,
				Color(1.0, 0.96, 0.84)])  # 우물 밖으로 삐져나가지 않는 폭
	EventBus.classic_level_cleared.emit(level, shutter_bonus)
	_classic_deal_next_level()
	shutter_phase = Shutter.HOLD
	shutter_timer = SHUTTER_HOLD


## Deals the next level's field under the curtain. The cat is left to fall
## onto the fresh floor on its own — it only gets moved if the new garbage
## would swallow it.
func _classic_deal_next_level() -> void:
	_classic_setup_level(level + 1)
	for c: Vector2i in grid:
		break_fx.append([c, 0.0])  # the new debris puffs into place
	if rect_hits_solid(player.rect()):
		player.respawn(_spawn_point())
	_spawn_piece()
	_classic_announce_level()


# --- Replay recording (v2) — docs/systems/replay.md ------------------------------


## 판을 열 때 기록을 비운다. 신호(점수·층·NEXT …)도 여기서부터 받아 적는다.
func _rec_begin() -> void:
	_rec_on = not puppet
	rec_frames = PackedInt32Array()
	rec_events = []
	rec_fx = []
	rec_ln = PackedByteArray()
	rec_lo = PackedInt32Array()
	_rec_shadow = {}
	_rec_timer = 0.0
	_rec_banner = BANNER_TIME
	_rec_floor_pop = BANNER_TIME
	_rec_opening = _rec_on
	if not _rec_on:
		return
	Sfx.rec_sink = _rec_sound
	if _rec_hooked:
		return
	_rec_hooked = true
	for sig: String in REC_BUS:
		var n := 0
		for d: Dictionary in EventBus.get_signal_list():
			if d.name == sig:
				n = (d.args as Array).size()
		# 메서드 연결(bind)이라 보드가 사라지면 Godot 가 알아서 끊는다 (람다는 남아 오류를 낸다).
		match n:
			1:
				EventBus.connect(sig, _rec_bus1.bind(sig))
			2:
				EventBus.connect(sig, _rec_bus2.bind(sig))
			3:
				EventBus.connect(sig, _rec_bus3.bind(sig))


func _rec_bus1(a: Variant, sig: String) -> void:
	_rec_bus(sig, [a])


func _rec_bus2(a: Variant, b: Variant, sig: String) -> void:
	_rec_bus(sig, [a, b])


func _rec_bus3(a: Variant, b: Variant, c: Variant, sig: String) -> void:
	_rec_bus(sig, [a, b, c])


func _exit_tree() -> void:
	if Sfx.rec_sink.is_valid() and Sfx.rec_sink.get_object() == self:
		Sfx.rec_sink = Callable()


## 기록 중인가 (재생 보드·멈춘 판·끝난 판은 받아 적지 않는다).
func _rec_live() -> bool:
	return _rec_on and not puppet and (playing or _rec_dying or _rec_opening)


func _rec_fx(e: Array) -> void:
	if _rec_live():
		rec_fx.append([rec_frames.size() / REC_STRIDE] + e)


func _rec_bus(sig: String, args: Array) -> void:
	_rec_fx(["bus", sig, args.duplicate(true)])


func _rec_sound(sound: String, pitch: float, vol_db: float) -> void:
	if sound == "pause" or is_paused:
		return  # 일시정지 메뉴를 여닫는 소리는 판의 소리가 아니다
	_rec_fx(["sf", sound, pitch, vol_db])


## 블록 연출 값이 "튄" 순간 (줄어드는 것은 재생 쪽이 똑같이 줄인다).
func _rec_kick(key: String, old: float, v: float) -> void:
	if not _aging and v != old:
		_rec_fx(["kv", key, v])


func _rec_tick(delta: float) -> void:
	if not _rec_on or not playing:
		return
	_rec_timer += delta
	if _rec_timer < REC_STEP:
		return
	_rec_timer = fmod(_rec_timer, REC_STEP)
	_rec_frame()


static func rec_type(t: String) -> int:
	if t == GARBAGE or t == HAZARDS.SPIKE:
		return 7  # 가시 블록은 기록에 방해 블록으로 남는다
	if t == BOMB:
		return 8
	return Board.PIECES.find(t)


static func rec_piece(i: int) -> String:
	if i == 7:
		return GARBAGE
	if i == 8:
		return BOMB
	return Board.PIECES[i] if i >= 0 and i < Board.PIECES.size() else ""


func _ms(v: float) -> int:
	return int(round(v * 1000.0))


## 지금 판의 한 줄을 적는다 (그 사이에 생긴 격자 바뀜·연출은 같은 줄 번호로 먼저 들어간다).
func _rec_frame() -> void:
	if not _rec_on:
		return
	_rec_diff()
	_rec_scan_fx()
	var cf := 0
	if player:
		cf |= RCF_FLOOR if player.on_floor else 0
		cf |= RCF_ALIVE if player.alive else 0
		cf |= RCF_DASH if player.dash_timer > 0.0 else 0
		cf |= RCF_DASH_R if player.dash_dir > 0 else 0
		cf |= RCF_VISIBLE if player.visible else 0
		cf |= RCF_FLOAT if player.floating else 0
		cf |= RCF_CLING_L if player.cling_side < 0 else (RCF_CLING_R if player.cling_side > 0 else 0)
		cf |= clampi(int(player.scare * 255.0), 0, 255) << 8
		cf |= clampi(int(player.puff * 255.0), 0, 255) << 16
		if aim:
			cf |= clampi(aim_off + 64, 0, 127) << RCF_AIM_SHIFT
	var pp := player.position if player else Vector2.ZERO
	rec_frames.append_array(PackedInt32Array([
		int(round(pp.x)), int(round(pp.y)), cf,
		rec_type(piece_type) if piece_type != "" else -1, piece_rot, piece_pos.x, piece_pos.y,
		int(piece_state), piece_ore,
		_ms(track_timer), _ms(drop_t), _ms(hover_t), _ms(land_timer),
		int(round(lava_y)) if mode == Mode.ENDLESS else 0, run_score,
		(rec_type(next_type) | (next_rot << 4)) if next_type != "" else -1,  # 4비트 위 = 다음 회전판 (no_spin)
		int(shutter_phase) | (shutter_row << 4), shutter_bonus,
		_ms(turn_tag), _ms(run_time), _ms(creep_time), combo,
		best_height, floor_bonus, level, _ms(fever_time),
	]))
	rec_ln.append(mini(loose.size(), 255))
	for i in mini(loose.size(), 255):
		var e: Dictionary = loose[i]
		rec_lo.append_array(PackedInt32Array([rec_type(e.t), int(e.r) | (int(e.get("x", 0)) << 4), (e.p as Vector2i).x,
				(e.p as Vector2i).y, int(e.s), int(e.get("o", -1)), _ms(float(e.get("lt", 0.0)))]))
	if rec_frames.size() >= REC_MAX_FRAMES * REC_STRIDE:
		_rec_on = false  # marathon runs: stop recording, keep what we have


## 한 칸의 기록 값: 종류(0~6 블록, 7 방해) + 금 16 + 금 간 칸 32 + 피버 암반 64.
func _rec_cell(c: Vector2i) -> int:
	return maxi(rec_type(str(grid[c])), 0) | (16 if ore.has(c) else 0) 			| (32 if cracked.has(c) else 0) | (64 if anchor.has(c) else 0)


## Grid changes land as diff events against a shadow copy — locks, clears,
## breaks and rescue blasts all reduce to added/removed cells.
func _rec_diff() -> void:
	var adds := PackedInt32Array()
	var dels := PackedInt32Array()
	var now := {}
	for c: Vector2i in grid:
		var v := _rec_cell(c)
		now[c] = v
		if not _rec_shadow.has(c) or _rec_shadow[c] != v:
			adds.append_array(PackedInt32Array([c.x, c.y, v]))
	for c: Vector2i in _rec_shadow:
		if not grid.has(c):
			dels.append_array(PackedInt32Array([c.x, c.y]))
	if adds.is_empty() and dels.is_empty():
		return
	rec_events.append({"f": rec_frames.size() / REC_STRIDE, "a": adds, "d": dels})
	_rec_shadow = now


## 지난 줄 뒤로 새로 생긴 연출 항목(충격 링·줄 섬광·잔상 …)과 배너를 받아 적는다.
## 받아 적은 항목은 끝에 표시를 하나 붙여 둔다 (그리는 쪽은 앞 칸만 읽는다).
func _rec_array_fx(key: String, effect: Array) -> void:
	_rec_fx(["ar", key, effect.duplicate(true)])


func _rec_scan_fx() -> void:
	for key: String in REC_FX_ARRAYS:
		var n: int = REC_FX_ARRAYS[key]
		for e: Array in get(key):
			var shaped := key in ["booms", "break_fx", "row_flash"] and e.size() == 3 and typeof(e[2]) == TYPE_INT
			if e.size() == n or shaped:
				_rec_array_fx(key, e)
				e.append(true)
	if banner_age < _rec_banner:
		_rec_fx(["bn", banner_key, banner_y, banner_age])
	_rec_banner = banner_age
	if floor_pop_age < _rec_floor_pop:
		_rec_fx(["fp", floor_pop_n, floor_pop_age])
	_rec_floor_pop = floor_pop_age


## Snapshot of the finished (or in-progress) recording for storage/sharing.
func rec_export() -> Dictionary:
	if rec_frames.is_empty():
		return {}
	_rec_diff()
	return {"v": 2, "mode": int(mode), "cat": GameState.selected_cat,
			"rows": rows, "level": level, "step": REC_STEP, "stride": REC_STRIDE,
			"rules": {"simple": simple, "turn": turn, "aim": aim, "no_float": no_float,
				"no_fever": no_fever, "clear_floors": clear_floors, "bombs": bombs,
				"no_spin": no_spin, "weapons": weapons, "weapon": weapon_id, "weapon_lv": weapon_lv},
			"frames": Replays.pack_frames(rec_frames, REC_STRIDE), "cm": true,
			"events": rec_events.duplicate(true), "fx": rec_fx.duplicate(true),
			"ln": rec_ln.duplicate(), "lo": rec_lo.duplicate()}


func _clear_lines() -> int:
	var rows := {}
	for c in grid:
		rows[c.y] = true
	var full_rows: Array = []
	for y in rows:
		var full := true
		for x in range(COLS):
			var c := Vector2i(x, y)
			# 피버 암반이 낀 줄은 절대 지워지지 않는다 — 벌어 준 높이를 지키는 바닥이다.
			if not grid.has(c) or anchor.has(c):
				full = false
				break
		if full:
			full_rows.append(y)
	if full_rows.is_empty():
		return 0
	# 지워질 줄마다 흰 섬광을 깔고, 배너가 뜰 높이를 그 한가운데로 잡는다.
	banner_y = 0.0
	for y in full_rows:
		# Snapshot this lock's combo before the caller increments it.
		row_flash.append([y, 0.0, mini(3, combo + 1)] if jelly_hazards != null else [y, 0.0])
		banner_y += float(y) * CELL
	banner_y = banner_y / full_rows.size() + CELL * 0.5
	# 고정 우물은 줄 단위로 통째 내린다. 무한은 줄만 비우고, 뒤에서 _settle_grid()가
	# 받칠 것을 잃은 덩어리만 내려앉힌다 (떠 있는 발판 모양을 그대로 지킨다).
	var collapse := mode != Mode.ENDLESS
	var new_grid := {}
	var new_cracked := {}
	var new_ore := {}
	var new_anchor := {}
	var new_fuse := {}
	for c in grid:
		if c.y in full_rows:
			if treats != null:
				treats.stones.erase(c)
				treats.ice.erase(c)
				treats.fish.erase(c)
			break_fx.append([c, 0.0, 2])
			_spawn_shards(_cell_rect(c).get_center(), _cell_color(grid[c]), 3, 1.0, HitArt.ROW)
			_bank_ore(c, ORE_VALUE)  # 줄로 지운 금도 제값 — 지우면 손해가 되면 안 된다
			continue
		var dest: Vector2i = c
		if collapse:
			var shift := 0
			for fy in full_rows:
				if c.y < fy:
					shift += 1
			dest = Vector2i(c.x, c.y + shift)
		new_grid[dest] = grid[c]
		if cracked.has(c):
			new_cracked[dest] = true
		if ore.has(c):
			new_ore[dest] = true
		if anchor.has(c):
			new_anchor[dest] = true
		if bomb_fuse.has(c):
			new_fuse[dest] = bomb_fuse[c]
	ore = new_ore
	grid = new_grid
	cracked = new_cracked
	anchor = new_anchor
	# 줄로 지운 폭탄은 터지지 않고 사라진다(불발) — 줄 지우기가 폭탄을 막는 길이다.
	var defused := bomb_fuse.size() != new_fuse.size()
	bomb_fuse = new_fuse
	if defused:
		_bomb_rec()
	if not collapse:
		_settle_grid()
	return full_rows.size()


# --- 무한: 사라진 칸 메우기 -----------------------------------------------------
## 블록이 사라진 자리를 빈 구멍으로 남겨 두지 않는다 — 받칠 것을 잃은 칸 덩어리가
## 아래로 내려앉는다. 덩어리 = 상하좌우로 이어진 칸 묶음이라 칸이 따로 흘러내리지
## 않고 발판이 통째로 내려온다. 줄 클리어와 블록 파괴가 같은 길로 모인다.


## 이어진 칸 묶음들 (4방향 연결).
func _grid_components() -> Array:
	var seen := {}
	var comps: Array = []
	for start: Vector2i in grid:
		if seen.has(start):
			continue
		seen[start] = true
		var comp: Array = []
		var stack: Array = [start]
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			comp.append(c)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0),
					Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if grid.has(q) and not seen.has(q):
					seen[q] = true
					stack.append(q)
		comps.append(comp)
	return comps


## 지금 받쳐 주는 것이 없는 칸들 (바닥에 닿았거나, 받쳐진 덩어리 위에 얹힌
## 덩어리는 제외). 지지는 덩어리를 타고 위로 번진다.
func _unsupported_cells() -> Dictionary:
	if pin_landed:
		return {}  # 앉은 블록 고정 — 격자에 박힌 칸은 모두 한 번 앉은 칸이다
	var comps := _grid_components()
	var owner := {}
	for i in comps.size():
		for c: Vector2i in comps[i]:
			owner[c] = i
	var held: Array[bool] = []
	held.resize(comps.size())
	for i in comps.size():
		for c: Vector2i in comps[i]:
			# 우물 바닥에 닿았거나, 피버가 깔아 준 앵커 바닥을 품고 있다.
			if c.y >= rows - 1 or anchor.has(c):
				held[i] = true
				break
	var spread := true
	while spread:
		spread = false
		for i in comps.size():
			if held[i]:
				continue
			for c: Vector2i in comps[i]:
				var below: Vector2i = c + Vector2i(0, 1)
				if owner.has(below) and held[owner[below]]:
					held[i] = true
					spread = true
					break
	var out := {}
	for i in comps.size():
		if held[i]:
			continue
		for c: Vector2i in comps[i]:
			out[c] = true
	return out


## 뜬 덩어리를 한 칸씩 다 같이 내려 모두 받쳐질 때까지 앉힌다.
## 반환값은 내려간 칸 수(0이면 그대로). 떨어진 자리에는 착지 연출이 붙는다.
func _settle_grid() -> int:
	var drop := 0
	var sunk := {}  # 내려앉은 칸 (지금 자리 기준)
	while drop < rows:
		var falling := _unsupported_cells()
		if falling.is_empty():
			break
		var down := Vector2i(0, 1)
		var new_ice := {}
		var new_stones := {}
		var new_grid := {}
		var new_cracked := {}
		var new_ore := {}
		var new_anchor := {}
		var new_fuse := {}
		for c: Vector2i in grid:
			var dest: Vector2i = c + down if falling.has(c) else c
			new_grid[dest] = grid[c]
			if treats != null and treats.stones.has(c):
				new_stones[dest] = treats.stones[c]
			if treats != null and treats.ice.has(c):
				new_ice[dest] = treats.ice[c]
			if cracked.has(c):
				new_cracked[dest] = true
			if ore.has(c):
				new_ore[dest] = true
			if anchor.has(c):
				new_anchor[dest] = true
			if bomb_fuse.has(c):
				new_fuse[dest] = bomb_fuse[c]  # 앉은 폭탄도 덩어리와 같이 내려간다
		grid = new_grid
		if treats != null:
			treats.stones = new_stones
			treats.ice = new_ice
			for falling_cell in falling:
				treats.fish.erase(falling_cell)
		cracked = new_cracked
		ore = new_ore
		anchor = new_anchor
		bomb_fuse = new_fuse
		# 러시 종료 폭발 대기줄도 같이 따라간다 — 자리가 어긋나면 금값을 못 준다.
		var next_sunk := {}
		for c: Vector2i in sunk:
			next_sunk[c + down if falling.has(c) else c] = true
		for c: Vector2i in falling:
			next_sunk[c + down] = true
		sunk = next_sunk
		drop += 1
	if drop == 0:
		return 0
	if not bomb_fuse.is_empty():
		_bomb_rec()
	var cells := sunk.keys()
	if not cells.is_empty():
		_impact(cells, _cell_color(grid[cells[0]]), clampf(drop * 0.18, 0.15, 0.9))
	if playing:
		_free_player_from_grid()  # 내려앉은 스택에 깔렸으면 밀어내거나 깔림 판정
	queue_redraw()
	return drop


## Buried by a lock/line shift with nowhere to nudge to: that is death.
func _free_player_from_grid() -> bool:
	if _shove_player_out_of_grid():
		return true
	if kind_hits and not rect_hits_solid(player.rect().grow(-KIND_CRUSH)):
		return true  # 몸 가장자리만 박혔다 — 봐준다 (사망 판정 봐주기)
	_kill_player()
	return false


## The player ended up inside locked cells (piece lock or line shift):
## nudge them to the nearest free spot. Returns false if nowhere to go.
func _shove_player_out_of_grid() -> bool:
	if not rect_hits_solid(player.rect()):
		return true
	for dist in [8.0, 16.0, 24.0, 32.0, 48.0, 64.0, 96.0, 128.0]:
		for dir in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			var moved := Rect2(player.rect().position + dir * dist, player.rect().size)
			if not rect_hits_solid(moved):
				player.position += dir * dist
				return true
	return false


## 냥이가 몸으로(머리 받기·대시) 못 부수는 방해 블록 칸인가 (`hard_jam`). 장비 스킬은 부순다.
func jam_hard(c: Vector2i) -> bool:
	return hard_jam and str(grid.get(c, "")) == GARBAGE


## Destroys the single locked block nearest the probe rect's center
## (jump head-bump / dash impact). Always breaks at most one block.
## one_hit = 금 간 단계 없이 바로 깬다 (간편 규칙의 머리 받기).
func break_cell_in_rect(r: Rect2, one_hit := false) -> bool:
	var x0 := int(floor(r.position.x / CELL))
	var x1 := int(floor((r.end.x - 0.01) / CELL))
	var y0 := int(floor(r.position.y / CELL))
	var y1 := int(floor((r.end.y - 0.01) / CELL))
	var center := r.get_center()
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c := Vector2i(x, y)
			if grid.has(c):
				var d := _cell_rect(c).get_center().distance_squared_to(center)
				if d < best_d:
					best_d = d
					best = c
	if best.x < 0:
		return false
	if anchor.has(best) or str(grid[best]) == BOMB or jam_hard(best):
		# 피버 암반·폭탄·단단한 방해 블록은 머리 받기·대시로 부서지지 않는다 — 둔탁하게 튕길 뿐.
		shake(2.0)
		Sfx.play("land")
		return false
	if treats != null and treats.ice.has(best):
		treats.peel(best)
		shake(2.0)
		queue_redraw()
		return true
	if ore.has(best):
		# 골드 블록은 한 방에 터진다 — 두 번 쳐야 하면 리듬이 죽는다.
		_break_fx_at(best, _cell_color(grid[best]))
		cracked.erase(best)
		if treats != null:
			treats.stones.erase(best)
			treats.ice.erase(best)
			treats.fish.erase(best)
		grid.erase(best)
		break_fx.append([best, 0.0, 1])
		_bank_ore(best, ORE_VALUE)
		_fever_gain(FEVER_ORE_GAIN)
		_add_score(BREAK_SCORE)
		Sfx.play("break")
		if mode == Mode.ENDLESS:
			_settle_grid()  # 판 구멍을 남기지 않는다 — 위가 내려앉는다
		queue_redraw()
		return true
	if cracked.has(best) or one_hit or (treats != null and treats.stones.has(best)):
		_break_fx_at(best, _cell_color(grid[best]))
		cracked.erase(best)
		if treats != null:
			treats.stones.erase(best)
			treats.ice.erase(best)
			treats.fish.erase(best)
		grid.erase(best)
		anchor.erase(best)
		break_fx.append([best, 0.0, 1])
		_add_score(BREAK_SCORE)
		_fever_gain(FEVER_BREAK_GAIN)  # 부수는 것도 무한의 동사다
		Sfx.play("break")
		if mode == Mode.ENDLESS:
			_settle_grid()
	else:
		cracked[best] = true
		if crack_style != 0:
			crack_age[best] = 0.0
		shake(3.0)
		_spawn_dust(_cell_rect(best).get_center(), 3, 0.5)
		Sfx.play("crack")
	queue_redraw()
	return true


func _spawn_piece() -> void:
	if next_type == "":
		next_type = _draw_from_bag()
		next_rot = _roll_rot(next_type)
	if treats != null:
		treats.active = treats.upcoming
	piece_type = next_type
	entry_age = 0.0
	# 회전·내리기 없는 판: NEXT 에 보이던 방향 그대로 나온다 (그 밖의 판은 늘 0).
	piece_rot = next_rot if no_spin and piece_type != "O" else 0
	piece_spike = next_spike
	next_type = _draw_from_bag()
	next_rot = _roll_rot(next_type)
	# 가시 차례면 방금 뽑은 블록이 가시 블록 — NEXT 판부터 가시 모습으로 보인다 (hazards.take_spike)
	next_spike = hazards and haz != null and haz.take_spike()
	if treats != null:
		treats.try_next(self)
	EventBus.next_piece_changed.emit(next_type)
	piece_pos = Vector2i(clampi(int(player.position.x / CELL) - 2, 0, COLS - 4), _spawn_row())
	piece_state = PieceState.TRACKING
	# 금은 블록 네 칸 중 한 곳에 박힌다 — 회전해도 같은 칸을 따라간다(_try_rotate).
	piece_ore = randi() % Board.SHAPES[piece_type][0].size() if not no_ore and randf() < ORE_CHANCE and not piece_spike else -1
	if piece_spike:
		Sfx.play("fuse", 0.6)  # 가시 블록이 판에 들어온다
	track_timer = 0.0
	hover_t = 0.0
	drop_t = 0.0
	track_move_timer = 0.0
	_turn_hold = {-1: -1.0, 1: -1.0}
	turn_kick_y = 0
	aim_off = 0  # 냥이 조준: 새 블록은 냥이 머리 위에서 시작
	_aim_push_t = 0.0
	_aim_back_t = 0.0
	_aim_move_t = 0.0
	if aim and player:
		var x0 := clampi(_track_target(), _aim_range().x, _aim_range().y)
		if not _piece_collides(piece_rot, Vector2i(x0, piece_pos.y), false):
			piece_pos.x = x0
	if no_spin:
		piece_pos.x = _random_col()  # 냥이 머리 위가 아니라 무작위 열에서 떨어진다
	if turn:
		turn_tag = 0.0
		turn_count += 1
		if turn_count > 1 and turn_ui():
			Sfx.play("click", 0.75, -6.0)  # 차례가 바뀌는 소리 — 차례가 없는 no_spin 판은 내지 않는다
	# Classic Tetris block out: the new piece spawns inside the stack.
	if topout_rules() and (_piece_collides(piece_rot, piece_pos, false)
			or _piece_collides(piece_rot, piece_pos + Vector2i(0, 1), false)):
		_top_out()  # 나온 자리가 막혔거나 한 칸도 내려올 수 없다
	elif _piece_collides(piece_rot, piece_pos, false):
		_kill_player()


func _draw_from_bag() -> String:
	if bag.is_empty():
		bag = Board.PIECES.duplicate()
		bag.shuffle()
	return bag.pop_back()


## 추적 중인 블록이 매달리는 줄. 무한은 카메라를 따라 오르고, 스테이지는 우물 맨
## 위(0)다 — 단 방금 놓은 블록이 아직 그 자리를 지나는 중이면 그 위(우물 밖,
## 그려지지 않는 줄)에서 기다렸다가 비는 만큼 내려온다. 그래서 새 블록이 바로 나와도
## 앞 블록과 겹치지 않는다.
func _spawn_row() -> int:
	if mode == Mode.ENDLESS:
		return _endless_spawn_row()
	if piece_type == "":
		return 0
	var low := 0
	for c: Vector2i in Board.SHAPES[piece_type][piece_rot]:
		low = maxi(low, c.y)
	var row := 0
	for e: Dictionary in loose:
		for c: Vector2i in _loose_cells(e):
			row = mini(row, c.y - low - 1)
	return row


## In endless mode the piece hovers a fixed number of cells above the camera,
## so it climbs along with the player. While a freshly detached piece still
## fills that space, the row is pushed further up so the next piece never
## spawns overlapping the previous one — it slides back down as the piece falls.
func _endless_spawn_row() -> int:
	var row := _endless_top_row()
	for e: Dictionary in loose:
		for c: Vector2i in _loose_cells(e):
			row = mini(row, c.y - SPAWN_CLEARANCE)
	return row


## 블록이 나오는 줄 = 화면에 보이는 우물의 맨 윗줄 (떨어지는 블록을 피해 올리기 전).
## 블록 아웃 판(topout_rules)은 쌓인 블록이 이 줄 위로 넘으면 끝이다.
func _endless_top_row() -> int:
	if cam == null:
		return 0
	var row := int(floor(cam.position.y / CELL)) - ENDLESS_SPAWN_AHEAD
	var vp := get_viewport_rect().size
	if portrait_top > 0.0 and fitted():
		# 세로 화면은 위로 훨씬 많이 보여서 고정 칸수로는 블록이 화면 가운데쯤에서 나왔다 —
		# 보이는 우물의 맨 윗줄(계기판 카드 바로 아래)에서 기다리게 한다.
		var top := cam.position.y + (portrait_top - vp.y * 0.5) / maxf(view_zoom, 0.05)
		# 상자 자리를 그대로 둔다(맨 윗칸 맞추기 없음) — 어느 규칙이든 회전이 표준(SRS)처럼
		# 상자 가운데를 축으로 돌아 보이게 (턴 2026-12-03, 간편·기존 2026-12-04).
		row = int(ceil(top / CELL))
	return row


## 블록 아웃 판 (2026-12-10 원더 "대전·무한에서 예전 스테이지 모드처럼, 생성된 블록이 내려올 자리가 없으면
## 즉시 종료") — 휴대폰 규칙 판(no_spin)의 무한 우물(대전·협동). 규칙 차이다:
##  - 새 블록의 열은 쌓인 블록을 피해 고르지 않는다(아직 떨어지는 블록만 피한다).
##  - 나온 자리가 쌓인 블록에 막혔거나 한 칸도 내려올 수 없으면 블록 아웃 — 부활 없이 그 판이 끝난다.
##  - 쌓인 블록이 블록이 나오는 줄(_endless_top_row) 위로 넘어도 같다.
## docs/systems/topout.md
func topout_rules() -> bool:
	return no_spin and mode == Mode.ENDLESS


## 블록 아웃 — 새 블록이 내려올 자리가 없다. 부활을 남겨 두지 않는다.
func _top_out() -> void:
	topped_out = true
	_kill_player()


## 세로 배치 값(portrait_*)으로 우물을 앉히는가 — 세로 화면, 또는 Play PC 가로 서바이벌(fit_land).
func fitted() -> bool:
	var vp := get_viewport_rect().size
	return vp.y > vp.x or fit_land


## 세로 화면(모바일)인가 — 회전 방향처럼 세로에서만 다른 것을 가른다.
func _portrait() -> bool:
	var vp := get_viewport_rect().size
	return vp.y > vp.x


## 낙하 키(바로 내리기·빨리 내리기·두 번 눌러 하드드롭) — 회전·내리기 없는 판(no_spin)은 늘 거짓.
func _drop_tap() -> bool:
	return not no_spin and Input.is_action_just_pressed("soft_drop")


func _drop_held() -> bool:
	return not no_spin and Input.is_action_pressed("soft_drop")


## 냥이만 조작하는 판: 블록이 나오는 간격 (초). 플레이가 길어질수록 짧아진다.
func spawn_gap() -> float:
	if fixed_gap > 0.0:
		return fixed_gap
	return maxf(SPAWN_GAP_BASE * pow(SPAWN_GAP_RATE, pace()), SPAWN_GAP_MIN)


## 회전·내리기 없는 판: 새 블록이 떨어질 열 — 도형이 우물 안에 들고 대기 줄에서 막히지 않는 열 중 무작위.
## 들어갈 열이 없으면 지금 자리(막히면 _spawn_piece 가 블록 아웃으로 끝낸다).
func _random_col() -> int:
	var ok: Array[int] = []
	for x in range(-3, COLS):
		var inside := true
		for c: Vector2i in Board.SHAPES[piece_type][piece_rot]:
			if c.x + x < 0 or c.x + x >= COLS:
				inside = false
				break
		var at := Vector2i(x, piece_pos.y)
		# 블록 아웃 판은 쌓인 블록을 피해 고르지 않는다 — 막힌 열에 나오면 그대로 끝 (topout_rules)
		if inside and (topout_rules() or not _piece_collides(piece_rot, at, false)) 				and not _cells_hit_loose(_cells(piece_type, piece_rot, at), -1):  # 아직 떨어지는 블록과 겹치지 않게
			ok.append(x)
	if ok.is_empty():
		return piece_pos.x
	var surf := col_surface(grid, piece_pos.y, rows, COLS)
	var shape: Array = Board.SHAPES[piece_type][piece_rot]
	if low_cols:
		# 싱글: 낮은 쪽 절반 자리에서만 고른다 (줄이 클수록 아래 — 도형 밑 가장 높은 열끼리 견준다)
		var top_of := func(x: int) -> int:
			var t: int = rows
			for c: Vector2i in shape:
				t = mini(t, surf[c.x + x])
			return t
		ok.sort_custom(func(a: int, b: int) -> bool: return top_of.call(a) > top_of.call(b))
		ok.resize(maxi((ok.size() + 1) / 2, 1))
	var pick: int = ok[randi() % ok.size()]
	if not makes_tower(shape, pick, surf):
		return pick
	var calm: Array[int] = []
	for x: int in ok:
		if not makes_tower(shape, x, surf):
			calm.append(x)
	return calm[randi() % calm.size()] if not calm.is_empty() else pick


## 열마다 쌓인 맨 윗칸의 줄 (from 줄부터 아래로 찾는다, 없으면 bottom = 우물 바닥).
## 대전 AI 판(ai_player.gd)도 같은 함수를 쓴다.
static func col_surface(cells: Dictionary, from: int, bottom: int, cols: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(cols)
	for x in cols:
		out[x] = bottom
	for c: Vector2i in cells:
		if c.x >= 0 and c.x < cols and c.y >= from and c.y < out[c.x]:
			out[c.x] = c.y
	return out


## shape(도형 칸 목록)를 x 열에 떨어뜨리면 한 줄 탑이 되는가 (TOWER_MAX). 맨 윗칸만 보는 셈이라 처마 밑은 모른다.
static func makes_tower(shape: Array, x: int, surf: PackedInt32Array) -> bool:
	var cols := surf.size()
	var land := 1 << 20  # 블록이 내려갈 수 있는 줄 수 (도형 원점 기준)
	var lo := cols
	var hi := -1
	for c: Vector2i in shape:
		var cx := c.x + x
		if cx < 0 or cx >= cols:
			return false
		land = mini(land, surf[cx] - 1 - c.y)
		lo = mini(lo, cx)
		hi = maxi(hi, cx)
	var top := 1 << 20
	for c: Vector2i in shape:
		top = mini(top, c.y + land)
	# 옆 열 중 낮은 쪽(줄 번호가 큰 쪽) — 벽에 붙으면 남은 한쪽
	var base := -(1 << 20)
	if lo > 0:
		base = maxi(base, surf[lo - 1])
	if hi < cols - 1:
		base = maxi(base, surf[hi + 1])
	if base == -(1 << 20):
		return false  # 우물 폭을 다 덮는 도형
	return base - top > TOWER_MAX


## 새 블록의 회전판 — no_spin 판은 네 방향 중 무작위 (O 는 돌려도 같아 0).
func _roll_rot(t: String) -> int:
	if not no_spin or t in ["O", ""]:
		return 0
	return randi() % 4


func _try_rotate(dir: int) -> void:
	if no_spin:
		return  # 회전 없음 (블록은 나올 때 정해진 방향 그대로)
	# 회전은 매달려 있는 동안(추적)뿐 — 떨어지기 시작한 블록은 돌릴 수 없다.
	if piece_type in ["O", ""] or not playing or piece_state != PieceState.TRACKING \
			or drop_pending():  # 자리가 정해진 블록은 돌지 않는다
		return
	var new_rot := (piece_rot + dir + 4) % 4
	var key := "%d>%d" % [piece_rot, new_rot]
	var kicks: Array = Board.KICKS_I[key] if piece_type == "I" else Board.KICKS_JLSTZ[key]
	# 턴 규칙은 표준(SRS)대로 쌓인 블록에도 막히고 벽 차기 표로 자리를 찾는다.
	var ignore_grid := piece_state == PieceState.TRACKING and not turn
	var player_rect := player.rect().grow(-CRUSH_MARGIN)
	for kick in kicks:
		var target: Vector2i = piece_pos + kick
		if _piece_collides(new_rot, target, ignore_grid):
			continue
		if piece_state != PieceState.TRACKING:
			# Never let a rotation itself crush the player.
			var overlaps := false
			for c in _cells(piece_type, new_rot, target):
				if _cell_rect(c).intersects(player_rect):
					overlaps = true
					break
			if overlaps:
				continue
		piece_ore = _rotate_ore_index(piece_type, piece_rot, new_rot, piece_ore)
		slide_off = clampf(slide_off - float(target.x - piece_pos.x), -1.5, 1.5)
		rise_off = clampf(rise_off - float(target.y - piece_pos.y), -2.5, 2.5)
		piece_pos = target
		piece_rot = new_rot
		# 도형은 이미 돌아갔고, 눈에 보이는 각도만 뒤에서 따라 붙는다.
		spin_off = -float(dir) * PI * 0.5
		spin_pop = 1.0
		Sfx.play("rotate", 1.0 + 0.06 * dir)
		if turn:
			turn_kick_y = piece_pos.y - _spawn_row()
		return


## 회전해도 금은 같은 칸에 붙어 있어야 한다 — 칸 목록의 순서는 회전판마다
## 제각각이라, 금 칸을 도형 중심으로 90° 돌린 뒤 새 회전판에서 가장 가까운
## 칸을 찾아 번호를 다시 매긴다.
func _rotate_ore_index(t: String, from_rot: int, to_rot: int, idx: int) -> int:
	if idx < 0:
		return -1
	var src: Array = Board.SHAPES[t][from_rot]
	var dst: Array = Board.SHAPES[t][to_rot]
	if idx >= src.size():
		return -1
	var c_src := Vector2.ZERO
	for c: Vector2i in src:
		c_src += Vector2(c)
	c_src /= src.size()
	var c_dst := Vector2.ZERO
	for c: Vector2i in dst:
		c_dst += Vector2(c)
	c_dst /= dst.size()
	var turns := posmod(to_rot - from_rot, 4)
	var v := Vector2(src[idx]) - c_src
	for i in turns:
		v = Vector2(-v.y, v.x)  # 화면 좌표계(y 아래)에서의 시계 방향
	var want := c_dst + v
	var best := 0
	var best_d := INF
	for i in dst.size():
		var d := Vector2(dst[i]).distance_squared_to(want)
		if d < best_d:
			best_d = d
			best = i
	return best


func _piece_collides(rot: int, pos: Vector2i, ignore_grid: bool) -> bool:
	for c in _cells(piece_type, rot, pos):
		if c.x < 0 or c.x >= COLS or c.y >= rows:
			return true
		if not ignore_grid and grid.has(c):
			return true
	return false


func _kill_player() -> void:
	if _shutter_on():
		return  # 셔터 연출 중엔 아무도 죽지 않는다
	if player and player.alive:
		shake(SHAKE_MAX)
		GameState.haptic(1.0, 0.45)
	_rec_dying = true
	Sfx.play("death")
	player.die()
	playing = false
	if _rec_on:
		_rec_frame()  # 마지막 줄 = 쓰러진 모습
	_rec_dying = false
	EventBus.game_over.emit()
	queue_redraw()


## Difficulty driver: endless scales with the height climbed.
func _difficulty() -> int:
	return 1 + climb_height / 8  # 줄로 얻은 층(floor_bonus)은 난이도를 올리지 않는다


## Extra gravity steps earned purely by staying alive. Classic and endless are
## marathons, so a long run keeps tightening even while the level (or the
## climb) stalls.
func _speed_creep() -> int:
	return mini(int((creep_time if turn else run_time) / SPEED_CREEP_TIME), SPEED_CREEP_MAX)


## Difficulty driving piece speed only: the mode's own driver plus the creep.
## (The lava keeps to _difficulty — it already chases the climb.)
func _fall_difficulty() -> int:
	return _difficulty() + _speed_creep()


func _track_time() -> float:
	if mode == Mode.CLASSIC:
		# The NES gravity table scales our tracking window: level 1 keeps the
		# full 5s, the plateaus tighten it, the kill screen pins it at 1s.
		return clampf(TRACK_TIME_BASE * _classic_frames() / 48.0, 1.0, TRACK_TIME_BASE)
	return maxf(TRACK_TIME_BASE - (_fall_difficulty() - 1) * 0.4, TRACK_TIME_MIN)


func _fall_interval() -> float:
	if fixed_fall > 0.0:
		return fixed_fall
	if turn:
		return maxf(FALL_INTERVAL_BASE * pow(TURN_FALL_RATE, pace()), TURN_FALL_MIN)
	if mode == Mode.CLASSIC:
		return clampf(FALL_INTERVAL_BASE * _classic_frames() / 48.0,
				0.03, FALL_INTERVAL_BASE)
	return maxf(FALL_INTERVAL_BASE - (_fall_difficulty() - 1) * 0.02, FALL_INTERVAL_MIN)


## NES frames-per-row for the current level. The gravity step advances every
## other level (Board.classic_speed) plus one per stretch of time survived, so
## the well never outruns the cat but a long run always tightens.
func _classic_frames() -> float:
	var step := Board.classic_speed(maxi(level, 1)) + _speed_creep()
	return float(Board.CLASSIC_FRAMES[clampi(step, 1, Board.CLASSIC_FRAMES.size()) - 1])


func _lava_speed() -> float:
	if clear_floors:  # 모바일 규칙 (세로·Play PC) — 화면 층수로 곡선을 읽는다
		return lava_curve_speed(lava_curve_m, diff_floor())
	return minf(LAVA_SPEED_BASE + (_difficulty() - 1) * LAVA_SPEED_STEP, LAVA_SPEED_MAX)


## [층, 속도] 점들을 곧게 이은 곡선에서 층 f 의 용암 속도. 마지막 점 뒤로는 그 기울기로 계속.
static func lava_curve_speed(curve: Array, f: int) -> float:
	var n := curve.size()
	for i in range(1, n):
		if f <= int(curve[i][0]):
			var a: Array = curve[i - 1]
			var b: Array = curve[i]
			var t := float(f - int(a[0])) / float(int(b[0]) - int(a[0]))
			return lerpf(float(a[1]), float(b[1]), clampf(t, 0.0, 1.0))
	var p: Array = curve[n - 2]
	var q: Array = curve[n - 1]
	var slope := (float(q[1]) - float(p[1])) / float(int(q[0]) - int(p[0]))
	return float(q[1]) + slope * float(f - int(q[0]))


## 블록 차례에 용암이 오르는 비율 — PC(clear_floors 꺼짐)는 예전처럼 멈춘다.
func _lava_block_rate() -> float:
	if not clear_floors:
		return 0.0
	return lava_block_rate if lava_block_rate >= 0.0 else LAVA_BLOCK_RATE


## Test hotkey: N clears the current classic level on the spot — 디버그 빌드에서만
## (출시 빌드에서는 꺼진다, 2026-12-08 원더).
func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_N and not puppet:
		classic_skip_level()


func _spawn_point() -> Vector2:
	var col := COLS / 2.0
	# Classic levels deal a garbage floor — the cat starts on top of it, not in it.
	var floor_row := rows - (level_garbage if mode == Mode.CLASSIC else 0)
	return Vector2(col * CELL, floor_row * CELL - Player.SIZE / 2.0)


func _cells(type: String, rot: int, pos: Vector2i) -> Array:
	var result: Array = []
	for c in Board.SHAPES[type][rot]:
		result.append(pos + c)
	return result


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * CELL, Vector2.ONE * CELL)


# Canvas coordinates include camera smoothing, hold offsets and screen shake.
var _block_window := Rect2()

func _block_draw_window() -> Rect2:
	return Rect2()

func _piece_offscreen(cells: Array, pose: Transform2D) -> bool:
	# Keep the entire rotated piece, including its ore, ice and landing rim.
	for c: Vector2i in cells:
		if _block_window.intersects(pose * _cell_rect(c)):
			return false
	return true

func _draw() -> void:
	_block_window = _block_draw_window()
	var w := COLS * CELL
	var h := rows * CELL
	var top := 0.0
	if mode == Mode.ENDLESS and cam:
		top = minf(0.0, cam.position.y - view_below)
	_draw_pit_background(w, h, top)
	var grid_col: Color = _well_skin().get("grid", Color(1, 1, 1, 0.04))
	# Limit drawing only. Simulation and replay retain every settled cell.
	var lo := floori(top/CELL)
	var hi := rows
	var web_clip := mode == Mode.ENDLESS and cam != null and OS.has_feature("web")
	if web_clip:
		var visible_board := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
		lo = maxi(lo,floori(visible_board.position.y/CELL)-3)
		hi = mini(rows,ceili(visible_board.end.y/CELL)+3)
	for x in range(1, COLS):
		draw_line(Vector2(x * CELL, maxf(top,lo*CELL)), Vector2(x * CELL, hi*CELL), grid_col)
	for y in range(lo + 1, hi):
		draw_line(Vector2(0, y * CELL), Vector2(w, y * CELL), grid_col)
	_draw_record_line(w)
	var show_hidden := mode == Mode.ENDLESS
	var clip_blocks := _block_window.has_area()
	if clip_blocks:
		lo = floori(_block_window.position.y / CELL)
		hi = floori(_block_window.end.y / CELL)
	for c: Vector2i in grid:
		if (clip_blocks or web_clip) and (c.y < lo or c.y > hi):
			continue
		if show_hidden or c.y >= 0:
			if anchor.has(c):
				_draw_bedrock(c)
				continue
			if str(grid[c]) == BOMB:
				continue  # 폭탄은 _draw_bombs() 가 위험 범위와 같이 그린다
			if treats != null and treats.stones.has(c):
				treats.draw_stone(self,c)
				continue
			var reacting := crack_style > 0 and crack_age.has(c) and cracked.has(c)
			if reacting:
				_crack_pose(c)
			_draw_cell(c, _cell_color(grid[c]), grid[c])
			if treats != null and treats.ice.has(c):
				treats.coat(self,_cell_rect(c),treats.ice[c])
			if ore.has(c):
				_draw_ore(_cell_rect(c).get_center())
			if cracked.has(c):
				_draw_crack(c)
			if reacting:
				draw_set_transform(Vector2.ZERO)
	_draw_lock_flash()
	for fx in break_fx:
		var t: float = 1.0 - fx[1] / BREAK_FX_TIME
		var source := int(fx[2]) if fx.size() >= 3 and typeof(fx[2]) == TYPE_INT else 0
		if jelly_hazards != null and source in [HitArt.BLOCK, HitArt.ROW, HitArt.WEAPON]:
			continue  # Styled sparks and row flash already cover this cell.
		if source == 1 or (source == 2 and row_style == DEFAULT_ROW):
			_paint_break(_cell_rect(fx[0]), t)
		else:
			draw_rect(_cell_rect(fx[0]).grow(-CELL * 0.5 * (1.0 - t)), Color(1.0, 1.0, 0.8, 0.7 * t))
	_draw_row_flash(w)
	_draw_trails()
	_draw_loose()
	_draw_bombs()
	if piece_type != "":
		_draw_ghost()
		_draw_aim_link()
		_draw_piece()
	_draw_bomb_drops()
	if turn_ui():
		_draw_turn()
	_draw_shards()
	_draw_dust()
	_draw_lands()
	_draw_rings()
	_draw_booms()
	_draw_weapon_fx()
	_draw_ore_fx()
	_draw_banner(w, top)
	# 우물 테두리는 UI 키트와 같은 두꺼운 잉크 선 — 하늘 배경에 "뚫린 구덩이"로 보이게.
	var border := UiKit.INK
	var bw := 7.0
	if _well_skin().has("rim"):  # 토이 스킨: 잉크 선 대신 말랑한 파란 기둥
		border = _well_skin()["rim"]
		bw = 16.0
	if mode != Mode.ENDLESS:
		# Sealed pit: 피그마 틀 — 우물 색 안쪽 여백 + 짙은 남색 둥근 테.
		var k := 1.0 / maxf(0.01, scale.x)
		var pad := StyleBoxFlat.new()
		pad.draw_center = false
		pad.bg_color = Color(0, 0, 0, 0)
		pad.set_border_width_all(int(ceilf(FRAME_PAD * k)))
		var well := _well_skin()
		pad.border_color = well.get("pad", Color("1e2b45"))
		pad.set_corner_radius_all(int(12.0 * k))
		draw_style_box(pad, Rect2(Vector2.ZERO, Vector2(w, h)).grow(FRAME_PAD * k))
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.bg_color = Color(0, 0, 0, 0)
		rim.set_border_width_all(int(ceilf(FRAME_W * k)))
		rim.border_color = well.get("rim", Color("121a2e"))
		rim.set_corner_radius_all(int(20.0 * k))
		draw_style_box(rim, Rect2(Vector2.ZERO, Vector2(w, h)).grow(FRAME_OUT * k))
		if well.has("rim"):  # 토이 스킨: 말랑한 테 — 윗쪽 흰 빛 한 줄
			var hl := StyleBoxFlat.new()
			hl.draw_center = false
			hl.set_border_width_all(0)
			hl.border_width_top = int(ceilf(3.0 * k))
			hl.border_color = Color(1, 1, 1, 0.55)
			hl.set_corner_radius_all(int(20.0 * k))
			draw_style_box(hl, Rect2(Vector2.ZERO, Vector2(w, h)).grow(FRAME_OUT * k - 2.0 * k))
		if turn_ui() and playing and not fever_on() and block_turn():
			_draw_turn_rim(Rect2(Vector2.ZERO, Vector2(w, h)).grow(FRAME_PAD * k * 0.5),
					FRAME_PAD * k + 2.0 * k, Vector2(w * 0.5, h * 0.5))
	else:
		# 벽은 바닥 아래 어둠까지 이어진다 (배경을 그만큼 더 깔았다).
		var wall_bottom := h + view_below * 2.0
		draw_line(Vector2(-bw / 2.0 + 1.5, top), Vector2(-bw / 2.0 + 1.5, wall_bottom), border, bw)
		draw_line(Vector2(w + bw / 2.0 - 1.5, top), Vector2(w + bw / 2.0 - 1.5, wall_bottom), border, bw)
		# 출발 바닥은 피버가 끝날 때 깔리는 것과 같은 암반 한 줄이다 — 그 아래가
		# 곧 용암이라 "밑에서 차오르고 있다"가 첫 화면부터 보인다.
		# QA31: the start floor row is skipped only while it lies fully outside the visible window.
		if not _block_window.has_area() or _block_window.intersects(Rect2(0.0, rows * CELL, w, CELL)):
			for x in COLS:
				_draw_bedrock(Vector2i(x, rows))
		_draw_lava(w)
		_draw_near_heat(w)
		_draw_lava_gauge(w)
		# 블록 차례 남은 시간 = 스테이지와 같은 테두리 게이지 + 마지막 3초 큰 숫자 (2026-12-07 원더:
		# "무한모드에도 스테이지와 같은 시스템과 연출"). 카메라가 움직이므로 지금 화면에 보이는
		# 우물(계기판 카드 아래 ~ 터치 덱 위)을 테로 삼는다 — 화면에 붙어 있다.
		if turn_ui() and playing and not fever_on() and block_turn() and cam:
			var kz := 1.0 / maxf(view_zoom, 0.05)
			var vt := _view_top_y()
			var vb := minf(_view_bottom_y(), h + view_below * 2.0)
			var g := Rect2(Vector2(-bw / 2.0 + 1.5, vt), Vector2(w + bw - 3.0, vb - vt))
			_draw_turn_rim(g, FRAME_PAD * kz + 2.0 * kz, Vector2(w * 0.5, (vt + vb) * 0.5))
	_draw_fever_glow(w, top, h)
	if shutter_row > 0:
		_draw_shutter(w)


## 자기 최고 기록 높이에 걸리는 금색 점선. 무한의 계단에 "눈에 보이는 목표"를
## 하나 주고, 넘어서는 순간 사라진다 (그때부터는 계기판의 기록 갱신 줄이 맡는다).
## 기록선 높이. 협동 판은 협동 기록으로 바꾼다.
func _record_best() -> int:
	return GameState.best_height


func _draw_record_line(w: float) -> void:
	var best := _record_best()
	if mode != Mode.ENDLESS or best <= 0 or best_height >= best:
		return
	# 줄로 얻은 층만큼 기록선이 실제 높이로는 가까워진다.
	var y := rows * CELL - (best - floor_bonus) * CELL
	var col := Color(1.0, 0.86, 0.38, 0.5)
	var x := 0.0
	while x < w:
		draw_line(Vector2(x, y), Vector2(minf(x + 22.0, w), y), col, 4.0)
		x += 38.0
	draw_string(ThemeDB.fallback_font, Vector2(10.0, y - 12.0),
			tr("FX_BEST_LINE").format({"n": best}), HORIZONTAL_ALIGNMENT_LEFT, -1, 26,
			Color(1.0, 0.86, 0.38, 0.78))


## 발끝 세이브: 용암에 바짝 붙어 있는 동안 수면 위로 열기가 번진다 — 골드러시
## 게이지가 차고 있다는 신호이자 "지금 죽기 직전"이라는 경고를 겸한다.
func _draw_near_heat(w: float) -> void:
	if fever_near <= 0.0 or fever_on():
		return
	var pulse := 0.55 + 0.45 * sin(lava_phase * 13.0)
	var band := CELL * 0.7
	for i in 4:
		var a := fever_near * pulse * 0.26 * (1.0 - float(i) / 4.0)
		draw_rect(Rect2(0.0, lava_y - band * (i + 1), w, band), Color(1.0, 0.42, 0.22, a))


## 피버타임 연출. 화려하게 가되 어두운 구덩이에 반투명 색을 넓게 깔면 잿빛
## 얼룩이 되므로, 밝은 것은 전부 "선과 점"으로 그린다 — 아래로 흐르는 속도선,
## 무지개로 도는 벽 기둥, 별. 발동 순간의 섬광만 예외로 화면을 통째로 덮는다.
func _draw_fever_glow(w: float, top: float, h: float) -> void:
	if not fever_on() and fever_flash <= 0.0:
		return
	var bottom := h + (view_below * 2.0 if mode == Mode.ENDLESS else 0.0)
	if fever_flash > 0.0:
		var f := fever_flash / FEVER_FLASH_TIME
		draw_rect(Rect2(0.0, top, w, bottom - top), Color(1.0, 0.72, 0.92, 0.5 * f))
	if not fever_on():
		return
	var fade := clampf(fever_time / 0.8, 0.0, 1.0)  # 끝나기 직전엔 잦아든다
	# 벽 기둥이 무지개로 돈다 — 색이 흐르는 것만으로 "지금은 다른 시간"이 된다.
	for side in 2:
		var x := 8.0 if side == 0 else w - 8.0
		var seg := 7
		for i in seg:
			var t0 := top + (bottom - top) * float(i) / float(seg)
			var t1 := top + (bottom - top) * float(i + 1) / float(seg)
			var hue := fposmod(fever_phase * 0.8 + float(i) * 0.13 + float(side) * 0.5, 1.0)
			draw_line(Vector2(x, t0), Vector2(x, t1),
					Color.from_hsv(hue, 0.62, 1.0, 0.9 * fade), 16.0)
	# 속도선: 아래로 흘러 내려가 "빠르게 오르고 있다"를 말한다.
	for st: Array in fever_streaks:
		var y := st[1] as float
		draw_line(Vector2(st[0], y), Vector2(st[0], y + (st[2] as float)),
				Color(1.0, 1.0, 1.0, 0.30 * fade), 3.0)
	_draw_fever_coins(fade)


## 쏟아지는 골드 코인. 아직 안 주운 것은 빙글 돌며 떨어지고(폭이 좁아졌다
## 넓어졌다 = 옆면이 보이는 회전), 주운 것은 금빛 링이 되어 퍼진다.
func _draw_fever_coins(fade: float) -> void:
	for st: Array in fever_coins:
		var at := st[0] as Vector2
		var age := st[1] as float
		if st[2]:
			if age > 0.35:
				continue
			var t := age / 0.35
			draw_arc(at, FEVER_COIN_R * (0.6 + t * 1.9), 0.0, TAU, 22,
					Color(1.0, 0.95, 0.6, (1.0 - t) * 0.9), 4.0)
			continue
		var spin := st[4] as float
		var wx := maxf(absf(cos(spin)), 0.18)
		var r := FEVER_COIN_R * 0.8
		var ink := Color(0.17, 0.16, 0.20, fade)
		var face := Color(1.0, 0.84, 0.30, fade)
		var rim := Color(0.86, 0.62, 0.16, fade)
		var pts := PackedVector2Array()
		for i in 20:
			var ang := float(i) * TAU / 20.0
			pts.append(at + Vector2(cos(ang) * r * wx, sin(ang) * r))
		draw_colored_polygon(pts, face if cos(spin) >= 0.0 else rim)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, ink, 2.5)
		if wx > 0.45:
			# 앞면일 때만 발바닥 각인 — 코인이 "냥이 골드"임을 말한다
			var pad := Color(0.86, 0.62, 0.16, fade * clampf((wx - 0.45) * 3.0, 0.0, 1.0))
			draw_circle(at + Vector2(0.0, r * 0.15), r * 0.30, pad)
			for k in 3:
				var a := -PI * 0.5 + (float(k) - 1.0) * 0.75
				draw_circle(at + Vector2(cos(a) * wx, sin(a)) * r * 0.42, r * 0.13, pad)
		draw_circle(at + Vector2(-r * 0.3 * wx, -r * 0.3), r * 0.16, Color(1.0, 1.0, 0.9, 0.8 * fade))


## Level-clear curtain: slatted steel rolling down over the well, lit from
## above like everything else in the pit, with a warm lip on the leading edge.
## The running bonus is stamped on the closed section as it tallies up.
func _draw_shutter(w: float) -> void:
	var h := minf(shutter_row * CELL, rows * CELL)
	draw_rect(Rect2(0.0, 0.0, w, h), Color("14161d"))
	var slat := CELL * 0.5
	var y := 0.0
	while y < h:
		var band := minf(slat * 0.52, h - y)
		draw_rect(Rect2(0.0, y, w, band), Color("1d2029"))
		draw_line(Vector2(0.0, y + 1.0), Vector2(w, y + 1.0), Color(1, 1, 1, 0.07), 2.0)
		y += slat
	# Rivets down both edges sell the steel.
	var dot := 0.0
	while dot < h:
		for rx in [CELL * 0.35, w - CELL * 0.35]:
			draw_circle(Vector2(rx, dot + slat * 0.5), 3.0, Color(1, 1, 1, 0.10))
		dot += slat * 2.0
	draw_rect(Rect2(0.0, h - 7.0, w, 7.0), Color("f4e3c8"))
	draw_rect(Rect2(0.0, h, w, 14.0), Color(0, 0, 0, 0.4))
	if shutter_bonus > 0 and h > CELL * 2.5:
		# The tally the curtain is racking up, flaring on every empty row.
		var font := ThemeDB.fallback_font
		var y_at := minf(h - CELL * 1.2, rows * CELL * 0.42)
		draw_string(font, Vector2(0.0, y_at), "+%d" % shutter_bonus,
				HORIZONTAL_ALIGNMENT_CENTER, w, int(66 + 14 * shutter_pop),
				Color("fff3d0"))


## Pit backdrop: daylight seeps in from above, darkness pools below. In
## endless mode the whole pit brightens as the climb record grows, so the
## height record is visible as color.
## 우물 색 (토이 스킨은 밝은 파랑 — UiKit SKINS 의 "well", 없으면 빈 사전 = 예전 남색). 모바일 그림 UI 에서만.
func _well_skin() -> Dictionary:
	if not UiKit.jelly_on():
		return {}
	return UiKit.skin_opt("well")


func _draw_pit_background(w: float, h: float, top: float) -> void:
	# 피그마 우물 색 #1e2b45 — 위는 그대로, 아래로 갈수록 살짝 어둡다.
	var well := _well_skin()
	var top_col: Color = well.get("top", Color("1e2b45"))
	var bot_col: Color = well.get("bot", Color("131c30"))
	if mode == Mode.ENDLESS:
		var t := clampf(best_height / 80.0, 0.0, 1.0)
		if well.has("top"):  # 토이: 오를수록 밝은 하늘색으로
			top_col = top_col.lerp(Color("8cc4ee"), t)
			bot_col = bot_col.lerp(Color("6aa6dc"), t)
		else:
			top_col = top_col.lerp(Color("6a7186"), t)
			bot_col = bot_col.lerp(Color("2a3040"), t)
	if fever_on():
		# 피버 동안은 구덩이 자체가 물든다 — 벽 기둥만으로는 6초가 시작됐는지
		# 눈에 안 들어온다. 색이 천천히 돌고, 끝나기 직전 0.8초에 걸쳐 식는다.
		var g := clampf(fever_time / 0.8, 0.0, 1.0)
		var hue := fposmod(fever_phase * 0.25, 1.0)
		top_col = top_col.lerp(Color.from_hsv(hue, 0.55, 0.46), 0.72 * g)
		bot_col = bot_col.lerp(Color.from_hsv(fposmod(hue + 0.12, 1.0), 0.7, 0.2), 0.9 * g)
	# 무한의 계단은 우물 바닥 아래(용암이 차오르는 어둠)까지 카메라에 들어온다 —
	# 하늘 배경이 비쳐 우물이 떠 보이지 않게 바닥색으로 더 아래까지 깐다.
	var floor_y := h + (view_below * 2.0 if mode == Mode.ENDLESS else 0.0)
	draw_polygon(PackedVector2Array([
		Vector2(0, top), Vector2(w, top), Vector2(w, floor_y), Vector2(0, floor_y),
	]), PackedColorArray([top_col, top_col, bot_col, bot_col]))
## Rising lava: hot glowing surface with a slow wave, cooling to dark below.
## 모바일 규칙 판(세로·Play PC)은 장난감 블록 톤의 새 용암(_draw_lava_toy)을 쓰고, 스팀·웹 PC 는 예전 그대로.
func _draw_lava(w: float) -> void:
	if clear_floors:
		_draw_lava_toy(w)
		return
	var bottom := maxf(rows * CELL, lava_y) + CELL * 6.0
	var hot := Color("ff8c38")
	var dark := Color("6d1a0c")
	draw_polygon(PackedVector2Array([
		Vector2(0, lava_y), Vector2(w, lava_y), Vector2(w, bottom), Vector2(0, bottom),
	]), PackedColorArray([hot, hot, dark, dark]))
	# Faint heat glow just above the surface.
	var glow := Color(1.0, 0.55, 0.2, 0.22)
	var faded := Color(1.0, 0.55, 0.2, 0.0)
	draw_polygon(PackedVector2Array([
		Vector2(0, lava_y - CELL), Vector2(w, lava_y - CELL),
		Vector2(w, lava_y), Vector2(0, lava_y),
	]), PackedColorArray([faded, faded, glow, glow]))
	var points := PackedVector2Array()
	for i in range(21):
		var x := w * i / 20.0
		points.append(Vector2(x, lava_y + sin(x * 0.045 + lava_phase * 2.6) * 4.0))
	draw_polyline(points, Color("ffd27a"), 5.0)


## 용암 수면 높이 (x 자리, 두 물결을 겹친다).
func _lava_surface(x: float) -> float:
	var t := lava_phase
	return lava_y + sin(x * 0.031 + t * 2.2) * 5.0 + sin(x * 0.073 - t * 1.6) * 3.0


## 0~1 의사 난수 (연출 자리를 프레임마다 같은 값으로 — 상태 없이 lava_phase 만으로 그린다).
static func _lava_rand(i: float) -> float:
	return fposmod(sin(i * 12.9898 + 78.233) * 43758.5453, 1.0)


## 장난감 블록 톤 용암 (2026-12-06 "용암 비주얼 퀄리티"): 잉크 외곽선을 두른 두 겹 물결 수면 +
## 위에서 비치는 노란 테 + 속에서 일렁이는 마그마 빛 + 떠다니는 식은 바위 조각 + 올라와 터지는
## 거품 + 수면 위로 튀는 불티 + 위로 번지는 열기. 모든 움직임은 lava_phase 하나로 정해진다
## (턴 규칙의 블록 차례에 용암이 멈춰도 출렁임은 계속된다).
var _lava_rock: StyleBoxFlat


func _draw_lava_toy(w: float) -> void:
	# QA31: everything below draws at most 3 cells above lava_y. Skip only when all of it is
	# below the visible screen (nothing on screen changes).
	if mode == Mode.ENDLESS and cam != null and lava_y - CELL * 3.0 > (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).end.y:
		return
	var t := lava_phase
	var bottom := maxf(rows * CELL, lava_y) + CELL * 8.0
	var ink := Color("2c1b17")
	var hot := Color("ffa23a")
	var mid := Color("ec5a24")
	var deep := Color("8a2410")
	var dark := Color("3d0f08")
	const SEG := 32
	# 0) 수면 위 열기 — 1.6칸에 걸쳐 옅어진다.
	var glow := Color(1.0, 0.5, 0.18, 0.30 + 0.06 * sin(t * 3.1))
	var clear := Color(1.0, 0.5, 0.18, 0.0)
	draw_polygon(PackedVector2Array([
		Vector2(0, lava_y - CELL * 1.6), Vector2(w, lava_y - CELL * 1.6),
		Vector2(w, lava_y), Vector2(0, lava_y),
	]), PackedColorArray([clear, clear, glow, glow]))
	# 1) 뒤 물결 — 수면보다 조금 높고 어두운 주황, 앞 물결과 엇갈려 출렁인다.
	var back := PackedVector2Array()
	for i in SEG + 1:
		var x := w * i / SEG
		back.append(Vector2(x, lava_y - 12.0 + sin(x * 0.045 - t * 2.7) * 7.0))
	var back_poly := back.duplicate()
	back_poly.append(Vector2(w, lava_y + 20.0))
	back_poly.append(Vector2(0, lava_y + 20.0))
	draw_colored_polygon(back_poly, Color("f07030"))
	draw_polyline(back, ink, 3.0, true)
	# 2) 앞 물결 몸통 — 수면 hot → 1.2칸 mid → 4칸 deep → 바닥 dark.
	var surf := PackedVector2Array()
	for i in SEG + 1:
		var x := w * i / SEG
		surf.append(Vector2(x, _lava_surface(x)))
	var band := PackedVector2Array(surf)
	var band_cols := PackedColorArray()
	for i in SEG + 1:
		band_cols.append(hot)
	band.append(Vector2(w, lava_y + CELL * 1.2))
	band.append(Vector2(0, lava_y + CELL * 1.2))
	band_cols.append(mid)
	band_cols.append(mid)
	draw_polygon(band, band_cols)
	draw_polygon(PackedVector2Array([
		Vector2(0, lava_y + CELL * 1.2), Vector2(w, lava_y + CELL * 1.2),
		Vector2(w, lava_y + CELL * 4.0), Vector2(0, lava_y + CELL * 4.0),
	]), PackedColorArray([mid, mid, deep, deep]))
	draw_polygon(PackedVector2Array([
		Vector2(0, lava_y + CELL * 4.0), Vector2(w, lava_y + CELL * 4.0),
		Vector2(w, bottom), Vector2(0, bottom),
	]), PackedColorArray([deep, deep, dark, dark]))
	# 3) 속에서 일렁이는 마그마 빛 (노란 타원이 천천히 숨 쉰다).
	for i in 5:
		var r := _lava_rand(i + 1.0)
		var rx := 46.0 + 30.0 * r
		# 벽 밖으로 번지지 않게 우물 안에서 오가기만 한다.
		var cx := rx + (w - rx * 2.0) * (0.5 + 0.5 * sin(t * (0.25 + 0.2 * r) + r * TAU))
		var cy := lava_y + CELL * (0.9 + 1.6 * _lava_rand(i + 7.0))
		var a := 0.18 + 0.14 * sin(t * (1.3 + r) + i * 2.0)
		_lava_blob(Vector2(cx, cy), Vector2(rx, 16.0 + 8.0 * r), Color(1.0, 0.85, 0.35, a))
	# 4) 수면 선: 위에서 비치는 노란 테 + 두꺼운 잉크 외곽선 (장난감 블록 톤).
	var rim := PackedVector2Array()
	for p in surf:
		rim.append(p + Vector2(0, 6.0))
	draw_polyline(rim, Color("ffe08a"), 6.0, true)
	draw_polyline(surf, ink, 5.0, true)
	# 5) 식은 바위 조각 — 수면에 떠서 옆으로 떠간다 (블록 톤: 둥근 판 + 잉크 테 + 윗면 빛).
	for i in 3:
		var r := _lava_rand(i + 21.0)
		var cw := 54.0 + 30.0 * r
		var cx := cw * 0.5 + 6.0 + (w - cw - 12.0) * (0.5 + 0.5 * sin(t * (0.18 + 0.1 * r) + i * TAU / 3.0))
		var cy := _lava_surface(cx) + 2.0 + sin(t * 2.0 + i) * 2.0
		var rect := Rect2(cx - cw * 0.5, cy - 9.0, cw, 19.0)
		# QA31: one shared box with the same settings instead of three new ones per frame.
		if _lava_rock == null:
			_lava_rock = StyleBoxFlat.new()
			_lava_rock.bg_color = Color("6b2a1c")
			_lava_rock.set_corner_radius_all(9)
			_lava_rock.set_border_width_all(3)
			_lava_rock.border_color = ink
			_lava_rock.anti_aliasing = true
		draw_style_box(_lava_rock, rect)
		draw_line(rect.position + Vector2(7.0, 4.0), rect.position + Vector2(cw - 7.0, 4.0),
				Color("a9543a"), 3.0)
		# 갈라진 틈으로 비치는 불빛
		draw_line(Vector2(cx - 6.0, cy - 5.0), Vector2(cx + 3.0, cy + 7.0),
				Color(1.0, 0.8, 0.3, 0.7 + 0.3 * sin(t * 4.0 + i)), 2.0)
	# 6) 거품 — 속에서 커지며 떠올라 수면에서 터진다 (고리 + 튀는 방울).
	for i in 6:
		var r := _lava_rand(i + 41.0)
		var period := 1.6 + 1.4 * r
		var u := fposmod(t / period + r, 1.0)
		var bx := 30.0 + (w - 60.0) * _lava_rand(i + 51.0 + floorf(t / period + r))
		var sy := _lava_surface(bx)
		# 2026-12-19: 코드 동그라미·호 → 잉크 테 용암 거품 시트(fx_bubble — 부푼 방울 셋 칸 · 터짐 · 튀는 방울)
		if Fx.tex("fx_bubble") != null:
			var bs := CELL * 0.75
			if u < 0.72:
				var kb := u / 0.72
				var byy := sy + 54.0 * (1.0 - kb)
				Fx.draw_frame(self, "fx_bubble", mini(int(kb * 3.0), 2), Rect2(Vector2(bx, byy) - Vector2(bs * 0.5, bs * 0.62), Vector2(bs, bs)))
			else:
				var kp := (u - 0.72) / 0.28
				var fi := 3 + mini(int(kp * 3.0), 2)
				var pa := 1.0 if fi < 4 else clampf((1.0 - kp) * 1.5, 0.0, 1.0)
				var ps := bs * 1.4
				Fx.draw_frame(self, "fx_bubble", fi, Rect2(Vector2(bx, sy) - Vector2(ps * 0.5, ps * 0.62), Vector2(ps, ps)), Color(1, 1, 1, pa))
			continue
		if u < 0.72:
			var k := u / 0.72
			var rad := 4.0 + 7.0 * k
			var by := sy + 54.0 * (1.0 - k) + rad * 0.2
			# 금 블록·코인과 헷갈리지 않게 용암보다 한 톤 밝은 주황 + 붉은 테.
			draw_circle(Vector2(bx, by), rad, Color(1.0, 0.62, 0.25, 0.85))
			draw_circle(Vector2(bx, by), rad, Color("b8361a"), false, 2.5, true)
			draw_circle(Vector2(bx - rad * 0.35, by - rad * 0.35), rad * 0.26, Color(1.0, 0.95, 0.8, 0.9))
		else:
			var k := (u - 0.72) / 0.28
			var ring := 8.0 + 16.0 * k
			draw_arc(Vector2(bx, sy), ring, PI, TAU, 16, Color(1.0, 0.88, 0.5, 1.0 - k), 3.0, true)
			for j in 3:
				var ang := -PI * (0.25 + 0.25 * j)
				var d := 10.0 + 26.0 * k
				var dp := Vector2(bx, sy) + Vector2(cos(ang), sin(ang)) * d + Vector2(0, 40.0 * k * k)
				draw_circle(dp, 3.5 * (1.0 - k * 0.6), Color(1.0, 0.7, 0.25, 1.0 - k))
	# 7) 불티 — 수면에서 2칸 남짓 흔들리며 올라가다 꺼진다.
	for i in 12:
		var r := _lava_rand(i + 61.0)
		var period := 1.8 + 1.6 * r
		var u := fposmod(t / period + r, 1.0)
		var ex := fposmod(r * w + sin(t * 1.7 + i) * 14.0, w)
		var ey := _lava_surface(ex) - 6.0 - u * CELL * 2.2
		var sz := 7.0 * (1.0 - u) + 2.0
		var col := Color("ffe08a").lerp(Color("ff6a2a"), u)
		col.a = 1.0 - u * u
		draw_rect(Rect2(ex - sz * 0.5, ey - sz * 0.5, sz, sz), col)


func _lava_blob(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)


## 용암이 화면 아래로 벗어났을 때: 보이는 아래 끝에 열기 띠를 깔고, 가운데에
## "▼ n"(발끝에서 용암까지 칸 수) 알약을 띄운다 — 멀리 있어도 늘 차오르는 중이라는
## 것을 잊지 않게. 가까워질수록 띠가 짙어지고 빨리 뛴다.
func _draw_lava_gauge(w: float) -> void:
	var edge := _view_bottom_y()
	if lava_y <= edge or player == null:
		return
	var z := maxf(cam.zoom.y, 0.05) if cam else 1.0
	var px := 1.0 / z  # 화면 1px = 월드 px/z — 알약 크기를 화면 기준으로 맞춘다
	var feet := player.position.y + Player.SIZE / 2.0
	var cells := maxi(int(ceil((lava_y - feet) / CELL)), 1)
	var near := clampf(1.0 - (lava_y - edge) / (CELL * 12.0), 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(lava_phase * (3.0 + 6.0 * near))
	# 열기 띠: 아래 끝에서 위로 옅어지는 주황.
	var band := 70.0 * px
	var hot := Color(1.0, 0.45, 0.18, 0.35 + 0.3 * near + 0.15 * pulse)
	var clear := Color(1.0, 0.45, 0.18, 0.0)
	draw_polygon(PackedVector2Array([
		Vector2(0, edge - band), Vector2(w, edge - band), Vector2(w, edge), Vector2(0, edge),
	]), PackedColorArray([clear, clear, hot, hot]))
	draw_line(Vector2(0, edge - 2.0 * px), Vector2(w, edge - 2.0 * px),
			Color("ffd27a", 0.6 + 0.4 * pulse), 4.0 * px)
	# 알약: 아래 화살표 + 칸 수.
	var font := ThemeDB.fallback_font
	var fs := int(round(34.0 * px))
	var label := str(cells)
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ph := 56.0 * px
	var aw := 26.0 * px
	var pw := tw + aw + 52.0 * px
	var pill := Rect2(Vector2(w * 0.5 - pw * 0.5, edge - ph - 16.0 * px), Vector2(pw, ph))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("6d1a0c")
	sb.set_corner_radius_all(int(ph * 0.5))
	sb.set_border_width_all(maxi(2, int(round(4.0 * px))))
	sb.border_color = Color("ff8c38").lerp(Color("ffd27a"), pulse)
	draw_style_box(sb, pill)
	var ax := pill.position.x + 20.0 * px
	var ay := pill.get_center().y
	draw_colored_polygon(PackedVector2Array([
		Vector2(ax, ay - aw * 0.4), Vector2(ax + aw, ay - aw * 0.4), Vector2(ax + aw * 0.5, ay + aw * 0.45),
	]), Color("ffd27a"))
	draw_string(font, Vector2(ax + aw + 12.0 * px, ay + fs * 0.36), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("fff3d0"))


## SRS 회전축 — 도형이 든 박스의 한가운데다(JLSTZ/S/T/Z는 3x3, I는 4x4).
## 칸 4개의 무게중심이 아니다: 무게중심은 회전판마다 옮겨 다녀서 그걸 축으로
## 삼으면 도는 게 아니라 휘둘리는 것처럼 보인다.
func _spin_pivot(t: String, pos: Vector2i) -> Vector2:
	var half := 2.0 if t == "I" else 1.5
	return (Vector2(pos) + Vector2.ONE * half) * CELL


func _piece_entry_transform(age: float, cells: Array) -> Transform2D:
	return entry_transform(entry_style, age, cells)

static func entry_transform(style: int, age: float, cells: Array) -> Transform2D:
	var f := clampf(age/ENTRY_TIME,0,1)
	if style == 1:
		return Transform2D(0.0,Vector2.UP*CELL*0.44*pow(1.0-f,3))
	if style == 2:
		var center := Vector2.ZERO
		for c: Vector2i in cells:
			center += (Vector2(c)+Vector2(0.5,0.5))*CELL
		center /= maxi(cells.size(),1)
		var factor := 1.0-0.16*(1.0-f)*(1.0-f)*cos(f*TAU)
		return Transform2D(0.0,Vector2.ONE*factor,0.0,center*(1.0-factor))
	return Transform2D.IDENTITY


# Visual offset only. The logical cells, rider surfaces and timers stay unchanged.
func _press_offset(source: int) -> float:
	if not pressure_style or not is_instance_valid(player) or not player.alive or player._squeeze == null:
		return 0.0
	var rig := player._squeeze
	return rig.press_offset if rig.press_source == source else 0.0


func _draw_piece() -> void:
	var color: Color = Board.COLORS[piece_type]
	var pulse := 0.0
	var hk := hover_k()
	if piece_state == PieceState.TRACKING:
		var t := track_timer / _track_time()
		color.a = 0.6 + 0.3 * t  # 너무 옅으면 잉크 테와 섞여 갈색으로 보인다
		if turn:
			color.a = 1.0  # 턴 규칙: 시간은 고리가 보여 준다
		elif t > 0.7 and fmod(track_timer, 0.3) < 0.15:
			color.a = 1.0
		if hk > 0.0:
			# 간편 규칙: 곧 떨어진다 — 진해지고 하얗게 달아오른다. 자리가 정해지면 확 붉어진다.
			color.a = lerpf(color.a, 1.0, hk)
			color = color.lerp(Color(1.0, 0.97, 0.88, color.a), 0.35 * hk * hk)
			if drop_pending():
				color = color.lerp(Color(1.0, 0.45, 0.4, color.a), 0.35)
	elif piece_state == PieceState.LANDED:
		# Landed but still shovable: glowing pulse until it locks.
		pulse = 0.5 + 0.5 * sin(land_timer * 16.0)
		color = color.lightened(0.18 + 0.18 * pulse)
	var cells := _cells(piece_type, piece_rot, piece_pos)
	# 격자에는 이미 칸 단위로 박혀 있고, 눈에 보이는 것만 뒤에서 따라온다 —
	# 가로·세로 잔여 이동 · 회전 잔여 각도 · 착지 눌림이 변환에 실린다.
	# 회전은 SRS 회전축을 중심으로, 착지 눌림은 도형 한가운데를 중심으로 —
	# 두 축이 달라서 변환을 따로 만들어 곱한다 (칸은 제자리 좌표로 그린다).
	var pivot := _spin_pivot(piece_type, piece_pos)
	var m := Transform2D(spin_off, Vector2.ONE, 0.0, Vector2.ZERO)
	var shiver := Vector2.ZERO
	if hk > 0.0:
		# 점점 세게 부들부들 — 끝으로 갈수록 빨라지고, 살짝 웅크렸다 놓인다.
		var tt := Time.get_ticks_msec() / 1000.0
		var amp := (1.0 + 5.0 * hk * hk) / CELL
		shiver = Vector2(sin(tt * (38.0 + 30.0 * hk)) * amp,
				-0.06 * hk * hk + cos(tt * 47.0) * amp * 0.3)
	m = m.translated_local(-pivot).translated(pivot + (Vector2(slide_off, rise_off) + shiver) * CELL)
	var sq := land_squash * land_squash
	if sq > 0.0:
		var cen := Vector2.ZERO
		for c: Vector2i in cells:
			cen += _cell_rect(c).get_center()
		cen /= float(maxi(cells.size(), 1))
		var sc := Vector2(1.0 + 0.22 * sq, 1.0 - 0.26 * sq)
		m *= Transform2D(0.0, sc, 0.0, Vector2.ZERO).translated_local(-cen).translated(cen)
	var entering: bool = entry_style > 0 and entry_age < ENTRY_TIME and piece_state == PieceState.TRACKING and not piece_spike
	if entering:
		m *= _piece_entry_transform(entry_age, cells)
	if piece_state == PieceState.FALLING:
		m.origin.y += _press_offset(-1)
	if _block_window.has_area() and _piece_offscreen(cells, m):
		return
	draw_set_transform_matrix(m)
	for i in range(cells.size()):
		var c: Vector2i = cells[i]
		if mode == Mode.ENDLESS or c.y >= 0:
			var p := Vector2(c) * CELL
			_draw_block(p, color, piece_type)
			if treats != null and not treats.active.is_empty():
				treats.coat(self,_cell_rect(c),treats.active[i])
			if entering and entry_style == 3:
				paint_lock(self,_cell_rect(c),1.0-entry_age/ENTRY_TIME,DEFAULT_LOCK,false)
			if i == piece_ore:
				_draw_ore(p + Vector2(CELL, CELL) * 0.5, color.a)
			if piece_state == PieceState.LANDED:
				draw_rect(Rect2(p + Vector2(2.0, 2.0), Vector2(CELL - 4.0, CELL - 4.0)),
						Color(1.0, 0.96, 0.8, 0.3 + 0.45 * pulse), false, 3.0)
			if spin_pop > 0.0:
				draw_rect(Rect2(p, Vector2(CELL, CELL)),
						Color(1.0, 1.0, 0.95, 0.5 * spin_pop), false, 3.0)
			if hk > 0.0:
				# 테두리가 아래에서부터 차오른다 — 다 차면 떨어진다.
				var fill := (CELL - 8.0) * hk
				draw_rect(Rect2(p + Vector2(4.0, CELL - 4.0 - fill), Vector2(CELL - 8.0, fill)),
						Color(1.0, 0.86, 0.32, 0.22 + 0.2 * hk))
				var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * (10.0 + 20.0 * hk))
				draw_rect(Rect2(p + Vector2(2.0, 2.0), Vector2(CELL - 4.0, CELL - 4.0)),
						Color(1.0, 0.86, 0.32, (0.35 + 0.5 * blink) * hk), false, 3.0 + 2.0 * hk)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# 스테이지 모드에서 우물 위(앞 블록이 비키길 기다리는 중)에 있을 땐 숫자도 숨긴다.
	if piece_state == PieceState.TRACKING and not simple \
			and (mode == Mode.ENDLESS or piece_pos.y >= 0):
		var remain := ceili(_track_time() - track_timer)
		var top_left := Vector2(piece_pos) * CELL + Vector2(slide_off, rise_off) * CELL
		draw_string(ThemeDB.fallback_font, top_left + Vector2(CELL * 1.6, CELL * 1.4),
				str(remain), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, 0.9))


# Cache only visual contact, separately from the simulated pieces and replay data.
# Keep following the same top face across a grid step until the paws catch up.
func _update_rider_cells() -> void:
	var next := {}
	for cat: Player in _board_cats():
		if not is_instance_valid(cat) or not cat.alive or cat.velocity.y < 0:
			continue
		var feet := cat.rect()
		var previous: Dictionary = _rider_cells.get(cat,{})
		var occupied := {}
		for e: Dictionary in loose:
			if e.s != PieceState.FALLING or e.get("k",false):
				continue
			var cells := _loose_cells(e)
			for c: Vector2i in cells:
				if cells.has(c+Vector2i.UP):
					continue
				var r := _cell_rect(c)
				if feet.end.x <= r.position.x or feet.position.x >= r.end.x:
					continue
				var gap := r.position.y - feet.end.y
				var followed: bool = previous.get(c,"") == e.t or previous.get(c+Vector2i.UP,"") == e.t
				if absf(gap) <= 2.0 or (followed and not cat.on_floor and gap > 0 and gap < CELL*1.9):
					occupied[c] = e.t
		if not occupied.is_empty():
			next[cat] = occupied
	_rider_cells = next


func _ridden(c: Vector2i) -> bool:
	for surface: Dictionary in _rider_cells.values():
		if surface.has(c):
			return true
	return false


func landing_on_loose(feet: Rect2) -> bool:
	var probe := Rect2(feet.position.x,feet.end.y,feet.size.x,2.0)
	for e: Dictionary in loose:
		if e.s == PieceState.FALLING:
			for c: Vector2i in _loose_cells(e):
				if probe.intersects(_cell_rect(c)):
					return true
	return false


# Only the exposed upper edges leave a trace after a grid step.
func _uses_jelly_fall() -> bool:
	return false


# Rendering only. Use the last replicated step age on a peer, whose ft stays zero.
func _jelly_fall_transform(e: Dictionary, cells: Array, interval: float) -> Transform2D:
	var moved: bool = e.has("trail_age") or e.p.y > e.get("f0", e.p.y)
	var elapsed := float(e.get("trail_age", e.ft))
	var age := float(e.get("entry_age", ENTRY_TIME))
	var travel := minf(0.115, interval * 0.66)
	var settle := minf(0.06, interval * 0.3)
	if cells.is_empty() or (moved and elapsed >= travel + settle) or (not moved and age >= ENTRY_TIME):
		return Transform2D.IDENTITY

	# Blend back onto the logical cell near any cat. Riders must stay flush.
	var weight := 1.0
	var center := Vector2.ZERO
	var bottom := -INF
	var actors := _board_cats()
	for c: Vector2i in cells:
		if _ridden(c):
			return Transform2D.IDENTITY
		var cell := _cell_rect(c)
		center += cell.get_center()
		bottom = maxf(bottom, cell.end.y)
		for cat: Player in actors:
			if not is_instance_valid(cat) or not cat.alive:
				continue
			var body := cat.rect()
			if cell.end.x >= body.position.x and cell.position.x <= body.end.x:
				var gap := maxf(body.position.y - cell.end.y, cell.position.y - body.end.y)
				weight = minf(weight, smoothstep(0.0, CELL * 1.2, gap))
	center /= cells.size()

	var shift: float
	var stretch: float
	if moved:
		var t := clampf(elapsed / travel, 0.0, 1.0)
		shift = smoothstep(0.0, 1.0, t) - 1.0
		var rebound := clampf((elapsed - travel) / settle, 0.0, 1.0)
		stretch = 0.052 * sin(t * PI) - 0.022 * sin(PI * rebound)
	else:
		var top := (get_global_transform_with_canvas().affine_inverse() * Vector2(0, portrait_top)).y
		var depth := maxf(0.0, (bottom - top) / CELL)
		var span := minf(interval - 0.015, minf(0.215, 0.09 + depth * 0.034))
		var t := clampf(age / span, 0.0, 1.0)
		shift = -depth * (1.0 - t) * (1.0 - t)
		stretch = 0.038 * sin(PI * t)
	var size := Vector2(1.0 - stretch * weight * 0.44, 1.0 + stretch * weight)
	var origin := center * (Vector2.ONE - size) + Vector2.DOWN * CELL * shift * weight
	return Transform2D(0.0, size, 0.0, origin)


func _draw_descent(e: Dictionary, color: Color, lifetime: float) -> void:
	var t := 1.0 - clampf(float(e.get("trail_age", e.get("ft",0.0)))/lifetime,0.0,1.0)
	if t <= 0.0 or (not e.has("trail_age") and e.p.y <= int(e.get("f0",e.p.y))):
		return
	var cells := _loose_cells(e)
	for c: Vector2i in cells:
		if cells.has(c+Vector2i.UP) or grid.has(c+Vector2i.UP):
			continue
		if descent_style == DEFAULT_DESCENT and _ridden(c):
			continue
		var p := Vector2(c)*CELL
		var flip := (c.x+c.y)%2 == 0
		var tint := color.lerp(Color.WHITE,0.42)
		match descent_style:
			1:
				for j in 2:
					var x := 0.18 if j == 0 else 0.82
					var h := 0.57 if (j == 0) == flip else 0.29
					var at := p+Vector2(x,-0.09)*CELL
					var tip := at-Vector2.DOWN*h*CELL*t
					var ink := Color(0.89,0.95,1.0,t*0.72)
					draw_line(at,tip,ink,3.2,true)
					draw_circle(tip,1.6,ink,true,-1,true)
					draw_circle(at,1.6,ink,true,-1,true)
			2, DEFAULT_DESCENT:
				var h := CELL*0.74*t
				var size := Vector2(CELL*0.78,h+CELL*0.14)
				var start := p+Vector2(CELL*0.11,-h)
				var clear := Color(tint,0)
				var lit := Color(tint,0.49*t)
				draw_polygon(PackedVector2Array([start,start+Vector2(size.x,0),start+size,start+Vector2(0,size.y)]),PackedColorArray([clear,clear,lit,lit]))
			3:
				var at := p+Vector2(0.3 if flip else 0.7,-0.22-0.46*(1.0-t))*CELL
				var star := PackedVector2Array()
				for j in 8:
					star.append(at+Vector2.from_angle(j*PI/4.0)*(8.0 if j%2==0 else 2.8)*sqrt(t))
				draw_colored_polygon(star,Color(tint,t))
				draw_circle(p+Vector2(0.73 if flip else 0.27,-0.14-0.2*(1.0-t))*CELL,3.2*t,Color(1,1,1,0.8*t),true,-1,true)


## Detached endless pieces: full-color while falling, lock-pulse while landed.
# Smoothly change recovery at intermediate speeds. Times are seconds per cell.
static func _contact_duration(interval: float) -> float:
	return 0.14 + 0.03 * (smoothstep(0.12, 0.18, interval) + smoothstep(0.22, 0.26, interval))


# Only the underside supported by a fixed surface counts. An airborne neighbour
# can halt a step without landing. Wait for LANDED for other support types.
func _contact_edges(cells: Array, fall: Transform2D, landed: bool) -> Array:
	var edges := []
	for c: Vector2i in cells:
		var below := c + Vector2i.DOWN
		if below in cells:
			continue
		if below.y < rows and not grid.has(below):
			if not landed or not (_solid_for_loose(below) or _cells_hit_loose([below], -1)):
				continue
		var edge := _cell_rect(c).end
		if landed or edge.y - (fall * edge).y <= CELL * 0.05:
			edges.append(c)
	return edges


func _jelly_touch() -> void:
	if playing and not is_paused:
		Sfx.play_local("jelly_impact")
		GameState.haptic(0.43, 0.04, 40)


func _contact_puffs(edges: Array, color: Color, duration: float) -> void:
	var tint := Color(1.0, 0.96, 0.86).lerp(color, 0.12)
	for side in [-1, 1]:
		var c: Vector2i = edges[0]
		for candidate: Vector2i in edges:
			if candidate.x * side > c.x * side:
				c = candidate
		var neighbour := c + Vector2i(side, 0)
		if neighbour.x < 0 or neighbour.x >= COLS or grid.has(neighbour) or _cells_hit_loose([neighbour], -1):
			continue
		var at := _cell_rect(c).end
		if side < 0:
			at.x -= CELL
		var strength := 0.76
		for cat: Player in _board_cats():
			if is_instance_valid(cat) and cat.alive and cat.rect().grow(CELL * 0.42).has_point(at + Vector2.RIGHT * side * CELL * 0.33):
				strength *= 0.34
				break
		lands.append([at, 0.0, Vector2(side, strength), tint, duration * 1.2])


func _contact_pose(cells: Array, contact: Dictionary) -> Transform2D:
	var age: float = contact.age
	var duration: float = contact.duration
	if age >= duration:
		return Transform2D.IDENTITY
	var bounds := _cell_rect(cells[0])
	var left := 1.0
	var right := 1.0
	for c: Vector2i in cells:
		if _ridden(c):
			return Transform2D.IDENTITY
		bounds = bounds.merge(_cell_rect(c))
		if c.x == 0 or grid.has(c + Vector2i.LEFT):
			left = 0.0
		if c.x == COLS - 1 or grid.has(c + Vector2i.RIGHT):
			right = 0.0
	var depth := 0.10
	for cat: Player in _board_cats():
		if not is_instance_valid(cat) or not cat.alive:
			continue
		var body := cat.rect()
		if not body.intersects(bounds.grow(CELL * 0.28)):
			continue
		for c: Vector2i in cells:
			var surface := _cell_rect(c)
			if body.end.x > surface.position.x and body.position.x < surface.end.x and absf(body.end.y - surface.position.y) < 2.0:
				return Transform2D.IDENTITY
		if body.get_center().x < bounds.get_center().x:
			left = minf(left, 0.1)
		else:
			right = minf(right, 0.1)
		if body.get_center().x > bounds.position.x and body.get_center().x < bounds.end.x:
			depth = 0.075
	var peak := duration * 0.25
	var rebound := duration * 0.625
	var q := smoothstep(0.0, peak, age)
	if age > rebound:
		q = lerpf(-0.2, 0.0, smoothstep(rebound, duration, age))
	elif age > peak:
		q = lerpf(1.0, -0.2, smoothstep(peak, rebound, age))
	var pivot := Vector2(bounds.get_center().x, bounds.end.y)
	var size := Vector2(1.0 + 0.025 * q * (left + right), 1.0 - depth * q)
	var shift := Vector2.RIGHT * bounds.size.x * 0.0125 * q * (right - left)
	return Transform2D(0.0, size, 0.0, pivot * (Vector2.ONE - size) + shift)


# Boards with passengers can reuse the final draw pose without changing simulation coordinates.
func _loose_draw_pose(_cells_drawn: Array, _gone: int, _pose: Transform2D) -> void:
	pass


func _draw_loose() -> void:
	var clip_blocks_for_loose := _block_window.has_area()
	var previous := _jelly_contacts
	_jelly_contacts = {}
	var jelly := _uses_jelly_fall() and not loose.is_empty()
	var interval := _fall_interval() if jelly else 0.0
	var trail_time := minf(0.135, interval * 0.68) if jelly else 0.15
	if descent_style == DEFAULT_DESCENT and (not loose.is_empty() or not _rider_cells.is_empty()):
		_update_rider_cells()
	for index in loose.size():
		var e: Dictionary = loose[index]
		var color: Color = Board.COLORS[e.t]
		var pulse := 0.0
		var rim: bool = e.s == PieceState.LANDED and jelly_hazards != null and not e.get("k", false)
		var progress := clampf(float(e.lt) / LOCK_GRACE, 0.0, 1.0) if rim else 0.0
		if rim:
			color = color.lightened(0.115 * (1.0 - progress))
		elif e.s == PieceState.LANDED:
			pulse = 0.5 + 0.5 * sin(e.lt * 16.0)
			color = color.lightened(0.18 + 0.18 * pulse)
		var cells := _cells(e.t, e.r, e.p)
		var oi := int(e.get("o", -1))
		var gone := int(e.get("x", 0))
		var soft: bool = jelly and not e.get("k", false)
		var bounced: bool = not soft and e.s == PieceState.LANDED and float(e.lt) < LAND_BOUNCE_TIME and Fx.tex("fx_land") != null
		var ordinary: bool = e.s == PieceState.FALLING and not e.get("k", false)
		var offset := _press_offset(index) if e.s == PieceState.FALLING else 0.0
		var animate := jelly and ordinary and offset <= 0.0
		var fall := _jelly_fall_transform(e, cells, interval) if animate else Transform2D.IDENTITY
		var contact: Dictionary = {}
		if soft:
			var key := [e.t, e.r, e.p]
			var landed: bool = e.s == PieceState.LANDED
			var live_cells := _loose_cells(e) if gone != 0 else cells
			contact = previous.get(key, {})
			if not landed and not contact.is_empty() and _contact_edges(live_cells, Transform2D.IDENTITY, false).is_empty():
				contact = {}
			if contact.is_empty() and offset <= 0.0 and (not landed or e.lt < 0.05):
				var edges := _contact_edges(live_cells, fall, landed)
				if not edges.is_empty():
					contact = {"age": minf(get_process_delta_time(), 1.0 / 60.0), "duration": _contact_duration(interval)}
					_contact_puffs(edges, color, contact.duration)
					if not landed or puppet:
						_jelly_touch()
			if not contact.is_empty() and not live_cells.is_empty():
				_jelly_contacts[key] = contact
				if offset <= 0.0:
					fall = _contact_pose(live_cells, contact)
		if fall != Transform2D.IDENTITY:
			draw_set_transform_matrix(fall)
		if descent_style > 0 and ordinary:
			_draw_descent(e, color, trail_time)
		var age := float(e.get("entry_age", ENTRY_TIME))
		var entering: bool = entry_style > 0 and age < ENTRY_TIME and e.s == PieceState.FALLING
		if offset > 0:
			fall = Transform2D(0.0, Vector2(0,offset))
		elif entering and not animate:
			fall = _piece_entry_transform(age, cells)
		if bounced:
			# 닿은 블록이 바닥 쪽으로 납작 눌렸다가 펴진다 (아랫변 고정 — 바닥을 파고들지 않게)
			var q := 1.0 - float(e.lt) / LAND_BOUNCE_TIME
			q *= q
			var x0 := INF
			var x1 := -INF
			var y1 := -INF
			for c: Vector2i in cells:
				var cr := _cell_rect(c)
				x0 = minf(x0, cr.position.x)
				x1 = maxf(x1, cr.end.x)
				y1 = maxf(y1, cr.end.y)
			var s2 := Vector2(1.0 + 0.10 * q, 1.0 - 0.14 * q)
			var pivot := Vector2((x0 + x1) * 0.5, y1)
			fall = Transform2D(0.0, s2, 0.0, pivot * (Vector2.ONE - s2))
		if bounced or offset > 0 or (entering and not animate):
			draw_set_transform_matrix(fall)
		if fall != Transform2D.IDENTITY:
			_loose_draw_pose(cells, gone, fall)
		# Contacts, audio and rider transforms above must run even outside the view.
		if clip_blocks_for_loose and _piece_offscreen(cells, fall):
			if fall != Transform2D.IDENTITY:
				draw_set_transform(Vector2.ZERO)
			continue
		for i in cells.size():
			if gone & (1 << i) != 0:
				continue  # 장비에 맞아 부서진 칸
			var c: Vector2i = cells[i]
			_draw_cell(c, color, e.t)
			if e.has("coat"):
				treats.coat(self,_cell_rect(c),e.coat[i])
			if entering and entry_style == 3:
				paint_lock(self,_cell_rect(c),1.0-age/ENTRY_TIME,DEFAULT_LOCK,false)
			if i == oi:
				_draw_ore(_cell_rect(c).get_center(), color.a)
			if e.s == PieceState.LANDED and not rim:
				draw_rect(_cell_rect(c).grow(-2.0),
						Color(1.0, 0.96, 0.8, 0.3 + 0.45 * pulse), false, 3.0)
		if rim:
			jelly_hazards.landing_rim(self, _loose_cells(e) if gone != 0 else cells, progress, CELL)
		if fall != Transform2D.IDENTITY:
			draw_set_transform(Vector2.ZERO)


## 튀어 나간 금 부스러기를 나이 먹인다.
func _age_ore_fx(delta: float) -> void:
	if ore_fx.is_empty():
		return
	for fx in ore_fx:
		fx[1] += delta
	ore_fx = ore_fx.filter(func(fx: Array) -> bool: return fx[1] < ORE_FX_TIME)


## 블록 안에 박힌 금 — 잉크 외곽선 두른 금괴 한 덩이에 위쪽 하이라이트.
## 빛은 늘 위에서 온다는 아트 규칙을 그대로 따른다.
func _draw_ore(center: Vector2, alpha := 1.0) -> void:
	var r := CELL * 0.24
	var gold := Color(0.99, 0.79, 0.24, alpha)
	var deep := Color(0.78, 0.53, 0.10, alpha)
	var ink := UiKit.INK
	ink.a = alpha
	var pts := PackedVector2Array([
		center + Vector2(0.0, -r * 1.15),
		center + Vector2(r, 0.0),
		center + Vector2(0.0, r * 1.15),
		center + Vector2(-r, 0.0),
	])
	draw_colored_polygon(pts, gold)
	draw_colored_polygon(PackedVector2Array([
		pts[2], pts[1], center + Vector2(0.0, r * 0.1)]), deep)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), ink, 2.5)
	draw_line(center + Vector2(-r * 0.34, -r * 0.42), center + Vector2(-r * 0.04, -r * 0.72),
			Color(1.0, 0.99, 0.88, 0.9 * alpha), 3.0)


## 부서진 골드 블록에서 금이 사방으로 튄다 + 딴 금액이 떠오른다.
func _draw_ore_fx() -> void:
	var font := ThemeDB.fallback_font
	for fx in ore_fx:
		var at: Vector2 = fx[0]
		var t: float = clampf(fx[1] / ORE_FX_TIME, 0.0, 1.0)
		var fade := 1.0 - t
		for i in ORE_SPARKS:
			var ang := TAU * (float(i) / ORE_SPARKS) + at.x * 0.01
			var dist := CELL * (0.25 + 1.05 * ease(t, 0.35))
			var p := at + Vector2(cos(ang), sin(ang) * 0.85) * dist
			p.y += CELL * 1.1 * t * t  # 튀어 오른 뒤 중력에 진다
			draw_circle(p, maxf(2.0, 7.0 * fade), Color(1.0, 0.84, 0.32, fade))
		# 퍼지는 금빛 링 + 초반 한 점의 섬광. 넓게 깐 반투명 원은 어두운 우물에서
		# 잿빛 얼룩으로 보여서 쓰지 않는다.
		var ring := CELL * (0.26 + 0.6 * ease(t, 0.3))
		draw_circle(at, ring, Color(1.0, 0.86, 0.38, 0.9 * fade), false,
				maxf(2.0, 8.0 * fade))
		if t < 0.45:
			var flash := 1.0 - t / 0.45
			draw_circle(at, CELL * 0.42 * (0.45 + 0.55 * flash),
					Color(1.0, 0.98, 0.85, minf(1.0, flash * 1.8)))
		var text := "+%d" % int(fx[2])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var ty := at.y - CELL * 0.62 - 52.0 * t
		draw_string_outline(font, Vector2(at.x - w / 2.0, ty), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0.17, 0.16, 0.20, fade))
		draw_string(font, Vector2(at.x - w / 2.0, ty), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 0.86, 0.36, fade))


## 격자에 박히는 순간의 흰 섬광 — "쿵" 소리에 그림을 붙인다.
func _draw_lock_flash() -> void:
	for e in lock_flash:
		var t: float = 1.0 - float(e[1]) / LOCK_FLASH_TIME
		for c: Vector2i in e[0]:
			if mode == Mode.ENDLESS or c.y >= 0:
				paint_lock(self, _cell_rect(c), t, lock_style, lock_style == 1 and not e[0].has(c + Vector2i.DOWN))


static func paint_lock(canvas: CanvasItem, cell: Rect2, t: float, style: int, bottom: bool) -> void:
	var rect := cell.grow(-1.0)
	var light := Color(1.0, 1.0, 0.95, 0.55 * t)
	if style == 0:
		canvas.draw_rect(rect, light)
		return
	var u := cell.size.x
	light.a = 0.16 * t
	canvas.draw_rect(rect, light)
	light.a = 0.92 * t
	match style:
		1: # Thin light at the base
			if bottom:
				var a := rect.position + Vector2(0.09, 0.87) * u
				canvas.draw_line(a, a + Vector2.RIGHT * u * 0.79, light, u * 0.065, true)
		2: # Inward rim
			canvas.draw_rect(rect.grow(-u * (0.06 + 0.09 * (1.0 - t))), light, false, u * 0.05, true)
		DEFAULT_LOCK:
			var inset := u * (0.085 + 0.075 * (1.0 - t * t))
			var radius := 0.13 * u
			var half := u * 0.5 - inset - radius
			var line := PackedVector2Array()
			for corner in 4:
				var angle := corner * PI * 0.5
				var center := cell.get_center() + Vector2(half,half).rotated(angle)
				for step in 6:
					line.append(center + Vector2.from_angle(angle + step * PI / 10.0) * radius)
			line.append(line[0])
			canvas.draw_polyline(line, light, u * (0.045 + 0.025 * t), true)
		3: # Four-point glint
			var pos := rect.position + Vector2(0.72, 0.23 + 0.15 * t) * u
			var points := PackedVector2Array()
			for i in 8:
				points.append(pos + Vector2.RIGHT.rotated(i * PI / 4.0) * u * (0.21 if i % 2 == 0 else 0.065) * sqrt(t))
			canvas.draw_colored_polygon(points, light)


## 지워지는 줄: 흰 띠가 번쩍이며 얇아지고, 가운데 선이 좌우로 삐져나간다.
func _draw_row_flash(w: float) -> void:
	if row_style == DEFAULT_ROW:
		return
	for e in row_flash:
		var t: float = clampf(float(e[1]) / ROW_FLASH_TIME, 0.0, 1.0)
		var y: float = float(e[0]) * CELL
		# 2026-12-19: 흰 사각 띠 → 잉크 테 섬광 띠 시트(fx_row 6칸 — 띠가 접히며 별로 흩어진다)
		if Fx.draw(self, "fx_row", t, Rect2(-CELL * 0.2, y + CELL * 0.5 - CELL, w + CELL * 0.4, CELL * 2.0)):
			continue
		var h := CELL * (1.0 - ease(t, 0.4))
		var fade := 1.0 - t
		draw_rect(Rect2(0.0, y + (CELL - h) * 0.5, w, h),
				Color(1.0, 0.99, 0.9, 0.85 * fade))
		draw_rect(Rect2(-CELL * 0.5 * t, y + CELL * 0.5 - 2.0,
				w + CELL * t, 4.0), Color(1.0, 1.0, 1.0, fade))


## 빠르게 내려온 자국. 지나온 칸에 블록 색 띠 + 가운데 흰 심지가 남는다.
func _draw_trails() -> void:
	for e in trails:
		var t: float = clampf(float(e[3]) / TRAIL_TIME, 0.0, 1.0)
		var col: Color = e[2]
		var fade := (1.0 - t) * col.a
		var swept: int = e[1]
		for c: Vector2i in e[0]:
			var x := float(c.x) * CELL
			var y0 := float(c.y - swept) * CELL
			var h := float(swept) * CELL
			draw_rect(Rect2(x + CELL * 0.16, y0, CELL * 0.68, h),
					Color(col.r, col.g, col.b, 0.18 * fade))
			draw_rect(Rect2(x + CELL * 0.42, y0, CELL * 0.16, h),
					Color(1.0, 0.98, 0.9, 0.4 * fade))


## 착지 예상 자리. 어디에 떨어질지 보이면 조작이 붙는다 — 무한의 계단은 블록이
## 제 갈 길로 떨어져 나가므로(loose) 그리지 않는다.
## 냥이 조준: 조준이 냥이보다 더 나가 있으면 냥이 머리 높이에서 조준 칸까지 ▶ 줄을 긋는다
## (표시만 — 두 모드 같다). 착지 자리 자체는 고스트가 보여 준다.
func _draw_aim_link() -> void:
	if not aim or not block_turn() or aim_off == 0 or player == null:
		return
	var d := signf(float(aim_off))
	var y := player.position.y - Player.SIZE * 0.95
	var x0 := player.position.x + d * Player.SIZE * 0.45
	var x1 := (piece_center_col() + slide_off) * CELL
	if (x1 - x0) * d <= CELL * 0.3:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var step := CELL * 0.45
	var n := int(absf(x1 - x0) / step)
	for i in n + 1:
		var x := x0 + d * step * i
		var a := 0.45 + 0.45 * sin(t * 9.0 - i * 0.9)
		var s := CELL * 0.16
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + d * s, y), Vector2(x - d * s * 0.6, y - s), Vector2(x - d * s * 0.6, y + s),
		]), Color(1.0, 0.93, 0.55, a))


func _draw_ghost() -> void:
	var bt := block_turn()  # 턴 규칙의 블록 차례: 착지 자리를 늘 보여 준다 (낙하 띠는 없다)
	if piece_state == PieceState.LANDED or (mode == Mode.ENDLESS and hover_k() <= 0.0 and not bt):
		return
	var hk := 0.55 if bt else hover_k()
	var p := piece_pos
	var guard := 0
	var warn := drop_pending() or bt
	# 무한의 계단은 블록이 냥이 위 한참에서 내려오므로 우물 높이보다 멀 수 있다
	var reach := rows + 4 if mode != Mode.ENDLESS else rows * 3 + 40
	while guard < reach and not _piece_collides(piece_rot, p + Vector2i(0, 1), false):
		p.y += 1
		guard += 1
	if p == piece_pos:
		return
	var col: Color = Board.COLORS[piece_type]
	var off := Vector2(slide_off * CELL, 0.0)
	if warn:
		# 예고: 떨어질 세로 줄을 경고색으로 — 어디가 위험한지 한눈에.
		var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * (14.0 + 16.0 * hk))
		var cols := {}
		var bottom := {}
		for c: Vector2i in _cells(piece_type, piece_rot, piece_pos):
			cols[c.x] = mini(int(cols.get(c.x, c.y)), c.y)
		for c: Vector2i in _cells(piece_type, piece_rot, p):
			bottom[c.x] = maxi(int(bottom.get(c.x, c.y)), c.y)
		for x: int in cols:
			var y0 := float(int(cols[x]) + 1) * CELL
			var y1 := float(int(bottom.get(x, cols[x])) + 1) * CELL
			# 턴 규칙의 블록 차례에는 띠를 긋지 않는다 (2026-12-03 원더: 내려올 길 표시 제거) —
			# 착지 자리 테두리만 남는다. 냥이 차례의 빨간 낙하 띠도 2026-12-04에 뺐다.
			if bt:
				continue
			draw_rect(Rect2(x * CELL + 3.0, y0, CELL - 6.0, maxf(y1 - y0, 0.0)),
					Color(1.0, 0.33, 0.33, (0.10 + 0.14 * blink) * (0.5 + 0.5 * hk)))
		if not bt:
			col = Color(1.0, 0.33, 0.33).lerp(Color.WHITE, 0.35 * blink)
	for c: Vector2i in _cells(piece_type, piece_rot, p):
		# 고정 우물은 0줄 위(우물 밖)를 그리지 않는다. 무한의 계단은 오를수록 줄 번호가
		# 음수가 되므로 거르면 일정 높이부터 착지 자리가 사라졌다 (2026-12-04 원더 제보).
		if c.y < 0 and mode != Mode.ENDLESS:
			continue
		var r := _cell_rect(c).grow(-CELL * 0.13)
		r.position += off
		draw_rect(r, Color(col.r, col.g, col.b, 0.10 + 0.2 * hk))
		draw_rect(r, Color(col.r, col.g, col.b, 0.5 + 0.4 * hk), false, 3.0 + 2.0 * hk)


## 턴 규칙의 차례 표시. 블록 차례: 블록에 흰 테 + 양옆 ◀ ▶ (남은 시간은 _draw_turn_rim).
## 냥이 차례: 냥이 머리 위 통통 튀는 화살표 (빨간 낙하 띠는 2026-12-04에 뺐다).
## 차례가 바뀐 직후엔 차례인 쪽 옆에 작은 띠("블록 차례"/"냥이 차례")가 잠깐 뜬다.
func _draw_turn() -> void:
	if not playing or fever_on():
		return
	var tt := Time.get_ticks_msec() / 1000.0
	var tag_a := 1.0 - clampf(turn_tag / TURN_TAG_TIME, 0.0, 1.0)
	if block_turn():
		var cells := _cells(piece_type, piece_rot, piece_pos)
		var box := Rect2()
		var first := true
		var off := Vector2(slide_off * CELL, rise_off * CELL)
		var glow := 0.55 + 0.35 * sin(tt * 7.0)
		var lim := turn_time()
		var left := clampf(1.0 - track_timer / lim, 0.0, 1.0) if lim > 0.0 else 1.0
		var heat := clampf((0.5 - left) * 2.0, 0.0, 1.0)  # 제한 시간이 절반 아래면 빨개진다
		var edge := Color.WHITE.lerp(Color(1.0, 0.36, 0.33), heat * heat)
		for c: Vector2i in cells:
			var r := _cell_rect(c)
			r.position += off
			box = r if first else box.merge(r)
			first = false
			if mode == Mode.ENDLESS or c.y >= 0:
				draw_rect(r.grow(-1.0), Color(edge, maxf(glow, heat)), false, 4.0 + 2.0 * heat)
		var mid := box.get_center()
		var nudge := 6.0 * sin(tt * 6.0)
		for d: int in [-1, 1]:
			var x := (box.position.x - CELL * 0.45 + nudge * -1.0) if d == -1 else (box.end.x + CELL * 0.45 + nudge)
			if (d == -1 and box.position.x <= 1.0) or (d == 1 and box.end.x >= COLS * CELL - 1.0):
				continue
			var a := Vector2(x, mid.y)
			var tri := PackedVector2Array([a + Vector2(CELL * 0.22 * d, 0.0),
					a + Vector2(-CELL * 0.14 * d, -CELL * 0.22), a + Vector2(-CELL * 0.14 * d, CELL * 0.22)])
			draw_colored_polygon(tri, Color(1.0, 1.0, 1.0, 0.85))
		# 남은 시간은 두 모드 모두 테두리 게이지(_draw_turn_rim)가 맡는다 — 블록 아래 작은 고리는
		# 무한에만 남아 있던 옛 표시라 2026-12-07에 뺐다.
		if tag_a > 0.0:
			_turn_tag_pill(tr("TURN_BLOCK"), Vector2(mid.x, box.end.y + CELL * 1.5), tag_a)
		return
	# 냥이 차례 — 떨어지는 블록 아래의 빨간 낙하 띠는 뺐다 (2026-12-04 원더).
	if player and player.alive:
		var head := player.position + Vector2(0.0, -Player.SIZE * 0.5 - CELL * 0.55
				- 8.0 * absf(sin(tt * 5.0)))
		var s := CELL * 0.22
		var arrow := PackedVector2Array([head + Vector2(0.0, s), head + Vector2(-s, -s * 0.4),
				head + Vector2(s, -s * 0.4)])
		draw_colored_polygon(arrow, Color("ffd54a"))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), UiKit.INK, 3.0, true)
		if tag_a > 0.0:
			_turn_tag_pill(tr("TURN_CAT"), head + Vector2(0.0, -CELL * 0.55), tag_a)


## 블록 차례 남은 시간 = 우물 테두리 게이지 (2026-12-06 원더: "타이머가 눈에 안 들어온다",
## 2026-12-07 무한의 계단에도 같게). 위 가운데에서 양쪽으로 테를 따라 돌아 아래 가운데에서 만나고,
## 시간이 줄면 아래에서부터 위 가운데로 줄어든다. 노랑 → 절반 아래 빨강 → 1/4 아래 깜빡임.
## 마지막 TURN_COUNT_SHOW초는 우물 가운데(center)에 큰 숫자를 옅게 띄운다.
## g = 게이지가 도는 테(보드 좌표), width = 선 굵기. 닫힌 우물은 우물 틀, 무한은 화면에 보이는 우물.
const TURN_COUNT_SHOW := 3.0
func _draw_turn_rim(g: Rect2, width: float, center: Vector2) -> void:
	var lim := turn_time()
	if lim <= 0.0:
		return
	var left := clampf(1.0 - track_timer / lim, 0.0, 1.0)
	var top_mid := Vector2(g.get_center().x, g.position.y)
	var bot_mid := Vector2(top_mid.x, g.end.y)
	var half := g.size.x * 0.5 + g.size.y + g.size.x * 0.5  # 위 가운데 → 아래 가운데 (한쪽)
	var run := half * left
	var tt := Time.get_ticks_msec() / 1000.0
	var col := Color("ffb81f")
	if left < 0.5:
		col = col.lerp(Color(1.0, 0.33, 0.3), clampf((0.5 - left) * 4.0, 0.0, 1.0))
	if left < 0.25:
		col = col.lerp(Color.WHITE, 0.45 * (0.5 + 0.5 * sin(tt * 18.0)))
	for d: int in [-1, 1]:
		var sx := g.position.x if d < 0 else g.end.x
		var pts := PackedVector2Array([top_mid, Vector2(sx, g.position.y), Vector2(sx, g.end.y), bot_mid])
		var out := PackedVector2Array([pts[0]])
		var rest := run
		for i in range(1, pts.size()):
			var seg := pts[i - 1].distance_to(pts[i])
			if rest >= seg:
				out.append(pts[i])
				rest -= seg
			else:
				out.append(pts[i - 1].move_toward(pts[i], rest))
				break
		if out.size() >= 2 and run > 0.5:
			draw_polyline(out, col, width, true)
	var sec := lim - track_timer
	if sec > 0.0 and sec <= TURN_COUNT_SHOW:
		var n := int(ceilf(sec))
		var f := sec - floorf(sec)  # 1 → 0: 숫자마다 크게 떴다 줄어든다
		var fs := int(CELL * 3.2)
		var c := center
		draw_set_transform(c, 0.0, Vector2.ONE * (0.85 + 0.3 * f))
		UiKit.text(self, str(n), Vector2(0.0, fs * 0.36), fs, Color(1.0, 0.36, 0.33, 0.28 + 0.25 * f), true, 1)
		draw_set_transform(Vector2.ZERO)


func _turn_tag_pill(text: String, at: Vector2, a: float) -> void:
	var fs := int(CELL * 0.42)
	var w := UiKit.text_width(text, fs, true) + CELL * 0.5
	var h := CELL * 0.66
	var r := Rect2(at - Vector2(w / 2.0, h / 2.0), Vector2(w, h))
	r.position.x = clampf(r.position.x, 2.0, COLS * CELL - w - 2.0)
	UiKit.round_rect(self, r.grow(3.0), Color(UiKit.INK, 0.9 * a), int(h / 2.0) + 3)
	UiKit.round_rect(self, r, Color(1, 1, 1, 0.95 * a), int(h / 2.0))
	UiKit.text(self, text, Vector2(r.get_center().x, r.position.y + h * 0.72), fs,
			Color(UiKit.INK, a), true, 1)


func _draw_dust() -> void:
	# 2026-12-19: 반투명 동그라미 → 잉크 테 먼지 뭉게 시트(fx_puff 6칸, 먼지 색으로 물들임)
	for d in dust:
		var t: float = clampf(float(d[2]) / float(d[3]), 0.0, 1.0)
		var col: Color = d[5]
		var sz := float(d[4]) * 6.0
		var at: Vector2 = d[0]
		if not Fx.draw(self, "fx_puff", t, Rect2(at - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col):
			draw_circle(at, float(d[4]) * (0.6 + 1.6 * t), Color(col.r, col.g, col.b, 0.45 * (1.0 - t)))


func _draw_shards() -> void:
	# 2026-12-19: 납작한 마름모 → 잉크 테 블록 조각 시트(fx_shard 4자세, 도는 만큼 자세를 바꾼다, 블록 색)
	var tex := Fx.tex("fx_shard")
	for sh in shards:
		var t: float = clampf(float(sh[2]) / SHARD_TIME, 0.0, 1.0)
		if tex != null:
			var s2: float = float(sh[4]) * 2.6 * (1.0 - 0.35 * t)
			var c2: Color = sh[3]
			c2.a = clampf((1.0 - t) / 0.3, 0.0, 1.0)  # 마지막 3할(= 마지막 두 칸 몫)에서만 옅어진다
			var pose := int(floorf(fposmod(float(sh[5]), PI * 0.5) / (PI * 0.5) * 4.0)) % 4
			var p2: Vector2 = sh[0]
			Fx.draw_frame(self, "fx_shard", pose, Rect2(p2 - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), c2)
			continue
		var sz: float = float(sh[4]) * (1.0 - 0.6 * t)
		var col: Color = sh[3]
		col.a = 1.0 - t
		var u := Vector2(cos(sh[5]), sin(sh[5])) * sz
		var v := Vector2(-u.y, u.x)
		var at: Vector2 = sh[0]
		draw_colored_polygon(PackedVector2Array([at + u, at + v, at - u, at - v]), col)


## 착지 충격 링 — 바닥에 납작하게 퍼진다(빛은 위에서 온다는 규칙과 같은 방향).
func _draw_hit_art(_at: Vector2, _progress: float, _art: int) -> void:
	pass


func _draw_rings() -> void:
	for e in sparks:  # 타격 별 (fx_spark 5칸)
		if e.size() > 4:
			_draw_hit_art(e[0], float(e[1]) / BREAK_FX_TIME, e[4])
			continue
		var k: float = clampf(float(e[1]) / SPARK_TIME, 0.0, 1.0)
		var ss: float = e[2]
		var sp: Vector2 = e[0]
		Fx.draw(self, "fx_spark", k, Rect2(sp - Vector2(ss, ss) * 0.5, Vector2(ss, ss)), e[3])
	for e in rings:
		var t: float = clampf(float(e[1]) / RING_TIME, 0.0, 1.0)
		# 2026-12-19: 코드 선 고리 → 잉크 테 납작 고리 시트(fx_ring 6칸, 블록 색을 섞은 흰빛)
		var rw: float = float(e[2]) * 2.9
		var rc: Color = e[3]
		rc.a = 1.0
		if Fx.draw(self, "fx_ring", t, Rect2((e[0] as Vector2) - Vector2(rw * 0.5, rw * 0.1875), Vector2(rw, rw * 0.375)), rc):
			continue
		var col: Color = e[3]
		col.a = 0.7 * (1.0 - t)
		var rr: float = float(e[2]) * (0.35 + 1.3 * ease(t, 0.3))
		var pts := PackedVector2Array()
		for i in range(25):
			var ang := TAU * i / 24.0
			pts.append((e[0] as Vector2) + Vector2(cos(ang) * rr, sin(ang) * rr * 0.34))
		draw_polyline(pts, col, maxf(2.0, 7.0 * (1.0 - t)))


## 멀티 라인/콤보 배너 — 지운 줄 자리에서 크게 튀어 올라 사라진다.
func _draw_banner(w: float, top: float) -> void:
	_draw_floor_pop(w, top)
	if banner_age >= BANNER_TIME or (banner_key == "" and combo < 2):
		return
	var t := banner_age / BANNER_TIME
	var pop := 1.0 + 0.45 * (1.0 - ease(minf(t * 4.5, 1.0), 0.25))
	var fade := 1.0 - ease(t, 3.0)
	var font := ThemeDB.fallback_font
	var y := clampf(banner_y - 44.0 * t, top + CELL * 1.4, rows * CELL - CELL)
	if banner_key != "":
		var text := tr(banner_key)
		var fs := int(70 * pop)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2((w - tw) * 0.5, y)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10,
				Color(0.17, 0.16, 0.20, fade))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1.0, 0.94, 0.62, fade))
	if combo >= 2:
		var ctext := tr("FX_COMBO").format({"n": combo})
		var cw := font.get_string_size(ctext, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var cat := Vector2((w - cw) * 0.5, y + (56.0 if banner_key != "" else 0.0))
		draw_string_outline(font, cat, ctext, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 8,
				Color(0.17, 0.16, 0.20, fade))
		draw_string(font, cat, ctext, HORIZONTAL_ALIGNMENT_LEFT, -1, 40,
				Color(0.62, 0.92, 1.0, fade))


## "+N층" — 줄을 지워 오른 층수가 지운 줄 자리 위로 떠오른다 (clear_floors).
func _draw_floor_pop(w: float, top: float) -> void:
	if floor_pop_n <= 0 or floor_pop_age >= BANNER_TIME:
		return
	var t := floor_pop_age / BANNER_TIME
	var pop := 1.0 + 0.5 * (1.0 - ease(minf(t * 4.5, 1.0), 0.25))
	var fade := 1.0 - ease(t, 3.0)
	var font := UiKit.font_extra()
	var y := clampf(banner_y - 70.0 - 60.0 * t, top + CELL * 1.2, rows * CELL - CELL)
	var text := tr("FX_FLOOR_UP").format({"n": floor_pop_n})
	var fs := int(60 * pop)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2((w - tw) * 0.5, y)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12,
			Color(0.17, 0.11, 0.09, fade))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.62, 1.0, 0.55, fade))


## 블록 한 칸이 부서졌다: 파편 + 먼지 + 짧은 흔들림.
func _break_fx_at(c: Vector2i, col: Color, art := HitArt.BLOCK) -> void:
	_break_particles(_cell_rect(c).get_center(), col, art)
	_break_feedback(art)


func _break_particles(at: Vector2, col: Color, art := HitArt.BLOCK) -> void:
	_spawn_shards(at, col, 6, 1.0, art)
	_spawn_dust(at, 4, 0.7)


# A hazard uses the headbutt artwork, without player score, vibration or a pause per cell.
func fire_break_fx(c: Vector2i, kind: String) -> void:
	_break_particles(_cell_rect(c).get_center(), _cell_color(kind))
	break_fx.append([c, 0.0, HitArt.BLOCK])


func burn_moving_cell(c: Vector2i) -> bool:
	for i in loose.size():
		var piece: Dictionary = loose[i]
		var k := _cells(piece.t, piece.r, piece.p).find(c)
		if k < 0 or (int(piece.get("x", 0)) & (1 << k)) != 0:
			continue
		fire_break_fx(c, piece.t)
		if int(piece.get("o", -1)) == k:
			_bank_ore(c, ORE_VALUE)
			piece.o = -1
		piece.x = int(piece.get("x", 0)) | (1 << k)
		if _loose_cells(piece).is_empty():
			loose.remove_at(i)
		return true
	return false


func _break_feedback(art: int) -> void:
	shake(6.0)
	_freeze(2.0 / 60.0)  # 타격 = 2프레임 멈춤 + 작은 흔들림 (2026-12-19)
	if art != HitArt.WEAPON:
		GameState.haptic(0.35, 0.05)


func _paint_break(r: Rect2, t: float) -> void:
	paint_lock(self, r, t, DEFAULT_LOCK, false)
	draw_rect(r.grow(-CELL * 0.5 * (1.0 - t*t)), Color(1,1,0.83,0.4*t))


func _crack_pose(c: Vector2i) -> void:
	var f := clampf(float(crack_age[c])/0.22,0,1)
	var kick := sin(f*TAU) * (1.0-f) * (1.0-f)
	var center := _cell_rect(c).get_center()
	var scale_xy := Vector2.ONE
	var angle := 0.0
	if crack_style == 2 or crack_style == DEFAULT_CRACK:
		scale_xy += Vector2(0.07,-0.14)*kick
	elif crack_style == 3:
		angle = kick * 0.14
	var offset := Vector2.UP * kick * (3.0 if crack_style == 1 else 6.0)
	draw_set_transform(center + offset - (center*scale_xy).rotated(angle),angle,scale_xy)


func _crack_stroke(path: PackedVector2Array, progress: float, width: float) -> void:
	var line := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var k := clampf(progress*(path.size()-1)-(i-1),0,1)
		if k <= 0:
			break
		line.append(path[i-1].lerp(path[i],k))
	if line.size() < 2:
		return
	for layer in 2:
		var tint := Color("fff4d2") if layer == 1 else Color("161839")
		var stroke := width*0.42 if layer == 1 else width
		draw_polyline(line,tint,stroke,true)
		for pt in line:
			draw_circle(pt,stroke/2,tint,true,-1,true)


func _draw_crack(c: Vector2i) -> void:
	if crack_style != 0:
		var origin := Vector2(c)*CELL
		var age := float(crack_age.get(c,1.0))
		var f := clampf((age+0.016)/0.10,0,1)
		var burst := clampf(1.0-age/0.20,0,1)
		if crack_style == DEFAULT_CRACK:
			var cut := (1.0-f)*0.88+0.055
			var rect := _cell_rect(c)
			rect.position.y += CELL*cut
			rect.size.y = CELL*(1.0-cut)
			var tex_size := CRACK_B.get_size()
			draw_texture_rect_region(CRACK_B, rect, Rect2(0,tex_size.y*cut,tex_size.x,tex_size.y*(1.0-cut)))
		else:
			var path := PackedVector2Array([Vector2(31,56),Vector2(38,38),Vector2(25,30),Vector2(36,10)])
			if crack_style == 2:
				path = PackedVector2Array([Vector2(29,56),Vector2(36,39),Vector2(23,34),Vector2(38,10)])
			elif crack_style == 3:
				path = PackedVector2Array([Vector2(31,56),Vector2(26,43),Vector2(34,32),Vector2(21,12)])
			var shift := Transform2D(0.0,origin)
			_crack_stroke(shift*path,f,5.5 if crack_style == 1 else 7.0)
			if crack_style >= 2:
				_crack_stroke(shift*PackedVector2Array([path[2],Vector2(44,29),Vector2(52,19)]),f*2-1,5.0)
			if crack_style == 3:
				_crack_stroke(shift*PackedVector2Array([path[1],Vector2(12,38)]),f*2-1,5.0)
		if burst > 0:
			paint_lock(self,_cell_rect(c),burst*0.68,DEFAULT_LOCK,false)
			if crack_style >= 2:
				for side in [-1,1]:
					var at := origin + Vector2(32+side*(46-12*burst),45)
					for j in (3 if crack_style == 3 else 2):
						var ray := Vector2(side,0).rotated(side*(j-0.6)*0.8)
						draw_line(at+ray*3,at+ray*(3+10*burst),Color(1,0.92,0.58,burst),4,true)
		return
	var p := Vector2(c) * CELL
	var col := Color(1.0, 0.96, 0.84, 0.65)
	draw_polyline(PackedVector2Array([
		p + Vector2(14, 8), p + Vector2(30, 26), p + Vector2(22, 40), p + Vector2(38, 56),
	]), col, 2.5)
	draw_polyline(PackedVector2Array([
		p + Vector2(48, 12), p + Vector2(36, 30), p + Vector2(50, 44),
	]), col, 2.0)


## 지금 떨어지는 블록의 한가운데 (보드 로컬 좌표) — HUD 연출이 과녁으로 쓴다.
func piece_center() -> Vector2:
	if piece_type == "":
		return Vector2(COLS * CELL * 0.5, 0.0)
	var cells := _cells(piece_type, piece_rot, piece_pos)
	var mid := Vector2.ZERO
	for c: Vector2i in cells:
		mid += _cell_rect(c).get_center()
	return mid / float(maxi(cells.size(), 1))


## 격자 칸 종류의 색. 일곱 블록 말고도 대전의 방해 줄(`GARBAGE`)이 격자에 들어간다.
func _cell_color(t: String) -> Color:
	return Board.COLORS.get(t, GARBAGE_COLOR)


func _draw_cell(c: Vector2i, color: Color, kind: String) -> void:
	_draw_block(Vector2(c) * CELL, color, kind)


## 피버 암반: 지워지지도 부서지지도 않는 바닥. 회청색 돌 + 금 리벳으로 "다른
## 종류의 블록"임을 한눈에 말한다 — 부딪혀 보고 나서야 아는 건 늦다.
func _draw_bedrock(c: Vector2i) -> void:
	var p := Vector2(c) * CELL
	var rock := UiKit.tex("art_bedrock.png") if UiKit.jelly_on() else null
	if rock != null:  # 그림 암반 (힉스필드, 2026-12-06)
		draw_texture_rect(rock, Rect2(p, Vector2(CELL, CELL)), false)
		return
	_draw_block(p, Color(0.33, 0.33, 0.40))
	var ink := Color(0.17, 0.16, 0.20)
	draw_rect(Rect2(p + Vector2.ONE, Vector2(CELL - 2.0, CELL - 2.0)), ink, false, 3.0)
	# 벽돌 줄눈 한 줄 + 네 귀퉁이 리벳
	draw_line(p + Vector2(4.0, CELL * 0.5), p + Vector2(CELL - 4.0, CELL * 0.5), ink, 2.0)
	draw_line(p + Vector2(CELL * 0.5, 4.0), p + Vector2(CELL * 0.5, CELL * 0.5), ink, 2.0)
	for dx in [10.0, CELL - 10.0]:
		for dy in [10.0, CELL - 10.0]:
			draw_circle(p + Vector2(dx, dy), 3.2, Color(0.95, 0.80, 0.35))
			draw_circle(p + Vector2(dx, dy), 3.2, ink, false, 1.2)


## 블록 한 칸 (피그마 block 컴포넌트): 둥근 모서리 + 진한 외곽선 + 윗면 하이라이트.
func _draw_block(p: Vector2, color: Color, _kind: String = "") -> void:
	paint_block(self, p, CELL, color)


## 블록 한 칸을 아무 캔버스에나 크기 cell 로 그린다 — 내 우물과 대전 상대 미니 판이 같은 모양을 쓴다
## (2026-12-05 원더 "다른 유저 블록은 디자인이 달라 같게"). 모양 값은 CELL 기준이고 cell 에 비례해 준다.
## 스타일박스는 색·크기마다 한 번만 만든다(미니 판은 매 프레임 수백 칸을 그린다).
static var _block_boxes := {}

static func paint_block(ci: CanvasItem, p: Vector2, cell: float, color: Color) -> void:
	var k := cell / CELL
	# 모바일: 힉스필드로 만든 흰 장난감 블록 칸(art_block.png)을 블록 색으로 물들여 그린다
	# (2026-12-06 원더 "코드로 그린 것은 아트로"). 그림이 없거나 PC 면 아래 도형 블록.
	if UiKit.art_block(ci, Rect2(p + Vector2(1.0, 1.0) * k, Vector2(cell - 2.0 * k, cell - 2.0 * k)), color):
		return
	color.a = snappedf(color.a, 0.04)
	var key := "%s|%.3f" % [color.to_html(true), k]
	var pair: Array = _block_boxes.get(key, [])
	if pair.is_empty():
		if _block_boxes.size() > 512:
			_block_boxes.clear()
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(maxi(1, int(cell * 0.2)))
		sb.set_border_width_all(maxi(1, roundi(3.0 * k)))
		var edge := color.darkened(0.45)
		edge.a = color.a
		sb.border_color = edge
		sb.anti_aliasing = true
		# Light always comes from above: bright top face.
		var hi := StyleBoxFlat.new()
		hi.bg_color = Color(1.0, 1.0, 1.0, 0.4 * color.a)
		hi.set_corner_radius_all(maxi(1, int(cell * 0.12)))
		pair = [sb, hi]
		_block_boxes[key] = pair
	ci.draw_style_box(pair[0], Rect2(p + Vector2(2.0, 2.0) * k, Vector2(cell - 4.0 * k, cell - 4.0 * k)))
	ci.draw_style_box(pair[1], Rect2(p + Vector2(9.0, 7.0) * k, Vector2(cell - 18.0 * k, cell * 0.18)))


# --- 냥이 무기 (2026-12-09 원더, docs/systems/weapons.md) ---------------------
# 무기 스킬은 냥이가 바라보는 쪽으로 쏘거나 휘두른다. 맞은 블록은 한 번에 부서진다(금 간 단계 없음).
# 암반·폭탄은 부수지 못하고 발사체를 막는다. 떨어지는 블록(loose)에 맞으면 그 블록이 통째로 부서진다.
# 쿨타임은 냥이가 움직일 수 있을 때만 흐른다(턴 규칙 블록 차례·일시정지·임팩트 프레임엔 멎는다).


## 지금 스킬을 쓰는 냥이가 이 기기의 내 냥이인가 — 장비 기합 목소리용. 협동 판은 AI·다른 유저 냥이를 바꿔 끼워 쏘므로 덮어쓴다.
func voice_mine() -> bool:
	return true


## 지금 쓸 수 있는가 (버튼 표시용).
func weapon_ready() -> bool:
	return weapon_id != "" and weapon_cd <= 0.0


## 쿨타임 남은 몫 0~1 (0 = 준비됨).
func weapon_cd_frac() -> float:
	var full := Weapons.cooldown(weapon_id, weapon_lv)
	if weapon_cd > full:  # 판 시작 쿨타임이 더 길다 (째깍 폭탄 16초)
		full = Weapons.start_cooldown(weapon_id, weapon_lv)
	return clampf(weapon_cd / maxf(full, 0.01), 0.0, 1.0)


func _weapon_frozen() -> bool:
	return block_turn() and not aim


func _weapon_step(delta: float) -> void:
	if weapon_id == "" or player == null:
		return
	if not _weapon_frozen():
		weapon_cd = maxf(weapon_cd - delta, 0.0)
		if weapon_chain > 0:
			weapon_chain_t -= delta
			if weapon_chain_t <= 0.0:
				weapon_chain = 0
				weapon_cd = Weapons.cooldown(weapon_id, weapon_lv)  # 이어 쓰지 않았다 — 이제 쿨타임
	if not _weapon_frozen():
		_weapon_shots_step(delta)
	if not weapon_hits.is_empty():
		var due: Array = []
		for h: Array in weapon_hits:
			h[0] = float(h[0]) - delta
			if float(h[0]) <= 0.0:
				due.append(h)
		for h: Array in due:
			weapon_hits.erase(h)
			_weapon_land(h[1])
		if weapon_hits.is_empty() and _wpn_dirty:
			_wpn_dirty = false
			if mode == Mode.ENDLESS:
				_settle_grid()  # 무한: 블록을 깰 때와 같은 규칙 — 뜬 덩어리가 내려앉는다
	if player.alive and not _weapon_frozen() and Input.is_action_just_pressed("skill"):
		if not weapon_fire(int(signf(player._axis()))):
			Sfx.play("error")  # 쿨타임 중 — 버튼의 남은 초가 같이 보인다


## 스킬을 쓴다. 쿨타임 중이거나 무기가 없으면(갈고리·드릴은 걸 곳·뚫을 것이 없어도) 거짓.
## side = 누르고 있는 ◀▶ (-1/0/1) — 드릴이 옆으로 뚫을지 아래로 뚫을지.
func weapon_fire(side := 0) -> bool:
	if weapon_id == "" or weapon_cd > 0.0 or not playing or player == null or not player.alive:
		return false
	var o := player.position
	var f := float(player.facing) if player.facing != 0 else 1.0
	var lv := maxi(weapon_lv, 1)
	var first_fx := wfx.size()
	match weapon_id:
		"claw":
			_weapon_burst(o, Weapons.stat("claw", "shots", lv), Weapons.stat("claw", "range", lv) * CELL)
			shake(3.0)
		"yarn":
			var n := maxi(Weapons.stat("yarn", "rays", lv), 1)
			var spread := float(Weapons.stat("yarn", "spread", lv))
			var movers := _weapon_movers()
			var cells := _shot_cells()
			var reach := Weapons.stat("yarn", "range", lv) * CELL
			for k in n:
				var ang := deg_to_rad((float(k) / float(maxi(n - 1, 1)) - 0.5) * spread)
				_weapon_ray(o, Vector2(sin(ang), -cos(ang)), reach, 1, 1, movers, cells)
			_shot_sound("puff", 1.2)
			shake(3.0)
		"paw":
			_weapon_paw(o, f, lv)
			_shot_sound("impact", 1.1)
			shake(5.0)
		"hook":
			if not _weapon_hook(o, f, lv):
				return false
			_shot_sound("jump", 1.3)
		"drill":
			if not _weapon_drill(o, side, lv):
				return false
			_shot_sound("dash", 0.7)
			shake(3.0)
		"nade":
			_weapon_nade(o, f, lv)
			_shot_sound("jump", 0.8)
		"spring":
			_weapon_spring(o, lv)
			_shot_sound("jump", 0.75)
			shake(2.0)
		"gust":
			if not _weapon_gust(o, side, lv):
				return false
			_shot_sound("shove", 1.15)
			shake(4.0)
		"bomb":
			_weapon_plant(o, lv)
			_shot_sound("fuse", 0.9)
			shake(2.0)
	# Keep ownership out of the four-field replay payload, including every pellet.
	if weapon_id != "bomb":
		for i in range(first_fx, wfx.size()):
			_gear_fx_levels.append([wfx[i], lv, player])
	player.gear_pose.start(weapon_id, lv, side, f, wfx.back() if not wfx.is_empty() else [])
	weapon_uses += 1
	if voice_mine():
		Voice.say(GameState.selected_cat, "skill", 0, true)  # 내 냥이 장비 기합 — 두 줄을 번갈아 (voice.md 3절)
	if Weapons.chains(weapon_id):
		if weapon_chain > 0:
			weapon_chain -= 1  # 이어 쓴 몫
		else:
			weapon_chain = Weapons.stat(weapon_id, "charges", lv) - 1
		if weapon_chain > 0:
			weapon_chain_t = Weapons.HOOK_CHAIN  # 쿨타임 없이 한 번 더
		else:
			weapon_cd = Weapons.cooldown(weapon_id, lv)
	else:
		weapon_cd = Weapons.cooldown(weapon_id, lv)  # 째깍 폭탄은 단계마다 16 · 14 · 12 · 10초
	_shot_pulse()
	queue_redraw()
	return true


## 격자에 박히지 않은 채 떨어지는 것들 중 장비가 맞힐 수 있는 것 — [[자리(px), 맞은 것], ...].
## 떨어지는 폭탄(예고 중은 빼고). 대전·서바이벌 판이 방해 막대 칸을 더한다. 떨어지는 블록(loose)은 따로 본다.
func _weapon_movers() -> Array:
	var out: Array = []
	for e: Array in bomb_drops:
		if float(e[2]) <= 0.0:
			out.append([Rect2(float(e[0]) * CELL, float(e[1]), CELL, CELL), {"bomb": e}])
	for e: Array in plants:  # 째깍 폭탄도 맞는다 — 빔·산탄·펀치·드릴에 맞으면 곧바로 터진다 (2026-12-28 원더 "광선 발사체에 맞으면")
		out.append([_cell_rect(e[0]), {"plant": e}])
	return out


## 직선 하나를 따라가며 맞는 것을 고른다 — [[거리, 칸 또는 떨어지는 것], ...] 와 멈춘 거리.
## 모든 블록이 맞는다(폭탄·가시·방해 블록 포함 — 2026-12-13 원더). 암반·벽·바닥에서만 멈춘다.
func _shot_cells() -> Dictionary:
	var result := {}
	for e: Dictionary in loose:
		var all := _cells(e.t, e.r, e.p)
		var gone := int(e.get("x", 0))
		for i in all.size():
			if not (gone & (1 << i)) and not result.has(all[i]):
				result[all[i]] = [e, i]
	return result


func _weapon_trace(o: Vector2, dir: Vector2, reach: float, want: int, fan_movers: Variant = null, fan_cells: Variant = null) -> Array:
	dir = dir.normalized()
	var step := CELL * 0.2
	var d := Player.SIZE * 0.45
	var hits: Array = []
	var seen := {}
	var movers: Array = _weapon_movers() if fan_movers == null else fan_movers.duplicate()
	var shot_cells: Dictionary = _shot_cells() if fan_cells == null else fan_cells
	var stop := reach + Player.SIZE * 0.45
	# 앞 발이 이미 노리고 날아가는 칸은 건너뛴다 — 연사의 다음 발은 그다음 칸을 맞힌다 (2026-12-15)
	var held_cells := {}
	var held_loose: Array = []
	for w: Array in weapon_hits:
		if w[1] is Vector2i:
			held_cells[w[1]] = true
		elif w[1] is Dictionary and (w[1] as Dictionary).has("lp"):
			held_loose.append(w[1])
	# QA31: a mover can only contain p if its rect overlaps p's cell. The set is a superset, so
	# every candidate still passes the exact has_point test below (same hits, order and distance).
	var mover_cells := {}
	for m: Array in movers:
		var r: Rect2 = m[0]
		for cy in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
			for cx in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
				mover_cells[Vector2i(cx, cy)] = true
	var last_c := Vector2i(-1073741824, 0)
	var limit := reach + Player.SIZE * 0.45
	var width := COLS * CELL
	var depth := rows * CELL
	while d <= limit:
		var p := o + dir * d
		if p.x < 0.0 or p.x >= width or p.y >= depth:
			stop = d
			break
		var c := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
		# Repeat samples inside an already seen cell, or inside an empty cell no mover touches, change nothing.
		if c == last_c and (seen.has(c) or not mover_cells.has(c)):
			d += step
			continue
		last_c = c
		var target: Variant = null
		if grid.has(c) and not seen.has(c):
			seen[c] = true
			if anchor.has(c):
				stop = d
				break  # 암반은 막는다
			if not held_cells.has(c):
				target = c
		elif not grid.has(c) and not seen.has(c):
			if shot_cells.has(c):
				var entry: Array = shot_cells[c]
				var e: Dictionary = entry[0]
				var k: int = entry[1]
				seen[c] = true
				if not held_loose.any(func(h: Dictionary) -> bool: return is_same(h.lp, e) and int(h.i) == k):
					target = {"lp": e, "i": k}
			if target == null and mover_cells.has(c):
				for i in range(movers.size() - 1, -1, -1):
					if (movers[i][0] as Rect2).has_point(p):
						target = movers[i][1]
						movers.remove_at(i)  # 하나는 한 번만 맞는다
						break
		if target != null:
			hits.append([d, target])
			if hits.size() >= want:
				stop = d
				break
		d += step
	return [hits, stop]


## 부채꼴 한 발: 블록 pierce 개까지.
func _weapon_ray(o: Vector2, dir: Vector2, reach: float, pierce: int, code: int, fan_movers: Variant = null, fan_cells: Variant = null) -> void:
	dir = dir.normalized()
	var tr: Array = _weapon_trace(o, dir, reach, pierce, fan_movers, fan_cells)
	for h: Array in tr[0]:
		weapon_hits.append([float(h[0]) / Weapons.SHOT_SPEED, h[1]])
	wfx.append([code, o + dir * Player.SIZE * 0.45, o + dir * float(tr[1]), 0.0])


## 직선(총기): 냥이 위로 shots 발을 SHOT_GAP 텀을 두고 한 발씩 쏜다 (2026-12-15 원더 "단계별 발 수대로,
## 연속이 아닌 짧은 텀을 두고 연사"). 첫 발은 지금, 나머지는 weapon_shots 에 줄을 서 그때 냥이 자리에서 나간다.
## 한 발에 블록 1칸 — 앞 발이 노리는 칸은 건너뛰어 다음 발은 그다음 칸을 맞힌다.
func _weapon_burst(o: Vector2, shots: int, reach: float) -> void:
	_weapon_shot(o, reach)
	for k in range(1, shots):
		weapon_shots.append([float(k) * Weapons.SHOT_GAP, reach, player])


## 빔 한 발 — 위로 곧게, 블록 1칸.
func _weapon_shot(o: Vector2, reach: float) -> void:
	var up := Vector2(0.0, -1.0)
	var tr: Array = _weapon_trace(o, up, reach, 1)
	var hits: Array = tr[0]
	var d := float(tr[1])
	if not hits.is_empty():
		d = float(hits[0][0])
		weapon_hits.append([d / Weapons.SHOT_SPEED, hits[0][1]])
	wfx.append([0, o + up * Player.SIZE * 0.45, o + up * d, 0.0])
	_shot_sound("dash", 1.35 + randf() * 0.1)


## 줄 선 빔 발을 때가 되면 쏜 냥이 자리에서 쏜다 (쓰러졌거나 판이 끝났으면 버린다).
func _weapon_shots_step(delta: float) -> void:
	if weapon_shots.is_empty():
		return
	var due: Array = []
	for s: Array in weapon_shots:
		s[0] = float(s[0]) - delta
		if float(s[0]) <= 0.0:
			due.append(s)
	for s: Array in due:
		weapon_shots.erase(s)
		var cat: Player = s[2]
		if not is_instance_valid(cat) or not cat.alive or not playing:
			continue
		var keep := player
		player = cat
		_weapon_shot(cat.position, float(s[1]))
		_gear_fx_levels.append([wfx.back(), cat._held_lv(), cat])
		player = keep
		shake(2.0)


## 떨어지는 블록 e 에서 칸 c 를 차지한 모양 칸 번호 (없으면 -1, 부서진 칸 제외).
func _loose_index_at(e: Dictionary, c: Vector2i) -> int:
	var all := _cells(e.t, e.r, e.p)
	var gone := int(e.get("x", 0))
	for i in all.size():
		if all[i] == c and gone & (1 << i) == 0:
			return i
	return -1


## 근접: 바라보는 쪽에서 PAW_TILT 위를 가운데로 한 짧은 부채꼴 안을 모두.
func _weapon_paw(o: Vector2, f: float, lv: int) -> void:
	var r := Weapons.stat("paw", "reach", lv) / 10.0 * CELL
	var arc := deg_to_rad(float(Weapons.stat("paw", "arc", lv)))
	var t := deg_to_rad(Weapons.PAW_TILT)
	var mid := Vector2(f * cos(t), -sin(t))
	var hit_at := func(at: Vector2) -> bool:
		var v := at - o
		if v.length() > r or v.length() < CELL * 0.3:
			return false
		return absf(mid.angle_to(v)) <= arc * 0.5 + 0.05
	for c: Vector2i in grid.keys():
		if not anchor.has(c) and hit_at.call(_cell_rect(c).get_center()):
			weapon_hits.append([PAW_WINDUP, c])
	for m: Array in _weapon_movers():
		if hit_at.call((m[0] as Rect2).get_center()):
			weapon_hits.append([PAW_WINDUP, m[1]])
	for e: Dictionary in loose:
		for c: Vector2i in _loose_cells(e):
			if hit_at.call(_cell_rect(c).get_center()):
				weapon_hits.append([PAW_WINDUP, {"lp": e, "i": _loose_index_at(e, c)}])  # 맞은 칸만
	wfx.append([2, o, Vector2(f * r, rad_to_deg(arc)), 0.0])  # 끝점 자리에 [방향 × 반지름, 각도(도)]


## 갈고리: 바라보는 쪽 위로 줄을 쏘아 블록·벽에 걸리면 냥이를 그쪽으로 끌어당긴다.
## 걸린 블록이 옆에 있고 그 위에 설 자리가 있으면 그 위로, 아니면 걸린 곳 바로 앞에 매달린다.
## 판 양옆 벽에 걸면 그 높이의 벽에 붙는다(높이가 같아도 옆으로 한 칸 넘게 가면 쓴다). 벽에 붙어 있을 때는
## 붙은 벽 위쪽도 함께 잰다 (2026-12-14 원더 "갈고리 좀 더 멀리까지, 벽에도 사용").
func _weapon_hook(o: Vector2, f: float, lv: int) -> bool:
	var reach := Weapons.stat("hook", "range", lv) * CELL
	var half := Player.SIZE * 0.5
	var sides: Array[float] = [f]
	if player.cling_side != 0 and float(player.cling_side) != f:
		sides.append(float(player.cling_side))
	var best: Array = []  # [점수, 끌려갈 곳, 닿은 점, 방향, 벽] — 가장 높이 올라가는 쪽, 턱 위가 먼저
	for s: float in sides:
		for deg: float in Weapons.HOOK_ANGLES:
			var a := deg_to_rad(deg)
			var dir := Vector2(s * cos(a), -sin(a))
			var hit: Array = _hook_trace(o, dir, reach)
			if hit.is_empty():
				continue
			var p: Vector2 = hit[0]
			var target := p - dir * (half + 4.0)
			var c: Variant = hit[1]
			var wall := 0
			if c is Vector2i and absf(dir.x) > 0.3:
				var cell: Vector2i = c
				var top := Vector2((cell.x + 0.5) * CELL, cell.y * CELL - half - 1.0)
				if not rect_blocked_for_player(Rect2(top - Vector2.ONE * half, Vector2.ONE * Player.SIZE)):
					target = top  # 턱 위로 올라선다
			elif c == null:
				wall = -1 if p.x < COLS * CELL * 0.5 else 1
				var at := Vector2(half + 0.5 if wall < 0 else COLS * CELL - half - 0.5, p.y)
				if not rect_blocked_for_player(Rect2(at - Vector2.ONE * half, Vector2.ONE * Player.SIZE)):
					target = at  # 걸린 높이의 벽에 몸을 붙인다
			target.x = clampf(target.x, half, COLS * CELL - half)
			for k in 48:  # 끌려갈 곳이 블록에 박혀 있으면 줄을 따라 몸이 들어갈 자리까지 물린다
				if not rect_blocked_for_player(Rect2(target - Vector2.ONE * half, Vector2.ONE * Player.SIZE)):
					break
				target -= dir * 2.0
			var up := target.y <= o.y - Weapons.HOOK_MIN_UP
			if not up and not (wall != 0 and absf(target.x - o.x) >= CELL):
				continue  # 올라가지도, 벽으로 건너가지도 못한다
			var score := -target.y + (CELL if target.y < p.y else 0.0)
			if best.is_empty() or score > float(best[0]):
				best = [score, target, p, dir, wall]
	if best.is_empty():
		return false  # 걸 곳이 없다
	var hp: Vector2 = best[2]
	player.hook_start(best[1], o.distance_to(hp) / Weapons.HOOK_SHOT, int(best[4]))
	wfx.append([3, o + (best[3] as Vector2) * Player.SIZE * 0.45, hp, 0.0])
	return true


## 갈고리 줄 — [닿은 점, 칸(벽이면 null)], 못 걸면 빈 배열. 떨어지는 블록에는 걸지 않는다.
func _hook_trace(o: Vector2, dir: Vector2, reach: float) -> Array:
	var d := Player.SIZE * 0.45
	while d <= reach + Player.SIZE * 0.45:
		var p := o + dir * d
		if p.x < 0.0 or p.x >= COLS * CELL:
			return [Vector2(clampf(p.x, 0.0, COLS * CELL), p.y), null]
		if p.y >= rows * CELL:
			return []
		var c := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
		if grid.has(c):
			return [p, c]
		d += CELL * 0.2
	return []


## 스프링 발판 (2026-12-14 원더): 발밑에 발판을 깔고 height 칸 높이로 튀어 오른다 — 바닥에서도 공중에서도.
## 발판은 그림뿐(밟을 수 있는 칸이 아니다). 튀어 오른 뒤 이단 점프·벽 점프가 다시 찬다.
func _weapon_spring(o: Vector2, lv: int) -> void:
	var h := float(Weapons.stat("spring", "height", lv)) * CELL
	# 중력을 먼저 적용한 뒤 이동하므로 n틱의 상승 거리는
	# n*dt*speed - g*dt²*n*(n+1)/2. 발판 경계에서 한 픽셀의 여유를 둔다.
	var dt := get_physics_process_delta_time()
	# 첫 물리 틱 전에는 델타가 0일 수 있다. 무한 속도로 이동 루프에 진입하지 않게 한다.
	if dt <= 0.0:
		dt = 1.0 / Engine.physics_ticks_per_second
	var rise := h + 1.0
	var ticks := maxi(1, roundi(sqrt(2.0 * rise / Player.GRAVITY) / dt))
	var speed := rise / (ticks * dt) + Player.GRAVITY * dt * (ticks + 1) * 0.5
	player.spring_launch(-speed)
	var feet := Vector2(o.x, o.y + Player.SIZE * 0.5)
	wfx.append([6, feet, feet + Vector2(0.0, -h), 0.0])
	land_dust(feet, 0.5)
	rings.append([feet, 0.0, CELL * 1.2, Color(1.0, 0.75, 0.7)])


## 드릴: 옆(side)이나 아래로 cells 칸 안의 블록을 차례로 뚫는다. 뚫을 것이 없으면 거짓.
func _weapon_drill(o: Vector2, side: int, lv: int) -> bool:
	var dir := Vector2(float(side), 0.0) if side != 0 else Vector2(0.0, 1.0)
	var n := Weapons.stat("drill", "cells", lv)
	var tr: Array = _weapon_trace(o, dir, n * CELL, n)
	if (tr[0] as Array).is_empty():
		return false
	var speed := CELL / Weapons.DRILL_GAP
	for h: Array in tr[0]:
		weapon_hits.append([float(h[0]) / speed, h[1]])
	wfx.append([4, o + dir * Player.SIZE * 0.3, o + dir * float(tr[1]), 0.0])
	return true


## 수류탄: 바라보는 쪽으로 포물선을 그리며 던진다. 닿은 칸을 가운데로 터진다(닿는 시각에).
func _weapon_nade(o: Vector2, f: float, lv: int) -> void:
	var start := o + Vector2(f * Player.SIZE * 0.3, -Player.SIZE * 0.3)
	var p := start
	var t := 0.0
	var at := Vector2i(-9999, -9999)
	var dt := 1.0 / 120.0
	var movers := _weapon_movers()
	while t < Weapons.NADE_MAX_T:
		t += dt
		var q := nade_pos(start, f, t)
		if q.x < 0.0 or q.x >= COLS * CELL:
			p = Vector2(clampf(q.x, 1.0, COLS * CELL - 1.0), q.y)
			break
		if q.y >= rows * CELL:
			p = Vector2(q.x, rows * CELL - 1.0)
			break
		var c := Vector2i(int(floor(q.x / CELL)), int(floor(q.y / CELL)))
		var touch := grid.has(c)
		if not touch:
			for e: Dictionary in loose:
				if c in _loose_cells(e):
					touch = true
					break
		if not touch:
			touch = movers.any(func(m: Array) -> bool: return (m[0] as Rect2).has_point(q))
		p = q
		if touch:
			at = c
			break
	if at.x == -9999:
		at = Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
	weapon_hits.append([t, ["nade", at, lv]])
	wfx.append([5, start, p, 0.0])


## 수류탄 자리 (던진 뒤 t 초) — 판정과 그림이 같은 식을 쓴다.
static func nade_pos(start: Vector2, f: float, t: float) -> Vector2:
	return start + Vector2(f * Weapons.NADE_VX * t, -Weapons.NADE_VY * t + 0.5 * Weapons.NADE_G * t * t)


## 수류탄 폭발 — size×size (round 1 = 네 모서리 빼고, 2 = 마름모). 안의 블록을 모두 부순다 — 가시·방해 블록도.
## 범위 안 폭탄·째깍 폭탄은 부서지지 않고 곧바로 터진다 (2026-12-28 원더, 예전엔 폭탄이 터지지 않고 부서졌다).
func _nade_boom(c: Vector2i, lv: int) -> void:
	var n := Weapons.stat("nade", "size", lv)
	var rnd := Weapons.stat("nade", "round", lv)
	var area := _area_break(c, Weapons.area("nade", lv))
	for e: Array in plants:
		if area.has(e[0]):
			plant_ignite(e)
	var center := _cell_rect(c).get_center()
	if jelly_hazards != null:
		booms.append([center, 0.0, 4 + lv])
	else:
		booms.append([center, 0.0])
		if n >= 5 and rnd != 2:
			for o2: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				booms.append([center + o2 * CELL * 1.1, 0.0])
		rings.append([center, 0.0, CELL * (1.2 + 0.5 * n), Color(0.55, 1.0, 0.45)])
	_spawn_dust(center, 8 + n * 2, 1.2)
	shake(SHAKE_MAX * (0.45 + 0.06 * n))
	_freeze(0.06)
	_blast_sound(1.15, 0.8, 0.2)


## 칸 묶음(가운데 c + 오프셋) 안의 블록을 모두 부순다 — 격자 칸·떨어지는 것(방해 폭탄·막대)·떨어지는 블록 칸.
## 암반만 남는다(_weapon_land). 부순 자리 사전 {칸: true} 을 돌려준다.
func _area_break(c: Vector2i, offs: Array[Vector2i]) -> Dictionary:
	var area := {}
	for d: Vector2i in offs:
		area[c + d] = true
	for q: Vector2i in area:
		if grid.has(q):
			_weapon_land(q)
	for m: Array in _weapon_movers():
		if (m[1] as Dictionary).has("plant"):
			continue  # 째깍 폭탄은 폭발마다 따로 정한다 (수류탄 = 곧바로, 째깍 폭탄 연쇄 = PLANT_CHAIN)
		if area.has(Vector2i(((m[0] as Rect2).get_center() / CELL).floor())):
			_weapon_land(m[1])
	for e: Dictionary in loose.duplicate():
		for q: Vector2i in _loose_cells(e):
			if area.has(q):
				_weapon_land({"lp": e, "i": _loose_index_at(e, q)})  # 범위 안 칸만
	return area


# --- 째깍 폭탄 (2026-12-20 원더, docs/systems/weapons.md 2.6절) ---------------------
## 냥이가 선 칸에 놓는다. 같은 칸에 이미 있으면 그 옆이 아니라 그 칸에 하나 더 — 따로 센다.
func _weapon_plant(o: Vector2, lv: int) -> void:
	var c := Vector2i(int(floor(o.x / CELL)), int(floor(o.y / CELL)))
	c.x = clampi(c.x, 0, COLS - 1)
	plants.append([c, Weapons.PLANT_FUSE, lv])
	# 그림·리플레이·동료 화면: [8, 칸 가운데, (단계, 심지 초), 경과] — 범위 칸과 남은 초를 이것으로 그린다
	wfx.append([8, _cell_rect(c).get_center(), Vector2(float(lv), Weapons.PLANT_FUSE), 0.0])


## 째깍 폭탄 심지 — 판이 굴러갈 때만 탄다(일시정지·임팩트 프레임엔 멎는다). 남은 초가 줄 때마다 째깍.
func _plant_step(delta: float) -> void:
	if plants.is_empty():
		return
	var due: Array = []
	for e: Array in plants:
		var before := float(e[1])
		e[1] = before - delta
		if ceili(float(e[1])) < ceili(before) and float(e[1]) > 0.0:
			Sfx.play("fuse", 1.0 + 0.1 * float(5 - ceili(float(e[1]))))
		if float(e[1]) <= 0.0:
			due.append(e)
	for e: Array in due:
		if not playing:
			return
		if plants.has(e):
			plants.erase(e)
			_plant_boom(e[0], int(e[2]))


## 째깍 폭탄이 터진다: 범위 안 블록을 모두 부수고, 범위 안 냥이는 누구든(놓은 냥이도) 쓰러진다.
func _plant_boom(c: Vector2i, lv: int) -> void:
	var offs := Weapons.area("bomb", lv)
	var center := _cell_rect(c).get_center()
	for e: Array in wfx:  # 이 폭탄 그림을 걷는다 (따라 터질 때도)
		if int(e[0]) == 8 and (e[1] as Vector2).distance_to(center) < 1.0 and float(e[3]) < wfx_life(e):
			e[3] = wfx_life(e)
			break
	for d: Vector2i in offs:  # 범위 안 다른 째깍 폭탄은 곧 따라 터진다
		for p2: Array in plants:
			if p2[0] == c + d:
				p2[1] = minf(float(p2[1]), Weapons.PLANT_CHAIN)
	var area := _area_break(c, offs)
	var n := Weapons.stat("bomb", "size", lv)
	if jelly_hazards != null:
		booms.append([center, 0.0, lv])
	else:
		booms.append([center, 0.0])
		for d: Vector2i in offs:
			if d != Vector2i.ZERO and (d.x == 0 or d.y == 0) and not offs.has(d + Vector2i(signi(d.x), signi(d.y))):
				booms.append([_cell_rect(c + d).get_center(), 0.0])  # 범위 끝(팔 끝)마다 — 어디까지 터졌는지 보이게
				n = maxi(n, 2 * (absi(d.x) + absi(d.y)) + 1)
		rings.append([center, 0.0, CELL * (1.0 + 0.55 * n), Color(1.0, 0.45, 0.25)])
	_spawn_dust(center, 10 + n * 2, 1.3)
	shake(SHAKE_MAX * (0.5 + 0.06 * n))
	_freeze(0.08)
	_blast_sound(0.95, 0.9, 0.3)
	for p: Player in hazard_targets():
		var r := p.rect().grow(-KIND_BOMB if kind_hits else 0.0)
		for q: Vector2i in area:
			if r.intersects(_cell_rect(q)):
				hazard_kill(p, "bomb")  # 까닭 글은 방해 폭탄과 같다 (SOLO_DOWN_BOMB)
				break
		if not playing:
			return
	if mode == Mode.ENDLESS:
		_settle_grid()
	queue_redraw()


## 발사체가 닿았다.
func _shot_sound(sound: String, pitch: float) -> void:
	Sfx.play(sound, pitch)


func _shot_pulse() -> void:
	GameState.haptic(0.5, 0.12)


func _break_pulse() -> void:
	GameState.haptic(0.35, 0.05)


func _break_sound(pitch: float) -> void:
	Sfx.play("break", pitch)


func _blast_sound(pitch: float, power: float, duration: float) -> void:
	Sfx.play("bomb", pitch)
	GameState.haptic(power, duration)


func _weapon_land(target: Variant) -> void:
	if target is Array:
		if str(target[0]) == "nade":
			_nade_boom(target[1], int(target[2]))
		return
	if target is Vector2i:
		var c: Vector2i = target
		if not grid.has(c) or anchor.has(c):
			return  # 수류탄 폭발도 여기로 온다 — 암반만 남는다
		if str(grid[c]) == BOMB:
			bomb_ignite(c)  # 장비에 맞은 폭탄은 부서지지 않고 그 자리에서 곧바로 터진다 (2026-12-28 원더)
			return
		_break_fx_at(c, _cell_color(grid[c]), HitArt.WEAPON)
		_break_pulse()
		break_fx.append([c, 0.0, HitArt.WEAPON] if jelly_hazards != null else [c, 0.0])
		if ore.has(c):
			_bank_ore(c, ORE_VALUE)  # 금은 제값
		if treats != null:
			treats.stones.erase(c)
			treats.ice.erase(c)
			treats.fish.erase(c)
		grid.erase(c)
		cracked.erase(c)
		ore.erase(c)
		_add_score(BREAK_SCORE)
		weapon_breaks += 1
		_wpn_dirty = true
		_break_sound(1.0 + randf() * 0.2)
	elif target is Dictionary and (target as Dictionary).has("bomb"):
		var e: Array = target["bomb"]
		var c := Vector2i(int(e[0]), int(round(float(e[1]) / CELL)))
		for i in bomb_drops.size():
			if is_same(bomb_drops[i], e):
				# 떨어지던 폭탄은 맞은 자리에서 곧바로 터진다 (2026-12-28 원더) — 그 칸에 앉혀 심지 0 으로 둔다.
				bomb_drops.remove_at(i)
				while c.y > -1000 and grid.has(c):
					c.y -= 1  # 그 칸이 막 막혔으면 바로 위 빈 칸에서
				grid[c] = BOMB
				cracked.erase(c)
				ore.erase(c)
				bomb_ignite(c)
				return
		if str(grid.get(c, "")) == BOMB:
			_weapon_land(c)  # 발사체가 날아가는 사이 앉았다
	elif target is Dictionary and (target as Dictionary).has("plant"):
		var pe: Array = target["plant"]
		if plants.has(pe):
			plant_ignite(pe)  # 장비 발사체에 맞은 째깍 폭탄은 곧바로 터진다 (놓은 냥이도 범위 안이면 쓰러진다)
	elif target is Dictionary and (target as Dictionary).has("lp"):
		# 떨어지는 블록은 맞은 한 칸만 부서진다 (2026-12-15 원더) — 남은 칸은 그대로 떨어진다
		var k := int(target.i)
		for i in loose.size():
			if is_same(loose[i], target.lp):
				var e: Dictionary = loose[i]
				var gone := int(e.get("x", 0))
				if k < 0 or gone & (1 << k) != 0:
					return
				var c: Vector2i = _cells(e.t, e.r, e.p)[k]
				var col: Color = Board.COLORS.get(e.t, Color.WHITE)
				_spawn_shards(_cell_rect(c).get_center(), col, 3, 1.3, HitArt.WEAPON)
				break_fx.append([c, 0.0, HitArt.WEAPON] if jelly_hazards != null else [c, 0.0])
				if int(e.get("o", -1)) == k:
					_bank_ore(c, ORE_VALUE)
					e.o = -1
				gone |= 1 << k
				e.x = gone
				if _loose_cells(e).is_empty():
					loose.remove_at(i)
				_add_score(BREAK_SCORE)
				weapon_breaks += 1
				_break_sound(1.0 + randf() * 0.2)
				break


## 스프링 발판 그림: 발판이 확 펴졌다가(0.12초) 눌린 채 남고, 끝에 옅어진다. 위로 짧은 속도선 셋.
func _draw_spring_fx(feet: Vector2, age: float, gear_level: int = 1, deploy := false) -> void:
	var life := Weapons.SPRING_PAD_TIME
	var k := clampf(age / life, 0.0, 1.0)
	var fade := 1.0 if k < 0.7 else 1.0 - (k - 0.7) / 0.3
	var pop := 1.0 + 0.35 * maxf(0.0, 1.0 - age / 0.12)
	if deploy:
		pop = (1.0 + 0.24 * maxf(0.0, 1.0 - age / 0.12)) * lerpf(0.45, 1.0, smoothstep(0.0, 0.05, age))
	var tex := Weapons.icon_tex("spring", gear_level)
	var s := CELL * 1.25 * pop
	if tex != null:
		draw_texture_rect(tex, Rect2(feet + Vector2(-s * 0.5, -s * 0.91), Vector2(s, s)), false, Color(1, 1, 1, fade))
	for i in 3:
		var x := feet.x + (float(i) - 1.0) * CELL * 0.35
		var y0 := feet.y - CELL * (0.6 + k * 1.6)
		draw_line(Vector2(x, y0), Vector2(x, y0 - CELL * 0.5), Color(1.0, 1.0, 1.0, 0.7 * fade), 4.0)


## 그림 하나가 사는 시간.
func wfx_life(e: Array) -> float:
	var code := int(e[0])
	var dist := (e[1] as Vector2).distance_to(e[2])
	if code == 2:
		return PAW_FX_TIME
	if code == 3:
		return dist / Weapons.HOOK_SHOT + HOOK_FX_HOLD
	if code == 4:
		return dist / (CELL / Weapons.DRILL_GAP) + WFX_HOLD
	if code == 5:
		return nade_time(e)
	if code == 6:
		return Weapons.SPRING_PAD_TIME
	if code == 7:
		return Weapons.GUST_FX_TIME
	if code == 8:
		return (e[2] as Vector2).y
	return (e[1] as Vector2).distance_to(e[2]) / Weapons.SHOT_SPEED + WFX_HOLD


func _gear_effect_level(effect: Array, code: int) -> int:
	for entry: Array in _gear_fx_levels:
		if is_same(effect, entry[0]):
			return entry[1]
	return maxi(1, weapon_lv) if Weapons.CODE.get(held_weapon, -1) == code else 1


func _draw_weapon_fx() -> void:
	_paint_weapon_fx(self)


func _shot_socket(_effect: Array, fallback: Vector2) -> Vector2:
	return fallback


# Round only the exposed tail. The projectile covers the other end.
func _draw_shot_trail(ci: CanvasItem, tail: Vector2, head: Vector2, width: float, tint: Color, fade_length: float) -> void:
	var span := tail.distance_to(head)
	if span < 0.6 or tint.a <= 0.0:
		return
	var radius := minf(width, span) * 0.5
	var axis := (head - tail) / span
	var side := axis.orthogonal() * radius
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	const CAP_SEGMENTS := 14
	for i in CAP_SEGMENTS + 1:
		var angle := PI * i / CAP_SEGMENTS
		var along := radius * (1.0 - sin(angle))
		points.append(tail + axis * along - side * cos(angle))
		colors.append(Color(tint, tint.a * smoothstep(0.0, fade_length, along)))
	var has_body := fade_length > radius and span > fade_length
	if has_body:
		points.append(tail + axis * fade_length + side)
		colors.append(tint)
	points.append(head + side)
	points.append(head - side)
	colors.append(tint)
	colors.append(tint)
	if has_body:
		points.append(tail + axis * fade_length - side)
		colors.append(tint)
	ci.draw_polygon(points, colors)


enum { FX_ALL, FX_GROUND, FX_FRONT }

# Unsplit boards draw once. Portrait boards draw ground props before actors.
func _paint_weapon_fx(ci: CanvasItem, pass_id := FX_ALL, effects: Array = wfx) -> void:
	# Only the portrait front layer uses the shorter beam and yarn trails.
	const TRAIL_ALPHA := 0.67
	const TRAIL_TRIM := 0.32
	# Even spreads have no center pellet. Flash each muzzle once per draw.
	var lit_ports: Array[Vector2] = []
	for e: Array in effects:
		var code := int(e[0])
		var ground := code == 6 or code == 8
		if (pass_id == FX_GROUND and not ground) or (pass_id == FX_FRONT and ground):
			continue
		var port: Vector2 = _shot_socket(e, e[1]) if pass_id == FX_FRONT else e[1]
		var a: Vector2 = e[1]
		var b: Vector2 = e[2]
		var age := float(e[3])
		if code == 2:
			_draw_paw_fx(a, b, age, _gear_effect_level(e, code), ci, port)
			continue
		if code == 3:
			_draw_hook_fx(a, b, age, ci, port)
			continue
		if code == 4:
			_draw_drill_fx(a, b, age, _gear_effect_level(e, code), ci, port)
			continue
		if code == 5:
			_draw_nade_fx(a, b, age, nade_time(e), _gear_effect_level(e, code), ci, port)
			continue
		if code == 6:
			_draw_spring_fx(a, age, _gear_effect_level(e, code), pass_id == FX_GROUND)
			continue
		if code == 7:
			_draw_gust_fx(a, b, age, _gear_effect_level(e, code), ci, port)
			continue
		if code == 8:
			_draw_plant_fx(a, b, age, pass_id == FX_ALL)
			continue
		if age < 0.0:
			continue  # 연사: 아직 안 나간 발
		var travel := maxf(a.distance_to(b) / Weapons.SHOT_SPEED, 0.001)
		var delay := minf(0.042, travel * 0.32) if pass_id == FX_FRONT else 0.0
		if age < delay:
			if code == 0 or not lit_ports.has(port):
				lit_ports.append(port)
				var glow := sin(PI*0.8*age/delay)
				var col := Color("81f7ff") if code == 0 else Color("ff95bf")
				ci.draw_circle(port,15*glow,Color(col,0.54))
				ci.draw_circle(port,8*glow,Color.WHITE)
			continue
		var k2 := clampf((age-delay)/(travel-delay),0,1)
		var head := port.lerp(b, k2) if pass_id == FX_FRONT else a.lerp(b, k2)
		var bloom := lerpf(0.26, 1.0, smoothstep(delay, delay + 0.05, age)) if pass_id == FX_FRONT else 1.0
		var fade := 1.0 if age <= travel else 1.0 - (age - travel) / WFX_HOLD
		var dir := (b - a).normalized() if a != b else Vector2.RIGHT
		if code == 0:
			var tail := port.lerp(head, 0.0 if k2 < 1.0 else clampf((age - travel) / WFX_HOLD, 0.0, 1.0))
			if pass_id == FX_FRONT:
				tail = tail.lerp(head, TRAIL_TRIM * smoothstep(0.02, 0.10, age))
				var core_tail := tail.lerp(head, minf(0.3, CELL * 0.11 / maxf(tail.distance_to(head), 0.001)))
				_draw_shot_trail(ci, tail, head, CELL * 0.42, Color(0.55, 0.95, 1.0, 0.55 * fade * TRAIL_ALPHA), CELL * 0.54)
				_draw_shot_trail(ci, core_tail, head, CELL * 0.14, Color(1, 1, 1, 0.8 * fade * TRAIL_ALPHA), CELL * 0.54)
			else:
				ci.draw_line(tail, head, Color(0.55, 0.95, 1.0, 0.55 * fade), CELL * 0.42)
				ci.draw_line(tail, head, Color(1.0, 1.0, 1.0, 0.8 * fade), CELL * 0.14)
			var tex0 := UiKit.tex("wpn_shot_claw.png")
			var s0 := CELL * 0.93 * bloom
			if tex0 != null:
				ci.draw_set_transform(head, dir.angle(), Vector2.ONE)
				ci.draw_texture_rect(tex0, Rect2(-Vector2(s0, s0) * 0.5, Vector2(s0, s0)), false, Color(1, 1, 1, fade))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var pink := Color(1.0, 0.75, 0.85, 0.6 * fade)
			if pass_id == FX_FRONT:
				# Release each strand independently so the fan does not stay pinned in midair.
				var release := 0.67 * smoothstep(0.06, travel + 0.11, age)
				var strand_tail := port.lerp(head, lerpf(release, 1.0, TRAIL_TRIM))
				pink.a *= TRAIL_ALPHA
				_draw_shot_trail(ci, strand_tail, head, 3.2, pink, strand_tail.distance_to(head) * 0.9)
			else:
				ci.draw_line(port, head, pink, 3.0)
			var tex1 := UiKit.tex("wpn_shot_yarn.png")
			var s1 := CELL * 0.72 * bloom
			if tex1 != null:
				ci.draw_set_transform(head, age * 14.0, Vector2.ONE)
				ci.draw_texture_rect(tex1, Rect2(-Vector2(s1, s1) * 0.5, Vector2(s1, s1)), false, Color(1, 1, 1, fade))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				ci.draw_circle(head, s1 * 0.4, Color(1.0, 0.6, 0.75, fade))


## 째깍 폭탄 그림(wfx 8번)을 실제로 터진 때 걷는다 — 판을 굴리는 쪽은 _plant_boom 이 걷지만, 동료 화면·리플레이는 심지보다
## 일찍 터진 것(빔·방해 막대·연쇄, 2026-12-28)을 그 자리 폭발 그림(booms)이 생긴 것으로 안다. 안 걷으면 터진 폭탄이 남아 냥이를 막는다.
func _plant_fx_sync() -> void:
	if booms.is_empty():
		return
	for e: Array in wfx:
		if int(e[0]) != 8 or float(e[3]) >= wfx_life(e):
			continue
		for b: Array in booms:
			if (b[0] as Vector2).distance_to(e[1]) < 1.0 and float(b[1]) <= float(e[3]):
				var live := false
				for p: Array in plants:
					if _cell_rect(p[0]).get_center().distance_to(e[1]) < 1.0:
						live = true  # 판을 굴리는 쪽: 같은 칸의 다른 폭탄(방해 폭탄 폭발 등)이면 그대로
				if not live:
					e[3] = wfx_life(e)
				break


## 째깍 폭탄: 범위 칸이 붉게 깜빡이고(마지막 1초는 빠르고 진하게), 폭탄이 째깍마다 부풀며 남은 초를 머리에 띄운다.
## spec = (단계, 심지 초). 판을 굴리는 쪽은 실제 심지(plants)를, 리플레이·동료 화면은 그림 경과를 쓴다.
func _live_fuse(at: Vector2) -> float:
	var cell := Vector2i((at / CELL).floor())
	var left := -1.0
	for plant: Array in plants:
		if plant[0] == cell:
			left = float(plant[1]) if left < 0.0 else minf(left, float(plant[1]))
	return left


func _plant_left(at: Vector2, spec: Vector2, age: float) -> float:
	if age >= spec.y:
		return 0.0
	var live := _live_fuse(at)
	return live if live >= 0.0 else spec.y - age


func _draw_plant_fx(at: Vector2, spec: Vector2, age: float, timer: bool) -> void:
	var lv := int(spec.x)
	var c := Vector2i(int(floor(at.x / CELL)), int(floor(at.y / CELL)))
	var left := _plant_left(at, spec, age)
	if left <= 0.0:
		return
	var hot := left <= 1.0
	var blink := 0.5 + 0.5 * sin(age * (18.0 if hot else 7.0))
	var fill := Color(1.0, 0.25, 0.2, (0.26 if hot else 0.13) + (0.16 if hot else 0.08) * blink)
	var edge := Color(1.0, 0.35, 0.25, 0.55 + 0.35 * blink)
	if jelly_hazards != null:
		jelly_hazards.warning(self, _cell_rect(c).get_center(), Weapons.area("bomb", lv), COLS*CELL, blink)
	else:
		for d: Vector2i in Weapons.area("bomb", lv):
			var r := _cell_rect(c + d).grow(-3.0)
			if c.x + d.x < 0 or c.x + d.x >= COLS:
				continue
			draw_rect(r, fill)
			draw_rect(r, edge, false, 3.0)
	var tick := fposmod(left, 1.0)  # 째깍 — 초가 바뀔 때 한 번 부푼다
	var pop := 1.0 + 0.22 * maxf(0.0, (tick - 0.8) / 0.2)
	var tex := Weapons.icon_tex("bomb", lv)
	var pressure := 1.0 - smoothstep(0.0, 0.20, left)
	var tremble := 1.0 - smoothstep(0.0, 0.50, left)
	var tremor := sin(left * 83.0) * tremble * 2.6
	var sz := CELL * 0.98 * pop * (1.0 + 0.08 * pressure)
	if tex != null:
		# Visible bottoms of the four 192px icons. Pulse around the planted foot.
		var bottom := (171.0 + clampi(lv, 1, 4)) / 192.0
		var foot := _cell_rect(c).end.y + 2.0  # Include the jelly tile’s recessed top edge.
		var resting_y := foot - (bottom - 0.5) * sz
		draw_set_transform(Vector2(at.x + tremor, resting_y), 0.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(at, sz * 0.38, Color(0.25, 0.22, 0.3))
	if left < 0.08:
		var flash := 1.0 - smoothstep(0.0, 0.08, left)
		var core := at + Vector2(tremor, 4.0)
		draw_circle(core, CELL * 0.43, Color(1.0, 0.74, 0.22, 0.3 * flash), true, -1, true)
		draw_circle(core, CELL * 0.29 * flash, Color(1.0, 0.98, 0.75, 0.82 * flash), true, -1, true)
	if not timer:
		return
	var font := UiKit.font_extra()
	if jelly_hazards != null:
		jelly_hazards.plant_timer(self, at, left, font)
		return
	var text := str(ceili(left))
	var fs := 46 if hot else 38
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var ty := at.y - CELL * 0.62
	draw_string_outline(font, Vector2(at.x - w / 2.0, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, UiKit.INK)
	draw_string(font, Vector2(at.x - w / 2.0, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(1.0, 0.35, 0.28) if hot else Color(1.0, 0.95, 0.85))


## 수류탄 날아간 시간 — 가로 속도가 일정하니 가로 거리로 잰다.
static func nade_time(e: Array) -> float:
	return absf((e[2] as Vector2).x - (e[1] as Vector2).x) / Weapons.NADE_VX


## 갈고리: 생선뼈 갈고리가 날아가 박히고, 줄이 냥이까지 이어진다(끌려가는 동안).
func _draw_hook_fx(a: Vector2, b: Vector2, age: float, ci: CanvasItem, port: Vector2) -> void:
	var travel := maxf(a.distance_to(b) / Weapons.HOOK_SHOT, 0.001)
	var life := travel + HOOK_FX_HOLD
	var head := a.lerp(b, clampf(age / travel, 0.0, 1.0)) + (port - a) * (1.0 - smoothstep(0.0, minf(travel, 0.10), age))
	var alpha := 1.0 if age < life - 0.12 else clampf((life - age) / 0.12, 0.0, 1.0)
	var from := port
	var owner := _hook_owner(b)
	if port == a and owner != null:
		from = owner.position + Vector2(0.0, -Player.SIZE * 0.1)
	if not _draw_rope(from, head, alpha, ci):  # 2026-12-19: 두 줄 선 → 잉크 테 꼬임 줄 마디(fx_rope)
		ci.draw_line(from, head, Color(UiKit.INK, alpha), 7.0)
		ci.draw_line(from, head, Color(0.92, 0.3, 0.28, alpha), 3.5)
	var dir := (b - a).normalized() if a != b else Vector2.UP
	var tex := UiKit.tex("wpn_fx_hook.png")
	var sz := CELL * 0.85
	if tex != null:
		ci.draw_set_transform(head, dir.angle() + PI * 0.5, Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, alpha))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_circle(head, sz * 0.3, Color(1, 1, 1, alpha))


## 갈고리 줄: 꼬임 줄 마디(fx_rope 64×32)를 줄 방향으로 이어 붙인다. 그림이 없으면 거짓.
func _draw_rope(from: Vector2, to: Vector2, alpha: float, ci: CanvasItem) -> bool:
	var tex := Fx.tex("fx_rope")
	if tex == null:
		return false
	var ln := from.distance_to(to)
	if ln < 1.0:
		return true
	var th := 7.0  # 줄 굵기 = 예전 코드 선(잉크 7px)과 같게 — 2026-12-19 원더 "갈고리에 선은 예전 구현된 굵기가 적당했어 맞춰줘"
	var seg := th * 2.0  # 마디 하나 = 64×32 비율
	ci.draw_set_transform(from, (to - from).angle(), Vector2.ONE)
	var x := 0.0
	while x < ln:
		var w := minf(seg, ln - x)
		ci.draw_texture_rect_region(tex, Rect2(x, -th * 0.5, w, th),
				Rect2(0.0, 0.0, tex.get_width() * w / seg, tex.get_height()), Color(1, 1, 1, alpha))
		x += seg
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	return true


## 장풍: 가장 가까이 떨어지는 블록을 위(side 0) 또는 옆(side ±1)으로 cells 칸까지 밀어 보낸다 (2026-12-17 원더).
## 막히면 거기까지 — 옆은 대시 밀기처럼 부딪힌 냥이를 같이 민다, 위는 냥이·화면 위 끝에서 멈춘다.
## 떨어지는 블록이 없거나 한 칸도 못 움직이면 거짓(쿨타임을 쓰지 않는다).
func _weapon_gust(o: Vector2, side: int, lv: int) -> bool:
	var best := -1
	var bd := INF
	for i in loose.size():
		var e: Dictionary = loose[i]
		if e.s != PieceState.FALLING:
			continue
		for c: Vector2i in _loose_cells(e):
			var d := o.distance_to(_cell_rect(c).get_center())
			if d < bd:
				bd = d
				best = i
	if best < 0:
		return false
	var e: Dictionary = loose[best]
	var before := _loose_mid(e)
	var dir := Vector2i(side, 0) if side != 0 else Vector2i(0, -1)
	var n := Weapons.stat("gust", "cells", lv)
	var moved := 0
	while moved < n and _gust_free(best, dir):
		e.p += dir
		moved += 1
		if side != 0:
			e["shoved"] = true  # 밀려 난 블록은 앉은 블록 고정을 벗어난다 (_step_loose)
			_shoving = true
			var hit := _resolve_loose_overlap(best)
			_shoving = false
			if hit or not playing:
				break
	if moved == 0:
		return false
	if side == 0:
		e.ft = 0.0  # 올라간 자리에서 다시 떨어지기 시작
		e.f0 = (e.p as Vector2i).y
	wfx.append([7, before, _loose_mid(e), 0.0])
	return true


## 장풍이 블록을 dir 로 한 칸 더 보낼 수 있나 — 벽·쌓인 블록·다른 블록, 위로는 냥이·화면 위 끝도 막는다.
func _gust_free(i: int, dir: Vector2i) -> bool:
	if _loose_blocked(i, dir):
		return false
	if dir.y >= 0:
		return true
	var e: Dictionary = loose[i]
	var top := _screen_top_y()
	for c: Vector2i in _loose_cells_at(e, e.p + dir):
		var r := _cell_rect(c)
		if r.position.y < top:
			return false
		for cat: Player in _board_cats():
			if cat != null and cat.alive and r.intersects(cat.rect()):
				return false
	return true


## 떨어지는 블록 남은 칸의 가운데 (px).
func _loose_mid(e: Dictionary) -> Vector2:
	var cells := _loose_cells(e)
	if cells.is_empty():
		return Vector2.ZERO
	var s := Vector2.ZERO
	for c: Vector2i in cells:
		s += _cell_rect(c).get_center()
	return s / float(cells.size())


## 이 판의 냥이들 — 혼자·대전 판은 내 냥이뿐, 서바이벌 판이 덮어쓴다(coop_board).
func _board_cats() -> Array:
	return [player]


## 장풍 그림: 블록이 있던 자리에서 간 자리까지 바람 줄기 셋이 휙 지나가고, 간 자리에 소용돌이 고리가 퍼진다.
func _draw_gust_fx(a: Vector2, b: Vector2, age: float, gear_level: int, ci: CanvasItem, _port: Vector2) -> void:
	var k := clampf(age / Weapons.GUST_FX_TIME, 0.0, 1.0)
	var fade := 1.0 - k
	var dir := (b - a).normalized() if a != b else Vector2.UP
	var nrm := Vector2(-dir.y, dir.x)
	var span := a.distance_to(b) + CELL * 1.2
	var start := b - dir * span
	# 2026-12-19: 코드 선 셋·고리 → 잉크 테 바람 줄기 시트(fx_wind) + 소용돌이 시트(fx_swirl), 하늘빛으로 물들임
	var wtex := Fx.tex("fx_wind")
	if wtex != null:
		var sky := Color(0.86, 0.97, 1.0)
		var wh := CELL * 1.6
		ci.draw_set_transform(start.lerp(b, 0.5), dir.angle(), Vector2.ONE)
		Fx.draw(ci, "fx_wind", k, Rect2(-span * 0.5, -wh * 0.5, span, wh), sky)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var sw := CELL * 2.2
		Fx.draw(ci, "fx_swirl", k, Rect2(b - Vector2(sw, sw) * 0.5, Vector2(sw, sw)), sky)
	for i in (0 if wtex != null else 3):
		var off := nrm * (float(i) - 1.0) * CELL * 0.6
		var t0 := clampf(k * 1.6 - 0.15 * float(i), 0.0, 1.0)
		var p0 := start + off + dir * span * t0 * 0.6
		var p1 := start + off + dir * span * minf(t0 + 0.4, 1.0)
		ci.draw_line(p0, p1, Color(0.75, 0.95, 1.0, 0.75 * fade), CELL * 0.16)
		ci.draw_line(p0, p1, Color(1.0, 1.0, 1.0, 0.9 * fade), CELL * 0.06)
	if wtex == null:
		ci.draw_arc(b, CELL * (0.6 + 1.2 * k), 0.0, TAU, 28, Color(0.75, 0.95, 1.0, 0.6 * fade), CELL * 0.1)
	var tex := Weapons.icon_tex("gust", gear_level)
	if tex != null and k < 0.6:
		var s := CELL * 1.1 * (1.0 + 0.4 * k)
		ci.draw_set_transform(b - dir * CELL * 0.9, dir.angle(), Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 1.0 - k / 0.6))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 갈고리 줄을 잇는 냥이. 혼자 판·대전 판은 갈고리를 쓰는 냥이가 내 냥이뿐이라 그대로(리플레이도).
## 냥이가 여럿인 서바이벌 판은 coop_board 가 덮어써 끌려가는 냥이를 찾는다 — 내 냥이로 정하면 AI·동료가 쏜
## 갈고리 줄이 내 냥이에서 나간 것처럼 그려졌다(2026-12-15 원더 제보). null = 줄은 쏜 자리에서.
func _hook_owner(_hp: Vector2) -> Player:
	return player if player != null and player.alive else null


## 드릴: 드릴 그림이 칸을 파고들며 떨고, 뒤로 부스러기가 튄다.
func _draw_drill_fx(a: Vector2, b: Vector2, age: float, gear_level: int, ci: CanvasItem, _port: Vector2) -> void:
	var travel := maxf(a.distance_to(b) / (CELL / Weapons.DRILL_GAP), 0.001)
	var k := clampf(age / travel, 0.0, 1.0)
	var fade := 1.0 if age <= travel else 1.0 - (age - travel) / WFX_HOLD
	var dir := (b - a).normalized() if a != b else Vector2.DOWN
	var head := a.lerp(b, k) + Vector2(sin(age * 90.0), cos(age * 77.0)) * 2.5
	var crumbs := Fx.tex("fx_debris") != null  # 2026-12-19: 갈색 선·점 → 잉크 테 부스러기 시트(fx_debris, 흙 색)
	if not crumbs:
		ci.draw_line(a, head, Color(0.35, 0.25, 0.2, 0.35 * fade), CELL * 0.55)
	var tex := Weapons.icon_tex("drill", gear_level)
	var sz := CELL * 1.0
	if tex != null:
		ci.draw_set_transform(head, dir.angle(), Vector2(1.0, 1.0 if dir.x >= 0.0 else -1.0))
		ci.draw_texture_rect(tex, Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, fade))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if crumbs:
		var soil := Color(0.86, 0.74, 0.58, fade)
		var cs := CELL * 0.7
		for i in 2:
			var back := head - dir * CELL * (0.55 + 0.4 * float(i)) + Vector2(-dir.y, dir.x) * (float(i) - 0.5) * CELL * 0.3
			Fx.draw_frame(self, "fx_debris", Fx.loop_frame("fx_debris", age + 0.13 * i), Rect2(back - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), soil)
		return
	for i in 4:
		var sp := Vector2(-dir.y, dir.x) * (float(i) - 1.5) * 7.0 - dir * (8.0 + fmod(age * 300.0 + i * 13.0, 24.0))
		ci.draw_circle(head + sp, 3.5, Color(0.85, 0.75, 0.6, 0.8 * fade))


## 수류탄: 포물선을 따라 빙글 돌며 날아간다 (터지는 그림은 booms 가 맡는다).
func _draw_nade_fx(a: Vector2, b: Vector2, age: float, t_hit: float, gear_level: int, ci: CanvasItem, port: Vector2) -> void:
	if age > t_hit:
		return
	var f := signf(b.x - a.x) if b.x != a.x else 1.0
	var delay := minf(0.064, t_hit * 0.25) if port != a else 0.0
	if age < delay:
		return
	var u := (age-delay)/maxf(0.001,t_hit-delay)
	var at := nade_pos(a,f,u*t_hit)+(port-a)*(1.0-smoothstep(0.0,0.23,u))
	var tex := Weapons.icon_tex("nade", gear_level)
	var sz := CELL * 0.8
	if tex != null:
		ci.draw_set_transform(at, age * 12.0 * f, Vector2.ONE)
		ci.draw_texture_rect(tex, Rect2(-Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_circle(at, sz * 0.35, Color(0.4, 0.85, 0.35))


## 근접 부채꼴: 휙 펼쳐지며 노랗게 빛나고, 끝 쪽에 발바닥 도장.
func _draw_paw_fx(o: Vector2, spec: Vector2, age: float, gear_level: int, ci: CanvasItem, port: Vector2) -> void:
	var k := clampf(age / PAW_FX_TIME, 0.0, 1.0)
	var f := signf(spec.x) if spec.x != 0.0 else 1.0
	var r := absf(spec.x)
	var arc := deg_to_rad(spec.y)
	var t := deg_to_rad(Weapons.PAW_TILT)
	var mid := atan2(-sin(t), f * cos(t))
	var sweep := 1.0 - pow(1.0 - minf(k / 0.35, 1.0), 3.0)
	var alpha := 1.0 if k < 0.55 else 1.0 - (k - 0.55) / 0.45
	var a0 := mid - arc * 0.5 * f
	var a1 := a0 + arc * sweep * f
	var pts := PackedVector2Array([port.lerp(o, smoothstep(0.0, 0.12, age))])
	var n := 18
	for i in n + 1:
		var ang := lerpf(a0, a1, float(i) / float(n))
		pts.append(o + Vector2(cos(ang), sin(ang)) * r)
	ci.draw_colored_polygon(pts, Color(1.0, 0.88, 0.45, 0.32 * alpha))
	var rim := PackedVector2Array()
	for i in range(1, pts.size()):
		rim.append(pts[i])
	ci.draw_polyline(rim, Color(1.0, 1.0, 0.85, 0.9 * alpha), 6.0)
	var tex := Weapons.icon_tex("paw", gear_level)
	var sz := CELL * (1.0 + 0.3 * sweep)
	var at := o + Vector2(cos(lerpf(a0, a1, 0.5)), sin(lerpf(a0, a1, 0.5))) * r * 0.62
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(at - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, alpha))
