extends GutTest
## E6-42: the titles of `titles.csv`, their goals, and what C3 version 10 keeps.

const NOW := 1796083200
const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const OLD_PATH := "res://tests/fixtures/player/c3_v6_state.json"

var loader: DataLoader
var titles: Titles
var state: PlayerState


func before_each() -> void:
	loader = DataLoader.new()
	titles = Titles.load_from(loader)
	state = PlayerState.new_game(NOW)


## `state` with the Well cleared up to `floor_number`.
func _at_floor(floor_number: int) -> void:
	var data := state.to_dict()
	data["well"]["floor"] = floor_number
	state = PlayerState.from_dict(data)


func test_the_data_is_valid() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_gte(titles.items().size(), 8)
	for row: Dictionary in titles.items():
		assert_ne(tr("title.%s.name" % row["id"]), "title.%s.name" % row["id"], row["id"])


func test_bad_rows_are_reported() -> void:
	var bad := DataLoader.new()
	Titles.new(bad, {"x": {"id": "x", "kind": "nope", "value": 1, "rarity": "common"},
			"y": {"id": "y", "kind": "rank", "value": 0, "rarity": "common"}})
	assert_eq(bad.errors.size(), 2)


func test_progress_counts_towards_the_goal() -> void:
	assert_eq(titles.progress(state, "well_walker", NOW), {"have": 0, "need": 25})
	_at_floor(12)
	assert_eq(titles.progress(state, "well_walker", NOW), {"have": 12, "need": 25})
	_at_floor(40)
	assert_eq(titles.progress(state, "well_walker", NOW), {"have": 25, "need": 25}, "capped")
	assert_eq(titles.progress(state, "first_week", NOW + 3 * Titles.DAY_SECONDS),
			{"have": 3, "need": 7})
	assert_eq(titles.progress(state, "titan_slayer", NOW), {"have": 0, "need": 1})
	assert_eq(titles.progress(state, "nope", NOW), {"have": 0, "need": 1})


func test_a_new_player_has_none() -> void:
	assert_eq(state.get_titles(), {"owned": [], "worn": ""})
	assert_eq(titles.unlock_new(state, NOW), [] as Array[String])


func test_each_goal_unlocks_its_title() -> void:
	var seven_days := NOW + 7 * Titles.DAY_SECONDS
	assert_true(titles.is_met(state, "first_week", seven_days))
	assert_false(titles.is_met(state, "first_week", seven_days - 1))
	_at_floor(25)
	assert_true(titles.is_met(state, "well_walker", NOW))
	assert_false(titles.is_met(state, "well_master", NOW))
	_at_floor(50)
	assert_true(titles.is_met(state, "well_master", NOW))


func test_unlocking_is_once_and_in_file_order() -> void:
	_at_floor(50)
	assert_eq(titles.unlock_new(state, NOW), ["well_walker", "well_master"] as Array[String])
	assert_eq(titles.unlock_new(state, NOW), [] as Array[String])
	assert_eq(state.get_titles()["owned"], ["well_walker", "well_master"])


func test_only_an_owned_title_can_be_worn() -> void:
	assert_false(state.wear_title("well_master", NOW))
	state.add_title("well_master", NOW)
	assert_true(state.wear_title("well_master", NOW))
	assert_eq(state.get_titles()["worn"], "well_master")
	assert_true(state.wear_title("", NOW))
	assert_eq(state.get_titles()["worn"], "")


func test_a_title_is_added_once() -> void:
	assert_true(state.add_title("wanderer", NOW))
	assert_false(state.add_title("wanderer", NOW))
	assert_false(state.add_title("", NOW))


func test_the_state_rejects_a_worn_title_that_is_not_owned() -> void:
	var data := state.to_dict()
	data["titles"]["worn"] = "well_master"
	assert_ne(PlayerState.validate(data), PackedStringArray())
	data["titles"] = {"owned": ["a", "a"], "worn": ""}
	assert_ne(PlayerState.validate(data), PackedStringArray())


func test_the_example_has_titles_and_an_old_save_migrates() -> void:
	var example: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE_PATH))
	assert_eq(PlayerState.validate(PlayerState.migrate(example)), PackedStringArray())
	assert_eq(example["titles"]["worn"], "wanderer")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_PATH))
	var migrated := PlayerState.migrate(old)
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["titles"], {"owned": [], "worn": ""})
