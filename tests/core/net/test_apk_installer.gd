extends GutTest
## E9-11: the Android installer, and which exports get it.

const Rules := preload("res://addons/mythlings_installer/installer_rules.gd")


class FakePlugin:
	extends RefCounted
	var allowed := false
	var installed: Array[String] = []

	func canInstall() -> bool:
		return allowed

	func openInstallSettings() -> bool:
		return true

	func install(path: String) -> bool:
		installed.append(path)
		return true


func test_without_the_plugin_nothing_happens() -> void:
	var installer := ApkInstaller.new()
	assert_false(installer.is_available())
	assert_false(installer.can_install())
	assert_false(installer.open_settings())
	assert_false(installer.install("x.apk"))


func test_calls_go_to_the_plugin() -> void:
	var plugin := FakePlugin.new()
	var installer := ApkInstaller.new(plugin)
	assert_true(installer.is_available())
	assert_false(installer.can_install())
	plugin.allowed = true
	assert_true(installer.can_install())
	assert_true(installer.install("x.apk"))
	assert_eq(plugin.installed, ["x.apk"] as Array[String])


## The plugin only shares files of the folder its Android paths name.
func test_the_apk_goes_where_the_plugin_may_read_it() -> void:
	var paths := FileAccess.get_file_as_string(
			"res://plugins/android_installer/src/main/res/xml/installer_paths.xml")
	assert_string_contains(paths, 'cache-path name="updates" path="%s/"' % ApkInstaller.FOLDER)
	assert_string_contains(ApkInstaller.apk_path(), "/%s/" % ApkInstaller.FOLDER)


func test_only_test_builds_get_the_plugin() -> void:
	assert_eq(Rules.libraries(PackedStringArray(["android", "release"])), PackedStringArray())
	assert_eq(Rules.dependencies(PackedStringArray(["android"])), PackedStringArray())
	var features := PackedStringArray(["android", "test_build"])
	assert_eq(Rules.libraries(features), PackedStringArray([Rules.LIBRARY]))
	assert_eq(Rules.dependencies(features), PackedStringArray([Rules.DEPENDENCY]))
	assert_string_contains(FileAccess.get_file_as_string(
			"res://plugins/android_installer/build.gradle.kts"), Rules.DEPENDENCY)
