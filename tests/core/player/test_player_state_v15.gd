extends GutTest
## Contract C3 version 15: saved teams (#747).

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V14_PATH := "res://tests/fixtures/player/c3_v14_state.json"
const NOW := 1796644800


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _state() -> PlayerState:
	return PlayerState.from_dict(_read(EXAMPLE_PATH))


func _units(id := "granite_ram") -> Array:
	return [{"monster_id": id, "row": 1, "col": 2}]


func test_v14_migrates_with_three_empty_slots() -> void:
	var migrated := PlayerState.migrate(_read(V14_PATH))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["saved_teams"], [null, null, null])
	assert_eq(migrated["team"], _state().to_dict()["team"], "the team keeps its meaning")


func test_the_example_keeps_its_saved_team_and_reads_a_copy() -> void:
	var state := _state()
	assert_eq(state.get_saved_teams()[0]["name"], "Boss")
	state.get_saved_teams()[0]["units"].clear()
	assert_eq(state.get_saved_teams()[0]["units"].size(), 1)


func test_a_team_is_saved_trimmed_and_an_empty_one_frees_the_slot() -> void:
	var state := _state()
	assert_eq(state.set_saved_team(2, "  Puits  ", _units(), NOW), PackedStringArray())
	assert_eq(state.get_saved_teams()[2]["name"], "Puits")
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())
	assert_eq(state.set_saved_team(2, "", [], NOW), PackedStringArray())
	assert_eq(state.get_saved_teams()[2], null)


func test_bad_saves_change_nothing() -> void:
	var state := _state()
	var before := state.get_saved_teams()
	var twice := [_units()[0], _units("ember_fox")[0]]
	for bad: Array in [[3, "A", _units()], [-1, "A", _units()], [1, "   ", _units()],
			[1, "a".repeat(17), _units()], [1, "A", _units("nobody")], [1, "A", twice]]:
		assert_false(state.set_saved_team(bad[0], bad[1], bad[2], NOW).is_empty(), str(bad))
	assert_eq(state.get_saved_teams(), before)


func test_broken_slots_are_refused() -> void:
	var unit: Dictionary = _units("ember_fox")[0]
	for bad: Variant in [{}, [], [null, null], [null, null, 1],
			[{"name": "A", "units": []}, null, null],
			[{"name": "A", "units": [unit], "extra": 1}, null, null],
			[{"units": [unit]}, null, null]]:
		var data := _read(EXAMPLE_PATH)
		data["saved_teams"] = bad
		assert_false(PlayerState.validate(PlayerState.migrate(data)).is_empty(), str(bad))


func test_units_no_longer_owned_are_dropped_on_load() -> void:
	var data := _read(EXAMPLE_PATH)
	data["saved_teams"][0]["units"].append(_units("nobody")[0])
	data["saved_teams"][1] = {"name": "Gone", "units": _units("nobody")}
	var state := PlayerState.from_dict(data)
	assert_eq(state.get_saved_teams()[0]["units"].size(), 1)
	assert_eq(state.get_saved_teams()[1], null)
