class_name UpdateCheck
extends RefCounted
## Whether a newer test build than this one is published (E9-9). CI writes `build_info.json` into
## test builds and publishes `version.json` beside the latest APK; any failure just means no update.
##
## Requests go through `transport`, as for `PlayerAccount`.

const BUILD_INFO_PATH := "res://build_info.json"
## Only a secure address is ever opened on the phone.
const SECURE_PREFIX := "https://"

var _build: Dictionary
var _transport: Callable


## `build` is what `load_build_info` returns.
func _init(build: Dictionary, transport: Callable) -> void:
	_build = build
	_transport = transport


## {code, name, version_url, engine} of this build, {} outside a CI test build.
static func load_build_info(path: String = BUILD_INFO_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data := _parse(FileAccess.get_file_as_string(path))
	var code := _code(data.get("code"))
	var url := str(data.get("version_url", ""))
	if code <= 0 or not url.begins_with(SECURE_PREFIX):
		return {}
	return {"code": code, "name": str(data.get("name", "")), "version_url": url,
			"engine": str(data.get("engine", ""))}


## {code, name, apk_url} of the published build when its code is higher than this one, else {}.
func check() -> Dictionary:
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_GET, _build["version_url"],
			PackedStringArray(), "")
	if reply["status"] != 200:
		return {}
	var data := _parse(reply["body"])
	var code := _code(data.get("code"))
	var url := str(data.get("apk_url", ""))
	if code <= _build["code"] or not url.begins_with(SECURE_PREFIX):
		return {}
	return {"code": code, "name": str(data.get("name", "")), "apk_url": url}


static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	return json.data if json.parse(text) == OK and json.data is Dictionary else {}


## A whole number read from JSON, 0 for anything else.
static func _code(value: Variant) -> int:
	return int(value) if value is float and value == floorf(value) else 0
