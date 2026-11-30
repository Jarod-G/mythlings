extends GutTest
## E10-18: the profile's progress and its daily team snapshot.

const NOW := 1796083200
const DAY := 86400
const TEAM := ["ember_fox", "tide_sprite"]

var _rules: ProfileSummary


func before_all() -> void:
	_rules = ProfileSummary.load_from(DataLoader.new())


func _state(team := TEAM) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 5, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for i in team.size():
		data["team"].append({"monster_id": team[i], "row": 0, "col": i})
	data["well"]["floor"] = 7
	data["campaign"]["stars"] = {"dunes_01": 3, "dunes_02": 1}
	return PlayerState.from_dict(data)


func test_the_progress_of_a_player() -> void:
	var progress := _rules.progress(_state())
	assert_eq(progress, {"owned": 2, "total": 24, "well_floor": 7, "stars": 4, "max_stars": 120})


func test_the_first_snapshot_takes_the_team_and_its_power() -> void:
	var state := _state()
	assert_true(_rules.refresh(state, NOW))
	var snapshot := state.get_profile_snapshot()
	assert_eq(snapshot["team"], TEAM)
	assert_eq(snapshot["taken_at"], NOW)
	assert_gt(snapshot["power"], 0)


func test_it_is_taken_again_after_a_day_only() -> void:
	var state := _state()
	_rules.refresh(state, NOW)
	state.set_team([{"monster_id": "tide_sprite", "row": 0, "col": 0}], NOW)
	assert_false(_rules.refresh(state, NOW + DAY - 1))
	assert_false(_rules.refresh(state, NOW - DAY), "a clock set back waits")
	assert_eq(state.get_profile_snapshot()["team"], TEAM)
	assert_true(_rules.refresh(state, NOW + DAY))
	assert_eq(state.get_profile_snapshot()["team"], ["tide_sprite"])


func test_an_empty_team_keeps_the_last_snapshot() -> void:
	var state := _state([])
	assert_false(_rules.refresh(state, NOW))
	assert_eq(state.get_profile_snapshot()["taken_at"], 0)
