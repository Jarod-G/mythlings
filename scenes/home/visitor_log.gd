class_name VisitorLog
extends RefCounted
## The visit of the day (#872): {day, id, done}. Device setting in `user://settings.cfg` (not
## PlayerState, contract C3); with an empty path it only lives in memory (tests).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "visitor"
const KEY := "record"

var record := {}
var _path: String


func _init(path: String = "") -> void:
	_path = path
	if path != "":
		var config := ConfigFile.new()
		if config.load(path) == OK:
			record = config.get_value(SECTION, KEY, {})


## Other sections of the file are kept.
func save() -> void:
	if _path == "":
		return
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, record)
	config.save(_path)
