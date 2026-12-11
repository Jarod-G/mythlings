class_name PackStore
extends RefCounted
## The content pack kept on the phone (E9-30): one pack and what it is, and a mark that catches a
## pack the game could not start with.

const DIR := "user://update"
const PACK := "mythlings.pck"
const META := "pack.json"
## Present while a loaded pack has not reached the game yet.
const MARK := "starting"

var _dir: String


func _init(dir: String = DIR) -> void:
	_dir = dir


## Takes the downloaded file at `path`, if it has the hash of `meta` ({code, engine, sha256}).
## A file with another hash is thrown away.
func install(path: String, meta: Dictionary) -> bool:
	if not UpdateGate.hash_matches(path, str(meta.get("sha256", ""))):
		DirAccess.remove_absolute(path)
		return false
	DirAccess.make_dir_recursive_absolute(_dir)
	clear()
	if DirAccess.rename_absolute(path, _path(PACK)) != OK:
		return false
	var file := FileAccess.open(_path(META), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(meta))
	return true


## The pack this `build` is to load now, "" for none. A pack that is no longer usable, or that was
## loaded last time without reaching the game, is removed. The caller then calls `confirm`.
func start(build: Dictionary) -> String:
	if not FileAccess.file_exists(_path(META)):
		return ""
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(META)))
	if FileAccess.file_exists(_path(MARK)) or not data is Dictionary \
			or not UpdateGate.pck_usable(build, data, _path(PACK)):
		clear()
		return ""
	var mark := FileAccess.open(_path(MARK), FileAccess.WRITE)
	if mark == null:
		return ""
	mark.close()
	return _path(PACK)


## The game is up: the loaded pack is good.
func confirm() -> void:
	if FileAccess.file_exists(_path(MARK)):
		DirAccess.remove_absolute(_path(MARK))


func clear() -> void:
	for name: String in [META, PACK, MARK]:
		if FileAccess.file_exists(_path(name)):
			DirAccess.remove_absolute(_path(name))


func _path(name: String) -> String:
	return _dir.path_join(name)
