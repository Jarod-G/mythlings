extends GutTest
## E6-3: top 100 and "my rank" through `ScoreService`, cached 5 minutes (contract C4 §6, §7).

const DIR := "user://test_leaderboard"
const NOW := 1796083200
const URL := "http://server.test"
const PERIOD := "2026-11-28"

var _now := NOW
var _online := true
var _reads: Array[Dictionary] = []
var _top: Array = []
var _mine: Variant = null
var _status := 200


func before_each() -> void:
	_now = NOW
	_online = true
	_reads.clear()
	_top = [_row(1, "user-2", "Lune", 900), _row(2, "user-1", null, 500)]
	_mine = _row(2, "user-1", null, 500).merged({"total": 2})
	_status = 200
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _row(rank: int, player: String, pseudo: Variant, score: int) -> Dictionary:
	return {"rank": rank, "player_id": player, "pseudo": pseudo, "score": score,
			"team_power": 4000, "attempts": 1, "team": null}


func _transport(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if url.ends_with("/rest/v1/players"):
		return {"status": 201, "body": ""}
	if url.contains("submit_score"):
		return {"status": 200, "body": JSON.stringify({"status": "accepted"})}
	_reads.append({"method": method, "url": url, "headers": headers, "body": body})
	var data: Variant = _top if url.contains("/leaderboard?") else _mine
	return {"status": _status, "body": JSON.stringify(data)}


func _service() -> ScoreService:
	var clock := func() -> int: return _now
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json", clock)
	return ScoreService.new(URL, "anon-key", account, _transport, "0.1.0", DIR + "/queue.json",
			clock, DIR + "/cache.json")


func test_the_top_100_is_read_as_the_contract_says() -> void:
	var result: Dictionary = await _service().fetch_top("echo", PERIOD)
	assert_eq(_reads[0]["url"], URL
			+ "/rest/v1/leaderboard?mode=eq.echo&period=eq.2026-11-28&order=rank.asc&limit=100")
	assert_eq(_reads[0]["method"], HTTPClient.METHOD_GET)
	assert_has(Array(_reads[0]["headers"]), "apikey: anon-key")
	assert_true(result["ok"])
	assert_false(result["from_cache"])
	assert_false(result["offline"])
	assert_eq(result["cached_at"], NOW)
	assert_eq(result["rows"].size(), 2)
	assert_eq(result["rows"][0]["pseudo"], "Lune")
	assert_eq(result["rows"][1]["pseudo"], null)
	assert_eq(typeof(result["rows"][0]["score"]), TYPE_INT)


func test_my_rank_needs_the_account() -> void:
	var result: Dictionary = await _service().fetch_my_rank("echo", PERIOD)
	assert_eq(_reads[0]["url"], URL + "/rest/v1/rpc/my_rank")
	assert_eq(_reads[0]["method"], HTTPClient.METHOD_POST)
	assert_has(Array(_reads[0]["headers"]), "Authorization: Bearer token")
	assert_eq(JSON.parse_string(_reads[0]["body"]), {"p_mode": "echo", "p_period": PERIOD})
	assert_eq(result["row"]["rank"], 2)
	assert_eq(result["row"]["total"], 2)


func test_no_score_is_an_answer_too() -> void:
	_mine = null
	var service := _service()
	var result: Dictionary = await service.fetch_my_rank("echo", PERIOD)
	assert_true(result["ok"])
	assert_eq(result["row"], null)
	await service.fetch_my_rank("echo", PERIOD)
	assert_eq(_reads.size(), 1)


func test_reads_are_cached_five_minutes_per_mode_and_period() -> void:
	var service := _service()
	await service.fetch_top("echo", PERIOD)
	_now += 299
	var cached: Dictionary = await service.fetch_top("echo", PERIOD)
	assert_eq(_reads.size(), 1)
	assert_true(cached["from_cache"])
	assert_false(cached["offline"])
	assert_eq(cached["cached_at"], NOW)
	await service.fetch_top("well", "all")
	assert_eq(_reads.size(), 2)
	_now += 1
	await service.fetch_top("echo", PERIOD)
	assert_eq(_reads.size(), 3)


func test_offline_shows_the_last_cache_even_after_a_restart() -> void:
	await _service().fetch_top("echo", PERIOD)
	await _service().fetch_my_rank("echo", PERIOD)
	_now += 3600
	_online = false
	var service := _service()
	var top: Dictionary = await service.fetch_top("echo", PERIOD)
	var mine: Dictionary = await service.fetch_my_rank("echo", PERIOD)
	assert_true(top["ok"] and top["from_cache"] and top["offline"])
	assert_eq(top["cached_at"], NOW)
	assert_eq(top["rows"][0]["score"], 900)
	assert_eq(typeof(top["rows"][0]["score"]), TYPE_INT)
	assert_eq(mine["row"]["rank"], 2)


func test_offline_without_cache_is_not_ok() -> void:
	_online = false
	var result: Dictionary = await _service().fetch_top("echo", PERIOD)
	assert_false(result["ok"])
	assert_eq(result["rows"], [])


func test_a_server_error_keeps_the_cache() -> void:
	var service := _service()
	await service.fetch_top("echo", PERIOD)
	_now += 600
	_status = 500
	var result: Dictionary = await service.fetch_top("echo", PERIOD)
	assert_true(result["ok"] and result["offline"])
	assert_eq(result["rows"].size(), 2)


func test_an_accepted_score_expires_its_leaderboard() -> void:
	var service := _service()
	await service.fetch_top("echo", PERIOD)
	await service.fetch_my_rank("echo", PERIOD)
	await service.fetch_top("well", "all")
	await service.submit({"mode": "echo", "period": PERIOD, "score": 1, "team": [],
			"team_power": 1, "attempts": 1, "seed": 1})
	_reads.clear()
	await service.fetch_top("echo", PERIOD)
	await service.fetch_my_rank("echo", PERIOD)
	await service.fetch_top("well", "all")
	assert_eq(_reads.size(), 2, "the Well stays cached")
	_online = false


func test_the_rank_of_another_account_is_not_shown() -> void:
	await _service().fetch_my_rank("echo", PERIOD)
	DirAccess.remove_absolute(DIR + "/session.json")
	_online = false
	var result: Dictionary = await _service().fetch_my_rank("echo", PERIOD)
	assert_false(result["ok"])


func test_the_cache_stays_small_and_survives_damage() -> void:
	var service := _service()
	for day in 40:
		_now += 1
		await service.fetch_top("echo", "day-%d" % day)
	var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/cache.json"))
	assert_eq(stored.size(), LeaderboardCache.ENTRIES_MAX)
	assert_true(stored.has("top|echo|day-39"))
	FileAccess.open(DIR + "/cache.json", FileAccess.WRITE).store_string("[nope")
	_online = false
	assert_false((await _service().fetch_top("echo", "day-39"))["ok"])
