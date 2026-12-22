extends GutTest
## E11-10: the events of `events.csv`, their state and their next reset.

## 2026-12-01 12:00 UTC, a Tuesday, 13:00 in Paris.
const NOW := 1796126400
const HOUR := 3600

var _loader: DataLoader
var _board: EventBoard


func before_each() -> void:
	_loader = DataLoader.new()
	_board = EventBoard.load_from(_loader)


func _entry(id: String, rank := 10, chapters := 1) -> Dictionary:
	for entry: Dictionary in _board.entries(rank, chapters, NOW):
		if entry["id"] == id:
			return entry
	return {}


func test_the_data_lists_the_events_by_tab_and_order() -> void:
	assert_eq(_loader.errors, PackedStringArray())
	var expected := {"daily": ["echo", "challenge", "well", "garden", "fishing", "race"], "weekly": ["rare_hunt", "titan", "balanced_titan", "mine", "lost_echoes"],
			"monthly": ["arena", "limited", "seasonal_well"]}
	for period: String in expected:
		var ids: Array = _board.entries(1, 0, NOW).filter(func(e: Dictionary) -> bool:
				return e["period"] == period).map(func(e: Dictionary) -> String: return e["id"])
		assert_eq(ids, expected[period], period)


func test_a_built_unlocked_event_is_open() -> void:
	var echo := _entry("echo")
	assert_true(echo["open"])
	assert_false(echo["locked"])
	assert_eq(echo["screen"], "echo")


func test_a_locked_event_is_not_open_and_has_no_countdown() -> void:
	var echo := _entry("echo", 9)
	assert_false(echo["open"])
	assert_true(echo["locked"])
	assert_eq(echo["reset_in"], 0)


func test_an_event_without_a_screen_is_never_open() -> void:
	assert_false(_entry("balanced_titan", 99, 9)["open"])
	assert_false(_entry("balanced_titan", 99, 9)["locked"])
	assert_true(_entry("balanced_titan", 99, 0)["locked"])
	assert_false(_entry("limited")["open"])
	assert_false(_entry("limited")["locked"])


func test_countdowns_follow_the_reset_of_the_event() -> void:
	# Next 04:00 in Paris: Wednesday 03:00 UTC; next Monday: the 7th.
	assert_eq(_entry("echo")["reset_in"], 15 * HOUR)
	assert_eq(_entry("titan")["reset_in"], 5 * 24 * HOUR + 15 * HOUR)
	assert_eq(_entry("well")["reset_in"], 0)


func test_a_bad_row_is_reported_and_left_out() -> void:
	var row := {"screen": "", "unlock": "", "reset": "", "period": "daily", "order": 1, "art": "lock"}
	var board := EventBoard.new(_loader, {
		"a": row.merged({"id": "a", "reset": "yearly"}, true),
		"b": row.merged({"id": "b", "unlock": "nope"}, true),
		"c": row.merged({"id": "c", "period": "hourly"}, true),
	}, UnlockRules.load_from(_loader))
	assert_eq(board.entries(1, 0, NOW), [])
	assert_eq(_loader.errors.size(), 3, "%s" % [_loader.errors])


## A player of `rank` with the chapter 1 done when `chapters`.
func _state(rank := 10, chapters := 1) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	if chapters > 0:
		data["campaign"]["stars"]["dunes_20"] = 1
	return PlayerState.from_dict(data)


func _by_id(states: Array) -> Dictionary:
	var result := {}
	for entry: Dictionary in states:
		result[entry["id"]] = entry
	return result


func test_states_tell_what_waits_in_each_tab() -> void:
	var states := _board.states(_state(), NOW)
	var by_id := _by_id(states)
	assert_eq([by_id["echo"]["status"], by_id["echo"]["alert"]], ["playable", true])
	assert_eq([by_id["echo"]["attempts_left"], by_id["echo"]["attempts_max"]], [3, 3])
	assert_eq([by_id["well"]["status"], by_id["well"]["alert"]], ["playable", false])
	assert_eq([by_id["well"]["progress"], by_id["well"]["total"] > 0], [0, true])
	assert_eq(by_id["arena"]["status"], "playable")
	assert_eq([EventBoard.alerts(states, "daily"), EventBoard.alerts(states, "weekly"),
			EventBoard.alerts(states, "monthly")], [4, 3, 0])


func test_the_mine_tells_its_picks_and_depth_until_the_chest_is_taken() -> void:
	var state := _state()
	var mine: Dictionary = _by_id(_board.states(state, NOW))["mine"]
	assert_eq([mine["status"], mine["alert"]], ["playable", true])
	assert_eq([mine["picks"], mine["picks_max"], mine["row"], mine["rows"]], [12, 12, 0, 12])
	var game := Mine.load_from(_loader)
	var entry := game.view(state, GameDay.of(NOW))
	entry["opened"] = [3, 10, 17]
	entry["picks"] = 0
	assert_eq(state.save_side_game(Mine.GAME_ID, entry, {}, [], NOW), PackedStringArray())
	mine = _by_id(_board.states(state, NOW))["mine"]
	assert_eq([mine["status"], mine["alert"], mine["row"]], ["waiting", false, 3])
	entry["chest_taken"] = true
	assert_eq(state.save_side_game(Mine.GAME_ID, entry, {}, [], NOW), PackedStringArray())
	assert_eq(_by_id(_board.states(state, NOW))["mine"]["status"], "done")


func test_a_done_event_goes_below_the_ones_to_play() -> void:
	var state := _state()
	var day := GameDay.of(NOW)
	for i in 3:
		state.record_echo_attempt(day, 10, "flame", 1, NOW, 0)
	var states := _board.states(state, NOW)
	assert_eq(_by_id(states)["echo"]["status"], "done")
	var daily: Array = states.filter(func(e: Dictionary) -> bool: return e["period"] == "daily") \
			.map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(daily, ["challenge", "well", "garden", "fishing", "race", "echo"])
	assert_eq(EventBoard.alerts(states, "daily"), 3)


func test_locked_events_come_last_without_alert() -> void:
	var states := _board.states(_state(1, 0), NOW)
	var by_id := _by_id(states)
	for id: String in ["echo", "titan", "well"]:
		assert_eq([by_id[id]["status"], by_id[id]["alert"]], ["locked", false], id)
	assert_eq(states[-1]["status"], "locked")
	assert_ne(by_id["echo"]["boss_id"], "", "its silhouette still shows")


func test_each_tab_has_its_reset() -> void:
	assert_eq(_board.period_reset_in("daily", NOW), 15 * HOUR)
	assert_eq(_board.period_reset_in("weekly", NOW), 5 * 24 * HOUR + 15 * HOUR)
	# From Tuesday 1 December to 1 January.
	assert_eq(_board.period_reset_in("monthly", NOW), 30 * 24 * HOUR + 15 * HOUR)
