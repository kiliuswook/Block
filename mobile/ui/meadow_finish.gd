extends RefCounted
## Shared 390-unit drawing space for survival results, spectator strip and unlock.
const M := preload("res://core/scripts/meadow_ui.gd")
const UI := preload("res://core/scripts/ui_kit.gd")
const Island := preload("res://mobile/ui/meadow_island.svg")
const Ink := Color("091445")
const Sun := Color("ffe125")
const Blue := Color("095af2")
const Muted := Color("415f88")
const Ice := Color("edf6ff")
const White := Color.WHITE
static var body: FontVariation
static var heading: FontVariation
var ci: Control
var xf: Transform2D

static func font(big := false) -> FontVariation:
	if body == null:
		body = M.FONT.duplicate()
		body.variation_embolden = 0.24
		heading = M.FONT.duplicate()
		heading.variation_embolden = 0.14
	return heading if big else body

static func ko() -> bool:
	return TranslationServer.get_locale().begins_with("ko")

static func key(b: Button,primary: bool,u: float,small := false) -> void:
	if b.get_meta("finish_unit",-1.0)==u: return
	b.set_meta("finish_unit",u)
	b.add_theme_font_override("font",font())
	b.add_theme_constant_override("outline_size",0)
	b.add_theme_font_size_override("font_size",roundi((14 if small else 19)*u))
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var down: bool = state.contains("pressed")
		var sb := StyleBoxFlat.new()
		sb.bg_color = Ice if small else (Sun if primary else White)
		if down: sb.bg_color = sb.bg_color.darkened(0.08)
		sb.set_corner_radius_all(roundi((10 if small else 15)*u))
		if not small:
			sb.set_border_width_all(roundi(2.3*u))
			sb.border_width_bottom += 0 if down else roundi(3*u)
			sb.border_color = Ink
			sb.shadow_color = Ink
			sb.shadow_size = 1
			sb.shadow_offset = Vector2(0,0 if down else 2*u)
		for side in 4: sb.set_content_margin(side,0)
		b.add_theme_stylebox_override(state,sb)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Blue if small else Ink)

func _init(target: Control,pos: Vector2,u: float) -> void:
	ci = target
	xf = Transform2D(0,Vector2.ONE*u,0,pos)
	reset()

func reset() -> void:
	ci.draw_set_transform_matrix(xf)

func finish() -> void:
	ci.draw_set_transform(Vector2.ZERO)

func box(x: float,y: float,w: float,h: float,r: int,col: Color,edge := 0,line := Ink) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.set_corner_radius_all(r)
	b.set_border_width_all(edge)
	b.border_color = line
	ci.draw_style_box(b,Rect2(x,y,w,h))

func panel(w: int,h: int,r := 28) -> void:
	box(0,5,w,h,r,Ink)
	box(0,0,w,h,r,Color("bbe3ff"),3)
	box(3,3,w-6,h-13,r-3,White)

func text(s: String,x: float,y: float,w: float,px: int,col := Ink,align := 0,outline := 0) -> void:
	var f := font(px>=24)
	var fs := px*3
	var width := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
	if width>w*3:
		fs = maxi(1,floori(fs*w*3/width))
	var pos := Vector2(x*3,(y+1)*3+(f.get_ascent(fs)-f.get_descent(fs))/2)
	ci.draw_set_transform_matrix(xf.scaled_local(Vector2.ONE/3))
	var a := HORIZONTAL_ALIGNMENT_CENTER if align==0 else (HORIZONTAL_ALIGNMENT_LEFT if align<0 else HORIZONTAL_ALIGNMENT_RIGHT)
	if outline>0:
		for off in [6,0]:
			ci.draw_string_outline(f,pos+Vector2(0,off),s,a,w*3,fs,outline*4,Ink)
	ci.draw_string(f,pos,s,a,w*3,fs,col)
	reset()

func icon(file: String,x: float,y: float,n: float) -> void:
	UI.draw_tex(ci,file,Rect2(x-n/2,y-n/2,n,n))

