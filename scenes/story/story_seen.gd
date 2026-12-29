class_name StorySeen
extends RefCounted
## Which story scenes the player has read (E12-9): a scene is shown once, never again, whatever
## happens to the level (a lost try, a replay, a sweep). Device setting in `user://settings.cfg`
## (not PlayerState, contract C3); with an empty path it only lives in memory (tests).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "story"
const KEY := "seen"

var _path: String
var _seen := PackedStringArray()


func _init(path: String = "") -> void:
	_path = path
	if path != "":
		var config := ConfigFile.new()
		if config.load(path) == OK:
			_seen = PackedStringArray(config.get_value(SECTION, KEY, PackedStringArray()))


func is_seen(level_id: String, moment: String) -> bool:
	return _key(level_id, moment) in _seen


func mark_seen(level_id: String, moment: String) -> void:
	if is_seen(level_id, moment):
		return
	_seen.append(_key(level_id, moment))
	_save()


## Takes a mark back.
func forget(level_id: String, moment: String) -> void:
	if not is_seen(level_id, moment):
		return
	_seen.remove_at(_seen.find(_key(level_id, moment)))
	_save()


## Other sections of the file are kept.
func _save() -> void:
	if _path == "":
		return
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, _seen)
	config.save(_path)


static func _key(level_id: String, moment: String) -> String:
	return "%s:%s" % [level_id, moment]
