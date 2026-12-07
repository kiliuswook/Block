extends SceneTree
## iOS 내보내기 뒤 AdMob SPM 패키지(admob_spm)를 Xcode 프로젝트에 잇는다.
## Poing AdMob 5.1 내보내기 플러그인이 헤드리스 내보내기에서는 pbxproj 를 고치지 못하고 끝나서
## (Package.swift 만 만들고 끝남) Codemagic 에서 따로 돌린다. 이미 고쳐져 있으면 아무것도 안 한다.
## 사용: godot --headless --path . --script res://tools/ios_spm_patch.gd -- <xxx.xcodeproj/project.pbxproj>

const PbxprojService := preload("res://addons/admob/internal/services/pbxproj_service.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not FileAccess.file_exists(args[0]):
		push_error("pbxproj 경로가 없다: %s" % [args])
		quit(1)
		return
	PbxprojService.patch(args[0])
	var ok := FileAccess.get_file_as_string(args[0]).contains("AD0000000000000000000001")
	print("ios_spm_patch: ", "OK" if ok else "FAILED")
	quit(0 if ok else 1)
