extends GutTest
## Contract C3 version 7: Souls replace per-monster XP, with the migration of a version 6 save.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const V6_PATH := "res://tests/fixtures/player/c3_v6_state.json"
const NOW := 1796083200


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


func test_the_example_is_valid_at_the_current_version() -> void:
	assert_gte(PlayerState.VERSION, 7)
	assert_eq(int(_read(EXAMPLE_PATH)["version"]), PlayerState.VERSION)
	assert_eq(_errors(_read(EXAMPLE_PATH)), PackedStringArray())


func test_a_version_6_save_turns_monster_xp_into_souls() -> void:
	var old := _read(V6_PATH)
	assert_eq(int(old["version"]), 6, "the fixture stays at version 6")
	var migrated := PlayerState.migrate(old.duplicate(true))
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["currencies"]["souls"], 340 + 75 + 20 + 110)
	for monster: Dictionary in migrated["monsters"].values():
		assert_false(monster.has("xp"))
	assert_eq(migrated["currencies"]["gold"], 1250)
	assert_eq(migrated["monsters"]["ember_fox"]["level"], 12)


func test_a_new_game_has_no_souls() -> void:
	assert_eq(PlayerState.new_game(NOW).get_currency("souls"), 0)


func test_a_monster_with_xp_is_refused() -> void:
	var data := _read(EXAMPLE_PATH)
	data["monsters"]["ember_fox"]["xp"] = 5
	assert_gt(_errors(data).size(), 0)


func test_a_win_gives_souls_to_the_pool() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var leveling := Leveling.load_from(DataLoader.new())
	assert_eq(state.grant_win_xp({"ember_fox": 10, "granite_ram": 10}, leveling, NOW), PackedStringArray())
	assert_eq(state.get_currency("souls"), 565)


func test_a_level_up_spends_souls_and_gold() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var leveling := Leveling.load_from(DataLoader.new())
	var cost := leveling.xp_to_next(12, 60)
	state.add_currency("souls", cost, NOW)
	var souls := state.get_currency("souls")
	assert_eq(state.level_up("ember_fox", leveling, 60, NOW), PackedStringArray())
	assert_eq(state.get_currency("souls"), souls - cost)
	assert_eq(state.get_monster("ember_fox")["level"], 13)


func test_a_level_up_without_enough_souls_changes_nothing() -> void:
	var state := PlayerState.from_dict(_read(EXAMPLE_PATH))
	var leveling := Leveling.load_from(DataLoader.new())
	state.spend_currency("souls", state.get_currency("souls"), NOW)
	var before := state.to_dict()
	assert_gt(state.level_up("ember_fox", leveling, 60, NOW).size(), 0)
	assert_eq(state.to_dict(), before)
