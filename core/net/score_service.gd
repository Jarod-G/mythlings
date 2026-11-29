class_name ScoreService
extends RefCounted
## Sends ranked scores to `submit_score` (contract C4 §4, §5, §7): every submission goes through a
## queue saved on disk, oldest first, and stays there until the server has answered for it. Nothing
## waits for the network. Takes the transport of `PlayerAccount`.
## Also reads the leaderboards (§6), through a `LeaderboardCache`.

## The server stored a score: the cached leaderboard of this mode and period is out of date.
signal accepted(mode: String, period: String)
## The server refuses scores from this version of the game.
signal outdated

const DEFAULT_PATH := "user://net/score_queue.json"
const CONTRACT_VERSION := 1
const QUEUE_MAX := 50
const BACKOFF_START_SECONDS := 30
const BACKOFF_MAX_SECONDS := 600
## Answers after which sending the same score again is useless.
const REFUSED: Array[int] = [400, 409, 422, 426]
const TOP_SIZE := 100
const ROW_NUMBERS: Array[String] = ["rank", "score", "team_power", "attempts", "total"]

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
var _game_version: String
var _path: String
var _clock: Callable
## [{id, mode, period, body (the JSON sent)}], oldest first.
var _queue: Array = []
var _backoff := 0
var _retry_at := 0  # after a failure
var _limited_until := 0  # asked by the server
var _busy := false
var _cache: LeaderboardCache


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		game_version: String, path: String = DEFAULT_PATH,
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system()),
		cache_path: String = LeaderboardCache.DEFAULT_PATH) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_game_version = game_version
	_path = path
	_clock = clock
	_queue = _read()
	_cache = LeaderboardCache.new(cache_path)


## Queues a `ScoreSubmission` (C4 §3) and sends what is waiting.
func submit(submission: Dictionary) -> void:
	var id := _uuid()
	var body := submission.duplicate(true)
	body.merge({"version": CONTRACT_VERSION, "submission_id": id, "game_version": _game_version,
			"played_at": Time.get_datetime_string_from_unix_time(_clock.call()) + "Z"}, true)
	_queue.append({"id": id, "mode": submission["mode"], "period": submission["period"],
			"body": JSON.stringify(body)})
	if _queue.size() > QUEUE_MAX:
		_queue = _queue.slice(_queue.size() - QUEUE_MAX)
	_write()
	await flush(true)


## Sends the queue until it is empty or something fails. `now` skips the delay that follows a
## failure (game start, new score); never the one the server asked for. A call made while another
## is running does nothing.
func flush(now: bool = false) -> void:
	var time: int = _clock.call()
	if _busy or time < _limited_until or (not now and time < _retry_at):
		return
	_busy = true
	var refreshed := false
	while not _queue.is_empty():
		if not await _account.ensure():
			_wait()
			break
		var entry: Dictionary = _queue[0]
		var reply: Dictionary = await _send(entry["body"])
		var status: int = reply["status"]
		if status == 200 and _data(reply).get("status") == "accepted":
			_backoff = 0
			_drop(entry["id"])
			_cache.expire(_key("top", entry["mode"], entry["period"]))
			_cache.expire(_key("me", entry["mode"], entry["period"]) + "|" + _account.player_id())
			accepted.emit(entry["mode"], entry["period"])
		elif status in REFUSED:
			push_warning("score refused: %s" % reply["body"])
			_drop(entry["id"])
			if status == 426:
				outdated.emit()
		elif status == 401 and not refreshed:
			refreshed = true
			_account.expire()
		elif status == 429:
			var seconds := int(_data(reply).get("retry_after", BACKOFF_START_SECONDS))
			_limited_until = _clock.call() + maxi(seconds, 1)
			break
		else:
			_wait()
			break
	_busy = false


