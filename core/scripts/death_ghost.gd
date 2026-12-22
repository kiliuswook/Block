extends Node2D
## 쓰러진 냥이의 유령 (2026-12-22 원더 "귀신 같은 고양이가 스르륵 올라가는 연출", docs/systems/cat_motion.md 7절) —
## 캣트리스 런(Games/CatTrisRun, run/run_view.gd 의 "die")과 같은 그림·시간·움직임.
## 쓰러진 자리에 남아 스스로 흐르고 사라진다. 판이 끝나 멎어도(playing = false) 끝까지 오른다.
## player.gd 가 쓰러지는 순간 판(board)의 자식으로 붙인다. class_name 없음 — preload.

const UiKit := preload("res://core/scripts/ui_kit.gd")

const LIFE := 1.4  # 유령이 떠 있는 시간 (초)
const RISE := 170.0  # 그동안 오르는 높이 (px)
const SWAY := 14.0  # 좌우로 흔들리는 폭 (px)
const WIDTH := 86.0  # 유령 그림 너비 (px)
const BITS := 14  # 흩어지는 조각 수
const BIT_LIFE := 0.6
const BIT_SPEED := 420.0
const BIT_SIZE := 14.0
const BIT_GRAVITY := 1500.0
const LAVA_COLOR := Color("ff7a2b")
const PUFF_COLOR := Color("fff3d0")

var lava := false  # 용암에 빠졌다 — 조각이 주황색
var _t := 0.0
var _bits: Array = []  # [속도, 색, 크기, 처음 각도]


func _ready() -> void:
	z_index = 5  # 블록·용암·다른 냥이 위
	# 판의 난수 순서(시드)를 건드리지 않게 따로 뽑는다
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in BITS:
		var a := rng.randf() * TAU
		_bits.append([Vector2(cos(a), sin(a) - 1.0) * BIT_SPEED * rng.randf_range(0.4, 1.0),
				(LAVA_COLOR if lava else PUFF_COLOR).lightened(rng.randf() * 0.3),
				BIT_SIZE * rng.randf_range(0.6, 1.2), rng.randf() * TAU])


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var b := _t / BIT_LIFE
	if b < 1.0:
		for e: Array in _bits:
			var s: float = e[2] * (1.0 - b * 0.6)
			var at: Vector2 = e[0] * _t + Vector2(0.0, 0.5 * BIT_GRAVITY * _t * _t)
			draw_set_transform(at, e[3] + _t * 6.0, Vector2.ONE)
			draw_rect(Rect2(-s / 2.0 - 2.0, -s / 2.0 - 2.0, s + 4.0, s + 4.0), Color(UiKit.INK, 1.0 - b))
			draw_rect(Rect2(-s / 2.0, -s / 2.0, s, s), Color(e[1], 1.0 - b * b))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tx: Texture2D = UiKit.tex("ghost_cat.png")
	if tx == null:
		return
	var u := _t / LIFE
	var h := WIDTH * tx.get_height() / tx.get_width()
	draw_texture_rect(tx, Rect2(Vector2(sin(u * 9.0) * SWAY - WIDTH / 2.0, -RISE * u - h / 2.0),
			Vector2(WIDTH, h)), false, Color(1.0, 1.0, 1.0, 1.0 - u * u))
