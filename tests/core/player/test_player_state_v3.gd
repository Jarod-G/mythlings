extends GutTest
## Contract C3 version 3: the Daily Echo and Titan attempts, with the migration of a version 2 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V2_PATH := "res://tests/fixtures/player/c3_v2_state.json"
const NOW := 1796083200


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_version_is_3_and_the_example_uses_it() -> void:
	assert_eq(PlayerState.VERSION, 3)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), 3)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_2_save_migrates_without_losing_anything() -> void:
	var old := _read(V2_PATH)
	assert_eq(int(old["version"]), 2, "the fixture stays at version 2")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	for key: String in old:
		if key != "version":
			assert_eq(migrated[key], PlayerState._normalize(old[key].duplicate(true) if old[key] is Dictionary or old[key] is Array else old[key]), key)
	assert_eq(migrated["echo"], {"day": "", "attempts": 0, "best": 0})
	assert_eq(migrated["titan"], {"week": "", "attempts": 0, "best": 0, "stock": 0, "stock_day": ""})


func test_a_new_game_has_no_attempts() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(state.get_echo("2026-11-28"), {"attempts": 0, "best": 0})
	assert_eq(state.get_titan(), {"week": "", "attempts": 0, "best": 0, "stock": 0, "stock_day": ""})


func test_echo_counts_belong_to_one_day() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_echo("2026-11-28"), {"attempts": 2, "best": 18240})
	assert_eq(state.get_echo("2026-11-29"), {"attempts": 0, "best": 0})
	state.get_titan()["best"] = 0
	assert_eq(state.get_titan()["best"], 52100, "a copy")


func test_bad_attempt_data_is_refused() -> void:
	var cases := {
		"echo empty": ["echo", {}],
		"echo negative": ["echo", {"day": "", "attempts": -1, "best": 0}],
		"echo day": ["echo", {"day": "today", "attempts": 0, "best": 0}],
		"echo extra key": ["echo", {"day": "", "attempts": 0, "best": 0, "x": 1}],
		"titan empty": ["titan", {}],
		"titan week": ["titan", {"week": "2026-48", "attempts": 0, "best": 0, "stock": 0, "stock_day": ""}],
		"titan stock": ["titan", {"week": "", "attempts": 0, "best": 0, "stock": -1, "stock_day": ""}],
	}
	for reason: String in cases:
		var data := _read(EXAMPLE_PATH)
		data[cases[reason][0]] = cases[reason][1]
		assert_gt(_errors(data).size(), 0, reason)
