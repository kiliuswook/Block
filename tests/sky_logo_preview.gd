@tool
extends Node2D
## 타이틀 로고 미리보기 — Godot 편집기에서 이 장면(tests/sky_logo_preview.tscn)을 열면 바로 보인다.
## 오른쪽 인스펙터에서 값을 바꾸면 편집기 화면이 곧바로 다시 그려진다(F6 으로 실행해도 같다).
## 게임 값은 core/scripts/sky_data.gd 의 TITLE (logoWidth·chosen·customRim) 이다 — 여기서 고른 값을
## 게임에 쓰려면 그 줄을 바꾼다. 그리기는 게임과 같은 sky_logo.gd 를 쓴다.
const LogoArt := preload("res://core/scripts/sky_logo.gd")
const Data := preload("res://core/scripts/sky_data.gd")

## 외곽선(테) 두께 — 332 x 332 로고 기준 px. 게임 값 6.9 (웹 시안 슬라이더 0~14 와 같은 단위).
@export_range(0.0,14.0,0.1) var outline_width: float = 6.9:
	set(v): outline_width = v; queue_redraw()
## 테 색 — 게임 값 네이비 #111C50 (웹 시안 chosen 1).
@export var outline_color: Color = Color("111C50"):
	set(v): outline_color = v; queue_redraw()
## 로고 크기 % — 게임은 100 (400 폭 화면에서 332).
@export_range(40,200,1) var logo_scale: int = 100:
	set(v): logo_scale = v; queue_redraw()
## 그림자 켜기 (웹: #00298b 40% · 아래 4 · 흐림 4, 400 기준).
@export var shadow: bool = true:
	set(v): shadow = v; queue_redraw()
## 아래쪽에 테 부분을 4배로 확대해 보여 준다.
@export var zoom_strip: bool = true:
	set(v): zoom_strip = v; queue_redraw()
## 게임 값(sky_data.gd)으로 되돌린다.
@export var reset_to_game: bool = false:
	set(v):
		if v:
			outline_width = float(Data.TITLE.logoWidth)
			outline_color = LogoArt.rim_of(Data.TITLE)
			logo_scale = int(Data.TITLE.logoScale)
			shadow = true

const W := 1080.0  # 화면 폭 (휴대폰 세로 1080 x 1920 기준, 400 기준의 2.7배)
const K := W/400.0

func _draw() -> void:
	# 하늘: 게임 TITLE.sky 네 색을 위에서 아래로 (편집기에서 바로 그려지게 도형 색으로)
	var sky := Data.TITLE.sky as Array
	var stops := [0.0,0.35,0.7,1.0]
	for i in 3:
		var y0: float = 1920.0*stops[i]
		var y1: float = 1920.0*stops[i+1]
		var a := Color(sky[i]); var b := Color(sky[i+1])
		draw_polygon(PackedVector2Array([Vector2(0,y0),Vector2(W,y0),Vector2(W,y1),Vector2(0,y1)]),PackedColorArray([a,a,b,b]))
	var logo := LogoArt.texture(outline_width,outline_color)
	var s := 332.0*K*logo_scale/100.0
	var at := Rect2(W/2-s/2,174*K-s/2,s,s)
	if shadow:
		draw_texture_rect(LogoArt.shadow(logo),LogoArt.shadow_rect(Rect2(at.position+Vector2(0,4*K),at.size)),false)
	draw_texture_rect(logo,at,false)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(40,1010),"외곽선 %.1f px · 색 #%s · 크기 %d%%" % [outline_width,outline_color.to_html(false),logo_scale],HORIZONTAL_ALIGNMENT_LEFT,-1,40,Color.WHITE)
	if zoom_strip:
		# 왼쪽 귀 · 오른쪽 옆 · 아래 가장자리를 4배로 (게임 화면 1080 폭에서 본 크기 기준)
		var spots := [Vector2(0.16,0.17),Vector2(0.86,0.66),Vector2(0.5,0.86)]
		var box := 112.0  # 텍스처 px — 화면(1080 폭)에서 약 80 px 를 320 으로 = 4배
		for i in spots.size():
			var src := Rect2((spots[i].x*logo.get_width())-box/2,(spots[i].y*logo.get_height())-box/2,box,box)
			var dst := Rect2(40+i*340,1060,320,320*1.0)
			draw_rect(dst.grow(4),Color.WHITE)
			draw_texture_rect_region(logo,dst,src)
		draw_string(font,Vector2(40,1440),"위: 실제 크기 / 아래: 테 부분 확대",HORIZONTAL_ALIGNMENT_LEFT,-1,34,Color("0b2a6b"))
