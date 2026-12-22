@tool
extends EditorExportPlugin
## Puts the reminders plugin (`plugins/android_reminders/`) into Android exports that use the Gradle
## build and have its AAR; the others go without reminders.

const LIBRARY := "mythlings_reminders/bin/reminders.aar"


func _get_name() -> String:
	return "MythlingsReminders"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	if get_option(&"gradle_build/use_gradle_build") != true \
			or not FileAccess.file_exists("res://addons/" + LIBRARY):
		return PackedStringArray()
	return PackedStringArray([LIBRARY])
