extends RefCounted
# Centres in reviewed part coordinates, before head movement.
const CENTRES := {
	1:[34,141],2:[37,140],3:[35,142],4:[37,142],5:[36,142],6:[39,142],
	7:[45,142],8:[40,145],9:[45,147],10:[45,146],11:[38,142],13:[51,146],
	16:[38,148],17:[39,151],21:[39,151],22:[39,150],24:[39,151],26:[39,151],
	27:[37,147],28:[39,151],33:[41,151],34:[42,150],38:[48,130],44:[44,136],50:[36,142]
}

static func paint(ci: CanvasItem, idx: int, offset: Vector2, amount: float, shades := false) -> void:
	var pair: Array = CENTRES[idx]
	for side in [-1,1]:
		var pos := offset + Vector2(125 + side*pair[0],pair[1])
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
