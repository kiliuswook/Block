extends Node
## 부트 씬: 빌드의 피처 태그(개발 시엔 --steam/--mobile 인자)에 맞는
## 타이틀 씬으로 라우팅. 타이틀로 돌아갈 때도 항상 이 씬을 거친다 (main.gd 참조).
## 플랫폼 타이틀은 load()로만 여니 익스포트 필터에 안전.


## 개발용 강제 플랫폼("steam"/"mobile"/""). 런처 씬(tests/run_*.tscn)이나
## 플랫폼 타이틀이 설정하며, 타이틀 복귀 등 이후의 boot 라우팅에도 유지된다.
static var dev_platform := ""


func _ready() -> void:
	var path := title_path()
	# 데스크톱에서 모바일을 흉내낼 때 세로 화면도 함께 적용
	# (실제 모바일 빌드는 project.godot의 .mobile 오버라이드가 처리).
	if path.begins_with("res://mobile/") and not OS.has_feature("mobile"):
		apply_mobile_dev_window(get_window())
	print("[Boot] user_args=", OS.get_cmdline_user_args(),
			" dev_platform=", dev_platform, " -> ", path)
	_review_demo(path)
	await CrazyGames.wait_hydrated()  # CrazyGames 판: Data Module 의 세이브를 받은 뒤 타이틀로 (그 밖엔 바로)
	get_tree().change_scene_to_file.call_deferred(path)


## 앱 심사 녹화용 자동 진행 (mobile/review_demo.gd) — 심사 녹화 빌드(`cattris/review_demo=true`)나
## `-- --review-demo` 일 때만, 앱이 켜질 때 한 번 띄운다. 평소 빌드에서는 아무것도 하지 않는다.
static var _demo_started := false


func _review_demo(path: String) -> void:
	if _demo_started or not path.begins_with("res://mobile/"):
		return
	if not (bool(ProjectSettings.get_setting("cattris/review_demo", false)) or _has_arg("--review-demo")):
		return
	_demo_started = true
	var d: Node = (load("res://mobile/review_demo.gd") as GDScript).new()
	d.name = "ReviewDemo"
	get_tree().root.add_child.call_deferred(d)


static func title_path() -> String:
	if OS.has_feature("steam") or dev_platform == "steam" or _has_arg("--steam"):
		return "res://steam/ui/title_steam.tscn"
	if OS.has_feature("mobile") or dev_platform == "mobile" or _has_arg("--mobile"):
		return "res://mobile/ui/title_mobile.tscn"
	return "res://core/scenes/title.tscn"


## `-- --mobile`(사용자 인자)뿐 아니라 `--mobile`(구분자 없이)도 허용 —
## 에디터의 Main Run Args처럼 `--`를 빼먹기 쉬운 곳에서도 동작하게.
static func _has_arg(flag: String) -> bool:
	return flag in OS.get_cmdline_user_args() or flag in OS.get_cmdline_args()


## 개발용 세로 창 (1080×1920 컨텐츠를 486×864 창에 표시). 실제 모바일 빌드처럼
## stretch aspect를 expand로 둔다 — `--mobile-size=1200x1920`(태블릿)·`1080x2340`(긴 폰)
## 처럼 화면 비율을 주면 뷰포트가 그만큼 늘어난 모습을 데스크톱에서 볼 수 있다.
static func apply_mobile_dev_window(win: Window) -> void:
	if _has_arg("--play-pc-land"):  # PC용 Google Play Games 가로 화면 흉내 (docs/systems/play_pc.md 9~11절, 지금은 안 씀)
		win.content_scale_size = Vector2i(1920, 1080)
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		win.size = Vector2i(1280, 720)
		return
	win.content_scale_size = preload("res://core/scripts/screen_fit.gd").BASE
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var screen := Vector2(1080.0, 1920.0)
	for a: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--mobile-size="):
			var wh := a.get_slice("=", 1).split("x")
			if wh.size() == 2 and wh[0].to_int() > 0 and wh[1].to_int() > 0:
				screen = Vector2(wh[0].to_float(), wh[1].to_float())
	win.size = Vector2i(screen * (864.0 / screen.y))
