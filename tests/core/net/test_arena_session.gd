extends GutTest
## E6-41: seasons, defense, opponents and a fight, against a fake server.

const DIR := "user://test_arena_session"
const URL := "http://server.test"
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var _now := 1796083200
var _calls: Array[String] = []
## function -> answer body; a missing one is 404.
var _answers := {}
var _arena: Arena


func before_all() -> void:
	_arena = Arena.load_from(DataLoader.new())


func before_each() -> void:
	_now = 1796083200
	_calls.clear()
	_answers = {"arena_defense_set": {}, "arena_ack_season": {}}
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(_method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	# The result takes a while, so that calls can overlap.
	if url.ends_with("arena_submit"):
		await get_tree().process_frame
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 999999, "user": {"id": "user-1"}})}
	if url.contains("/players"):
		return {"status": 201, "body": ""}
	if url.contains("arena_public"):
		_calls.append(url)
		return {"status": 200 if _answers.has("arena_public") else 404,
				"body": JSON.stringify(_answers.get("arena_public", {}))}
	_calls.append(url.get_file())
	if not _answers.has(url.get_file()):
		return {"status": 404, "body": "{}"}
	var body := {"status": "ok"}
	body.merge(_answers[url.get_file()], true)
	return {"status": 200, "body": JSON.stringify(body)}


func _session() -> ArenaSession:
	var clock := func() -> int: return _now
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/account.json", clock)
	var api := ArenaApi.new(URL, "anon-key", account, _transport, "1.2.3", "", clock)
	return ArenaSession.new(_arena, api, DIR + "/session.json", clock)


func _state() -> PlayerState:
	var data := PlayerState.new_game(_now).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": 20, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": _now}
	var state := PlayerState.from_dict(data)
	state.set_arena_defense(_team(), _now)
	return state


func _team() -> Array:
	return TEAM.map(func(u: Array) -> Dictionary:
		return {"monster_id": u[0], "row": u[1], "col": u[2]})


func test_an_ended_season_is_paid_once_and_acknowledged() -> void:
	_answers["arena_me"] = {"rating": 1300, "season_results": [
			{"season": "2026-11", "grade": "gold", "rank": 8, "title": true}]}
	var state := _state()
	var first: Dictionary = await _session().sync(state)
	assert_eq(first["seasons"], [{"season": "2026-11", "grade": "gold", "rank": 8, "title": true,
			"shards": 70}])
	assert_eq(state.get_currency("mist_shards"), 70)
	assert_true(state.owns_title("arena_champion"))
	var again: Dictionary = await _session().sync(state)
	assert_eq(again["seasons"], [])
	assert_eq(state.get_currency("mist_shards"), 70)
	assert_eq(_calls.count("arena_ack_season"), 2)


func test_the_defense_is_sent_when_it_changes_and_once_a_day() -> void:
	var state := _state()
	await _session().upload_defense(state)
	await _session().upload_defense(state)
	assert_eq(_calls.count("arena_defense_set"), 1)
	_now += 86400
	await _session().upload_defense(state)
	assert_eq(_calls.count("arena_defense_set"), 2)


func test_offers_are_kept_and_refreshed_once_a_day() -> void:
	_answers["arena_opponents"] = {"opponents": [{"fight_id": "f1"}]}
	await _session().opponents()
	await _session().opponents()
	assert_eq(_calls.count("arena_opponents"), 1)
	assert_true((await _session().refresh_opponents())["ok"])
	assert_eq((await _session().refresh_opponents())["error"], "refresh_used")
	assert_eq(_calls.count("arena_opponents"), 2)


func test_a_fight_is_started_fought_and_sent() -> void:
	var state := _state()
	_answers["arena_start"] = {"seed": 9, "defense": _arena.units_of(state, _team())}
	_answers["arena_submit"] = {"delta": 12, "rating": 1012, "reward": 2}
	var result: Dictionary = await _session().fight(state, _team(), {"fight_id": "f1",
			"c1_version": 6})
	assert_eq(result["error"], "")
	assert_eq([result["delta"], result["rating"], result["reward"]], [12, 1012, 2])
	assert_eq(state.get_currency("mist_shards"), 2)
	assert_false(result["fight"]["log"].is_empty())


func test_two_overlapping_syncs_send_and_pay_a_waiting_result_once() -> void:
	var state := _state()
	_answers["arena_me"] = {"rating": 1000, "season_results": []}
	_answers["arena_start"] = {"seed": 9, "defense": _arena.units_of(state, _team())}
	var session := _session()
	# No `arena_submit` yet: the result waits.
	assert_true((await session.fight(state, _team(), {"fight_id": "f1"}))["pending"])
	_answers["arena_submit"] = {"delta": 12, "rating": 1012, "reward": 2}
	_calls.clear()
	var late: Array[int] = []
	var sync := func() -> void: late.append((await session.sync(state))["late"])
	sync.call()
	sync.call()
	await wait_process_frames(5)
	late.sort()
	assert_eq(late, [0, 2] as Array[int])
	assert_eq(_calls.count("arena_submit"), 1)
	assert_eq(state.get_currency("mist_shards"), 2)


func test_a_paid_season_is_told_once_even_if_paid_elsewhere() -> void:
	_answers["arena_me"] = {"season_results": [{"season": "2026-11", "grade": "gold", "rank": 1}]}
	var state := _state()
	await _session().sync(state)
	assert_eq(_session().take_season_news().size(), 1)
	assert_eq(_session().take_season_news(), [])


func test_the_standings_of_the_profile_and_of_another_player() -> void:
	var session := _session()
	assert_eq(await session.standing(), {})
	assert_eq(await session.standing_of("other"), {})
	_answers["arena_me"] = {"rating": 1320}
	_answers["arena_public"] = [{"rating": 1720}]
	assert_eq(await session.standing(), {"grade": "gold", "rating": 1320})
	assert_eq(await session.standing_of("other"), {"grade": "diamond", "rating": 1720})
	assert_string_contains(_calls[-1], "player_id=eq.other&season=eq.2026-12")


func test_nothing_is_counted_without_a_team_or_a_server() -> void:
	var state := _state()
	assert_eq((await _session().fight(state, [], {"fight_id": "f1"}))["error"], "team")
	assert_eq(_calls, [] as Array[String])
	assert_eq((await _session().fight(state, _team(), {"fight_id": "f1"}))["error"], "unavailable")
	assert_eq((await _session().sync(state))["error"], "unavailable")
