extends GutTest
## E14-11: the email and password account, against a fake auth server.

const DIR := "user://test_account_link"
const URL := "http://server.test"
const MAIL := "jo@mail.com"
const PASSWORD := "longpassword"
const CODE := "123456"

var _online := true
## email -> {id, password}
var _users := {}
## The email waiting for its code, "" none.
var _pending := ""
var _current := ""
var _anonymous := 0
var _calls: Array[String] = []


func before_each() -> void:
	_online = true
	_users = {}
	_pending = ""
	_current = ""
	_anonymous = 0
	_calls.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _error(status: int, code: String) -> Dictionary:
	return {"status": status, "body": JSON.stringify({"error_code": code})}


func _session(id: String, email: String) -> Dictionary:
	_current = id
	return {"status": 200, "body": JSON.stringify({"access_token": "t-" + id,
			"refresh_token": "r-" + id, "expires_in": 999999999,
			"user": {"id": id, "email": email}})}


func _transport(method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	var path := url.trim_prefix(URL)
	_calls.append(path)
	var data: Dictionary = JSON.parse_string(body) if body != "" else {}
	match path:
		"/auth/v1/signup":
			_anonymous += 1
			return _session("anon-%d" % _anonymous, "")
		"/auth/v1/user":
			if data.has("email"):
				if _users.has(data["email"]):
					return _error(422, "email_exists")
				_pending = data["email"]
				return {"status": 200, "body": JSON.stringify({"id": _current, "email": ""})}
			for email: String in _users:
				if _users[email]["id"] == _current:
					_users[email]["password"] = data["password"]
					return {"status": 200, "body": JSON.stringify({"id": _current, "email": email})}
			return _error(422, "validation_failed")
		"/auth/v1/verify":
			if data["token"] != CODE:
				return _error(403, "otp_expired")
			if data["type"] == "email_change":
				_users[data["email"]] = {"id": _current, "password": ""}
			return _session(_users[data["email"]]["id"], data["email"])
		"/auth/v1/token?grant_type=password":
			var user: Dictionary = _users.get(data["email"], {})
			if user.get("password", "") != data["password"]:
				return _error(400, "invalid_credentials")
			return _session(user["id"], data["email"])
		"/auth/v1/recover":
			return {"status": 200, "body": "{}"}
		"/auth/v1/logout?scope=local", "/rest/v1/rpc/delete_account":
			return {"status": 204, "body": ""}
	return {"status": 201, "body": ""}


func _account() -> PlayerAccount:
	return PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json")


func _link(account: PlayerAccount = null) -> AccountLink:
	return AccountLink.new(URL, "anon-key", account if account else _account(), _transport,
			DIR + "/account.json")


func test_linking_keeps_the_same_user_and_survives_a_restart_between_the_two_steps() -> void:
	var account := _account()
	var link := _link(account)
	assert_eq(await link.request_link(" Jo@Mail.com "), "")
	assert_eq(link.pending_email(), MAIL)
	assert_false(link.is_linked())
	var later := _link(account)
	assert_eq(later.pending_email(), MAIL, "kept on disk")
	assert_eq(await later.confirm_link("000000", PASSWORD), "code")
	assert_eq(await later.confirm_link(CODE, PASSWORD), "")
	assert_true(later.is_linked())
	assert_eq(account.player_id(), "anon-1", "same user: nothing is lost")
	assert_eq(_users[MAIL], {"id": "anon-1", "password": PASSWORD})
	assert_eq(later.masked_email(), "j***@mail.com")
	assert_true(_link().is_linked(), "the session keeps the email")


func test_bad_input_is_refused_before_any_request() -> void:
	var link := _link()
	assert_eq(await link.request_link("nope"), "email")
	assert_eq(await link.sign_in(MAIL, "short"), "password")
	assert_eq(await link.confirm_reset(MAIL, CODE, "short"), "password")
	assert_eq(_calls.size(), 0)


func test_errors_are_named() -> void:
	_users[MAIL] = {"id": "user-9", "password": PASSWORD}
	var link := _link()
	assert_eq(await link.request_link(MAIL), "used")
	assert_eq(await link.sign_in(MAIL, "wrongpassword"), "wrong")
	_online = false
	assert_eq(await link.sign_in(MAIL, PASSWORD), "network")
	assert_eq(await link.delete_account(), "network")


func test_signing_in_takes_that_account_and_says_so() -> void:
	_users[MAIL] = {"id": "user-9", "password": PASSWORD}
	var account := _account()
	var link := _link(account)
	watch_signals(link)
	assert_eq(await link.sign_in(MAIL, PASSWORD), "")
	assert_eq(account.player_id(), "user-9")
	assert_true(link.is_linked())
	assert_signal_emitted_with_parameters(link, "changed", [true])


func test_a_reset_code_sets_a_new_password() -> void:
	_users[MAIL] = {"id": "user-9", "password": "forgotten1"}
	var account := _account()
	var link := _link(account)
	assert_eq(await link.request_reset(MAIL), "")
	assert_eq(await link.confirm_reset(MAIL, CODE, PASSWORD), "")
	assert_eq(account.player_id(), "user-9")
	assert_eq(_users[MAIL]["password"], PASSWORD)


func test_signing_out_and_deleting_start_a_new_anonymous_account() -> void:
	_users[MAIL] = {"id": "user-9", "password": PASSWORD}
	var account := _account()
	var link := _link(account)
	var left: Array[String] = []
	link.before_leave = func() -> void: left.append(account.player_id())
	await link.sign_in(MAIL, PASSWORD)
	watch_signals(link)
	await link.sign_out()
	assert_eq(left, ["user-9"], "what is pending goes first")
	assert_false(link.is_linked())
	assert_eq(account.player_id(), "anon-1")
	assert_signal_emitted_with_parameters(link, "changed", [false])
	assert_eq(await link.delete_account(), "")
	assert_has(_calls, "/rest/v1/rpc/delete_account")
	assert_eq(account.player_id(), "anon-2")


func test_the_reminder_comes_once_from_rank_10() -> void:
	var link := _link()
	assert_false(link.should_remind(AccountLink.REMINDER_RANK - 1))
	assert_true(link.should_remind(AccountLink.REMINDER_RANK))
	link.mark_reminded()
	assert_false(_link().should_remind(50))
