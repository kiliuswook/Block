extends RefCounted
## 자동 생성 — tools/stage_pack.py. 직접 고치지 말 것.
## 냥이 단계 파츠: 1단계 그림(charNN_t0.png) 위에 단계마다 얹는 파츠의 자리(캔버스 좌표)·층·보이는 단계.
## z: -1 몸 뒤 · 0 몸 위·앞발 아래(있으면 paws 를 다시 덮는다) · 1 맨 위. 그림은 shared/assets/cats/stage/<id>/.

const STAGES := {
	"char01": {"parts": [{"n": "back_3", "at": Vector2(185, 192), "z": -1, "tiers": [3]}, {"n": "mid_1", "at": Vector2(87, 207), "z": 0, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(84, 7), "z": 1, "tiers": [2, 3]}], "paws": Vector2(23, 211)},
	"char02": {"parts": [{"n": "back_3", "at": Vector2(200, 156), "z": -1, "tiers": [3]}, {"n": "mid_1", "at": Vector2(108, 187), "z": 0, "tiers": [1, 2, 3]}, {"n": "front_1", "at": Vector2(157, 182), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(50, 107), "z": 1, "tiers": [2, 3]}], "paws": Vector2(23, 211)},
	"char03": {"parts": [{"n": "back_3", "at": Vector2(164, 222), "z": -1, "tiers": [3]}, {"n": "mid_2", "at": Vector2(76, 208), "z": 0, "tiers": [2, 3]}, {"n": "front_1", "at": Vector2(20, 54), "z": 1, "tiers": [1, 2, 3]}], "paws": Vector2(23, 211)},
	"char04": {"parts": [{"n": "back_3", "at": Vector2(167, 199), "z": -1, "tiers": [3]}, {"n": "mid_2", "at": Vector2(88, 184), "z": 0, "tiers": [2, 3]}, {"n": "front_1", "at": Vector2(26, 51), "z": 1, "tiers": [1, 2, 3]}], "paws": Vector2(23, 212)},
	"char05": {"parts": [{"n": "back_3", "at": Vector2(198, 156), "z": -1, "tiers": [3]}, {"n": "mid_2", "at": Vector2(88, 199), "z": 0, "tiers": [2, 3]}, {"n": "front_1", "at": Vector2(58, 5), "z": 1, "tiers": [1, 2, 3]}], "paws": Vector2(23, 211)},
	"char06": {"parts": [{"n": "back_3", "at": Vector2(194, 173), "z": -1, "tiers": [3]}, {"n": "mid_2", "at": Vector2(92, 204), "z": 0, "tiers": [2, 3]}, {"n": "mid_1", "at": Vector2(96, 173), "z": 0, "tiers": [1, 2, 3]}], "paws": Vector2(23, 211)},
	"char08": {"parts": [{"n": "back_3", "at": Vector2(285, 231), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(99, 76), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(152, 257), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char10": {"parts": [{"n": "back_3", "at": Vector2(293, 225), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(98, 143), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(269, 64), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char11": {"parts": [{"n": "back_3", "at": Vector2(288, 240), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(93, 89), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(139, 236), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char13": {"parts": [{"n": "back_3", "at": Vector2(302, 232), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(154, 85), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(74, 240), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char17": {"parts": [{"n": "back_3", "at": Vector2(291, 236), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(108, 93), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(143, 257), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char22": {"parts": [{"n": "back_3", "at": Vector2(283, 225), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(155, 102), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(137, 252), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char24": {"parts": [{"n": "back_3", "at": Vector2(288, 129), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(94, 124), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(99, 251), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char26": {"parts": [{"n": "back_3", "at": Vector2(288, 234), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(74, 94), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(154, 254), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char27": {"parts": [{"n": "back_3", "at": Vector2(295, 227), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(174, 79), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(158, 271), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char28": {"parts": [{"n": "back_3", "at": Vector2(293, 222), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(139, 118), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(75, 235), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char33": {"parts": [{"n": "back_3", "at": Vector2(293, 232), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(146, 111), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(148, 264), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char34": {"parts": [{"n": "back_3", "at": Vector2(290, 228), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(96, 113), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(155, 266), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char38": {"parts": [{"n": "back_3", "at": Vector2(292, 245), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(140, 97), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(146, 246), "z": 1, "tiers": [2, 3]}], "paws": null},
	"char44": {"parts": [{"n": "back_3", "at": Vector2(293, 217), "z": -1, "tiers": [3]}, {"n": "front_1", "at": Vector2(151, 81), "z": 1, "tiers": [1, 2, 3]}, {"n": "front_2", "at": Vector2(150, 242), "z": 1, "tiers": [2, 3]}], "paws": null},
}
