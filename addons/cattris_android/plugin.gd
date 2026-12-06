@tool
extends EditorPlugin
## 캣트리스 안드로이드 매니페스트 보강 — docs/systems/play_pc.md

var _exp: EditorExportPlugin


func _enter_tree() -> void:
	_exp = preload("res://addons/cattris_android/export_plugin.gd").new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null