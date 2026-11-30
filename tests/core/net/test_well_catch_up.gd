extends GutTest
## A best Well floor the server does not have is sent once.

const DIR := "user://test_well_catch_up"
const NOW := 1796212800
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _mine: Variant = null  # the row of my_rank
var _online := true
var _sent: Array[Dictionary] = []
var _well: Well


func before_all() -> void:
	_well = Well.load_from(DataLoader.new())


func before_each() -> void:
	_mine = null
	_online = true
	_sent.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(_method: int, url: String, _headers: PackedStringArray,
		body: String) -> Dictionary:
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 10000000, "user": {"id": "user-1"}})}
	if url.ends_with("/rest/v1/players"):
		return {"status": 201, "body": ""}
	if not _online:
		return {"status": 0, "body": ""}
	if url.ends_with("/submit_score"):
		_sent.append(JSON.parse_string(body))
		return {"status": 200, "body": JSON.stringify({"status": "accepted"})}
	return {"status": 200, "body": JSON.stringify(_mine)}


func _run(floor_number: int) -> void:
	var clock := func() -> int: return NOW
	var account := PlayerAccount.new("http://server.test", "key", _transport,
			DIR + "/session.json", clock)
	var scores := ScoreService.new("http://server.test", "key", account, _transport, "0.1.0",
			DIR + "/queue.json", clock, DIR + "/cache.json")
	var data := PlayerState.new_game(NOW).to_dict()
	data["well"]["floor"] = floor_number
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 5, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	await WellCatchUp.run(_well, scores, PlayerState.from_dict(data))


func test_a_floor_the_server_lacks_is_sent() -> void:
	await _run(8)
	assert_eq(_sent.size(), 1)
	assert_eq(int(_sent[0]["score"]), 8)


func test_a_floor_above_the_ranked_one_is_sent() -> void:
	_mine = {"rank": 1, "score": 7}
	await _run(8)
	assert_eq(_sent.size(), 1)


func test_a_known_floor_is_not_sent_again() -> void:
	_mine = {"rank": 1, "score": 8}
	await _run(8)
	assert_eq(_sent.size(), 0)


func test_nothing_is_sent_without_a_floor_or_an_answer() -> void:
	await _run(0)
	_online = false
	await _run(8)
	_online = true
	assert_eq(_sent.size(), 0)
