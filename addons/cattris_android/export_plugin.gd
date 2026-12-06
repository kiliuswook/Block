@tool
extends EditorExportPlugin
## 안드로이드 빌드 매니페스트에 넣는 줄 — docs/systems/play_pc.md
## 터치스크린을 선언하지 않으면 안드로이드가 "터치스크린 필수"로 보아
## PC용 Google Play Games·크롬북에서 설치 대상이 되지 않는다.


func _get_name() -> String:
	return "CatTrisAndroid"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_manifest_element_contents(platform: EditorExportPlatform,
		debug: bool) -> String:
	return "\n\t<uses-feature android:name=\"android.hardware.touchscreen\" android:required=\"false\" />" \
		+ "\n\t<uses-feature android:name=\"android.hardware.touchscreen.multitouch\" android:required=\"false\" />" \
		+ "\n\t<uses-feature android:name=\"android.hardware.faketouch\" android:required=\"false\" />\n"