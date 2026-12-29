extends GutTest
## E16-5: craft, fusion, forge, recycle, equip, collection and bonus of the Storyteller gear.

const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _rules: StorytellerGear
var _state: PlayerState


func before_all() -> void:
	_rules = StorytellerGear.load_from(DataLoader.new())


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	_state.add_currency("gold", 1000000, NOW)
	_state.add_currency("cloth", 10000, NOW)
	_state.add_currency("mist_thread", 1000, NOW)


func _give(model: String, rarity: String, plus: int, count: int) -> void:
	_state.change_gear(model, rarity, plus, count, NOW)


func test_craft_pays_the_recipe_and_adds_a_common() -> void:
	assert_eq(_rules.craft(_state, "scholar_hat", NOW), PackedStringArray())
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)
	assert_eq(_state.get_currency("gold"), 1000000 - 300)
	# 25 Cloth back from the collection reward of the first craft.
	assert_eq(_state.get_currency("cloth"), 10000 - 18 + 25)
	assert_eq(_state.get_currency("mist_thread"), 1000 - 2)


func test_refused_actions_change_nothing() -> void:
	var poor := PlayerState.new_game(NOW)
	var before := poor.to_dict()
	assert_false(_rules.craft(poor, "scholar_hat", NOW).is_empty(), "no gold")
	assert_false(_rules.craft(poor, "nothing", NOW).is_empty(), "unknown model")
	assert_false(_rules.fuse(poor, "scholar_hat", "common", NOW).is_empty(), "no items")
	assert_false(_rules.forge(poor, "scholar_hat", "common", 0, NOW).is_empty(), "no item")
	assert_false(_rules.recycle(poor, "scholar_hat", "common", 0, NOW).is_empty())
	assert_false(_rules.equip(poor, "scholar_hat", "common", 0, NOW).is_empty())
	assert_false(_rules.unequip(poor, "hat", NOW).is_empty())
	assert_false(_rules.set_appearance(poor, "gilded", NOW).is_empty())
	assert_eq(poor.to_dict(), before)
	_give("scholar_hat", "mythic", 10, 3)
	assert_false(_rules.fuse(_state, "scholar_hat", "mythic", NOW).is_empty(), "max rarity")
	assert_false(_rules.forge(_state, "scholar_hat", "mythic", 10, NOW).is_empty(), "max forge")


func test_collection_rewards_once() -> void:
	_rules.craft(_state, "scholar_hat", NOW)
	var cloth := _state.get_currency("cloth")
	_rules.craft(_state, "scholar_hat", NOW)
	assert_eq(_state.get_currency("cloth"), cloth - 18)
	assert_eq(_state.get_gear_collection(), ["scholar_hat:common"])


func test_fusion_keeps_the_highest_forge_and_refunds_the_others() -> void:
	for plus in [3, 2, 1, 0]:
		_give("scholar_hat", "common", plus, 1)
	var gold := _state.get_currency("gold")
	assert_eq(_rules.fuse(_state, "scholar_hat", "common", NOW), PackedStringArray())
	assert_eq(_state.get_gear_count("scholar_hat", "rare", 3), 1)
	assert_eq(_state.get_gear_count("scholar_hat", "common", 2), 1, "the middle one is kept")
	assert_eq(_state.get_currency("gold"), gold + 200, "forge +1 refunded")


func test_a_worn_item_is_not_fused_nor_recycled() -> void:
	_give("scholar_hat", "common", 0, 3)
	assert_eq(_rules.equip(_state, "scholar_hat", "common", 0, NOW), PackedStringArray())
	assert_false(_rules.fuse(_state, "scholar_hat", "common", NOW).is_empty())
	_rules.recycle(_state, "scholar_hat", "common", 0, NOW)
	_rules.recycle(_state, "scholar_hat", "common", 0, NOW)
	assert_false(_rules.recycle(_state, "scholar_hat", "common", 0, NOW).is_empty())
	assert_eq(_state.get_gear_count("scholar_hat", "common", 0), 1)
	assert_eq(_state.get_gear_available("scholar_hat", "common", 0), 0)


