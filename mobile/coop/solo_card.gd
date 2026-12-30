extends Control
## 싱글 부활과 결과 공통. 서바이벌 결과와 동일한 390 단위 좌표와 버튼.
const F := preload("res://mobile/ui/meadow_finish.gd")
var left_key := Button.new()
var right_key := Button.new()
var card_h := 382
var unit := 1.0
var origin := Vector2.ZERO
var elapsed := 0.0
var entering := false
var leaving := false
var top_clearance := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for b in [left_key,right_key]:
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		add_child(b)
	resized.connect(_place)
	set_process(false)

func present(height: int, top := 0.0) -> void:
	card_h = height
	top_clearance = top
	elapsed = 0.0
	entering = true
	leaving = false
	visible = true
	_place()
	set_process(true)
	queue_redraw()

func _place() -> void:
	if size.x <= 0 or size.y <= 0: return
	var inset := minf(top_clearance,size.y*0.32)
	unit = minf(size.x/390.0,(size.y-inset-30.0)/(card_h+16.0))
	origin = (size-Vector2(354,card_h)*unit)*0.5
	origin.y = maxf(origin.y,inset+5*unit)
	pivot_offset = origin+Vector2(177,card_h*0.5)*unit
	for b: Button in [left_key,right_key]:
		F.key(b,b==right_key,unit)
		b.position = origin+Vector2(182 if b==right_key else 18,card_h-81)*unit
		b.size = Vector2(154,55)*unit
		b.add_theme_font_size_override("font_size",F.UI.fit_size(F.font(),b.text,140*unit,roundi(19*unit),roundi(10*unit)))
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if entering:
		var t := minf(1.0,elapsed/0.24)
		scale = Vector2.ONE*(1.0-0.08*pow(1.0-t,3))
		modulate.a = minf(1.0,t*2)
		entering = t<1.0
	queue_redraw()

func _paper() -> F:
	var p := F.new(self,origin,unit)
	p.panel(354,card_h)
	p.banner(168)
	p.icon("art_sparkle.png",143,43,15)
	p.icon("art_sparkle.png",315,83,18)
	return p
