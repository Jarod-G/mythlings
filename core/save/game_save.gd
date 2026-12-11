class_name GameSave
extends RefCounted
## Encrypted local save of a `PlayerState` (E4-1), in the format of contract C3 §5.
##
## `open` loads the saved game, or starts a new one, and from then on writes the file after every
## `PlayerState.changed`. Keep this object alive as long as the state is in use.
##
## A write goes to a temporary file, then the previous save becomes the backup and the temporary
## file becomes the save, so an interrupted game always leaves a readable copy.

## A write failed; the details are in `errors`. The state in memory is still good.
signal save_failed

enum Status {
	CLOSED,  ## `open` has not been called.
	LOADED,  ## The save was read.
	RECOVERED,  ## The save was missing or damaged: a copy was read instead.
	NEW_GAME,  ## No save file at all.
	RESET,  ## Save files exist but none is readable: new game.
	NEWER_VERSION,  ## Written by a newer game: refused, and nothing is written.
}

const DEFAULT_PATH := "user://save.dat"
## Ships inside the app, so it only stops casual editing of the file: it is not a secret.
const DEFAULT_PASSWORD := "mythlings-local-save"
## First bytes of a file written by `open_encrypted_with_pass`.
const MAGIC := "GDEC"

enum _File { MISSING, INVALID, NEWER, VALID }

var status := Status.CLOSED
## Why files were rejected or a write failed, for logs.
var errors: PackedStringArray = []

var _path: String
var _password: String
var _state: PlayerState
var _batching := false
var _batch_changed := false


func _init(path := DEFAULT_PATH, password := DEFAULT_PASSWORD) -> void:
	_path = path
	_password = password


func backup_path() -> String:
	return _path + ".bak"


func temp_path() -> String:
	return _path + ".tmp"


## Where a damaged save is moved, for diagnosis.
func corrupt_path() -> String:
	return _path + ".corrupt"


## The saved state, or a new game created at `now`. Returns null only for `NEWER_VERSION`.
func open(now: int) -> PlayerState:
	_close()
	errors.clear()
	# Newest first: the temporary file is only there when a write was interrupted.
	var paths: Array[String] = [_path, temp_path(), backup_path()]
	var reads: Array[Dictionary] = []
	for path in paths:
		var read := _read(path)
		if read["result"] == _File.NEWER:
			status = Status.NEWER_VERSION
			return null
		reads.append(read)

	var found: PlayerState = null
	for i in paths.size():
		if reads[i]["result"] == _File.VALID:
			found = reads[i]["state"]
			status = Status.LOADED if i == 0 else Status.RECOVERED
			break
	if found == null:
		var any_file := reads.any(func(read: Dictionary) -> bool: return read["result"] != _File.MISSING)
		status = Status.RESET if any_file else Status.NEW_GAME
		found = PlayerState.new_game(now)

	# A damaged save is moved away so that the next write cannot turn it into the backup.
	if reads[0]["result"] == _File.INVALID:
		_rename(_path, corrupt_path())
	_state = found
	_state.changed.connect(_on_state_changed)
	if status != Status.LOADED:
		write()
	return _state


## Writes the open state now. False if there is none or the write failed.
func write() -> bool:
	if _state == null:
		return false
	var file := FileAccess.open_encrypted_with_pass(temp_path(), FileAccess.WRITE, _password)
	if file == null:
		return _fail("cannot write %s: %s" % [temp_path(), error_string(FileAccess.get_open_error())])
	file.store_string(JSON.stringify(_state.to_dict()))
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return _fail("cannot write %s: %s" % [temp_path(), error_string(write_error)])
	if FileAccess.file_exists(_path) and not _rename(_path, backup_path()):
		return _fail("cannot back up %s" % _path)
	if not _rename(temp_path(), _path):
		return _fail("cannot replace %s" % _path)
	return true


## Runs `action`, which may change the state several times, and writes once at its end, so that
## an interruption never leaves it half saved.
func batch(action: Callable) -> void:
	_batching = true
	_batch_changed = false
	action.call()
	_batching = false
	if _batch_changed:
		write()


func _close() -> void:
	if _state != null and _state.changed.is_connected(_on_state_changed):
		_state.changed.disconnect(_on_state_changed)
	_state = null
	status = Status.CLOSED


func _on_state_changed() -> void:
	if _batching:
		_batch_changed = true
	else:
		write()


## {result: _File, state: PlayerState (only when VALID)}
func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"result": _File.MISSING}
	# Checked first so that a file that is not encrypted at all raises no engine error.
	if FileAccess.get_file_as_bytes(path).slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		return _invalid(path, "not a save file")
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, _password)
	if file == null:
		return _invalid(path, "cannot decrypt")
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return _invalid(path, "not a JSON object")
	var data := PlayerState.migrate(json.data)
	var version: Variant = data.get("version")
	if version is int and version > PlayerState.VERSION:
		errors.append("%s: version %d is newer than this game" % [path, version])
		return {"result": _File.NEWER}
	var state := PlayerState.from_dict(data)
	if state == null:
		return _invalid(path, ", ".join(PlayerState.validate(data)))
	return {"result": _File.VALID, "state": state}


func _invalid(path: String, reason: String) -> Dictionary:
	errors.append("%s: %s" % [path, reason])
	return {"result": _File.INVALID}


func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(from, to) == OK


func _fail(reason: String) -> bool:
	errors.append(reason)
	save_failed.emit()
	return false


## Replaces the open game with `state` (the cloud copy) and writes it. The old state is no longer
## saved: reload the scene to play the new one.
func restore(state: PlayerState) -> bool:
	_close()
	_state = state
	var written := write()
	_state = null
	return written