func test_forge_costs_moves_the_worn_item_and_stops_at_ten() -> void:
	_give("scholar_hat", "rare", 0, 1)
	_rules.equip(_state, "scholar_hat", "rare", 0, NOW)
	var gold := _state.get_currency("gold")
	var cloth := _state.get_currency("cloth")
	assert_eq(_rules.forge(_state, "scholar_hat", "rare", 0, NOW), PackedStringArray())
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:rare:1")
	assert_eq(_state.get_currency("gold"), gold - 200)
	assert_eq(_state.get_currency("cloth"), cloth - 4)
	for plus in range(1, 10):
		assert_eq(_rules.forge(_state, "scholar_hat", "rare", plus, NOW), PackedStringArray())
	assert_false(_rules.forge(_state, "scholar_hat", "rare", 10, NOW).is_empty())


func test_recycle_gives_materials_and_the_forge_gold() -> void:
	_give("scholar_hat", "rare", 2, 1)
	var gold := _state.get_currency("gold")
	var cloth := _state.get_currency("cloth")
	assert_eq(_rules.recycle(_state, "scholar_hat", "rare", 2, NOW), PackedStringArray())
	assert_eq(_state.get_currency("cloth"), cloth + 10)
	assert_eq(_state.get_currency("gold"), gold + 500)
	assert_eq(_state.get_gear(), [])


func test_equip_unequip_and_looks() -> void:
	_give("wind_cape", "common", 0, 1)
	assert_eq(_rules.equip(_state, "wind_cape", "common", 0, NOW), PackedStringArray())
	assert_eq(_state.get_equipped()["cape"], "wind_cape:common:0")
	assert_eq(_rules.unequip(_state, "cape", NOW), PackedStringArray())
	assert_null(_state.get_equipped()["cape"])
	_give("scholar_hat", "epic", 0, 3)
	_rules.fuse(_state, "scholar_hat", "epic", NOW)
	assert_eq(_rules.set_appearance(_state, "gilded", NOW), PackedStringArray())
	assert_eq(_state.get_appearance(), "gilded")


func test_bonus_follows_c1_v6() -> void:
	assert_eq(_state.get_storyteller_bonus(_rules), {})
	_give("scholar_hat", "rare", 5, 1)
	_give("spark_boots", "mythic", 10, 1)
	_rules.equip(_state, "scholar_hat", "rare", 5, NOW)
	_rules.equip(_state, "spark_boots", "mythic", 10, NOW)
	var bonus := _state.get_storyteller_bonus(_rules)
	# Rare +5: 1 + 1 + 0.5 = 2.5 %; Mythic +10: 2.5 + 2 + 1.5 = 6 %.
	assert_eq(bonus["main"], {"skill_power": 85})
	assert_eq(bonus["unique"], [{"effect": "crit_chance", "value": 60},
			{"effect": "start_energy", "value": 20}])
	assert_eq(bonus["milestones"], [{"slot": "hat", "level": 5}, {"slot": "boots", "level": 5},
			{"slot": "boots", "level": 10}])
	assert_eq(PlayerState.new_game(NOW).get_storyteller_bonus(), {}, "own data when not given")


func test_no_two_models_of_a_slot_give_the_same_thing() -> void:
	for rarity: String in PlayerState.GEAR_RARITIES:
		for slot: String in PlayerState.GEAR_SLOTS:
			var effects := []
			var stats := []
			for model: String in _rules.models():
				if _rules.slot_of(model) != slot:
					continue
				var parts := _rules.item_parts(PlayerState.gear_key(model, rarity, 0))
				assert_does_not_have(effects, parts["effect"], "%s %s" % [model, rarity])
				assert_does_not_have(stats, parts["stat"], "%s %s" % [model, rarity])
				assert_gt(parts["value"], parts["main"] if parts["effect"] != "start_energy" else 0)
				effects.append(parts["effect"])
				stats.append(parts["stat"])


