extends GutTest
## Contract C3 version 2: campaign progress, the daily sweep count and the Well floor, with the
## migration of a version 1 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V1_PATH := "res://tests/fixtures/player/c3_v1_state.json"
const NOW := 1796083200

var example: Dictionary


func before_each() -> void:
	example = _read(EXAMPLE_PATH)


func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_true(parsed is Dictionary, path)
	return parsed if parsed is Dictionary else {}


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_version_is_2_and_the_example_uses_it() -> void:
	assert_eq(PlayerState.VERSION, 2)
	assert_eq(int(example["version"]), 2)
	assert_eq(_errors(example), PackedStringArray())


func test_a_new_game_has_no_progress() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(state.get_campaign_stars(), {})
	assert_eq(state.get_level_stars("dunes_01"), 0)
	assert_eq(state.get_sweeps_used("2026-11-29"), 0)
	assert_eq(state.get_well_floor(), 0)


func test_a_version_1_save_migrates_without_losing_anything() -> void:
	var old := _read(V1_PATH)
	assert_eq(int(old["version"]), 1, "the fixture stays at version 1")
	var state := PlayerState.from_dict(old)
	assert_not_null(state)
	var migrated := state.to_dict()
	assert_eq(migrated["version"], 2)
	assert_eq(migrated["campaign"], {"stars": {}, "sweeps": {"day": "", "count": 0}})
	assert_eq(migrated["well"], {"floor": 0})
	var kept := PlayerState.migrate(old)
	var original: Dictionary = PlayerState._normalize(old.duplicate(true))
	for key: String in old:
		if key != "version":
			assert_eq(kept[key], original[key], key)


func test_the_read_api_exposes_the_progress() -> void:
	var state := PlayerState.from_dict(example)
	assert_eq(state.get_level_stars("dunes_01"), 3)
	assert_eq(state.get_level_stars("dunes_02"), 1)
	assert_eq(state.get_level_stars("dunes_20"), 0)
	assert_eq(state.get_sweeps_used("2026-11-28"), 4)
	assert_eq(state.get_sweeps_used("2026-11-29"), 0, "the count belongs to its game day")
	assert_eq(state.get_well_floor(), 12)
	state.get_campaign_stars().clear()
	assert_eq(state.get_campaign_stars().size(), 2, "a copy")


func test_the_progress_survives_the_save_format() -> void:
	var state := PlayerState.from_dict(example)
	var reloaded := PlayerState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(reloaded.to_dict(), state.to_dict())


func test_bad_campaign_values_are_rejected() -> void:
	var cases := [
		["stars", {"dunes_01": 0}], ["stars", {"dunes_01": 4}], ["stars", {"Dunes 1": 2}],
		["stars", []], ["sweeps", {"day": "29/11/2026", "count": 0}],
		["sweeps", {"day": "", "count": -1}], ["sweeps", {"day": ""}],
	]
	for case: Array in cases:
		var data := example.duplicate(true)
		data["campaign"][case[0]] = case[1]
		assert_gt(_errors(data).size(), 0, "%s" % [case])


func test_bad_well_values_and_missing_sections_are_rejected() -> void:
	for floor_value: Variant in [-1, 1.5, "3"]:
		var data := example.duplicate(true)
		data["well"]["floor"] = floor_value
		assert_eq(_errors(data).size(), 1, str(floor_value))
	for section: String in ["campaign", "well"]:
		var data := example.duplicate(true)
		data.erase(section)
		assert_eq(_errors(data).size(), 1, section)
	var extra := example.duplicate(true)
	extra["campaign"]["chapter"] = 1
	assert_eq(_errors(extra).size(), 1)


func test_empty_progress_objects_are_rejected() -> void:
	for section: String in ["campaign", "well"]:
		var data := example.duplicate(true)
		data[section] = {}
		assert_gt(_errors(data).size(), 0, section)
		assert_null(PlayerState.from_dict(data), section)
