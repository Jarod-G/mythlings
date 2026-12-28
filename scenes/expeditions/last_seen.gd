class_name LastSeen
extends RefCounted
## When the player last left the game (#875), 0 when unknown. Device setting in
## `user://settings.cfg`; with an empty path it only lives in memory (tests).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "return"
const KEY := "left_at"

var at := 0
var _path: String


func _init(path: String = "") -> void:
	_path = path
	if path != "":
		var config := ConfigFile.new()
		if config.load(path) == OK:
			at = config.get_value(SECTION, KEY, 0)


## Other sections of the file are kept.
func write(now: int) -> void:
	at = now
	if _path == "":
		return
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, now)
	config.save(_path)
