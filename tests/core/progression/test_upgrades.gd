extends GutTest
## E4-4: awakening (0 to 5 stars, fragments + essences) and forged relics (2 slots, +0 to +10,
## gold, chosen stat). No randomness, every value from data.

const NOW := 1796083200
const FOX := "ember_fox"

var loader: DataLoader
var upgrades: Upgrades
var state: PlayerState
var fox: MonsterDef


func before_each() -> void:
	loader = DataLoader.new()
	upgrades = Upgrades.load_from(loader)
	fox = _monster("common")
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"][FOX] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["fragments"][FOX] = 1000
	data["currencies"]["essences"]["flame"] = 1000
	data["currencies"]["gold"] = 100000
	state = PlayerState.from_dict(data)


func _monster(rarity: String) -> MonsterDef:
	return MonsterDef.new({"id": FOX, "element": "flame", "rarity": rarity, "lineage": "drac",
			"role": "blade", "hp": 1000, "atk": 200, "def": 100, "spd": 100,
			"passive_id": "", "ultimate_id": ""})


func _stats(definition: MonsterDef) -> Array:
	return [definition.hp, definition.atk, definition.def, definition.spd]


## The state is still valid and has not changed since `before`.
func _assert_refused(errors: PackedStringArray, before: Dictionary) -> void:
	assert_gt(errors.size(), 0)
	assert_eq(state.to_dict(), before)


# --- data ----------------------------------------------------------------------------

func test_the_data_covers_every_star_and_relic_stat() -> void:
	assert_eq(loader.errors, PackedStringArray())
	for stars in range(1, PlayerState.STARS_MAX + 1):
		assert_gt(upgrades.awakening_cost(stars)["fragments"], 0)
		assert_gt(upgrades.awakening_cost(stars)["essences"], 0)
		assert_gt(upgrades.awakening_bonus(stars), upgrades.awakening_bonus(stars - 1))
	for stat: String in Upgrades.RELIC_STATS:
		assert_gt(upgrades.relic_bonus(stat, 10), upgrades.relic_bonus(stat, 0))


func test_no_single_bonus_is_above_30_percent() -> void:
	assert_lte(upgrades.awakening_bonus(PlayerState.STARS_MAX), 0.30)
	for stat: String in Upgrades.RELIC_STATS:
		assert_lte(upgrades.relic_bonus(stat, PlayerState.RELIC_PLUS_MAX), 0.30, stat)


func test_missing_data_is_reported() -> void:
	Upgrades.new(loader, {}, {}, {})
	# 5 stars, 4 relic stats, 4 balance values.
	assert_eq(loader.errors.size(), 13, "%s" % [loader.errors])


# --- awakening -------------------------------------------------------------------------

func test_awakening_pays_fragments_and_essences_of_the_element() -> void:
	watch_signals(state)
	var cost := upgrades.awakening_cost(1)
	assert_eq(state.awaken(fox, upgrades, NOW + 60), PackedStringArray())
	assert_eq(state.get_monster(FOX)["stars"], 1)
	assert_eq(state.get_fragments(FOX), 1000 - cost["fragments"])
	assert_eq(state.get_essence("flame"), 1000 - cost["essences"])
	assert_eq(state.get_essence("tide"), 0)
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_awakening_stops_at_5_stars() -> void:
	for i in PlayerState.STARS_MAX:
		assert_eq(state.awaken(fox, upgrades, NOW), PackedStringArray())
	_assert_refused(state.awaken(fox, upgrades, NOW), state.to_dict())
	assert_eq(state.get_monster(FOX)["stars"], 5)


func test_awakening_without_enough_resources_changes_nothing() -> void:
	for missing: String in ["fragments", "essences"]:
		var data := state.to_dict()
		if missing == "fragments":
			data["fragments"][FOX] = 0
		else:
			data["currencies"]["essences"]["flame"] = 0
		state = PlayerState.from_dict(data)
		_assert_refused(state.awaken(fox, upgrades, NOW), data)


func test_an_unowned_monster_cannot_be_upgraded() -> void:
	state = PlayerState.new_game(NOW)
	var before := state.to_dict()
	_assert_refused(state.awaken(fox, upgrades, NOW), before)
	_assert_refused(state.forge_relic(FOX, 0, "atk", upgrades, NOW), before)
	_assert_refused(state.upgrade_relic(FOX, 0, upgrades, NOW), before)


