class_name ApkInstaller
extends RefCounted
## The Android installer of the test builds (E9-11), over the `MythlingsInstaller` plugin. Without
## the plugin (desktop, release export) it is not available and every call answers false.

const PLUGIN := "MythlingsInstaller"
## In the cache, where the plugin may share a file from.
const FOLDER := "updates"
const FILE := "mythlings-update.apk"

var _plugin: Object


## `plugin` stands for the Android one in tests.
func _init(plugin: Object = null) -> void:
	_plugin = plugin
	if _plugin == null and Engine.has_singleton(PLUGIN):
		_plugin = Engine.get_singleton(PLUGIN)


static func apk_path() -> String:
	return OS.get_cache_dir().path_join(FOLDER).path_join(FILE)


func is_available() -> bool:
	return _plugin != null


## The player allowed the game to install apps.
func can_install() -> bool:
	return is_available() and _plugin.canInstall()


func open_settings() -> bool:
	return is_available() and _plugin.openInstallSettings()


## Opens the system installer on the APK at `path`.
func install(path: String) -> bool:
	return is_available() and _plugin.install(path)
