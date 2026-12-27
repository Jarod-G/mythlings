extends GutTest
## C3 §16 (#871): the last Guardians beaten.

const NOW := 1796083200


func test_the_first_win_of_a_region_is_kept() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(state.get_guardian_win("amber_dunes"), {})
	assert_false(state.record_guardian_win("", "ember_fox", NOW))
	assert_false(state.record_guardian_win("amber_dunes", "Ember Fox", NOW))
	assert_true(state.record_guardian_win("amber_dunes", "ember_fox", NOW))
	assert_false(state.record_guardian_win("amber_dunes", "tide_sprite", NOW + 86400))
	var kept := {"day": GameDay.of(NOW), "by": "ember_fox"}
	assert_eq(PlayerState.from_dict(state.to_dict()).get_guardian_win("amber_dunes"), kept)


func test_a_version_21_save_migrates_empty_and_a_bad_entry_is_refused() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data.erase("guardian_wins")
	data["version"] = 21
	var migrated := PlayerState.migrate(data)
	assert_eq(migrated["guardian_wins"], {})
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	migrated["guardian_wins"] = {"amber_dunes": {"day": "2026-12-12", "by": ""}}
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	for bad: Variant in [{"day": "yesterday", "by": ""}, {"day": "", "by": ""},
			{"day": "2026-12-12"}, {"day": "2026-12-12", "by": "", "x": 1}, 3]:
		migrated["guardian_wins"] = {"amber_dunes": bad}
		assert_gt(PlayerState.validate(migrated).size(), 0, str(bad))
