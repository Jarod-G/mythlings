extends GutTest
## Contract C3 version 11: Storyteller gear, materials and the Arena defense.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V10_PATH := "res://tests/fixtures/player/c3_v10_state.json"
const NOW := 1796083200


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func test_a_version_10_save_migrates_with_the_team_as_defense() -> void:
	var old := _read(V10_PATH)
	assert_eq(int(old["version"]), 10, "the fixture stays at version 10")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["arena_defense"], migrated["team"])
	assert_eq(migrated["gear"], [])
	assert_eq(migrated["storyteller"]["appearance"], "default")
	assert_eq(migrated["currencies"]["cloth"], 0)


func test_the_example_is_valid_and_wears_a_hat() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	assert_eq(state.get_equipped()["hat"], "scholar_hat:rare:3")
	assert_eq(state.get_currency("cloth"), 24)
	assert_eq(state.get_gear_available("scholar_hat", "rare", 3), 0)


func test_bad_gear_is_refused() -> void:
	var changes: Array[Callable] = [
		func(data: Dictionary) -> void: data["gear"][0]["count"] = 0,
		func(data: Dictionary) -> void: data["gear"][0]["plus"] = 11,
		func(data: Dictionary) -> void: data["gear"][0]["rarity"] = "divine",
		func(data: Dictionary) -> void: data["gear"].append(data["gear"][0].duplicate()),
		func(data: Dictionary) -> void: data["storyteller"]["equipped"]["robe"] = "x:rare:0",
		func(data: Dictionary) -> void: data["storyteller"]["equipped"].erase("robe"),
		func(data: Dictionary) -> void: data["gear_collection"].append("scholar_hat:rare"),
		func(data: Dictionary) -> void:
			data["arena_defense"] = [{"monster_id": "nobody", "row": 0, "col": 0}],
	]
	for change in changes:
		var data := PlayerState.migrate(_read(EXAMPLE_PATH))
		change.call(data)
		assert_false(PlayerState.validate(data).is_empty())


func test_the_arena_defense_is_its_own_team() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var team := state.get_team()
	assert_eq(state.set_arena_defense([team[0]], NOW), PackedStringArray())
	assert_eq(state.get_arena_defense(), [team[0]])
	assert_eq(state.get_team(), team)
