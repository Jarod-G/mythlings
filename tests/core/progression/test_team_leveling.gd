extends GutTest
## Levelling the whole team at once (#898).

const NOW := 1796083200
const IDS := ["ember_fox", "tide_sprite", "granite_ram"]

var _loader: DataLoader
var _team: TeamLeveling
var _leveling: Leveling


func before_all() -> void:
	_loader = DataLoader.new()
	_team = TeamLeveling.load_from(_loader)
	_leveling = Leveling.load_from(_loader)


func _state(levels: Array, souls := 1000000, gold := 1000000, rank := 30) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in levels.size():
		data["monsters"][IDS[i]] = {"level": levels[i], "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = gold
	data["storyteller"]["rank"] = rank
	return PlayerState.from_dict(data)


func _ids(state: PlayerState) -> Array:
	return IDS.filter(func(id: String) -> bool: return state.owns(id))


func test_the_lowest_goes_first_and_ties_follow_the_team() -> void:
	var state := _state([5, 3, 5])
	var plan := _team.plan(state, _ids(state), 1, 0)
	assert_eq(plan["order"], ["tide_sprite", "ember_fox", "granite_ram"])
	assert_eq(plan["levels"]["tide_sprite"], {"from": 3, "to": 4})
	assert_gt(plan["power_after"], plan["power_before"])


func test_apply_is_the_same_as_one_by_one_and_saves_once() -> void:
	var state := _state([5, 3, 5])
	var other := _state([5, 3, 5])
	var plan := _team.plan(state, _ids(state), 5, 0)
	for id: String in plan["order"]:
		assert_eq(other.level_up(id, _leveling, 0, NOW), PackedStringArray())
	watch_signals(state)
	assert_eq(_team.apply(state, plan, 0, NOW), PackedStringArray())
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(state.to_dict(), other.to_dict())
	assert_eq(state.get_currency("souls"), 1000000 - int(plan["souls"]))
	assert_eq(state.get_currency("gold"), 1000000 - int(plan["gold"]))


func test_the_maximum_stops_at_the_cap() -> void:
	var state := _state([28, 30])
	var plan := _team.plan(state, _ids(state), TeamLeveling.MAX, 0)
	assert_eq(plan["cap"], 30)
	assert_eq(plan["count"], 2)
	assert_eq(plan["missing"], "")


func test_short_of_souls_or_gold_cuts_the_plan_and_says_which() -> void:
	var cost := _leveling.souls_to_next(3, 30)
	var state := _state([3, 3], cost)
	var plan := _team.plan(state, _ids(state), 1, 0)
	assert_eq([plan["count"], plan["missing"]], [1, "souls"])
	state = _state([3, 3], 1000000, 0)
	plan = _team.plan(state, _ids(state), 1, 0)
	assert_eq([plan["count"], plan["missing"]], [0, "gold"])
	assert_gt(_team.apply(state, plan, 0, NOW).size(), 0)


func test_a_team_of_one_and_a_plan_that_no_longer_pays_changes_nothing() -> void:
	var state := _state([3])
	var plan := _team.plan(state, _ids(state), 5, 0)
	assert_eq(plan["count"], 5)
	var poor := _state([3], _leveling.souls_to_next(3, 30))
	var before := poor.to_dict()
	assert_gt(_team.apply(poor, plan, 0, NOW).size(), 0)
	assert_eq(poor.to_dict(), before)


func test_the_light_check_agrees_with_the_plan() -> void:
	var team_level := TeamLeveling.load_from(_loader)
	var cost := _leveling.souls_to_next(3, 30)
	for state: PlayerState in [_state([5, 3]), _state([3], cost), _state([3], cost - 1),
			_state([30, 30])]:
		assert_eq(team_level.can_level(state, _ids(state), 0),
				team_level.plan(state, _ids(state), 1, 0)["count"] > 0)
