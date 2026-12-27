extends GutTest
## C6 (#908): the report queue, the limits, the state and the covered picture.

const DIR := "user://test_reports"
const QUEUE := DIR + "/queue.json"
const URL := "http://server.test"

var _now := 1796083200
var _online := true
var _sent: Array[Dictionary] = []
var _replies: Array[Dictionary] = []


func before_each() -> void:
	_online = true
	_sent.clear()
	_replies.clear()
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
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if url.ends_with("/rest/v1/players"):
		return {"status": 201, "body": ""}
	_sent.append({"url": url, "headers": headers, "body": body})
	if _replies.is_empty():
		return _reply(200, {"status": "ok"})
	return _replies.pop_front()


func _reports() -> ProblemReport:
	var clock := func() -> int: return _now
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json", clock)
	return ProblemReport.new(URL, "anon-key", account, _transport, "0.1.0", QUEUE, clock)


func _reply(status: int, data := {}) -> Dictionary:
	return {"status": status, "body": JSON.stringify(data)}


func _submit(reports: ProblemReport, message := "broken") -> String:
	return await reports.submit(message, "home", {"rank": 1, "last_level": "", "team": []}, "",
			"15", "Phone")


func _report(index: int) -> Dictionary:
	return JSON.parse_string(_sent[index]["body"])["p_report"]


func test_a_report_is_sent_as_the_contract_says() -> void:
	var reports := _reports()
	assert_eq(await _submit(reports, "  broken  "), ProblemReport.SENT)
	assert_eq(_sent[0]["url"], URL + "/rest/v1/rpc/report_problem")
	assert_has(Array(_sent[0]["headers"]), "Authorization: Bearer token")
	var body := _report(0)
	assert_eq(body.keys().size(), 9)
	assert_eq(body["message"], "broken")
	assert_eq(int(body["version"]), 1)
	assert_eq(body["game_version"], "0.1.0")
	assert_null(body["picture"])
	assert_eq(reports.pending(), 0)


func test_the_message_has_1_to_500_characters() -> void:
	var reports := _reports()
	assert_eq(await _submit(reports, "   "), "")
	assert_eq(_sent.size(), 0)
	await _submit(reports, "a".repeat(600))
	assert_eq(str(_report(0)["message"]).length(), 500)


func test_offline_reports_wait_at_most_3_and_leave_later_oldest_first() -> void:
	_online = false
	var reports := _reports()
	for i in 3:
		assert_eq(await _submit(reports, "n%d" % i), ProblemReport.QUEUED)
	assert_false(reports.can_write())
	assert_eq(await _submit(reports, "n3"), ProblemReport.FULL)
	_online = true
	var later := _reports()
	assert_eq(later.pending(), 3, "kept on the phone")
	await later.flush(true)
	assert_eq(_sent.map(func(sent: Dictionary) -> String:
		return JSON.parse_string(sent["body"])["p_report"]["message"]), ["n0", "n1", "n2"])
	assert_eq(_reports().pending(), 0)


func test_the_daily_limit_keeps_the_report_and_waits() -> void:
	_replies.append(_reply(200, {"status": "rejected", "error": "daily_limit"}))
	var reports := _reports()
	assert_eq(await _submit(reports), ProblemReport.LIMIT)
	assert_eq(reports.pending(), 1)
	await reports.flush()
	assert_eq(_sent.size(), 1, "not sent again at once")
	_now += ProblemReport.LIMIT_SECONDS
	await reports.flush()
	assert_eq(reports.pending(), 0)


func test_an_invalid_report_is_dropped_and_a_server_error_keeps_it() -> void:
	_replies.append(_reply(200, {"status": "rejected", "error": "invalid_payload"}))
	var reports := _reports()
	assert_eq(await _submit(reports), ProblemReport.REFUSED)
	assert_eq(reports.pending(), 0)
	_replies.append(_reply(500))
	assert_eq(await _submit(reports), ProblemReport.QUEUED)
	assert_eq(reports.pending(), 1)
	reports.clear()
	assert_eq(_reports().pending(), 0)


func test_the_state_holds_the_rank_the_last_level_and_the_team_only() -> void:
	var player := PlayerState.new_game(0)
	var state := ProblemReport.short_state(player, PackedStringArray(["a", "b"]))
	assert_eq(state.keys(), ["rank", "last_level", "team"])
	assert_eq(state["last_level"], "")
	for unit: Dictionary in state["team"]:
		assert_eq(unit.keys(), ["monster_id", "level"])


func test_the_picture_covers_the_private_areas_and_fits_the_limits() -> void:
	var shot := Image.create(1080, 2400, false, Image.FORMAT_RGBA8)
	shot.fill(Color.WHITE)
	var encoded := ProblemReport.encode_picture(shot, [Rect2(0, 0, 540, 1200)])
	var bytes := Marshalls.base64_to_raw(encoded)
	assert_lte(bytes.size(), ProblemReport.PICTURE_BYTES)
	var image := Image.new()
	assert_eq(image.load_jpg_from_buffer(bytes), OK)
	assert_eq(image.get_size(), Vector2i(288, 640))
	assert_almost_eq(image.get_pixel(20, 20).r, ProblemReport.MASK.r, 0.05)
	assert_almost_eq(image.get_pixel(270, 600).r, 1.0, 0.05)
	assert_eq(shot.get_pixel(0, 0), Color.WHITE, "the caller's image is left alone")


func test_a_noisy_picture_stays_under_200_kb() -> void:
	var rng := Rng.new(1)
	var data := PackedByteArray()
	data.resize(720 * 1280 * 3)
	for i in data.size():
		data[i] = rng.int_range(0, 255)
	var shot := Image.create_from_data(720, 1280, false, Image.FORMAT_RGB8, data)
	var encoded := ProblemReport.encode_picture(shot, [])
	assert_ne(encoded, "")
	assert_lte(Marshalls.base64_to_raw(encoded).size(), ProblemReport.PICTURE_BYTES)
