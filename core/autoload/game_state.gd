extends Node
## Global game state: score, progress, currency, characters, save/load.

## 골드·캔·경험치(=상단 유저 HUD에 보이는 값)가 바뀌었다. 한 프레임에 여러 번 바뀌어도
## 프레임 끝에 **한 번만** 나간다(`_wallet_dirty`). HUD는 이것만 듣고 스스로 다시 그린다 —
## 보상 경로마다 refresh()를 부르던 방식은 업적 보상처럼 빠뜨린 곳에서 재화가 안 바뀌어 보였다
## (2026-12-07 원더 제보).
signal wallet_changed

const SAVE_PATH := "user://save.json"
const BmTest := preload("res://platform/bm_test.gd")
const KeyBinds := preload("res://core/scripts/key_binds.gd")

# 내린 모드(0 스토리 · 2 2P 대전 · 4 젤리 피크닉) 자리는 남은 모드의 번호가
# 흔들리지 않게 비워 둔다 (escape_board.Mode 와 값이 1:1).
const MODE_ENDLESS := 1
const MODE_CLASSIC := 3  # arcade tetris: clear lines, survive, stage up
const TOUCH_BUTTONS := 0  # 이동 패드 + 점프·회전·낙하 버튼
const TOUCH_GESTURE := 1  # 1안 한 손가락 제스처 (1~4안은 touch_gesture.gd)
const TOUCH_PAD := 2  # 2안 패드 위로 밀어 점프
const TOUCH_COLUMN := 3  # 3안 손가락 위치 = 칸
const TOUCH_HALVES := 4  # 4안 좌우 반쪽 + 톡 점프
const TOUCH_MAX := TOUCH_HALVES
## 모바일 세로 규칙 (`rules`) — PC 가로는 늘 기존 규칙.
const RULES_TURN := 0  # 턴: 블록 차례(냥이 멈춤) → 냥이 차례(블록이 닿을 때까지), docs/systems/turn_rules.md
const RULES_SIMPLE := 1  # 간편: 머리 위 1초 머문 블록이 스스로 떨어진다, docs/systems/simple_rules.md
const RULES_CLASSIC := 2  # 기존: 낙하 키·대시
const RULES_AIM := 3  # 냥이 조준: 턴 규칙 위에서 블록 차례에도 냥이를 움직이고, 냥이가 선 칸이 착지 자리, docs/systems/aim_rules.md
const GESTURE_HINT_GAMES := 3  # 제스처 조작 안내를 보여 주는 처음 판 수

