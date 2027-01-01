extends RefCounted
# Centres in reviewed part coordinates, before head movement.
const CENTRES := {
	1:[34,141],2:[37,140],3:[35,142],4:[37,142],5:[36,142],6:[39,142],
	7:[45,142],8:[40,145],9:[45,147],10:[45,146],11:[38,142],13:[51,146],
	16:[38,148],17:[39,151],21:[39,151],22:[39,150],24:[39,151],26:[39,151],
	27:[37,147],28:[39,151],33:[41,151],34:[42,150],38:[48,130],44:[44,136],50:[36,142]
}

const blink_style:=2
static var previous := false

static func paint(ci: CanvasItem, idx: int, offset: Vector2, amount: float, shades := false, blink := false) -> void:
	var pair: Array = CENTRES.get(idx,[])
	if pair.is_empty():
		var eyes:=preload("res://core/scripts/pieces235.gd").slot("char%02d"%idx,"Cat_Eyes_Color")
		if eyes.is_empty():return
		var a:Dictionary=eyes.tiles[0]
		pair=[roundi(float(a.w)*0.38),roundi(float(a.y)+float(a.h)/2)]
	# 15 is the approved closed expression. Keep the 235 eye line, independent of eye width.
	if not previous:
		var eye := preload("res://core/scripts/pieces235.gd").slot("char%02d"%idx,"Cat_Eyes_Color")
		var y := 145
		if not eye.is_empty():
			var rect:Dictionary=eye.tiles[0]
			y=clampi(roundi(float(rect.y)+float(rect.h)*0.5),141,145)
		pair=[38,y]
		match idx:
			2: pair=[36,141] if shades else [38,141]
			6: pair=[36,141]
			13,15: pair=[38,145]
			37: pair=[37,141]
			27: pair=[37,147]
	for side in [-1,1]:
		var pos := offset + Vector2(125 + side*pair[0],pair[1])
		if blink and blink_style>0:
			var half:float=10.5
			var thick:float=5.0
			pos.y+=2
			if idx==27:
				ci.draw_rect(Rect2(pos-Vector2(half,2.5),Vector2(2*half,5)),Color("08daca"))
				continue
			for rim in [true,false]:
				if rim and idx not in [2,10]:continue
				var tint:=Color("fff9eb") if rim else Color("171f44")
				var size:=thick+(3.5 if rim else 0.0)
				var d:=Vector2(half-size/2,0)
				ci.draw_line(pos-d,pos+d,tint,size,true)
				for end in [pos-d,pos+d]:ci.draw_circle(end,size/2,tint,true,-1,true)
			continue
		if idx == 27:
			for j in 5:
				var point := Vector2((abs(j-2)-1)*side*6,(j-2)*5*amount)
				ci.draw_rect(Rect2(pos+point-Vector2(3,3),Vector2(6,6)),Color("08daca"))
			continue
		var light := idx in [2,10]
		for rim in [true,false]:
			if rim and (not light or shades):
				continue
			var ink := Color("fff9eb") if rim or shades else Color("161316")
			var width := 10.0 if rim else 5.5
			var mid := pos - Vector2(side*9,0)
			for dy in [-1,1]:
				var end := pos + Vector2(side*10,dy*9*amount)
				ci.draw_line(mid,end,ink,width,true)
				ci.draw_circle(end,width*0.5,ink,true,-1,true)
			ci.draw_circle(mid,width*0.5,ink,true,-1,true)
