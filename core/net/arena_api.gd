class_name ArenaApi
extends RefCounted
## The Arena calls of contract C5, with the transport of `PlayerAccount`. Every call returns
## {ok, data (the answer), error ("" when ok), retry_after}. `error` is one of C5 §5, or "offline"
## (no network, or no account), or "unavailable": the server does not know the Arena yet, so
## nothing was counted. Only `submit` waits on disk, for the 15 minutes a result stays valid.

## The send of the waiting result ended.
signal _sent

const DEFAULT_PATH := "user://net/arena_pending.json"
const CONTRACT_VERSION := 1
## The C1 input version of the fights and defenses.
const C1_VERSION := 6
const CACHE_SECONDS := 300
const FIGHT_SECONDS := 900
## Errors after which the same result may still be taken.
const RETRIED: Array[String] = ["offline", "unavailable", "unauthorized", "rate_limited",
		"server_error"]

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
var _game_version: String
## Where the unsent result is kept, "" to keep nothing.
var _path: String
var _clock: Callable
## {body, until}, {} when nothing waits.
var _pending := {}
var _sending := false
## call key -> {at, answer}
var _read := {}
## fight id -> the last second its result can be sent.
var _deadlines := {}


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		game_version: String, path: String = "",
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_game_version = game_version
	_path = path
	_clock = clock
	_pending = _load()


## My season, rating, rank, fights left and the ended seasons to reward; cached 5 minutes.
func me(force := false) -> Dictionary:
	return await _cached("me", "arena_me", {}, force)


## `upload` is `Arena.defense_upload`.
func set_defense(upload: Dictionary) -> Dictionary:
	var body := upload.duplicate(true)
	body["c1_version"] = C1_VERSION
	return await _changing("arena_defense_set", body)


func opponents() -> Dictionary:
	return await _call("/rest/v1/rpc/arena_opponents", {})


## Counts one of the day's fights and gives its seed, defense and bonus.
func start(fight_id: String) -> Dictionary:
	var answer := await _changing("arena_start", {"fight_id": fight_id})
	if answer["ok"]:
		_deadlines[fight_id] = _clock.call() + FIGHT_SECONDS
	return answer


## Sends the result of a started fight (`Arena.fight`); kept and sent again by `flush` while the
## server cannot be reached.
func submit(fight_id: String, result: Dictionary) -> Dictionary:
	var body := {"fight_id": fight_id, "won": result["won"], "team": result["team"],
			"log_digest": result["digest"]}
	if not result["storyteller"].is_empty():
		body["storyteller"] = result["storyteller"]
	while _sending:
		await _sent
	_pending = {"body": body,
			"until": _deadlines.get(fight_id, _clock.call() + FIGHT_SECONDS)}
	_write()
	return await flush()


## Sends the waiting result, if it still can be. {} when nothing waits. One send at a time: a
## call made during another waits for it, so that only one of them gets the answer and its reward.
func flush() -> Dictionary:
	while _sending:
		await _sent
	if _pending.is_empty():
		return {}
	if _clock.call() > _pending["until"]:
		_forget()
		return {}
	_sending = true
	var answer := await _call("/functions/v1/arena_submit", _pending["body"])
	if not answer["error"] in RETRIED:
		_forget()
		_read.clear()
	_sending = false
	_sent.emit()
	return answer


func has_pending() -> bool:
	return not _pending.is_empty()


## The top 100 and my row of `season`, the current one by default; cached 5 minutes.
func leaderboard(season := "", force := false) -> Dictionary:
	var body := {} if season.is_empty() else {"season": season}
	return await _cached("top|" + season, "arena_leaderboard", body, force)


## The rating of another player in the season `season`, read from the public view (C5 §4):
## {ok, rating}. `ok` is false when unknown, offline or before the server has the Arena.
func public_rating(player_id: String, season: String) -> Dictionary:
	var unknown := {"ok": false, "rating": 0}
	if not await _account.ensure():
		return unknown
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_GET, _url
			+ "/rest/v1/arena_public?select=rating&player_id=eq.%s&season=eq.%s"
			% [player_id.uri_encode(), season.uri_encode()], PackedStringArray([
			"apikey: " + _anon_key, "Authorization: Bearer " + _account.access_token()]), "")
	var json := JSON.new()
	if reply["status"] != 200 or json.parse(reply["body"]) != OK or not json.data is Array \
			or json.data.is_empty() or not json.data[0] is Dictionary \
			or not json.data[0].get("rating") is float:
		return unknown
	return {"ok": true, "rating": maxi(int(json.data[0]["rating"]), 0)}


## Tells the server the reward of `season` is saved.
func ack_season(season: String) -> Dictionary:
	return await _changing("arena_ack_season", {"season": season})


func _cached(key: String, function: String, body: Dictionary, force: bool) -> Dictionary:
	var kept: Dictionary = _read.get(key, {})
	if not force and not kept.is_empty() and _clock.call() - kept["at"] < CACHE_SECONDS:
		return kept["answer"].duplicate(true)
	var answer := await _call("/rest/v1/rpc/" + function, body)
	if answer["ok"]:
		_read[key] = {"at": _clock.call(), "answer": answer.duplicate(true)}
	return answer


## A call that changes what `me` and the leaderboard answer.
func _changing(function: String, body: Dictionary) -> Dictionary:
	var answer := await _call("/rest/v1/rpc/" + function, body)
	if answer["ok"]:
		_read.clear()
	return answer


## An expired token is refreshed and the call sent once more.
func _call(path: String, body: Dictionary, again := true) -> Dictionary:
	if not await _account.ensure():
		return _answer("offline")
	var full := body.duplicate(true)
	full["version"] = CONTRACT_VERSION
	full["game_version"] = _game_version
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_POST, _url + path,
			PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
			"Authorization: Bearer " + _account.access_token()]), JSON.stringify(full))
	var status: int = reply["status"]
	if status == 401:
		_account.expire()
		if again:
			return await _call(path, body, false)
		return _answer("unauthorized")
	if status == 0:
		return _answer("offline")
	var json := JSON.new()
	var data: Dictionary = {}
	if json.parse(reply["body"]) == OK and json.data is Dictionary:
		data = json.data
	if status == 200 and data.get("status") == "ok":
		return _answer("", data)
	if data.get("status") in ["rejected", "error"] and data.get("error") is String:
		return _answer(data["error"], data)
	# Not an answer of the Arena: before the migration or the function is deployed, 404.
	return _answer("unavailable" if status == 404 else "server_error")


static func _answer(error: String, data: Dictionary = {}) -> Dictionary:
	var retry: Variant = data.get("retry_after")
	return {"ok": error.is_empty(), "data": data, "error": error,
			"retry_after": int(retry) if retry is float or retry is int else 0}


func _forget() -> void:
	_pending = {}
	if _path != "":
		DirAccess.remove_absolute(_path)


func _write() -> void:
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_pending))


func _load() -> Dictionary:
	if _path == "" or not FileAccess.file_exists(_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary \
			or not json.data.get("body") is Dictionary or not json.data.get("until") is float:
		return {}
	var pending: Dictionary = json.data
	# JSON turns the levels of the team into floats.
	return {"body": Arena.whole(pending["body"]), "until": int(pending["until"])}
