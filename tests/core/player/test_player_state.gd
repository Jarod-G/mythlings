extends GutTest
## Contract C3: the example state is valid, the read API returns copies, the save format round-trips,
## and invalid or newer saves are refused.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const NOW := 1796083200

var example: Dictionary


func before_each() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE_PATH))
	assert_true(parsed is Dictionary, "example state must be a JSON object")
	example = parsed if parsed is Dictionary else {}


func _errors(data: Dictionary) -> PackedStringArray:
	return PlayerState.validate(PlayerState.migrate(data))


# --- example and new game ----------------------------------------------------

func test_example_is_valid() -> void:
	assert_eq(_errors(example), PackedStringArray())
	assert_not_null(PlayerState.from_dict(example))


func test_new_game_is_valid_and_empty() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())
	assert_eq(state.get_version(), PlayerState.VERSION)
	assert_eq(state.get_storyteller_rank(), 1)
	assert_eq(state.get_currency("gold"), 0)
	assert_eq(state.get_monster_ids(), PackedStringArray())
	assert_eq(state.get_team(), [])


# --- read API ----------------------------------------------------------------

func test_read_api_exposes_the_example() -> void:
	var state := PlayerState.from_dict(example)
	assert_eq(state.get_storyteller_rank(), 3)
	assert_eq(state.get_storyteller_xp(), 140)
	assert_eq(state.get_currency("gold"), 1250)
	assert_eq(state.get_currency("scales"), 40)
	assert_eq(state.get_currency("unknown"), 0)
	assert_eq(state.get_essence("flame"), 30)
	assert_eq(state.get_fragments("ember_fox"), 18)
	assert_eq(state.get_fragments("never_seen"), 0)
	assert_true(state.owns("storm_hare"))
	assert_false(state.owns("hollow_moth"))
	assert_eq(state.get_monster_ids(),
			PackedStringArray(["ember_fox", "granite_ram", "lantern_wisp", "storm_hare", "tide_sprite"]))
	assert_eq(state.get_monster("ember_fox")["level"], 12)
	assert_eq(state.get_monster("hollow_moth"), {})
	assert_eq(state.get_thread_of_fate("storm_hare"), 21)
	assert_eq(state.get_team().size(), 5)
	assert_eq(state.get_dailies()["quests"].size(), 5)
	assert_eq(state.get_calendar()["days"], 5)


func test_json_numbers_come_back_as_int() -> void:
	var state := PlayerState.from_dict(example)
	assert_typeof(state.get_version(), TYPE_INT)
	assert_typeof(state.get_monster("ember_fox")["relics"][0]["plus"], TYPE_INT)


func test_read_api_returns_copies() -> void:
	var state := PlayerState.from_dict(example)
	state.get_monster("ember_fox")["level"] = 60
	state.get_team().clear()
	state.get_dailies()["quests"].clear()
	state.to_dict()["currencies"]["gold"] = 0
	assert_eq(state.get_monster("ember_fox")["level"], 12)
	assert_eq(state.get_team().size(), 5)
	assert_eq(state.get_dailies()["quests"].size(), 5)
	assert_eq(state.get_currency("gold"), 1250)


func test_commit_emits_changed_and_moves_updated_at_forward() -> void:
	var state := PlayerState.new_game(NOW)
	watch_signals(state)
	state._commit(NOW + 60)
	assert_signal_emitted(state, "changed")
	assert_eq(state.get_updated_at(), NOW + 60)
	state._commit(NOW)  # clock set backwards: never goes back
	assert_eq(state.get_updated_at(), NOW + 60)


# --- save format -------------------------------------------------------------

func test_save_format_round_trips_through_json() -> void:
	var state := PlayerState.from_dict(example)
	var text := JSON.stringify(state.to_dict())
	var reloaded := PlayerState.from_dict(JSON.parse_string(text))
	assert_not_null(reloaded)
	assert_eq(reloaded.to_dict(), state.to_dict())


# --- versions ----------------------------------------------------------------

func test_newer_version_is_refused() -> void:
	example["version"] = PlayerState.VERSION + 1
	assert_null(PlayerState.from_dict(example))
	assert_string_contains(_errors(example)[0], "newer")


func test_version_must_be_an_integer_from_1() -> void:
	example["version"] = 0
	assert_null(PlayerState.from_dict(example))
	example["version"] = "1"
	assert_null(PlayerState.from_dict(example))


