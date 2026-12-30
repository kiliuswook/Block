extends RefCounted
## Start floors followed by the end of the cycle. Also sent to the web tester.
const CYCLE := 410
const START := [0,15,30,45,70,95,120,155,190,225,260,310,360,CYCLE]
const COUNT := 13

const BLEND := 10.

static func zone(row: float) -> int:
	var local := fposmod(maxf(0.,row),CYCLE)
	for i in COUNT:
		if local < START[i+1]:
			return i
	return COUNT-1

static func span(i: int) -> float:
	return START[i+1]-START[i]

# Offset from the centre of the nearest instance of this theme, including wrap.
static func depth(height: float,i: int) -> float:
	var centre := float(START[i])+span(i)*.5
	return wrapf(height-centre,-CYCLE*.5,CYCLE*.5)

# Limit texture travel in long sections to keep both ends in the illustration.
static func offset(height: float,i: int) -> float:
	return depth(height,i)*.24/span(i)

static func row_at(height: float,y: float) -> float:
	return maxf(0.,height+(.5-y)*18.)
