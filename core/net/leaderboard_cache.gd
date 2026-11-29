class_name LeaderboardCache
extends RefCounted
## What was last read from the leaderboards (contract C4 §7), kept on disk so that it shows after a
## restart without network. A value is fresh for 5 minutes; older, it is only a fallback.

const DEFAULT_PATH := "user://net/leaderboard_cache.json"
const FRESH_SECONDS := 300
## Past days and weeks pile up: beyond this, the oldest read is forgotten.
const ENTRIES_MAX := 24

var _path: String
## key -> {at, value, stale}
var _entries := {}


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	_entries = _read()


## {at, value, fresh} as read at `now`, {} if there is nothing under `key`.
func read(key: String, now: int) -> Dictionary:
	if not _entries.has(key):
		return {}
	var entry: Dictionary = _entries[key]
	var age := now - int(entry["at"])
	# A time ahead of the clock cannot be trusted.
	var fresh: bool = not entry["stale"] and age >= 0 and age < FRESH_SECONDS
	return {"at": int(entry["at"]), "value": entry["value"], "fresh": fresh}


func store(key: String, value: Variant, now: int) -> void:
	_entries[key] = {"at": now, "value": value, "stale": false}
	while _entries.size() > ENTRIES_MAX:
		var oldest: String = _entries.keys()[0]
		for other: String in _entries:
			if _entries[other]["at"] < _entries[oldest]["at"]:
				oldest = other
		_entries.erase(oldest)
	_write()


## Keeps the value as a fallback, but the next read asks the server.
func expire(key: String) -> void:
	if _entries.has(key):
		_entries[key]["stale"] = true
		_write()


func _read() -> Dictionary:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return {}
	var entries := {}
	for key: String in json.data:
		var entry: Variant = json.data[key]
		if entry is Dictionary and entry.get("at") is float and entry.has("value") \
				and entry.get("stale") is bool:
			entries[key] = entry
	return entries


## Through a temporary file, like the score queue.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("leaderboard: cannot write the cache")
		return
	file.store_string(JSON.stringify(_entries))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("leaderboard: cannot replace the cache")
