extends GutTest
## E6-9: the Wind of the Ancients (XP and gold by the gap to the reference rank) and the cheaper
## levels far below the level cap (GDD §6).

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var loader: DataLoader
var catch_up: CatchUp
var leveling: Leveling


func before_all() -> void:
	loader = DataLoader.new()
	catch_up = CatchUp.load_from(loader)
	leveling = Leveling.load_from(loader)


func _state(level := 20, rank := 1) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": level, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": unit[0], "row": unit[1], "col": unit[2]})
	return PlayerState.from_dict(data)


# --- level cap ------------------------------------------------------------------------

func test_the_server_cap_wins_over_the_launch_cap() -> void:
	assert_eq([leveling.level_cap(0), leveling.level_cap(1), leveling.level_cap(30)], [30, 32, 60])
	assert_eq(leveling.effective_cap(0), 30, "unknown")
	assert_eq(leveling.effective_cap(44), 44)
	assert_eq(leveling.effective_cap(99), 60)


# --- wind ------------------------------------------------------------------------------

func test_the_wind_follows_the_gap_to_the_reference_rank() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var expected := {0: 1.0, 4: 1.0, 5: 1.25, 9: 1.25, 10: 1.75, 20: 1.75, 21: 2.5, 50: 2.5}
	for gap: int in expected:
		assert_almost_eq(catch_up.multiplier(3, 3 + gap), float(expected[gap]), 0.0001, str(gap))
	assert_almost_eq(catch_up.multiplier(40, 10), 1.0, 0.0001, "ahead")
	assert_almost_eq(catch_up.multiplier(1, 0), 1.0, 0.0001, "unknown reference")
	assert_eq(catch_up.boost(10, 1, 22), 25)


func test_campaign_wins_and_sweeps_get_more_gold_and_xp_but_no_more_captures() -> void:
	var campaign := Campaign.load_from(loader)
	var plain := campaign.fight(_state(), "dunes_01", Rng.new(1), NOW)
	campaign.reference_rank = 30
	var state := _state()
	var boosted := campaign.fight(state, "dunes_01", Rng.new(1), NOW)
	assert_eq([boosted["gold"], boosted["xp"]],
			[roundi(plain["gold"] * 2.5), roundi(plain["xp"] * 2.5)])
	assert_eq(state.get_currency("gold"), boosted["gold"])
	assert_eq(state.get_monster("tupilaq")["xp"], boosted["xp"])
	assert_eq(boosted["captures"], plain["captures"])
	state = _state()
	state.record_level_stars("dunes_01", 3, NOW)
	var sweep := campaign.sweep(state, "dunes_01", "2026-11-28", Rng.new(1), NOW)
	assert_eq(sweep["gold"], boosted["gold"])


func test_a_well_guardian_pays_more_gold_only() -> void:
	var well := Well.load_from(loader)
	well.reference_rank = 40
	var state := _state(60, 10)
	for floor_number in range(1, 10):
		state.clear_well_floor(floor_number, 0, 0, NOW)
	var data := well.get_floor(10)
	var solutions: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://tests/fixtures/well/solutions.json"))
	var units: Array = solutions["floor_10"]
	var raw := state.to_dict()
	for unit: Dictionary in units:
		raw["monsters"][unit["monster_id"]] = {"level": int(unit["level"]), "xp": 0, "stars": 0,
				"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	raw["team"] = []
	state = PlayerState.from_dict(raw)
	var team := units.map(func(u: Dictionary) -> Dictionary:
		return {"monster_id": u["monster_id"], "row": int(u["row"]), "col": int(u["col"])})
	var result := well.fight(state, team, Rng.new(1), NOW)
	assert_true(result["won"])
	assert_eq(result["gold"], roundi(data["gold"] * 2.5))
	assert_eq(result["mist_shards"], data["mist_shards"])


# --- cheaper levels -----------------------------------------------------------------------

func test_levels_twenty_below_the_cap_cost_30_percent_less() -> void:
	assert_almost_eq(float(leveling.xp_to_next(10, 30)), leveling.xp_to_next(10) * 0.7, 1.0)
	assert_almost_eq(float(leveling.gold_to_next(10, 30)), leveling.gold_to_next(10) * 0.7, 1.0)
	assert_eq(leveling.xp_to_next(11, 30), leveling.xp_to_next(11))
	assert_almost_eq(float(leveling.gold_to_next(40, 60)), leveling.gold_to_next(40) * 0.7, 1.0)


func test_level_up_charges_the_reduced_price() -> void:
	var state := _state(10, 30)
	var xp := leveling.xp_to_next(10, 30)
	var gold := leveling.gold_to_next(10, 30)
	state.add_monster_xp("ember_fox", xp, NOW)
	state.add_currency("gold", gold, NOW)
	assert_eq(state.level_up("ember_fox", leveling, 30, NOW), PackedStringArray())
	assert_eq([state.get_monster("ember_fox")["xp"], state.get_currency("gold")], [0, 0])
