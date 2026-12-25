extends CanvasLayer
## 화면 전환 짧은 페이드 (2026-12-25 UI/UX 3차, docs/art/ui_motion.md SCENE) — 로비 ↔ 대기룸·판 ↔ 결과 ↔ 로비가 뚝 끊기지 않게.
## 어두운 막이 FADE_OUT 초에 덮이고 → 씬을 바꾸고 → 새 화면 첫 프레임 뒤 FADE_IN 초에 걷힌다.
## 루트에 붙어 씬이 바뀌어도 남는다. 세로(모바일) 화면만 — 가로(PC)와 시험 실행은 예전처럼 바로 바꾼다.
## 확정된 타이틀 → 로비 꾹꾹이 전환·싱글 시작 로딩(Sky Race)은 따로이고 이 막을 쓰지 않는다.
## class_name 없음 — preload 로 부른다.

const UiMotion := preload("res://core/scripts/ui_motion.gd")
const FADE_OUT := 0.14
const FADE_IN := 0.20
const COLOR := Color(0.09, 0.13, 0.18)


static func go(tree: SceneTree, path: String) -> void:
	var vp := tree.root.get_visible_rect().size
	if UiMotion._skip() or vp.x >= vp.y or tree.root.has_node("SceneFade"):
		tree.change_scene_to_file(path)
		return
	var f: CanvasLayer = (load("res://core/scripts/scene_fade.gd") as GDScript).new()
	f.name = "SceneFade"
	f.layer = 120
	var veil := ColorRect.new()
	veil.color = COLOR
	veil.modulate.a = 0.0
	veil.mouse_filter = Control.MOUSE_FILTER_STOP  # 덮인 동안 아래가 눌리지 않게
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.add_child(veil)
	tree.root.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(veil, "modulate:a", 1.0, FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	if not is_instance_valid(f):
		return
	tree.change_scene_to_file(path)
	for k in 3:  # 새 씬이 서고 한 번 그려진 뒤
		await tree.process_frame
	if not is_instance_valid(f):
		return
	var tw2 := f.create_tween()
	tw2.tween_property(veil, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw2.finished
	if is_instance_valid(f):
		f.queue_free()
