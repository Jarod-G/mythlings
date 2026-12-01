class_name IntroSeen
extends RefCounted
## Whether the player has seen the intro video (E10-56). Device setting kept in `user://settings.cfg`,
## not in PlayerState (contract C3).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "intro"
const KEY := "seen"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func is_seen() -> bool:
	var config := ConfigFile.new()
	return config.load(_path) == OK and bool(config.get_value(SECTION, KEY, false))


## Other sections of the file are kept.
func mark_seen() -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, true)
	config.save(_path)
