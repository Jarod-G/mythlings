extends GutTest
## E6-2b: ranked scores go through a saved queue to submit_score (contract C4 §4, §5 and §7).

const DIR := "user://test_scores"
const QUEUE := DIR + "/queue.json"
const NOW := 1796083200
const URL := "http://server.test"

var _now := NOW
var _online := true
var _sent: Array[Dictionary] = []  # submit_score requests
var _replies: Array[Dictionary] = []
var _auth: Array[String] = []  # auth requests


func before_each() -> void:
	_now = NOW
	_online = true
	_sent.clear()
	_replies.clear()
	_auth.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(_method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		_auth.append(url)
		return {"status": 200, "body": JSON.stringify({"access_token": "token-%d" % _auth.size(),
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if url.ends_with("/rest/v1/players"):
		return {"status": 201, "body": ""}
	_sent.append({"url": url, "headers": headers, "body": body})
	if _replies.is_empty():
		return _reply(200, {"status": "accepted", "best": true, "rank": 1})
	return _replies.pop_front()


func _service() -> ScoreService:
	var clock := func() -> int: return _now
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json", clock)
	return ScoreService.new(URL + "/", "anon-key", account, _transport, "0.1.0", QUEUE, clock)


func _reply(status: int, data := {}) -> Dictionary:
	return {"status": status, "body": JSON.stringify(data)}


func _score(score := 100) -> Dictionary:
	return {"mode": "echo", "period": "2026-11-28", "score": score, "team": [], "team_power": 5,
			"attempts": 1, "seed": 20605}


func _body(index: int) -> Dictionary:
	return JSON.parse_string(_sent[index]["body"])


func test_a_submission_is_sent_as_the_contract_says() -> void:
	var service := _service()
	watch_signals(service)
	await service.submit(_score())
	assert_eq(_sent[0]["url"], URL + "/functions/v1/submit_score")
	assert_has(Array(_sent[0]["headers"]), "apikey: anon-key")
	assert_has(Array(_sent[0]["headers"]), "Authorization: Bearer token-1")
	var body := _body(0)
	assert_eq(int(body["version"]), 1)
	assert_eq(body["game_version"], "0.1.0")
	assert_eq(body["played_at"], Time.get_datetime_string_from_unix_time(NOW) + "Z")
	assert_not_null(RegEx.create_from_string(
			"^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
			.search(body["submission_id"]))
	# Whole numbers stay whole.
	assert_string_contains(_sent[0]["body"], "\"seed\":20605,")
	assert_eq(service.pending(), 0)
	assert_signal_emitted_with_parameters(service, "accepted", ["echo", "2026-11-28"])


func test_offline_scores_wait_on_disk_and_leave_in_order() -> void:
	_online = false
	var service := _service()
	await service.submit(_score(1))
	await service.submit(_score(2))
	assert_eq(service.pending(), 2)
	_online = true
	var restarted := _service()
	assert_eq(restarted.pending(), 2)
	await restarted.flush()
	assert_eq([int(_body(0)["score"]), int(_body(1)["score"])], [1, 2])
	assert_eq(restarted.pending(), 0)


func test_the_queue_keeps_the_last_fifty() -> void:
	_online = false
	var service := _service()
	for i in 52:
		await service.submit(_score(i))
	assert_eq(service.pending(), 50)
	_online = true
	await service.flush(true)
	assert_eq(int(_body(0)["score"]), 2)


func test_a_server_error_is_retried_later_with_the_same_id() -> void:
	_replies = [_reply(500), _reply(503)]
	var service := _service()
	await service.submit(_score())
	await service.flush()
	assert_eq(_sent.size(), 1, "not before 30 s")
	_now += 30
	await service.flush()
	assert_eq(_sent.size(), 2)
	_now += 59
	await service.flush()
	assert_eq(_sent.size(), 2, "the delay doubles")
	_now += 1
	await service.flush()
	assert_eq(_sent.size(), 3)
	assert_eq(_body(2)["submission_id"], _body(0)["submission_id"])
	assert_eq(service.pending(), 0)


func test_the_backoff_stops_at_ten_minutes() -> void:
	for i in 8:
		_replies.append(_reply(500))
	var service := _service()
	await service.submit(_score())
	for i in 7:
		_now += 600
		await service.flush()
	assert_eq(_sent.size(), 8)


func test_a_restart_of_the_game_does_not_wait_for_the_backoff() -> void:
	_replies = [_reply(500)]
	var service := _service()
	await service.submit(_score())
	await service.flush(true)
	assert_eq(_sent.size(), 2)


func test_refused_scores_leave_the_queue() -> void:
	for status: int in [400, 409, 422]:
		_replies = [_reply(status, {"status": "rejected", "error": "implausible"})]
		var service := _service()
		await service.submit(_score())
		assert_eq(service.pending(), 0, str(status))
	assert_eq(_sent.size(), 3)


func test_an_old_game_is_reported() -> void:
	_replies = [_reply(426, {"status": "rejected", "error": "outdated_version"})]
	var service := _service()
	watch_signals(service)
	await service.submit(_score())
	assert_eq(service.pending(), 0)
	assert_signal_emitted(service, "outdated")
	assert_signal_not_emitted(service, "accepted")


func test_an_expired_token_is_refreshed_and_the_score_resent() -> void:
	_replies = [_reply(401)]
	var service := _service()
	await service.submit(_score())
	assert_string_contains(_auth[1], "grant_type=refresh_token")
	assert_has(Array(_sent[1]["headers"]), "Authorization: Bearer token-2")
	assert_eq(service.pending(), 0)


func test_a_token_refused_twice_waits() -> void:
	_replies = [_reply(401), _reply(401)]
	var service := _service()
	await service.submit(_score())
	assert_eq(_sent.size(), 2)
	assert_eq(service.pending(), 1)


func test_the_rate_limit_is_waited_out_even_by_a_new_score() -> void:
	_replies = [_reply(429, {"status": "error", "error": "rate_limited", "retry_after": 120})]
	var service := _service()
	await service.submit(_score(1))
	await service.submit(_score(2))
	await service.flush(true)
	assert_eq(_sent.size(), 1)
	_now += 120
	await service.flush()
	assert_eq(_sent.size(), 3)


func test_a_damaged_queue_file_starts_empty() -> void:
	FileAccess.open(QUEUE, FileAccess.WRITE).store_string("[{\"id\": 3}, 7")
	assert_eq(_service().pending(), 0)


func test_the_game_has_a_version() -> void:
	assert_not_null(RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$")
			.search(ProjectSettings.get_setting("application/config/version", "")))
