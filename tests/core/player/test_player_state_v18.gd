extends GutTest
## C3 v18: Arena seasons paid.

const V17_PATH := "res://tests/fixtures/player/c3_v17_state.json"
const NOW := 1796083200


func test_a_version_17_save_gets_no_season() -> void:
	var state := PlayerState.from_dict(JSON.parse_string(FileAccess.get_file_as_string(V17_PATH)))
	assert_not_null(state)
	assert_eq(state.to_dict()["version"], PlayerState.VERSION)
	assert_eq(state.get_arena_seasons(), {})


func test_a_season_pays_once() -> void:
	var state := PlayerState.new_game(NOW)
	assert_true(state.record_arena_season("2026-11", "gold", 70, "arena_champion", NOW))
	assert_false(state.record_arena_season("2026-11", "gold", 70, "", NOW))
	assert_eq(state.get_currency("mist_shards"), 70)
	assert_true(state.owns_title("arena_champion"))
	assert_eq(state.get_arena_seasons(), {"2026-11": "gold"})
	assert_not_null(PlayerState.from_dict(state.to_dict()))


func test_bad_values_are_refused() -> void:
	var state := PlayerState.new_game(NOW)
	for season in ["2026-13", "2026-1", "soon"]:
		assert_false(state.record_arena_season(season, "gold", 1, "", NOW), season)
	assert_false(state.record_arena_season("2026-11", "Gold", 1, "", NOW))
	assert_false(state.record_arena_season("2026-11", "gold", -1, "", NOW))
	var data := state.to_dict()
	data["arena_seasons"] = {"x": "gold"}
	assert_null(PlayerState.from_dict(data))
