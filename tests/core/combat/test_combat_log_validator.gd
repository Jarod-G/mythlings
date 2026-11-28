extends GutTest
## Contract C1: the example fixtures are valid, and the validator catches the
## usual mistakes (bad cell, unknown order, wrong arithmetic, missing end…).

const INPUT_PATH := "res://tests/fixtures/combat/c1_example_input.json"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"
const TIME_LIMIT := 60.0

var validator: CombatLogValidator
var input: Dictionary
var combat_log: Dictionary


func _load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	assert_true(parsed is Dictionary, "%s must be a JSON object" % path)
	return parsed if parsed is Dictionary else {}


func before_each() -> void:
	validator = CombatLogValidator.new()
	input = _load_json(INPUT_PATH)
	combat_log = _load_json(LOG_PATH)


func _events_of(type: String) -> Array:
	return combat_log["events"].filter(func(e: Dictionary) -> bool: return e["type"] == type)


# --- the example from the contract -------------------------------------------

func test_example_input_is_valid() -> void:
	assert_eq(validator.validate_input(input), PackedStringArray())


func test_example_log_is_valid() -> void:
	assert_eq(validator.validate_log(combat_log, input, TIME_LIMIT), PackedStringArray())


func test_example_uses_all_ten_event_types() -> void:
	var seen := {}
	for event: Dictionary in combat_log["events"]:
		seen[event["type"]] = true
	for type: String in CombatLogValidator.EVENT_TYPES:
		assert_true(seen.has(type), "example log has no %s event" % type)


func test_example_is_a_5v5_with_one_empty_cell_per_side() -> void:
	for side: String in ["player", "enemy"]:
		assert_eq(input["teams"][side].size(), 5, side)


func test_example_ends_with_a_player_win_by_all_ko() -> void:
	var end: Dictionary = combat_log["events"].back()
	assert_eq(end["type"], "end")
	assert_eq(end["winner"], "player")
	assert_eq(end["reason"], "all_ko")
	assert_eq(_events_of("death").size(), 5)


# --- input errors ------------------------------------------------------------

func test_input_rejects_a_cell_outside_the_grid() -> void:
	input["teams"]["player"][0]["row"] = 2
	assert_eq(validator.validate_input(input).size(), 1)


func test_input_rejects_two_units_on_the_same_cell() -> void:
	input["teams"]["player"][1]["col"] = 0
	assert_eq(validator.validate_input(input).size(), 1)


func test_input_rejects_an_unknown_order() -> void:
	input["teams"]["player"][2]["orders"]["target"] = "strongest"
	assert_eq(validator.validate_input(input).size(), 1)


func test_input_rejects_a_player_team_that_is_not_5() -> void:
	input["teams"]["player"].pop_back()
	assert_eq(validator.validate_input(input).size(), 1)


func test_input_accepts_a_single_boss() -> void:
	input["mode"] = "boss"
	input["teams"]["enemy"] = [{"monster_id": "titan_x", "source": "enemies", "level": 30, "row": 0, "col": 1}]
	assert_eq(validator.validate_input(input), PackedStringArray())


# --- log errors --------------------------------------------------------------

func test_log_rejects_time_going_backwards() -> void:
	combat_log["events"][20]["t"] = 0.5
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_wrong_hp_arithmetic() -> void:
	var damage: Dictionary = _events_of("damage")[1]
	damage["hp"] = int(damage["hp"]) + 1
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_wrong_energy_arithmetic() -> void:
	var energy: Dictionary = _events_of("energy")[0]
	energy["energy"] = 99
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_a_missing_end() -> void:
	combat_log["events"].pop_back()
	assert_has(validator.validate_log(combat_log, input, TIME_LIMIT), "log: no end event")


func test_log_rejects_a_ref_whose_cell_differs_from_the_spawn() -> void:
	var action: Dictionary = _events_of("action")[0]
	action["actor"] = {"uid": "p4", "side": "player", "row": 1, "col": 2}
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_an_unknown_event_type() -> void:
	combat_log["events"].insert(15, {"t": 0.8, "type": "crit", "actor": null, "targets": []})
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_a_ko_unit_that_acts() -> void:
	var events: Array = combat_log["events"]
	var end: Dictionary = events.pop_back()
	events.append({"t": 3.0, "type": "action",
		"actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2},
		"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}]})
	events.append(end)
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_log_rejects_an_event_after_the_time_limit() -> void:
	combat_log["events"].back()["t"] = 61.0
	combat_log["events"].back()["duration"] = 61.0
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)


func test_boss_mode_end_needs_a_score() -> void:
	input["mode"] = "boss"
	assert_gt(validator.validate_log(combat_log, input, TIME_LIMIT).size(), 0)
	combat_log["events"].back()["score"] = 360
	assert_eq(validator.validate_log(combat_log, input, TIME_LIMIT), PackedStringArray())
