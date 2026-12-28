extends GutTest
## #915: the one goal of the moment, and its order.

var _loader := DataLoader.new()
var _catalog := MonsterCatalog.load_from(_loader)
var _campaign := Campaign.load_from(_loader)
var _leveling := Leveling.load_from(_loader)
var _rules := NextGoal.load_from(_loader, _campaign, _leveling, _catalog)


## A player of Rank `rank` with the first `won` levels won and `threads`.
func _state(won: int, rank := 1, threads := {}) -> PlayerState:
	var data := PlayerState.new_game(0).to_dict()
	data["storyteller"]["rank"] = rank
	data["thread_of_fate"] = threads
	var ids := _campaign.level_ids()
	for i in won:
		data["campaign"]["stars"][ids[i]] = 1
	return PlayerState.from_dict(data)


func _goal(state: PlayerState) -> Dictionary:
	return _rules.of(state, 0, 0)


## The place of the first region Titan in the levels.
func _titan_index() -> int:
	var ids := _campaign.level_ids()
	for i in ids.size():
		if _leveling.titan_region(ids[i]) != "":
			return i
	return -1


func test_the_next_level_by_default() -> void:
	assert_eq(_goal(_state(0))["kind"], NextGoal.LEVEL)


func test_a_titan_five_levels_away_comes_first() -> void:
	var at := _titan_index()
	assert_eq(_goal(_state(at - 6))["kind"], NextGoal.LEVEL, "six away")
	var goal := _goal(_state(at - 5, 4, {"moss_toad": 29}))
	assert_eq(goal["kind"], NextGoal.TITAN_NEAR)
	assert_eq(goal["left"], 5)
	assert_gt(goal["cap_bonus"], 0)


func test_the_titan_to_face() -> void:
	assert_eq(_goal(_state(_titan_index()))["kind"], NextGoal.TITAN_READY)


func test_a_thread_nearly_full_beats_the_house() -> void:
	var guaranteed := CaptureRules.load_from(_loader).guaranteed_at(
			_catalog.get_def("moss_toad").rarity)
	var goal := _goal(_state(0, 4, {"moss_toad": ceili(guaranteed * 0.8)}))
	assert_eq(goal["kind"], NextGoal.THREAD)
	assert_eq(goal["monster_id"], "moss_toad")
	goal = _goal(_state(0, 4, {"moss_toad": floori(guaranteed * 0.7)}))
	assert_eq(goal["kind"], NextGoal.HOUSE)


func test_the_house_two_ranks_away() -> void:
	assert_eq(_goal(_state(0, 3)), {"kind": NextGoal.HOUSE, "ranks": 2})
	assert_eq(_goal(_state(0, 2))["kind"], NextGoal.LEVEL)


func test_everything_done_no_goal() -> void:
	assert_eq(_goal(_state(_campaign.level_ids().size(), 100)), {})
