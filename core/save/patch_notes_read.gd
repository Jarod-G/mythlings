class_name PatchNotesRead
extends RefCounted
## The date of the last update the player read (E10-42), in `user://settings.cfg` `[notes] last_read`,
## beside the other device settings: no PlayerState change (contract C3). "" = nothing read yet.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "notes"
const KEY := "last_read"
## The messages read one by one (E10-66) and the newest one whose letter was offered by itself.
const READ_KEY := "read"
const OFFERED_KEY := "offered"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func last_read() -> String:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return ""
	return str(config.get_value(SECTION, KEY, ""))


## The dates of the messages read one by one, besides everything up to `last_read`.
func read_dates() -> PackedStringArray:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return PackedStringArray()
	return PackedStringArray(config.get_value(SECTION, READ_KEY, PackedStringArray()))


## Opening a message reads it. A file written before E10-66 only has `last_read`: all up to it stays read.
func mark_message_read(date: String) -> void:
	var read := read_dates()
	if date in read:
		return
	read.append(date)
	_store(READ_KEY, read)


## The newest update whose letter opened by itself, "" for none.
func offered() -> String:
	var config := ConfigFile.new()
	return str(config.get_value(SECTION, OFFERED_KEY, "")) if config.load(_path) == OK else ""


func mark_offered(date: String) -> void:
	_store(OFFERED_KEY, date)


func _store(key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, key, value)
	config.save(_path)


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
