extends GutTest
## E10-4b: upgradable monsters and what a team brings together.

const NOW := 1796083200

var _insight: TeamInsight


func before_all() -> void:
	_insight = TeamInsight.load_from(DataLoader.new())


func _state(gold := 0, xp := 0) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["gold"] = gold
	data["currencies"]["souls"] = xp
	return PlayerState.from_dict(data)


func _unit(id: String, row: int, col: int) -> Dictionary:
	return {"monster_id": id, "row": row, "col": col}


func test_a_payable_level_marks_the_monster_and_changes_nothing() -> void:
	var state := _state(10000, 10000)
	var before := state.to_dict()
	assert_true(_insight.is_upgradable(state, "ember_fox"))
	assert_eq(state.to_dict(), before)
	assert_false(_insight.is_upgradable(_state(), "ember_fox"))
	assert_false(_insight.is_upgradable(_state(10000, 10000), "tide_sprite"))


func test_a_payable_star_marks_it_too() -> void:
	var state := _state()
	state.add_fragments("ember_fox", 100, NOW)
	state.add_essence("flame", 100, NOW)
	assert_true(_insight.is_upgradable(state, "ember_fox"))


## E10-62: which action is payable, not just whether one is.
func test_the_available_actions_are_named() -> void:
	var rich := _state(10000, 10000)
	assert_eq(_insight.available_actions(rich, "ember_fox"), PackedStringArray(["level"]))
	assert_eq(_insight.available_actions(_state(), "ember_fox"), PackedStringArray())
	assert_eq(_insight.available_actions(rich, "tide_sprite"), PackedStringArray(), "not owned")
	var stars := _state()
	stars.add_fragments("ember_fox", 100, NOW)
	stars.add_essence("flame", 100, NOW)
	assert_eq(_insight.available_actions(stars, "ember_fox"), PackedStringArray(["awaken"]))
	var both := _state(10000, 10000)
	both.add_fragments("ember_fox", 100, NOW)
	both.add_essence("flame", 100, NOW)
	var actions := _insight.available_actions(both, "ember_fox")
	assert_true("level" in actions and "awaken" in actions, str(actions))
	assert_eq(_insight.is_upgradable(both, "ember_fox"), not actions.is_empty())


func test_stats_are_the_current_ones() -> void:
	var data := _state().to_dict()
	var base := _insight.stats(PlayerState.from_dict(data), "ember_fox")
	data["monsters"]["ember_fox"]["level"] = 11
	assert_gt(_insight.stats(PlayerState.from_dict(data), "ember_fox").hp, base.hp)


func test_a_team_shows_its_elements_lineages_and_links() -> void:
	var team := [_unit("sun_cobra", 0, 0), _unit("bennu_phoenix", 0, 1),
			_unit("tide_sprite", 1, 0)]
	var synergies := _insight.synergies(team)
	assert_eq(synergies["elements"], ["flame", "tide"])
	assert_eq(synergies["strong_against"], ["flame", "sylve"])
	assert_eq(synergies["links"], ["solar_court"])
	team[1]["col"] = 2
	assert_eq(_insight.synergies(team)["links"], [], "apart")


func test_only_lineages_with_a_bonus_are_listed() -> void:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var beasts := Array(catalog.ids()).filter(
			func(id: String) -> bool: return catalog.get_def(id).lineage == "totem_beast")
	assert_eq(_insight.synergies([_unit(beasts[0], 0, 0)])["lineages"], [])
	assert_eq(_insight.synergies([_unit(beasts[0], 0, 0), _unit(beasts[1], 0, 1)])["lineages"],
			[{"lineage": "totem_beast", "count": 2}])
	assert_eq(_insight.synergies([])["elements"], [])


func test_power_and_the_gain_of_a_level() -> void:
	var state := _state()
	assert_gt(_insight.power(state, "ember_fox"), 0)
	var gain := _insight.level_gain(state, "ember_fox")
	var data := state.to_dict()
	data["monsters"]["ember_fox"]["level"] = 2
	var next := _insight.stats(PlayerState.from_dict(data), "ember_fox")
	assert_eq(gain["hp"], next.hp - _insight.stats(state, "ember_fox").hp)
	assert_gt(gain["atk"], 0)


func test_link_effect_tells_the_shield_and_the_duo() -> void:
	var insight := TeamInsight.load_from(DataLoader.new())
	assert_eq(insight.link_effect("solar_court"), {"shield": 0.08, "type": "heal", "shape": "all"})
