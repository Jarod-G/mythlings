extends GutTest
## E6-1: anonymous account over REST, profile row, session kept and refreshed, offline safe.

const DIR := "user://test_account"
const PATH := DIR + "/session.json"
const NOW := 1796083200
const URL := "http://server.test"
const KEY := "anon-key"

var _now := NOW
var _requests: Array[Dictionary] = []
var _replies: Array[Dictionary] = []


func before_each() -> void:
	_now = NOW
	_requests.clear()
	_replies.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _account() -> PlayerAccount:
	var transport := func(method: int, url: String, headers: PackedStringArray,
			body: String) -> Dictionary:
		_requests.append({"method": method, "url": url, "headers": headers, "body": body})
		return _replies.pop_front() if not _replies.is_empty() else {"status": 0, "body": ""}
	return PlayerAccount.new(URL + "/", KEY, transport, PATH, func() -> int: return _now)


func _session(token: String, refresh: String, user := "user-1") -> Dictionary:
	return {"status": 200, "body": JSON.stringify({"access_token": token,
			"refresh_token": refresh, "expires_in": 3600, "user": {"id": user}})}


func _created() -> Dictionary:
	return {"status": 201, "body": ""}


func _signed_up() -> PlayerAccount:
	_replies = [_session("token-1", "refresh-1"), _created()]
	var account := _account()
	await account.ensure()
	_requests.clear()
	return account


func test_the_first_launch_signs_up_anonymously_and_creates_the_profile() -> void:
	_replies = [_session("token-1", "refresh-1"), _created()]
	var account := _account()
	assert_true(await account.ensure())
	assert_eq(account.player_id(), "user-1")
	assert_eq(account.access_token(), "token-1")
	assert_eq(_requests[0]["url"], URL + "/auth/v1/signup")
	assert_eq(_requests[0]["method"], HTTPClient.METHOD_POST)
	assert_has(Array(_requests[0]["headers"]), "apikey: " + KEY)
	assert_eq(_requests[1]["url"], URL + "/rest/v1/players")
	assert_has(Array(_requests[1]["headers"]), "Authorization: Bearer token-1")
	assert_has(Array(_requests[1]["headers"]),
			"Prefer: resolution=ignore-duplicates,return=minimal")
	assert_eq(JSON.parse_string(_requests[1]["body"]), {"id": "user-1"})


func test_the_session_is_kept_across_launches() -> void:
	await _signed_up()
	var account := _account()
	assert_true(await account.ensure())
	assert_eq(account.player_id(), "user-1")
	assert_eq(_requests.size(), 0, "nothing to ask the server")


func test_an_expiring_session_is_refreshed() -> void:
	var account := await _signed_up()
	_now = NOW + 3600 - 10
	_replies = [_session("token-2", "refresh-2")]
	assert_true(await account.ensure())
	assert_eq(account.access_token(), "token-2")
	assert_eq(_requests[0]["url"], URL + "/auth/v1/token?grant_type=refresh_token")
	assert_eq(JSON.parse_string(_requests[0]["body"]), {"refresh_token": "refresh-1"})
	assert_eq(_requests.size(), 1, "the profile is already there")
	var reopened := _account()
	await reopened.ensure()
	assert_eq(reopened.access_token(), "token-2")


func test_offline_nothing_breaks_and_the_account_comes_later() -> void:
	var account := _account()
	assert_false(await account.ensure())
	assert_false(account.is_signed_in())
	assert_false(FileAccess.file_exists(PATH))
	_replies = [_session("token-1", "refresh-1"), _created()]
	assert_true(await account.ensure())


func test_an_expired_session_offline_keeps_the_account() -> void:
	var account := await _signed_up()
	_now = NOW + 7200
	assert_false(await account.ensure())
	assert_eq(account.access_token(), "", "an expired token is not handed out")
	assert_eq(account.player_id(), "user-1")
	_replies = [{"status": 503, "body": ""}]
	assert_false(await account.ensure())
	_replies = [_session("token-2", "refresh-2")]
	assert_true(await account.ensure())
	assert_eq(account.player_id(), "user-1")


func test_a_refused_refresh_token_starts_a_new_account() -> void:
	var account := await _signed_up()
	_now = NOW + 7200
	_replies = [{"status": 400, "body": "{\"error_code\":\"refresh_token_not_found\"}"},
			_session("token-9", "refresh-9", "user-9"), _created()]
	assert_true(await account.ensure())
	assert_eq(account.player_id(), "user-9")


func test_a_failed_profile_is_retried() -> void:
	_replies = [_session("token-1", "refresh-1"), {"status": 500, "body": ""}]
	var account := _account()
	assert_true(await account.ensure(), "signed in all the same")
	_requests.clear()
	_replies = [_created()]
	await account.ensure()
	assert_eq(_requests[0]["url"], URL + "/rest/v1/players")


func test_a_damaged_session_file_or_reply_is_ignored() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	_replies = [{"status": 200, "body": "<html>"}]
	var account := _account()
	assert_false(await account.ensure())
	_replies = [_session("token-1", "refresh-1"), _created()]
	assert_true(await account.ensure())


func test_the_config_file() -> void:
	assert_eq(SupabaseConfig.load_from(DIR + "/none.cfg"), {})
	var config := ConfigFile.new()
	config.set_value("supabase", "SUPABASE_URL", URL)
	config.save(DIR + "/env.cfg")
	assert_eq(SupabaseConfig.load_from(DIR + "/env.cfg"), {}, "no key")
	config.set_value("supabase", "SUPABASE_ANON_KEY", KEY)
	config.save(DIR + "/env.cfg")
	assert_eq(SupabaseConfig.load_from(DIR + "/env.cfg"), {"url": URL, "anon_key": KEY})