# --- relics ----------------------------------------------------------------------------

func test_forging_puts_the_chosen_stat_at_plus_0_for_gold() -> void:
	assert_eq(state.forge_relic(FOX, 1, "def", upgrades, NOW), PackedStringArray())
	assert_eq(state.get_monster(FOX)["relics"], [null, {"stat": "def", "plus": 0}])
	assert_eq(state.get_currency("gold"), 100000 - upgrades.forge_gold())
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_upgrading_goes_to_plus_10_with_a_growing_cost() -> void:
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	var gold := state.get_currency("gold")
	var spent := 0
	for plus in PlayerState.RELIC_PLUS_MAX:
		spent += upgrades.upgrade_gold(plus)
		assert_eq(state.upgrade_relic(FOX, 0, upgrades, NOW), PackedStringArray())
	assert_eq(state.get_monster(FOX)["relics"][0], {"stat": "atk", "plus": 10})
	assert_eq(state.get_currency("gold"), gold - spent)
	assert_gt(upgrades.upgrade_gold(9), upgrades.upgrade_gold(0))
	_assert_refused(state.upgrade_relic(FOX, 0, upgrades, NOW), state.to_dict())


func test_bad_forges_are_refused() -> void:
	var before := state.to_dict()
	_assert_refused(state.forge_relic(FOX, 2, "atk", upgrades, NOW), before)
	_assert_refused(state.forge_relic(FOX, -1, "atk", upgrades, NOW), before)
	_assert_refused(state.forge_relic(FOX, 0, "luck", upgrades, NOW), before)
	_assert_refused(state.upgrade_relic(FOX, 0, upgrades, NOW), before)
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	_assert_refused(state.forge_relic(FOX, 0, "hp", upgrades, NOW), state.to_dict())


func test_relics_need_enough_gold() -> void:
	var data := state.to_dict()
	data["currencies"]["gold"] = upgrades.forge_gold() - 1
	state = PlayerState.from_dict(data)
	_assert_refused(state.forge_relic(FOX, 0, "atk", upgrades, NOW), data)


# --- re-forge (E4-8) ---------------------------------------------------------------------

func test_reforging_changes_the_stat_keeps_the_level_and_pays_the_forge_price() -> void:
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	state.upgrade_relic(FOX, 0, upgrades, NOW)
	state.upgrade_relic(FOX, 0, upgrades, NOW)
	var gold := state.get_currency("gold")
	watch_signals(state)
	assert_eq(state.reforge_relic(FOX, 0, "hp", upgrades, NOW + 60), PackedStringArray())
	assert_eq(state.get_monster(FOX)["relics"], [{"stat": "hp", "plus": 2}, null])
	assert_eq(state.get_currency("gold"), gold - upgrades.forge_gold(), "no refund")
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_maxed_relic_can_be_reforged() -> void:
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	for plus in PlayerState.RELIC_PLUS_MAX:
		state.upgrade_relic(FOX, 0, upgrades, NOW)
	assert_eq(state.reforge_relic(FOX, 0, "spd", upgrades, NOW), PackedStringArray())
	assert_eq(state.get_monster(FOX)["relics"][0], {"stat": "spd", "plus": PlayerState.RELIC_PLUS_MAX})


func test_bad_reforges_change_nothing() -> void:
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	var before := state.to_dict()
	for attempt: Array in [[FOX, 1, "hp"], [FOX, 2, "hp"], [FOX, -1, "hp"], [FOX, 0, "atk"],
			[FOX, 0, "luck"], ["tide_sprite", 0, "hp"]]:
		_assert_refused(state.reforge_relic(attempt[0], attempt[1], attempt[2], upgrades, NOW), before)


func test_reforging_needs_enough_gold() -> void:
	state.forge_relic(FOX, 0, "atk", upgrades, NOW)
	var data := state.to_dict()
	data["currencies"]["gold"] = upgrades.forge_gold() - 1
	state = PlayerState.from_dict(data)
	_assert_refused(state.reforge_relic(FOX, 0, "hp", upgrades, NOW), data)


# --- combat model ------------------------------------------------------------------------

