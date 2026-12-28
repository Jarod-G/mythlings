extends GutTest
## #875: what the return card holds.

const NOW := 1796083200
const HOUR := 3600

var _loader := DataLoader.new()
var _catalog := MonsterCatalog.load_from(_loader)
var _expeditions := Expeditions.load_from(_loader)
var _dailies := Dailies.load_from(_loader)
var _garden := Garden.load_from(_loader)
var _rules := ReturnCard.load_from(_loader, _expeditions, _dailies)


## `bench` monsters for the expeditions, a ripe plant, a chest of the day ready.
func _state(bench: bool, plant: bool, chest: bool) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	if bench:
		data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["gold"] = 100000
	var state := PlayerState.from_dict(data)
	if plant:
		var seed_id: String = _garden.seeds()[0]["id"]
		assert_eq(_garden.plant(state, 0, seed_id, NOW - 100 * HOUR), PackedStringArray())
	if chest:
		state.set_daily_quests("2026-12-01", [_dailies.quest_ids()[0]], NOW)
		var saved := state.to_dict()
		saved["dailies"]["quests"][0]["claimed"] = true
		state = PlayerState.from_dict(saved)
	return state


func _found(bench: bool, plant: bool, chest: bool) -> Dictionary:
	return _rules.contents(_state(bench, plant, chest), _catalog, NOW + 3 * HOUR)


func test_long_from_two_hours() -> void:
	assert_false(_rules.is_long(2 * HOUR - 60), "1 h 59")
	assert_true(_rules.is_long(2 * HOUR))


func test_each_line_alone() -> void:
	var only := _found(true, false, false)
	assert_false(only["expeditions"].is_empty())
	assert_true(only["plants"].is_empty() and only["chest"].is_empty())
	only = _found(false, true, false)
	assert_false(only["plants"].is_empty())
	assert_true(only["expeditions"].is_empty() and only["chest"].is_empty())
	only = _found(false, false, true)
	assert_eq(only["chest"], _dailies.chest())
	assert_true(only["expeditions"].is_empty() and only["plants"].is_empty())


func test_nothing_no_card() -> void:
	assert_eq(_found(false, false, false), {})


func test_taking_all_gives_what_the_screens_give() -> void:
	var state := _state(true, true, true)
	var found := _rules.contents(state, _catalog, NOW + 3 * HOUR)
	var gold := state.get_currency("gold")
	var scales := state.get_currency("scales")
	_rules.take(state, _catalog, NOW + 3 * HOUR)
	var plant_gold: int = found["plants"].get("gold", 0)
	assert_eq(state.get_currency("gold"), gold + found["expeditions"]["gold"] + plant_gold)
	assert_eq(state.get_currency("scales"),
			scales + found["chest"]["scales"] + found["plants"].get("scales", 0))
	assert_eq(_rules.contents(state, _catalog, NOW + 3 * HOUR), {}, "nothing left")
