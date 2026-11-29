extends GutTest
## E4-7: three talent tiers per monster, one choice out of three per tier, paid in essences of the
## monster's element and stored in PlayerState (C3). Options and costs come from data.

const NOW := 1796083200
const FOX := "ember_fox"  # flame blade

var loader: DataLoader
var talents: Talents
var state: PlayerState
var fox: MonsterDef


func before_each() -> void:
	loader = DataLoader.new()
	talents = Talents.load_from(loader)
	fox = MonsterCatalog.load_from(loader).get_def(FOX)
	state = _state_at_level(60)


func _state_at_level(level: int) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"][FOX] = {"level": level, "xp": 0, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["essences"]["flame"] = 10000
	return PlayerState.from_dict(data)


func _choose(tier: int, option: int) -> PackedStringArray:
	return state.choose_talent(fox, tier, talents.options(fox.role, tier)[option], talents, NOW)


func _assert_refused(errors: PackedStringArray, before: Dictionary) -> void:
	assert_gt(errors.size(), 0)
	assert_eq(state.to_dict(), before)


# --- data ----------------------------------------------------------------------------

func test_every_role_has_3_options_at_each_of_the_3_tiers() -> void:
	assert_eq(loader.errors, PackedStringArray())
	for role in MonsterDef.ROLES:
		for tier in range(1, PlayerState.TALENT_TIERS + 1):
			assert_eq(talents.options(role, tier).size(), 3, "%s tier %d" % [role, tier])


func test_no_single_bonus_is_above_30_percent() -> void:
	var table := loader.load_table("talents")
	for id: String in table:
		var row: Dictionary = table[id]
		if row["effect"] in Talents.FLAGS:
			assert_eq(row["value"], 1.0, id)
		elif row["effect"] == Lineages.START_ENERGY:
			assert_lte(row["value"], 30.0, id)
		else:
			assert_lte(row["value"], 0.3, id)


func test_every_talent_effect_has_french_texts() -> void:
	var keys := {}
	var file := FileAccess.open("res://data/i18n/strings.csv", FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 2:
			keys[line[0]] = line[1]
	for row: Dictionary in loader.load_table("talents").values():
		for field: String in ["name", "description"]:
			var key := "talent.%s.%s" % [row["effect"], field]
			assert_false(keys.get(key, "").is_empty(), key)


func test_bad_rows_are_reported() -> void:
	var balance := loader.load_table("balance")
	var tiers := loader.load_table("talent_tiers")
	var bad := {
		"role": {"role": "bard", "tier": 1, "effect": "hp", "value": 0.1},
		"tier": {"role": "blade", "tier": 4, "effect": "hp", "value": 0.1},
		"effect": {"role": "blade", "tier": 1, "effect": "fly", "value": 0.1},
		"value": {"role": "blade", "tier": 1, "effect": "hp", "value": 0.31},
		"energy": {"role": "blade", "tier": 1, "effect": "start_energy", "value": 31},
		"flag": {"role": "blade", "tier": 1, "effect": "cancel_first_hit", "value": 2},
	}
	for problem: String in bad:
		loader.errors.clear()
		var row: Dictionary = bad[problem]
		row["id"] = problem
		Talents.new(loader, {problem: row}, tiers, balance)
		assert_eq(loader.errors.size(), 1, "%s: %s" % [problem, loader.errors])


func test_missing_tier_data_is_reported() -> void:
	Talents.new(loader, {}, {}, {})
	assert_eq(loader.errors.size(), PlayerState.TALENT_TIERS + 1, "%s" % [loader.errors])


# --- choosing ------------------------------------------------------------------------

func test_a_choice_is_paid_in_essences_of_the_element_and_stored() -> void:
	watch_signals(state)
	assert_eq(_choose(1, 1), PackedStringArray())
	assert_eq(state.get_monster(FOX)["talents"], [talents.options("blade", 1)[1], null, null])
	assert_eq(state.get_essence("flame"), 10000 - talents.tier_cost(1)["essences"])
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_tier_holds_one_choice_and_changing_it_costs_again() -> void:
	_choose(2, 0)
	assert_eq(_choose(2, 2), PackedStringArray())
	assert_eq(state.get_monster(FOX)["talents"], [null, talents.options("blade", 2)[2], null])
	assert_eq(state.get_essence("flame"), 10000 - 2 * talents.tier_cost(2)["essences"])
	_assert_refused(_choose(2, 2), state.to_dict())


func test_a_tier_unlocks_at_its_level() -> void:
	for tier in range(1, PlayerState.TALENT_TIERS + 1):
		var level: int = talents.tier_cost(tier)["min_level"]
		state = _state_at_level(level - 1)
		_assert_refused(_choose(tier, 0), state.to_dict())
		state = _state_at_level(level)
		assert_eq(_choose(tier, 0), PackedStringArray(), "tier %d" % tier)


func test_wrong_choices_are_refused() -> void:
	var before := state.to_dict()
	var blade: String = talents.options("blade", 1)[0]
	_assert_refused(state.choose_talent(fox, 2, blade, talents, NOW), before)
	_assert_refused(state.choose_talent(fox, 1, talents.options("support", 1)[0], talents, NOW), before)
	_assert_refused(state.choose_talent(fox, 0, blade, talents, NOW), before)
	_assert_refused(state.choose_talent(fox, 4, blade, talents, NOW), before)
	_assert_refused(state.choose_talent(fox, 1, "nope", talents, NOW), before)
	state = PlayerState.new_game(NOW)
	_assert_refused(state.choose_talent(fox, 1, blade, talents, NOW), state.to_dict())


func test_not_enough_essences_changes_nothing() -> void:
	var data := state.to_dict()
	data["currencies"]["essences"]["flame"] = talents.tier_cost(1)["essences"] - 1
	state = PlayerState.from_dict(data)
	_assert_refused(_choose(1, 0), data)


# --- combat model ------------------------------------------------------------------------

func test_a_stat_talent_raises_its_stat_on_a_copy() -> void:
	# Blade options: tier 1 atk +8 %, tier 3 atk +15 %: they add up.
	var boosted := talents.boosted(fox, ["blade_t1_atk", null, "blade_t3_atk"])
	assert_eq(boosted.atk, roundi(fox.atk * 1.23))
	assert_eq([boosted.hp, boosted.def, boosted.spd], [fox.hp, fox.def, fox.spd])
	assert_eq(MonsterCatalog.load_from(loader).get_def(FOX).atk, fox.atk)


func test_other_talents_become_combat_effects() -> void:
	var effects := talents.combat_effects("blade",
			["blade_t1_atk", "blade_t2_lifesteal", "blade_t3_lifesteal"])
	assert_almost_eq(effects[Lineages.LIFESTEAL], 0.25, 0.0001)
	assert_eq(effects.keys(), [Lineages.LIFESTEAL], "stat talents are not combat effects")
	assert_eq(talents.combat_effects("blade", [null, null, "blade_t3_cancel_first_hit"]),
			{Lineages.CANCEL_FIRST_HIT: 1.0})


func test_a_talent_of_another_role_or_tier_does_nothing() -> void:
	var stale := ["blade_t3_atk", "support_t2_spd", "gone_talent"]
	assert_eq(talents.boosted(fox, stale).atk, fox.atk)
	assert_eq(talents.combat_effects("blade", stale), {})
