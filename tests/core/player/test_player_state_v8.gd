extends GutTest
## Contract C3 version 8: what the catch-up shop sold this week, with the migration of a version 6 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V6_PATH := "res://tests/fixtures/player/c3_v6_state.json"
const NOW := 1796083200
const WEEK := "2026-W48"
const EMPTY := {"week": "", "bought": {}}


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_version_is_8_and_the_example_uses_it() -> void:
	assert_eq(PlayerState.VERSION, 8)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), 8)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_6_save_migrates_without_losing_anything() -> void:
	var old := _read(V6_PATH)
	assert_eq(int(old["version"]), 6, "the fixture stays at version 6")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["shop"], EMPTY)
	assert_eq(migrated["profile_snapshot"]["power"], 2150)


func test_a_new_game_has_an_empty_shop() -> void:
	assert_eq(PlayerState.new_game(NOW).to_dict()["shop"], EMPTY)
	assert_eq(PlayerState.new_game(NOW).get_shop_bought(WEEK), {})


func test_purchases_are_counted_for_their_week_only() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_shop_bought(WEEK), {"fragments_pack": 2, "gold_pack": 1})
	assert_eq(state.get_shop_bought("2026-W49"), {})
	watch_signals(state)
	assert_true(state.record_shop_purchase(WEEK, "gold_pack", 2, NOW))
	assert_eq(state.get_shop_bought(WEEK)["gold_pack"], 3)
	assert_signal_emit_count(state, "changed", 1)
	assert_true(state.record_shop_purchase("2026-W49", "gold_pack", 1, NOW))
	assert_eq(state.get_shop_bought("2026-W49"), {"gold_pack": 1}, "a new week starts again")
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_bad_purchase_changes_nothing() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var before := state.to_dict()
	for attempt: Array in [["", "gold_pack", 1], ["2026-W47", "gold_pack", 1], ["bad", "gold_pack", 1],
			[WEEK, "Bad Id", 1], [WEEK, "gold_pack", 0], [WEEK, "gold_pack", -1]]:
		assert_false(state.record_shop_purchase(attempt[0], attempt[1], attempt[2], NOW), str(attempt))
	assert_eq(state.to_dict(), before)


func test_bad_shop_data_is_refused() -> void:
	for bad: Dictionary in [{"week": 5}, {"week": "W48"}, {"bought": []}, {"bought": {"Bad": 1}},
			{"bought": {"gold_pack": -1}}, {"bought": {"gold_pack": "1"}}, {"extra": 1}]:
		var data := _read(EXAMPLE_PATH)
		data["shop"].merge(bad, true)
		assert_gt(_errors(data).size(), 0, str(bad))
	var gone := _read(EXAMPLE_PATH)
	gone.erase("shop")
	assert_gt(_errors(gone).size(), 0)
