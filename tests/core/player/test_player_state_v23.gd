extends GutTest
## C3 v23 (#966): the fishing log.

const FIXTURE := "res://tests/fixtures/player/c3_v22_state.json"


func _v22() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))


func test_an_old_save_starts_at_nothing_and_keeps_its_casts() -> void:
	var data := _v22()
	data["side_games"]["fishing"] = {"day": "2026-12-28", "casts_left": 2, "catches": ["reed_gudgeon"]}
	var state := PlayerState.from_dict(data)
	assert_not_null(state)
	assert_eq(state.get_fishing_log(), {"xp": 0, "caught": {}})
	assert_eq(state.get_side_game("fishing")["casts_left"], 2)


func test_a_bad_log_is_refused() -> void:
	for bad: Variant in [{"xp": -1, "caught": {}}, {"xp": 0}, {"xp": 0, "caught": {"a": -1}}]:
		var data := PlayerState.new_game(0).to_dict()
		data["fishing_log"] = bad
		assert_null(PlayerState.from_dict(data), str(bad))
