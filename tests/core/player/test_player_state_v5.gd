extends GutTest
## Contract C3 version 5: legend fatigue and the first top 100 entry, with the migration of a
## version 4 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V4_PATH := "res://tests/fixtures/player/c3_v4_state.json"
const NOW := 1796083200
const EMPTY := {"fatigue_week": "", "exhausted": [], "first_top_100_week": ""}


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_version_is_5_and_the_example_uses_it() -> void:
	assert_eq(PlayerState.VERSION, 5)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), 5)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_4_save_migrates_without_losing_anything() -> void:
	var old := _read(V4_PATH)
	assert_eq(int(old["version"]), 4, "the fixture stays at version 4")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["legends"], EMPTY)
	assert_eq(migrated["titan"]["tier"], 2)


func test_the_legends_read_api_gives_copies() -> void:
	assert_eq(PlayerState.new_game(NOW).get_legends(), EMPTY)
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_legends()["exhausted"], ["ember_fox", "storm_hare"])
	state.get_legends()["exhausted"].clear()
	assert_eq(state.get_legends()["exhausted"].size(), 2)


func test_bad_legends_data_is_refused() -> void:
	for bad: Dictionary in [{"fatigue_week": "48"}, {"first_top_100_week": 3},
			{"exhausted": "ember_fox"}, {"exhausted": ["Bad Id"]},
			{"exhausted": ["ember_fox", "ember_fox"]},
			{"exhausted": ["a", "b", "c", "d", "e"]}, {"extra": 1}]:
		var data := _read(EXAMPLE_PATH)
		data["legends"].merge(bad, true)
		assert_gt(_errors(data).size(), 0, str(bad))
	var empty := _read(EXAMPLE_PATH)
	empty["legends"] = {}
	assert_gt(_errors(empty).size(), 0)
