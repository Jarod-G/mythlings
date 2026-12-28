extends GutTest
## #937: the ways to a Storyteller Rank.

const DAY := "2026-12-01"

var _loader := DataLoader.new()
var _campaign := Campaign.load_from(_loader)
var _dailies := Dailies.load_from(_loader)
var _leveling := Leveling.load_from(_loader)
var _rules := RankWays.new(_campaign, _dailies, _leveling, UnlockRules.load_from(_loader))


## Rank `rank`, the first `won` levels won with `stars`, one quest of the day open.
func _state(rank := 1, won := 0, stars := 3, quest := false) -> PlayerState:
	var data := PlayerState.new_game(0).to_dict()
	data["storyteller"]["rank"] = rank
	for i in won:
		data["campaign"]["stars"][_campaign.level_ids()[i]] = stars
	var state := PlayerState.from_dict(data)
	if quest:
		state.set_daily_quests(DAY, [_dailies.quest_ids()[0]], 0)
	return state


func _kinds(found: Dictionary) -> Array:
	return found["ways"].map(func(way: Dictionary) -> String: return way["kind"])


func test_one_way_at_the_start() -> void:
	var found := _rules.of(_state(), 3, DAY)
	assert_eq(_kinds(found), [RankWays.LEVEL])
	assert_eq(found["missing"],
			_leveling.rank_xp_to_next(1) + _leveling.rank_xp_to_next(2))


func test_two_ways_at_most_the_best_first() -> void:
	var found := _rules.of(_state(3, 3, 3, true), 9, DAY)
	assert_eq(found["ways"].size(), 2)
	assert_eq(found["ways"][0]["kind"], RankWays.SWEEP, "every sweep of the day beats one level")
	assert_gte(found["ways"][0]["xp"], found["ways"][1]["xp"])


func test_nothing_available() -> void:
	var found := _rules.of(_state(1, _campaign.level_ids().size(), 2), 100, DAY)
	assert_eq(found["ways"], [])


func test_a_rank_reached_has_no_way() -> void:
	var found := _rules.of(_state(5), 3, DAY)
	assert_eq(found["missing"], 0)
	assert_eq(found["ways"], [])
