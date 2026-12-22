extends GutTest
## E17-5: the "Défi du Conteur" daily puzzle (#657).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const DAY := 86400

var _challenge: Challenge
var _state: PlayerState


func before_each() -> void:
	var loader := DataLoader.new()
	_challenge = Challenge.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	_state = PlayerState.new_game(MONDAY)


func _day(now := MONDAY) -> String:
	return GameDay.of(now)


func _solution(now := MONDAY) -> Array:
	return _challenge.of_day(_day(now))["solution"]


func test_one_challenge_a_day_from_a_cycle_of_fourteen() -> void:
	assert_eq(_challenge.count(), 14)
	assert_eq(_challenge.of_day(_day()), _challenge.of_day(_day()))
	assert_ne(_challenge.of_day(_day())["id"], _challenge.of_day(_day(MONDAY + DAY))["id"])
	assert_eq(_challenge.of_day(_day())["id"], _challenge.of_day(_day(MONDAY + 14 * DAY))["id"])
	assert_eq(_challenge.of_day("nope"), {})


func test_every_solution_wins_and_earns_the_bonus_but_the_default_placement_loses() -> void:
	for i in _challenge.count():
		var day := _day(MONDAY + i * DAY)
		var today := _challenge.of_day(day)
		var solved := _challenge.simulate(day, today["solution"])
		assert_eq(solved["errors"], PackedStringArray(), today["id"])
		assert_true(solved["won"], "%s solution wins" % today["id"])
		assert_lt(solved["turns"], today["target_turns"], today["id"])
		assert_false(_challenge.simulate(day, _challenge.default_placement(day))["won"],
				"%s default loses" % today["id"])
		assert_ne(tr(today["hint_key"]), today["hint_key"], "%s has a hint" % today["id"])


func test_the_team_is_imposed_and_ignores_the_player() -> void:
	var input: Dictionary = _challenge.fight(_state, _solution(), MONDAY)["input"]
	var today := _challenge.of_day(_day())
	assert_false(input.has("storyteller"))
	for unit: Dictionary in input["teams"]["player"]:
		assert_eq(unit["level"], today["level"])
		assert_false(unit.has("relics") or unit.has("talents"))
	var other := _solution()
	other[0]["monster_id"] = "ratatoskr" if other[0]["monster_id"] != "ratatoskr" else "ember_fox"
	assert_ne(_challenge.fight(_state, other, MONDAY)["errors"], PackedStringArray())


func test_the_reward_and_the_bonus_are_paid_once() -> void:
	var today := _challenge.of_day(_day())
	var cloth := _state.get_currency("cloth")
	var thread := _state.get_currency("mist_thread")
	var first := _challenge.fight(_state, _solution(), MONDAY)
	assert_true(first["won"])
	assert_eq(_state.get_currency("cloth"), cloth + today["rewards"]["cloth"])
	assert_eq(_state.get_currency("mist_thread"), thread + today["bonus_mist_thread"])
	var again := _challenge.fight(_state, _solution(), MONDAY + 60)
	assert_eq(again["rewards"], {})
	assert_eq(_state.get_currency("cloth"), cloth + today["rewards"]["cloth"])
	assert_eq(_challenge.view(_state, _day()),
			{"day": _day(), "done": true, "best_turns": first["turns"]})


func test_the_bonus_can_come_after_the_reward() -> void:
	var today := _challenge.of_day(_day())
	assert_eq(_state.save_side_game(Challenge.GAME_ID,
			{"day": _day(), "done": true, "best_turns": 90}, {}, [], MONDAY), PackedStringArray())
	var won := _challenge.fight(_state, _solution(), MONDAY)
	assert_eq(won["rewards"], {"mist_thread": today["bonus_mist_thread"]})


func test_a_defeat_costs_nothing_and_a_new_day_starts_over() -> void:
	var lost := _challenge.fight(_state, _challenge.default_placement(_day()), MONDAY)
	assert_false(lost["won"])
	assert_eq(_state.get_side_game(Challenge.GAME_ID), {})
	_challenge.fight(_state, _solution(), MONDAY)
	assert_false(_challenge.view(_state, _day(MONDAY + DAY))["done"])
	var back := _challenge.fight(_state, _solution(MONDAY - DAY), MONDAY - DAY)
	assert_eq(back["rewards"], {})
	assert_ne(back["errors"], PackedStringArray())
