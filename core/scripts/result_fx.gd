extends RefCounted
## 결과 카드와 레벨업 창이 각자의 그리기 좌표에서 사용하는 효과.
const Art := preload("res://core/scripts/cat_art.gd")

static func pulse(u: float) -> float:
	return sin(PI*u) if u>0.0 and u<1.0 else 0.0

static func glint(ci: CanvasItem, area: Rect2, u: float) -> void:
	if u<=0 or u>=1: return
	var w := minf(area.size.x*0.16,area.size.y*0.45)
	var x := lerpf(area.position.x+w,area.end.x-w,u)
	var top := Vector2(x+w*0.45,area.position.y)
	var bottom := Vector2(x-w*0.45,area.end.y)
	var edge := Vector2.RIGHT*w*0.55
	ci.draw_colored_polygon(PackedVector2Array([top-edge,top+edge,bottom+edge,bottom-edge]),Color(Color.WHITE,0.46*pulse(u)))

static func trail(ci: CanvasItem, start: Vector2, end: Vector2, radius: float, u: float) -> void:
	if u<=0 or u>=1: return
	for i in range(4,-1,-1):
		var t := smoothstep(0.0,1.0,u-i*0.055)
		if t<=0 or t>=1: continue
		var at := start.lerp(end,t)
		var r := radius*(1.0-i*0.17)
		Art.sparkle(ci,at,r*1.2,Color("091445",pulse(t)))
		Art.sparkle(ci,at,r,Color(Color.WHITE if i%2 else Color("ffe42a"),pulse(t)))

static func burst(ci: CanvasItem, center: Vector2, radius: Vector2, u: float) -> void:
	if u<=0 or u>=1: return
	for i in 6:
		var at := center+Vector2.from_angle((i+0.5)*TAU/6)*radius*(1.0-0.32*pow(1.0-u,3))
		var r := (5.0+i%3*1.6)*pulse(u)
		Art.sparkle(ci,at,r*1.2,Color("091445",pulse(u)))
		Art.sparkle(ci,at,r,Color(["ffe42a","ffffff","6defff"][i%3],pulse(u)))
