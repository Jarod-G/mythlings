extends GutTest
## Contract C3 version 14: rare colours of a monster and Grimoire rewards claimed (#734).

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V13_PATH := "res://tests/fixtures/player/c3_v13_state.json"
const NOW := 1796644800


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_v13_migrates_with_nothing_unlocked_nor_claimed() -> void:
	var migrated := PlayerState.migrate(_read(V13_PATH))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["grimoire_rewards"], {})
	for monster: Dictionary in migrated["monsters"].values():
		assert_false(monster["rare_colours"])
		assert_false(monster["rare_shown"])


func test_the_example_keeps_its_rare_colours_and_rewards() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_true(state.get_monster("ember_fox")["rare_colours"])
	assert_true(state.get_monster("ember_fox")["rare_shown"])
	assert_eq(state.get_grimoire_rewards(), {"dunes": [25]})
	state.get_grimoire_rewards()["dunes"].append(50)
	assert_eq(state.get_grimoire_rewards(), {"dunes": [25]}, "a copy")


func test_a_monster_without_the_keys_reads_as_not_unlocked() -> void:
	var data := _read(EXAMPLE_PATH)
	data["monsters"]["granite_ram"].erase("rare_colours")
	data["monsters"]["granite_ram"].erase("rare_shown")
	var monster := PlayerState.from_dict(data).get_monster("granite_ram")
	assert_false(monster["rare_colours"])
	assert_false(monster["rare_shown"])


func test_the_rare_look_needs_the_unlock() -> void:
	for bad: Dictionary in [{"rare_shown": true}, {"rare_colours": 1}, {"rare_shown": "no"}]:
		var data := _read(EXAMPLE_PATH)
		data["monsters"]["granite_ram"].merge(bad, true)
		assert_false(PlayerState.validate(PlayerState.migrate(data)).is_empty(), str(bad))


func test_broken_grimoire_rewards_are_refused() -> void:
	for bad: Variant in [[], {"Dunes": [25]}, {"dunes": 25}, {"dunes": [0]}, {"dunes": [101]},
			{"dunes": [25, 25]}]:
		var data := PlayerState.new_game(NOW).to_dict()
		data["grimoire_rewards"] = bad
		assert_false(PlayerState.validate(data).is_empty(), str(bad))
