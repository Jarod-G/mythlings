class_name FightSpeed
extends RefCounted
## The fight speed the player chose last (E10-46), in `user://settings.cfg` `[fight] speed`, beside the
## other device settings: no PlayerState change (contract C3).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "fight"
const KEY := "speed"

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path


## The saved speed when it is in `allowed`, else the highest allowed one below it, else the first.
func load_speed(allowed: Array[int]) -> int:
	var config := ConfigFile.new()
	var saved := 0
	if config.load(_path) == OK:
		saved = int(config.get_value(SECTION, KEY, 0))
	var best := allowed[0]
	for speed in allowed:
		if speed <= saved and speed > best:
			best = speed
	return best


## Other sections of the file are kept.
func save_speed(speed: int) -> void:
	var config := ConfigFile.new()
	config.load(_path)
	config.set_value(SECTION, KEY, speed)
	config.save(_path)