func cat(at: Vector2,n: float,skin: Dictionary) -> void:
	if n>1:
		Player.paint_cat(ci,at,n,0,true,false,skin)
		reset()

func banner(h: int) -> void:
	box(18,18,318,h,18,Color("088bff"))
	for j in h:
		var dy := maxf(0,absf(j-(h-1)/2.0)-(h/2.0-18))
		var dx := 18-sqrt(maxf(0,324-dy*dy))
		var col := Color("055aff").lerp(Color("20ceff"),float(j)/h)
		ci.draw_line(Vector2(18+dx,18.5+j),Vector2(336-dx,18.5+j),col,1.1)
		if j>h-40:
			var t := sqrt(1.0-pow((h-j)/40.0,2))
			for side in [-1,1]:
				var origin := Vector2(177+159*side,18.5+j)
				ci.draw_line(origin-Vector2(side*dx,0),origin-Vector2(side*76*t,0),Color("ddf8ff"),1.1)

func unlock(id: String,t: float) -> void:
	panel(354,397)
	banner(211)
	text("새 냥이 해금!" if ko() else ci.tr("CHAR_UNLOCK_TITLE"),39,49,276,29,Sun,0,3)
	icon("art_sparkle.png",308,46,23)
	icon("art_sparkle.png",84,87,15)
	ci.draw_texture_rect(Island,Rect2(104,147,146,73),false)
	var f := clampf(t/0.42,0,1)
	cat(Vector2(177,145-6*sin(PI*f)),90*(1-pow(1-f,2)),GameState.cat_skin(id))
	var nm := ci.tr(str(GameState.get_cat(id).name))
	if ko() and not nm.ends_with("냥이"): nm += " 냥이"
	text(nm,25,258,304,25)
	text("캐릭터 탭에서 대표 냥이로 선택할 수 있어요." if ko() else "Choose your new cat in the Cats tab.",20,293,314,16,Muted)
	finish()


# The header and bar always read the same animated total from the result.
const Profile := preload("res://core/scripts/user_hud.gd")
const HEADER := 82
const GOLD_AT := Vector2(120,42)
const CatPose := preload("res://core/scripts/cat_squeeze.gd")

func result_header(total: int, gold: int) -> void:
	Profile.draw_meadow_profile(ci,total,Bm.vip_active(),xf.translated_local(Vector2(17,7)).scaled_local(Vector2.ONE*0.43))
	reset()
	for i in 2:
		var x := 96+127*i
		box(x,23,114,45,16,Ink)
		box(x,20,114,45,16,White if i==0 else Sun,3)
		icon("coin.png" if i==0 else "can.png",x+24,42,30)
		var amount := gold if i==0 else GameState.cans
		text(UI.commas(amount) if amount<10000 else UI.short_num(amount,true),x+41,42,65,24)
	box(18,HEADER-2,318,2,1,Color("d7e8f7"))
	xf = xf.translated_local(Vector2(0,HEADER))
	reset()

func xp_bar(total: int,y: int) -> void:
	var need := Account.xp_to_next_at(total)
	var line := "%d / %d XP"%[Account.xp_in_level_at(total),need] if need>0 else ci.tr("MENU_LEVEL_MAX")
	text("Lv. %d"%Account.level_at(total),18,y,49,16,Ink,-1)
	box(73,y-6,160,13,7,Ice,2)
	var fill := 156*Account.progress_at(total)
	if fill>0: box(75,y-4,maxf(3,fill),9,4,Color("05c596"))
	text(line,236,y,100,16,Ink,1)

# Same 222 x 111 island, 106-unit actor and foot (195,176) as meadow_cats.
func result_island(pose: RefCounted, x: float, y: float, w: float, hop: float) -> void:
	var k := w/222.0
	ci.draw_texture_rect(Island,Rect2(x-w/2,y,w,w/2),false)
	var foot := Vector2(x,y+19*k-hop)
	var skin := GameState.cat_skin(GameState.selected_cat)
	if not pose.reviewed_skin(skin) or not pose.paint(ci,skin,106*k,foot,xf,0):
		cat(foot-Vector2(0,53*k),106*k,skin)
	reset()
