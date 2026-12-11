class_name PlayerProfile
extends RefCounted
## The name and avatar shown to others (E6-12, E10-18): chosen on the phone, kept there, and sent to the
## player's `players` row when the server can be reached. Without a server it only stays local.

## The server refused the name; the previous one is back.
signal refused

const DEFAULT_PATH := "user://net/profile.json"
const NUMBERS := 10000
## The most avatars there can be (`players.avatar` 0 to 255); `Avatars` lists the real ones.
const AVATARS := 256

var _rules: PseudoRules
var _path: String
var _account: PlayerAccount  # null when the game stays offline
var _url: String
var _anon_key: String
var _transport: Callable
## {pseudo, accepted (last name the server took, "" if none), pending, offered, avatar,
## accepted_avatar}; the avatar keys are missing from files written before E10-18.
var _data := {}
var _busy := false
## Names the server refused in this session, for which `refused` was already sent.
var _refused_names := PackedStringArray()


func _init(rules: PseudoRules, path: String = DEFAULT_PATH, account: PlayerAccount = null,
		url: String = "", anon_key: String = "", transport: Callable = Callable()) -> void:
	_rules = rules
	_path = path
	_account = account
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_transport = transport
	_data = _read()
	if _data.is_empty():
		_data = {"pseudo": _new_default(), "accepted": "", "pending": true, "offered": false}
		_write()


func pseudo() -> String:
	return _data["pseudo"]


func avatar() -> int:
	return clampi(int(_data.get("avatar", 0)), 0, AVATARS - 1)


## Keeps the avatar `index`. False for an unknown one.
func choose_avatar(index: int) -> bool:
	if index < 0 or index >= AVATARS:
		return false
	if index != avatar():
		_data["avatar"] = index
		_data["pending"] = true
		_write()
	return true


## Keeps `raw` as the new name. Returns "" or why not (`PseudoRules.error_of`).
func rename(raw: String) -> String:
	var error := _rules.error_of(raw)
	if error == "" and PseudoRules.clean(raw) != pseudo():
		_data["pseudo"] = PseudoRules.clean(raw)
		_data["pending"] = true
		_write()
	return error


## Sends the name and avatar if the server does not have them. True once it has them.
func send() -> bool:
	if not _data["pending"]:
		return true
	if _account == null or _busy:
		return false
	_busy = true
	var sent: String = pseudo()
	var sent_avatar := avatar()
	if await _account.ensure():
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_PATCH,
				_url + "/rest/v1/players?id=eq." + _account.player_id().uri_encode(),
				PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
				"Authorization: Bearer " + _account.access_token(),
				"Prefer: return=representation"]),
				JSON.stringify({"pseudo": sent, "avatar": sent_avatar}))
		_keep(reply, sent, sent_avatar)
	_busy = false
	return not _data["pending"] and pseudo() == sent and avatar() == sent_avatar


## Takes the name and avatar of the account signed in (E14-11): they replace the phone's.
func pull() -> void:
	if _account == null or not await _account.ensure():
		return
	var reply: Dictionary = await _transport.call(HTTPClient.METHOD_GET,
			_url + "/rest/v1/players?select=pseudo,avatar&id=eq." + _account.player_id().uri_encode(),
			PackedStringArray(["apikey: " + _anon_key,
			"Authorization: Bearer " + _account.access_token()]), "")
	var json := JSON.new()
	if reply["status"] != 200 or json.parse(reply["body"]) != OK or not json.data is Array \
			or json.data.is_empty() or not json.data[0] is Dictionary \
			or not json.data[0].get("pseudo") is String:
		resend()
		return
	var taken := clampi(int(json.data[0].get("avatar", 0)), 0, AVATARS - 1)
	_data.merge({"pseudo": json.data[0]["pseudo"], "accepted": json.data[0]["pseudo"],
			"avatar": taken, "accepted_avatar": taken, "pending": false}, true)
	_write()


## The account changed and knows nothing of this name yet: the next `send` gives it.
func resend() -> void:
	_data["accepted"] = ""
	_data["pending"] = true
	_write()


## The name screen was offered (once, after the first campaign win).
func was_offered() -> bool:
	return _data["offered"]


func mark_offered() -> void:
	_data["offered"] = true
	_write()


func _keep(reply: Dictionary, sent: String, sent_avatar: int) -> void:
	var json := JSON.new()
	var parsed := json.parse(reply["body"]) == OK
	if reply["status"] == 200 and parsed and json.data is Array and not json.data.is_empty():
		_data["accepted"] = sent
		_data["accepted_avatar"] = sent_avatar
		# Changed while this was on its way: the new values still have to go.
		_data["pending"] = pseudo() != sent or avatar() != sent_avatar
	elif reply["status"] == 400 and parsed and json.data is Dictionary \
			and json.data.get("code") == "23514" and _is_avatar_refusal(json.data):
		# The server does not know this avatar (a migration not pushed yet): the name is fine, the
		# avatar goes back to the last one it took. No popup (E6-30).
		_data["avatar"] = clampi(int(_data.get("accepted_avatar", 0)), 0, AVATARS - 1)
		_data["pending"] = pseudo() != str(_data["accepted"])
		_write()
		return
	elif reply["status"] == 400 and parsed and json.data is Dictionary \
			and json.data.get("code") == "23514" and _is_name_refusal(json.data) and pseudo() == sent:
		var previous: String = _data["accepted"]
		_data["pseudo"] = _new_default() if previous == "" else previous
		_data["pending"] = previous == "" or avatar() != int(_data.get("accepted_avatar", 0))
		_write()
		# Once per refused name in a session: the popup never loops on it.
		if not sent in _refused_names:
			_refused_names.append(sent)
			refused.emit()
		return
	elif reply["status"] == 401:
		_account.expire()
		return
	else:
		# No answer, or the profile row does not exist yet.
		return
	_write()


## A check violation about the avatar column.
static func _is_avatar_refusal(error: Dictionary) -> bool:
	return str(error.get("message", "")).contains("players_avatar_check")


## A check violation about the name: the constraint or the blocklist trigger. Another 23514 is neither
## (it is not a reason to throw the name away).
static func _is_name_refusal(error: Dictionary) -> bool:
	var message := str(error.get("message", ""))
	return message.contains("players_pseudo_check") or message.contains("pseudo not allowed")


## Not game randomness: only tells new players apart.
static func _new_default() -> String:
	return PseudoRules.default_name(Crypto.new().generate_random_bytes(4).decode_u32(0) % NUMBERS)


func _read() -> Dictionary:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var valid: bool = data.get("pseudo") is String and data.get("accepted") is String \
			and data.get("pending") is bool and data.get("offered") is bool
	return data if valid else {}


## Through a temporary file, like the account session.
func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_warning("profile: cannot write the name")
		return
	file.store_string(JSON.stringify(_data))
	file.close()
	if DirAccess.rename_absolute(_path + ".tmp", _path) != OK:
		push_warning("profile: cannot replace the name")
