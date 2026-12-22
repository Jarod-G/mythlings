class_name UpdateCheck
extends RefCounted
## Whether a newer test build than this one is published (E9-9). CI writes `build_info.json` into
## test builds and publishes `version.json` beside the latest APK; any failure just means no update.
##
## Requests go through `transport`, as for `PlayerAccount`.

const BUILD_INFO_PATH := "res://build_info.json"
## Only a secure address is ever opened on the phone.
const SECURE_PREFIX := "https://"
## Seconds waited before each new try.
const RETRY_DELAYS: Array[float] = [2.0, 5.0]
## Seconds waited after a resume, the time for the network to come back.
const RESUME_DELAY := 1.5

var _build: Dictionary
var _transport: Callable
var _wait: Callable


## `build` is what `load_build_info` returns; `wait` sleeps that many seconds (none: no pause).
func _init(build: Dictionary, transport: Callable, wait := Callable()) -> void:
	_build = build
	_transport = transport
	_wait = wait


## {code, name, version, version_url, engine} of this build, {} outside a CI test build.
static func load_build_info(path: String = BUILD_INFO_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data := _parse(FileAccess.get_file_as_string(path))
	var code := _code(data.get("code"))
	var url := str(data.get("version_url", ""))
	if code <= 0 or not url.begins_with(SECURE_PREFIX):
		return {}
	var build := {"code": code, "name": str(data.get("name", "")), "version_url": url,
			"engine": str(data.get("engine", ""))}
	if data.has("version"):
		build["version"] = str(data["version"])
	return build


## This build, as given.
func get_build() -> Dictionary:
	return _build


## The published version.json, {} without a usable answer after every retry. `first_delay` lets the
## network come back after a resume.
func fetch(first_delay := 0.0) -> Dictionary:
	await _pause(first_delay)
	for attempt in RETRY_DELAYS.size() + 1:
		if attempt > 0:
			await _pause(RETRY_DELAYS[attempt - 1])
		var started := Time.get_ticks_msec()
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_GET, _build["version_url"],
				PackedStringArray(), "")
		# Read with `adb logcat` to find why a phone says it is offline.
		print("UpdateCheck: try %d, status %d, %d ms" % [attempt + 1, reply["status"],
				Time.get_ticks_msec() - started])
		var data := _parse(reply["body"]) if reply["status"] == 200 else {}
		if not data.is_empty():
			return data
	return {}


func _pause(seconds: float) -> void:
	if seconds > 0.0 and _wait.is_valid():
		await _wait.call(seconds)


static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	return json.data if json.parse(text) == OK and json.data is Dictionary else {}


## A whole number read from JSON, 0 for anything else.
static func _code(value: Variant) -> int:
	return int(value) if value is float and value == floorf(value) else 0
