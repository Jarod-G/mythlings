extends GutTest
## E6-7: the Balanced Titan (normalized stats, its own attempts and leaderboard) and the rewards:
## damage tiers paid at once, rank rewards once the week is over.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]
const WEEK := "2026-W49"

var loader: DataLoader
var titan: Titan
var campaign: Campaign


func before_all() -> void:
	loader = DataLoader.new()
	titan = Titan.load_from(loader)
	campaign = Campaign.load_from(loader)


## A player who finished every campaign chapter, with `chapters` regions marked won.
func _state(level := 40, stars := 0) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": level, "stars": stars,
				"relics": [{"stat": "atk", "plus": stars}, null], "talents": [null, null, null],
				"obtained_at": NOW}
	for id in campaign.level_ids():
		data["campaign"]["stars"][id] = 1
	return PlayerState.from_dict(data)


func _team() -> Array:
	return TEAM.map(func(unit: Array) -> Dictionary:
		return {"monster_id": unit[0], "row": unit[1], "col": unit[2]})


func _at(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day)) + 43200


## Opens Balanced after 2 chapters, to test it without the third region.
func _open_balanced() -> Titan:
	var errors := DataLoader.new()
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + Titan.OWN_TABLES:
		tables[table] = errors.load_table(table)
	tables["mode_unlocks"]["balanced"]["chapter"] = 2
	return Titan.new(errors, tables)


# --- balanced ---------------------------------------------------------------------------
## Two regions won: the third chapter that opens Balanced is not done.
func _two_chapters() -> PlayerState:
	var data := _state().to_dict()
	for id in campaign.region_level_ids("forest_lanterns") + campaign.region_level_ids("granite_forges"):
		data["campaign"]["stars"].erase(id)
	return PlayerState.from_dict(data)


func test_balanced_opens_with_its_mode_unlock() -> void:
	assert_false(titan.is_open(_two_chapters(), true))
	assert_gt(titan.fight(_two_chapters(), _team(), _at("2026-11-30"), true)["errors"].size(), 0)
	assert_true(titan.is_open(_state(), true))
	assert_true(_open_balanced().is_open(_two_chapters(), true))
	assert_true(_open_balanced().is_open(_state(), true))


func test_balanced_normalizes_the_team() -> void:
	var open := _open_balanced()
	var weak := open.fight(_state(5), _team(), _at("2026-11-30"), true)
	var strong := open.fight(_state(60, 5), _team(), _at("2026-11-30"), true)
	assert_eq(weak["errors"], PackedStringArray())
	assert_eq(strong["score"], weak["score"])
	assert_eq(strong["submission"]["team_power"], weak["submission"]["team_power"])
	for unit: Dictionary in strong["submission"]["team"]:
		assert_eq([unit["level"], unit["stars"], unit["relics"]], [30, 0, [null, null]])
	assert_eq(strong["submission"]["mode"], "titan_balanced")


func test_each_mode_has_its_own_attempts_and_best() -> void:
	var open := _open_balanced()
	var state := _state()
	open.fight(state, _team(), _at("2026-11-30"), true)
	assert_eq(open.attempts_left(state, "2026-11-30", true), 2)
	assert_eq(open.attempts_left(state, "2026-11-30"), 3)
	assert_eq(state.get_titan()["attempts"], 0)
	assert_eq(state.get_titan(true)["attempts"], 1)


# --- damage tiers -----------------------------------------------------------------------

func test_the_data_holds_rising_tiers_and_capped_rank_rewards() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var tiers := titan.tiers()
	assert_gt(tiers.size(), 1)
	for i in range(1, tiers.size()):
		assert_gt(tiers[i]["damage"], tiers[i - 1]["damage"])
	var ranks := titan.rank_rewards()
	assert_eq(ranks.filter(func(r: Dictionary) -> bool: return r["max_rank"] == 0).map(
			func(r: Dictionary) -> float: return r["percent"]), [1.0, 5.0, 10.0, 25.0, 50.0])
	var top_percent: Dictionary = ranks.filter(
			func(r: Dictionary) -> bool: return r["percent"] == 1.0)[0]
	for reward: Dictionary in ranks:
		for key: String in ["scales", "mist_shards"]:
			assert_lte(float(reward[key]), top_percent[key] * 1.2 + 0.001, reward["id"])


func test_an_attempt_pays_each_tier_reached_once_a_week() -> void:
	var state := _state()
	watch_signals(state)
	var first := titan.fight(state, _team(), _at("2026-11-30"))
	var reached := titan.tiers().filter(
			func(t: Dictionary) -> bool: return first["score"] >= t["damage"])
	assert_gt(reached.size(), 0, "the first tier is within reach")
	var scales: int = reached.reduce(func(sum: int, t: Dictionary) -> int: return sum + t["scales"], 0)
	assert_eq(first["scales"], scales)
	assert_eq(state.get_currency("scales"), scales)
	assert_eq(state.get_titan()["tier"], reached.size())
	assert_signal_emit_count(state, "changed", 1)
	var second := titan.fight(state, _team(), _at("2026-11-30"))
	assert_eq([second["scales"], second["mist_shards"]], [0, 0])
	var next := titan.fight(state, _team(), _at("2026-12-07"))
	assert_gt(next["scales"], 0, "tiers come back the next week")


# --- rank rewards ---------------------------------------------------------------------

func test_the_rank_reward_is_the_best_bracket_reached() -> void:
	assert_eq(titan.rank_reward(1, 10000)["id"], "top_100")
	assert_eq(titan.rank_reward(101, 20000)["id"], "percent_1")
	assert_eq(titan.rank_reward(400, 10000)["id"], "percent_5")
	assert_eq(titan.rank_reward(5000, 10000)["id"], "percent_50")
	assert_eq(titan.rank_reward(5001, 10000), {})
	assert_eq(titan.rank_reward(0, 10), {})
	assert_eq(titan.rank_reward(11, 10), {})


func test_a_finished_week_pays_its_rank_once() -> void:
	var state := _state()
	var now := _at("2026-12-07")
	var reward := titan.rank_reward(400, 10000)
	assert_eq(titan.claim_rank(state, WEEK, 400, 10000, now), PackedStringArray())
	assert_eq([state.get_currency("scales"), state.get_currency("mist_shards")],
			[reward["scales"], reward["mist_shards"]])
	assert_eq(state.get_titan()["ranked_week"], WEEK)
	var before := state.to_dict()
	for week: String in [WEEK, "2026-W48", "2026-W50", "bad"]:
		assert_gt(titan.claim_rank(state, week, 1, 10, now).size(), 0, week)
	assert_gt(titan.claim_rank(state, WEEK, 9000, 10000, now).size(), 0)
	assert_eq(state.to_dict(), before)
	assert_eq(titan.claim_rank(state, WEEK, 101, 20000, now, true), PackedStringArray())


func test_titan_fights_move_the_daily_quests() -> void:
	var state := _state()
	var now := _at("2026-11-30")
	state.set_daily_quests(GameDay.of(now), PackedStringArray(["ultimates"]), now)
	titan.fight(state, _team(), now)
	assert_gt(state.get_dailies()["quests"][0]["progress"], 0)