# --- validation --------------------------------------------------------------

func test_rejects_a_level_out_of_range() -> void:
	example["monsters"]["ember_fox"]["level"] = 61
	assert_eq(_errors(example).size(), 1)


func test_rejects_stars_out_of_range() -> void:
	example["monsters"]["ember_fox"]["stars"] = 6
	assert_eq(_errors(example).size(), 1)


func test_rejects_a_relic_above_plus_10_or_a_third_slot() -> void:
	example["monsters"]["ember_fox"]["relics"][0]["plus"] = 11
	assert_eq(_errors(example).size(), 1)
	example["monsters"]["ember_fox"]["relics"] = [null, null, null]
	assert_eq(_errors(example).size(), 1)


func test_rejects_a_fourth_talent_tier() -> void:
	example["monsters"]["ember_fox"]["talents"].append(null)
	assert_eq(_errors(example).size(), 1)


func test_rejects_a_negative_balance() -> void:
	example["currencies"]["gold"] = -1
	assert_eq(_errors(example).size(), 1)
	example["currencies"]["gold"] = 0
	example["currencies"]["essences"]["mist"] = -5
	assert_eq(_errors(example).size(), 1)


func test_rejects_a_missing_element_or_an_unknown_currency() -> void:
	example["currencies"]["essences"].erase("light")
	example["currencies"]["gems"] = 100
	assert_eq(_errors(example).size(), 3)  # light missing (x2: key and value), gems unknown


func test_rejects_a_team_with_an_unowned_monster_or_a_shared_cell() -> void:
	example["team"][0]["monster_id"] = "hollow_moth"
	assert_eq(_errors(example).size(), 1)
	example["team"][0]["monster_id"] = "ember_fox"
	example["team"][1]["col"] = 0
	assert_eq(_errors(example).size(), 1)


func test_rejects_an_unknown_order() -> void:
	example["team"][2]["orders"]["target"] = "strongest"
	assert_eq(_errors(example).size(), 1)


func test_rejects_a_bad_day_and_a_non_snake_case_id() -> void:
	example["dailies"]["day"] = "28/11/2026"
	example["fragments"]["Ember Fox"] = 1
	assert_eq(_errors(example).size(), 2)


func test_rejects_a_missing_section() -> void:
	example.erase("calendar")
	assert_eq(_errors(example).size(), 1)


# --- set_team ----------------------------------------------------------------

func test_set_team_saves_a_valid_team_and_emits_changed() -> void:
	var state := PlayerState.from_dict(example)
	watch_signals(state)
	var team := [{"monster_id": "storm_hare", "row": 1, "col": 2, "orders": {"target": "back_row"}}]
	assert_eq(state.set_team(team, NOW + 10), PackedStringArray())
	assert_eq(state.get_team(), team)
	assert_signal_emitted(state, "changed")
	assert_eq(state.get_updated_at(), NOW + 10)


func test_set_team_refuses_an_invalid_team_and_keeps_the_old_one() -> void:
	var state := PlayerState.from_dict(example)
	watch_signals(state)
	var errors := state.set_team([{"monster_id": "hollow_moth", "row": 0, "col": 0}], NOW + 10)
	assert_eq(errors.size(), 1)
	assert_eq(state.get_team().size(), 5)
	assert_signal_not_emitted(state, "changed")


# --- expeditions -------------------------------------------------------------

func test_new_game_starts_expeditions_now() -> void:
	assert_eq(PlayerState.new_game(NOW).get_expeditions_last_collected_at(), NOW)


func test_mark_expeditions_collected_moves_forward_and_emits_changed() -> void:
	var state := PlayerState.from_dict(example)
	watch_signals(state)
	state.mark_expeditions_collected(NOW + 3600)
	assert_eq(state.get_expeditions_last_collected_at(), NOW + 3600)
	assert_signal_emitted(state, "changed")


func test_mark_expeditions_collected_never_goes_back() -> void:
	var state := PlayerState.from_dict(example)
	state.mark_expeditions_collected(NOW + 3600)
	state.mark_expeditions_collected(NOW - 86400)  # clock set backwards
	assert_eq(state.get_expeditions_last_collected_at(), NOW + 3600)


func test_rejects_missing_or_negative_expeditions() -> void:
	example["expeditions"]["last_collected_at"] = -1
	assert_eq(_errors(example).size(), 1)
	example.erase("expeditions")
	assert_eq(_errors(example).size(), 1)