## The top 100 of a mode and period: {ok, rows (C4 §6), cached_at, from_cache, offline (the server
## was asked and did not answer)}. Not `ok` when there is nothing to show.
func fetch_top(mode: String, period: String) -> Dictionary:
	var key := _key("top", mode, period)
	var cached := _cache.read(key, _clock.call())
	if cached.get("fresh", false):
		return _top_result(cached, true, false)
	var query := "?mode=eq.%s&period=eq.%s&order=rank.asc&limit=%d" % [mode.uri_encode(),
			period.uri_encode(), TOP_SIZE]
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_GET,
			_url + "/rest/v1/leaderboard" + query, _headers(), "")
	var json := JSON.new()
	if reply["status"] == 200 and json.parse(reply["body"]) == OK and json.data is Array:
		_cache.store(key, json.data, _clock.call())
		return _top_result(_cache.read(key, _clock.call()), false, false)
	return _top_result(cached, not cached.is_empty(), true)


## The player's own row: {ok, row (C4 §6, null without a score), cached_at, from_cache, offline}.
func fetch_my_rank(mode: String, period: String) -> Dictionary:
	var signed_in: bool = await _account.ensure()
	# Per account: another one never sees this rank.
	var key := _key("me", mode, period) + "|" + _account.player_id()
	var cached := _cache.read(key, _clock.call())
	if cached.get("fresh", false):
		return _rank_result(cached, true, false)
	if signed_in:
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_POST,
				_url + "/rest/v1/rpc/my_rank", _headers(),
				JSON.stringify({"p_mode": mode, "p_period": period}))
		var json := JSON.new()
		if reply["status"] == 200 and json.parse(reply["body"]) == OK \
				and (json.data == null or json.data is Dictionary):
			_cache.store(key, json.data, _clock.call())
			return _rank_result(_cache.read(key, _clock.call()), false, false)
		if reply["status"] == 401:
			_account.expire()
	return _rank_result(cached, not cached.is_empty(), true)


## Scores still to send.
func pending() -> int:
	return _queue.size()


func _wait() -> void:
	_backoff = clampi(_backoff * 2, BACKOFF_START_SECONDS, BACKOFF_MAX_SECONDS)
	_retry_at = _clock.call() + _backoff


func _send(body: String) -> Dictionary:
	return await _transport.call(HTTPClient.METHOD_POST, _url + "/functions/v1/submit_score",
			_headers(), body)


## With the token when there is one.
func _headers() -> PackedStringArray:
	var headers := PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json"])
	if not _account.access_token().is_empty():
		headers.append("Authorization: Bearer " + _account.access_token())
	return headers


## By id: the queue may have dropped its oldest entry while it was being sent.
func _drop(id: String) -> void:
	_queue = _queue.filter(func(entry: Dictionary) -> bool: return entry["id"] != id)
	_write()


static func _top_result(cached: Dictionary, from_cache: bool, offline: bool) -> Dictionary:
	var rows: Array = []
	if cached.get("value") is Array:
		for row: Variant in cached["value"]:
			if row is Dictionary:
				rows.append(_row(row))
	return {"ok": not cached.is_empty(), "rows": rows, "cached_at": cached.get("at", 0),
			"from_cache": from_cache, "offline": offline}


## A rank kept under a key, or under the expired key of an accepted score.
static func _rank_result(cached: Dictionary, from_cache: bool, offline: bool) -> Dictionary:
	var value: Variant = cached.get("value")
	var row: Variant = null
	if value is Dictionary:
		row = _row(value)
	return {"ok": not cached.is_empty(), "row": row,
			"cached_at": cached.get("at", 0), "from_cache": from_cache, "offline": offline}


## JSON numbers come back as floats.
static func _row(data: Dictionary) -> Dictionary:
	var row := data.duplicate()
	for key in ROW_NUMBERS:
		if row.has(key):
			row[key] = int(row[key])
	return row


static func _key(what: String, mode: String, period: String) -> String:
	return "%s|%s|%s" % [what, mode, period]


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


## The stored queue; damaged entries are left out.
func _read() -> Array:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Array:
		return []
	return (json.data as Array).filter(func(entry: Variant) -> bool:
		return entry is Dictionary and ["id", "mode", "period", "body"].all(
				func(key: String) -> bool: return entry.get(key) is String))


## Through a temporary file, so that an interrupted write keeps the queue.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("scores: cannot write the queue")
		return
	file.store_string(JSON.stringify(_queue))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("scores: cannot replace the queue")
