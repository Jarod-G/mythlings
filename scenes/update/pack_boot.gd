extends Node
## Autoload: on a test build, loads the downloaded content pack before the main scene (E9-30).
## Release builds never load code from outside the store.


func _init() -> void:
	if not OS.has_feature("test_build"):
		return
	var path := PackStore.new().start(UpdateCheck.load_build_info())
	if path != "" and ProjectSettings.load_resource_pack(path):
		reload_translations()


## The engine loaded the translations of the APK before any autoload: read them again.
static func reload_translations() -> void:
	for path: String in ProjectSettings.get_setting("internationalization/locale/translations",
			PackedStringArray()):
		ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
