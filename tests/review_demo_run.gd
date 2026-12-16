extends Node
## 앱 심사 녹화 자동 진행(mobile/review_demo.gd)을 개발 PC 에서 시험한다 — 오프라인(DevRun), 저장은 APPDATA 격리 권장.
## godot --path . res://tests/review_demo.tscn -- --mobile --review-demo --shots → .tmp_shots/review/

const BootScript := preload("res://core/scripts/boot.gd")


func _ready() -> void:
	BootScript.dev_platform = "mobile"
	get_tree().change_scene_to_file.call_deferred("res://core/scenes/boot.tscn")
