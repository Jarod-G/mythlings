extends GutTest
## E6-8: a top 100 team's 2 top damage dealers are exhausted for the next Titan, the first top 100
## entry doubles the rank Mist Shards, and ties follow contract C4.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["storm_hare", 1, 1]]
const OTHERS := [["tupilaq", 0, 0], ["tide_sprite", 0, 1], ["lantern_wisp", 0, 2],
		["scarab_ward", 1, 0], ["sun_cobra", 1, 1]]
const WEEK := "2026-W49"

var loader: DataLoader
var titan: Titan
var campaign: Campaign


func before_all() -> void:
	loader = DataLoader.new()
	titan = Titan.load_from(loader)
	campaign = Campaign.load_from(loader)


func _state() -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM + OTHERS:
		data["monsters"][unit[0]] = {"level": 40, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for id in campaign.region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	return PlayerState.from_dict(data)


func _team(units := TEAM) -> Array:
	return units.map(func(unit: Array) -> Dictionary:
		return {"monster_id": unit[0], "row": unit[1], "col": unit[2]})


func _at(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day)) + 43200


## The team as submitted for WEEK.
func _submitted() -> Array:
	return titan.fight(_state(), _team(), _at("2026-11-30"))["submission"]["team"]


func test_the_top_two_damage_dealers_are_found_by_replaying_the_week() -> void:
	var submitted := _submitted()
	var top := titan.top_damage_dealers(submitted, WEEK)
	assert_eq(top.size(), 2)
	for id: String in top:
		assert_has(TEAM.map(func(u: Array) -> String: return u[0]), id)
	assert_eq(titan.top_damage_dealers(submitted, WEEK), top)
	assert_eq(titan.top_damage_dealers([], WEEK), PackedStringArray())


func test_a_top_100_rank_exhausts_them_for_the_next_week_only() -> void:
	var state := _state()
	var submitted := _submitted()
	var top := Array(titan.top_damage_dealers(submitted, WEEK))
	var now := _at("2026-12-07")
	watch_signals(state)
	assert_eq(titan.claim_rank(state, WEEK, 100, 20000, now, false, submitted), PackedStringArray())
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(state.get_legends()["fatigue_week"], "2026-W50")
	assert_eq(Array(titan.exhausted(state, "2026-12-07")), top)
	assert_eq(titan.exhausted(state, "2026-12-14"), PackedStringArray())
	for balanced: bool in [false, true]:
		var before := state.to_dict()
		var errors: PackedStringArray = titan.fight(state, _team(), now, balanced)["errors"]
		assert_string_contains("; ".join(errors), top[0])
		assert_eq(state.to_dict(), before)
	var rested := _team().filter(func(u: Dictionary) -> bool: return not u["monster_id"] in top)
	assert_eq(rested.size(), 3)
	assert_eq(titan.fight(state, _team(OTHERS), now)["errors"], PackedStringArray())
	assert_eq(titan.fight(state, _team(), _at("2026-12-14"))["errors"], PackedStringArray())


func test_below_the_top_100_nobody_rests_and_no_team_is_needed() -> void:
	var state := _state()
	assert_eq(titan.claim_rank(state, WEEK, 101, 20000, _at("2026-12-07")), PackedStringArray())
	assert_eq(state.get_legends(), PlayerState.new_game(NOW).get_legends())


func test_a_top_100_claim_needs_the_ranked_team() -> void:
	var state := _state()
	var before := state.to_dict()
	assert_gt(titan.claim_rank(state, WEEK, 5, 200, _at("2026-12-07")).size(), 0)
	assert_eq(state.to_dict(), before)


func test_the_first_top_100_entry_doubles_the_mist_shards_once() -> void:
	var state := _state()
	var submitted := _submitted()
	var reward := titan.rank_reward(5, 20000)
	var now := _at("2026-12-07")
	titan.claim_rank(state, WEEK, 5, 20000, now, false, submitted)
	assert_eq(state.get_currency("mist_shards"), reward["mist_shards"] * 2)
	assert_eq(state.get_currency("scales"), reward["scales"])
	assert_eq(state.get_legends()["first_top_100_week"], WEEK)
	titan.claim_rank(state, WEEK, 5, 20000, now, true, submitted)
	assert_eq(state.get_currency("mist_shards"), reward["mist_shards"] * 3)
	assert_eq(state.get_legends()["first_top_100_week"], WEEK)
	assert_lte(state.get_legends()["exhausted"].size(), 4)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_ties_go_to_the_lowest_power_then_the_fewest_attempts() -> void:
	var rows := [
		{"id": "late", "score": 10, "team_power": 5, "attempts": 1, "created_at": 2},
		{"id": "tries", "score": 10, "team_power": 5, "attempts": 2, "created_at": 0},
		{"id": "heavy", "score": 10, "team_power": 6, "attempts": 1, "created_at": 0},
		{"id": "best", "score": 11, "team_power": 9, "attempts": 3, "created_at": 9},
		{"id": "early", "score": 10, "team_power": 5, "attempts": 1, "created_at": 1},
	]
	rows.sort_custom(Ranking.ranks_before)
	assert_eq(rows.map(func(r: Dictionary) -> String: return r["id"]),
			["best", "early", "late", "tries", "heavy"])
