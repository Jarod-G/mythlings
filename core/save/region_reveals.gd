class_name RegionReveals
extends RefCounted
## The regions whose Mist the player saw lifting (#807), in `user://settings.cfg` `[regions] seen`,
## beside the other device settings: no PlayerState change (contract C3). No record yet = what is
## open now counts as seen (`start`).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "regions"
const KEY := "seen"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


func has_record() -> bool:
	var config := ConfigFile.new()
	return config.load(_path) == OK and config.has_section_key(SECTION, KEY)


func seen() -> PackedStringArray:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return PackedStringArray()
	return PackedStringArray(config.get_value(SECTION, KEY, PackedStringArray()))


## The first record: a player already further sees no reveal for the regions open then.
func start(open_regions: PackedStringArray) -> void:
	if not has_record():
		_store(open_regions)


func mark(region: String) -> void:
	var regions := seen()
	if not region in regions:
		regions.append(region)
		_store(regions)


## Another save takes over: what it has open is recorded anew.
func clear() -> void:
	var config := ConfigFile.new()
	if config.load(_path) == OK and config.has_section_key(SECTION, KEY):
		config.erase_section_key(SECTION, KEY)
		config.save(_path)


## Other sections of the file are kept.
func _store(regions: PackedStringArray) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, regions)
	config.save(_path)
