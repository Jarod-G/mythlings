extends GutTest
## C3 §15 (#878): the story choices.

const NOW := 1796083200


func test_a_new_player_has_no_choice_and_the_first_answer_stays() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(state.get_story_choice("dunes_01_before"), 0)
	assert_false(state.record_story_choice("dunes_01_before", 3, NOW))
	assert_false(state.record_story_choice("", 1, NOW))
	assert_true(state.record_story_choice("dunes_01_before", 2, NOW))
	assert_false(state.record_story_choice("dunes_01_before", 1, NOW))
	assert_eq(PlayerState.from_dict(state.to_dict()).get_story_choice("dunes_01_before"), 2)


func test_a_version_20_save_migrates_empty_and_a_bad_answer_is_refused() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data.erase("story_choices")
	data["version"] = 20
	var migrated := PlayerState.migrate(data)
	assert_eq(migrated["story_choices"], {})
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	migrated["story_choices"] = {"dunes_01_before": 4}
	assert_gt(PlayerState.validate(migrated).size(), 0)
