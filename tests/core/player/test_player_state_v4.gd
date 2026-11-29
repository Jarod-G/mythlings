extends GutTest
## Contract C3 version 4: the Balanced Titan and the rewards already paid, with the migration of a
## version 3 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V3_PATH := "res://tests/fixtures/player/c3_v3_state.json"
const NOW := 1796083200
const EMPTY := {"week": "", "attempts": 0, "best": 0, "stock": 0, "stock_day": "", "tier": 0,
		"ranked_week": ""}


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_version_is_4_and_the_example_uses_it() -> void:
	assert_eq(PlayerState.VERSION, 4)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), 4)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_3_save_migrates_without_losing_anything() -> void:
	var old := _read(V3_PATH)
	assert_eq(int(old["version"]), 3, "the fixture stays at version 3")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["titan"], {"week": "2026-W48", "attempts": 4, "best": 52100, "stock": 2,
			"stock_day": "2026-11-28", "tier": 0, "ranked_week": ""})
	assert_eq(migrated["titan_balanced"], EMPTY)
	assert_eq(migrated["echo"]["best"], 18240)


func test_each_titan_mode_has_its_own_section() -> void:
	assert_eq(PlayerState.new_game(NOW).get_titan(), EMPTY)
	assert_eq(PlayerState.new_game(NOW).get_titan(true), EMPTY)
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_titan()["tier"], 2)
	assert_eq(state.get_titan(true)["best"], 30500)
	state.get_titan(true)["best"] = 0
	assert_eq(state.get_titan(true)["best"], 30500, "a copy")


func test_an_attempt_keeps_the_rewards_of_the_week_only() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_true(state.record_titan_attempt("2026-W48", "2026-11-29", 10, 1, NOW))
	assert_eq([state.get_titan()["tier"], state.get_titan()["ranked_week"]], [2, "2026-W47"])
	assert_true(state.record_titan_attempt("2026-W49", "2026-11-30", 10, 1, NOW))
	assert_eq([state.get_titan()["tier"], state.get_titan()["ranked_week"]], [0, "2026-W47"])


func test_bad_titan_data_is_refused() -> void:
	for section: String in ["titan", "titan_balanced"]:
		for bad: Dictionary in [{"tier": -1}, {"ranked_week": "47"}, {"extra": 1}]:
			var data := _read(EXAMPLE_PATH)
			data[section].merge(bad, true)
			assert_gt(_errors(data).size(), 0, "%s %s" % [section, bad])
		var data := _read(EXAMPLE_PATH)
		data[section] = {}
		assert_gt(_errors(data).size(), 0, section)
