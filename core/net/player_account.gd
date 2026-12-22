class_name PlayerAccount
extends RefCounted
## The player's anonymous Supabase account (E6-1): signs up without any form, keeps the session on
## disk, refreshes it and creates the `players` row. Nothing here is needed to play: offline, every
## call just returns false.
##
## Requests go through `transport`, so that this stays free of nodes:
## `await transport.call(method, url, headers, body) -> {status, body}`, status 0 without network.

const DEFAULT_PATH := "user://net/session.json"
## A token this close to its end is refreshed first.
const REFRESH_MARGIN_SECONDS := 60
## Answers meaning the refresh token will never work again.
const REFUSED: Array[int] = [400, 401, 403]

var _url: String
var _anon_key: String
var _transport: Callable
var _path: String
var _clock: Callable
## {user_id, access_token, refresh_token, expires_at, has_profile}, {} before the first sign up.
var _session := {}
var _busy := false


func _init(url: String, anon_key: String, transport: Callable, path: String = DEFAULT_PATH,
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_transport = transport
	_path = path
	_clock = clock
	_session = _read()


## Signs up or refreshes as needed, then creates the profile if it is missing. True when there is a
## usable token. A call made while another is running does nothing.
func ensure() -> bool:
	if _busy:
		return is_signed_in()
	_busy = true
	if _session.is_empty():
		await _sign_up()
	elif _expires_soon():
		await _refresh()
	if is_signed_in() and not _session["has_profile"]:
		await _create_profile()
	_busy = false
	return is_signed_in()


func is_signed_in() -> bool:
	return not access_token().is_empty()


## The account id, "" before the first sign up.
func player_id() -> String:
	return _session.get("user_id", "")


## The email of the account, "" while it is anonymous.
func email() -> String:
	return str(_session.get("email", ""))


## Takes the session of a sign in or of a code check (E14-11). False when `reply` holds none.
func adopt(reply: Dictionary) -> bool:
	return _keep(reply, _session.get("has_profile", false) and _same_user(reply))


## Drops the session: the next `ensure` signs up a new anonymous account.
func forget() -> void:
	_session = {}
	DirAccess.remove_absolute(_path)


## The token to send with requests, "" when there is none or it has expired.
func access_token() -> String:
	if _session.is_empty() or _clock.call() >= _session["expires_at"]:
		return ""
	return _session["access_token"]


## The server refused the token: the next `ensure` refreshes it.
func expire() -> void:
	if not _session.is_empty():
		_session["expires_at"] = _clock.call()


func _expires_soon() -> bool:
	return _clock.call() >= _session["expires_at"] - REFRESH_MARGIN_SECONDS


func _sign_up() -> void:
	_keep(await _post("/auth/v1/signup", {}), false)


func _refresh() -> void:
	var reply := await _post("/auth/v1/token?grant_type=refresh_token",
			{"refresh_token": _session["refresh_token"]})
	if reply["status"] in REFUSED:
		# The account cannot be reached any more: a new one is the only way back online.
		_session = {}
		await _sign_up()
	else:
		_keep(reply, _session["has_profile"])


func _same_user(reply: Dictionary) -> bool:
	var json := JSON.new()
	if json.parse(reply["body"]) != OK or not json.data is Dictionary:
		return false
	var user: Variant = json.data.get("user")
	return user is Dictionary and str(user.get("id", "")) == player_id()


## Takes the session of an auth answer; anything else leaves the current one.
func _keep(reply: Dictionary, has_profile: bool) -> bool:
	var json := JSON.new()
	if reply["status"] != 200 or json.parse(reply["body"]) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	var user: Variant = data.get("user")
	var session := {
		"user_id": user.get("id", "") if user is Dictionary else "",
		"access_token": data.get("access_token", ""),
		"refresh_token": data.get("refresh_token", ""),
		"expires_at": _clock.call() + int(data.get("expires_in", 0)),
		"has_profile": has_profile,
		"email": str(user.get("email", "")) if user is Dictionary else "",
	}
	if _is_valid(session):
		_session = session
		_write()
	return _is_valid(session)


func _create_profile() -> void:
	var reply := await _post("/rest/v1/players", {"id": _session["user_id"]}, PackedStringArray([
			"Authorization: Bearer " + _session["access_token"],
			"Prefer: resolution=ignore-duplicates,return=minimal"]))
	if reply["status"] >= 200 and reply["status"] < 300:
		_session["has_profile"] = true
		_write()


func _post(path: String, body: Dictionary, extra := PackedStringArray()) -> Dictionary:
	var headers := PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json"])
	headers.append_array(extra)
	return await _transport.call(HTTPClient.METHOD_POST, _url + path, headers,
			JSON.stringify(body))


static func _is_valid(session: Dictionary) -> bool:
	for key: String in ["user_id", "access_token", "refresh_token"]:
		if not session.get(key) is String or (session[key] as String).is_empty():
			return false
	return session.get("expires_at") is int and session.get("has_profile") is bool


## The stored session, {} if there is none or it is damaged.
func _read() -> Dictionary:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return {}
	var session: Dictionary = json.data
	if session.get("expires_at") is float:
		session["expires_at"] = int(session["expires_at"])
	return session if _is_valid(session) else {}


## Through a temporary file, so that an interrupted write keeps the account.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("account: cannot write the session")
		return
	file.store_string(JSON.stringify(_session))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("account: cannot replace the session")
