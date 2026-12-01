extends GutTest
## Contract C3 version 6: the profile snapshot, with the migration of a version 5 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V5_PATH := "res://tests/fixtures/player/c3_v5_state.json"
const NOW := 1796083200
const EMPTY := {"taken_at": 0, "team": [], "power": 0}


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_example_is_valid_at_the_current_version() -> void:
	assert_gte(PlayerState.VERSION, 6)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), PlayerState.VERSION)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_5_save_migrates_without_losing_anything() -> void:
	var old := _read(V5_PATH)
	assert_eq(int(old["version"]), 5, "the fixture stays at version 5")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["profile_snapshot"], EMPTY)
	assert_eq(migrated["legends"]["exhausted"], ["ember_fox", "storm_hare"])


func test_the_snapshot_read_api_gives_copies() -> void:
	assert_eq(PlayerState.new_game(NOW).get_profile_snapshot(), EMPTY)
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	state.get_profile_snapshot()["team"].clear()
	assert_eq(state.get_profile_snapshot()["team"].size(), 5)


func test_a_snapshot_is_recorded() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	watch_signals(state)
	assert_true(state.record_profile_snapshot(["storm_hare", "ember_fox"], 900, NOW + 60))
	assert_eq(state.get_profile_snapshot(),
			{"taken_at": NOW + 60, "team": ["storm_hare", "ember_fox"], "power": 900})
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_bad_snapshot_changes_nothing() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var before := state.to_dict()
	for team: PackedStringArray in [["nobody"], ["ember_fox", "ember_fox"],
			["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare", "ember_fox"]]:
		assert_false(state.record_profile_snapshot(team, 10, NOW), str(team))
	assert_false(state.record_profile_snapshot(["ember_fox"], -1, NOW))
	assert_eq(state.to_dict(), before)


func test_bad_snapshot_data_is_refused() -> void:
	for bad: Dictionary in [{"taken_at": -1}, {"power": "1"}, {"team": "ember_fox"},
			{"team": ["Bad Id"]}, {"team": ["a", "a"]}, {"team": ["a", "b", "c", "d", "e", "f"]},
			{"extra": 1}]:
		var data := _read(EXAMPLE_PATH)
		data["profile_snapshot"].merge(bad, true)
		assert_gt(_errors(data).size(), 0, str(bad))
	var empty := _read(EXAMPLE_PATH)
	empty["profile_snapshot"] = {}
	assert_gt(_errors(empty).size(), 0)
