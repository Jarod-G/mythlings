class_name ReminderStore
extends RefCounted
## The reminder switches and what is planned (#749), in `user://settings.cfg` `[reminders]`, beside the
## other device settings: no PlayerState change (contract C3). Everything is off at first.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "reminders"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


## The master switch.
func is_on() -> bool:
	return _read("on", false)


func set_on(on: bool) -> void:
	_write("on", on)


## The switch of one reminder; on until the player turns it off.
func is_kind_on(kind: String) -> bool:
	return _read(kind, true)


func set_kind_on(kind: String, on: bool) -> void:
	_write(kind, on)


## The kinds to plan: none while the master switch is off.
func enabled_kinds() -> Array:
	return Reminders.KINDS.filter(is_kind_on) if is_on() else []


func set_planned(planned: Array) -> void:
	_write("planned", planned)


## Forgets the plan and returns the local day a reminder of it (or of an earlier one) was last shown,
## -1 for none.
func close_plan(now: int, utc_offset: int) -> int:
	var day: int = _read("shown_day", -1)
	for entry: Dictionary in _read("planned", []):
		if entry["at"] <= now:
			day = maxi(day, Reminders.day_of(entry["at"], utc_offset))
	_write("shown_day", day)
	_write("planned", [])
	return day


func shown_day() -> int:
	return _read("shown_day", -1)


func _read(key: String, fallback: Variant) -> Variant:
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return fallback
	return config.get_value(SECTION, key, fallback)


## Other sections of the file are kept.
func _write(key: String, value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, key, value)
	config.save(_path)
