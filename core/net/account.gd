class_name AccountLink
extends RefCounted
## The email and password of the account (E14-11): gives them to the anonymous account (same user,
## nothing lost), signs in on another phone, resets, signs out, deletes. The server proves an email
## with a code typed in the game, so no link has to open the app.
##
## Every call returns "" or why not: "email", "password", "wrong", "used", "code", "rate",
## "network", "server".

## Another account is in use now; `existing` when it is one that already had its own data.
signal changed(existing: bool)

const DEFAULT_PATH := "user://net/account.json"
const MIN_PASSWORD := 8
## From this Storyteller rank, an account without email is reminded once.
const REMINDER_RANK := 10
const ERRORS := {"invalid_credentials": "wrong", "email_exists": "used", "user_already_exists": "used",
		"otp_expired": "code", "weak_password": "password", "email_address_invalid": "email",
		"over_email_send_rate_limit": "rate", "over_request_rate_limit": "rate"}

## Awaited before leaving an account (the pending cloud save).
var before_leave := Callable()

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
var _path: String
## {pending: email waiting for its code and password, reminded}
var _memo := {"pending": "", "reminded": false}


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		path: String = DEFAULT_PATH) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_path = path
	_read()


func is_linked() -> bool:
	return _account.email() != "" and _memo["pending"] == ""


## The email being linked, "" none.
## Whether this phone has an online identity (an anonymous or a linked account) with data to delete.
func has_identity() -> bool:
	return _account.is_signed_in()


func pending_email() -> String:
	return _memo["pending"]


## "j***@mail.com".
func masked_email() -> String:
	var email := _account.email()
	var at := email.find("@")
	return "" if at < 1 else email.left(1) + "***" + email.substr(at)


static func is_email(text: String) -> bool:
	var parts := _clean(text).split("@")
	return parts.size() == 2 and parts[0] != "" and parts[1].find(".") > 0 \
			and not parts[1].ends_with(".") and not " " in _clean(text)


## First step of the link: the server sends a code to `email`.
func request_link(email: String) -> String:
	if not is_email(email):
		return "email"
	var reply := await _signed(HTTPClient.METHOD_PUT, "/auth/v1/user", {"email": _clean(email)})
	var error := _error_of(reply)
	if error == "":
		_memo["pending"] = _clean(email)
		_write()
	return error


## Second step: the code proves the email, then the password is set.
func confirm_link(code: String, password: String) -> String:
	if password.length() < MIN_PASSWORD:
		return "password"
	var email: String = _memo["pending"]
	# Already proven when only the password failed last time.
	if _account.email() != email:
		var error := await _verify("email_change", email, code)
		if error != "":
			return error
	var set_error := await _set_password(password)
	if set_error == "":
		_memo["pending"] = ""
		_write()
	return set_error


## Gives up the email being linked.
func cancel_link() -> void:
	_memo["pending"] = ""
	_write()


func sign_in(email: String, password: String) -> String:
	if not is_email(email):
		return "email"
	if password.length() < MIN_PASSWORD:
		return "password"
	var reply := await _request(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password",
			{"email": _clean(email), "password": password})
	var error := _error_of(reply)
	if error != "":
		return error
	if not _account.adopt(reply):
		return "server"
	cancel_link()
	changed.emit(true)
	return ""


## Sends the code of a forgotten password.
func request_reset(email: String) -> String:
	if not is_email(email):
		return "email"
	return _error_of(await _request(HTTPClient.METHOD_POST, "/auth/v1/recover",
			{"email": _clean(email)}))


## The code signs in, then the new password is set.
func confirm_reset(email: String, code: String, password: String) -> String:
	if password.length() < MIN_PASSWORD:
		return "password"
	var error := await _verify("recovery", _clean(email), code)
	if error != "":
		return error
	cancel_link()
	var set_error := await _set_password(password)
	changed.emit(true)
	return set_error


## The progress stays on the phone, under a new anonymous account.
func sign_out() -> void:
	if before_leave.is_valid():
		await before_leave.call()
	await _signed(HTTPClient.METHOD_POST, "/auth/v1/logout?scope=local", {})
	await _start_over()


## Removes the account and every row it owns on the server; the phone keeps its progress.
func delete_account() -> String:
	var error := _error_of(await _signed(HTTPClient.METHOD_POST, "/rest/v1/rpc/delete_account", {}))
	if error == "":
		await _start_over()
	return error


func should_remind(rank: int) -> bool:
	return rank >= REMINDER_RANK and not _memo["reminded"] and not is_linked()


func mark_reminded() -> void:
	_memo["reminded"] = true
	_write()


func _start_over() -> void:
	_account.forget()
	cancel_link()
	await _account.ensure()
	changed.emit(false)


func _verify(type: String, email: String, code: String) -> String:
	var reply := await _request(HTTPClient.METHOD_POST, "/auth/v1/verify",
			{"type": type, "email": email, "token": code.strip_edges()})
	var error := _error_of(reply)
	if error == "" and not _account.adopt(reply):
		return "server"
	return error


func _set_password(password: String) -> String:
	var reply := await _signed(HTTPClient.METHOD_PUT, "/auth/v1/user", {"password": password})
	# The same password as before is a success for the player.
	return "" if _error_code(reply) == "same_password" else _error_of(reply)


## A request of the account in use; status 0 when there is no usable session.
func _signed(method: int, path: String, body: Dictionary) -> Dictionary:
	if not await _account.ensure():
		return {"status": 0, "body": ""}
	var reply := await _request(method, path, body, "Authorization: Bearer " + _account.access_token())
	if reply["status"] == 401:
		_account.expire()
	return reply


func _request(method: int, path: String, body: Dictionary, authorization := "") -> Dictionary:
	var headers := PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json"])
	if authorization != "":
		headers.append(authorization)
	return await _transport.call(method, _url + path, headers, JSON.stringify(body))


static func _error_of(reply: Dictionary) -> String:
	if reply["status"] >= 200 and reply["status"] < 300:
		return ""
	if reply["status"] == 0:
		return "network"
	if reply["status"] == 429:
		return "rate"
	return ERRORS.get(_error_code(reply), "server")


static func _error_code(reply: Dictionary) -> String:
	var json := JSON.new()
	if json.parse(reply["body"]) != OK or not json.data is Dictionary:
		return ""
	return str(json.data.get("error_code", ""))


static func _clean(email: String) -> String:
	return email.strip_edges().to_lower()


func _read() -> void:
	var json := JSON.new()
	if not FileAccess.file_exists(_path) \
			or json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	if data.get("pending") is String and data.get("reminded") is bool:
		_memo = {"pending": data["pending"], "reminded": data["reminded"]}


func _write() -> void:
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file == null:
		push_warning("account: cannot write %s" % _path)
		return
	file.store_string(JSON.stringify(_memo))