func test_awakening_raises_hp_atk_and_def_but_not_spd() -> void:
	var bonus := 1.0 + upgrades.awakening_bonus(5)
	assert_eq(_stats(upgrades.boosted(fox, 5, [null, null])),
			[roundi(1000 * bonus), roundi(200 * bonus), roundi(100 * bonus), 100])


func test_relics_raise_their_stat_and_stack() -> void:
	var one := upgrades.relic_bonus("atk", 10)
	assert_eq(upgrades.boosted(fox, 0, [{"stat": "atk", "plus": 10}, null]).atk, roundi(200 * (1.0 + one)))
	var both := upgrades.boosted(fox, 0, [{"stat": "atk", "plus": 10}, {"stat": "atk", "plus": 0}])
	assert_eq(both.atk, roundi(200 * (1.0 + one + upgrades.relic_bonus("atk", 0))))
	assert_eq([both.hp, both.def, both.spd], [1000, 100, 100])
	assert_gt(upgrades.boosted(fox, 0, [{"stat": "spd", "plus": 10}, null]).spd, 100)


func test_an_owned_monster_combines_level_awakening_and_relics() -> void:
	var owned := {"level": 11, "stars": 2, "relics": [{"stat": "hp", "plus": 3}, null]}
	var built := upgrades.combat_definition(fox, owned, 0.05)
	var expected := roundi(1500 * (1.0 + upgrades.awakening_bonus(2)) * (1.0 + upgrades.relic_bonus("hp", 3)))
	assert_eq(built.hp, expected)
	assert_eq(_stats(fox), [1000, 200, 100, 100], "the definition itself never changes")


func test_rarity_does_not_change_the_power_at_max() -> void:
	var owned := {"level": 60, "stars": 5, "relics": [{"stat": "atk", "plus": 10}, {"stat": "hp", "plus": 10}]}
	var reference := _stats(upgrades.combat_definition(_monster("common"), owned, 0.05))
	for rarity in MonsterDef.RARITIES:
		assert_eq(_stats(upgrades.combat_definition(_monster(rarity), owned, 0.05)), reference, rarity)


# --- awakening shards (E13-9) -----------------------------------------------------------

func _with(fragments: int, shards: int) -> void:
	var data := state.to_dict()
	data["fragments"][FOX] = fragments
	data["currencies"]["awakening_shards"] = shards
	state = PlayerState.from_dict(data)


func test_shards_replace_only_the_missing_fragments() -> void:
	var need: int = upgrades.awakening_cost(1)["fragments"]
	_with(need - 3, 100)
	assert_eq(state.awaken(fox, upgrades, NOW), PackedStringArray())
	assert_eq(state.get_fragments(FOX), 0)
	assert_eq(state.get_currency("awakening_shards"), 100 - ceili(3 / upgrades.shard_fragments))
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_enough_fragments_keep_the_shards() -> void:
	_with(1000, 100)
	assert_eq(state.awaken(fox, upgrades, NOW), PackedStringArray())
	assert_eq(state.get_currency("awakening_shards"), 100)


func test_shards_stop_at_the_cap_of_the_step() -> void:
	for stars in range(1, PlayerState.STARS_MAX + 1):
		var need: int = upgrades.awakening_cost(stars)["fragments"]
		var cap := upgrades.shard_cap(stars)
		assert_between(cap, 1, need - 1, "never a whole step")
		assert_true(upgrades.fragment_payment(stars, need - cap)["covered"])
		assert_false(upgrades.fragment_payment(stars, need - cap - 1)["covered"])
	_with(upgrades.awakening_cost(1)["fragments"] - upgrades.shard_cap(1) - 1, 1000)
	_assert_refused(state.awaken(fox, upgrades, NOW), state.to_dict())


func test_too_few_shards_change_nothing() -> void:
	_with(upgrades.awakening_cost(1)["fragments"] - 3, 0)
	_assert_refused(state.awaken(fox, upgrades, NOW), state.to_dict())


func test_a_shard_worth_several_fragments_is_rounded_up() -> void:
	upgrades.shard_fragments = 2.0
	var payment := upgrades.fragment_payment(1, upgrades.awakening_cost(1)["fragments"] - 3)
	assert_eq(payment["shards"], 2)
