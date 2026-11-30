@tool
extends EditorExportPlugin
## Puts the installer plugin (`plugins/android_installer/`) into Android test builds, and only
## them: its permission is forbidden in a Play Store release.

const Rules := preload("installer_rules.gd")

var _features := PackedStringArray()


func _get_name() -> String:
	return "MythlingsInstaller"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_features = features


func _export_end() -> void:
	_features = PackedStringArray()


func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return Rules.libraries(_features)


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return Rules.dependencies(_features)
