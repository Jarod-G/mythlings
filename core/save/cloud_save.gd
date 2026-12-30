class_name CloudSave
extends RefCounted
## Backup of the local save in the player's `saves` row (E14-10). The phone stays the source: the
## row is only written over the version this device last wrote or read, so a copy it does not know
## is never replaced without the player choosing (`accept_cloud` / `keep_local`).
##
## Requests go through `transport`, like `PlayerAccount`.

## The server holds a save this device does not know: see `conflict`.
signal conflict_found

const DEFAULT_PATH := "user://net/cloud.json"
const MIN_UPLOAD_SECONDS := 30
## Under the `saves_data_size` check of the server, which counts its own, longer jsonb text.
const MAX_BYTES := 512 * 1024

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
var _path: String
var _clock: Callable
var _build: String
## Gives the C3 dictionary to upload.
var _source: Callable
## {user_id, synced: `updated_at` of the row this device knows ("" none), dirty}
var _memo := {"user_id": "", "synced": "", "dirty": true}
## The row was compared with `_memo` since the launch or the last resume: uploads may go.
var _checked := false
var _busy := false
var _changes := 0
var _uploaded_at := 0
## {state, updated_at, level, monsters} while the player has to choose.
var _conflict := {}


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		source: Callable, build: String = "", path: String = DEFAULT_PATH,
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_source = source
	_build = build
	_path = path
	_clock = clock
	_read()


func mark_changed() -> void:
	_changes += 1
	if not _memo["dirty"]:
		_memo["dirty"] = true
		_write()


## True while a change has not reached the server.
func is_pending() -> bool:
	return _memo["dirty"]


## {} when there is nothing to choose.
func conflict() -> Dictionary:
	return _conflict


## Compares the row again at the next `sync` (another device may have played meanwhile).
func recheck() -> void:
	_checked = false


## Another account is in use: a copy waiting for a choice was the previous one's.
func reset() -> void:
	_conflict = {}
	_checked = false
	_uploaded_at = 0


## Compares with the server if not done yet, then uploads what is pending. `now` skips the delay
## between two uploads (the game is being paused).
func sync(now := false) -> void:
	if _busy or not _conflict.is_empty():
		return
	_busy = true
	await _sync(now)
	_busy = false


## The player took the server's save, already written on the phone by the caller.
func accept_cloud() -> void:
	if _conflict.is_empty():
		return
	_memo["synced"] = _conflict["updated_at"]
	# The merged outfits are not on the server yet.
	_memo["dirty"] = _conflict["merged"]
	_conflict = {}
	_write()


## `data` (C3) as uploaded: the names the player gave to the saved teams stay on the phone (#748),
## each replaced by its slot number.
static func without_team_names(data: Dictionary) -> Dictionary:
	var copy := data.duplicate(true)
	var slots: Array = copy.get("saved_teams", [])
	for i in slots.size():
		if slots[i] != null:
			slots[i]["name"] = str(i + 1)
	return copy


## The player kept the phone's save: the next upload replaces the server's. Returns the outfits of
## the server's save, which the caller adds to the phone's: a bought outfit is never lost (#1015).
func keep_local() -> Array:
	if _conflict.is_empty():
		return []
	var outfits: Array = _conflict["state"].get_outfits()
	_memo["synced"] = _conflict["updated_at"]
	_memo["dirty"] = true
	_conflict = {}
	_uploaded_at = 0
	_write()
	return outfits


func _sync(now: bool) -> void:
	if not await _account.ensure():
		return
	if _memo["user_id"] != _account.player_id():
		_memo = {"user_id": _account.player_id(), "synced": "", "dirty": true}
		_checked = false
		_write()
	if not _checked:
		await _check()
	if _checked and _memo["dirty"] and (now or _clock.call() - _uploaded_at >= MIN_UPLOAD_SECONDS):
		await _upload()


func _check() -> void:
	var reply := await _request(HTTPClient.METHOD_GET,
			"?select=data,updated_at&user_id=eq." + _account.player_id().uri_encode())
	var rows: Variant = _rows(reply)
	if rows == null:
		return
	if rows.is_empty():
		_memo["synced"] = ""
		_memo["dirty"] = true
		_checked = true
		return
	var updated_at := str(rows[0].get("updated_at", ""))
	if updated_at == _memo["synced"]:
		_checked = true
		return
	# A row this game cannot read (newer version, damaged) is left alone: no upload over it.
	var data: Variant = rows[0].get("data")
	if not data is Dictionary:
		return
	var state := PlayerState.from_dict(PlayerState.migrate(data))
	if state == null:
		push_warning("cloud save: the server copy cannot be read")
		return
	# Either choice keeps the outfits of both saves (#1015).
	var added := false
	for id: String in _source.call().get("outfits", {}).get("owned", []):
		added = state.add_outfit(id, state.get_updated_at()) or added
	_conflict = {"state": state, "updated_at": updated_at, "level": state.get_storyteller_rank(),
			"monsters": state.get_monster_ids().size(), "merged": added}
	_checked = true
	conflict_found.emit()


func _upload() -> void:
	if not _conflict.is_empty():
		return
	var data: Dictionary = _source.call()
	if JSON.stringify(data).to_utf8_buffer().size() > MAX_BYTES:
		push_warning("cloud save: over %d bytes, not sent" % MAX_BYTES)
		return
	var changes := _changes
	var body := {"data": data, "version": data.get("version", 0), "client_build": _build}
	var reply: Dictionary
	if _memo["synced"] == "":
		body["user_id"] = _account.player_id()
		reply = await _request(HTTPClient.METHOD_POST, "?select=updated_at", body)
	else:
		reply = await _request(HTTPClient.METHOD_PATCH, "?select=updated_at&user_id=eq.%s&updated_at=eq.%s"
				% [_account.player_id().uri_encode(), str(_memo["synced"]).uri_encode()], body)
	var rows: Variant = _rows(reply)
	if reply["status"] == 409 or (rows != null and rows.is_empty()):
		# Someone else wrote the row: look at it before anything.
		_checked = false
		await _check()
		return
	if rows == null:
		return
	_memo["synced"] = str(rows[0].get("updated_at", ""))
	_memo["dirty"] = changes != _changes
	_uploaded_at = _clock.call()
	_write()


## The rows of an answer, null when the request failed.
func _rows(reply: Dictionary) -> Variant:
	if reply["status"] == 401:
		_account.expire()
	if reply["status"] < 200 or reply["status"] >= 300:
		return null
	var json := JSON.new()
	if json.parse(reply["body"]) != OK or not json.data is Array \
			or not json.data.all(func(row: Variant) -> bool: return row is Dictionary):
		return null
	return json.data


func _request(method: int, query: String, body: Variant = null) -> Dictionary:
	var headers := PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
			"Authorization: Bearer " + _account.access_token(), "Prefer: return=representation"])
	return await _transport.call(method, _url + "/rest/v1/saves" + query, headers,
			"" if body == null else JSON.stringify(body))


func _read() -> void:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if data.get("user_id") is String and data.get("synced") is String and data.get("dirty") is bool:
		_memo = {"user_id": data["user_id"], "synced": data["synced"], "dirty": data["dirty"]}


func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file == null:
		push_warning("cloud save: cannot write %s" % _path)
		return
	file.store_string(JSON.stringify(_memo))
