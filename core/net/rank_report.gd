class_name RankReport
extends RefCounted
## Tells the server the player's Storyteller Rank (E6-5): the weekly job takes the median of the
## active players as the reference rank of the catch-up bonus. The same call marks the player as
## active (`seen_at`), so it is sent when the rank changed and at most once per game day otherwise
## (E14-3: not on every launch and resume). What the server took is kept on the device, when a path
## is given; a report that fails leaves with the next one.

const DEFAULT_PATH := "user://net/rank_sent.json"

var _account: PlayerAccount
var _url: String
var _anon_key: String
var _transport: Callable
var _busy := false
var _path: String
var _clock: Callable
## {rank, day} the server last took.
var _taken := {"rank": 0, "day": ""}


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		path: String = "", clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_path = path
	_clock = clock
	_read()
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport


## True when the server has the rank: it took it now, or it already had this rank today.
func send(rank: int) -> bool:
	if _busy:
		return false
	var day := GameDay.of(_clock.call())
	if _taken["rank"] == rank and _taken["day"] == day:
		return true
	_busy = true
	var taken := false
	if await _account.ensure():
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_PATCH,
				_url + "/rest/v1/players?id=eq." + _account.player_id().uri_encode(),
				PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
				"Authorization: Bearer " + _account.access_token(),
				"Prefer: return=minimal"]), JSON.stringify({"storyteller_rank": rank}))
		if reply["status"] == 401:
			_account.expire()
		taken = reply["status"] >= 200 and reply["status"] < 300
	if taken:
		_taken = {"rank": rank, "day": day}
		_write()
	_busy = false
	return taken


func _read() -> void:
	if _path == "" or not FileAccess.file_exists(_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) == OK and json.data is Dictionary 			and json.data.get("rank") is float and json.data.get("day") is String:
		_taken = {"rank": int(json.data["rank"]), "day": json.data["day"]}


func _write() -> void:
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_taken))
