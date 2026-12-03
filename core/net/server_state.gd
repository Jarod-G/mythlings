class_name ServerState
extends RefCounted
## What the server decides (E6-4): the time, the level cap and the reference rank (`config` table,
## read with the `server_state` function). The last answer is kept on disk and used offline: the
## time then follows the phone clock, shifted by the last measured difference. Takes the transport
## of `PlayerAccount`.

## A sync ended, well or not.
signal synced

const DEFAULT_PATH := "user://net/server.json"
const FIELDS: Array[String] = ["offset", "level_cap", "reference_rank"]
## A sync answered less than this long ago is not asked again (a resume, E14-3); `force` asks anyway.
## Measured on the app's own clock (`uptime`), and only while the phone clock agrees with it within
## `CLOCK_SLACK` seconds: a phone clock moved in between asks at once.
const FRESH_SECONDS := 300
const CLOCK_SLACK := 30

var _url: String
var _anon_key: String
var _transport: Callable
var _path: String
var _device_clock: Callable
## {offset (server time − phone time), level_cap, reference_rank}; a cap or rank of 0 is unknown.
var _values := {"offset": 0, "level_cap": 0, "reference_rank": 0}
var _busy := false
var _ok := false
var _uptime: Callable
## Phone clock and uptime at the last answer, -1 before any (memory only: a launch always asks).
var _synced_at := -1
var _synced_uptime := -1


func _init(url: String, anon_key: String, transport: Callable, path: String = DEFAULT_PATH,
		device_clock: Callable = func() -> int: return int(Time.get_unix_time_from_system()),
		uptime: Callable = func() -> int: return Time.get_ticks_msec() / 1000) -> void:
	_uptime = uptime
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_transport = transport
	_path = path
	_device_clock = device_clock
	_read()


## Asks the server. True when it answered with its time. A call made while another is running
## waits for that answer.
func sync(force := false) -> bool:
	if _busy:
		await synced
		return _ok
	var device: int = _device_clock.call()
	if not force and _is_fresh(device):
		return true
	_busy = true
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_POST,
			_url + "/rest/v1/rpc/server_state", PackedStringArray([
			"apikey: " + _anon_key, "Content-Type: application/json"]), "{}")
	_ok = _keep(reply)
	if _ok:
		_synced_at = int(_device_clock.call())
		_synced_uptime = int(_uptime.call())
	_busy = false
	synced.emit()
	return _ok


## The server time, as far as it is known.
func now() -> int:
	return _device_clock.call() + _values["offset"]


## The level cap of the week, 0 if the server never gave it.
func level_cap() -> int:
	return _values["level_cap"]


## The reference rank of the catch-up bonus (GDD §6), 0 if unknown.
func reference_rank() -> int:
	return _values["reference_rank"]


func _is_fresh(device: int) -> bool:
	if not _ok or _synced_at < 0:
		return false
	var elapsed: int = int(_uptime.call()) - _synced_uptime
	return elapsed >= 0 and elapsed < FRESH_SECONDS 			and absi((device - _synced_at) - elapsed) <= CLOCK_SLACK


func _keep(reply: Dictionary) -> bool:
	var json := JSON.new()
	if reply["status"] != 200 or json.parse(reply["body"]) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	var time: Variant = data.get("server_time")
	if not time is float or time <= 0:
		return false
	_values["offset"] = int(time) - int(_device_clock.call())
	var cap: Variant = data.get("level_cap")
	if cap is float and cap >= PlayerState.LEVEL_MIN and cap <= PlayerState.LEVEL_MAX:
		_values["level_cap"] = int(cap)
	var rank: Variant = data.get("reference_rank")
	if rank is float and rank >= 1:
		_values["reference_rank"] = int(rank)
	_write()
	return true


func _read() -> void:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return
	for field in FIELDS:
		if json.data.get(field) is float:
			_values[field] = int(json.data[field])


## Through a temporary file, like the account session.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("server: cannot write the last values")
		return
	file.store_string(JSON.stringify(_values))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("server: cannot replace the last values")
