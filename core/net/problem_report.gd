class_name ProblemReport
extends RefCounted
## Sends problem reports to `report_problem` (contract C6): each one goes through a queue of its own
## file, oldest first, and stays there until the server has answered for it. Takes the transport of
## `PlayerAccount`. Nothing of a report is ever logged.

## What became of the report just written, or of the queue.
const SENT := "sent"
const QUEUED := "queued"  # offline: sent later
const LIMIT := "daily_limit"  # kept, the server takes 5 a day
const REFUSED := "refused"
const FULL := "full"

const DEFAULT_PATH := "user://net/report_queue.json"
const CONTRACT_VERSION := 1
const QUEUE_MAX := 3
const MESSAGE_MAX := 500
const TEAM_MAX := 5
const PICTURE_MIN := Vector2i(180, 320)
const PICTURE_MAX := Vector2i(360, 640)
const PICTURE_BYTES := 200_000
const MASK := Color(0.17, 0.13, 0.11)
const BACKOFF_SECONDS := 60
## After the daily limit: the game day changes once a day, the pictures are heavy.
const LIMIT_SECONDS := 3600

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
var _game_version: String
var _path: String
var _clock: Callable
## [{id, body (the JSON sent)}], oldest first.
var _queue: Array = []
var _retry_at := 0
var _busy := false


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		game_version: String, path: String = DEFAULT_PATH,
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_game_version = game_version.left(20)
	_path = path
	_clock = clock
	_queue = _read()


## False while 3 reports wait (§4).
func can_write() -> bool:
	return _queue.size() < QUEUE_MAX


func pending() -> int:
	return _queue.size()


## Queues one report and sends what waits. `picture` is base64 ("" to send none), `state` comes
## from `short_state`. Returns one of the constants above; "" for an empty message.
func submit(message: String, screen: String, state: Dictionary, picture: String,
		android_version: String, device_model: String) -> String:
	var text := message.strip_edges().left(MESSAGE_MAX)
	if text.is_empty():
		return ""
	if not can_write():
		return FULL
	var id := _uuid()
	_queue.append({"id": id, "body": JSON.stringify({"p_report": {
			"version": CONTRACT_VERSION, "report_id": id, "message": text,
			"screen": screen.left(40), "game_version": _game_version,
			"android_version": android_version.left(20), "device_model": device_model.left(60),
			"state": state, "picture": null if picture.is_empty() else picture}})})
	_write()
	var outcomes: Dictionary = await flush(true)
	if outcomes.has(id):
		return outcomes[id]
	return LIMIT if outcomes.values().has(LIMIT) else QUEUED


## Sends the queue until it is empty or something fails; `now` skips the wait that follows a
## failure. Returns id -> SENT, REFUSED or LIMIT for what the server answered.
func flush(now: bool = false) -> Dictionary:
	var outcomes := {}
	if _busy or _queue.is_empty() or (not now and int(_clock.call()) < _retry_at):
		return outcomes
	_busy = true
	var refreshed := false
	while not _queue.is_empty():
		if not await _account.ensure():
			_wait(BACKOFF_SECONDS)
			break
		# Deleting the account may have emptied the queue meanwhile.
		if _queue.is_empty():
			break
		var entry: Dictionary = _queue[0]
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_POST,
				_url + "/rest/v1/rpc/report_problem", _headers(), entry["body"])
		var data := _data(reply)
		if reply["status"] == 200 and data.get("status") == "ok":
			outcomes[entry["id"]] = SENT
			_drop(entry["id"])
		elif reply["status"] == 200 and data.get("error") == "invalid_payload":
			push_warning("report: refused as invalid")
			outcomes[entry["id"]] = REFUSED
			_drop(entry["id"])
		elif reply["status"] == 200 and data.get("error") == "daily_limit":
			outcomes[entry["id"]] = LIMIT
			_wait(LIMIT_SECONDS)
			break
		elif reply["status"] == 401 and not refreshed:
			refreshed = true
			_account.expire()
		else:
			_wait(BACKOFF_SECONDS)
			break
	_busy = false
	return outcomes


## The account is being deleted: what waits must not leave under the next one.
func clear() -> void:
	_queue = []
	_write()


## C6 §2: nothing but the rank, the last level won and the team with its levels.
static func short_state(player: PlayerState, level_ids: PackedStringArray) -> Dictionary:
	var last := ""
	for level_id in level_ids:
		if player.get_level_stars(level_id) > 0:
			last = level_id
	var team: Array = []
	for unit: Dictionary in player.get_team().slice(0, TEAM_MAX):
		var id: String = unit["monster_id"]
		team.append({"monster_id": id, "level": int(player.get_monster(id).get("level", 1))})
	return {"rank": player.get_storyteller_rank(), "last_level": last, "team": team}


## C6 §6: the areas covered, then fitted in 180x320 to 360x640 and at most 200 kB, as base64 JPEG.
## `masks` are in pixels of `shot`. "" without a picture.
static func encode_picture(shot: Image, masks: Array) -> String:
	if shot == null or shot.is_empty():
		return ""
	var image: Image = shot.duplicate()
	image.convert(Image.FORMAT_RGB8)
	for area: Rect2 in masks:
		var covered := Rect2i(area.grow(1.0)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		if covered.has_area():
			image.fill_rect(covered, MASK)
	var scale := minf(float(PICTURE_MAX.x) / image.get_width(),
			float(PICTURE_MAX.y) / image.get_height())
	var size := Vector2i((Vector2(image.get_size()) * scale).round()).clamp(PICTURE_MIN, PICTURE_MAX)
	image.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	for quality: float in [0.85, 0.7, 0.5, 0.3, 0.1]:
		var bytes := image.save_jpg_to_buffer(quality)
		if bytes.size() <= PICTURE_BYTES:
			return Marshalls.raw_to_base64(bytes)
	return ""


func _wait(seconds: int) -> void:
	_retry_at = int(_clock.call()) + seconds


func _drop(id: String) -> void:
	_queue = _queue.filter(func(entry: Dictionary) -> bool: return entry["id"] != id)
	_write()


func _headers() -> PackedStringArray:
	return PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
			"Authorization: Bearer " + _account.access_token()])


static func _data(reply: Dictionary) -> Dictionary:
	var json := JSON.new()
	if json.parse(reply["body"]) != OK or not json.data is Dictionary:
		return {}
	return json.data


## A random UUID, version 4.
static func _uuid() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4),
			hex.substr(16, 4), hex.substr(20)]


func _read() -> Array:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Array:
		return []
	return (json.data as Array).filter(func(entry: Variant) -> bool:
		return entry is Dictionary and entry.get("id") is String and entry.get("body") is String) \
			.slice(0, QUEUE_MAX)


## Through a temporary file, so that an interrupted write keeps the queue.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("report: cannot write the queue")
		return
	file.store_string(JSON.stringify(_queue))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("report: cannot replace the queue")
