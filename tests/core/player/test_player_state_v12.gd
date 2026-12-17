extends GutTest
## Contract C3 version 12: the saved team of the Titan and of the daily Echo (#651).

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V11_PATH := "res://tests/fixtures/player/c3_v11_state.json"
const NOW := 1796083200


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _state() -> PlayerState:
	return PlayerState.from_dict(_read(EXAMPLE_PATH))


func _unit(id: String, col: int) -> Dictionary:
	return {"monster_id": id, "row": 0, "col": col}


func test_a_version_11_save_migrates_with_no_mode_team() -> void:
	var old := _read(V11_PATH)
	assert_eq(int(old["version"]), 11, "the fixture stays at version 11")
	var migrated := PlayerState.migrate(old)
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["mode_teams"], {})


func test_each_mode_keeps_its_team_and_the_main_one_is_untouched() -> void:
	var state := _state()
	var main := state.get_team()
	assert_eq(state.set_mode_team("titan", [_unit("ember_fox", 1)], NOW), PackedStringArray())
	assert_eq(state.set_mode_team("echo", [_unit("tide_sprite", 2)], NOW), PackedStringArray())
	var loaded := PlayerState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(loaded.get_mode_team("titan"), [_unit("ember_fox", 1)])
	assert_eq(loaded.get_mode_team("echo"), [_unit("tide_sprite", 2)])
	assert_eq(loaded.get_team(), main)
	assert_eq(state.set_mode_team("echo", [], NOW), PackedStringArray())
	assert_false(state.to_dict()["mode_teams"].has("echo"), "an empty team removes the entry")


func test_a_bad_team_or_mode_changes_nothing() -> void:
	var state := _state()
	assert_false(state.set_mode_team("well", [_unit("ember_fox", 0)], NOW).is_empty())
	assert_false(state.set_mode_team("titan", [_unit("nobody", 0)], NOW).is_empty())
	assert_eq(state.get_mode_team("titan"), [])


func test_a_load_drops_unowned_monsters_and_unknown_modes() -> void:
	var data := _read(EXAMPLE_PATH)
	data["mode_teams"] = {"titan": [_unit("nobody", 0), _unit("ember_fox", 1)],
			"echo": [_unit("nobody", 0)], "race": [_unit("ember_fox", 0)]}
	var state := PlayerState.from_dict(data)
	assert_eq(state.get_mode_team("titan"), [_unit("ember_fox", 1)])
	assert_eq(state.to_dict()["mode_teams"].keys(), ["titan"])


func test_the_first_time_a_mode_starts_from_the_main_team() -> void:
	var state := _state()
	assert_eq(Array(ModeTeam.roster(state, "titan")), state.get_team())
	ModeTeam.remember(state, "titan", [_unit("ember_fox", 1)], PackedStringArray(), NOW)
	assert_eq(Array(ModeTeam.roster(state, "titan")), [_unit("ember_fox", 1)])
	assert_eq(Array(ModeTeam.roster(state, "echo")), state.get_team())


func test_a_swap_for_an_exhausted_monster_does_not_forget_it() -> void:
	var state := _state()
	var saved := [_unit("ember_fox", 1)]
	ModeTeam.remember(state, "titan", saved, PackedStringArray(), NOW)
	ModeTeam.remember(state, "titan", [_unit("tide_sprite", 1)], PackedStringArray(["ember_fox"]), NOW)
	assert_eq(state.get_mode_team("titan"), saved)