## Playable cube-cat skins. Unlock types:
##  free — 시작부터 지급되는 첫 캐릭터 (한 마리를 공짜로 갖고 시작)
##  gacha — 캡슐 뽑기에서 그 냥이가 한 번 나오면 합류한다 (골드·캔 뽑기).
## 합류한 뒤에도 같은 냥이를 더 모으면 단계가 오른다 (단계 1~4, 파츠 해금 — GRADE_COPIES).
## Per-cat stat multipliers (1.0 = baseline cream):
##  speed — run speed / jump — jump velocity / dash — dash speed & cooldown
##  weight — heavier falls harder when fast-falling and resists knockback,
##  lighter floats but gets flung further.
##  push — dash shove power in cells: 1 shoves the piece exactly one cell.
const CATS: Array[Dictionary] = [
	{"id": "cream", "char": "char01", "name": "CAT_CREAM", "body": Color("f4e3c8"), "ear": Color("d9a05c"),
		"unlock": {"type": "free"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "black", "char": "char02", "name": "CAT_BLACK", "body": Color("3a3540"), "ear": Color("26232c"),
		"ink": Color("f0d060"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.15, "jump": 1.0, "dash": 1.05, "weight": 0.9, "push": 2}},
	{"id": "cheese", "char": "char03", "name": "CAT_CHEESE", "body": Color("f5b352"), "ear": Color("e08a3c"),
		"unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.92, "jump": 0.96, "dash": 1.0, "weight": 1.3, "push": 3}},
	{"id": "sleepy", "char": "char04", "name": "CAT_SLEEPY", "body": Color("fbf6ee"),
		"ear": Color("f0e2d8"), "unlock": {"type": "gacha"},
		"trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.95, "jump": 1.08, "dash": 0.95, "weight": 0.95, "push": 2}},
	{"id": "wizard", "char": "char05", "name": "CAT_WIZARD", "body": Color("f0e2d0"),
		"ear": Color("5a4038"), "unlock": {"type": "gacha"},
		"trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.02, "jump": 1.02, "dash": 1.12, "weight": 0.9, "push": 3}},
	{"id": "gray", "char": "char06", "name": "CAT_GRAY", "body": Color("aeb6c2"), "ear": Color("7e8694"),
		"unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVYJUMP",
		"stats": {"speed": 0.94, "jump": 1.06, "dash": 0.9, "weight": 1.2, "push": 3}},
	# 신규 디자인 냥이 10종 (char07~char16, docs/new_cats_10.md) — 그림은 생성 컨셉을
	# 완성 렌더로만 옮긴 것(tools/import_gen_cats.py)이라 파츠 레이어가 없다.
	{"id": "baker", "char": "char07", "name": "CAT_BAKER", "body": Color("f6dcaa"),
		"ear": Color("c98b4f"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.02, "dash": 0.98, "weight": 1.05, "push": 2}},
	{"id": "pirate", "char": "char08", "name": "CAT_PIRATE", "body": Color("b07a4a"),
		"ear": Color("7a4f2e"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.95, "jump": 0.96, "dash": 1.05, "weight": 1.25, "push": 3}},
	{"id": "space", "char": "char09", "name": "CAT_SPACE", "body": Color("8d9cb8"),
		"ear": Color("6c7a96"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.98, "jump": 1.1, "dash": 0.95, "weight": 0.9, "push": 2}},
	{"id": "ninja", "char": "char10", "name": "CAT_NINJA", "body": Color("34364a"),
		"ear": Color("26232c"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.15, "jump": 1.02, "dash": 1.1, "weight": 0.85, "push": 2}},
	{"id": "painter", "char": "char11", "name": "CAT_PAINTER", "body": Color("fbf6ee"),
		"ear": Color("f0932b"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.02, "jump": 1.0, "dash": 1.02, "weight": 1.0, "push": 2}},
	{"id": "strawberry", "char": "char12", "name": "CAT_STRAWBERRY", "body": Color("f7c1cf"),
		"ear": Color("e98aa4"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "prince", "char": "char13", "name": "CAT_PRINCE", "body": Color("cdbde6"),
		"ear": Color("9a82c4"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVYJUMP",
		"stats": {"speed": 0.94, "jump": 1.05, "dash": 0.92, "weight": 1.18, "push": 3}},
	{"id": "summer", "char": "char14", "name": "CAT_SUMMER", "body": Color("e6b872"),
		"ear": Color("8a5a34"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 0.98, "dash": 1.05, "weight": 0.95, "push": 2}},
	{"id": "rainy", "char": "char15", "name": "CAT_RAINY", "body": Color("fbf6ee"),
		"ear": Color("9aa3ad"), "unlock": {"type": "gacha"}, "trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.0, "jump": 1.04, "dash": 1.1, "weight": 0.9, "push": 3}},
	{"id": "cow", "char": "char16", "name": "CAT_COW", "body": Color("fbf6ee"),
		"ear": Color("2f2c33"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.9, "jump": 0.95, "dash": 1.0, "weight": 1.32, "push": 3}},
	# 드라이브 확정 냥이 34종 (char17~char50, docs/content/drive_cats.md) — 단계 시트를
	# 완성 렌더로만 옮긴 것(tools/import_drive_cats.py)이라 파츠 레이어가 없다.
	{"id": "detective", "char": "char17", "name": "CAT_DETECTIVE", "body": Color("bba697"),
		"ear": Color("8a7464"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "postal", "char": "char18", "name": "CAT_POSTAL", "body": Color("aad4f5"),
		"ear": Color("7fb0dc"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "bee", "char": "char19", "name": "CAT_BEE", "body": Color("fdd180"),
		"ear": Color("754b2b"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "firefighter", "char": "char20", "name": "CAT_FIREFIGHTER", "body": Color("c15f40"),
		"ear": Color("8a3e2a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.93, "jump": 0.96, "dash": 1.0, "weight": 1.26, "push": 3}},
	{"id": "mushroom", "char": "char21", "name": "CAT_MUSHROOM", "body": Color("c2d3af"),
		"ear": Color("98ad86"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "rockstar", "char": "char22", "name": "CAT_ROCKSTAR", "body": Color("5c5c5c"),
		"ear": Color("3a3a3a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "diver", "char": "char23", "name": "CAT_DIVER", "body": Color("1d5872"),
		"ear": Color("123d52"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVYJUMP",
		"stats": {"speed": 0.94, "jump": 1.05, "dash": 0.92, "weight": 1.18, "push": 3}},
	{"id": "mummy", "char": "char24", "name": "CAT_MUMMY", "body": Color("b7a6bf"),
		"ear": Color("8e7c9a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.93, "jump": 0.96, "dash": 1.0, "weight": 1.26, "push": 3}},
	{"id": "birthday", "char": "char25", "name": "CAT_BIRTHDAY", "body": Color("faaea0"),
		"ear": Color("e88a7c"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "gardener", "char": "char26", "name": "CAT_GARDENER", "body": Color("ebac60"),
		"ear": Color("c9823f"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "robot", "char": "char27", "name": "CAT_ROBOT", "body": Color("b8c2cd"),
		"ear": Color("7d8b99"), "unlock": {"type": "gacha"}, "trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.0, "jump": 1.03, "dash": 1.1, "weight": 0.9, "push": 3}},
	{"id": "vampire", "char": "char28", "name": "CAT_VAMPIRE", "body": Color("6a2556"),
		"ear": Color("4a173c"), "unlock": {"type": "gacha"}, "trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.0, "jump": 1.03, "dash": 1.1, "weight": 0.9, "push": 3}},
	{"id": "photographer", "char": "char29", "name": "CAT_PHOTOGRAPHER", "body": Color("6a88a8"),
		"ear": Color("4e6a88"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "explorer", "char": "char30", "name": "CAT_EXPLORER", "body": Color("98613d"),
		"ear": Color("6e4227"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVYJUMP",
		"stats": {"speed": 0.94, "jump": 1.05, "dash": 0.92, "weight": 1.18, "push": 3}},
	{"id": "snowman", "char": "char31", "name": "CAT_SNOWMAN", "body": Color("fbfcfd"),
		"ear": Color("cbe0f4"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "conductor", "char": "char32", "name": "CAT_CONDUCTOR", "body": Color("2c2c2b"),
		"ear": Color("1c1c1c"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "onsen", "char": "char33", "name": "CAT_ONSEN", "body": Color("e3a875"),
		"ear": Color("c4864f"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "knight", "char": "char34", "name": "CAT_KNIGHT", "body": Color("6b7791"),
		"ear": Color("4f5a72"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.93, "jump": 0.96, "dash": 1.0, "weight": 1.26, "push": 3}},
	{"id": "cowboy", "char": "char35", "name": "CAT_COWBOY", "body": Color("d1986b"),
		"ear": Color("a8714a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "icecream", "char": "char36", "name": "CAT_ICECREAM", "body": Color("fea0a5"),
		"ear": Color("e97a82"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "tennis", "char": "char37", "name": "CAT_TENNIS", "body": Color("a6b88b"),
		"ear": Color("82956a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "cinema_clerk", "char": "char38", "name": "CAT_CINEMA_CLERK", "body": Color("fdf4e3"),
		"ear": Color("db813c"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "butter_popcorn", "char": "char39", "name": "CAT_BUTTER_POPCORN", "body": Color("fdf6e0"),
		"ear": Color("fdcf5b"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "caramel_popcorn", "char": "char40", "name": "CAT_CARAMEL_POPCORN", "body": Color("fdf2db"),
		"ear": Color("cd7934"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.93, "jump": 0.96, "dash": 1.0, "weight": 1.26, "push": 3}},
	{"id": "usher", "char": "char41", "name": "CAT_USHER", "body": Color("f6efe4"),
		"ear": Color("4f4641"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "moviegoer", "char": "char42", "name": "CAT_MOVIEGOER", "body": Color("ede8e8"),
		"ear": Color("716376"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "carpenter", "char": "char43", "name": "CAT_CARPENTER", "body": Color("fef5e2"),
		"ear": Color("bb6a31"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVY",
		"stats": {"speed": 0.93, "jump": 0.96, "dash": 1.0, "weight": 1.26, "push": 3}},
	{"id": "acorn_fairy", "char": "char44", "name": "CAT_ACORN_FAIRY", "body": Color("fdf4e5"),
		"ear": Color("c7875a"), "unlock": {"type": "gacha"}, "trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.0, "jump": 1.03, "dash": 1.1, "weight": 0.9, "push": 3}},
	{"id": "lemonade", "char": "char45", "name": "CAT_LEMONADE", "body": Color("fdf5e4"),
		"ear": Color("fdd44d"), "unlock": {"type": "gacha"}, "trait": "TRAIT_SPRINTER",
		"stats": {"speed": 1.12, "jump": 1.0, "dash": 1.06, "weight": 0.92, "push": 2}},
	{"id": "potter", "char": "char46", "name": "CAT_POTTER", "body": Color("fdfdfd"),
		"ear": Color("fd7944"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "aviator", "char": "char47", "name": "CAT_AVIATOR", "body": Color("fefefe"),
		"ear": Color("5479af"), "unlock": {"type": "gacha"}, "trait": "TRAIT_HEAVYJUMP",
		"stats": {"speed": 0.94, "jump": 1.05, "dash": 0.92, "weight": 1.18, "push": 3}},
	{"id": "cherry_pudding", "char": "char48", "name": "CAT_CHERRY_PUDDING", "body": Color("fcfcfc"),
		"ear": Color("fbb701"), "unlock": {"type": "gacha"}, "trait": "TRAIT_DREAMER",
		"stats": {"speed": 0.96, "jump": 1.08, "dash": 0.96, "weight": 0.92, "push": 2}},
	{"id": "barista", "char": "char49", "name": "CAT_BARISTA", "body": Color("fefefe"),
		"ear": Color("bf8c64"), "unlock": {"type": "gacha"}, "trait": "TRAIT_BALANCED",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
	{"id": "astronomer", "char": "char50", "name": "CAT_ASTRONOMER", "body": Color("fefefe"),
		"ear": Color("ccbae8"), "unlock": {"type": "gacha"}, "trait": "TRAIT_MAGIC",
		"stats": {"speed": 1.0, "jump": 1.03, "dash": 1.1, "weight": 0.9, "push": 3}},
	# 나만의 캐릭터 — 디자인 냥이가 아니라 백지 몸통(CustomCat.BLANK_CHAR)이다.
	# 처음부터 열려 있고 캡슐에서 나오지 않는다(가챠 풀·도감에서 제외).
	# 꾸미기에 쓸 수 있는 파츠는 "해금한 디자인 냥이가 가진 파츠"뿐이다.
	{"id": "mycat", "char": "custom", "name": "CAT_MINE", "body": Color("fbf6ee"),
		"ear": Color("e8d9c8"), "custom": true, "unlock": {"type": "free"},
		"trait": "TRAIT_MINE",
		"stats": {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}},
]

const CustomCat := preload("res://core/scripts/custom_cat.gd")
const CatSprite := preload("res://core/scripts/cat_sprite.gd")

## 캐릭터 단계 1~4 (0 = 잠김). 키캡(A~Z)은 없앴다 (2026-12-04 원더) — 캡슐에서는
## **냥이 그 자체**가 나오고, 같은 냥이를 정해진 수만큼 모으면 단계가 오른다.
const GRADE_MAX := 4
## 키캡 시절 업적 id → 지금 id (세이브에 남은 해금 기록을 옮긴다).
const ACHV_RENAMED := {"KEYCAP_RING": "GRADE_2", "CAT_STAGE_2": "GRADE_2", "CAT_MAX_GRADE": "GRADE_4",
		"CAT_UNLOCK_ALL": "CATS_20", "CLASSIC_LV5": "STAGE_5", "CLASSIC_LV10": "STAGE_10",
		"CLASSIC_100K": "SCORE_100000", "GOLD_10K": "GOLD_10000"}
## 단계마다 새로 모아야 하는 마리 수 [합류, 2단계, 3단계, 4단계] — 단계가 오르면 0부터 다시 센다.
## 카드 수집 게임(클래시 로얄: 카드 1장으로 열리고 강화에 2·4·10·20·50장…, 단계마다 2~2.5배)의
## 곡선을 따랐다: 첫 한 마리로 바로 합류하고, 2단계는 금방, 뒤로 갈수록 2.5~4배씩 멀어진다.
## 2026-12-04 원더: 단계가 너무 빨리 올라 2~4단계 필요 수를 2배로 늘렸다 (5·20·50 → 10·40·100).
## 한 마리 만렙 = 1 + 10 + 40 + 100 = 151마리. 출시 20종 전원 만렙 ≈ 3,019마리 = 약 7.5만 골드.
## 근거·표는 docs/GDD.md 4.3.
const GRADE_COPIES: Array[int] = [1, 10, 40, 100]
## 세이브의 마릿수 기준 — 2 = 필요 수 2배(2026-12-04). 그 전 저장은 불러올 때 단계·진행 비율을 지켜 옮긴다.
const COPIES_VERSION := 2
## 냥이 업그레이드 골드 [1→2, 2→3, 3→4단계] — 카드와 골드를 함께 낸다 (2026-12-15 원더 "업그레이드를 할때도 골드
## 재화가 필요하도록"). ⚠ 제안값(원더 미확정): 하루 골드 수입 약 600~800(서바이벌 판 평균 35 G × 15판 + 레벨업 +
## 싱글 최대 100) 기준 2단계 반나절 · 3단계 1.5일 · 4단계 4일쯤. 장비 값은 Weapons.LV_GOLD. 표: docs/systems/upgrade_gold.md
const UPGRADE_GOLD: Array[int] = [300, 1000, 2500]
## 캡슐 뽑기 — 상점에서 골드로 뽑는다. 10연차는 한 장 값을 깎아 준다.
const GACHA_PRICE := 30
const GACHA_BULK := 10
const GACHA_BULK_PRICE := 250
## 한 번에 뽑을 수 있는 최대 장수 (상점 개수 스테퍼의 "최대").
const GACHA_MAX := 10
## 버려지는 캡슐은 없다 — 만렙(4단계)이 된 냥이는 캡슐에 들어가지 않는다.
## 선택 뽑기 (2026-12-03 개편): 플레이어가 냥이를 고르지 않는다. 주마다 정해지는
## **이번 주 픽업 냥이 1종**이 캡슐마다 PICKUP_RATE 확률로 나오고, 나머지는
## 일반 뽑기 풀에서 균등하게 나온다. 다음 주 냥이도 미리 보여 준다.
## 주는 랭킹과 같다(월요일 00:00 KST, Ranks.week_id()). 차례는 pickup_rotation().
## 값은 골드가 아니라 통조림 캔이다 — 한 장에 PICK_CAN_PRICE캔, 묶음 할인 없음
## (2026-12-04 원더: "선택 뽑기는 코인이 아닌 통조림캔으로, 1회에 통조림 1개").
## 확률 근거 (2026-12-03 원더: 80%는 너무 세다): 수집형 RPG 픽업은 최고 등급 안에서 픽업 몫이
## 블루 아카이브 0.7/3% ≈ 23%, 우마무스메 0.75/3% = 25%, 원신 50%(+확정 천장). 등급 없이 냥이마다
## 마릿수를 모으는 우리 구조에서는 "한 캡슐 중 픽업 몫"이 같은 자리라 25%로 둔다 — 다른 냥이 한 마리(약 4%)의 6배쯤.
const PICKUP_RATE := 0.25
const PICK_CAN_PRICE := 1
## 픽업 차례를 섞는 고정 씨앗 — 바꾸면 모든 기기의 주간 냥이가 함께 바뀐다.
const PICKUP_SEED := 20261203
## [보류] 예전 선택 뽑기(5마리 고르기)의 자리 수 — 세이브 호환용으로만 남았다.
const GACHA_PICK_SIZE := 5

## 대전 보상 냥이 (2026-12-05 원더: "현재 20마리 중 뽑기, 보상 캐릭터를 구분") — 모바일에서는 뽑기
## (일반 풀·주간 픽업 순서)에 나오지 않고 4인 대전 카드 보상으로만 모은다. 한 주에 한 마리씩 이 순서로
## 돌린다(주 = Ranks.week_id(), 월요일 00:00 KST). 업데이트로 대전 냥이가 늘면 이 목록 끝에 더한다.
## PC(가로·스팀)에는 대전이 없어 뽑기에서 빼지 않는다(빼면 영영 못 얻는다). docs/systems/battle.md 10절.
const BATTLE_CATS: Array[String] = ["rockstar", "mummy", "vampire", "onsen"]
## BATTLE_CATS[0] 이 대전 냥이인 주 (= 2026-11-30 월요일 주, 대전 보상을 넣은 주).
const BATTLE_ANCHOR_WEEK := 2969
## 이 주(2026-12-07 월요일)부터 주간 픽업 순서에서 대전 냥이를 뺀다. 그 전 주는 예전 순서 그대로라
## 넣은 주의 픽업 냥이가 바뀌지 않는다.
const BATTLE_SPLIT_WEEK := 2970

## 캐릭터 뽑기 주간 냥이 (2026-12-13 원더 "일반 캐릭터 뽑기에 캐릭터는 주단위로 변경") — 모바일 캐릭터 뽑기에는
## 뽑기 냥이 전부가 아니라 **이번 주 냥이 GACHA_WEEK_SIZE 마리**만 들어간다(그 안에서 균등). 주가 바뀌면
## (월요일 00:00 KST, Ranks.week_id()) GACHA_WEEK_STEP 마리가 빠지고 새 냥이가 들어온다 — 차례는 pickup_rotation()
## (고정 씨앗으로 섞은 순서)을 창처럼 밀어 간다. 16종이면 한 냥이가 4주 중 연달아 2주 나온다.
## 마릿수·바뀌는 수는 작업자 제안값. PC(가로·스팀)는 예전처럼 전부 (weekly_gacha_on).
const GACHA_WEEK_SIZE := 8
const GACHA_WEEK_STEP := 4

## 뽑기 종류 — 상점의 열이 이 값 하나로 갈린다 (풀·값·재화가 전부 다르다).
##   RANDOM — 골드. 냥이 전체에서 균등.
##   PICK   — 캔(장당 1). 이번 주 픽업 냥이가 높은 확률, 나머지는 RANDOM 풀.
##   CAN    — [없앰, 2026-12-03] 캔으로 유니크 냥이를 뽑던 열. 유니크 냥이가 없어져 풀이 늘 비어 있다
##            (값·연출 코드만 남은 빈 껍데기).
const GACHA_RANDOM := 0
const GACHA_PICK := 1
const GACHA_CAN := 2
## 장비 뽑기 — 냥이 뽑기와 같은 화면·연출을 쓰려고 붙인 열 번호 (2026-12-11 원더). 풀·값은
## 냥이 뽑기 함수(gacha_pool 등)가 아니라 draw_weapons · Weapons.price 가 맡는다 (title.gd 가 가른다).
## 2026-12-13 원더: 장비 뽑기는 통조림 캔으로만 (gacha_uses_cans 참).
const GACHA_GEAR := 3

## 캔 뽑기 값 (장당 1캔, 10연차는 한 캔 깎아 준다).
## [없앤 열의 값 — 쓰는 곳 없음]
const GACHA_CAN_PRICE := 1
const GACHA_CAN_BULK_PRICE := 9

## 나만의 캐릭터(커스텀 슬롯). 슬롯 1은 CATS의 "mycat", 2번부터는 "mycat2"…
## 캐릭터 페이지의 "+" 타일이 슬롯을 하나씩 연다 (UI 문서 20~21p).
const MYCAT_ID := "mycat"
const MYCAT_SLOT_MAX := 3
## [잠시 숨김] 나만의 냥이 (2026-12-03 원더). 참이면 캐릭터 목록·탭·선택에서 커스텀 슬롯이
## 빠진다. 세이브(cat_custom·parts_owned·custom_slots)는 그대로 두므로 거짓으로 바꾸면 돌아온다.
const MYCAT_HIDDEN := true

## 파츠 상점 — 꾸미기 부위 옵션은 **기본적으로 잠겨 있고** 꾸미기 화면에서
## 골드로 바로 산다. 값은 옵션의 희귀도(r 0~3), 색은 한 값으로 고정.
## 백지 몸통의 기본값과 "없음"만 처음부터 열려 있다 (CustomCat.free_options).
const PART_PRICES: Array[int] = [200, 400, 800, 1500]
const PART_COLOR_PRICE := 150
## 유니크 파츠(CustomCat 카탈로그의 "u": true)는 골드로 살 수 없다 —
## 값은 희귀도별 **캔** 개수다. 캔은 주간 랭킹 보상으로만 들어온다.
const PART_CAN_PRICES: Array[int] = [5, 8, 15, 25]

var mode: int = MODE_CLASSIC
var best_height: int = 0
var classic_best: int = 0  # classic mode all-time high score
var games_played: int = 0
## 계정 레벨 — 판을 마칠 때마다 쌓이는 누적 경험치와, 보상까지 지급이 끝난 레벨.
## 커브·보상·경험치 계산은 전부 Account(autoload)가 소유한다.
var xp: int = 0
var account_level: int = 1
var classic_level_best: int = 0  # 스테이지 모드에서 도달한 최고 LEVEL (업적용)
var gold_earned: int = 0  # 누적 획득 골드 — 쓴 것과 무관한 총합 (업적용)
var gacha_drawn: int = 0  # 캡슐 뽑기로 뽑은 누적 장수 (업적용)
var achv: Array = []  # 목표를 채운 업적 단계 id — Achv가 소유, 재해금 방지용
var achv_claimed: Array = []  # 보상을 받은 업적 단계 id (Achv.claim)
## 프로필에 건 업적 트로피 3칸 (Achv.TROPHIES id, "" = 빈칸). 게임 초기화로 지우지 않는다 — 트로피도 남는다.
var trophy_shown: Array = ["", "", ""]
var height_total: int = 0  # 무한의 계단에서 오른 누적 층수 (업적용)
var lines_total: int = 0  # 지운 누적 줄 수 (업적용)
var revives: int = 0  # 부활한 누적 횟수 (업적용)
var gold: int = 0
## 통조림 캔 — 고양이 간식. **주간 랭킹 보상으로만** 들어오는 두 번째 재화다.
## 쓰는 곳: 골드 교환, 유니크 파츠 구매 (유니크 냥이 뽑기는 없앴다).
var cans: int = 0
var cans_earned: int = 0  # 누적 획득 캔 (업적·표시용)
var _wallet_dirty := false  # wallet_changed 를 이번 프레임 끝에 내보낼 차례
var selected_cat: String = "cream"
var nickname: String = ""  # leaderboard name — defaults to 냥이-XXXX on first run
## 사용자가 랭킹 화면에서 직접 정한 이름인가. 거짓이면 플랫폼 계정 이름
## (스팀 페르소나)이 생길 때 그쪽으로 갈아탄다 — adopt_platform_name() 참고.
var nick_custom: bool = false
var player_id: String = ""  # stable random id identifying this save on boards
var weekly: Dictionary = {}  # this week's bests: {"week": id, "endless": n, ...}
var weekly_claimed: int = 0  # last finished week whose prize was checked
## 이번 시즌 최고 기록 {"season": id, "endless": n, "classic": n} — 모바일 시즌 랭킹(Ranks.season_id()).
## 비어 있으면(시즌 이전 세이브) 시즌 1 에서는 지금까지의 최고 기록을 그대로 이어받는다.
var season: Dictionary = {}
## 클라우드 세이브 판 번호 — 올릴 때마다 1씩 오르고, 서버 쪽이 더 크면 서버가
## 이긴다(다른 기기에서 더 논 것). `Cloud` 참고. 서버를 안 쓰면 늘 0.
var cloud_rev: int = 0
## 냥이 무기 (2026-12-09 원더, docs/systems/weapons.md) — 뽑아서 모은 개수 {무기 id: n}와 장착한 무기 ("" = 맨손).
var weapon_copies: Dictionary = {}
var weapon_equipped: String = ""
var weapon_unequipped := false  # Explicit choice, distinct from a new save.
## 유저가 직접 올린 장비 단계 {id: 1~4} (2026-12-11 원더 "장비도 캐릭터 화면처럼" — cat_levels 와 같은 규칙).
var weapon_levels: Dictionary = {}
## 상점 주간 패키지를 산 횟수 {냥이 id 또는 장비 id: n} (최대 Packages.BUY_MAX, docs/systems/package.md).
## 결제 기록이라 게임 초기화로 지우지 않고, 클라우드 세이브와는 큰 값으로 합친다.
var pkg_buys: Dictionary = {}
var copies: Dictionary = {}  # 뽑아서 모은 냥이 마리 수: {cat id: n} (free 냥이의 공짜 한 마리는 빼고)
## 유저가 직접 올린 단계 {cat id: 1~4} (2026-12-11 원더 "업그레이드는 자동이 아닌 유저가 직접").
## 키가 없는 냥이는 모은 수만큼의 단계(예전 자동 승급 그대로 — 옛 세이브·테스트가 copies 만 넣은 경우).
## 카드가 들어오는 길(add_copy · 패키지)이 들어오기 **전** 단계를 여기에 박아, 그 뒤로는 업그레이드 버튼으로만 오른다.
var cat_levels: Dictionary = {}
## 선택 뽑기에 걸어 둔 냥이 id들 (최대 GACHA_PICK_SIZE) — 뽑기 화면에서 유지된다.
var gacha_pick: Array = []
## [없앰] 캔 뽑기에 걸어 두던 유니크 냥이 — 늘 "" (세이브 호환용 자리).
var gacha_can_pick: String = ""
# 캐릭터별 커스터마이징: 냥이 id -> {부위 key: 옵션 index}
var cat_custom: Dictionary = {}
## 골드로 산 파츠 {부위 key: [옵션 index, ...]} — 캐릭터가 아니라 계정 단위다.
var parts_owned: Dictionary = {}
## 지금까지 연 커스텀 슬롯 수 (1 ~ MYCAT_SLOT_MAX).
var custom_slots: int = 1
## 타이틀 화면에 앉는 대표 캐릭터 ("" = 지금 고른 냥이를 따라간다).
var feature_cat: String = ""
## 뽑기 시작 연출(5초)을 마지막으로 튼 날 (로컬 날짜) — 하루 첫 뽑기에만 튼다.
var gacha_intro_day: String = ""
var last_daily: String = ""  # date the daily first-run double-gold was claimed
## --- 모바일 BM (광고·결제). 판정과 지급은 전부 `Bm`(autoload)이 맡는다 ---
## VIP (30일 이용권) — 판정은 Bm.vip_active(). 구독이 아니라 살 때마다 30일.
var vip_until: String = ""  # 이용 마지막 날 (로컬 날짜, 이 날까지 포함). "" = 산 적 없음
var vip_buys: int = 0  # VIP를 산 횟수 — 0이면 첫 결제 50% 할인
var free_gacha_at: int = 0  # [안 씀, 2026-12-13] 예전 무료 뽑기 30분 텀의 마지막 시각 — 세이브 호환용
var ad_counts: Dictionary = {}  # 오늘 받은 광고 보상 {"day": "2026-12-01", "<자리 id>": n}
## 하루 플레이 횟수 (스테이지·무한) — {"day", "classic", "endless", "classic_ad", "endless_ad"}.
## 판정은 Bm.play_ok(). 게임 초기화(reset_all)로 지우지 않는다 — 초기화로 횟수를 되돌리지 못하게.
var play_counts: Dictionary = {}
## 행동력 (2026-12-14, Bm "행동력" 절) — 새 세이브는 가득(10). energy_at = 마지막으로 1개가 찬(센) 유닉스 초.
## 게임 초기화로 되돌리지 않는다(초기화로 가득 채우지 못하게).
var energy: int = 10
var energy_at: int = 0
## 출석체크 (2026-12-14, docs/systems/attendance.md) — 판정·지급은 Bm "출석체크" 절. 게임 초기화로 지우지 않는다.
var attend_day: String = ""  # 마지막으로 출석한 날 (Bm.today())
## 지금까지 본 가장 늦은 "오늘" (Bm.today(), 2026-12-17) — 서버 시계를 모를 때 기기 시계를 되돌려도 날짜가 뒤로 가지 않게.
## 게임 초기화로 지우지 않는다.
var day_mark: String = ""
var attend_streak: int = 0  # 그날이 연속 며칠째였나 (1~7)
var attend_total: int = 0  # 모두 몇 번 출석했나
var iap_first: Array = []  # 첫 구매 보너스를 이미 받은 캔 팩 sku
var iap_orders: Array = []  # 스토어 결제 기록 [{sku, order, token, at}] — 서버 대조·고객 지원용 (mobile/play_billing.gd)
var starter_bought: bool = false
var install_day: String = ""  # 처음 실행한 날 (로컬 날짜) — 스타터 팩 노출 기간의 기준
var locale: String = ""  # chosen UI language ("" = follow the system locale)
# Volume settings (linear 0..1) — applied to the audio buses by the Sfx autoload.
var vol_master: float = 1.0
var vol_bgm: float = 0.8
var vol_sfx: float = 1.0
## 냥이 목소리 음량 (docs/systems/voice.md). -1 = 아직 안 만짐 → Sfx.VOICE_DEFAULT (모든 UI 언어에서 켬).
var vol_voice: float = -1.0
## 냥이 목소리를 낸다 (설정 '냥이 목소리' 켜기/끄기, 기본 켬 — voice.md 2절).
var voice_on: bool = true
## 목소리 언어 — "" = 자동(화면 언어를 따라감), "ko" · "en" · "ja" · "zh" = 그 언어로 고정 (voice.md 2절).
var voice_lang: String = ""
## 컨트롤러 진동 세기 0~3 (0 = 끄기).
var vibration: int = 2
## 서바이벌 판 음성 채팅을 쓴다 (끄면 듣지도 말하지도 않는다, 2026-12-14 — docs/systems/voice_chat.md).
var voice_chat: bool = true
## 휴대폰 알림 (행동력 가득 참·우편 도착, 2026-12-15 — docs/systems/push.md). 끄면 예약도 서버 푸시도 없다.
var push_on: bool = true
## 알림 권한을 한 번 물었다 (첫 판을 하고 로비에 돌아왔을 때 한 번만).
var push_asked: bool = false
## 서바이벌 음성 대화 기능 스위치 (2026-12-15 원더 "음성대화 잠시 막아줘" — 정식 출시에서 뺌, 신고·차단이 없어서).
## 거짓이면 판에 음성 노드를 만들지 않고(마이크 버튼·스피커 표시·받기 없음) 설정 줄도 숨는다.
## 시험용으로 켜려면 실행 인자 `--voice-on`. 다시 켤 때 docs/systems/voice_chat.md 0절과 스토어 신고(데이터 보안·등급)를 같이 바꾼다.
const VOICE_FEATURE := false


static func voice_feature() -> bool:
	return VOICE_FEATURE or OS.get_cmdline_user_args().has("--voice-on")
## 창 해상도 "1920x1080" ("" = project.godot 기본값 그대로).
var resolution: String = ""
## 사용자가 바꾼 키 바인딩 {"<액션>#<슬롯>": physical_keycode}. 빈 값 = 기본.
var keybinds: Dictionary = {}
## 사용자가 바꾼 패드 바인딩 {"<액션>": {"t": "b"/"a", "i": 인덱스}}.
var padbinds: Dictionary = {}
## 세로 터치 조작 방식 (TOUCH_*). 저장 키는 `touch_scheme` — 롤백된 두 버튼 조작의
## `control_mode`가 남은 세이브와 섞이지 않게 이름을 새로 쓴다.
var touch_scheme: int = TOUCH_BUTTONS
## 조작 방식마다 시작한 판 수 {"<방식>": n} — 처음 GESTURE_HINT_GAMES판만 덱에 안내를 깐다.
var touch_games: Dictionary = {}
## 조작 방식 고르기를 보여 주는가 — 2026-12-08 원더: 기본 버튼만 쓴다. 다른 방식(제스처 등) 코드는
## 남겨 두고 고르는 줄만 숨긴다. 끈 동안 저장의 다른 방식은 불러올 때 기본 버튼으로 돌린다.
const TOUCH_PICKER := false
## 회전·내리기 없음 (2026-12-09 원더 "블록 회전, 블록내리기를 제거하고 블록 생성시 회전방향을 랜덤하게") —
## 휴대폰 규칙 판(세로·Play PC 가로·대전)에서 회전·바로 내리기·빨리 내리기 입력과 버튼을 없애고, 블록은
## 나올 때 네 방향 중 하나로 무작위로 돌아 나온다. 블록 차례는 제한 시간으로만 끝난다. PC(스팀) 가로는 그대로.
## false 로 바꾸면 예전 조작이 그대로 돌아온다(저장하지 않는 스위치 — 예전 조작 시험은 끄고 돈다). docs/systems/no_spin.md
var no_spin_rules := true
## 기본 버튼 4개의 자리·크기 (설정 > 조작 버튼 배치) {"<노드>": [가운데 x/폭, 덱 아래에서 높이, 배율]}.
## 빈 값 = 기본 자리. 규칙은 core/scripts/touch_layout.gd · docs/systems/touch_layout.md
var touch_layout: Dictionary = {}
## 모바일 규칙 (RULES_*, 기본 냥이 조준 — 2026-12-07 원더, 그 전 턴). 세로 화면에서만 통한다 —
## PC 가로 규칙은 그대로. 다음 판부터 적용. 저장 키 `rules` (예전 `simple_rules`는 불러올 때 옮긴다).
var rules: int = RULES_AIM
## 저장에 `rules_aim_default`가 없으면(냥이 조준이 기본이 되기 전 저장) 턴(예전 기본값)을 냥이 조준으로 옮긴다.
## 낙하 키·대시가 없는 규칙인가 (턴·간편). 예전 bool 저장·테스트와의 다리:
## 쓰면 참 = 간편, 거짓 = 기존.
var simple_rules: bool:
	get:
		return rules != RULES_CLASSIC
	set(v):
		rules = RULES_SIMPLE if v else RULES_CLASSIC

var score: int = 0:
	set(value):
		score = value
		EventBus.score_changed.emit(score)


func _ready() -> void:
	load_game()
	KeyBinds.apply_all(keybinds, padbinds)
	apply_resolution()
	if player_id == "":
		randomize()
		player_id = "%08x" % (randi() & 0x7fffffff)
		grant_starter_gear()  # 처음 실행 — 저장이 없던 기기만 (2026-12-24 원더)
		save_game()
	if install_day == "":
		install_day = Time.get_date_string_from_system()
		save_game()
	if nickname == "":
		nickname = tr("NICKNAME_DEFAULT").format({"n": "%04d" % (randi() % 10000)}).replace("\u2060", "").replace("\u00a0", " ")
		save_game()
	EventBus.game_started.connect(func() -> void: games_played += 1)


func set_nickname(n: String) -> void:
	n = n.replace("\u2060", "").replace("\u00a0", " ")  # 한국어 줄바꿈용 글자(I18n KoKeep)가 이름에 섞이지 않게
	n = n.strip_edges().left(12)
	if n == "":
		return
	# 값이 같아도 "사용자가 정한 이름" 표시는 남긴다 — 그래야 다음 부팅에서
	# 스팀 페르소나가 이 이름을 덮어쓰지 않는다.
	nick_custom = true
	if n == nickname:
		save_game()
		return
	nickname = n
	save_game()
	Ranks.rename_and_resubmit()


## 화면·랭킹에 쓰는 내 이름. 플랫폼 계정 이름(스팀 페르소나)이 있으면
## adopt_platform_name()이 이미 nickname에 심어 두므로 여기서는 그걸 쓰고,
## 아직 안 심겼거나(초기화 순서) 비어 있으면 계정 이름으로 폴백한다.
func display_name() -> String:
	if nickname.strip_edges() != "":
		return nickname
	var n := Platform.user_name().strip_edges()
	return n if n != "" else ""


## 플랫폼 계정 이름을 내 이름으로 삼는다 — Platform이 setup() 직후 부른다
## (autoload 순서상 GameState._ready 시점에는 아직 스팀이 안 떠 있다).
## 사용자가 직접 이름을 바꾼 적이 있으면(nick_custom) 건드리지 않는다.
func adopt_platform_name() -> void:
	if nick_custom:
		return
	var n := Platform.user_name().strip_edges().left(12)
	if n == "" or n == nickname:
		return
	nickname = n
	save_game()
	Ranks.rename_and_resubmit()


## 창 해상도 적용 (데스크톱 전용 — 웹·모바일은 창 크기를 우리가 못 정한다).
func apply_resolution() -> void:
	if resolution == "" or OS.has_feature("web") or OS.has_feature("mobile"):
		return
	var parts := resolution.split("x")
	if parts.size() != 2:
		return
	var want := Vector2i(int(parts[0]), int(parts[1]))
	if want.x < 640 or want.y < 480:
		return
	DisplayServer.window_set_size(want)
	var scr := DisplayServer.window_get_current_screen()
	DisplayServer.window_set_position(DisplayServer.screen_get_position(scr)
			+ (DisplayServer.screen_get_size(scr) - want) / 2)


## 게임패드 진동 — 설정의 세기(0~3)를 곱해서 울린다. 0이면 아무것도 안 한다.
func rumble(weak: float, strong: float, duration: float) -> void:
	if vibration <= 0:
		return
	var k := vibration / 3.0
	for dev in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, weak * k, strong * k, duration)


## 손맛 진동 한 곳 — 패드는 rumble()로, 모바일(과 모바일 웹)은 기기 진동으로
## 같이 울린다. power 0~1 · duration 초. 세기 설정(`vibration` 0~3)이 둘 다 건다.
func haptic(power: float, duration: float, mobile_ms := 0) -> void:
	if vibration <= 0 or Sfx.live_mute:  # 리플레이를 보는 동안은 떨지 않는다
		return
	power = clampf(power, 0.0, 1.0)
	rumble(power * 0.65, power, duration)
	if OS.has_feature("mobile") or OS.has_feature("web"):
		# 기기 진동은 세기 조절이 약해서 길이로도 세기를 흉내 낸다.
		var k := vibration / 3.0
		var ms := int(clampf(duration * 1000.0 * (0.45 + 0.55 * power), 12.0, 400.0))
		if mobile_ms > 0:
			ms = clampi(mobile_ms, 12, 400)
		Input.vibrate_handheld(ms, clampf(power * k, 0.05, 1.0))


func reset() -> void:
	score = 0


## Full progress wipe (설정 > 게임 초기화): records, wallet, unlocked cats,
## collected cats, custom cat, weekly bests.
## Keeps the volume settings, language, nickname and player_id (same identity).
## 하루 플레이 횟수 합치기 — 클라우드에서 받은 세이브가 오늘 쓴 횟수를 지우지 않게.
## 더 늦은 날의 것을 쓰고, 같은 날이면 칸마다 큰 값.
static func merge_play_counts(mine: Dictionary, other: Variant) -> Dictionary:
	if not other is Dictionary:
		return mine
	var od := str((other as Dictionary).get("day", ""))
	var md := str(mine.get("day", ""))
	if od == "" or od < md:
		return mine
	var out := {"day": od}
	for k: Variant in (other as Dictionary):
		if str(k) != "day":
			out[str(k)] = int((other as Dictionary)[k])
	if od == md:
		for k: Variant in mine:
			if str(k) != "day":
				out[str(k)] = maxi(int(out.get(str(k), 0)), int(mine[k]))
	return out


func reset_all() -> void:
	score = 0
	best_height = 0
	classic_best = 0
	games_played = 0
	xp = 0
	account_level = 1
	classic_level_best = 0
	gold = 0
	gold_earned = 0
	cans = 0
	cans_earned = 0
	gacha_drawn = 0
	height_total = 0
	lines_total = 0
	revives = 0
	selected_cat = "cream"
	weekly = {}
	weekly_claimed = 0
	season = {}
	copies = {}
	cat_levels = {}
	weapon_copies = {}
	weapon_equipped = ""
	weapon_unequipped = false
	weapon_levels = {}
	gacha_pick = []
	gacha_can_pick = ""
	cat_custom = {}
	parts_owned = {}
	custom_slots = 1
	feature_cat = ""
	last_daily = ""
	gacha_intro_day = ""
	# 결제 기록(vip_until · vip_buys · iap_first · starter_bought · install_day)은 남긴다 — 돈 주고 산 것이고,
	# 지우면 첫 구매 2배·스타터를 초기화로 되풀이할 수 있다.
	ad_counts = {}
	free_gacha_at = 0
	if starter_bought:
		Bm.grant_starter_parts()
	apply_package_grades()  # 산 패키지 단계는 남긴다 (결제 기록 pkg_buys 도 지우지 않는다)
	save_game()


## Records a finished classic run. Returns true on a new all-time high score.
func record_classic(s: int) -> bool:
	if s <= classic_best:
		return false
	classic_best = s
	save_game()
	Ranks.submit("classic", classic_best)
	return true


## Records a finished endless run. Returns true if it set a new all-time best.
func record_height(h: int) -> bool:
	if h <= best_height:
		return false
	best_height = h
	save_game()
	Ranks.submit("endless", best_height)
	return true


# --- Season bests (모바일 시즌 랭킹, docs/systems/ranking.md 5절) ----------------


func _roll_season() -> void:
	var sid: int = Ranks.season_id()
	if season.is_empty():
		# 시즌 이전 세이브: 시즌 1 은 예전 누적 기록을 이어받는다.
		var inherit := sid == 1
		season = {"season": sid, "endless": best_height if inherit else 0,
				"classic": classic_best if inherit else 0}
	elif int(season.get("season", -1)) != sid:
		season = {"season": sid, "endless": 0, "classic": 0}


func season_value(mode_key: String) -> int:
	_roll_season()
	return int(season.get(mode_key, 0))


## 판 결과를 이번 시즌 기록에 넣는다. 올랐으면 true.
func record_season(mode_key: String, v: int) -> bool:
	_roll_season()
	if v <= int(season.get(mode_key, 0)):
		return false
	season[mode_key] = v
	save_game()
	return true


# --- Weekly bests (weekly leaderboards reset Monday 00:00 KST) ------------------


func _roll_weekly() -> void:
	var wk: int = Ranks.week_id()
	if int(weekly.get("week", -1)) != wk:
		weekly = {"week": wk, "endless": 0, "classic": 0}


func weekly_value(mode_key: String) -> int:
	_roll_weekly()
	return int(weekly.get(mode_key, 0))


## Records a run result on this week's board. Returns true when it improved.
func record_weekly(mode_key: String, v: int) -> bool:
	_roll_weekly()
	if v <= int(weekly.get(mode_key, 0)):
		return false
	weekly[mode_key] = v
	save_game()
	return true


## persist=false는 저장을 미룬다 — 인게임 골드 블록처럼 한 판에 수십 번 들어올
## 때 쓰고, 판이 끝날 때의 보상 지급이 어차피 한 번에 저장한다.
func add_currency(add_gold: int, persist := true) -> void:
	gold += add_gold
	if add_gold > 0:
		gold_earned += add_gold
	notify_wallet()
	if persist:
		save_game()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	notify_wallet()
	save_game()
	return true


## 통조림 캔을 적립한다 — 부르는 곳은 주간 랭킹 시상(Ranks)과 모바일 광고·결제(Bm).
func add_cans(add: int, persist := true) -> void:
	cans += add
	if add > 0:
		cans_earned += add
	notify_wallet()
	if persist:
		save_game()


func spend_cans(amount: int) -> bool:
	if cans < amount:
		return false
	cans -= amount
	notify_wallet()
	save_game()
	return true


## True once per calendar day: the first rewarded run pays double gold.
func claim_daily_bonus() -> bool:
	var today := _bm_today()
	if last_daily >= today:
		return false
	last_daily = today
	save_game()
	return true


## 결제 기록 한 줄의 이름 — 플레이는 구매 토큰, App Store 는 토큰이 비어 거래 번호(2026-12-17: 예전에는 토큰만
## 봐서 App Store 기록끼리 모두 같은 이름("")이 되어 합칠 때 서버 쪽 기록이 빠졌다).
static func order_key(o: Dictionary) -> String:
	var t := str(o.get("token", ""))
	return t if t != "" else "o:" + str(o.get("order", ""))


## Bm.today() (서버 시계 날짜, 앞으로만 감) — Bm 이 아직 없으면 기기 날짜.
func _bm_today() -> String:
	var bm := get_node_or_null("/root/Bm")
	return bm.today() if bm != null else Time.get_date_string_from_system()


## 오늘 첫 뽑기인가 — 그날 한 번만 true (뽑기 시작 연출 5초를 튼다).
func claim_gacha_intro() -> bool:
	var today := _bm_today()
	if gacha_intro_day >= today:
		return false
	gacha_intro_day = today
	save_game()
	return true


# --- 냥이 모으기 (단계) ----------------------------------------------------------
## 캡슐에서 나온 냥이를 **냥이마다 따로** 센다: copies = {cat id: n}.
## 첫 한 마리가 합류(1단계)이고, 그 뒤로 GRADE_COPIES 만큼 더 모을 때마다 단계가
## 저절로 오른다(2~4단계 = 파츠 단계 1~3). 단계가 오르면 진행은 0부터 다시 센다.
## 첫 캐릭터(unlock.type == "free")만 한 마리를 처음부터 갖고 시작한다.


## 시작부터 주는 마리 수 — 첫 캐릭터만 1 (즉 처음부터 합류 상태).
func free_copies(id: String) -> int:
	return 1 if str(get_cat(id).unlock.type) == "free" else 0


## 이 냥이를 모은 마리 수 (공짜 한 마리 포함). cat_id를 비우면 전 냥이 합계.
func cat_copies(cat_id := "") -> int:
	if cat_id == "":
		var total := 0
		for cat in design_cats():
			total += cat_copies(str(cat.id))
		return total
	if not has_cat(cat_id):
		return 0
	return maxi(0, int(copies.get(cat_id, 0))) + free_copies(cat_id)


## 만렙까지 필요한 마리 수 (1 + 10 + 40 + 100 = 151).
func copies_max() -> int:
	var total := 0
	for n in GRADE_COPIES:
		total += n
	return total


## 캐릭터 단계 0~4. 0 = 잠김, 1 = 합류(기본 파츠), 4 = 파츠 만렙.
## 첫 한 마리가 들어오면 1단계(합류)는 저절로 되고, 2단계부터는 유저가 `upgrade_cat()`으로 올린다
## (2026-12-11 원더). 늘 `cat_grade_ready()` 이하다.
func cat_grade(id: String) -> int:
	var ready := cat_grade_ready(id)
	if ready <= 0:
		return 0
	if not cat_levels.has(id):
		return ready  # 단계를 박은 적이 없다 — 예전처럼 모은 수만큼 (옛 세이브)
	return clampi(int(cat_levels[id]), 1, ready)


## 모은 마리 수로 오를 수 있는 단계 0~4 (업그레이드 버튼을 다 누르면 되는 단계).
func cat_grade_ready(id: String) -> int:
	var left := cat_copies(id)
	var grade := 0
	for need in GRADE_COPIES:
		if left < need:
			break
		left -= need
		grade += 1
	return grade


## 다음 단계 몫의 카드를 다 모았나 (골드는 따지지 않는다 — 버튼을 살릴지).
func cat_cards_ready(id: String) -> bool:
	return cat_grade(id) >= 1 and cat_grade_ready(id) > cat_grade(id)


## 지금 단계에서 다음 단계로 올리는 골드 (잠김·만렙이면 0).
func cat_upgrade_gold(id: String) -> int:
	var g := cat_grade(id)
	return UPGRADE_GOLD[g - 1] if g >= 1 and g < GRADE_MAX else 0


## 지금 업그레이드할 수 있나 — 카드도 다 모았고 골드도 있다 (알림 점·초록 표시는 이것).
func can_upgrade_cat(id: String) -> bool:
	return cat_cards_ready(id) and gold >= cat_upgrade_gold(id)


## 업그레이드 가능한 냥이 수 — 캐릭터 탭 알림 점.
func upgradable_cats() -> int:
	var n := 0
	for cat in design_cats():
		if can_upgrade_cat(str(cat.id)):
			n += 1
	return n


## 한 단계 올린다 (유저가 누른 업그레이드 버튼). 올렸으면 참. 모은 냥이 수 + 골드(UPGRADE_GOLD)를 낸다.
func upgrade_cat(id: String) -> bool:
	if not can_upgrade_cat(id):
		return false
	var cost := cat_upgrade_gold(id)
	cat_levels[id] = cat_grade(id) + 1
	gold -= cost
	notify_wallet()
	save_game()
	return true


## 카드가 들어오기 직전에 부른다 — 지금 단계를 박아 두어 들어온 카드가 단계를 저절로 올리지 않게.
func _pin_level(id: String) -> void:
	if not cat_levels.has(id):
		cat_levels[id] = cat_grade_ready(id)


## 다음 단계로 가는 데 필요한 마리 수 (만렙이면 0).
func copies_need(id: String) -> int:
	var grade := cat_grade(id)
	return 0 if grade >= GRADE_MAX else GRADE_COPIES[grade]


## 이번 단계에서 모은 마리 수 (0 ~ copies_need) — 진행 바 표시용. 만렙이면 0.
## 업그레이드를 미뤄 더 모았어도 copies_need 에서 멈춘다(막대가 넘치지 않게) — 넘친 수는 copies_have_raw.
func copies_have(id: String) -> int:
	return mini(copies_have_raw(id), copies_need(id))


## 이번 단계에서 모은 마리 수 (업그레이드를 미루면 필요 수보다 클 수 있다, 예: 24/10).
func copies_have_raw(id: String) -> int:
	var grade := cat_grade(id)
	if grade >= GRADE_MAX:
		return 0
	var have := cat_copies(id)
	for i in grade:
		have -= GRADE_COPIES[i]
	return have


## 다음 단계까지 더 모아야 하는 마리 수. 만렙·업그레이드 가능이면 0.
func copies_to_next(id: String) -> int:
	return maxi(0, copies_need(id) - copies_have_raw(id))


## 만렙까지 남은 마리 수 — 이 냥이가 캡슐에서 더 나올 수 있는 횟수.
func copies_left(id: String) -> int:
	return maxi(0, copies_max() - cat_copies(id))


## 이 냥이가 grade 단계(+ 다음 단계로 extra 마리)일 때의 `copies` 저장값 — 테스트·캡처·개발 패널용.
func copies_for(id: String, grade: int, extra := 0) -> int:
	var total := extra
	for i in clampi(grade, 0, GRADE_MAX):
		total += GRADE_COPIES[i]
	return maxi(0, total - free_copies(id))


## 냥이 한 마리를 적립한다. 여러 장을 한꺼번에 뽑을 때는 save=false로 넘기고
## 마지막에 한 번만 저장한다.
func add_copy(cat_id: String, save := true) -> void:
	_pin_level(cat_id)
	copies[cat_id] = int(copies.get(cat_id, 0)) + 1
	if save:
		save_game()
	EventBus.cat_collected.emit(cat_id, cat_copies(cat_id))


# --- 냥이 무기 (docs/systems/weapons.md) ---------------------------------------

const _WPN := preload("res://core/scripts/weapons.gd")


## 장비 단계 1~4 (0 = 없음). 카드를 모아도 업그레이드 버튼을 눌러야 오른다(2026-12-11) — 단계를 박은 적이
## 없는 장비(옛 세이브)는 예전처럼 모은 수만큼.
func weapon_level(id: String) -> int:
	var ready := weapon_level_ready(id)
	if ready <= 0:
		return 0
	if not weapon_levels.has(id):
		return ready
	return clampi(int(weapon_levels[id]), 1, ready)


## 모은 카드로 갈 수 있는 장비 단계 0~4.
func weapon_level_ready(id: String) -> int:
	return _WPN.level_of(int(weapon_copies.get(id, 0)))


## 이번 단계에서 모은 카드 [모은 수, 필요 수] — 업그레이드를 미루면 모은 수가 필요 수보다 클 수 있다. 만렙 [0, 0].
func weapon_progress(id: String) -> Array:
	var lv := weapon_level(id)
	if lv >= _WPN.LV_MAX:
		return [0, 0]
	var have := int(weapon_copies.get(id, 0))
	for i in lv:
		have -= _WPN.LV_COPIES[i]
	return [maxi(0, have), _WPN.LV_COPIES[lv]]


## 다음 단계 몫의 장비 카드를 다 모았나 (골드는 따지지 않는다).
func weapon_cards_ready(id: String) -> bool:
	var lv := weapon_level(id)
	return lv > 0 and lv < _WPN.LV_MAX and weapon_level_ready(id) > lv


## 지금 단계에서 다음 단계로 올리는 골드 (없음·만렙이면 0) — Weapons.LV_GOLD.
func weapon_upgrade_gold(id: String) -> int:
	return _WPN.upgrade_gold(weapon_level(id))


## 지금 업그레이드할 수 있나 — 카드 + 골드.
func can_upgrade_weapon(id: String) -> bool:
	return weapon_cards_ready(id) and gold >= weapon_upgrade_gold(id)


## 업그레이드할 수 있는 장비 수 — 장비 탭 알림 점.
func upgradable_weapons() -> int:
	var n := 0
	for id in _WPN.IDS:
		if can_upgrade_weapon(id):
			n += 1
	return n


## 장비 한 단계 올리기 (유저가 누른 업그레이드 버튼, 카드 + 골드). 올렸으면 참.
func upgrade_weapon(id: String) -> bool:
	if not can_upgrade_weapon(id):
		return false
	var cost := weapon_upgrade_gold(id)
	weapon_levels[id] = weapon_level(id) + 1
	gold -= cost
	notify_wallet()
	save_game()
	return true


## 장비 카드가 들어오기 직전에 부른다 — 지금 단계를 박아 들어온 카드가 단계를 저절로 올리지 않게.
func _pin_weapon(id: String) -> void:
	if not weapon_levels.has(id):
		weapon_levels[id] = weapon_level_ready(id)


## 판에 들고 나갈 무기 — 장착했고 갖고 있으면 그 id, 아니면 "".
## 처음 실행 선물 (2026-12-24 원더 "게임을 처음 실행하면 기본으로 발톱빔 장비 1개를 무료로 지급하도록 해줘. 자동 장착.")
## 발톱 빔 카드 1장(1단계) + 맨손이면 바로 장착. 저장이 없던 첫 실행(_ready 의 player_id 만들 때)에만 부른다 —
## 이미 하던 유저는 받지 않는다. 클라우드 복원은 그 저장으로 덮인다. docs/systems/weapons.md 2.0절
const STARTER_GEAR := "claw"
func grant_starter_gear() -> void:
	if int(weapon_copies.get(STARTER_GEAR, 0)) <= 0:
		weapon_copies[STARTER_GEAR] = 1
		weapon_levels[STARTER_GEAR] = 1
	auto_equip_weapon(STARTER_GEAR)


func auto_equip_weapon(id: String) -> void:
	if not weapon_unequipped and equipped_weapon() == "" and weapon_level(id) > 0:
		weapon_equipped = id


func equipped_weapon() -> String:
	return weapon_equipped if weapon_level(weapon_equipped) > 0 else ""


## 한 번에 1개만 장착 (원더). "" = 해제. 없는 무기는 거절.
func equip_weapon(id: String) -> bool:
	if id != "" and weapon_level(id) <= 0:
		return false
	weapon_equipped = id
	weapon_unequipped = id.is_empty()
	save_game()
	return true


## 무기 뽑기에 들어가는 무기 — 만렙이 아닌 것.
func weapon_pool() -> Array[String]:
	var out: Array[String] = []
	for id in _WPN.IDS:
		if int(weapon_copies.get(id, 0)) < _WPN.copies_max() and not is_package_gear(id):
			out.append(id)
	return out


## 장비 뽑기에 들어가는 장비 전부 (만렙 여부와 상관없이) — 패키지 전용 장비를 뺀 것.
func gacha_gears() -> Array[String]:
	var out: Array[String] = []
	for id in _WPN.IDS:
		if not is_package_gear(id):
			out.append(id)
	return out


# --- 상점 주간 패키지 (docs/systems/package.md) -------------------------------------

const _PKG := preload("res://core/scripts/packages.gd")
## 2주 단위 캐릭터 서비스 (2026-12-14 원더) — 2026-12-21 부터 패키지·보상 냥이·뽑기 냥이를 이 표가 정한다.
const _PLAN := preload("res://core/scripts/service_plan.gd")


## 그 주(기간)에 2주 단위 서비스 표를 쓰는가 — 모바일만 (PC 는 보류 중이라 예전 규칙).
func plan_on(week := -1) -> bool:
	return mobile_rules() and _PLAN.on(Ranks.week_id() if week < 0 else week)


## 패키지로만 파는 냥이인가 — 뽑기·픽업·선택 뽑기 풀에서 늘 빠진다.
func is_package_cat(id: String) -> bool:
	if plan_on():
		return _PLAN.status(id, Ranks.week_id()) == _PLAN.STATUS_PACKAGE
	return str(get_cat(id).get("char", "")) in CustomCat.PACKAGE_CHARS


## 패키지로만 얻는 장비인가 — 참이면 장비 뽑기 풀에서 빠진다. 지금은 늘 거짓(Packages.GEAR_ONLY,
## 2026-12-10 원더: 장비 뽑기에 모든 장비).
func is_package_gear(id: String) -> bool:
	return _PKG.GEAR_ONLY and id in _PKG.GEARS


## 이번 주(week_offset 0)·다음 주(1) 패키지 대상 id. kind = Packages.KIND_CAT / KIND_GEAR.
func package_item(kind: String, week_offset := 0) -> String:
	var week := _PLAN.shift(Ranks.week_id(), week_offset)
	if plan_on(week):
		return _PLAN.package_cat(week) if kind == _PKG.KIND_CAT else _PLAN.package_gear(week)
	return _PKG.cat_at(week) if kind == _PKG.KIND_CAT else _PKG.gear_at(week)


func package_buys(id: String) -> int:
	return clampi(int(pkg_buys.get(id, 0)), 0, _PKG.BUY_MAX)


## 그 대상의 지금 단계와 최대 단계 [지금, 최대] (냥이 0~4 · 장비 0~4).
func package_grade(kind: String, id: String) -> Array:
	if kind == _PKG.KIND_CAT:
		# 냥이는 카드로 갈 수 있는 단계다(2026-12-11 직접 업그레이드 — 실제 단계는 캐릭터 화면에서 올린다)
		return [cat_grade_ready(id), GRADE_MAX]
	return [weapon_level_ready(id), _WPN.LV_MAX]  # 카드로 갈 수 있는 단계 (실제 단계는 장비 화면에서 올린다)


## 그 대상의 지금 카드 수와 최대 단계까지 필요한 카드 수 [지금, 최대] (냥이·장비 모두 최대 151).
func package_cards(kind: String, id: String) -> Array:
	if kind == _PKG.KIND_CAT:
		return [cat_copies(id), copies_max()]
	return [int(weapon_copies.get(id, 0)), _WPN.copies_max()]


## 카드 count 장일 때의 단계.
func _package_grade_at(kind: String, count: int) -> int:
	if kind == _PKG.KIND_GEAR:
		return _WPN.level_of(count)
	var grade := 0
	for need in GRADE_COPIES:
		if count < need:
			break
		count -= need
		grade += 1
	return grade


## 패키지 회차 — 냥이와 장비가 다르다.
## · 냥이 = 목표 단계 (2026-12-15 원더 "이미 소유하고 있으면 카드가 오버"): n회차는 카드 합계를 Packages.cards_total(n)
##   (11·51·151장 = 2·3·4단계)까지 채운다. 이미 닿은 회차는 건너뛰고("have"), 지금 회차는 모자란 장수만 준다.
##   (냥이는 첫 판매가 패키지라 늘 0장에서 사서 결과는 11·40·100장 그대로다.)
## · 장비 = 고정 장수 + 넘친 카드는 캔 (2026-12-15 원더 "넘치는 카드는 캔으로 돌려주도록"): 장비는 10종 안쪽이
##   기간마다 돌아오고 뽑기로도 모이므로, 몇 장을 가졌든 n번째 구매는 늘 11·40·100장이고 최대(151장)를 넘는
##   몫은 1장당 캔 1개(PKG_REFUND_CANS)로 돌려준다 — 낸 값어치가 누구에게나 같다.
const PKG_REFUND_CANS := 1


## 지금 차례 회차 (1~3). 더 살 회차가 없으면 BUY_MAX + 1.
func package_tier(kind: String) -> int:
	var id := package_item(kind)
	if kind == _PKG.KIND_GEAR:
		return package_buys(id) + 1
	var have := int(package_cards(kind, id)[0])
	for n in range(1, _PKG.BUY_MAX + 1):
		if have < _PKG.cards_total(n):
			return n
	return _PKG.BUY_MAX + 1


## 지금 사면 받는 카드 장수 (장비는 넘쳐 캔이 되는 몫까지 센 표 값). 더 살 수 없으면 -1.
func package_next_cards(kind: String) -> int:
	var n := package_tier(kind)
	if n > _PKG.BUY_MAX:
		return -1
	if kind == _PKG.KIND_GEAR:
		return _PKG.cards_at(n)
	return _PKG.cards_total(n) - int(package_cards(kind, package_item(kind))[0])


## 지금 사면 최대 단계를 넘어 캔으로 돌려받는 카드 수 (장비만, 냥이는 0).
func package_next_refund(kind: String) -> int:
	var give := package_next_cards(kind)
	if give < 0 or kind != _PKG.KIND_GEAR:
		return 0
	var c := package_cards(kind, package_item(kind))
	return maxi(0, int(c[0]) + give - int(c[1]))


## 지금 사면 카드를 받은 뒤의 단계 (더 살 수 없으면 -1).
func package_next_grade(kind: String) -> int:
	var give := package_next_cards(kind)
	if give < 0:
		return -1
	var c := package_cards(kind, package_item(kind))
	return _package_grade_at(kind, mini(int(c[0]) + give, int(c[1])))


## 상점 패키지 카드의 3단계 표 (2026-12-15 원더 "구매 3단계마다 몇 장씩 얼마에 판매되는지 정확히").
## 회차마다 {"n": 1~3, "cards": 그 회차에 받는 장수, "refund": 넘쳐 캔으로 돌려받는 장수, "grade": 받은 뒤 단계,
## "state"}. state: "done"(산 회차) · "have"(냥이만 — 이미 모은 카드로 닿아 살 필요 없는 회차) · "now"(지금 사면
## 이 회차) · "next"(그 뒤 회차 — 앞 회차를 다 산 것으로 치고 센다).
func package_steps(kind: String) -> Array:
	var id := package_item(kind)
	var c := package_cards(kind, id)
	var have := int(c[0])
	var top := int(c[1])
	var bought := package_buys(id)
	var tier := package_tier(kind)
	var gear := kind == _PKG.KIND_GEAR
	var out: Array = []
	for n in range(1, _PKG.BUY_MAX + 1):
		if n < tier:
			out.append({"n": n, "cards": _PKG.cards_at(n), "refund": 0, "grade": n + 1,
					"state": "done" if n <= bought else "have"})
			continue
		var give := _PKG.cards_at(n)
		if not gear and n == tier:
			give = _PKG.cards_total(n) - have
		var refund := maxi(0, have + give - top) if gear else 0
		have = mini(have + give, top)
		out.append({"n": n, "cards": give, "refund": refund, "grade": _package_grade_at(kind, have),
				"state": "now" if n == tier else "next"})
	return out


## 결제가 확정된 패키지 하나를 준다 — 냥이는 지금 회차 목표까지 모자란 카드, 장비는 표 값 장수(넘친 몫은 캔).
## 산 기록은 가장 높이 산 회차. 반환 {"id", "cards", "refund", "grade", "fresh"}
## (줄 것이 없으면 빈 사전 — 그래도 덤 재화는 Bm 이 준다). cards 는 실제로 더한 장수다.
func grant_package(kind: String) -> Dictionary:
	var id := package_item(kind)
	var give := package_next_cards(kind)
	if give < 0:
		return {}
	var refund := package_next_refund(kind)
	give -= refund
	var fresh := int(package_grade(kind, id)[0]) == 0
	pkg_buys[id] = maxi(package_buys(id), package_tier(kind))
	if kind == _PKG.KIND_CAT:
		_pin_level(id)
		copies[id] = maxi(0, int(copies.get(id, 0))) + give
	else:
		_pin_weapon(id)
		weapon_copies[id] = int(weapon_copies.get(id, 0)) + give
	if refund > 0:
		add_cans(refund * PKG_REFUND_CANS, false)
	if kind == _PKG.KIND_GEAR and fresh:
		auto_equip_weapon(id)
	save_game()
	if kind == _PKG.KIND_CAT:
		EventBus.cat_collected.emit(id, cat_copies(id))
	return {"id": id, "cards": give, "refund": refund, "grade": int(package_grade(kind, id)[0]), "fresh": fresh}


## 산 횟수만큼의 카드를 다시 맞춘다 — 게임 초기화 뒤·세이브를 읽은 뒤 (산 것은 사라지지 않는다).
## 적어도 산 카드 합계(11·51·151장)는 갖고 있게 한다(이미 많으면 그대로).
func apply_package_grades() -> void:
	for id in pkg_buys:
		var n := package_buys(str(id))
		if n <= 0:
			continue
		var kind := _PKG.KIND_GEAR if str(id) in _PKG.GEARS else _PKG.KIND_CAT
		if kind == _PKG.KIND_CAT and not has_cat(str(id)):
			continue
		var want := _PKG.cards_total(n)
		if kind == _PKG.KIND_CAT:
			_pin_level(str(id))
			copies[id] = maxi(int(copies.get(id, 0)), want - free_copies(str(id)))
		else:
			_pin_weapon(str(id))
			weapon_copies[id] = maxi(int(weapon_copies.get(id, 0)), want)


func weapon_capacity() -> int:
	var left := 0
	for id in weapon_pool():
		left += _WPN.copies_max() - int(weapon_copies.get(id, 0))
	return left


## 무기를 n장 뽑는다 (통조림 캔, 2026-12-13 원더 — 예전 골드). 반환 [{"id", "fresh", "lv_up", "lv"}], 못 사면 빈 배열.
## 처음 얻은 무기는 맨손이면 바로 장착한다.
func draw_weapons(n: int, free := false) -> Array:
	n = mini(clampi(n, 1, _WPN.GACHA_BULK), weapon_capacity())
	if n <= 0:
		return []
	var paid := 0 if free else _WPN.price(n)
	if not spend_cans(paid):
		return []
	var out: Array = []
	for i in n:
		var pool := weapon_pool()
		if pool.is_empty():
			break
		var id: String = pool[randi() % pool.size()]
		var before := weapon_level(id)
		_pin_weapon(id)
		weapon_copies[id] = int(weapon_copies.get(id, 0)) + 1
		var after := weapon_level(id)
		out.append({"id": id, "fresh": before == 0, "lv_up": after > before and before > 0, "lv": after})
		if before == 0:
			auto_equip_weapon(id)
	if out.size() < n and not free:
		cans += paid - (_WPN.price(out.size()) if out.size() > 0 else 0)
	save_game()
	return out


## 필요 수가 2배가 되기 전(1·5·20·50) 저장을 지금 기준(1·10·40·100)으로 옮긴다 — 합류한 한 마리를 뺀
## 나머지를 2배로 늘려 단계와 진행 비율이 그대로 남는다 (예: 2단계 7/20 → 2단계 14/40).
func _copies_doubled(old: Dictionary) -> Dictionary:
	var out := {}
	for k in old:
		var total := int(old[k]) + free_copies(str(k))  # 공짜 한 마리 포함
		out[k] = maxi(0, (1 + (total - 1) * 2 if total > 0 else 0) - free_copies(str(k)))
	return out


## 키캡(A~Z) 시절 저장을 마릿수로 옮긴다 (2026-12-04). 단계는 그대로 지키고
## (한 바퀴 = 한 단계), 돌던 바퀴의 진행(n/26)은 다음 단계 필요 수에 같은 비율로 옮긴다.
## 키캡이 한 장이라도 있던 잠긴 냥이는 한 마리로 쳐서 바로 합류한다.
func _copies_from_keycaps(caps: Variant) -> Dictionary:
	var out := {}
	if not (caps is Dictionary):
		return out
	for k in caps:
		var id := str(k)
		var per: Variant = caps[k]
		if not (per is Dictionary) or not has_cat(id) or is_custom_cat(id):
			continue
		var sets := 99
		for i in 26:
			sets = mini(sets, int(per.get(char(65 + i), 0)))
		var ring := 0
		for i in 26:
			if int(per.get(char(65 + i), 0)) > sets:
				ring += 1
		var grade := mini(sets + free_copies(id), GRADE_MAX)
		var total := 0
		for i in grade:
			total += GRADE_COPIES[i]
		if grade < GRADE_MAX:
			var need: int = GRADE_COPIES[grade]
			if grade == 0:
				total += 1 if ring > 0 else 0
			else:
				total += mini(int(floor(ring / 26.0 * need)), need - 1)
		var n := total - free_copies(id)
		if n > 0:
			out[id] = n
	return out


# --- 캡슐 뽑기 (상점) ------------------------------------------------------------
## 인게임 드랍은 없다 — 냥이는 상점에서 뽑는다. 뽑기는 세 종류이고, 종류 하나가
## 풀·값·재화를 한꺼번에 정한다 (GACHA_RANDOM / GACHA_PICK / GACHA_CAN).


## 이 뽑기가 캔으로 사는가 (거짓이면 골드). 장비 뽑기는 2026-12-13부터 캔.
func gacha_uses_cans(mode: int) -> bool:
	return mode == GACHA_CAN or mode == GACHA_PICK or mode == GACHA_GEAR


## 캐릭터 뽑기가 주간 냥이만 담는가 — 모바일만 (PC 는 예전처럼 뽑기 냥이 전부).
func weekly_gacha_on() -> bool:
	return mobile_rules()


## week_offset 주(0 = 이번 주, 1 = 다음 주)의 캐릭터 뽑기 냥이 — 만렙 여부와 상관없이, 차례 순서.
## pickup_rotation 이 GACHA_WEEK_SIZE 마리보다 적으면 전부.
func gacha_week_cats(week_offset := 0) -> Array[String]:
	return gacha_week_cats_at(_PLAN.shift(Ranks.week_id(), week_offset))


func gacha_week_cats_at(week: int) -> Array[String]:
	if plan_on(week):
		return _PLAN.gacha_cats(week)  # 2주 단위 뽑기 그룹 (service_plan.gd)
	var ids := pickup_rotation(week)
	if ids.size() <= GACHA_WEEK_SIZE:
		return ids
	var out: Array[String] = []
	var start := posmod(week * GACHA_WEEK_STEP, ids.size())
	for i in GACHA_WEEK_SIZE:
		out.append(ids[(start + i) % ids.size()])
	return out


## 주간 픽업 차례 — 뽑기 냥이 전부를 고정 씨앗으로 섞은 순서.
## 출시 냥이가 늘면(LATER_CHARS에서 빠지면) 차례도 다시 섞인다.
## week(-1 = 이번 주)가 BATTLE_SPLIT_WEEK 전이면 대전 냥이까지 넣은 예전 순서 — 대전 냥이를 나눈 주의
## 픽업을 바꾸지 않으려고. 그 뒤 주(모바일)는 대전 냥이를 뺀 냥이들만 섞는다.
func pickup_rotation(week := -1) -> Array[String]:
	if week < 0:
		week = Ranks.week_id()
	var split := battle_cats_on() and week >= BATTLE_SPLIT_WEEK
	var ids: Array[String] = []
	for cat in design_cats():
		if split and str(cat.id) in BATTLE_CATS:
			continue
		if str(cat.id) in _PLAN.NEW_CATS:
			continue  # 2주 단위 신규 냥이는 예전 차례에 넣지 않는다 (예전 주의 차례가 바뀌지 않게)
		if str(get_cat(str(cat.id)).get("char", "")) in CustomCat.PACKAGE_CHARS:
			continue  # 패키지 전용 냥이는 픽업에 서지 않는다 (예전에도 미출시라 빠져 있었다 — 순서 그대로)
		ids.append(str(cat.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = PICKUP_SEED
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	return ids


## 선택 뽑기의 픽업 냥이 — week_offset 0 = 이번 주, 1 = 다음 주.
## 이번 주 픽업이 바뀌기까지 남은 초 (월요일 00:00 KST).
func pickup_left_sec() -> int:
	var now := int(Time.get_unix_time_from_system())
	return maxi(_PLAN.end_unix(Ranks.week_id()) - now, 0)  # 2026-12-21 부터 2주 기간 끝


func pickup_cat(week_offset := 0) -> String:
	return pickup_cat_at(_PLAN.shift(Ranks.week_id(), week_offset))


## week 주의 픽업 냥이 (테스트가 주를 골라 본다).
func pickup_cat_at(week: int) -> String:
	var ids := pickup_rotation(week)
	if ids.is_empty():
		return ""
	return ids[posmod(week, ids.size())]


# --- 대전 보상 냥이 ----------------------------------------------------------------


## 대전 냥이를 뽑기와 나누는가 — 대전이 있는 모바일만.
func battle_cats_on() -> bool:
	return mobile_rules()


## 뽑기에서 빠지고 대전으로만 모으는 냥이인가 (PC 에서는 늘 거짓).
func is_battle_cat(id: String) -> bool:
	if plan_on():
		return _PLAN.status(id, Ranks.week_id()) == _PLAN.STATUS_REWARD
	return battle_cats_on() and id in BATTLE_CATS


## 이번 주(week_offset 0) · 다음 주(1) 대전 냥이.
func battle_cat(week_offset := 0) -> String:
	return battle_cat_at(_PLAN.shift(Ranks.week_id(), week_offset))


func battle_cat_at(week: int) -> String:
	if plan_on(week):
		return _PLAN.reward_cat(week)  # 2주 단위: 지난 기간 신규 냥이 (service_plan.gd)
	if BATTLE_CATS.is_empty():
		return ""
	return BATTLE_CATS[posmod(week - BATTLE_ANCHOR_WEEK, BATTLE_CATS.size())]


## 뽑기에 들어가는 냥이 (만렙 여부와 상관없이) — 출시 디자인 냥이에서 대전 냥이를 뺀 것.
func gacha_cats() -> Array:
	var out: Array = []
	for cat in design_cats():
		if not is_battle_cat(str(cat.id)) and not is_package_cat(str(cat.id)) and not is_later_cat(str(cat.id)):
			out.append(cat)
	return out


## 캡슐을 n장 뽑는다. mode가 풀과 재화를 정한다:
##  · GACHA_RANDOM — 골드. 냥이 전체에서 균등 랜덤
##    (잠긴 냥이 포함 — 아무나 먼저 완성한 순서대로 합류한다).
##  · GACHA_PICK — 캔(장당 1). 이번 주 픽업 냥이가 PICKUP_RATE, 나머지는 RANDOM 풀.
##  · GACHA_CAN — [없앰] 풀이 늘 비어 아무것도 안 나온다.
## 뽑을 때마다 풀에서 만렙 냥이를 걸러 낸다(버려지는 캡슐 없음). 남은 마릿수보다
## 많이 부르면 남은 만큼으로 줄여서(그 장수 값만) 뽑는다.
## 반환: [{"cat": id, "fresh": 처음 나온 냥이인가, "grade_up": 이 캡슐로 단계가 올랐는가}, ...]
## 재화가 모자라거나 풀이 비면 빈 배열.
## free = 값을 받지 않는다 (하루 한 번 무료 10장 — `Bm.claim_free_gacha()`만 쓴다).
func draw_cats(n: int, mode: int = GACHA_RANDOM, free := false) -> Array:
	n = mini(clampi(n, 1, GACHA_MAX), gacha_capacity(mode))
	if n <= 0:
		return []
	var cans_mode := gacha_uses_cans(mode)
	var paid := 0 if free else gacha_price(n, mode)
	if not (spend_cans(paid) if cans_mode else spend_gold(paid)):
		return []
	var out: Array = []
	for i in n:
		# 방금 만렙이 된 냥이는 다음 장부터 빠진다.
		var pool := gacha_pool(mode)
		if pool.is_empty():
			break
		var cat_id := _roll_gacha_cat(pool, mode)
		var before := cat_grade(cat_id)
		add_copy(cat_id, false)
		out.append({"cat": cat_id, "fresh": before == 0,
				"grade_up": cat_grade(cat_id) > before})
	# 풀이 도중에 비면 부른 장수보다 적게 나온다 — 못 받은 몫은 돌려준다.
	if out.size() < n:
		var due := gacha_price(out.size(), mode) if not (free or out.is_empty()) else 0
		if cans_mode:
			cans += paid - due
		else:
			gold += paid - due
	gacha_drawn += out.size()
	save_game()
	Achv.check()  # 첫 캡슐·단계·누적 뽑기 업적
	return out


## 캡슐 한 알의 냥이. 선택 뽑기는 픽업 냥이(풀 맨 앞)가 PICKUP_RATE,
## 나머지는 다른 냥이들 중 균등 (다른 냥이가 없으면 픽업 냥이).
func _roll_gacha_cat(pool: Array[String], mode: int) -> String:
	if mode == GACHA_PICK:
		var pick := pickup_cat()
		if pick in pool:
			var others := pool.filter(func(id: String) -> bool: return id != pick)
			if others.is_empty() or randf() < PICKUP_RATE:
				return pick
			return str(others[randi() % others.size()])
	return pool[randi() % pool.size()]


## 선택 뽑기에서 냥이 한 마리가 캡슐에 나올 확률 (확률 표시용). 풀에 없으면 0.
func gacha_odds(id: String, mode: int = GACHA_RANDOM) -> float:
	var pool := gacha_pool(mode)
	if not id in pool:
		return 0.0
	if mode == GACHA_PICK:
		var pick := pickup_cat()
		var others := pool.size() - (1 if pick in pool else 0)
		if pick in pool:
			if others == 0:
				return 1.0
			return PICKUP_RATE if id == pick else (1.0 - PICKUP_RATE) / others
	return 1.0 / pool.size()


## 이번 뽑기에서 캡슐에 들어가는 냥이들 — 어느 쪽이든 **아직 만렙이 아닌**
## 냥이만 들어간다 (다 모은 냥이는 더 뽑을 게 없다).
func gacha_pool(mode: int = GACHA_RANDOM) -> Array[String]:
	var pool: Array[String] = []
	if mode == GACHA_CAN:
		# 유니크 냥이가 없어져 캔 뽑기에는 나올 것이 없다
		return pool
	if mode == GACHA_PICK:
		# 픽업 냥이를 다 모았으면 이번 주 선택 뽑기는 닫힌다 (빈 풀).
		var pick := pickup_cat()
		if pick == "" or copies_left(pick) <= 0:
			return pool
		pool.append(pick)
		for id in gacha_pool(GACHA_RANDOM):
			if id != pick:
				pool.append(id)
		return pool
	if weekly_gacha_on():  # 모바일: 이번 주 냥이만 (2026-12-13 원더)
		for id in gacha_week_cats():
			if copies_left(id) > 0:
				pool.append(id)
		return pool
	for cat in gacha_cats():
		if copies_left(str(cat.id)) > 0:  # 단계가 아니라 모은 수 — 업그레이드를 미뤄도 다 모으면 빠진다
			pool.append(str(cat.id))
	return pool


## 이번 뽑기 풀에 남아 있는 마릿수 — 이보다 많이는 못 뽑는다.
func gacha_capacity(mode: int = GACHA_RANDOM) -> int:
	var left := 0
	for id in gacha_pool(mode):
		left += copies_left(id)
	return left


## 뽑기에 나올 수 있는 냥이인가 — 만렙(4단계)이면 빠진다.
func can_pick_gacha(id: String) -> bool:
	return copies_left(id) > 0 and not is_later_cat(id) and not is_battle_cat(id) \
			and not is_package_cat(id)


## 골드 선택 뽑기를 돌리려면 걸어 둬야 하는 냥이 수. 고를 수 있는 냥이가
## GACHA_PICK_SIZE보다 적게 남으면 그만큼만 요구한다.
func gacha_pick_need() -> int:
	var pickable := 0
	for cat in gacha_cats():
		if can_pick_gacha(str(cat.id)):
			pickable += 1
	return mini(GACHA_PICK_SIZE, pickable)


## 걸어 둔 뽑기 목록에서 만렙이 된 냥이를 걷어 낸다 (캔 뽑기의 1종도 함께).
## 바뀌면 참.
func prune_gacha_pick() -> bool:
	var kept: Array = []
	for cid in gacha_pick:
		if can_pick_gacha(str(cid)):
			kept.append(str(cid))
	var drop_can := gacha_can_pick != "" and not can_pick_gacha(gacha_can_pick)
	if kept.size() == gacha_pick.size() and not drop_can:
		return false
	gacha_pick = kept
	if drop_can:
		gacha_can_pick = ""
	save_game()
	return true


## n장 값 — GACHA_BULK장 묶음은 묶음값으로 계산하고 나머지는 낱장값이다.
## 선택 뽑기는 캔으로 산다 — 장당 PICK_CAN_PRICE캔, 묶음 할인 없음.
func gacha_price(n: int, mode: int = GACHA_RANDOM) -> int:
	n = clampi(n, 1, GACHA_MAX)
	if mode == GACHA_CAN:
		return (n / GACHA_BULK) * GACHA_CAN_BULK_PRICE \
				+ (n % GACHA_BULK) * GACHA_CAN_PRICE
	if mode == GACHA_PICK:
		return n * PICK_CAN_PRICE
	var base := (n / GACHA_BULK) * GACHA_BULK_PRICE
	base += (n % GACHA_BULK) * GACHA_PRICE
	return base


## 지금 지갑으로 살 수 있는 최대 장수 ("최대" 버튼). 묶음값이 낱장값보다 싸서
## 값이 장수에 비례하지 않으므로 위에서부터 훑는다. 남은 마릿수가 그보다 적으면
## 거기서 멈춘다. 못 사면 1.
func gacha_max_draws(mode: int = GACHA_RANDOM) -> int:
	if mode == GACHA_CAN and gacha_can_pick == "":
		return 1
	var purse := cans if gacha_uses_cans(mode) else gold
	var cap := mini(GACHA_MAX, gacha_capacity(mode))
	for n in range(cap, 1, -1):
		if gacha_price(n, mode) <= purse:
			return n
	return 1



# --- 캐릭터 커스터마이징 ----------------------------------------------------------
## 캐릭터마다 따로 저장된다. sel에는 사용자가 손댄 부위만 들어가고,
## 나머지는 그 캐릭터의 디자인 파츠가 그대로 남는다 (빈 sel = 완전 기본 상태).


func custom_sel(id: String) -> Dictionary:
	var sel: Variant = cat_custom.get(id, {})
	return sel if sel is Dictionary else {}


func custom_idx(id: String, key: String) -> int:
	return CustomCat.pick(custom_sel(id), key)


func set_custom_part(id: String, key: String, idx: int) -> void:
	# 나만의 캐릭터는 아직 사지 않은 파츠를 입을 수 없다.
	if is_custom_cat(id) and not part_unlocked(key, idx):
		return
	var sel := custom_sel(id).duplicate()
	sel[key] = idx
	cat_custom[id] = sel
	save_game()


## 아직 사지 않은 파츠를 걷어 낸 선택 (프리셋처럼 통째로 들어오는 값에 쓴다).
func owned_selection(id: String, sel: Dictionary) -> Dictionary:
	if not is_custom_cat(id):
		return sel
	var out := {}
	for raw: Variant in sel:
		var key := str(raw)
		if part_unlocked(key, int(sel[raw])):
			out[key] = int(sel[raw])
	return out


## Replaces the whole selection at once (프리셋/랜덤/초기화 buttons).
func set_custom_all(id: String, sel: Dictionary) -> void:
	if sel.is_empty():
		cat_custom.erase(id)
	else:
		cat_custom[id] = sel
	save_game()


## 디자인 캐릭터의 해금된 파츠 단계 (0=디폴트 ~ 3=꼬리까지) = 단계 - 1.
func cat_tier(id: String) -> int:
	return clampi(cat_grade(id) - 1, 0, CustomCat.TIER_MAX)


## 나중 업데이트로 미룬 냥이인가 (CustomCat.LATER_CHARS) — 목록·뽑기에서 빠진다.
## has_cat()은 계속 참이라 세이브의 마릿수·꾸미기 기록은 지워지지 않는다.
func is_later_cat(id: String) -> bool:
	return str(get_cat(id).get("char", "")) in CustomCat.LATER_CHARS or _PLAN.hidden(id, Ranks.week_id())


## 이 id의 냥이가 지금 있는가 (get_cat은 모르는 id에 첫 냥이를 돌려준다).
func has_cat(id: String) -> bool:
	for cat in CATS:
		if cat.id == id:
			return true
	var n := custom_slot_no(id)
	return n > 1 and n <= custom_slots


func get_cat(id: String) -> Dictionary:
	for cat in CATS:
		if cat.id == id:
			return cat
	var n := custom_slot_no(id)
	if n > 1 and n <= custom_slots:
		return custom_cat_def(n)
	return CATS[0]


## 나만의 캐릭터(백지 슬롯)인가 — 모으기·해금 진행이 없는 자리.
func is_custom_cat(id: String) -> bool:
	return bool(get_cat(id).get("custom", false))


# --- 커스텀 슬롯 (나만의 캐릭터 여러 자리) -------------------------------------------
## 슬롯 1은 CATS 안의 "mycat" 정의를 그대로 쓰고, 2번부터는 그 정의를 복사해
## id·이름만 바꿔 만든다 (세이브에는 열어 둔 슬롯 수 하나만 남는다).


func custom_slot_id(n: int) -> String:
	return MYCAT_ID if n <= 1 else "%s%d" % [MYCAT_ID, n]


## 이 id가 몇 번 커스텀 슬롯인가 (0 = 커스텀 슬롯이 아님).
func custom_slot_no(id: String) -> int:
	if id == MYCAT_ID:
		return 1
	if id.begins_with(MYCAT_ID):
		var tail := id.substr(MYCAT_ID.length())
		if tail.is_valid_int():
			return maxi(int(tail), 0)
	return 0


func custom_slot_ids() -> Array[String]:
	var out: Array[String] = []
	for n in range(1, custom_slots + 1):
		out.append(custom_slot_id(n))
	return out


## 슬롯 n의 캐릭터 정의. 이름에는 슬롯 번호가 붙는다 — 여기서 이미 번역해
## 실어 보내므로 호출부의 tr()은 그대로 통과한다 (언어를 바꾸면 씬이 다시 뜬다).
func custom_cat_def(n: int) -> Dictionary:
	var base: Dictionary = CATS[CATS.size() - 1]
	for cat in CATS:
		if cat.get("custom", false):
			base = cat
	var def := base.duplicate(true)
	def["id"] = custom_slot_id(n)
	if n > 1:
		def["name"] = tr("CAT_MINE_N").format({"n": n})
	return def


## 디자인 냥이 + 열어 둔 커스텀 슬롯 — 캐릭터 화면이 늘어놓는 전체 목록.
func all_cats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cat in CATS:
		if is_later_cat(str(cat.id)):
			continue  # 미출시 · 아직 차례가 안 온 2주 단위 신규 냥이
		if MYCAT_HIDDEN and is_custom_cat(str(cat.id)):
			continue
		out.append(cat)
	if MYCAT_HIDDEN:
		return out
	for n in range(2, custom_slots + 1):
		out.append(custom_cat_def(n))
	return out


func can_add_custom_slot() -> bool:
	return not MYCAT_HIDDEN and custom_slots < MYCAT_SLOT_MAX


## 새 커스텀 슬롯을 연다 — 새 슬롯 id를 돌려준다 ("" = 더 열 수 없음).
func add_custom_slot() -> String:
	if not can_add_custom_slot():
		return ""
	custom_slots += 1
	save_game()
	return custom_slot_id(custom_slots)


# --- 대표 캐릭터 (타이틀 화면에 앉는 냥이) ------------------------------------------


## 대표 캐릭터 = 플레이에 나가는 냥이 (2026-12-04 원더: 플레이 캐릭터는 대표 캐릭터 설정을 할 때 바뀐다).
## 프로필 아바타·타이틀 무대·인게임이 모두 이 냥이다. feature_cat 은 옛 세이브 호환으로만 남는다.
func featured_cat() -> String:
	return selected_cat


## 대표 캐릭터 설정 — 플레이 캐릭터가 이때 바뀐다. 대표 해제는 없다(다른 냥이를 대표로 정하면 된다).
func set_feature_cat(id: String) -> void:
	if id == "" or not is_unlocked(id) or (MYCAT_HIDDEN and is_custom_cat(id)):
		return
	feature_cat = id
	selected_cat = id
	save_game()


## 캡슐에서 나오는 디자인 냥이들 (뽑기 풀·캐릭터 목록 — 나만의 캐릭터와 미출시 냥이는 빠진다).
func design_cats() -> Array:
	var out: Array = []
	for cat in CATS:
		if not cat.get("custom", false) and not is_later_cat(str(cat.id)):
			out.append(cat)
	return out


## 디자인 캐릭터(char01…) → 그 캐릭터를 쓰는 냥이 id ("" = 없음).
func cat_id_for_char(char_id: String) -> String:
	for cat in CATS:
		if cat.get("char", "") == char_id and not cat.get("custom", false):
			return str(cat.id)
	return ""


# --- 나만의 캐릭터의 파츠 해금 ------------------------------------------------------
## 꾸미기 카탈로그는 전체 냥이 목록이 가진 파츠를 모은 것이다 (CustomCat.my_options).
##  · 어느 냥이의 파츠 → 그 냥이를 획득(해금, 등급 1)하면 그 냥이의 파츠가 전부 열린다.
##    파는 물건이 아니다 — 여는 길은 캡슐 뽑기로 그 냥이를 데려오는 것뿐.
##  · 어느 냥이에게도 없는 파츠 전용 옵션(히든 파츠) → 상점처럼 재화로 산다.
##  · 백지 몸통의 기본값과 "없음"은 처음부터 열려 있다.


## 이 출처 냥이를 획득했는가 (파츠 단계와 상관없이 합류만 하면 된다).
func _source_open(src: Dictionary) -> bool:
	var cid := cat_id_for_char(str(src.get("char", "")))
	return cid != "" and cat_grade(cid) >= 1


## 처음부터 열려 있는 옵션인가 — 백지 몸통의 기본값과 "없음"은 살 필요가 없다.
func part_free(key: String, idx: int) -> bool:
	return idx in CustomCat.free_options(key)


## 사 둔 옵션인가 (파츠 전용 옵션을 샀거나, 예전 세이브에서 산 것).
func part_owned(key: String, idx: int) -> bool:
	return idx in (parts_owned.get(key, []) as Array)


## 이 옵션을 가진 냥이 중 하나라도 획득했는가.
func part_cat_open(key: String, idx: int) -> bool:
	var srcs: Variant = CustomCat.option_sources(key, idx)
	if not srcs is Array:
		return false
	for src: Dictionary in srcs:
		if _source_open(src):
			return true
	return false


## 파츠 전용 옵션인가 — 어느 냥이에게도 없어서 사야만 열리는 것 (히든 파츠 등).
## 냥이의 파츠는 그 냥이를 획득해야 열리고, 사서 열 수는 없다.
func part_buyable(key: String, idx: int) -> bool:
	var srcs: Variant = CustomCat.option_sources(key, idx)
	return srcs is Array and (srcs as Array).is_empty() and not part_free(key, idx)


## 이 부위 옵션을 쓸 수 있는가 = 기본값 · 그 냥이를 획득 · 샀음.
func part_unlocked(key: String, idx: int) -> bool:
	return part_free(key, idx) or part_cat_open(key, idx) or part_owned(key, idx)


## 유니크 파츠인가 — 골드가 아니라 통조림 캔으로만 사는 옵션.
func part_can(key: String, idx: int) -> bool:
	return CustomCat.is_unique_option(key, idx)


## 이 옵션의 값 (0 = 이미 열려 있거나, 살 수 없는 냥이 파츠).
## 단위는 part_can()이 참이면 캔, 아니면 골드.
func part_price(key: String, idx: int) -> int:
	if part_unlocked(key, idx) or not part_buyable(key, idx):
		return 0
	var part := CustomCat.get_part(key)
	if part.is_empty():
		return 0
	if part.get("type") == "color":
		return PART_COLOR_PRICE
	var opts: Array = part.opts
	if idx < 0 or idx >= opts.size():
		return 0
	var r: int = clampi(int((opts[idx] as Dictionary).get("r", 0)), 0,
			PART_PRICES.size() - 1)
	return PART_CAN_PRICES[r] if part_can(key, idx) else PART_PRICES[r]


## 이 옵션을 지금 살 수 있는가 (파츠 전용이고, 지갑에 값이 있는가).
func can_afford_part(key: String, idx: int) -> bool:
	if not part_buyable(key, idx):
		return false
	var price := part_price(key, idx)
	return (cans if part_can(key, idx) else gold) >= price


## 파츠 전용 옵션 한 칸을 산다 (냥이 파츠거나 재화가 모자라면 false — 지갑은 그대로).
func buy_part(key: String, idx: int) -> bool:
	if part_unlocked(key, idx):
		return true
	if not part_buyable(key, idx):
		return false
	var price := part_price(key, idx)
	if not (spend_cans(price) if part_can(key, idx) else spend_gold(price)):
		return false
	var owned: Array = parts_owned.get(key, [])
	owned.append(idx)
	parts_owned[key] = owned
	save_game()
	return true


## 지금 쓸 수 있는 파츠 수 / 전체 (타일·팝업 표시용).
func my_parts_progress() -> Vector2i:
	var open := 0
	var total := 0
	for part in CustomCat.PARTS:
		var key := str(part.key)
		for i: int in CustomCat.my_options(key):
			total += 1
			if part_unlocked(key, i):
				open += 1
	return Vector2i(open, total)


## 잠긴 냥이 파츠를 여는 냥이 — {"cat": id}. 파츠 전용 옵션이면 빈 사전.
## 여러 냥이가 같은 파츠를 가지면 골드 뽑기로 데려올 수 있는 냥이를 먼저 고른다.
func part_unlock_hint(key: String, idx: int) -> Dictionary:
	var srcs: Variant = CustomCat.option_sources(key, idx)
	if not srcs is Array:
		return {}
	var best := {}
	for src: Dictionary in srcs:
		var cid := cat_id_for_char(str(src.get("char", "")))
		if cid == "":
			continue
		if best.is_empty():
			best = {"cat": cid}
	return best


## 모든 냥이가 같은 능력치 (크림 기준값).
const BASE_STATS := {"speed": 1.0, "jump": 1.0, "dash": 1.0, "weight": 1.0, "push": 2}


## Stat multiplier dictionary for a cat (speed / jump / dash / weight).
## 2026-12-05 원더: "냥이 능력치는 모두 동일하게, 일반 모드에서도" — 모바일(세로)에서는
## 어떤 냥이든 BASE_STATS 를 쓴다. PC(가로·스팀)는 보류 중이라 예전 냥이별 값을 그대로 쓴다.
## CATS[].stats 는 PC 와 기록용으로 남겨 둔다.
func cat_stats(id: String) -> Dictionary:
	if equal_stats():
		return BASE_STATS.duplicate()
	return get_cat(id).get("stats", BASE_STATS).duplicate()


## 모든 냥이가 같은 능력치인가 — 모바일 규칙이면 참(mobile_rules()).
func equal_stats() -> bool:
	return mobile_rules()


## 테스트용: -1 = 실행 환경대로, 0 = PC 규칙, 1 = 모바일 규칙.
var mobile_override := -1


## 모바일 규칙(대전·같은 능력치·대전 냥이)으로 도는가.
## 모바일 빌드(피처 태그 mobile — 안드로이드·iOS·모바일 웹)이거나 데스크톱에서 모바일을
## 흉내낼 때(--mobile, 런처의 dev_platform) 참. boot.gd 는 class_name 이 없어 경로로 읽는다.
func mobile_rules() -> bool:
	if mobile_override >= 0:
		return mobile_override == 1
	if OS.has_feature("mobile"):
		return true
	if OS.has_feature("steam"):
		return false
	var boot: Script = load("res://core/scripts/boot.gd")
	return str(boot.title_path()).begins_with("res://mobile/")


## Skin dictionary consumed by Player.paint_cat. The selected cat also
## tier_override >= 0 이면 그 파츠 단계로 그린다 (보상 열의 "이 등급에서 받는 모습").
func cat_skin(id: String, tier_override := -1) -> Dictionary:
	var cat := get_cat(id)
	var char_id := str(cat.get("char", "char01"))
	var tier := cat_tier(id) if tier_override < 0 			else clampi(tier_override, 0, CustomCat.TIER_MAX)
	var sel := custom_sel(id)
	var skin := CustomCat.build_skin(char_id, tier, sel)
	# 컨셉 시트 그림으로 그릴 수 있으면 그쪽을 쓴다. 색만 바꾼 경우엔
	# 파츠 레이어에 틴트로 얹고, 모양까지 바꿨으면 코드 렌더로 남긴다.
	if CatSprite.has(char_id) and (sel.is_empty()
			or (CatSprite.is_layered(char_id) and CustomCat.sprite_safe(sel))):
		skin["sprite"] = char_id
		skin["tier"] = tier
		skin["tints"] = CustomCat.sprite_tints(sel)
	return skin


## 잠긴 냥이용 실루엣 — 실루엣(모양)은 유지하고 색·소품만 지운다.
## tier_override >= 0 이면 그 파츠 단계의 실루엣 (보상 열의 잠긴 칩).
func cat_shadow_skin(id: String, tier_override := -1) -> Dictionary:
	var full := cat_skin(id, tier_override)
	if full.has("sprite"):
		return {"body": Color("cdd4dd"), "ear": Color("b3bcc9"), "gray": true,
				"sprite": full["sprite"], "tier": full["tier"],
				"parts": full.get("parts", {})}
	var parts: Dictionary = (full.get("parts", {}) as Dictionary).duplicate()
	parts["body_col"] = Color("cdd4dd")
	parts["ear_col"] = Color("b3bcc9")
	parts["tail_col"] = Color("b3bcc9")
	parts["foot_col"] = Color("dfe4ea")
	parts["pad_col"] = Color("b3bcc9")
	parts["eye_col"] = Color("8f98a6")
	parts["nose_col"] = Color("8f98a6")
	parts["pattern"] = "none"
	parts["cheek"] = "none"
	for k in ["head", "face", "neck", "hold", "chest", "back", "mark"]:
		parts[k] = "none"
	return {"body": parts["body_col"], "ear": parts["ear_col"], "parts": parts}


## 해금 = 그 냥이를 한 마리라도 뽑았는가 (첫 캐릭터는 처음부터).
func is_unlocked(id: String) -> bool:
	return cat_grade(id) >= 1


func select_cat(id: String) -> void:
	if not is_unlocked(id) or (MYCAT_HIDDEN and is_custom_cat(id)):
		return
	selected_cat = id
	save_game()


## 테스트가 실제 세이브를 덮어쓰지 못하게 막는 스위치. 헤드리스 테스트는
## user:// 를 실기와 공유하므로, GameState 값을 갈아 끼우는 테스트는 반드시
## 첫 줄에서 이걸 끄고 시작할 것.
var save_enabled := true


## 세이브 파일 자리 — BM 확인 모드(`?bm=test`)는 실제 세이브를 건드리지 않게 따로 쓴다.
func save_path() -> String:
	return BmTest.SAVE_PATH if BmTest.on() else SAVE_PATH


## 재화·경험치가 바뀌었음을 알린다 — 프레임 끝에 wallet_changed 한 번.
## 값을 직접 고치는 곳(Bm 결제, Account 경험치 등)은 save_game()이 대신 불러 준다.
func notify_wallet() -> void:
	if _wallet_dirty:
		return
	_wallet_dirty = true
	_emit_wallet.call_deferred()


func _emit_wallet() -> void:
	_wallet_dirty = false
	wallet_changed.emit()


func save_game() -> void:
	notify_wallet()  # 값을 직접 고치고 저장만 부르는 경로도 HUD가 따라오게
	if not save_enabled:
		return
	var text := JSON.stringify(save_dict())
	write_save_text(save_path(), text)
	CrazyGames.push_item(CrazyGames.DM_SAVE, text)  # CrazyGames 판 진행 저장(Data Module) — 그 밖엔 아무 일도 안 한다
	# 클라우드 백업은 몇 초 뒤 한 번만 올라간다 (Cloud가 디바운스한다).
	Cloud.mark_dirty()


## 세이브 파일을 안전하게 쓴다 (2026-12-17 코드리뷰): 임시 파일(<path>.tmp)에 다 쓰고 나서야
## 본 파일을 갈아 끼운다 — 쓰는 도중 앱이 꺼지거나 저장 공간이 모자라도 본 파일이 반쯤 쓰인 채 남지 않는다.
## 갈아 끼우기 전 본 파일은 <path>.bak 으로 남긴다(읽을 때 본 파일이 깨졌으면 이것을 읽는다, read_save_dict()).
## 쓴 것이 성공했는가.
static func write_save_text(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var bad := f.get_error() != OK
	f.close()
	if bad or FileAccess.get_file_as_string(tmp).length() != text.length():
		DirAccess.remove_absolute(tmp)
		return false
	var bak := path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	if DirAccess.rename_absolute(tmp, path) != OK:
		# 바꿔치기가 안 되는 파일 시스템이면 직접 쓴다(임시 파일은 다 쓴 사본으로 남는다)
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g == null:
			return false
		g.store_string(text)
		g.close()
		DirAccess.remove_absolute(tmp)
	return true


## 세이브 한 벌을 읽는다 — 본 파일이 없거나 깨졌으면(JSON 이 아님) <path>.bak, 그다음 <path>.tmp 를 읽는다.
## 셋 다 못 읽으면 null.
static func read_save_dict(path: String) -> Variant:
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if not FileAccess.file_exists(p):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
		if data is Dictionary:
			if p != path:
				push_warning("save: %s 이 깨져 %s 에서 읽었다" % [path, p])
			return data
	return null


## 세이브 한 벌 — 파일에도 이대로 들어가고 클라우드에도 이대로 올라간다.
func save_dict() -> Dictionary:
	return {
		"score": score,
		"best_height": best_height,
		"classic_best": classic_best,
		"games_played": games_played,
		"xp": xp,
		"account_level": account_level,
		"classic_level_best": classic_level_best,
		"gold_earned": gold_earned,
		"gacha_drawn": gacha_drawn,
		"achv": achv,
		"achv_claimed": achv_claimed,
		"trophy_shown": trophy_shown,
		"height_total": height_total,
		"lines_total": lines_total,
		"revives": revives,
		"gold": gold,
		"cans": cans,
		"cans_earned": cans_earned,
		"selected_cat": selected_cat,
		"nickname": nickname,
		"nick_custom": nick_custom,
		"player_id": player_id,
		"weekly": weekly,
		"season": season,
		"weekly_claimed": weekly_claimed,
		"copies": copies,
		"copies_v": COPIES_VERSION,
		"cat_levels": cat_levels,
		"weapon_copies": weapon_copies,
		"weapon_copies_v": 2,  # 2 = 장비 단계표 1·10·40·100 (2026-12-10)
		"weapon_equipped": weapon_equipped,
		"weapon_unequipped": weapon_unequipped,
		"weapon_levels": weapon_levels,
		"pkg_buys": pkg_buys,
		"gacha_pick": gacha_pick,
		"gacha_can_pick": gacha_can_pick,
		"cat_custom": cat_custom,
		"parts_owned": parts_owned,
		"custom_slots": custom_slots,
		"feature_cat": feature_cat,
		"last_daily": last_daily,
		"gacha_intro_day": gacha_intro_day,
		"vip_until": vip_until,
		"vip_buys": vip_buys,
		"ad_counts": ad_counts,
		"play_counts": play_counts,
		"energy": energy,
		"energy_at": energy_at,
		"attend_day": attend_day,
		"day_mark": day_mark,
		"attend_streak": attend_streak,
		"attend_total": attend_total,
		"free_gacha_at": free_gacha_at,
		"iap_first": iap_first,
		"iap_orders": iap_orders,
		"starter_bought": starter_bought,
		"install_day": install_day,
		"locale": locale,
		"vol_master": vol_master,
		"vol_bgm": vol_bgm,
		"vol_sfx": vol_sfx,
		"vol_voice": vol_voice,
		"voice_on": voice_on,
		"voice_lang": voice_lang,
		"vibration": vibration,
		"voice_chat": voice_chat,
		"push_on": push_on,
		"push_asked": push_asked,
		"resolution": resolution,
		"keybinds": keybinds,
		"padbinds": padbinds,
		"touch_scheme": touch_scheme,
		"touch_games": touch_games,
		"touch_layout": touch_layout,
		"rules": rules,
		"rules_aim_default": true,
		"cloud_rev": cloud_rev,
	}


func load_game(path := save_path()) -> void:
	var data: Variant = read_save_dict(path)  # 본 파일이 깨졌으면 백업(.bak)에서 (2026-12-17)
	if data == null:
		return
	notify_wallet()  # 클라우드 복원 등으로 다시 읽으면 HUD도 새 값으로 (프레임 끝이라 다 읽은 뒤에 나간다)
	if data is Dictionary:
		score = int(data.get("score", 0))
		best_height = int(data.get("best_height", 0))
		classic_best = int(data.get("classic_best", 0))
		games_played = int(data.get("games_played", 0))
		xp = int(data.get("xp", 0))
		account_level = maxi(int(data.get("account_level", 1)), 1)
		classic_level_best = int(data.get("classic_level_best", 0))
		gold_earned = int(data.get("gold_earned", 0))
		gacha_drawn = int(data.get("gacha_drawn", 0))
		var got: Variant = data.get("achv", [])
		if got is Array:
			achv = []
			for a: Variant in got:
				var aid := str(ACHV_RENAMED.get(str(a), str(a)))
				if not aid in achv:
					achv.append(aid)
		var got_claimed: Variant = data.get("achv_claimed", [])
		achv_claimed = []
		if got_claimed is Array:
			for a: Variant in got_claimed:
				if not str(a) in achv_claimed:
					achv_claimed.append(str(a))
		trophy_shown = ["", "", ""]
		var got_shown: Variant = data.get("trophy_shown", [])
		if got_shown is Array:
			for i in mini((got_shown as Array).size(), 3):
				trophy_shown[i] = str(got_shown[i])
		height_total = int(data.get("height_total", 0))
		lines_total = int(data.get("lines_total", 0))
		revives = int(data.get("revives", 0))
		gold = int(data.get("gold", 0))
		cans = int(data.get("cans", 0))
		cans_earned = int(data.get("cans_earned", cans))
		selected_cat = str(data.get("selected_cat", "cream"))
		nickname = str(data.get("nickname", ""))
		nick_custom = bool(data.get("nick_custom", false))
		player_id = str(data.get("player_id", ""))
		var wkly: Variant = data.get("weekly", {})
		if wkly is Dictionary:
			weekly = {}
			for k in wkly:
				weekly[str(k)] = int(wkly[k])
		weekly_claimed = int(data.get("weekly_claimed", 0))
		season = {}
		var ssn: Variant = data.get("season", {})
		if ssn is Dictionary:
			for k in ssn:
				season[str(k)] = int(ssn[k])
		cloud_rev = int(data.get("cloud_rev", 0))
		copies = {}
		var saved: Variant = data.get("copies", null)
		if saved is Dictionary:
			for k in saved:
				# 저장 이후 사라진 냥이(예: 임시 캐릭터)의 몫은 버린다.
				if has_cat(str(k)) and not is_custom_cat(str(k)):
					copies[str(k)] = maxi(0, int(saved[k]))
			if int(data.get("copies_v", 1)) < 2:
				copies = _copies_doubled(copies)
		else:
			copies = _copies_from_keycaps(data.get("keycaps", {}))
		cat_levels = {}
		var lv: Variant = data.get("cat_levels", {})
		if lv is Dictionary:
			for k in lv:
				if has_cat(str(k)) and not is_custom_cat(str(k)):
					cat_levels[str(k)] = clampi(int(lv[k]), 0, GRADE_MAX)
		weapon_copies = {}
		var wc: Variant = data.get("weapon_copies", {})
		var wc_old := int(data.get("weapon_copies_v", 1)) < 2  # 예전 단계표(1·4·10·25) — 단계·진행 비율 그대로 옮긴다
		if wc is Dictionary:
			for k in wc:
				if str(k) in _WPN.IDS:
					var n := int(wc[k])
					if wc_old:
						n = _WPN.convert_old(n)
					weapon_copies[str(k)] = clampi(n, 0, _WPN.copies_max())
		weapon_levels = {}
		var wl: Variant = data.get("weapon_levels", {})
		if wl is Dictionary:
			for k in wl:
				if str(k) in _WPN.IDS:
					weapon_levels[str(k)] = clampi(int(wl[k]), 0, _WPN.LV_MAX)
		weapon_equipped = str(data.get("weapon_equipped", ""))
		if not weapon_equipped in _WPN.IDS:
			weapon_equipped = ""
		weapon_unequipped = weapon_equipped.is_empty() and bool(data.get("weapon_unequipped", false))
		var picked: Variant = data.get("gacha_pick", [])
		if picked is Array:
			gacha_pick = []
			for cid in picked:
				# 저장 이후 사라진 냥이 id는 흘려보낸다.
				var id := str(cid)
				if id in gacha_pick or not has_cat(id) or is_custom_cat(id):
					continue
				if is_later_cat(id):
					continue  # 미출시 냥이는 빠진다
				gacha_pick.append(id)
			gacha_pick.resize(mini(gacha_pick.size(), GACHA_PICK_SIZE))
		gacha_can_pick = ""  # 유니크 냥이 제거 — 예전 세이브의 캔 뽑기 지정은 버린다
		var cst: Variant = data.get("cat_custom", {})
		if cst is Dictionary:
			cat_custom = {}
			for cid in cst:
				var picks: Variant = cst[cid]
				if not picks is Dictionary:
					continue
				var sel := {}
				for k in (picks as Dictionary):
					# 카탈로그가 시트 기준으로 재편되면 사라진 부위·범위 밖 선택이
					# 남는다 — 불러올 때 정리해 저장본이 높은 값을 질질 끌지 않게 한다.
					var part := CustomCat.get_part(str(k))
					if part.is_empty():
						continue
					var idx := int((picks as Dictionary)[k])
					if idx < 0 or idx >= CustomCat.option_count(part):
						continue
					sel[str(k)] = idx
				if not sel.is_empty():
					cat_custom[str(cid)] = sel
		# 산 파츠 — 카탈로그가 바뀌어 범위를 벗어난 index는 버린다.
		parts_owned = {}
		var owned: Variant = data.get("parts_owned", {})
		if owned is Dictionary:
			for k in (owned as Dictionary):
				var part := CustomCat.get_part(str(k))
				if part.is_empty():
					continue
				var list: Variant = (owned as Dictionary)[k]
				if not list is Array:
					continue
				var keep: Array = []
				for v in (list as Array):
					var idx := int(v)
					if idx >= 0 and idx < CustomCat.option_count(part) and not idx in keep:
						keep.append(idx)
				if not keep.is_empty():
					parts_owned[str(k)] = keep
		custom_slots = clampi(int(data.get("custom_slots", 1)), 1, MYCAT_SLOT_MAX)
		# 파츠는 사야 쓸 수 있다 — 사지 않은 옵션을 입고 있던 옛 세이브는 정리한다.
		for cid: Variant in cat_custom.keys():
			if not is_custom_cat(str(cid)):
				continue
			var kept := owned_selection(str(cid), cat_custom[cid])
			if kept.is_empty():
				cat_custom.erase(cid)
			else:
				cat_custom[cid] = kept
		feature_cat = str(data.get("feature_cat", ""))
		if feature_cat != "" and (not has_cat(feature_cat) or is_later_cat(feature_cat)):
			feature_cat = ""  # 저장 이후 사라진 냥이
		last_daily = str(data.get("last_daily", ""))
		gacha_intro_day = str(data.get("gacha_intro_day", ""))
		# 결제 기록은 합친다 — 클라우드에서 받은 세이브가 산 것을 지우지 않게.
		var until := str(data.get("vip_until", ""))
		if until == "" and bool(data.get("vip", false)):
			# 예전 영구 VIP → 오늘부터 30일 (Bm보다 먼저 읽힐 수 있어 여기서 센다)
			var bm := get_node_or_null("/root/Bm")
			var day0v: String = bm.today() if bm != null else Time.get_date_string_from_system()
			until = Time.get_date_string_from_unix_time(
					int(Time.get_unix_time_from_datetime_string(day0v)) + 30 * 86400)
			vip_buys = maxi(vip_buys, 1)
		if until > vip_until:
			vip_until = until
		vip_buys = maxi(vip_buys, int(data.get("vip_buys", 0)))
		starter_bought = bool(data.get("starter_bought", false)) or starter_bought
		var pkgb: Variant = data.get("pkg_buys", {})
		if pkgb is Dictionary:
			for k in pkgb:
				pkg_buys[str(k)] = maxi(int(pkg_buys.get(str(k), 0)), clampi(int(pkgb[k]), 0, _PKG.BUY_MAX))
			apply_package_grades()
		var firsts: Variant = data.get("iap_first", [])
		if firsts is Array:
			for sku in firsts:
				if not str(sku) in iap_first:
					iap_first.append(str(sku))
		var orders: Variant = data.get("iap_orders", [])
		if orders is Array:
			var have := {}
			for o: Variant in iap_orders:
				if o is Dictionary:
					have[order_key(o)] = true
			for o: Variant in orders:
				if o is Dictionary and not have.has(order_key(o)):
					have[order_key(o)] = true
					iap_orders.append(o)
		var day0 := str(data.get("install_day", ""))
		if day0 != "" and (install_day == "" or day0 < install_day):
			install_day = day0
		free_gacha_at = int(data.get("free_gacha_at", 0))
		ad_counts = {}
		var ads: Variant = data.get("ad_counts", {})
		if ads is Dictionary:
			for k in ads:
				ad_counts[str(k)] = str(ads[k]) if str(k) == "day" else int(ads[k])
		play_counts = merge_play_counts(play_counts, data.get("play_counts", {}))
		energy = maxi(int(data.get("energy", 10)), 0)
		energy_at = int(data.get("energy_at", 0))
		# 출석은 더 늦은 날 쪽을 남긴다 — 클라우드에서 받은 세이브가 오늘 출석을 지워 두 번 받지 못하게.
		day_mark = maxs(day_mark, str(data.get("day_mark", "")))
		var ad := str(data.get("attend_day", ""))
		if ad >= attend_day:
			attend_day = ad
			attend_streak = clampi(int(data.get("attend_streak", 0)), 0, 7)
		attend_total = maxi(attend_total, int(data.get("attend_total", 0)))
		locale = str(data.get("locale", ""))
		vol_master = clampf(float(data.get("vol_master", 1.0)), 0.0, 1.0)
		vol_bgm = clampf(float(data.get("vol_bgm", 0.8)), 0.0, 1.0)
		vol_sfx = clampf(float(data.get("vol_sfx", 1.0)), 0.0, 1.0)
		vol_voice = clampf(float(data.get("vol_voice", -1.0)), -1.0, 1.0)
		voice_on = bool(data.get("voice_on", true))
		voice_lang = str(data.get("voice_lang", ""))
		if not voice_lang in ["", "ko", "en", "ja", "zh"]:
			voice_lang = ""
		vibration = clampi(int(data.get("vibration", 2)), 0, 3)
		voice_chat = bool(data.get("voice_chat", true))
		push_on = bool(data.get("push_on", true))
		push_asked = bool(data.get("push_asked", false))
		resolution = str(data.get("resolution", ""))
		touch_scheme = clampi(int(data.get("touch_scheme", TOUCH_BUTTONS)),
				TOUCH_BUTTONS, TOUCH_MAX)
		if not TOUCH_PICKER:
			touch_scheme = TOUCH_BUTTONS
		touch_layout = preload("res://core/scripts/touch_layout.gd").sanitize(data.get("touch_layout", {}))
		# 예전 저장: 간편(기본값)이었으면 새 기본인 냥이 조준으로, 기존을 골랐으면 기존 그대로.
		if data.has("rules"):
			rules = clampi(int(data.get("rules", RULES_AIM)), RULES_TURN, RULES_AIM)
			# 냥이 조준이 기본이 되기 전(2026-12-07) 저장의 턴은 예전 기본값이라 새 기본으로 옮긴다 (한 번만).
			if rules == RULES_TURN and not bool(data.get("rules_aim_default", false)):
				rules = RULES_AIM
		else:
			rules = RULES_AIM if bool(data.get("simple_rules", true)) else RULES_CLASSIC
		# 2026-12-09 원더: 설정의 규칙 고르기를 없앴다 — 예전에 다른 규칙을 골랐던 저장도 냥이 조준으로.
		rules = RULES_AIM
		touch_games = {str(TOUCH_GESTURE): maxi(0, int(data.get("gesture_games", 0)))}
		var tg: Variant = data.get("touch_games", {})
		if tg is Dictionary:
			for k in tg:
				touch_games[str(k)] = maxi(0, int(tg[k]))
		var kb: Variant = data.get("keybinds", {})
		if kb is Dictionary:
			keybinds = {}
			for k in kb:
				keybinds[str(k)] = int(kb[k])
		var pb: Variant = data.get("padbinds", {})
		if pb is Dictionary:
			padbinds = {}
			for k in pb:
				var b: Variant = pb[k]
				if b is Dictionary:
					padbinds[str(k)] = {"t": str(b.get("t", "b")), "i": int(b.get("i", 0)),
							"d": int(b.get("d", 1))}
		# 사라진 캐릭터(구버전 세이브)를 고르고 있었으면 기본냥으로 되돌린다.
		var known := false
		for cat in CATS:
			known = known or cat.id == selected_cat
		if not known or not is_unlocked(selected_cat) or is_later_cat(selected_cat) 				or (MYCAT_HIDDEN and is_custom_cat(selected_cat)):
			selected_cat = "cream"


## 두 날짜 글자("YYYY-MM-DD") 중 늦은 쪽.
static func maxs(a: String, b: String) -> String:
	return a if a >= b else b