func test_two_worn_items_with_one_main_stat_add_up() -> void:
	var equipped := {"hat": "duelist_hat:common:0", "boots": "dancer_boots:common:0"}
	assert_eq(_rules.bonus(equipped)["main"], {"atk": 6})


func _with_team(level: int) -> PlayerState:
	var data := _state.to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	return PlayerState.from_dict(data)


## Every set of one model per slot, `rarity` +`plus`: its team power over the bare team.
func _set_gains(rarity: String, plus: int) -> Array:
	var power := TeamInsight.load_from(DataLoader.new()).team_power()
	var team := _state.get_team()
	var bare := float(power.of(_state, team, {}))
	var sets := [{}]
	for slot: String in PlayerState.GEAR_SLOTS:
		var grown := []
		for model: String in _rules.models():
			if _rules.slot_of(model) == slot:
				for worn: Dictionary in sets:
					grown.append(worn.merged({slot: PlayerState.gear_key(model, rarity, plus)}))
		sets = grown
	return sets.map(func(worn: Dictionary) -> float:
		return (power.of(_state, team, _rules.bonus(worn)) / bare - 1.0) * 100.0)


func test_every_full_mythic_set_is_about_twenty_percent_team_power() -> void:
	_state = _with_team(40)
	var gains := _set_gains("mythic", 10)
	assert_eq(gains.size(), 243)
	assert_between(gains.min(), 17.0, 23.0)
	assert_between(gains.max(), 17.0, 23.0)
	gut.p("mythic +10 sets: %.1f to %.1f %%" % [gains.min(), gains.max()])


func test_sets_of_one_rarity_stay_within_three_points() -> void:
	_state = _with_team(40)
	for rarity: String in PlayerState.GEAR_RARITIES:
		for plus: int in [0, PlayerState.GEAR_PLUS_MAX]:
			var gains := _set_gains(rarity, plus)
			gut.p("%s +%d sets: %.1f to %.1f %%" % [rarity, plus, gains.min(), gains.max()])
			assert_lte(gains.max() - gains.min(), 3.0, "%s +%d" % [rarity, plus])


func test_preview_shows_the_item_worn_and_changes_nothing() -> void:
	_state = _with_team(40)
	var power := TeamInsight.load_from(DataLoader.new()).team_power()
	_give("scholar_hat", "common", 0, 4)
	_rules.equip(_state, "scholar_hat", "common", 0, NOW)
	var before := _state.to_dict()
	var fuse := _rules.preview(_state,
			{"action": "fuse", "model": "scholar_hat", "rarity": "common"}, power, NOW)
	assert_eq(fuse["errors"], PackedStringArray())
	assert_eq(fuse["before"]["main"], {"skill_power": 5})
	assert_eq(fuse["after"]["main"], {"skill_power": 10})
	assert_eq(fuse["made"], "scholar_hat:rare:0")
	assert_gt(fuse["power_delta"], 0)
	var refused := _rules.preview(_state,
			{"action": "forge", "model": "moss_robe", "rarity": "epic", "plus": 0}, power, NOW)
	assert_false(refused["errors"].is_empty())
	assert_eq(refused["power_delta"], 0)
	assert_eq(_state.to_dict(), before)


func test_fuse_all_fuses_every_full_stack() -> void:
	_give("scholar_hat", "common", 0, 9)
	assert_eq(_rules.fuse_all(_state, NOW), 4)
	assert_eq(_state.get_gear_count("scholar_hat", "epic", 0), 1)


func test_milestones_and_collection_rewards_are_readable() -> void:
	assert_eq(_rules.milestone_levels(), [5, 10])
	assert_eq(_rules.collection_reward("legendary")["look"], "gilded")
	assert_eq(_rules.collection_reward("nothing"), {})
