extends GutTest
## E6-11: finished Titan weeks are claimed with the server's final rank (E6-7, E6-8).

const DIR := "user://test_titan_ranks"
# Wednesday of week 2026-W49.
const NOW := 1796212800
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _now := NOW
var _mine := {}  # "mode week" -> row or null
var _asked: Array[String] = []
var _titan: Titan


func before_all() -> void:
	_titan = Titan.load_from(DataLoader.new())


func before_each() -> void:
	_now = NOW
	_mine.clear()
	_asked.clear()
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
	var asked: Dictionary = JSON.parse_string(body)
	var key := "%s %s" % [asked["p_mode"], asked["p_period"]]
	_asked.append(key)
	return {"status": 200, "body": JSON.stringify(_mine.get(key))}


func _ranks() -> TitanRanks:
	var clock := func() -> int: return _now
	var account := PlayerAccount.new("http://server.test", "key", _transport,
			DIR + "/session.json", clock)
	var scores := ScoreService.new("http://server.test", "key", account, _transport, "0.1.0",
			DIR + "/queue.json", clock, DIR + "/cache.json")
	return TitanRanks.new(_titan, scores)


## A player whose last Free Titan attempt was in `week`.
func _state(week := "2026-W48", day := "2026-11-25") -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	var state := PlayerState.from_dict(data)
	if week != "":
		assert_true(state.record_titan_attempt(week, day, 1000, 0, NOW))
	return state


func _row(rank: int, total: int) -> Dictionary:
	var team := []
	for i in TEAM.size():
		team.append({"monster_id": TEAM[i], "level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "row": i / 3, "col": i % 3})
	return {"rank": rank, "total": total, "player_id": "user-1", "score": 1000,
			"team_power": 9000, "attempts": 1, "team": team}


func test_a_finished_week_is_paid_once() -> void:
	_mine["titan_free 2026-W48"] = _row(300, 1000)
	var state := _state()
	var paid: Array[Dictionary] = await _ranks().claim(state, NOW)
	var reward := _titan.rank_reward(300, 1000)
	assert_eq(paid.size(), 1)
	assert_eq(paid[0], {"week": "2026-W48", "balanced": false, "rank": 300, "total": 1000,
			"scales": reward["scales"], "mist_shards": reward["mist_shards"]})
	assert_eq(state.get_currency("scales"), reward["scales"])
	assert_eq(state.get_titan()["ranked_week"], "2026-W48")
	_asked.clear()
	assert_eq(await _ranks().claim(state, NOW), [] as Array[Dictionary])
	assert_eq(_asked.size(), 0)


func test_a_top_100_rank_rests_the_best_of_the_ranked_team() -> void:
	_mine["titan_free 2026-W48"] = _row(4, 1000)
	var state := _state()
	var paid: Array[Dictionary] = await _ranks().claim(state, NOW)
	assert_eq(paid.size(), 1)
	assert_eq(_titan.exhausted(state, GameDay.of(NOW)).size(), 2)


func test_the_current_week_and_an_unplayed_titan_are_not_asked() -> void:
	await _ranks().claim(_state("2026-W49", "2026-12-01"), NOW)
	assert_eq(_asked, ["titan_free 2026-W48"] as Array[String])
	_asked.clear()
	await _ranks().claim(_state(""), NOW)
	assert_eq(_asked.size(), 0)


func test_last_week_is_claimed_even_after_a_new_attempt() -> void:
	_mine["titan_free 2026-W48"] = _row(300, 1000)
	var state := _state()
	state.record_titan_attempt("2026-W49", "2026-12-01", 500, 0, NOW)
	assert_eq((await _ranks().claim(state, NOW)).size(), 1)


func test_an_older_week_comes_first() -> void:
	_mine["titan_free 2026-W46"] = _row(300, 1000)
	_mine["titan_free 2026-W48"] = _row(400, 1000)
	var paid: Array[Dictionary] = await _ranks().claim(_state("2026-W46", "2026-11-11"), NOW)
	assert_eq(paid.map(func(entry: Dictionary) -> String: return entry["week"]),
			["2026-W46", "2026-W48"])
	assert_eq(_asked[0], "titan_free 2026-W46")


func test_a_rank_read_before_the_week_closed_is_not_final() -> void:
	# Monday 2026-11-30 at 04:05 Paris: still in the grace delay.
	_now = 1796007900
	_mine["titan_free 2026-W48"] = _row(300, 1000)
	var state := _state()
	assert_eq((await _ranks().claim(state, _now)).size(), 0)
	_now += 600
	assert_eq((await _ranks().claim(state, _now)).size(), 1)


func test_no_score_or_no_reward_changes_nothing() -> void:
	var state := _state()
	assert_eq((await _ranks().claim(state, NOW)).size(), 0)
	_now += 600
	_mine["titan_free 2026-W48"] = _row(900, 1000)
	assert_eq((await _ranks().claim(state, _now)).size(), 0)
	assert_eq(state.get_titan()["ranked_week"], "")
