class_name PatchNotesRead
extends RefCounted
## The date of the last update the player read (E10-42), in `user://settings.cfg` `[notes] last_read`,
## beside the other device settings: no PlayerState change (contract C3). "" = nothing read yet.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "notes"
const KEY := "last_read"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func last_read() -> String:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return ""
	return str(config.get_value(SECTION, KEY, ""))


## Other sections of the file are kept.
func mark_read(date: String) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, date)
	config.save(_path)


## This build's day from the `date` of `build_info.json`, "" outside a CI build.
static func build_date(path: String = UpdateCheck.BUILD_INFO_PATH) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return ""
	return str(json.data.get("date", ""))
