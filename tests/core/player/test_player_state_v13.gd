extends GutTest
## Contract C3 version 13: the side games (E17, #654, #655).

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V12_PATH := "res://tests/fixtures/player/c3_v12_state.json"
const NOW := 1796644800


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_v12_migrates_to_an_empty_side_games() -> void:
	var migrated := PlayerState.migrate(_read(V12_PATH))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["side_games"], {})


func test_the_example_keeps_its_side_games() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_side_game("mine")["picks"], 7)
	assert_eq(state.get_side_game("race"), {})
	assert_eq(state.get_book_pages(), ["mine_03"])


func test_every_game_shape_of_the_contract_is_valid() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["side_games"] = {
		"challenge": {"day": "2026-12-13", "done": true, "best_turns": 4},
		"fishing": {"day": "2026-12-13", "casts_left": 2, "catches": ["cloth", "cloth"]},
		"garden": {"plots": [null, {"seed": "short_seed", "planted_at": NOW}]},
		"lost_echoes": {"week": "2026-W50", "floor": 10},
		"race": {"day": "2026-12-13", "entry": null, "placing": 0},
	}
	assert_eq(PlayerState.validate(data), PackedStringArray())


func test_broken_side_games_are_refused() -> void:
	for bad: Dictionary in [{"chess": {}}, {"lost_echoes": {"week": "2026-W50"}},
			{"race": {"day": "2026-12-13", "entry": null, "placing": 7}},
			{"pages": ["a", "a"]}]:
		var data := PlayerState.new_game(NOW).to_dict()
		data["side_games"] = bad
		assert_false(PlayerState.validate(data).is_empty(), str(bad))


func test_a_side_game_action_is_one_change_or_nothing() -> void:
	var state := PlayerState.new_game(NOW)
	watch_signals(state)
	var entry := {"week": "2026-W50", "floor": 1}
	var gold := state.get_currency("gold")
	assert_false(state.save_side_game("lost_echoes", entry, {"gold": -1}, [], NOW).is_empty())
	assert_eq(state.get_side_game("lost_echoes"), {})
	assert_eq(state.save_side_game("lost_echoes", entry, {"gold": 5}, ["p_one"], NOW),
			PackedStringArray())
	assert_eq(state.get_currency("gold"), gold + 5)
	assert_eq(state.get_book_pages(), ["p_one"])
	assert_signal_emit_count(state, "changed", 1)
