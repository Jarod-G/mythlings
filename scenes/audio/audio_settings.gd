class_name AudioSettings
extends RefCounted
## Sound, music and vibration toggles (E8-5). Device display settings, stored by the UI in
## `user://settings.cfg`, not in PlayerState (contract C3).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "audio"
const KEYS: Array[String] = ["sound", "music", "vibration"]

var sound := true
var music := true
var vibration := true

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


## Reads the toggles from the file. A missing file or key keeps the default (on).
func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return
	for key in KEYS:
		set(key, bool(config.get_value(SECTION, key, get(key))))


## Writes the toggles. Other sections of the file are kept.
func save_settings() -> Error:
	var config := ConfigFile.new()
	config.load(_path)
	for key in KEYS:
		config.set_value(SECTION, key, get(key))
	return config.save(_path)
