extends GutTest
## The levels with a rule in the campaign (#1041), on the real data.

const NOW := 1800000000
const RULES := ["wind", "hidden", "bridge"]

var loader: DataLoader
var check: LevelRuleCheck
var campaign: Campaign


func before_each() -> void:
	loader = DataLoader.new()
	check = LevelRuleCheck.load_from(loader)
	campaign = _campaign(true)


func _campaign(rules_on: bool) -> Campaign:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES:
		tables[table] = loader.load_table(table)
	tables["balance"][Campaign.RULES_ON_ID]["value"] = 1.0 if rules_on else 0.0
	return Campaign.new(loader, tables)


func test_off_every_level_is_as_before() -> void:
	campaign = _campaign(false)
	assert_eq(campaign.level("dunes_12")["rule"], "")
	assert_eq(campaign.level("dunes_12")["enemy_level"], campaign.level("dunes_12")["base_level"])
	assert_eq(campaign.combat_input("dunes_12", _state(), 1)["teams"]["player"].size(), 5)


func test_four_levels_per_region_never_the_first_three_nor_a_guardian() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var per_region := {}
	for id in check.level_ids():
		var data := campaign.level(id)
		assert_true(data["rule"] in RULES, id)
		assert_false(data["guardian"], id)
		assert_gt(campaign.level_ids().find(id), 2, id)
		per_region[data["region"]] = per_region.get(data["region"], 0) + 1
	for region in campaign.regions():
		assert_eq(per_region.get(region, 0), 4, region)


## The teaching levels only: every level is `tools/sim/run_level_rules.gd` (over a minute).
func test_the_default_placement_loses_and_others_win() -> void:
	for id: String in ["dunes_12", "dunes_15", "dunes_16"]:
		assert_true(check.teaches(id), id)
		var found := check.check(id, check.enemy_level(id))
		assert_true(found["ok"], "%s %s" % [id, found])


func _state() -> PlayerState:
	var state := PlayerState.new_game(NOW)
	var team := []
	var ids := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"]
	for i in ids.size():
		team.append({"monster_id": ids[i], "row": i / 3, "col": i % 3})
	state.grant_starter_team(team, NOW)
	return state


func test_a_bridge_level_takes_three_of_the_team_or_its_own_team() -> void:
	var state := _state()
	assert_eq(campaign.combat_input("dunes_12", state, 1)["teams"]["player"].size(), 3)
	assert_eq(campaign.combat_input("dunes_11", state, 1)["teams"]["player"].size(), 5)
	assert_eq(state.set_mode_team("bridge", [{"monster_id": "tupilaq", "row": 0, "col": 1}], NOW), PackedStringArray())
	assert_eq(campaign.team_for("dunes_12", state).size(), 1)


func test_a_won_rule_level_is_swept_and_fought_again() -> void:
	var state := _state()
	for id in campaign.level_ids():
		state.record_level_stars(id, 3, NOW)
		if id == "dunes_16":
			break
	for id: String in ["dunes_12", "dunes_15", "dunes_16"]:
		assert_eq(campaign.sweep(state, id, "2027-01-15", Rng.new(1), NOW)["errors"],
				PackedStringArray(), id)
		assert_eq(campaign.fight(state, id, Rng.new(1), NOW)["errors"], PackedStringArray(), id)
