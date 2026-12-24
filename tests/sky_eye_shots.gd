extends Node
## 냥이 눈 확인 캡처 (docs/systems/sky_race_title.md 4.2절): char01~06 한 줄씩
## [원본 완성 그림 | Sky Race 평소 눈 | 115% 확대 눈 | 착지 감은 눈] 을 크게 그려 저장한다.
##   창 모드: --path . res://tests/sky_eye_shots.tscn -- [--out=<폴더>]
const Motion := preload("res://core/scripts/sky_cat.gd")
const Sprite := preload("res://core/scripts/cat_sprite.gd")
const S := 300.0
var out := "user://sky_eyes/"
var poses: Array = []

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(S*4),int(S*6))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var canvas := Node2D.new()
	vp.add_child(canvas)
	canvas.draw.connect(paint_all.bind(canvas))
	for i in 6:
		var row: Array = []
		for face in [{}, {"eye_scale":1.15}, {"closed_y":1.0}]:
			var m := Motion.new()
			m.face = face
			m.time = 5
			m.land = 99
			row.append(m)
		poses.append(row)
	canvas.queue_redraw()
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out.path_join("sky_eyes.png"))
	print("SHOT ", out.path_join("sky_eyes.png"))
	get_tree().quit()

func paint_all(c: Node2D) -> void:
	c.draw_rect(Rect2(0,0,S*4,S*6),Color("d6eefa"))
	for i in 6:
		var id := "char%02d" % (i+1)
		var tex: Texture2D = Sprite.tier_texture(id,0)
		if tex:
			c.draw_texture_rect(tex,Rect2(10,i*S+10,S-20,(S-20)*293.0/278.0),false)
		for j in 3:
			var m = poses[i][j]
			m.paint(c,Transform2D(0,Vector2(j*S+S*1.5,i*S+S*0.96)),S*0.82,i+1,0,{})
			c.draw_set_transform_matrix(Transform2D.IDENTITY)
