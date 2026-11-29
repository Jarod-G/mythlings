extends GutTest
## E6-6: the Daily Echo. A boss and element per game day, 3 scored attempts of 60 s, essences of
## that element, open at rank 10, and the C4 submission.

const NOW := 1796083200
const DAY := 86400
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var loader: DataLoader
var echo: Echo


func before_all() -> void:
	loader = DataLoader.new()
	echo = Echo.load_from(loader)


func _state(rank := 10, level := 20) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": level, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func _team() -> Array:
	return TEAM.map(func(unit: Array) -> Dictionary:
		return {"monster_id": unit[0], "row": unit[1], "col": unit[2]})


# --- the day ---------------------------------------------------------------------------

func test_the_element_changes_every_day_and_comes_back() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var elements := []
	for i in 7:
		elements.append(echo.of_day(GameDay.of(NOW + i * DAY))["element"])
	for i in 6:
		assert_ne(elements[i], elements[i + 1], str(i))
	assert_eq(elements[6], elements[0])
	var distinct := {}
	for element: String in elements:
		distinct[element] = true
	assert_eq(distinct.size(), 6)
	assert_eq(echo.of_day("not a day"), {})


func test_each_boss_is_a_boss_of_its_element() -> void:
	var enemies := DataLoader.new().load_table("enemies")
	for i in 6:
		var today := echo.of_day(GameDay.of(NOW + i * DAY))
		assert_true(enemies[today["boss_id"]]["is_boss"])
		assert_eq(enemies[today["boss_id"]]["element"], today["element"])


# --- attempts ---------------------------------------------------------------------------

func test_an_attempt_scores_pays_essences_and_builds_the_submission() -> void:
	var state := _state()
	watch_signals(state)
	var result := echo.fight(state, _team(), NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq(result["day"], GameDay.of(NOW))
	var end: Dictionary = result["log"]["events"][-1]
	assert_eq(result["score"], end["score"])
	assert_gt(result["score"], 0)
	assert_lte(end["duration"], 60.0)
	assert_eq(state.get_essence(result["element"]), result["essences"])
	assert_gt(result["essences"], 0)
	assert_eq(state.get_echo(result["day"]), {"attempts": 1, "best": result["score"]})
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(result["submission"], {"mode": "echo", "period": result["day"],
			"score": result["score"], "team": result["input"]["teams"]["player"],
			"team_power": echo.team_power(state, _team()), "attempts": 1,
			"seed": result["input"]["seed"]})
	assert_eq(result["input"]["mode"], "boss")
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_three_attempts_a_day_keep_the_best_and_come_back_the_next_day() -> void:
	var state := _state()
	assert_eq(echo.attempts_left(state, GameDay.of(NOW)), 3)
	var best := 0
	for i in 3:
		var result := echo.fight(state, _team(), NOW)
		best = maxi(best, result["score"])
		assert_eq(result["submission"]["attempts"], i + 1)
	assert_eq(state.get_echo(GameDay.of(NOW))["best"], best)
	assert_eq(echo.attempts_left(state, GameDay.of(NOW)), 0)
	var before := state.to_dict()
	assert_gt(echo.fight(state, _team(), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_eq(echo.fight(state, _team(), NOW + DAY)["errors"], PackedStringArray())


func test_a_clock_set_back_gives_no_new_attempt() -> void:
	var state := _state()
	echo.fight(state, _team(), NOW)
	var before := state.to_dict()
	assert_gt(echo.fight(state, _team(), NOW - DAY)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)


func test_the_same_team_scores_the_same_all_day() -> void:
	var first := echo.fight(_state(), _team(), NOW)
	var second := echo.fight(_state(), _team(), NOW + 3600)
	assert_eq(second["score"], first["score"])


func test_the_echo_opens_at_rank_ten() -> void:
	var state := _state(9)
	assert_false(echo.is_open(state))
	var before := state.to_dict()
	assert_gt(echo.fight(state, _team(), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_true(echo.is_open(_state(10)))


func test_a_team_needs_five_owned_monsters() -> void:
	var state := _state()
	var unowned := _team()
	unowned[0] = {"monster_id": "nobody", "row": 0, "col": 0}
	var before := state.to_dict()
	for team: Array in [_team().slice(0, 4), unowned]:
		assert_gt(echo.fight(state, team, NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)


func test_team_power_grows_with_the_monsters() -> void:
	assert_gt(echo.team_power(_state(10, 30), _team()), echo.team_power(_state(10, 20), _team()))


func test_bad_attempts_are_refused_by_the_state() -> void:
	var state := _state()
	var before := state.to_dict()
	assert_false(state.record_echo_attempt("today", 1, "flame", 1, NOW))
	assert_false(state.record_echo_attempt("2026-11-30", -1, "flame", 1, NOW))
	assert_false(state.record_echo_attempt("2026-11-30", 1, "wood", 1, NOW))
	assert_eq(state.to_dict(), before)
