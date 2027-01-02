extends RefCounted
## Shared 354-unit level and tier artwork. A zero duration holds the solo reward for confirmation.
const Finish := preload("res://mobile/ui/meadow_finish.gd")
const ResultFx := preload("res://core/scripts/result_fx.gd")
const LEVEL_COINS := 18

static func ribbon(p: Finish,y: float,w: float,h: float,title: String,fs: int) -> void:
	var x := 177.0-w/2
	for side in [-1,1]:
		var pt := Vector2(177+side*w/2,y+6)
		var strip := PackedVector2Array()
		for v in [Vector2(-17,-10),Vector2(21,-14),Vector2(13,1),Vector2(23,15),Vector2(-16,12)]:
			strip.append(pt+v*Vector2(side,1))
		p.ci.draw_colored_polygon(strip,Color("ff9c16"))
		strip.append(strip[0])
		p.ci.draw_polyline(strip,Finish.Ink,3,true)
	p.box(x,y-h/2+4,w,h,12,Finish.Ink)
	p.box(x,y-h/2,w,h,12,Color("ffac00"),3)
	p.box(x+3,y-h/2+3,w-6,h-10,9,Finish.Sun)
	p.box(x+12,y-h/2+4,w-24,2,1,Color("ffffba"))
	p.text(title,x+8,y-2,w-16,fs)

static func rays(p: Finish,at: Vector2,rad: float,t: float,a: float) -> void:
	for i in 16:
		var j := t*.45+i*TAU/16
		var r := rad*(1.0 if i%2 else .78)
		p.ci.draw_polygon(PackedVector2Array([at,at+Vector2.from_angle(j-.085)*r,at+Vector2.from_angle(j+.085)*r]),PackedColorArray([Color("fff594",a),Color("fff594",0),Color("fff594",0)]))

# 궤적과 표시액에 같은 시계를 사용한다. 낮은 FPS에서 여러 개가 한꺼번에 닿아도 합계는 같다.
static func _coin_variation(i: int) -> float:
	return fmod((i / 2) * .618 + (.11 if i % 2 else 0.0), 1.0)


static func coin_flight(i: int, t: float) -> float:
	return (t - .17 - .068 * (i / 2)) / (.86 + .2 * _coin_variation(i))


static func _draw_level_coins(p: Finish, t: float) -> float:
	var base := p.xf
	var impact := 0.0
	for i in LEVEL_COINS:
		var k := coin_flight(i, t)
		if k <= 0 or k >= 1.14:
			continue
		var side := -1 if i % 2 == 0 else 1
		if k >= 1:
			var flash := ResultFx.pulse((k - 1) / .14)
			impact = maxf(impact, flash)
			p.icon("art_sparkle.png", 177 + side * 88, 193, 23 * flash)
			continue
		var v := _coin_variation(i)
		var arc := Vector2(52 + 22 * v, 100 + 41 * v)
		var pos := Vector2(177 + side * (45 + 43 * k + arc.x * sin(PI * k)), 142 + 56 * k - arc.y * sin(PI * k))
		var velocity := Vector2(side * (43 + arc.x * PI * cos(PI * k)), 56 - arc.y * PI * cos(PI * k))
		var a := smoothstep(0, .13, k) * (1.0 - .55 * smoothstep(.9, 1, k))
		var spin := .23 + .77 * absf(cos(k * TAU * (1 + v) + i / 2))
		var tail := pos - velocity.normalized() * a * (12 + 13 * v)
		p.ci.draw_line(tail, pos, Color("ffd141", .66 * a), 3, true)
		if (i / 2) % 2 == 0:
			p.icon("art_sparkle.png", tail.x, tail.y, 10 * a)
		p.xf = base.translated_local(pos).rotated_local(side * (k * 2 + v)).scaled_local(Vector2(spin, 1))
		p.reset()
		p.icon("coin.png", 0, 0, (15 + 12 * v) * a)
		p.xf = base
		p.reset()
	return impact


static func draw_level(p: Finish, t: float, amount: int, previous: int, lv: int, duration := 0.0) -> void:
	var base := p.xf
	var a := maxf(.001, smoothstep(0, .22, t))
	if duration > 0:
		a *= 1.0 - smoothstep(duration - .26, duration, t)
	var c := Vector2(177, 127)
	var pop := sin(PI * smoothstep(.26, .66, t))
	if duration > 0:
		p.box(3, 3, 348, 328, 23, Color("081442", a * .84))
	var stage := base.translated_local(c * (1 - a)).scaled_local(Vector2.ONE * a)
	p.xf = stage
	p.reset()
	rays(p, c, 181 if duration > 0 else 124, t, .86)
	var impact := _draw_level_coins(p, t)
	for i in 6:
		var side := -1 if i % 2 == 0 else 1
		var y := 70 + (i / 2) * 53 + 8 * sin(t * 5 + i)
		p.icon("art_sparkle.png", 177 + side * (87 + 16 * (i % 3)), y, 14 + 6 * sin(6 * t + i))
	p.text("레벨업!" if Finish.ko() else p.ci.tr("POP_LEVEL_UP"), 27, 26, 300, 30, Finish.Sun, 0, 3)
	var zoom := .935 * (1 + .13 * pop + .07 * ResultFx.pulse((t - .12) / .27))
	var at := c + Vector2.DOWN * 35 * (1 - smoothstep(0, .38, t))
	var star := stage.translated_local(at).scaled_local(Vector2.ONE * zoom)
	p.xf = star
	p.reset()
	p.icon("star_big.png", 0, 0, 148)
	p.text("LEVEL", -43, -9, 86, 13, Color("774108"))
	var scale_n := (1.0 + .23 * pop) * maxf(.01, smoothstep(.06, .32, t))
	p.xf = star.translated_local(Vector2(0, 13)).scaled_local(Vector2.ONE * scale_n)
	p.text("%02d" % lv, -39, 0, 78, 33, Color("542602"))
	var show_bonus := smoothstep(.29, .54, t)
	if show_bonus > 0:
		var pos := Vector2(177, 219)
		var g := show_bonus * (1 + .07 * ResultFx.pulse((t - .40) / .3))
		p.xf = stage.translated_local(pos * (1 - g)).scaled_local(Vector2.ONE * g)
		p.reset()
		ribbon(p, 219, 190, 43, "", 18)
		ResultFx.glint(p.ci, Rect2(106, 201, 142, 31), (t - .55) / .49)
		p.icon("coin.png", 129, 218, 29 + 4 * impact)
		p.text("+%d %s" % [amount, p.ci.tr("POP_REWARD_GOLD")], 148, 217, 107, 21)
		p.text("Lv. %d  →  Lv. %d" % [previous, lv], 52, 258, 250, 17, Color.WHITE)
	p.xf = base
	p.reset()
