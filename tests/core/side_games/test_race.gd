extends GutTest
## E17-13: "La Course des Mythlings" (#665).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const DAY := 86400

var _race: Race
var _catalog: MonsterCatalog
var _state: PlayerState


func before_all() -> void:
	var loader := DataLoader.new()
	_race = Race.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func before_each() -> void:
	var data := PlayerState.new_game(MONDAY).to_dict()
	for id: String in _catalog.ids():
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": MONDAY}
	data["currencies"]["gold"] = 1000
	_state = PlayerState.from_dict(data)


func _day(now := MONDAY) -> String:
	return GameDay.of(now)


## The owned monster that finishes at `placing` or the nearest worse place today.
func _runner(placing: int) -> String:
	var ids := Array(_catalog.ids())
	for at in range(placing, 7):
		for id: String in ids:
			if _race.placing_of(id, _day()) == at:
				return id
	return ""


func test_a_day_has_one_course_and_five_rivals_for_everyone() -> void:
	var today := _race.of_day(_day())
	assert_eq(today, _race.of_day(_day()))
	assert_eq(today["rivals"].size(), 5)
	assert_ne(today["rivals"], _race.of_day(_day(MONDAY + DAY))["rivals"])
	assert_eq(_race.of_day("nope"), {})
	for i in 14:
		var course: Dictionary = _race.of_day(_day(MONDAY + i * DAY))["course"]
		assert_ne(tr(course["name_key"]), course["name_key"])


func test_the_score_comes_from_speed_and_course() -> void:
	var today := _race.of_day(_day())
	var course: Dictionary = today["course"]
	for id: String in _catalog.ids():
		var definition := _catalog.get_def(id)
		var score := definition.spd
		score += course["element_bonus"] if definition.element == course["element"] else 0
		score += course["role_bonus"] if definition.role == course["role"] else 0
		assert_eq(_race.score_of(id, _day()), score)


func test_the_finishing_order_is_the_same_each_time() -> void:
	var order := _race.finishing_order("ember_fox", _day())
	assert_eq(order.size(), 6)
	assert_eq(order, _race.finishing_order("ember_fox", _day()))
	var placing := _race.placing_of("ember_fox", _day())
	assert_eq([order[placing - 1]["monster_id"], order[placing - 1]["mine"]], ["ember_fox", true])
	assert_eq(_race.finishing_order("nobody", _day()), [])


func test_a_race_already_run_keeps_its_placing() -> void:
	for placing in range(1, 7):
		var order := _race.finishing_order("ember_fox", _day(), placing)
		assert_true(order[placing - 1]["mine"])


func test_chances_match_the_results_over_many_days() -> void:
	var expected := [0.0, 0.0, 0.0]
	var seen := [0.0, 0.0, 0.0]
	var days := 600
	for i in days:
		var day := _day(MONDAY + i * DAY)
		var chances := _race.chances_of("ember_fox", day)
		var placing := _race.placing_of("ember_fox", day)
		for at in 3:
			expected[at] += chances[at] / days
			seen[at] += float(placing == at + 1) / days
	for at in 3:
		assert_almost_eq(seen[at], expected[at], 0.06, "place %d" % (at + 1))


func test_no_monster_makes_the_bet_a_sure_gain() -> void:
	for i in 60:
		var day := _day(MONDAY + i * DAY)
		for id: String in _catalog.ids():
			var chances := _race.chances_of(id, day)
			assert_lt(chances[0] + chances[1], 0.9999, "%s %s" % [id, day])


func test_fixed_odds_by_placing() -> void:
	assert_eq([1, 2, 3, 4, 6].map(func(at: int) -> int: return _race.payout(101, at)),
			[505, 252, 101, 0, 0])


func test_a_race_takes_the_bet_and_pays_the_placing() -> void:
	var runner := _runner(1)
	var placing := _race.placing_of(runner, _day())
	var result := _race.enter(_state, runner, 100, MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq([result["placing"], result["payout"]], [placing, _race.payout(100, placing)])
	assert_eq(_state.get_currency("gold"), 900 + result["payout"])
	assert_eq(_race.view(_state, _day()),
			{"day": _day(), "entry": {"monster_id": runner, "bet": 100}, "placing": placing})


func test_a_lost_race_keeps_the_gold_bet() -> void:
	var result := _race.enter(_state, _runner(4), 100, MONDAY)
	assert_eq(result["payout"], 0)
	assert_eq(_state.get_currency("gold"), 900)


func test_one_race_a_day() -> void:
	_race.enter(_state, _runner(1), 0, MONDAY)
	assert_ne(_race.enter(_state, _runner(1), 0, MONDAY + 60)["errors"], PackedStringArray())
	assert_ne(_race.enter(_state, _runner(1), 0, MONDAY - DAY)["errors"], PackedStringArray())
	assert_eq(_race.view(_state, _day(MONDAY + DAY))["entry"], null)
	assert_eq(_race.enter(_state, _runner(1), 0, MONDAY + DAY)["errors"], PackedStringArray())


func test_bad_entries_change_nothing() -> void:
	for bad: Array in [["nobody", 10], [_runner(1), _race.bet_cap() + 1], [_runner(1), -1]]:
		assert_ne(_race.enter(_state, bad[0], bad[1], MONDAY)["errors"], PackedStringArray())
	var data := _state.to_dict()
	data["currencies"]["gold"] = 5
	var poor := PlayerState.from_dict(data)
	assert_ne(_race.enter(poor, _runner(1), 10, MONDAY)["errors"], PackedStringArray())
	assert_eq(_state.get_side_game(Race.GAME_ID), {})
	assert_eq(_state.get_currency("gold"), 1000)
